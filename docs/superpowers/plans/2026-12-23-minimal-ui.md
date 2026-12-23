# Minimal UI Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Restyle the bar, results, Settings and logo to be flat and quiet.

**Architecture:** Change the shared tokens and styles in `ContentView.swift` first, then each screen. The only new logic is finding heading lines in the finished prompt.

**Tech Stack:** SwiftUI, AppKit, SwiftPM.

**Spec:** `docs/superpowers/specs/2026-12-23-minimal-ui-design.md`

## Global Constraints
- macOS 14+, Command Line Tools only: no `@State`, no new dependencies.
- No changes to behavior, keyboard shortcuts, accessibility labels, pipeline or meta-prompts.
- Coral (`Color.spark`) only in the chevron mark, the cursor and the selection tint.
- Type sizes 11, 12, 13, 15, 20. Spacing multiples of 4. Radius 8, 12, 16.
- Never replace `/Applications/PromptImprover.app` without asking.

## Review Focus
- `#` comment inside a fenced code block: not styled as a heading (Task 2 test).
- Very long output while streaming: stays smooth, preview still clips at 8 lines.
- Reduce Motion on: the cursor does not blink.
- Long model or provider names: control row and provider list truncate without wrapping.
- Empty or missing API key: the warning is still obvious without the extra dots.

Every task ends with `swift build` (no errors) and a commit of only its files.

### Task 1: Shared styles and logo
**Files:** Modify `Sources/PromptImprover/ContentView.swift` (shared styling), `Logo.swift`, `PromptImproverApp.swift` (`MenuBarIcon`), `QuickBarView.swift` (`PromptGlyph`), `README.md` (`>_✦` becomes `>_`).

**Interfaces:** Produces `CursorMark(blinking: Bool)` (7×14 coral block, static under Reduce Motion). `card(padding:radius:focused:)` and `settingsCard(padding:)` keep their signatures.

- [ ] `card`: flat `barSurface`, hairline, shadow; remove the gradient layer.
- [ ] `settingsCard`: no fill or border; vertical padding, hairline along the bottom.
- [ ] `PrimaryButtonStyle` unchanged in color; `QuietButtonStyle` loses its stroke; `DestructiveButtonStyle` becomes red text with a fill only when pressed.
- [ ] `Chip`: selected is `raisedHover` with a primary checkmark, no strokes.
- [ ] `Font`: `meta` 11, `ui` 12, `heading` 13 medium, `entry` 15, `figure` 11 mono; add `title` 20 medium.
- [ ] Add `CursorMark`.
- [ ] `LogoMark`: flat #141415 tile, off-white chevron, coral cursor block; delete `Spark`. `PromptGlyph`: same two parts. `MenuBarIcon`: chevron plus underline cursor when idle, block cursor when busy.

### Task 2: Result and questions
**Files:** Modify `Sources/PromptCore/PromptLinter.swift`, `Sources/PromptCore/SelfTest.swift`, `Sources/PromptImprover/ContentView.swift`.

**Interfaces:** Produces `public static func PromptLinter.headingLines(in text: String) -> Set<Int>` (zero-based line numbers, fenced blocks excluded). Consumes `CursorMark`.

- [ ] Add failing check to `SelfTest.run`:
```swift
check("outline: headings outside fences only",
      PromptLinter.headingLines(in: "# Goal\ntext\n```\n# comment\n```\n**Output**") == [0, 5])
```
- [ ] `swift build` fails: no member `headingLines`.
- [ ] Implement using `headingTitle(of:)`, toggling on lines that start with ``` or ~~~.
- [ ] `swift run PromptImprover --selftest` passes.
- [ ] Add a private `styled(_ output: String) -> AttributedString` (mono 12; heading lines primary medium, others 70% primary) and use it in `ResultPreview` and `ExpandedResult`.
- [ ] Delete `StageProgressBar`; show `CursorMark(blinking: true)` beside the phase label while busy.
- [ ] Remove the `ResultPreview` divider, strokes on the answer and refine fields, and the `QuestionsCard` dividers.
- [ ] `ConnectCard` and `ErrorRow`: 4px grid; keep their one warning or error dot.

### Task 3: Bar, model picker, quality panel
**Files:** Modify `QuickBarView.swift`, `ModelPicker.swift`, `QualityPanel.swift`.

- [ ] `PromptBar`: remove divider and tinted strip; control row's leading edge aligns with the text field; menus 16 apart with no separators.
- [ ] "New" becomes plain secondary text with icon; the keycap becomes tertiary text.
- [ ] `SendButton`: live is `paper` with `inkOnPaper`, otherwise `raised`; no stroke.
- [ ] `ModelMenu`: dot only when the key is missing.
- [ ] Model picker: no strokes; neutral checkmarks.
- [ ] Quality panel: metrics without box; keep the verdict dot.

### Task 4: Settings
**Files:** Modify `SettingsView.swift`, `QuickBar.swift` (window background if needed).

- [ ] Sidebar: neutral icons, selection is `raised` fill only, footer dot only when no key.
- [ ] `PageHeader` uses `.title`; subtitles lose trailing periods.
- [ ] Fields, segment picker, provider pills: fill only, no strokes. Provider dot only when no key.
- [ ] Avatar initials, "Get a key" link, checkmarks and bullets become neutral.
- [ ] Remove "The deterministic structural check always runs locally at no cost." and move the "JSON stages lower…" note into `.help` on Reasoning effort.
- [ ] Stat figures use `.title`.

### Task 5: Verify
- [ ] `./Tests/run_tests.sh` passes.
- [ ] `./build.sh` succeeds.
- [ ] Look at the bar, a result and Settings (screenshot, or ask the user), and run the unslop checklist.
