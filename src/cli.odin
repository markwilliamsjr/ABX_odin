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
	formation_set:          bool,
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
	config.formation_set = false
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
			switch args[index + 1] {
			case "line":
				config.formation = .Line
			case "v":
				config.formation = .V
			case "semi", "semicircle":
				config.formation = .Semicircle
			case "circle":
				config.formation = .Circle
			case "grid":
				config.formation = .Grid
			case "staggered", "stagger":
				config.formation = .Staggered
			case "sine":
				config.formation = .Sine
			case:
				fmt.eprintfln(
					"Invalid value %q for formation. Must be line, v, semi, circle, grid, staggered or sine",
					args[index + 1],
				)
				return .ERROR
			}
			config.formation_set = true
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
	fmt.println("  --formation <f> Force a layout - <line|v|semi|circle|grid|staggered|sine>")
	fmt.println("  -h, --help      Show help menu")
	fmt.println("")
	fmt.println("The active seed is printed at startup. Reproduce a run by")
	fmt.println("passing it back with --seed.")
}
