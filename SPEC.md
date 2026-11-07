# SPEC: Aplikasi Pencatatan Operasional SPBU XYZ (Mobile + ABAC)

Source of truth untuk seluruh pengembangan. Diturunkan dari Bab III skripsi.
Kalau ada konflik antara prompt dan file ini, file ini yang menang. Kalau spesifikasi kurang jelas, TANYA dulu, jangan menebak.

## 1. Ringkasan
Aplikasi pencatatan operasional (free-text logbook + lampiran foto/dokumen) untuk SPBU. Dua jenis pengguna: `karyawan` dan `admin_manager`.
Fokus skripsi adalah keamanan: autentikasi, bcrypt, ABAC berbasis kepemilikan catatan, PIN opsional per catatan, dan rate limiting verifikasi PIN.

Di luar cakupan: transaksi BBM, laporan keuangan, iOS, mode offline, atribut lingkungan (lokasi/waktu) di ABAC.

## 2. Stack
- Backend: Laravel (REST API, JSON), PHP 8.2+, MySQL. Autentikasi token memakai Laravel Sanctum (ASUMSI, boleh diganti dengan alasan jelas).
- Mobile: Flutter (Dart), Android saja.
- Lingkungan dev: Windows 11, Laragon (PHP + MySQL), Postman.
- Struktur repo: `backend/` (Laravel) dan `mobile/` (Flutter). Mobile TIDAK pernah mengakses MySQL langsung, semua lewat API.

## 3. Aturan wajib untuk agent
1. Semua keputusan keamanan dilakukan di BACKEND. Flutter hanya menampilkan.
2. `role` TIDAK PERNAH diambil dari input registrasi. Registrasi selalu menghasilkan `karyawan`. Akun `admin_manager` dibuat lewat seeder.
3. Password dan PIN hanya disimpan sebagai hash bcrypt (`Hash::make`, verifikasi `Hash::check`). Tidak pernah teks biasa, tidak pernah di log atau response.
4. `pin_hash` tidak boleh muncul di response API apa pun.
5. Semua endpoint catatan dan lampiran wajib melewati satu titik otorisasi ABAC (Policy/Gate), bukan if-else tersebar di controller.
6. Lampiran disimpan di disk PRIVAT (bukan `public`) dan hanya bisa diunduh lewat endpoint yang lolos ABAC.
7. Kerjakan per fase (bagian 9). Selesaikan satu fase, jalankan test-nya, commit, baru lanjut. Jangan mengerjakan fase berikutnya tanpa diminta.
8. Setiap fitur harus punya Laravel feature test yang dipetakan ke skenario di bagian 8.
9. Jangan menambah fitur, tabel, atau kolom di luar spesifikasi ini.

## 4. Basis data (3 tabel)

### users
| Field | Tipe | Keterangan |
|---|---|---|
| id | BIGINT UNSIGNED | PK |
| username | VARCHAR(255) | unik, untuk login |
| nama_lengkap | VARCHAR(255) | |
| jenis_kelamin | VARCHAR(20) | |
| kota_asal | VARCHAR(255) | |
| nomor_hp | VARCHAR(20) | |
| email | VARCHAR(255) | unik |
| role | VARCHAR(20) | `karyawan` atau `admin_manager` |
| password | VARCHAR(255) | hash bcrypt |
| created_at, updated_at | TIMESTAMP | |

### notes
| Field | Tipe | Keterangan |
|---|---|---|
| id | BIGINT UNSIGNED | PK |
| user_id | BIGINT UNSIGNED | FK users.id, merepresentasikan `owner_id` di ABAC |
| judul | VARCHAR(255) | |
| isi | LONGTEXT | |
| is_pin_locked | TINYINT(1) | default 0 |
| pin_hash | VARCHAR(255) NULL | hash bcrypt PIN, NULL bila tidak dikunci |
| created_at, updated_at | TIMESTAMP | |

