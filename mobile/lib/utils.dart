String two(int n) => n.toString().padLeft(2, '0');
String fmtClock(Duration d) =>
    '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
String fmtHM(int seconds) {
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  return h > 0 ? '${h}h ${two(m)}m' : '${m}m';
}
String fmtDate(DateTime d) => '${two(d.day)}/${two(d.month)}/${d.year}';
