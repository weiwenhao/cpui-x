# 60 scenes, another round (2026-12-28)

The 46 screens of applications and the 14 older scenes, all of them in one run on each
machine: "before" is 63ff04e, "now" the round of changes this file was committed with, both built by the same compiler (nax PR
#426 at 8d9ba279). Rust is cpui 0.4.3. M4 is a Mac mini with 16 GB, i5 an i5-10500 with Linux. Three rounds, five for the 14
scenes, the programs taking turns; medians. The means are geometric.

| | M4 before | M4 now | i5 before | i5 now |
|---|---:|---:|---:|---:|
| 46 screens, speed against Rust | 2.07x | 3.30x | 2.13x | 3.22x |
| 14 scenes, speed against Rust | 4.50x | 5.26x | 4.65x | 5.39x |
| screens slower than Rust | 0 | 0 | 3 | 2 |
| processor time of all threads against before, 46 and 14 | 1 | 0.75, 0.88 | 1 | 0.79, 0.86 |
| start to first frame against Rust | 1.04x | 0.97x | 0.82x | 0.55x |
| peak memory against Rust | 1.12x | 1.01x | 0.96x | 0.90x |
| program, MB (Rust 3.40 and 5.06) | 4.27 | 4.35 | 5.53 | 5.64 |

For the last four rows less is better. Memory is the footprint on the M4 and the resident set on the i5.

Pixels: every frame of all 60 scenes is as before on both machines, and on the M4 the 46 screens are as Rust draws them. On the
i5 most differ from Rust's, before as well: the two find other font weights there.

Slower than Rust, both on the i5: `combobox_filter` (0.86) and `text_counter` (0.88).

What got slower than before by more than 5 %, time of a frame:

- M4: the Arabic full frame 1.25 times, `text_rewrap` 1.19, an idle frame 1.07 (0.1 us), `accordion_toggle` 1.06, typing and `tree_toggle` 1.05.
- i5: typing 1.20 times, `text_rewrap` 1.12, `combobox_filter` 1.11, the Arabic full frame 1.07, `accordion_toggle` 1.06, list scroll 1.05.

More threads draw large changes now, so some screens take more processor time than before though they are done sooner:
`board_zoom` 1.48 times, `dialog_toggle` 1.39, `theme_switch` 1.31, `cards_full` 1.27, `text_sizes` 1.20 (M4). A frame is only
split when it is worth 1.5 ms of drawing.

## What was done

- Rows of a text are compared with those of the frame before, and only those that differ are drawn again; long inputs keep their
  lines in a gap buffer.
- Two node lists are brought back into step after nodes come and go, so what is behind them is not drawn again. Content that
  moved up or down without a scroll area is moved as pixels.
- Up to 12 rectangles a frame, drawn together, in bands by several threads; masks, round corners, gradients, images and paths too.
- Paths are filled by rows, without a mask of the whole path.
- Subtrees with icons, images, canvases and floating nodes can be taken over from the frame before.
- Lines of text are kept as coverage, a byte a pixel, in one block; two caches of pixels are gone.
- On macOS the window's surface is drawn into directly, as Rust does.
- Fonts of other scripts are opened when a character needs them.

## Checks

- `tests/damage_random_test.x`: random trees and edits, drawn in part and drawn whole, at five scales, with one thread and four.
  With 8 other seeds of 40,000 steps each nothing differs on the M4. On the i5 one place of 4 pixels does, before as well: a dot
  below a letter that reaches out of its box.
- All tests with the compiler of PR #426 after its merge with nax master: 324 pass on the M4 and 3 do not, on the
  i5 315 pass and 12 do not, all of them as before, most for fonts of macOS. Built with that compiler the 60 scenes keep their pixels.
- Not tried: Windows, and a processor without AVX2.

## The 46 screens

Microseconds a frame.

| | M4 Rust | before | now | Rust / now | i5 Rust | before | now | Rust / now |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `launcher_type` | 391 | 182 | 53.4 | 7.32x | 1399 | 531 | 172 | 8.15x |
| `launcher_select` | 124 | 78.5 | 61.1 | 2.04x | 336 | 183 | 153 | 2.19x |
| `chat_append` | 321 | 170 | 55.7 | 5.77x | 847 | 349 | 128 | 6.61x |
| `log_tail` | 329 | 48.9 | 46.5 | 7.08x | 1074 | 110 | 112 | 9.61x |
| `dashboard_live` | 329 | 104 | 91.7 | 3.59x | 571 | 262 | 227 | 2.52x |
| `dashboard_idle` | 30.2 | 18.8 | 6.7 | 4.51x | 69.7 | 42.0 | 16.3 | 4.28x |
| `table_scroll` | 337 | 168 | 97.4 | 3.46x | 934 | 461 | 270 | 3.46x |
| `table_hover` | 162 | 51.6 | 43.3 | 3.74x | 309 | 105 | 89.7 | 3.44x |
| `table_resort` | 444 | 307 | 311 | 1.43x | 1187 | 711 | 723 | 1.64x |
| `settings_toggle` | 227 | 60.1 | 44.2 | 5.14x | 541 | 172 | 137 | 3.96x |
| `tabs_switch` | 228 | 121 | 105 | 2.17x | 605 | 305 | 279 | 2.17x |
| `text_new` | 313 | 172 | 149 | 2.10x | 639 | 334 | 344 | 1.86x |
| `text_rewrap` | 202 | 40.1 | 47.7 | 4.25x | 395 | 130 | 145 | 2.72x |
| `text_counter` | 8.1 | 7.6 | 7.5 | 1.08x | 19.6 | 23.4 | 22.3 | 0.88x |
| `text_sizes` | 378 | 334 | 174 | 2.18x | 946 | 708 | 348 | 2.72x |
| `rich_text` | 377 | 235 | 237 | 1.59x | 1031 | 538 | 557 | 1.85x |
| `editor_type` | 507 | 275 | 25.8 | 19.64x | 1357 | 423 | 86.6 | 15.67x |
| `editor_select` | 578 | 295 | 34.7 | 16.67x | 1483 | 497 | 102 | 14.52x |
| `images_scroll` | 1048 | 279 | 116 | 9.04x | 2303 | 639 | 279 | 8.26x |
| `images_resize` | 2366 | 520 | 535 | 4.43x | 9477 | 2040 | 2050 | 4.62x |
| `icons_recolor` | 431 | 296 | 191 | 2.26x | 1039 | 712 | 484 | 2.14x |
| `cards_hover` | 283 | 106 | 94.3 | 3.00x | 864 | 282 | 247 | 3.50x |
| `cards_full` | 1499 | 425 | 162 | 9.24x | 4817 | 1024 | 350 | 13.75x |
| `gradients` | 4566 | 946 | 264 | 17.31x | 14895 | 2865 | 695 | 21.43x |
| `opacity_fade` | 1115 | 481 | 142 | 7.86x | 2250 | 1070 | 356 | 6.33x |
| `board_zoom` | 953 | 755 | 320 | 2.98x | 3220 | 2789 | 1007 | 3.20x |
| `chart_path` | 12704 | 3704 | 964 | 13.18x | 17542 | 6513 | 1828 | 9.60x |
| `loading` | 316 | 60.4 | 48.7 | 6.48x | 674 | 108 | 108 | 6.24x |
| `dialog_toggle` | 1084 | 659 | 276 | 3.92x | 2428 | 1485 | 664 | 3.65x |
| `menu_hover` | 24.5 | 21.0 | 20.9 | 1.17x | 59.7 | 55.5 | 52.4 | 1.14x |
| `toasts` | 34.8 | 23.5 | 24.6 | 1.41x | 79.6 | 55.1 | 56.5 | 1.41x |
| `accordion_toggle` | 174 | 36.0 | 38.0 | 4.59x | 288 | 80.5 | 85.2 | 3.38x |
| `combobox_filter` | 30.9 | 26.8 | 27.2 | 1.14x | 60.9 | 64.1 | 71.1 | 0.86x |
| `slider_drag` | 33.0 | 16.5 | 14.2 | 2.32x | 71.0 | 46.6 | 43.4 | 1.64x |
| `split_drag` | 205 | 109 | 114 | 1.80x | 684 | 308 | 286 | 2.39x |
| `calendar_months` | 47.2 | 38.4 | 39.5 | 1.19x | 124 | 94.9 | 96.0 | 1.30x |
| `color_picker` | 301 | 188 | 81.9 | 3.67x | 608 | 456 | 199 | 3.06x |
| `reorder_drag` | 88.3 | 61.5 | 43.9 | 2.01x | 209 | 105 | 107 | 1.95x |
| `tree_toggle` | 192 | 132 | 139 | 1.37x | 489 | 331 | 339 | 1.44x |
| `widgets_scroll` | 462 | 307 | 198 | 2.34x | 1022 | 786 | 496 | 2.06x |
| `theme_switch` | 352 | 261 | 121 | 2.90x | 978 | 517 | 252 | 3.89x |
| `layout_resize` | 350 | 183 | 179 | 1.95x | 971 | 450 | 435 | 2.23x |
| `widgets_more` | 752 | 480 | 354 | 2.12x | 2143 | 1152 | 890 | 2.41x |
| `panels_cycle` | 7.3 | 6.0 | 3.5 | 2.09x | 18.7 | 19.2 | 10.3 | 1.82x |
| `drag_drop` | 44.5 | 23.5 | 23.8 | 1.87x | 165 | 64.6 | 65.7 | 2.51x |
| `label_select` | 18.2 | 10.6 | 9.5 | 1.92x | 40.4 | 27.2 | 27.8 | 1.45x |

## The 14 scenes

Microseconds a frame.

| | M4 Rust | before | now | Rust / now | i5 Rust | before | now | Rust / now |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| idle frame 800×600 | 3.0 | 1.4 | 1.5 | 2.06x | 6.4 | 4.3 | 4.5 | 1.43x |
| hover 800×600 | 10.0 | 5.5 | 4.9 | 2.03x | 29.4 | 17.3 | 15.7 | 1.87x |
| typing 800×600 | 47.0 | 13.8 | 14.5 | 3.25x | 114 | 40.8 | 49.1 | 2.33x |
| full frame 800×600 | 119 | 17.0 | 16.5 | 7.19x | 266 | 43.4 | 43.0 | 6.20x |
| Arabic full frame 800×600 | 145 | 29.2 | 36.5 | 3.97x | 443 | 54.9 | 58.8 | 7.54x |
| list scroll 800×600 | 217 | 27.2 | 27.7 | 7.83x | 532 | 73.7 | 77.7 | 6.84x |
| tree scroll 10,000 rows | 685 | 424 | 343 | 2.00x | 1280 | 871 | 693 | 1.85x |
| open select 1,000 options | 46.0 | 40.9 | 41.1 | 1.12x | 101 | 92.9 | 95.6 | 1.05x |
| typing 10,000-line input | 843 | 690 | 95.3 | 8.85x | 1265 | 1122 | 188 | 6.72x |
| list scroll 6K | 1129 | 71.2 | 65.0 | 17.37x | 4356 | 180 | 189 | 23.06x |
| list full frame 6K | 1065 | 147 | 150 | 7.11x | 4342 | 428 | 338 | 12.84x |
| subpixel list frame 6K | 1147 | 149 | 147 | 7.82x | 4664 | 428 | 384 | 12.14x |
| cards scroll 800×600 | 301 | 40.5 | 38.7 | 7.78x | 507 | 93.5 | 95.4 | 5.31x |
| cards scroll 6K | 1533 | 59.2 | 55.7 | 27.52x | 5605 | 166 | 162 | 34.69x |
