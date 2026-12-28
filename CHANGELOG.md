# Changelog

All notable changes to **Hushfren** are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [1.5.9] - 2026-12-28

### Improved (SEO & Discoverability)
- **Dedicated Static About & FAQ Page (`/tentang/`)** — added a lightweight pure-HTML page with Schema.org `FAQPage`, `Organization`, and `BreadcrumbList` JSON-LD plus automatic Dark Mode sync so search crawlers can index Hushfren's brand identity, features, and FAQs without waiting for client-side JavaScript.
- **Technical SEO Polish** — updated root document language to `<html lang="id">`, normalized all internal `/privacy` links to `/privacy/` (eliminating `308` redirects), cross-linked `/` ↔ `/tentang/` ↔ `/privacy/`, updated `sitemap.xml`, and bumped Service Worker cache to `v18`.

---

## [1.5.8] - 2026-12-27

### Added
- **Trial Server-Side DM Keyword Filter (Pauseable from Hushfren HQ)** — extended Hushfren's centralized dynamic keyword blocklist (`moderation_config.blocked_keywords`) to protect both DM requests (`conversations`) and DM messages (`messages`) on `BEFORE INSERT`, preventing spam/scam previews from creating ghost DM requests or triggering push notifications. Added a 1-tap **Pause / Aktifkan Filter DM** control directly inside **Hushfren HQ (`/admin` → Auto-Moderasi)** plus clean SQL migration and permanent revoke snippets in `supabase/sql/dm_blocklist_trial.sql`.

---

## [1.5.7] - 2026-12-24

### Fixed & Polished
- **Dark Mode Contrast & Softened Surfaces** — fixed unreadable white-on-white active topic pill (`Curhat`), active sort tab (`Terbaru`/`Populer`), and toast notifications in Dark Mode. Added cohesive dark-mode palettes for topic badges, anonymous avatar circles (instant CSS variable switching between Light & Dark), unread notification cards, enabled push cards, incoming DM request pills, toggle tracks, and secondary/danger button hover states.

---

## [1.5.6] - 2026-12-23

### Fixed & Hardened
- **Verified Cross-Domain Session Migration** — `#initSupabase()` now inspects the `{ data, error }` return value of `supabase.auth.setSession()`, verifies the restored UID against the legacy payload's expected UID, avoids overwriting an already-matched active session with stale tokens from `hushfren.pages.dev`, retries once via `refreshSession()`, defers `MIGRATED_FLAG_KEY` on transient network errors so the next visit retries automatically, and logs/surfaces a clear toast notice instead of failing silently if an old refresh token expired.
- **Session ID Display in Privacy & Rules Modal** — added a compact copyable 8-character Session ID row (and legacy expired session diagnostic when applicable) inside **Privacy & Rules** for easier troubleshooting.

---

## [1.5.5] - 2026-12-22

### Improved
- **Zero-Click Automatic Anon Sync on `hushfren.com`** — first-time visits on `hushfren.com` automatically run a silent one-time check against `hushfren.pages.dev` (skipping search crawlers/Googlebot and browsers with disabled storage) to pull any existing `Anon #XXXX`, Supabase session, DMs, and post ownership seamlessly with zero buttons or user prompts. Removed the manual restore button from the Privacy modal to keep the UI clean.

---

## [1.5.4] - 2026-12-22

### Added
- **Seamless Cross-Domain Anon Migration (`hushfren.pages.dev` → `hushfren.com`)** — automatically transfers each returning user's exact `Anon #XXXX` alias, Supabase anonymous session (preserving old post ownership/deletion and DM history), likes, blocked users, theme, and timeline region via client-side URL fragment (never sent to servers, immediately cleared from the address bar), plus a 1-tap **Restore Previous Anon** button inside **Privacy & Rules** and automatic `www.hushfren.com` → `hushfren.com` normalization.

---

## [1.5.3] - 2026-12-22

### Changed
- **Primary Domain Migration to `https://hushfren.com`** — updated canonical URLs, Open Graph / Twitter Cards, Schema.org JSON-LD entity graph, `robots.txt`, `sitemap.xml`, CSP `_headers`, `/privacy` independence notice, Highlight Card PNG watermark, and documentation to the new primary `.com` domain (keeping `hushfren.pages.dev` working smoothly during DNS transition).

---

## [1.5.2] - 2026-12-22

### Added
- **Google SEO & Brand Entity Clarity** — added `robots.txt` (blocking `/admin`), `sitemap.xml`, Schema.org JSON-LD (`Organization`, `WebSite`, `WebApplication` with official `sameAs` links), Indonesian/English SEO metadata, and crawlable `<noscript>` summary in `index.html`.
- **Official Non-Affiliation Notice (`/privacy`)** — added canonical SEO metadata and an explicit bilingual statement clarifying that Hushfren is an independent open-source project not affiliated with Waroenk AI or any external brand.

