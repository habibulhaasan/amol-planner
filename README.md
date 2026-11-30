# আমল প্ল্যানার — Next.js + Firebase

Daily check · monthly habit tracker · calendar planner, converted from the single-file HTML app.
Stack: **Next.js (App Router, latest) · React · TypeScript · Firebase Auth + Firestore · immer · lucide-react · html2canvas + jsPDF**.

## Run

```bash
npm install
cp .env.local.example .env.local   # fill in your Firebase web-app config
npm run dev                        # http://localhost:3000
```

## Firebase setup
1. Firebase Console → create a project → add a **Web app** → copy the config into `.env.local`.
2. **Authentication → Sign-in method**: enable *Google*, *Email/Password* and *Anonymous* (guest).
   Add your domain (e.g. your Vercel URL) under Authentication → Settings → Authorized domains.
3. **Firestore Database** → create (production mode).
4. Deploy rules: `npm i -g firebase-tools && firebase login && firebase use <project-id> && firebase deploy --only firestore:rules`
   (rules in `firestore.rules`: each user can only access `users/{their uid}/**`).

## Data model (Firestore)
| Path | Content |
|---|---|
| `users/{uid}/meta/config` | titles, theme colour, week start, zoom, page/view, daily-view days, shared category + habit list |
| `users/{uid}/habits/{YYYY-M}` | ticks per habit (`c`), task list (`t`), monthly intention (`nt`), extra lines (`nl`), optional month-only list (`cats`) |
| `users/{uid}/calendar/{YYYY-M}` | calendar tasks per day (`d`), month note (`nt`) |

(`M` is 0-based, as in the original: `2026-10` = November 2026.)
Edits apply instantly in memory, are written to Firestore after a 0.7 s debounce, flushed on tab hide, and synced live across devices. Offline persistence (IndexedDB) is enabled.

## Structure
```
src/
  app/            layout, page (auth gate), globals.css (original styles)
  context/        AuthContext · PlannerContext (Firestore sync + data actions) · UiContext (page/month/popups/toast/theme)
  hooks/          useMultiDate (multi-date task selection)
  lib/            types, constants (Bengali labels, default habits), utils (scheduling rules), fit (A4 fitting), pdf, firebase
  components/
    layout/       AppShell, Sidebar/BottomNav, TopBar, PageArea, SheetFrame, Popover
    habit/        HabitSheet (monthly tracker)
    calendar/     CalendarSheet, MultiDatePanel
    daily/        DailyView (1/3/7/14 days)
    form/         AddForm (new/edit habits & calendar tasks)
    auth/         LoginScreen, SetupNotice
    common/       Icon, ConfirmBtn, Editable
```

## Feature map (all kept from the original)
Daily check (1/3/7/14 days, strip, progress ring, check-all, add habit/category/task) · habit tracker (categories, reorder, rename, delete with confirm, weekday limits, N/A cells, totals, task list, monthly note, shared vs month-only list, copy from month, default list add/reset) · calendar (week start, inline tasks, Enter for next, copy-to-other-dates) · multi-date panel · add form (months/weekdays/range/specific dates, preview, edit, delete) · month/year view, zoom, colour themes, dark mode · A4 auto-fit · PDF export (1 month / whole year / both) · print.

## Notes
- Not yet run against a live Firebase project from the build sandbox (no network there): run `npm run typecheck` and `npm run build` after install.
- `next`, `react`, `lucide-react` use the `latest` tag; npm will pin the resolved versions in `package-lock.json`.
