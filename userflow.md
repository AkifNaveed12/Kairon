# Kairon — User Flows

Taken from the app's routes (`mobile/lib/core/routing/app_router.dart`), its screens and the API behind them
(v0.3.3). Rule that holds everywhere: **the scheduler owns the schedule. AI output is only a proposal: it is
checked, shown to you, and saved only after you confirm.**

---

## 1. Whole app at a glance

```mermaid
flowchart TD
    Start([Open app]) --> Splash["/splash<br/>restore session"]
    Splash -->|no session| Welcome["/welcome"]
    Splash -->|signed in, onboarding not done| Onb["Onboarding<br/>/onboarding/*"]
    Splash -->|signed in, onboarding done| Today

    Welcome --> Auth["/auth<br/>choose sign-in method"]
    Auth -->|Continue with Google| Google[Google Sign-In → Supabase Auth]
    Auth -->|Continue with email| Email["/auth/email<br/>sign in · sign up · forgot password"]
    Google --> Gate{Onboarding done?}
    Email --> Gate
    Gate -->|no| Onb
    Gate -->|yes| Today

    Onb --> Today

    subgraph Shell["Workspace: 5 tabs"]
        Today["Today /today"]
        Plan["Plan /plan"]
        Goals["Goals /goals"]
        Resources["Resources /resources"]
        Settings["Settings /settings"]
    end

    Today -.->|on open / resume, at most every 10 min| CatchUp["POST /schedule/catch-up<br/>missed sessions → replanned"]
    Shell -.-> Bell["Bell: notifications sheet"]
    Shell -.-> QuickAdd["+ Quick add task"]
```

---

## 2. Onboarding (first plan)

```mermaid
flowchart TD
    A["Step 1 /onboarding/domains<br/>life areas"] --> B["Step 2 /onboarding/timetable<br/>fixed schedule"]
    B --> B1{How?}
    B1 -->|Upload photo / PDF / Excel / CSV| B2["POST /timetable/import<br/>job timetable.extract (Gemini vision or Groq for sheets)"]
    B2 --> B3["Review extracted classes<br/>untick wrong ones, see conflicts"]
    B3 -->|Confirm| B4[Classes saved as fixed calendar events]
    B1 -->|Add by hand| B5[Commitment sheet: name, days, time]
    B4 --> C
    B5 --> C
    B1 -->|Skip| C

    C["Step 3 /onboarding/routine<br/>Your daily rhythm: bedtime, wake-up,<br/>past-bedtime allowance, routines (dinner, gym…)"] --> D["Step 4 /onboarding/goals<br/>goals + hours per week"]
    D --> E["Step 5 /onboarding/roadmap"]
    E --> E1{Roadmap source}
    E1 -->|Build steps by hand| E3[Steps saved]
    E1 -->|AI: text, voice, PDF, image, link| E2["POST /ai/extract-roadmap → proposal"]
    E2 --> E4{Review proposal}
    E4 -->|Confirm| E3
    E4 -->|Reject| E
    E1 -->|Skip| F
    E3 --> F["Step 6 /onboarding/resources<br/>links, YouTube, import bookmarks"]

    F --> R["/onboarding/review<br/>summary, Edit jumps back with ?edit=1"]
    R -->|Generate| G["/onboarding/generating<br/>deterministic scheduler builds the plan"]
    G --> P["/onboarding/plan-review"]
    P -->|Looks good| T([Today])
    P -->|Adjust plan| RS[Rebalance sheet → replan] --> P
```

---

## 3. Daily loop: Plan → Execute → Observe → Reschedule → Explain

```mermaid
flowchart TD
    T["Today<br/>progress bar, NOW card, Today's schedule,<br/>'Plan updated' banner (Details)"] --> S{Action on a session}

    S -->|Start session| F["/focus/:sessionId<br/>focus timer: pause · resume · note"]
    F -->|Finish| SUM["/sessions/:sessionId/summary<br/>actual minutes, note"]
    SUM -->|Progress recorded| RP

    S -->|Open| TD["Task detail (S17)<br/>checklist, note, start focus"]
    TD -->|Reschedule| RSH

    S -->|Something changed?| RSH["Reschedule sheet<br/>move window · duration · log partial · complete · mark missed"]
    RSH -->|Move| MV[PATCH block → validated against fixed/locked time]
    RSH -->|Log partial / Complete| PR[Progress recorded]
    RSH -->|Mark missed| MS[Block → missed]

    MV --> RP
    PR --> RP
    MS --> RP
    RP["Rescheduler replans only the affected future<br/>(completed, fixed and locked blocks protected)"] --> EX["Schedule changes recorded<br/>with a reason"]
    EX --> T

    CU["App open / resume → catch-up:<br/>sessions that ended unfinished → missed"] --> RP
```

---

## 4. Plan tab and Timetable chart

