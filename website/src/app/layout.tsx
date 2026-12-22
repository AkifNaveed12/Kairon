import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";
import { RELEASE, REPO_URL, SITE_URL } from "@/lib/site";
import "./globals.css";

const hanken = localFont({
  src: [
    { path: "./fonts/HankenGrotesk-Regular.ttf", weight: "400" },
    { path: "./fonts/HankenGrotesk-Medium.ttf", weight: "500" },
    { path: "./fonts/HankenGrotesk-SemiBold.ttf", weight: "600" },
    { path: "./fonts/HankenGrotesk-Bold.ttf", weight: "700" },
  ],
  variable: "--font-hanken",
  display: "swap",
});

const title = "Kairon: adaptive study planner for Android";
const description =
  "Kairon is a free study planner app for Android. It plans your goals around classes, routines and sleep, and moves missed study sessions back into the same week.";

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: { default: title, template: "%s · Kairon" },
  description,
  applicationName: "Kairon",
  keywords: [
    "study planner app",
    "student planner Android",
    "adaptive study planner",
    "study schedule maker",
    "timetable planner",
    "reschedule missed study sessions",
    "weekly study plan",
    "self-study planner",
    "free study planner APK",
    "Kairon app",
  ],
  alternates: { canonical: "/" },
  openGraph: {
    type: "website",
    url: SITE_URL,
    siteName: "Kairon",
    title,
    description,
    images: [{ url: "/og.png", width: 1200, height: 630, alt: "Kairon, your time planned intelligently" }],
  },
  twitter: { card: "summary_large_image", title, description, images: ["/og.png"] },
  robots: { index: true, follow: true },
};

export const viewport: Viewport = {
  themeColor: "#FAF8F4",
  colorScheme: "light",
};

const jsonLd = {
  "@context": "https://schema.org",
  "@type": "SoftwareApplication",
  name: "Kairon",
  operatingSystem: "Android 7.0+",
  applicationCategory: "EducationalApplication",
  softwareVersion: RELEASE.version,
  datePublished: RELEASE.isoDate,
  downloadUrl: RELEASE.apkUrl,
  url: SITE_URL,
  sameAs: [REPO_URL],
  description,
  offers: { "@type": "Offer", price: "0", priceCurrency: "USD" },
};

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="en" className={hanken.variable}>
      <body>
        <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }} />
        {children}
      </body>
    </html>
  );
}
