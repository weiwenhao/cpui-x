# cpui-x

A library for desktop programs in [nax](https://github.com/naxlang/nax). It draws with the processor alone, without a GPU, and
redraws only what changed. It is based on [CPUI](https://github.com/DEEIX-AI/cpui), which is written in Rust: the interface of the
library, its widgets, layout and look follow CPUI, the hot loops are written anew in the inline assembly of nax.

```nax
import cpui.core as core

// A window with a button that counts.

pub type counter_t:core.app_t = struct {
    int count
}

pub fn counter_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_fill().p(24.0).gap(14.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.heading('Counter').show()
        var label = ui.text_mark()
        ui.write_str('Clicked ')
        ui.write_int(self.count)
        if ui.button_written(label).primary().response().clicked { self.count += 1 }
    })
}

fn main() {
    var app = counter_t{}
    core.app_run(core.options_new('Counter').size(320.0, 200.0), core.app_runner_app_for(&app))
}
```

## Compared with CPUI

46 screens of applications (lists, tables, editors, charts, dialogs), measured against CPUI 0.4.3 on 2026-12-28:

| | Mac mini M4 | i5-10500, Linux |
|---|---:|---:|
| speed of a frame, mean | 4.51x | 4.53x |
| start to the first frame | 0.90 of its time | 0.39 |
| peak memory | 1.00 | 0.81 |
| size of the program | 3.05 MB for 3.40 | 4.33 MB for 5.06 |
| building it from nothing | 1.2 s for 41.8 | 2.5 s for 79.5 |

No screen is slower than in CPUI. On the M4 the frames that were compared have the same pixels; on Linux most differ from CPUI's, as the
two pick other weights of a font there. Numbers and method are in [docs/bench](docs/bench).

## Where it runs

| | windows and input | drawing without a window |
|---|---|---|
| macOS, Apple silicon | yes | yes |
| Windows, x64 | yes; its last changes were compiled, not run there | yes |
| Linux, x64 | not yet | yes |

It is young: names and functions still change. Not there yet are finding fonts by name on Linux and Windows, and a window on Linux.

## Build

It needs nax from its master branch. Put cpui-x beside your program and name it in `package.toml`:

```toml
[dependencies]
cpui = { type = "local", version = "v0.3.0", path = "../cpui-x" }
```

```bash
npkg sync                                                                             # again whenever cpui-x changed
nax build --ldflags "-s -no_exported_symbols -framework AppKit" -o program main.x     # macOS
nax build --ldflags "-s" -o program main.x                                            # Linux, Windows
```

`npkg` comes with nax. The folder has to be called `cpui-x`. For the examples in it: `npkg sync` on macOS, elsewhere there is no need,
then `nax build -o counter examples/counter/main.x`.

`-s -no_exported_symbols` leaves the names of functions out of the program. `-framework AppKit` opens a window 0.5 to 0.8 ms sooner;
a program without windows is better off without it.

## objc

[objc](objc) is a package of its own in this repository: Objective-C and the frameworks of macOS for nax, called with their types. cpui-x
makes its windows on macOS with it; other systems do not need it, and no program needs Xcode for it.

## Tests

```bash
scripts/test.sh                        # all of them: 33 s on a Mac mini M4, 50 s on an i5-10500
TEST_FILTER='it_*' scripts/test.sh     # some of them
```

`NAX_BIN` names the compiler, `TEST_GROUP=20` builds smaller programs where memory is short. Tests named `*_test.darwin.x` run on macOS
alone: they need its fonts, or test what other systems do not have yet.

## License

Apache License 2.0, like CPUI. See [LICENSE](LICENSE), [NOTICE](NOTICE) and [THIRD_PARTY.md](THIRD_PARTY.md).

cpui-x is a project of its own. It is not CPUI, and the authors of CPUI neither make nor endorse it.
