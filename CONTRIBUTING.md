# Contributing

Bug reports, fixes and new widgets are welcome. For a larger change, open an issue first, so that we can agree on it before you write it.

## Folders

| Folder | Contents |
|---|---|
| `src/core` | the interface: widgets, layout, input, themes, windows and accessibility |
| `src/render` | drawing: shapes, text, images, and the regions of a frame that changed |
| `src/font` | font files, hinting, shaping and bidirectional text |
| `src/image` | PNG, JPEG and WebP |
| `src/simd` | instructions of the processors that nax has no name for |
| `src/icons` | the built-in icons |
| `src/desktop`, `src/notify` | tray icons, global shortcuts, single instance; notifications |
| `src/testkit` | what the tests share: a window without a screen, pictures to compare with |
| `objc` | Objective-C and the frameworks of macOS for nax, a [package of its own](objc) |
| `tests` | the tests, in folders by what they test; `integration` and `unit` follow those of CPUI |
| `examples`, `benchmark` | programs to try, and the comparison with CPUI |
| `scripts` | running the tests, and writing the generated files |

`core` is built on `render`, `font`, `image`, `icons` and `simd`; `render` on `font`, `image` and `simd`; `image` on `simd`; `font`, `icons` and `simd` on nothing else here. Nothing below `core` may use it.

A folder is a module: `import cpui.src.render`. Files of one module see each other's names without an import. Names that other modules use are `pub`. A file for one system begins with `#!target darwin` and has the system in its name, as in `tray_platform_darwin.x`.

## Tests

```bash
scripts/test.sh                            # all of them, in under a minute
TEST_FILTER='widgets_*' scripts/test.sh    # those in tests/widgets
```

`NAX_BIN` names another compiler, and `TEST_GROUP=20` builds smaller programs where memory is short. Tests that begin with `#!target darwin` run on macOS alone. `scripts/test-wayland.sh` tries windows on Linux in a small compositor of its own; it needs the development files of Wayland. All tests have to pass before a change is merged.

A change to drawing or layout should keep the pixels it does not mean to change, and should not make anything slower: [benchmark](benchmark) compares two builds for both, with `python3 benchmark/screens.py 1 <before> <after>`.

## Still to do on each platform

- macOS: Intel processors
- Linux: X11, file dialogs, and drag and drop from other programs
- Windows: a run of the latest changes, which so far have only been compiled there

## Generated files

- `src/image/jpeg_asm.x`, below its heading "(generated)": `scripts/gen/jpeg.py`
- `src/font/autohint_styles.x`: `scripts/gen/autohint_styles.py`
- the shaping of text is compared with HarfRust by `scripts/harfrust/check.sh`
