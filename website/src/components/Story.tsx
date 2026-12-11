import ScrollReveal from "./reactbits/ScrollReveal";
import { Calendar, Tabs, Target } from "./Icons";

export default function Story() {
  return (
    <section className="section problem" aria-label="The problem">
      <div className="wrap">
        <ScrollReveal baseOpacity={0.14} enableBlur blurStrength={6} baseRotation={0} wordAnimationEnd="bottom 55%">
          Your timetable is in one app. Your goals are in your head. Your course is in a browser tab. By Tuesday, the plan is gone.
        </ScrollReveal>

        <div className="mess" aria-label="Example: one student's week before Kairon">
          <article className="scrap scrap-1">
            <h3><Calendar /> Timetable photo, BSE-5B</h3>
            <ul>
              <li><span>Operating Systems</span><span>09:30</span></li>
              <li><span>Software Design</span><span>11:30</span></li>
              <li><span>COAL Lab</span><span>14:30</span></li>
              <li><span>Dinner, family call</span><span>20:00</span></li>
            </ul>
          </article>
          <article className="scrap scrap-2">
            <h3><Target /> A promise to yourself</h3>
            <ul>
              <li><span>Learn FastAPI</span><span>10 h / week</span></li>
              <li><span className="strike">Monday, 1 h</span><span>missed</span></li>
              <li><span className="strike">Tuesday, 1 h</span><span>missed</span></li>
            </ul>
          </article>
          <article className="scrap scrap-3">
            <h3><Tabs /> Open tabs</h3>
            <div className="scrap-tabs">
              <span>FastAPI playlist, lecture 7</span>
              <span>OS assignment PDF</span>
              <span>Notion: semester notes</span>
              <span>Google Calendar</span>
            </div>
          </article>
        </div>

        <p className="story-line">
          This is a real week from a fifth-semester software engineering timetable: classes until 16:30, dinner at 20:00,
          a family call until 21:00, sleep by 01:00. <strong>Kairon was built to plan exactly this week</strong>, and to keep
          it planned when Monday goes wrong.
        </p>
      </div>
    </section>
  );
}
