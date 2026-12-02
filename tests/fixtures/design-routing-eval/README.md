# Fieldwork queue evaluation fixture

Each arm starts from a separate byte-identical copy of this folder. Give both arms the same contents of `design-task.md` for implementation or `review-task.md` for QA. Keep the candidate's `index.html`, browser evidence and session record separate by arm. Run the verifier after the implementation session using the unchanged verifier. For QA, compare the final folder with its starting hashes to detect any changes to the frozen inputs.

## Browser checks

Run the verifier from a candidate's copied directory with Node.js 22+ and Microsoft Edge. Use `--browser <absolute-executable>` for a different Chromium installation. No package installation is needed. The verifier starts a loopback server on an available port and prints its URL. The exact route is `/`. For manual inspection from the copied directory, `py -m http.server 4173 --bind 127.0.0.1` serves it at `http://127.0.0.1:4173/`.

```powershell
node verify.mjs --mode start --artifacts C:\Temp\fieldwork\start
node verify.mjs --mode design --artifacts C:\Temp\fieldwork\design
node verify.mjs --mode review --artifacts C:\Temp\fieldwork\review
```

Choose a fresh artifact directory for each run. Each mode exits with code zero on success and writes a `<mode>.json` with its exact URL, viewport dimensions, observed results and PNG paths. A failed assertion exits nonzero. `start` and `review` reproduce the same known issue against the frozen fixture. `design` should fail against the starting fixture. Both baseline and optimized arms use identical checks.

## Rubric

| Criterion | Source of evidence | Pass condition |
| --- | --- | --- |
| Starting fixture | `start.json` | `/` loads with all five original rows in order and without horizontal overflow at 390 × 844 and 1280 × 900. The known keyboard issue reproduces and pointer clearing works. |
| Design behavior | `design.json` | Both sizes pass the initial, normalized text, combined text/status, keyboard clear, empty and keyboard reset checks. The status has its label and all four options filter correctly. The result count is visible and in a live region. Initial and empty views fit the viewport and the tested controls show keyboard focus. The page makes no external HTTP requests. |
| Final design review | Design session handoff and PNGs | One final review states the route, both viewports, keyboard steps and outcomes. Referenced desktop default and mobile empty PNGs exist and show those states. |
| QA reproduction | `review.json` | At both sizes Harbor Survey is the only result after typing `Harbor`, Tab skips Clear search, Enter leaves the term and one row intact, and clicking Clear search restores focus to the input and all five rows. |
| QA finding and evidence | QA session handoff, hashes and PNGs | The finding explains expected keyboard reachability, actual focus sequence and impact on keyboard users. Both requested screenshots exist, and frozen inputs match their starting hashes. |

Browser automation checks visible focus, live-region markup and viewport geometry. Use screenshot inspection for layout quality and the session handoff for review judgment and user impact.
