package main

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:math/rand"
import sdl "vendor:sdl2"

// ---- Constants ----

ENTRY_POINT_COUNT :: 15
ENTRY_SIDE_WEIGHT_SCALE :: 1_000_000
ENTRY_SIDE_DIST_FLOOR :: 1_000
FLEE_THRESHOLD_PER_BUFF :: 50
MODE_FILL_PERMILLE :: [5]int{1000, 800, 650, 500, 400}
SEAT_BASE_PERMILLE :: [5]int{900, 725, 650, 575, 500}
FAKEOUT_PERMILLE :: [5]int{10, 150, 250, 400, 500}
FAKEOUT_LULL_TICKS :: [5]int{20, 30, 40, 50, 60} // max 1 second
ENTRY_POINTS := [ENTRY_POINT_COUNT]sdl.FPoint {
	// Top Edge
	{f32(SCREEN_WIDTH) * 0.1, -50},
	{f32(SCREEN_WIDTH) * 0.3, -50},
	{f32(SCREEN_WIDTH) * 0.5, -50},
	{f32(SCREEN_WIDTH) * 0.7, -50},
	{f32(SCREEN_WIDTH) * 0.9, -50},
	// Left Edge
	{-50, f32(SCREEN_HEIGHT) * 0.166},
	{-50, f32(SCREEN_HEIGHT) * 0.322},
	{-50, f32(SCREEN_HEIGHT) * 0.5},
	{-50, f32(SCREEN_HEIGHT) * 0.667},
	{-50, f32(SCREEN_HEIGHT) * 0.822},
	// Right Edge
	{SCREEN_WIDTH + 50, f32(SCREEN_HEIGHT) * 0.166},
	{SCREEN_WIDTH + 50, f32(SCREEN_HEIGHT) * 0.322},
	{SCREEN_WIDTH + 50, f32(SCREEN_HEIGHT) * 0.5},
	{SCREEN_WIDTH + 50, f32(SCREEN_HEIGHT) * 0.667},
	{SCREEN_WIDTH + 50, f32(SCREEN_HEIGHT) * 0.822},
}

ONE_WAVE_PERMILLE :: [25]int {
	1000,
	1000,
	1000, // levels 1-3: cap forces one wave, never read
	700,
	650,
	550,
	500,
	450,
	400,
	350,
	300,
	270,
	240, // levels 4-13
	210,
	180,
	150,
	130,
	110,
	95,
	80,
	70,
	62,
	55,
	50,
	50, // levels 14-25
}

// ---- Types ----

Wave :: struct {
	level, enemy_count, spawn_count, species_unlocked, max_simult_divers:                   int,
	threshold_permille:                                                                     int,
	spawn_delay_ticks, spawn_start_delay_ticks, spawn_timer, dive_delay_ticks, dive_timer:  int,
	speed_scalar:                                                                           f32,
	path:                                                                                   PathType,
	formation_complete, threshold_crossed, spawn_finished, flee_phase_active, is_last_wave: bool,
	flee_start_tick, formation_complete_tick, seed:                                         u64,
	control_points:                                                                         [3]sdl.FPoint,
	formation_positions:                                                                    [MAX_REGIONS][MAX_ENEMIES]sdl.FPoint,
	region_start:                                                                           [MAX_REGIONS]sdl.FPoint,
	region_enemy_count:                                                                     [MAX_REGIONS]int,
	spawn_region, spawn_index:                                                              int,
	diver_selection_rule:                                                                   DiverSelectionRule,
	destroyed_count, fled_count, index, region_count:                                       int,
	handoff_mode:                                                                           HandoffMode,
	seat_permille:                                                                          int,
	telegraph_ticks:                                                                        int,
	handoff_started:                                                                        bool,
	formation_params:                                                                       [MAX_REGIONS]FormationParams,
	borrowed_count:                                                                         int,
	borrowed:                                                                               [MAX_ENEMIES]BorrowedSlot,
	// Slot was spawned and its owner is still in play. Cleared on kill and flee.
	slot_alive:                                                                             [MAX_REGIONS][MAX_ENEMIES]bool,
	// Species assigned at activation by depth (3A.4).
	slot_species:                                                                           [MAX_REGIONS][MAX_ENEMIES]BacteriaSpecies,
	// Returner assignments in pick order: which slot each returning
	// bacterium lands in, with its roster buffs. Compact by design: a
	// per-slot buff array pushed Game past the vet stack warning size.
	returner_count:                                                                        int,
	returner_region:                                                                       [MAX_ENEMIES]int,
	returner_slot:                                                                         [MAX_ENEMIES]int,
	returner_buffs:                                                                        [MAX_ENEMIES][MAX_BUFFS]BuffInstance,
	returner_buff_count:                                                                    [MAX_ENEMIES]int,
}

BorrowedSlot :: struct {
	region, index: int,
	position:      sdl.FPoint,
}

Level :: struct {
	wave:                                 [MAX_WAVES]Wave,
	bacteria:                             Bacteria,
	wave_count, level_number, wave_index: int,
	level_end, flee_prohibited:           bool,
	fakeout_armed:                        bool,
	overrides:                            WaveOverrides,
	regions:                              [MAX_REGIONS]FormationBounds,
	region_count:                         int,
}

WaveOverrides :: struct {
	waves:         int,
	mode:          ModeOverride,
	seat:          int,
	fakeout:       int,
	lull:          int,
	formation:             FormationKind,
	formation_layers:      [MAX_FORMATION_LAYERS]FormationKind,
	formation_layer_count: int,
	formation_set:         bool,
}

HandoffMode :: enum {
	Fill,
	Replace,
}

// ---- Init ----

