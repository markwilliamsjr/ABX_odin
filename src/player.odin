package main

import "core:math"
import "core:math/rand"
import sdl "vendor:sdl2"

// ---- Types ----
Player :: struct {
	x, y, speed:                                                  f32,
	width, height, hb_offset_x, hb_offset_y, hb_width, hb_height: int,
	active:                                                       bool,
	current_ammo:                                                 WeaponType,
	idle_time                                                   : f32,
	move_dir                                                    : int,
	move_time                                                   : f32,
	was_firing:                                                   bool,
}

WeaponType :: enum {
	Balanced,
	PCN,
	PMX,
}

WeaponDefinition :: struct {
	weapon_type:           WeaponType,
	bullet_texture_path:   string,
	ship_texture_path:     string,
	damage, width, height: int,
	speed:                 f32,
}

Bullets :: struct {
	x, y, speed:   [MAX_BULLETS]f32,
	weapon_type:   [MAX_BULLETS]WeaponType,
	width, height: [MAX_BULLETS]int,
	count:         int,
}

// Visual only: red squares shed from the thrusters while strafing.
Embers :: struct {
	x, y, vx, vy, life, max_life: [MAX_EMBERS]f32,
	count:                        int,
	long_acc, short_acc:          f32,
}

// ---- Definitions / Tables ----

WEAPON_DEFS := [WeaponType]WeaponDefinition {
	.Balanced = {
		weapon_type = .Balanced,
		bullet_texture_path = "assets/weapons/base_shot.png",
		ship_texture_path = "assets/ships/ship_balanced.png",
		damage = 3,
		width = 8,
		height = 23,
		speed = 300.0,
	},
	.PCN = {
		weapon_type = .PCN,
		bullet_texture_path = "assets/weapons/pcn_shot.png",
		ship_texture_path = "assets/ships/ship_pcn.png",
		damage = 3,
		width = 8,
		height = 8,
		speed = 300.0,
	},
	.PMX = {
		weapon_type = .PMX,
		bullet_texture_path = "assets/weapons/pmx_shot.png",
		ship_texture_path = "assets/ships/ship_pmx.png",
		damage = 3,
		width = 8,
		height = 8,
		speed = 300.0,
	},
}

// ---- Init ----

player_init :: proc(screen_width: int, screen_height: int) -> Player {
	p := Player {
		width        = 32,
		height       = 45,
		hb_width     = 32,
		hb_height    = 45,
		speed        = 300,
		active       = true,
		current_ammo = .Balanced,
	}
	p.x = (f32(screen_width) / 2) - (f32(p.width) / 2)
	p.y = f32(screen_height - p.height - 20)
	p.hb_offset_x = (p.width - p.hb_width) / 2
	p.hb_offset_y = (p.height - p.hb_height) / 2 + 10

	return p
}

bullet_init :: proc(bullet: ^Bullets, player: ^Player) {
	if bullet.count == MAX_BULLETS {
		return
	}
	wep_def := get_weapon_def(player.current_ammo)

	bullet.x[bullet.count] = player.x + (f32(player.width) / 2) - (f32(wep_def.width) / 2)
	bullet.y[bullet.count] = player.y
	bullet.speed[bullet.count] = wep_def.speed
	bullet.weapon_type[bullet.count] = player.current_ammo
	bullet.width[bullet.count] = wep_def.width
	bullet.height[bullet.count] = wep_def.height
	bullet.count += 1
}
// ---- Update ----

player_update :: proc(p: ^Player, keystate: [^]u8, delta_time: f32) {
	p.idle_time += delta_time * (p.speed / BASE_PLAYER_SPEED)

	left := keystate[sdl.SCANCODE_LEFT] != 0 || keystate[sdl.SCANCODE_A] != 0
	right := keystate[sdl.SCANCODE_RIGHT] != 0 || keystate[sdl.SCANCODE_D] != 0

	dir := 0
	if left do dir -= 1
	if right do dir += 1

	if dir != p.move_dir {
		p.move_time = 0
	}
	p.move_dir = dir
	if dir != 0 {
		p.move_time += delta_time
	}

	if left {
		p.x -= p.speed * delta_time
	}
	if right {
		p.x += p.speed * delta_time
	}
	if (p.x < 0) {
		p.x = 0
	}
	if (p.x + f32(p.width) > SCREEN_WIDTH) {
		p.x = f32(SCREEN_WIDTH) - f32(p.width)
	}
}

// Pixel-quantized idle offsets of the drawn ship; bob_phase also drives the
// thruster pulse, so spawning and rendering share this one computation.
player_idle_offset :: proc(p: ^Player) -> (sway: i32, bob: i32, bob_phase: f32) {
	bob_phase = p.idle_time * (2 * math.PI / IDLE_BOB_PERIOD)
	sway_phase := p.idle_time * (2 * math.PI / IDLE_SWAY_PERIOD)
	bob = i32(math.round(math.sin(bob_phase) * IDLE_BOB_AMPLITUDE))
	sway = i32(math.round(math.sin(sway_phase) * IDLE_SWAY_AMPLITUDE))
	return
}

ember_spawn :: proc(embers: ^Embers, x, y, vx, vy, life: f32) {
	if embers.count >= MAX_EMBERS do return
	i := embers.count
	embers.x[i] = x
	embers.y[i] = y
	embers.vx[i] = vx
	embers.vy[i] = vy
	embers.life[i] = life
	embers.max_life[i] = life
	embers.count += 1
}

