<?php

namespace Tests\Feature;

use App\Models\Attachment;
use App\Models\Note;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class AttachmentAndAbacTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('local');
    }

    /**
     * Skenario 9: Unggah dan unduh lampiran pada catatan milik sendiri berhasil.
     */
    public function test_skenario_9_unggah_dan_unduh_lampiran_milik_sendiri_berhasil(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        $note = Note::factory()->create([
            'user_id' => $karyawan->id,
            'judul' => 'Pengecekan Dispenser',
        ]);

        // 9a. Unggah Foto (jpg)
        $foto = UploadedFile::fake()->image('bukti_dispenser.jpg', 640, 480);

        $responseFoto = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/attachments', [
                'file' => $foto,
            ]);

        $responseFoto->assertStatus(201)
            ->assertJsonStructure([
                'message',
                'attachment' => [
                    'id',
                    'note_id',
                    'nama_file',
                    'jenis_file',
                    'mime_type',
                    'ukuran_file',
                    'created_at',
                    'updated_at',
                ],
            ])
            ->assertJsonPath('attachment.nama_file', 'bukti_dispenser.jpg')
            ->assertJsonPath('attachment.jenis_file', 'foto')
            ->assertJsonMissing(['path_file']);

        $attachmentId = $responseFoto->json('attachment.id');
        $attachment = Attachment::find($attachmentId);
        $this->assertNotNull($attachment);

        // Pastikan nama file di storage acak (bukan nama asli) dan berada di disk privat
        $this->assertNotEquals('bukti_dispenser.jpg', $attachment->path_file);
        Storage::disk('local')->assertExists($attachment->path_file);

        // 9b. Unggah Dokumen (pdf)
        $pdf = UploadedFile::fake()->create('laporan_shift.pdf', 300, 'application/pdf');

        $responsePdf = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/attachments', [
                'file' => $pdf,
            ]);

        $responsePdf->assertStatus(201)
            ->assertJsonPath('attachment.nama_file', 'laporan_shift.pdf')
            ->assertJsonPath('attachment.jenis_file', 'dokumen')
            ->assertJsonMissing(['path_file']);

        // 9c. Lihat daftar lampiran catatan sendiri
        $responseIndex = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/notes/' . $note->id . '/attachments');

        $responseIndex->assertStatus(200)
            ->assertJsonCount(2, 'attachments')
            ->assertJsonMissing(['path_file']);

        // 9d. Unduh lampiran milik sendiri
        $responseDownload = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->get('/api/attachments/' . $attachment->id . '/download');

        $responseDownload->assertStatus(200);
        $this->assertTrue($responseDownload->headers->contains('content-disposition', 'attachment; filename=bukti_dispenser.jpg'));
    }

    /**
     * Skenario 19 bagian lampiran: Karyawan lain ditolak 403 untuk daftar, unggah, dan unduh.
     */
    public function test_skenario_19_karyawan_lain_ditolak_403_untuk_lampiran(): void
    {
        $karyawanA = User::factory()->karyawan()->create();
        $noteA = Note::factory()->create(['user_id' => $karyawanA->id]);

        $attachmentA = Attachment::factory()->create([
            'note_id' => $noteA->id,
            'nama_file' => 'rahasia_a.pdf',
            'path_file' => 'attachments/rahasia_a.pdf',
        ]);
        Storage::disk('local')->put('attachments/rahasia_a.pdf', 'konten rahasia');

        $karyawanB = User::factory()->karyawan()->create();
        $tokenB = $karyawanB->createToken('auth_token')->plainTextToken;

        // 1. Karyawan B melihat daftar lampiran Karyawan A -> 403
        $this->withHeader('Authorization', 'Bearer ' . $tokenB)
            ->getJson('/api/notes/' . $noteA->id . '/attachments')
            ->assertStatus(403);

        // 2. Karyawan B mengunggah lampiran ke catatan Karyawan A -> 403
        $file = UploadedFile::fake()->image('injeksi.jpg');
        $this->withHeader('Authorization', 'Bearer ' . $tokenB)
            ->postJson('/api/notes/' . $noteA->id . '/attachments', ['file' => $file])
            ->assertStatus(403);

        // 3. Karyawan B mengunduh lampiran Karyawan A -> 403
        $this->withHeader('Authorization', 'Bearer ' . $tokenB)
            ->get('/api/attachments/' . $attachmentA->id . '/download')
            ->assertStatus(403);
    }

    /**
     * Admin ditolak 403 untuk unggah dan unduh lampiran karyawan pada endpoint reguler ini.
     * (Tabel ABAC Baris 8 & 10: admin dilarang upload ke catatan karyawan, dan unduh hanya lewat menu Monitoring).
     */
    public function test_admin_ditolak_403_unggah_dan_unduh_lampiran_karyawan(): void
    {
        $admin = User::factory()->admin()->create();
        $tokenAdmin = $admin->createToken('auth_token')->plainTextToken;

        $karyawan = User::factory()->karyawan()->create();
        $noteKaryawan = Note::factory()->create(['user_id' => $karyawan->id]);

        $attachment = Attachment::factory()->create([
            'note_id' => $noteKaryawan->id,
            'nama_file' => 'laporan_karyawan.pdf',
            'path_file' => 'attachments/laporan_karyawan.pdf',
        ]);
        Storage::disk('local')->put('attachments/laporan_karyawan.pdf', 'konten');

        // Admin dilarang unggah lampiran ke catatan karyawan (Baris 10 ABAC) -> 403
        $file = UploadedFile::fake()->image('foto_admin.jpg');
        $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->postJson('/api/notes/' . $noteKaryawan->id . '/attachments', ['file' => $file])
            ->assertStatus(403);

        // Admin dilarang unduh lewat endpoint reguler ini (Baris 8 ABAC) -> 403
        $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->get('/api/attachments/' . $attachment->id . '/download')
            ->assertStatus(403);

        // Admin dilarang lihat daftar lampiran lewat endpoint reguler ini -> 403
        $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->getJson('/api/notes/' . $noteKaryawan->id . '/attachments')
            ->assertStatus(403);
    }

    /**
     * Skenario 20: Akses ketiga endpoint lampiran tanpa autentikasi ditolak (401).
     */
    public function test_skenario_20_akses_endpoint_lampiran_tanpa_login_ditolak_401(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $note = Note::factory()->create(['user_id' => $karyawan->id]);
        $attachment = Attachment::factory()->create(['note_id' => $note->id]);

        // GET /api/notes/{note}/attachments
        $this->getJson('/api/notes/' . $note->id . '/attachments')->assertStatus(401);

        // POST /api/notes/{note}/attachments
        $file = UploadedFile::fake()->image('gambar.jpg');
        $this->postJson('/api/notes/' . $note->id . '/attachments', ['file' => $file])->assertStatus(401);

        // GET /api/attachments/{attachment}/download
        $this->get('/api/attachments/' . $attachment->id . '/download')->assertStatus(401);
    }

    /**
     * Uji Validasi: File bertipe terlarang ditolak (422).
     */
    public function test_file_bertipe_terlarang_ditolak_422(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;
        $note = Note::factory()->create(['user_id' => $karyawan->id]);

        // Unggah file .exe
        $forbiddenFile = UploadedFile::fake()->create('virus.exe', 100, 'application/x-msdownload');

        $response = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/attachments', [
                'file' => $forbiddenFile,
            ]);

        $response->assertStatus(422)
            ->assertJsonValidationErrors(['file']);
    }

    /**
     * Uji Validasi: File berukuran di atas 5 MB (5120 KB) ditolak (422).
     */
    public function test_file_di_atas_5_mb_ditolak_422(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;
        $note = Note::factory()->create(['user_id' => $karyawan->id]);

        // File 6 MB (6144 KB)
        $oversizedFile = UploadedFile::fake()->create('dokumen_besar.pdf', 6144, 'application/pdf');

        $response = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/attachments', [
                'file' => $oversizedFile,
            ]);

        $response->assertStatus(422)
            ->assertJsonValidationErrors(['file']);
    }

    /**
     * Uji Keamanan: Ekstensi dipalsukan (mime type sebenarnya tidak valid) ditolak.
     */
    public function test_ekstensi_dipalsukan_ditolak_422(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;
        $note = Note::factory()->create(['user_id' => $karyawan->id]);

        // File ekstensi .jpg namun MIME type sebenarnya adalah text/plain atau application/x-php
        $spoofedFile = UploadedFile::fake()->create('malicious.jpg', 50, 'text/plain');

        $response = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/attachments', [
                'file' => $spoofedFile,
            ]);

        $response->assertStatus(422);
    }

    /**
     * Uji Privasi Data: path_file tidak pernah muncul di response API.
     */
    public function test_path_file_tidak_pernah_muncul_di_response_api(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;
        $note = Note::factory()->create(['user_id' => $karyawan->id]);

        $foto = UploadedFile::fake()->image('foto_aman.png');

        $responseStore = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/attachments', [
                'file' => $foto,
            ]);

        $responseStore->assertStatus(201)
            ->assertJsonMissing(['path_file']);

        $responseIndex = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/notes/' . $note->id . '/attachments');

        $responseIndex->assertStatus(200)
            ->assertJsonMissing(['path_file']);
    }

    /**
     * Pengujian Penghapusan Lampiran:
     * Pemilik catatan dapat menghapus lampiran tertentu, file di storage privat & baris DB terhapus,
     * sementara lampiran lain pada catatan yang sama tetap utuh.
     */
    public function test_pemilik_dapat_menghapus_lampiran_tanpa_menghapus_lampiran_lain(): void
    {
        $karyawan = User::factory()->karyawan()->create();
        $token = $karyawan->createToken('auth_token')->plainTextToken;

        $note = Note::factory()->create(['user_id' => $karyawan->id]);

        // Unggah 2 lampiran: 1 foto dan 1 dokumen
        $foto = UploadedFile::fake()->image('foto_dihapus.jpg', 400, 400);
        $pdf = UploadedFile::fake()->create('dokumen_tetap.pdf', 150, 'application/pdf');

        $resFoto = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/attachments', ['file' => $foto]);
        $resFoto->assertStatus(201);
        $fotoId = $resFoto->json('attachment.id');
        $fotoModel = Attachment::findOrFail($fotoId);

        $resPdf = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/notes/' . $note->id . '/attachments', ['file' => $pdf]);
        $resPdf->assertStatus(201);
        $pdfId = $resPdf->json('attachment.id');
        $pdfModel = Attachment::findOrFail($pdfId);

        Storage::disk('local')->assertExists($fotoModel->path_file);
        Storage::disk('local')->assertExists($pdfModel->path_file);

        // Hapus hanya lampiran foto
        $resDelete = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->deleteJson('/api/attachments/' . $fotoId);

        $resDelete->assertStatus(200)
            ->assertJsonPath('message', 'Lampiran berhasil dihapus.');

        // Pastikan file foto & record DB-nya terhapus
        Storage::disk('local')->assertMissing($fotoModel->path_file);
        $this->assertDatabaseMissing('attachments', ['id' => $fotoId]);

        // Pastikan file dokumen & record DB-nya tetap ada (tidak ikut terhapus)
        Storage::disk('local')->assertExists($pdfModel->path_file);
        $this->assertDatabaseHas('attachments', ['id' => $pdfId]);

        // Pastikan GET /api/notes/{id}/attachments hanya mengembalikan 1 lampiran tersisa
        $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/notes/' . $note->id . '/attachments')
            ->assertStatus(200)
            ->assertJsonCount(1, 'attachments')
            ->assertJsonPath('attachments.0.id', $pdfId);
    }

    /**
     * Pengujian Keamanan ABAC & PIN pada Penghapusan Lampiran:
     * - Karyawan lain dan Admin Manager ditolak 403 saat mencoba menghapus lampiran karyawan.
     * - Catatan terkunci PIN tanpa verifikasi ditolak 423; setelah verifikasi PIN berhasil dihapus.
     */
    public function test_keamanan_abac_dan_pin_saat_menghapus_lampiran(): void
    {
        $karyawanA = User::factory()->karyawan()->create();
        $karyawanB = User::factory()->karyawan()->create();
        $admin = User::factory()->admin()->create();

        $tokenA = $karyawanA->createToken('auth_token')->plainTextToken;
        $tokenB = $karyawanB->createToken('auth_token')->plainTextToken;
        $tokenAdmin = $admin->createToken('auth_token')->plainTextToken;

        $note = Note::factory()->create([
            'user_id' => $karyawanA->id,
            'is_pin_locked' => true,
            'pin_hash' => bcrypt('1234'),
        ]);

        $attachment = Attachment::factory()->create([
            'note_id' => $note->id,
            'nama_file' => 'bukti_penting.pdf',
            'path_file' => 'attachments/bukti_penting.pdf',
        ]);
        Storage::disk('local')->put('attachments/bukti_penting.pdf', 'isi penting');

        // 1. Karyawan B mencoba menghapus lampiran Karyawan A -> 403 Forbidden
        $this->withHeader('Authorization', 'Bearer ' . $tokenB)
            ->deleteJson('/api/attachments/' . $attachment->id)
            ->assertStatus(403);

        // 2. Admin Manager mencoba menghapus lampiran Karyawan A -> 403 Forbidden
        $this->app['auth']->forgetGuards();
        $this->withHeader('Authorization', 'Bearer ' . $tokenAdmin)
            ->deleteJson('/api/attachments/' . $attachment->id)
            ->assertStatus(403);

        // 3. Pemilik mencoba menghapus saat PIN belum diverifikasi -> 423 Locked
        $this->app['auth']->forgetGuards();
        $this->withHeader('Authorization', 'Bearer ' . $tokenA)
            ->deleteJson('/api/attachments/' . $attachment->id)
            ->assertStatus(423);

        Storage::disk('local')->assertExists('attachments/bukti_penting.pdf');
        $this->assertDatabaseHas('attachments', ['id' => $attachment->id]);

        // 4. Pemilik verifikasi PIN lalu hapus -> 200 OK & terhapus bersih
        $this->withHeader('Authorization', 'Bearer ' . $tokenA)
            ->postJson('/api/notes/' . $note->id . '/verify-pin', ['pin' => '1234'])
            ->assertStatus(200);

        $this->withHeader('Authorization', 'Bearer ' . $tokenA)
            ->deleteJson('/api/attachments/' . $attachment->id)
            ->assertStatus(200);

        Storage::disk('local')->assertMissing('attachments/bukti_penting.pdf');
        $this->assertDatabaseMissing('attachments', ['id' => $attachment->id]);
    }
}
