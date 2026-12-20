package main

import "core:fmt"
import "core:strings"
import sdl "vendor:sdl2"

// ---- TYPES ----

Debug :: struct {
	debug_enabled:              bool,
	show_stats:                 bool,
	show_entities:              bool,
	show_player:                bool,
	fps:                        f32,
	frame_time:                 f32,
	fps_timer:                  f32,
	fps_frames:                 int,
	frame_count:                u64,
	//
	//threshold permille debug info
	//
	threshold_permille_texture: ^sdl.Texture,
	prev_threshold_permille:    int,
	threshold_permille_rect:    sdl.Rect,
	//
	// fps debug info
	//
	fps_texture:                ^sdl.Texture,
	prev_fps:                   f32,
	fps_rect:                   sdl.Rect,
	//
	// game state debug info
	//
	game_state_texture:         ^sdl.Texture,
	prev_game_state:            GameState,
	game_state_rect:            sdl.Rect,
	//
	// wave debug info
	//
	wave_count_texture:         ^sdl.Texture,
	prev_wave_count:            int,
	wave_count_rect:            sdl.Rect,
}

// ---- INIT ----
debug_init :: proc(debug: ^Debug) {
}

// ---- UPDATE ----
debug_update :: proc(debug: ^Debug, delta_time: f32) {
	debug.fps_frames += 1
	debug.fps_timer += delta_time

	if debug.fps_timer >= 1.0 {
		debug.fps = f32(debug.fps_frames) / debug.fps_timer
		debug.fps_frames = 0
		debug.fps_timer = 0.0
	}
}

// ---- RENDER ----
// Small square diagnostic panel; tune the size here.
DEBUG_PANEL_SIZE :: SCREEN_WIDTH / 3
DEBUG_PANEL_MARGIN :: 8
DEBUG_PANEL_PADDING :: 6

debug_render :: proc(debug: ^Debug, assets: ^Assets, world: ^World, renderer: ^sdl.Renderer) {
	if !debug.debug_enabled do return

	// Draw debug background: a square in the bottom-right corner.
	sdl.SetRenderDrawBlendMode(renderer, .BLEND)
	sdl.SetRenderDrawColor(renderer, 10, 10, 10, 220)
	panel := sdl.Rect {
		x = SCREEN_WIDTH - DEBUG_PANEL_SIZE - DEBUG_PANEL_MARGIN,
		y = SCREEN_HEIGHT - DEBUG_PANEL_SIZE - DEBUG_PANEL_MARGIN,
		w = DEBUG_PANEL_SIZE,
		h = DEBUG_PANEL_SIZE,
	}
	sdl.RenderFillRect(renderer, &panel)
	text_x := panel.x + DEBUG_PANEL_PADDING
	text_y := panel.y + DEBUG_PANEL_PADDING

	// Draw FPS
	if debug.prev_fps != debug.fps || debug.fps_texture == nil {
		fps_text := strings.clone_to_cstring(
			fmt.aprintf("FPS: %.1f", debug.fps, allocator = context.temp_allocator),
		)
		update_text(
			renderer,
			assets.debug_font,
			fps_text,
			&debug.fps_texture,
			&debug.fps_rect,
			text_x,
			text_y,
		)
		debug.prev_fps = debug.fps
	}
	sdl.RenderCopy(renderer, debug.fps_texture, nil, &debug.fps_rect)

	// Draw game state
	if debug.prev_game_state != world.state || debug.game_state_texture == nil {
		game_state_text := strings.clone_to_cstring(
			fmt.aprintf("State: %v", world.state, allocator = context.temp_allocator),
		)
		update_text(
			renderer,
			assets.debug_font,
			game_state_text,
			&debug.game_state_texture,
			&debug.game_state_rect,
			text_x,
			text_y + debug.fps_rect.h,
		)
		debug.prev_game_state = world.state
	}
	sdl.RenderCopy(renderer, debug.game_state_texture, nil, &debug.game_state_rect)

	// draw wave count
	if debug.prev_wave_count != world.level.wave_count || debug.wave_count_texture == nil {
		wave_count_text := strings.clone_to_cstring(
			fmt.aprintf(
				"Wave Count: %d",
				world.level.wave_count,
				allocator = context.temp_allocator,
			),
		)
		update_text(
			renderer,
			assets.debug_font,
			wave_count_text,
			&debug.wave_count_texture,
			&debug.wave_count_rect,
			text_x,
			text_y + debug.fps_rect.h + debug.game_state_rect.h,
		)
		debug.prev_wave_count = world.level.wave_count
	}
	sdl.RenderCopy(renderer, debug.wave_count_texture, nil, &debug.wave_count_rect)

	// Draw Threshold
	current := min(world.level.wave_index, world.level.wave_count - 1)

	if debug.prev_threshold_permille != world.level.wave[current].threshold_permille ||
	   debug.threshold_permille_texture == nil {
		threshold_permille_text := strings.clone_to_cstring(
			fmt.aprintf(
				"Threshold: %d",
				world.level.wave[current].threshold_permille,
				allocator = context.temp_allocator,
			),
		)
		update_text(
			renderer,
			assets.debug_font,
			threshold_permille_text,
			&debug.threshold_permille_texture,
			&debug.threshold_permille_rect,
			text_x,
			text_y + debug.fps_rect.h + debug.game_state_rect.h + debug.wave_count_rect.h,
		)
		debug.prev_threshold_permille = world.level.wave[current].threshold_permille
	}
	sdl.RenderCopy(renderer, debug.threshold_permille_texture, nil, &debug.threshold_permille_rect)
}

// ---- REGION OVERLAY ----

REGION_TINT_ALPHA :: 60 // light enough to read the playfield through it

// One hue per region so neighbours read apart; wraps past MAX_REGIONS.
REGION_TINT :: [MAX_REGIONS][3]u8 {
	{232, 59, 59},   // red
	{59, 130, 232},  // blue
	{60, 200, 90},   // green
	{232, 180, 59},  // amber
	{180, 59, 232},  // purple
	{59, 214, 214},  // cyan
	{232, 120, 59},  // orange
	{160, 232, 59},  // lime
	{232, 59, 160},  // pink
	{140, 140, 140}, // grey
}

// Tints each active region under the entities. Debug-only; the debug UI will
// own a toggle for it (Phase 4A).
debug_render_regions :: proc(level: ^Level, renderer: ^sdl.Renderer) {
	tints := REGION_TINT // constants cannot be indexed at runtime
	sdl.SetRenderDrawBlendMode(renderer, .BLEND)
	for r in 0 ..< level.region_count {
		tint := tints[r]
		sdl.SetRenderDrawColor(renderer, tint[0], tint[1], tint[2], REGION_TINT_ALPHA)
		rect := sdl.Rect {
			x = i32(level.regions[r].x),
			y = i32(level.regions[r].y),
			w = i32(level.regions[r].width),
			h = i32(level.regions[r].height),
		}
		sdl.RenderFillRect(renderer, &rect)
	}
}
