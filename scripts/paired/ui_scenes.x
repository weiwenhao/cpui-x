import cpui.core as core
import cpui.render as render
import cpui.icons as icons
import allocator as ac
import libc
import reflect.{vec_t}

// Screens of ordinary applications, each frame of which changes something, where cpui-bench mostly scrolls.
// ui_scenes_rs/src/main.rs is the same line by line for Rust CPUI; ui_scenes.py runs both and compares times and pixels.
// The Rust program carries no names of functions. For the same here:
//   nax build --ldflags "-s -no_exported_symbols" scripts/paired/ui_scenes.x     (Linux: --ldflags "-s")
//
//   ONLY=3 runs scene 3 alone; CHECK=1 hashes every frame, not five of them; DUMP=dir writes frame DUMP_AT (one of
//   those hashed) as raw pixels; START=1 stops after the first frame, saying when main began and what the frame took.

const WARMUP = 20
const FRAMES = 240
const POOL = 4096
const SCENES = 46

// What the scenes show; none of it changes.
type data_t = struct {
    vec<string> scenes
    vec<string> words
    vec<string> app_a
    vec<string> app_b
    vec<int> glyphs
    vec<string> pool
    vec<string> names
    vec<string> lower
    vec<core.bitmap_t> icons
    vec<int> noise
    vec<core.select_option_t> options
    vec<core.table_column_t> columns
    vec<core.ui_tab_t> tabs
    vec<string> scale
}

type state_t = struct {
    string query
    vec<int> shown
    string name
    string doc
    [bool; 16] on
    f64 value
    f64 high
    int seats
    int choice
    int tab
    int page
    f32 split
    core.date_t day
    core.time_t time
    vec<int> items
    core.tree_set_t open
    core.tree_option_t folder
    int picked
    int toasted
    core.calendar_span_t stay
    core.toggle_choice_t align
    vec<int> marks
    vec<int> picks
    core.layout_point_t at
    render.path_t line
    render.path_t area
    // Where the input goes.
    render.rect_t a
}

type scenes_t:core.app_t = struct {
    int id
    int tick
    ptr<data_t> d
    state_t s
}

// ---- Data ----

fn split_words(string s):vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    var from = 0
    var i = 0
    for i <= s.len() {
        if i == s.len() || s[i] == (32 as u8) {
            var part = vec<u8>.alloc(&ac.heap, 0, 0)
            var k = from
            for k < i {
                part.push(s[k])
                k += 1
            }
            out.push(text_of(&part))
            from = i + 1
        }
        i += 1
    }
    return out
}

fn text_of(ptr<vec<u8>> b):string {
    if b.len() == 0 { return '' }
    return string.alloc(&ac.heap, &(*b)[0] as anyptr, b.len())
}

fn put(ptr<vec<u8>> b, string s) {
    var i = 0
    for i < s.len() {
        b.push(s[i])
        i += 1
    }
}

fn put_int(ptr<vec<u8>> b, int v) {
    if v >= 10 { put_int(b, v / 10) }
    b.push((48 + v % 10) as u8)
}

fn find(string s, string q):int {
    var i = 0
    for i + q.len() <= s.len() {
        var k = 0
        for k < q.len() && s[i + k] == q[k] {
            k += 1
        }
        if k == q.len() { return i }
        i += 1
    }
    return -1
}

fn next(ptr<int> x):int {
    *x = (*x * 1103515245 + 12345) & 0x7fffffff
    return *x >> 8
}

fn data(ptr<data_t> d) {
    d.scenes = split_words('launcher_type launcher_select chat_append log_tail dashboard_live dashboard_idle table_scroll table_hover table_resort settings_toggle tabs_switch text_new text_rewrap text_counter text_sizes rich_text editor_type editor_select images_scroll images_resize icons_recolor cards_hover cards_full gradients opacity_fade board_zoom chart_path loading dialog_toggle menu_hover toasts accordion_toggle combobox_filter slider_drag split_drag calendar_months color_picker reorder_drag tree_toggle widgets_scroll theme_switch layout_resize widgets_more panels_cycle drag_drop label_select')
    d.words = split_words('layout render 窗口 文字 glyph cache 滚动 列表 color 阴影 frame 输入 button 图标 scene 动画 of the and a fast with ， to')
    d.app_a = split_words('Safari Siri Snipaste Stocks Screen Settings Calendar Camera Music Notes Mail Maps')
    d.app_b = split_words('Pro Studio Beta Lite 浏览器')
    [int; 16] glyphs = [icons.ICON_SEARCH, icons.ICON_FOLDER, icons.ICON_FILE, icons.ICON_USER, icons.ICON_SETTINGS, icons.ICON_MAIL, icons.ICON_INBOX, icons.ICON_PLUS, icons.ICON_CUBE, icons.ICON_WARNING, icons.ICON_MONITOR, icons.ICON_LEAF, icons.ICON_BUILDING, icons.ICON_BAN, icons.ICON_CREDIT_CARD, icons.ICON_ERASER]
    d.glyphs = vec<int>.alloc(&ac.heap, 0, 16)
    var i = 0
    for i < 16 {
        d.glyphs[i] = glyphs[i]
        i += 1
    }
    var x = 12345
    d.pool = vec<string>.alloc(&ac.heap, '', 0)
    i = 0
    for i < POOL {
        var b = vec<u8>.alloc(&ac.heap, 0, 0)
        var w = 0
        for w < 14 {
            if w > 0 { b.push(32) }
            put(&b, d.words[next(&x) % 24])
            w += 1
        }
        d.pool.push(text_of(&b))
        b.deinit()
        i += 1
    }
    d.names = vec<string>.alloc(&ac.heap, '', 0)
    d.lower = vec<string>.alloc(&ac.heap, '', 0)
    i = 0
    for i < 60 {
        var b = vec<u8>.alloc(&ac.heap, 0, 0)
        put(&b, d.app_a[i % 12])
        b.push(32)
        put(&b, d.app_b[i / 12])
        d.names.push(text_of(&b))
        var k = 0
        for k < b.len() {
            if b[k] >= (65 as u8) && b[k] <= (90 as u8) { b[k] = b[k] + (32 as u8) }
            k += 1
        }
        d.lower.push(text_of(&b))
        i += 1
    }
    d.icons = vec<core.bitmap_t>.alloc(&ac.heap, core.bitmap_t{}, 0)
    var k = 0
    for k < 60 {
        var px = vec<u8>.alloc(&ac.heap, 0, 0)
        var y = 0
        for y < 128 {
            var cx = 0
            for cx < 128 {
                var dx = cx - 64
                var dy = y - 64
                px.push(((cx * 2 + k * 37) & 255) as u8)
                px.push(((y * 2 + k * 11) & 255) as u8)
                px.push(((k * 53) & 255) as u8)
                if dx * dx + dy * dy < 3600 { px.push(255) } else { px.push(0) }
                cx += 1
            }
            y += 1
        }
        d.icons.push(core.bitmap_from_rgba(128, 128, &px[0] as anyptr, px.len()).bitmap)
        px.deinit()
        k += 1
    }
    d.noise = vec<int>.alloc(&ac.heap, 0, 0)
    i = 0
    for i < 1024 {
        d.noise.push(next(&x) % 100)
        i += 1
    }
    d.options = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    i = 0
    for i < 200 {
        var b = vec<u8>.alloc(&ac.heap, 0, 0)
        put(&b, d.app_a[i % 12])
        b.push(32)
        put_int(&b, i)
        d.options.push(core.select_option(i, text_of(&b)))
        i += 1
    }
    d.columns = vec<core.table_column_t>.alloc(&ac.heap, core.table_column_new(''), 0)
    d.columns.push(core.table_column_new('名称').w_fill())
    d.columns.push(core.table_column_new('Kind').w_px(90.0))
    d.columns.push(core.table_column_new('Size').w_px(90.0))
    d.columns.push(core.table_column_new('Changed').w_px(110.0))
    d.columns.push(core.table_column_new('Note').w_px(200.0))
    d.tabs = vec<core.ui_tab_t>.alloc(&ac.heap, core.ui_tab(0, ''), 0)
    d.tabs.push(core.ui_tab(0, 'General'))
    d.tabs.push(core.ui_tab(1, '文章'))
    d.tabs.push(core.ui_tab(2, 'Icons'))
    d.scale = split_words('100 90 80 70 60 50 40 30 20 10')
}

