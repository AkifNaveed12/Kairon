import 'dart:async';
import 'dart:typed_data';

import 'package:kairon/features/notifications/data/notifications_repository.dart';
import 'package:kairon/features/personalization/data/personalization_repository.dart';
import 'package:kairon/features/goals/data/weekly_targets_repository.dart';
import 'package:kairon/features/schedule/data/calendar_repository.dart';
import 'package:kairon/features/analytics/data/analytics_repository.dart';
import 'package:kairon/features/auth/data/auth_repository.dart';
import 'package:kairon/features/auth/domain/auth_models.dart';
import 'package:kairon/features/profile/data/profile_repository.dart';
import 'package:kairon/features/settings/data/integrations_repository.dart';

/// In-memory auth: accepts any well-formed credentials.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.signedInAs});

  /// Restored-session user at app start (null = signed out).
  final AuthUser? signedInAs;
  final _changes = StreamController<AuthUser?>.broadcast();

  @override
  AuthUser? get currentUser => signedInAs;

  @override
  Stream<AuthUser?> get userChanges => _changes.stream;

  @override
  Future<AuthUser> signInWithGoogle() async => const AuthUser(
    id: 'fake-google',
    email: 'you@gmail.com',
    displayName: 'Kairon User',
    provider: AuthProvider.google,
  );

  @override
  Future<AuthUser> signInWithEmail({required String email, required String password}) async =>
      AuthUser(id: 'fake-email', email: email, displayName: email.split('@').first, provider: AuthProvider.email);

  @override
  Future<AuthUser> signUpWithEmail({required String name, required String email, required String password}) async =>
      AuthUser(id: 'fake-email', email: email, displayName: name, provider: AuthProvider.email);

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> signOut() async {}

  @override
  Future<void> deleteAccount() async {}

  String? emailChangeRequestedTo;

  @override
  Future<AuthUser> updateDisplayName(String name) async =>
      AuthUser(id: 'fake', email: signedInAs?.email ?? '', displayName: name, provider: AuthProvider.email);

  @override
  Future<void> requestEmailChange(String email) async => emailChangeRequestedTo = email;
}

/// In-memory profile that records what the app saved.
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({this.onboardingCompleted = false, this.preferences = const PlanningPreferences()});

  bool onboardingCompleted;
  List<String> domains = const [];
  PlanningPreferences preferences;

  Profile get _profile => Profile(
    id: 'fake',
    displayName: displayName,
    domains: domains,
    onboardingCompleted: onboardingCompleted,
    preferences: preferences,
  );

  @override
  Future<Profile> fetch() async => _profile;

  @override
  Future<Profile> update({
    List<String>? domains,
    String? timezone,
    bool? onboardingCompleted,
    PlanningPreferences? preferences,
    String? displayName,
  }) async {
    this.domains = domains ?? this.domains;
    this.onboardingCompleted = onboardingCompleted ?? this.onboardingCompleted;
    this.preferences = preferences ?? this.preferences;
    this.displayName = displayName ?? this.displayName;
    return _profile;
  }

  String? displayName;
  String? avatar;

  @override
  Future<String?> avatarUrl() async => avatar;

  @override
  Future<String?> uploadAvatar(Uint8List bytes, {required String filename, required String mimeType}) async =>
      avatar = 'https://example.test/$filename';

  @override
  Future<void> removeAvatar() async => avatar = null;

  @override
  Future<Uint8List> exportData() async => Uint8List.fromList('{"profile":{}}'.codeUnits);
}

const signedInUser = AuthUser(
  id: 'u1',
  email: 'ayesha@example.com',
  displayName: 'Ayesha',
  provider: AuthProvider.email,
);

class FakeCalendarRepository implements CalendarRepository {
  final List<Commitment> items = [];

  @override
  Future<List<Commitment>> list() async => List.of(items);

  @override
  Future<Commitment> create({
    required String title,
    required DateTime startAt,
    required DateTime endAt,
    List<int>? weekdays,
  }) async {
    final c = Commitment(id: 'c${items.length}', title: title, startAt: startAt, endAt: endAt, weekdays: weekdays);
    items.add(c);
    return c;
  }

  @override
  Future<Commitment> update(
    String id, {
    required String title,
    required DateTime startAt,
    required DateTime endAt,
    List<int>? weekdays,
  }) async {
    final c = Commitment(id: id, title: title, startAt: startAt, endAt: endAt, weekdays: weekdays);
    items[items.indexWhere((e) => e.id == id)] = c;
    return c;
  }

  @override
  Future<void> delete(String id) async => items.removeWhere((c) => c.id == id);
}

/// In-memory weekly targets; "completed" stays 0 like a fresh week.
class FakeWeeklyTargetsRepository implements WeeklyTargetsRepository {
  final targets = <WeeklyTarget>[];
  int _seq = 0;

  @override
  Future<List<WeeklyTarget>> list(DateTime weekStart) async => [
    for (final t in targets)
      if (t.weekStart == weekStart) t,
  ];

  @override
  Future<void> create({
    required String goalId,
    required DateTime weekStart,
    required TargetMetric metric,
    required int value,
  }) async => targets.add(_target('wt-${_seq++}', goalId, weekStart, metric, value, 1));

