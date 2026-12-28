# Benchmark

cpui-x against [CPUI](https://github.com/DEEIX-AI/cpui) 0.4.3, measured on 2026-12-28 on a Mac mini M4 and on a Core i5-10500 with Linux. cpui-x was built with nax [#437](https://github.com/naxlang/nax/pull/437); with `master` before it the programs are as fast, and about 10 % larger.

- **Speed**: the time to handle the input of a frame, lay it out and draw it at 800×600 points and twice that many pixels, the median of 240 frames, in µs.
- **Start**: from starting the process to the end of its first frame, without a window, in ms.
- **Memory**: the peak footprint on macOS and the peak resident set on Linux, in MB.

## Screens of applications

The 46 screens in [screens.x](screens.x) are written line by line the same in Rust, in [cpui](cpui). Start and memory are CPUI / cpui-x.

| | M4 | i5 |
|---|---:|---:|
| Speed, geometric mean | 4.5× | 4.5× |
| Screens slower than in CPUI | 0 | 0 |
| Start, geometric mean | 0.91× | 0.38× |
| Memory, geometric mean | 1.01× | 0.80× |
| Program, without the names of functions | 3.0 MB, CPUI 3.4 MB | 4.2 MB, CPUI 5.1 MB |
| Build from nothing | 1.2 s, CPUI 41.8 s | 2.3 s, CPUI 79.5 s |

On the M4 all frames that were compared have the same pixels as CPUI's. On Linux most differ, because the two pick other weights of the system's fonts there.

<details>
<summary>All 46 screens</summary>

| Screen | M4: CPUI | cpui-x | faster | start | memory | i5: CPUI | cpui-x | faster | start | memory |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| launcher type | 376 | 38.8 | 9.7× | 8.4 / 9.5 | 15 / 15 | 1407 | 115 | 12.2× | 13.8 / 4.3 | 24 / 17 |
| launcher select | 113 | 50.1 | 2.3× | 8.5 / 9.5 | 14 / 14 | 330 | 139 | 2.4× | 14.0 / 4.3 | 23 / 16 |
| chat append | 305 | 41.8 | 7.3× | 8.9 / 10.7 | 18 / 19 | 846 | 88.8 | 9.5× | 13.8 / 6.1 | 28 / 29 |
| log tail | 303 | 24.4 | 12.4× | 9.0 / 9.9 | 19 / 18 | 1059 | 67.6 | 15.7× | 16.2 / 4.6 | 28 / 28 |
| dashboard live | 348 | 64.4 | 5.4× | 9.6 / 11.5 | 18 / 19 | 589 | 171 | 3.4× | 15.8 / 8.9 | 28 / 23 |
| dashboard idle | 27.7 | 4.5 | 6.2× | 9.6 / 11.4 | 17 / 17 | 70.3 | 10.5 | 6.7× | 15.8 / 8.9 | 27 / 21 |
| table scroll | 313 | 77.2 | 4.1× | 10.0 / 11.5 | 18 / 19 | 894 | 223 | 4.0× | 15.8 / 8.7 | 29 / 31 |
| table hover | 147 | 32.5 | 4.5× | 9.9 / 11.6 | 18 / 18 | 307 | 71.7 | 4.3× | 16.0 / 8.8 | 29 / 23 |
| table resort | 408 | 203 | 2.0× | 9.9 / 11.4 | 19 / 20 | 1201 | 525 | 2.3× | 16.2 / 8.8 | 31 / 24 |
| settings toggle | 226 | 39.3 | 5.7× | 8.7 / 10.3 | 17 / 17 | 541 | 119 | 4.5× | 13.4 / 6.0 | 26 / 20 |
| tabs switch | 219 | 90.2 | 2.4× | 8.7 / 10.3 | 17 / 18 | 622 | 232 | 2.7× | 13.3 / 6.2 | 28 / 22 |
| text new | 300 | 80.8 | 3.7× | 8.6 / 10.0 | 21 / 18 | 644 | 209 | 3.1× | 13.0 / 5.0 | 30 / 22 |
| text rewrap | 199 | 3.0 | 65.3× | 8.4 / 10.1 | 17 / 17 | 394 | 11.2 | 35.1× | 12.9 / 5.0 | 27 / 20 |
| text counter | 7.9 | 5.1 | 1.6× | 8.5 / 10.1 | 17 / 17 | 19.9 | 15.8 | 1.3× | 12.9 / 5.1 | 27 / 20 |
| text sizes | 355 | 130 | 2.7× | 11.7 / 14.1 | 23 / 23 | 977 | 197 | 5.0× | 17.7 / 16.1 | 32 / 27 |
| rich text | 348 | 120 | 2.9× | 9.0 / 10.5 | 19 / 19 | 1045 | 311 | 3.4× | 14.6 / 7.1 | 29 / 22 |
| editor type | 487 | 14.4 | 33.8× | 9.6 / 10.3 | 17 / 18 | 1209 | 54.1 | 22.3× | 15.4 / 6.1 | 27 / 21 |
| editor select | 553 | 16.7 | 33.2× | 9.7 / 10.3 | 17 / 18 | 1345 | 57.4 | 23.4× | 15.4 / 6.0 | 27 / 21 |
| images scroll | 987 | 75.2 | 13.1× | 10.0 / 10.2 | 18 / 19 | 2294 | 186 | 12.3× | 15.0 / 6.1 | 27 / 29 |
| images resize | 2180 | 498 | 4.4× | 7.3 / 3.8 | 24 / 23 | 9392 | 1349 | 7.0× | 20.0 / 5.2 | 27 / 24 |
| icons recolor | 403 | 144 | 2.8× | 5.7 / 3.3 | 16 / 15 | 1064 | 327 | 3.3× | 12.5 / 3.4 | 23 / 17 |
| cards hover | 272 | 52.5 | 5.2× | 10.8 / 12.2 | 17 / 18 | 869 | 134 | 6.5× | 19.2 / 12.2 | 27 / 21 |
| cards full | 1422 | 150 | 9.5× | 11.1 / 12.1 | 17 / 18 | 4813 | 285 | 16.9× | 19.5 / 12.5 | 27 / 21 |
| gradients | 4182 | 257 | 16.3× | 9.4 / 3.5 | 15 / 14 | 14906 | 689 | 21.6× | 26.7 / 4.6 | 22 / 16 |
| opacity fade | 1032 | 116 | 8.9× | 10.2 / 11.4 | 17 / 18 | 2073 | 262 | 7.9× | 17.3 / 9.3 | 27 / 21 |
| board zoom | 911 | 333 | 2.7× | 9.5 / 11.4 | 21 / 22 | 3115 | 961 | 3.2× | 15.4 / 8.7 | 30 / 25 |
| chart path | 12653 | 922 | 13.7× | 17.9 / 4.0 | 17 / 17 | 17257 | 1670 | 10.3× | 29.9 / 4.5 | 25 / 20 |
| loading | 338 | 40.6 | 8.3× | 5.4 / 2.6 | 15 / 14 | 669 | 99.9 | 6.7× | 11.5 / 1.9 | 23 / 17 |
| dialog toggle | 1013 | 243 | 4.2× | 9.6 / 11.4 | 17 / 19 | 2434 | 602 | 4.0× | 15.8 / 8.9 | 29 / 24 |
| menu hover | 24.2 | 11.9 | 2.0× | 5.1 / 2.9 | 16 / 14 | 60.2 | 35.3 | 1.7× | 11.2 / 2.0 | 23 / 19 |
| toasts | 31.1 | 20.0 | 1.6× | 9.9 / 11.4 | 18 / 19 | 80.6 | 51.3 | 1.6× | 15.7 / 9.0 | 28 / 22 |
| accordion toggle | 174 | 32.7 | 5.3× | 8.4 / 9.9 | 17 / 17 | 288 | 76.4 | 3.8× | 12.5 / 4.8 | 27 / 21 |
| combobox filter | 31.1 | 17.9 | 1.7× | 5.4 / 2.9 | 16 / 15 | 60.5 | 52.5 | 1.1× | 11.2 / 2.1 | 23 / 18 |
| slider drag | 32.5 | 10.9 | 3.0× | 5.2 / 2.7 | 15 / 14 | 69.6 | 36.0 | 1.9× | 11.4 / 2.1 | 23 / 17 |
| split drag | 189 | 59.0 | 3.2× | 8.4 / 10.1 | 17 / 19 | 646 | 199 | 3.2× | 13.1 / 5.3 | 27 / 22 |
| calendar months | 44.1 | 33.7 | 1.3× | 5.8 / 3.5 | 16 / 15 | 127 | 89.5 | 1.4× | 11.8 / 3.5 | 24 / 18 |
| color picker | 274 | 67.5 | 4.1× | 5.0 / 2.7 | 16 / 15 | 544 | 178 | 3.0× | 11.2 / 1.9 | 24 / 18 |
| reorder drag | 87.0 | 36.5 | 2.4× | 5.9 / 3.2 | 16 / 15 | 212 | 90.1 | 2.4× | 12.1 / 3.6 | 23 / 17 |
| tree toggle | 175 | 99.8 | 1.8× | 5.7 / 3.5 | 16 / 16 | 512 | 262 | 2.0× | 12.0 / 3.9 | 24 / 19 |
| widgets scroll | 437 | 133 | 3.3× | 10.9 / 12.8 | 19 / 21 | 1066 | 346 | 3.1× | 17.3 / 11.6 | 31 / 34 |
| theme switch | 325 | 118 | 2.8× | 9.7 / 11.5 | 17 / 18 | 996 | 247 | 4.0× | 15.8 / 9.1 | 27 / 22 |
| layout resize | 324 | 122 | 2.7× | 9.2 / 11.2 | 18 / 19 | 957 | 313 | 3.0× | 15.5 / 8.3 | 28 / 22 |
| widgets more | 700 | 274 | 2.6× | 10.7 / 12.7 | 20 / 23 | 2261 | 761 | 3.0× | 17.5 / 12.3 | 29 / 27 |
| panels cycle | 6.8 | 2.8 | 2.4× | 8.5 / 10.3 | 17 / 19 | 18.5 | 9.0 | 2.0× | 12.8 / 5.1 | 27 / 22 |
| drag drop | 44.2 | 17.3 | 2.5× | 5.6 / 3.4 | 16 / 14 | 161 | 48.0 | 3.4× | 11.7 / 3.2 | 23 / 17 |
| label select | 18.7 | 4.5 | 4.2× | 8.5 / 9.9 | 17 / 17 | 40.8 | 13.5 | 3.0× | 13.0 / 5.0 | 27 / 20 |

</details>

## Scenes of CPUI's own benchmark

[cpui_bench.x](cpui_bench.x) has the 14 scenes of `cpui-bench`: 6.1× on the M4 and 6.9× on the i5, geometric means. 6K is a window of 5528×3320 pixels.

<details>
<summary>All 14 scenes</summary>

| Scene | M4: CPUI | cpui-x | faster | i5: CPUI | cpui-x | faster |
|---|---:|---:|---:|---:|---:|---:|
| idle frame 800×600 | 3.0 | 2.9 | 1.0× | 6.2 | 3.4 | 1.8× |
| hover 800×600 | 13.0 | 7.8 | 1.7× | 29.6 | 14.8 | 2.0× |
| typing 800×600 | 51.0 | 12.1 | 4.2× | 114 | 38.1 | 3.0× |
| full frame 800×600 | 113 | 15.6 | 7.3× | 273 | 39.2 | 7.0× |
| Arabic full frame 800×600 | 150 | 32.4 | 4.6× | 436 | 60.2 | 7.2× |
| list scroll 800×600 | 182 | 21.3 | 8.5× | 585 | 60.5 | 9.7× |
| tree scroll 10,000 rows | 612 | 300 | 2.0× | 1256 | 711 | 1.8× |
| open select 1,000 options | 42.0 | 14.0 | 3.0× | 100 | 32.9 | 3.0× |
| typing 10,000-line input | 826 | 58.9 | 14.0× | 1252 | 115 | 10.9× |
| list scroll 6K | 1074 | 57.0 | 18.9× | 4388 | 156 | 28.1× |
| list full frame 6K | 1062 | 140 | 7.6× | 4246 | 295 | 14.4× |
| subpixel list frame 6K | 1149 | 140 | 8.2× | 4494 | 346 | 13.0× |
| cards scroll 800×600 | 300 | 26.2 | 11.4× | 505 | 61.7 | 8.2× |
| cards scroll 6K | 1540 | 40.3 | 38.2× | 5660 | 123 | 46.1× |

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
```

A single round is noisy: repeat a screen that stands out before drawing conclusions from it.