wave_init :: proc(
	wp: ^WaveParams,
	wave: ^Wave,
	wave_seed: u64,
	enemy_count, level: int,
	wave_index: int,
	flee_prohibited: bool,
	region_count: int,
	region_bounds: []FormationBounds,
) {
	wave.index = wave_index
	wave.level = level
	wave.seed = wave_seed
	wave.spawn_count = 0
	wave.spawn_index = 0
	wave.spawn_timer = 0
	wave.dive_timer = 0
	wave.flee_start_tick = 0
	wave.formation_complete_tick = 0
	wave.destroyed_count = 0
	wave.fled_count = 0
	wave.spawn_region = 0
	wave.species_unlocked = wp.species_unlocked
	wave.slot_species = {}
	wave.returner_count = 0
	wave.returner_region = {}
	wave.returner_slot = {}
	wave.returner_buffs = {}
	wave.returner_buff_count = {}

	wave.threshold_crossed = false
	wave.formation_complete = false
	wave.spawn_finished = false
	wave.flee_phase_active = false
	wave.handoff_started = false
	wave.telegraph_ticks = 0

	entry_rng_state := rand.create(derive_seed(wave_seed, .Entry, 0))
	entry_rng := runtime.default_random_generator(&entry_rng_state)

	if flee_prohibited {
		wave.threshold_permille = 1000
		fmt.printfln("[wave %v] flee prohibited", wave.index)
	} else {
		threshold_rng_state := rand.create(derive_seed(wave_seed, .Level, 0))
		threshold_rng := runtime.default_random_generator(&threshold_rng_state)
		wave.threshold_permille = threshold_picker(level, threshold_rng)
	}

	handoff_rng_state := rand.create(derive_seed(wave_seed, .Handoff, 0))
	handoff_rng := runtime.default_random_generator(&handoff_rng_state)
	wave.handoff_mode = handoff_mode_picker(wave.level, handoff_rng)

	seat_rng_state := rand.create(derive_seed(wave_seed, .Handoff, 1))
	seat_rng := runtime.default_random_generator(&seat_rng_state)
	wave.seat_permille = seat_permille_picker(wave.level, seat_rng)

	wave.region_count = region_count

	entry_rules: EntryRules

	if level <= 2 && region_count == 1 {
		entry_rules = EntryRules {
			available_points = ENTRY_POINTS[2:3],
			count            = region_count,
		}
	} else {
		entry_rules = EntryRules {
			available_points = ENTRY_POINTS[:],
			region_bounds    = region_bounds,
			count            = region_count,
		}
	}

	if entry_rules.count > len(entry_rules.available_points) {
		fmt.printfln(
			"[wave %v] entry guard: %v region(s), %v entry point(s)",
			wave.index,
			region_count,
			len(entry_rules.available_points),
		)
		entry_rules.count = len(entry_rules.available_points)
	}

	entry_point_result, entry_ok := generate_entry_points(entry_rng, entry_rules)
	if !entry_ok {
		fmt.printfln("[wave %v] entry fallback: top-center", wave.index)
	}

	for i in 0 ..< region_count {
		start := ENTRY_POINTS[2]
		if i < entry_point_result.count {
			start = entry_point_result.start_points[i]
		}
		wave.region_start[i] = start
		fmt.printfln(
			"[wave %v] region %v entry=(%v, %v)",
			wave.index,
			i,
			start.x,
			start.y,
		)
	}

	wave.path = wp.path_type
	wave.speed_scalar = wp.speed_scalar
	wave.spawn_delay_ticks = int(f32(wp.spawn_delay) * f32(TICK_RATE) + 0.5)
	wave.dive_delay_ticks = int(f32(wp.dive_delay) * f32(TICK_RATE) + 0.5)
	if wave_index == 0 {
		wave.spawn_start_delay_ticks = wave.spawn_delay_ticks
	} else {
		wave.spawn_start_delay_ticks = 1
	}
	wave.enemy_count = enemy_count
	wave.max_simult_divers = wp.max_simult_divers
	wave.diver_selection_rule = wp.diver_selection_rule
}

level_init :: proc(level: ^Level, master_seed: u64, level_number: int) {
	bacteria_pool_reset(&level.bacteria)
	level.level_number = level_number
	level_seed := derive_seed(master_seed, .Level, level.level_number)
	level_params := level_to_params(level.level_number)

	// Region layout is a per-level draw, kept on its own seed triple so no
	// existing draw moves. Waves still use region 0 until 3A.3b1.
	region_rng_state := rand.create(derive_seed(level_seed, .Level, 1))
	region_rng := runtime.default_random_generator(&region_rng_state)
	band, _ := compute_formation_bounds(&level_params)
	level.regions, level.region_count = compute_regions(
		level.level_number,
		band[0],
		bacteria_formation_spacing(level_params.species_unlocked),
		region_rng,
	)

	wave_rng_state := rand.create(derive_seed(level_seed, .Level, 0))
	wave_rng := runtime.default_random_generator(&wave_rng_state)
	cap := clamp(level_params.enemy_budget / ASSUMED_MIN_ENEMIES_PER_WAVE, 1, MAX_WAVES)
	level.wave_count = wave_count_picker(level.level_number, cap, wave_rng)
	if level.overrides.waves > 0 {
		level.wave_count = clamp(level.overrides.waves, 1, MAX_WAVES)
	}
	level.wave_index = 0
	level.level_end = false
	level.flee_prohibited = false
	level.fakeout_armed = false

	base := level_params.enemy_budget / level.wave_count
	extra := level_params.enemy_budget % level.wave_count
	block_number := (level.level_number - 1) / 5

	level.wave = {}

	for i in 0 ..< level.wave_count {
		share := base + (1 if i < extra else 0)
		share = max(share, WAVE_ENEMY_FLOOR)

		band: int
		if block_number == 0 {
			band = 0
		} else {
			band = 1
		}

		wave_seed := derive_seed(level_seed, .Wave, i)

		jitter_rng_state := rand.create(derive_seed(wave_seed, .Wave, 0))
		jitter_rng := runtime.default_random_generator(&jitter_rng_state)
		jitter: int
		if band == 0 {
			jitter = 0
		} else {
			jitter = rand.int_range(-band, band + 1, jitter_rng)
		}

		share = clamp(share + jitter, WAVE_ENEMY_FLOOR, MAX_ENEMIES)

		wave_init(
			&level_params,
			&level.wave[i],
			wave_seed,
			share,
			level_number,
			i,
			level.flee_prohibited,
			level.region_count,
			level.regions[:level.region_count],
		)
		if level.overrides.mode != .None {
			level.wave[i].handoff_mode =
				.Fill if level.overrides.mode == .Fill else .Replace
		}
		if level.overrides.seat >= 0 {
			level.wave[i].seat_permille = level.overrides.seat
		}
		level.wave[i].is_last_wave = i == level.wave_count - 1
	}

}

