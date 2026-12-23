# Minimal UI redesign

## Intent
The app should feel like a fast native tool, not a control panel. Same features, layout and behavior.

## Direction
- Product: turns a rough idea into a prompt an AI agent can run.
- Character: terse, exact, quick.
- World: the terminal prompt line, in graphite.
- Focal point: the finished prompt, typeset like a clean document.
- Signature: a coral cursor shows that the app is writing.

## Design
- **Surfaces:** one flat fill plus a hairline and shadow. No top highlight, no tinted control strip, no divider inside the bar, no boxes inside boxes.
- **Color:** coral appears only in the chevron mark, the cursor and text selection tint. Selection is a neutral fill. Semantic colors only where they carry state.
- **Buttons:** one primary (off-white), used for send too. Secondary buttons have a fill and no border. Destructive buttons are red text.
- **Status dots:** only for warnings, errors and the quality verdict.
- **Type:** 11, 12, 13, 15 and 20. Mono for the prompt and figures.
- **Spacing:** 4px grid. Radius 8 for controls, 12 for panels inside the window, 16 for the bar and result.
- **Result:** section headings bright and medium, body text quieter. The cursor replaces the sliding progress line.
- **Settings:** sections separated by hairlines instead of cards. Neutral sidebar selection.
- **Copy:** remove implementation notes; keep privacy statements. No periods on one-line subtitles.
- **Logo:** flat chevron and cursor, no gradient or sparkle, in the app, app icon, bar and menu bar.

## Non-goals
Light mode, translucency, new features, changes to the pipeline or prompts.

## Approaches
- A, polish: spacing, type and color only. Safe, looks much the same.
- **B, strip it back (chosen):** A plus removing inner chrome and a flat logo. Visibly different, same behavior.
- C, rethink: translucent single-line bar with hidden options. Changes how the app is used.

## Constraints
macOS 14+, Command Line Tools only (no `@State`), no new dependencies.
