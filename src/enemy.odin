package main

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:math/rand"
import sdl "vendor:sdl2"
// ---- Constants ----
OWNER_NONE :: -1
MAX_BUFFS :: 5

// Bacteria behavior tuning; see docs/TUNING.md.

// Strep
STREP_ENTRY_ANGLE_RATE :: 6.0
STREP_ENTRY_SLITHER_AMPLITUDE :: 3.0
STREP_ENTRY_SLITHER_WAVELENGTH :: 64.0
STREP_ENTRY_SLITHER_SURGE :: 0.3
STREP_RETURN_SLITHER_AMPLITUDE :: 3.0
STREP_RETURN_SLITHER_WAVELENGTH :: 64.0
STREP_RETURN_SLITHER_SURGE :: 0.3
STREP_DIVE_SLITHER_AMPLITUDE :: 3.0
STREP_DIVE_SLITHER_WAVELENGTH :: 64.0
STREP_DIVE_SLITHER_SURGE :: 0.3

// Staph
STAPH_ENTRY_EDGE_GAP :: 10.0
STAPH_ENTRY_PAUSE :: 0.5
STAPH_BURST_ANIM_MULT :: 2.0
STAPH_IDLE_ANIM_MULT :: 0.5
STAPH_IDLE_PINGPONG_FRAMES :: 4
STAPH_IDLE_ANGLE_STEP :: 1.5 // degrees per ping-pong step; rocks ±3° while idling
STAPH_FACING_MIN_SPEED :: 20.0
STAPH_DIVE_ANGLE_RATE :: 8.0
STAPH_BURST_SPEED_MULT :: 2.0

// E. coli
ECOLI_IDLE_ANIM_MULT :: 0.5
ECOLI_ENTRY_DASH_DURATION :: 0.8
ECOLI_ENTRY_PAUSE_DURATION :: 0.2
ECOLI_ENTRY_AIM_DURATION :: 0.2
ECOLI_ENTRY_TURN_RATE :: 10.0
// E. coli zigzag dive
ZIGZAG_DASH_DURATION :: 0.8
ZIGZAG_PAUSE_DURATION :: 0.2
ZIGZAG_AIM_DURATION :: 0.2
ZIGZAG_TURN_RATE :: 10.0

// Hunters (Staph + E. coli idle aim)
HUNTER_IDLE_TURN_RATE :: 2.0

// ---- Types ----
BacteriaSpecies :: enum {
	Strep,
	Staph,
	Ecoli,
	Pseudomonas,
}

Scatter_Phase :: enum {
	Bursting,
	Pausing,
	Diving,
}

Zigzag_Phase :: enum {
	Aiming,
	Dashing,
	Pausing,
}
Staph_Entry_Stage :: enum {
	Approach, // follow the entry path
	Pause, // hold just inside the screen edge
	Snap, // straight line to the formation slot
}
BacteriaState :: enum {
	Entering,
	Holding,
	Diving,
	Returning,
	Fleeing,
}

BuffCategory :: enum {
	Hardy,
	Resistant,
	Biofilm,
	Frenzied,
}

Sine_Dive :: struct {
	phase:      f32,
	start_x:    f32,
	dive_speed: f32,
}

Scatter_Dive :: struct {
	burst_angle:    f32,
	burst_speed:    f32,
	burst_pause:    f32,
	burst_duration: f32,
	timer:          f32,
	start_x:        f32,
	start_y:        f32,
	target_x:       f32,
	phase:          Scatter_Phase,
}

Zigzag_Dive :: struct {
	direction:      int,
	dash_duration:  f32,
	pause_duration: f32,
	timer:          f32,
	speed:          f32,
	start_x:        f32,
	start_y:        f32,
	phase:          Zigzag_Phase,
}

Sweep_Dive :: struct {
	control_points: [4]sdl.FPoint,
	t:              f32,
}

DiveType :: union {
	Sine_Dive,
	Scatter_Dive,
	Zigzag_Dive,
	Sweep_Dive,
}

Bacteria :: struct {
	hot:  [MAX_ENEMIES]BacteriaHot,
	cold: [MAX_ENEMIES]BacteriaCold,
}

BacteriaSpawnParams :: struct {
	speed_scalar:                       f32,
	path_data:                          EntryPathData,
	formation_position:                 sdl.FPoint,
	species:                            BacteriaSpecies,
	wave_index:                         int,
	buffs:                              [MAX_BUFFS]BuffInstance,
	buff_count:                         int,
	formation_regions, formation_slots: int,
}

BacteriaDefinition :: struct {
	species:             BacteriaSpecies,
	r, g, b:             u8,
	health, base_speed:  int,
	width, height:       int,
	hb_width, hb_height: int,
	offset_x, offset_y:  int,
	frame_count:         int,
	frame_duration:      f32,
	preferred_depth:     f32,
	texture_path:        string,
}


BacteriaHot :: struct {
	x, y, animation_timer, angle:                          f32,
	width, height, hb_width, hb_height:                    int,
	offset_x, offset_y, health, max_health, current_frame: int,
	active:                                                bool,
	species:                                               BacteriaSpecies,
}

