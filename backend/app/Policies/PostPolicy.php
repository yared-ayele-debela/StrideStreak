<?php

namespace App\Policies;

use App\Models\Post;
use App\Models\User;
use App\Services\PostService;

class PostPolicy
{
    public function view(User $viewer, Post $post): bool
    {
        return app(PostService::class)->canViewPost($viewer, $post);
    }

    public function delete(User $user, Post $post): bool
    {
        return $post->user_id === $user->id;
    }
}