fn gray(int v):render.color_t {
    return render.color_hex((v * 0x10101) as u32)
}

fn px(f32 v):core.sizing_t {
    return core.sizing_fixed(v)
}

// ---- Applications ----

fn launcher(ptr<core.ui_core_t> ui, ptr<data_t> d, ptr<state_t> s, int selected) {
    var header = &s.shown as anyptr as ptr<vec_t>
    header.length = 0
    var pass = 0
    for pass < 2 {
        var i = 0
        for i < d.lower.len() {
            var at = find(d.lower[i], s.query)
            if (pass == 0 && at == 0) || (pass == 1 && at > 0) { s.shown.push(i) }
            i += 1
        }
        pass += 1
    }
    var top = 0
    if selected < s.shown.len() { top = s.shown[selected] }
    ui.column().fill().bg(gray(0xf6)).rounded(26.0).border(1.0, render.color_hex(0).alpha(0.12)).overflow_hidden().children(fn(ptr<core.ui_core_t> ui) {
        ui.row().w_fill().h_px(56.0).px(20.0).gap(12.0).items_center().children(fn(ptr<core.ui_core_t> ui) {
            ui.icon(icons.ICON_SEARCH).size(26.0).text_color(gray(0x70)).show()
            ui.text_input(&s.query).placeholder('聚焦搜索').autofocus().w_px(200.0).show()
            ui.row().h_px(32.0).px(4.0).items_center().bg(gray(0xff)).rounded(8.0).children(fn(ptr<core.ui_core_t> ui) {
                ui.text(d.names[top]).text_size(26.0).text_color(gray(0x3c)).truncate().show()
                ui.text(' — 打开').text_size(17.0).text_color(gray(0xad)).truncate().show()
            })
            ui.spacer()
            ui.image(d.icons[top]).size(px(32.0), px(32.0)).show()
        })
        ui.row().w_fill().h_px(1.0).mx(20.0).bg(gray(0xdc)).show()
        ui.column().fill().pt(10.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.list(s.shown.len()).row_height(56.0).fill().show(fn(ptr<core.ui_core_t> ui, int i) {
                var app = s.shown[i]
                var bg = gray(0xff).alpha(0.0)
                if i == selected { bg = gray(0xdf) }
                ui.row().w_fill().h_fill().mx(10.0).px(11.0).gap(14.0).items_center().rounded(24.0).bg(bg).children(fn(ptr<core.ui_core_t> ui) {
                    ui.image(d.icons[app]).size(px(36.0), px(36.0)).show()
                    ui.text(d.names[app]).text_size(17.0).text_color(gray(0x26)).truncate().show()
                    ui.spacer()
                    if i == selected {
                        ui.text('在访达中显示').text_size(13.0).text_color(gray(0x8a)).truncate().show()
                        ui.row().px(7.0).h_px(22.0).items_center().bg(gray(0xff)).rounded(6.0).children(fn(ptr<core.ui_core_t> ui) {
                            ui.text('tab').text_size(13.0).text_color(gray(0x6e)).truncate().show()
                        })
                    }
                })
            })
        })
    })
}

fn chat(ptr<core.ui_core_t> ui, ptr<data_t> d, int t) {
    var th = ui.theme
    ui.column().fill().p(16.0).gap(10.0).justify_end().overflow_hidden().children(fn(ptr<core.ui_core_t> ui) {
        var m = t
        for m < t + 9 {
            var mine = m % 3 == 0
            ui.row().w_fill().gap(10.0).children(fn(ptr<core.ui_core_t> ui) {
                if mine { ui.spacer() } else { ui.avatar(d.app_a[m % 12]).show() }
                var bg = th.surface
                if mine { bg = th.selection }
                ui.column().max_w(420.0 as f32).px(12.0).py(8.0).gap(4.0).rounded(12.0).bg(bg).children(fn(ptr<core.ui_core_t> ui) {
                    ui.text(d.app_a[m % 12]).text_sm().muted().show()
                    ui.text(d.pool[(m * 7) % POOL]).show()
                })
            })
            m += 1
        }
    })
}

fn dashboard(ptr<core.ui_core_t> ui, ptr<data_t> d, int t) {
    var th = ui.theme
    ui.column().fill().p(20.0).gap(14.0).bg(th.background).children(fn(ptr<core.ui_core_t> ui) {
        ui.heading('Overview').show()
        ui.grid_cols(4).w_fill().gap(12.0).children(fn(ptr<core.ui_core_t> ui) {
            var k = 0
            for k < 8 {
                ui.column().w_fill().p(12.0).gap(6.0).bg(th.surface).rounded(8.0).border(1.0, th.border).children(fn(ptr<core.ui_core_t> ui) {
                    ui.text(d.names[k]).text_sm().muted().show()
                    var m = ui.text_mark()
                    ui.write_int((t * (k * 37 + 13) + k * 911) % 100000)
                    ui.text_written(m).text_size(24.0).font_bold().show()
                    ui.progress(((t + k * 9) % 100) as f64 / 100.0).w_fill().show()
                })
                k += 1
            }
        })
        ui.column().w_fill().children(fn(ptr<core.ui_core_t> ui) {
            var r = 0
            for r < 10 {
                var bg = th.background
                if r % 2 == 0 { bg = th.surface }
                ui.row().w_fill().h_px(28.0).px(8.0).gap(12.0).items_center().bg(bg).children(fn(ptr<core.ui_core_t> ui) {
                    ui.icon(d.glyphs[r]).size(16.0).show()
                    ui.text(d.names[r + 8]).w(px(150.0)).truncate().show()
                    var m = ui.text_mark()
                    ui.write_int((t * (r + 3) + r * 71) % 997)
                    ui.write_str(' ms')
                    ui.text_written(m).mono().w(px(90.0)).truncate().show()
                    var tag = 'ok'
                    if (t / 8 + r) % 3 == 0 { tag = 'slow' }
                    ui.badge(tag).show()
                    ui.text(d.pool[r]).muted().truncate().show()
                })
                r += 1
            }
        })
    })
}

