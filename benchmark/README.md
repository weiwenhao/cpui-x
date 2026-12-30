# Benchmark

CPUI-X against [CPUI](https://github.com/DEEIX-AI/cpui) 0.4.3, measured on 2026-12-30 on a Mac mini M4 and on a Core i5-10500 with Linux. CPUI-X was built with nax `c25c943`, its `master` of that day.

- **Speed**: the time to handle the input of a frame, lay it out and draw it at 800×600 points and twice that many pixels, the median of 240 frames, in µs.
- **Start**: from starting the process to the end of its first frame, without a window, in ms.
- **Memory**: the peak footprint on macOS and the peak resident set on Linux, in MB.
- **CPU**: the CPU time of all threads while the screen draws 60 frames a second, in percent of one core.

## Screens of applications

The 46 screens in [screens.x](screens.x) are written line by line the same in Rust, in [cpui](cpui).

**Mac mini M4**

| | CPUI | CPUI-X | |
|---|---:|---:|---:|
| Frame rate | 4,340 FPS | **20,200 FPS** | x4.7 |
| Startup time | 8.7 ms | **4.0 ms** | x2.2 |
| Memory usage | 17.4 MB | **15.4 MB** | x1.1 |
| CPU usage at 60 FPS | 10.2% | **5.1%** | x2.0 |
| Program size | 3.4 MB | **2.8 MB** | x1.2 |
| Build time | 39.8 s | **1.0 s** | x40 |

**Core i5-10500, Linux**

| | CPUI | CPUI-X | |
|---|---:|---:|---:|
| Frame rate | 1,700 FPS | **7,910 FPS** | x4.7 |
| Startup time | 14.6 ms | **4.5 ms** | x3.3 |
| Memory usage | 26.5 MB | **20.8 MB** | x1.3 |
| CPU usage at 60 FPS | 5.1% | **2.1%** | x2.5 |
| Program size | 5.1 MB | **4.1 MB** | x1.2 |
| Build time | 82.7 s | **2.3 s** | x36 |

The first four rows are geometric means over the screens. They are drawn without a window: the frame rate, one second divided by the median time of a frame, does not wait for the display, and the startup time, up to the end of the first frame, leaves out what the system takes to open a window. Memory usage is the peak. CPU usage is that of one core. Program size and build time, from nothing, are those of the program with the 46 screens, built as it is released, without the names of functions.

A hello world, [hello.x](hello.x), is a window with a line of text: 2.8 MB in CPUI and 2.4 MB in CPUI-X on the M4, 8.0 MB and 3.4 MB on the i5. On Linux CPUI's window brings the code for X11, Wayland, screen readers and dialogs, of which CPUI-X has Wayland only.

On the M4 the 13 screens without Chinese have the same pixels as CPUI's. In the others the edges of Chinese characters differ slightly, in at most 1 % of the pixels of the frames looked at and by 4 of 255 on average: CPUI has macOS draw the glyphs of PingFang, CPUI-X draws them itself. On Linux most screens differ, because the two pick other weights of the system's fonts there.

The peak resident set on Linux counts the pixels of CPUI-X twice once a screen has scrolled: they are one piece of memory that is mapped a second time behind itself.

An animation that leaves most of its time idle is drawn by one thread, which costs less than four. On the M4 macOS runs such a program on its efficiency cores: `chart path` keeps a core busier than in CPUI (54 % against 40 %), for a twentieth of the energy.

<details>
<summary>All 46 screens</summary>

The columns CPUI and CPUI-X are the median time of a frame in µs. Start, in ms, and memory, in MB, are CPUI / CPUI-X.

| Screen | M4: CPUI | CPUI-X | faster | start | memory | i5: CPUI | CPUI-X | faster | start | memory |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| launcher type | 376 | 38.4 | 9.8× | 8.7 / 3.5 | 15 / 12 | 1384 | 110 | 12.6× | 13.8 / 3.7 | 24 / 17 |
| launcher select | 114 | 49.2 | 2.3× | 8.4 / 3.3 | 14 / 12 | 331 | 139 | 2.4× | 13.7 / 3.7 | 23 / 16 |
| chat append | 305 | 41.2 | 7.4× | 9.2 / 4.0 | 18 / 17 | 859 | 92.4 | 9.3× | 13.6 / 4.6 | 28 / 29 |
| log tail | 303 | 24.1 | 12.6× | 9.3 / 3.7 | 19 / 16 | 1039 | 67.0 | 15.5× | 15.8 / 3.9 | 28 / 28 |
| dashboard live | 348 | 63.4 | 5.5× | 10.0 / 4.7 | 18 / 16 | 576 | 169 | 3.4× | 15.5 / 6.4 | 28 / 22 |
| dashboard idle | 27.8 | 4.7 | 5.9× | 9.9 / 4.6 | 17 / 15 | 70.0 | 10.2 | 6.9× | 15.1 / 6.5 | 27 / 20 |
| table scroll | 316 | 78.0 | 4.1× | 10.1 / 4.8 | 18 / 16 | 923 | 218 | 4.2× | 15.9 / 6.3 | 29 / 30 |
| table hover | 149 | 32.0 | 4.7× | 10.2 / 4.7 | 18 / 16 | 310 | 70.2 | 4.4× | 15.7 / 6.3 | 29 / 22 |
| table resort | 426 | 198 | 2.2× | 10.3 / 4.8 | 20 / 17 | 1168 | 510 | 2.3× | 15.9 / 6.3 | 31 / 25 |
| settings toggle | 225 | 37.2 | 6.0× | 9.0 / 4.0 | 17 / 14 | 524 | 110 | 4.8× | 13.4 / 4.6 | 26 / 19 |
| tabs switch | 220 | 90.2 | 2.4× | 8.8 / 4.0 | 17 / 16 | 613 | 234 | 2.6× | 13.4 / 5.0 | 27 / 22 |
| text new | 304 | 78.8 | 3.9× | 8.7 / 3.7 | 21 / 15 | 647 | 208 | 3.1× | 12.9 / 3.8 | 30 / 21 |
| text rewrap | 200 | 3.0 | 66.8× | 8.6 / 3.7 | 17 / 15 | 389 | 10.7 | 36.4× | 12.7 / 3.7 | 27 / 20 |
| text counter | 8.0 | 5.0 | 1.6× | 8.9 / 3.8 | 17 / 15 | 19.7 | 15.4 | 1.3× | 12.8 / 3.9 | 27 / 20 |
| text sizes | 353 | 130 | 2.7× | 11.9 / 5.9 | 23 / 19 | 918 | 194 | 4.7× | 17.5 / 11.7 | 32 / 26 |
| rich text | 346 | 118 | 2.9× | 9.4 / 4.2 | 19 / 16 | 1035 | 297 | 3.5× | 14.7 / 5.0 | 29 / 23 |
| editor type | 495 | 14.3 | 34.6× | 9.8 / 3.9 | 17 / 15 | 1210 | 55.2 | 21.9× | 15.3 / 4.6 | 27 / 20 |
| editor select | 606 | 16.6 | 36.5× | 11.5 / 4.0 | 17 / 15 | 1323 | 55.9 | 23.7× | 15.2 / 4.8 | 27 / 20 |
| images scroll | 992 | 75.5 | 13.1× | 9.4 / 4.2 | 18 / 17 | 2280 | 174 | 13.1× | 14.8 / 5.0 | 27 / 28 |
| images resize | 2212 | 494 | 4.5× | 7.6 / 3.6 | 24 / 23 | 9423 | 1290 | 7.3× | 19.7 / 4.2 | 27 / 23 |
| icons recolor | 404 | 148 | 2.7× | 6.1 / 3.3 | 16 / 14 | 1003 | 343 | 2.9× | 12.6 / 3.3 | 23 / 16 |
| cards hover | 272 | 53.6 | 5.1× | 11.3 / 5.0 | 17 / 15 | 882 | 134 | 6.6× | 19.1 / 7.2 | 27 / 20 |
| cards full | 1430 | 152 | 9.4× | 11.2 / 5.1 | 17 / 15 | 4794 | 279 | 17.2× | 19.2 / 7.4 | 27 / 21 |
| gradients | 4286 | 256 | 16.7× | 9.4 / 3.5 | 15 / 14 | 14896 | 658 | 22.6× | 26.3 / 4.4 | 22 / 16 |
| opacity fade | 1031 | 115 | 9.0× | 10.4 / 4.7 | 17 / 15 | 2238 | 293 | 7.6× | 17.4 / 6.7 | 27 / 21 |
| board zoom | 920 | 267 | 3.4× | 11.4 / 4.7 | 21 / 18 | 3172 | 532 | 6.0× | 15.4 / 6.1 | 30 / 24 |
| chart path | 12697 | 768 | 16.5× | 18.3 / 4.0 | 17 / 17 | 17421 | 1372 | 12.7× | 29.8 / 4.1 | 25 / 20 |
| loading | 336 | 40.8 | 8.2× | 5.6 / 2.9 | 15 / 14 | 667 | 99.2 | 6.7× | 11.4 / 1.9 | 23 / 16 |
| dialog toggle | 1034 | 195 | 5.3× | 9.9 / 4.6 | 17 / 16 | 2324 | 404 | 5.8× | 15.8 / 6.7 | 29 / 23 |
| menu hover | 24.3 | 11.8 | 2.1× | 5.3 / 2.9 | 16 / 14 | 59.5 | 35.4 | 1.7× | 11.0 / 2.0 | 23 / 17 |
| toasts | 31.9 | 19.9 | 1.6× | 9.7 / 4.4 | 18 / 16 | 79.4 | 50.9 | 1.6× | 15.6 / 6.4 | 28 / 22 |
| accordion toggle | 170 | 32.4 | 5.3× | 8.7 / 3.5 | 17 / 15 | 283 | 75.0 | 3.8× | 12.6 / 3.8 | 27 / 20 |
| combobox filter | 31.0 | 17.4 | 1.8× | 5.2 / 2.9 | 16 / 15 | 60.7 | 53.1 | 1.1× | 11.1 / 2.0 | 23 / 17 |
| slider drag | 30.8 | 10.5 | 2.9× | 5.4 / 2.8 | 15 / 14 | 71.2 | 35.5 | 2.0× | 11.0 / 2.0 | 23 / 17 |
| split drag | 188 | 60.9 | 3.1× | 9.1 / 4.0 | 17 / 16 | 603 | 194 | 3.1× | 13.1 / 4.0 | 27 / 21 |
| calendar months | 49.7 | 38.2 | 1.3× | 7.0 / 4.4 | 16 / 15 | 127 | 87.2 | 1.5× | 11.7 / 2.9 | 24 / 18 |
| color picker | 309 | 67.2 | 4.6× | 5.0 / 2.7 | 16 / 15 | 633 | 170 | 3.7× | 11.1 / 1.8 | 24 / 18 |
| reorder drag | 87.7 | 36.0 | 2.4× | 5.8 / 3.1 | 16 / 14 | 209 | 83.9 | 2.5× | 12.1 / 3.0 | 23 / 17 |
| tree toggle | 178 | 102 | 1.7× | 5.5 / 3.1 | 16 / 16 | 492 | 255 | 1.9× | 11.8 / 3.2 | 24 / 18 |
| widgets scroll | 452 | 136 | 3.3× | 11.0 / 5.5 | 19 / 18 | 940 | 326 | 2.9× | 17.0 / 9.4 | 31 / 34 |
| theme switch | 334 | 118 | 2.8× | 9.8 / 4.6 | 17 / 15 | 970 | 241 | 4.0× | 15.6 / 6.6 | 28 / 21 |
| layout resize | 333 | 120 | 2.8× | 9.7 / 4.6 | 18 / 16 | 1029 | 308 | 3.3× | 15.1 / 6.0 | 28 / 21 |
| widgets more | 714 | 286 | 2.5× | 10.8 / 6.0 | 20 / 20 | 2197 | 749 | 2.9× | 17.3 / 10.5 | 29 / 26 |
| panels cycle | 6.6 | 2.9 | 2.3× | 8.8 / 3.7 | 17 / 16 | 18.6 | 8.8 | 2.1× | 12.7 / 3.9 | 27 / 22 |
| drag drop | 44.2 | 17.3 | 2.6× | 5.7 / 3.2 | 16 / 14 | 162 | 46.7 | 3.5× | 11.4 / 2.7 | 23 / 17 |
| label select | 18.2 | 4.4 | 4.1× | 8.8 / 3.7 | 17 / 14 | 40.8 | 12.6 | 3.2× | 13.0 / 3.7 | 26 / 19 |

</details>

## A window

[window.x](window.x) opens a window of 800×600 points with a few widgets, on the M4. The time ends when the window is on the screen; memory and CPU time are those of the process 2 s later, when the window rests.

| | CPUI | CPUI-X |
|---|---:|---:|
| On the screen | 171 ms | 130 ms |
| Memory | 23.6 MB | 14.6 MB |
| CPU time | 128 ms | 119 ms |

An empty window of AppKit, made and shown the usual way, takes 174 ms and 13.1 MB.

## Scenes of CPUI's own benchmark

[cpui_bench.x](cpui_bench.x) has the 14 scenes of `cpui-bench`: 6.6× on the M4 and 7.2× on the i5, geometric means. 6K is a window of 5528×3320 pixels.

<details>
<summary>All 14 scenes</summary>

| Scene | M4: CPUI | CPUI-X | faster | i5: CPUI | CPUI-X | faster |
|---|---:|---:|---:|---:|---:|---:|
| idle frame 800×600 | 3.0 | 1.2 | 2.5× | 6.4 | 3.7 | 1.8× |
| hover 800×600 | 10.0 | 4.6 | 2.2× | 30.0 | 14.9 | 2.0× |
| typing 800×600 | 47.0 | 12.1 | 3.9× | 115 | 38.5 | 3.0× |
| full frame 800×600 | 109 | 15.6 | 7.0× | 272 | 41.8 | 6.5× |
| Arabic full frame 800×600 | 141 | 32.4 | 4.4× | 433 | 77.1 | 5.6× |
| list scroll 800×600 | 186 | 19.8 | 9.4× | 540 | 60.8 | 8.9× |
| tree scroll 10,000 rows | 668 | 287 | 2.3× | 1278 | 531 | 2.4× |
| open select 1,000 options | 43.0 | 12.5 | 3.4× | 101 | 33.1 | 3.1× |
| typing 10,000-line input | 830 | 59.1 | 14.0× | 1251 | 118 | 10.6× |
| list scroll 6K | 1067 | 48.7 | 21.9× | 4905 | 157 | 31.2× |
| list full frame 6K | 1061 | 137 | 7.7× | 4985 | 285 | 17.5× |
| subpixel list frame 6K | 1147 | 147 | 7.8× | 5327 | 341 | 15.6× |
| cards scroll 800×600 | 285 | 28.0 | 10.2× | 499 | 61.3 | 8.1× |
| cards scroll 6K | 1551 | 43.5 | 35.7× | 7243 | 125 | 58.1× |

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
