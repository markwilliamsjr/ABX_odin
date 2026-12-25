# ABX! Debug UI — Clay Integration Plan

## Overview

Refactor the existing ABX! debug overlay to use **Clay** for UI layout while retaining SDL2 for rendering and Odin for game logic.

The goal is to replace manually calculated UI positions with a flexible layout system that can grow alongside the game's development.

This will also serve as the first practical integration of Clay into ABX!, establishing a foundation for potentially using it for the main menu, pause menu, and options menu later.

### Design Philosophy

- Keep the debug interface lightweight and developer-focused.
- Use Clay for layout, not game logic.
- Continue using SDL2 for rendering.
- Preserve the existing debug functionality.
- Avoid building a generic UI framework prematurely.
- Maintain the visual identity of ABX!: retro arcade aesthetics with modern functionality.

---

## 1. Current Implementation

Primary file: `src/debug.odin`

The existing `Debug` struct tracks:

- `debug_enabled`
- `show_stats`
- `show_entities`
- `show_player`
- FPS
- Frame time
- FPS calculation timer and frame count
- Cached SDL2 text textures
- Previous values used to determine when text needs updating

### Existing Debug Information

The current `debug_render()` displays:

| Information | Description |
|---|---|
| FPS | Current frames per second |
| Game State | Current `GameState` |
| Wave Count | Current level wave count |
| Threshold | Current wave threshold permille |

### Existing Behavior

- F3 toggles debug visibility.
- FPS is calculated independently in `debug_update()`.
- Text textures are regenerated when their corresponding values change.
- SDL2 draws a translucent background panel.
- Text positions are manually calculated using preceding text element heights.

### Current Limitations

Manual positioning becomes increasingly cumbersome as diagnostic information grows.

Adding additional sections requires manually adjusting coordinates and accounting for text dimensions.

The existing visibility flags also provide an opportunity to introduce optional diagnostic sections.

---

## 2. Proposed Architecture

Use three distinct responsibilities.

| Component | Responsibility |
|---|---|
| Clay | Layout calculation, panel sizing, spacing, and element positioning |
| SDL2 | Rendering backgrounds, borders, text, textures, and visual elements |
| ABX! | Debug state, game information, input handling, and debug actions |

### Data Flow

```text
Game State ───────┐
                  │
Procedural Gen ───┼──> Debug Data ──> Clay Layout ──> SDL2 Renderer
                  │
Performance ──────┘
```

Clay should never own or directly modify authoritative game state.

Debug interactions should follow a separate path:

```text
User Input
    |
    v
Clay UI Interaction
    |
    v
Debug Action
    |
    v
Game System
```

This keeps the UI independent of the underlying gameplay systems.

---

## 3. Proposed Debug UI Layout

Initial layout:

```text
╔══════════════════════════════════════╗
║ ABX! // DIAGNOSTICS           [F3]   ║
╠══════════════════════════════════════╣
║ PERFORMANCE                          ║
║   FPS             60.0               ║
║   FRAME TIME      16.6 ms            ║
╠══════════════════════════════════════╣
║ GAME STATE                           ║
║   State           Playing            ║
║   Wave Count      5                  ║
║   Threshold       750                ║
╚══════════════════════════════════════╝
```

Values are illustrative.

### Initial Sections

**Performance**
- FPS
- Frame time

**Game State**
- Current game state
- Current level
- Current wave count
- Current wave threshold

### Future Sections

**Player**
- Position
- Velocity
- Health
- Current weapon
- Current ammunition

**Enemies**
- Active enemy count
- Enemy species
- Enemy positions
- Enemy health
- Spawn information

**Procedural Generation**
- Master seed
- Current level seed
- Wave seed
- Generation parameters
- Formation information

**Collision**
- Collision visualization
- Hitbox visualization
- Collision information

**Debug Actions**
- Restart level
- Advance level
- Spawn enemy
- Toggle collision visualization
- Toggle hitbox visualization

Future sections should only be implemented when the corresponding gameplay systems exist.

---

## 4. Code Organization

### Existing

`src/debug.odin`

Continue using this file for:

- Debug state.
- FPS calculations.
- Debug visibility.
- Access to diagnostic information.

### Proposed

Introduce a UI module when the Clay integration is established.

Responsibilities:

- Clay initialization and shutdown.
- Building the debug layout.
- Translating Clay layout results into SDL2 drawing operations.
- Managing UI-specific rendering behavior.

Avoid prematurely splitting the UI into numerous files.

The initial implementation can remain small.

---

## 5. Clay and SDL2 Integration

Clay handles layout calculations but does not render UI elements.

SDL2 remains responsible for:

- Panel backgrounds.
- Borders.
- Text.
- Textures.
- Selection indicators.
- Decorative elements.

### Integration Requirements

Before implementing the full debug interface:

1. Investigate existing Odin bindings for Clay.
2. Determine whether an existing binding is compatible with the project's Odin version.
3. If necessary, investigate C interoperability or a minimal wrapper.
4. Establish Clay initialization and memory requirements.
5. Build a basic SDL2 renderer for Clay's layout output.
6. Verify that the integration works with the existing SDL2 rendering pipeline.