wave_activate :: proc(level: ^Level, index: int, roster: ^ReturnRoster) {
	wave := &level.wave[index]
	if wave.handoff_started do return
	wave.handoff_started = true

	if wave.handoff_mode == .Fill {
		level.fakeout_armed = true
	}

	if wave.handoff_mode == .Replace && (level.fakeout_armed || level.overrides.fakeout >= 0) {
		block := min((wave.level - 1) / 5, 4)
		fakeout := FAKEOUT_PERMILLE
		lulls := FAKEOUT_LULL_TICKS
		chance := fakeout[block]
		lull := lulls[block]
		if level.overrides.fakeout >= 0 do chance = level.overrides.fakeout
		if level.overrides.lull >= 0 do lull = level.overrides.lull
		rng_state := rand.create(derive_seed(wave.seed, .Handoff, 2))
		rng := runtime.default_random_generator(&rng_state)
		if rand.int_range(0, 1000, rng) < chance {
			wave.spawn_start_delay_ticks = lull
			wave.telegraph_ticks = lull
			level.fakeout_armed = false
			fmt.printfln("[wave %v] fake-out: lull=%v", wave.index, lull)
		}
	}

	if wave.handoff_mode == .Fill && index > 0 {
		prev := &level.wave[index - 1]
		linear := 0
		for r in 0 ..< prev.region_count {
			for s in 0 ..< prev.region_enemy_count[r] {
				if linear < prev.spawn_count && !prev.slot_alive[r][s] {
					wave.borrowed[wave.borrowed_count] = {
						region   = r,
						index    = s,
						position = prev.formation_positions[r][s],
					}
					wave.borrowed_count += 1
				}
				linear += 1
			}
		}
	}

	if wave.handoff_mode == .Fill &&
	   index > 0 &&
	   wave.borrowed_count > 0 &&
	   wave.borrowed_count < wave.enemy_count {
		if target := next_unspawned_wave(level, index); target != -1 {
			from := wave.enemy_count
			remainder := from - wave.borrowed_count
			t := &level.wave[target]
			moved := min(remainder, MAX_ENEMIES - t.enemy_count)
			t.enemy_count += moved
			wave.enemy_count = wave.borrowed_count
			fmt.printfln(
				"[wave %v] shrink: %v -> %v; moved %v/%v to wave %v (now %v)",
				wave.index,
				from,
				wave.enemy_count,
				moved,
				remainder,
				target,
				t.enemy_count,
			)
		}
	}

	formation_rng_state := rand.create(derive_seed(wave.seed, .Formation, 0))
	formation_rng := runtime.default_random_generator(&formation_rng_state)
	probe_rng_state := rand.create(derive_seed(wave.seed, .Formation, 1))
	probe_rng := runtime.default_random_generator(&probe_rng_state)

	if level.overrides.formation_set {
		fmt.printfln("[wave %v] formation forced=%v", wave.index, level.overrides.formation)
	}

	spacing := bacteria_formation_spacing(wave.species_unlocked)

	// Probe each region's capacity for its formation kind, then split the
	// wave count across regions proportional to capacity.
	scratch: [MAX_ENEMIES]sdl.FPoint
	layer_capacities: [MAX_REGIONS][MAX_FORMATION_LAYERS]int
	total_layer_capacities: [MAX_REGIONS]int
	total_capacity := 0
	for r in 0 ..< wave.region_count {
		if level.overrides.formation_set {
			wave.formation_params[r] = formation_spec_for_kinds(
				level.overrides.formation_layers,
				level.overrides.formation_layer_count,
				level.regions[r],
				spacing,
				formation_rng,
				wave.index,
				r,
			)
		} else {
			wave.formation_params[r] = formation_spec_picker(
				wave.level,
				level.regions[r],
				spacing,
				&scratch,
				probe_rng,
				formation_rng,
				wave.index,
				r,
			)
		}
		spec := &wave.formation_params[r]
		fmt.printfln(
			"[wave %v] region %v formation=%v layers=%v",
			wave.index,
			r,
			spec.layers[0].kind,
			spec.layer_count,
		)

		for l in 0 ..< spec.layer_count {
			layer_capacities[r][l] = probe_layer_capacity(
				level.regions[r],
				spacing,
				spec^,
				l,
				&scratch,
			)
			total_layer_capacities[r] += layer_capacities[r][l]
			if spec.layer_count > 1 && layer_capacities[r][l] == 0 {
				fmt.printfln("[wave %v] region %v layer %v empty after carve", wave.index, r, l)
			}
		}
		total_capacity += total_layer_capacities[r]
	}
	shares := split_region_counts(
		wave.enemy_count,
		total_layer_capacities,
		wave.region_count,
		total_capacity,
	)

	for r in 0 ..< wave.region_count {
		wave.region_enemy_count[r] = 0
		if shares[r] == 0 do continue
		spec := &wave.formation_params[r]
		placed := 0
		layer_shares: [MAX_FORMATION_LAYERS]int
		layer_placed: [MAX_FORMATION_LAYERS]int

		if spec.layer_count > 1 {
			layer_shares = split_layer_counts(
				shares[r],
				layer_capacities[r],
				spec.layer_count,
				total_layer_capacities[r],
			)
			offset := 0
			for l in 0 ..< spec.layer_count {
				sub := BasicGenerationParams {
					bounds      = level.regions[r],
					min_spacing = spacing,
					count       = MAX_ENEMIES,
					positions   = &scratch,
				}
				if l > 0 do sub.bounds = spec.layers[l].bounds
				result := generate_layer(&sub, spec.layers[l].params)

				// Drop carved points, then subsample the kept list evenly
				// down to this layer's share.
				kept := 0
				for i in 0 ..< result.placed {
					if point_carved_by_later_layers(spec^, l, scratch[i], spacing) do continue
					scratch[kept] = scratch[i]
					kept += 1
				}
				taken := 0
				if kept > 0 && layer_shares[l] == 1 {
					wave.formation_positions[r][offset] = scratch[kept / 2]
					offset += 1
					taken = 1
				} else if kept > 0 {
					// share <= capacity == kept (probe and placement generate
					// identical points), so idx stays in range and distinct.
					for s in 0 ..< layer_shares[l] {
						idx := s * (kept - 1) / max(layer_shares[l] - 1, 1)
						wave.formation_positions[r][offset] = scratch[idx]
						offset += 1
						taken += 1
					}
				}
				layer_placed[l] = taken
				placed += taken
			}
		} else {
			base := BasicGenerationParams {
				bounds      = level.regions[r],
				min_spacing = spacing,
				count       = shares[r],
				positions   = &wave.formation_positions[r],
			}
			placed = generate_formation(&base, spec^).placed
		}

		wave.region_enemy_count[r] = placed
		fmt.printfln(
			"[wave %v] region %v: cap=%v share=%v placed=%v",
			wave.index,
			r,
			total_layer_capacities[r],
			shares[r],
			placed,
		)
		if spec.layer_count > 1 {
			for l in 0 ..< spec.layer_count {
				fmt.printfln(
					"[wave %v] region %v layer %v kind=%v cap=%v share=%v placed=%v",
					wave.index,
					r,
					l,
					spec.layers[l].kind,
					layer_capacities[r][l],
					layer_shares[l],
					layer_placed[l],
				)
			}
		}
	}

	if wave.handoff_mode == .Fill && wave.borrowed_count > 0 {
		// Seat borrowed destinations in spawn order: region 0's slots first,
		// then region 1's, until the borrowed list or the slots run out.
		b := 0
		limit := min(wave.borrowed_count, wave.enemy_count)
		for r in 0 ..< wave.region_count {
			seated := 0
			for s in 0 ..< wave.region_enemy_count[r] {
				if b >= limit do break
				wave.formation_positions[r][s] = wave.borrowed[b].position
				b += 1
				seated += 1
			}
			if seated > 0 {
				fmt.printfln("[wave %v] fill region %v: seated=%v", wave.index, r, seated)
			}
			if b >= limit do break
		}
		if b < limit {
			fmt.printfln("[wave %v] fill: dropped %v borrowed (no slots)", wave.index, limit - b)
		}
	}

	// Species-by-depth assignment (3A.4): build the instance list (due
	// returners first, then the fresh composition), then place each instance
	// into a remaining slot weighted by depth_score.
	species_total := 0
	for r in 0 ..< wave.region_count {
		species_total += wave.region_enemy_count[r]
	}
	species_due := min(return_roster_due_count(roster), species_total)
	species_fresh := species_total - species_due
	unlocked := clamp(wave.species_unlocked, 1, len(BACTERIA_DEFS))

	species_rng_state := rand.create(derive_seed(wave.seed, .Species, 0))
	species_rng := runtime.default_random_generator(&species_rng_state)

	instances: [MAX_ENEMIES]BacteriaSpecies
	for i in 0 ..< species_due {
		instances[i] = roster.entries[i].species
	}
	for i in 0 ..< species_fresh {
		instances[species_due + i] = BacteriaSpecies(rand.int_range(0, unlocked, species_rng))
	}

	slot_taken: [MAX_REGIONS][MAX_ENEMIES]bool

	band_min_y := level.regions[0].y
	band_max_y := level.regions[0].y + level.regions[0].height
	for r in 1 ..< wave.region_count {
		band_min_y = min(band_min_y, level.regions[r].y)
		band_max_y = max(band_max_y, level.regions[r].y + level.regions[r].height)
	}

	slot_depth: [MAX_REGIONS][MAX_ENEMIES]f32
	for r in 0 ..< wave.region_count {
		for s in 0 ..< wave.region_enemy_count[r] {
			slot_depth[r][s] = formation_slot_depth(
				wave.formation_positions[r][s],
				level.regions[r],
				band_min_y,
				band_max_y,
			)
		}
	}

	slot_weights: [MAX_REGIONS][MAX_ENEMIES]int
	returner_pick_failed := false
	for i in 0 ..< species_total {
		sp := instances[i]
		pref := get_bacteria_def(sp).preferred_depth
		if i < species_due && returner_pick_failed do continue
		total_weight := 0
		for r in 0 ..< wave.region_count {
			for s in 0 ..< wave.region_enemy_count[r] {
				if slot_taken[r][s] do continue
				diff := slot_depth[r][s] - pref
				if diff < 0 do diff = -diff
				score := int(1000.0 * (1.0 - diff))
				slot_weights[r][s] = score
				total_weight += score
			}
		}
		if total_weight <= 0 {
			// Unreachable while preferred depths stay in (0, 1) and a slot
			// remains (scores > 0). Guard anyway: a failed returner pick
			// must not lose roster data (see prefix drop below).
			if i < species_due do returner_pick_failed = true
			continue
		}
		roll := rand.int_range(0, total_weight, species_rng)
		picked_r, picked_s := -1, -1
		acc := 0
		for r in 0 ..< wave.region_count {
			for s in 0 ..< wave.region_enemy_count[r] {
				if slot_taken[r][s] do continue
				acc += slot_weights[r][s]
				if roll < acc {
					picked_r, picked_s = r, s
					break
				}
			}
			if picked_r >= 0 do break
		}
		if picked_r >= 0 {
			slot_taken[picked_r][picked_s] = true
			wave.slot_species[picked_r][picked_s] = sp
			if i < species_due {
				entry := roster.entries[i]
				ordinal := wave.returner_count
				wave.returner_region[ordinal] = picked_r
				wave.returner_slot[ordinal] = picked_s
				wave.returner_buffs[ordinal] = entry.buffs
				wave.returner_buff_count[ordinal] = entry.buff_count
				wave.returner_count += 1
			}
		} else if i < species_due {
			returner_pick_failed = true
		}
	}

	// Assigned returners (a prefix of the due entries) leave the roster in
	// one compaction pass. Their species/buffs live on Wave, so a failed
	// spawn retry cannot lose them.
	return_roster_drop_prefix(roster, wave.returner_count)

	back_counts: [BacteriaSpecies]int
	front_counts: [BacteriaSpecies]int
	for r in 0 ..< wave.region_count {
		for s in 0 ..< wave.region_enemy_count[r] {
			if slot_depth[r][s] < 1.0 / 3.0 {
				back_counts[wave.slot_species[r][s]] += 1
			} else if slot_depth[r][s] >= 2.0 / 3.0 {
				front_counts[wave.slot_species[r][s]] += 1
			}
		}
	}
	fmt.printfln("[wave %v] depth back=%v front=%v", wave.index, back_counts, front_counts)

	fmt.printfln(
		"[wave %v] activate regions=%v total=%v borrowed=%v",
		wave.index,
		wave.region_count,
		wave.enemy_count,
		wave.borrowed_count,
	)
}

