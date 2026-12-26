<?php

namespace App\Jobs;

use App\Models\AppNotification;
use App\Models\Block;
use App\Models\Challenge;
use App\Models\ChallengeDailyStep;
use App\Models\ChallengeParticipant;
use App\Models\Cheer;
use App\Models\Comment;
use App\Models\CommentLike;
use App\Models\DailyStep;
use App\Models\DeviceToken;
use App\Models\EmailChangeRequest;
use App\Models\Follow;
use App\Models\LeagueMember;
use App\Models\Like;
use App\Models\NotificationSetting;
use App\Models\Post;
use App\Models\RecentSearch;
use App\Models\Report;
use App\Models\StepBatch;
use App\Models\StepFlag;
use App\Models\Streak;
use App\Models\StreakDay;
use App\Models\StreakFreeze;
use App\Models\User;
use App\Models\UserBadge;
use App\Models\UserConsent;
use App\Models\UserDevice;
use App\Models\Walk;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Storage;

/**
 * GDPR permanent account erasure job.
 *
 * Guarantees:
 *  - Strictly idempotent (safe if run multiple times or if user restored during grace period)
 *  - Chunked deletes across all feature tables
 *  - Removes S3 assets (avatar + post images)
 *  - Preserves challenge results for other participants (participant user_id -> NULL => "Deleted user")
 *  - Logs ONLY anonymized metrics (zero PII)
 */
class PermanentlyDeleteUserJob implements ShouldQueue
{
    use Queueable;

    public int $tries = 3;

    public function __construct(
        public readonly int $userId,
        public readonly bool $forceImmediate = false,
    ) {
        $this->onQueue('long');
    }

    public function handle(): void
    {
        $user = User::withTrashed()->find($this->userId);
        if ($user === null) {
            return;
        }

        // If user cancelled deletion by logging back in during the grace period, abort safely.
        if (! $user->trashed() || $user->deletion_scheduled_at === null) {
            return;
        }

        if (! $this->forceImmediate && $user->deletion_scheduled_at->isFuture()) {
            return;
        }

        $deletedAssets = 0;

        // 1. Delete S3 avatar & post images first.
        if ($user->avatar_path) {
            Storage::disk('s3')->delete($user->avatar_path);
            $deletedAssets++;
        }

        Post::where('user_id', $user->id)
            ->whereNotNull('image_path')
            ->orderBy('id')
            ->chunkById(200, function ($posts) use (&$deletedAssets): void {
                foreach ($posts as $post) {
                    if ($post->image_path) {
                        Storage::disk('s3')->delete($post->image_path);
                        $deletedAssets++;
                    }
                }
            });

        // 2. Delete follow records in chunks (neighbor counters were already adjusted at soft-delete time).
        $this->chunkDelete(Follow::where('follower_id', $user->id)->orWhere('following_id', $user->id));

        // 3. Preserve challenge results for other participants ("Deleted user"), clear personal daily step records.
        ChallengeParticipant::where('user_id', $user->id)->update(['user_id' => null]);
        Challenge::where('creator_id', $user->id)->update(['creator_id' => null]);
        Challenge::where('winner_id', $user->id)->update(['winner_id' => null]);
        $this->chunkDelete(ChallengeDailyStep::where('user_id', $user->id));

        // 4. Chunk-delete all remaining user-owned records.
        $this->chunkDelete(CommentLike::where('user_id', $user->id));
        $this->chunkDelete(Comment::where('user_id', $user->id));
        $this->chunkDelete(Like::where('user_id', $user->id));
        $this->chunkDelete(Post::where('user_id', $user->id));
        $this->chunkDelete(Cheer::where('from_user_id', $user->id)->orWhere('to_user_id', $user->id));
        $this->chunkDelete(Block::where('blocker_id', $user->id)->orWhere('blocked_id', $user->id));
        $this->chunkDelete(RecentSearch::where('user_id', $user->id)->orWhere('searched_user_id', $user->id));
        $this->chunkDelete(Report::where('reporter_id', $user->id)->orWhere('reported_user_id', $user->id));
        $this->chunkDelete(AppNotification::where('user_id', $user->id)->orWhere('actor_id', $user->id));
        $this->chunkDelete(NotificationSetting::where('user_id', $user->id));
        $this->chunkDelete(DeviceToken::where('user_id', $user->id));
        $this->chunkDelete(UserDevice::where('user_id', $user->id));
        $this->chunkDelete(Walk::where('user_id', $user->id));
        $this->chunkDelete(LeagueMember::where('user_id', $user->id));
        $this->chunkDelete(UserBadge::where('user_id', $user->id));
        $this->chunkDelete(UserConsent::where('user_id', $user->id));
        $this->chunkDelete(EmailChangeRequest::where('user_id', $user->id));
        $this->chunkDelete(StepFlag::where('user_id', $user->id));
        $this->chunkDelete(StepBatch::where('user_id', $user->id));
        $this->chunkDelete(DailyStep::where('user_id', $user->id));
        $this->chunkDelete(StreakFreeze::where('user_id', $user->id));
        $this->chunkDelete(StreakDay::where('user_id', $user->id));
        $this->chunkDelete(Streak::where('user_id', $user->id));

        // 5. Revoke any lingering Sanctum tokens and force-delete the user record.
        $user->tokens()->delete();
        $user->forceDelete();

        // Log completion strictly without personal data (no name, email, or username).
        Log::info('GDPR permanent user erasure completed.', [
            'account_hash' => hash('sha256', (string) $this->userId),
            'deleted_s3_assets' => $deletedAssets,
        ]);
    }

    /**
     * @param  \Illuminate\Database\Eloquent\Builder<*>  $query
     */
    private function chunkDelete($query): void
    {
        $query->orderBy('id')->chunkById(200, function ($rows): void {
            foreach ($rows as $row) {
                $row->delete();
            }
        });
    }
}