BacteriaCold :: struct {
	bacteria_state:                                    BacteriaState,
	entry_path:                                        EntryPathData,
	dive_type:                                         DiveType,
	buffs:                                             [MAX_BUFFS]BuffInstance,
	entry_path_length:                                 f32,
	entry_stage:                                       Staph_Entry_Stage,
	entry_pause_timer:                                 f32,
	entry_phase:                                       Zigzag_Phase,
	entry_timer:                                       f32,
	slither_phase:                                     f32,
	current_segment, buff_count:                       int,
	pause_timer:                                       f32,
	t, speed, speed_scalar:                            f32,
	facing:                                            int,
	idle_anchor, idle_offset, idle_dir:                int,
	dive_initialized, return_initialized, should_flee: bool,
	formation_point, return_start_points:              sdl.FPoint,
	wave_index:                                        int,
	formation_regions, formation_slots:                int,
	biofilm_hits:                                      int,
}

PendingBacteria :: struct {
	species:            BacteriaSpecies,
	buffs:              [MAX_BUFFS]BuffInstance,
	buff_count:         int,
	waves_until_return: int,
}
ReturnRoster :: struct {
	entries: [MAX_ENEMIES]PendingBacteria,
	count:   int,
}

BuffDefinition :: struct {
	max_magnitude: int,
	// Hardy: Percent Health
	// Resistant: Permille damage reduction
	// Biofilm: Hit Count
	// Frenzied: Percent Base Speed
}

BuffInstance :: struct {
	category: BuffCategory,
	fraction: int,
}


// ---- Definitions / Table ----

BACTERIA_DEFS := [BacteriaSpecies]BacteriaDefinition {
	.Strep = {
		species = .Strep,
		r = 0,
		g = 200,
		b = 0,
		health = 6,
		base_speed = 100.0,
		width = 16,
		height = 16,
		hb_width = 16,
		hb_height = 16,
		offset_x = 0,
		offset_y = 0,
		frame_count = 16,
		frame_duration = 1.0 / 16,
		preferred_depth = 0.5,
		texture_path = "assets/bacteria/strep.png",
	},
	.Staph = {
		species = .Staph,
		r = 150,
		g = 200,
		b = 0,
		health = 6,
		base_speed = 100.0,
		width = 16,
		height = 16,
		hb_width = 12,
		hb_height = 12,
		offset_x = 2,
		offset_y = 2,
		frame_count = 8,
		frame_duration = 1.0 / 16,
		preferred_depth = 0.7,
		texture_path = "assets/bacteria/staph.png",
	},
	.Ecoli = {
		species = .Ecoli,
		r = 0,
		g = 100,
		b = 200,
		health = 6,
		base_speed = 50.0,
		width = 16,
		height = 16,
		hb_height = 16,
		hb_width = 16,
		offset_x = 0,
		offset_y = 0,
		frame_count = 8,
		frame_duration = 1.0 / 16,
		preferred_depth = 0.8,
		texture_path = "assets/bacteria/ecoli.png",
	},
	.Pseudomonas = {
		species = .Pseudomonas,
		r = 0,
		g = 200,
		b = 200,
		health = 6,
		base_speed = 100.0,
		width = 16,
		height = 16,
		hb_width = 16,
		hb_height = 16,
		offset_x = 0,
		offset_y = 0,
		frame_count = 1,
		frame_duration = 0.0,
		preferred_depth = 0.2,
		texture_path = "assets/bacteria/pseudomonas.png",
	},
}

BUFF_DEFS := [BuffCategory]BuffDefinition {
	.Hardy = {max_magnitude = 500},
	.Frenzied = {max_magnitude = 300},
	.Resistant = {max_magnitude = 800},
	.Biofilm = {max_magnitude = 10},
}

BUFF_FRACTION_BANDS :: [5][2]int{{20, 40}, {100, 200}, {200, 400}, {300, 600}, {500, 1000}}
// ---- Init ----
bacteria_init :: proc(hot: ^BacteriaHot, cold: ^BacteriaCold, spawn_params: ^BacteriaSpawnParams) {
	bacteria_def := get_bacteria_def(spawn_params.species)
	hot.max_health = bacteria_def.health
	hot.height = bacteria_def.height
	hot.width = bacteria_def.width
	hot.hb_height = bacteria_def.hb_height
	hot.hb_width = bacteria_def.hb_width
	hot.offset_x = bacteria_def.offset_x
	hot.offset_y = bacteria_def.offset_y
	hot.active = true
	hot.species = spawn_params.species
	hot.x = spawn_params.path_data.control_points[0].x
	hot.y = spawn_params.path_data.control_points[0].y
	hot.current_frame = int(rand.int31()) % bacteria_def.frame_count
	hot.animation_timer = 0.0
	hot.angle = 0.0

	cold.speed_scalar = spawn_params.speed_scalar
	cold.speed = f32(bacteria_def.base_speed) * cold.speed_scalar
	cold.bacteria_state = .Entering
	cold.t = 0.0
	cold.entry_path = spawn_params.path_data
	cold.formation_point = spawn_params.formation_position
	cold.dive_initialized = false
	cold.return_initialized = false
	cold.should_flee = false
	cold.current_segment = 0
	cold.entry_phase = .Aiming
	cold.entry_timer = 0.0
	cold.slither_phase = 0.0
	cold.pause_timer = 0.0
	cold.wave_index = spawn_params.wave_index
	cold.formation_regions = spawn_params.formation_regions
	cold.formation_slots = spawn_params.formation_slots
	cold.buffs = spawn_params.buffs
	cold.buff_count = spawn_params.buff_count
	cold.biofilm_hits = 0


	hardy := buff_total(cold, .Hardy)
	if hardy > 0 do hot.max_health = bacteria_def.health + max(1, bacteria_def.health * hardy / 100)

	frenzied := buff_total(cold, .Frenzied)
	if frenzied > 0 do cold.speed = f32(bacteria_def.base_speed) * cold.speed_scalar * (1.0 + f32(frenzied) / 100.0)

	hot.health = hot.max_health

	switch hot.species {
	case .Strep:
		cold.entry_path_length = estimate_bezier_arc_length(cold.entry_path)
	case .Staph:
		cold.entry_path_length = estimate_bezier_arc_length(cold.entry_path)
	case .Ecoli:
		cold.entry_path_length = estimate_bezier_arc_length(cold.entry_path)
	case .Pseudomonas:
		cold.entry_path_length = estimate_bezier_arc_length(cold.entry_path)
	}

}

