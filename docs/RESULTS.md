## A1
```bash
== line
[seed] run=1
[regions] level=10 count=2 target=2
[region 0] x=64.0 y=18.0 w=512.0 h=20.0
[region 1] x=64.0 y=48.0 w=512.0 h=78.0
[wave 0] region 0 entry=(320, -50)
[wave 0] region 1 entry=(192, -50)
[wave 0] formation forced=Line
[wave 0] region 0 formation=Line layers=1
[wave 0] region 1 formation=Line layers=1
[wave 0] region 0: cap=24 share=8 placed=8
[wave 0] region 1: cap=48 share=15 placed=15
[wave 0] depth back=[.Strep = 3, .Staph = 5, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 0, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=2 total=23 borrowed=0
== v
[seed] run=1
[regions] level=10 count=2 target=2
[region 0] x=64.0 y=18.0 w=512.0 h=20.0
[region 1] x=64.0 y=48.0 w=512.0 h=78.0
[wave 0] region 0 entry=(320, -50)
[wave 0] region 1 entry=(192, -50)
[wave 0] formation forced=V
[wave 0] region 0 formation=V layers=1
[wave 0] region 1 formation=V layers=1
[wave 0] region 0: cap=25 share=8 placed=8
[wave 0] region 1: cap=50 share=15 placed=15
[wave 0] depth back=[.Strep = 5, .Staph = 4, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 0, .Staph = 5, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=2 total=23 borrowed=0
== semi
[seed] run=1
[regions] level=10 count=2 target=2
[region 0] x=64.0 y=18.0 w=512.0 h=20.0
[region 1] x=64.0 y=48.0 w=512.0 h=78.0
[wave 0] region 0 entry=(320, -50)
[wave 0] region 1 entry=(192, -50)
[wave 0] formation forced=Semicircle
[wave 0] region 0 formation=Semicircle layers=1
[wave 0] region 1 formation=Semicircle layers=1
[wave 0] region 0: cap=26 share=11 placed=11
[wave 0] region 1: cap=28 share=12 placed=12
[wave 0] depth back=[.Strep = 7, .Staph = 2, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 1, .Staph = 3, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=2 total=23 borrowed=0
== circle
[seed] run=1
[regions] level=10 count=2 target=2
[region 0] x=64.0 y=18.0 w=512.0 h=20.0
[region 1] x=64.0 y=48.0 w=512.0 h=78.0
[wave 0] region 0 entry=(320, -50)
[wave 0] region 1 entry=(192, -50)
[wave 0] formation forced=Circle
[wave 0] region 0 formation=Circle layers=1
[wave 0] region 1 formation=Circle layers=1
[wave 0] region 0: cap=48 share=11 placed=11
[wave 0] region 1: cap=50 share=12 placed=12
[wave 0] depth back=[.Strep = 6, .Staph = 3, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 1, .Staph = 4, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=2 total=23 borrowed=0
== grid
[seed] run=1
[regions] level=10 count=2 target=2
[region 0] x=64.0 y=18.0 w=512.0 h=20.0
[region 1] x=64.0 y=48.0 w=512.0 h=78.0
[wave 0] region 0 entry=(320, -50)
[wave 0] region 1 entry=(192, -50)
[wave 0] formation forced=Grid
[wave 0] region 0 formation=Grid layers=1
[wave 0] region 1 formation=Grid layers=1
[wave 0] region 0: cap=24 share=8 placed=8
[wave 0] region 1: cap=48 share=15 placed=15
[wave 0] depth back=[.Strep = 5, .Staph = 3, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 1, .Staph = 4, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=2 total=23 borrowed=0
== staggered
[seed] run=1
[regions] level=10 count=2 target=2
[region 0] x=64.0 y=18.0 w=512.0 h=20.0
[region 1] x=64.0 y=48.0 w=512.0 h=78.0
[wave 0] region 0 entry=(320, -50)
[wave 0] region 1 entry=(192, -50)
[wave 0] formation forced=Staggered
[wave 0] region 0 formation=Staggered layers=1
[wave 0] region 1 formation=Staggered layers=1
[wave 0] region 0: cap=24 share=8 placed=4
[wave 0] region 1: cap=48 share=15 placed=15
[wave 0] depth back=[.Strep = 2, .Staph = 2, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 3, .Staph = 4, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=2 total=23 borrowed=0
== sine
[seed] run=1
[regions] level=10 count=2 target=2
[region 0] x=64.0 y=18.0 w=512.0 h=20.0
[region 1] x=64.0 y=48.0 w=512.0 h=78.0
[wave 0] region 0 entry=(320, -50)
[wave 0] region 1 entry=(192, -50)
[wave 0] formation forced=Sine
[wave 0] region 0 formation=Sine layers=1
[wave 0] region 1 formation=Sine layers=1
[wave 0] region 0: cap=26 share=12 placed=12
[wave 0] region 1: cap=26 share=11 placed=11
[wave 0] depth back=[.Strep = 3, .Staph = 7, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 1, .Staph = 3, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=2 total=23 borrowed=0
```

