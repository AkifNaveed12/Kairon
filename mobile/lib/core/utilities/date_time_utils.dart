import 'package:intl/intl.dart';

/// "1h 15m", "45m", "2h".
String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  if (h == 0) return '${m}m';
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

/// "17:00 – 18:15" (24 h, as in the approved screens).
String formatTimeRange(DateTime start, DateTime end) {
  final f = DateFormat.Hm();
  return '${f.format(start)} – ${f.format(end)}';
}

/// Monday 00:00 of the week containing [day].
DateTime startOfWeek(DateTime day) {
  final d = DateTime(day.year, day.month, day.day);
  return d.subtract(Duration(days: d.weekday - DateTime.monday));
}

String greetingFor(DateTime now) => switch (now.hour) {
  < 12 => 'Good morning',
  < 17 => 'Good afternoon',
  _ => 'Good evening',
};