fn table(ptr<core.ui_core_t> ui, ptr<data_t> d, ptr<state_t> s, int shift) {
    ui.column().fill().p(12.0).children(fn(ptr<core.ui_core_t> ui) {
        var out = ui.table(d.columns, 1000).row_height(28.0).h_fill().selected(&s.picked).show(fn(ptr<core.ui_table_row_t> row, int i) {
            var ui = row.ui
            var k = (i * 7 + shift * 131) % 1000
            row.text(d.names[k % 60]).show()
            row.text(d.app_b[k % 5]).muted().show()
            var m = ui.text_mark()
            ui.write_int(12 + k * 7)
            ui.write_str(' KB')
            row.text_written(m).mono().show()
            m = ui.text_mark()
            ui.write_int(k % 60)
            ui.write_str(' min')
            row.text_written(m).show()
            row.text(d.pool[k]).truncate().show()
        })
        s.a = out.response.rect()
    })
}

fn settings(ptr<core.ui_core_t> ui, ptr<data_t> d, ptr<state_t> s, int t) {
    var j = 0
    for j < 16 {
        s.on[j] = (t / 6 + j) % 3 == 0
        j += 1
    }
    s.choice = t / 24 % 3
    ui.scroll().fill().children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_fill().p(24.0).gap(12.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.heading('Settings').show()
            ui.field('Name').description('As on the passport').children(fn(ptr<core.ui_core_t> ui) {
                ui.text_input(&s.name).placeholder('Your name').w_fill().show()
            })
            ui.field('Appearance').children(fn(ptr<core.ui_core_t> ui) {
                ui.segmented(&s.choice).children(fn(ptr<core.ui_segmented_ui_t> g) {
                    g.item(0, 'Light').show()
                    g.item(1, 'Dark').show()
                    g.item(2, 'System').show()
                })
            })
            ui.grid_cols(2).w_fill().gap(10.0).children(fn(ptr<core.ui_core_t> ui) {
                var k = 0
                for k < 8 {
                    ui.switch_mut(&s.on[k], d.app_a[k]).show()
                    k += 1
                }
                for k < 14 {
                    ui.checkbox_mut(&s.on[k], d.words[k]).show()
                    k += 1
                }
            })
            ui.radio_group(&s.choice).children(fn(ptr<core.ui_radio_group_ui_t> g) {
                g.item(0, 'Free').show()
                g.item(1, 'Pro').show()
                g.item(2, 'Team').show()
            })
            s.value = (t % 100) as f64
            ui.slider_mut(&s.value, 0.0, 100.0, false).w_fill().show()
            ui.number_input_num<int>(&s.seats, 0, 50).show()
            ui.row().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
                ui.button('Save').primary().show()
                ui.button('Cancel').outline().show()
                ui.button('Reset').ghost().show()
                ui.button('Delete').danger().show()
            })
        })
    })
}

fn paragraphs(ptr<core.ui_core_t> ui, ptr<data_t> d, int from, int n) {
    var j = 0
    for j < n {
        ui.text(d.pool[(from + j) % POOL]).w_fill().show()
        j += 1
    }
}

fn tabs(ptr<core.ui_core_t> ui, ptr<data_t> d, ptr<state_t> s, int t) {
    s.tab = t % 3
    ui.column().fill().p(16.0).gap(12.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.tabs(&s.tab, d.tabs).show()
        if t % 3 == 0 {
            settings(ui, d, s, t)
        } else if t % 3 == 1 {
            paragraphs(ui, d, 100, 12)
        } else {
            icon_grid(ui, d, 0, 120)
        }
    })
}

// ---- Text ----

fn rich(ptr<core.ui_core_t> ui, ptr<data_t> d, int t) {
    ui.column().fill().p(20.0).gap(10.0).children(fn(ptr<core.ui_core_t> ui) {
        var j = 0
        for j < 8 {
            ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> r) {
                r.text(d.pool[j])
                r.bold(' bold ')
                r.text(d.pool[(t * 8 + j) % POOL])
                r.code('let x = 1;')
                r.link('the link', '1')
                r.italic(' italic')
            }).w_fill().show()
            j += 1
        }
    })
}

// ---- Painting ----

fn icon_grid(ptr<core.ui_core_t> ui, ptr<data_t> d, int t, int n) {
    ui.grid_cols(20).w_fill().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        var k = 0
        for k < n {
            var c = 0x404040
            if t != 0 { c = (t * 7919 + k * 104729) % 0xffffff }
            ui.icon(d.glyphs[k % 16]).size(28.0).text_color(render.color_hex(c as u32)).show()
            k += 1
        }
    })
}

fn images(ptr<core.ui_core_t> ui, ptr<data_t> d, u32 columns, int n, f32 side) {
    ui.grid_cols(columns).w_fill().p(12.0).gap(12.0).children(fn(ptr<core.ui_core_t> ui) {
        var k = 0
        for k < n {
            ui.column().w_fill().gap(4.0).items_center().children(fn(ptr<core.ui_core_t> ui) {
                ui.image(d.icons[k % 60]).size(px(side), px(side)).show()
                ui.text(d.names[k % 60]).text_sm().truncate().show()
            })
            k += 1
        }
    })
}

fn cards(ptr<core.ui_core_t> ui, ptr<data_t> d) {
    var th = ui.theme
    ui.grid_cols(6).fill().p(16.0).gap(12.0).children(fn(ptr<core.ui_core_t> ui) {
        var k = 0
        for k < 24 {
            var card = ui.column().w_fill().h_px(124.0).p(12.0).gap(6.0).rounded(14.0).bg(th.background)
            card = card.border(1.0, th.border).box_shadow(core.box_shadow_new(12.0, th.shadow).with_offset(0.0, 4.0))
            card.hover(fn(core.style_t s):core.style_t { return s.bg(th.selection) }).children(fn(ptr<core.ui_core_t> ui) {
                ui.icon(d.glyphs[k % 16]).size(22.0).show()
                ui.text(d.names[k]).font_bold().truncate().show()
                ui.text(d.pool[k]).text_sm().muted().line_clamp(2).show()
            })
            k += 1
        }
    })
}

fn gradients(ptr<core.ui_core_t> ui, int t) {
    ui.grid_cols(6).fill().p(16.0).gap(12.0).children(fn(ptr<core.ui_core_t> ui) {
        var k = 0
        for k < 24 {
            var from = render.color_hex(((k * 104729 + 0x3366ff) % 0xffffff) as u32)
            var to = render.color_hex(((k * 7919 + 0xff8844) % 0xffffff) as u32)
            var fill = core.style_gradient_linear(((t * 3 + k * 15) % 360) as f32, from, to)
            ui.column().w_fill().h_px(124.0).rounded(12.0).bg_gradient(fill).show()
            k += 1
        }
    })
}

