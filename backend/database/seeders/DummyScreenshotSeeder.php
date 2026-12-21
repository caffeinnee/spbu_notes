<?php

namespace Database\Seeders;

use App\Models\Note;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;

class DummyScreenshotSeeder extends Seeder
{
    /**
     * Mengisi data dummy karyawan, catatan karyawan, dan catatan admin
     * tanpa menghapus atau menimpa data yang sudah ada.
     */
    public function run(): void
    {
        $now = Carbon::now();

        // 1. Pastikan akun Admin Manager ada
        $admin = User::firstOrCreate(
            ['email' => 'admin@spbu.com'],
            [
                'nama_lengkap' => 'Manager SPBU XYZ',
                'jenis_kelamin' => 'Laki-laki',
                'kota_asal' => 'Jakarta',
                'nomor_hp' => '081234567890',
                'role' => 'admin_manager',
                'password' => Hash::make('password'),
            ]
        );

        // 2. Pastikan akun-akun Karyawan ada (termasuk tambahan karyawan baru)
        $budi = User::firstOrCreate(
            ['email' => 'budi@spbu.com'],
            [
                'nama_lengkap' => 'Budi Santoso',
                'jenis_kelamin' => 'Laki-laki',
                'kota_asal' => 'Bandung',
                'nomor_hp' => '081234567891',
                'role' => 'karyawan',
                'password' => Hash::make('password'),
            ]
        );

        $siti = User::firstOrCreate(
            ['email' => 'siti@spbu.com'],
            [
                'nama_lengkap' => 'Siti Rahma',
                'jenis_kelamin' => 'Perempuan',
                'kota_asal' => 'Surabaya',
                'nomor_hp' => '081234567892',
                'role' => 'karyawan',
                'password' => Hash::make('password'),
            ]
        );

        $andi = User::firstOrCreate(
            ['email' => 'andi@spbu.com'],
            [
                'nama_lengkap' => 'Andi Pratama',
                'jenis_kelamin' => 'Laki-laki',
                'kota_asal' => 'Semarang',
                'nomor_hp' => '081234567893',
                'role' => 'karyawan',
                'password' => Hash::make('password'),
            ]
        );

        $dewi = User::firstOrCreate(
            ['email' => 'dewi@spbu.com'],
            [
                'nama_lengkap' => 'Dewi Lestari',
                'jenis_kelamin' => 'Perempuan',
                'kota_asal' => 'Yogyakarta',
                'nomor_hp' => '081234567894',
                'role' => 'karyawan',
                'password' => Hash::make('password'),
            ]
        );

        $rizky = User::firstOrCreate(
            ['email' => 'rizky@spbu.com'],
            [
                'nama_lengkap' => 'Rizky Ramadhan',
                'jenis_kelamin' => 'Laki-laki',
                'kota_asal' => 'Malang',
                'nomor_hp' => '081234567895',
                'role' => 'karyawan',
                'password' => Hash::make('password'),
            ]
        );

        // Cek apakah akun faizskripsi@gmail.com ada agar ikut terisi catatan dummy
        $faiz = User::where('email', 'faizskripsi@gmail.com')->first();

        $pinHash = Hash::make('1234');

        // 3. Catatan untuk Admin Manager (tampil di Catatan Saya milik Admin)
        $adminNotes = [
            [
                'judul' => 'Evaluasi Kinerja Operator Shift Pagi',
                'isi' => 'Pelayanan operator pulau 1 dan 2 sudah sesuai SOP 3S (Senyum, Sapa, Salam). Ketepatan pengisian dan kebersihan seragam terjaga dengan baik.',
                'locked' => false,
                'hours_ago' => 2,
            ],
            [
                'judul' => 'Jadwal Pengiriman BBM Pertamina Minggu Ini',
                'isi' => 'Jadwal kedatangan mobil tangki:\n- Senin: Pertalite 16 KL, Pertamax 8 KL\n- Rabu: Bio Solar 16 KL\n- Jumat: Pertalite 16 KL, Dexlite 8 KL',
                'locked' => false,
                'hours_ago' => 8,
            ],
            [
                'judul' => 'Rekapitulasi Omzet Mingguan SPBU',
                'isi' => 'Total penjualan bersih minggu pertama mencapai 185 KL untuk seluruh produk BBM. Selisih meteran dispenser berada di bawah batas toleransi 0.2%.',
                'locked' => true,
                'hours_ago' => 20,
            ],
            [
                'judul' => 'Agenda Briefing Bulanan & Audit K3',
                'isi' => 'Pembahasan perpanjangan sertifikat APAR, pengecekan grounding area bongkar muat, serta pembagian jadwal libur operator.',
                'locked' => false,
                'hours_ago' => 36,
            ],
            [
                'judul' => 'Catatan Pemeriksaan Tera Metrologi',
                'isi' => 'Tim Metrologi menjadwalkan kalibrasi ulang nozzle pulau 3 pada tanggal 15 bulan ini. Siapkan dokumen izin operasional dan segel resmi.',
                'locked' => true,
                'hours_ago' => 54,
            ],
        ];

        // 4. Catatan untuk Budi Santoso
        $budiNotes = [
            [
                'judul' => 'Laporan Penjualan Pertalite Pulau 1 Shift Pagi',
                'isi' => 'Totalisator awal: 145.220 L\nTotalisator akhir: 148.910 L\nTotal terjual: 3.690 Liter. Tidak ada kendala pada mesin dispenser maupun printer struk.',
                'locked' => false,
                'hours_ago' => 3,
            ],
            [
                'judul' => 'Penerimaan Mobil Tangki Pertamax 8 KL',
                'isi' => 'Mobil tangki Nopol B 9124 SFU tiba pukul 09.15 WIB. Segel atas dan bawah utuh, uji density 0.735 pada suhu 29C, pasta air negatif.',
                'locked' => false,
                'hours_ago' => 12,
            ],
            [
                'judul' => 'Pengecekan Genset Cadangan & APAR',
                'isi' => 'Uji nyala genset selama 10 menit berjalan normal. Tekanan seluruh tabung APAR di pulau pompa berada di zona hijau.',
                'locked' => false,
                'hours_ago' => 28,
            ],
            [
                'judul' => 'Selisih Setoran QRIS & EDC BCA Shift 1',
                'isi' => 'Terdapat 1 transaksi QRIS tertunda sebesar Rp 150.000 atas nama pelanggan armada logistik, bukti struk settlement sudah dilampirkan di kasir.',
                'locked' => true,
                'hours_ago' => 45,
            ],
        ];

        // 5. Catatan untuk Siti Rahma
        $sitiNotes = [
            [
                'judul' => 'Pemeriksaan Kebersihan Toilet & Mushola',
                'isi' => 'Pembersihan berkala area toilet umum dan mushola pukul 08.00 WIB dan 14.00 WIB. Persediaan sabun, tisu, dan pewangi ruangan mencukupi.',
                'locked' => false,
                'hours_ago' => 4,
            ],
            [
                'judul' => 'Laporan Penjualan Pertamax & Pertamax Turbo',
                'isi' => 'Penjualan Pertamax shift siang meningkat 12% dibanding hari kemarin. Nozzle 2B berfungsi lancar tanpa kebocoran selang.',
                'locked' => false,
                'hours_ago' => 16,
            ],
            [
                'judul' => 'Catatan Pengeluaran Kas Kecil Operasional',
                'isi' => 'Pembelian kertas struk thermal 20 roll, cairan pembersih kaca dispenser, dan air minum galon untuk ruang operator.',
                'locked' => true,
                'hours_ago' => 32,
            ],
            [
                'judul' => 'Serah Terima Shift Siang ke Shift Malam',
                'isi' => 'Uang modal kasir Rp 1.000.000 lengkap, kunci gudang oli dan ruang panel sudah diserahkan kepada petugas shift malam.',
                'locked' => false,
                'hours_ago' => 50,
            ],
        ];

        // 6. Catatan untuk Andi Pratama
        $andiNotes = [
            [
                'judul' => 'Pengecekan Level Air Sumur Pantau',
                'isi' => 'Hasil inspeksi 4 titik sumur pantau di sekitar tangki pendam tidak ditemukan lapisan minyak maupun bau BBM. Kondisi lingkungan aman.',
                'locked' => false,
                'hours_ago' => 5,
            ],
            [
                'judul' => 'Penggantian Kertas Struk Printer Pulau 3',
                'isi' => 'Printer dispenser solar sempat macet karena gulungan kertas habis, sudah diganti dengan roll baru dan dites cetak ulang.',
                'locked' => false,
                'hours_ago' => 22,
            ],
            [
                'judul' => 'Rekap Penjualan Oli & Pelumas Pertamina',
                'isi' => 'Terjual 6 botol Mesran Super 1L dan 4 botol Enduro Matic 0.8L selama shift pagi. Sisa stok etalase sudah dicatat.',
                'locked' => true,
                'hours_ago' => 40,
            ],
        ];

        // 7. Catatan untuk Dewi Lestari
        $dewiNotes = [
            [
                'judul' => 'Laporan Pengisian BBM Armada Perusahaan',
                'isi' => 'Pengisian Bio Solar menggunakan kupon kontrak PT Maju Jaya sebanyak 350 Liter. Nomor plat kendaraan dan tanda tangan sopir sudah lengkap.',
                'locked' => false,
                'hours_ago' => 6,
            ],
            [
                'judul' => 'Pengecekan Lampu Kanopi & Totem Harga',
                'isi' => 'Seluruh lampu LED kanopi menyala terang. Panel harga digital pada totem depan berfungsi normal dan sesuai tarif terbaru.',
                'locked' => false,
                'hours_ago' => 26,
            ],
            [
                'judul' => 'Rekap Brankas Harian Shift Sore',
                'isi' => 'Setoran tunai shift sore sebesar Rp 18.750.000 telah diverifikasi dua petugas dan dimasukkan ke brankas.',
                'locked' => true,
                'hours_ago' => 48,
            ],
        ];

        // 8. Catatan untuk Rizky Ramadhan
        $rizkyNotes = [
            [
                'judul' => 'Patroli Keamanan Area SPBU Shift Malam',
                'isi' => 'Kondisi CCTV 8 kamera aktif merekam, pagar belakang terkunci rapat, dan area pengisian angin nitrogen sudah dimatikan pukul 23.00 WIB.',
                'locked' => false,
                'hours_ago' => 7,
            ],
            [
                'judul' => 'Uji Kualitas & Warna Sampel Tangki Pendam',
                'isi' => 'Pengambilan sampel harian dari tangki Pertalite, Pertamax, dan Bio Solar menunjukkan warna jernih tanpa endapan kotoran.',
                'locked' => false,
                'hours_ago' => 30,
            ],
        ];

        $seedForUser = function (User $user, array $items) use ($now, $pinHash): void {
            foreach ($items as $item) {
                $timestamp = $now->copy()->subHours($item['hours_ago']);
                Note::firstOrCreate(
                    [
                        'user_id' => $user->id,
                        'judul' => $item['judul'],
                    ],
                    [
                        'isi' => $item['isi'],
                        'is_pin_locked' => $item['locked'],
                        'pin_hash' => $item['locked'] ? $pinHash : null,
                        'created_at' => $timestamp,
                        'updated_at' => $timestamp,
                    ]
                );
            }
        };

        $seedForUser($admin, $adminNotes);
        $seedForUser($budi, $budiNotes);
        $seedForUser($siti, $sitiNotes);
        $seedForUser($andi, $andiNotes);
        $seedForUser($dewi, $dewiNotes);
        $seedForUser($rizky, $rizkyNotes);

        if ($faiz) {
            $faizNotes = [
                [
                    'judul' => 'Laporan Shift Pagi Dispenser Pertalite',
                    'isi' => 'Penjualan Pertalite pulau 1 berjalan lancar. Totalisator akhir tercatat sesuai dengan struk penutupan shift.',
                    'locked' => false,
                    'hours_ago' => 1,
                ],
                [
                    'judul' => 'Pengecekan Stok Tangki Pendam Pertamax',
                    'isi' => 'Pengukuran ATG menunjukkan volume Pertamax tersisa 11.400 Liter. Tidak ada indikasi rembesan air.',
                    'locked' => false,
                    'hours_ago' => 10,
                ],
                [
                    'judul' => 'Setoran Tunai Kasir Shift Siang',
                    'isi' => 'Total uang tunai Rp 12.350.000 sudah dihitung bersama supervisor dan disimpan di brankas.',
                    'locked' => true,
                    'hours_ago' => 18,
                ],
                [
                    'judul' => 'Perawatan Selang & Nozzle Pulau 2',
                    'isi' => 'Pembersihan swivel nozzle Pertamax dan pengecekan karet seal agar tidak menetes saat pengisian.',
                    'locked' => false,
                    'hours_ago' => 25,
                ],
            ];
            $seedForUser($faiz, $faizNotes);
        }
    }
}
