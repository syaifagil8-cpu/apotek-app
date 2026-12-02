<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class PeranMiddleware
{
    /** Pemakaian: ->middleware('peran:ADMIN,KARYAWAN') */
    public function handle(Request $request, Closure $next, string ...$peran): Response
    {
        $user = $request->user();
        abort_unless($user && in_array($user->role->value, $peran, true), 403, 'Anda tidak memiliki akses ke fitur ini.');

        return $next($request);
    }
}
