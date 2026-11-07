<?php

namespace App\Models;

use Database\Factories\AttachmentFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Attachment extends Model
{
    /** @use HasFactory<AttachmentFactory> */
    use HasFactory;

    /**
     * The attributes that are mass assignable.
     *
     * @var list<string>
     */
    protected $fillable = [
        'note_id',
        'nama_file',
        'path_file',
        'jenis_file',
        'mime_type',
        'ukuran_file',
    ];

    /**
     * Sesuai ketentuan: path_file tidak boleh muncul di response API.
     *
     * @var list<string>
     */
    protected $hidden = [
        'path_file',
    ];

    /**
     * Get the attributes that should be cast.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'ukuran_file' => 'integer',
        ];
    }

    /**
     * Relasi ke catatan induk.
     */
    public function note(): BelongsTo
    {
        return $this->belongsTo(Note::class);
    }
}
