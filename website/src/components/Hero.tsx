"use client";

import { useRef } from "react";
import { motion, useReducedMotion, useScroll, useTransform } from "framer-motion";
import SplitText from "./reactbits/SplitText";
import Magnet from "./reactbits/Magnet";
import Phone from "./Phone";
import { RELEASE, REPO_URL } from "@/lib/site";
import { Download, GitHub } from "./Icons";

const ease = [0.16, 1, 0.3, 1] as const;

export default function Hero() {
  const stage = useRef<HTMLDivElement>(null);
  const reduce = useReducedMotion();
  const { scrollYProgress } = useScroll({ target: stage, offset: ["start end", "end start"] });
  // The phone rises tilted from the fold and straightens as the visitor scrolls into the story.
  const rotate = useTransform(scrollYProgress, [0, 0.55], reduce ? [0, 0] : [-7, 0]);
  const y = useTransform(scrollYProgress, [0, 0.55], reduce ? [0, 0] : [60, -10]);
  const noteL = useTransform(scrollYProgress, [0.1, 0.5], reduce ? [0, 0] : [40, 0]);
  const noteR = useTransform(scrollYProgress, [0.15, 0.55], reduce ? [0, 0] : [56, 0]);

  return (
    <section className="hero" id="top">
      <div className="wrap hero-copy">
        <h1>
          <SplitText text="Your time." tag="span" className="hero-line" splitType="words" effect="blur" trigger="load" delay={90} duration={1.1} textAlign="center" />
          <SplitText text="Planned intelligently." tag="span" className="hero-line" splitType="words" effect="blur" trigger="load" delay={160} duration={1.1} textAlign="center" />
        </h1>
        <motion.p
          className="hero-sub"
          initial={reduce ? false : { opacity: 0, y: 12 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.9, delay: 0.45, ease }}
        >
          Kairon is a study planner for Android. It fits your goals around classes, routines and sleep, and when a day
          goes wrong, it moves the missed time into the rest of your week.
        </motion.p>
        <motion.div
          className="hero-actions"
          initial={reduce ? false : { opacity: 0, y: 12 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.9, delay: 0.6, ease }}
        >
          <Magnet padding={40} magnetStrength={6} disabled={!!reduce}>
            <a className="btn btn-primary" href={RELEASE.apkUrl} download>
              <Download /> Download APK · v{RELEASE.version}
            </a>
          </Magnet>
          <a className="btn btn-quiet" href={REPO_URL} target="_blank" rel="noopener">
            <GitHub /> View on GitHub
          </a>
        </motion.div>
        <motion.p
          className="hero-meta"
          initial={reduce ? false : { opacity: 0 }}
          animate={{ opacity: 1 }}
          transition={{ duration: 0.9, delay: 0.8, ease }}
        >
          <span>Free</span>
          <span>Android 7.0+</span>
          <span>Source on GitHub</span>
        </motion.p>
      </div>

      <div className="hero-stage" ref={stage}>
        <motion.div style={{ rotate, y }} initial={reduce ? false : { opacity: 0 }} animate={{ opacity: 1 }} transition={{ duration: 1.2, delay: 0.5, ease }}>
          <Phone style={{ ["--w" as string]: "min(320px, 74vw)" }}>
            <img src="/screens/today.webp" alt="Kairon Today screen: the next session, Learn FastAPI weekly practice, 23:00 to 00:00, with a Start session button" width={720} height={1600} fetchPriority="high" />
          </Phone>
        </motion.div>
        <motion.div className="hero-note" style={{ y: noteL, left: "calc(50% - 470px)", top: "22%" }} aria-hidden="true">
          <i style={{ background: "var(--line-strong)" }} /> <span><b>09:30 – 11:30</b> Operating Systems, locked</span>
        </motion.div>
        <motion.div className="hero-note" style={{ y: noteR, left: "calc(50% + 200px)", top: "48%" }} aria-hidden="true">
          <i style={{ background: "var(--accent)" }} /> <span>2 missed sessions <b>moved to Sunday 12:00</b></span>
        </motion.div>
      </div>
    </section>
  );
}
