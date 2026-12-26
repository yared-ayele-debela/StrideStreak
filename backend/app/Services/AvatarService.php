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
 * Processes user avatar uploads:
 *  - Center-crops and resizes to 512x512
 *  - Re-encodes via GD to strip all EXIF/GPS metadata
 *  - Stores on the S3/MinIO disk under avatars/{user_id}/{uuid}.jpg
 *  - Deletes the user's previous S3 avatar object after successful upload
 */
class AvatarService
{
    public const AVATAR_SIZE = 512;

    public function upload(User $user, UploadedFile $file): User
    {
        $manager = ImageManager::usingDriver(GdDriver::class);
        $image = $manager->decodePath($file->getRealPath());
        $image->cover(self::AVATAR_SIZE, self::AVATAR_SIZE);

        // Re-encoding through GD produces a clean JPEG binary with EXIF stripped.
        $encoded = $image->encodeUsingFormat(Format::JPEG, quality: 88);

        $newPath = sprintf('avatars/%d/%s.jpg', $user->id, Str::uuid()->toString());
        $disk = Storage::disk('s3');

        $disk->put($newPath, $encoded->toString(), [
            'visibility' => 'public',
            'ContentType' => 'image/jpeg',
        ]);

        $previousPath = $user->avatar_path;

        $user->forceFill([
            'avatar_path' => $newPath,
            'avatar_url' => $disk->url($newPath),
        ])->save();

        if ($previousPath && $previousPath !== $newPath) {
            $disk->delete($previousPath);
        }

        return $user->fresh();
    }
}
