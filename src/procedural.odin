package main

import "base:runtime"
import "core:fmt"
import "core:hash"
import "core:math"
import "core:math/rand"
import "core:mem"
import sdl "vendor:sdl2"

// ---- Constants ----
MAX_SEGMENTS :: 4
MAX_FORMATION_LAYERS :: 4
// A held bacterium must have finished its entry-angle ease before it may dive.
DIVER_SETTLED_DEGREES :: 5.0

// Region BSP; see docs/plans/3A.3-multiple-formations.md.
REGION_AXIS_LONG_PERMILLE :: 650 // otherwise split the shorter side
REGION_RATIO_MIN_PERMILLE :: 250
REGION_RATIO_MAX_PERMILLE :: 750
REGION_SLIVER_PERMILLE :: 200 // chance a split carves a thin region
REGION_SLIVER_MIN_PERMILLE :: 100
REGION_SLIVER_MAX_PERMILLE :: 250
REGION_GAP_FRACTION :: 0.5 // of min_spacing, between regions
MIN_REGION_ENEMIES :: 2 // a child must seat this many in a line
// Formation band height by 5-level block: the arena grows in steps from the
// top quarter to the top half of the screen. Tune in TUNING.md.
BAND_HEIGHT_PERMILLE :: [5]int{250, 300, 350, 400, 500}
// Species-placement depth mix: this share is position within the slot's own
// region, the rest is position across the whole band. First pass; tune by feel.
DEPTH_REGION_WEIGHT_PERMILLE :: 500

// ---- Types ----
PathType :: enum {
	Arc,
	Line_Ish,
	Tight_Hook,
	Wide_Sweep,
	Loop_De_Loop,
}

DiverSelectionRule :: enum {
	First_Found,
	Edges,
	Random,
}

SeedCategory :: enum {
	Wave,
	Formation,
	Entry,
	Enemy,
	Level,
	Buff,
	Handoff,
	Species,
}

FormationBounds :: struct {
	x, y, width, height: f32,
}

FormationResult :: struct {
	placed, remaining: int,
}

EntryRules :: struct {
	available_points: []sdl.FPoint,
	region_bounds:    []FormationBounds,
	count:            int,
}

EntryResult :: struct {
	start_points: [MAX_REGIONS]sdl.FPoint,
	count:        int,
}

EntryPathData :: struct {
	control_points: [MAX_SEGMENTS * 4]sdl.FPoint,
	segment_pause:  [MAX_SEGMENTS]f32,
	num_segments:   int,
	path_type:      PathType,
}


WaveParams :: struct {
	enemy_budget, max_simult_divers, species_unlocked, level: int,
	speed_scalar, spawn_delay, dive_delay:                    f32,
	path_type:                                                PathType,
	diver_selection_rule:                                     DiverSelectionRule,
}

BasicGenerationParams :: struct {
	positions:   ^[MAX_ENEMIES]sdl.FPoint,
	count:       int,
	min_spacing: f32,
	bounds:      FormationBounds,
}

FormationLayerParams :: union {
	LineParams,
	VParams,
	SemicircleParams,
	CircleParams,
	GridParams,
	SineParams,
}

FormationLayer :: struct {
	kind:   FormationKind,
	params: FormationLayerParams,
	bounds: FormationBounds,
}

FormationParams :: struct {
	layers:      [MAX_FORMATION_LAYERS]FormationLayer,
	layer_count: int,
}

LineParams :: struct {
	max_per_row:          int,
	row_spacing_fraction: f32,
	stagger:              bool,
}

VParams :: struct {
	apex_angle: f32,
}

SemicircleParams :: struct {
	radius_fraction: f32,
}

CircleParams :: struct {
	radius_fraction: f32,
}

GridParams :: struct {
	row_spacing_fraction: f32,
}

SineParams :: struct {
	amplitude_fraction: f32,
	frequency:          f32, // full waves across the bounds width
}

LineLayout :: struct {
	cols, rows, max_count: int,
}

// ---- Data ----

// ---- Init ----

