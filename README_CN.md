<h1 align="center">
  <img src="docs/images/logo.svg" alt="" width="128" height="128"><br>
  CPUI-X
</h1>

<p align="center">
  用 <a href="https://github.com/naxlang/nax">nax</a> 编写原生桌面应用，全部由 CPU 绘制。快速、轻量、开源。
</p>

<p align="center">
  <a href="#快速开始"><strong>快速开始</strong></a> ·
  <a href="#组件"><strong>组件</strong></a> ·
  <a href="examples"><strong>示例</strong></a> ·
  <a href="#性能"><strong>性能</strong></a> ·
  <a href="README.md"><strong>English</strong></a>
</p>

<p align="center">
  <a href="#平台"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/MACOS-Apple%20silicon.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=apple"><img alt="macOS，Apple 芯片" src="https://shieldcn.dev/badge/MACOS-Apple%20silicon.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=apple"></picture></a>
  <a href="#平台"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/LINUX-Wayland.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=linux&amp;valueColor=FBBF24"><img alt="Linux，Wayland" src="https://shieldcn.dev/badge/LINUX-Wayland.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=linux&amp;valueColor=B45309"></picture></a>
  <a href="#平台"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/WINDOWS-experimental.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=lu:Grid2X2&amp;valueColor=60A5FA"><img alt="Windows，实验性" src="https://shieldcn.dev/badge/WINDOWS-experimental.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=lu:Grid2X2&amp;valueColor=2563EB"></picture></a>
  <a href="LICENSE"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/LICENSE-Apache--2.0.svg?variant=ghost&amp;font=geist-mono&amp;mode=dark&amp;logo=lu:Scale"><img alt="许可证：Apache-2.0" src="https://shieldcn.dev/badge/LICENSE-Apache--2.0.svg?variant=ghost&amp;font=geist-mono&amp;mode=light&amp;logo=lu:Scale"></picture></a>
</p>

<p align="center">
  <img src="docs/images/gallery.jpg" alt="组件展示，一半浅色主题，一半深色主题">
</p>

CPUI-X 是一个桌面应用 UI 库，不需要 GPU：一个小窗口占用 16 MB 内存，程序体积 3 MB。接口和外观沿用 Rust 编写的 [CPUI](https://github.com/DEEIX-AI/cpui)。

## 特性

- **原生**：应用编译成机器码，没有浏览器，也没有脚本运行时。窗口、输入法、剪贴板、文件对话框和通知都用操作系统自己的。
- **轻量**：一个小窗口占用 16 MB 内存，约 0.1 秒就能显示出来。
- **快**：窗口空闲时什么都不画，有变化时只重绘变化的区域。在 Mac mini M4 上，800×600 的整帧约 0.02 毫秒，滚动十万行的列表也是约 0.02 毫秒一帧。
- **编译快**：46 个画面的程序从零编译只要 0.9 秒。
- **即时模式**：界面就是应用状态的函数，组件在调用处直接返回结果，`if ui.button('保存').clicked()` 就是完整的点击处理。
- **链式样式**：布局和外观用 `.p(24.0).gap(12.0)` 这样的方法设置，主题有浅色和深色。
- **各种文字**：支持中文、日文、韩文、阿拉伯文、希伯来文、印度系文字和 emoji，也支持从右到左排版。
- **50 多个组件**：可排序的表格、树、虚拟列表、可搜索的下拉框、日期和颜色选择器、对话框、侧边面板、菜单、消息提示等。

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
nax build -o build/gallery examples/gallery.x    # 一页看完所有组件，就是上面的截图
nax build -o build/counter examples/counter.x    # 快速开始里的程序
nax build -o build/list examples/list.x          # 十万行的列表
```

macOS 启动器 [nacoo](https://github.com/weiwenhao/nacoo) 就是用 CPUI-X 写的应用。

## 性能

CPUI 0.4.3 和 CPUI-X 跑同样的 46 个画面，包括表格、编辑器、图表、对话框：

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

前四行是 46 个画面的几何平均值，没有一个画面比 CPUI 慢。测试时不开窗口，所以帧率不受屏幕刷新限制，启动时间不含系统打开窗口的那部分。CPU 占用按一个核心算。程序体积和从零编译的时间，都是包含这 46 个画面的程序的。每个画面的数据和测试方法见 [benchmark](benchmark)。

## 平台

| 平台 | 状态 |
|---|---|
| macOS，Apple 芯片 | 已验证 |
| Windows，x64 | 实验性：能编译，最近的改动还没有在上面运行过 |
| Linux，x64 | 支持 Wayland 窗口，在 GNOME、KDE、Hyprland 上试过，中文输入试过 IBus 和 Fcitx5；还没有 X11、文件对话框、从其他程序拖放 |

CPUI-X 还很年轻，名称和函数仍会变化。

## 参与贡献

欢迎贡献代码。目录说明和测试方法见 [CONTRIBUTING.md](CONTRIBUTING.md)。

## 致谢

文字和图片部分移植自 [HarfRust](https://github.com/harfbuzz/harfrust)、[Skrifa](https://github.com/googlefonts/fontations)、[zeno](https://github.com/dfrg/zeno)、[zune-jpeg](https://github.com/etemesi254/zune-image) 和 [image-webp](https://github.com/image-rs/image-webp)，见 [THIRD_PARTY.md](THIRD_PARTY.md)。

## 许可证

[Apache License 2.0](LICENSE)，另见 [NOTICE](NOTICE)。