bacteria_dive_init :: proc(hot: ^BacteriaHot, cold: ^BacteriaCold, player_x: f32) {
	switch hot.species {
	case .Strep:
		cold.dive_type = Sine_Dive {
			start_x    = hot.x,
			dive_speed = cold.speed,
		}
	case .Staph:
		cold.dive_type = Scatter_Dive {
			burst_angle    = rand.float32() * math.PI,
			burst_speed    = cold.speed * STAPH_BURST_SPEED_MULT,
			burst_pause    = 0.6,
			burst_duration = 0.4,
			timer          = 0.0,
			start_x        = hot.x,
			start_y        = hot.y,
			phase          = .Bursting,
		}
	case .Ecoli:
		cold.dive_type = Zigzag_Dive {
			direction      = player_x >= hot.x + f32(hot.width) * 0.5 ? 1 : -1,
			dash_duration  = ZIGZAG_DASH_DURATION,
			pause_duration = ZIGZAG_PAUSE_DURATION,
			timer          = 0.0,
			speed          = 200.0,
			start_x        = hot.x,
			start_y        = hot.y,
			phase          = .Aiming,
		}
	case .Pseudomonas:
		cps: [4]sdl.FPoint
		cps[0] = {hot.x, hot.y}
		cps[1] = {hot.x, hot.y + 500}
		if hot.x >= f32(SCREEN_WIDTH) / 2 {
			cps[2] = {f32(SCREEN_WIDTH) * 0.25, f32(SCREEN_HEIGHT) * 0.9}
			cps[3] = {0, f32(SCREEN_HEIGHT) + f32(hot.height)}
		} else {
			cps[2] = {f32(SCREEN_WIDTH) * 0.75, f32(SCREEN_HEIGHT) * 0.9}
			cps[3] = {f32(SCREEN_WIDTH), f32(SCREEN_HEIGHT) + f32(hot.height)}
		}
		cold.dive_type = Sweep_Dive {
			control_points = cps,
			t              = 0.0,
		}
	}
}

bacteria_return_init :: proc(hot: ^BacteriaHot, cold: ^BacteriaCold, delta_time: f32) {
	switch hot.species {
	case .Strep:
		cold.entry_path = generate_entry_path(
			.Line_Ish,
			cold.return_start_points,
			cold.formation_point,
		)
		cold.entry_path_length = estimate_bezier_arc_length(cold.entry_path)
		cold.slither_phase = 0.0
	case .Staph:
		cold.entry_path = generate_entry_path(
			.Line_Ish,
			cold.return_start_points,
			cold.formation_point,
		)
		cold.entry_path_length = estimate_bezier_arc_length(cold.entry_path)
		cold.entry_stage = .Approach
	case .Ecoli:
		cold.entry_path = generate_entry_path(
			.Line_Ish,
			cold.return_start_points,
			cold.formation_point,
		)
		cold.entry_path_length = estimate_bezier_arc_length(cold.entry_path)
		cold.entry_phase = .Aiming
		cold.entry_timer = 0.0
	case .Pseudomonas:
		cold.entry_path = generate_entry_path(
			.Line_Ish,
			cold.return_start_points,
			cold.formation_point,
		)
		cold.entry_path_length = estimate_bezier_arc_length(cold.entry_path)
	}
}

// ---- Update ----

// Shortest signed equivalent of `angle`, in (-180, 180].
wrap_angle_180 :: proc(angle: f32) -> f32 {
	return angle - 360.0 * math.floor((angle + 180.0) / 360.0)
}

// Rotate `current` toward `target` the short way round.
angle_approach :: proc(current, target, rate, delta_time: f32) -> f32 {
	delta := wrap_angle_180(target - current)
	return wrap_angle_180(current + delta * min(1.0, rate * delta_time))
}

// Distance from the screen edge Staph came from to the sprite's near edge.
staph_entry_edge_gap :: proc(hot: ^BacteriaHot, start: sdl.FPoint) -> f32 {
	if start.y < 0 do return hot.y
	if start.x < 0 do return hot.x
	if start.x > f32(SCREEN_WIDTH) do return f32(SCREEN_WIDTH) - (hot.x + f32(hot.width))
	return f32(SCREEN_HEIGHT) - (hot.y + f32(hot.height))
}

