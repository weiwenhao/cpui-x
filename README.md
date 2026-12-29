<h1 align="center">
  <img src="docs/images/logo.svg" alt="" width="128" height="128"><br>
  CPUI-X
</h1>

<p align="center">
  Native desktop apps in <a href="https://github.com/naxlang/nax">nax</a>, drawn on the CPU. Fast, lightweight, and open source.
</p>

<p align="center">
  <a href="#quick-start"><strong>Quick start</strong></a> ·
  <a href="#widgets"><strong>Widgets</strong></a> ·
  <a href="examples"><strong>Examples</strong></a> ·
  <a href="benchmark"><strong>Benchmark</strong></a> ·
  <a href="README_CN.md"><strong>简体中文</strong></a>
</p>

<p align="center">
  <a href="#platforms"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/MACOS-Apple%20silicon.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=apple"><img alt="macOS on Apple silicon" src="https://shieldcn.dev/badge/MACOS-Apple%20silicon.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=apple"></picture></a>
  <a href="#platforms"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/LINUX-Wayland.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=linux&amp;valueColor=FBBF24"><img alt="Linux on Wayland" src="https://shieldcn.dev/badge/LINUX-Wayland.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=linux&amp;valueColor=B45309"></picture></a>
  <a href="#platforms"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/WINDOWS-experimental.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=lu:Grid2X2&amp;valueColor=60A5FA"><img alt="Windows, experimental" src="https://shieldcn.dev/badge/WINDOWS-experimental.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=lu:Grid2X2&amp;valueColor=2563EB"></picture></a>
  <a href="LICENSE"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/LICENSE-Apache--2.0.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=lu:Scale"><img alt="License: Apache-2.0" src="https://shieldcn.dev/badge/LICENSE-Apache--2.0.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=lu:Scale"></picture></a>
</p>

<p align="center">
  <img src="docs/images/gallery.jpg" alt="The widget gallery, half in the light theme and half in the dark one">
</p>

