<?php

namespace App\Policies;

use App\Models\Note;
use App\Models\User;
use Illuminate\Auth\Access\HandlesAuthorization;

/**
 * NotePolicy mengimplementasikan model otorisasi Attribute-Based Access Control (ABAC).
 *
 * Komponen ABAC yang dievaluasi:
 * 1. Atribut Subjek:
 *    - user_id ($user->id) : Identitas unik pengguna yang sedang terautentikasi.
 *    - role ($user->role)   : Peran pengguna ('karyawan' atau 'admin_manager').
 * 2. Atribut Objek:
 *    - owner_id ($note->user_id) : ID pemilik dari catatan yang diakses.
 *    - owner_role ($note->user->role) : Peran dari pemilik catatan.
 * 3. Tindakan (Action):
 *    - create, view, update, delete, monitorAny, monitor, uploadAttachment, viewAttachment.
 * 4. Keputusan:
 *    - Mengembalikan true (Izinkan) atau false (Tolak dengan HTTP 403 Forbidden).
 */
class NotePolicy
{
    use HandlesAuthorization;

    /**
     * Tabel ABAC Baris 1:
     * Subjek   : karyawan / admin_manager (terautentikasi)
     * Objek    : catatan baru
     * Tindakan : buat (create)
     * Keputusan: Izinkan
     */
    public function create(User $user): bool
    {
        return true;
    }

    /**
     * Tabel ABAC Baris 2 & 5:
     * Subjek   : karyawan / admin_manager
     * Objek    : catatan sendiri vs catatan pengguna lain
     * Tindakan : lihat (view/detail)
     * Kondisi  : user_id == owner_id (Izinkan), user_id != owner_id (Tolak 403)
     */
    public function view(User $user, Note $note): bool
    {
        return (int) $user->id === (int) $note->user_id;
    }

    /**
     * Tabel ABAC Baris 3, 5, & 9:
     * Subjek   : karyawan / admin_manager
     * Objek    : catatan
     * Tindakan : ubah (update)
     * Kondisi  : Hanya pemilik sah yang diizinkan (user_id == owner_id).
     *            Admin_manager dilarang mengubah catatan milik karyawan.
     */
    public function update(User $user, Note $note): bool
    {
        return (int) $user->id === (int) $note->user_id;
    }

    /**
     * Tabel ABAC Baris 3, 5, & 9:
     * Subjek   : karyawan / admin_manager
     * Objek    : catatan
     * Tindakan : hapus (delete)
     * Kondisi  : Hanya pemilik sah yang diizinkan (user_id == owner_id).
     *            Admin_manager dilarang menghapus catatan milik karyawan.
     */
    public function delete(User $user, Note $note): bool
    {
        return (int) $user->id === (int) $note->user_id;
    }

    /**
     * Tabel ABAC Baris 7 & 8:
     * Subjek   : admin_manager
     * Objek    : koleksi catatan karyawan
     * Tindakan : akses menu monitoring (daftar catatan karyawan)
     * Kondisi  : subjek memiliki role 'admin_manager'.
     *            Karyawan ditolak (403 Forbidden).
     */
    public function monitorAny(User $user): bool
    {
        return $user->isAdmin();
    }

    /**
     * Tabel ABAC Baris 7 & 8:
     * Subjek   : admin_manager
     * Objek    : catatan milik karyawan (owner_role == 'karyawan')
     * Tindakan : monitor (lihat detail, cari, daftar lampiran, unduh lampiran)
     * Kondisi  : subjek adalah admin_manager DAN objek dimiliki oleh karyawan.
     *            Catatan milik admin sendiri atau admin lain bukan objek monitoring -> TOLAK 403.
     */
    public function monitor(User $user, Note $note): bool
    {
        return $user->isAdmin() && $note->user && $note->user->isKaryawan();
    }

    /**
     * Tabel ABAC Baris 4, 6, & 10:
     * Subjek   : karyawan / admin_manager
     * Objek    : catatan induk lampiran (owner_id = note.user_id)
     * Tindakan : unggah lampiran (upload)
     * Kondisi  : Hanya pemilik sah catatan induk (user_id == owner_id).
     *            Karyawan lain ditolak (Baris 6).
     *            Admin_manager dilarang unggah lampiran ke catatan karyawan (Baris 10).
     */
    public function uploadAttachment(User $user, Note $note): bool
    {
        return (int) $user->id === (int) $note->user_id;
    }

    /**
     * Tabel ABAC Baris 4, 6, & 8:
     * Subjek   : karyawan / admin_manager
     * Objek    : catatan induk lampiran (owner_id = note.user_id)
     * Tindakan : buka / unduh lampiran (view & download)
     * Kondisi  : Lewat endpoint reguler ini, hanya pemilik sah (user_id == owner_id).
     *            Karyawan lain ditolak (Baris 6).
     *            Admin_manager dibatasi pada endpoint reguler ini; akses monitoring admin menggunakan endpoint monitoring khusus (Baris 8).
     */
    public function viewAttachment(User $user, Note $note): bool
    {
        return (int) $user->id === (int) $note->user_id;
    }
}
