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
	formation:     FormationKind,
	formation_set: bool,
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

wave_activate :: proc(level: ^Level, index: int) {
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
	capacities: [MAX_REGIONS]int
	total_capacity := 0
	for r in 0 ..< wave.region_count {
		kind: FormationKind
		if level.overrides.formation_set {
			kind = level.overrides.formation
		} else {
			kind = formation_kind_picker(
				wave.level,
				level.regions[r],
				spacing,
				&scratch,
				probe_rng,
				formation_rng,
			)
		}
		fmt.printfln("[wave %v] region %v formation=%v", wave.index, r, kind)
		wave.formation_params[r] = formation_params_for(kind, formation_rng)

		probe := BasicGenerationParams {
			bounds      = level.regions[r],
			min_spacing = spacing,
			count       = MAX_ENEMIES,
			positions   = &scratch,
		}
		capacities[r] = generate_formation(&probe, wave.formation_params[r]).placed
		total_capacity += capacities[r]
	}
	shares := split_region_counts(
		wave.enemy_count,
		capacities,
		wave.region_count,
		total_capacity,
	)

	for r in 0 ..< wave.region_count {
		wave.region_enemy_count[r] = 0
		if shares[r] == 0 do continue
		base := BasicGenerationParams {
			bounds      = level.regions[r],
			min_spacing = spacing,
			count       = shares[r],
			positions   = &wave.formation_positions[r],
		}
		placed := generate_formation(&base, wave.formation_params[r]).placed
		wave.region_enemy_count[r] = placed
		fmt.printfln(
			"[wave %v] region %v: cap=%v share=%v placed=%v",
			wave.index,
			r,
			capacities[r],
			shares[r],
			placed,
		)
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

			due := return_roster_front_due(roster)
			species: BacteriaSpecies = .Strep
			buff: [MAX_BUFFS]BuffInstance
			buff_count := 0
			if due {
				entry := roster.entries[0]
				species = entry.species
				buff = entry.buffs
				buff_count = entry.buff_count
			} else {
				rng_state := rand.create(derive_seed(wave.seed, .Wave, 1 + wave.spawn_index))
				rng := runtime.default_random_generator(&rng_state)
				count := min(wave.species_unlocked, len(BACTERIA_DEFS))
				species = BacteriaSpecies(rand.int_range(0, count, rng))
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
			if due {
				_, _ = return_roster_pop(roster)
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

formation_params_for :: proc(
	kind: FormationKind,
	rng: runtime.Random_Generator,
) -> FormationParams {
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
