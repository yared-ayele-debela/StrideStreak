<?php

namespace App\Services;

use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Intervention\Image\Drivers\Gd\Driver as GdDriver;
use Intervention\Image\Format;
use Intervention\Image\ImageManager;

/**
 * Processes post image uploads:
 *  - Proportionally scales down to max 1080px on either edge (no upscaling)
 *  - Re-encodes to WebP via GD (strips all EXIF & GPS metadata)
 *  - Stores on S3 under posts/{user_id}/{uuid}.webp
 */
class PostImageService
{
    public const MAX_DIMENSION = 1080;

    public function store(User $user, UploadedFile $file): string
    {
        $manager = ImageManager::usingDriver(GdDriver::class);
        $image = $manager->decodePath($file->getRealPath());
        $image->scaleDown(width: self::MAX_DIMENSION, height: self::MAX_DIMENSION);

        // GD WebP encoding produces a clean binary with EXIF/GPS stripped.
        $encoded = $image->encodeUsingFormat(Format::WEBP, quality: 85);

        $path = sprintf('posts/%d/%s.webp', $user->id, Str::uuid()->toString());

        Storage::disk('s3')->put($path, $encoded->toString(), [
            'visibility' => 'public',
            'ContentType' => 'image/webp',
        ]);

        return $path;
    }

    public function delete(?string $path): void
    {
        if ($path) {
            Storage::disk('s3')->delete($path);
        }
    }
}
