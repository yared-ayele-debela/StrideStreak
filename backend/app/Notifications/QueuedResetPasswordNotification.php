<?php

namespace App\Notifications;

use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

/**
 * Queued password reset email notification sent via the Redis queue.
 */
class QueuedResetPasswordNotification extends Notification implements ShouldQueue
{
    use Queueable;

    public function __construct(
        public readonly string $token,
    ) {}

    /**
     * @return list<string>
     */
    public function via(object $notifiable): array
    {
        return ['mail'];
    }

    public function toMail(object $notifiable): MailMessage
    {
        $email = $notifiable->getEmailForPasswordReset();
        $baseUrl = rtrim((string) env('FRONTEND_RESET_URL', 'stridestreak://reset-password'), '/');
        $resetUrl = sprintf(
            '%s?token=%s&email=%s',
            $baseUrl,
            urlencode($this->token),
            urlencode($email),
        );

        return (new MailMessage)
            ->subject('Reset your StrideStreak password')
            ->line('You are receiving this email because we received a password reset request for your StrideStreak account.')
            ->action('Reset Password', $resetUrl)
            ->line('This password reset token expires in '.config('auth.passwords.users.expire', 60).' minutes.')
            ->line('If you did not request a password reset, no further action is required.');
    }
}
