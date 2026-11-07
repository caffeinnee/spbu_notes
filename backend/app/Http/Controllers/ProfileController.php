<?php

namespace App\Http\Controllers;

use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\Rule;

class ProfileController extends Controller
{
    /**
     * Lihat profil pengguna sendiri.
     */
    public function show(Request $request): JsonResponse
    {
        return response()->json([
            'user' => $request->user(),
        ], 200);
    }

    /**
     * Perbarui profil pengguna sendiri.
     * Sesuai SPEC: role TIDAK BOLEH bisa diubah lewat endpoint ini.
     * Password (jika diisi) di-hash menggunakan Hash::make.
     */
    public function update(Request $request): JsonResponse
    {
        $user = $request->user();

        $validated = $request->validate([
            'username' => ['sometimes', 'required', 'string', 'max:255', Rule::unique('users', 'username')->ignore($user->id)],
            'nama_lengkap' => ['sometimes', 'required', 'string', 'max:255'],
            'jenis_kelamin' => ['sometimes', 'required', 'string', 'max:20'],
            'kota_asal' => ['sometimes', 'required', 'string', 'max:255'],
            'nomor_hp' => ['sometimes', 'required', 'string', 'max:20'],
            'email' => ['sometimes', 'required', 'string', 'email', 'max:255', Rule::unique('users', 'email')->ignore($user->id)],
            'password' => ['sometimes', 'nullable', 'string', 'min:6'],
        ]);

        // Ambil hanya atribut profil yang diizinkan (role secara eksplisit diabaikan)
        $updateData = $request->only([
            'username',
            'nama_lengkap',
            'jenis_kelamin',
            'kota_asal',
            'nomor_hp',
            'email',
        ]);

        // Jika ada pembaruan password, simpan sebagai hash bcrypt
        if ($request->filled('password')) {
            $updateData['password'] = Hash::make($request->input('password'));
        }

        $user->update($updateData);

        return response()->json([
            'message' => 'Profil berhasil diperbarui.',
            'user' => $user->fresh(),
        ], 200);
    }
}
