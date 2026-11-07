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
 * 3. Tindakan (Action):
 *    - create, view, update, delete, monitor.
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
     * Tabel ABAC Baris 7:
     * Subjek   : admin_manager
     * Objek    : catatan milik karyawan
     * Tindakan : monitor (lihat/cari lewat menu monitoring)
     * Kondisi  : subjek adalah admin_manager dan objek dimiliki oleh karyawan.
     * Catatan  : Method ini disiapkan untuk Fase 5 (Monitoring Admin/Manager).
     */
    public function monitor(User $user, Note $note): bool
    {
        return $user->isAdmin() && $note->user && $note->user->isKaryawan();
    }
}
