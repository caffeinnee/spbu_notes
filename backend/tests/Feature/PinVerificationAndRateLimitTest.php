<?php

namespace Tests\Feature;

use App\Models\Attachment;
use App\Models\Note;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class PinVerificationAndRateLimitTest extends TestCase
{
    use RefreshDatabase;

    protected function tearDown(): void
    {
        Carbon::setTestNow(); // Reset pembekuan waktu
        parent::tearDown();
    }

    /**
     * Skenario 10: Aktifkan PIN: catatan terkunci, pin_hash berawalan $2y$ dan bukan teks biasa.
     */
    public function test_skenario_10_aktifkan_pin_catatan_terkunci_dan_hash_bcrypt(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        $note = Note::factory()->create([
            'user_id' => $karyawan->id,
            'is_pin_locked' => false,
            'pin_hash' => null,
        ]);

        $response = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/pin', [
                'pin' => '123456',
            ]);

        $response->assertStatus(200)
            ->assertJsonPath('note.is_pin_locked', true)
            ->assertJsonMissing(['pin_hash']);

        $note->refresh();
        $this->assertTrue($note->is_pin_locked);
        $this->assertNotNull($note->pin_hash);
        $this->assertStringStartsWith('$2y$', $note->pin_hash);
        $this->assertNotEquals('123456', $note->pin_hash);
        $this->assertTrue(Hash::check('123456', $note->pin_hash));
    }

    /**
     * Skenario 11: PIN benar membuka catatan dan menghapus penghitung gagal.
     */
    public function test_skenario_11_pin_benar_membuka_catatan_dan_menghapus_penghitung_gagal(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        $note = Note::factory()->locked('2468')->create([
            'user_id' => $karyawan->id,
            'isi' => 'Rahasia Kasir Shift 2',
        ]);

        // Simulasikan ada 1 kesalahan sebelumnya
        Cache::put("pin_attempts:{$karyawan->id}:{$note->id}", 1, 600);

        // Masukkan PIN yang benar
        $response = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/verify-pin', [
                'pin' => '2468',
            ]);

        $response->assertStatus(200)
            ->assertJson(['message' => 'Verifikasi PIN berhasil.']);

        // Verifikasi penghitung gagal dihapus
        $this->assertFalse(Cache::has("pin_attempts:{$karyawan->id}:{$note->id}"));

        // Verifikasi izin buka sementara aktif di Cache
        $this->assertTrue(Cache::has("pin_unlocked:{$karyawan->id}:{$note->id}"));

        // Verifikasi detail catatan sekarang dapat dibuka
        $responseShow = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/notes/' . $note->id);

        $responseShow->assertStatus(200)
            ->assertJsonPath('note.isi', 'Rahasia Kasir Shift 2');
    }

    /**
     * Skenario 12: PIN salah kurang dari 3 kali: ditolak (422), penghitung bertambah.
     */
    public function test_skenario_12_pin_salah_kurang_dari_3_kali_ditolak_422_dan_penghitung_bertambah(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        $note = Note::factory()->locked('1122')->create([
            'user_id' => $karyawan->id,
        ]);

        // Percobaan 1 salah
        $response1 = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/verify-pin', ['pin' => '9999']);

        $response1->assertStatus(422)
            ->assertJsonPath('attempts', 1)
            ->assertJsonPath('remaining_attempts', 2);

        $this->assertEquals(1, Cache::get("pin_attempts:{$karyawan->id}:{$note->id}"));

        // Percobaan 2 salah
        $response2 = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/verify-pin', ['pin' => '8888']);

        $response2->assertStatus(422)
            ->assertJsonPath('attempts', 2)
            ->assertJsonPath('remaining_attempts', 1);

        $this->assertEquals(2, Cache::get("pin_attempts:{$karyawan->id}:{$note->id}"));
    }

    /**
     * Skenario 13: PIN salah 3 kali: verifikasi dikunci 5 menit (429).
     */
    public function test_skenario_13_pin_salah_3_kali_terkunci_5_menit_429(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        $note = Note::factory()->locked('1234')->create(['user_id' => $karyawan->id]);

        // 2 kesalahan awal
        Cache::put("pin_attempts:{$karyawan->id}:{$note->id}", 2, 600);

        // Kesalahan ke-3
        $response3 = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/verify-pin', ['pin' => '0000']);

        $response3->assertStatus(429)
            ->assertJsonPath('retry_after_seconds', 300);

        // Kunci lockout ada di Cache
        $this->assertTrue(Cache::has("pin_lockout:{$karyawan->id}:{$note->id}"));
    }

    /**
     * Skenario 14: Coba PIN (termasuk PIN benar) sebelum 5 menit: tetap ditolak 429 dengan sisa waktu.
     */
    public function test_skenario_14_coba_pin_sebelum_5_menit_tetap_429_dengan_sisa_waktu(): void
    {
        Carbon::setTestNow(now());

        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        $note = Note::factory()->locked('1234')->create(['user_id' => $karyawan->id]);

        // Simulasikan lockout dimulai sekarang (TTL 300 detik)
        $lockoutUntil = now()->addSeconds(300)->timestamp;
        Cache::put("pin_lockout:{$karyawan->id}:{$note->id}", $lockoutUntil, 300);

        // Maju 2 menit (120 detik) -> sisa waktu harus ~180 detik
        $this->travel(120)->seconds();

        // Coba masukkan PIN yang BENAR saat masih terkunci
        $response = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/verify-pin', ['pin' => '1234']);

        $response->assertStatus(429);
        $this->assertEquals(180, $response->json('retry_after_seconds'));

        // Pastikan penghitung kegagalan tidak bertambah
        $this->assertFalse(Cache::has("pin_attempts:{$karyawan->id}:{$note->id}"));
    }

    /**
     * Skenario 15: Coba lagi setelah 5 menit: verifikasi diizinkan lagi dan penghitung mulai dari nol.
     */
    public function test_skenario_15_coba_lagi_setelah_5_menit_diizinkan_kembali(): void
    {
        Carbon::setTestNow(now());

        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        $note = Note::factory()->locked('1234')->create(['user_id' => $karyawan->id]);

        $lockoutUntil = now()->addSeconds(300)->timestamp;
        Cache::put("pin_lockout:{$karyawan->id}:{$note->id}", $lockoutUntil, 300);

        // Maju 5 menit 1 detik (301 detik)
        $this->travel(301)->seconds();

        // Sekarang lockout sudah kedaluwarsa, coba PIN benar
        $response = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/verify-pin', ['pin' => '1234']);

        $response->assertStatus(200)
            ->assertJson(['message' => 'Verifikasi PIN berhasil.']);

        $this->assertTrue(Cache::has("pin_unlocked:{$karyawan->id}:{$note->id}"));
    }

    /**
     * Skenario 21: Cek database: password dan PIN berupa hash bcrypt ($2y$), bukan teks biasa.
     */
    public function test_skenario_21_password_dan_pin_hash_berawalan_dollar_2y(): void
    {
        $user = User::factory()->create([
            'password' => Hash::make('passwordRahasia'),
        ]);

        $note = Note::factory()->locked('5678')->create([
            'user_id' => $user->id,
        ]);

        // Cek langsung kolom users.password
        $this->assertStringStartsWith('$2y$', $user->password);
        $this->assertNotEquals('passwordRahasia', $user->password);

        // Cek langsung kolom notes.pin_hash
        $this->assertStringStartsWith('$2y$', $note->pin_hash);
        $this->assertNotEquals('5678', $note->pin_hash);
    }

    /**
     * Tambahan: Aktivasi pada catatan yang sudah terkunci ditolak dengan 409 Conflict.
     */
    public function test_aktivasi_pada_catatan_yang_sudah_terkunci_ditolak_409(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        $note = Note::factory()->locked('1234')->create(['user_id' => $karyawan->id]);

        $response = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/pin', [
                'pin' => '9999',
            ]);

        $response->assertStatus(409)
            ->assertJson(['message' => 'Catatan sudah terkunci dengan PIN.']);

        $note->refresh();
        $this->assertTrue(Hash::check('1234', $note->pin_hash)); // PIN tidak berubah
    }

    /**
     * Tambahan: Non-pemilik verify-pin ditolak 403 tanpa menambah penghitung gagal.
     */
    public function test_non_pemilik_verify_pin_ditolak_403_tanpa_menambah_penghitung(): void
    {
        $karyawanA = User::factory()->karyawan()->create();
        $noteA = Note::factory()->locked('1111')->create(['user_id' => $karyawanA->id]);

        $karyawanB = User::factory()->karyawan()->create();
        $tokenB = $karyawanB->createToken('auth_token')->plainTextToken;

        // Karyawan B mencoba menebak PIN milik Karyawan A
        $response = $this->withHeader('Authorization', 'Bearer ' . $tokenB)
            ->postJson('/api/notes/' . $noteA->id . '/verify-pin', ['pin' => '1111']);

        $response->assertStatus(403);

        // Verifikasi tidak ada penghitung gagal yang dicatat untuk Karyawan A maupun B
        $this->assertFalse(Cache::has("pin_attempts:{$karyawanA->id}:{$noteA->id}"));
        $this->assertFalse(Cache::has("pin_attempts:{$karyawanB->id}:{$noteA->id}"));
    }

    /**
     * Tambahan: Kunci catatan A tidak memengaruhi catatan B.
     */
    public function test_kunci_catatan_a_tidak_memengaruhi_catatan_b(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        $noteA = Note::factory()->locked('1111')->create(['user_id' => $karyawan->id]);
        $noteB = Note::factory()->locked('2222')->create(['user_id' => $karyawan->id]);

        // Kunci Catatan A karena salah 3 kali
        Cache::put("pin_lockout:{$karyawan->id}:{$noteA->id}", now()->addMinutes(5)->timestamp, 300);

        // Catatan A harus 429
        $responseA = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $noteA->id . '/verify-pin', ['pin' => '1111']);
        $responseA->assertStatus(429);

        // Catatan B tetap dapat diverifikasi normal
        $responseB = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $noteB->id . '/verify-pin', ['pin' => '2222']);
        $responseB->assertStatus(200);
    }

    /**
     * Tambahan: Show, update, dan delete catatan terkunci tanpa izin ditolak 423 (Locked).
     */
    public function test_show_update_delete_catatan_terkunci_tanpa_izin_ditolak_423(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        $note = Note::factory()->locked('1234')->create([
            'user_id' => $karyawan->id,
            'judul' => 'Judul Rahasia',
            'isi' => 'Isi Rahasia Super',
        ]);

        // 1. Show -> 423 dan TIDAK memuat isi catatan
        $responseShow = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/notes/' . $note->id);

        $responseShow->assertStatus(423)
            ->assertJsonMissing(['isi']);

        // 2. Update -> 423
        $responseUpdate = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->putJson('/api/notes/' . $note->id, ['judul' => 'Coba Ubah']);

        $responseUpdate->assertStatus(423);

        // 3. Delete -> 423
        $responseDelete = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->deleteJson('/api/notes/' . $note->id);

        $responseDelete->assertStatus(423);
    }

    /**
     * Tambahan: Lampiran catatan terkunci tanpa izin ditolak 423.
     */
    public function test_lampiran_catatan_terkunci_tanpa_izin_ditolak_423(): void
    {
        Storage::fake('local');

        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        $note = Note::factory()->locked('1234')->create(['user_id' => $karyawan->id]);

        $attachment = Attachment::factory()->create([
            'note_id' => $note->id,
            'path_file' => 'attachments/secret.jpg',
        ]);
        Storage::disk('local')->put('attachments/secret.jpg', 'gambar rahasia');

        // 1. List attachments -> 423
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/notes/' . $note->id . '/attachments')
            ->assertStatus(423);

        // 2. Upload attachment -> 423
        $file = UploadedFile::fake()->image('foto.jpg');
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/attachments', ['file' => $file])
            ->assertStatus(423);

        // 3. Download attachment -> 423
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->get('/api/attachments/' . $attachment->id . '/download')
            ->assertStatus(423);
    }

    /**
     * Tambahan: Izin buka sementara hilang setelah 5 menit.
     */
    public function test_izin_buka_sementara_hilang_setelah_5_menit(): void
    {
        Carbon::setTestNow(now());

        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        $note = Note::factory()->locked('1234')->create(['user_id' => $karyawan->id]);

        // Verifikasi PIN berhasil
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/verify-pin', ['pin' => '1234'])
            ->assertStatus(200);

        // Catatan bisa dibuka
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/notes/' . $note->id)
            ->assertStatus(200);

        // Maju 5 menit 1 detik (301 detik)
        $this->travel(301)->seconds();

        // Izin habis -> kembali 423
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/notes/' . $note->id)
            ->assertStatus(423);
    }

    /**
     * Tambahan: Daftar GET /api/notes tidak menampilkan isi catatan terkunci.
     */
    public function test_daftar_tidak_menampilkan_isi_catatan_terkunci(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        // Catatan biasa (tidak terkunci)
        $noteBiasa = Note::factory()->create([
            'user_id' => $karyawan->id,
            'judul' => 'Catatan Terbuka',
            'isi' => 'Isi catatan terbuka terlihat',
            'is_pin_locked' => false,
        ]);

        // Catatan terkunci
        $noteKunci = Note::factory()->locked('1234')->create([
            'user_id' => $karyawan->id,
            'judul' => 'Catatan Rahasia',
            'isi' => 'Isi rahasia tidak boleh muncul di daftar',
        ]);

        $response = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/notes');

        $response->assertStatus(200)
            ->assertJsonCount(2, 'data');

        $data = $response->json('data');

        // Temukan catatan biasa
        $itemBiasa = collect($data)->firstWhere('id', $noteBiasa->id);
        $this->assertArrayHasKey('isi', $itemBiasa);
        $this->assertEquals('Isi catatan terbuka terlihat', $itemBiasa['isi']);

        // Temukan catatan terkunci
        $itemKunci = collect($data)->firstWhere('id', $noteKunci->id);
        $this->assertArrayNotHasKey('isi', $itemKunci);
        $this->assertEquals('Catatan Rahasia', $itemKunci['judul']);
        $this->assertTrue($itemKunci['is_pin_locked']);
    }

    /**
     * Tambahan: Pencarian q pada catatan terkunci hanya mencocokkan judul, tidak isi.
     */
    public function test_pencarian_tidak_mencocokkan_isi_catatan_terkunci(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        // Catatan terkunci: judul tidak ada kata "brankas", tapi isinya ada kata "brankas"
        Note::factory()->locked('1234')->create([
            'user_id' => $karyawan->id,
            'judul' => 'Rekapitulasi Shift Malam',
            'isi' => 'Uang tunai disimpan di brankas utama.',
        ]);

        // Catatan biasa: judul tidak ada kata "brankas", tapi isinya ada kata "brankas"
        $noteBiasa = Note::factory()->create([
            'user_id' => $karyawan->id,
            'judul' => 'Laporan Operasional Biasa',
            'isi' => 'Kunci brankas cadangan disimpan di laci.',
            'is_pin_locked' => false,
        ]);

        // Cari kata 'brankas'
        $response = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/notes?q=brankas');

        $response->assertStatus(200)
            ->assertJsonPath('total', 1)
            ->assertJsonPath('data.0.id', $noteBiasa->id);

        // Cari kata 'Shift' (ada di judul catatan terkunci)
        $responseJudul = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/notes?q=Shift');

        $responseJudul->assertStatus(200)
            ->assertJsonPath('total', 1)
            ->assertJsonPath('data.0.judul', 'Rekapitulasi Shift Malam');
    }

    /**
     * Tambahan: pin_hash tidak pernah ada di seluruh response.
     */
    public function test_pin_hash_tidak_ada_di_response(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        $note = Note::factory()->locked('1234')->create(['user_id' => $karyawan->id]);

        // 1. Pada response verifikasi PIN
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/verify-pin', ['pin' => '1234'])
            ->assertStatus(200)
            ->assertJsonMissing(['pin_hash']);

        // 2. Pada response detail catatan
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/notes/' . $note->id)
            ->assertStatus(200)
            ->assertJsonMissing(['pin_hash']);

        // 3. Pada response daftar catatan
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/notes')
            ->assertStatus(200)
            ->assertJsonMissing(['pin_hash']);
    }

    /**
     * Pengujian Menonaktifkan PIN:
     * Pemilik dapat menonaktifkan PIN dengan memverifikasi PIN saat ini.
     * PIN salah ditolak 422, PIN benar menonaktifkan kunci (is_pin_locked = false, pin_hash = null).
     */
    public function test_pemilik_dapat_menonaktifkan_pin_dengan_verifikasi_pin_benar(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        $note = Note::factory()->locked('1234')->create(['user_id' => $karyawan->id]);

        // 1. PIN salah -> 422 dan catatan tetap terkunci
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->deleteJson('/api/notes/' . $note->id . '/pin', ['pin' => '9999'])
            ->assertStatus(422)
            ->assertJsonPath('remaining_attempts', 2);

        $note->refresh();
        $this->assertTrue($note->is_pin_locked);

        // 2. PIN benar -> 200, is_pin_locked = false, pin_hash = null
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->deleteJson('/api/notes/' . $note->id . '/pin', ['pin' => '1234'])
            ->assertStatus(200)
            ->assertJsonPath('message', 'PIN catatan berhasil dinonaktifkan.')
            ->assertJsonPath('note.is_pin_locked', false)
            ->assertJsonMissing(['pin_hash']);

        $note->refresh();
        $this->assertFalse($note->is_pin_locked);
        $this->assertNull($note->pin_hash);
    }

    /**
     * Pengujian Keamanan ABAC & Rate Limit saat Menonaktifkan PIN:
     * - Karyawan lain dan Admin Manager ditolak 403.
     * - 3 kali salah PIN mengunci verifikasi selama 5 menit (429).
     */
    public function test_keamanan_abac_dan_rate_limit_saat_menonaktifkan_pin(): void
    {
        $karyawanA = User::factory()->karyawan()->create();
        $karyawanB = User::factory()->karyawan()->create();
        $admin = User::factory()->admin()->create();

        $tokenA = $karyawanA->createToken('auth_token')->plainTextToken;
        $tokenB = $karyawanB->createToken('auth_token')->plainTextToken;
        $tokenAdmin = $admin->createToken('auth_token')->plainTextToken;

        $note = Note::factory()->locked('1234')->create(['user_id' => $karyawanA->id]);

        // 1. Karyawan B mencoba menonaktifkan PIN milik Karyawan A -> 403
        $this->withHeader('Authorization', 'Bearer ' . $tokenB)
            ->deleteJson('/api/notes/' . $note->id . '/pin', ['pin' => '1234'])
            ->assertStatus(403);

        // 2. Admin mencoba menonaktifkan PIN milik Karyawan A -> 403
        $this->app['auth']->forgetGuards();
        $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->deleteJson('/api/notes/' . $note->id . '/pin', ['pin' => '1234'])
            ->assertStatus(403);

        // 3. Pemilik salah memasukkan PIN 3 kali -> kesalahan ke-3 mengembalikan 429
        $this->app['auth']->forgetGuards();
        $this->withHeader('Authorization', 'Bearer ' . $tokenA)
            ->deleteJson('/api/notes/' . $note->id . '/pin', ['pin' => '0000'])
            ->assertStatus(422);

        $this->withHeader('Authorization', 'Bearer ' . $tokenA)
            ->deleteJson('/api/notes/' . $note->id . '/pin', ['pin' => '0000'])
            ->assertStatus(422);

        $this->withHeader('Authorization', 'Bearer ' . $tokenA)
            ->deleteJson('/api/notes/' . $note->id . '/pin', ['pin' => '0000'])
            ->assertStatus(429);

        $note->refresh();
        $this->assertTrue($note->is_pin_locked);
    }
}