// Staph enters in three beats: follow the path, pause just inside the screen
// edge, then snap straight to the formation slot. Shared by entering and
// returning so both read the same.
staph_staged_entry :: proc(hot: ^BacteriaHot, cold: ^BacteriaCold, entry_dt: f32) {
	switch cold.entry_stage {
	case .Approach:
		cold.t += (cold.speed * entry_dt) / cold.entry_path_length
		if cold.t > 1.0 do cold.t = 1.0

		pos := bezier_calc(cold.entry_path, cold.t)
		hot.x = pos.x
		hot.y = pos.y
		hot.angle = calculate_bezier_angle(cold.entry_path, cold.t)

		if cold.t >= 1.0 {
			hot.x = cold.formation_point.x
			hot.y = cold.formation_point.y
			cold.bacteria_state = .Holding
		} else if staph_entry_edge_gap(hot, cold.entry_path.control_points[0]) >=
		   STAPH_ENTRY_EDGE_GAP {
			start := cold.entry_path.control_points[0]
			if start.y < 0 {
				hot.y = STAPH_ENTRY_EDGE_GAP
			} else if start.x < 0 {
				hot.x = STAPH_ENTRY_EDGE_GAP
			} else if start.x > f32(SCREEN_WIDTH) {
				hot.x = f32(SCREEN_WIDTH) - f32(hot.width) - STAPH_ENTRY_EDGE_GAP
			} else {
				hot.y = f32(SCREEN_HEIGHT) - f32(hot.height) - STAPH_ENTRY_EDGE_GAP
			}
			cold.entry_stage = .Pause
			cold.entry_pause_timer = STAPH_ENTRY_PAUSE
		}
	case .Pause:
		hot.angle = angle_approach(hot.angle, 0.0, 2.0, entry_dt)
		cold.entry_pause_timer -= entry_dt
		if cold.entry_pause_timer <= 0.0 do cold.entry_stage = .Snap
	case .Snap:
		to_x := cold.formation_point.x - hot.x
		to_y := cold.formation_point.y - hot.y
		dist := math.sqrt(to_x * to_x + to_y * to_y)
		step := cold.speed * entry_dt

		if dist <= step {
			hot.x = cold.formation_point.x
			hot.y = cold.formation_point.y
			hot.angle = 0.0
			cold.t = 1.0
			cold.entry_stage = .Approach
			cold.bacteria_state = .Holding
		} else {
			hot.x += to_x / dist * step
			hot.y += to_y / dist * step
			hot.angle = math.atan2(to_y, to_x) * (180.0 / math.PI) - 90.0
		}
	}
}

// Ecoli enters and returns in the dive's own rhythm: aim along the path,
// lunge with the quadratic ease, then hold. Shared by entering and returning.
ecoli_staged_entry :: proc(hot: ^BacteriaHot, cold: ^BacteriaCold, entry_dt: f32) {
	bacteria_def := get_bacteria_def(hot.species)

	switch cold.entry_phase {
	case .Aiming:
		// Turn toward the path ahead; frames 7, 8, 1 while aiming.
		target := calculate_bezier_angle(cold.entry_path, cold.t)
		hot.angle = angle_approach(hot.angle, target, ECOLI_ENTRY_TURN_RATE, entry_dt)

		cold.entry_timer += entry_dt
		aim_t := min(cold.entry_timer / ECOLI_ENTRY_AIM_DURATION, 1.0)
		hot.current_frame = (6 + min(int(aim_t * 3.0), 2)) % 8

		if cold.entry_timer >= ECOLI_ENTRY_AIM_DURATION {
			cold.entry_phase = .Dashing
			cold.entry_timer = 0.0
		}
	case .Dashing:
		cold.entry_timer += entry_dt
		t := clamp(cold.entry_timer / ECOLI_ENTRY_DASH_DURATION, 0.0, 1.0)
		lunge_speed := cold.speed * (1.0 - t) * (1.0 - t) // fast start, settling end
		cold.t += (lunge_speed * entry_dt) / cold.entry_path_length

		if cold.t >= 1.0 {
			cold.t = 1.0
			hot.x = cold.formation_point.x
			hot.y = cold.formation_point.y
			cold.bacteria_state = .Holding
			return
		}

		pos := bezier_calc(cold.entry_path, cold.t)
		hot.x = pos.x
		hot.y = pos.y
		hot.angle = calculate_bezier_angle(cold.entry_path, cold.t)

		// Frames 2-5 at the sheet's pace, then hold frame 6 for the rest of the dash.
		frames_done := int((t * ECOLI_ENTRY_DASH_DURATION) / bacteria_def.frame_duration)
		hot.current_frame = 1 + min(frames_done, 4)

		if t >= 1.0 {
			cold.entry_phase = .Pausing
			cold.entry_timer = 0.0
		}
	case .Pausing:
		hot.current_frame = 5 // frame 6 held until the pause elapses
		cold.entry_timer += entry_dt
		if cold.entry_timer >= ECOLI_ENTRY_PAUSE_DURATION {
			cold.entry_phase = .Aiming
			cold.entry_timer = 0.0
		}
	}
}

