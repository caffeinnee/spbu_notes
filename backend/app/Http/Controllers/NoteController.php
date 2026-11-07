<?php

namespace App\Http\Controllers;

use App\Models\Note;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class NoteController extends Controller
{
    /**
     * Menampilkan daftar catatan milik pengguna yang sedang terautentikasi.
     * Sesuai SPEC: hanya catatan sendiri, paginasi, pencarian parameter 'q' dengan parameter binding.
     */
    public function index(Request $request): JsonResponse
    {
        // Query hanya catatan milik subjek yang sedang login (user_id = owner_id)
        $query = $request->user()->notes()->latest();

        // Pencarian judul/isi menggunakan parameter binding Eloquent (mencegah SQL injection)
        if ($request->filled('q')) {
            $keyword = (string) $request->input('q');
            $query->where(function ($subQuery) use ($keyword) {
                $subQuery->where('judul', 'like', '%' . $keyword . '%')
                    ->orWhere('isi', 'like', '%' . $keyword . '%');
            });
        }

        return response()->json($query->paginate(10), 200);
    }

    /**
     * Membuat catatan baru.
     * Otorisasi ABAC: Gate::authorize('create', Note::class).
     * Keamanan: user_id SELALU diambil dari pengguna login, is_pin_locked & pin_hash diabaikan (urusan Fase 4).
     */
    public function store(Request $request): JsonResponse
    {
        Gate::authorize('create', Note::class);

        $validated = $request->validate([
            'judul' => ['required', 'string', 'max:255'],
            'isi' => ['required', 'string'],
        ]);

        $note = $request->user()->notes()->create([
            'judul' => $validated['judul'],
            'isi' => $validated['isi'],
            'is_pin_locked' => false,
            'pin_hash' => null,
        ]);

        return response()->json([
            'message' => 'Catatan berhasil dibuat.',
            'note' => $note,
        ], 201);
    }

    /**
     * Menampilkan detail catatan.
     * Otorisasi ABAC: Gate::authorize('view', $note) -> tolak 403 jika user_id != owner_id.
     */
    public function show(Note $note): JsonResponse
    {
        Gate::authorize('view', $note);

        return response()->json([
            'note' => $note,
        ], 200);
    }

    /**
     * Memperbarui catatan.
     * Otorisasi ABAC: Gate::authorize('update', $note) -> tolak 403 jika user_id != owner_id.
     * Keamanan: hanya field judul dan isi yang dapat diubah lewat endpoint ini.
     */
    public function update(Request $request, Note $note): JsonResponse
    {
        Gate::authorize('update', $note);

        $validated = $request->validate([
            'judul' => ['sometimes', 'required', 'string', 'max:255'],
            'isi' => ['sometimes', 'required', 'string'],
        ]);

        $note->update($request->only(['judul', 'isi']));

        return response()->json([
            'message' => 'Catatan berhasil diperbarui.',
            'note' => $note->fresh(),
        ], 200);
    }

    /**
     * Menghapus catatan.
     * Otorisasi ABAC: Gate::authorize('delete', $note) -> tolak 403 jika user_id != owner_id.
     */
    public function destroy(Note $note): JsonResponse
    {
        Gate::authorize('delete', $note);

        $note->delete();

        return response()->json([
            'message' => 'Catatan berhasil dihapus.',
        ], 200);
    }
}
