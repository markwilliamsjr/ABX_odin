# Code Review — current diff (efficiency + simplification)

Reviewed `src/cli.odin`, `src/enemy.odin`, `src/game.odin`, `src/level.odin`, `src/procedural.odin`.
Docs untouched by this review. Findings ranked; no code changes made.

**Outcome (2026-12-24):** Slices A–C implemented (see "Cleanup: code review
A-C" in `docs/RESULTS.md`). Slice D deferred to the 3A.9 plan. The
`pattern_permille` nit is rejected: the copy is required because Odin cannot
index a constant array with a runtime index.

---

## Efficiency

### 1. Slot depth is computed three times (`level.odin:640`, `level.odin:694`)

The species-weight loop calls `formation_slot_depth` for every free slot on *every*
instance (O(instances × slots) divides/clamps), and the back/front counting loop then
recomputes the same depths again. Depth depends only on position, never on the species
being placed.

```odin
slot_depth: [MAX_REGIONS][MAX_ENEMIES]f32   // computed once, after band_min/max_y
// weight loop: depth := slot_depth[r][s]  → only the score math stays per-instance
// counting loop: depth := slot_depth[r][s]
```

Absolute cost is small (≤50 slots, once per wave), but it also collapses two duplicated
10-line blocks into one shared array — this is as much a simplification as a speedup.

### 2. Returner removal is O(n²) struct shifting (`level.odin:686`)

`return_roster_remove_at` in a reverse loop shifts `PendingBacteria` (species + a
`[MAX_BUFFS]BuffInstance` payload) once per due entry. But `return_roster_due_count`
guarantees the due entries are a *prefix*, so this is exactly one compaction:

```odin
// shift entries[species_due..] down by species_due — one pass
return_roster_drop_prefix(roster, species_due)
```

This also lets `return_roster_remove_at` go away (it has no other callers), and makes
the "due = prefix" invariant explicit instead of relying on remove-at-index ordering.

### 3. Every layer's points are generated twice (`procedural.odin:282` probe vs `level.odin:517` placement)

`generate_layer` consumes no RNG (confirmed: `rand.` only appears in region/picker code),
and layer params are already fixed in `spec` — so `probe_layer_capacity` and the
placement loop produce byte-identical point lists. The two-phase design
(capacities → shares → placement) is legitimate, so this isn't free to remove, but at
minimum the *shared* part should live in one helper: "build sub-params for layer l
(layer 0 = region bounds, later = layer bounds) + generate + filter carved points".
That rule currently exists in **three** places:

- `generate_formation:164`
- `probe_layer_capacity:277`
- placement loop `level.odin:516`

Cost note: it's 2× generation, once per wave per region — fine today. Caching probed
points per region would be `[MAX_REGIONS][MAX_ENEMIES]FPoint` ≈ 4 KB, which is
affordable, but only worth doing for the duplication itself rather than the cycles.

---

## Simplification

### 4. Two near-identical formation log branches (`level.odin:440–469`)

Both branches compute `spec` then print the same line with slightly different formatting
(the picker branch special-cases `layer_count == 1`). Hoist one print after the
`if/else`:

```odin
spec := &wave.formation_params[r]
// ... if/else just assigns ...
fmt.printfln("[wave %v] region %v formation=%v layers=%v",
    wave.index, r, spec.layers[0].kind, spec.layer_count)
```

Kills ~25 lines. Only behavior change: single-layer picks now log `layers=1` too —
arguably better.

### 5. The trailing `offset` compensation (`level.odin:528–541`)

The `share == 1` branch writes at `offset` without advancing it, then
`if taken == 1 && kept > 0 do offset += 1` patches it up afterwards. That's correct
only because the `else` branch can never yield `taken == 1` (share > 1 ⇒ taken > 1;
kept == 0 ⇒ taken = 0) — an implicit invariant. Move `offset += 1` into the first
branch, delete the trailing line.

### 6. `capacities` is a redundant alias (`level.odin:425`, `483`)

`capacities[r] = total_layer_capacities[r]` copies an array that's then passed to
`split_region_counts` (same `[MAX_REGIONS]int` type) and printed. Delete `capacities`,
use `total_layer_capacities` at lines 484/488/558.

### 7. `generate_formation`'s multi-layer loop is dead generality

All three call sites pass `layer_count == 1` (single-layer specs and
`formation_params_for`). The real multi-layer path lives in `wave_activate`. So
`generate_formation` is effectively "generate layer 0 into `base.positions`", and its
layer loop duplicates logic that only the `wave_activate` subsample path actually uses.
Either trim it to the single-layer case, or — better long-term — make it the one
multi-layer implementation and have `wave_activate` call it. Right now there are two
multi-layer implementations and only one is reachable.

### 8. Dead code from this diff (`enemy.odin:949`, `enemy.odin:981`)

`return_roster_pop` and `return_roster_front_due` no longer have any callers (spawn
path now reads `wave.slot_species` / `wave.returner_*`). Remove, or keep only if a
later step is known to want them.

### 9. Minor nits

- `formation_pattern_picker:1188`: `pattern_permille := FORMATION_PATTERN_PERMILLE`
  copies the array for no reason.
- `FORMATION_PATTERNS` pads every entry with two ignored `.Line` layers — harmless, but
  a comment that slots 2–3 are unused would prevent misreading.
- `spec := wave.formation_params[r]` copies the whole 4-layer struct where
  `&wave.formation_params[r]` would do (three occurrences).
- `cli.odin` parse loop is fine as written; `strings.split` would read marginally more
  directly but allocates. No change needed.

---

## Questions / implicit invariants worth a comment

Not proposing changes yet; these gate correctness silently.

- **`if total_weight <= 0 do continue` (`level.odin:653`) silently skips a returner,
  but the removal loop at `:686` still deletes it from the roster — data loss.**
  Unreachable today: `instances` count equals the slot count, and with current
  `preferred_depth` values (0.2–0.8) the score is always ≥ 200, so `total_weight` hits 0
  only when no free slot remains. If a future species gets `preferred_depth = 0.0` or
  `1.0`, that changes. Worth an assert or a comment.
- **Subsample index formula (`level.odin:533`) can emit duplicate points when
  `kept < share`** — safe only because `share ≤ capacity = kept`, which holds only
  because probe and placement generate identical points. That coupling deserves a
  one-line comment wherever finding 3 lands.
- **`formation_pattern_picker` probes with `count = 1`** (`level.odin:1205/1216`) —
  proves *one* point fits, not that the "frame seats in bounds" as the comment says.
  Is that the intent, or should the probe request a small count?
- **`game.odin:201`** gates all firing on `level.wave[0].spawn_finished` specifically,
  not the current wave — presumably intentional ("allow shooting once wave 0 has
  started spawning"), just confirming.

---

## Suggested slice grouping (for later)

| Slice | Findings | Size |
|---|---|---|
| A | 4–6 (logging, offset bookkeeping, `capacities` alias) | ~40 lines, `level.odin` only, no behavior change beyond log format |
| B | 1–2 (precomputed slot depth, prefix-drop roster removal) | `level.odin` + `enemy.odin` |
| C | 8 (dead code removal) | `enemy.odin` only |
| D | 3 + 7 (consolidate layer-bounds/carve rule, resolve duplicate multi-layer paths) | larger, `procedural.odin` + `level.odin` |