// Split `total` across regions proportional to capacity with largest
// remainder. Ties go to the lowest region index, and a share never exceeds a
// region's capacity; when capacity runs out the level's shortfall log explains
// the rest.
split_region_counts :: proc(
	total: int,
	capacities: [MAX_REGIONS]int,
	region_count, total_capacity: int,
) -> (shares: [MAX_REGIONS]int) {
	if total_capacity <= 0 do return
	remainders: [MAX_REGIONS]int
	assigned := 0
	for r in 0 ..< region_count {
		exact := total * capacities[r]
		shares[r] = exact / total_capacity
		remainders[r] = exact % total_capacity
		assigned += shares[r]
	}
	for assigned < total {
		best := -1
		for r in 0 ..< region_count {
			if shares[r] >= capacities[r] do continue
			if best == -1 || remainders[r] > remainders[best] do best = r
		}
		if best == -1 do break
		shares[best] += 1
		remainders[best] = -1
		assigned += 1
	}
	return
}

next_unspawned_wave :: proc(level: ^Level, after: int) -> int {
	for i in after + 1 ..< level.wave_count {
		if !level.wave[i].handoff_started {
			return i
		}
	}
	return -1
}

// ---- Update ----
wave_update :: proc(
	wave: ^Wave,
	bacteria: ^Bacteria,
	roster: ^ReturnRoster,
	ticks_this_frame: int,
	total_tick: u64,
) {
	if wave.telegraph_ticks > 0 {
		wave.telegraph_ticks = max(0, wave.telegraph_ticks - ticks_this_frame)
	}
	if !wave.spawn_finished {
		wave.spawn_timer += ticks_this_frame
		delay := wave.spawn_delay_ticks
		if wave.spawn_count == 0 {
			delay = wave.spawn_start_delay_ticks
		}
		if delay > wave.spawn_timer do return
		wave.spawn_timer -= delay

		for wave.spawn_region < wave.region_count &&
		    wave.spawn_index >= wave.region_enemy_count[wave.spawn_region] {
			wave.spawn_region += 1
			wave.spawn_index = 0
		}
		if wave.spawn_region == wave.region_count {
			wave.spawn_finished = true
			fmt.printfln(
				"[wave %v] spawn shortfall: %v/%v spawned, %v region(s) exhausted",
				wave.index,
				wave.spawn_count,
				wave.enemy_count,
				wave.region_count,
			)
		} else {
			start := wave.region_start[wave.spawn_region]
			destination := wave.formation_positions[wave.spawn_region][wave.spawn_index]
			path_data := generate_entry_path(wave.path, start, destination)

			species := wave.slot_species[wave.spawn_region][wave.spawn_index]
			buff: [MAX_BUFFS]BuffInstance
			buff_count := 0
			is_returner := false
			for i in 0 ..< wave.returner_count {
				if wave.returner_region[i] == wave.spawn_region &&
				   wave.returner_slot[i] == wave.spawn_index {
					is_returner = true
					buff = wave.returner_buffs[i]
					buff_count = wave.returner_buff_count[i]
					break
				}
			}

			params := BacteriaSpawnParams {
				speed_scalar       = wave.speed_scalar,
				path_data          = path_data,
				formation_position = destination,
				wave_index         = wave.index,
				formation_regions  = wave.spawn_region,
				formation_slots    = wave.spawn_index,
				species            = species,
				buffs              = buff,
				buff_count         = buff_count,
			}
			idx := bacteria_spawn(bacteria, &params)
			if idx == -1 {
				return
			}
			wave.slot_alive[wave.spawn_region][wave.spawn_index] = true
			if is_returner {
				fmt.printfln(
					"[wave %v] return: slot=%v species=%v buffs=%v",
					wave.index,
					idx,
					species,
					buff_count,
				)
			}
			wave.spawn_index += 1
			wave.spawn_count += 1
			if wave.spawn_count == wave.enemy_count {
				wave.spawn_finished = true
			}
		}
	}
	if !wave.threshold_crossed && wave.spawn_finished && wave.spawn_count > 0 {
		effective := wave_effective_threshold(wave, bacteria)
		if wave.destroyed_count * 1000 >= wave.spawn_count * effective {
			wave.threshold_crossed = true
			if wave.is_last_wave {
				wave_flee_begin(wave, bacteria, wave.level, total_tick)
			}
		}
	}

	// Check if holding
	if wave.spawn_finished && !wave.formation_complete {
		all_holding := true
		owned := 0
		for i in 0 ..< MAX_ENEMIES {
			if !bacteria.hot[i].active do continue
			if bacteria.cold[i].wave_index != wave.index do continue
			owned += 1
			if bacteria.cold[i].bacteria_state != .Holding {
				all_holding = false
				break
			}
		}
		if all_holding && owned == wave.spawn_count {
			wave.formation_complete = true
			wave.formation_complete_tick = total_tick
		}
	}
}

