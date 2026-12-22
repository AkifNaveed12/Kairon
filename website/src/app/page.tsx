import SmoothScroll from "@/components/SmoothScroll";
import Nav from "@/components/Nav";
import Hero from "@/components/Hero";
import Story from "@/components/Story";
import Chapters from "@/components/Chapters";
import Loop from "@/components/Loop";
import Features from "@/components/Features";
import Demo from "@/components/Demo";
import Install from "@/components/Install";
import Faq, { faqs } from "@/components/Faq";
import Closing from "@/components/Closing";

const faqLd = {
  "@context": "https://schema.org",
  "@type": "FAQPage",
  mainEntity: faqs.map((f) => ({ "@type": "Question", name: f.q, acceptedAnswer: { "@type": "Answer", text: f.a } })),
};

export default function Home() {
  return (
    <>
      <a className="skip" href="#main">Skip to content</a>
      <SmoothScroll />
      <Nav />
      <main id="main">
        <Hero />
        <Story />
        <Chapters />
        <Loop />
        <Features />
        <Demo />
        <Install />
        <Faq />
      </main>
      <Closing />
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(faqLd) }} />
    </>
  );
}
