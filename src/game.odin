package main

import "core:fmt"
import "core:math"
import "core:os"
import "core:strings"
import "core:time"
import sdl "vendor:sdl2"
import sdl_image "vendor:sdl2/image"
import ttf "vendor:sdl2/ttf"

// ---- Consants ----

SDL_FLAGS :: sdl.INIT_EVERYTHING
WINDOW_TITLE :: "ABX!"
WINDOW_FLAGS :: sdl.WINDOW_SHOWN
BASE_RENDERER_FLAGS :: sdl.RENDERER_ACCELERATED

SCREEN_WIDTH :: 640
SCREEN_HEIGHT :: 360
WINDOW_WIDTH :: 1280
WINDOW_HEIGHT :: 720

TICK_RATE :: 60
MAX_TICKS_PER_FRAME :: 5

WEAPON_COUNT :: 50
MAX_BULLETS :: 50
MAX_ENEMIES :: 50
WAVE_ENEMY_FLOOR :: 5
ASSUMED_MIN_ENEMIES_PER_WAVE :: 5
MAX_WAVES :: 10
WAVE_ACTIVE_AHEAD :: 1
MAX_REGIONS :: 10

LEVEL_TRANSITION_TICKS :: 5 * TICK_RATE // TEMP UNTIL SKILL TREE

BASE_PLAYER_SPEED :: 300.0 // reference speed for bob/sway rate
IDLE_BOB_AMPLITUDE :: 2.0  // pixels
IDLE_BOB_PERIOD :: 2.5     // seconds per full bob
IDLE_SWAY_AMPLITUDE :: 1.0 // pixels
IDLE_SWAY_PERIOD :: 3.7    // seconds; deliberately out of step with the bob

SHIP_FRAME_WIDTH :: 32
SHIP_FRAME_HEIGHT :: 53
SHIP_FRAME_COUNT :: 8
THRUST_CYCLES_PER_BOB :: 1

BOOST_LEFT_START :: 8
BOOST_RIGHT_START :: 12
BOOST_FRAME_COUNT :: 4
BOOST_FRAME_MS :: 80

MAX_EMBERS :: 48
EMBER_LONG_INTERVAL :: 1.0 / 45.0  // spawn interval for the long (red) thruster
EMBER_SHORT_INTERVAL :: 1.0 / 15.0 // short thruster sheds at a third of the rate
EMBER_IDLE_INTERVAL :: 1.0 / 10.0  // per-nozzle idle ember rate (no baked idle flame)

// ---- Types ----

Game :: struct {
	window:   ^sdl.Window,
	renderer: ^sdl.Renderer,
	assets:   Assets,
	world:    World,
	debug:    Debug,
	config:   Config,
}

World :: struct {
	player:        Player,
	bullets:       Bullets,
	embers:        Embers,
	level:         Level,
	state:         GameState,
	master_seed:   u64,
	return_roster: ReturnRoster,
	transition:    LevelTransition,
}

LevelTransition :: struct {
	elapsed, duration: int,
}

Assets :: struct {
	ships:      [WeaponType]^sdl.Texture,
	bullets:    [WeaponType]^sdl.Texture,
	bacteria:   [BacteriaSpecies]^sdl.Texture,
	debug_font: ^ttf.Font,
}

FramePacer :: struct {
	base_ms:  u64,
	frames:   u64,
	last_fps: int,
}

GameState :: enum {
	Menu,
	Playing,
	Level_Transition,
	Paused,
	Game_Over,
}

// ---- Init ----

