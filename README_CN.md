<h1 align="center">
  <img src="docs/images/logo.svg" alt="" width="128" height="128"><br>
  CPUI-X
</h1>

<p align="center">
  用 <a href="https://github.com/naxlang/nax">nax</a> 编写原生桌面应用，全部由 CPU 绘制。快速、轻量、开源。
</p>

<p align="center">
  <a href="#性能"><strong>性能</strong></a> ·
  <a href="#快速开始"><strong>快速开始</strong></a> ·
  <a href="#组件"><strong>组件</strong></a> ·
  <a href="examples"><strong>示例</strong></a> ·
  <a href="README.md"><strong>English</strong></a>
</p>

<p align="center">
  <a href="https://github.com/weiwenhao/cpui-x/tags"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/RELEASE-v0.3.0.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=lu:Tag&amp;valueColor=60A5FA"><img alt="Release v0.3.0" src="https://shieldcn.dev/badge/RELEASE-v0.3.0.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=lu:Tag&amp;valueColor=2563EB"></picture></a>
  <a href="https://github.com/naxlang/nax"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/NAX-%3E%200.8.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=lu:Braces&amp;valueColor=FB923C"><img alt="nax &gt; 0.8" src="https://shieldcn.dev/badge/NAX-%3E%200.8.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=lu:Braces&amp;valueColor=EA580C"></picture></a>
  <a href="LICENSE"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/LICENSE-Apache--2.0.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=lu:Scale"><img alt="许可证：Apache-2.0" src="https://shieldcn.dev/badge/LICENSE-Apache--2.0.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=lu:Scale"></picture></a>
  <br>
  <a href="#平台"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/macOS.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=apple"><img alt="macOS" src="https://shieldcn.dev/badge/macOS.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=apple"></picture></a>
  <a href="#平台"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/Linux.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=linux"><img alt="Linux" src="https://shieldcn.dev/badge/Linux.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=linux"></picture></a>
  <a href="#平台"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/Windows.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=lu:Grid2X2"><img alt="Windows" src="https://shieldcn.dev/badge/Windows.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=lu:Grid2X2"></picture></a>
</p>

<p align="center">
  <img src="docs/images/gallery.jpg" alt="组件展示，一半浅色主题，一半深色主题">
</p>

