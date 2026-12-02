<?php

return [
    // Lama reservasi stok sebelum pesanan otomatis dibatalkan (menit)
    'kedaluwarsa_menit' => [
        'QRIS' => (int) env('APOTEK_QRIS_KEDALUWARSA_MENIT', 30),
        'TUNAI' => (int) env('APOTEK_TUNAI_KEDALUWARSA_MENIT', 1440),
    ],

    // Kombinasi metode pemenuhan => metode pembayaran yang diizinkan (KF-10)
    'kombinasi' => [
        'ANTAR' => ['QRIS', 'TUNAI'],
        'AMBIL' => ['QRIS', 'TUNAI'],
    ],

    'batas_stok_minimum' => (int) env('APOTEK_BATAS_STOK_MINIMUM', 10),

    'qris' => [
        'secret' => env('QRIS_WEBHOOK_SECRET'),
        'instruksi' => env('QRIS_INSTRUKSI', 'Pindai kode QRIS apotek dan bayar sesuai nominal pesanan.'),
        'gambar_url' => env('QRIS_GAMBAR_URL'),
    ],
];
