<?php

namespace App\Models;

use App\Enums\Peran;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Laravel\Sanctum\HasApiTokens;

class User extends Authenticatable
{
    use HasApiTokens;

    public const UPDATED_AT = null;

    protected $table = 'users';
    protected $fillable = ['nama', 'email', 'password', 'no_telepon', 'alamat', 'role', 'aktif'];
    protected $hidden = ['password'];

    protected function casts(): array
    {
        return ['role' => Peran::class, 'password' => 'hashed', 'aktif' => 'boolean', 'created_at' => 'datetime'];
    }

    public function pesanan(): HasMany
    {
        return $this->hasMany(Pesanan::class, 'user_id');
    }
}
