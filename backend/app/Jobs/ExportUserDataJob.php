<?php

namespace App\Jobs;

use App\Mail\UserDataExportReadyMail;
use App\Models\AppNotification;
use App\Models\Block;
use App\Models\ChallengeParticipant;
use App\Models\Cheer;
use App\Models\Comment;
use App\Models\DailyStep;
use App\Models\Follow;
use App\Models\LeagueMember;
use App\Models\Like;
use App\Models\NotificationSetting;
use App\Models\Post;
use App\Models\Streak;
use App\Models\StreakDay;
use App\Models\User;
use App\Models\UserBadge;
use App\Models\UserConsent;
use App\Models\Walk;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use ZipArchive;

/**
 * GDPR Article 20 portable data export job: builds a JSON archive zipped on S3,
 * generates a 24-hour signed download URL, and notifies the user by email.
 */
class ExportUserDataJob implements ShouldQueue
{
    use Queueable;

    public int $tries = 3;

    public function __construct(
        public readonly int $userId,
    ) {
        $this->onQueue('long');
    }

    public function handle(): void
    {
        $user = User::find($this->userId);
        if ($user === null) {
            return;
        }

        $payload = [
            'exported_at' => now()->utc()->toIso8601ZuluString(),
            'profile' => [
                'id' => $user->id,
                'name' => $user->name,
                'username' => $user->username,
                'email' => $user->email,
                'bio' => $user->bio,
                'timezone' => $user->timezone,
                'daily_goal' => $user->daily_goal,
                'is_private' => (bool) $user->is_private,
                'total_steps' => (int) ($user->total_steps ?? 0),
                'created_at' => $user->created_at?->utc()->toIso8601ZuluString(),
            ],
            'notification_settings' => NotificationSetting::where('user_id', $user->id)->first()?->toArray(),
            'consents' => UserConsent::where('user_id', $user->id)->get()->toArray(),
            'daily_steps' => DailyStep::where('user_id', $user->id)->orderBy('date')->get()->toArray(),
            'streak' => Streak::where('user_id', $user->id)->first()?->toArray(),
            'streak_days' => StreakDay::where('user_id', $user->id)->orderBy('date')->get()->toArray(),
            'walks' => Walk::where('user_id', $user->id)->orderBy('started_at')->get()->toArray(),
            'posts' => Post::where('user_id', $user->id)->orderBy('id')->get()->toArray(),
            'comments' => Comment::where('user_id', $user->id)->orderBy('id')->get()->toArray(),
            'likes' => Like::where('user_id', $user->id)->orderBy('id')->get()->toArray(),
            'cheers_sent' => Cheer::where('from_user_id', $user->id)->orderBy('id')->get()->toArray(),
            'cheers_received' => Cheer::where('to_user_id', $user->id)->orderBy('id')->get()->toArray(),
            'following' => Follow::where('follower_id', $user->id)->get()->toArray(),
            'followers' => Follow::where('following_id', $user->id)->get()->toArray(),
            'blocks' => Block::where('blocker_id', $user->id)->get()->toArray(),
            'challenges' => ChallengeParticipant::where('user_id', $user->id)->with('challenge')->get()->toArray(),
            'leagues' => LeagueMember::where('user_id', $user->id)->with('league')->get()->toArray(),
            'badges' => UserBadge::where('user_id', $user->id)->with('badge')->get()->toArray(),
            'notifications' => AppNotification::where('user_id', $user->id)->orderByDesc('id')->get()->toArray(),
        ];

        $json = json_encode($payload, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR);
        $s3Path = sprintf('exports/%d/%s.zip', $user->id, Str::uuid()->toString());

        $binary = $this->createZipBinary($json);
        if ($binary === null) {
            // Fallback to JSON file if ZipArchive extension is unavailable.
            $s3Path = sprintf('exports/%d/%s.json', $user->id, Str::uuid()->toString());
            $binary = $json;
            $contentType = 'application/json';
        } else {
            $contentType = 'application/zip';
        }

        Storage::disk('s3')->put($s3Path, $binary, [
            'visibility' => 'private',
            'ContentType' => $contentType,
        ]);

        $expiresAt = now()->utc()->addHours(24);
        try {
            $downloadUrl = Storage::disk('s3')->temporaryUrl($s3Path, $expiresAt);
        } catch (\Throwable) {
            $downloadUrl = Storage::disk('s3')->url($s3Path);
        }

        Mail::to($user->email)->queue(new UserDataExportReadyMail(
            downloadUrl: $downloadUrl,
            expiresAtIso: $expiresAt->toIso8601ZuluString(),
        ));

        Log::info('GDPR data export generated.', [
            'account_hash' => hash('sha256', (string) $user->id),
            'artifact_bytes' => strlen($binary),
        ]);
    }

    private function createZipBinary(string $json): ?string
    {
        if (! class_exists(ZipArchive::class)) {
            return null;
        }

        $tmpFile = tempnam(sys_get_temp_dir(), 'stride_export_');
        if ($tmpFile === false) {
            return null;
        }

        try {
            $zip = new ZipArchive;
            if ($zip->open($tmpFile, ZipArchive::OVERWRITE) !== true) {
                return null;
            }
            $zip->addFromString('stridestreak_data.json', $json);
            $zip->close();

            $contents = file_get_contents($tmpFile);

            return $contents === false ? null : $contents;
        } finally {
            @unlink($tmpFile);
        }
    }
}