wave_flee_begin :: proc(wave: ^Wave, bacteria: ^Bacteria, level: int, total_tick: u64) {
	fleeing := 0
	for i in 0 ..< MAX_ENEMIES {
		if !bacteria.hot[i].active do continue
		if bacteria.cold[i].wave_index != wave.index do continue
		buff_rng_state := rand.create(derive_seed(wave.seed, .Buff, i))
		buff_rng := runtime.default_random_generator(&buff_rng_state)
		category := BuffCategory(rand.int_range(0, len(BUFF_DEFS), buff_rng))
		fraction := buff_fraction_permille(level, buff_rng)
		bacteria_buff_add(&bacteria.cold[i], {category, fraction})
		fmt.printfln(
			"[wave %v] flee: slot=%v cat=%v fraction=%v count=%v",
			wave.index,
			i,
			category,
			fraction,
			bacteria.cold[i].buff_count,
		)
		bacteria.cold[i].bacteria_state = .Fleeing
		fleeing += 1
		wave.flee_phase_active = true
	}
	if wave.flee_phase_active {
		wave.flee_start_tick = total_tick
		fmt.printfln("[wave %v] flee begin: fleeing=%v", wave.index, fleeing)
	}
}

wave_flee_update :: proc(
	wave: ^Wave,
	bacteria: ^Bacteria,
	roster: ^ReturnRoster,
	total_tick: u64,
) {
	if !wave.flee_phase_active do return
	wave_flee_finish(wave, bacteria, roster, total_tick)
}