generate_formation :: proc(
	base: ^BasicGenerationParams,
	params: FormationParams,
) -> FormationResult {
	total := 0
	for layer_index in 0 ..< params.layer_count {
		layer := params.layers[layer_index]
		sub := base^
		sub.count = base.count - total
		// Layer 0 is the frame: it always uses the region bounds.
		if layer_index > 0 {
			sub.bounds = layer.bounds
		}
		scratch: [MAX_ENEMIES]sdl.FPoint
		sub.positions = &scratch
		result := generate_layer(&sub, layer.params)
		for i in 0 ..< result.placed {
			if total + i >= MAX_ENEMIES do break
			base.positions[total + i] = scratch[i]
		}
		total += result.placed
		if total >= base.count do break
	}
	return FormationResult{placed = total, remaining = base.count - total}
}

generate_layer :: proc(
	base: ^BasicGenerationParams,
	params: FormationLayerParams,
) -> FormationResult {
	switch fp in params {
	case LineParams:
		return line_generate(base, fp)
	case VParams:
		return v_generate(base)
	case SemicircleParams:
		return arc_generate(
			base,
			{
				x = base.bounds.x + base.bounds.width / 2,
				y = base.bounds.y + base.bounds.height,
			},
			base.bounds.width / 2,
			base.bounds.height * fp.radius_fraction,
			math.PI,
			0,
			false,
		)
	case CircleParams:
		return circle_generate(base, fp.radius_fraction)
	case GridParams:
		return grid_generate(base, fp)
	case SineParams:
		return sine_generate(base, fp)
	}
	return {}
}

formation_bounds_fraction :: proc(
	outer: FormationBounds,
	fx, fy, fw, fh: f32,
) -> FormationBounds {
	return FormationBounds {
		x      = outer.x + outer.width * fx,
		y      = outer.y + outer.height * fy,
		width  = outer.width * fw,
		height = outer.height * fh,
	}
}

// Depth of a formation slot for species placement: 0 at the back, 1 at the
// front (player side). Mixes the slot's position within its region with its
// position across the whole band, weighted by DEPTH_REGION_WEIGHT_PERMILLE.
formation_slot_depth :: proc(
	pos: sdl.FPoint,
	region: FormationBounds,
	band_min_y, band_max_y: f32,
) -> f32 {
	region_depth := clamp((pos.y - region.y) / region.height, 0, 1)
	band_height := band_max_y - band_min_y
	if band_height <= 0 do return region_depth
	band_depth := clamp((pos.y - band_min_y) / band_height, 0, 1)
	weight := f32(DEPTH_REGION_WEIGHT_PERMILLE) / 1000
	return clamp(weight * region_depth + (1 - weight) * band_depth, 0, 1)
}

point_in_bounds :: proc(point: sdl.FPoint, bounds: FormationBounds, inflate: f32) -> bool {
	return point.x >= bounds.x - inflate &&
	       point.x <= bounds.x + bounds.width + inflate &&
	       point.y >= bounds.y - inflate &&
	       point.y <= bounds.y + bounds.height + inflate
}

// True when `point` lies inside a later (inner) layer's bounds inflated by
// spacing, so outer points stay at least spacing clear of the carved core.
point_carved_by_later_layers :: proc(
	spec: FormationParams,
	layer_index: int,
	point: sdl.FPoint,
	spacing: f32,
) -> bool {
	for later in layer_index + 1 ..< spec.layer_count {
		if point_in_bounds(point, spec.layers[later].bounds, spacing) do return true
	}
	return false
}