ember_update :: proc(embers: ^Embers, player: ^Player, delta_time: f32) {
	for i := embers.count - 1; i >= 0; i -= 1 {
		embers.life[i] -= delta_time
		if embers.life[i] <= 0 {
			ember_remove(embers, i)
			continue
		}
		embers.x[i] += embers.vx[i] * delta_time
		embers.y[i] += embers.vy[i] * delta_time
	}

	if player.current_ammo != .Balanced {
		embers.long_acc = 0
		embers.short_acc = 0
		return
	}

	// Idle has no baked flame; slow embers from both nozzles carry the exhaust.
	if player.move_dir == 0 {
		sway, bob, _ := player_idle_offset(player)
		drawn_x := player.x + f32(sway)
		drawn_y := player.y + f32(bob) + 45.0

		embers.long_acc += delta_time
		for embers.long_acc >= EMBER_IDLE_INTERVAL && embers.count < MAX_EMBERS {
			embers.long_acc -= EMBER_IDLE_INTERVAL
			vx := (rand.float32() * 2.0 - 1.0) * 5.0
			vy := 15.0 + rand.float32() * 20.0
			life := 0.6 + rand.float32() * 0.4
			ember_spawn(embers, drawn_x + 12.0, drawn_y, vx, vy, life)
		}

		embers.short_acc += delta_time
		for embers.short_acc >= EMBER_IDLE_INTERVAL && embers.count < MAX_EMBERS {
			embers.short_acc -= EMBER_IDLE_INTERVAL
			vx := (rand.float32() * 2.0 - 1.0) * 5.0
			vy := 15.0 + rand.float32() * 20.0
			life := 0.6 + rand.float32() * 0.4
			ember_spawn(embers, drawn_x + 18.0, drawn_y, vx, vy, life)
		}
		return
	}

	// Sprite-local thruster tips: moving left burns the right nozzle long.
	sway, bob, _ := player_idle_offset(player)
	drawn_x := player.x + f32(sway)
	drawn_y := player.y + f32(bob)
	dir := f32(player.move_dir)

	// One long flame only; embers shed from both nozzles.
	long_tip_x: f32 = 13
	short_tip_x: f32 = 18
	if player.move_dir < 0 {
		long_tip_x = 18
		short_tip_x = 13
	}

	embers.long_acc += delta_time
	for embers.long_acc >= EMBER_LONG_INTERVAL && embers.count < MAX_EMBERS {
		embers.long_acc -= EMBER_LONG_INTERVAL
		vx := -dir * (12.0 + rand.float32() * 18.0) + (rand.float32() * 2.0 - 1.0) * 8.0
		vy := 45.0 + rand.float32() * 35.0
		life := 0.35 + rand.float32() * 0.25
		ember_spawn(embers, drawn_x + long_tip_x + (rand.float32() * 2.0 - 1.0), drawn_y + 51.0, vx, vy, life)
	}

	embers.short_acc += delta_time
	for embers.short_acc >= EMBER_SHORT_INTERVAL && embers.count < MAX_EMBERS {
		embers.short_acc -= EMBER_SHORT_INTERVAL
		vx := -dir * (6.0 + rand.float32() * 12.0) + (rand.float32() * 2.0 - 1.0) * 6.0
		vy := 25.0 + rand.float32() * 25.0
		life := 0.30 + rand.float32() * 0.20
		ember_spawn(embers, drawn_x + short_tip_x + (rand.float32() * 2.0 - 1.0), drawn_y + 45.0, vx, vy, life)
	}
}

ember_remove :: proc(embers: ^Embers, index: int) {
	last := embers.count - 1
	embers.x[index] = embers.x[last]
	embers.y[index] = embers.y[last]
	embers.vx[index] = embers.vx[last]
	embers.vy[index] = embers.vy[last]
	embers.life[index] = embers.life[last]
	embers.max_life[index] = embers.max_life[last]
	embers.count -= 1
}

bullet_update :: proc(bullets: ^Bullets, delta_time: f32) {
	for i := bullets.count - 1; i >= 0; i -= 1 {
		wep_def := get_weapon_def(bullets.weapon_type[i])
		bullets.y[i] -= bullets.speed[i] * delta_time
		if bullets.y[i] + f32(wep_def.height) <= 0 {
			bullet_remove(bullets, i)
		}
	}
}
// ---- Helpers ----

get_weapon_def :: proc(weapon_type: WeaponType) -> ^WeaponDefinition {
	return &WEAPON_DEFS[weapon_type]
}

bullet_remove :: proc(bullet: ^Bullets, index: int) {
	last := bullet.count - 1
	bullet.x[index] = bullet.x[last]
	bullet.y[index] = bullet.y[last]
	bullet.width[index] = bullet.width[last]
	bullet.height[index] = bullet.height[last]
	bullet.speed[index] = bullet.speed[last]
	bullet.weapon_type[index] = bullet.weapon_type[last]
	bullet.count -= 1
}

player_fire_bullet :: proc(player: ^Player, bullet: ^Bullets, keystate: [^]u8) {
	if keystate[sdl.SCANCODE_SPACE] != 0 && !player.was_firing {
		player.was_firing = true
		bullet_init(bullet, player)
	}
	if keystate[sdl.SCANCODE_SPACE] == 0 {
		player.was_firing = false
	}
}