initialize_sdl :: proc(g: ^Game) -> bool {
	if sdl.Init(SDL_FLAGS) != 0 {
		// fmt.eprintfln("Error initializing SDL2: %s", sdl.GetError())
		return false
	}
	if ttf.Init() != 0 {
		return false
	}
	g.window = sdl.CreateWindow(
		WINDOW_TITLE,
		sdl.WINDOWPOS_CENTERED,
		sdl.WINDOWPOS_CENTERED,
		WINDOW_WIDTH,
		WINDOW_HEIGHT,
		WINDOW_FLAGS,
	)
	if g.window == nil {
		// fmt.eprintfln("Error creating window: %s", sdl.GetError())
		return false
	}
	sdl.SetHint(sdl.HINT_RENDER_SCALE_QUALITY, "0")
	flags := BASE_RENDERER_FLAGS
	if len(g.config.capture_dir) > 0 {
		flags = sdl.RENDERER_SOFTWARE
	} else if g.config.vsync {
		flags |= sdl.RENDERER_PRESENTVSYNC
	}
	g.renderer = sdl.CreateRenderer(g.window, -1, flags)
	sdl.RenderSetLogicalSize(g.renderer, SCREEN_WIDTH, SCREEN_HEIGHT)
	if g.renderer == nil {
		// fmt.eprintfln("Error creating renderer: %s", sdl.GetError())
		return false
	}
	img_flags := sdl_image.INIT_PNG
	if (sdl_image.Init(img_flags) & img_flags) != img_flags {
		// fmt.eprintfln("SDL image initialization failted %s\n", sdl_image.GetError())
		return false
	}
	return true
}

game_init :: proc(game: ^Game) {
	now := time.now()
	if game.config.has_seed {
		game.world.master_seed = game.config.seed
	} else {
		game.world.master_seed = u64(time.time_to_unix_nano(now))
	}
	fmt.printfln("[seed] run=%v", game.world.master_seed)
	assets_init(&game.assets, game.renderer)
	world_init(game)
	debug_init(&game.debug)
}

world_init :: proc(game: ^Game) {
	game.world.return_roster = {}
	if game.config.debug {
		game.world.state = .Playing
	} else {
		game.world.state = .Menu
	}
	game.world.player = player_init(SCREEN_WIDTH, SCREEN_HEIGHT)
	game.world.level.overrides = WaveOverrides {
		waves         = game.config.waves,
		mode          = game.config.mode,
		seat          = game.config.seat,
		fakeout       = game.config.fakeout,
		lull          = game.config.lull,
		formation     = game.config.formation,
		formation_layers = game.config.formation_layers,
		formation_layer_count = game.config.formation_layer_count,
		formation_set = game.config.formation_set,
	}
	level_init(&game.world.level, game.world.master_seed, game.config.level)
	game.world.transition.duration = LEVEL_TRANSITION_TICKS
}

assets_init :: proc(asset: ^Assets, renderer: ^sdl.Renderer) {
	for kind in WeaponType {
		def := get_weapon_def(kind)
		asset.ships[kind] = image_texture_load(renderer, def.ship_texture_path)
		if asset.ships[kind] != nil {
			// fmt.println(kind, "Ship Loaded")
		}
		asset.bullets[kind] = image_texture_load(renderer, def.bullet_texture_path)
		if asset.bullets[kind] != nil {
			// fmt.println(kind, "Bullet Loaded")
		}
	}
	for bacteria in BacteriaSpecies {
		def := get_bacteria_def(bacteria)
		asset.bacteria[bacteria] = image_texture_load(renderer, def.texture_path)
		if asset.bacteria[bacteria] != nil {
			// fmt.println(bacteria, "Texture Loaded")
		}
	}
	debug_font_path := "assets/fonts/mono.ttf"
	asset.debug_font = ttf.OpenFont(
		strings.clone_to_cstring(debug_font_path, context.temp_allocator),
		16,
	)
	if asset.debug_font == nil do fmt.println("Debug Font not found")
}

// ---- Update ----