---

## [1.5.1] - 2026-12-22

### Changed
- **Extra Privacy for `Curhat` / `Vent` Posts** — removed both **Share** (`Bagikan`) and **Download PNG** (`Simpan`) buttons and handler actions from posts tagged `Curhat` / `Vent`, keeping postcard export & sharing strictly for non-vent topics (`Opini`, `Kerja`, `Random`).

---

## [1.5.0] - 2026-12-21

### Added
- **Auto-Moderation & Visual Admin Dashboard (`/admin`)** — zero-SQL visual moderation dashboard ([`admin/index.html`](./admin/index.html)) backed by passkey-protected RPCs ([`supabase/sql/moderation_admin.sql`](./supabase/sql/moderation_admin.sql)):
  - Persistent `content_reports` + automatic hiding/deletion once unique reports reach the configurable threshold (default `3`).
  - Server-side dynamic keyword blocklist trigger editable directly from `/admin`.
  - Live **DAU / WAU / MAU** overview, 1-click post hide/restore, 1-click channel mover (`🇮🇩 ↔ 🌐`), and 1-click reply deletion.
- **Smart Push Notification Reminder** — non-intrusive top feed banner prompting users to enable lock-screen Web Push in 1 tap (with 24-hour dismiss cooldown and smart trigger right after publishing).
- **Post Sharing & Highlight Card PNG Download** — added **Share** (native Web Share API + clipboard fallback) on all Texting & Highlight posts, plus 1-tap **Save / Download** on Highlight Cards exporting a crisp `1080×1350` (4:5) PNG card with Hushfren branding & watermark.
- **Dark Mode (`🌙` / `☀️`)** — warm Midnight Pine editorial dark theme with anti-flash persistence, dark-pastel Highlight Card gradients, and synchronized theme-color support across both the main app and `/admin`.

---

## [1.4.4] - 2026-12-18

### Changed
- **Tidy Repository Folder Structure** — organized loose root assets and pages into clean folders (`assets/icons/`, `assets/social/`, `privacy/index.html`, `pwa/manifest.webmanifest`, and `supabase/sql/push_notifications.sql`), leaving only essential root web/GitHub entry files (`index.html`, `sw.js`, `_headers`, `README.md`, `CHANGELOG.md`).
- Updated all manifest, Open Graph, Service Worker (`hushfren-shell-v8`), privacy (`/privacy`), and documentation references to the organized paths.

---

## [1.4.3] - 2026-12-18

