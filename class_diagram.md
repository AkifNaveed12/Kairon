# Kairon — Class Diagrams

Generated from the code on `main` (v0.3.3):

- Backend SQLAlchemy models: `backend/app/modules/*/models.py`.
- Scheduler engine: `backend/app/modules/scheduling/engine/`.
- Provider ports: `backend/app/modules/{ai/providers,files,integrations/providers}`.
- Flutter repositories: `mobile/lib/features/*/data/`.

Every table also has the row-level-security rule `user_id = auth.uid()`. Owned tables (`OwnedMixin`) carry
`id`, `user_id`, `created_at` and `updated_at`. In the diagrams `JSON` means a `jsonb` column.

---

## 1. Data model (PostgreSQL / Supabase)

```mermaid
classDiagram
    direction LR

    class OwnedMixin {
        <<mixin>>
        +UUID id
        +UUID user_id
        +datetime created_at
        +datetime updated_at
    }

    class Profile {
        +UUID id
        +string display_name
        +string avatar_url
        +string timezone
        +string[] domains
        +bool onboarding_completed
        +JSON preferences
        +int planning_version
        +int version
    }

    class Goal {
        +string title
        +string description
        +string category
        +date target_date
        +string priority
        +string status
        +datetime completed_at
        +int weekly_target_minutes
        +int version
    }
    class Roadmap {
        +UUID goal_id
        +string title
        +string description
        +string status
        +date target_date
    }
    class RoadmapItem {
        +UUID roadmap_id
        +UUID parent_item_id
        +string title
        +string description
        +int position
        +string status
        +int estimated_minutes
        +date target_date
        +datetime completed_at
        +int version
    }
    class RoadmapItemPrerequisite {
        +UUID item_id
        +UUID prerequisite_id
        +UUID user_id
    }
    class WeeklyTarget {
        +UUID goal_id
        +date week_start
        +string metric
        +int target_value
        +int version
    }
    class Task {
        +UUID goal_id
        +UUID roadmap_item_id
        +UUID weekly_target_id
        +string title
        +string description
        +string status
        +string priority
        +int original_estimate_minutes
        +int remaining_minutes
        +int actual_minutes
        +datetime deadline
        +string preferred_time
        +string energy
        +bool is_locked
        +string note
        +datetime completed_at
        +int version
    }
    class TaskDependency {
        +UUID id
        +UUID user_id
        +UUID task_id
        +UUID depends_on_task_id
        +string dependency_type
    }
    class TaskChecklistItem {
        +UUID task_id
        +string title
        +string subtitle
        +bool completed
        +int position
    }
    class Resource {
        +string title
        +string url
        +string type
        +string provider
        +int progress_percent
        +JSON metadata
    }
    class ResourceLink {
        +UUID id
        +UUID user_id
        +UUID resource_id
        +UUID goal_id
        +UUID roadmap_item_id
    }

    class CalendarEvent {
        +string title
        +string location
        +datetime start_at
        +datetime end_at
        +string timezone
        +int[] recurrence_weekdays
        +date recurrence_until
        +bool is_fixed
        +string source
        +string external_id
        +int version
    }
    class AvailabilityRule {
        +int weekday
        +time start_time
        +time end_time
        +string kind
        +date valid_from
        +date valid_until
        +bool is_active
    }
    class ScheduleRun {
        +string status
        +string reason
        +datetime window_start
        +datetime window_end
        +string input_hash
        +int blocks_created
        +int blocks_updated
        +int blocks_removed
        +int unscheduled_minutes
        +JSON warnings
        +string idempotency_key
        +int version
    }
    class ScheduleBlock {
        +UUID schedule_run_id
        +UUID task_id
        +UUID calendar_event_id
        +string title
        +string kind
        +string status
        +string source
        +datetime start_at
        +datetime end_at
        +bool is_locked
        +string explain_reason
        +int version
    }
    class ScheduleChange {
        +UUID id
        +UUID user_id
        +UUID schedule_run_id
        +UUID block_id
        +UUID task_id
        +string action
        +datetime before_start_at
        +datetime before_end_at
        +datetime after_start_at
        +datetime after_end_at
        +string reason
    }
    class FocusSession {
        +UUID task_id
        +UUID schedule_block_id
        +string status
        +datetime started_at
        +datetime paused_at
        +int paused_total_seconds
        +datetime finished_at
        +int planned_minutes
        +int actual_minutes
        +string note
        +int version
    }
    class ProgressRecord {
        +UUID id
        +UUID user_id
        +UUID task_id
        +UUID goal_id
        +UUID schedule_block_id
        +UUID focus_session_id
        +int planned_minutes
        +int actual_minutes
        +int remaining_minutes
        +string status
        +datetime recorded_at
    }
    class ActivityRecord {
        +UUID id
        +UUID user_id
        +UUID task_id
        +UUID goal_id
        +string activity_type
        +JSON metadata
        +string provider
        +string external_id
        +datetime occurred_at
    }

    class StoredFile {
        +UUID id
        +UUID user_id
        +string storage_path
        +string mime
        +int size
        +string status
    }
    class TimetableImport {
        +UUID id
        +UUID user_id
        +UUID file_id
        +UUID job_id
        +string status
        +JSON events
        +string[] errors
    }
    class AIProposal {
        +UUID id
        +UUID user_id
        +string proposal_type
        +string source
        +string status
        +float confidence
        +string summary
        +JSON payload
        +UUID applied_entity_id
        +datetime expires_at
    }
    class AIInteraction {
        +UUID id
        +UUID user_id
        +string interaction_type
        +string provider
        +string model
        +JSON input_metadata
        +JSON output_data
        +string status
        +int latency_ms
    }
    class Job {
        +UUID id
        +UUID user_id
        +string type
        +string pool
        +string status
        +string stage
        +JSON payload
        +JSON result
        +string error
        +int attempts
        +int max_attempts
        +datetime run_after
        +datetime locked_at
        +string locked_by
        +datetime heartbeat_at
        +datetime lease_expires_at
        +string idempotency_key
    }

    class Integration {
        +UUID id
        +UUID user_id
        +string provider
        +string status
        +string external_account_id
        +string[] scopes
        +string sync_cursor
        +datetime last_sync_at
        +string last_error
    }
    class IntegrationToken {
        +UUID id
        +UUID integration_id
        +UUID user_id
        +string encrypted_access_token
        +string encrypted_refresh_token
        +datetime expires_at
    }
    class IntegrationImport {
        +UUID id
        +UUID user_id
        +string provider
        +string external_id
        +string target_type
        +UUID target_id
        +datetime external_edited_at
    }
    class GitHubRepoLink {
        +UUID id
        +UUID user_id
        +UUID goal_id
        +string repo_full_name
    }
    class CalendarExportMapping {
        +UUID id
        +UUID user_id
        +string provider
        +UUID schedule_block_id
        +string external_event_id
        +datetime last_exported_at
    }
    class YouTubeCache {
        +string key
        +JSON data
        +datetime fetched_at
    }
    class OAuthConsumedState {
        +string nonce
        +datetime expires_at
    }

    class Notification {
        +UUID id
        +UUID user_id
        +string category
        +string title
        +string body
        +JSON payload
        +string deep_link
        +string dedupe_key
        +datetime visible_at
        +datetime read_at
        +datetime dismissed_at
        +datetime expires_at
    }
    class NotificationPreferences {
        +UUID user_id
        +string[] disabled_categories
        +time quiet_hours_start
        +time quiet_hours_end
    }
    class PersonalizationProfile {
        +UUID user_id
        +bool enabled
        +string preferred_window
        +string window_confidence
        +int effective_session_minutes
        +decimal estimate_bias_ratio
        +decimal completion_rate
        +int sample_count
        +JSON signals
        +datetime last_computed_at
    }
    class PersonalizationProposal {
        +UUID id
        +UUID user_id
        +string category
        +string title
        +string explanation
        +JSON recommended_patch
        +JSON evidence
        +string status
        +string dedupe_key
        +datetime decided_at
    }
    class DailyAnalyticsSnapshot {
        +UUID user_id
        +date metric_date
        +string timezone
        +int planned_minutes
        +int actual_minutes
        +int available_minutes
        +int completed_sessions
        +int missed_sessions
        +int rescheduled_sessions
        +datetime computed_at
    }
    class AuditLog {
        +UUID id
        +UUID user_id
        +string action
        +JSON metadata
        +string request_id
    }

    OwnedMixin <|-- Goal
    OwnedMixin <|-- Roadmap
    OwnedMixin <|-- RoadmapItem
    OwnedMixin <|-- WeeklyTarget
    OwnedMixin <|-- Task
    OwnedMixin <|-- TaskChecklistItem
    OwnedMixin <|-- Resource
    OwnedMixin <|-- CalendarEvent
    OwnedMixin <|-- AvailabilityRule
    OwnedMixin <|-- ScheduleRun
    OwnedMixin <|-- ScheduleBlock
    OwnedMixin <|-- FocusSession

    Profile "1" --> "*" Goal : owns
    Profile "1" --> "*" Task
    Profile "1" --> "*" CalendarEvent
    Profile "1" --> "*" AvailabilityRule
    Profile "1" --> "*" ScheduleRun
    Profile "1" --> "*" Resource
    Profile "1" --> "*" Integration
    Profile "1" --> "*" Notification
    Profile "1" --> "*" Job
    Profile "1" --> "*" AIProposal
    Profile "1" --> "*" AIInteraction
    Profile "1" --> "*" StoredFile
    Profile "1" --> "*" DailyAnalyticsSnapshot
    Profile "1" --> "*" AuditLog
    Profile "1" --> "0..1" NotificationPreferences
    Profile "1" --> "0..1" PersonalizationProfile
    Profile "1" --> "*" PersonalizationProposal

    Goal "1" --> "*" Roadmap
    Goal "1" --> "*" WeeklyTarget
    Goal "1" --> "*" Task
    Goal "1" --> "*" GitHubRepoLink
    Roadmap "1" --> "*" RoadmapItem
    RoadmapItem "1" --> "*" RoadmapItem : parent_item
    RoadmapItem "1" --> "*" RoadmapItemPrerequisite
    RoadmapItem "1" --> "*" Task
    WeeklyTarget "1" --> "*" Task : weekly practice task

    Task "1" --> "*" TaskChecklistItem
    Task "1" --> "*" TaskDependency : depends_on
    Resource "1" --> "*" ResourceLink
    ResourceLink "*" --> "0..1" Goal
    ResourceLink "*" --> "0..1" RoadmapItem

    ScheduleRun "1" --> "*" ScheduleBlock : creates
    ScheduleRun "1" --> "*" ScheduleChange : explains
    ScheduleBlock "*" --> "0..1" Task : session for
    ScheduleBlock "*" --> "0..1" CalendarEvent : fixed from
    ScheduleChange "*" --> "0..1" ScheduleBlock
    FocusSession "*" --> "0..1" Task
    FocusSession "*" --> "0..1" ScheduleBlock
    ProgressRecord "*" --> "0..1" Task
    ProgressRecord "*" --> "0..1" Goal
    ProgressRecord "*" --> "0..1" ScheduleBlock
    ProgressRecord "*" --> "0..1" FocusSession
    ActivityRecord "*" --> "0..1" Task
    ActivityRecord "*" --> "0..1" Goal

    TimetableImport "*" --> "1" StoredFile
    TimetableImport "*" --> "0..1" Job
    Integration "1" --> "0..1" IntegrationToken
    CalendarExportMapping "*" --> "1" ScheduleBlock
```

