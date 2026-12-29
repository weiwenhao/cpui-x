<div align="center">
  <h1>cpui-x</h1>
  <p>用 <a href="https://github.com/naxlang/nax">nax</a> 编写原生桌面应用，界面全部由 CPU 绘制。</p>
  <p>
    <a href="#快速开始">快速开始</a> ·
    <a href="#组件">组件</a> ·
    <a href="examples">示例</a> ·
    <a href="benchmark">性能测试</a> ·
    <a href="README.md">English</a>
  </p>
  <p><a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0-blue.svg" alt="License"></a></p>
</div>

cpui-x 是一个桌面应用 UI 库，不需要 GPU：一个小窗口占用 16 MB 内存，程序体积 3 MB。接口和外观沿用 Rust 编写的 [CPUI](https://github.com/DEEIX-AI/cpui)。

<p>
  <img src="docs/images/gallery-light.png" width="49%" alt="浅色主题下的组件一览">
  <img src="docs/images/gallery-dark.png" width="49%" alt="深色主题下的组件一览">
</p>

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
npkg sync      # nax 自带；会下载 cpui-x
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

macOS 启动器 [nacoo](https://github.com/weiwenhao/nacoo) 就是用 cpui-x 写的应用。

## 性能

CPUI 0.4.3 和 cpui-x 跑同样的 46 个画面，包括表格、编辑器、图表、对话框：

<table>
  <tr><th rowspan="2"></th><th colspan="2">Mac mini M4</th><th colspan="2">Core i5-10500，Linux</th></tr>
  <tr><th>CPUI</th><th>cpui-x</th><th>CPUI</th><th>cpui-x</th></tr>
  <tr><td>一帧</td><td align="right">227 µs</td><td align="right">49 µs</td><td align="right">593 µs</td><td align="right">128 µs</td></tr>
  <tr><td>启动</td><td align="right">8.7 ms</td><td align="right">3.9 ms</td><td align="right">14.7 ms</td><td align="right">4.5 ms</td></tr>
  <tr><td>内存</td><td align="right">17.4 MB</td><td align="right">15.8 MB</td><td align="right">26.5 MB</td><td align="right">21.3 MB</td></tr>
  <tr><td>60 帧时的 CPU</td><td align="right">9.2%</td><td align="right">4.3%</td><td align="right">5.3%</td><td align="right">2.2%</td></tr>
  <tr><td>体积，hello world</td><td align="right">2.8 MB</td><td align="right">2.5 MB</td><td align="right">8.0 MB</td><td align="right">3.6 MB</td></tr>
  <tr><td>体积，46 个画面</td><td align="right">3.4 MB</td><td align="right">3.0 MB</td><td align="right">5.1 MB</td><td align="right">4.3 MB</td></tr>
  <tr><td>编译，hello world</td><td align="right">32.1 秒</td><td align="right">0.7 秒</td><td align="right">92.1 秒</td><td align="right">1.7 秒</td></tr>
  <tr><td>编译，46 个画面</td><td align="right">39.8 秒</td><td align="right">0.9 秒</td><td align="right">82.7 秒</td><td align="right">2.1 秒</td></tr>
</table>

前四行是 46 个画面的几何平均值，没有一个画面比 CPUI 慢。编译都是从零开始。Linux 上 CPUI 的 hello world 还包含 cpui-x 暂时没有的功能，比如 X11。每个画面的数据和测试方法见 [benchmark](benchmark)。

## 平台

| 平台 | 状态 |
|---|---|
| macOS，Apple 芯片 | 已验证 |
| Windows，x64 | 实验性：能编译，最近的改动还没有在上面运行过 |
| Linux，x64 | 支持 Wayland 窗口，在 GNOME、KDE、Hyprland 上试过，中文输入试过 IBus 和 Fcitx5；还没有 X11、文件对话框、从其他程序拖放 |

cpui-x 还很年轻，名称和函数仍会变化。

## 参与贡献

欢迎贡献代码。目录说明和测试方法见 [CONTRIBUTING.md](CONTRIBUTING.md)。

## 致谢

没有 [CPUI](https://github.com/DEEIX-AI/cpui) 就没有 cpui-x。文字和图片部分移植自 [HarfRust](https://github.com/harfbuzz/harfrust)、[Skrifa](https://github.com/googlefonts/fontations)、[zeno](https://github.com/dfrg/zeno)、[zune-jpeg](https://github.com/etemesi254/zune-image) 和 [image-webp](https://github.com/image-rs/image-webp)，见 [THIRD_PARTY.md](THIRD_PARTY.md)。

## 许可证

[Apache License 2.0](LICENSE)，另见 [NOTICE](NOTICE)。cpui-x 是独立的项目，不由 CPUI 的作者开发，也未获其背书。
