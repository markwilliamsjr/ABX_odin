package main

import "core:fmt"
import "core:strconv"

CLI_State :: enum {
	RUN,
	HELP,
	ERROR,
}

ModeOverride :: enum {
	None,
	Fill,
	Replace,
}

Config :: struct {
	debug, vsync, has_seed: bool,
	level, fps:             int,
	seed:                   u64,
	waves:                  int,
	mode:                   ModeOverride,
	seat, fakeout, lull:    int,
	formation:              FormationKind,
	formation_layers:       [MAX_FORMATION_LAYERS]FormationKind,
	formation_layer_count:  int,
	formation_set:          bool,
	capture_dir:            string,
	capture_seconds:        f32,
	capture_fps:            int,
}

config_default :: proc(config: ^Config) {
	config.debug = false
	config.vsync = true
	config.level = 1
	config.has_seed = false
	config.seed = 1
	config.fps = 60
	config.waves = 0
	config.mode = .None
	config.seat = -1
	config.fakeout = -1
	config.lull = -1
	config.formation = .Line
	config.formation_layers[0] = .Line
	config.formation_layer_count = 1
	config.formation_set = false
	config.capture_dir = ""
	config.capture_seconds = 5.0
	config.capture_fps = 30
}

parse_formation_kind :: proc(name: string) -> (FormationKind, bool) {
	switch name {
	case "line":
		return .Line, true
	case "v":
		return .V, true
	case "semi", "semicircle":
		return .Semicircle, true
	case "circle":
		return .Circle, true
	case "grid":
		return .Grid, true
	case "staggered", "stagger":
		return .Staggered, true
	case "sine":
		return .Sine, true
	}
	return .Line, false
}

parse_args :: proc(config: ^Config, args: []string) -> CLI_State {
	config_default(config)
	index := 1
	for index < len(args) {
		if args[index] == "--debug" {
			config.debug = true
			index += 1
		} else if args[index] == "--seed" {
			if (index + 1) >= len(args) {
				return .ERROR
			}
			seed, ok := strconv.parse_u64(args[index + 1])
			if !ok {
				fmt.eprintfln(
					"Invalid value %q. Must be a number and must be 0 or greater",
					args[index + 1],
				)
				return .ERROR
			}
			if seed < 1 {
				fmt.eprintfln("Number %q must be 0 or greater", args[index + 1])
				return .ERROR
			}
			config.has_seed = true
			config.seed = seed
			index += 2
		} else if args[index] == "--level" {
			if (index + 1) >= len(args) {
				return .ERROR
			}
			level, ok := strconv.parse_int(args[index + 1])
			if !ok {
				fmt.eprintfln(
					"Invalid value %q for level. Must be a number and must be 1 or greater",
					args[index + 1],
				)
				return .ERROR
			}
			if level < 1 {
				fmt.eprintfln("Number %q must be 1 or greater", args[index + 1])
				return .ERROR
			}
			config.level = level
			index += 2
		} else if args[index] == "--vsync" {
			if (index + 1) >= len(args) {
				return .ERROR
			}
			result, ok := strconv.parse_bool(args[index + 1])
			if !ok {
				fmt.eprintfln("Invalid value %q for bool. Must be true or false", args[index + 1])
				return .ERROR
			}
			config.vsync = result
			index += 2
		} else if args[index] == "--fps" {
			if (index + 1) >= len(args) {
				return .ERROR
			}
			fps, ok := strconv.parse_int(args[index + 1])
			if !ok {
				fmt.eprintfln("Invalid value %q for fps. Must be a number and greater that 0")
				return .ERROR
			}
			if fps < 0 {
				fmt.eprintfln("Number %q must be 0 or greater", args[index + 1])
				return .ERROR
			}
			config.fps = fps
			index += 2
		} else if args[index] == "--waves" {
			if (index + 1) >= len(args) {
				return .ERROR
			}
			waves, ok := strconv.parse_int(args[index + 1])
			if !ok {
				fmt.eprintfln("Invalid value %q for waves. Must be a number", args[index + 1])
				return .ERROR
			}
			if waves < 1 || waves > MAX_WAVES {
				fmt.eprintfln("Number %q must be between 1 and %v", args[index + 1], MAX_WAVES)
				return .ERROR
			}
			config.waves = waves
			index += 2
		} else if args[index] == "--mode" {
			if (index + 1) >= len(args) {
				return .ERROR
			}
			switch args[index + 1] {
			case "fill":
				config.mode = .Fill
			case "replace":
				config.mode = .Replace
			case:
				fmt.eprintfln(
					"Invalid value %q for mode. Must be fill or replace",
					args[index + 1],
				)
				return .ERROR
			}
			index += 2
		} else if args[index] == "--seat" {
			if (index + 1) >= len(args) {
				return .ERROR
			}
			seat, ok := strconv.parse_int(args[index + 1])
			if !ok {
				fmt.eprintfln("Invalid value %q for seat. Must be a number", args[index + 1])
				return .ERROR
			}
			if seat < 0 || seat > 1000 {
				fmt.eprintfln("Number %q must be between 0 and 1000", args[index + 1])
				return .ERROR
			}
			config.seat = seat
			index += 2
		} else if args[index] == "--fakeout" {
			if (index + 1) >= len(args) {
				return .ERROR
			}
			fakeout, ok := strconv.parse_int(args[index + 1])
			if !ok {
				fmt.eprintfln("Invalid value %q for fakeout. Must be a number", args[index + 1])
				return .ERROR
			}
			if fakeout < 0 || fakeout > 1000 {
				fmt.eprintfln("Number %q must be between 0 and 1000", args[index + 1])
				return .ERROR
			}
			config.fakeout = fakeout
			index += 2
		} else if args[index] == "--lull" {
			if (index + 1) >= len(args) {
				return .ERROR
			}
			lull, ok := strconv.parse_int(args[index + 1])
			if !ok {
				fmt.eprintfln("Invalid value %q for lull. Must be a number", args[index + 1])
				return .ERROR
			}
			if lull < 0 {
				fmt.eprintfln("Number %q must be 0 or greater", args[index + 1])
				return .ERROR
			}
			config.lull = lull
			index += 2
		} else if args[index] == "--formation" {
			if (index + 1) >= len(args) {
				return .ERROR
			}
			value := args[index + 1]
			layers: [MAX_FORMATION_LAYERS]FormationKind
			layer_count := 0
			valid := true
			start := 0
			for i in 0 ..= len(value) {
				if i < len(value) && value[i] != '+' do continue
				kind, kind_ok := parse_formation_kind(value[start:i])
				if !kind_ok || layer_count >= MAX_FORMATION_LAYERS {
					valid = false
					break
				}
				layers[layer_count] = kind
				layer_count += 1
				start = i + 1
			}
			if !valid || layer_count == 0 {
				fmt.eprintfln(
					"Invalid value %q for formation. Must be line, v, semi, circle, grid, staggered or sine, optionally joined with '+' (up to %v layers)",
					value,
					MAX_FORMATION_LAYERS,
				)
				return .ERROR
			}
			config.formation_layers = layers
			config.formation_layer_count = layer_count
			config.formation = layers[0]
			config.formation_set = true
			index += 2
		} else if args[index] == "--capture-dir" {
			if (index + 1) >= len(args) {
				return .ERROR
			}
			config.capture_dir = args[index + 1]
			index += 2
		} else if args[index] == "--capture-seconds" {
			if (index + 1) >= len(args) {
				return .ERROR
			}
			seconds, ok := strconv.parse_f64(args[index + 1])
			if !ok || seconds <= 0 {
				fmt.eprintfln(
					"Invalid value %q for capture-seconds. Must be a number greater than 0",
					args[index + 1],
				)
				return .ERROR
			}
			config.capture_seconds = f32(seconds)
			index += 2
		} else if args[index] == "--capture-fps" {
			if (index + 1) >= len(args) {
				return .ERROR
			}
			fps, ok := strconv.parse_int(args[index + 1])
			if !ok || fps < 1 || fps > 240 {
				fmt.eprintfln(
					"Invalid value %q for capture-fps. Must be a number between 1 and 240",
					args[index + 1],
				)
				return .ERROR
			}
			config.capture_fps = fps
			index += 2
		} else if args[index] == "-h" || args[index] == "--help" {
			return .HELP
		} else {
			fmt.eprintfln("Command %q not found, --help for commands", args[index])
			return .ERROR
		}
	}
	return .RUN
}