// Strep slithers along its entry/return bezier: a sine offset perpendicular
// to the path, yawed by the combined velocity, amplitude tapering to zero
// at the ends so arrival never pops. Shared by entering and returning.
strep_slithered_entry :: proc(hot: ^BacteriaHot, cold: ^BacteriaCold, entry_dt: f32) {
	bacteria_def := get_bacteria_def(hot.species)

	// Entry and return share the formula but tune independently.
	amplitude: f32 = STREP_ENTRY_SLITHER_AMPLITUDE
	wavelength: f32 = STREP_ENTRY_SLITHER_WAVELENGTH
	surge: f32 = STREP_ENTRY_SLITHER_SURGE
	if cold.bacteria_state == .Returning {
		amplitude = STREP_RETURN_SLITHER_AMPLITUDE
		wavelength = STREP_RETURN_SLITHER_WAVELENGTH
		surge = STREP_RETURN_SLITHER_SURGE
	}

	prev_t := cold.t
	fwd_speed := cold.speed * (1.0 + surge * math.cos(cold.slither_phase))
	cold.t += (fwd_speed * entry_dt) / cold.entry_path_length
	if cold.t > 1.0 do cold.t = 1.0
	travelled := (cold.t - prev_t) * cold.entry_path_length
	cold.slither_phase += travelled * 2.0 * math.PI / wavelength

	tangent := calculate_bezier_angle(cold.entry_path, cold.t)
	tangent_rad := tangent * (math.PI / 180.0)
	// Travel direction and its perpendicular, derived from the path angle.
	dir_x := -math.sin(tangent_rad)
	dir_y := math.cos(tangent_rad)
	perp_x := -dir_y
	perp_y := dir_x

	envelope := math.sin(math.PI * cold.t)
	offset := math.sin(cold.slither_phase) * amplitude * envelope
	pos := bezier_calc(cold.entry_path, cold.t)
	hot.x = pos.x + perp_x * offset
	hot.y = pos.y + perp_y * offset

	// Yaw into the swing: combined forward + lateral velocity.
	phase_rate := (fwd_speed / wavelength) * 2.0 * math.PI
	lateral_speed := amplitude * envelope * math.cos(cold.slither_phase) * phase_rate
	yaw := math.atan2(lateral_speed, fwd_speed) * (180.0 / math.PI)
	hot.angle = angle_approach(hot.angle, tangent + yaw, STREP_ENTRY_ANGLE_RATE, entry_dt)

	// Frames locked to the slither cycle, as in the dive.
	cycle_position := math.mod(cold.slither_phase, 2.0 * math.PI) / (2.0 * math.PI)
	if cycle_position < 0 do cycle_position += 1.0
	hot.current_frame = int(cycle_position * f32(bacteria_def.frame_count))
	if hot.current_frame >= bacteria_def.frame_count do hot.current_frame = bacteria_def.frame_count - 1

	if cold.t >= 1.0 {
		hot.x = cold.formation_point.x
		hot.y = cold.formation_point.y
		cold.bacteria_state = .Holding
	}
}

bacteria_enter_update :: proc(hot: ^BacteriaHot, cold: ^BacteriaCold, tick_step: f32) {
	// bacteria_def := get_bacteria_def(hot.species)

	switch hot.species {
	case .Strep:
		strep_slithered_entry(hot, cold, tick_step)

	case .Staph:
		staph_staged_entry(hot, cold, tick_step)

	case .Ecoli:
		ecoli_staged_entry(hot, cold, tick_step)
	case .Pseudomonas:
		cold.t += (cold.speed * tick_step) / cold.entry_path_length

		if cold.t >= 1.0 {
			cold.bacteria_state = .Holding
			cold.t = 1.0
			hot.x = cold.formation_point.x
			hot.y = cold.formation_point.y
		}

		pos := bezier_calc(cold.entry_path, cold.t)
		hot.x = pos.x
		hot.y = pos.y

		hot.angle = calculate_bezier_angle(cold.entry_path, cold.t)
	}
}

// Angle from the bacteria's center to the player, in the game's convention.
idle_aim_angle :: proc(hot: ^BacteriaHot, player_x, player_y: f32) -> f32 {
	center_x := hot.x + f32(hot.width) * 0.5
	center_y := hot.y + f32(hot.height) * 0.5
	return math.atan2(player_y - center_y, player_x - center_x) * (180.0 / math.PI) - 90.0
}

bacteria_hold_update :: proc(
	hot: ^BacteriaHot,
	cold: ^BacteriaCold,
	delta_time: f32,
	player_x: f32,
	player_y: f32,
) {
	// bacteria_def := get_bacteria_def(hot.species)

	switch hot.species {
	case .Strep:
		hot.angle = angle_approach(hot.angle, 0.0, 2.0, delta_time)
	case .Staph:
		// Track the player, then rock on top in step with the idle ping-pong.
		hot.angle = angle_approach(hot.angle, idle_aim_angle(hot, player_x, player_y), HUNTER_IDLE_TURN_RATE, delta_time)
		if cold.idle_offset >= 0 {
			hot.angle +=
				(f32(cold.idle_offset) - f32(STAPH_IDLE_PINGPONG_FRAMES) * 0.5) *
				STAPH_IDLE_ANGLE_STEP
		}
	case .Ecoli:
		hot.angle = angle_approach(hot.angle, idle_aim_angle(hot, player_x, player_y), HUNTER_IDLE_TURN_RATE, delta_time)
	case .Pseudomonas:
		hot.angle = angle_approach(hot.angle, 0.0, 2.0, delta_time)
	}
}

