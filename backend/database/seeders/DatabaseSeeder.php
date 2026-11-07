<?php

namespace Database\Seeders;

use App\Models\Attachment;
use App\Models\Note;
use App\Models\User;
use Illuminate\Database\Console\Seeds\WithoutModelEvents;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;

class DatabaseSeeder extends Seeder
{
    use WithoutModelEvents;

    /**
     * Seed the application's database.
     */
    public function run(): void
    {
        // 1. Akun admin_manager (dibuat via seeder sesuai aturan SPEC bagian 3)
        $admin = User::firstOrCreate(
            ['username' => 'admin'],
            [
                'nama_lengkap' => 'Manager SPBU XYZ',
                'jenis_kelamin' => 'Laki-laki',
                'kota_asal' => 'Jakarta',
                'nomor_hp' => '081234567890',
                'email' => 'admin@spbu.com',
                'role' => 'admin_manager',
                'password' => Hash::make('password'),
            ]
        );

        // 2. Akun karyawan contoh 1
        $karyawan1 = User::firstOrCreate(
            ['username' => 'budi'],
            [
                'nama_lengkap' => 'Budi Santoso',
                'jenis_kelamin' => 'Laki-laki',
                'kota_asal' => 'Bandung',
                'nomor_hp' => '081234567891',
                'email' => 'budi@spbu.com',
                'role' => 'karyawan',
                'password' => Hash::make('password'),
            ]
        );

        // 3. Akun karyawan contoh 2
        $karyawan2 = User::firstOrCreate(
            ['username' => 'siti'],
            [
                'nama_lengkap' => 'Siti Rahma',
                'jenis_kelamin' => 'Perempuan',
                'kota_asal' => 'Surabaya',
                'nomor_hp' => '081234567892',
                'email' => 'siti@spbu.com',
                'role' => 'karyawan',
                'password' => Hash::make('password'),
            ]
        );

        // Catatan contoh untuk karyawan1 (catatan biasa + lampiran)
        $note1 = Note::firstOrCreate(
            ['judul' => 'Pemeriksaan Tangki Pendam Shift Pagi', 'user_id' => $karyawan1->id],
            [
                'isi' => 'Pemeriksaan level volume tangki pendam Pertalite dan Pertamax pada pukul 06.30 WIB. Kondisi segel aman, kadar air nihil (uji pasta air negatif).',
                'is_pin_locked' => false,
                'pin_hash' => null,
            ]
        );

        Attachment::firstOrCreate(
            ['path_file' => 'attachments/sample_tangki_pagi.jpg', 'note_id' => $note1->id],
            [
                'nama_file' => 'foto_cek_tangki.jpg',
                'jenis_file' => 'foto',
                'mime_type' => 'image/jpeg',
                'ukuran_file' => 345120,
            ]
        );

        // Catatan contoh terkunci PIN untuk karyawan1 (PIN: 1234)
        $noteLocked = Note::firstOrCreate(
            ['judul' => 'Rekap Setoran Kasir Shift Malam', 'user_id' => $karyawan1->id],
            [
                'isi' => 'Total uang tunai setoran shift 3 tanggal 02 Juni 2026 sebesar Rp 14.500.000 telah dimasukkan ke brankas utama.',
                'is_pin_locked' => true,
                'pin_hash' => Hash::make('1234'),
            ]
        );

        // Catatan contoh untuk karyawan2
        Note::firstOrCreate(
            ['judul' => 'Pembersihan Area Dispenser Pulau 2', 'user_id' => $karyawan2->id],
            [
                'isi' => 'Pelaksanaan SOP kebersihan pulau pompa 2 dan pengecekan tera nozzle dispenser solar telah selesai dikerjakan.',
                'is_pin_locked' => false,
                'pin_hash' => null,
            ]
        );
    }
}