fn board(ptr<core.ui_core_t> ui, ptr<data_t> d, int t) {
    var th = ui.theme
    var zoom = (0.5 as f32) + ((t % 60) as f32) * (0.01 as f32)
    ui.stack().fill().scale(zoom).translate((t % 40) as f32, (t % 25) as f32).children(fn(ptr<core.ui_core_t> ui) {
        var k = 0
        for k < 40 {
            var x = (k % 8 * 150) as f32
            var y = (k / 8 * 120) as f32
            var node = ui.column().absolute().left(x).top(y).w_px(130.0).h_px(90.0).p(8.0).gap(4.0).rounded(8.0)
            node.bg(th.surface).border(1.0, th.border).box_shadow(core.box_shadow_new(8.0, th.shadow)).children(fn(ptr<core.ui_core_t> ui) {
                ui.text(d.names[k]).font_bold().truncate().show()
                ui.text(d.pool[k]).text_sm().line_clamp(2).show()
            })
            k += 1
        }
    })
}

fn chart(ptr<core.ui_core_t> ui, ptr<data_t> d, ptr<state_t> s, int t) {
    ui.column().fill().p(20.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.canvas(px(760.0), px(560.0)).paint(fn(ptr<core.painter_t> p) {
            var size = p.size()
            var w = size[0]
            var h = size[1]
            var g = 0
            for g < 10 {
                var y = g as f32 * 56.0
                p.line(0.0, y, w, y, 1.0, gray(0xe0))
                p.text(render.font_new(render.FONT_KIND_UI, 12.0), 4.0, y + 4.0, d.scale[g], gray(0x80))
                g += 1
            }
            [u32; 3] colors = [0x2563eb, 0xdc2626, 0x16a34a]
            var series = 0
            for series < 3 {
                var color = render.color_hex(colors[series])
                s.line.clear()
                s.area.clear()
                s.area.move_to(0.0, h)
                var i = 0
                for i < 190 {
                    var v = d.noise[(t + i + series * 300) % 1024] as f32
                    var x = i as f32 * 4.0
                    var y = 60.0 + series as f32 * 150.0 + v
                    if i == 0 { s.line.move_to(x, y) } else { s.line.line_to(x, y) }
                    s.area.line_to(x, y)
                    i += 1
                }
                s.area.line_to(756.0, h)
                s.area.close()
                p.fill_path(s.area, render.FILL_RULE_NON_ZERO, color.alpha(0.1))
                p.stroke_path(s.line, render.stroke_style_new(2.0), color)
                series += 1
            }
        })
    })
}

fn loading(ptr<core.ui_core_t> ui) {
    ui.column().fill().p(24.0).gap(16.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.row().gap(16.0).children(fn(ptr<core.ui_core_t> ui) {
            var k = 0
            for k < 6 {
                ui.spinner().size(16.0 + k as f32 * 8.0).show()
                k += 1
            }
        })
        var k = 0
        for k < 4 {
            ui.progress_unknown().w_fill().show()
            k += 1
        }
        k = 0
        for k < 5 {
            ui.row().w_fill().gap(12.0).children(fn(ptr<core.ui_core_t> ui) {
                ui.skeleton().w_px(48.0).h_px(48.0).rounded(24.0).show()
                ui.column().w_fill().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
                    ui.skeleton().w_fill().h_px(16.0).show()
                    ui.skeleton().w_px(300.0).h_px(16.0).show()
                })
            })
            k += 1
        }
    })
}

// ---- Popups and controls ----

fn menu(ptr<core.ui_core_t> ui, ptr<data_t> d, ptr<state_t> s) {
    ui.column().fill().p(20.0).children(fn(ptr<core.ui_core_t> ui) {
        var more = ui.button('Options').outline().icon_end(core.icon_named(icons.ICON_CHEVRON_DOWN)).response()
        s.a = more.rect()
        ui.dropdown_menu(more).children(fn(ptr<core.ui_core_t> ui) {
            ui.menu_label('My account')
            var k = 0
            for k < 10 {
                ui.menu_item(d.app_a[k]).icon(core.icon_named(d.glyphs[k])).show()
                k += 1
            }
            ui.menu_separator()
            ui.menu_item('Sign out').danger().show()
        })
    })
}

fn accordion(ptr<core.ui_core_t> ui, ptr<data_t> d, ptr<state_t> s, int t) {
    ui.column().fill().p(20.0).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        var k = 0
        for k < 6 {
            s.on[k] = (t / 10 + k) % 2 == 0
            ui.collapsible(d.app_a[k]).open(&s.on[k]).children(fn(ptr<core.ui_core_t> ui) {
                ui.text(d.pool[k]).muted().show()
                ui.text(d.pool[k + 6]).muted().show()
            })
            k += 1
        }
    })
}

fn sliders(ptr<core.ui_core_t> ui, ptr<state_t> s) {
    ui.column().fill().p(24.0).gap(16.0).children(fn(ptr<core.ui_core_t> ui) {
        s.a = ui.slider_mut(&s.value, 0.0, 100.0, false).w(px(500.0)).response().rect()
        var m = ui.text_mark()
        ui.write_int(s.value as int)
        ui.text_written(m).text_size(40.0).show()
        s.high = 100.0 - s.value
        ui.slider_mut(&s.high, 0.0, 100.0, false).w(px(500.0)).show()
        ui.progress(s.value / 100.0).w(px(500.0)).show()
        ui.number_input_num<int>(&s.seats, 0, 500).show()
    })
}

fn split(ptr<core.ui_core_t> ui, ptr<data_t> d, ptr<state_t> s, int t) {
    s.split = 200.0 + (t * 3 % 300) as f32
    ui.resizable(&s.split).min(100.0).max(700.0).first(fn(ptr<core.ui_core_t> ui) {
        ui.column().fill().p(12.0).gap(8.0).overflow_hidden().children(fn(ptr<core.ui_core_t> ui) { paragraphs(ui, d, 0, 8) })
    }).second(fn(ptr<core.ui_core_t> ui) {
        ui.column().fill().p(12.0).gap(8.0).overflow_hidden().children(fn(ptr<core.ui_core_t> ui) { paragraphs(ui, d, 8, 8) })
    })
}

fn reorder(ptr<core.ui_core_t> ui, ptr<data_t> d, ptr<state_t> s) {
    var th = ui.theme
    ui.column().fill().p(20.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.reorderable().w_fill().gap(4.0).show(&s.items, fn(ptr<int> i):u64 { return *i as u64 }, fn(ptr<core.ui_core_t> ui, ptr<int> i, ptr<core.ui_core_response_t> r) {
            ui.row().w_fill().h_px(36.0).px(12.0).gap(10.0).items_center().rounded(8.0).bg(th.surface).children(fn(ptr<core.ui_core_t> ui) {
                ui.icon(d.glyphs[*i]).size(18.0).show()
                ui.text(d.names[*i]).show()
            })
        })
    })
}

