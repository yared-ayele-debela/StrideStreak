<?php

namespace App\Actions\Auth;

use App\Events\UserRegistered;
use App\Models\User;
use Illuminate\Support\Facades\Hash;

class RegisterUserAction
{
    /**
     * @param  array{name: string, email: string, password: string, timezone?: string}  $data
     * @return array{user: User, token: string}
     */
    public function execute(array $data): array
    {
        $user = User::create([
            'name' => trim($data['name']),
            'email' => $data['email'],
            'password' => Hash::make($data['password']),
            'daily_goal' => 8000,
            'daily_step_goal' => 8000,
            'timezone' => $data['timezone'] ?? 'UTC',
            'is_private' => false,
            'last_seen_at' => now()->utc(),
        ]);

        event(new UserRegistered($user, provider: 'email'));

        $token = $user->createToken('mobile-api')->plainTextToken;

        return [
            'user' => $user->fresh(),
            'token' => $token,
        ];
    }
}
