# Changelog

## 0.1.0-dev.27 — 2027-01-01

- Release chat windows when the mouse is released and allow previously detached windows to be dragged again after reload. Preserve native docking, locking and tab menus.

## 0.1.0-dev.26 — 2026-12-17

- Keep inactive docked tabs, including General, visible when persistent tabs are enabled; distinguish hidden message panes from closed windows.

## 0.1.0-dev.25 — 2026-12-17

- Fit tab captions and native highlights to the tab, including anonymous hover and unread-flash textures. Add text alignment/margins and highlight style, color and opacity settings globally and per window.

## 0.1.0-dev.24 — 2026-12-10

- Declare verified profiling call signatures for safe BootyProfiler timing and heap attribution; gameplay behavior is unchanged.

## 0.1.0-dev.23 — 2026-12-09

- Protect runtime and capture diagnostic state from external mutation; supply texture identifiers to configuration through product composition, preserving chat appearance and processing.

## 0.1.0-dev.22 — 2026-12-09

- Isolate history model, controller and screen; keep native status private and split window, tab and input ownership without changing chat behavior or appearance.

## 0.1.0-dev.21 — 2026-12-09

- Separate history orchestration from presentation, native window policy from client ports, Core settings bindings from screen metadata, and compose their dependencies in the product entry; preserve chat behavior and appearance.

## 0.1.0-dev.20 — 2026-12-08

- Organize product composition, lifecycle, native adapters, history and settings screens by responsibility; preserve existing appearance, hooks, commands, profiles and saved data.

## 0.1.0-dev.19 — 2026-12-05

- Update shared UI integration. Requires BootyLib 0.2.0-dev.2 or later.

## 0.1.0-dev.18 — 2026-10-22

- Expose explicit on-demand timing targets for Booty Diagnostics without idle scanning or memory measurements.

## 0.1.0-dev.17 — 2026-10-21

- Allow pfQuest's emulated pfUI API without falsely blocking chat startup; retain conflict protection for a genuinely loaded pfUI.

## 0.1.0-dev.16 — 2026-10-12

- Keep chat backgrounds and border axes stationary when scaling Azure crystal, Fine gold or Project gold; reuse and clean up a separate project-border layer.

## 0.1.0-dev.15 — 2026-10-12

- Align extracted backgrounds and borders with live chat dimensions and independent margins; larger borders expand outward without covering messages, including solid backgrounds.

## 0.1.0-dev.14 — 2026-10-12

- Select azure, fine-gold or parchment backgrounds and extracted chat borders with independent border scale and opacity; preserve window overrides and native resizing.

## 0.1.0-dev.13 — 2026-10-11

- Add persistent tab visibility and match native artwork, hover and hit bounds to custom tab sizes; solid colors replace native textures.
- Add four input text margins, free coordinates and a pooled drag handle with atomic saved positions.
- Disable history collection by default while retaining explicit saved preferences.

## 0.1.0-dev.12 — 2026-10-10

- Stop native chat movement after mouse release, including release clicks after drag-stop; cancel an owned drag when disabling.
- Keep original tab scripts, native selection and docking callbacks intact.

## 0.1.0-dev.11 — 2026-10-10

- Cooperate with native tab renaming and docking geometry while retaining foreign-owner diagnostics.
- Add tab width/height, colored or textured backgrounds and independent four-side chat margins.
- Use dimension sliders and numeric percentages; extend input distance to -512–512 and preserve old profiles.

## 0.1.0-dev.10 — 2026-10-09

- Fix deferred native settings callbacks and avoid repeated unchanged chat font/layout writes.
- Keep messages visible by default; explicit native/fading preferences remain available.
- Add Global and per-window inheritance/copy controls.
- Add input width, border styles/colors and tab border/position controls.

## 0.1.0-dev.9 — 2026-10-09

- Open live chat history directly, with project headings, toolbar separators and relevant action icons.
- Refresh new messages automatically while preserving older pages, copy snapshots and visible errors.
- Keep idle and hidden history inactive and bound the default history query to one page.
- Move individual window appearance resets into the toolbar menu.

## 0.1.0-dev.8 — 2026-10-09

- Use current Booty names for shared controls and documentation assets.

## 0.1.0-dev.7 — 2026-10-08

- Index accepted repeated messages by context and exact body while retaining bounded session state and native link identities.
- Avoid copying message bodies when native percent decoding is unnecessary.
- Preserve original gameplay events for loot, rolls and soft reserves alongside chat filters and history.

## 0.1.0-dev.6 — 2026-10-08

- Add optional literal blocked phrases and repeated-message hiding with configurable scopes and exact channel lists.
- Add character-name and custom-phrase mentions, whole-word matching, configurable text color and optional native sound with a shared cooldown.
- Keep filters active independently of history collection and preserve native events, links, whisper behavior and later addon ownership.

## 0.1.0-dev.5 — 2026-10-08

- Add bounded per-window history, literal search, twelve-message pages, native link preview and complete selected/page copying.
- Add optional cross-session history saving, retention settings and confirmed clearing, independent of appearance profiles.
- Preserve native message arguments, results, errors and later addon ownership during collection.
- Accept native geometry rounding when applying and restoring chat dimensions; report requested and read-back values on real refusals.

## 0.1.0-dev.4 — 2026-10-08

- Add message shadows, line spacing, fading controls, background margins and border opacity.
- Add independent tab fonts, shadows, active/inactive colors and borders, plus input appearance and layout controls.
- Save sparse individual window overrides with shared appearance profiles and preserve native input and chat behavior.
- Retry incomplete decorative setup and refused native artwork/button restoration.

## 0.1.0-dev.3 — 2026-10-08

- Preserve exact native API argument counts when installing or restoring chat scrolling.

## 0.1.0-dev.2 — 2026-10-08

- Keep chat appearance active when another addon takes over mouse-wheel scrolling.
- Preserve failure and settings rollback when an addon replaces the global error function.

## 0.1.0-dev.1 — 2026-10-08

- Add native chat appearance, per-window overrides, scrolling and input options.
- Add standalone and Booty Suite settings with reversible native customization.
- Preserve native tabs, channels, filters, docking, messages and item-link handling.