fn tree(ptr<core.ui_core_t> ui, ptr<data_t> d, ptr<state_t> s, int t) {
    s.open.clear()
    var f = 0
    for f < 10 {
        if (t / 4 + f) % 3 == 0 { s.open.insert((f + 1) as u64) }
        f += 1
    }
    ui.scroll().fill().p(12.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.tree_view(&s.folder).expanded(&s.open).children(fn(ptr<core.tree_ui_t> tree) {
            var f = 0
            for f < 10 {
                tree.item((f + 1) as u64, d.names[f]).icon(core.icon_named(icons.ICON_FOLDER)).children(fn(ptr<core.tree_ui_t> tree) {
                    var k = 0
                    for k < 12 {
                        tree.item((100 + f * 20 + k) as u64, d.names[12 + k]).icon(core.icon_named(icons.ICON_FILE)).show()
                        k += 1
                    }
                })
                f += 1
            }
        })
    })
}

fn widgets(ptr<core.ui_core_t> ui, ptr<data_t> d, ptr<state_t> s) {
    s.day = core.date_new(2026, 3, 2)
    s.time = core.time_new(9, 30)
    ui.scroll().fill().children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_fill().p(20.0).gap(14.0).children(fn(ptr<core.ui_core_t> ui) {
            var block = 0
            for block < 12 {
                ui.key(block as u64, fn(ptr<core.ui_core_t> ui) { widget_block(ui, d, s, block) })
                block += 1
            }
        })
    })
}

fn widget_block(ptr<core.ui_core_t> ui, ptr<data_t> d, ptr<state_t> s, int block) {
    ui.title(d.app_a[block]).show()
    ui.breadcrumb().children(fn(ptr<core.ui_breadcrumb_ui_t> b) {
        b.item('主页').show()
        b.current('设置').show()
    })
    ui.steps(1).children(fn(ptr<core.ui_steps_ui_t> p) {
        p.item('Account').show()
        p.item('Profile').description('Name and photo').show()
        p.item('Review').show()
    })
    ui.row().gap(8.0).items_center().children(fn(ptr<core.ui_core_t> ui) {
        ui.badge('Plain').show()
        ui.badge('Design').success().show()
        ui.kbd('⌘K').show()
        ui.avatar('Ada Lovelace').show()
        ui.avatar('Grace Hopper').small().show()
        ui.toggle_mut(&s.on[0], 'Bold').show()
    })
    ui.alert('Check your connection and try again.').title('Upload failed').danger().show()
    ui.card().children(fn(ptr<core.ui_core_t> ui) {
        ui.text(d.pool[block]).show()
        ui.separator()
        ui.text(d.pool[block + 20]).text_sm().muted().show()
    })
    ui.description_list().children(fn(ptr<core.ui_description_list_ui_t> l) {
        l.item('状态').text('已发货')
        l.item('Weight').text('1.2 kg')
    })
    ui.pagination(&s.page, 10).show()
    ui.row().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.date_picker(&s.day).show()
        ui.time_input(&s.time).show()
        ui.number_input_num<int>(&s.seats, 0, 500).show()
    })
    ui.range_slider(&s.value, &s.high, 0.0, 100.0, false).w(px(300.0)).show()
    ui.select_box(&s.choice, d.options).w(px(200.0)).show()
    ui.sidebar_label('Mail')
    ui.sidebar_item(&s.tab, 0, 'Inbox').icon(core.icon_named(icons.ICON_INBOX)).badge('3').show()
    ui.sidebar_item(&s.tab, 1, 'Files').icon(core.icon_named(icons.ICON_FOLDER)).show()
    ui.empty('No files').description('Drop files here').icon(core.icon_named(icons.ICON_FOLDER)).show()
}

fn more_widgets(ptr<core.ui_core_t> ui, ptr<data_t> d, ptr<state_t> s) {
    var th = ui.theme
    s.stay = core.calendar_span(core.date_new(2026, 3, 2), core.date_new(2026, 3, 9))
    ui.scroll().fill().children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_fill().p(20.0).gap(14.0).children(fn(ptr<core.ui_core_t> ui) {
            var block = 0
            for block < 6 {
                ui.key(block as u64, fn(ptr<core.ui_core_t> ui) { more_block(ui, d, s, block) })
                block += 1
            }
        })
    })
    ui.floating_panel(&s.at).title('Layers').children(fn(ptr<core.ui_core_t> ui) {
        var k = 0
        for k < 3 {
            ui.text(d.app_a[k]).text_sm().show()
            k += 1
        }
    })
    ui.overlay(core.place_at(600.0, 20.0)).p(8.0).rounded(6.0).bg(th.selection).children(fn(ptr<core.ui_core_t> ui) {
        ui.text('Hint').show()
    })
}

fn more_block(ptr<core.ui_core_t> ui, ptr<data_t> d, ptr<state_t> s, int block) {
    var th = ui.theme
    ui.menu_bar().children(fn(ptr<core.ui_core_t> ui) {
        var k = 0
        for k < 3 {
            ui.menu(d.app_a[k]).children(fn(ptr<core.ui_core_t> ui) {
                ui.menu_item('New').show()
            })
            k += 1
        }
    })
    ui.accordion().default_open(0).children(fn(ptr<core.ui_accordion_ui_t> a) {
        var k = 0
        for k < 2 {
            a.item(d.app_a[k]).children(fn(ptr<core.ui_core_t> ui) {
                ui.text(d.pool[block + k]).muted().show()
            })
            k += 1
        }
    })
    ui.avatar_group().max(3).children(fn(ptr<core.ui_core_t> ui) {
        var k = 0
        for k < 5 {
            ui.avatar(d.app_a[k]).show()
            k += 1
        }
    })
    ui.form().children(fn(ptr<core.ui_core_t> ui) {
        ui.field('Name').children(fn(ptr<core.ui_core_t> ui) {
            ui.text_input(&s.name).placeholder('Jane Doe').show()
        })
        ui.field('Seats').children(fn(ptr<core.ui_core_t> ui) {
            ui.number_input_num<int>(&s.seats, 0, 50).w(px(120.0)).show()
        })
    })
    ui.flow().gap(6.0).children(fn(ptr<core.ui_core_t> ui) {
        var k = 0
        for k < 30 {
            ui.badge(d.words[k % 24]).show()
            k += 1
        }
    })
    ui.grid(140.0).w_fill().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        var k = 0
        for k < 9 {
            ui.container(core.style_column().p(10.0).bg(th.selection).rounded(8.0)).children(fn(ptr<core.ui_core_t> ui) {
                ui.text(d.names[k]).show()
            })
            k += 1
        }
    })
    ui.row().gap(10.0).items_center().children(fn(ptr<core.ui_core_t> ui) {
        ui.toggle_group(&s.align).children(fn(ptr<core.ui_toggle_group_ui_t> g) {
            g.item(0, 'Left').show()
            g.item(1, 'Center').show()
        })
        ui.multi_toggle_group(&s.marks).children(fn(ptr<core.ui_toggle_group_ui_t> g) {
            g.item(0, 'Bold').show()
            g.item(1, 'Italic').show()
        })
        ui.radio(&s.choice, 0, 'Free').show()
        ui.radio(&s.choice, 1, 'Pro').show()
    })
    ui.calendar_range(&s.stay).show()
    ui.date_range_picker(&s.stay).show()
    ui.multi_combobox(&s.picks, d.options).w(px(280.0)).show()
    ui.reveal('more', true).children(fn(ptr<core.ui_core_t> ui, f32 shown) {
        ui.text(d.pool[block + 30]).show()
    })
}

