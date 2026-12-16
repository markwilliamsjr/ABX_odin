# Roadmap 12 — Visual identity and presentation

Status: active
Roadmap: ROADMAP.org Phase 12
Decisions: DECISIONS.md "Background composition"; direction in docs/ideas/branding.md (not yet ratified)
Session: SESSION.md
Docs updated: 2026-12-16

Steps only, no code.

## Scope

Turn the branding direction into a decided palette, type system, wordmark, and applied UI/title assets. It does not change gameplay, does not redraw bacteria sprites (the Art track owns those), and does not build the final website. Player-visible behaviour changes only when the palette and type are applied to the UI and the background atlas.

## Decisions already settled

- Title is ABX! with the exclamation; primary tagline "The infection is spreading. You're the cure." (branding direction)
- 16-bit action-game spirit, Mega Man X as the primary reference, original execution. (branding direction)
- Bio-industrial detail, not horror or slime. (branding direction)
- 3B uses a temporary palette; Phase 12 finalizes it and recolors the atlas without changing selection, scroll, or wrap. (DECISIONS "Background composition")
- In-game HUD type is the pixel/mono face; menus and display headings use Oxanium. Decided 2026-12-16.
- Bacteria identity hues belong to the Art track and are recorded in ROADMAP.org. Branding must not overwrite them.

## Before you start

- Read the bacteria palette table in ROADMAP.org's Art track.
- Capture a gameplay frame at 640×360 and the current menu as the baseline.
- Confirm Oxanium and IBM Plex Sans are available locally for the type test.

## Steps

### 1. Palette reconciliation (active)

Files: `assets/Drafts/palette_reconciliation.aseprite` (+ `.png`), `DECISIONS.md`, `docs/ideas/branding.md`.

- Build one 640×360 sheet: the four brand colours, all 15 species pairs sampled at 16×16, and a black-versus-navy comparison strip.
- Judge every species against the candidate background and every brand accent against the species hues.
- Decide primary, secondary, background, and accent roles.
- Per-step check: all 15 species distinguishable at 1×; no accent reads as an enemy; dark tones keep contrast on navy.

### 2. Typography test (active)

Files: `docs/ideas/branding.md`, `DECISIONS.md`.

- Build a 640×360 specimen for Oxanium (menus/display) and the mono face (HUD), with IBM Plex Sans for body text.
- Test 8/10/12/16/24/32 px, then a menu mock and a HUD mock.
- Decide the body face and whether custom lettering is needed.
- Per-step check: legible at logical 1×; HUD text does not shimmer.

### 3. Wordmark concepts

Files: `assets/Drafts/abx_wordmark.aseprite` (+ exports).

- Three directions, monochrome first: pure action-game lettering, bio-industrial lettering, hybrid.
- Each with an X treatment and an exclamation variant.
- Judge at 32, 64, and 128 px wide.
- Per-step check: readable at 32 px; the X reads as the focal point.

### 4. Wordmark finalization and usage guidelines

Files: `docs/ideas/branding.md`, exported logo sheets.

- Colour, monochrome, clear space, minimum size, and behaviour on navy, off-white, and blue.
- Per-step check: every variant passes the 32 px readability test.

### 5. Title screen

Files: title-screen art export, `src/game.odin` (draw call only).

- Compose wordmark, tagline, palette, and type over the 3B background.
- Art asset first; the code change is a separate slice.
- Per-step check: title reads at 640×360 without crowding the menu.

### 6. UI conventions and application

Files: `src/ui.odin`, `src/game.odin`, `src/debug.odin` once Clay lands.

- Colour tokens, type scale, borders, spacing for the Clay UI and debug overlay.
- Per-step check: menu, HUD, and debug overlay share one visual language.

### 7. Recolor the 3B background atlas

Files: the 3B atlas source and exports.

- Apply the final palette. Do not change selection, scroll, or wrap.
- Per-step check: same-seed background is identical apart from colour.

### 8. Website and promotional templates

Files: web templates and exports.

- Landing structure, development-article template, social card.
- Per-step check: templates use the final palette and type.

## Open choices

- Final brand palette: the current leaning is blue main, navy background, white
  secondary, green accent. It is explicitly tunable; step 1 tests it against the
  bacteria hues and may change it.
- Body typeface: IBM Plex Sans vs another readable sans. Recommendation: keep IBM Plex Sans unless the specimen fails.
- Wordmark direction: pure action lettering, bio-industrial, or hybrid. Recommendation: hybrid, with the X as the focal point.
- Whether custom logo lettering is needed: decide after step 3.

## Deliberately not doing

- No gameplay, balance, or wave changes.
- No bacteria sprite redraws; the Art track owns them.
- No custom typeface design unless step 2 concludes it is necessary.
- No final website build; only templates.
- The branding document's proposals are not decisions until they are ratified.

## Verification

- Visual check of every deliverable at 640×360 and at 1×/2×.
- Palette contrast check for every species against the chosen background.
- Monochrome logo check.
- In-game screenshot overlay for the UI application slices.

## Gate

Steps 1–2 decided before 3; 3–4 before 5; 5–6 before 7; 4 before 8. Phase 12 roadmap boxes tick as their slices land.

## Tuning left open

- Exact font sizes and UI spacing, owned by the UI application slice.

## Outcome

Added when the step closes.