CPUI-X is a UI library for desktop applications. It needs no GPU: a small window takes 16 MB of memory, and its program is 3 MB. Its interface and look follow [CPUI](https://github.com/DEEIX-AI/cpui), which is written in Rust.

## Features

- **Native.** Applications compile to machine code, with no browser or script runtime. Windows, input methods, the clipboard, file dialogs and notifications are those of the operating system.
- **Lightweight.** A small window takes 16 MB of memory and is on screen in about 0.1 s.
- **Fast.** An idle window draws nothing, and a change redraws only the affected region. A full 800×600 frame takes about 0.02 ms on a Mac mini M4, and so does scrolling a list of 100,000 rows.
- **Quick to build.** A program with 46 screens builds from nothing in 0.9 s.
- **Immediate mode.** The interface is a function of the application's state. Widgets return their results where they are called: `if ui.button('Save').clicked()` is a complete click handler.
- **Chained styling.** Layout and appearance are set with methods such as `.p(24.0).gap(12.0)`. Themes come in light and dark.
- **Any script.** Chinese, Japanese, Korean, Arabic, Hebrew and Indic text, emoji, and text from right to left.
- **50+ widgets**, including sortable tables, trees, virtual lists, searchable selects, date and color pickers, dialogs, sheets, menus and toasts.

## Quick start

You need [nax](https://github.com/naxlang/nax) built from `master`; releases up to `weekly.2026.52` are too old.

`package.toml`:

```toml
name = "counter"
version = "0.1.0"
type = "bin"

[dependencies]
cpui = { type = "git", version = "v0.3.0", url = "github.com/weiwenhao/cpui-x" }
```

`main.x`:

```nax
import cpui.src.core

type counter_t:core.app_t = struct {
    int count
    string name
}

pub fn counter_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(24.0).gap(12.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.heading('Counter').show()
        if ui.button('Click').primary().clicked() { self.count += 1 }
        ui.text_input(&self.name).placeholder('Name').show()
        ui.progress(self.count as f64 / 10.0).w(core.sizing_fixed(200.0)).show()
    })
}

fn main() {
    var app = counter_t{}
    core.app_run(core.options_new('Counter').size(320.0, 240.0), core.app_runner_app_for(&app))
}
```

Build and run it:

```bash
npkg sync      # comes with nax; downloads CPUI-X
nax build -o counter main.x
./counter
```

For a release, `--ldflags "-s -no_exported_symbols -framework AppKit"` on macOS and `--ldflags "-s"` elsewhere make the program smaller.

## Widgets

| Group | Widgets |
|---|---|
| Text and display | Text, Rich Text, Icon, Image, Avatar, Badge, Alert, Kbd, Skeleton, Spinner, Progress, Empty, Description List |
| Inputs and controls | Button, Toggle, Checkbox, Radio, Switch, Slider, Range Slider, Color Picker, Number Input, Text Input, Textarea, Select, Combobox, Calendar, Date Picker, Time Input, Segmented |
| Navigation | Tabs, Sidebar Item, Breadcrumb, Steps, Pagination, Collapsible, Accordion |
| Forms | Field, Form |
| Data | List, Table, Tree, Reorderable |
| Popups and menus | Popover, Hover Card, Dialog, Sheet, Drawer, Alert Dialog, Dropdown Menu, Context Menu, Menu Bar, Toast, Tooltip |
| Layout | Row, Column, Flow, Grid, Stack, Container, Card, Resizable, Scroll, Overlay, Floating Panel, Separator, Spacer |
| Custom drawing | Canvas |

There are 300 built-in icons in `cpui.src.icons`. Besides the windows of an application there are tray icons, global shortcuts and single instances in `cpui.src.desktop`, and notifications in `cpui.src.notify`.

<p>
  <img src="docs/images/gallery-light.png" width="49%" alt="The widget gallery in the light theme">
  <img src="docs/images/gallery-dark.png" width="49%" alt="The widget gallery in the dark theme">
</p>

## Examples

```bash
git clone https://github.com/weiwenhao/cpui-x
cd cpui-x
npkg sync
mkdir -p build
nax build -o build/gallery examples/gallery.x    # the widgets on one page, shown above
nax build -o build/counter examples/counter.x    # the program from the quick start
nax build -o build/list examples/list.x          # a list of 100,000 rows
```

[nacoo](https://github.com/weiwenhao/nacoo), a launcher for macOS, is an application written with CPUI-X.

## Performance

CPUI 0.4.3 and CPUI-X, on the same 46 screens of tables, editors, charts and dialogs:

**Mac mini M4**

| | CPUI | CPUI-X | |
|---|---:|---:|---:|
| Frame rate | 4,400 FPS | **20,200 FPS** | x4.6 |
| Startup time | 8.7 ms | **3.9 ms** | x2.2 |
| Memory usage | 17.4 MB | **15.8 MB** | x1.1 |
| CPU usage at 60 FPS | 9.2% | **4.3%** | x2.1 |
| Program size | 3.4 MB | **3.0 MB** | x1.1 |
| Build time | 39.8 s | **0.9 s** | x44 |

**Core i5-10500, Linux**

| | CPUI | CPUI-X | |
|---|---:|---:|---:|
| Frame rate | 1,690 FPS | **7,800 FPS** | x4.6 |
| Startup time | 14.7 ms | **4.5 ms** | x3.3 |
| Memory usage | 26.5 MB | **21.3 MB** | x1.2 |
| CPU usage at 60 FPS | 5.3% | **2.2%** | x2.4 |
| Program size | 5.1 MB | **4.3 MB** | x1.2 |
| Build time | 82.7 s | **2.1 s** | x39 |

The first four rows are geometric means over the screens, and no screen is slower than in CPUI. The screens are drawn without a window: the frame rate does not wait for the display, and the startup time leaves out what the system takes to open a window. CPU usage is that of one core. Program size and build time, from nothing, are those of the program with the 46 screens. Every screen, and how to run it: [benchmark](benchmark).

## Platforms

| Platform | Status |
|---|---|
| macOS, Apple silicon | Verified |
| Windows, x64 | Experimental: builds, but the latest changes have not been run there |
| Linux, x64 | Windows on Wayland, tried on GNOME, KDE and Hyprland, with IBus and Fcitx5 for Chinese; no X11, file dialogs or drag and drop from other programs |

CPUI-X is young, and names and functions still change.

## Contributing

Contributions are welcome. [CONTRIBUTING.md](CONTRIBUTING.md) describes the folders and how to run the tests.

## Acknowledgements

Text and images rest on ports of [HarfRust](https://github.com/harfbuzz/harfrust), [Skrifa](https://github.com/googlefonts/fontations), [zeno](https://github.com/dfrg/zeno), [zune-jpeg](https://github.com/etemesi254/zune-image) and [image-webp](https://github.com/image-rs/image-webp); see [THIRD_PARTY.md](THIRD_PARTY.md).

## License

Licensed under the [Apache License 2.0](LICENSE); see [NOTICE](NOTICE).