---

## 2. Backend: scheduler engine, rescheduling and provider ports

The API is a FastAPI modular monolith. Each module is `router → service → models` (plus `domain`/`schemas`
where needed). The pure scheduler engine and the external-provider ports are the class-like core.

```mermaid
classDiagram
    direction TB

    class PlanningContext {
        +UUID user_id
        +ZoneInfo timezone
        +datetime window_start
        +datetime window_end
        +datetime now
        +Interval[] free_windows
        +Occurrence[] fixed_occurrences
        +LockedBlock[] locked_blocks
        +TaskCandidate[] tasks
        +dict dependencies
        +frozenset completed_task_ids
        +PlanningPreferences preferences
        +bool personalization_enabled
        +string personalization_window
        +string personalization_confidence
        +WeeklyQuota[] weekly_quotas
        +Interval[] overflow_windows
    }
    class TaskCandidate {
        +UUID id
        +string title
        +UUID goal_id
        +string goal_title
        +string priority
        +int remaining_minutes
        +datetime deadline
        +string preferred_time
        +string energy
    }
    class LockedBlock {
        +UUID id
        +UUID task_id
        +datetime start_at
        +datetime end_at
    }
    class WeeklyQuota {
        +UUID goal_id
        +datetime start
        +datetime end
        +int minutes
    }
    class ScheduleOutput {
        +PlannedPlacement[] placements
        +int unscheduled_minutes
        +ScheduleWarning[] warnings
    }
    class PlannedPlacement {
        +UUID task_id
        +string title
        +datetime start_at
        +datetime end_at
        +string explain_reason
    }
    class ScheduleWarning {
        +string code
        +string message
    }
    class Allocator {
        <<module allocator.py>>
        +schedule(ctx) ScheduleOutput
    }
    class Scoring {
        <<module scoring.py>>
        +task_score(task, now)
        +slot_suitability(task, slot_start, tz)
        +window_preference_bonus()
    }
    class Validator {
        <<module validator.py>>
        +validate_output(ctx, out)
    }
    class SchedulingService {
        <<module scheduling/service.py>>
        +generate_schedule()
        +get_schedule(start, end)
        +get_today_schedule()
        +set_block_locked()
    }
    class ReschedulingService {
        <<module rescheduling/service.py>>
        +reschedule()
        +trigger_for_mutation(reason, pivot_at)
        +update_block()
        +catch_up_missed()
    }
    class CalendarService {
        <<module calendar/service.py>>
        +occurrences(start, end, fixed_only)
        +create_event()
        +update_event()
        +delete_event()
    }
    class AvailabilityService {
        <<module availability>>
        +free_windows()
        +free_time()
    }

    PlanningContext *-- TaskCandidate
    PlanningContext *-- LockedBlock
    PlanningContext *-- WeeklyQuota
    ScheduleOutput *-- PlannedPlacement
    ScheduleOutput *-- ScheduleWarning
    Allocator ..> PlanningContext : reads
    Allocator ..> ScheduleOutput : returns
    Allocator ..> Scoring
    Validator ..> ScheduleOutput : checks
    SchedulingService ..> Allocator
    SchedulingService ..> Validator
    SchedulingService ..> AvailabilityService
    SchedulingService ..> CalendarService
    ReschedulingService ..> SchedulingService
    CalendarService ..> ReschedulingService : fixed event changed

    class AIProvider {
        <<Protocol>>
        +transcribe()
        +generate_structured()
        +analyze_document()
    }
    class GeminiProvider
    class GroqProvider
    AIProvider <|.. GeminiProvider : vision, extraction
    AIProvider <|.. GroqProvider : fast LLM, Whisper STT

    class PrivateStorageClient {
        <<Protocol>>
        +create_signed_upload_url(bucket, path)
        +upload_with_signed_url(url, data, mime)
        +create_signed_download_url(bucket, path, expires_in)
        +download_bytes(bucket, path, max_bytes)
        +delete_objects(bucket, paths)
    }
    class SupabaseStorageClient
    PrivateStorageClient <|.. SupabaseStorageClient

    class GoogleCalendarPort {
        <<Protocol>>
        +build_authorize_url()
        +exchange_code()
        +refresh_access_token()
        +revoke_token()
        +fetch_events()
        +upsert_event()
    }
    class GitHubPort {
        <<Protocol>>
        +build_authorize_url()
        +exchange_code()
        +list_repos()
        +list_commits()
        +revoke()
    }
    class NotionPort {
        <<Protocol>>
        +build_authorize_url()
        +exchange_code()
        +search()
        +get_page()
        +query_database()
        +revoke()
    }
    class YouTubePort {
        <<Protocol>>
        +search()
        +lookup()
    }
    class HttpxGoogleCalendarAdapter
    class HttpxGitHubAdapter
    class HttpxNotionAdapter
    class HttpxYouTubeAdapter
    GoogleCalendarPort <|.. HttpxGoogleCalendarAdapter
    GitHubPort <|.. HttpxGitHubAdapter
    NotionPort <|.. HttpxNotionAdapter
    YouTubePort <|.. HttpxYouTubeAdapter

    class WorkerRunner {
        <<workers/runner.py>>
        +claim jobs FOR UPDATE SKIP LOCKED
        +pools: ai, imports, sync, notifications, default
        +heartbeat and stale-lease recovery
    }
    WorkerRunner ..> AIProvider : timetable.extract, roadmap.extract, resources.import
    WorkerRunner ..> GoogleCalendarPort : calendar sync
    WorkerRunner ..> GitHubPort : github sync
```

