<?php

namespace App\Models;

use Database\Factories\NoteFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Note extends Model
{
    /** @use HasFactory<NoteFactory> */
    use HasFactory;

    /**
     * The attributes that are mass assignable.
     *
     * @var list<string>
     */
    protected $fillable = [
        'user_id',
        'judul',
        'isi',
        'is_pin_locked',
        'pin_hash',
    ];

    /**
     * Sesuai SPEC aturan 4: pin_hash tidak boleh muncul di response API apa pun.
     *
     * @var list<string>
     */
    protected $hidden = [
        'pin_hash',
    ];

    /**
     * Get the attributes that should be cast.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'is_pin_locked' => 'boolean',
        ];
    }

    /**
     * Relasi ke pemilik catatan (owner_id pada konsep ABAC).
     */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    /**
     * Relasi ke lampiran (1 note memiliki banyak lampiran).
     */
    public function attachments(): HasMany
    {
        return $this->hasMany(Attachment::class);
    }
}