## A2
```bash
== line
[seed] run=1
[regions] level=4 count=1 target=1
[region 0] x=64.0 y=18.0 w=512.0 h=90.0
[wave 0] region 0 entry=(690, 59.76)
[wave 0] formation forced=Line
[wave 0] region 0 formation=Line layers=1
[wave 0] region 0: cap=50 share=11 placed=11
[wave 0] depth back=[.Strep = 0, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 0, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=1 total=11 borrowed=0
== v
[seed] run=1
[regions] level=4 count=1 target=1
[region 0] x=64.0 y=18.0 w=512.0 h=90.0
[wave 0] region 0 entry=(690, 59.76)
[wave 0] formation forced=V
[wave 0] region 0 formation=V layers=1
[wave 0] region 0: cap=50 share=11 placed=11
[wave 0] depth back=[.Strep = 4, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 3, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=1 total=11 borrowed=0
== semi
[seed] run=1
[regions] level=4 count=1 target=1
[region 0] x=64.0 y=18.0 w=512.0 h=90.0
[wave 0] region 0 entry=(690, 59.76)
[wave 0] formation forced=Semicircle
[wave 0] region 0 formation=Semicircle layers=1
[wave 0] region 0: cap=28 share=11 placed=11
[wave 0] depth back=[.Strep = 0, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 2, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=1 total=11 borrowed=0
== circle
[seed] run=1
[regions] level=4 count=1 target=1
[region 0] x=64.0 y=18.0 w=512.0 h=90.0
[wave 0] region 0 entry=(690, 59.76)
[wave 0] formation forced=Circle
[wave 0] region 0 formation=Circle layers=1
[wave 0] region 0: cap=50 share=11 placed=11
[wave 0] depth back=[.Strep = 5, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 5, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=1 total=11 borrowed=0
== grid
[seed] run=1
[regions] level=4 count=1 target=1
[region 0] x=64.0 y=18.0 w=512.0 h=90.0
[wave 0] region 0 entry=(690, 59.76)
[wave 0] formation forced=Grid
[wave 0] region 0 formation=Grid layers=1
[wave 0] region 0: cap=50 share=11 placed=11
[wave 0] depth back=[.Strep = 0, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 3, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=1 total=11 borrowed=0
== staggered
[seed] run=1
[regions] level=4 count=1 target=1
[region 0] x=64.0 y=18.0 w=512.0 h=90.0
[wave 0] region 0 entry=(690, 59.76)
[wave 0] formation forced=Staggered
[wave 0] region 0 formation=Staggered layers=1
[wave 0] region 0: cap=50 share=11 placed=11
[wave 0] depth back=[.Strep = 0, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 5, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=1 total=11 borrowed=0
== sine
[seed] run=1
[regions] level=4 count=1 target=1
[region 0] x=64.0 y=18.0 w=512.0 h=90.0
[wave 0] region 0 entry=(690, 59.76)
[wave 0] formation forced=Sine
[wave 0] region 0 formation=Sine layers=1
[wave 0] region 0: cap=26 share=11 placed=11
[wave 0] depth back=[.Strep = 3, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 4, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=1 total=11 borrowed=0
```

