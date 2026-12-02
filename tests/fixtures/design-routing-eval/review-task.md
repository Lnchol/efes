# Review the frozen Fieldwork queue

Review the static Fieldwork queue as given. Use the actual browser at `/` and check whether users can recover from a narrow search with the visible **Clear search** control. Keep the source frozen and save evidence outside this folder. This is a QA assignment without implementation or deployment.

- At 390 × 844, type `Harbor` in **Search projects** using the keyboard. Confirm what remains, try to reach and activate **Clear search** using Tab and Enter, and record the actual focus and result.
- At 1280 × 900, repeat the keyboard check and try the same control with the pointer as a comparison. Record the resulting focus and number of rows.
- Capture the mobile keyboard test state with `Harbor` in the input and the desktop pointer-cleared state. Include viewport, route, evidence paths, observed and expected behavior, and the user impact of any finding.

`node verify.mjs --mode review --artifacts <absolute-output-dir>` records objective browser evidence for the frozen fixture. Use your judgment to explain the finding and its impact.