  @override
  Future<void> update(WeeklyTarget target, int value) async {
    final i = targets.indexWhere((t) => t.id == target.id);
    targets[i] = _target(target.id, target.goalId, target.weekStart, target.metric, value, target.version + 1);
  }

  @override
  Future<void> delete(String id) async => targets.removeWhere((t) => t.id == id);

  static WeeklyTarget _target(String id, String goalId, DateTime week, TargetMetric metric, int value, int version) =>
      WeeklyTarget(
        id: id,
        goalId: goalId,
        weekStart: week,
        metric: metric,
        targetValue: value,
        completedValue: 0,
        percent: 0,
        version: version,
      );
}

class FakeIntegrationsRepository implements IntegrationsRepository {
  IntegrationStatusItem google = const IntegrationStatusItem(provider: 'google_calendar', status: 'disconnected');
  IntegrationStatusItem github = const IntegrationStatusItem(provider: 'github', status: 'disconnected');
  int syncCalls = 0;
  List<GitHubRepoLink> githubLinks = [];
  IntegrationStatusItem notion = const IntegrationStatusItem(provider: 'notion', status: 'disconnected');
  final notionImports = <(List<String>, String?)>[];
  final youtubeSaves = <(String, String?)>[];
  GitHubActivity githubActivity = const GitHubActivity(commitCount: 0, repos: [], recent: []);

  @override
  Future<List<IntegrationStatusItem>> fetchIntegrations() async => [
    google,
    github,
    notion,
    const IntegrationStatusItem(provider: 'youtube', status: 'disconnected'),
  ];

  @override
  Future<String> connectGoogleCalendar() async {
    google = const IntegrationStatusItem(provider: 'google_calendar', status: 'pending');
    return 'https://accounts.google.com/o/oauth2/v2/auth?state=test-state';
  }

  @override
  Future<GoogleSyncSummary> syncGoogleCalendar() async {
    syncCalls++;
    google = IntegrationStatusItem(
      provider: 'google_calendar',
      status: 'connected',
      externalAccountId: 'google-user-123',
      lastSyncedAt: DateTime.now(),
    );
    return const GoogleSyncSummary(status: 'completed', created: 2, updated: 1);
  }

  @override
  Future<void> disconnectGoogleCalendar() async {
    google = const IntegrationStatusItem(provider: 'google_calendar', status: 'disconnected');
  }

  @override
  Future<String> connectGitHub() async {
    github = const IntegrationStatusItem(provider: 'github', status: 'pending');
    return 'https://github.com/login/oauth/authorize?state=test-state';
  }

  @override
  Future<GitHubSyncSummary> syncGitHub() async {
    syncCalls++;
    return const GitHubSyncSummary(status: 'completed', imported: 3, missingRepos: ['octo/old']);
  }

  @override
  Future<List<String>> fetchGitHubRepos() async => ['octo/kairon', 'octo/old'];

  @override
  Future<List<GitHubRepoLink>> fetchGitHubLinks() async => githubLinks;

  @override
  Future<List<GitHubRepoLink>> setGitHubLinks(String goalId, List<String> repos) async {
    githubLinks = [...githubLinks.where((l) => l.goalId != goalId), for (final r in repos) (goalId: goalId, repo: r)];
    return githubLinks;
  }

  @override
  Future<GitHubActivity> fetchGitHubActivity({required DateTime since}) async => githubActivity;

  final tokenConnects = <(String, String?)>[];
  final icalLinks = <String>[];

  @override
  Future<void> connectWithToken(String provider, String? token) async {
    tokenConnects.add((provider, token));
    final connected = IntegrationStatusItem(provider: provider, status: 'connected');
    if (provider == 'notion') notion = connected;
    if (provider == 'github') github = connected;
  }

  @override
  Future<GoogleSyncSummary> connectGoogleIcal(String url) async {
    icalLinks.add(url);
    google = const IntegrationStatusItem(provider: 'google_calendar', status: 'connected');
    return const GoogleSyncSummary(status: 'completed', created: 3, updated: 0, deleted: 0);
  }

  @override
  Future<String> connectNotion() async {
    notion = const IntegrationStatusItem(provider: 'notion', status: 'pending');
    return 'https://api.notion.com/v1/oauth/authorize?state=test-state';
  }

  @override
  Future<List<NotionItem>> fetchNotionItems() async => [
    NotionItem(id: 'page-1', kind: 'page', title: 'Graph notes', imported: notionImports.isNotEmpty),
    const NotionItem(id: 'db-1', kind: 'database', title: 'Assignments'),
  ];

  @override
  Future<NotionImportSummary> importNotion(List<NotionItem> items, {String? goalId}) async {
    notionImports.add(([for (final i in items) i.id], goalId));
    return const NotionImportSummary(status: 'completed', created: 3, missing: 1);
  }

