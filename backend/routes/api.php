<?php

use App\Http\Controllers\AttachmentController;
use App\Http\Controllers\AuthController;
use App\Http\Controllers\MonitoringController;
use App\Http\Controllers\NoteController;
use App\Http\Controllers\ProfileController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| Public Routes (Autentikasi)
|--------------------------------------------------------------------------
*/
Route::post('/register', [AuthController::class, 'register']);
Route::post('/login', [AuthController::class, 'login']);

/*
|--------------------------------------------------------------------------
| Protected Routes (Sanctum)
|--------------------------------------------------------------------------
*/
Route::middleware('auth:sanctum')->group(function () {
    // Autentikasi & Profil
    Route::post('/logout', [AuthController::class, 'logout']);
    Route::get('/profile', [ProfileController::class, 'show']);
    Route::put('/profile', [ProfileController::class, 'update']);
    Route::patch('/profile', [ProfileController::class, 'update']);

    // Keamanan PIN Catatan & Verifikasi (Fase 4)
    Route::post('/notes/{note}/pin', [NoteController::class, 'setPin']);
    Route::post('/notes/{note}/verify-pin', [NoteController::class, 'verifyPin']);
    Route::delete('/notes/{note}/pin', [NoteController::class, 'removePin']);

    // Catatan Operasional (CRUD + Pencarian dengan ABAC)
    Route::apiResource('notes', NoteController::class);

    // Lampiran Catatan Operasional (Foto & Dokumen di Private Disk)
    Route::get('/notes/{note}/attachments', [AttachmentController::class, 'index']);
    Route::post('/notes/{note}/attachments', [AttachmentController::class, 'store']);
    Route::get('/attachments/{attachment}/download', [AttachmentController::class, 'download']);
    Route::delete('/attachments/{attachment}', [AttachmentController::class, 'destroy']);

    // Menu Monitoring Khusus Admin/Manager (Fase 5 - Read-Only)
    Route::prefix('monitoring')->group(function () {
        Route::get('/notes', [MonitoringController::class, 'index']);
        Route::get('/notes/{note}', [MonitoringController::class, 'show']);
        Route::get('/notes/{note}/attachments', [MonitoringController::class, 'attachments']);
        Route::get('/attachments/{attachment}/download', [MonitoringController::class, 'download']);
        Route::get('/notes/{note}/attachments/{attachment}/download', [MonitoringController::class, 'downloadScoped']);
    });
});