// One kind of panel after another opens for 24 frames and closes again: a sheet, a drawer, a question, a popover, a
// hover card and a context menu.
fn panels(ptr<core.ui_core_t> ui, ptr<data_t> d, ptr<state_t> s, int t) {
    var kind = t / 40 % 6
    var step = t % 40
    if kind < 3 {
        var key = 'sheet'
        if kind == 1 { key = 'drawer' }
        if kind == 2 { key = 'ask' }
        if step == 1 {
            ui.open_dialog(key)
        } else if step == 25 {
            ui.close_dialog(key)
        }
    }
    ui.column().fill().p(20.0).gap(12.0).children(fn(ptr<core.ui_core_t> ui) {
        var more = ui.button('More').outline().response()
        ui.popover(more).children(fn(ptr<core.ui_core_t> ui) {
            ui.text('Popover').font_bold().show()
            ui.text(d.pool[1]).text_sm().muted().show()
        })
        var name = ui.button('Name').ghost().response()
        ui.hover_card(name).w(px(260.0)).children(fn(ptr<core.ui_core_t> ui) {
            ui.text('CPUI').font_bold().show()
            ui.text(d.pool[2]).text_sm().muted().show()
        })
        var area = ui.column().w_fill().gap(8.0).children_with_response(fn(ptr<core.ui_core_t> ui) { paragraphs(ui, d, 0, 12) })
        ui.context_menu(area).children(fn(ptr<core.ui_core_t> ui) {
            var k = 0
            for k < 5 {
                ui.menu_item(d.app_a[k]).icon(core.icon_named(d.glyphs[k])).show()
                k += 1
            }
            ui.submenu('Recent').children(fn(ptr<core.ui_core_t> ui) {
                ui.menu_item('main.rs').show()
            })
        })
        s.a = more.rect()
        if kind == 4 { s.a = name.rect() }
        if kind == 5 { s.a = area.rect() }
    })
    ui.sheet('sheet').title('Panel').size(280.0).children(fn(ptr<core.ui_core_t> ui) { paragraphs(ui, d, 20, 6) })
    ui.drawer('drawer').title('Goal').children(fn(ptr<core.ui_core_t> ui) { paragraphs(ui, d, 30, 3) })
    ui.alert_dialog('ask', 'Delete this file?').description(d.pool[5]).danger().show()
}

fn drag_drop(ptr<core.ui_core_t> ui, ptr<data_t> d) {
    var th = ui.theme
    ui.grid_cols(4).w_fill().p(20.0).gap(16.0).children(fn(ptr<core.ui_core_t> ui) {
        var k = 0
        for k < 12 {
            var card = ui.row().w_fill().h_px(100.0).center().rounded(10.0).border(1.0, th.border)
            var r = card.children_with_response(fn(ptr<core.ui_core_t> ui) {
                ui.text(d.names[k]).show()
            })
            if k == 0 {
                ui.drag_source_value<int>(&r, 7)
            } else {
                var target = ui.drop_target<int>(&r)
                if target.hovered() {
                    ui.overlay_for(&r, core.place_below(r.rect())).p(6.0).rounded(6.0).bg(th.selection).children(fn(ptr<core.ui_core_t> ui) {
                        ui.text('Drop here').show()
                    })
                }
            }
            k += 1
        }
    })
    if ui.is_dragging() {
        ui.drag_preview(fn(ptr<core.ui_core_t> ui) {
            ui.badge('1 item').show()
        })
    }
}