## A3
```bash
[seed] run=1
[regions] level=1 count=1 target=1
[region 0] x=64.0 y=18.0 w=512.0 h=90.0
[wave 0] region 0 entry=(320, -50)
[wave 0] region 0 formation=V
[wave 0] region 0: cap=50 share=5 placed=5
[wave 0] depth back=[.Strep = 2, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 1, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=1 total=5 borrowed=0
[seed] run=1
[regions] level=4 count=1 target=1
[region 0] x=64.0 y=18.0 w=512.0 h=90.0
[wave 0] region 0 entry=(690, 59.76)
[wave 0] region 0 formation=Line
[wave 0] region 0: cap=50 share=11 placed=11
[wave 0] depth back=[.Strep = 0, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 0, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=1 total=11 borrowed=0
```

## A4
```bash
[seed] run=1
[regions] level=4 count=1 target=1
[region 0] x=64.0 y=18.0 w=512.0 h=90.0
[wave 0] region 0 entry=(690, 59.76)
[wave 0] formation forced=Grid
[wave 0] region 0 formation=Grid layers=2
[wave 0] region 0: cap=35 share=11 placed=11
[wave 0] region 0 layer 0 kind=Grid cap=18 share=6 placed=6
[wave 0] region 0 layer 1 kind=Circle cap=17 share=5 placed=5
[wave 0] depth back=[.Strep = 2, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 2, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=1 total=11 borrowed=0
```

## A5
```bash
[seed] run=1
[regions] level=10 count=2 target=2
[region 0] x=64.0 y=18.0 w=512.0 h=20.0
[region 1] x=64.0 y=48.0 w=512.0 h=78.0
[wave 0] region 0 entry=(320, -50)
[wave 0] region 1 entry=(192, -50)
[wave 0] formation forced=Grid
[wave 0] region 0 layer 1 dropped (bounds too small)
[wave 0] region 0 formation=Grid layers=1
[wave 0] region 1 formation=Grid layers=2
[wave 0] region 0: cap=24 share=8 placed=8
[wave 0] region 1: cap=45 share=15 placed=15
[wave 0] region 1 layer 0 kind=Grid cap=20 share=7 placed=7
[wave 0] region 1 layer 1 kind=Circle cap=25 share=8 placed=8
[wave 0] depth back=[.Strep = 4, .Staph = 4, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 2, .Staph = 4, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=2 total=23 borrowed=0
```

