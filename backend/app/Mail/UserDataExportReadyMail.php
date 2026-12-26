<?php

namespace App\Mail;

use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

class UserDataExportReadyMail extends Mailable implements ShouldQueue
{
    use Queueable, SerializesModels;

    public function __construct(
        public readonly string $downloadUrl,
        public readonly string $expiresAtIso,
    ) {}

    public function envelope(): Envelope
    {
        return new Envelope(
            subject: 'Your StrideStreak data export is ready',
        );
    }

    public function content(): Content
    {
        return new Content(
            htmlString: sprintf(
                '<p>Your GDPR personal data export is ready to download.</p><p><a href="%s">Download your data archive (ZIP)</a></p><p>This signed link expires in 24 hours (%s).</p>',
                e($this->downloadUrl),
                e($this->expiresAtIso),
            ),
        );
    }
}
