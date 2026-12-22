"use client";

import { useEffect, useRef, useState } from "react";
import { AnimatePresence, motion, useReducedMotion, useScroll, useSpring } from "framer-motion";
import Phone from "./Phone";
import { Calendar, Link, Lock, Moon, Redo, Timeline } from "./Icons";

const chapters = [
  {
    title: "Bring your week in, as it is.",
    body: "Take a photo of your class timetable, upload a PDF or a spreadsheet, or type it in. Every class becomes a fixed commitment the planner works around and never moves.",
    fact: "Image, PDF, Excel/CSV or manual entry",
    Icon: Lock,
    src: "/screens/plan.webp",
    alt: "Kairon Plan screen, week of December 7 to 13, with Operating Systems and Software Design classes shown as fixed commitments",
  },
  {
    title: "Tell it how you actually live.",
    body: "Set your bedtime and wake-up, then add routines like dinner, a family call or personal time. Kairon reads your day from wake-up to bedtime, so study never lands straight out of bed or on top of dinner.",
    fact: "Sleep and routines are protected",
    Icon: Moon,
    src: "/screens/timetable-week.webp",
    alt: "Kairon Timetable chart for the week, with personal time blocks, study sessions and a shaded sleep band",
  },
  {
    title: "Say what you’re working toward.",
    body: "“10 hours a week on FastAPI.” Kairon spreads those hours over the days left in the week, after classes and routines, and the Today screen shows one clear next thing to do.",
    fact: "Hours per week on every goal",
    Icon: Calendar,
    src: "/screens/today.webp",
    alt: "Kairon Today screen showing the current session, Learn FastAPI weekly practice, and a Start session button",
  },
  {
    title: "Miss a day. Keep the week.",
    body: "When a session is missed, its time comes back later in the same week, with weekends taking the bigger share. If the target truly can’t fit, Kairon says so instead of quietly shrinking your plan.",
    fact: "Missed time returns inside the same week",
    Icon: Redo,
    src: "/screens/replan.webp",
    alt: "Kairon Today schedule with a missed FastAPI session at 19:25 and the plan updated around it",
  },
  {
    title: "See the whole month at once.",
    body: "The Timetable chart lays out every day as a row: classes, sessions, done work and sleep. Filter by layer, tap any bar for its reason, and see where the month is heading.",
    fact: "Week and month Gantt views",
    Icon: Timeline,
    src: "/screens/timetable-month.webp",
    alt: "Kairon Timetable chart in month view for December 2026, with study sessions placed after classes",
  },
  {
    title: "Keep the tools you already use.",
    body: "Bring Google Calendar events in with a private iCal link, import pages and tasks from Notion, and connect GitHub and YouTube. All optional: Kairon works fully without them.",
    fact: "Google Calendar, Notion, GitHub, YouTube",
    Icon: Link,
    src: "/screens/integrations.webp",
    alt: "Kairon Settings showing integrations for Google Calendar, GitHub, Notion and YouTube",
  },
];

const ease = [0.16, 1, 0.3, 1] as const;

export default function Chapters() {
  const [active, setActive] = useState(0);
  const list = useRef<HTMLOListElement>(null);
  const reduce = useReducedMotion();
  const { scrollYProgress } = useScroll({ target: list, offset: ["start center", "end center"] });
  const rail = useSpring(scrollYProgress, { stiffness: 120, damping: 30, mass: 0.4 });

  useEffect(() => {
    const items = Array.from(list.current?.querySelectorAll<HTMLElement>("[data-index]") ?? []);
    const mobile = window.matchMedia("(max-width: 860px)").matches;
    const io = new IntersectionObserver(
      (entries) => {
        for (const e of entries) if (e.isIntersecting) setActive(Number((e.target as HTMLElement).dataset.index));
      },
      { rootMargin: mobile ? "-62% 0px -30% 0px" : "-48% 0px -48% 0px" },
    );
    items.forEach((el) => io.observe(el));
    return () => io.disconnect();
  }, []);

  const c = chapters[active];

  return (
    <section className="chapters" id="how" aria-labelledby="how-title">
      <div className="wrap">
        <div className="chapters-intro section-head">
          <h2 id="how-title">From a messy week to a plan that holds.</h2>
          <p>Six steps, all real screens from Kairon 0.3.0 running on Android with that same student timetable.</p>
        </div>

        <div className="chapters-grid">
          <div className="chapters-phone">
            <Phone>
              <AnimatePresence initial={false} mode="sync">
                <motion.img
                  key={c.src}
                  src={c.src}
                  alt={c.alt}
                  width={720}
                  height={1600}
                  loading="lazy"
                  initial={reduce ? { opacity: 0 } : { clipPath: "inset(100% 0 0 0)", scale: 1.04 }}
                  animate={reduce ? { opacity: 1 } : { clipPath: "inset(0% 0 0 0)", scale: 1 }}
                  exit={reduce ? { opacity: 0 } : { opacity: 0.4, scale: 0.98 }}
                  transition={{ duration: reduce ? 0.2 : 0.85, ease }}
                  style={{ zIndex: 1 }}
                />
              </AnimatePresence>
            </Phone>
          </div>

          <div className="chapters-col">
          <div className="chapters-rail" aria-hidden="true"><motion.span style={{ scaleY: rail }} /></div>
          <ol className="chapters-list" ref={list}>
            {chapters.map((ch, i) => (
              <li key={ch.title} className="chapter" data-index={i} data-active={i === active}>
                <span className="chapter-num" aria-hidden="true">{i + 1}</span>
                <h3>{ch.title}</h3>
                <p>{ch.body}</p>
                <span className="chapter-fact"><ch.Icon /> {ch.fact}</span>
              </li>
            ))}
          </ol>
          </div>
        </div>
      </div>
      {/* Preload chapter screens after first paint so swaps never flash. */}
      <div hidden>{chapters.map((ch) => <img key={ch.src} src={ch.src} alt="" />)}</div>
    </section>
  );
}
