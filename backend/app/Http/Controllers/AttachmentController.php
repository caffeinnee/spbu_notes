<?php

namespace App\Http\Controllers;

use App\Models\Attachment;
use App\Models\Note;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\StreamedResponse;

class AttachmentController extends Controller
{
    /**
     * Menampilkan daftar lampiran untuk suatu catatan.
     * URUTAN Otorisasi & Keamanan:
     * 1. ABAC: Gate::authorize('viewAttachment', $note) -> tolak 403 jika bukan pemilik.
     * 2. PIN: Cek izin buka sementara -> tolak 423 (Locked) jika terkunci.
     * (PIN adalah verifikasi tambahan terpisah setelah lolos evaluasi ABAC sesuai Bab III).
     */
    public function index(Request $request, Note $note): JsonResponse
    {
        Gate::authorize('viewAttachment', $note);

        if ($note->isLockedFor($request->user())) {
            return response()->json([
                'message' => 'Catatan terkunci dengan PIN. Silakan verifikasi PIN terlebih dahulu.',
            ], 423);
        }

        $attachments = $note->attachments()->latest()->get();

        return response()->json([
            'attachments' => $attachments,
        ], 200);
    }

    /**
     * Mengunggah lampiran baru pada catatan.
     * URUTAN Otorisasi & Keamanan:
     * 1. ABAC: Gate::authorize('uploadAttachment', $note) -> tolak 403 jika bukan pemilik.
     * 2. PIN: Cek izin buka sementara -> tolak 423 (Locked) jika terkunci.
     * 3. Validasi berkas: Foto/Dokumen, max 5 MB, MIME type nyata.
     */
    public function store(Request $request, Note $note): JsonResponse
    {
        Gate::authorize('uploadAttachment', $note);

        if ($note->isLockedFor($request->user())) {
            return response()->json([
                'message' => 'Catatan terkunci dengan PIN. Silakan verifikasi PIN terlebih dahulu.',
            ], 423);
        }

        $request->validate([
            'file' => [
                'required',
                'file',
                'max:5120', // Maksimal 5 MB
                'mimes:jpg,jpeg,png,pdf,docx,xlsx',
            ],
        ]);

        $file = $request->file('file');

        // Validasi mime type sebenarnya dari berkas
        $mimeType = $file->getMimeType();
        $allowedMimes = [
            'image/jpeg',
            'image/png',
            'application/pdf',
            'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            'application/msword',
            'application/vnd.ms-excel',
            'application/zip',
        ];

        if (! in_array($mimeType, $allowedMimes, true)) {
            return response()->json([
                'message' => 'Tipe MIME file tidak diizinkan.',
            ], 422);
        }

        // Tentukan jenis_file di server berdasarkan ekstensi file
        $extension = strtolower($file->getClientOriginalExtension());
        $jenisFile = in_array($extension, ['jpg', 'jpeg', 'png'], true) ? 'foto' : 'dokumen';

        // Simpan file ke storage privat ('local') dengan nama berkas acak terenkripsi
        $storedPath = $file->store('attachments', 'local');

        $attachment = $note->attachments()->create([
            'nama_file' => $file->getClientOriginalName(),
            'path_file' => $storedPath,
            'jenis_file' => $jenisFile,
            'mime_type' => $mimeType,
            'ukuran_file' => $file->getSize(),
        ]);

        return response()->json([
            'message' => 'Lampiran berhasil diunggah.',
            'attachment' => $attachment,
        ], 201);
    }

    /**
     * Mengunduh file lampiran.
     * URUTAN Otorisasi & Keamanan:
     * 1. ABAC: Gate::authorize('viewAttachment', $note) -> tolak 403 jika bukan pemilik.
     * 2. PIN: Cek izin buka sementara -> tolak 423 (Locked) jika terkunci.
     * 3. Streamed download dari storage privat.
     */
    public function download(Request $request, Attachment $attachment): StreamedResponse|JsonResponse
    {
        $note = $attachment->note;

        Gate::authorize('viewAttachment', $note);

        if ($note->isLockedFor($request->user())) {
            return response()->json([
                'message' => 'Catatan terkunci dengan PIN. Silakan verifikasi PIN terlebih dahulu.',
            ], 423);
        }

        if (! Storage::disk('local')->exists($attachment->path_file)) {
            return response()->json([
                'message' => 'Berkas lampiran tidak ditemukan.',
            ], 404);
        }

        return Storage::disk('local')->download($attachment->path_file, $attachment->nama_file);
    }

    /**
     * Menghapus lampiran catatan dari storage privat dan database.
     * URUTAN Otorisasi & Keamanan:
     * 1. ABAC: Gate::authorize('update', $note) -> tolak 403 jika bukan pemilik.
     * 2. PIN: Cek izin buka sementara -> tolak 423 (Locked) jika terkunci.
     * 3. Hapus berkas fisik dari disk 'local' dan hapus baris relasi di tabel attachments.
     */
    public function destroy(Request $request, Attachment $attachment): JsonResponse
    {
        $note = $attachment->note;

        Gate::authorize('update', $note);

        if ($note->isLockedFor($request->user())) {
            return response()->json([
                'message' => 'Catatan terkunci dengan PIN. Silakan verifikasi PIN terlebih dahulu.',
            ], 423);
        }

        if ($attachment->path_file && Storage::disk('local')->exists($attachment->path_file)) {
            Storage::disk('local')->delete($attachment->path_file);
        }

        $attachment->delete();

        return response()->json([
            'message' => 'Lampiran berhasil dihapus.',
        ], 200);
    }
}
