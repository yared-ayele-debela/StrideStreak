<?php

namespace App\Mail;

use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

class VerifyEmailChangeMail extends Mailable implements ShouldQueue
{
    use Queueable, SerializesModels;

    public function __construct(
        public readonly string $token,
        public readonly string $newEmail,
        public readonly string $expiresAtIso,
    ) {}

    public function envelope(): Envelope
    {
        return new Envelope(
            subject: 'Confirm your new StrideStreak email address',
        );
    }

    public function content(): Content
    {
        $confirmUrl = rtrim((string) config('app.url'), '/').'/api/v1/me/change-email/confirm?token='.$this->token;

        return new Content(
            htmlString: sprintf(
                '<p>You requested to change your StrideStreak email to <strong>%s</strong>.</p><p>Confirmation token: <code>%s</code></p><p>Confirm link: <a href="%s">%s</a></p><p>This link expires at %s.</p>',
                e($this->newEmail),
                e($this->token),
                e($confirmUrl),
                e($confirmUrl),
                e($this->expiresAtIso),
            ),
        );
    }
}
