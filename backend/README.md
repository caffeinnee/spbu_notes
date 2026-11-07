# Backend - SPBU Notes (REST API)

Aplikasi pencatatan operasional SPBU XYZ berbasis Laravel dengan arsitektur keamanan ABAC (Attribute-Based Access Control).

## Persyaratan Sistem
- PHP 8.2 atau lebih baru (saat ini menggunakan PHP 8.3 di Laragon)
- MySQL 8.x (Laragon)
- Composer

## Konfigurasi Basis Data
Koneksi database telah dikonfigurasi di file `.env`:
```env
DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=spbu_notes
DB_USERNAME=root
DB_PASSWORD=
```

## Menjalankan Migrasi dan Seeder
Untuk membuat tabel dan mengisi data awal (1 admin_manager dan 2 karyawan contoh):
```bash
cd backend
php artisan migrate:fresh --seed
```

## Menjalankan Server Pengembangan
Sesuai panduan, aplikasi dijalankan menggunakan `php artisan serve` (bukan virtual host Laragon):
```bash
cd backend
php artisan serve
```
Server akan aktif di: `http://127.0.0.1:8000`

## Akun Bawaan (Seeded Accounts)
Semua akun dibuat dengan password default `password` (tersimpan dalam bentuk hash bcrypt):

| Role | Username | Email | Password | Keterangan |
|---|---|---|---|---|
| `admin_manager` | `admin` | `admin@spbu.com` | `password` | Dibuat melalui Seeder (SPEC aturan 2) |
| `karyawan` | `budi` | `budi@spbu.com` | `password` | Akun contoh karyawan 1 |
| `karyawan` | `siti` | `siti@spbu.com` | `password` | Akun contoh karyawan 2 |

## Struktur Basis Data (3 Tabel Utama Sesuai SPEC Bagian 4)
1. **`users`**: `id`, `username`, `nama_lengkap`, `jenis_kelamin`, `kota_asal`, `nomor_hp`, `email`, `role`, `password`, `created_at`, `updated_at`.
2. **`notes`**: `id`, `user_id` (FK `users.id`), `judul`, `isi`, `is_pin_locked`, `pin_hash`, `created_at`, `updated_at`.
3. **`attachments`**: `id`, `note_id` (FK `notes.id`), `nama_file`, `path_file`, `jenis_file`, `mime_type`, `ukuran_file`, `created_at`, `updated_at`.

*(Tabel pelengkap framework: `personal_access_tokens` untuk autentikasi Laravel Sanctum)*

---

## Otorisasi Attribute-Based Access Control (ABAC)
Pusat evaluasi otorisasi diimplementasikan secara tersentralisasi pada `App\Policies\NotePolicy`:
- **Atribut Subjek**: `user_id` dan `role` (`karyawan` atau `admin_manager`).
- **Atribut Objek**: `owner_id` (`note.user_id`).
- **Keputusan**: Akses terhadap catatan maupun lampiran pengguna lain ditolak secara konsisten dengan status **HTTP 403 Forbidden** untuk semua role pada endpoint reguler, termasuk larangan upload dan download oleh `admin_manager` terhadap lampiran milik karyawan.

---

## Dokumentasi Endpoint API

### Autentikasi & Profil (Fase 1)
- **POST `/api/register`**: Registrasi akun baru (publik). `role` otomatis dipaksa menjadi `karyawan`. Password di-hash (bcrypt).
- **POST `/api/login`**: Login via email atau username (publik). Kredensial salah menghasilkan pesan generik status 401.
- **POST `/api/logout`**: Mencabut token personal access yang aktif (`Bearer <token>`).
- **GET `/api/profile`**: Melihat profil sendiri (`Bearer <token>`).
- **PUT `/api/profile`**: Memperbarui profil sendiri (`Bearer <token>`). `role` tidak dapat diubah.

### Catatan Operasional (Fase 2)
Seluruh endpoint catatan berada di balik middleware `auth:sanctum`:
- **GET `/api/notes`**:
  - Menampilkan daftar catatan milik pengguna yang sedang login (paginasi default 10 per halaman).
  - Parameter opsional: `?q=<kata_kunci>` untuk mencari pada judul dan isi dengan parameter binding (aman dari SQL Injection).
- **POST `/api/notes`**:
  - Membuat catatan baru (`judul`, `isi`).
  - `user_id` otomatis diambil dari pengguna yang login. Field `is_pin_locked` dan `pin_hash` diabaikan/default kosong (diatur pada Fase 4).
- **GET `/api/notes/{id}`**:
  - Menampilkan detail catatan milik sendiri. Mengakses catatan orang lain ditolak dengan 403.
- **PUT `/api/notes/{id}`**:
  - Memperbarui catatan milik sendiri. Mengubah catatan orang lain ditolak dengan 403 (termasuk oleh admin).
- **DELETE `/api/notes/{id}`**:
  - Menghapus catatan milik sendiri. Menghapus catatan orang lain ditolak dengan 403 (termasuk oleh admin).

### Lampiran Catatan (Fase 3)
Seluruh endpoint lampiran berada di balik middleware `auth:sanctum`:
- **POST `/api/notes/{note}/attachments`**:
  - Mengunggah berkas lampiran (multipart/form-data, key `file`).
  - Maksimal ukuran 5 MB. Validasi ekstensi dan MIME type nyata: foto (`jpg`, `jpeg`, `png`) dan dokumen (`pdf`, `docx`, `xlsx`).
  - `jenis_file` ditentukan otomatis oleh server (`foto` atau `dokumen`).
  - Disimpan pada private disk (`local`) dengan nama file acak (`hashName`). `path_file` disembunyikan dari JSON response.
- **GET `/api/notes/{note}/attachments`**:
  - Menampilkan daftar lampiran dari catatan milik sendiri. Pengguna lain ditolak 403.
- **GET `/api/attachments/{attachment}/download`**:
  - Mengunduh berkas lampiran yang lolos otorisasi ABAC. Pengguna lain dan admin ditolak 403.

---

## Menjalankan Pengujian (Feature Tests)
```bash
cd backend
php artisan test --testdox
```
Pengujian mencakup:
- Skenario 1 - 5: Registrasi, Login, Profil, Logout, dan Enkripsi Bcrypt.
- Skenario 6: Tambah catatan milik sendiri dan tampil di daftar.
- Skenario 7: Ubah dan hapus catatan sendiri berhasil.
- Skenario 8: Pencarian catatan hanya mencakup catatan milik sendiri.
- Skenario 9: Unggah dan unduh lampiran foto/dokumen pada catatan sendiri.
- Skenario 18: Admin ubah atau hapus catatan karyawan ditolak 403.
- Skenario 19: Karyawan A tidak bisa melihat, mengubah, menghapus catatan maupun lampiran milik Karyawan B (403).
- Skenario 20: Akses seluruh endpoint catatan, profil, dan lampiran tanpa autentikasi ditolak 401.
- Validasi Keamanan Lampiran: Larangan berkas terlarang (.exe, .sh), batasan ukuran 5 MB, deteksi ekstensi dipalsukan, penyembunyian `path_file`, serta penolakan upload/download oleh admin pada endpoint reguler (403).