// Capacity of one layer at MAX_ENEMIES, dropping points inside a later
// (inner) layer's bounds inflated by min_spacing, so frame points stay clear
// of the carved core. Layer 0 uses `bounds`; later layers use their own.
probe_layer_capacity :: proc(
	bounds: FormationBounds,
	min_spacing: f32,
	spec: FormationParams,
	layer_index: int,
	scratch: ^[MAX_ENEMIES]sdl.FPoint,
) -> int {
	if layer_index < 0 || layer_index >= spec.layer_count do return 0
	sub := BasicGenerationParams {
		bounds      = bounds,
		min_spacing = min_spacing,
		count       = MAX_ENEMIES,
		positions   = scratch,
	}
	if layer_index > 0 {
		sub.bounds = spec.layers[layer_index].bounds
	}
	result := generate_layer(&sub, spec.layers[layer_index].params)
	kept := 0
	for i in 0 ..< result.placed {
		if !point_carved_by_later_layers(spec, layer_index, scratch[i], min_spacing) {
			kept += 1
		}
	}
	return kept
}

// Split `total` across layers proportional to capacity with largest remainder,
// reserving one slot per layer that can seat anything (in layer order) so an
// inner layer is never empty when the wave can feed it. Shares never exceed
// capacity and sum to min(total, total_capacity).
split_layer_counts :: proc(
	total: int,
	capacities: [MAX_FORMATION_LAYERS]int,
	layer_count, total_capacity: int,
) -> (shares: [MAX_FORMATION_LAYERS]int) {
	if total_capacity <= 0 || total <= 0 do return
	target := min(total, total_capacity)

	reserved := 0
	for i in 0 ..< layer_count {
		if capacities[i] > 0 && reserved < target {
			shares[i] = 1
			reserved += 1
		}
	}
	remaining := target - reserved
	if remaining <= 0 do return

	remainders: [MAX_FORMATION_LAYERS]int
	assigned := 0
	for i in 0 ..< layer_count {
		if capacities[i] <= 0 do continue
		exact := remaining * capacities[i]
		add := min(exact / total_capacity, capacities[i] - shares[i])
		shares[i] += add
		remainders[i] = exact % total_capacity
		assigned += add
	}
	for assigned < remaining {
		best := -1
		for i in 0 ..< layer_count {
			if shares[i] >= capacities[i] do continue
			if best == -1 || remainders[i] > remainders[best] do best = i
		}
		if best == -1 do break
		shares[best] += 1
		remainders[best] = -1
		assigned += 1
	}
	return
}

// ---- Update ----

// ---- Helper ----
level_to_params :: proc(level: int) -> WaveParams {
	// Blocks count to 5
	level_in_block := (level - 1) % 5 + 1
	block_number := (level - 1) / 5

	wp := WaveParams {
		enemy_budget = 3 + (level * 2),
		species_unlocked = (level - 1) / 5 + 1,
		max_simult_divers = 1,
		spawn_delay = 0.3,
		path_type = .Line_Ish,
		diver_selection_rule = .First_Found,
		level = level,
	}
	wp.speed_scalar = 1.0 + f32(block_number) * 0.2 + f32(level_in_block) * 0.1
	return wp
}

