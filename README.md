# To-Do AI

A calm, tactile To-Do web app built with vanilla HTML, CSS, and JavaScript — no build step, no tracking, and instant offline persistence via `localStorage`.

## Features

- **Smart Quick-Add Parser** — Type natural metadata right in the task bar with live preview chips:
  - Priority: `!high`, `!med`, `!low` (or `!p1`, `!p2`, `!p3`)
  - Lists: `#work`, `#personal`, `#study`, `#inbox` (or any custom list)
  - Due dates: `today`, `tomorrow`, `next week`, or weekday names (`friday`, `mon`, etc.)
  - Times: `4pm`, `9:30am`, `14:30`
  - Star: `!important` or `!star`
- **Smart Views** — Today, Upcoming, Important, All Tasks, and Completed with live badge counts and a completion progress ring.
- **Custom Lists** — Create color-coded lists and organize tasks cleanly.
- **Task Details Drawer** — Click any task to edit its title, notes, due date, time, priority, list, star status, and interactive **subtasks**.
- **Search, Filter & Sort** — Instant search, status tabs (All / Active / Done), and sorting by manual order, due date, priority, newest, or A–Z.
- **Drag-and-Drop Reordering** — Reorder active tasks directly in Manual order mode.
- **Undo Notifications** — Accidental delete or bulk clear? Click **Undo** in the toast notification.
- **Light & Dark Themes** — Warm paper-and-ink light mode and warm espresso dark mode.
- **Portable Backups** — Export and import your tasks anytime as JSON.
- **Keyboard Shortcuts** — `N` to add a new task, `/` to search, `Esc` to close drawers or clear search.

## Running Locally

Just open `index.html` in any modern browser, or serve it locally:

```bash
python3 -m http.server 8000
```

Then visit `http://localhost:8000`.

## Deploying to GitHub Pages

1. Open your repository **Settings → Pages**.
2. Under **Build and deployment**, select **Deploy from a branch**.
3. Choose the `main` branch and `/ (root)` folder, then click **Save**.
4. Your app will be live at `https://<your-username>.github.io/to-do-ai/`.

## Tech Stack

- HTML5 (semantic, accessible landmarks)
- Vanilla CSS (custom properties, light/dark themes, responsive layout)
- Vanilla JavaScript (zero dependencies, `localStorage` persistence)
