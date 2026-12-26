<?php

namespace App\Jobs;

use App\Models\DeviceToken;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Support\Facades\Log;
use Kreait\Firebase\Contract\Messaging;
use Kreait\Firebase\Exception\Messaging\InvalidMessage;
use Kreait\Firebase\Exception\Messaging\NotFound;
use Kreait\Firebase\Messaging\CloudMessage;
use Kreait\Firebase\Messaging\Notification;

/**
 * Queued Firebase Cloud Messaging dispatcher running on the "notifications"
 * queue. Automatically prunes unregistered/invalid FCM tokens from device_tokens.
 */
class SendFcmNotification implements ShouldQueue
{
    use Queueable;

    public int $tries = 3;

    /**
     * @param  array<string, string>  $data
     */
    public function __construct(
        public readonly string $token,
        public readonly string $title,
        public readonly string $body,
        public readonly array $data = [],
    ) {
        $this->onQueue('notifications');
    }

    public function handle(Messaging $messaging): void
    {
        $message = CloudMessage::new()
            ->toToken($this->token)
            ->withNotification(Notification::create($this->title, $this->body));

        if ($this->data !== []) {
            $message = $message->withData($this->data);
        }

        try {
            $messaging->send($message);
            DeviceToken::where('token', $this->token)->update(['last_used_at' => now()->utc()]);
        } catch (NotFound|InvalidMessage $e) {
            // Firebase reported this token as unregistered or invalid -> prune it.
            DeviceToken::where('token', $this->token)->delete();
            Log::info('Pruned invalid FCM device token.', [
                'token_prefix' => substr($this->token, 0, 12),
                'reason' => $e->getMessage(),
            ]);
        }
    }
}