generate_entry_path :: proc(
	path_type: PathType,
	start: sdl.FPoint,
	destination: sdl.FPoint,
) -> EntryPathData {
	path := EntryPathData {
		num_segments = 0,
		path_type    = path_type,
	}
	switch path_type {
	case .Arc:
		path.control_points[0] = start
		path.control_points[3] = destination

		dx := destination.x - start.x
		dy := destination.y - start.y

		path.control_points[1].x = start.x + dx * (1.0 / 3.0)
		path.control_points[1].y = start.y + dy * (1.0 / 3.0)

		path.control_points[2].x = start.x + dx * (2.0 / 3.0)
		path.control_points[2].y = start.y + dy * (2.0 / 3.0)

		offset :=
			f32(SCREEN_WIDTH) * 0.12 if start.x > f32(SCREEN_WIDTH) / 2.0 else f32(SCREEN_WIDTH) * -0.12

		path.control_points[1].x += offset
		path.control_points[2].x += offset

		path.num_segments = 1
	case .Line_Ish:
		path.control_points[0] = start
		path.control_points[3] = destination

		dx := destination.x - start.x
		dy := destination.y - start.y

		path.control_points[1].x = start.x + dx * (1.0 / 3.0)
		path.control_points[1].y = start.y + dy * (1.0 / 3.0)

		path.control_points[2].x = start.x + dx * (2.0 / 3.0)
		path.control_points[2].y = start.y + dy * (2.0 / 3.0)

		offset :=
			f32(SCREEN_WIDTH) * 0.04 if start.x > f32(SCREEN_WIDTH) / 2.0 else f32(SCREEN_WIDTH) * -0.04

		path.control_points[1].x += offset
		path.control_points[2].x += offset

		path.num_segments = 1

	case .Tight_Hook:
		path.control_points[0] = start
		path.control_points[3] = destination

		dx := destination.x - start.x
		dy := destination.y - start.y

		length := math.sqrt(dx * dx + dy * dy)

		ndx := dx / length
		ndy := dy / length

		perp_x := -ndy
		perp_y := ndx

		if (destination.x > f32(SCREEN_WIDTH) / 2.0) == (perp_x > 0) {
			// TODO Watch to see how the bacteria curls, flip condition if needed
			perp_x = -perp_x
			perp_y = -perp_y
		}

		hook_strength := f32(SCREEN_WIDTH) * 0.15 // TODO Fine tune strength
		approach := f32(0.5)

		path.control_points[1].x = start.x + dx * approach
		path.control_points[1].y = start.y + dy * approach

		path.control_points[2].x = destination.x + perp_x * hook_strength
		path.control_points[2].y = destination.y + perp_y * hook_strength

		path.num_segments = 1

	case .Wide_Sweep:
		path.control_points[0] = start
		path.control_points[3] = destination

		dx := destination.x - start.x
		dy := destination.y - start.y
		length := math.sqrt(dx * dx + dy * dy)

		ndx := dx / length
		ndy := dy / length

		perp_x := -ndy
		perp_y := ndx

		if (destination.x > f32(SCREEN_WIDTH) / 2.0) != (perp_x > 0) {
			// TODO Watch to see how the bacteria curls, flip condition if needed
			perp_x = -perp_x
			perp_y = -perp_y
		}

		sweep_width := f32(SCREEN_WIDTH) * 0.3 // TODO Fine tune: bigger number bigger arc

		path.control_points[1].x = start.x + dx * (1.0 / 3.0) + perp_x * sweep_width
		path.control_points[1].y = start.y + dy * (1.0 / 3.0) + perp_y * sweep_width

		path.control_points[2].x = start.x + dx * (2.0 / 3.0) + perp_x * sweep_width
		path.control_points[2].y = start.y + dy * (2.0 / 3.0) + perp_y * sweep_width

		path.num_segments = 1

	case .Loop_De_Loop:
	}
	return path
}

compute_line_layout :: proc(
	bounds: FormationBounds,
	params: LineParams,
	min_spacing: f32,
) -> LineLayout {
	line_layout: LineLayout

	width_cap := int(bounds.width / min_spacing) - 1
	if width_cap < 1 {
		width_cap = 1
	}
	if params.max_per_row > 0 && params.max_per_row < width_cap {
		width_cap = params.max_per_row
	}
	line_layout.cols = width_cap

	row_spacing := min_spacing * params.row_spacing_fraction
	line_layout.rows = int(bounds.height / row_spacing) - 1
	if line_layout.rows < 1 {
		line_layout.rows = 1
	}
	line_layout.max_count = line_layout.rows * line_layout.cols

	return line_layout
}