## A6
```bash
$ timeout 3 /tmp/opencode/abx --debug --seed 1 --level 4 --waves 1 --formation grid+circle+line
[seed] run=1
[regions] level=4 count=1 target=1
[region 0] x=64.0 y=18.0 w=512.0 h=90.0
[wave 0] region 0 entry=(690, 59.76)
[wave 0] formation forced=Grid
[wave 0] region 0 formation=Grid layers=3
[wave 0] region 0: cap=23 share=11 placed=11
[wave 0] region 0 layer 0 kind=Grid cap=18 share=8 placed=8
[wave 0] region 0 layer 1 kind=Circle cap=0 share=0 placed=0
[wave 0] region 0 layer 2 kind=Line cap=5 share=3 placed=3
[wave 0] depth back=[.Strep = 3, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 3, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=1 total=11 borrowed=0
$ timeout 3 /tmp/opencode/abx --debug --seed 1 --level 4 --waves 1 --formation grid+circle+line+v
[seed] run=1
[regions] level=4 count=1 target=1
[region 0] x=64.0 y=18.0 w=512.0 h=90.0
[wave 0] region 0 entry=(690, 59.76)
[wave 0] formation forced=Grid
[wave 0] region 0 layer 3 dropped (bounds too small)
[wave 0] region 0 formation=Grid layers=3
[wave 0] region 0: cap=23 share=11 placed=11
[wave 0] region 0 layer 0 kind=Grid cap=18 share=8 placed=8
[wave 0] region 0 layer 1 kind=Circle cap=0 share=0 placed=0
[wave 0] region 0 layer 2 kind=Line cap=5 share=3 placed=3
[wave 0] depth back=[.Strep = 3, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 3, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=1 total=11 borrowed=0
$ /tmp/opencode/abx --formation grid++circle
Invalid value "grid++circle" for formation. Must be line, v, semi, circle, grid, staggered or sine, optionally joined with '+' (up to 4 layers)
ABX!

Useage: abx [args]
Optional Usage: odin run src -- [args]

  --debug         Shows the debug overlay on start
  --vsync <bool>  Set vsync on or off to start <bool> - default <true>
  --seed <n>      Use a fixed seed, instead of a random one
  --level <n>     Start at level <n> - default <1>
  --fps <n>       Set fps to <n> - default <60> - <0> uncapped fps
  --waves <n>     Force the wave count for testing - <1..10> (may exceed the level budget)
  --mode <m>      Force handoff mode - <fill|replace>
  --seat <n>      Override the fill seat threshold - <0..1000>
  --fakeout <n>   Override the fake-out chance in permille - <0..1000>
  --lull <n>      Override the fake-out lull in ticks
  --formation <f> Force a layout - <line|v|semi|circle|grid|staggered|sine>, optionally composite e.g. grid+circle
  -h, --help      Show help menu

The active seed is printed at startup. Reproduce a run by
passing it back with --seed.
[exit 1]
$ /tmp/opencode/abx --formation grid+
Invalid value "grid+" for formation. Must be line, v, semi, circle, grid, staggered or sine, optionally joined with '+' (up to 4 layers)
ABX!

Useage: abx [args]
Optional Usage: odin run src -- [args]

  --debug         Shows the debug overlay on start
  --vsync <bool>  Set vsync on or off to start <bool> - default <true>
  --seed <n>      Use a fixed seed, instead of a random one
  --level <n>     Start at level <n> - default <1>
  --fps <n>       Set fps to <n> - default <60> - <0> uncapped fps
  --waves <n>     Force the wave count for testing - <1..10> (may exceed the level budget)
  --mode <m>      Force handoff mode - <fill|replace>
  --seat <n>      Override the fill seat threshold - <0..1000>
  --fakeout <n>   Override the fake-out chance in permille - <0..1000>
  --lull <n>      Override the fake-out lull in ticks
  --formation <f> Force a layout - <line|v|semi|circle|grid|staggered|sine>, optionally composite e.g. grid+circle
  -h, --help      Show help menu

The active seed is printed at startup. Reproduce a run by
passing it back with --seed.
[exit 1]
$ /tmp/opencode/abx --formation bogus+circle
Invalid value "bogus+circle" for formation. Must be line, v, semi, circle, grid, staggered or sine, optionally joined with '+' (up to 4 layers)
ABX!

Useage: abx [args]
Optional Usage: odin run src -- [args]

  --debug         Shows the debug overlay on start
  --vsync <bool>  Set vsync on or off to start <bool> - default <true>
  --seed <n>      Use a fixed seed, instead of a random one
  --level <n>     Start at level <n> - default <1>
  --fps <n>       Set fps to <n> - default <60> - <0> uncapped fps
  --waves <n>     Force the wave count for testing - <1..10> (may exceed the level budget)
  --mode <m>      Force handoff mode - <fill|replace>
  --seat <n>      Override the fill seat threshold - <0..1000>
  --fakeout <n>   Override the fake-out chance in permille - <0..1000>
  --lull <n>      Override the fake-out lull in ticks
  --formation <f> Force a layout - <line|v|semi|circle|grid|staggered|sine>, optionally composite e.g. grid+circle
  -h, --help      Show help menu

The active seed is printed at startup. Reproduce a run by
passing it back with --seed.
[exit 1]
$ /tmp/opencode/abx --formation line+line+line+line+line
Invalid value "line+line+line+line+line" for formation. Must be line, v, semi, circle, grid, staggered or sine, optionally joined with '+' (up to 4 layers)
ABX!

Useage: abx [args]
Optional Usage: odin run src -- [args]

  --debug         Shows the debug overlay on start
  --vsync <bool>  Set vsync on or off to start <bool> - default <true>
  --seed <n>      Use a fixed seed, instead of a random one
  --level <n>     Start at level <n> - default <1>
  --fps <n>       Set fps to <n> - default <60> - <0> uncapped fps
  --waves <n>     Force the wave count for testing - <1..10> (may exceed the level budget)
  --mode <m>      Force handoff mode - <fill|replace>
  --seat <n>      Override the fill seat threshold - <0..1000>
  --fakeout <n>   Override the fake-out chance in permille - <0..1000>
  --lull <n>      Override the fake-out lull in ticks
  --formation <f> Force a layout - <line|v|semi|circle|grid|staggered|sine>, optionally composite e.g. grid+circle
  -h, --help      Show help menu

The active seed is printed at startup. Reproduce a run by
passing it back with --seed.
[exit 1]
```

