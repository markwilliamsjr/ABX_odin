# Verification checklist — 3A.8 Step 5, fire gate, 3A.4

Created 2026-12-24. Completed 2026-12-24: all sections verified (evidence in
`docs/RESULTS.md`); two defects tracked in `SESSION.md` open issues
(carve-swallowed layers, weak front depth bias). Covers everything implemented since 3A.7 that still needs
computer verification: 3A.8 composite formations (Steps 1–4), the fire gate,
and 3A.4 species-by-depth placement (Slices 1–3). Tick each box as it passes.
Stop log tests with Ctrl-C once the `[wave 0] activate` lines appear.
F8 = debug-kill whole wave, F9 = kill one, F3 = toggle debug overlay/tints.

## Setup

```sh
odin check src -vet
odin build src -out:/tmp/opencode/abx
```

- [ ] Vet clean (no output, exit 0 — including no stack-size warning).

## A. 3A.8 composite formations

### A1. Single-layer regression, level 10

```sh
for f in line v semi circle grid staggered sine; do
  echo "== $f"
  timeout 3 /tmp/opencode/abx --debug --seed 1 --level 10 --waves 1 --formation "$f" 2>&1 | grep -E '^\['
done
```

- [ ] `[seed] run=1`, two regions (`512x20`, `512x78`), `activate total=23`,
      `placed == share` per region:

  | formation | region 0 cap/share | region 1 cap/share |
  |---|---|---|
  | line | 24/8 | 48/15 |
  | v | 25/8 | 50/15 |
  | semi | 26/11 | 28/12 |
  | circle | 48/11 | 50/12 |
  | grid | 24/8 | 48/15 |
  | sine | 26/12 | 26/11 |

- [ ] Expected exception only: `staggered` region 0 is
      `cap=24 share=8 placed=4` with `[wave 0] spawn shortfall: 19/23 spawned`
      (pre-existing probe issue in `SESSION.md`, not a regression).

### A2. Single-layer regression, level 4

```sh
for f in line v semi circle grid staggered sine; do
  echo "== $f"
  timeout 3 /tmp/opencode/abx --debug --seed 1 --level 4 --waves 1 --formation "$f" 2>&1 | grep -E '^\[(seed|regions|region|wave)'
done
```

- [ ] One region, `activate regions=1 total=11`, `placed=11` every time.

### A3. Unforced block-0 regression (no patterns)

```sh
timeout 3 /tmp/opencode/abx --debug --seed 1 --level 1 --waves 1 2>&1 | grep -E '^\['
timeout 3 /tmp/opencode/abx --debug --seed 1 --level 4 --waves 1 2>&1 | grep -E '^\['
```

- [ ] Level 1: `entry=(320, -50)`, `total=5`. Level 4: `total=11`.
- [ ] No `pattern=` or `layer` lines in either run.

### A4. Composite override, level 4

```sh
timeout 3 /tmp/opencode/abx --debug --seed 1 --level 4 --waves 1 --formation grid+circle 2>&1 | grep -E '^\['
```

- [ ] `formation=Grid layers=2`, region `placed=11`.
- [ ] Grid and Circle layer lines: each `cap > 0`, `share >= 1`,
      `placed == share`, shares sum to 11.

### A5. Composite override, level 10 (strip drop)

```sh
timeout 3 /tmp/opencode/abx --debug --seed 1 --level 10 --waves 1 --formation grid+circle 2>&1 | grep -E '^\['
```

- [ ] Region 0: `layer 1 dropped (bounds too small)`, `layers=1`, no layer lines.
- [ ] Region 1: `layers=2`, layer placed sums to its region share.
- [ ] `total=23`, every region `placed == share`.

### A6. Three/four-kind syntax and invalid input

```sh
timeout 3 /tmp/opencode/abx --debug --seed 1 --level 4 --waves 1 --formation grid+circle+line 2>&1 | grep -E 'layer|activate'
timeout 3 /tmp/opencode/abx --debug --seed 1 --level 4 --waves 1 --formation grid+circle+line+v 2>&1 | grep -E 'layer|activate'
/tmp/opencode/abx --formation grid++circle
/tmp/opencode/abx --formation grid+
/tmp/opencode/abx --formation bogus+circle
/tmp/opencode/abx --formation line+line+line+line+line
```

- [ ] First: `layers=3`, placed sums to 11.
- [ ] Second: `layer 3 dropped`, `layers=3`.
- [ ] Each invalid command prints the invalid-formation error + usage and
      exits immediately.

### A7. Seeded patterns, block 4

```sh
for s in 1 2 3; do
  echo "== seed $s"
  timeout 3 /tmp/opencode/abx --debug --seed $s --level 21 --waves 1 2>&1 | grep -E 'pattern=|layer|activate'
done
```

- [ ] Level 21: 5 regions, `total=45`, no spawn shortfall (except the known
      staggered case, which needs `--formation staggered` to trigger).
- [ ] At least one seed prints `pattern=<name>`; each pattern region shows
      `layers=2` with layer placed summing to its region share.

### A8. Determinism

