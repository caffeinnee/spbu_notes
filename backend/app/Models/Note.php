<?php

namespace App\Models;

use Database\Factories\NoteFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Facades\Cache;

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

    /**
     * Memeriksa apakah catatan terkunci bagi pengguna tertentu.
     * Catatan terkunci jika is_pin_locked = true dan belum ada izin buka sementara di Cache (TTL 5 menit).
     * Sesuai Bab III: PIN adalah mekanisme autentikasi sekunder setelah lolos evaluasi otorisasi ABAC.
     */
    public function isLockedFor(User $user): bool
    {
        if (! $this->is_pin_locked) {
            return false;
        }

        return ! Cache::get("pin_unlocked:{$user->id}:{$this->id}", false);
    }
}