pub fn scenes_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var t = self.tick
    var d = self.d
    var s = &self.s
    var id = self.id
    if id == 0 {
        var at = t % 6
        s.query = 's'
        if at == 1 || at == 3 { s.query = 'sa' }
        if at == 2 { s.query = 'saf' }
        if at == 5 { s.query = 'c' }
        launcher(ui, d, s, 0)
    } else if id == 1 {
        launcher(ui, d, s, t % 6)
    } else if id == 2 {
        chat(ui, d, t)
    } else if id == 3 {
        ui.list(1000 + t).row_height(20.0).fill().stick_to_end().show(fn(ptr<core.ui_core_t> ui, int i) {
            ui.row().w_fill().h_fill().px(8.0).gap(10.0).children(fn(ptr<core.ui_core_t> ui) {
                var m = ui.text_mark()
                ui.write_int(i)
                ui.text_written(m).mono().muted().w(px(60.0)).show()
                ui.text(d.pool[i % POOL]).mono().truncate().show()
            })
        })
    } else if id == 4 {
        dashboard(ui, d, t)
    } else if id == 5 {
        dashboard(ui, d, 0)
    } else if id == 6 || id == 7 {
        table(ui, d, s, 0)
    } else if id == 8 {
        table(ui, d, s, t)
    } else if id == 9 {
        settings(ui, d, s, t)
    } else if id == 10 {
        tabs(ui, d, s, t)
    } else if id == 11 {
        ui.column().fill().p(20.0).gap(10.0).children(fn(ptr<core.ui_core_t> ui) { paragraphs(ui, d, t * 14, 14) })
    } else if id == 12 {
        ui.column().w_px(400.0 + (t % 200) as f32).p(20.0).gap(10.0).children(fn(ptr<core.ui_core_t> ui) { paragraphs(ui, d, 0, 12) })
    } else if id == 13 {
        ui.column().fill().p(20.0).gap(10.0).children(fn(ptr<core.ui_core_t> ui) {
            var m = ui.text_mark()
            ui.write_int(t / 60)
            ui.write_str('.')
            ui.write_int(t % 60)
            ui.write_str(' s')
            ui.text_written(m).text_size(40.0).show()
            paragraphs(ui, d, 0, 12)
        })
    } else if id == 14 {
        ui.column().fill().p(20.0).gap(4.0).children(fn(ptr<core.ui_core_t> ui) {
            var j = 0
            for j < 14 {
                ui.text(d.pool[j]).text_size(12.0 + ((t + j * 3) % 40) as f32 * 0.5).truncate().show()
                j += 1
            }
        })
    } else if id == 15 {
        rich(ui, d, t)
    } else if id == 16 || id == 17 {
        ui.column().fill().p(16.0).children(fn(ptr<core.ui_core_t> ui) {
            s.a = ui.textarea(&s.doc).w_fill().h_fill().response().rect()
        })
    } else if id == 18 {
        ui.scroll().fill().children(fn(ptr<core.ui_core_t> ui) { images(ui, d, 8, 480, 64.0) })
    } else if id == 19 {
        images(ui, d, 8, 40, 40.0 + (t % 16) as f32)
    } else if id == 20 {
        ui.column().fill().p(16.0).children(fn(ptr<core.ui_core_t> ui) { icon_grid(ui, d, t + 1, 240) })
    } else if id == 21 || id == 22 {
        cards(ui, d)
    } else if id == 23 {
        gradients(ui, t)
    } else if id == 24 {
        var up = t % 60
        if up >= 30 { up = 60 - up }
        ui.column().fill().opacity((0.2 as f32) + (up as f32) * (0.025 as f32)).children(fn(ptr<core.ui_core_t> ui) { dashboard(ui, d, 0) })
    } else if id == 25 {
        board(ui, d, t)
    } else if id == 26 {
        chart(ui, d, s, t)
    } else if id == 27 {
        loading(ui)
    } else if id == 28 {
        if t % 24 == 0 {
            ui.open_dialog('d')
        } else if t % 24 == 12 {
            ui.close_dialog('d')
        }
        dashboard(ui, d, 0)
        ui.dialog('d').title('打开这个文件？').children(fn(ptr<core.ui_core_t> ui) {
            ui.text(d.pool[3]).show()
            ui.button('好').primary().show()
        })
    } else if id == 29 {
        menu(ui, d, s)
    } else if id == 30 {
        if t % 10 == 1 && s.toasted != t {
            s.toasted = t
            ui.toast(d.app_a[t / 10 % 12]).description(d.pool[t]).success().show()
        }
        dashboard(ui, d, 0)
    } else if id == 31 {
        accordion(ui, d, s, t)
    } else if id == 32 {
        ui.column().fill().p(20.0).children(fn(ptr<core.ui_core_t> ui) {
            s.a = ui.combobox(&s.choice, d.options).w(px(300.0)).response().rect()
        })
    } else if id == 33 {
        sliders(ui, s)
    } else if id == 34 {
        split(ui, d, s, t)
    } else if id == 35 {
        s.day = core.date_new(2026, 1, 15).add_months((t % 36) as i32)
        ui.column().fill().p(20.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.key((t % 36) as u64, fn(ptr<core.ui_core_t> ui) { ui.calendar(&s.day).show() })
        })
    } else if id == 36 {
        var c = render.color_hex(((t * 40503) % 0xffffff) as u32)
        ui.column().fill().p(20.0).children(fn(ptr<core.ui_core_t> ui) {
            s.a = ui.color_picker(&c).response().rect()
        })
    } else if id == 37 {
        reorder(ui, d, s)
    } else if id == 38 {
        tree(ui, d, s, t)
    } else if id == 39 {
        widgets(ui, d, s)
    } else if id == 40 {
        var th = core.theme_light(is_macos())
        if t % 2 != 0 { th = core.theme_dark(is_macos()) }
        ui.with_theme(th, fn(ptr<core.ui_core_t> ui) { dashboard(ui, d, 0) })
    } else if id == 42 {
        more_widgets(ui, d, s)
    } else if id == 43 {
        panels(ui, d, s, t)
    } else if id == 44 {
        drag_drop(ui, d)
    } else if id == 45 {
        ui.column().fill().p(20.0).gap(10.0).children(fn(ptr<core.ui_core_t> ui) {
            var j = 0
            for j < 14 {
                var r = ui.text(d.pool[j]).w_fill().selectable().response()
                if j == t / 48 % 5 * 3 { s.a = r.rect() }
                j += 1
            }
        })
    } else {
        ui.column().w_px(500.0 + (t % 300) as f32).h_fill().children(fn(ptr<core.ui_core_t> ui) { dashboard(ui, d, 0) })
    }
}

// ---- Input ----

fn point(ptr<core.input_frame_t> input, f32 x, f32 y) {
    input.has_pointer = true
    input.pointer_x = x
    input.pointer_y = y
}

fn press(ptr<core.input_frame_t> input, f32 x, f32 y) {
    point(input, x, y)
    input.pressed = true
    input.down = true
}

// The input of frame `i`.
fn drive(ptr<core.input_frame_t> input, ptr<scenes_t> app, int i) {
    var id = app.id
    var a = app.s.a
    var cx = a.x + a.w / 2.0
    var cy = a.y + a.h / 2.0
    var clicks = id == 16 || id == 29 || id == 32 || id == 36
    if id == 6 || id == 18 || id == 39 || id == 42 {
        point(input, 200.0, 300.0)
        input.scroll = 7.0
    } else if id == 7 {
        point(input, 200.0, 60.0 + (i % 17) as f32 * 28.0)
    } else if id == 21 {
        point(input, 70.0 + (i % 6) as f32 * 130.0, 80.0 + (i / 6 % 4) as f32 * 136.0)
    } else if clicks && i == 3 {
        press(input, cx, cy)
    } else if clicks && i == 4 {
        input.released = true
        input.down = false
    } else if (id == 16 || id == 32) && i > 4 {
        if i % 8 == 0 {
            var k = 0
            for k < 7 {
                input.keys.push(core.KEY_BACKSPACE)
                k += 1
            }
        } else if id == 16 {
            input.push_text('字')
        } else {
            var at = i % 8
            var c = 's'
            if at == 2 || at == 4 { c = 'a' }
            if at == 3 { c = 'f' }
            if at == 5 { c = 'r' }
            if at == 6 { c = 'i' }
            if at == 7 { c = ' ' }
            input.push_text(c)
        }
    } else if id == 29 && i > 4 {
        point(input, a.x + 40.0, a.y + a.h + 50.0 + (i % 10) as f32 * 30.0)
    } else if id == 17 && i == 3 {
        press(input, 100.0, 60.0)
    } else if id == 17 && i > 3 {
        point(input, 100.0 + (i * 7 % 500) as f32, 60.0 + (i * 5 % 480) as f32)
    } else if id == 33 && i == 3 {
        press(input, a.x + 20.0, cy)
    } else if id == 33 && i > 3 {
        point(input, a.x + 20.0 + (i * 4 % 450) as f32, cy)
    } else if id == 37 && i == 3 {
        press(input, 200.0, 40.0)
    } else if id == 37 && i > 3 {
        point(input, 200.0, 40.0 + (i * 4 % 440) as f32)
    } else if id == 43 {
        var kind = i / 40 % 6
        var step = i % 40
        point(input, 700.0, 580.0)
        if kind > 2 && step >= 3 && step < 25 { point(input, cx, cy) }
        var presses = kind == 3 || kind == 5
        if kind == 5 && step == 3 {
            input.secondary = true
        } else if presses && (step == 3 || step == 25) {
            input.pressed = true
            input.down = true
        } else if presses && (step == 4 || step == 26) {
            input.released = true
            input.down = false
        }
    } else if id == 44 && i == 3 {
        press(input, 100.0, 70.0)
    } else if id == 44 && i > 3 {
        point(input, 100.0 + (i * 9 % 640) as f32, 70.0 + (i * 5 % 330) as f32)
    } else if id == 45 {
        // A drag over one text after the other, which stays selected for a while; then a press beside them.
        var step = i % 48
        if step > 1 && step < 32 { point(input, 20.0 + (step * 11) as f32, cy) }
        if step == 41 { point(input, 790.0, 595.0) }
        if step == 2 || step == 42 {
            input.pressed = true
            input.down = true
        } else if step == 32 || step == 43 {
            input.released = true
            input.down = false
        }
    }
}

