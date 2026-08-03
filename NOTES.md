# Quadriday display mode decision

Question being answered:

> Which native macOS layout makes daily-report Todo review and four-quadrant execution feel clearest?

Three layouts were evaluated:

- A — Matrix overview: traditional navigation sidebar, 2×2 matrix, persistent detail inspector.
- B — Daily focus: Q1 and Q2 dominate; Q3/Q4 are intentionally secondary.
- C — Review workbench: pending-review Inbox, four draggable lanes, and source detail stay visible together.

Verdict: **keep all three as permanent, context-specific display modes**.

- Matrix is for planning and broad prioritization.
- Focus is for daily execution with Q1/Q2 emphasis.
- Review is for processing newly imported Todo candidates.
- The exploratory floating switcher has been removed. A persistent toolbar layout picker and `⌘1` / `⌘2` / `⌘3` shortcuts now expose the modes as a normal product feature.

Validated implementation findings:

- A durable file Inbox works while the App is closed and drains on launch.
- Replaying the same batch leaves 8 Todos and 1 batch receipt; 2 low-confidence items remain pending review.
- A newer batch updates source facts while preserving manual placement and completed state.
- The Command Line Tools build can compile native SwiftUI but lacks the SwiftData macro plugin; persistence therefore remains behind an atomic JSON `TodoStore` boundary for now.
- Visual QA passed for all three modes at 1200×768: A keeps the matrix and source inspector visible, B gives Q1/Q2 priority without clipping, and C keeps review, lanes, and source detail visible together.
- B initially collapsed its `HSplitView` to the panes' ideal height. Explicitly sizing both panes to the available geometry fixed it; the original repro no longer occurs after relaunch and mode switching.
- C used `underPageBackgroundColor`, which rendered as a disabled-looking gray on macOS 26. It now uses the normal window background while retaining quadrant tinting.
- Task selection, importance/urgency changes, automatic quadrant movement, restoring the model suggestion, quick-add presentation, and layout switching were exercised through the real App UI.
- A segmented `Picker` option must remain one semantic view. Using `HStack { Image; Text }` produced six macOS segments for three modes and mismatched their tags; the switcher now uses one tagged icon-only `Label` per mode with stable accessibility identifiers. UI regression checks assert three options, one selection, and matching content for every mode.
- Simplified Chinese and English now use paired localization resources. The toolbar switcher is icon-only while retaining localized tooltips, accessibility labels, keyboard shortcuts, and exactly three actionable segments in both languages.
- A native SwiftUI `Settings` scene exposes System, Simplified Chinese, and English language choices through `⌘,`. The App-level preference rebuilds localized view state immediately while preserving the shared model, and the last Inbox result is stored as data so its status message can be re-rendered in the new language without rescanning.
- Computer Use could not synthesize a native SwiftUI drag session, so drag-and-drop still needs one manual mouse check; the same state transition and persistence path passed through the detail toggles and the isolated core smoke run.

The UI question is now closed. The remaining promotion step is replacing the MVP JSON persistence with the production persistence implementation and adding distribution hardening.
