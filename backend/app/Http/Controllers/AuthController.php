<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    /**
     * Registrasi pengguna baru.
     * Sesuai SPEC Aturan Wajib 2: role SELALU dipaksa 'karyawan', abaikan input role.
     * Sesuai SPEC Aturan Wajib 3: password di-hash dengan Hash::make (bcrypt).
     */
    public function register(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'username' => ['required', 'string', 'max:255', 'unique:users,username'],
            'nama_lengkap' => ['required', 'string', 'max:255'],
            'jenis_kelamin' => ['required', 'string', 'max:20'],
            'kota_asal' => ['required', 'string', 'max:255'],
            'nomor_hp' => ['required', 'string', 'max:20'],
            'email' => ['required', 'string', 'email', 'max:255', 'unique:users,email'],
            'password' => ['required', 'string', 'min:6'],
        ]);

        // Keamanan: Paksa role menjadi karyawan, cegah eskalasi hak akses dari request
        $user = User::create([
            'username' => $validated['username'],
            'nama_lengkap' => $validated['nama_lengkap'],
            'jenis_kelamin' => $validated['jenis_kelamin'],
            'kota_asal' => $validated['kota_asal'],
            'nomor_hp' => $validated['nomor_hp'],
            'email' => $validated['email'],
            'role' => 'karyawan',
            'password' => Hash::make($validated['password']),
        ]);

        // Buat token Sanctum untuk pengguna baru
        $token = $user->createToken('auth_token')->plainTextToken;

        return response()->json([
            'message' => 'Registrasi berhasil.',
            'token' => $token,
            'token_type' => 'Bearer',
            'user' => $user,
        ], 201);
    }

    /**
     * Login pengguna.
     * Menerima identifier berupa email ATAU username, plus password.
     * Sesuai SPEC Bagian 6: jika salah, kembalikan pesan generik status 401.
     */
    public function login(Request $request): JsonResponse
    {
        $identifier = $request->input('identifier') ?? $request->input('username') ?? $request->input('email');
        $password = $request->input('password');

        if (! $identifier || ! $password) {
            return response()->json([
                'message' => 'Email/Username dan kata sandi wajib diisi.',
            ], 422);
        }

        // Cari berdasarkan email ATAU username
        $user = User::where('email', $identifier)
            ->orWhere('username', $identifier)
            ->first();

        // Verifikasi keberadaan user dan kecocokan hash bcrypt password
        if (! $user || ! Hash::check($password, $user->password)) {
            return response()->json([
                'message' => 'Kredensial yang diberikan tidak cocok dengan data kami.',
            ], 401);
        }

        // Terbitkan token Sanctum
        $token = $user->createToken('auth_token')->plainTextToken;

        return response()->json([
            'message' => 'Login berhasil.',
            'token' => $token,
            'token_type' => 'Bearer',
            'user' => $user,
        ], 200);
    }

    /**
     * Logout pengguna.
     * Mencabut personal access token yang sedang aktif.
     */
    public function logout(Request $request): JsonResponse
    {
        // Hapus token yang digunakan pada request saat ini
        $request->user()->currentAccessToken()->delete();

        return response()->json([
            'message' => 'Berhasil logout.',
        ], 200);
    }
}
