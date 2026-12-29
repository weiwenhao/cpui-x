<div align="center">
  <h1>cpui-x</h1>
  <p>Native desktop apps in <a href="https://github.com/naxlang/nax">nax</a>, drawn on the CPU.</p>
  <p>
    <a href="#quick-start">Quick start</a> ·
    <a href="#widgets">Widgets</a> ·
    <a href="examples">Examples</a> ·
    <a href="benchmark">Benchmark</a> ·
    <a href="README_CN.md">简体中文</a>
  </p>
  <p><a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0-blue.svg" alt="License"></a></p>
</div>

cpui-x is a UI library for desktop applications. It needs no GPU: a small window takes 16 MB of memory, and its program is 3 MB. Its interface and look follow [CPUI](https://github.com/DEEIX-AI/cpui), which is written in Rust.

<p>
  <img src="docs/images/gallery-light.png" width="49%" alt="The widget gallery in the light theme">
  <img src="docs/images/gallery-dark.png" width="49%" alt="The widget gallery in the dark theme">
</p>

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
npkg sync      # comes with nax; downloads cpui-x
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

[nacoo](https://github.com/weiwenhao/nacoo), a launcher for macOS, is an application written with cpui-x.

## Performance

CPUI 0.4.3 and cpui-x, on the same 46 screens of tables, editors, charts and dialogs:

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

The first four rows are geometric means over the screens, and no screen is slower than in CPUI. Builds start from nothing. On Linux CPUI's hello world also holds what cpui-x does not have yet, such as X11. Every screen, and how to run it: [benchmark](benchmark).

## Platforms

| Platform | Status |
|---|---|
| macOS, Apple silicon | Verified |
| Windows, x64 | Experimental: builds, but the latest changes have not been run there |
| Linux, x64 | Windows on Wayland, tried on GNOME, KDE and Hyprland, with IBus and Fcitx5 for Chinese; no X11, file dialogs or drag and drop from other programs |

cpui-x is young, and names and functions still change.

## Contributing

Contributions are welcome. [CONTRIBUTING.md](CONTRIBUTING.md) describes the folders and how to run the tests.

## Acknowledgements

cpui-x would not exist without [CPUI](https://github.com/DEEIX-AI/cpui). Text and images rest on ports of [HarfRust](https://github.com/harfbuzz/harfrust), [Skrifa](https://github.com/googlefonts/fontations), [zeno](https://github.com/dfrg/zeno), [zune-jpeg](https://github.com/etemesi254/zune-image) and [image-webp](https://github.com/image-rs/image-webp); see [THIRD_PARTY.md](THIRD_PARTY.md).

## License

Licensed under the [Apache License 2.0](LICENSE); see [NOTICE](NOTICE). cpui-x is a separate project, neither made nor endorsed by the authors of CPUI.