## A7
```bash
== seed 1
[wave 0] region 1 pattern=circle_grid
[wave 0] region 1 formation=Circle layers=2
[wave 0] region 2 pattern=line_circle
[wave 0] region 2 formation=Line layers=2
[wave 0] region 1 layer 0 kind=Circle cap=0 share=0 placed=0
[wave 0] region 1 layer 1 kind=Grid cap=3 share=1 placed=1
[wave 0] region 2 layer 0 kind=Line cap=4 share=2 placed=2
[wave 0] region 2 layer 1 kind=Circle cap=10 share=4 placed=4
[wave 0] depth back=[.Strep = 0, .Staph = 2, .Ecoli = 3, .Pseudomonas = 4] front=[.Strep = 1, .Staph = 0, .Ecoli = 5, .Pseudomonas = 0]
[wave 0] activate regions=5 total=46 borrowed=0
== seed 2
[wave 0] depth back=[.Strep = 2, .Staph = 4, .Ecoli = 5, .Pseudomonas = 4] front=[.Strep = 3, .Staph = 5, .Ecoli = 0, .Pseudomonas = 1]
[wave 0] activate regions=5 total=45 borrowed=0
== seed 3
[wave 0] region 0 pattern=grid_circle
[wave 0] region 0 formation=Grid layers=2
[wave 0] region 0 layer 0 kind=Grid cap=0 share=0 placed=0
[wave 0] region 0 layer 1 kind=Circle cap=7 share=4 placed=4
[wave 0] depth back=[.Strep = 3, .Staph = 3, .Ecoli = 6, .Pseudomonas = 3] front=[.Strep = 5, .Staph = 3, .Ecoli = 3, .Pseudomonas = 1]
[wave 0] activate regions=5 total=45 borrowed=0
```

## A8
```bash
$ diff /tmp/opencode/det1.log /tmp/opencode/det2.log && echo DETERMINISTIC
DETERMINISTIC
```

## A9
```bash
[seed] run=1
[regions] level=4 count=1 target=1
[region 0] x=64.0 y=18.0 w=512.0 h=90.0
[wave 0] region 0 entry=(690, 59.76)
[wave 1] region 0 entry=(448, -50)
[wave 0] formation forced=Grid
[wave 0] region 0 formation=Grid layers=2
[wave 0] region 0: cap=35 share=6 placed=6
[wave 0] region 0 layer 0 kind=Grid cap=18 share=3 placed=3
[wave 0] region 0 layer 1 kind=Circle cap=17 share=3 placed=3
[wave 0] depth back=[.Strep = 1, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 1, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=1 total=6 borrowed=0
[debug] kill wave=0 killed=6
[wave 1] formation forced=Grid
[wave 1] region 0 formation=Grid layers=2
[wave 1] region 0: cap=37 share=5 placed=5
[wave 1] region 0 layer 0 kind=Grid cap=18 share=2 placed=2
[wave 1] region 0 layer 1 kind=Circle cap=19 share=3 placed=3
[wave 1] fill region 0: seated=5
[wave 1] depth back=[.Strep = 1, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 1, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0]
[wave 1] activate regions=1 total=5 borrowed=6
[wave 0] resolved: destroyed=6/6; fled=0
[wave 0] advance: next=1; wave_count=2
```