```mermaid
flowchart TD
    P["/plan"] --> H{Horizon}
    H -->|Today| PD[Day list]
    H -->|Week| PW["Week strip + day list<br/>sessions · hours total"]
    H -->|Month| PM[Month calendar → tap day]
    H -->|Upcoming| PU["Upcoming (S21)"]

    PW --> BL{Session card}
    BL -->|Lock / Unlock| LK[Locked sessions are never moved by the planner]
    BL -->|Move / Adjust| RSH[Reschedule sheet]
    BL -->|Tap| TD[Task detail]
    PW -->|Reschedule all| RB["Rebalance sheet → POST /schedule/reschedule"]
    P -->|Add| QA[Quick add task → replan]

    P -->|Timetable icon| GC["/plan/timetable<br/>Gantt chart: Week / Month"]
    GC --> L["Layer chips: Sessions · Fixed · Done · Sleep"]
    GC --> BAR[Tap bar → detail sheet]
    BAR -->|Session| TD
    GC -.->|"Missed (replanned) sessions hidden;<br/>totals match the Plan tab"| GC
```

---

## 5. Goals, roadmaps and weekly targets

```mermaid
flowchart TD
    G["/goals<br/>active goals with progress"] -->|New goal| NG[Create goal → plan updated]
    G -->|Tap goal| GD["/goals/:goalId"]

    GD --> E[Edit goal / archive / delete]
    GD --> WT["Weekly target: hours per week<br/>same-week catch-up if behind"]
    GD --> RM{Roadmap}
    RM -->|Manual builder| ST[Add / edit / reorder steps]
    RM -->|Create or Replace roadmap with AI| AI["Text · voice · PDF · image · link<br/>→ AI proposal → review → confirm"]
    GD -->|Import links| IL["Import links or bookmarks<br/>POST /resources/import"]
    GD -->|Reschedule all| RB[Rebalance sheet]

    ST --> SD["/goals/:goalId/steps/:stepId<br/>step tasks, progress, linked resources"]
    AI --> SD
    SD -->|Tick task| TP[Task completed → progress → replan]
    SD -->|Open task| TD[Task detail]
```

---

## 6. Resources, voice capture and Quick add

```mermaid
flowchart TD
    R["/resources"] --> RL[Saved links by goal]
    R -->|Search YouTube| YT["YouTube search → save to a goal"]
    R -->|Import links or bookmarks| IMP["Paste text / bookmarks HTML / PDF / image<br/>→ resources.import job for files"]

    V([Voice capture]) --> REC[Record audio]
    REC --> STT["Groq Whisper transcription"]
    STT --> PARSE["Parse intent → proposal"]
    PARSE --> REV{Review draft}
    REV -->|Confirm| SAVE[Task / goal saved → replan]
    REV -->|Reject| X[Discarded]
    V2([Type instead]) --> PARSE

    QA([+ Quick add]) --> QF["Task, duration, priority,<br/>goal and due date (optional)"] --> SAVE
```

---

## 7. Settings and "Update my plan"

```mermaid
flowchart TD
    S["/settings"] --> ACC["Account: Edit profile /settings/profile<br/>photo, name, email · Signed in with"]
    S --> UMP{Update my plan}
    UMP -->|Timetable| TT["Upload new timetable → replaces imported classes<br/>(routines and manual entries stay) · tap a class to edit"]
    UMP -->|Daily routines & sleep| DR["Edit bedtime / wake-up / routines<br/>→ server replans"]
    UMP -->|Goals & roadmaps| GO[Goals tab]
    UMP -->|Rebuild my plan| RB["Replan all upcoming sessions"]
    TT --> REF
    DR --> REF
    RB --> REF
    REF["Today, Plan, Goals and the Timetable chart refresh"]

    S --> PL["Planning: Life areas · Planning preferences ·<br/>Adaptive personalization (accept / reject suggestions) ·<br/>Progress & analytics"]
    S --> INT{Integrations}
    INT --> GCAL["Google Calendar: OAuth or secret iCal link → read-only events"]
    INT --> GH["GitHub: OAuth or token → link repos to goals → activity"]
    INT --> NO["Notion: OAuth, token or shared demo → import pages"]
    INT --> YTK[YouTube API key]
    S --> NOTI["Notifications: categories, quiet hours,<br/>local session reminders"]
    S --> PRIV["Privacy & data: Export my data ·<br/>Privacy policy · Terms of service · Offline sync"]
    S --> OUT{Leave}
    OUT -->|Sign out| W([Welcome])
    OUT -->|Delete account → confirm| W
```

---

## 8. Offline behaviour

```mermaid
flowchart LR
    A[User action: complete task, edit, move block] --> N{Online?}
    N -->|yes| API[FastAPI → Supabase] --> C[Cache updated]
    N -->|no| Q["Saved to outbox<br/>local cache patched"] --> B[Offline sync banner]
    B -->|connection back| SY["SyncController replays outbox<br/>If-Match + Idempotency-Key"]
    SY -->|conflict| CF["Server is authoritative:<br/>'Sync conflict' banner, data reloaded"]
    SY -->|ok| C
    C --> UI[Screens re-read data via syncRevision]
```