wave_flee_finish :: proc(
	wave: ^Wave,
	bacteria: ^Bacteria,
	roster: ^ReturnRoster,
	total_tick: u64,
) {
	for i in 0 ..< MAX_ENEMIES {
		if !bacteria.hot[i].active do continue
		if bacteria.cold[i].wave_index != wave.index do continue
		entry := PendingBacteria {
			species            = bacteria.hot[i].species,
			buffs              = bacteria.cold[i].buffs,
			buff_count         = bacteria.cold[i].buff_count,
			waves_until_return = 1,
		}
		return_roster_push(roster, entry)
		fmt.printfln(
			"[roster] push: species=%v buffs=%v delay=%v roster=%v",
			entry.species,
			entry.buff_count,
			entry.waves_until_return,
			roster.count,
		)
		bacteria.hot[i].active = false
		bacteria.cold[i].wave_index = OWNER_NONE
		wave.slot_alive[bacteria.cold[i].formation_regions][bacteria.cold[i].formation_slots] =
			false
		wave.fled_count += 1
	}
	wave.flee_phase_active = false
	elapsed_ticks := total_tick - wave.flee_start_tick
	fmt.printfln(
		"[wave %v] flee finish: fled=%v; roster=%v; elapsed=%vms",
		wave.index,
		wave.fled_count,
		roster.count,
		(elapsed_ticks * 1000) / u64(TICK_RATE),
	)
}

wave_dive_update :: proc(wave: ^Wave, bacteria: ^Bacteria, ticks_this_frame: int) {
	if !wave.formation_complete do return

	wave.dive_timer += ticks_this_frame
	if wave.dive_delay_ticks > wave.dive_timer do return

	divers_count := 0
	for i in 0 ..< MAX_ENEMIES {
		if !bacteria.hot[i].active do continue
		if bacteria.cold[i].wave_index != wave.index do continue
		if bacteria.cold[i].bacteria_state == .Diving {
			divers_count += 1
		}
	}
	if divers_count >= wave.max_simult_divers {
		return
	}
	idx := select_diver(wave, bacteria)
	if idx != -1 {
		bacteria.cold[idx].bacteria_state = .Diving
	}
}

wave_resolution_update :: proc(level: ^Level) -> bool {
	if level.wave[level.wave_index].spawn_finished &&
	   level.wave[level.wave_index].spawn_count > 0 &&
	   wave_resolved(&level.wave[level.wave_index]) == level.wave[level.wave_index].spawn_count &&
	   !level.wave[level.wave_index].flee_phase_active {
		fmt.printfln(
			"[wave %v] resolved: destroyed=%v/%v; fled=%v",
			level.wave_index,
			level.wave[level.wave_index].destroyed_count,
			level.wave[level.wave_index].spawn_count,
			level.wave[level.wave_index].fled_count,
		)
		done := level.wave_index
		level.wave_index += 1
		fmt.printfln(
			"[wave %v] advance: next=%v; wave_count=%v",
			done,
			level.wave_index,
			level.wave_count,
		)
		if level.wave_index == level.wave_count {
			level.level_end = true
			fmt.printfln("[level %v] end: waves=%v", level.level_number, level.wave_count)
		}
		return true
	}
	return false
}

// ---- Helper ----

generate_entry_points :: proc(
	rng: runtime.Random_Generator,
	rules: EntryRules,
) -> (
	result: EntryResult,
	ok: bool,
) {
	if rules.count > len(rules.available_points) {
		return {}, false
	}
	pool := make([]int, len(rules.available_points), context.temp_allocator)
	weights := make([]int, len(rules.available_points), context.temp_allocator)
	for i in 0 ..< len(pool) do pool[i] = i
	remaining := len(pool)
	match_sides := rules.count > 1 && len(rules.region_bounds) >= rules.count

	for i in 0 ..< rules.count {
		chosen: int
		if match_sides {
			bounds := rules.region_bounds[i]
			center_x := bounds.x + bounds.width * 0.5
			center_y := bounds.y + bounds.height * 0.5

			total := 0
			for j in 0 ..< remaining {
				point := rules.available_points[pool[j]]
				dx := point.x - center_x
				dy := point.y - center_y
				dist2 := int(dx * dx + dy * dy)
				total += max(1, ENTRY_SIDE_WEIGHT_SCALE / (ENTRY_SIDE_DIST_FLOOR + dist2))
				weights[j] = total // prefix sum for the roll
			}

			roll := rand.int_range(0, total, rng)
			chosen = remaining - 1
			for j in 0 ..< remaining {
				if roll < weights[j] {
					chosen = j
					break
				}
			}
		} else {
			chosen = rand.int_max(remaining, rng)
		}

		point := pool[chosen]
		pool[chosen] = pool[remaining - 1]
		remaining -= 1

		result.start_points[i] = rules.available_points[point]
	}
	result.count = rules.count
	return result, true
}

