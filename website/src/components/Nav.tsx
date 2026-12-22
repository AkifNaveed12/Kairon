"use client";

import { useEffect, useState } from "react";
import { RELEASE } from "@/lib/site";
import { Download } from "./Icons";

const links = [
  { href: "#how", label: "How it works" },
  { href: "#features", label: "Features" },
  { href: "#demo", label: "Demo" },
  { href: "#download", label: "Download" },
];

export default function Nav() {
  const [scrolled, setScrolled] = useState(false);
  useEffect(() => {
    const on = () => setScrolled(window.scrollY > 8);
    on();
    window.addEventListener("scroll", on, { passive: true });
    return () => window.removeEventListener("scroll", on);
  }, []);
  return (
    <header className="nav" data-scrolled={scrolled}>
      <div className="wrap nav-inner">
        <a className="brand" href="#top" aria-label="Kairon home">
          <img src="/kairon-emblem.svg" alt="" width={34} height={34} />
          <span>Kairon<span className="brand-dot" /></span>
        </a>
        <nav aria-label="Primary">
          <ul className="nav-links">
            {links.map((l) => (
              <li key={l.href}><a href={l.href}>{l.label}</a></li>
            ))}
          </ul>
        </nav>
        <a className="btn btn-primary btn-sm" href={RELEASE.apkUrl} download>
          <Download /> <span>Get the APK</span>
        </a>
      </div>
    </header>
  );
}
