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

## Dokumentasi Endpoint API (Fase 1)

### 1. Registrasi Akun
- **Endpoint**: `POST /api/register`
- **Akses**: Publik
- **Payload**:
  ```json
  {
    "username": "ahmad_kasir",
    "nama_lengkap": "Ahmad Dahlan",
    "jenis_kelamin": "Laki-laki",
    "kota_asal": "Yogyakarta",
    "nomor_hp": "081234567899",
    "email": "ahmad@spbu.com",
    "password": "password123"
  }
  ```
- **Keamanan**: `role` otomatis dipaksa menjadi `karyawan` di server. Password di-hash menggunakan `Hash::make()` (bcrypt).

### 2. Login
- **Endpoint**: `POST /api/login`
- **Akses**: Publik
- **Payload**:
  ```json
  {
    "email": "ahmad@spbu.com", // atau username: "ahmad_kasir"
    "password": "password123"
  }
  ```
- **Keamanan**: Menerima identifier email atau username. Jika kredensial salah, menghasilkan pesan kesalahan generik dengan status 401 tanpa membocorkan eksistensi akun.

### 3. Logout
- **Endpoint**: `POST /api/logout`
- **Akses**: Terproteksi (`Bearer <token>`)
- **Tindakan**: Mencabut token personal access yang sedang aktif.

### 4. Profil Pengguna
- **Lihat Profil**: `GET /api/profile` (Terproteksi `Bearer <token>`)
  - Mengembalikan data pengguna pemilik token.
- **Ubah Profil**: `PUT /api/profile` (Terproteksi `Bearer <token>`)
  - Hanya dapat mengubah data diri sendiri (`nama_lengkap`, `jenis_kelamin`, `kota_asal`, `nomor_hp`, `email`, `username`, `password`).
  - `role` tidak dapat diubah lewat endpoint ini (diabaikan/ditolak server).

## Menjalankan Unit & Feature Test
```bash
cd backend
php artisan test
```
Seluruh skenario uji black box Fase 1 (Skenario 1 - 5 dan Skenario 20) telah terverifikasi sukses.
