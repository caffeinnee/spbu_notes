<?php

namespace App\Http\Controllers;

use App\Models\Attachment;
use App\Models\Note;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\StreamedResponse;

class MonitoringController extends Controller
{
    /**
     * Menampilkan daftar semua catatan operasional milik karyawan.
     * Otorisasi ABAC (Baris 7): Gate::authorize('monitorAny', Note::class).
     * Sesuai SPEC & Bab III:
     * - Hanya menampilkan catatan yang dibuat oleh pengguna dengan role 'karyawan'.
     * - Catatan milik admin sendiri TIDAK dimuat di menu monitoring.
     * - Parameter 'q': pencarian kata kunci pada judul, isi, username pembuat, atau nama_lengkap pembuat.
     * - Isi catatan yang terkunci PIN tetap ditampilkan dan dapat dicari di menu Monitoring.
     * - Data identitas pembuat dibatasi hanya id, username, dan nama_lengkap (tanpa email, nomor_hp, atau password).
     */
    public function index(Request $request): JsonResponse
    {
        Gate::authorize('monitorAny', Note::class);

        $query = Note::whereHas('user', function ($q) {
            $q->where('role', 'karyawan');
        })->with(['user:id,username,nama_lengkap'])->latest();

        if ($request->filled('q')) {
            $keyword = (string) $request->input('q');
            $query->where(function ($subQuery) use ($keyword) {
                $subQuery->where('judul', 'like', '%' . $keyword . '%')
                    ->orWhere('isi', 'like', '%' . $keyword . '%')
                    ->orWhereHas('user', function ($userQuery) use ($keyword) {
                        $userQuery->where('username', 'like', '%' . $keyword . '%')
                            ->orWhere('nama_lengkap', 'like', '%' . $keyword . '%');
                    });
            });
        }

        $paginated = $query->paginate(10);

        return response()->json($paginated, 200);
    }

    /**
     * Menampilkan detail catatan milik karyawan.
     * Otorisasi ABAC (Baris 7): Gate::authorize('monitor', $note).
     * Sesuai Skenario 17 & Bab III:
     * - Admin_manager berwenang melihat isi catatan karyawan meskipun terkunci PIN,
     *   tanpa harus melalui verifikasi PIN pemilik (kewenangan pengawasan manajerial).
     * - Menampilkan is_pin_locked sebagai indikator informasi.
     * - pin_hash tidak pernah ditampilkan.
     */
    public function show(Note $note): JsonResponse
    {
        Gate::authorize('monitor', $note);

        $note->load(['user:id,username,nama_lengkap']);

        return response()->json([
            'note' => $note,
        ], 200);
    }

    /**
     * Menampilkan daftar lampiran dari catatan milik karyawan.
     * Otorisasi ABAC (Baris 8): Gate::authorize('monitor', $note).
     */
    public function attachments(Note $note): JsonResponse
    {
        Gate::authorize('monitor', $note);

        $attachments = $note->attachments()->latest()->get();

        return response()->json([
            'attachments' => $attachments,
        ], 200);
    }

    /**
     * Mengunduh file lampiran catatan karyawan via /monitoring/attachments/{attachment}/download.
     * Otorisasi ABAC (Baris 8): Gate::authorize('monitor', $parentNote).
     */
    public function download(Request $request, Attachment $attachment): StreamedResponse|JsonResponse
    {
        $note = $attachment->note;

        // Otorisasi ABAC melalui catatan induk
        Gate::authorize('monitor', $note);

        if (! Storage::disk('local')->exists($attachment->path_file)) {
            return response()->json([
                'message' => 'Berkas lampiran tidak ditemukan.',
            ], 404);
        }

        return Storage::disk('local')->download($attachment->path_file, $attachment->nama_file);
    }

    /**
     * Mengunduh file lampiran catatan karyawan dengan scoped binding via /monitoring/notes/{note}/attachments/{attachment}/download.
     * Memastikan lampiran benar-benar milik catatan yang dimaksud (Scoped Check).
     */
    public function downloadScoped(Request $request, Note $note, Attachment $attachment): StreamedResponse|JsonResponse
    {
        if ((int) $attachment->note_id !== (int) $note->id) {
            abort(404, 'Lampiran tidak ditemukan pada catatan yang dituju.');
        }

        return $this->download($request, $attachment);
    }
}
