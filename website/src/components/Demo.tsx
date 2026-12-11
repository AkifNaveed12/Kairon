"use client";

import { useEffect, useRef, useState } from "react";
import Phone from "./Phone";
import { Pause, Play } from "./Icons";

export default function Demo() {
  const video = useRef<HTMLVideoElement>(null);
  const [playing, setPlaying] = useState(false);
  const [userPaused, setUserPaused] = useState(false);

  // Load and play only while the video is on screen; never autoplay for reduced-motion visitors.
  useEffect(() => {
    const v = video.current;
    if (!v) return;
    const reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    const io = new IntersectionObserver(([e]) => {
      if (e.isIntersecting && !reduce && !userPaused) v.play().catch(() => {});
      else if (!e.isIntersecting) v.pause();
    }, { threshold: 0.35 });
    io.observe(v);
    return () => io.disconnect();
  }, [userPaused]);

  const toggle = () => {
    const v = video.current;
    if (!v) return;
    if (v.paused) { setUserPaused(false); v.play().catch(() => {}); }
    else { setUserPaused(true); v.pause(); }
  };

  return (
    <section className="section" id="demo" aria-labelledby="demo-title">
      <div className="wrap demo-grid">
        <div className="section-head">
          <h2 id="demo-title">Thirty seconds inside Kairon.</h2>
          <p>Today, the week plan, the Timetable chart and the month view, recorded straight from an Android phone running version 0.3.0. No mockups, no edits.</p>
          <button className="btn btn-quiet demo-toggle" onClick={toggle}>
            {playing ? <><Pause /> Pause video</> : <><Play /> Play video</>}
          </button>
        </div>
        <figure className="demo-media">
          <div>
            <Phone>
              <video
                ref={video}
                src="/media/kairon-demo.mp4"
                poster="/screens/today.webp"
                muted
                loop
                playsInline
                preload="none"
                aria-label="Screen recording of Kairon: scrolling Today, opening Plan week and month, and the Timetable chart"
                onPlay={() => setPlaying(true)}
                onPause={() => setPlaying(false)}
              />
            </Phone>
            <figcaption className="demo-caption">Screen recording, Kairon 0.3.0 on Android. Sound off.</figcaption>
          </div>
        </figure>
      </div>
    </section>
  );
}