bacteria_dive_update :: proc(
	hot: ^BacteriaHot,
	cold: ^BacteriaCold,
	delta_time: f32,
	player_x: f32,
) {
	bacteria_def := get_bacteria_def(hot.species)

	switch &dive in cold.dive_type {
	case Sine_Dive:
		// Same spatial slither as entry/return, surging through each stroke.
		descend_speed := dive.dive_speed * (1.0 + STREP_DIVE_SLITHER_SURGE * math.cos(dive.phase))
		dive.phase += (descend_speed * delta_time) * 2.0 * math.PI / STREP_DIVE_SLITHER_WAVELENGTH
		hot.x = dive.start_x + math.sin(dive.phase) * STREP_DIVE_SLITHER_AMPLITUDE
		cycle_position := math.mod(dive.phase, 2.0 * math.PI) / (2.0 * math.PI)

		if cycle_position < 0 do cycle_position += 1.0

		hot.current_frame = int(cycle_position * f32(bacteria_def.frame_count))

		if hot.current_frame >= bacteria_def.frame_count do hot.current_frame = bacteria_def.frame_count - 1

		hot.y += descend_speed * delta_time
		lateral_speed := math.cos(dive.phase) * STREP_DIVE_SLITHER_AMPLITUDE *
			((descend_speed / STREP_DIVE_SLITHER_WAVELENGTH) * 2.0 * math.PI)
		target := math.atan2(descend_speed, lateral_speed) * (180.0 / math.PI) - 90.0
		hot.angle = angle_approach(hot.angle, target, STREP_ENTRY_ANGLE_RATE, delta_time)


		if hot.y > SCREEN_HEIGHT {
			cold.bacteria_state = .Returning
			cold.dive_initialized = false
			cold.return_initialized = false
			cold.return_start_points = {hot.x, 0 - f32(hot.height)}
			cold.t = 0.0
		}

	case Scatter_Dive:
		if dive.phase == .Bursting {
			hot.x += math.cos(dive.burst_angle) * dive.burst_speed * delta_time
			hot.y += math.sin(dive.burst_angle) * dive.burst_speed * delta_time
			hot.angle = angle_approach(
				hot.angle,
				dive.burst_angle * (180.0 / math.PI) - 90.0,
				STAPH_DIVE_ANGLE_RATE,
				delta_time,
			)
			dive.timer += delta_time

			if dive.timer >= dive.burst_duration {
				dive.phase = .Pausing
				dive.timer = 0.0
			}
		} else if dive.phase == .Pausing {
			dive.timer += delta_time
			if dive.timer >= dive.burst_pause {
				dive.phase = .Diving
				dive.target_x = player_x + (rand.float32() - 0.5) * 200.0
			}
		} else if dive.phase == .Diving {
			diff := dive.target_x - hot.x
			vx: f32
			if diff > 1.0 {
				vx = dive.burst_speed * 0.3
			} else if diff < -1.0 {
				vx = -dive.burst_speed * 0.3
			}
			hot.x += vx * delta_time
			// The dive's intent drives the sheet even when x is already on target.
			if diff < -1.0 {
				cold.facing = -1
			} else if diff > 1.0 {
				cold.facing = 1
			}
			hot.angle = angle_approach(
				hot.angle,
				math.atan2(dive.burst_speed, vx) * (180.0 / math.PI) - 90.0,
				STAPH_DIVE_ANGLE_RATE,
				delta_time,
			)
			hot.y += delta_time * dive.burst_speed

			if hot.y > SCREEN_HEIGHT {
				cold.bacteria_state = .Returning
				cold.dive_initialized = false
				cold.return_initialized = false
				cold.return_start_points = {hot.x, 0 - f32(hot.height)}
				cold.t = 0.0
			}
		}
	case Zigzag_Dive:
		switch dive.phase {
		case .Aiming:
			// Turn toward the player; frames 7, 8, 1 while aiming.
			center_x := hot.x + f32(hot.width) * 0.5
			dive.direction = player_x >= center_x ? 1 : -1
			target := math.atan2(1.0, f32(dive.direction)) * (180.0 / math.PI) - 90.0
			hot.angle = angle_approach(hot.angle, target, ZIGZAG_TURN_RATE, delta_time)

			dive.timer += delta_time
			aim_t := min(dive.timer / ZIGZAG_AIM_DURATION, 1.0)
			hot.current_frame = (6 + min(int(aim_t * 3.0), 2)) % 8

			if dive.timer >= ZIGZAG_AIM_DURATION {
				dive.phase = .Dashing
				dive.timer = 0.0
			}
		case .Dashing:
			dive.timer += delta_time
			t := clamp(dive.timer / dive.dash_duration, 0.0, 1.0)
			lunge_speed := dive.speed * (1.0 - t) * (1.0 - t) // fast start, settling end

			hot.x += f32(dive.direction) * lunge_speed * delta_time
			hot.y += lunge_speed * delta_time

			// keep the zigzag on screen so it stays visible until it dives past the bottom
			if hot.x < 0 {
				hot.x = 0
				dive.direction = 1
			} else if hot.x > f32(SCREEN_WIDTH) - f32(hot.width) {
				hot.x = f32(SCREEN_WIDTH) - f32(hot.width)
				dive.direction = -1
			}

			hot.angle = math.atan2(1.0, f32(dive.direction)) * (180.0 / math.PI) - 90.0
			// Frames 2-5 at the sheet's pace, then hold frame 6 for the rest of the dash.
			frames_done := int((t * dive.dash_duration) / bacteria_def.frame_duration)
			hot.current_frame = 1 + min(frames_done, 4)

			if t >= 1.0 {
				dive.phase = .Pausing
				dive.timer = 0.0
			}
		case .Pausing:
			hot.current_frame = 5 // frame 6 held until the pause elapses
			dive.timer += delta_time
			if dive.timer >= dive.pause_duration {
				dive.phase = .Aiming
				dive.timer = 0.0
			}
		}

		if hot.y > SCREEN_HEIGHT {
			cold.bacteria_state = .Returning
			cold.dive_initialized = false
			cold.return_initialized = false
			cold.return_start_points = {hot.x, 0 - f32(hot.height)}
			cold.t = 0.0
		}
	case Sweep_Dive:
		// fixed-duration placeholder; wiring cold.speed here is Phase 6 tuning
		dive.t += delta_time / 2.0
		if dive.t > 1.0 do dive.t = 1.0

		path := EntryPathData{}
		path.control_points[0] = dive.control_points[0]
		path.control_points[1] = dive.control_points[1]
		path.control_points[2] = dive.control_points[2]
		path.control_points[3] = dive.control_points[3]

		pos := bezier_calc(path, dive.t)
		hot.x = pos.x
		hot.y = pos.y
		hot.angle = calculate_bezier_angle(path, dive.t)

		if dive.t >= 1.0 {
			cold.bacteria_state = .Returning
			cold.dive_initialized = false
			cold.return_initialized = false
			cold.return_start_points = {hot.x, 0 - f32(hot.height)}
			cold.t = 0.0
		}
	}
}

