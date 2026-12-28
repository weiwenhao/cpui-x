# Benchmark

cpui-x against [CPUI](https://github.com/DEEIX-AI/cpui) 0.4.3, measured on 2026-12-29 on a Mac mini M4 and on a Core i5-10500 with Linux. cpui-x was built with nax [#437](https://github.com/naxlang/nax/pull/437), merged into `master` the day before.

- **Speed**: the time to handle the input of a frame, lay it out and draw it at 800×600 points and twice that many pixels, the median of 240 frames, in µs.
- **Start**: from starting the process to the end of its first frame, without a window, in ms.
- **Memory**: the peak footprint on macOS and the peak resident set on Linux, in MB.
- **CPU**: the CPU time of all threads while the screen draws 60 frames a second, in percent of one core.

## Screens of applications

The 46 screens in [screens.x](screens.x) are written line by line the same in Rust, in [cpui](cpui). Start and memory are CPUI / cpui-x.

| | M4 | i5 |
|---|---:|---:|
| Speed, geometric mean | 4.6× | 4.7× |
| Screens slower than in CPUI | 0 | 0 |
| Start, geometric mean | 0.45× | 0.31× |
| Memory, geometric mean | 0.91× | 0.81× |
| CPU at 60 frames a second, geometric mean | 0.47× | 0.42× |
| Program, without the names of functions | 3.0 MB, CPUI 3.4 MB | 4.4 MB, CPUI 5.1 MB |
| Build from nothing | 1.2 s, CPUI 41.8 s | 2.3 s, CPUI 79.5 s |

On the M4 the 13 screens without Chinese have the same pixels as CPUI's. In the others the edges of Chinese characters differ slightly, in at most 1 % of the pixels of the frames looked at and by 4 of 255 on average: CPUI has macOS draw the glyphs of PingFang, cpui-x draws them itself. On Linux most screens differ, because the two pick other weights of the system's fonts there.

The peak resident set on Linux counts the pixels of cpui-x twice once a screen has scrolled: they are one piece of memory that is mapped a second time behind itself.

An animation that leaves most of its time idle is drawn by one thread, which costs less than four. On the M4 macOS runs such a program on its efficiency cores: `chart path` keeps a core busier than in CPUI (50 % against 40 %), for a twentieth of the energy.

<details>
<summary>All 46 screens</summary>

| Screen | M4: CPUI | cpui-x | faster | start | memory | i5: CPUI | cpui-x | faster | start | memory |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| launcher type | 376 | 38.7 | 9.7× | 8.4 / 3.4 | 15 / 13 | 1399 | 114 | 12.3× | 13.9 / 3.7 | 24 / 17 |
| launcher select | 114 | 49.6 | 2.3× | 8.4 / 3.3 | 15 / 12 | 330 | 135 | 2.4× | 14.0 / 3.7 | 23 / 17 |
| chat append | 302 | 43.1 | 7.0× | 9.3 / 4.0 | 18 / 17 | 948 | 91.6 | 10.3× | 13.7 / 4.6 | 28 / 29 |
| log tail | 305 | 24.5 | 12.5× | 9.1 / 3.6 | 19 / 16 | 1038 | 65.5 | 15.8× | 16.1 / 4.0 | 28 / 28 |
| dashboard live | 351 | 63.2 | 5.6× | 9.8 / 4.5 | 18 / 16 | 568 | 167 | 3.4× | 15.8 / 6.5 | 28 / 22 |
| dashboard idle | 27.8 | 4.6 | 6.0× | 9.7 / 4.5 | 17 / 15 | 70.3 | 10.4 | 6.8× | 15.8 / 6.4 | 27 / 21 |
| table scroll | 318 | 76.0 | 4.2× | 10.2 / 4.7 | 18 / 17 | 1026 | 210 | 4.9× | 15.7 / 6.2 | 29 / 31 |
| table hover | 147 | 32.3 | 4.6× | 10.1 / 4.6 | 18 / 16 | 316 | 69.6 | 4.5× | 15.7 / 6.5 | 29 / 23 |
| table resort | 409 | 202 | 2.0× | 10.4 / 4.7 | 20 / 18 | 1224 | 530 | 2.3× | 15.9 / 6.3 | 31 / 25 |
| settings toggle | 231 | 39.4 | 5.9× | 8.9 / 3.9 | 17 / 15 | 532 | 118 | 4.5× | 13.4 / 4.7 | 26 / 20 |
| tabs switch | 219 | 89.6 | 2.4× | 8.9 / 4.0 | 17 / 16 | 623 | 228 | 2.7× | 13.4 / 4.9 | 28 / 22 |
| text new | 304 | 80.5 | 3.8× | 8.6 / 3.5 | 21 / 16 | 645 | 211 | 3.1× | 13.0 / 3.8 | 30 / 21 |
| text rewrap | 202 | 3.0 | 67.3× | 9.0 / 3.7 | 17 / 15 | 388 | 11.4 | 34.0× | 12.8 / 3.8 | 27 / 21 |
| text counter | 7.9 | 5.1 | 1.5× | 8.7 / 3.7 | 17 / 15 | 20.3 | 15.6 | 1.3× | 12.8 / 3.9 | 27 / 20 |
| text sizes | 361 | 130 | 2.8× | 11.6 / 5.7 | 23 / 20 | 1062 | 202 | 5.3× | 17.6 / 11.8 | 31 / 26 |
| rich text | 347 | 120 | 2.9× | 9.3 / 4.0 | 19 / 17 | 1026 | 308 | 3.3× | 14.7 / 5.0 | 29 / 23 |
| editor type | 488 | 14.2 | 34.4× | 10.2 / 4.0 | 17 / 16 | 1192 | 55.0 | 21.7× | 15.3 / 4.7 | 27 / 21 |
| editor select | 553 | 16.5 | 33.5× | 9.9 / 4.0 | 17 / 15 | 1337 | 56.0 | 23.9× | 15.2 / 4.7 | 27 / 21 |
| images scroll | 1003 | 76.3 | 13.1× | 9.5 / 4.0 | 18 / 17 | 2316 | 179 | 12.9× | 15.2 / 5.3 | 27 / 28 |
| images resize | 2282 | 498 | 4.6× | 7.6 / 3.5 | 24 / 23 | 9465 | 1313 | 7.2× | 20.0 / 4.3 | 28 / 24 |
| icons recolor | 403 | 144 | 2.8× | 5.6 / 3.3 | 16 / 15 | 1027 | 340 | 3.0× | 12.5 / 3.3 | 23 / 17 |
| cards hover | 274 | 52.9 | 5.2× | 11.2 / 4.9 | 17 / 15 | 868 | 134 | 6.5× | 19.1 / 7.3 | 27 / 21 |
| cards full | 1425 | 150 | 9.5× | 11.2 / 4.9 | 17 / 15 | 4803 | 290 | 16.5× | 19.3 / 7.3 | 27 / 21 |
| gradients | 4294 | 257 | 16.7× | 9.2 / 3.3 | 15 / 14 | 14933 | 656 | 22.8× | 26.3 / 4.5 | 22 / 16 |
| opacity fade | 1057 | 117 | 9.0× | 10.3 / 4.6 | 17 / 15 | 2063 | 263 | 7.8× | 17.1 / 6.8 | 28 / 21 |
| board zoom | 914 | 273 | 3.3× | 9.9 / 4.5 | 20 / 20 | 3129 | 533 | 5.9× | 15.2 / 6.1 | 30 / 25 |
| chart path | 12658 | 740 | 17.1× | 18.1 / 3.8 | 17 / 17 | 17518 | 1378 | 12.7× | 29.8 / 4.2 | 25 / 20 |
| loading | 336 | 40.9 | 8.2× | 5.4 / 2.5 | 15 / 14 | 668 | 103 | 6.5× | 11.4 / 2.0 | 23 / 17 |
| dialog toggle | 1014 | 198 | 5.1× | 9.8 / 4.5 | 17 / 16 | 2311 | 416 | 5.6× | 15.7 / 6.4 | 29 / 24 |
| menu hover | 24.2 | 12.0 | 2.0× | 5.3 / 2.8 | 16 / 15 | 59.4 | 35.9 | 1.7× | 11.0 / 2.0 | 23 / 18 |
| toasts | 31.0 | 20.0 | 1.6× | 9.9 / 4.4 | 18 / 16 | 83.4 | 50.5 | 1.7× | 15.7 / 6.4 | 28 / 22 |
| accordion toggle | 174 | 32.3 | 5.4× | 8.3 / 3.6 | 17 / 15 | 283 | 76.9 | 3.7× | 12.5 / 3.7 | 27 / 21 |
| combobox filter | 32.1 | 17.6 | 1.8× | 6.0 / 2.7 | 16 / 15 | 60.0 | 52.2 | 1.1× | 11.3 / 2.0 | 24 / 18 |
| slider drag | 31.2 | 11.0 | 2.8× | 5.2 / 2.7 | 15 / 14 | 70.1 | 35.2 | 2.0× | 11.1 / 2.0 | 23 / 17 |
| split drag | 187 | 60.7 | 3.1× | 9.3 / 3.9 | 17 / 16 | 621 | 200 | 3.1× | 13.0 / 4.0 | 27 / 22 |
| calendar months | 44.1 | 33.8 | 1.3× | 5.9 / 3.3 | 16 / 15 | 126 | 88.2 | 1.4× | 11.8 / 2.9 | 24 / 18 |
| color picker | 310 | 66.9 | 4.6× | 5.4 / 2.7 | 16 / 15 | 619 | 179 | 3.5× | 11.1 / 1.8 | 24 / 18 |
| reorder drag | 88.1 | 37.0 | 2.4× | 6.0 / 3.1 | 16 / 15 | 210 | 86.6 | 2.4× | 12.1 / 3.0 | 23 / 18 |
| tree toggle | 176 | 100 | 1.7× | 5.9 / 3.3 | 16 / 16 | 498 | 257 | 1.9× | 12.5 / 3.2 | 23 / 19 |
| widgets scroll | 432 | 143 | 3.0× | 11.2 / 5.5 | 19 / 19 | 983 | 342 | 2.9× | 17.0 / 9.2 | 31 / 34 |
| theme switch | 326 | 118 | 2.8× | 9.9 / 4.5 | 17 / 16 | 1000 | 246 | 4.1× | 15.7 / 6.5 | 28 / 22 |
| layout resize | 330 | 121 | 2.7× | 9.6 / 4.6 | 18 / 16 | 962 | 310 | 3.1× | 15.1 / 6.1 | 28 / 22 |
| widgets more | 705 | 279 | 2.5× | 11.1 / 6.0 | 20 / 21 | 2169 | 724 | 3.0× | 17.5 / 10.4 | 29 / 28 |
| panels cycle | 7.2 | 2.9 | 2.5× | 9.2 / 3.9 | 17 / 16 | 19.0 | 9.0 | 2.1× | 12.9 / 3.9 | 27 / 22 |
| drag drop | 44.5 | 17.6 | 2.5× | 6.5 / 3.4 | 16 / 14 | 166 | 47.5 | 3.5× | 11.8 / 2.7 | 23 / 18 |
| label select | 18.3 | 4.8 | 3.8× | 9.0 / 3.8 | 17 / 15 | 40.9 | 13.2 | 3.1× | 13.1 / 3.8 | 27 / 20 |

</details>

## A window

[window.x](window.x) opens a window of 800×600 points with a few widgets, on the M4. The time ends when the window is on the screen; memory and CPU time are those of the process 0.6 s later.

| | CPUI | cpui-x |
|---|---:|---:|
| On the screen | 173 ms | 132 ms |
| Memory | 23.4 MB | 21.4 MB |
| CPU time | 133 ms | 117 ms |

An empty window of AppKit takes 127 ms.

## Scenes of CPUI's own benchmark

[cpui_bench.x](cpui_bench.x) has the 14 scenes of `cpui-bench`: 6.7× on the M4 and 7.1× on the i5, geometric means. 6K is a window of 5528×3320 pixels.

<details>
<summary>All 14 scenes</summary>

| Scene | M4: CPUI | cpui-x | faster | i5: CPUI | cpui-x | faster |
|---|---:|---:|---:|---:|---:|---:|
| idle frame 800×600 | 3.0 | 1.2 | 2.5× | 6.0 | 3.6 | 1.6× |
| hover 800×600 | 10.0 | 4.6 | 2.2× | 30.0 | 15.3 | 2.0× |
| typing 800×600 | 47.0 | 12.3 | 3.8× | 115 | 38.6 | 3.0× |
| full frame 800×600 | 113 | 16.0 | 7.1× | 277 | 40.8 | 6.8× |
| Arabic full frame 800×600 | 148 | 32.7 | 4.5× | 449 | 68.2 | 6.6× |
| list scroll 800×600 | 183 | 20.0 | 9.2× | 598 | 60.8 | 9.8× |
| tree scroll 10,000 rows | 638 | 277 | 2.3× | 1332 | 548 | 2.4× |
| open select 1,000 options | 42.0 | 13.2 | 3.2× | 100 | 33.9 | 3.0× |
| typing 10,000-line input | 829 | 58.8 | 14.1× | 1267 | 115 | 11.0× |
| list scroll 6K | 1068 | 49.6 | 21.5× | 4434 | 158 | 28.1× |
| list full frame 6K | 1064 | 139 | 7.6× | 4580 | 297 | 15.4× |
| subpixel list frame 6K | 1146 | 145 | 7.9× | 4850 | 345 | 14.1× |
| cards scroll 800×600 | 298 | 25.5 | 11.7× | 505 | 62.3 | 8.1× |
| cards scroll 6K | 1525 | 41.0 | 37.2× | 6804 | 126 | 54.1× |

</details>

## Running it

The source of CPUI 0.4.3 is needed, and its packages downloaded once with `cargo fetch`.

```bash
mkdir -p build

# the 46 screens: one round takes about a minute
benchmark/cpui/build.sh <CPUI source> build/cpui
nax build --ldflags "-s -no_exported_symbols" -o build/screens benchmark/screens.x      # Linux: --ldflags "-s"
python3 benchmark/screens.py 1 build/cpui/target/release/ui-scenes build/screens        # ONLY=0,3,7 takes some of them

# the time to build them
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