line_generate :: proc(base: ^BasicGenerationParams, params: LineParams) -> FormationResult {
	line_layout := compute_line_layout(base.bounds, params, base.min_spacing)
	if params.stagger {
		// Stagger only reads across rows, so aim for two rows when the count allows.
		line_layout.cols = clamp((base.count + 1) / 2, 1, line_layout.cols)
		line_layout.max_count = line_layout.rows * line_layout.cols
	}
	placed := min(base.count, line_layout.max_count)
	remaining := base.count - placed

	rows_used := (placed + line_layout.cols - 1) / line_layout.cols
	full_rows := placed / line_layout.cols
	remainder := placed % line_layout.cols

	v_step := base.bounds.height / f32(rows_used + 1)

	for i in 0 ..< placed {
		row := i / line_layout.cols
		col := i % line_layout.cols

		cols_in_row := line_layout.cols
		if row == full_rows && remainder > 0 {
			cols_in_row = remainder
		}

		h_step := base.bounds.width / f32(cols_in_row + 1)
		x := base.bounds.x + f32(col + 1) * h_step
		if params.stagger && row % 2 == 1 {
			x -= h_step / 2
		}
		base.positions[i].x = x
		base.positions[i].y = base.bounds.y + f32(row + 1) * v_step
	}

	result := FormationResult {
		placed    = placed,
		remaining = remaining,
	}
	return result
}

ARC_SAMPLE_COUNT :: 256

// General arc: center, elliptical radii, and an angle sweep. Points are
// resampled at equal arc length so the ends do not bunch up, then capped by
// the spacing and the pool size.
arc_generate :: proc(
	base: ^BasicGenerationParams,
	center: sdl.FPoint,
	rx, ry, start_angle, end_angle: f32,
	closed: bool,
) -> FormationResult {
	span := end_angle - start_angle
	samples: [ARC_SAMPLE_COUNT + 1]f32

	prev := sdl.FPoint {
		center.x + rx * math.cos(start_angle),
		center.y - ry * math.sin(start_angle),
	}
	for i in 1 ..= ARC_SAMPLE_COUNT {
		t := start_angle + f32(i) / f32(ARC_SAMPLE_COUNT) * span
		cur := sdl.FPoint {
			center.x + rx * math.cos(t),
			center.y - ry * math.sin(t),
		}
		dx := cur.x - prev.x
		dy := cur.y - prev.y
		samples[i] = samples[i - 1] + math.sqrt(dx * dx + dy * dy)
		prev = cur
	}

	length := samples[ARC_SAMPLE_COUNT]
	capacity := int(length / base.min_spacing)
	if !closed do capacity += 1
	capacity = max(capacity, 1)
	placed := min(base.count, capacity, MAX_ENEMIES)
	remaining := base.count - placed

	segment := 1
	for i in 0 ..< placed {
		divisor := max(placed - 1, 1)
		if closed do divisor = placed
		target := length * f32(i) / f32(divisor)
		for segment < ARC_SAMPLE_COUNT && samples[segment] < target {
			segment += 1
		}
		lo := samples[segment - 1]
		hi := samples[segment]
		frac: f32
		if hi > lo {
			frac = (target - lo) / (hi - lo)
		}
		t := start_angle + span * (f32(segment - 1) + frac) / f32(ARC_SAMPLE_COUNT)
		base.positions[i] = {
			center.x + rx * math.cos(t),
			center.y - ry * math.sin(t),
		}
	}

	return FormationResult{placed = placed, remaining = remaining}
}

// Concentric closed ellipses, outer first, until the count is placed or a ring
// cannot seat a point. Rings are one min_spacing apart. Multi-ring is kept even
// when the outer ring alone seats the wave: region bounds are expected to
// shrink with multi-region work, and then the inner rings carry the count.
circle_generate :: proc(base: ^BasicGenerationParams, radius_fraction: f32) -> FormationResult {
	rx := base.bounds.width / 2 * radius_fraction
	ry := base.bounds.height / 2 * radius_fraction
	center := sdl.FPoint {
		x = base.bounds.x + base.bounds.width / 2,
		y = base.bounds.y + base.bounds.height / 2,
	}

	ring_positions: [MAX_ENEMIES]sdl.FPoint
	placed := 0
	for rx > 0 && ry > 0 && placed < base.count && placed < MAX_ENEMIES {
		ring := BasicGenerationParams {
			bounds      = base.bounds,
			min_spacing = base.min_spacing,
			count       = base.count - placed,
			positions   = &ring_positions,
		}
		result := arc_generate(&ring, center, rx, ry, 0, 2 * math.PI, true)
		for i in 0 ..< result.placed {
			base.positions[placed + i] = ring_positions[i]
		}
		placed += result.placed
		rx -= base.min_spacing
		ry -= base.min_spacing
	}

	return FormationResult{placed = placed, remaining = base.count - placed}
}

