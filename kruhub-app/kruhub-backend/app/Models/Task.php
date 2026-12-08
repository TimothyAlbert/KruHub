<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\SoftDeletes;

class Task extends Model
{
    use HasFactory, SoftDeletes;

    protected $fillable = [
        'team_id',
        'title',
        'division',
        'status',
        'deadline_date',
        'created_by',
        'assignee_id',
        'approval_status',
        'approved_by',
        'division_approved_by',
        'owner_approved_by',
        'submission_note',
        'submission_file_path',
        'submission_file_name',
        'submitted_at',
    ];

    protected $casts = [
        'submitted_at' => 'datetime',
    ];

    public function team()
    {
        return $this->belongsTo(Team::class);
    }

    public function creator()
    {
        return $this->belongsTo(User::class, 'created_by');
    }

    public function assignee()
    {
        return $this->belongsTo(User::class, 'assignee_id');
    }

    public function approver()
    {
        return $this->belongsTo(User::class, 'approved_by');
    }

    public function divisionApprover()
    {
        return $this->belongsTo(User::class, 'division_approved_by');
    }

    public function ownerApprover()
    {
        return $this->belongsTo(User::class, 'owner_approved_by');
    }
}