### attachments
| Field | Tipe | Keterangan |
|---|---|---|
| id | BIGINT UNSIGNED | PK |
| note_id | BIGINT UNSIGNED | FK notes.id |
| nama_file | VARCHAR(255) | nama asli |
| path_file | VARCHAR(500) | lokasi di storage privat |
| jenis_file | VARCHAR(20) | `foto` atau `dokumen` |
| mime_type | VARCHAR(100) | |
| ukuran_file | BIGINT UNSIGNED | byte |
| created_at, updated_at | TIMESTAMP | |

Relasi: users 1..N notes, notes 1..N attachments.
Percobaan PIN gagal TIDAK disimpan di database (lihat bagian 6).

## 5. ABAC
Atribut: subjek (`role`, `user_id`), objek (`owner_id` = notes.user_id), tindakan (create, view, search, update, delete, upload/open/download lampiran).

| No | Subjek | Objek | Tindakan | Kondisi | Keputusan |
|---|---|---|---|---|---|
| 1 | karyawan / admin_manager | catatan baru | buat | terautentikasi | Izinkan |
| 2 | karyawan / admin_manager | catatan sendiri | lihat, cari | user_id = owner_id | Izinkan |
| 3 | karyawan / admin_manager | catatan sendiri | ubah, hapus | user_id = owner_id | Izinkan |
| 4 | karyawan / admin_manager | lampiran catatan sendiri | unggah, buka, unduh | user_id = owner_id | Izinkan |
| 5 | karyawan | catatan pengguna lain | lihat, cari, ubah, hapus | user_id != owner_id | TOLAK |
| 6 | karyawan | lampiran pengguna lain | buka, unggah, unduh | user_id != owner_id | TOLAK |
| 7 | admin_manager | catatan karyawan | lihat, cari, detail | objek dimiliki karyawan | Izinkan |
| 8 | admin_manager | lampiran catatan karyawan | buka, unduh | objek dimiliki karyawan | Izinkan |
| 9 | admin_manager | catatan karyawan | ubah, hapus | user_id != owner_id | TOLAK |
| 10 | admin_manager | lampiran catatan karyawan | unggah, hapus | user_id != owner_id | TOLAK |
| 11 | belum terautentikasi | semua | semua | identitas tidak terverifikasi | TOLAK |

Catatan penting:
- PIN BUKAN bagian keputusan ABAC. Urutan: cek ABAC dulu, kalau diizinkan dan catatan terkunci, lanjut verifikasi PIN (khusus pemilik).
- Admin/manajer melihat catatan karyawan yang terkunci PIN lewat menu Monitoring TANPA PIN, tetap tanpa hak ubah/hapus.
- Karyawan yang mengakses catatan orang lain: tolak (403 atau 404, pilih satu dan konsisten, catat pilihan di README).

## 6. Mekanisme keamanan
- Login: verifikasi kredensial di backend, kembalikan token. Kredensial salah: pesan generik, status 401/422.
- Hash password: `Hash::make()` saat simpan, `Hash::check()` saat verifikasi.
- PIN opsional per catatan: pemilik mengaktifkan PIN, backend menyimpan `pin_hash` (bcrypt) dan `is_pin_locked = 1`. Pemilik wajib memasukkan PIN benar sebelum membuka atau mengubah catatan terkunci.
- Rate limiting PIN: maksimal 3 kegagalan untuk kombinasi (user_id, note_id). Setelah itu verifikasi ditolak 5 menit dan response memuat sisa waktu tunggu. PIN benar menghapus penghitung kegagalan. Pakai Laravel RateLimiter/Cache, jangan tambah kolom DB.
- Registrasi: validasi data, role dipaksa `karyawan`.

## 7. Fitur fungsional (ringkas)
Semua pengguna: login, logout, lihat dan ubah profil sendiri, daftar catatan sendiri, cari catatan sendiri (kata kunci pada judul/isi), tambah/ubah/hapus catatan sendiri, unggah dan unduh lampiran pada catatan sendiri, aktifkan PIN.
Admin/manajer tambahan: menu Monitoring (lihat semua catatan karyawan, cari berdasarkan kata kunci atau identitas pembuat, detail, unduh lampiran). Tidak bisa ubah/hapus.
Karyawan: registrasi mandiri.
Validasi input dan pesan error yang jelas di semua endpoint.

