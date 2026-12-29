/// Indian digit grouping: 1234567 -> ₹12,34,567
String money(int value) {
  var digits = value.abs().toString();
  if (digits.length > 3) {
    var head = digits.substring(0, digits.length - 3);
    final tail = digits.substring(digits.length - 3);
    final parts = <String>[];
    while (head.length > 2) {
      parts.insert(0, head.substring(head.length - 2));
      head = head.substring(0, head.length - 2);
    }
    parts.insert(0, head);
    digits = '${parts.join(',')},$tail';
  }
  return '${value < 0 ? '-' : ''}₹$digits';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String dayLabel(DateTime t) {
  final now = DateTime.now();
  bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
  if (sameDay(t, now)) return 'Today';
  if (sameDay(t, DateTime(now.year, now.month, now.day - 1))) return 'Yesterday';
  return '${t.day} ${_months[t.month - 1]} ${t.year}';
}

String timeLabel(DateTime t) {
  final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$hour:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
}

String groupCard(String number) =>
    number.replaceAllMapped(RegExp(r'.{4}'), (m) => '${m[0]} ').trim();
