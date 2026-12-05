import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/networking/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/kairon_sheet.dart';
import '../data/notifications_repository.dart';
import '../data/session_reminders.dart';

/// Top-bar bell with unread count; also keeps Realtime and device reminders alive while the shell is shown.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref
      ..watch(notificationsRealtimeProvider)
      ..watch(sessionRemindersProvider);
    final unread = ref.watch(notificationsProvider).value?.unread ?? 0;
    return IconButton(
      onPressed: () => showNotificationsSheet(context),
      tooltip: unread == 0 ? 'Notifications' : 'Notifications, $unread unread',
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text(unread > 9 ? '9+' : '$unread'),
        child: const Icon(Symbols.notifications),
      ),
    );
  }
}

Future<void> showNotificationsSheet(BuildContext context) =>
    showKaironSheet<void>(context, title: 'Notifications', builder: (_) => const _Feed());

class _Feed extends ConsumerWidget {
  const _Feed();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(notificationsProvider);
    final notifier = ref.read(notificationsProvider.notifier);
    return feed.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => FormErrorText(e is ApiException ? e.message : 'Couldn’t load notifications.'),
      data: (f) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (f.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: Text(
                'You’re all caught up. Kairon tells you here when your plan changes or something needs attention.',
                style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
            ),
          for (final n in f.items)
            Dismissible(
              key: ValueKey(n.id),
              direction: DismissDirection.endToStart,
              onDismissed: (_) => notifier.dismiss(n.id),
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: AppSpacing.lg),
                child: const Icon(Symbols.delete, color: AppColors.textSecondary),
              ),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  n.read ? Symbols.notifications : Symbols.notifications_unread,
                  color: n.read ? AppColors.textSecondary : AppColors.accent,
                ),
                title: Text(
                  n.title,
                  style: AppTypography.labelLg.copyWith(fontWeight: n.read ? FontWeight.w400 : FontWeight.w600),
                ),
                subtitle: n.body == null ? null : Text(n.body!, style: AppTypography.bodySm),
                onTap: () {
                  if (!n.read) notifier.markRead(n.id);
                  final link = n.deepLink;
                  Navigator.of(context).pop();
                  if (link != null) context.go(link);
                },
              ),
            ),
          if (f.unread > 0) ...[
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(onPressed: notifier.markAllRead, child: const Text('Mark all as read')),
          ],
        ],
      ),
    );
  }
}

/// Settings → Reminders & updates: per-category switches and quiet hours (profile timezone).
Future<void> showNotificationPrefsSheet(BuildContext context) => showKaironSheet<void>(
  context,
  title: 'Reminders & updates',
  intro: 'Choose what Kairon tells you about. Quiet hours hold notices until they end.',
  builder: (_) => const _Prefs(),
);

class _Prefs extends ConsumerStatefulWidget {
  const _Prefs();

  @override
  ConsumerState<_Prefs> createState() => _PrefsState();
}

class _PrefsState extends ConsumerState<_Prefs> {
  NotificationPrefs? _draft;
  bool _busy = false;
  String? _error;

  Future<void> _pick(bool start) async {
    final d = _draft!;
    final t = await showTimePicker(
      context: context,
      initialTime: (start ? d.quietStart : d.quietEnd) ?? TimeOfDay(hour: start ? 22 : 7, minute: 0),
    );
    if (t == null) return;
    setState(
      () => _draft = NotificationPrefs(
        disabled: d.disabled,
        quietStart: start ? t : d.quietStart ?? const TimeOfDay(hour: 22, minute: 0),
        quietEnd: start ? d.quietEnd ?? const TimeOfDay(hour: 7, minute: 0) : t,
      ),
    );
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(notificationsRepositoryProvider).savePreferences(_draft!);
      ref.invalidate(notificationPrefsProvider);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(notificationPrefsProvider);
    if (_draft == null) {
      final value = loaded.value;
      if (value == null) {
        return loaded.hasError
            ? const FormErrorText('Couldn’t load your preferences.')
            : const Center(child: CircularProgressIndicator());
      }
      _draft = value;
    }
    final d = _draft!;
    String fmt(TimeOfDay? t) => t == null ? '—' : t.format(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: c, value: label) in notificationCategories.entries)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(label, style: AppTypography.bodyMd),
            value: !d.disabled.contains(c),
            onChanged: (on) => setState(
              () => _draft = NotificationPrefs(
                disabled: on ? ({...d.disabled}..remove(c)) : {...d.disabled, c},
                quietStart: d.quietStart,
                quietEnd: d.quietEnd,
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Quiet hours', style: AppTypography.bodyMd),
          value: d.hasQuietHours,
          onChanged: (on) => setState(
            () => _draft = on
                ? NotificationPrefs(
                    disabled: d.disabled,
                    quietStart: const TimeOfDay(hour: 22, minute: 0),
                    quietEnd: const TimeOfDay(hour: 7, minute: 0),
                  )
                : NotificationPrefs(disabled: d.disabled),
          ),
        ),
        if (d.hasQuietHours)
          Row(
            children: [
              Expanded(
                child: OutlinedButton(onPressed: () => _pick(true), child: Text('From ${fmt(d.quietStart)}')),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: OutlinedButton(onPressed: () => _pick(false), child: Text('Until ${fmt(d.quietEnd)}')),
              ),
            ],
          ),
        if (_error != null) ...[const SizedBox(height: AppSpacing.md), FormErrorText(_error!)],
        const SizedBox(height: AppSpacing.lg),
        SheetSubmitButton(label: 'Save', busy: _busy, onPressed: _save),
      ],
    );
  }
}