---

## 3. Mobile app (Flutter): repositories and state

Every feature talks to FastAPI through `ApiClient` (Dio: bearer token, 401 refresh, `If-Match`,
`Idempotency-Key`), behind an interface that Riverpod provides. The only parts that talk to Supabase directly are
Auth and the Realtime notification feed.

```mermaid
classDiagram
    direction LR

    class ApiClient {
        +get() post() patch() delete() request()
        +bearer token + 401 refresh
        +If-Match / Idempotency-Key
    }
    class SyncController {
        <<Notifier~SyncState~>>
        +syncRevision
        +writeCache() readCache()
        +enqueue() outbox replay
        +recordOnlineSuccess() recordNetworkFailure()
    }
    class OfflineStore {
        <<interface>>
    }
    class SqliteOfflineStore
    class PrefsOfflineStore
    class MemoryOfflineStore
    OfflineStore <|.. SqliteOfflineStore
    OfflineStore <|.. PrefsOfflineStore
    OfflineStore <|.. MemoryOfflineStore
    SyncController --> OfflineStore

    class AuthRepository {
        <<interface>>
        +userChanges
        +signInWithGoogle()
        +signInWithEmail()
        +signUpWithEmail()
        +sendPasswordReset()
        +signOut()
        +deleteAccount()
        +updateDisplayName()
        +requestEmailChange()
    }
    class ProfileRepository {
        <<interface>>
        +fetch()
        +update()
        +avatarUrl()
        +uploadAvatar()
        +removeAvatar()
        +exportData()
    }
    class PlanRepository {
        <<interface>>
        +generate(draft)
        +today()
        +week(weekStart)
        +changes()
        +setBlockLocked()
        +moveBlock()
        +completeBlock()
        +partialBlock()
        +missBlock()
        +generateWeek()
        +reschedule()
        +catchUp()
    }
    class TaskRepository {
        <<interface>>
        +fetchTasks()
        +fetchTask()
        +createTask()
        +setCompleted()
        +addChecklistItem()
        +toggleChecklistItem()
        +saveNote()
    }
    class GoalsRepository {
        <<interface>>
        +fetchGoals()
        +createGoal()
        +updateGoal()
        +setStatus()
        +fetchArchivedGoals()
        +deleteGoal()
        +createRoadmap() updateRoadmap() deleteRoadmap()
        +addStep() updateStep() setStepProgress() deleteStep()
        +createStepTask() toggleStepTask()
        +addResource() deleteResource()
    }
    class WeeklyTargetsRepository {
        <<interface>>
        +list(weekStart)
        +create()
        +update()
        +delete()
    }
    class CalendarRepository {
        <<interface>>
        +list()
        +create()
        +update()
        +delete()
    }
    class TimetableImportRepository {
        <<interface>>
        +uploadAndExtract(file, replacePrevious)
        +confirm(importId, selected, replacePrevious)
        +reject(importId)
    }
    class FocusRepository {
        <<interface>>
        +startSession()
        +getSession()
        +pauseSession()
        +resumeSession()
        +finishSession()
        +updateNote()
    }
    class VoiceRepository {
        <<interface>>
        +transcribe()
        +parseTranscript()
        +confirmProposal()
        +rejectProposal()
    }
    class RoadmapAiRepository {
        <<interface>>
        +extractRoadmap()
        +confirmProposal()
        +rejectProposal()
    }
    class ResourceImportRepository {
        <<interface>>
        +importText()
        +importFile()
    }
    class IntegrationsRepository {
        <<interface>>
        +fetchIntegrations()
        +connect/sync/disconnect GoogleCalendar
        +connectGoogleIcal()
        +connect/sync/disconnect GitHub
        +fetchGitHubRepos() setGitHubLinks() fetchGitHubActivity()
        +connect/disconnect Notion
        +fetchNotionItems() importNotion()
        +searchYouTube() saveYouTube()
        +connectWithToken()
    }
    class NotificationsRepository {
        <<interface>>
        +feed()
        +markRead() dismiss() markAllRead()
        +preferences() savePreferences()
    }
    class PersonalizationRepository {
        <<interface>>
        +fetch()
        +recompute()
        +setEnabled()
        +acceptProposal() rejectProposal()
    }
    class AnalyticsRepository {
        <<interface>>
        +fetchOverview(days)
        +refresh()
    }

    class SupabaseAuthRepository
    class ApiProfileRepository
    class ApiPlanRepository
    class ApiTaskRepository
    class ApiGoalsRepository
    class ApiWeeklyTargetsRepository
    class ApiCalendarRepository
    class ApiTimetableImportRepository
    class ApiFocusRepository
    class ApiVoiceRepository
    class ApiRoadmapAiRepository
    class ApiResourceImportRepository
    class ApiIntegrationsRepository
    class ApiNotificationsRepository
    class ApiPersonalizationRepository
    class ApiAnalyticsRepository

    AuthRepository <|.. SupabaseAuthRepository
    ProfileRepository <|.. ApiProfileRepository
    PlanRepository <|.. ApiPlanRepository
    TaskRepository <|.. ApiTaskRepository
    GoalsRepository <|.. ApiGoalsRepository
    WeeklyTargetsRepository <|.. ApiWeeklyTargetsRepository
    CalendarRepository <|.. ApiCalendarRepository
    TimetableImportRepository <|.. ApiTimetableImportRepository
    FocusRepository <|.. ApiFocusRepository
    VoiceRepository <|.. ApiVoiceRepository
    RoadmapAiRepository <|.. ApiRoadmapAiRepository
    ResourceImportRepository <|.. ApiResourceImportRepository
    IntegrationsRepository <|.. ApiIntegrationsRepository
    NotificationsRepository <|.. ApiNotificationsRepository
    PersonalizationRepository <|.. ApiPersonalizationRepository
    AnalyticsRepository <|.. ApiAnalyticsRepository

    ApiPlanRepository --> ApiClient
    ApiPlanRepository --> SyncController : cache + outbox
    ApiTaskRepository --> ApiClient
    ApiTaskRepository --> SyncController : cache + outbox
    ApiProfileRepository --> ApiClient
    ApiProfileRepository --> SyncController : cache + outbox

    class VoiceRecorder {
        <<interface>>
    }
    class RecordAudioRecorder
    VoiceRecorder <|.. RecordAudioRecorder
    class TimetableFilePicker {
        <<interface>>
        +pick()
    }
    class DeviceTimetableFilePicker
    TimetableFilePicker <|.. DeviceTimetableFilePicker

    class AuthController {
        <<Notifier~AuthUser~>>
    }
    class OnboardingController {
        <<Notifier~OnboardingDraft~>>
    }
    class TasksNotifier {
        <<AsyncNotifier>>
    }
    class GoalsNotifier {
        <<AsyncNotifier>>
    }
    class FocusSessionNotifier {
        <<AsyncNotifier>>
    }
    class FocusTimerNotifier {
        <<Notifier>>
    }
    class NotificationsNotifier {
        <<AsyncNotifier>>
    }
    class IntegrationsNotifier {
        <<AsyncNotifier>>
    }
    AuthController --> AuthRepository
    OnboardingController --> PlanRepository : generate(draft)
    TasksNotifier --> TaskRepository
    GoalsNotifier --> GoalsRepository
    FocusSessionNotifier --> FocusRepository
    NotificationsNotifier --> NotificationsRepository
    IntegrationsNotifier --> IntegrationsRepository
```
