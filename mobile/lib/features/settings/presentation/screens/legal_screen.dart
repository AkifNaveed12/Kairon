import 'package:flutter/material.dart';

import '../../../../app/workspace_shell.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';

enum LegalPage { privacy, terms }

/// Privacy policy and Terms of service, written from what the app and API actually store and send.
/// Keep in step with the code: a new data flow (provider, field, integration) means a new line here.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.page});

  final LegalPage page;

  static const _updated = 'Last updated December 8, 2026';

  @override
  Widget build(BuildContext context) {
    final (title, sections) = switch (page) {
      LegalPage.privacy => ('Privacy policy', _privacy),
      LegalPage.terms => ('Terms of service', _terms),
    };
    return Scaffold(
      appBar: WorkspaceDetailAppBar(breadcrumb: title),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, AppSpacing.xxl),
        children: [
          Text(title, style: AppTypography.headlineLg),
          const SizedBox(height: AppSpacing.xs),
          Text(_updated, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
          for (final (heading, body) in sections) ...[
            const SizedBox(height: AppSpacing.xl),
            Text(heading, style: AppTypography.headlineSm),
            const SizedBox(height: AppSpacing.sm),
            Text(body, style: AppTypography.bodyLg.copyWith(height: 1.55)),
          ],
        ],
      ),
    );
  }
}

const _privacy = [
  (
    'The short version',
    'Kairon plans your study and work time. To do that it keeps your goals, tasks and schedule in your account. '
        'We don’t sell your data, show ads, or share it with anyone except the services listed below that make '
        'the app work. You can download or delete everything at any time from Settings.',
  ),
  (
    'What we store',
    '• Account: your email, name, sign-in method (email or Google) and, if you add one, your profile photo.\n'
        '• Planning data: life areas, goals, roadmaps and steps, tasks, checklists, notes, weekly targets, '
        'planning preferences, your timezone, your schedule, fixed commitments and classes, focus sessions, '
        'and progress (what you planned, finished, missed or moved).\n'
        '• Files you upload: timetable photos, PDFs and spreadsheets, and your profile photo. They are kept in '
        'private storage that only your account can reach.\n'
        '• Saved resources: links and videos you add to goals.\n'
        '• Notifications and their read state.\n'
        '• A record of AI requests (type, model used, result and timing) so we can fix errors and keep the '
        'service reliable.',
  ),
  (
    'What we don’t store',
    'Voice recordings are sent for transcription and then discarded; Kairon keeps only the text you confirm. '
        'Your Google password never reaches Kairon. We don’t collect your location, contacts, or device '
        'identifiers for advertising.',
  ),
  (
    'Services that process your data',
    '• Supabase: hosts your account, database and private file storage.\n'
        '• Render: runs the Kairon server.\n'
        '• Groq: turns voice recordings into text and helps structure plans from your words.\n'
        '• Google Gemini: reads timetable images and documents you upload, and helps arrange roadmaps.\n'
        '• Google Sign-In: only if you choose “Continue with Google”.\n'
        '• Google Calendar: only if you connect it. Kairon reads your events so it doesn’t plan over them, and '
        'can add your Kairon sessions to your calendar. Its access is stored encrypted and removed when you '
        'disconnect.\n'
        '• YouTube: video search and details when you look for learning resources.\n'
        '• Sentry: crash and error reports, sent without your name, email or request contents.\n'
        'Text and files go to the AI services only when you use the feature that needs them.',
  ),
  (
    'How your data is used',
    'Only to run Kairon for you: building and adjusting your plan, showing your progress, sending the reminders '
        'you turned on, and keeping the service secure and working. AI results are suggestions: nothing they '
        'produce is added to your plan until you review and confirm it.',
  ),
  (
    'Security',
    'Data travels over encrypted connections. Each account can only read its own rows and files, enforced on the '
        'server and in the database. Uploaded files are checked before they are stored, and photo links expire '
        'after an hour.',
  ),
  (
    'Your choices',
    '• Export: Settings → Export my data downloads a JSON copy of everything above.\n'
        '• Edit: change your name, photo and (for email accounts) email in Edit profile.\n'
        '• Disconnect: turn off Google Calendar or other integrations in Settings at any time.\n'
        '• Delete: Settings → Delete account permanently removes your account, planning data and files. It can’t '
        'be undone.',
  ),
  (
    'Children',
    'Kairon is meant for students aged 13 and over. If you are under the age of digital consent where you live, '
        'use it with a parent’s or guardian’s permission.',
  ),
  (
    'Changes',
    'If this policy changes, the date at the top changes too, and anything significant is shown in the app '
        'before it applies.',
  ),
];

const _terms = [
  (
    'Using Kairon',
    'Kairon helps you plan study and work around your commitments. By creating an account you agree to these '
        'terms. If you don’t agree, please don’t use the app.',
  ),
  (
    'Your account',
    'Keep your sign-in details private and tell us if you think someone else has used your account. You are '
        'responsible for what happens under your account. One account is for one person.',
  ),
  (
    'Your content',
    'Your goals, notes, files and plans stay yours. You give Kairon permission to store and process them only to '
        'provide the service to you, including sending them to the services named in the Privacy policy when you '
        'use a feature that needs them. Only upload files you have the right to use.',
  ),
  (
    'Plans and AI suggestions',
    'Schedules, roadmaps and AI-generated suggestions are tools to help you decide. They can be wrong or '
        'incomplete, so check anything important, such as deadlines, exam dates and class times, against the '
        'original source. Kairon is not responsible for missed deadlines or outcomes that depend on its '
        'suggestions.',
  ),
  (
    'Acceptable use',
    'Don’t use Kairon to break the law, upload harmful or infringing files, try to reach other people’s data, '
        'overload or probe the service, or reverse-engineer it to get around its limits.',
  ),
  (
    'Third-party services',
    'Connecting Google Calendar or other integrations is optional. Those services have their own terms, and '
        'Kairon only uses the access you grant. You can disconnect at any time.',
  ),
  (
    'Availability',
    'We work to keep Kairon running, but it is provided as is, without guarantees of being uninterrupted or '
        'error-free. Features may change. Export your data whenever you want a copy.',
  ),
  (
    'Ending your account',
    'You can delete your account at any time from Settings, which permanently removes your data. We may suspend '
        'an account that breaks these terms or puts the service or other users at risk.',
  ),
  (
    'Changes to these terms',
    'If these terms change, the date at the top changes too, and significant changes are shown in the app before '
        'they apply. Continuing to use Kairon after that means you accept the new terms.',
  ),
];
