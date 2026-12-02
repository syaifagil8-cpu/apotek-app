import 'package:intl/intl.dart';

final _rp = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

String rupiah(num v) => _rp.format(v);

const _bulan = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

String tanggalId(DateTime d) => '${d.day} ${_bulan[d.month - 1]} ${d.year}';

String jam(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Contoh: "22 Okt 2026, 14:30"
String tanggalJam(DateTime d) => '${tanggalId(d)}, ${jam(d)}';