world_update :: proc(
	game: ^Game,
	keystate: [^]u8,
	ticks_this_frame: int,
	total_tick: u64,
	delta_time: f32,
) {
	switch game.world.state {
	case .Menu:
	case .Playing:
		tick_step := f32(ticks_this_frame) / f32(TICK_RATE)
		level := &game.world.level
		player_update(&game.world.player, keystate, delta_time)
		ember_update(&game.world.embers, &game.world.player, delta_time)
		if level.wave_count > 0 && level.wave[0].formation_complete {
			player_fire_bullet(&game.world.player, &game.world.bullets, keystate)
		}
		bullet_update(&game.world.bullets, delta_time)
		bacteria_update(&level.bacteria, delta_time, tick_step, game.world.player.x, game.world.player.y)
		collision_update(&game.world.bullets, level)
		if level.wave_index < level.wave_count {
			last_active := min(level.wave_index + WAVE_ACTIVE_AHEAD, level.wave_count - 1)
			for i in level.wave_index ..= last_active {
				if i > level.wave_index {
					prev := &level.wave[i - 1]
					follower := &level.wave[i]
					switch follower.handoff_mode {
					case .Fill:
						if !prev.spawn_finished || prev.spawn_count == 0 do continue
						free := wave_resolved(prev)
						if free * 1000 < follower.enemy_count * follower.seat_permille do continue
					case .Replace:
						continue
					}
				}
				w := &level.wave[i]

				wave_activate(level, i, &game.world.return_roster)
				wave_update(
					w,
					&level.bacteria,
					&game.world.return_roster,
					ticks_this_frame,
					total_tick,
				)
				wave_flee_update(w, &level.bacteria, &game.world.return_roster, total_tick)
				wave_dive_update(w, &level.bacteria, ticks_this_frame)
			}
			if wave_resolution_update(&game.world.level) {
				return_roster_tick(&game.world.return_roster)
			}
		}
		if level.level_end {
			game.world.state = .Level_Transition
			game.world.transition.elapsed = 0
			fmt.printfln("[level %v] transition start", game.world.level.level_number)
		}
	case .Level_Transition:
		game.world.transition.elapsed += ticks_this_frame
		if game.world.transition.elapsed >= game.world.transition.duration {
			done := game.world.level.level_number
			next_level := game.world.level.level_number + 1
			level_init(&game.world.level, game.world.master_seed, next_level)
			fmt.printfln("[level %v] transition end next=%v", done, next_level)
			game.world.bullets = {}
			game.world.state = .Playing
		}
	case .Paused:
	case .Game_Over:
	}
}

game_handle_events :: proc(game: ^Game, event: ^sdl.Event, running: ^bool) {
	for (sdl.PollEvent(event)) {
		#partial switch event.type {
		case .QUIT:
			running^ = false

		case .WINDOWEVENT:
			if event.window.event == .CLOSE do running^ = false

		case .KEYDOWN:
			#partial switch event.key.keysym.sym {
			case .ESCAPE:
				#partial switch game.world.state {
				case .Playing:
					game.world.state = .Paused
				case .Paused:
					game.world.state = .Playing
				}
			case .RETURN:
				#partial switch game.world.state {
				case .Menu:
					game.world.state = .Playing
				}
			case .K:
				running^ = false
			case .F8:
				debug_kill_current_wave(game, -1)
			case .F9:
				debug_kill_current_wave(game, 1)
			case .F3:
				game.debug.debug_enabled = !game.debug.debug_enabled
			}
		}
	}
}

// Debug-only wave kill: F8 kills the whole wave, F9 one member.
// Counts as destroyed so resolution and fill borrowing see it.
debug_kill_current_wave :: proc(game: ^Game, max_kill: int) {
	if !game.config.debug do return
	level := &game.world.level
	if level.wave_index >= level.wave_count do return
	wave := &level.wave[level.wave_index]
	killed := 0
	for i in 0 ..< MAX_ENEMIES {
		if max_kill >= 0 && killed >= max_kill do break
		hot := &level.bacteria.hot[i]
		cold := &level.bacteria.cold[i]
		if !hot.active || cold.wave_index != wave.index do continue
		hot.active = false
		cold.wave_index = OWNER_NONE
		wave.slot_alive[cold.formation_regions][cold.formation_slots] = false
		wave.destroyed_count += 1
		killed += 1
	}
	fmt.printfln("[debug] kill wave=%v killed=%v", wave.index, killed)
}

