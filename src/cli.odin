package main

import "core:fmt"
import "core:strconv"

CLI_State :: enum {
	RUN,
	HELP,
	ERROR,
}

Config :: struct {
	debug, vsync, has_seed: bool,
	level, fps:             int,
	seed:                   u64,
}

config_default :: proc(config: ^Config) {
	config.debug = false
	config.vsync = true
	config.level = 1
	config.has_seed = false
	config.seed = 1
	config.fps = 60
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
	fmt.println("  -h, --help      Show help menu")
	fmt.println("")
	fmt.println("The active seed is printed at startup. Reproduce a run by")
	fmt.println("passing it back with --seed.")
}