bacteria_return_update :: proc(hot: ^BacteriaHot, cold: ^BacteriaCold, delta_time: f32) {
	switch hot.species {
	case .Strep:
		strep_slithered_entry(hot, cold, delta_time)
	case .Staph:
		staph_staged_entry(hot, cold, delta_time)
	case .Ecoli:
		ecoli_staged_entry(hot, cold, delta_time)
	case .Pseudomonas:
		cold.t += (cold.speed * delta_time) / cold.entry_path_length

		if cold.t >= 1.0 {
			cold.bacteria_state = .Holding
			cold.t = 1.0
			hot.x = cold.formation_point.x
			hot.y = cold.formation_point.y
		}
		pos := bezier_calc(cold.entry_path, cold.t)
		hot.x = pos.x
		hot.y = pos.y

		hot.angle = calculate_bezier_angle(cold.entry_path, cold.t)
	}
}

bacteria_update :: proc(bacteria: ^Bacteria, delta_time: f32, tick_step: f32, player_x: f32, player_y: f32) {
	for i in 0 ..< MAX_ENEMIES {
		hot := &bacteria.hot[i]
		cold := &bacteria.cold[i]

		if !hot.active do continue

		def := get_bacteria_def(hot.species)
		bacteria_animate(hot, cold, def, delta_time)

		prev_x := hot.x

		switch cold.bacteria_state {
		case .Entering:
			bacteria_enter_update(hot, cold, tick_step)
		case .Holding:
			bacteria_hold_update(hot, cold, delta_time, player_x, player_y)
		case .Diving:
			if !cold.dive_initialized {
				bacteria_dive_init(hot, cold, player_x)
				cold.dive_initialized = true
			}
			bacteria_dive_update(hot, cold, delta_time, player_x)
		case .Returning:
			if !cold.return_initialized {
				bacteria_return_init(hot, cold, delta_time)
				cold.return_initialized = true
			}
			bacteria_return_update(hot, cold, delta_time)
		case .Fleeing:
		}

		// Staph plays its sheet in the direction it is actually moving.
		// Vertical movement keeps the last horizontal direction.
		if hot.species == .Staph {
			dx := hot.x - prev_x
			vx := dx / max(delta_time, 0.0001)
			if vx < -STAPH_FACING_MIN_SPEED {
				cold.facing = -1
			} else if vx > STAPH_FACING_MIN_SPEED {
				cold.facing = 1
			}
			if cold.bacteria_state != .Holding {
				cold.idle_offset = -1
			}
		}
	}

}

// ---- Helper ----

// TUNING: logical px between held sprites; see docs/TUNING.md.
FORMATION_SPACING_GAP :: 4.0

bacteria_formation_spacing :: proc(species_unlocked: int) -> f32 {
	count := clamp(species_unlocked, 1, len(BACTERIA_DEFS))
	largest: f32 = 0
	for species in BacteriaSpecies {
		if int(species) >= count do break
		def := BACTERIA_DEFS[species]
		largest = max(largest, f32(max(def.width, def.height)))
	}
	return largest + FORMATION_SPACING_GAP
}

get_bacteria_def :: proc(bacteria_species: BacteriaSpecies) -> ^BacteriaDefinition {
	return &BACTERIA_DEFS[bacteria_species]
}

find_free_bacteria_slot :: proc(bacteria: ^Bacteria) -> int {
	for i in 0 ..< MAX_ENEMIES {
		if !bacteria.hot[i].active {
			return i
		}
	}
	return -1
}

bacteria_pool_reset :: proc(bacteria: ^Bacteria) {
	bacteria^ = Bacteria{}
	for i in 0 ..< MAX_ENEMIES {
		bacteria.cold[i].wave_index = OWNER_NONE
	}
}

bacteria_spawn :: proc(bacteria: ^Bacteria, spawn_params: ^BacteriaSpawnParams) -> int {
	index := find_free_bacteria_slot(bacteria)
	if index == -1 {
		return -1
	}
	bacteria_init(&bacteria.hot[index], &bacteria.cold[index], spawn_params)
	return index
}

// Idle jitter: rock a few frames either side of the frame Staph held on.
staph_idle_pingpong :: proc(hot: ^BacteriaHot, cold: ^BacteriaCold, def: ^BacteriaDefinition) {
	if cold.idle_offset < 0 {
		cold.idle_anchor = hot.current_frame
		cold.idle_offset = 0
		cold.idle_dir = 1
	}
	cold.idle_offset += cold.idle_dir
	if cold.idle_offset >= STAPH_IDLE_PINGPONG_FRAMES {
		cold.idle_offset = STAPH_IDLE_PINGPONG_FRAMES
		cold.idle_dir = -1
	} else if cold.idle_offset <= 0 {
		cold.idle_offset = 0
		cold.idle_dir = 1
	}
	hot.current_frame = (cold.idle_anchor + cold.idle_offset) % def.frame_count
}

