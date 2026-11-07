<?php

namespace Tests\Feature;

use App\Models\Note;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class NoteCrudAndAbacTest extends TestCase
{
    use RefreshDatabase;

    /**
     * Skenario 6: Tambah catatan milik sendiri: tersimpan dan tampil di daftar.
     */
    public function test_skenario_6_tambah_catatan_milik_sendiri_tersimpan_dan_tampil(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        // Coba kirimkan manipulasi user_id, is_pin_locked, dan pin_hash dalam request
        $payload = [
            'judul' => 'Pemeriksaan Dispenser Pompa 1',
            'isi' => 'Pengecekan fisik nozzle dan display digital berjalan normal tanpa kebocoran.',
            'user_id' => 9999, // Harus diabaikan server
            'is_pin_locked' => 1, // Harus diabaikan server (urusan Fase 4)
            'pin_hash' => 'manipulasi_hash', // Harus diabaikan server
        ];

        $responseStore = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes', $payload);

        $responseStore->assertStatus(201)
            ->assertJsonStructure(['message', 'note' => ['id', 'user_id', 'judul', 'isi', 'is_pin_locked', 'created_at', 'updated_at']])
            ->assertJsonPath('note.user_id', $karyawan->id)
            ->assertJsonPath('note.is_pin_locked', false)
            ->assertJsonMissing(['pin_hash']);

        // Verifikasi di database
        $this->assertDatabaseHas('notes', [
            'judul' => 'Pemeriksaan Dispenser Pompa 1',
            'user_id' => $karyawan->id,
            'is_pin_locked' => 0,
            'pin_hash' => null,
        ]);

        // Verifikasi catatan muncul di GET /api/notes (daftar catatan milik sendiri)
        $responseIndex = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/notes');

        $responseIndex->assertStatus(200)
            ->assertJsonPath('total', 1)
            ->assertJsonPath('data.0.judul', 'Pemeriksaan Dispenser Pompa 1')
            ->assertJsonPath('data.0.user_id', $karyawan->id)
            ->assertJsonMissing(['pin_hash']);
    }

    /**
     * Skenario 7: Ubah dan hapus catatan sendiri: berhasil.
     */
    public function test_skenario_7_ubah_dan_hapus_catatan_sendiri_berhasil(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        $note = Note::factory()->create([
            'user_id' => $karyawan->id,
            'judul' => 'Catatan Awal',
            'isi' => 'Isi awal sebelum revisi.',
        ]);

        // 7a. Ubah catatan sendiri
        $responseUpdate = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->putJson('/api/notes/' . $note->id, [
                'judul' => 'Catatan Selesai Direvisi',
                'isi' => 'Isi telah diperbarui sesuai hasil briefing.',
            ]);

        $responseUpdate->assertStatus(200)
            ->assertJsonPath('note.judul', 'Catatan Selesai Direvisi')
            ->assertJsonPath('note.isi', 'Isi telah diperbarui sesuai hasil briefing.');

        $this->assertDatabaseHas('notes', [
            'id' => $note->id,
            'judul' => 'Catatan Selesai Direvisi',
        ]);

        // 7b. Hapus catatan sendiri
        $responseDelete = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->deleteJson('/api/notes/' . $note->id);

        $responseDelete->assertStatus(200)
            ->assertJson(['message' => 'Catatan berhasil dihapus.']);

        $this->assertDatabaseMissing('notes', [
            'id' => $note->id,
        ]);
    }

    /**
     * Skenario 8: Cari catatan: hanya catatan milik sendiri yang sesuai kata kunci.
     */
    public function test_skenario_8_cari_catatan_hanya_milik_sendiri_yang_sesuai(): void
    {
        $karyawanA = User::factory()->karyawan()->create();
        $tokenA = $karyawanA->createToken('auth_token')->plainTextToken;

        $karyawanB = User::factory()->karyawan()->create();

        // Catatan milik Karyawan A
        $noteA1 = Note::factory()->create([
            'user_id' => $karyawanA->id,
            'judul' => 'Penerimaan Truk Tangki Solar',
            'isi' => 'Volume 16.000 liter solar masuk jam 08.00.',
        ]);
        $noteA2 = Note::factory()->create([
            'user_id' => $karyawanA->id,
            'judul' => 'Pemeriksaan Stok Pertalite',
            'isi' => 'Stok aman untuk 3 hari ke depan.',
        ]);
        $noteA3 = Note::factory()->create([
            'user_id' => $karyawanA->id,
            'judul' => 'Jadwal Kebersihan Toilet',
            'isi' => 'Selesai disemprot dan dibersihkan.',
        ]);

        // Catatan milik Karyawan B yang juga mengandung kata 'Solar'
        $noteB = Note::factory()->create([
            'user_id' => $karyawanB->id,
            'judul' => 'Laporan Selang Solar Rusak',
            'isi' => 'Nozzle solar dispenser 3 bocor halus.',
        ]);

        // Karyawan A mencari 'Solar'
        $response = $this->withHeader('Authorization', 'Bearer ' . $tokenA)
            ->getJson('/api/notes?q=Solar');

        $response->assertStatus(200)
            ->assertJsonPath('total', 1)
            ->assertJsonPath('data.0.id', $noteA1->id)
            ->assertJsonPath('data.0.judul', 'Penerimaan Truk Tangki Solar');

        // Pastikan catatan karyawan B TIDAK pernah muncul di hasil pencarian karyawan A
        $noteIds = collect($response->json('data'))->pluck('id')->all();
        $this->assertNotContains($noteB->id, $noteIds);
        $this->assertNotContains($noteA2->id, $noteIds);
        $this->assertNotContains($noteA3->id, $noteIds);

        // Karyawan A mencari kata yang tidak ada
        $responseEmpty = $this->withHeader('Authorization', 'Bearer ' . $tokenA)
            ->getJson('/api/notes?q=KataKunciNirwanaTidakAda');

        $responseEmpty->assertStatus(200)
            ->assertJsonPath('total', 0);
    }

    /**
     * Skenario 18: Admin ubah atau hapus catatan karyawan: ditolak backend (403).
     */
    public function test_skenario_18_admin_ubah_atau_hapus_catatan_karyawan_ditolak_403(): void
    {
        $admin = User::factory()->admin()->create();
        $tokenAdmin = $admin->createToken('auth_token')->plainTextToken;

        $karyawan = User::factory()->karyawan()->create();
        $noteKaryawan = Note::factory()->create([
            'user_id' => $karyawan->id,
            'judul' => 'Catatan Asli Karyawan',
            'isi' => 'Isi catatan yang tidak boleh diubah atau dihapus admin.',
        ]);

        // Admin mencoba mengubah catatan karyawan -> DITOLAK 403
        $responseUpdate = $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->putJson('/api/notes/' . $noteKaryawan->id, [
                'judul' => 'Admin Mengubah Catatan Ini',
            ]);

        $responseUpdate->assertStatus(403);

        $this->assertDatabaseHas('notes', [
            'id' => $noteKaryawan->id,
            'judul' => 'Catatan Asli Karyawan',
        ]);

        // Admin mencoba menghapus catatan karyawan -> DITOLAK 403
        $responseDelete = $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->deleteJson('/api/notes/' . $noteKaryawan->id);

        $responseDelete->assertStatus(403);

        $this->assertDatabaseHas('notes', [
            'id' => $noteKaryawan->id,
        ]);
    }

    /**
     * Skenario 19 & Uji Tambahan: Karyawan A tidak bisa melihat, mengubah, atau menghapus catatan karyawan B (403).
     */
    public function test_skenario_19_karyawan_a_tidak_bisa_lihat_ubah_hapus_catatan_karyawan_b(): void
    {
        $karyawanA = User::factory()->karyawan()->create();
        $tokenA = $karyawanA->createToken('auth_token')->plainTextToken;

        $karyawanB = User::factory()->karyawan()->create();
        $noteB = Note::factory()->create([
            'user_id' => $karyawanB->id,
            'judul' => 'Catatan Rahasia Karyawan B',
            'isi' => 'Hanya untuk karyawan B.',
        ]);

        // 1. Karyawan A mencoba melihat detail catatan Karyawan B -> 403
        $responseShow = $this->withHeader('Authorization', 'Bearer ' . $tokenA)
            ->getJson('/api/notes/' . $noteB->id);

        $responseShow->assertStatus(403);

        // 2. Karyawan A mencoba mengubah catatan Karyawan B -> 403
        $responseUpdate = $this->withHeader('Authorization', 'Bearer ' . $tokenA)
            ->putJson('/api/notes/' . $noteB->id, [
                'judul' => 'Diubah oleh Karyawan A',
            ]);

        $responseUpdate->assertStatus(403);
        $this->assertDatabaseHas('notes', [
            'id' => $noteB->id,
            'judul' => 'Catatan Rahasia Karyawan B',
        ]);

        // 3. Karyawan A mencoba menghapus catatan Karyawan B -> 403
        $responseDelete = $this->withHeader('Authorization', 'Bearer ' . $tokenA)
            ->deleteJson('/api/notes/' . $noteB->id);

        $responseDelete->assertStatus(403);
        $this->assertDatabaseHas('notes', [
            'id' => $noteB->id,
        ]);
    }

    /**
     * Skenario 20: Akses semua endpoint catatan tanpa login: ditolak, minta autentikasi (401).
     */
    public function test_skenario_20_akses_semua_endpoint_catatan_tanpa_login_ditolak_401(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $note = Note::factory()->create(['user_id' => $karyawan->id]);

        // GET /api/notes
        $this->getJson('/api/notes')->assertStatus(401);

        // POST /api/notes
        $this->postJson('/api/notes', [
            'judul' => 'Tanpa Login',
            'isi' => 'Isi tanpa login',
        ])->assertStatus(401);

        // GET /api/notes/{id}
        $this->getJson('/api/notes/' . $note->id)->assertStatus(401);

        // PUT /api/notes/{id}
        $this->putJson('/api/notes/' . $note->id, [
            'judul' => 'Update Tanpa Login',
        ])->assertStatus(401);

        // DELETE /api/notes/{id}
        $this->deleteJson('/api/notes/' . $note->id)->assertStatus(401);
    }
}