## C
### C1
```bash
$ timeout 3 /tmp/opencode/abx --debug --seed 1 --level 16 --waves 1 --formation grid
[seed] run=1
[regions] level=16 count=4 target=4
[region 0] x=64.0 y=18.0 w=125.6 h=57.1
[region 1] x=199.6 y=18.0 w=125.2 h=144.0
[region 2] x=334.8 y=18.0 w=241.2 h=144.0
[region 3] x=64.0 y=85.1 w=125.6 h=76.9
[wave 0] region 0 entry=(64, -50)
[wave 0] region 1 entry=(192, -50)
[wave 0] region 2 entry=(576, -50)
[wave 0] region 3 entry=(-50, 115.92)
[wave 0] formation forced=Grid
[wave 0] region 0 formation=Grid layers=1
[wave 0] region 1 formation=Grid layers=1
[wave 0] region 2 formation=Grid layers=1
[wave 0] region 3 formation=Grid layers=1
[wave 0] region 0: cap=5 share=2 placed=2
[wave 0] region 1: cap=30 share=11 placed=11
[wave 0] region 2: cap=50 share=18 placed=18
[wave 0] region 3: cap=10 share=3 placed=3
[wave 0] depth back=[.Strep = 2, .Staph = 0, .Ecoli = 3, .Pseudomonas = 5] front=[.Strep = 3, .Staph = 2, .Ecoli = 2, .Pseudomonas = 2]
[wave 0] activate regions=4 total=34 borrowed=0
```
### C2
```bash
$ diff /tmp/opencode/sp1.log /tmp/opencode/sp2.log && echo DETERMINISTIC
DETERMINISTIC
```