collision_update :: proc(bullet: ^Bullets, level: ^Level) {
	bacteria := &level.bacteria
	for i := bullet.count - 1; i >= 0; i -= 1 {
		for j in 0 ..< MAX_ENEMIES {
			hot := &bacteria.hot[j]
			cold := &bacteria.cold[j]
			weapon_def := get_weapon_def(bullet.weapon_type[i])
			if !hot.active do continue
			collision := check_collision(
				{hot.x, hot.y},
				hot.hb_width,
				hot.hb_height,
				{bullet.x[i], bullet.y[i]},
				bullet.width[i],
				bullet.height[i],
			)
			if collision {
				hot.health -= bacteria_dmg_after_buffs(cold, weapon_def.damage)
				if hot.health <= 0 {
					owner := cold.wave_index
					hot.active = false
					cold.wave_index = OWNER_NONE
					if owner >= 0 && owner < level.wave_count {
						level.wave[owner].slot_alive[cold.formation_regions][cold.formation_slots] = false
						level.wave[owner].destroyed_count += 1
						wave := level.wave[owner]
						fmt.printfln(
							"kill: wave=%v destroyed=%v/%v resolved=%v",
							wave.index,
							wave.destroyed_count,
							wave.spawn_count,
							wave_resolved(&wave),
						)
					} else {
						fmt.printfln(
							"kill: invalid ownder %v (wave_count %v)",
							owner,
							level.wave_count,
						)
					}
				}
				bullet_remove(bullet, i)
				break
			}
		}
	}
}

// ---- Helper ----
fps_limit :: proc(p: ^FramePacer, fps: int, vsync: bool) {
	if vsync || fps <= 0 {
		p.last_fps = 0
		return
	}
	if fps != p.last_fps {
		p.base_ms = u64(sdl.GetTicks())
		p.frames = 0
		p.last_fps = fps
	}
	p.frames += 1
	deadline := p.base_ms + (p.frames * 1000) / u64(fps)

	now := u64(sdl.GetTicks())
	if now < deadline {
		wait := deadline - now
		if wait >= 1 do sdl.Delay(u32(wait))
	} else {
		p.base_ms = now
		p.frames = 0
	}
}
image_texture_load :: proc(renderer: ^sdl.Renderer, path: string) -> ^sdl.Texture {
	if path == "" {
		// fmt.eprintfln("Texture load called NULL path\n")
		return nil
	}

	surface := sdl_image.Load(strings.clone_to_cstring(path, context.temp_allocator))
	if surface == nil {
		// fmt.eprintfln("Unable to load image: %s", sdl_image.GetError())
		return nil
	}

	defer sdl.FreeSurface(surface)

	texture := sdl.CreateTextureFromSurface(renderer, surface)
	if texture == nil {
		// fmt.eprintfln("Unable to create texture from surface: SDL Error: %s", sdl_image.GetError())
		return nil
	}
	return texture
}

update_text :: proc(
	renderer: ^sdl.Renderer,
	font: ^ttf.Font,
	text: cstring,
	texture: ^^sdl.Texture,
	rect: ^sdl.Rect,
	x, y: i32,
) {
	surface := ttf.RenderText_Blended(font, text, {255, 255, 255, 220})
	defer sdl.FreeSurface(surface)
	sdl.DestroyTexture(texture^)
	texture^ = sdl.CreateTextureFromSurface(renderer, surface)

	text_w: i32
	text_h: i32
	sdl.QueryTexture(texture^, nil, nil, &text_w, &text_h)

	rect^ = sdl.Rect {
		x = x,
		y = y,
		w = text_w,
		h = text_h,
	}
}

// ---- Math ----

bezier_calc :: proc(path_data: EntryPathData, t: f32) -> sdl.FPoint {
	result: sdl.FPoint

	one_minus_t := 1.0 - t
	omt_2 := one_minus_t * one_minus_t
	omt_3 := omt_2 * one_minus_t
	t2 := t * t
	t3 := t2 * t
	result.x =
		omt_3 * path_data.control_points[0].x +
		3 * omt_2 * t * path_data.control_points[1].x +
		3 * one_minus_t * t2 * path_data.control_points[2].x +
		t3 * path_data.control_points[3].x
	result.y =
		omt_3 * path_data.control_points[0].y +
		3 * omt_2 * t * path_data.control_points[1].y +
		3 * one_minus_t * t2 * path_data.control_points[2].y +
		t3 * path_data.control_points[3].y
	return result
}

calculate_bezier_angle :: proc(path_data: EntryPathData, t: f32) -> f32 {
	points := path_data.control_points
	result: sdl.FPoint
	u := 1.0 - t
	uu := u * u
	tt := t * t
	ut6 := 6.0 * u * t

	result.x =
		3.0 * uu * (points[1].x - points[0].x) +
		ut6 * (points[2].x - points[1].x) +
		3.0 * tt * (points[3].x - points[2].x)
	result.y =
		3.0 * uu * (points[1].y - points[0].y) +
		ut6 * (points[2].y - points[1].y) +
		3.0 * tt * (points[3].y - points[2].y)

	return math.atan2_f32(result.y, result.x) * (180.0 / math.PI) - 90.0
}