### Added
- **Official Social Toggle (`Instagram` | `X`)** — added a clean segmented social pill toggle linking to [`@hushfren_anon`](https://www.instagram.com/hushfren_anon?cnvx=MTlhb3dzZ2c4Z2k1OQ==) (Instagram) and [`@Hushfren`](https://x.com/Hushfren) (X / Twitter) in the footer (all devices) and desktop header (hidden on mobile `<= 540px` to keep header layout clean).

---

## [1.4.2] - 2026-12-17

### Improved
- **Auto-Detect Initial Timeline for New Visitors** — automatically opens **🇮🇩 Indonesia** for first-time visitors with Indonesian browser locale (`id`) or Indonesian timezones (`Asia/Jakarta`, `Makassar`, `Jayapura`, `Pontianak`) and **🌐 Global** for international visitors, while still preserving manual switches.
- **Smart Language Auto-Routing in Composer** — detects Indonesian vs. English as users type and automatically routes the composer destination channel (with a 1-tap undo/switch banner if manually overridden).
- **Explicit Channel Submit CTA** — the publish button now explicitly displays **`Kirim ke 🇮🇩 ID`** / **`Post to 🌐 Global`** so users always see which timeline their post will land in.

---

## [1.4.1] - 2026-12-17

### Security
- Added Cloudflare Pages `_headers` with strict **Content-Security-Policy (CSP)**, `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, `Referrer-Policy`, `Permissions-Policy`, `Strict-Transport-Security`, and `Cache-Control: no-cache` for `/sw.js`.
- Pinned `@supabase/supabase-js` CDN script to exact version `2.120.1` with **SHA-384 Subresource Integrity (SRI)** and `crossorigin="anonymous"`.
- Enforced same-origin URL validation in Service Worker (`sw.js` `hushfren-shell-v5` `notificationclick`) and `handleDeepLinkUrl`, plus `escapeCssValue()` escaping on dynamic `querySelector` attribute lookups.

---

## [1.4.0] - 2026-12-17

### Added
- **In-App Notifications Tab (`Feed | Alerts | DM`)** with live unread badge, real-time toasts, catch-up sync, and tap-to-jump thread highlighting for post replies and `@Anon` mentions.
- **Per-Comment `@Anon` Replies** — tap **Reply** on any comment to pre-tag `@Anon #XXXX` directly, rendered as mention pills in comment threads and linked to mention alerts.
- **Delete Own Comment** — comment authors now see a **Delete** button (with confirmation modal) powered by the `delete_own_reply` RPC and instant Supabase Realtime `DELETE` synchronization across connected devices.
- **Lock-Screen Web Push Notifications (VAPID)**:
  - Free, zero-dependency Supabase Edge Function (`supabase/functions/send-push/index.ts`) implemented in 100% native Web Crypto API (`aes128gcm` + `ES256`) and `fetch()`.
  - Database schema, RLS policies, explicit `service_role` table grants, `upsert_push_subscription` RPC, and `pg_net` triggers in `supabase/push_notifications.sql` for reply, mention, and DM request alerts.
  - Service Worker `push` & `notificationclick` deep-link handlers in `sw.js`.
  - Built-in **Test Push** verification button inside the **Notifications** tab and instant confirmation alert upon enabling push.

### Fixed
- Fixed Service Worker (`sw.js` `hushfren-shell-v4`) precaching to use canonical Cloudflare Pages pretty URLs (`/` and `/privacy`) and skip redirected responses, avoiding `308` redirect errors on install.
- Fixed Service Worker push registration timing so enabling notifications works reliably on first visit without waiting for `window.load`.
- Added explicit `service_role` grants and database error diagnostics to `send-push` so Edge Function queries succeed reliably under strict table-level privileges.

---

## [1.3.0] - 2026-12-16

### Added
- **Composer Target Timeline Picker** — choose whether to publish to **Global (`🌐`)** or **Indonesia (`🇮🇩`)** directly inside the post composer regardless of the currently viewed timeline, with automatic timeline switch on publish.
- **Delete Own Post** — post authors see a **Delete** action (with confirmation modal) instead of *Report* on their own posts, backed by the server-side `delete_own_post` RPC with instant real-time removal.
- **Consistent Browser-Bound Anonymous Profile** — persistent 4-digit anonymous identity (`Anon #1000–#9999`) stored across `localStorage`, a 1-year first-party cookie, and deterministic browser fallback so aliases stay consistent across reloads, threads, and DMs.

---

## [1.2.0] - 2026-12-16

### Added
- **Installable Progressive Web App (PWA)** — added `manifest.webmanifest`, app-shell Service Worker (`sw.js`), standard & Android adaptive maskable icons (`icon-192.png`, `icon-512.png`, `icon-512-maskable.png`), and an in-app **Install App** prompt.
- **UGC Safety & Policy Compliance**:
  - Public bilingual **Privacy Policy & Community Guidelines** page (`privacy.html`).
  - First-time **Community Guidelines** consent gate before posting, replying, or sending DMs.
  - Structured 5-reason **Report** modal for both posts and replies.
  - Cross-app **User Blocking** (hides posts, replies, and DMs) with an **Unblock** manager inside **Privacy & Rules**.

---

## [1.1.0] - 2026-12-16

### Added
- **Brand Identity & Social Metadata** — minimalist H monogram header mark and favicon, Open Graph / Twitter Card preview (`og-image.png`), `apple-touch-icon.png`, and canonical URL metadata.
- **Cloudflare Pages Hosting** — deployed live at [`https://hushfren.pages.dev`](https://hushfren.pages.dev).

### Changed
- Improved mobile layout (`<= 540px`) so the brand header, timeline switcher (`🌐 | 🇮🇩`), compact live status indicator, and 2-column card style switcher remain crisp and collision-free on small screens.
- Refined Highlight Card copy and visual polish.

---

## [1.0.0] - 2026-12-16

### Added
- Initial zero-build, single-file release (`index.html`) powered by **Supabase Realtime** & **Anonymous Sign-Ins**.
- Dual bilingual timelines (**Global** `🌐` / **Indonesia** `🇮🇩`) with localized topic chips (`All / Vent / Opinion / Work / Random` ↔ `Semua / Curhat / Opini / Kerja / Random`).
- Two post formats: **Texting** and pastel serif **Highlight Card**.
- Real-time feed with **Latest** & **Popular** sorting, chronological reply threads, Likes RPC, opt-in 1-on-1 **DM Requests** (`Accept` / `Decline & Block`), and client + server anti-spam moderation & rate limiting.
