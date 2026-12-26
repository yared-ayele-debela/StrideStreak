<?php

namespace App\Policies;

use App\Models\Comment;
use App\Models\User;

class CommentPolicy
{
    /**
     * Either the comment author OR the parent post owner may delete a comment.
     */
    public function delete(User $user, Comment $comment): bool
    {
        if ($comment->user_id === $user->id) {
            return true;
        }

        $postOwnerId = $comment->relationLoaded('post')
            ? $comment->post?->user_id
            : $comment->post()->value('user_id');

        return $postOwnerId === $user->id;
    }
}
