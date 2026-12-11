import { RELEASE, REPO_URL } from "@/lib/site";
import { Download, GitHub } from "./Icons";

export default function Closing() {
  return (
    <>
      <section className="section closing" aria-labelledby="closing-title">
        <div className="wrap">
          <h2 id="closing-title">Plan the week once. Let Kairon keep it.</h2>
          <p>Free for Android. Your timetable, your rhythm, your goals, in one plan that adjusts when life does.</p>
          <div className="hero-actions">
            <a className="btn btn-primary" href={RELEASE.apkUrl} download><Download /> Download APK · v{RELEASE.version}</a>
            <a className="btn btn-quiet" href={REPO_URL} target="_blank" rel="noopener"><GitHub /> Source on GitHub</a>
          </div>
        </div>
      </section>
      <footer className="footer">
        <div className="wrap footer-inner">
          <a className="brand" href="#top" aria-label="Back to top">
            <img src="/kairon-emblem.svg" alt="" width={34} height={34} />
            <span>Kairon<span className="brand-dot" /></span>
          </a>
          <nav aria-label="Footer">
            <a href="#how">How it works</a>
            <a href="#features">Features</a>
            <a href="#download">Download</a>
            <a href="#faq">FAQ</a>
            <a href={RELEASE.notesUrl} target="_blank" rel="noopener">Release notes</a>
            <a href={REPO_URL} target="_blank" rel="noopener">GitHub</a>
          </nav>
          <p>© 2026 Kairon. Free to use, source public on GitHub. Android only for now.</p>
        </div>
      </footer>
    </>
  );
}
