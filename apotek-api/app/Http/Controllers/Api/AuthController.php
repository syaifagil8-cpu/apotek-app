<?php

namespace App\Http\Controllers\Api;

use App\Enums\Peran;
use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    // KF-01
    public function register(Request $r)
    {
        $d = $r->validate([
            'nama' => 'required|string|max:255',
            'email' => 'required|email|max:255|unique:users,email',
            'password' => 'required|string|min:8|confirmed',
            'no_telepon' => 'nullable|string|max:20',
            'alamat' => 'nullable|string',
        ]);

        $user = User::create($d + ['role' => Peran::PELANGGAN]); // role selalu PELANGGAN

        return response()->json(['user' => $user, 'token' => $user->createToken('mobile')->plainTextToken], 201);
    }

    // KF-02, KF-17
    public function login(Request $r)
    {
        $d = $r->validate([
            'email' => 'required|email',
            'password' => 'required|string',
            'nama_perangkat' => 'nullable|string|max:100',
        ]);

        $user = User::where('email', $d['email'])->first();
        if (!$user || !Hash::check($d['password'], $user->password)) {
            throw ValidationException::withMessages(['email' => 'Email atau password salah.']);
        }
        // Dicek setelah password benar, supaya status akun tidak bocor ke orang yang menebak password
        if (!$user->aktif) {
            throw ValidationException::withMessages(['email' => 'Akun ini dinonaktifkan. Hubungi admin apotek.']);
        }

        return ['user' => $user, 'token' => $user->createToken($d['nama_perangkat'] ?? 'perangkat')->plainTextToken];
    }

    public function logout(Request $r)
    {
        $r->user()->currentAccessToken()->delete();

        return response()->json(['message' => 'Berhasil logout.']);
    }

    // KF-14
    public function profil(Request $r)
    {
        return $r->user();
    }

    public function updateProfil(Request $r)
    {
        $d = $r->validate([
            'nama' => 'sometimes|required|string|max:255',
            'no_telepon' => 'nullable|string|max:20',
            'alamat' => 'nullable|string',
            'password' => 'sometimes|string|min:8|confirmed',
            'password_lama' => 'required_with:password|current_password:sanctum',
        ]);

        $r->user()->update(Arr::except($d, ['password_lama']));

        return $r->user()->fresh();
    }
}