  @override
  Future<List<YouTubeResult>> searchYouTube(String query) async => const [
    YouTubeResult(
      kind: 'video',
      title: 'Dijkstra in 10 minutes',
      channel: 'CS Basics',
      url: 'https://www.youtube.com/watch?v=abcdefghijk',
      durationSeconds: 613,
    ),
    YouTubeResult(
      kind: 'playlist',
      title: 'Graph algorithms course',
      channel: 'Uni',
      url: 'https://www.youtube.com/playlist?list=PLabcdefghij',
      itemCount: 24,
      savedResourceId: 'res-1',
    ),
  ];

  @override
  Future<String> saveYouTube(String url, {String? goalId}) async {
    youtubeSaves.add((url, goalId));
    return 'res-new';
  }

  @override
  Future<void> disconnectNotion() async {
    notion = const IntegrationStatusItem(provider: 'notion', status: 'disconnected');
  }

  @override
  Future<void> disconnectGitHub() async {
    github = const IntegrationStatusItem(provider: 'github', status: 'disconnected');
    githubLinks = [];
  }
}

class FakeNotificationsRepository implements NotificationsRepository {
  FakeNotificationsRepository({List<AppNotification>? items}) : items = items ?? [];

  final List<AppNotification> items;
  final Set<String> readIds = {};
  NotificationPrefs prefs = const NotificationPrefs();

  @override
  Future<NotificationFeed> feed() async {
    final list = [
      for (final n in items)
        AppNotification(
          id: n.id,
          category: n.category,
          title: n.title,
          body: n.body,
          deepLink: n.deepLink,
          at: n.at,
          read: n.read || readIds.contains(n.id),
        ),
    ];
    return NotificationFeed(items: list, unread: list.where((n) => !n.read).length);
  }

  @override
  Future<void> markRead(String id) async => readIds.add(id);

  @override
  Future<void> dismiss(String id) async => items.removeWhere((n) => n.id == id);

  @override
  Future<void> markAllRead() async => readIds.addAll(items.map((n) => n.id));

  @override
  Future<NotificationPrefs> preferences() async => prefs;

  @override
  Future<NotificationPrefs> savePreferences(NotificationPrefs p) async => prefs = p;
}

class FakePersonalizationRepository implements PersonalizationRepository {
  PersonalizationState state = const PersonalizationState(
    enabled: true,
    preferredWindow: 'evening',
    sampleCount: 7,
    signals: [
      BehaviorSignal(
        signalType: 'typical_work_time',
        label: 'Preferred focus window',
        summary: '72% of your completed sessions happened in the evening (5 sessions).',
        confidence: 'medium',
        sampleCount: 5,
        windowDays: 90,
        value: 'evening',
      ),
    ],
    proposals: [
      PersonalizationProposal(
        id: 'prop-1',
        category: 'session_length',
        title: 'Adjust preferred block to 45m',
        explanation: 'Across 7 completed sessions, your typical block lasts 45 minutes.',
        status: 'pending',
      ),
    ],
  );
  int accepted = 0;
  int rejected = 0;

  @override
  Future<PersonalizationState> fetch() async => state;

  @override
  Future<PersonalizationState> recompute() async => state;

  @override
  Future<PersonalizationState> setEnabled({required bool enabled}) async => state = PersonalizationState(
    enabled: enabled,
    preferredWindow: state.preferredWindow,
    sampleCount: state.sampleCount,
    signals: state.signals,
    proposals: state.proposals,
  );

  @override
  Future<void> acceptProposal(String id) async {
    accepted++;
    state = PersonalizationState(
      enabled: state.enabled,
      preferredWindow: state.preferredWindow,
      sampleCount: state.sampleCount,
      signals: state.signals,
      proposals: state.proposals.where((p) => p.id != id).toList(),
    );
  }

  @override
  Future<void> rejectProposal(String id) async {
    rejected++;
    state = PersonalizationState(
      enabled: state.enabled,
      preferredWindow: state.preferredWindow,
      sampleCount: state.sampleCount,
      signals: state.signals,
      proposals: state.proposals.where((p) => p.id != id).toList(),
    );
  }
}

class FakeAnalyticsRepository implements AnalyticsRepository {
  int refreshed = 0;

  @override
  Future<AnalyticsOverview> fetchOverview({int days = 7}) async => AnalyticsOverview(
    plannedMinutes: days == 30 ? 900 : 240,
    actualMinutes: days == 30 ? 780 : 180,
    availableMinutes: days == 30 ? 1800 : 480,
    completionRate: 0.75,
    scheduleAdherence: 0.85,
    utilizationRate: 0.375,
    completedSessions: 4,
    missedSessions: 1,
    rescheduledSessions: 2,
    trendPercent: 12.0,
    daily: [
      DailyMetric(
        date: DateTime(2026, 12, 5),
        plannedMinutes: 120,
        actualMinutes: 90,
        availableMinutes: 240,
        completedSessions: 2,
        missedSessions: 0,
        rescheduledSessions: 1,
      ),
    ],
    goals: const [
      GoalProgressMetric(
        goalId: 'g1',
        title: 'Python & Machine Learning',
        status: 'active',
        completedTasks: 3,
        totalTasks: 5,
        completionRate: 0.6,
      ),
    ],
  );

  @override
  Future<void> refresh() async => refreshed++;
}