estimate_bezier_arc_length :: proc(path: EntryPathData, samples: int = 20) -> f32 {
	length := 0.0
	prev := bezier_calc(path, 0)
	for i in 1 ..= samples {
		t := f32(i) / f32(samples)
		pt := bezier_calc(path, t)
		dx := pt.x - prev.x
		dy := pt.y - prev.y
		length += math.sqrt_f64(f64(dx * dx + dy * dy))
		prev = pt
	}
	return f32(length)
}

check_collision :: proc(
	obj_1_points: sdl.FPoint,
	obj_1_width: int,
	obj_1_height: int,
	obj_2_points: sdl.FPoint,
	obj_2_width: int,
	obj_2_height: int,
) -> bool {
	if obj_1_points.x + f32(obj_1_width) <= obj_2_points.x ||
	   obj_2_points.x + f32(obj_2_width) <= obj_1_points.x {
		return false
	}
	if obj_1_points.y + f32(obj_1_height) <= obj_2_points.y ||
	   obj_2_points.y + f32(obj_2_height) <= obj_1_points.y {
		return false
	}
	return true
}

bacteria_dmg_after_buffs :: proc(cold: ^BacteriaCold, dmg: int) -> int {
	if cold.biofilm_hits < buff_total(cold, .Biofilm) {
		cold.biofilm_hits += 1
		return 0
	}
	return max(1, dmg - dmg * buff_total(cold, .Resistant) / 1000)
}

// ---- Render ----

render_state :: proc(game: ^Game, renderer: ^sdl.Renderer) {
	switch game.world.state {
	case .Menu:
		render_menu(game, renderer)
	case .Playing:
		render_world(&game.world, &game.assets, renderer, game.debug.debug_enabled)
	case .Level_Transition:
		render_world(&game.world, &game.assets, renderer, game.debug.debug_enabled)
		render_level_transition(game, renderer)
	case .Paused:
		render_world(&game.world, &game.assets, renderer, game.debug.debug_enabled)
	case .Game_Over:
		render_world(&game.world, &game.assets, renderer, game.debug.debug_enabled)
	}
}

render_world :: proc(
	world: ^World,
	assets: ^Assets,
	renderer: ^sdl.Renderer,
	show_regions: bool,
) {
	sdl.SetRenderDrawColor(renderer, 0, 0, 0, 255)
	sdl.RenderClear(renderer)

	if show_regions do debug_render_regions(&world.level, renderer)

	render_player(world, assets, renderer)
	render_embers(world, renderer)
	render_bullets(world, assets, renderer)
	render_bacteria(world, assets, renderer)
	render_fakeout_telegraph(world, renderer)
}

render_fakeout_telegraph :: proc(world: ^World, renderer: ^sdl.Renderer) {
	for i in 0 ..< world.level.wave_count {
		remaining := world.level.wave[i].telegraph_ticks
		if remaining <= 0 do continue

		blink := (remaining / 8) % 2
		alpha := u8(150 + 105 * blink)
		// Resurrect 64 red: #e83b3b
		sdl.SetRenderDrawBlendMode(renderer, .BLEND)
		sdl.SetRenderDrawColor(renderer, 232, 59, 59, alpha)

		thickness := i32(8)
		edges := [4]sdl.Rect {
			{0, 0, SCREEN_WIDTH, thickness},
			{0, SCREEN_HEIGHT - thickness, SCREEN_WIDTH, thickness},
			{0, 0, thickness, SCREEN_HEIGHT},
			{SCREEN_WIDTH - thickness, 0, thickness, SCREEN_HEIGHT},
		}
		for e in 0 ..< 4 {
			rect := edges[e]
			sdl.RenderFillRect(renderer, &rect)
		}
	}
}