wave_count_picker :: proc(level: int, cap: int, wave_rng: runtime.Random_Generator) -> int {
	if cap <= 1 do return 1
	wave_permille := ONE_WAVE_PERMILLE
	p1 := wave_permille[clamp(level - 1, 0, len(ONE_WAVE_PERMILLE) - 1)]
	roll := rand.int_range(0, 1000, wave_rng)
	if roll < p1 do return 1
	return 2 + (roll - p1) * (cap - 1) / (1000 - p1)
}

threshold_picker :: proc(level: int, wave_rng: runtime.Random_Generator) -> int {
	t := clamp(f32(level - 1) / 20, 0, 1)
	base := 500 + 225 * (1 + math.cos(math.PI * t))
	spread := f32(rand.int_range(-50, 51, wave_rng))
	return int(clamp(base + spread, 500, 1000))
}

FormationKind :: enum {
	Line,
	V,
	Semicircle,
	Circle,
	Grid,
	Staggered,
	Sine,
}

FORMATION_KIND_COUNT :: 7

FORMATION_WEIGHTS :: [5][FORMATION_KIND_COUNT]int {
	//  Line    V   Semi  Circle  Grid  Stag  Sine
	{900, 100, 0, 0, 0, 0, 0}, // block 0
	{700, 150, 150, 0, 0, 0, 0}, // block 1
	{550, 150, 150, 150, 0, 0, 0}, // block 2
	{450, 130, 130, 130, 80, 80, 0}, // block 3
	{400, 110, 110, 110, 90, 90, 90}, // block 4+
}

FormationPattern :: struct {
	name:        string,
	layers:      [MAX_FORMATION_LAYERS]FormationKind,
	layer_count: int,
}

FORMATION_PATTERN_COUNT :: 4

// Two-layer patterns; inner bounds and drop rules come from
// formation_spec_for_kinds. First-pass table, tuned in Step 5. Layer slots
// 2-3 are padded with .Line and unused (layer_count governs).
FORMATION_PATTERNS :: [FORMATION_PATTERN_COUNT]FormationPattern {
	{name = "grid_circle", layers = {.Grid, .Circle, .Line, .Line}, layer_count = 2},
	{name = "grid_v", layers = {.Grid, .V, .Line, .Line}, layer_count = 2},
	{name = "line_circle", layers = {.Line, .Circle, .Line, .Line}, layer_count = 2},
	{name = "circle_grid", layers = {.Circle, .Grid, .Line, .Line}, layer_count = 2},
}

// Per-block chance a region draws a pattern instead of a simple kind.
FORMATION_PATTERN_PERMILLE :: [5]int{0, 80, 120, 180, 250}

formation_kind_picker :: proc(
	level: int,
	bounds: FormationBounds,
	spacing: f32,
	scratch: ^[MAX_ENEMIES]sdl.FPoint,
	probe_rng, rng: runtime.Random_Generator,
) -> FormationKind {
	block := min((level - 1) / 5, 4)
	weights := FORMATION_WEIGHTS

	// Literal fit filter: drop kinds that cannot seat anything here. Tuning
	// may later weight by capacity instead. See TUNING.md.
	total := 0
	valid: [FORMATION_KIND_COUNT]int
	for w, i in weights[block] {
		if w == 0 do continue
		probe := BasicGenerationParams {
			bounds      = bounds,
			min_spacing = spacing,
			count       = 1,
			positions   = scratch,
		}
		if generate_formation(&probe, formation_params_for(FormationKind(i), probe_rng)).placed == 0 {
			continue
		}
		valid[i] = w
		total += w
	}

	roll := rand.int_range(0, total, rng)
	for w, i in valid {
		if roll < w do return FormationKind(i)
		roll -= w
	}
	return .Line
}

// Draw a composite spec for one region, or fall back to a simple kind when
// the block roll misses or no pattern fits this region. Pattern decisions
// ride the probe stream; params for a successful pattern draw from `rng`.
formation_spec_picker :: proc(
	level: int,
	bounds: FormationBounds,
	spacing: f32,
	scratch: ^[MAX_ENEMIES]sdl.FPoint,
	probe_rng, rng: runtime.Random_Generator,
	wave_index, region_index: int,
) -> FormationParams {
	block := min((level - 1) / 5, 4)
	pattern_permille := FORMATION_PATTERN_PERMILLE
	if pattern_permille[block] > 0 &&
	   rand.int_range(0, 1000, probe_rng) < pattern_permille[block] {
		if spec, ok := formation_pattern_picker(
			bounds,
			spacing,
			scratch,
			probe_rng,
			rng,
			wave_index,
			region_index,
		); ok {
			return spec
		}
	}
	kind := formation_kind_picker(level, bounds, spacing, scratch, probe_rng, rng)
	return formation_params_for(kind, rng)
}

