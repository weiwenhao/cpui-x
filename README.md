<h1 align="center">
  <img src="docs/images/logo.svg" alt="" width="128" height="128"><br>
  CPUI-X
</h1>

<p align="center">
  Native desktop apps in <a href="https://github.com/naxlang/nax">nax</a>, drawn on the CPU. Fast, lightweight, and open source.
</p>

<p align="center">
  <a href="#performance"><strong>Performance</strong></a> ·
  <a href="#quick-start"><strong>Quick start</strong></a> ·
  <a href="#widgets"><strong>Widgets</strong></a> ·
  <a href="examples"><strong>Examples</strong></a> ·
  <a href="README_CN.md"><strong>简体中文</strong></a>
</p>

<p align="center">
  <a href="https://github.com/weiwenhao/cpui-x/tags"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/RELEASE-v0.3.0.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=lu:Tag&amp;valueColor=60A5FA"><img alt="Release v0.3.0" src="https://shieldcn.dev/badge/RELEASE-v0.3.0.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=lu:Tag&amp;valueColor=2563EB"></picture></a>
  <a href="https://github.com/naxlang/nax"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/NAX-%3E%200.8.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=lu:Braces&amp;valueColor=FB923C"><img alt="nax &gt; 0.8" src="https://shieldcn.dev/badge/NAX-%3E%200.8.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=lu:Braces&amp;valueColor=EA580C"></picture></a>
  <a href="LICENSE"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/LICENSE-Apache--2.0.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=lu:Scale"><img alt="License: Apache-2.0" src="https://shieldcn.dev/badge/LICENSE-Apache--2.0.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=lu:Scale"></picture></a>
  <br>
  <a href="#platforms"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/macOS.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=apple"><img alt="macOS" src="https://shieldcn.dev/badge/macOS.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=apple"></picture></a>
  <a href="#platforms"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/Linux.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=linux"><img alt="Linux" src="https://shieldcn.dev/badge/Linux.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=linux"></picture></a>
  <a href="#platforms"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/Windows.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=lu:Grid2X2"><img alt="Windows" src="https://shieldcn.dev/badge/Windows.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=lu:Grid2X2"></picture></a>
</p>

<p align="center">
  <img src="docs/images/gallery.jpg" alt="The widget gallery, half in the light theme and half in the dark one">
</p>

CPUI-X is a high-performance native UI library for desktop applications. It renders entirely on the CPU and requires no GPU, for faster startup, lower memory usage and smaller binaries, with one consistent native experience on macOS, Linux and Windows. Its API and visual style follow [CPUI](https://github.com/DEEIX-AI/cpui), written in Rust.

## Performance

CPUI 0.4.3 and CPUI-X on 46 identical screens, covering tables, editors, charts and dialogs.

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

Rendered offscreen; geometric means over the 46 screens. CPU usage is of a single core, build time is of a full build. Full results and method: [benchmark](benchmark).

## Features

- **High-performance rendering.** Incremental redraw renders only the regions that changed; a static interface costs no drawing at all.
- **Low footprint.** Startup in milliseconds, low memory usage, and a single executable of a few megabytes.
- **Native.** Compiled to machine code, with no browser engine or script runtime. Windows, input methods, the clipboard, file dialogs and notifications use the system's own interfaces.
- **Cross-platform.** One codebase for macOS, Linux and Windows.
- **Builds in seconds.** A full build of a complete application takes seconds.
- **Immediate mode.** The interface is a function of application state, with nothing to synchronize: `if ui.button('Save').clicked()` is a complete event handler.
- **Chained styling.** Compose layout and appearance with `.p(24.0).gap(12.0)`. Light and dark themes are built in.
- **Multilingual text.** Chinese, Japanese, Korean, Arabic, Hebrew and Indic scripts, emoji, and bidirectional text.
- **Rich widgets.** More than 50 widgets and 300 icons, including tables, trees, virtual lists, date and color pickers, dialogs and menus.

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
nax build -o build/gallery examples/gallery.x    # widget gallery
nax build -o build/counter examples/counter.x    # quick start example
nax build -o build/list examples/list.x          # virtual list of 100,000 rows
```

[nacoo](https://github.com/weiwenhao/nacoo), a launcher for macOS, is an application written with CPUI-X.

## Platforms

| Platform | Window system |
|---|---|
| macOS | AppKit |
| Linux | Wayland |
| Windows | Win32 |

## Contributing

Contributions are welcome. [CONTRIBUTING.md](CONTRIBUTING.md) describes the folders and how to run the tests.

## Acknowledgements

Text and images rest on ports of [HarfRust](https://github.com/harfbuzz/harfrust), [Skrifa](https://github.com/googlefonts/fontations), [zeno](https://github.com/dfrg/zeno), [zune-jpeg](https://github.com/etemesi254/zune-image) and [image-webp](https://github.com/image-rs/image-webp); see [THIRD_PARTY.md](THIRD_PARTY.md).

## License

Licensed under the [Apache License 2.0](LICENSE); see [NOTICE](NOTICE).