render_menu :: proc(game: ^Game, renderer: ^sdl.Renderer) {
	sdl.SetRenderDrawColor(renderer, 0, 0, 0, 255)
	sdl.RenderClear(renderer)

	title_texture: ^sdl.Texture
	defer sdl.DestroyTexture(title_texture)
	title_rect: sdl.Rect
	title: cstring = "ABX!"
	update_text(renderer, game.assets.debug_font, title, &title_texture, &title_rect, 0, 140)
	title_rect.x = (SCREEN_WIDTH - title_rect.w) / 2
	sdl.RenderCopy(renderer, title_texture, nil, &title_rect)

	helper_texture: ^sdl.Texture
	defer sdl.DestroyTexture(helper_texture)
	helper_rect: sdl.Rect
	helper: cstring = "Press 'ENTER' to start"
	update_text(renderer, game.assets.debug_font, helper, &helper_texture, &helper_rect, 0, 280)
	helper_rect.x = (SCREEN_WIDTH - helper_rect.w) / 2
	sdl.RenderCopy(renderer, helper_texture, nil, &helper_rect)
}

render_level_transition :: proc(game: ^Game, renderer: ^sdl.Renderer) {
	t := clamp(f32(game.world.transition.elapsed) / f32(game.world.transition.duration), 0, 1)
	fade := min(t * 10.0, 1.0)
	alpha := u8(fade * 220)

	sdl.SetRenderDrawBlendMode(renderer, .BLEND)
	sdl.SetRenderDrawColor(renderer, 0, 0, 0, alpha)

	overlay := sdl.Rect {
		x = 0,
		y = 0,
		w = SCREEN_WIDTH,
		h = SCREEN_HEIGHT,
	}
	sdl.RenderFillRect(renderer, &overlay)

	title_texture: ^sdl.Texture
	defer sdl.DestroyTexture(title_texture)
	title_rect: sdl.Rect
	title := fmt.ctprintfln("Level %v Cleared", game.world.level.level_number)
	update_text(renderer, game.assets.debug_font, title, &title_texture, &title_rect, 0, 140)
	title_rect.x = (SCREEN_WIDTH - title_rect.w) / 2
	sdl.RenderCopy(renderer, title_texture, nil, &title_rect)

	helper_texture: ^sdl.Texture
	defer sdl.DestroyTexture(helper_texture)
	helper_rect: sdl.Rect
	helper := fmt.caprintfln("Wait for next level")
	update_text(renderer, game.assets.debug_font, helper, &helper_texture, &helper_rect, 0, 280)
	helper_rect.x = (SCREEN_WIDTH - helper_rect.w) / 2
	sdl.RenderCopy(renderer, helper_texture, nil, &helper_rect)
}

render_player :: proc(world: ^World, assets: ^Assets, renderer: ^sdl.Renderer) {
	if world.player.active {
		bob, sway: i32
		src: ^sdl.Rect
		frame_rect: sdl.Rect
		width := i32(world.player.width)
		height := i32(world.player.height)

		if world.player.current_ammo == .Balanced {
			bob_phase: f32
			sway, bob, bob_phase = player_idle_offset(&world.player)

			frame: int
			switch world.player.move_dir {
			case -1:
				frame = BOOST_LEFT_START + int(world.player.move_time * 1000) / BOOST_FRAME_MS % BOOST_FRAME_COUNT
			case 1:
				frame = BOOST_RIGHT_START + int(world.player.move_time * 1000) / BOOST_FRAME_MS % BOOST_FRAME_COUNT
			case:
				thrust_phase := bob_phase * THRUST_CYCLES_PER_BOB
				frame = int((math.sin(thrust_phase) + 1) * 0.5 * f32(SHIP_FRAME_COUNT)) % SHIP_FRAME_COUNT
			}
			frame_rect = sdl.Rect {
				x = i32(frame) * SHIP_FRAME_WIDTH,
				y = 0,
				w = SHIP_FRAME_WIDTH,
				h = SHIP_FRAME_HEIGHT,
			}
			src = &frame_rect
			width = SHIP_FRAME_WIDTH
			height = SHIP_FRAME_HEIGHT
		}

		player := sdl.Rect {
			x = i32(world.player.x) + sway,
			y = i32(world.player.y) + bob,
			w = width,
			h = height,
		}
		sdl.SetTextureBlendMode(assets.ships[world.player.current_ammo], .BLEND)
		sdl.RenderCopy(renderer, assets.ships[world.player.current_ammo], src, &player)
	}
}