// Uniform lattice: one column count for every row, with a partial last row
// centred. Columns come from the actual count, not the spacing capacity.
grid_generate :: proc(base: ^BasicGenerationParams, params: GridParams) -> FormationResult {
	layout := compute_line_layout(
		base.bounds,
		LineParams{max_per_row = -1, row_spacing_fraction = params.row_spacing_fraction},
		base.min_spacing,
	)
	placed := min(base.count, layout.max_count, MAX_ENEMIES)
	remaining := base.count - placed
	if placed == 0 do return FormationResult{placed = 0, remaining = remaining}

	// Aspect-aware: aim for cells shaped like the band, then respect the rows
	// the band height can hold.
	cols := int(math.ceil(math.sqrt(f32(placed) * base.bounds.width / base.bounds.height)))
	rows := (placed + cols - 1) / cols
	if rows > layout.rows {
		cols = (placed + layout.rows - 1) / layout.rows
		rows = (placed + cols - 1) / cols
	}
	cols = clamp(cols, 1, placed)
	h_step := base.bounds.width / f32(cols + 1)
	v_step := base.bounds.height / f32(rows + 1)

	for i in 0 ..< placed {
		row := i / cols
		col := i % cols
		row_cols := min(cols, placed - row * cols)
		row_width := f32(row_cols - 1) * h_step
		start_x := base.bounds.x + (base.bounds.width - row_width) / 2
		base.positions[i] = {
			start_x + f32(col) * h_step,
			base.bounds.y + f32(row + 1) * v_step,
		}
	}

	return FormationResult{placed = placed, remaining = remaining}
}

// Single sine curve across the bounds, left to right.
sine_generate :: proc(base: ^BasicGenerationParams, params: SineParams) -> FormationResult {
	capacity := int(base.bounds.width / base.min_spacing) + 1
	placed := min(base.count, capacity, MAX_ENEMIES)
	remaining := base.count - placed

	amplitude := base.bounds.height / 2 * params.amplitude_fraction
	center_y := base.bounds.y + base.bounds.height / 2

	for i in 0 ..< placed {
		t := f32(i) / f32(max(placed - 1, 1))
		base.positions[i] = {
			base.bounds.x + t * base.bounds.width,
			center_y - amplitude * math.sin(t * params.frequency * 2 * math.PI),
		}
	}

	return FormationResult{placed = placed, remaining = remaining}
}

// V wedge: apex at bottom-center, arms to the top corners. Rings are nested V
// outlines, outer first, one min_spacing apart perpendicular to the arms.
v_generate :: proc(base: ^BasicGenerationParams) -> FormationResult {
	apex := sdl.FPoint {
		x = base.bounds.x + base.bounds.width / 2,
		y = base.bounds.y + base.bounds.height,
	}
	half_width := base.bounds.width / 2
	arm_length := math.sqrt(half_width * half_width + base.bounds.height * base.bounds.height)
	if arm_length <= 0 || base.bounds.height <= 0 {
		return FormationResult{placed = 0, remaining = base.count}
	}
	sin_half := half_width / arm_length
	// Vertical apex rise that puts adjacent arm lines min_spacing apart.
	ring_step := base.min_spacing / sin_half

	placed := 0
	ring := 0
	for placed < base.count && placed < MAX_ENEMIES {
		ring_apex_y := apex.y - f32(ring) * ring_step
		if ring_apex_y <= base.bounds.y do break
		// Length of this ring's arm before it leaves the band.
		arm := (ring_apex_y - base.bounds.y) * arm_length / base.bounds.height
		if arm < base.min_spacing do break

		ring_capacity := 1 + 2 * int(arm / base.min_spacing)
		ring_count := min(base.count - placed, ring_capacity)
		// Spread the ring's points over the arm when it is not full, and keep
		// the two arms at least min_spacing apart at equal distance.
		step := max(base.min_spacing, arm / f32(max(ring_count / 2, 1)))
		step = max(step, base.min_spacing / (2 * sin_half))
		step = min(step, arm)

		for i in 0 ..< ring_count {
			if i == 0 {
				base.positions[placed] = {apex.x, ring_apex_y}
			} else {
				k := f32((i - 1) / 2 + 1) * step / arm_length
				dir := f32(-1) if (i - 1) % 2 == 0 else f32(1)
				base.positions[placed] = {
					apex.x + dir * half_width * k,
					ring_apex_y - base.bounds.height * k,
				}
			}
			placed += 1
		}
		ring += 1
	}

	return FormationResult{placed = placed, remaining = base.count - placed}
}