CPUI-X 是面向桌面应用的高性能原生 UI 库。界面完全由 CPU 渲染，无需 GPU，以更快的启动、更低的内存与更小的体积，在 macOS、Linux 和 Windows 上提供一致的原生体验。接口与视觉风格沿用 Rust 编写的 [CPUI](https://github.com/DEEIX-AI/cpui)。

## 性能

CPUI 0.4.3 与 CPUI-X 在 46 个相同界面上的对比，涵盖表格、编辑器、图表与对话框。

**Mac mini M4**

| | CPUI | CPUI-X | |
|---|---:|---:|---:|
| 帧率 | 4,400 FPS | **20,200 FPS** | x4.6 |
| 启动时间 | 8.7 ms | **3.9 ms** | x2.2 |
| 内存占用 | 17.4 MB | **15.8 MB** | x1.1 |
| 60 FPS 时的 CPU 占用 | 9.2% | **4.3%** | x2.1 |
| 程序体积 | 3.4 MB | **3.0 MB** | x1.1 |
| 编译时间 | 39.8 秒 | **0.9 秒** | x44 |

**Core i5-10500，Linux**

| | CPUI | CPUI-X | |
|---|---:|---:|---:|
| 帧率 | 1,690 FPS | **7,800 FPS** | x4.6 |
| 启动时间 | 14.7 ms | **4.5 ms** | x3.3 |
| 内存占用 | 26.5 MB | **21.3 MB** | x1.2 |
| 60 FPS 时的 CPU 占用 | 5.3% | **2.2%** | x2.4 |
| 程序体积 | 5.1 MB | **4.3 MB** | x1.2 |
| 编译时间 | 82.7 秒 | **2.1 秒** | x39 |

离屏渲染，取 46 个界面的几何平均值；CPU 占用以单核计，编译时间为全量编译。完整数据与测试方法见 [benchmark](benchmark)。

## 特性

- **高性能渲染**：增量重绘，仅渲染变化区域；界面静止时无绘制开销。
- **低资源占用**：毫秒级启动，内存占用低，单个可执行文件仅数 MB。
- **原生**：直接编译为机器码，不依赖浏览器内核与脚本运行时；窗口、输入法、剪贴板、文件对话框与通知均使用系统接口。
- **跨平台**：同一套代码运行于 macOS、Linux 与 Windows。
- **秒级编译**：完整应用的全量编译以秒计。
- **即时模式**：界面是应用状态的函数，无需手动同步，`if ui.button('保存').clicked()` 即完整的事件处理。
- **链式样式**：以 `.p(24.0).gap(12.0)` 组合布局与外观，内置浅色与深色主题。
- **多语言排版**：支持中日韩文、阿拉伯文、希伯来文、印度系文字与 emoji，支持双向文本。
- **丰富的组件**：内置 50 余个组件与 300 个图标，涵盖表格、树、虚拟列表、日期与颜色选择器、对话框和菜单。

## 快速开始

需要从 `master` 编译的 [nax](https://github.com/naxlang/nax)，`weekly.2026.52` 及更早的发行版太旧。

`package.toml`：

```toml
name = "counter"
version = "0.1.0"
type = "bin"

[dependencies]
cpui = { type = "git", version = "v0.3.0", url = "github.com/weiwenhao/cpui-x" }
```

`main.x`：

```nax
import cpui.src.core

type counter_t:core.app_t = struct {
    int count
    string name
}

pub fn counter_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(24.0).gap(12.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.heading('计数器').show()
        if ui.button('点我').primary().clicked() { self.count += 1 }
        ui.text_input(&self.name).placeholder('名字').show()
        ui.progress(self.count as f64 / 10.0).w(core.sizing_fixed(200.0)).show()
    })
}

fn main() {
    var app = counter_t{}
    core.app_run(core.options_new('计数器').size(320.0, 240.0), core.app_runner_app_for(&app))
}
```

编译并运行：

```bash
npkg sync      # nax 自带；会下载 CPUI-X
nax build -o counter main.x
./counter
```

发布时，macOS 加上 `--ldflags "-s -no_exported_symbols -framework AppKit"`，其他系统加上 `--ldflags "-s"`，程序会更小。

## 组件

| 分类 | 组件 |
|---|---|
| 文字与展示 | Text、Rich Text、Icon、Image、Avatar、Badge、Alert、Kbd、Skeleton、Spinner、Progress、Empty、Description List |
| 输入与控件 | Button、Toggle、Checkbox、Radio、Switch、Slider、Range Slider、Color Picker、Number Input、Text Input、Textarea、Select、Combobox、Calendar、Date Picker、Time Input、Segmented |
| 导航 | Tabs、Sidebar Item、Breadcrumb、Steps、Pagination、Collapsible、Accordion |
| 表单 | Field、Form |
| 数据 | List、Table、Tree、Reorderable |
| 弹层与菜单 | Popover、Hover Card、Dialog、Sheet、Drawer、Alert Dialog、Dropdown Menu、Context Menu、Menu Bar、Toast、Tooltip |
| 布局 | Row、Column、Flow、Grid、Stack、Container、Card、Resizable、Scroll、Overlay、Floating Panel、Separator、Spacer |
| 自定义绘制 | Canvas |

`cpui.src.icons` 里有 300 个内置图标。除了应用窗口，`cpui.src.desktop` 提供托盘图标、全局快捷键和单实例运行，`cpui.src.notify` 提供系统通知。

<p>
  <img src="docs/images/gallery-light.png" width="49%" alt="浅色主题下的组件一览">
  <img src="docs/images/gallery-dark.png" width="49%" alt="深色主题下的组件一览">
</p>

## 示例

```bash
git clone https://github.com/weiwenhao/cpui-x
cd cpui-x
npkg sync
mkdir -p build
nax build -o build/gallery examples/gallery.x    # 组件展示
nax build -o build/counter examples/counter.x    # 快速开始示例
nax build -o build/list examples/list.x          # 十万行虚拟列表
```

macOS 启动器 [nacoo](https://github.com/weiwenhao/nacoo) 就是用 CPUI-X 写的应用。

## 平台

| 平台 | 窗口系统 |
|---|---|
| macOS | AppKit |
| Linux | Wayland |
| Windows | Win32 |

## 参与贡献

欢迎贡献代码。目录说明和测试方法见 [CONTRIBUTING.md](CONTRIBUTING.md)。

## 致谢

文字和图片部分移植自 [HarfRust](https://github.com/harfbuzz/harfrust)、[Skrifa](https://github.com/googlefonts/fontations)、[zeno](https://github.com/dfrg/zeno)、[zune-jpeg](https://github.com/etemesi254/zune-image) 和 [image-webp](https://github.com/image-rs/image-webp)，见 [THIRD_PARTY.md](THIRD_PARTY.md)。

## 许可证

[Apache License 2.0](LICENSE)，另见 [NOTICE](NOTICE)。
