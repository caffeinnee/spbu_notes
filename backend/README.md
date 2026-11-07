# Backend - SPBU Notes (REST API)

Aplikasi pencatatan operasional SPBU XYZ berbasis Laravel dengan arsitektur keamanan ABAC (Attribute-Based Access Control).

## Persyaratan Sistem
- PHP 8.2 atau lebih baru (saat ini menggunakan PHP 8.3 di Laragon)
- MySQL 8.x (Laragon)
- Composer

## Konfigurasi Basis Data & Cache
Koneksi database dan cache telah dikonfigurasi di file `.env`:
```env
DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=spbu_notes
DB_USERNAME=root
DB_PASSWORD=

CACHE_STORE=file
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

## Mekanisme Keamanan PIN Catatan & Rate Limiting (Fase 4)
- **PIN Opsional per Catatan**: Pemilik dapat mengaktifkan PIN (4 sampai 6 digit angka). Disimpan murni sebagai hash bcrypt (`Hash::make`) di kolom `pin_hash` dan `is_pin_locked = 1`.
- **Urutan Evaluasi Keamanan**: Cek otorisasi ABAC selalu dilakukan terlebih dahulu. Jika bukan pemilik, ditolak **403 Forbidden** (dan tidak menambah penghitung kegagalan).
- **Perlindungan Catatan Terkunci (HTTP 423 Locked)**: Operasi `show`, `update`, `delete`, serta `index`, `store`, dan `download` lampiran pada catatan terkunci wajib memiliki izin buka sementara dari Cache. Tanpa izin buka, request ditolak dengan kode status **423 Locked** tanpa membocorkan isi catatan.
- **Izin Buka Sementara**: Jika verifikasi PIN berhasil, backend memberikan izin buka sementara di Cache dengan TTL 5 menit (300 detik) berbasis kombinasi `(user_id, note_id)`.
- **Rate Limiting Verifikasi PIN**:
  - Maksimal 3 kegagalan per kombinasi `(user_id, note_id)`.
  - Pada kegagalan ke-3, verifikasi dikunci selama 5 menit.
  - Selama masa lockout, seluruh percobaan (termasuk jika memasukkan PIN yang benar) ditolak dengan **429 Too Many Requests** beserta informasi sisa waktu tunggu (`retry_after_seconds`), dan penghitung tidak bertambah.
  - Setelah 5 menit berlalu, verifikasi diizinkan kembali dan penghitung kegagalan di-reset ke nol.
- **Penyembunyian Data Rahasia**: `pin_hash` tidak pernah muncul di JSON response. Pada daftar `GET /api/notes`, isi catatan terkunci disembunyikan, dan pencarian kata kunci `?q=` pada catatan terkunci hanya mencocokkan judul.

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
  - Untuk catatan terkunci: field `isi` disembunyikan.
  - Parameter opsional `?q=<kata_kunci>`: mencocokkan judul & isi untuk catatan biasa; hanya mencocokkan judul untuk catatan terkunci.
- **POST `/api/notes`**:
  - Membuat catatan baru (`judul`, `isi`).
  - `user_id` otomatis diambil dari pengguna yang login. `is_pin_locked = false`, `pin_hash = null`.
- **GET `/api/notes/{id}`**:
  - Menampilkan detail catatan milik sendiri (status 423 jika terkunci PIN & belum diverifikasi).
- **PUT `/api/notes/{id}`**:
  - Memperbarui catatan milik sendiri (status 423 jika terkunci PIN & belum diverifikasi).
- **DELETE `/api/notes/{id}`**:
  - Menghapus catatan milik sendiri (status 423 jika terkunci PIN & belum diverifikasi).

### Lampiran Catatan (Fase 3)
Seluruh endpoint lampiran berada di balik middleware `auth:sanctum`:
- **POST `/api/notes/{note}/attachments`**:
  - Mengunggah berkas lampiran (multipart/form-data, key `file`). Maksimal 5 MB.
  - Status 423 jika catatan induk terkunci PIN & belum diverifikasi.
- **GET `/api/notes/{note}/attachments`**:
  - Menampilkan daftar lampiran dari catatan milik sendiri. Status 423 jika terkunci PIN.
- **GET `/api/attachments/{attachment}/download`**:
  - Mengunduh berkas lampiran privat yang lolos otorisasi ABAC dan lolos verifikasi PIN (423 jika terkunci).

### Keamanan PIN Catatan (Fase 4)
Seluruh endpoint PIN berada di balik middleware `auth:sanctum`:
- **POST `/api/notes/{note}/pin`**:
  - Mengaktifkan PIN pada catatan milik sendiri.
  - Payload: `{"pin": "1234"}` (4 sampai 6 digit angka).
  - Status 409 Conflict jika catatan sudah terkunci PIN (PIN tidak bisa ditimpa).
- **POST `/api/notes/{note}/verify-pin`**:
  - Memverifikasi PIN catatan milik sendiri.
  - Payload: `{"pin": "1234"}`.
  - Jika PIN benar: status 200, membuka izin akses sementara selama 5 menit.
  - Jika PIN salah 1x atau 2x: status 422 dengan informasi sisa percobaan.
  - Jika PIN salah 3x: status 429 Too Many Requests, dikunci selama 5 menit.

---

## Menjalankan Pengujian (Feature Tests)
```bash
cd backend
php artisan test --testdox
```
Pengujian mencakup:
- Skenario 1 - 5: Registrasi, Login, Profil, Logout, dan Enkripsi Bcrypt.
- Skenario 6 - 8: CRUD Catatan dan Pencarian dengan Parameter Binding.
- Skenario 9: Unggah dan Unduh Lampiran Foto/Dokumen pada Penyimpanan Privat.
- Skenario 10: Aktivasi PIN, hash bcrypt pada `pin_hash`, dan penyembunyian PIN mentah.
- Skenario 11: PIN benar membuka catatan terkunci dan menghapus penghitung gagal.
- Skenario 12: PIN salah < 3 kali ditolak (422) dan penghitung gagal bertambah.
- Skenario 13: PIN salah 3 kali mengunci verifikasi selama 5 menit (429).
- Skenario 14: Percobaan PIN sebelum 5 menit tetap ditolak (429) dengan sisa detik.
- Skenario 15: Percobaan PIN setelah 5 menit diizinkan kembali (reset penghitung).
- Skenario 18: Admin ubah/hapus catatan karyawan ditolak 403.
- Skenario 19: Akses lintas pengguna terhadap catatan & lampiran ditolak 403.
- Skenario 20: Akses tanpa login ke seluruh endpoint terproteksi ditolak 401.
- Skenario 21: Pengecekan database bahwa password dan pin_hash berawalan `$2y$`.
- Uji Tambahan Fase 4: Aktivasi ulang ditolak 409, non-pemilik ditolak 403 tanpa menyentuh cache rate limiter, isolasi lockout antar catatan, proteksi 423 pada show/update/delete/lampiran, kedaluwarsa izin 5 menit, penyembunyian isi di daftar, dan isolasi pencarian.