```sh
for run in 1 2; do
  timeout 3 /tmp/opencode/abx --debug --seed 1 --level 21 --waves 1 2>&1 | grep -E '^\[(seed|regions|region|wave)' > /tmp/opencode/det$run.log
done
diff /tmp/opencode/det1.log /tmp/opencode/det2.log && echo DETERMINISTIC
```

- [ ] Empty diff.

### A9. Fill over a composite (interactive)

```sh
/tmp/opencode/abx --debug --seed 1 --level 4 --waves 2 --mode fill --formation grid+circle
```

Wait for wave 0 to finish spawning (~2s), press **F8** to kill it.

- [ ] `[wave 1] activate ... borrowed=6`.
- [ ] `fill region 0: seated=5`.
- [ ] Wave 1 `layers=2`, layer placed sums to its share.
- [ ] No `[wave 1] spawn shortfall` after wave 1 finishes spawning.

### A10. Visual pass (`--debug` shows region tints; F3 toggles)

```sh
/tmp/opencode/abx --debug --seed 1 --level 4 --waves 1 --formation grid+circle
/tmp/opencode/abx --debug --seed 1 --level 10 --waves 1 --formation grid+circle
/tmp/opencode/abx --debug --seed 1 --level 21 --waves 1
```

- [x] Frame points outside the core with at least a sprite-width gap;
      no overlapping pairs.
- [x] Core centered at roughly half the region size.
- [x] Nothing crosses into a neighbouring region or outside its tint.
- [x] Level-10 strip region is single-layer only.

## B. Fire gate

```sh
/tmp/opencode/abx --debug --seed 1 --level 1 --waves 1
/tmp/opencode/abx --debug --seed 1 --level 10 --waves 1
```

- [x] Hold Space from launch: movement works, **no bullets** until every
      enemy of wave 0 has arrived and is holding in formation (spawning
      finishing is not enough; entry travel time comes after it).
- [x] Firing works normally after the gate for the rest of the level.
- [x] F8/F9 debug kills work during the gate.

## C. 3A.4 species by depth

### C1. Depth skew in logs, level 16 (all four species unlocked)

```sh
timeout 3 /tmp/opencode/abx --debug --seed 1 --level 16 --waves 1 --formation grid 2>&1 | grep -E 'depth|activate'
```

- [ ] `[wave 0] depth back=[...] front=[...]` in enum order
      `[Strep Staph Ecoli Pseud]`.
- [ ] Back-third skews Pseud/Strep; front-third skews Ecoli/Staph
      (Pseud back ≥ front, Ecoli front ≥ back).
- [ ] `total=35`, all placed.

### C2. 3A.4 determinism

```sh
for run in 1 2; do
  timeout 3 /tmp/opencode/abx --debug --seed 1 --level 16 --waves 1 --formation grid 2>&1 | grep -E '^\[(seed|regions|region|wave)' > /tmp/opencode/sp$run.log
done
diff /tmp/opencode/sp1.log /tmp/opencode/sp2.log && echo DETERMINISTIC
```

- [ ] Empty diff.

### C3. Visual depth check

```sh
/tmp/opencode/abx --debug --seed 1 --level 16 --waves 1 --formation grid
/tmp/opencode/abx --debug --seed 1 --level 11 --waves 1 --formation grid
```

- [x] Front (bottom) rows are E. coli/Staph; rear (top) rows Pseudomonas
      (level 16) / Strep-biased (level 11, three species). The C1 log counts
      are the primary evidence; sprites are the sanity check.

### C4. Returners by score (long interactive test)

```sh
/tmp/opencode/abx --debug --seed 1 --level 16 --waves 1 --formation grid
```

1. Wait for all 35 enemies to spawn, then press **F9** 22 times (kills count
   as destroyed toward the flee threshold).
2. Remaining enemies flee (`flee` logs); level transitions (~5s).
3. On level 17 wave 0, watch for `[wave 0] return:` lines during spawning
   and the `[wave 0] depth` line at activation.

- [x] Return lines appear for the fled count (minus any `[roster] drop:`
      capacity drops, which are expected behavior at the 50-cap).
- [x] Returned enemies land in depth-appropriate slots with buffs intact.
- [x] No `[wave 0] spawn shortfall` on level 17.

## D. Commit and merge (only after everything above passes)

The worktree holds 3A.8 + fire gate + 3A.4 + docs, all uncommitted and mixed
across the same files, so two commits (code, then docs):

```sh
git add src
git commit -m "3A.8 composite formations, fire gate, 3A.4 species by depth" -m "Layered formation specs with carve-outs and seeded patterns; firing gated until wave 0 formation complete; species composed per wave and assigned instance-first by mixed region/band depth, returners placed by score with stored buffs."
git add docs
git commit -m "Docs for 3A.8, fire gate, and 3A.4"
git -C /home/mark/developer/workspace/games/ABX_odin status --short
git -C /home/mark/developer/workspace/games/ABX_odin merge --ff-only short-liger
git -C /home/mark/developer/workspace/games/ABX_odin push origin main
```

- [ ] Check the main checkout status output first (it may hold unrelated
      ship-asset changes; the fast-forward merge worked alongside them before).
- [ ] After merging: tick off the 3A.8 close-out in its plan (Step 5),
      and delete or archive this checklist.