render_embers :: proc(world: ^World, renderer: ^sdl.Renderer) {
	embers := &world.embers
	for i in 0 ..< embers.count {
		frac := embers.life[i] / embers.max_life[i]
		size: i32 = 1
		if frac > 0.75 do size = 2

		switch {
		case frac > 0.66:
			sdl.SetRenderDrawColor(renderer, 247, 150, 23, 255) // #f79617
		case frac > 0.33:
			sdl.SetRenderDrawColor(renderer, 232, 59, 59, 255) // #e83b3b
		case:
			sdl.SetRenderDrawColor(renderer, 179, 56, 49, 255) // #b33831
		}

		rect := sdl.Rect {
			x = i32(embers.x[i]),
			y = i32(embers.y[i]),
			w = size,
			h = size,
		}
		sdl.RenderFillRect(renderer, &rect)
	}
}

render_bullets :: proc(world: ^World, assets: ^Assets, renderer: ^sdl.Renderer) {
	for i in 0 ..< world.bullets.count {
		wep_def := get_weapon_def(world.bullets.weapon_type[i])
		bullet := sdl.Rect {
			x = i32(world.bullets.x[i]),
			y = i32(world.bullets.y[i]),
			w = i32(wep_def.width),
			h = i32(wep_def.height),
		}
		sdl.RenderCopy(renderer, assets.bullets[world.bullets.weapon_type[i]], nil, &bullet)
	}
}

render_bacteria :: proc(world: ^World, assets: ^Assets, renderer: ^sdl.Renderer) {
	for i in 0 ..< MAX_ENEMIES {
		if !world.level.bacteria.hot[i].active do continue

		hot := world.level.bacteria.hot[i]

		def := get_bacteria_def(hot.species)
		texture := assets.bacteria[hot.species]

		dst := sdl.Rect {
			x = i32(hot.x),
			y = i32(hot.y),
			w = i32(hot.width),
			h = i32(hot.height),
		}

		if texture != nil {
			src := sdl.Rect {
				x = i32(hot.current_frame) * i32(def.width),
				y = 0,
				w = i32(def.width),
				h = i32(def.height),
			}
			flip := sdl.RendererFlip.NONE
			if hot.species == .Ecoli do flip = .VERTICAL
			sdl.RenderCopyEx(renderer, texture, &src, &dst, f64(hot.angle), nil, flip)
		} else {
			sdl.SetRenderDrawColor(renderer, def.r, def.g, def.b, 255)
			sdl.RenderFillRect(renderer, &dst)
		}
	}
}

// ---- Clean Up ----

assets_destroy :: proc(assets: ^Assets) {
	for kind in WeaponType {
		if assets.ships[kind] != nil {
			sdl.DestroyTexture(assets.ships[kind])
			assets.ships[kind] = nil
		}
		if assets.bullets[kind] != nil {
			sdl.DestroyTexture(assets.bullets[kind])
			assets.bullets[kind] = nil
		}
	}
	if assets.debug_font != nil do ttf.CloseFont(assets.debug_font)
}

world_cleanup :: proc(world: ^World) {
}

game_cleanup :: proc(g: ^Game) {
	if g != nil {
		world_cleanup(&g.world)
		assets_destroy(&g.assets)
		if g.renderer != nil do sdl.DestroyRenderer(g.renderer)
		if g.window != nil do sdl.DestroyWindow(g.window)
	}
	ttf.Quit()
	sdl_image.Quit()
	sdl.Quit()
}

// ---- Capture ----