Lampiran (ASUMSI, bisa diubah): foto jpg/jpeg/png, dokumen pdf/docx/xlsx, maksimal 5 MB per file. Validasi mime type di server, bukan hanya ekstensi.

## 8. Skenario uji Black Box (harus dipetakan ke feature test)
1. Registrasi valid: akun dibuat dengan role karyawan.
2. Registrasi dengan `role=admin_manager` di request: ditolak atau tetap karyawan.
3. Login valid: berhasil, masuk ke halaman Catatan Saya.
4. Login tidak valid: ditolak dengan pesan kesalahan.
5. Ubah profil lalu logout: profil terbarui, sesi berakhir.
6. Tambah catatan milik sendiri: tersimpan dan tampil di daftar.
7. Ubah dan hapus catatan sendiri: berhasil.
8. Cari catatan: hanya catatan milik sendiri yang sesuai kata kunci.
9. Unggah dan unduh lampiran pada catatan sendiri: berhasil.
10. Aktifkan PIN: catatan terkunci, PIN tidak tersimpan sebagai teks biasa.
11. PIN benar: catatan terbuka, penghitung gagal dihapus.
12. PIN salah kurang dari 3 kali: ditolak, penghitung bertambah.
13. PIN salah 3 kali: verifikasi dikunci 5 menit.
14. Coba PIN sebelum 5 menit: ditolak dengan info waktu tunggu.
15. Coba lagi setelah 5 menit: verifikasi diizinkan lagi.
16. Monitoring admin: lihat, cari, detail, unduh lampiran karyawan berhasil.
17. Admin buka catatan karyawan yang terkunci PIN lewat Monitoring: boleh lihat dan unduh, tanpa hak ubah/hapus.
18. Admin ubah atau hapus catatan karyawan: ditolak backend.
19. Karyawan lihat/ubah/hapus/unduh lampiran milik pengguna lain: ditolak semua.
20. Akses endpoint catatan/lampiran tanpa login: ditolak, minta autentikasi.
21. Cek database: password dan PIN berupa hash bcrypt (awalan `$2y$`), bukan teks biasa.

Untuk skenario 12 sampai 15, pakai pembekuan waktu (Carbon::setTestNow / travel) supaya tidak perlu menunggu 5 menit asli.

## 9. Fase pengerjaan
- Fase 0: scaffold Laravel di `backend/`, koneksi MySQL, migration + model + factory + seeder (1 admin_manager, 2 karyawan contoh), README singkat.
- Fase 1: registrasi, login, logout, profil (Sanctum, bcrypt). Test skenario 1-5, 20.
- Fase 2: CRUD catatan + pencarian + Policy ABAC. Test skenario 6-8, 18, 19.
- Fase 3: lampiran (storage privat, validasi, unduh lewat endpoint ber-ABAC). Test skenario 9.
- Fase 4: PIN opsional + verifikasi + rate limiting. Test skenario 10-15, 21.
- Fase 5: Monitoring admin/manajer. Test skenario 16-17.
- Fase 6: Flutter, mengikuti rancangan antarmuka: login dan register; halaman utama Catatan Saya dengan panel navigasi; pengaturan akun dan daftar catatan; tambah catatan beserta pembuatan PIN baru; menu Monitoring (khusus admin_manager).
- Fase 7: dokumentasi endpoint, daftar hasil test, rapikan README.

## 10. Catatan untuk penulisan skripsi
Simpan hasil `php artisan test` dan daftar endpoint, karena akan dipakai sebagai bukti pengujian di Bab IV. Beri komentar singkat pada kode inti ABAC, hashing, dan rate limiting supaya mudah dijelaskan saat sidang.
