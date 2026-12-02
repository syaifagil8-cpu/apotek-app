<?php

namespace App\Http\Controllers\Api\Admin;

use App\Enums\Peran;
use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class PenggunaController extends Controller
{
    private const EMAIL_UMUM = 'umum@apotek.local'; // akun sistem untuk penjualan kasir, tidak ditampilkan & tidak boleh diubah

    // ?staf=1 (admin + karyawan) | ?role=KARYAWAN | ?aktif=1 | ?q=nama atau email
    public function index(Request $r)
    {
        return User::where('email', '!=', self::EMAIL_UMUM)
            ->withCount('pesanan')
            ->when($r->boolean('staf'), fn ($q) => $q->whereIn('role', [Peran::ADMIN->value, Peran::KARYAWAN->value]))
            ->when($r->query('role'), fn ($q, $v) => $q->where('role', $v))
            ->when($r->has('aktif'), fn ($q) => $q->where('aktif', $r->boolean('aktif')))
            ->when($r->query('q'), fn ($q, $v) => $q->where(
                fn ($w) => $w->where('nama', 'like', "%{$v}%")->orWhere('email', 'like', "%{$v}%")
            ))
            ->orderBy('nama')
            ->paginate(20);
    }

    // Membuat akun ADMIN / KARYAWAN (pelanggan mendaftar sendiri lewat /register)
    public function store(Request $r)
    {
        $d = $r->validate([
            'nama' => 'required|string|max:255',
            'email' => 'required|email|max:255|unique:users,email',
            'password' => 'required|string|min:8',
            'no_telepon' => 'nullable|string|max:20',
            'alamat' => 'nullable|string',
            'role' => ['required', Rule::in([Peran::ADMIN->value, Peran::KARYAWAN->value])],
        ]);

        return response()->json(User::create($d)->fresh(), 201);
    }

    // Ubah data staf
    public function update(Request $r, User $user)
    {
        $this->lindungi($user);
        $this->stafSaja($user);

        $d = $r->validate([
            'nama' => 'sometimes|required|string|max:255',
            'email' => ['sometimes', 'required', 'email', 'max:255', Rule::unique('users', 'email')->ignore($user->id)],
            'no_telepon' => 'nullable|string|max:20',
            'alamat' => 'nullable|string',
            'role' => ['sometimes', Rule::in([Peran::ADMIN->value, Peran::KARYAWAN->value])],
        ]);

        $peranBerubah = isset($d['role']) && $d['role'] !== $user->role->value;
        if ($peranBerubah) {
            abort_if($user->id === $r->user()->id, 422, 'Anda tidak dapat mengubah peran akun sendiri.');
            if ($user->role === Peran::ADMIN) {
                $this->pastikanAdaAdminLain($user);
            }
        }

        $user->update($d);

        if ($peranBerubah) {
            $user->tokens()->delete(); // hak akses baru berlaku setelah login ulang
        }

        return $user->fresh();
    }

    // Aktifkan / nonaktifkan akun. Nonaktif = tidak bisa login dan semua sesi dihentikan.
    public function ubahStatus(Request $r, User $user)
    {
        $d = $r->validate(['aktif' => 'required|boolean']);
        $aktif = (bool) $d['aktif'];

        $this->lindungi($user);
        abort_if($user->id === $r->user()->id, 422, 'Anda tidak dapat menonaktifkan akun sendiri.');
        if (!$aktif && $user->role === Peran::ADMIN) {
            $this->pastikanAdaAdminLain($user);
        }

        $user->update(['aktif' => $aktif]);
        if (!$aktif) {
            $user->tokens()->delete();
        }

        return $user->fresh();
    }

    // Reset password staf. Semua sesi login pengguna itu dihentikan.
    public function resetPassword(Request $r, User $user)
    {
        $this->lindungi($user);
        $this->stafSaja($user);
        abort_if($user->id === $r->user()->id, 422, 'Untuk mengganti password sendiri, gunakan menu ganti password akun.');

        $d = $r->validate(['password' => 'required|string|min:8']);

        $user->update(['password' => $d['password']]); // di-hash otomatis oleh model
        $user->tokens()->delete();

        return response()->json(['message' => 'Password direset. Semua sesi login pengguna ini dihentikan.']);
    }

    // ================= Bantu =================
    private function lindungi(User $user): void
    {
        abort_if($user->email === self::EMAIL_UMUM, 403, 'Akun sistem tidak dapat diubah.');
    }

    private function stafSaja(User $user): void
    {
        abort_unless(
            in_array($user->role, [Peran::ADMIN, Peran::KARYAWAN], true),
            422,
            'Hanya data staf (admin dan karyawan) yang dapat diubah dari sini.'
        );
    }

    private function pastikanAdaAdminLain(User $user): void
    {
        $ada = User::where('role', Peran::ADMIN->value)
            ->where('aktif', true)
            ->where('id', '!=', $user->id)
            ->exists();

        abort_unless($ada, 422, 'Harus tersisa minimal satu admin aktif.');
    }
}