### C4
```bash
[seed] run=1
[regions] level=16 count=4 target=4
[region 0] x=64.0 y=18.0 w=125.6 h=57.1
[region 1] x=199.6 y=18.0 w=125.2 h=144.0
[region 2] x=334.8 y=18.0 w=241.2 h=144.0
[region 3] x=64.0 y=85.1 w=125.6 h=76.9
[wave 0] region 0 entry=(64, -50)
[wave 0] region 1 entry=(192, -50)
[wave 0] region 2 entry=(576, -50)
[wave 0] region 3 entry=(-50, 115.92)
[wave 0] formation forced=Grid
[wave 0] region 0 formation=Grid layers=1
[wave 0] region 1 formation=Grid layers=1
[wave 0] region 2 formation=Grid layers=1
[wave 0] region 3 formation=Grid layers=1
[wave 0] region 0: cap=5 share=2 placed=2
[wave 0] region 1: cap=30 share=11 placed=11
[wave 0] region 2: cap=50 share=18 placed=18
[wave 0] region 3: cap=10 share=3 placed=3
[wave 0] depth back=[.Strep = 2, .Staph = 0, .Ecoli = 3, .Pseudomonas = 5] front=[.Strep = 3, .Staph = 2, .Ecoli = 2, .Pseudomonas = 2]
[wave 0] activate regions=4 total=34 borrowed=0
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[debug] kill wave=0 killed=1
[wave 0] flee: slot=19 cat=Resistant fraction=466 count=1
[wave 0] flee: slot=20 cat=Frenzied fraction=363 count=1
[wave 0] flee: slot=21 cat=Hardy fraction=521 count=1
[wave 0] flee: slot=22 cat=Frenzied fraction=442 count=1
[wave 0] flee: slot=23 cat=Hardy fraction=480 count=1
[wave 0] flee: slot=24 cat=Biofilm fraction=306 count=1
[wave 0] flee: slot=25 cat=Resistant fraction=422 count=1
[wave 0] flee: slot=26 cat=Biofilm fraction=572 count=1
[wave 0] flee: slot=27 cat=Resistant fraction=437 count=1
[wave 0] flee: slot=28 cat=Biofilm fraction=332 count=1
[wave 0] flee: slot=29 cat=Hardy fraction=401 count=1
[wave 0] flee: slot=30 cat=Frenzied fraction=357 count=1
[wave 0] flee: slot=31 cat=Hardy fraction=332 count=1
[wave 0] flee: slot=32 cat=Resistant fraction=455 count=1
[wave 0] flee: slot=33 cat=Resistant fraction=334 count=1
[wave 0] flee begin: fleeing=15
[roster] push: species=Strep buffs=1 delay=1 roster=1
[roster] push: species=Ecoli buffs=1 delay=1 roster=2
[roster] push: species=Pseudomonas buffs=1 delay=1 roster=3
[roster] push: species=Staph buffs=1 delay=1 roster=4
[roster] push: species=Strep buffs=1 delay=1 roster=5
[roster] push: species=Staph buffs=1 delay=1 roster=6
[roster] push: species=Staph buffs=1 delay=1 roster=7
[roster] push: species=Ecoli buffs=1 delay=1 roster=8
[roster] push: species=Strep buffs=1 delay=1 roster=9
[roster] push: species=Pseudomonas buffs=1 delay=1 roster=10
[roster] push: species=Strep buffs=1 delay=1 roster=11
[roster] push: species=Strep buffs=1 delay=1 roster=12
[roster] push: species=Ecoli buffs=1 delay=1 roster=13
[roster] push: species=Strep buffs=1 delay=1 roster=14
[roster] push: species=Staph buffs=1 delay=1 roster=15
[wave 0] flee finish: fled=15; roster=15; elapsed=0ms
[wave 0] resolved: destroyed=19/34; fled=15
[wave 0] advance: next=1; wave_count=1
[level 16] end: waves=1
[level 16] transition start
[regions] level=17 count=4 target=4
[region 0] x=64.0 y=18.0 w=257.1 h=46.0
[region 1] x=331.1 y=18.0 w=244.9 h=46.0
[region 2] x=64.0 y=74.0 w=243.8 h=88.0
[region 3] x=317.8 y=74.0 w=258.2 h=88.0
[wave 0] region 0 entry=(-50, 115.92)
[wave 0] region 1 entry=(448, -50)
[wave 0] region 2 entry=(576, -50)
[wave 0] region 3 entry=(320, -50)
[level 16] transition end next=17
[wave 0] formation forced=Grid
[wave 0] region 0 formation=Grid layers=1
[wave 0] region 1 formation=Grid layers=1
[wave 0] region 2 formation=Grid layers=1
[wave 0] region 3 formation=Grid layers=1
[wave 0] region 0: cap=11 share=5 placed=5
[wave 0] region 1: cap=11 share=4 placed=4
[wave 0] region 2: cap=33 share=14 placed=14
[wave 0] region 3: cap=33 share=14 placed=14
[wave 0] depth back=[.Strep = 0, .Staph = 0, .Ecoli = 4, .Pseudomonas = 5] front=[.Strep = 2, .Staph = 4, .Ecoli = 5, .Pseudomonas = 3]
[wave 0] activate regions=4 total=37 borrowed=0
[wave 0] return: slot=2 species=Pseudomonas buffs=1
[wave 0] return: slot=3 species=Ecoli buffs=1
[wave 0] return: slot=12 species=Strep buffs=1
[wave 0] return: slot=13 species=Strep buffs=1
[wave 0] return: slot=14 species=Strep buffs=1
[wave 0] return: slot=15 species=Ecoli buffs=1
[wave 0] return: slot=16 species=Strep buffs=1
[wave 0] return: slot=17 species=Staph buffs=1
[wave 0] return: slot=18 species=Staph buffs=1
[wave 0] return: slot=23 species=Staph buffs=1
[wave 0] return: slot=27 species=Strep buffs=1
[wave 0] return: slot=29 species=Pseudomonas buffs=1
[wave 0] return: slot=32 species=Staph buffs=1
[wave 0] return: slot=33 species=Ecoli buffs=1
```

