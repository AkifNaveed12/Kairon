import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../plan/data/plan_repository.dart';
import '../../plan/domain/plan_models.dart';
import 'notifications_repository.dart';

const reminderLead = Duration(minutes: 10);

/// Upcoming sessions that should get a device reminder: future, outside quiet hours, category enabled.
List<ScheduleBlock> reminderTargets(TodayPlan plan, NotificationPrefs prefs, DateTime now) {
  if (prefs.disabled.contains('session_reminder')) return const [];
  return [
    for (final b in [...plan.today.sessions, ...plan.tomorrow.sessions])
      if (b.status == BlockStatus.upcoming &&
          b.start.subtract(reminderLead).isAfter(now) &&
          !prefs.isQuiet(b.start.subtract(reminderLead)))
        b,
  ];
}

/// Local (on-device) session reminders, rescheduled whenever the plan or preferences change (decision B7: no push).
final sessionRemindersProvider = FutureProvider<void>((ref) async {
  if (!ref.watch(deviceNotificationsEnabledProvider)) return;
  final plan = await ref.watch(todayPlanProvider.future);
  final prefs = await ref.watch(notificationPrefsProvider.future);
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ),
  );
  await plugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.requestNotificationsPermission();
  tzdata.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier));
  await plugin.cancelAll();
  const details = NotificationDetails(
    android: AndroidNotificationDetails('session_reminders', 'Session reminders'),
    iOS: DarwinNotificationDetails(),
  );
  for (final (i, b) in reminderTargets(plan, prefs, DateTime.now()).indexed) {
    await plugin.zonedSchedule(
      id: i,
      scheduledDate: tz.TZDateTime.from(b.start.subtract(reminderLead), tz.local),
      notificationDetails: details,
      // Inexact: no exact-alarm permission needed; a few minutes' drift is fine for a heads-up.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: '${b.title} starts in 10 minutes',
      body: 'Open Kairon to start your focus session.',
    );
  }
});