// Headless asset capture: step the ship's idle systems at a fixed rate and
// save transparent PNG frames of the drawn ship + embers only. Run with
// SDL_VIDEODRIVER=offscreen and --capture-dir <dir>; assemble a GIF with
// ffmpeg, cropping around the centered ship (player drawn at (304, 116)).
capture_run :: proc(game: ^Game) {
	config := &game.config
	os.make_directory_all(config.capture_dir)

	player := &game.world.player
	player.current_ammo = .Balanced
	player.move_dir = 0
	player.x = f32(SCREEN_WIDTH-SHIP_FRAME_WIDTH) / 2
	player.y = f32(SCREEN_HEIGHT)/2 - 64.0 // headroom for embers below the ship

	texture := sdl.CreateTexture(game.renderer, .RGBA8888, .TARGET, SCREEN_WIDTH, SCREEN_HEIGHT)
	if texture == nil {
		fmt.eprintfln("[capture] CreateTexture failed: %s", sdl.GetError())
		return
	}
	defer sdl.DestroyTexture(texture)

	pixels := make([]u8, SCREEN_WIDTH*SCREEN_HEIGHT*4)
	defer delete(pixels)

	step := 1.0 / f32(config.capture_fps)
	frames := int(config.capture_seconds * f32(config.capture_fps) + 0.5)
	keystate := sdl.GetKeyboardState(nil)
	rect := sdl.Rect{0, 0, SCREEN_WIDTH, SCREEN_HEIGHT}
	pitch := i32(SCREEN_WIDTH * 4)
	format := u32(sdl.PixelFormatEnum.RGBA8888)

	for i in 0 ..< frames {
		player_update(player, keystate, step)
		ember_update(&game.world.embers, player, step)

		sdl.SetRenderTarget(game.renderer, texture)
		sdl.SetRenderDrawColor(game.renderer, 0, 0, 0, 0)
		sdl.RenderClear(game.renderer)
		render_player(&game.world, &game.assets, game.renderer)
		render_embers(&game.world, game.renderer)
		sdl.RenderReadPixels(game.renderer, &rect, format, raw_data(pixels), pitch)
		sdl.SetRenderTarget(game.renderer, nil)

		surface := sdl.CreateRGBSurfaceWithFormatFrom(raw_data(pixels), SCREEN_WIDTH, SCREEN_HEIGHT, 32, pitch, format)
		if surface == nil {
			fmt.eprintfln("[capture] CreateRGBSurface failed: %s", sdl.GetError())
			return
		}
		path := fmt.ctprintf("%s/frame_%04d.png", config.capture_dir, i)
		if sdl_image.SavePNG(surface, path) != 0 {
			fmt.eprintfln("[capture] SavePNG failed for %s: %s", path, sdl.GetError())
		}
		sdl.FreeSurface(surface)
	}
	fmt.printfln("[capture] wrote %v frames to %s", frames, config.capture_dir)
}

// ---- Main ----

main :: proc() {
	exit_status := 0
	game: Game

	cli_state := parse_args(&game.config, os.args[:])

	switch cli_state {
	case .RUN:
	case .HELP:
		help_useage()
		return
	case .ERROR:
		help_useage()
		os.exit(1)
	}

	if !initialize_sdl(&game) {
		exit_status = 1
		return
	}

	defer {
		game_cleanup(&game)
		os.exit(exit_status)
	}
	game_init(&game)
	game.debug.debug_enabled = game.config.debug
	if len(game.config.capture_dir) > 0 {
		capture_run(&game)
		return
	}
	event: sdl.Event
	last_time := sdl.GetTicks()
	running := true

	tick_remainder: f32 = 0.0
	total_tick := u64(0)
	pacer: FramePacer

	// GAME LOOP

	for running {
		current_time := sdl.GetTicks()
		delta_time := f32(current_time - last_time) / 1000.0
		last_time = current_time

		tick_remainder += delta_time
		ticks_this_frame := int(tick_remainder * TICK_RATE)
		if ticks_this_frame > MAX_TICKS_PER_FRAME {
			ticks_this_frame = MAX_TICKS_PER_FRAME
			tick_remainder = 0
		} else {
			tick_remainder -= f32(ticks_this_frame) / TICK_RATE
		}
		total_tick += u64(ticks_this_frame)

		game_handle_events(&game, &event, &running)
		keystate := sdl.GetKeyboardState(nil)

		// DEBUG UPDATES
		debug_update(&game.debug, delta_time)

		// GAME UPDATES
		world_update(&game, keystate, ticks_this_frame, total_tick, delta_time)
		// RENDER
		render_state(&game, game.renderer)
		debug_render(&game.debug, &game.assets, &game.world, game.renderer)
		sdl.RenderPresent(game.renderer)
		fps_limit(&pacer, game.config.fps, game.config.vsync)
	}
}
