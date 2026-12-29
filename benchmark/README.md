# Benchmark

cpui-x against [CPUI](https://github.com/DEEIX-AI/cpui) 0.4.3, measured on 2026-12-29 on a Mac mini M4 and on a Core i5-10500 with Linux. cpui-x was built with nax [#437](https://github.com/naxlang/nax/pull/437), merged into `master` the day before.

- **Speed**: the time to handle the input of a frame, lay it out and draw it at 800×600 points and twice that many pixels, the median of 240 frames, in µs.
- **Start**: from starting the process to the end of its first frame, without a window, in ms.
- **Memory**: the peak footprint on macOS and the peak resident set on Linux, in MB.
- **CPU**: the CPU time of all threads while the screen draws 60 frames a second, in percent of one core.

## Screens of applications

The 46 screens in [screens.x](screens.x) are written line by line the same in Rust, in [cpui](cpui).

<table>
  <tr><th rowspan="2"></th><th colspan="2">Mac mini M4</th><th colspan="2">Core i5-10500, Linux</th></tr>
  <tr><th>CPUI</th><th>cpui-x</th><th>CPUI</th><th>cpui-x</th></tr>
  <tr><td>Frame</td><td align="right">227 µs</td><td align="right">49 µs</td><td align="right">593 µs</td><td align="right">128 µs</td></tr>
  <tr><td>Start</td><td align="right">8.7 ms</td><td align="right">3.9 ms</td><td align="right">14.7 ms</td><td align="right">4.5 ms</td></tr>
  <tr><td>Memory</td><td align="right">17.4 MB</td><td align="right">15.8 MB</td><td align="right">26.5 MB</td><td align="right">21.3 MB</td></tr>
  <tr><td>CPU at 60 fps</td><td align="right">9.2%</td><td align="right">4.3%</td><td align="right">5.3%</td><td align="right">2.2%</td></tr>
  <tr><td>Size, hello world</td><td align="right">2.8 MB</td><td align="right">2.5 MB</td><td align="right">8.0 MB</td><td align="right">3.6 MB</td></tr>
  <tr><td>Size, 46 screens</td><td align="right">3.4 MB</td><td align="right">3.0 MB</td><td align="right">5.1 MB</td><td align="right">4.3 MB</td></tr>
  <tr><td>Build, hello world</td><td align="right">32.1 s</td><td align="right">0.7 s</td><td align="right">92.1 s</td><td align="right">1.7 s</td></tr>
  <tr><td>Build, 46 screens</td><td align="right">39.8 s</td><td align="right">0.9 s</td><td align="right">82.7 s</td><td align="right">2.1 s</td></tr>
</table>

The first four rows are geometric means over the screens. The hello world is [hello.x](hello.x), a window with a line of text. Programs are built from nothing, as they are released, without the names of functions.

The 46 screens are drawn without a window. The hello world of CPUI has one, and on Linux with it the code for X11, Wayland, screen readers and dialogs, of which cpui-x has Wayland only: that is why it is larger there than the 46 screens.

On the M4 the 13 screens without Chinese have the same pixels as CPUI's. In the others the edges of Chinese characters differ slightly, in at most 1 % of the pixels of the frames looked at and by 4 of 255 on average: CPUI has macOS draw the glyphs of PingFang, cpui-x draws them itself. On Linux most screens differ, because the two pick other weights of the system's fonts there.

The peak resident set on Linux counts the pixels of cpui-x twice once a screen has scrolled: they are one piece of memory that is mapped a second time behind itself.

An animation that leaves most of its time idle is drawn by one thread, which costs less than four. On the M4 macOS runs such a program on its efficiency cores: `chart path` keeps a core busier than in CPUI (50 % against 40 %), for a twentieth of the energy.

<details>
<summary>All 46 screens</summary>

Start and memory are CPUI / cpui-x.

| Screen | M4: CPUI | cpui-x | faster | start | memory | i5: CPUI | cpui-x | faster | start | memory |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| launcher type | 375 | 38.8 | 9.7× | 8.9 / 3.4 | 15 / 12 | 1384 | 114 | 12.2× | 13.4 / 3.7 | 24 / 17 |
| launcher select | 114 | 50.0 | 2.3× | 8.6 / 3.4 | 15 / 12 | 332 | 138 | 2.4× | 13.5 / 3.7 | 23 / 17 |
| chat append | 304 | 41.5 | 7.3× | 9.1 / 4.0 | 18 / 17 | 847 | 87.1 | 9.7× | 14.0 / 4.6 | 28 / 29 |
| log tail | 302 | 24.3 | 12.4× | 8.8 / 3.6 | 19 / 16 | 1048 | 63.6 | 16.5× | 16.1 / 3.9 | 29 / 28 |
| dashboard live | 311 | 62.9 | 4.9× | 10.0 / 4.5 | 18 / 17 | 566 | 168 | 3.4× | 15.9 / 6.4 | 28 / 22 |
| dashboard idle | 27.8 | 4.6 | 6.0× | 9.8 / 4.5 | 17 / 15 | 69.9 | 10.3 | 6.8× | 15.9 / 6.3 | 27 / 21 |
| table scroll | 313 | 75.8 | 4.1× | 10.1 / 4.6 | 18 / 17 | 950 | 219 | 4.3× | 15.8 / 6.3 | 29 / 31 |
| table hover | 149 | 32.6 | 4.6× | 10.3 / 4.6 | 18 / 16 | 303 | 73.8 | 4.1× | 15.7 / 6.3 | 29 / 23 |
| table resort | 407 | 201 | 2.0× | 10.2 / 4.7 | 20 / 17 | 1215 | 525 | 2.3× | 15.7 / 6.3 | 31 / 25 |
| settings toggle | 227 | 37.1 | 6.1× | 8.8 / 4.0 | 17 / 15 | 534 | 113 | 4.7× | 13.5 / 4.6 | 26 / 20 |
| tabs switch | 219 | 90.5 | 2.4× | 8.9 / 4.1 | 17 / 16 | 612 | 215 | 2.9× | 13.4 / 4.9 | 27 / 22 |
| text new | 300 | 79.2 | 3.8× | 8.7 / 3.6 | 21 / 16 | 643 | 199 | 3.2× | 12.8 / 3.8 | 30 / 21 |
| text rewrap | 201 | 3.0 | 67.0× | 8.9 / 3.7 | 17 / 15 | 389 | 11.3 | 34.4× | 12.7 / 3.8 | 27 / 20 |
| text counter | 7.9 | 5.1 | 1.5× | 8.6 / 3.7 | 17 / 15 | 19.5 | 15.7 | 1.2× | 12.9 / 3.9 | 27 / 20 |
| text sizes | 352 | 130 | 2.7× | 11.9 / 5.9 | 23 / 20 | 967 | 207 | 4.7× | 17.5 / 11.6 | 31 / 26 |
| rich text | 346 | 121 | 2.9× | 9.4 / 3.9 | 19 / 17 | 1114 | 311 | 3.6× | 14.6 / 5.1 | 29 / 23 |
| editor type | 478 | 14.4 | 33.2× | 9.9 / 4.0 | 17 / 15 | 1368 | 54.1 | 25.3× | 15.0 / 4.6 | 27 / 21 |
| editor select | 561 | 16.6 | 33.8× | 9.9 / 4.0 | 17 / 15 | 1352 | 55.5 | 24.4× | 15.5 / 4.6 | 27 / 21 |
| images scroll | 993 | 75.8 | 13.1× | 9.6 / 4.2 | 18 / 17 | 2327 | 189 | 12.3× | 15.0 / 5.2 | 27 / 29 |
| images resize | 2209 | 498 | 4.4× | 7.6 / 3.7 | 24 / 23 | 9504 | 1338 | 7.1× | 19.9 / 4.4 | 27 / 24 |
| icons recolor | 409 | 145 | 2.8× | 5.9 / 3.3 | 16 / 15 | 1006 | 310 | 3.2× | 12.9 / 3.2 | 23 / 17 |
| cards hover | 272 | 52.2 | 5.2× | 11.4 / 4.9 | 17 / 15 | 872 | 140 | 6.2× | 19.0 / 7.3 | 27 / 21 |
| cards full | 1425 | 148 | 9.6× | 11.3 / 5.0 | 17 / 15 | 4799 | 285 | 16.8× | 19.5 / 7.3 | 27 / 21 |
| gradients | 4314 | 256 | 16.8× | 9.1 / 3.4 | 15 / 14 | 15022 | 657 | 22.9× | 26.6 / 4.5 | 22 / 16 |
| opacity fade | 1045 | 115 | 9.1× | 10.7 / 4.6 | 17 / 15 | 2061 | 264 | 7.8× | 17.2 / 6.8 | 27 / 21 |
| board zoom | 902 | 268 | 3.4× | 9.8 / 4.4 | 21 / 19 | 3131 | 531 | 5.9× | 15.3 / 6.1 | 29 / 24 |
| chart path | 12644 | 738 | 17.1× | 18.2 / 3.8 | 17 / 17 | 17791 | 1390 | 12.8× | 29.6 / 4.3 | 25 / 20 |
| loading | 294 | 40.5 | 7.3× | 5.4 / 2.7 | 15 / 14 | 673 | 101 | 6.7× | 11.4 / 1.9 | 22 / 17 |
| dialog toggle | 1012 | 198 | 5.1× | 9.9 / 4.6 | 17 / 16 | 2353 | 476 | 4.9× | 15.8 / 6.4 | 30 / 23 |
| menu hover | 24.0 | 12.0 | 2.0× | 5.5 / 2.9 | 16 / 14 | 60.4 | 35.1 | 1.7× | 11.1 / 2.0 | 23 / 18 |
| toasts | 34.3 | 21.0 | 1.6× | 9.9 / 4.4 | 17 / 16 | 81.3 | 50.4 | 1.6× | 15.5 / 6.5 | 28 / 22 |
| accordion toggle | 170 | 32.6 | 5.2× | 8.7 / 3.6 | 17 / 15 | 283 | 77.5 | 3.7× | 12.6 / 3.8 | 27 / 21 |
| combobox filter | 31.1 | 17.6 | 1.8× | 5.5 / 2.8 | 16 / 15 | 60.3 | 53.3 | 1.1× | 11.0 / 2.0 | 23 / 18 |
| slider drag | 31.2 | 10.7 | 2.9× | 5.4 / 2.9 | 15 / 14 | 71.4 | 36.5 | 2.0× | 11.2 / 2.1 | 23 / 17 |
| split drag | 187 | 58.8 | 3.2× | 9.0 / 3.7 | 18 / 16 | 640 | 203 | 3.2× | 13.3 / 4.1 | 27 / 22 |
| calendar months | 43.7 | 33.4 | 1.3× | 5.7 / 3.2 | 16 / 15 | 128 | 89.8 | 1.4× | 11.7 / 2.9 | 24 / 18 |
| color picker | 283 | 67.0 | 4.2× | 5.1 / 2.7 | 16 / 15 | 545 | 178 | 3.1× | 11.1 / 1.9 | 24 / 18 |
| reorder drag | 87.6 | 36.1 | 2.4× | 6.0 / 3.0 | 16 / 15 | 215 | 89.0 | 2.4× | 12.0 / 3.0 | 23 / 17 |
| tree toggle | 177 | 106 | 1.7× | 5.8 / 3.1 | 16 / 16 | 482 | 265 | 1.8× | 12.1 / 3.2 | 24 / 19 |
| widgets scroll | 437 | 143 | 3.1× | 11.3 / 5.5 | 19 / 19 | 975 | 348 | 2.8× | 17.1 / 9.4 | 31 / 34 |
| theme switch | 337 | 117 | 2.9× | 11.6 / 4.5 | 17 / 16 | 1038 | 240 | 4.3× | 16.2 / 6.5 | 28 / 22 |
| layout resize | 332 | 121 | 2.7× | 9.6 / 4.4 | 18 / 16 | 1010 | 319 | 3.2× | 15.2 / 6.1 | 28 / 22 |
| widgets more | 706 | 279 | 2.5× | 10.9 / 6.0 | 20 / 20 | 2223 | 724 | 3.1× | 17.3 / 10.4 | 29 / 26 |
| panels cycle | 6.6 | 2.9 | 2.3× | 8.8 / 3.8 | 17 / 16 | 18.8 | 9.0 | 2.1× | 13.2 / 3.9 | 27 / 22 |
| drag drop | 44.4 | 17.2 | 2.6× | 5.4 / 3.3 | 16 / 14 | 168 | 46.9 | 3.6× | 11.6 / 2.7 | 23 / 17 |
| label select | 18.5 | 4.5 | 4.1× | 8.6 / 3.6 | 17 / 15 | 40.8 | 13.3 | 3.1× | 12.8 / 3.8 | 27 / 20 |

</details>

## A window

[window.x](window.x) opens a window of 800×600 points with a few widgets, on the M4. The time ends when the window is on the screen; memory and CPU time are those of the process 0.6 s later.

| | CPUI | cpui-x |
|---|---:|---:|
| On the screen | 170 ms | 133 ms |
| Memory | 23.4 MB | 21.4 MB |
| CPU time | 131 ms | 118 ms |

An empty window of AppKit takes 127 ms.

## Scenes of CPUI's own benchmark

[cpui_bench.x](cpui_bench.x) has the 14 scenes of `cpui-bench`: 6.6× on the M4 and 7.1× on the i5, geometric means. 6K is a window of 5528×3320 pixels.

<details>
<summary>All 14 scenes</summary>

| Scene | M4: CPUI | cpui-x | faster | i5: CPUI | cpui-x | faster |
|---|---:|---:|---:|---:|---:|---:|
| idle frame 800×600 | 3.0 | 1.2 | 2.4× | 6.0 | 3.6 | 1.7× |
| hover 800×600 | 10.0 | 4.8 | 2.1× | 30.0 | 15.0 | 2.0× |
| typing 800×600 | 47.0 | 12.4 | 3.8× | 114 | 38.7 | 2.9× |
| full frame 800×600 | 116 | 15.8 | 7.3× | 262 | 41.0 | 6.4× |
| Arabic full frame 800×600 | 141 | 32.6 | 4.3× | 437 | 71.0 | 6.2× |
| list scroll 800×600 | 182 | 19.8 | 9.2× | 543 | 59.6 | 9.1× |
| tree scroll 10,000 rows | 644 | 277 | 2.3× | 1281 | 542 | 2.4× |
| open select 1,000 options | 42.0 | 13.1 | 3.2× | 102 | 34.2 | 3.0× |
| typing 10,000-line input | 828 | 58.7 | 14.1× | 1282 | 119 | 10.8× |
| list scroll 6K | 1069 | 53.2 | 20.1× | 4714 | 162 | 29.0× |
| list full frame 6K | 1062 | 139 | 7.6× | 4928 | 296 | 16.6× |
| subpixel list frame 6K | 1147 | 144 | 8.0× | 4929 | 346 | 14.2× |
| cards scroll 800×600 | 296 | 25.8 | 11.5× | 508 | 61.9 | 8.2× |
| cards scroll 6K | 1515 | 41.0 | 36.9× | 6825 | 128 | 53.4× |

</details>

## Running it

The source of CPUI 0.4.3 is needed, and its packages downloaded once with `cargo fetch`.

```bash
mkdir -p build

# the 46 screens: one round takes about a minute
benchmark/cpui/build.sh <CPUI source> build/cpui
nax build --ldflags "-s -no_exported_symbols" -o build/screens benchmark/screens.x      # Linux: --ldflags "-s"
python3 benchmark/screens.py 1 build/cpui/target/release/ui-scenes build/screens        # ONLY=0,3,7 takes some of them

# the time to build them and the hello world, and how large they are
python3 benchmark/build_time.py 3 build/cpui "$(command -v nax)"

# the 14 scenes; cpui-bench is built with `cargo build --release -p cpui-bench` in the source of CPUI
nax build -o build/cpui_bench benchmark/cpui_bench.x
RUST_BENCH=<CPUI source>/target/release/cpui-bench python3 benchmark/cpui_bench.py 5 build/cpui_bench

# how busy they keep the processor at 60 frames a second: one round takes about seven minutes
python3 benchmark/cpu.py 1 build/cpui/target/release/ui-scenes build/screens

# the window (macOS)
nax build --ldflags "-s -no_exported_symbols" -o build/window benchmark/window.x
python3 benchmark/window.py 15 build/cpui/target/release/window build/window
```

A single round is noisy: repeat a screen that stands out before drawing conclusions from it.
