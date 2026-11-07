<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class AuthAndProfileTest extends TestCase
{
    use RefreshDatabase;

    /**
     * Skenario 1: Registrasi valid: akun dibuat dengan role karyawan.
     */
    public function test_skenario_1_registrasi_valid_menghasilkan_role_karyawan(): void
    {
        $payload = [
            'username' => 'ahmad_kasir',
            'nama_lengkap' => 'Ahmad Dahlan',
            'jenis_kelamin' => 'Laki-laki',
            'kota_asal' => 'Yogyakarta',
            'nomor_hp' => '081234567899',
            'email' => 'ahmad@spbu.com',
            'password' => 'rahasia123',
        ];

        $response = $this->postJson('/api/register', $payload);

        $response->assertStatus(201)
            ->assertJsonStructure([
                'message',
                'token',
                'token_type',
                'user' => [
                    'id',
                    'username',
                    'nama_lengkap',
                    'jenis_kelamin',
                    'kota_asal',
                    'nomor_hp',
                    'email',
                    'role',
                    'created_at',
                    'updated_at',
                ],
            ])
            ->assertJsonPath('user.role', 'karyawan')
            ->assertJsonMissing(['password']);

        // Verifikasi database: role karyawan dan password berupa hash bcrypt
        $this->assertDatabaseHas('users', [
            'username' => 'ahmad_kasir',
            'email' => 'ahmad@spbu.com',
            'role' => 'karyawan',
        ]);

        $user = User::where('username', 'ahmad_kasir')->first();
        $this->assertNotNull($user);
        $this->assertStringStartsWith('$2y$', $user->password);
        $this->assertTrue(Hash::check('rahasia123', $user->password));
    }

    /**
     * Skenario 2: Registrasi dengan role=admin_manager di request: role tetap dipaksa karyawan.
     */
    public function test_skenario_2_registrasi_dengan_role_admin_manager_tetap_menjadi_karyawan(): void
    {
        $payload = [
            'username' => 'hacker_admin',
            'nama_lengkap' => 'Percobaan Hacker',
            'jenis_kelamin' => 'Laki-laki',
            'kota_asal' => 'Jakarta',
            'nomor_hp' => '089999999999',
            'email' => 'hacker@spbu.com',
            'password' => 'hacked123',
            'role' => 'admin_manager', // Percobaan eskalasi hak akses
        ];

        $response = $this->postJson('/api/register', $payload);

        $response->assertStatus(201)
            ->assertJsonPath('user.role', 'karyawan');

        $this->assertDatabaseHas('users', [
            'username' => 'hacker_admin',
            'role' => 'karyawan',
        ]);

        $this->assertDatabaseMissing('users', [
            'username' => 'hacker_admin',
            'role' => 'admin_manager',
        ]);
    }

    /**
     * Skenario 3: Login valid: berhasil via email maupun username, mengembalikan token.
     */
    public function test_skenario_3_login_valid_dengan_email_dan_username_berhasil(): void
    {
        $user = User::factory()->create([
            'username' => 'budi_spbu',
            'email' => 'budi.spbu@gmail.com',
            'password' => Hash::make('password123'),
        ]);

        // 3a. Login via Email
        $responseEmail = $this->postJson('/api/login', [
            'email' => 'budi.spbu@gmail.com',
            'password' => 'password123',
        ]);

        $responseEmail->assertStatus(200)
            ->assertJsonStructure(['message', 'token', 'token_type', 'user'])
            ->assertJsonPath('user.email', 'budi.spbu@gmail.com')
            ->assertJsonMissing(['password']);

        // 3b. Login via Username
        $responseUsername = $this->postJson('/api/login', [
            'username' => 'budi_spbu',
            'password' => 'password123',
        ]);

        $responseUsername->assertStatus(200)
            ->assertJsonStructure(['message', 'token', 'token_type', 'user'])
            ->assertJsonPath('user.username', 'budi_spbu')
            ->assertJsonMissing(['password']);
    }

    /**
     * Skenario 4: Login tidak valid: ditolak dengan pesan kesalahan generik.
     */
    public function test_skenario_4_login_tidak_valid_ditolak_dengan_pesan_generik(): void
    {
        User::factory()->create([
            'username' => 'operator1',
            'email' => 'operator1@spbu.com',
            'password' => Hash::make('benar123'),
        ]);

        // 4a. Password salah
        $responseWrongPassword = $this->postJson('/api/login', [
            'email' => 'operator1@spbu.com',
            'password' => 'salah123',
        ]);

        $responseWrongPassword->assertStatus(401)
            ->assertJson([
                'message' => 'Kredensial yang diberikan tidak cocok dengan data kami.',
            ]);

        // 4b. Akun tidak terdaftar (pesan harus sama generiknya)
        $responseUserNotFound = $this->postJson('/api/login', [
            'email' => 'tidakada@spbu.com',
            'password' => 'apapun123',
        ]);

        $responseUserNotFound->assertStatus(401)
            ->assertJson([
                'message' => 'Kredensial yang diberikan tidak cocok dengan data kami.',
            ]);
    }

    /**
     * Skenario 5: Ubah profil lalu logout: profil terbarui, sesi berakhir.
     */
    public function test_skenario_5_ubah_profil_lalu_logout(): void
    {
        $user = User::factory()->karyawan()->create([
            'username' => 'siti_awal',
            'nama_lengkap' => 'Siti Awal',
            'kota_asal' => 'Surabaya',
        ]);

        $token = $user->createToken('auth_token')->plainTextToken;

        // 5a. Lihat profil sendiri
        $responseShow = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/profile');

        $responseShow->assertStatus(200)
            ->assertJsonPath('user.nama_lengkap', 'Siti Awal')
            ->assertJsonMissing(['password']);

        // 5b. Ubah profil sendiri & coba ubah role menjadi admin_manager
        $responseUpdate = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->putJson('/api/profile', [
                'nama_lengkap' => 'Siti Rahmawati',
                'kota_asal' => 'Malang',
                'role' => 'admin_manager', // Harus diabaikan oleh server
            ]);

        $responseUpdate->assertStatus(200)
            ->assertJsonPath('user.nama_lengkap', 'Siti Rahmawati')
            ->assertJsonPath('user.kota_asal', 'Malang')
            ->assertJsonPath('user.role', 'karyawan')
            ->assertJsonMissing(['password']);

        // Pastikan role di database tetap karyawan
        $this->assertDatabaseHas('users', [
            'id' => $user->id,
            'nama_lengkap' => 'Siti Rahmawati',
            'kota_asal' => 'Malang',
            'role' => 'karyawan',
        ]);

        // 5c. Logout (mencabut sesi token)
        $responseLogout = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/logout');

        $responseLogout->assertStatus(200)
            ->assertJson([
                'message' => 'Berhasil logout.',
            ]);

        // Verifikasi token telah terhapus dari basis data
        $this->assertDatabaseMissing('personal_access_tokens', [
            'tokenable_id' => $user->id,
        ]);

        // Reset state guard in-memory pada siklus pengujian test runner
        $this->app['auth']->forgetGuards();

        // 5d. Sesi berakhir: akses profil dengan token yang sudah dicabut harus ditolak
        $responseAfterLogout = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/profile');

        $responseAfterLogout->assertStatus(401);
    }

    /**
     * Skenario 20: Akses endpoint terproteksi tanpa login: ditolak, minta autentikasi.
     * Sesuai instruksi: diuji pada endpoint profil yang terproteksi.
     */
    public function test_skenario_20_akses_endpoint_tanpa_login_ditolak(): void
    {
        // GET /api/profile tanpa header Authorization
        $responseGet = $this->getJson('/api/profile');
        $responseGet->assertStatus(401);

        // PUT /api/profile tanpa header Authorization
        $responsePut = $this->putJson('/api/profile', [
            'nama_lengkap' => 'Orang Asing',
        ]);
        $responsePut->assertStatus(401);

        // POST /api/logout tanpa header Authorization
        $responseLogout = $this->postJson('/api/logout');
        $responseLogout->assertStatus(401);
    }
}
