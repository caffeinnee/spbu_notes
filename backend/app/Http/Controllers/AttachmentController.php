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
     * Otorisasi ABAC: Gate::authorize('viewAttachment', $note).
     */
    public function index(Note $note): JsonResponse
    {
        Gate::authorize('viewAttachment', $note);

        $attachments = $note->attachments()->latest()->get();

        return response()->json([
            'attachments' => $attachments,
        ], 200);
    }

    /**
     * Mengunggah lampiran baru pada catatan.
     * Otorisasi ABAC: Gate::authorize('uploadAttachment', $note).
     * Keamanan:
     * - Validasi tipe konten nyata (MIME type) & ekstensi: foto (jpg/jpeg/png), dokumen (pdf/docx/xlsx).
     * - Maksimal ukuran 5 MB (5120 KB).
     * - jenis_file ditentukan di server.
     * - Disimpan di disk PRIVAT ('local') dengan nama file acak (hashName).
     * - path_file disembunyikan dari response JSON.
     */
    public function store(Request $request, Note $note): JsonResponse
    {
        Gate::authorize('uploadAttachment', $note);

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
     * Otorisasi ABAC: Gate::authorize('viewAttachment', $note).
     */
    public function download(Attachment $attachment): StreamedResponse|JsonResponse
    {
        $note = $attachment->note;

        // Otorisasi melalui catatan induk
        Gate::authorize('viewAttachment', $note);

        if (! Storage::disk('local')->exists($attachment->path_file)) {
            return response()->json([
                'message' => 'Berkas lampiran tidak ditemukan.',
            ], 404);
        }

        return Storage::disk('local')->download($attachment->path_file, $attachment->nama_file);
    }
}