// ---- Running ----

fn is_macos():bool {
    return core.platform_native_backend_name() == 'appkit-dynamic'
}

fn env(string name):string {
    var raw = libc.getenv(name.to_cstr())
    if (raw as anyptr) == (0 as anyptr) { return '' }
    var n = 0
    for true {
        var c = *((raw as anyptr as int + n) as anyptr as ptr<u8>)
        if c == 0 { break }
        n += 1
    }
    if n == 0 { return '' }
    return string.alloc(&ac.heap, raw as anyptr, n)
}

fn env_int(string name, int fallback):int {
    var s = env(name)
    if s.len() == 0 { return fallback }
    var v = 0
    var i = 0
    for i < s.len() {
        v = v * 10 + (s[i] as int - 48)
        i += 1
    }
    return v
}

fn put_hash(ptr<vec<u8>> b, render.snapshot_t snap) {
    var h = 0xcbf29ce484222325 as u64
    var i = 0
    var n = (snap.width as int) * (snap.height as int)
    for i < n {
        h = (h ^ ((snap.pixels[i] & 0xffffff) as u64)) * (0x100000001b3 as u64)
        i += 1
    }
    var digits = '0123456789abcdef'
    var shift = 60
    var some = false
    for shift >= 0 {
        var v = ((h >> (shift as u64)) & (15 as u64)) as int
        if v != 0 { some = true }
        if some { b.push(digits[v]) }
        shift -= 4
    }
    b.push(32)
}

fn dump(string dir, int id, int frame, render.snapshot_t snap) {
    var b = vec<u8>.alloc(&ac.heap, 0, 0)
    put(&b, dir)
    put(&b, '/n_')
    put_int(&b, id)
    b.push(95)
    put_int(&b, frame)
    b.push(95)
    put_int(&b, snap.width as int)
    b.push(120)
    put_int(&b, snap.height as int)
    put(&b, '.raw')
    var f = libc.fopen(text_of(&b).to_cstr(), 'wb'.to_cstr())
    libc.fwrite(&snap.pixels[0] as anyptr, 4 as u64, (snap.width as u64) * (snap.height as u64), f)
    libc.fclose(f)
}

fn sort(ptr<vec<f64>> v) {
    var i = 1
    for i < v.len() {
        var x = (*v)[i]
        var k = i
        for k > 0 && (*v)[k - 1] > x {
            (*v)[k] = (*v)[k - 1]
            k -= 1
        }
        (*v)[k] = x
        i += 1
    }
}

// The wall clock, in nanoseconds: ui_scenes.py knows when it started the program.
fn wall_ns():u64 {
    var t = libc.timespec{}
    libc.clock_gettime(0, &t)
    return t.tv_sec as u64 * 1000000000 + t.tv_nsec as u64
}

fn run(ptr<data_t> d, int id, u64 entered) {
    var app = scenes_t{id: id, d: d}
    app.s.query = ''
    app.s.name = ''
    app.s.doc = ''
    app.s.shown = vec<int>.alloc(&ac.heap, 0, 0)
    app.s.items = vec<int>.alloc(&ac.heap, 0, 0)
    app.s.open = core.tree_set_new()
    app.s.line = render.path_new()
    app.s.area = render.path_new()
    app.s.high = 80.0
    app.s.value = 20.0
    app.s.seats = 5
    app.s.picked = -1
    app.s.marks = vec<int>.alloc(&ac.heap, 0, 0)
    app.s.picks = vec<int>.alloc(&ac.heap, 0, 0)
    app.s.at = core.layout_point_t{x: 480.0, y: 200.0}
    var i = 0
    for i < 12 {
        app.s.items.push(i)
        i += 1
    }
    if id == 1 { app.s.query = 's' }
    if id == 16 || id == 17 {
        var b = vec<u8>.alloc(&ac.heap, 0, 0)
        i = 0
        for i < 200 {
            put(&b, d.pool[i])
            b.push(10)
            i += 1
        }
        app.s.doc = text_of(&b)
    }
    var is_launcher = id < 2
    var theme = core.theme_light(is_macos())
    if is_launcher { theme.background = gray(0xff).alpha(0.0) }
    var dir = env('DUMP')
    var every = env('CHECK').len() > 0
    // PACE=16667 waits so many microseconds before each frame, as a window does.
    var pace = env_int('PACE', 0)
    var dump_at = env_int('DUMP_AT', 130)
    var times = vec<f64>.alloc(&ac.heap, 0.0, 0)
    var hashes = vec<u8>.alloc(&ac.heap, 0, 0)
    var first = 0.0
    var made = core.monotonic_now_ns()
    var w = 800.0 as f32
    var h = 600.0 as f32
    if is_launcher {
        w = 640.0
        h = 468.0
    }
    var target = core.offscreen_new(w, h, 2.0)
    if is_launcher { target = target.transparent(true) }
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), w, h, theme)
    runner.start()
    i = 0
    for i < WARMUP + FRAMES {
        drive(&runner.ui.ctx.input, &app, i)
        app.tick = i
        if id == 22 { target.invalidate() }
        if pace > 0 { libc.usleep(pace as u32) }
        var start = core.monotonic_now_ns()
        target.frame(&runner, (i * 16667) as f64 / 1000000.0)
        var end = core.monotonic_now_ns()
        if i == 0 { first = (end - made) as f64 / 1000000.0 }
        if env('START').len() > 0 {
            println('START|', entered, '|', first)
            return
        }
        if i >= WARMUP { times.push((end - start) as f64 / 1000000.0) }
        if every || i == 2 || i == 25 || i == 61 || i == 130 || i == 259 {
            var snap = target.snapshot()
            put_hash(&hashes, snap)
            if dir.len() > 0 && i == dump_at { dump(dir, id, i, snap) }
        }
        i += 1
    }
    sort(&times)
    println('SCENE|', id, '|', d.scenes[id], '|', times[FRAMES / 2], '|', times[FRAMES * 95 / 100], '|', first, '|', text_of(&hashes))
}

fn main() {
    var entered = wall_ns()
    var d = data_t{}
    data(&d)
    var only = env_int('ONLY', -1)
    var id = 0
    for id < SCENES {
        if only < 0 || only == id { run(&d, id, entered) }
        id += 1
    }
}
