<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('assets', function (Blueprint $table) {
            $table->longText('photo_url')->nullable()->change();
        });
    }

    public function down(): void
    {
        if (
            DB::connection()->getDriverName() === 'mysql' &&
            DB::table('assets')
                ->whereRaw('CHAR_LENGTH(photo_url) > ?', [65_535])
                ->exists()
        ) {
            throw new RuntimeException(
                'Cannot shrink assets.photo_url while values exceed the TEXT column limit.',
            );
        }

        Schema::table('assets', function (Blueprint $table) {
            $table->text('photo_url')->nullable()->change();
        });
    }
};
