<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

class User extends Authenticatable
{
    use HasApiTokens, HasFactory, Notifiable;

    public static function normalizeRole(?string $role): string
    {
        $value = strtolower(trim((string) $role));

        return in_array($value, ['admin', 'user'], true) ? $value : 'user';
    }

    protected $fillable = [
        'name',
        'email',
        'password',
        'role',
        'position',
        'phone',
        'bio',
    ];

    protected $casts = [
        'preferences' => 'array',
    ];

    protected $hidden = [
        'password',
        'remember_token',
    ];

    public function setRoleAttribute($value): void
    {
        $this->attributes['role'] = self::normalizeRole($value);
    }

    public function teams()
    {
        return $this->belongsToMany(Team::class, 'team_user')
            ->withPivot(['role', 'division_id', 'division_role'])
            ->withTimestamps();
    }

    public function ownedTeams()
    {
        return $this->hasMany(Team::class, 'owner_id');
    }

    public function deviceTokens()
    {
        return $this->hasMany(UserDeviceToken::class);
    }

    public function isProjectOwner(?Team $team = null): bool
    {
        if ($team === null) {
            return false;
        }

        return (int) $team->owner_id === (int) $this->id || $team->members()
            ->where('users.id', $this->id)
            ->wherePivot('role', 'owner')
            ->exists();
    }

    public function isProjectLead(?Team $team = null): bool
    {
        if ($team === null) {
            return false;
        }

        return $team->members()
            ->where('users.id', $this->id)
            ->wherePivot('role', 'project_lead')
            ->exists();
    }

    public function isDivisionLead(?Team $team = null): bool
    {
        if ($team === null) {
            return false;
        }

        return $team->members()
            ->where('users.id', $this->id)
            ->wherePivot('division_role', 'division_lead')
            ->exists();
    }
}