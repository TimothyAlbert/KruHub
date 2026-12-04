<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class PlatformSetting extends Model
{
    protected $primaryKey = 'key';

    public $incrementing = false;

    protected $keyType = 'string';

    protected $fillable = ['key', 'value', 'updated_by'];

    protected $casts = [
        'value' => 'json',
    ];

    public static function valueFor(string $key, mixed $default = null): mixed
    {
        $setting = self::query()->find($key);

        return $setting ? $setting->value : $default;
    }
}
