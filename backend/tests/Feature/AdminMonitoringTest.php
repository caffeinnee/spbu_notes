<?php

namespace Tests\Feature;

use App\Models\Attachment;
use App\Models\Note;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class AdminMonitoringTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('local');
    }

    /**
     * Skenario 16: Monitoring admin: lihat, cari (kata kunci & identitas pembuat), detail, unduh lampiran karyawan.
     */
    public function test_skenario_16_monitoring_admin_lihat_cari_detail_unduh_lampiran_karyawan(): void
    {
        $admin = User::factory()->admin()->create();
        $tokenAdmin = $admin->createToken('auth_token')->plainTextToken;

        $karyawanA = User::factory()->karyawan()->create([
            'email' => 'budi_ops@spbu.com',
            'nama_lengkap' => 'Budi Santoso',
        ]);
        $noteA = Note::factory()->create([
            'user_id' => $karyawanA->id,
            'judul' => 'Penerimaan Tangki Pertamax',
            'isi' => 'Volume 16000 liter Pertamax telah dibongkar jam 09.00.',
        ]);

        $attachmentA = Attachment::factory()->create([
            'note_id' => $noteA->id,
            'nama_file' => 'surat_jalan.pdf',
            'path_file' => 'attachments/surat_jalan.pdf',
        ]);
        Storage::disk('local')->put('attachments/surat_jalan.pdf', 'dokumen surat jalan');

        $karyawanB = User::factory()->karyawan()->create([
            'email' => 'siti_kasir@spbu.com',
            'nama_lengkap' => 'Siti Rahma',
        ]);
        $noteB = Note::factory()->create([
            'user_id' => $karyawanB->id,
            'judul' => 'Laporan Rekap Solar',
            'isi' => 'Uang tunai shift 1 solar telah diserahkan.',
        ]);

        // 16a. Admin melihat daftar monitoring
        $responseList = $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->getJson('/api/monitoring/notes');

        $responseList->assertStatus(200)
            ->assertJsonPath('total', 2);

        // 16b. Admin mencari berdasarkan kata kunci isi/judul (?q=Pertamax)
        $responseSearchKeyword = $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->getJson('/api/monitoring/notes?q=Pertamax');

        $responseSearchKeyword->assertStatus(200)
            ->assertJsonPath('total', 1)
            ->assertJsonPath('data.0.id', $noteA->id);

        // 16c. Admin mencari berdasarkan identitas pembuat (email: siti_kasir@spbu.com)
        $responseSearchEmail = $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->getJson('/api/monitoring/notes?q=siti_kasir@spbu.com');

        $responseSearchEmail->assertStatus(200)
            ->assertJsonPath('total', 1)
            ->assertJsonPath('data.0.id', $noteB->id);

        // 16d. Admin mencari berdasarkan identitas pembuat (nama_lengkap: Budi)
        $responseSearchNama = $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->getJson('/api/monitoring/notes?q=Budi');

        $responseSearchNama->assertStatus(200)
            ->assertJsonPath('total', 1)
            ->assertJsonPath('data.0.id', $noteA->id);

        // 16e. Admin membuka detail catatan karyawan
        $responseDetail = $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->getJson('/api/monitoring/notes/' . $noteA->id);

        $responseDetail->assertStatus(200)
            ->assertJsonPath('note.id', $noteA->id)
            ->assertJsonPath('note.user.email', 'budi_ops@spbu.com')
            ->assertJsonMissing(['note.user.username']);

        // 16f. Admin melihat daftar lampiran karyawan
        $responseAttachments = $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->getJson('/api/monitoring/notes/' . $noteA->id . '/attachments');

        $responseAttachments->assertStatus(200)
            ->assertJsonCount(1, 'attachments')
            ->assertJsonPath('attachments.0.nama_file', 'surat_jalan.pdf');

        // 16g. Admin mengunduh lampiran karyawan
        $responseDownload = $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->get('/api/monitoring/attachments/' . $attachmentA->id . '/download');

        $responseDownload->assertStatus(200);
        $this->assertTrue($responseDownload->headers->contains('content-disposition', 'attachment; filename=surat_jalan.pdf'));
    }

    /**
     * Skenario 17: Admin buka catatan karyawan yang terkunci PIN lewat Monitoring: boleh lihat dan unduh tanpa PIN.
     */
    public function test_skenario_17_admin_buka_catatan_karyawan_terkunci_pin_dan_lampirannya_tanpa_pin(): void
    {
        $admin = User::factory()->admin()->create();
        $tokenAdmin = $admin->createToken('auth_token')->plainTextToken;

        $karyawan = User::factory()->karyawan()->create(['email' => 'operator_malam@spbu.com']);
        $noteLocked = Note::factory()->locked('8888')->create([
            'user_id' => $karyawan->id,
            'judul' => 'Setoran Akhir Shift 3 Brankas',
            'isi' => 'Total uang tunai di brankas Rp 25.000.000',
        ]);

        $attachment = Attachment::factory()->create([
            'note_id' => $noteLocked->id,
            'nama_file' => 'struk_setoran.jpg',
            'path_file' => 'attachments/struk_setoran.jpg',
        ]);
        Storage::disk('local')->put('attachments/struk_setoran.jpg', 'gambar struk');

        // 17a. Admin melihat detail catatan terkunci TANPA PIN -> 200 OK
        $responseShow = $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->getJson('/api/monitoring/notes/' . $noteLocked->id);

        $responseShow->assertStatus(200)
            ->assertJsonPath('note.isi', 'Total uang tunai di brankas Rp 25.000.000')
            ->assertJsonPath('note.is_pin_locked', true)
            ->assertJsonMissing(['pin_hash']);

        // 17b. Admin melihat daftar lampiran catatan terkunci TANPA PIN -> 200 OK
        $responseAttachments = $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->getJson('/api/monitoring/notes/' . $noteLocked->id . '/attachments');

        $responseAttachments->assertStatus(200)
            ->assertJsonCount(1, 'attachments');

        // 17c. Admin mengunduh lampiran catatan terkunci TANPA PIN -> 200 OK
        $responseDownload = $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->get('/api/monitoring/attachments/' . $attachment->id . '/download');

        $responseDownload->assertStatus(200);
    }

    /**
     * Skenario 18 Diulang: Admin ubah/hapus catatan karyawan lewat endpoint biasa tetap 403,
     * dan route monitoring tidak menerima method selain GET (status 405 Method Not Allowed).
     */
    public function test_skenario_18_diulang_admin_tolak_ubah_hapus_dan_monitoring_tolak_non_get_405(): void
    {
        $admin = User::factory()->admin()->create();
        $tokenAdmin = $admin->createToken('auth_token')->plainTextToken;

        $karyawan = User::factory()->karyawan()->create();
        $note = Note::factory()->create(['user_id' => $karyawan->id]);

        // 1. Endpoint reguler tetap menolak admin (403)
        $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->putJson('/api/notes/' . $note->id, ['judul' => 'Admin Ubah'])
            ->assertStatus(403);

        $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->deleteJson('/api/notes/' . $note->id)
            ->assertStatus(403);

        // 2. Route monitoring menolak POST, PUT, PATCH, DELETE dengan status 405
        $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->postJson('/api/monitoring/notes', ['judul' => 'Coba Post'])
            ->assertStatus(405);

        $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->putJson('/api/monitoring/notes/' . $note->id, ['judul' => 'Coba Put'])
            ->assertStatus(405);

        $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->patchJson('/api/monitoring/notes/' . $note->id, ['judul' => 'Coba Patch'])
            ->assertStatus(405);

        $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->deleteJson('/api/monitoring/notes/' . $note->id)
            ->assertStatus(405);
    }

    /**
     * Karyawan ke keempat endpoint monitoring ditolak 403 Forbidden.
     */
    public function test_karyawan_ke_keempat_endpoint_monitoring_ditolak_403(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $tokenKaryawan = $karyawan->createToken('auth_token')->plainTextToken;

        $otherKaryawan = User::factory()->karyawan()->create();
        $note = Note::factory()->create(['user_id' => $otherKaryawan->id]);
        $attachment = Attachment::factory()->create(['note_id' => $note->id]);

        // 1. GET /api/monitoring/notes
        $this->withHeader('Authorization', 'Bearer ' . $tokenKaryawan)
            ->getJson('/api/monitoring/notes')
            ->assertStatus(403);

        // 2. GET /api/monitoring/notes/{note}
        $this->withHeader('Authorization', 'Bearer ' . $tokenKaryawan)
            ->getJson('/api/monitoring/notes/' . $note->id)
            ->assertStatus(403);

        // 3. GET /api/monitoring/notes/{note}/attachments
        $this->withHeader('Authorization', 'Bearer ' . $tokenKaryawan)
            ->getJson('/api/monitoring/notes/' . $note->id . '/attachments')
            ->assertStatus(403);

        // 4. GET /api/monitoring/attachments/{attachment}/download
        $this->withHeader('Authorization', 'Bearer ' . $tokenKaryawan)
            ->get('/api/monitoring/attachments/' . $attachment->id . '/download')
            ->assertStatus(403);
    }

    /**
     * Tanpa login ke keempat endpoint monitoring ditolak 401 Unauthorized.
     */
    public function test_tanpa_login_ke_keempat_endpoint_monitoring_ditolak_401(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $note = Note::factory()->create(['user_id' => $karyawan->id]);
        $attachment = Attachment::factory()->create(['note_id' => $note->id]);

        $this->getJson('/api/monitoring/notes')->assertStatus(401);
        $this->getJson('/api/monitoring/notes/' . $note->id)->assertStatus(401);
        $this->getJson('/api/monitoring/notes/' . $note->id . '/attachments')->assertStatus(401);
        $this->get('/api/monitoring/attachments/' . $attachment->id . '/download')->assertStatus(401);
    }

    /**
     * Daftar monitoring tidak memuat catatan milik admin sendiri.
     */
    public function test_daftar_monitoring_tidak_memuat_catatan_milik_admin_sendiri(): void
    {
        $admin = User::factory()->admin()->create();
        $tokenAdmin = $admin->createToken('auth_token')->plainTextToken;

        // Catatan milik admin sendiri
        $noteAdmin = Note::factory()->create([
            'user_id' => $admin->id,
            'judul' => 'Catatan Internal Manajer SPBU',
        ]);

        // Catatan milik karyawan
        $karyawan = User::factory()->karyawan()->create();
        $noteKaryawan = Note::factory()->create([
            'user_id' => $karyawan->id,
            'judul' => 'Catatan Operasional Pompa Solar',
        ]);

        $response = $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->getJson('/api/monitoring/notes');

        $response->assertStatus(200)
            ->assertJsonPath('total', 1)
            ->assertJsonPath('data.0.id', $noteKaryawan->id);

        $noteIds = collect($response->json('data'))->pluck('id')->all();
        $this->assertNotContains($noteAdmin->id, $noteIds);
    }

    /**
     * Catatan milik admin lain ditolak 403 di detail monitoring.
     */
    public function test_catatan_milik_admin_lain_ditolak_403_di_detail(): void
    {
        $admin1 = User::factory()->admin()->create();
        $tokenAdmin1 = $admin1->createToken('auth_token')->plainTextToken;

        $admin2 = User::factory()->admin()->create();
        $noteAdmin2 = Note::factory()->create([
            'user_id' => $admin2->id,
            'judul' => 'Catatan Manajer Lain',
        ]);

        // Admin 1 mencoba membuka detail catatan milik Admin 2 di monitoring -> 403
        $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin1)
            ->getJson('/api/monitoring/notes/' . $noteAdmin2->id)
            ->assertStatus(403);
    }

    /**
     * Lampiran dari catatan lain lewat URL yang tidak cocok ditolak 404 Not Found.
     */
    public function test_lampiran_dari_catatan_lain_lewat_url_tidak_cocok_ditolak_404(): void
    {
        $admin = User::factory()->admin()->create();
        $tokenAdmin = $admin->createToken('auth_token')->plainTextToken;

        $karyawanA = User::factory()->karyawan()->create();
        $noteA = Note::factory()->create(['user_id' => $karyawanA->id]);
        $attachmentA = Attachment::factory()->create(['note_id' => $noteA->id]);

        $karyawanB = User::factory()->karyawan()->create();
        $noteB = Note::factory()->create(['user_id' => $karyawanB->id]);
        $attachmentB = Attachment::factory()->create(['note_id' => $noteB->id]);

        // Coba unduh attachmentB tetapi dengan URL path noteA -> harus 404
        $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->get('/api/monitoring/notes/' . $noteA->id . '/attachments/' . $attachmentB->id . '/download')
            ->assertStatus(404);
    }

    /**
     * pin_hash serta data sensitif pembuat tidak ada di response monitoring.
     */
    public function test_pin_hash_serta_data_pribadi_pembuat_tidak_ada_di_response(): void
    {
        $admin = User::factory()->admin()->create();
        $tokenAdmin = $admin->createToken('auth_token')->plainTextToken;

        $karyawan = User::factory()->karyawan()->create([
            'nama_lengkap' => 'Andi Wijaya',
            'email' => 'andi.private@spbu.com',
            'nomor_hp' => '081299998888',
            'kota_asal' => 'Semarang',
            'jenis_kelamin' => 'Laki-laki',
        ]);

        $note = Note::factory()->locked('4321')->create([
            'user_id' => $karyawan->id,
            'judul' => 'Laporan Akhir',
            'isi' => 'Semua aman',
        ]);

        // 1. Pada index monitoring
        $responseIndex = $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->getJson('/api/monitoring/notes');

        $responseIndex->assertStatus(200)
            ->assertJsonPath('data.0.user.email', 'andi.private@spbu.com')
            ->assertJsonPath('data.0.user.nama_lengkap', 'Andi Wijaya')
            ->assertJsonMissing(['pin_hash', 'username', 'nomor_hp', 'password', 'kota_asal', 'jenis_kelamin']);

        // 2. Pada show monitoring
        $responseShow = $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->getJson('/api/monitoring/notes/' . $note->id);

        $responseShow->assertStatus(200)
            ->assertJsonPath('note.user.email', 'andi.private@spbu.com')
            ->assertJsonPath('note.user.nama_lengkap', 'Andi Wijaya')
            ->assertJsonMissing(['pin_hash', 'username', 'nomor_hp', 'password', 'kota_asal', 'jenis_kelamin']);
    }
}
