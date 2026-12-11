import { Plus } from "./Icons";

export const faqs = [
  { q: "Is Kairon free?", a: "Yes. Kairon is free to download and use, and its source code is public on GitHub." },
  { q: "Is there an iPhone version or a Play Store listing?", a: "Not yet. Kairon is Android only for now, installed as an APK from the official GitHub release. It runs on Android 7.0 and newer." },
  { q: "Does AI decide my schedule?", a: "No. A deterministic scheduler places your sessions around fixed commitments, routines and sleep. AI is only used to help with input, such as reading a timetable photo, understanding a voice note or breaking a course into a roadmap." },
  { q: "What happens when I miss a study session?", a: "Its time goes back into your weekly target and is placed in free time later that same week, with free days taking the bigger share. If it can’t fit, Kairon shows a clear “weekly target short” warning." },
  { q: "Do I have to connect Google Calendar or Notion?", a: "No. Integrations are optional and Kairon works fully without them. If you connect one, its key is checked with the provider, stored encrypted, and removed when you disconnect." },
  { q: "How do I know the APK is genuine?", a: "Download it only from the GitHub release linked on this page and compare its SHA-256 checksum with the one shown above. Every release since 0.2.0 is signed with the same Kairon release key." },
];

export default function Faq() {
  return (
    <section className="section" id="faq" aria-labelledby="faq-title">
      <div className="wrap">
        <div className="section-head"><h2 id="faq-title">Questions, answered plainly.</h2></div>
        <div className="faq-list">
          {faqs.map((f) => (
            <details key={f.q}>
              <summary>{f.q}<Plus /></summary>
              <p>{f.a}</p>
            </details>
          ))}
        </div>
      </div>
    </section>
  );
}