help_useage :: proc() {
	fmt.println("ABX!")
	fmt.println("")
	fmt.println("Useage: abx [args]")
	fmt.println("Optional Usage: odin run src -- [args]")
	fmt.println("")
	fmt.println("  --debug         Shows the debug overlay on start")
	fmt.println("  --vsync <bool>  Set vsync on or off to start <bool> - default <true>")
	fmt.println("  --seed <n>      Use a fixed seed, instead of a random one")
	fmt.println("  --level <n>     Start at level <n> - default <1>")
	fmt.println("  --fps <n>       Set fps to <n> - default <60> - <0> uncapped fps")
	fmt.println("  --waves <n>     Force the wave count for testing - <1..10> (may exceed the level budget)")
	fmt.println("  --mode <m>      Force handoff mode - <fill|replace>")
	fmt.println("  --seat <n>      Override the fill seat threshold - <0..1000>")
	fmt.println("  --fakeout <n>   Override the fake-out chance in permille - <0..1000>")
	fmt.println("  --lull <n>      Override the fake-out lull in ticks")
	fmt.println("  --formation <f> Force a layout - <line|v|semi|circle|grid|staggered|sine>, optionally composite e.g. grid+circle")
	fmt.println("  --capture-dir <dir> Capture idle PNG frames to <dir> and exit (needs SDL_VIDEODRIVER=offscreen)")
	fmt.println("  --capture-seconds <n> Capture duration in seconds - default <5>")
	fmt.println("  --capture-fps <n>   Capture frame rate - default <30>")
	fmt.println("  -h, --help      Show help menu")
	fmt.println("")
	fmt.println("The active seed is printed at startup. Reproduce a run by")
	fmt.println("passing it back with --seed.")
}
