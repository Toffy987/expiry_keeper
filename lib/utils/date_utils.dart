DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

DateTime _utcDate(DateTime d) => DateTime.utc(d.year, d.month, d.day);

int daysBetween(DateTime from, DateTime to) => _utcDate(to).difference(_utcDate(from)).inDays;

DateTime addMonths(DateTime d, int months) {
  final total = d.month - 1 + months;
  final y = d.year + total ~/ 12;
  final m = total % 12 + 1;
  final last = DateTime(y, m + 1, 0).day;
  return DateTime(y, m, d.day > last ? last : d.day);
}

DateTime endOfMonth(int y, int m) => DateTime(y, m + 1, 0);

const thMonths = ['', 'ม.ค.', 'ก.พ.', 'มี.ค.', 'เม.ย.', 'พ.ค.', 'มิ.ย.',
  'ก.ค.', 'ส.ค.', 'ก.ย.', 'ต.ค.', 'พ.ย.', 'ธ.ค.'];

String thDate(DateTime? d) => d == null
    ? '-'
    : '${d.day} ${thMonths[d.month]} ${((d.year + 543) % 100).toString().padLeft(2, '0')}';

String thDateLong(DateTime d) => '${d.day} ${thMonths[d.month]} ${d.year + 543}';

String hhmm(int h, int m) => '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
