<?php

namespace App\Http\Controllers;

use App\Models\Note;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Hash;

class NoteController extends Controller
{
    /**
     * Menampilkan daftar catatan milik pengguna yang sedang terautentikasi.
     * Sesuai SPEC:
     * - Hanya catatan milik sendiri (user_id = owner_id).
     * - Paginasi default 10 per halaman.
     * - Parameter 'q': pencarian kata kunci pada judul & isi untuk catatan biasa;
     *   namun untuk catatan terkunci HANYA mencocokkan judul (isi tidak dicocokkan).
     * - Catatan terkunci menyembunyikan 'isi' (hanya menampilkan id, judul, is_pin_locked, timestamp).
     */
    public function index(Request $request): JsonResponse
    {
        $query = $request->user()->notes()->latest();

        if ($request->filled('q')) {
            $keyword = (string) $request->input('q');
            $query->where(function ($subQuery) use ($keyword) {
                // Judul dicocokkan untuk semua catatan
                $subQuery->where('judul', 'like', '%' . $keyword . '%')
                    // Isi HANYA dicocokkan pada catatan yang TIDAK terkunci PIN
                    ->orWhere(function ($isiQuery) use ($keyword) {
                        $isiQuery->where('isi', 'like', '%' . $keyword . '%')
                            ->where('is_pin_locked', false);
                    });
            });
        }

        $paginated = $query->paginate(10);

        // Sembunyikan 'isi' pada catatan yang terkunci PIN dari daftar
        $paginated->through(function ($note) {
            if ($note->is_pin_locked) {
                $note->makeHidden('isi');
            }

            return $note;
        });

        return response()->json($paginated, 200);
    }

    /**
     * Membuat catatan baru.
     * Otorisasi ABAC: Gate::authorize('create', Note::class).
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
     * URUTAN Otorisasi & Keamanan:
     * 1. ABAC: Gate::authorize('view', $note) -> tolak 403 jika bukan pemilik.
     * 2. PIN: Cek apakah catatan terkunci & belum ada izin buka sementara di Cache -> tolak 423 (Locked).
     */
    public function show(Request $request, Note $note): JsonResponse
    {
        Gate::authorize('view', $note);

        if ($note->isLockedFor($request->user())) {
            return response()->json([
                'message' => 'Catatan terkunci dengan PIN. Silakan verifikasi PIN terlebih dahulu.',
            ], 423);
        }

        return response()->json([
            'note' => $note,
        ], 200);
    }

