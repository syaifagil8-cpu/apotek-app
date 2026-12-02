<?php

use Illuminate\Support\Facades\Schedule;

// Butuh cron: * * * * * cd /path/ke/proyek && php artisan schedule:run >> /dev/null 2>&1
Schedule::command('pesanan:kedaluwarsakan')->everyMinute()->withoutOverlapping();