Reference:

- Clay: https://github.com/nicbarker/clay
- Odin: https://github.com/odin-lang/Odin
- SDL2: https://wiki.libsdl.org/SDL2/FrontPage

### Rendering Considerations

ABX! currently uses:

- Internal resolution: 640 × 360
- Window resolution: 1280 × 720
- SDL2 logical rendering size.
- Nearest-neighbor texture scaling.

The debug UI should respect the existing logical rendering resolution.

Additional considerations:

- Round layout coordinates appropriately for pixel alignment.
- Avoid unnecessary texture creation and destruction.
- Preserve cached text textures where practical.
- Ensure layout dimensions remain valid when window dimensions change.

---

## 6. Implementation Roadmap

### Phase 1 — Research and Integration

- [ ] Investigate Clay's API and memory requirements.
- [ ] Investigate existing Odin bindings.
- [ ] Determine whether to use an existing binding or C interoperability.
- [ ] Integrate Clay into the project.
- [ ] Verify compilation and runtime compatibility with SDL2.

**Completion criteria:** ABX! builds and runs with Clay initialized successfully.

### Phase 2 — Basic Layout

- [ ] Create a root Clay container.
- [ ] Render a single diagnostic panel.
- [ ] Implement panel backgrounds and borders through SDL2.
- [ ] Render a section heading.
- [ ] Verify positioning at the existing logical resolution.

**Completion criteria:** A Clay-managed panel renders correctly through SDL2.

### Phase 3 — Migrate Existing Debug Information

- [ ] Move FPS display into the Clay layout.
- [ ] Move frame-time display into the Clay layout.
- [ ] Move game-state display into the Clay layout.
- [ ] Move wave-count display into the Clay layout.
- [ ] Move threshold display into the Clay layout.
- [ ] Preserve existing FPS calculation behavior.
- [ ] Preserve cached text rendering where practical.
- [ ] Remove obsolete manual positioning calculations.

**Completion criteria:** Existing debug information displays through Clay without changing its underlying calculations.

### Phase 4 — Expand Diagnostic Information

- [ ] Add player diagnostic section.
- [ ] Add enemy diagnostic section.
- [ ] Add procedural generation information.
- [ ] Add master, level, and wave seed information.
- [ ] Add optional collision and hitbox visualization.
- [ ] Connect existing visibility flags to appropriate sections.

**Completion criteria:** Debug information is organized into independently manageable sections.

### Phase 5 — Interactive Debug Controls

- [ ] Establish debug action handling.
- [ ] Add level restart.
- [ ] Add level advancement.
- [ ] Add enemy spawning.
- [ ] Add collision visualization toggle.
- [ ] Add hitbox visualization toggle.
- [ ] Add region tint toggle (the per-region debug tint exists; it currently follows the global debug toggle).
- [ ] Preserve useful keyboard shortcuts.

**Completion criteria:** Debug actions can be triggered through the UI without directly modifying authoritative game state.

### Phase 6 — Polish

- [ ] Add collapsible diagnostic sections.
- [ ] Improve visual hierarchy.
- [ ] Add selection indicators.
- [ ] Add optional panel visibility controls.
- [ ] Ensure the interface remains readable during gameplay.
- [ ] Verify performance and rendering behavior.

**Completion criteria:** A functional, maintainable developer interface consistent with ABX!'s visual direction.

---

## 7. Architectural Decisions

### Decision 1: Clay Handles Layout, SDL2 Handles Rendering

Clay will calculate element positions and dimensions.

SDL2 remains the rendering backend.

**Reason:** This provides flexible layouts without sacrificing control over ABX!'s visual presentation.

### Decision 2: Preserve Existing Debug Logic

The existing FPS calculation, debug state, and game-state access should remain independent of the UI implementation.

**Reason:** The refactor should improve presentation without unnecessarily rewriting working systems.

### Decision 3: Debug UI Must Not Own Game State

The debug interface can inspect game state and request debug actions, but gameplay systems remain responsible for executing those actions.

**Reason:** Maintains separation between presentation, debugging, and gameplay architecture.

### Decision 4: Debug UI as Clay's First Integration

Use the debug overlay as a proof of concept before considering Clay for the main menu, pause menu, and options menu.

**Reason:** Lower-risk integration that establishes the rendering and layout pipeline before expanding its use.

### Decision 5: Keep the Initial Implementation Small

Do not build a generalized UI framework or extensive widget system prematurely.

**Reason:** ABX! is an arcade game, and its UI requirements should determine the complexity of the architecture.

---

## 8. Future Possibilities

Once the debug UI integration is stable, evaluate reusing Clay for:

- Main menu.
- Pause menu.
- Options menu.
- Audio settings.
- Display settings.
- Gameplay settings.
- Accessibility settings.
- Control configuration.

These should be separate roadmap items rather than requirements of the initial debug UI migration.

---

## Overall Goal

Transform the existing manually positioned SDL2 debug overlay into a flexible, Clay-managed diagnostic interface.

Preserve existing functionality, improve organization, and establish a reusable foundation for future ABX! UI development.

**Implementation priority:** Integrate Clay → Build one panel → Migrate existing debug information → Expand incrementally.

