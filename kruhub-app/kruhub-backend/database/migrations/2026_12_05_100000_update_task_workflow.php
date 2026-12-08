<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('tasks', function (Blueprint $table) {
            $table->string('status')->default('Assigned')->change();
            $table->string('approval_status')->default('Not Submitted')->change();
            $table->text('submission_note')->nullable();
            $table->string('submission_file_path')->nullable();
            $table->string('submission_file_name')->nullable();
            $table->timestamp('submitted_at')->nullable();
            $table->foreignId('division_approved_by')->nullable()->constrained('users')->nullOnDelete();
            $table->foreignId('owner_approved_by')->nullable()->constrained('users')->nullOnDelete();
        });

        DB::table('tasks')
            ->where('status', 'In Progress')
            ->update(['status' => 'On Progress', 'approval_status' => 'Not Submitted']);
        DB::table('tasks')
            ->where('status', 'Blocked')
            ->update(['status' => 'On Progress', 'approval_status' => 'Not Submitted']);
        DB::table('tasks')
            ->where('status', 'Review')
            ->update(['status' => 'Done', 'approval_status' => 'Pending']);
        DB::table('tasks')
            ->where('status', 'Completed')
            ->update(['status' => 'Done', 'approval_status' => 'Approved']);
    }

    public function down(): void
    {
        DB::table('tasks')->where('status', 'Assigned')->update(['status' => 'In Progress']);
        DB::table('tasks')->where('status', 'On Progress')->update(['status' => 'In Progress']);
        DB::table('tasks')->where('status', 'Done')->update(['status' => 'Completed']);
        DB::table('tasks')
            ->where('approval_status', 'Not Submitted')
            ->update(['approval_status' => 'Pending']);

        Schema::table('tasks', function (Blueprint $table) {
            $table->dropConstrainedForeignId('division_approved_by');
            $table->dropConstrainedForeignId('owner_approved_by');
            $table->dropColumn([
                'submission_note',
                'submission_file_path',
                'submission_file_name',
                'submitted_at',
            ]);
            $table->enum('status', ['In Progress', 'Review', 'Blocked', 'Completed'])
                ->default('In Progress')
                ->change();
        });
    }
};
