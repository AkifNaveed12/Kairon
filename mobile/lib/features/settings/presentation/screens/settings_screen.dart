import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../app/session.dart';
import '../../../../app/workspace_shell.dart';
import '../../../../core/routing/app_router.dart';
import '../../../../core/sync/sync_controller.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import 'package:file_picker/file_picker.dart';

import '../../../../core/networking/api_client.dart';
import '../../../profile/presentation/profile_avatar.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/domain/auth_models.dart';
import '../../../onboarding/presentation/controllers/onboarding_controller.dart';
import '../../../profile/data/profile_repository.dart';
import '../../data/integrations_repository.dart';
import '../../../resources/presentation/youtube_sheet.dart';
import '../widgets/github_sheet.dart';
import '../widgets/google_calendar_sheet.dart';
import '../../../analytics/presentation/analytics_sheet.dart';
import '../../../notifications/presentation/notifications_sheet.dart';
import '../../../personalization/presentation/personalization_sheet.dart';
import '../../../plan/presentation/widgets/reschedule_sheet.dart';
import '../widgets/notion_sheet.dart';
import '../widgets/planning_preferences_sheet.dart';
import '../widgets/youtube_key_sheet.dart';

/// Settings tab (DESIGN.md §15): grouped, calm, no backend configuration exposed.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    await endSession(ref);
    if (context.mounted) context.go(AppRoutes.welcome);
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Symbols.delete_forever, color: AppColors.error),
        title: Text('Delete your account?', style: AppTypography.headlineSm),
        content: Text(
          'This permanently deletes your goals, roadmaps, plans, sessions and history. It can’t be undone.',
          style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await endSession(ref, deleteAccount: true);
      if (context.mounted) context.go(AppRoutes.welcome);
      messenger.showSnackBar(const SnackBar(content: Text('Your account was deleted.')));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Couldn’t delete your account. Your data is safe. Try again.')),
      );
    }
  }

  Future<void> _exportData(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Preparing your data…')));
    try {
      final bytes = await ref.read(profileRepositoryProvider).exportData();
      final today = DateTime.now().toIso8601String().substring(0, 10);
      final saved = await FilePicker.saveFile(
        fileName: 'kairon-export-$today.json',
        bytes: bytes,
        mimeType: 'application/json',
      );
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(saved == null ? 'Export cancelled.' : 'Your data was saved.')));
    } on ApiException catch (e) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider);
    final domains = ref.watch(onboardingControllerProvider.select((d) => d.domains));
    final prefs = ref.watch(profileProvider).value?.preferences ?? const PlanningPreferences();
    final syncState = ref.watch(syncControllerProvider);
    final integrations = ref.watch(integrationsProvider).value ?? const <IntegrationStatusItem>[];
    IntegrationStatusItem integration(String provider) =>
        integrations.where((i) => i.provider == provider).firstOrNull ??
        IntegrationStatusItem(provider: provider, status: 'disconnected');
    final googleCal = integration('google_calendar');

    return Scaffold(
      appBar: const WorkspaceRootAppBar(tab: WorkspaceTab.settings),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, AppSpacing.xxl),
        children: [
          Text('Settings', style: AppTypography.headlineLg),
          const SizedBox(height: AppSpacing.lg),
          _ProfileCard(user: user, onTap: () => context.push(AppRoutes.editProfile)),
          _Section(
            title: 'Account',
            rows: [
              _Row(
                icon: Symbols.person,
                title: 'Signed in with',
                value: switch (user?.provider) {
                  AuthProvider.google => 'Google',
                  AuthProvider.email => 'Email',
                  null => '—',
                },
              ),
            ],
          ),
          // Everything set up during sign-up can be changed here; the server re-plans after each change.
          _Section(
            title: 'Update my plan',
            rows: [
              _Row(
                icon: Symbols.calendar_month,
                title: 'Timetable',
                value: 'Upload a new one or edit classes',
                onTap: () => context.push('${AppRoutes.onboardingTimetable}?edit=1&replace=1'),
              ),
              _Row(
                icon: Symbols.routine,
                title: 'Daily routines & sleep',
                value: 'Dinner, gym, bedtime and other fixed times',
                onTap: () => context.push('${AppRoutes.onboardingRoutine}?edit=1'),
              ),
              _Row(
                icon: Symbols.flag,
                title: 'Goals & roadmaps',
                value: 'Add, change or import',
                onTap: () => context.go(AppRoutes.goals),
              ),
              _Row(
                icon: Symbols.autorenew,
                title: 'Rebuild my plan',
                value: 'Re-plan upcoming sessions around every change',
                onTap: () => showHorizonRescheduleSheet(
                  context,
                  ref,
                  title: 'Rebuild my plan',
                  intro:
                      'Re-plans all upcoming sessions around your current timetable, routines and goals. '
                      'Completed work, fixed times and locked sessions stay as they are.',
                ),
              ),
            ],
          ),
          _Section(
            title: 'Planning',
            rows: [
              _Row(
                icon: Symbols.adjust,
                title: 'Life areas',
                value: domains.isEmpty ? 'Not set' : domains.map((d) => d.shortLabel).join(', '),
                onTap: () => context.push('${AppRoutes.onboardingDomains}?edit=1'),
              ),
              _Row(
                icon: Symbols.tune,
                title: 'Planning preferences',
                value: prefs.summaryLabel,
                onTap: () => showPlanningPreferencesSheet(context, ref, initial: prefs),
              ),
              _Row(
                icon: Symbols.insights,
                title: 'Adaptive personalization',
                value: 'Session pace & preferred windows',
                onTap: () => showPersonalizationSheet(context),
              ),
              _Row(
                icon: Symbols.bar_chart,
                title: 'Progress & analytics',
                value: 'Planned vs completed · adherence',
                onTap: () => showAnalyticsSheet(context),
              ),
              _Row(
                icon: syncState.isOffline ? Symbols.cloud_off : Symbols.sync,
                title: 'Offline sync',
                value: syncState.hasBanner ? syncState.bannerTitle() : 'Synced · ${syncState.lastSyncedLabel()}',
                onTap: () => ref.read(syncControllerProvider.notifier).flush(forceRetryFailed: true),
              ),
            ],
          ),
          _Section(
            title: 'Notifications',
            rows: [
              _Row(
                icon: Symbols.notifications,
                title: 'Reminders & updates',
                value: 'Sessions, deadlines, plan changes',
                onTap: () => showNotificationPrefsSheet(context),
              ),
            ],
          ),
          _Section(
            title: 'Integrations',
            footnote: 'Optional. Kairon works fully without them, and you can disconnect anytime.',
            rows: [
              _Row(
                icon: Symbols.calendar_month,
                title: 'Google Calendar',
                value: googleCal.statusLabel,
                onTap: () => showGoogleCalendarSheet(context),
              ),
              _Row(
                icon: Symbols.code,
                title: 'GitHub',
                value: integration('github').statusLabel,
                onTap: () => showGitHubSheet(context),
              ),
              _Row(
                icon: Symbols.description,
                title: 'Notion',
                value: integration('notion').statusLabel,
                onTap: () => showNotionSheet(context),
              ),
              _Row(
                icon: Symbols.smart_display,
                title: 'YouTube',
                value: integration('youtube').isConnected ? 'Search videos' : 'Not available',
                onTap: () => showYouTubeSheet(context),
              ),
              _Row(
                icon: Symbols.key,
                title: 'YouTube API key',
                value: 'Optional · use your own quota',
                onTap: () => showYouTubeKeySheet(context),
              ),
            ],
          ),
          _Section(
            title: 'Privacy & data',
            rows: [
              _Row(icon: Symbols.shield_lock, title: 'Privacy policy', onTap: () => context.push(AppRoutes.privacy)),
              _Row(icon: Symbols.gavel, title: 'Terms of service', onTap: () => context.push(AppRoutes.terms)),
              _Row(
                icon: Symbols.download,
                title: 'Export my data',
                value: 'Download a JSON copy',
                onTap: () => _exportData(context, ref),
              ),
            ],
          ),
          _Section(
            title: 'About',
            rows: [
              _Row(
                icon: Symbols.info,
                title: 'About Kairon',
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: 'Kairon',
                  applicationLegalese: 'Adaptive personal planning.',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          OutlinedButton.icon(
            onPressed: () => _signOut(context, ref),
            icon: const Icon(Symbols.logout, size: 20),
            label: const Text('Sign out'),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton.icon(
            onPressed: () => _deleteAccount(context, ref),
            icon: const Icon(Symbols.delete_forever, size: 20),
            label: const Text('Delete account'),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
          ),
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.user, required this.onTap});
  final AuthUser? user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.lg,
        side: const BorderSide(color: AppColors.dividerSubtle),
      ),
      child: InkWell(
        borderRadius: AppRadii.lg,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              ProfileAvatar(user: user),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.displayName ?? 'Guest',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.headlineSm,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user?.email ?? 'Sign in to sync your plan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              Text(
                'Edit',
                style: AppTypography.labelLg.copyWith(color: AppColors.accent, fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: AppSpacing.xs),
              const Icon(Symbols.chevron_right, size: 20, color: AppColors.accent),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.rows, this.footnote});

  final String title;
  final List<_Row> rows;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: AppSpacing.xs, bottom: AppSpacing.sm),
            child: Text(title, style: AppTypography.labelLg.copyWith(color: AppColors.textSecondary)),
          ),
          Material(
            color: AppColors.surface,
            shape: const RoundedRectangleBorder(
              borderRadius: AppRadii.lg,
              side: BorderSide(color: AppColors.dividerSubtle),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (i, row) in rows.indexed) ...[
                  if (i > 0) const Divider(height: 1, indent: 56, color: AppColors.dividerSubtle),
                  row,
                ],
              ],
            ),
          ),
          if (footnote != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.xs, AppSpacing.sm, AppSpacing.xs, 0),
              child: Text(footnote!, style: AppTypography.bodySm.copyWith(color: AppColors.textTertiary)),
            ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, this.value, this.onTap});

  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
          child: Row(
            children: [
              Icon(icon, size: 22, color: AppColors.textSecondary),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTypography.bodyLg.copyWith(fontWeight: FontWeight.w500)),
                    if (value != null)
                      Text(
                        value!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                      ),
                  ],
                ),
              ),
              if (onTap != null) const Icon(Symbols.chevron_right, size: 20, color: AppColors.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}