## Fix: carve-swallow
```bash
$ timeout 3 /tmp/opencode/abx --debug --seed 1 --level 4 --waves 1 --formation grid+circle+line
[seed] run=1
[regions] level=4 count=1 target=1
[region 0] x=64.0 y=18.0 w=512.0 h=90.0
[wave 0] region 0 entry=(690, 59.76)
[wave 0] formation forced=Grid
[wave 0] region 0 formation=Grid layers=3
[wave 0] region 0 layer 1 empty after carve
[wave 0] region 0: cap=23 share=11 placed=11
[wave 0] region 0 layer 0 kind=Grid cap=18 share=8 placed=8
[wave 0] region 0 layer 1 kind=Circle cap=0 share=0 placed=0
[wave 0] region 0 layer 2 kind=Line cap=5 share=3 placed=3
[wave 0] depth back=[.Strep = 3, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 3, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=1 total=11 borrowed=0
$ timeout 3 /tmp/opencode/abx --debug --seed 1 --level 21 --waves 1 (seed 1)
[wave 0] region 0 formation=Circle
[wave 0] region 1 pattern=circle_grid
[wave 0] region 1 pattern=circle_grid rejected (layer 0 empty after carve)
[wave 0] region 1 formation=Line
[wave 0] region 2 pattern=circle_grid
[wave 0] region 2 formation=Circle layers=2
[wave 0] region 3 formation=Grid
[wave 0] region 4 formation=Sine
[wave 0] region 2 layer 0 kind=Circle cap=10 share=5 placed=5
[wave 0] region 2 layer 1 kind=Grid cap=6 share=3 placed=3
[wave 0] depth back=[.Strep = 5, .Staph = 2, .Ecoli = 4, .Pseudomonas = 3] front=[.Strep = 1, .Staph = 3, .Ecoli = 4, .Pseudomonas = 2]
[wave 0] activate regions=5 total=46 borrowed=0
$ timeout 3 /tmp/opencode/abx --debug --seed 3 --level 21 --waves 1 (seed 3)
[wave 0] region 0 pattern=grid_circle
[wave 0] region 0 pattern=grid_circle rejected (layer 0 empty after carve)
[wave 0] region 0 formation=Circle
[wave 0] region 1 formation=Semicircle
[wave 0] region 2 formation=Line
[wave 0] region 3 formation=Sine
[wave 0] region 4 pattern=grid_circle
[wave 0] region 4 pattern=grid_circle rejected (layer 0 empty after carve)
[wave 0] region 4 formation=Line
[wave 0] depth back=[.Strep = 3, .Staph = 0, .Ecoli = 3, .Pseudomonas = 7] front=[.Strep = 3, .Staph = 4, .Ecoli = 4, .Pseudomonas = 0]
[wave 0] activate regions=5 total=45 borrowed=0
$ timeout 3 /tmp/opencode/abx --debug --seed 1 --level 4 --waves 1 --formation grid+circle (A4 regression)
[seed] run=1
[regions] level=4 count=1 target=1
[region 0] x=64.0 y=18.0 w=512.0 h=90.0
[wave 0] region 0 entry=(690, 59.76)
[wave 0] formation forced=Grid
[wave 0] region 0 formation=Grid layers=2
[wave 0] region 0: cap=35 share=11 placed=11
[wave 0] region 0 layer 0 kind=Grid cap=18 share=6 placed=6
[wave 0] region 0 layer 1 kind=Circle cap=17 share=5 placed=5
[wave 0] depth back=[.Strep = 2, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0] front=[.Strep = 2, .Staph = 0, .Ecoli = 0, .Pseudomonas = 0]
[wave 0] activate regions=1 total=11 borrowed=0
```

## Cleanup: code review A-C
```bash
$ timeout 3 /tmp/opencode/abx --debug --seed 1 --level 16 --waves 1 --formation grid (C1 regression)
[wave 0] depth back=[.Strep = 2, .Staph = 0, .Ecoli = 3, .Pseudomonas = 5] front=[.Strep = 3, .Staph = 2, .Ecoli = 2, .Pseudomonas = 2]
[wave 0] activate regions=4 total=34 borrowed=0
$ timeout 3 /tmp/opencode/abx --debug --seed 1 --level 4 --waves 1 --formation grid+circle (A4 regression)
[wave 0] region 0 formation=Grid layers=2
[wave 0] region 0: cap=35 share=11 placed=11
[wave 0] region 0 layer 0 kind=Grid cap=18 share=6 placed=6
[wave 0] region 0 layer 1 kind=Circle cap=17 share=5 placed=5
[wave 0] activate regions=1 total=11 borrowed=0
$ diff /tmp/opencode/cl1.log /tmp/opencode/cl2.log && echo DETERMINISTIC
DETERMINISTIC
```