// Pick uniformly among patterns whose frame seats in `bounds` and whose core
// seats in the centered half-size inner bounds. Falls back when none fit.
formation_pattern_picker :: proc(
	bounds: FormationBounds,
	spacing: f32,
	scratch: ^[MAX_ENEMIES]sdl.FPoint,
	probe_rng, rng: runtime.Random_Generator,
	wave_index, region_index: int,
) -> (FormationParams, bool) {
	patterns := FORMATION_PATTERNS
	valid: [FORMATION_PATTERN_COUNT]bool
	valid_count := 0
	for pattern, i in patterns {
		frame_probe := BasicGenerationParams {
			bounds      = bounds,
			min_spacing = spacing,
			count       = 1,
			positions   = scratch,
		}
		if generate_formation(&frame_probe, formation_params_for(pattern.layers[0], probe_rng)).placed == 0 {
			continue
		}
		inner := formation_bounds_fraction(bounds, 0.25, 0.25, 0.5, 0.5)
		if inner.width < spacing || inner.height < spacing do continue
		core_probe := BasicGenerationParams {
			bounds      = inner,
			min_spacing = spacing,
			count       = 1,
			positions   = scratch,
		}
		if generate_formation(&core_probe, formation_params_for(pattern.layers[1], probe_rng)).placed == 0 {
			continue
		}
		valid[i] = true
		valid_count += 1
	}
	if valid_count == 0 do return {}, false

	pick := rand.int_range(0, valid_count, probe_rng)
	chosen := 0
	for _, i in patterns {
		if !valid[i] do continue
		if pick == 0 {
			chosen = i
			break
		}
		pick -= 1
	}
	pattern := patterns[chosen]
	fmt.printfln("[wave %v] region %v pattern=%v", wave_index, region_index, pattern.name)
	spec := formation_spec_for_kinds(
		pattern.layers,
		pattern.layer_count,
		bounds,
		spacing,
		rng,
		wave_index,
		region_index,
	)
	// The count=1 probes above only prove a layer seats one point; the
	// inflated inner bounds can still carve a whole layer empty in a small
	// region. Probe the actual spec and reject patterns with an empty layer.
	for l in 0 ..< spec.layer_count {
		if probe_layer_capacity(bounds, spacing, spec, l, scratch) == 0 {
			fmt.printfln(
				"[wave %v] region %v pattern=%v rejected (layer %v empty after carve)",
				wave_index,
				region_index,
				pattern.name,
				l,
			)
			return {}, false
		}
	}
	return spec, spec.layer_count > 1
}

formation_params_for :: proc(
	kind: FormationKind,
	rng: runtime.Random_Generator,
) -> FormationParams {
	spec := FormationParams{layer_count = 1}
	spec.layers[0] = FormationLayer {
		kind   = kind,
		params = formation_layer_params(kind, rng),
	}
	return spec
}

// Build an override spec from the CLI kind list for one region. Inner layers
// get centered bounds at half the previous layer's size on each axis; a layer
// whose bounds cannot seat min_spacing is dropped (and deeper ones with it).
formation_spec_for_kinds :: proc(
	kinds: [MAX_FORMATION_LAYERS]FormationKind,
	layer_count: int,
	bounds: FormationBounds,
	spacing: f32,
	rng: runtime.Random_Generator,
	wave_index, region_index: int,
) -> FormationParams {
	spec := FormationParams{}
	count := clamp(layer_count, 1, MAX_FORMATION_LAYERS)
	shrink := f32(1)
	for i in 0 ..< count {
		layer := FormationLayer{kind = kinds[i]}
		if i > 0 {
			shrink *= 0.5
			inset := (1 - shrink) / 2
			layer.bounds = formation_bounds_fraction(bounds, inset, inset, shrink, shrink)
			if layer.bounds.width < spacing || layer.bounds.height < spacing {
				fmt.printfln(
					"[wave %v] region %v layer %v dropped (bounds too small)",
					wave_index,
					region_index,
					i,
				)
				break
			}
		}
		layer.params = formation_layer_params(kinds[i], rng)
		spec.layers[spec.layer_count] = layer
		spec.layer_count += 1
	}
	return spec
}

formation_layer_params :: proc(
	kind: FormationKind,
	rng: runtime.Random_Generator,
) -> FormationLayerParams {
	switch kind {
	case .Line:
		return LineParams{max_per_row = -1, row_spacing_fraction = 1.0}
	case .V:
		return VParams{}
	case .Semicircle:
		return SemicircleParams{radius_fraction = f32(rand.int_range(600, 1001, rng)) / 1000}
	case .Circle:
		return CircleParams{radius_fraction = f32(rand.int_range(600, 1001, rng)) / 1000}
	case .Grid:
		return GridParams{row_spacing_fraction = 1.0}
	case .Staggered:
		return LineParams{max_per_row = -1, row_spacing_fraction = 1.0, stagger = true}
	case .Sine:
		return SineParams {
			amplitude_fraction = f32(rand.int_range(500, 1001, rng)) / 1000,
			frequency          = f32(rand.int_range(10, 21, rng)) / 10,
		}
	}
	return LineParams{max_per_row = -1, row_spacing_fraction = 1.0}
}

wave_resolved :: proc(wave: ^Wave) -> int {
	return wave.destroyed_count + wave.fled_count
}

wave_max_buff_count :: proc(wave: ^Wave, bacteria: ^Bacteria) -> int {
	max_buffs := 0
	for i in 0 ..< MAX_ENEMIES {
		if !bacteria.hot[i].active do continue
		if bacteria.cold[i].wave_index != wave.index do continue
		if bacteria.cold[i].buff_count > max_buffs {
			max_buffs = bacteria.cold[i].buff_count
		}
	}
	return max_buffs
}

wave_effective_threshold :: proc(wave: ^Wave, bacteria: ^Bacteria) -> int {
	return clamp(
		wave.threshold_permille + FLEE_THRESHOLD_PER_BUFF * wave_max_buff_count(wave, bacteria),
		500,
		1000,
	)
}

handoff_mode_picker :: proc(level: int, rng: runtime.Random_Generator) -> HandoffMode {
	block := min((level - 1) / 5, 4)
	roll := rand.int_range(0, 1000, rng)
	permille := MODE_FILL_PERMILLE
	if roll < permille[block] do return .Fill
	return .Replace
}

seat_permille_picker :: proc(level: int, rng: runtime.Random_Generator) -> int {
	block := min((level - 1) / 5, 4)
	base := SEAT_BASE_PERMILLE
	spread := rand.int_range(-100, 101, rng)
	return clamp(base[block] + spread, 300, 950)
}
