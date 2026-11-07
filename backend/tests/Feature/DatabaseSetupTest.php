<?php

namespace Tests\Feature;

use App\Models\Attachment;
use App\Models\Note;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class DatabaseSetupTest extends TestCase
{
    use RefreshDatabase;

    /**
     * Test pembuatan user dengan password bcrypt dan role.
     */
    public function test_user_creation_with_bcrypt_and_roles(): void
    {
        $admin = User::factory()->admin()->create([
            'password' => Hash::make('password123'),
        ]);

        $this->assertEquals('admin_manager', $admin->role);
        $this->assertTrue($admin->isAdmin());
        $this->assertFalse($admin->isKaryawan());
        $this->assertStringStartsWith('$2y$', $admin->password);
        $this->assertTrue(Hash::check('password123', $admin->password));

        $karyawan = User::factory()->karyawan()->create();
        $this->assertEquals('karyawan', $karyawan->role);
        $this->assertTrue($karyawan->isKaryawan());
        $this->assertFalse($karyawan->isAdmin());
    }

    /**
     * Test relasi User ke Note dan penyembunyian pin_hash.
     */
    public function test_note_creation_and_pin_hash_is_hidden(): void
    {
        $user = User::factory()->create();

        $note = Note::factory()->locked('4321')->create([
            'user_id' => $user->id,
        ]);

        $this->assertTrue($note->is_pin_locked);
        $this->assertStringStartsWith('$2y$', $note->pin_hash);
        $this->assertTrue(Hash::check('4321', $note->pin_hash));

        // Pastikan pin_hash tidak muncul pada serialization / toArray (SPEC aturan 4)
        $array = $note->toArray();
        $this->assertArrayNotHasKey('pin_hash', $array);

        // Verifikasi relasi
        $this->assertEquals($user->id, $note->user->id);
        $this->assertTrue($user->notes->contains($note));
    }

    /**
     * Test relasi Note ke Attachment.
     */
    public function test_attachment_relation(): void
    {
        $note = Note::factory()->create();

        $attachment = Attachment::factory()->foto()->create([
            'note_id' => $note->id,
        ]);

        $this->assertEquals($note->id, $attachment->note->id);
        $this->assertTrue($note->attachments->contains($attachment));
        $this->assertEquals('foto', $attachment->jenis_file);
        $this->assertEquals('image/jpeg', $attachment->mime_type);
    }
}
