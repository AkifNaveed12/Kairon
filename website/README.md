# Kairon website

Marketing site for the Kairon Android app: https://getkairon.vercel.app

Next.js (static export) + GSAP ScrollTrigger + Framer Motion + Lenis, with React Bits components
(`src/components/reactbits`: SplitText, ScrollReveal, Magnet). Fonts and logo come from `mobile/assets`.
This folder is independent of `mobile/` and `backend/`.

```bash
npm install
npm run dev      # http://localhost:3000
npm run build    # static site in out/
vercel deploy --prod --yes   # project "kairon", domain getkairon.vercel.app (CLI deploys only, no Git link)
```

New release: update `RELEASE` in `src/lib/site.ts`, the download block in `public/llms.txt`, and swap screens in
`public/screens` (captured from the emulator, 720px WebP).