    /**
     * Memperbarui catatan.
     * URUTAN Otorisasi & Keamanan:
     * 1. ABAC: Gate::authorize('update', $note) -> tolak 403 jika bukan pemilik.
     * 2. PIN: Cek izin buka sementara -> tolak 423 (Locked) jika terkunci.
     */
    public function update(Request $request, Note $note): JsonResponse
    {
        Gate::authorize('update', $note);

        if ($note->isLockedFor($request->user())) {
            return response()->json([
                'message' => 'Catatan terkunci dengan PIN. Silakan verifikasi PIN terlebih dahulu.',
            ], 423);
        }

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
     * URUTAN Otorisasi & Keamanan:
     * 1. ABAC: Gate::authorize('delete', $note) -> tolak 403 jika bukan pemilik.
     * 2. PIN: Cek izin buka sementara -> tolak 423 (Locked) jika terkunci.
     */
    public function destroy(Request $request, Note $note): JsonResponse
    {
        Gate::authorize('delete', $note);

        if ($note->isLockedFor($request->user())) {
            return response()->json([
                'message' => 'Catatan terkunci dengan PIN. Silakan verifikasi PIN terlebih dahulu.',
            ], 423);
        }

        $note->delete();

        return response()->json([
            'message' => 'Catatan berhasil dihapus.',
        ], 200);
    }

    /**
     * Aktivasi PIN pada catatan (Fase 4).
     * Otorisasi ABAC: Hanya pemilik yang diizinkan (Gate::authorize('update', $note)).
     * Sesuai ketentuan:
     * - Field pin: 4 sampai 6 digit angka.
     * - Jika catatan sudah terkunci: tolak dengan HTTP 409 Conflict (PIN tidak bisa ditimpa).
     * - Disimpan sebagai hash bcrypt (Hash::make).
     */
    public function setPin(Request $request, Note $note): JsonResponse
    {
        Gate::authorize('update', $note);

        if ($note->is_pin_locked) {
            return response()->json([
                'message' => 'Catatan sudah terkunci dengan PIN.',
            ], 409);
        }

        $request->validate([
            'pin' => ['required', 'string', 'regex:/^[0-9]{4,6}$/'],
        ], [
            'pin.regex' => 'PIN harus berupa 4 sampai 6 digit angka.',
        ]);

        $note->update([
            'is_pin_locked' => true,
            'pin_hash' => Hash::make($request->input('pin')),
        ]);

        return response()->json([
            'message' => 'PIN catatan berhasil diaktifkan.',
            'note' => $note->fresh(),
        ], 200);
    }

    /**
     * Verifikasi PIN catatan dengan Rate Limiting (Fase 4).
     * URUTAN EVALUASI:
     * 1. ABAC: Cek kepemilikan dulu (Gate::authorize('view', $note)).
     *    Jika bukan pemilik: tolak 403, dan JANGAN menambah penghitung gagal.
     * 2. Rate Limiting: Cek apakah terkunci 5 menit akibat 3 kali kesalahan berturut-turut.
     *    Jika terkunci: tolak 429 beserta sisa detik, dan penghitung tidak bertambah.
     * 3. Hash::check:
     *    - Jika benar: hapus penghitung gagal, buat izin buka sementara di Cache (TTL 5 menit).
     *    - Jika salah: tambah penghitung gagal. Pada kesalahan ke-3, kunci verifikasi selama 5 menit (429).
     */
    public function verifyPin(Request $request, Note $note): JsonResponse
    {
        // 1. Evaluasi ABAC terlebih dahulu
        Gate::authorize('view', $note);

        if (! $note->is_pin_locked) {
            return response()->json([
                'message' => 'Catatan ini tidak terkunci PIN.',
            ], 400);
        }

        $request->validate([
            'pin' => ['required', 'string'],
        ]);

        $userId = $request->user()->id;
        $noteId = $note->id;
        $lockoutKey = "pin_lockout:{$userId}:{$noteId}";
        $attemptsKey = "pin_attempts:{$userId}:{$noteId}";
        $unlockKey = "pin_unlocked:{$userId}:{$noteId}";

        // 2. Evaluasi status Rate Limiting Lockout
        if (Cache::has($lockoutKey)) {
            $lockoutUntil = (int) Cache::get($lockoutKey);
            $remainingSeconds = max(1, $lockoutUntil - now()->timestamp);

            return response()->json([
                'message' => 'Verifikasi PIN terkunci selama 5 menit karena 3 kali kesalahan. Silakan coba lagi nanti.',
                'retry_after_seconds' => $remainingSeconds,
            ], 429);
        }

        // 3. Verifikasi PIN dengan Hash::check
        if (Hash::check($request->input('pin'), $note->pin_hash)) {
            // PIN Benar: hapus penghitung gagal dan beri izin buka sementara 5 menit (300 detik)
            Cache::forget($attemptsKey);
            Cache::put($unlockKey, true, now()->addMinutes(5));

            return response()->json([
                'message' => 'Verifikasi PIN berhasil.',
            ], 200);
        }

        // PIN Salah: hitung kegagalan
        $attempts = (int) Cache::get($attemptsKey, 0) + 1;

        if ($attempts >= 3) {
            // Kesalahan ke-3: kunci selama 5 menit
            Cache::forget($attemptsKey);
            $lockoutUntil = now()->addMinutes(5)->timestamp;
            Cache::put($lockoutKey, $lockoutUntil, now()->addMinutes(5));

            return response()->json([
                'message' => 'PIN salah 3 kali. Verifikasi dikunci selama 5 menit.',
                'retry_after_seconds' => 300,
            ], 429);
        }

        Cache::put($attemptsKey, $attempts, now()->addMinutes(10));

        return response()->json([
            'message' => 'PIN yang dimasukkan salah.',
            'attempts' => $attempts,
            'remaining_attempts' => 3 - $attempts,
        ], 422);
    }

    /**
     * Menonaktifkan PIN pada catatan.
     * URUTAN EVALUASI:
     * 1. ABAC: Hanya pemilik sah yang diizinkan (Gate::authorize('update', $note)).
     * 2. Pastikan catatan memang sedang terkunci PIN.
     * 3. Rate Limiting & Hash::check: Wajib memverifikasi PIN saat ini sebelum menonaktifkan.
     * 4. Set is_pin_locked = false, pin_hash = null, dan bersihkan cache verifikasi.
     */
    public function removePin(Request $request, Note $note): JsonResponse
    {
        Gate::authorize('update', $note);

        if (! $note->is_pin_locked) {
            return response()->json([
                'message' => 'Catatan ini tidak terkunci PIN.',
            ], 400);
        }

        $request->validate([
            'pin' => ['required', 'string'],
        ]);

        $userId = $request->user()->id;
        $noteId = $note->id;
        $lockoutKey = "pin_lockout:{$userId}:{$noteId}";
        $attemptsKey = "pin_attempts:{$userId}:{$noteId}";
        $unlockKey = "pin_unlocked:{$userId}:{$noteId}";

        if (Cache::has($lockoutKey)) {
            $lockoutUntil = (int) Cache::get($lockoutKey);
            $remainingSeconds = max(1, $lockoutUntil - now()->timestamp);

            return response()->json([
                'message' => 'Verifikasi PIN terkunci selama 5 menit karena 3 kali kesalahan. Silakan coba lagi nanti.',
                'retry_after_seconds' => $remainingSeconds,
            ], 429);
        }

        if (Hash::check($request->input('pin'), $note->pin_hash)) {
            Cache::forget($attemptsKey);
            Cache::forget($unlockKey);

            $note->update([
                'is_pin_locked' => false,
                'pin_hash' => null,
            ]);

            return response()->json([
                'message' => 'PIN catatan berhasil dinonaktifkan.',
                'note' => $note->fresh(),
            ], 200);
        }

        $attempts = (int) Cache::get($attemptsKey, 0) + 1;

        if ($attempts >= 3) {
            Cache::forget($attemptsKey);
            $lockoutUntil = now()->addMinutes(5)->timestamp;
            Cache::put($lockoutKey, $lockoutUntil, now()->addMinutes(5));

            return response()->json([
                'message' => 'PIN salah 3 kali. Verifikasi dikunci selama 5 menit.',
                'retry_after_seconds' => 300,
            ], 429);
        }

        Cache::put($attemptsKey, $attempts, now()->addMinutes(10));

        return response()->json([
            'message' => 'PIN yang dimasukkan salah.',
            'attempts' => $attempts,
            'remaining_attempts' => 3 - $attempts,
        ], 422);
    }
}