bacteria_animate :: proc(
	hot: ^BacteriaHot,
	cold: ^BacteriaCold,
	def: ^BacteriaDefinition,
	delta_time: f32,
) {
	if def.frame_count <= 1 do return

	speed := delta_time
	if hot.species == .Staph && cold.bacteria_state == .Diving {
		switch &dive in cold.dive_type {
		case Scatter_Dive:
			if dive.phase == .Bursting do speed *= STAPH_BURST_ANIM_MULT
		case Sine_Dive, Zigzag_Dive, Sweep_Dive:
		}
	}
	if hot.species == .Staph && cold.bacteria_state == .Holding {
		speed *= STAPH_IDLE_ANIM_MULT
	}
	// E. coli animates in proportion to how fast it is actually moving.
	if hot.species == .Ecoli {
		state_speed := cold.speed
		switch cold.bacteria_state {
		case .Holding:
			state_speed = f32(def.base_speed) * ECOLI_IDLE_ANIM_MULT
		case .Diving:
			switch &dive in cold.dive_type {
			case Zigzag_Dive:
				state_speed = dive.speed
			case Sine_Dive, Scatter_Dive, Sweep_Dive:
			}
		case .Entering, .Returning, .Fleeing:
		}
		speed *= state_speed / f32(def.base_speed)
	}

	hot.animation_timer += speed
	for hot.animation_timer >= def.frame_duration {
		hot.animation_timer -= def.frame_duration

		if hot.species == .Staph {
			// Freeze during the entry pause; jitter while idle in formation.
			if cold.bacteria_state == .Entering && cold.entry_stage == .Pause {
				hot.animation_timer = 0
				break
			}
			if cold.bacteria_state == .Holding {
				staph_idle_pingpong(hot, cold, def)
				continue
			}
		}

		step := 1
		// The sheet reads correctly moving left, so rightward motion reverses it.
		if hot.species == .Staph && cold.facing > 0 do step = -1
		hot.current_frame = (hot.current_frame + step + def.frame_count) % def.frame_count
	}
}

bacteria_buff_add :: proc(cold: ^BacteriaCold, instance: BuffInstance) {
	if cold.buff_count < MAX_BUFFS {
		cold.buffs[cold.buff_count] = instance
		cold.buff_count += 1
	} else {
		for i in 1 ..< MAX_BUFFS {
			cold.buffs[i - 1] = cold.buffs[i]
		}
		cold.buffs[MAX_BUFFS - 1] = instance
	}
}

return_roster_push :: proc(roster: ^ReturnRoster, entry: PendingBacteria) {
	if roster.count < MAX_ENEMIES {
		roster.entries[roster.count] = entry
		roster.count += 1
		return
	}
	dropped := roster.entries[0]
	for i in 1 ..< MAX_ENEMIES {
		roster.entries[i - 1] = roster.entries[i]
	}
	roster.entries[MAX_ENEMIES - 1] = entry
	fmt.printfln(
		"[roster] drop: species=%v buffs=%v delay=%v roster=%v",
		dropped.species,
		dropped.buff_count,
		dropped.waves_until_return,
		roster.count,
	)
}

return_roster_pop :: proc(roster: ^ReturnRoster) -> (PendingBacteria, bool) {
	if roster.count == 0 {
		return {}, false
	}
	entry := roster.entries[0]
	for i in 1 ..< roster.count {
		roster.entries[i - 1] = roster.entries[i]
	}
	roster.count -= 1
	roster.entries[roster.count] = {}
	return entry, true
}

return_roster_remove_at :: proc(roster: ^ReturnRoster, index: int) -> (PendingBacteria, bool) {
	if index < 0 || index >= roster.count do return {}, false
	removed := roster.entries[index]
	for i in index + 1 ..< roster.count {
		roster.entries[i - 1] = roster.entries[i]
	}
	roster.count -= 1
	roster.entries[roster.count] = {}
	return removed, true
}

return_roster_tick :: proc(roster: ^ReturnRoster) {
	for i in 0 ..< roster.count {
		if roster.entries[i].waves_until_return > 0 {
			roster.entries[i].waves_until_return -= 1
		}
	}
}

return_roster_front_due :: proc(roster: ^ReturnRoster) -> bool {
	if roster.count == 0 do return false
	return roster.entries[0].waves_until_return == 0
}

// Number of leading roster entries due to return this wave. Matches the
// spawn loop's front-pop behavior: only a due prefix can return.
return_roster_due_count :: proc(roster: ^ReturnRoster) -> int {
	count := 0
	for count < roster.count && roster.entries[count].waves_until_return == 0 {
		count += 1
	}
	return count
}

buff_fraction_permille :: proc(level: int, rng: runtime.Random_Generator) -> int {
	bands := BUFF_FRACTION_BANDS
	block := min((level - 1) / 5, len(BUFF_FRACTION_BANDS) - 1)
	lo, hi := bands[block][0], bands[block][1]
	return rand.int_range(lo, hi + 1, rng)
}

buff_total :: proc(cold: ^BacteriaCold, category: BuffCategory) -> int {
	def := BUFF_DEFS[category]
	total := 0
	present := false

	for i in 0 ..< cold.buff_count {
		slot := cold.buffs[i]
		if slot.category != category do continue
		present = true
		total += def.max_magnitude * slot.fraction / 1000
	}
	if total > def.max_magnitude do total = def.max_magnitude
	if category == .Biofilm && present && total < 1 do total = 1
	return total
}
