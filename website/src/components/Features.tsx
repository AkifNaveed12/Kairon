import type { ComponentType, SVGProps } from "react";
import { Bell, Lock, Moon, Offline, Shield, Target, Timeline, Timer } from "./Icons";

const features: { Icon: ComponentType<SVGProps<SVGSVGElement>>; title: string; body: string }[] = [
  { Icon: Target, title: "Weekly targets with catch-up", body: "Set 2 to 14 hours a week per goal. Missed sessions return their minutes; finished and partial work count toward the target." },
  { Icon: Lock, title: "Fixed commitments stay fixed", body: "Classes, routines and imported calendar events are never moved or overlapped. Study goes into the gaps." },
  { Icon: Moon, title: "Sleep comes first", body: "Kairon plans by your waking day. Going past bedtime is opt-in, capped at 30 minutes or 1 hour, and only used when the week is full." },
  { Icon: Timeline, title: "Timetable chart", body: "Week and month Gantt views with a sleep band, a now line and filters for sessions, fixed time, done work and sleep." },
  { Icon: Timer, title: "Focus sessions", body: "Start, pause and finish a session from Today. What you actually did is what the next plan is built on." },
  { Icon: Bell, title: "Reminders that respect you", body: "A notification 10 minutes before each session, and a short note when the plan changes, with the reason." },
  { Icon: Offline, title: "Works when the network doesn’t", body: "Today and Plan are cached on the phone, so your schedule is there on a bad connection and syncs when you’re back." },
  { Icon: Shield, title: "Your keys, kept safe", body: "Integration tokens are checked with the provider, stored encrypted on the server, and removed when you disconnect. Export or delete your data from Settings." },
];

export default function Features() {
  return (
    <section className="section" id="features" aria-labelledby="features-title">
      <div className="wrap">
        <div className="section-head">
          <h2 id="features-title">Built for the week you actually have.</h2>
          <p>Everything in Kairon serves one job: knowing what to do next, and keeping your weekly goals when real life gets in the way.</p>
        </div>
        <ul className="features-list" role="list">
          {features.map(({ Icon, title, body }) => (
            <li key={title} className="feature">
              <span className="feature-icon"><Icon /></span>
              <h3>{title}</h3>
              <p>{body}</p>
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}
