# Hushfren

> Real-time anonymous timeline & safe 1-on-1 DM — zero-build single-file web app powered by Supabase.

[![Live Site](https://img.shields.io/badge/Live-hushfren.pages.dev-0F766E?style=flat-square)](https://hushfren.pages.dev)
[![Stack](https://img.shields.io/badge/Frontend-Single--File%20HTML%2FCSS%2FJS-17171A?style=flat-square)](#tech-stack)
[![Backend](https://img.shields.io/badge/Backend-Supabase%20Realtime-3ECF8E?style=flat-square&logo=supabase&logoColor=white)](#tech-stack)
[![Hosting](https://img.shields.io/badge/Hosted%20on-Cloudflare%20Pages-F38020?style=flat-square&logo=cloudflarepages&logoColor=white)](https://pages.cloudflare.com/)

**Hushfren** is a calm, warm editorial anonymous social web app designed for quick thoughts, discussions, and opt-in private conversations — without accounts, build pipelines, or heavy frameworks.

---

## ✨ Key Features

- **Dual Timelines & Bilingual UI (`🌐 | 🇮🇩`)**
  Switch seamlessly between the **Global** timeline (default, English) and **Indonesia** timeline (Bahasa Indonesia) directly from the header. Topics automatically adapt:
  - Global: `All` · `Vent` · `Opinion` · `Work` · `Random`
  - Indonesia: `Semua` · `Curhat` · `Opini` · `Kerja` · `Random`
- **Two Card Styles**
  - **Texting** — clean, lightweight timeline text posts.
  - **Highlight Card** — soft pastel gradient quote cards set in *Newsreader* serif typography.
- **Real-Time Feed & Reply Threads**
  - Live updates for new posts, likes (via RPC), and chronological reply threads through Supabase Realtime WebSockets.
  - Sort by **Latest** or **Popular** (likes + replies), filter by topic chips, and locally hide reported posts.
- **Safe Anonymous 1-on-1 DM**
  - Authors choose per-post whether to enable **Allow DM**.
  - Incoming messages arrive as **DM Requests** with explicit **Accept** (`ACTIVE`) or **Decline & Block** (`BLOCKED`) controls, plus an unread badge in the bottom navigation bar.
- **Ephemeral Anonymous Identity**
  - Automatic session alias (`Anon #XX`) with deterministic color avatars backed by Supabase Anonymous Sign-Ins.
- **Client + Server Moderation & UGC Safety**
  - Enforces character limits (280 chars for posts/replies, 500 chars for DMs), anti-spam checks (repeated characters & excessive hashtags), keyword filtering, and server-side rate limiting.
  - First-time **Community Guidelines** acceptance gate before posting, replying, or sending DMs.
  - **Report & Block** flow with structured violation reasons for both posts and replies, instant local hiding, full user blocking across feed/replies/DMs, and unblock management inside the **Privacy & Rules** panel.
  - Public bilingual **Privacy Policy & Community Guidelines** page (`/privacy.html`).
- **Installable Progressive Web App (PWA)**
  - Includes web app manifest (`manifest.webmanifest`), maskable Android icons, offline-resilient app-shell Service Worker (`sw.js`), and in-app **Install App** prompt — ready for Android Home Screen or Google Play TWA packaging.

---

## 🛠️ Tech Stack

| Layer | Technology |
| :--- | :--- |
| **Frontend** | Standalone single-file `index.html` (Vanilla JS, semantic HTML, responsive CSS) |
| **PWA & Offline Shell** | `manifest.webmanifest`, `sw.js`, standard & maskable PNG icons |
| **Typography & Theme** | `Plus Jakarta Sans` + `Newsreader`, warm editorial paper (`#F6F4EF`) & deep pine-teal (`#0F766E`) |
| **Backend & Realtime** | [Supabase](https://supabase.com/) (PostgreSQL, Row-Level Security, Realtime WebSockets, RPC & triggers) |
| **Authentication** | Supabase Anonymous Sign-Ins |
| **Hosting** | Cloudflare Pages ([`hushfren.pages.dev`](https://hushfren.pages.dev)) |

---

## 📁 Project Structure

```text
hushfren/
├── index.html              # Complete standalone application (markup, styles, i18n, Supabase client & UI)
├── privacy.html            # Public bilingual Privacy Policy & UGC Community Guidelines
├── manifest.webmanifest    # PWA manifest (standalone mode, icons, theme colors)
├── sw.js                   # Service Worker (app-shell caching, Supabase realtime passthrough)
├── icon-192.png            # PWA icon (192x192)
├── icon-512.png            # PWA icon (512x512)
├── icon-512-maskable.png   # Android adaptive maskable icon (512x512)
├── og-image.png            # Open Graph / X social link preview card (1200x630)
├── apple-touch-icon.png    # Home screen app icon (1024x1024)
└── README.md               # Project overview & documentation
```

---

## 🚀 Running Locally

No bundler or install step is required.

1. Clone the repository:
   ```bash
   git clone https://github.com/itshydra21/hushfren.git
   cd hushfren
   ```
2. *(Optional)* To connect your own Supabase project, update `window.HUSHFREN_CONFIG` at the top of `index.html` with your `SUPABASE_URL` and `SUPABASE_ANON_KEY`, enable **Anonymous Sign-Ins**, and configure the database tables (`posts`, `replies`, `conversations`, `messages`), RLS policies, and Realtime publication.
3. Open `index.html` directly in a browser or serve it locally:
   ```bash
   npx serve .
   ```