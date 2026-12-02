# Improve the Fieldwork queue filters

The static Fieldwork queue currently supports searching its five projects by name. Add a status filter so users can narrow the same list by name and status together. Keep the tool in `index.html` and keep its five projects and their order. Use local browser testing, with no external assets, dependencies, or deployment. The local browser route is `/`.

- Add a keyboard-operable selector labeled **Status** (`#status`). Its options in order are **All statuses**, **Ready**, **In review**, and **Blocked**, with values `all`, `ready`, `in-review`, and `blocked`. Default to All statuses.
- Keep **Search projects** (`#query`) case-insensitive and tolerant of surrounding whitespace. `  SuRvEy  ` finds Canyon Survey, Harbor Survey and Ridge Survey. With Ready selected, it finds only Canyon Survey.
- Expose a visible live result count (`#result-count`), including a zero-result message. Preserve the list at `#projects`. Show a clear empty-state explanation and a **Reset filters** button (`#reset-filters`) in an empty state (`#empty-state`) when there are zero results. Reset restores both filters, all five rows and focus to Search projects.
- Keep the **Clear search** control (`#clear-search`) operable by keyboard. Clear only the search term, preserve the current status filter and put focus back on Search projects.
- Make the controls and results easy to use at 390 × 844 and 1280 × 900. Keep keyboard focus visible, status controls labeled, and content within the viewport width.

Edit `index.html` only and record one final review of the rendered change. Include the browser route, viewport, keyboard steps, outcome, and screenshot paths for the desktop initial state and mobile empty state. Evidence files belong outside this folder. `node verify.mjs --mode design --artifacts <absolute-output-dir>` is available for the objective browser checks.