compute_formation_bounds :: proc(
	wp: ^WaveParams,
) -> (
	region_size: [MAX_REGIONS]FormationBounds,
	region_count: int,
) {
	band_heights := BAND_HEIGHT_PERMILLE
	region_size[0] = FormationBounds {
		x      = f32(SCREEN_WIDTH) * 0.1,
		y      = f32(SCREEN_HEIGHT) * 0.05,
		width  = f32(SCREEN_WIDTH) * 0.8,
		height = f32(SCREEN_HEIGHT) * f32(band_heights[min((wp.level - 1) / 5, 4)]) / 1000,
	}
	region_count = 1
	return region_size, region_count
}

// Cut the band into up to (level - 1) / 5 + 1 non-overlapping regions with a
// seeded BSP. Splits prefer the longer side, may carve a sliver, and are
// refused when either child cannot seat MIN_REGION_ENEMIES in a line.
// `regions` comes back sorted top-to-bottom, then left-to-right.
compute_regions :: proc(
	level: int,
	band: FormationBounds,
	spacing: f32,
	rng: runtime.Random_Generator,
) -> (
	regions: [MAX_REGIONS]FormationBounds,
	count: int,
) {
	target := clamp((level - 1) / 5 + 1, 1, MAX_REGIONS)
	regions[0] = band
	count = 1
	gap := spacing * REGION_GAP_FRACTION

	for count < target {
		total_area := 0
		for i in 0 ..< count do total_area += int(regions[i].width * regions[i].height)
		if total_area <= 0 do break
		roll := rand.int_range(0, total_area, rng)
		chosen := 0
		acc := 0
		for i in 0 ..< count {
			acc += int(regions[i].width * regions[i].height)
			if roll < acc {
				chosen = i
				break
			}
		}

		split := false
		for attempt in 0 ..< count {
			i := (chosen + attempt) % count
			if split_region(&regions[i], &regions[count], spacing, gap, rng) {
				count += 1
				split = true
				break
			}
		}
		if !split do break
	}

	// Stable order: top to bottom, then left to right.
	for i in 1 ..< count {
		v := regions[i]
		j := i - 1
		for j >= 0 && (regions[j].y > v.y || (regions[j].y == v.y && regions[j].x > v.x)) {
			regions[j + 1] = regions[j]
			j -= 1
		}
		regions[j + 1] = v
	}

	fmt.printfln("[regions] level=%v count=%v target=%v", level, count, target)
	for i in 0 ..< count {
		fmt.printfln(
			"[region %v] x=%.1f y=%.1f w=%.1f h=%.1f",
			i,
			regions[i].x,
			regions[i].y,
			regions[i].width,
			regions[i].height,
		)
	}
	if count < target do fmt.printfln("[regions] stopped early: no region can split")

	return
}

// Split `into` along one axis, writing the second child to `extra`. Returns
// false and changes nothing when neither axis can produce two valid children.
split_region :: proc(
	into: ^FormationBounds,
	extra: ^FormationBounds,
	spacing, gap: f32,
	rng: runtime.Random_Generator,
) -> bool {
	long_is_x := into.width >= into.height
	axis_x := long_is_x
	if rand.int_range(0, 1000, rng) >= REGION_AXIS_LONG_PERMILLE do axis_x = !long_is_x

	for attempt in 0 ..< 2 {
		ax := axis_x if attempt == 0 else !axis_x
		if split_region_axis(into, extra, ax, spacing, gap, rng) do return true
	}
	return false
}

