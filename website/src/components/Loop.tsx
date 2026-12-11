"use client";

import { useEffect, useRef, useState } from "react";
import { gsap } from "gsap";
import { ScrollTrigger } from "gsap/ScrollTrigger";

gsap.registerPlugin(ScrollTrigger);

const steps = [
  { name: "PLAN", text: "Goals become sessions placed in your free time." },
  { name: "EXECUTE", text: "Start a focus session from Today." },
  { name: "OBSERVE", text: "Done, partial and missed work is recorded." },
  { name: "COMPARE", text: "Planned versus done, per goal and per week." },
  { name: "RECALCULATE", text: "The rest of the week is rebuilt around what happened." },
];

export default function Loop() {
  const track = useRef<HTMLDivElement>(null);
  const line = useRef<HTMLSpanElement>(null);
  const [on, setOn] = useState(-1);

  useEffect(() => {
    const el = track.current, bar = line.current;
    if (!el || !bar) return;
    const reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    if (reduce) { setOn(steps.length - 1); bar.style.transform = "none"; return; }
    const vertical = window.matchMedia("(max-width: 860px)").matches;
    const st = ScrollTrigger.create({
      trigger: el,
      start: "top 75%",
      end: "bottom 45%",
      scrub: 0.6,
      onUpdate: (self) => {
        const p = self.progress;
        bar.style.transform = vertical ? `scaleY(${p})` : `scaleX(${p})`;
        setOn(Math.min(steps.length - 1, Math.floor(p * steps.length + 0.15)) - (p < 0.02 ? 1 : 0));
      },
    });
    return () => st.kill();
  }, []);

  return (
    <section className="section loop" aria-labelledby="loop-title">
      <div className="wrap">
        <div className="section-head">
          <h2 id="loop-title">A calendar shows time. A to‑do list shows tasks. Kairon runs the loop between them.</h2>
          <p>Every day feeds the next plan. You never rebuild your week by hand again.</p>
        </div>
        <div className="loop-track" ref={track}>
          <div className="loop-line" aria-hidden="true"><span ref={line} /></div>
          <ol className="loop-steps">
            {steps.map((s, i) => (
              <li key={s.name} className="loop-step" data-on={i <= on}>
                <h3>{s.name}</h3>
                <p>{s.text}</p>
              </li>
            ))}
          </ol>
        </div>
        <div className="loop-truth">
          <div>
            <h3>The schedule is computed, not guessed.</h3>
            <p>A deterministic scheduler decides where work goes, so the same week gives the same plan, and every placement has a reason you can read.</p>
          </div>
          <div>
            <h3>AI only helps you get things in.</h3>
            <p>It reads a timetable photo, turns your voice into a task, or breaks a course into a roadmap. You confirm before anything is saved.</p>
          </div>
        </div>
      </div>
    </section>
  );
}
