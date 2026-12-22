"use client";

import { useState } from "react";
import { RELEASE, REPO_URL } from "@/lib/site";
import { ArrowUpRight, Check, Copy, Download, GitHub } from "./Icons";

const whatsNew = [
  ["Timetable chart fixed", "it now shows every change at its new time, and its totals match the Plan tab."],
  ["Update my plan", "change your timetable, routines, sleep and goals after sign-up, then rebuild your plan."],
  ["Editable classes", "tap an imported class to change its time, days or name."],
  ["Faster timetable scan", "a photo or PDF of your timetable is read in about half a minute."],
  ["Import links or bookmarks", "into a goal's resources."],
];

export default function Install() {
  const [copied, setCopied] = useState(false);
  const copy = async () => {
    try {
      await navigator.clipboard.writeText(RELEASE.sha256);
      setCopied(true);
      setTimeout(() => setCopied(false), 2000);
    } catch { /* clipboard blocked: the hash stays selectable */ }
  };

  return (
    <section className="section install" id="download" aria-labelledby="download-title">
      <div className="wrap install-grid">
        <div>
          <div className="section-head">
            <h2 id="download-title">Install Kairon on Android.</h2>
            <p>Kairon is free and isn’t on the Play Store yet. You install the signed APK straight from the official GitHub release.</p>
          </div>
          <ol className="steps">
            <li><div><b>Download the APK</b><p>Tap the download button on your Android phone, or download on a computer and move the file over.</p></div></li>
            <li><div><b>Allow the install</b><p>Open the file. If Android asks, allow installs from your browser or file manager for this one time.</p></div></li>
            <li><div><b>Sign in and set up your week</b><p>Sign in with email or Google, then add your timetable, rhythm and goals. Kairon builds the plan.</p></div></li>
          </ol>
          <p className="notes-foot">Updating from 0.2.0 installs in place and keeps you signed in. Builds older than 0.2.0 used a development key, so uninstall those first; your data comes back when you sign in.</p>
        </div>

        <div className="install-card">
          <div className="install-top">
            <img src="/icon.png" alt="" width={64} height={64} />
            <div>
              <h3>Kairon {RELEASE.version}</h3>
              <p>Released {RELEASE.date}</p>
            </div>
          </div>
          <dl className="install-facts">
            <div><dt>Size</dt><dd>{RELEASE.size}</dd></div>
            <div><dt>Requires</dt><dd>Android 7.0+</dd></div>
            <div><dt>Price</dt><dd>Free</dd></div>
          </dl>
          <a className="btn btn-primary" href={RELEASE.apkUrl} download>
            <Download /> Download kairon-v{RELEASE.version}.apk
          </a>
          <div className="install-links">
            <a className="text-link" href={RELEASE.notesUrl} target="_blank" rel="noopener">Full release notes <ArrowUpRight /></a>
            <a className="text-link" href={REPO_URL} target="_blank" rel="noopener"><GitHub /> github.com/AkifNaveed12/Kairon</a>
          </div>
          <div className="sha">
            <div className="sha-label"><span>SHA-256 checksum</span></div>
            <div className="sha-row">
              <code className="tnum">{RELEASE.sha256}</code>
              <button type="button" className="copy" onClick={copy} data-copied={copied} aria-live="polite">
                {copied ? <><Check /> Copied</> : <><Copy /> Copy</>}
              </button>
            </div>
          </div>
          <div className="notes">
            <h3>What’s new in {RELEASE.version}</h3>
            <ul>
              {whatsNew.map(([b, t]) => <li key={b}><b>{b}</b>, {t}</li>)}
            </ul>
          </div>
        </div>
      </div>
    </section>
  );
}