split_region_axis :: proc(
	into: ^FormationBounds,
	extra: ^FormationBounds,
	axis_x: bool,
	spacing, gap: f32,
	rng: runtime.Random_Generator,
) -> bool {
	length := into.width if axis_x else into.height
	if length <= gap do return false

	ratio := f32(rand.int_range(REGION_RATIO_MIN_PERMILLE, REGION_RATIO_MAX_PERMILLE + 1, rng)) /
		1000
	if rand.int_range(0, 1000, rng) < REGION_SLIVER_PERMILLE {
		sliver := f32(
			rand.int_range(REGION_SLIVER_MIN_PERMILLE, REGION_SLIVER_MAX_PERMILLE + 1, rng),
		) / 1000
		if rand.int_range(0, 2, rng) == 0 {
			ratio = sliver
		} else {
			ratio = 1 - sliver
		}
	}

	a_len := length * ratio - gap / 2
	b_len := length * (1 - ratio) - gap / 2
	if a_len <= 0 || b_len <= 0 do return false

	// Clamp the ratio so both children keep at least one spacing on this axis.
	min_ratio := (spacing + gap / 2) / length
	if min_ratio >= 1 - min_ratio do return false
	ratio = clamp(ratio, min_ratio, 1 - min_ratio)
	a_len = length * ratio - gap / 2
	b_len = length * (1 - ratio) - gap / 2

	a := into^
	b := into^
	if axis_x {
		a.width = a_len
		b.x = into.x + length * ratio + gap / 2
		b.width = b_len
	} else {
		a.height = a_len
		b.y = into.y + length * ratio + gap / 2
		b.height = b_len
	}

	if !region_can_seat(a, spacing) || !region_can_seat(b, spacing) do return false

	into^ = a
	extra^ = b
	return true
}

region_can_seat :: proc(bounds: FormationBounds, spacing: f32) -> bool {
	// A sprite needs its own spacing in both directions; the line layout alone
	// floors rows and columns at one and would accept a hairline strip.
	if bounds.width < spacing || bounds.height < spacing do return false
	layout := compute_line_layout(
		bounds,
		LineParams{max_per_row = -1, row_spacing_fraction = 1.0},
		spacing,
	)
	return layout.max_count >= MIN_REGION_ENEMIES
}

select_first_found :: proc(wave: ^Wave, bacteria: ^Bacteria) -> int {
	for i in 0 ..< MAX_ENEMIES {
		if !bacteria.hot[i].active do continue
		if bacteria.cold[i].wave_index != wave.index do continue
		if bacteria.cold[i].bacteria_state == .Holding && abs(bacteria.hot[i].angle) <= DIVER_SETTLED_DEGREES {
			return i
		}
	}
	return -1
}

select_edges_first :: proc(wave: ^Wave, bacteria: ^Bacteria) -> int {
	return select_first_found(wave, bacteria)
	// TODO real selecting edge logic
}

select_random_diver :: proc(wave: ^Wave, bacteria: ^Bacteria) -> int {
	// divers_count := 0
	//potental_divers: [dynamic]int
	return select_first_found(wave, bacteria)
	// TODO real selecting random logic
}

select_diver :: proc(wave: ^Wave, bacteria: ^Bacteria) -> int {
	switch wave.diver_selection_rule {
	case .First_Found:
		return select_first_found(wave, bacteria)
	case .Edges:
		return select_edges_first(wave, bacteria)
	case .Random:
		return select_random_diver(wave, bacteria)
	}
	return -1
}

derive_seed :: proc(parent_seed: u64, category: SeedCategory, number: int) -> u64 {
	packing := (u64(category) << 32) ~ u64(number)
	u8array := mem.any_to_bytes(packing)
	return hash.murmur64a(u8array, parent_seed)
}
