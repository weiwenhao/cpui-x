import cpui.core as core
import cpui.icons as icons
import cpui.render as r
import libc

// Two windows that draw what changed, with one and with four threads, against one that draws every frame whole: the
// same pixels after each of some thousand random changes to a page that has about everything in it.

int g_pass = 0
int g_fail = 0
u64 g_seed = 88172645463325252

fn random(int n):int {
    g_seed = g_seed ^ (g_seed << 13)
    g_seed = g_seed ^ (g_seed >> 7)
    g_seed = g_seed ^ (g_seed << 17)
    return ((g_seed >> 11) % (n as u64)) as int
}

fn check(bool cond, string label):void {
    if cond {
        g_pass += 1
    } else {
        g_fail += 1
        println('FAIL:', label)
    }
}

const SHORTS = 10

fn short(int i):string {
    [string; 10] all = [
        'Wave AV fi', '你好，界面。', 'שלום abc 12', 'مرحبا بالعالم', 'g', '🙂 ok 🙂', 'The quick brown fox jumps over the lazy dog', 'į̣é',
        'Ready', 'Reads',
    ]
    return all[i % SHORTS]
}

const LONGS = 7

fn long(int i):string {
    [string; 7] all = [
        'A message of some length that wraps over a few lines of its card, as they do.',
        'A message of some length that wraps over a few rows of its card, as they do.',
        '需要换行的一段文字，里面有标点。它比一行长得多，所以会分成几行来画。',
        'טקסט ארוך בעברית that turns to English in the middle וחוזר שוב אל העברית.',
        'One\nTwo\nThree\nFour',
        'One\nTwo and a half\nThree\nFour\nFive',
        'fi ffl AVAWA To. Té į̣ 🙂🙂 end of line after line of letters that reach out: ÅÄgjpqy',
    ]
    return all[i % LONGS]
}

// The same but for those from right to left: with an ellipsis they reach out of their box on the left, in CPUI as here,
// further than what is drawn again.
fn short_ltr(int i):string {
    var k = i % SHORTS
    if k == 2 || k == 3 { k += 4 }
    return short(k)
}

fn long_ltr(int i):string {
    if i % LONGS == 3 { return long(0) }
    return long(i)
}

fn tone(int i):r.color_t {
    [u32; 7] all = [0xffffff, 0xf1f5f9, 0x1e293b, 0x3574f0, 0xffcc00, 0x101010, 0xe11d48]
    return r.color_hex(all[i % 7])
}

const KINDS = 13
const ITEMS = 12
const ROWS = 24
// In the label at the top right.
const LABEL_Y = 14.0

type item_t = struct {
    u64 id
    int kind
    int text
    int ink
    // Over 9: half transparent; over 6: none.
    int fill
    int round
    int border
    // 1 a shadow, 2 a ring, 3 a gradient, 4 a shadow with an offset and a spread.
    int look
    int height
    f32 dx
    f32 dy
    f32 opacity
    int seed
    u64 revision
    bool revised
}

type page_t:core.app_paint_t = struct {
    [item_t; 12] items
    int count
    [int; 24] rows
    int listed
    int marked
    bool banner
    bool section
    bool hint
    bool popup
    f32 popup_x
    f32 popup_y
    bool editor
    int top
    // Room at the right: all of the page is laid out in another width.
    int room
    f32 slide
    int mark_from
    int mark_to
    // The editor's; each window has its own.
    string text
    core.bitmap_t bitmap
}

pub fn page_t.paint(*self, u32 tag, ptr<r.frame_t> frame, r.rect_t at):void {
    // An area is told where it was scrolled to, a thousandth of a pixel off, and CPUI moves its pixels all the same: from the
    // pixel it starts in, whichever side of its edge or middle that is.
    var rect = at
    rect.x = libc.floorf(at.x * frame.scale + 0.26) / frame.scale
    rect.y = libc.floorf(at.y * frame.scale + 0.26) / frame.scale
    var seed = tag as u64
    var i = 0
    for i < 4 {
        seed = seed * 6364136223846793005 + 1442695040888963407
        // Within the area: which side of a pixel it is cut on goes by that thousandth too.
        var a = ((seed >> 20) % 40) as f32
        var b = ((seed >> 28) % 7) as f32
        var box = r.rect_new(rect.x + a, rect.y + b, (4 + (seed >> 36) % 40) as f32, (2 + (seed >> 44) % 7) as f32)
        var color = tone(((seed >> 50) % 7) as int)
        if (seed >> 56) % 3 == 0 { color = color.alpha(0.5 as f32) }
        if (seed >> 58) % 2 == 0 {
            frame.rounded(box, 4.0 as f32, color)
        } else {
            frame.rect(box, color)
        }
        i += 1
    }
}

fn page_t.draw(*self, ptr<core.painter_t> p, ptr<item_t> item):void {
    var ink = tone(item.ink)
    var a = (item.seed % 30) as f32 / 3.0
    var kind = item.seed % 5
    if kind == 0 {
        p.line(2.0 as f32, 3.0 as f32 + a, 60.0 as f32, 18.0 as f32 - a, 1.5 as f32, ink)
        p.circle(80.0 as f32, 11.0 as f32, 4.0 as f32 + a / 3.0, 1.0 as f32, ink)
    } else if kind == 1 {
        var path = r.path_new()
        path.move_to(4.0 as f32, 20.0 as f32)
        path.quad_to(30.0 as f32, a - 6.0, 70.0 as f32, 18.0 as f32)
        path.cubic_to(80.0 as f32, 24.0 as f32, 90.0 as f32, a, 100.0 as f32, 6.0 as f32)
        p.stroke_path(path, r.stroke_style_new(2.0 as f32), ink)
    } else if kind == 2 {
        var path = r.path_new()
        path.move_to(a, 2.0 as f32)
        path.line_to(90.0 as f32, 8.0 as f32)
        path.line_to(40.0 as f32, 22.0 as f32)
        path.close()
        p.fill_path(path, r.FILL_RULE_NON_ZERO, ink)
    } else if kind == 3 {
        [r.color_stop_t; 2] stops = [r.color_stop_new(ink, 0.0 as f32), r.color_stop_new(tone(item.ink + 3), 1.0 as f32)]
        p.fill_gradient(r.rect_new(a, 1.0, 80.0, 20.0), 5.0 as f32, r.gradient_linear(a * 9.0), &stops[0], 2)
    } else {
        p.rounded(r.rect_new(a, 2.0, 70.0, 18.0), 6.0 as f32, ink.alpha(0.4 as f32))
        p.icon(icons.ICON_SEARCH, r.rect_new(80.0 + a, 3.0, 16.0, 16.0), ink)
    }
}

fn page_t.item(*self, ptr<core.ui_core_t> ui, ptr<item_t> item):void {
    var ink = tone(item.ink)
    var box = ui.column().w_fill().p(5.0 as f32).gap(3.0 as f32).rounded(item.round as f32)
    if item.fill < 7 { box = box.bg(tone(item.fill)) }
    if item.fill > 9 { box = box.bg(tone(item.fill).alpha(0.4 as f32)) }
    if item.border > 0 { box = box.border(item.border as f32, r.color_hex(0x94a3b8)) }
    if item.look == 1 { box = box.shadow(9.0 as f32, 2.0 as f32, r.color_hex(0x000000).alpha(0.3 as f32)) }
    if item.look == 2 { box = box.ring(2.0 as f32, r.color_hex(0x3574f0).alpha(0.5 as f32)) }
    if item.look == 3 { box = box.bg_gradient(core.style_gradient_linear(item.seed as f32, tone(item.fill), tone(item.ink))) }
    if item.look == 4 { box = box.box_shadow(core.box_shadow_t{blur: 6.0, offset_x: -3.0, offset_y: 5.0, spread: 2.0, color: r.color_hex(0x0f172a).alpha(0.4 as f32)}) }
    if item.dx != 0.0 as f32 || item.dy != 0.0 as f32 { box = box.offset(item.dx, item.dy) }
    if item.opacity < 1.0 as f32 { box = box.opacity(item.opacity) }
    if item.kind == 7 || item.kind == 8 { box = box.overflow_hidden() }
    box.children(fn(ptr<core.ui_core_t> ui) {
        var kind = item.kind
        if kind == 0 {
            ui.row().w_fill().h_px(item.height as f32).gap(5.0 as f32).items_center().children(fn(ptr<core.ui_core_t> ui) {
                ui.icon(icons.ICON_STAR).size(14.0 as f32).show()
                ui.text(short(item.text)).text_color(ink).no_wrap().show()
                ui.spacer()
                ui.text(short(item.text + 3)).muted().show()
            })
        } else if kind == 1 {
            ui.text(long(item.text)).text_color(ink).selectable().show()
        } else if kind == 2 {
            ui.text(long_ltr(item.text)).text_color(ink).line_clamp(2 as u32).show()
        } else if kind == 3 {
            ui.text(long_ltr(item.text)).truncate().show()
            ui.text(long(item.text)).align(core.ALIGN_END).show()
        } else if kind == 4 {
            ui.row().gap(6.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
                ui.image(self.bitmap).size(core.sizing_fixed(20.0 as f32 + item.height as f32), core.sizing_fixed(item.height as f32)).show()
                ui.text(short(item.text)).text_px(11.0 as f32 + (item.seed % 9) as f32).show()
            })
        } else if kind == 5 {
            ui.canvas(core.sizing_fixed(110.0 as f32), core.sizing_fixed(24.0 as f32)).paint(fn(ptr<core.painter_t> p) { self.draw(p, item) })
        } else if kind == 6 {
            var area = ui.custom_area(item.seed as u32, core.sizing_fixed(90.0 as f32), core.sizing_fixed(16.0 as f32))
            if item.revised { area = area.revision(item.revision) }
            area.show()
        } else if kind == 7 {
            // What is cut by round corners moves in them.
            ui.column().w_fill().h_px(30.0 as f32).gap(2.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
                ui.column().offset(0.0 as f32, -((item.seed % 20) as f32)).w_fill().children(fn(ptr<core.ui_core_t> ui) {
                    ui.text(long(item.text)).show()
                })
            })
        } else if kind == 8 {
            ui.container_begin(ui.scroll().w_fill().h_px(46.0 as f32))
            var i = 0
            for i < 8 {
                ui.row().w_fill().px(4.0 as f32).bg(tone((item.text + i) % 2)).children(fn(ptr<core.ui_core_t> ui) {
                    ui.text(short(item.text + i)).text_color(tone(5)).show()
                })
                i += 1
            }
            ui.container_end()
        } else if kind == 9 {
            ui.row().gap(3.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
                var i = 0
                for i < 5 {
                    ui.row().w_px(24.0 as f32).h_px(item.height as f32).rounded(((item.seed + i) % 9) as f32).bg(tone(item.seed + i)).show()
                    i += 1
                }
            })
        } else if kind == 10 {
            ui.row().h_px(16.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
                ui.text(short(item.text)).show()
                // Over its neighbors.
                ui.row().absolute().left(60.0 as f32 + (item.seed % 40) as f32).top(-9.0 as f32).px(5.0 as f32).rounded_full().bg(tone(6)).children(fn(ptr<core.ui_core_t> ui) {
                    ui.text(short(item.text + 1)).text_px(10.0 as f32).text_color(tone(0)).show()
                })
            })
        } else if kind == 11 {
            ui.button(short(item.text)).show()
        } else {
            ui.grid_cols(3 as u32).w_fill().gap(4.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
                var i = 0
                for i < 6 {
                    ui.text(short_ltr(item.text + i)).truncate().show()
                    i += 1
                }
            })
        }
    })
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var theme = ui.theme
    if self.hint {
        ui.row().absolute().left(6.0 as f32).top(2.0 as f32).children(fn(ptr<core.ui_core_t> ui) { ui.text('hint').muted().show() })
    }
    if self.banner {
        ui.row().w_fill().h_px(21.0 as f32).px(8.0 as f32).items_center().bg(theme.surface).children(fn(ptr<core.ui_core_t> ui) {
            var mark = ui.text_mark()
            ui.write_str('第 ')
            ui.write_int(self.marked)
            ui.write_str(' 条')
            ui.text_written(mark).show()
        })
    }
    ui.row().w_fill().h_fill().children(fn(ptr<core.ui_core_t> ui) {
        ui.container_begin(ui.scroll().fill())
        ui.column().w_fill().p(9.0 as f32).pr(9.0 as f32 + self.room as f32 / 2.0).pt(self.top as f32 / 3.0).gap(6.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
            if self.section {
                ui.column().w_fill().p(6.0 as f32).bg(theme.muted).children(fn(ptr<core.ui_core_t> ui) {
                    ui.text(long(0)).show()
                    ui.text(short(1)).muted().show()
                })
            }
            var i = 0
            for i < self.count {
                var item = &self.items[i]
                ui.key(item.id, fn(ptr<core.ui_core_t> ui) { self.item(ui, item) })
                i += 1
            }
        })
        ui.container_end()
        ui.column().w_px(150.0 as f32).h_fill().p(6.0 as f32).gap(6.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
            ui.text(short(self.marked)).no_wrap().selectable().show()
            if self.editor {
                var area = ui.textarea(&self.text).autofocus().h_px(110.0 as f32)
                if self.mark_from < self.mark_to && self.mark_to <= self.text.len() { area = area.highlight(self.mark_from, self.mark_to, r.color_hex(0xfde68a)) }
                area.show()
            }
            // Rows cut by round corners, scrolled, added and taken away.
            ui.column().w_fill().h_fill().rounded(9.0 as f32).border(1.0 as f32, theme.border).overflow_hidden().children(fn(ptr<core.ui_core_t> ui) {
                ui.container_begin(ui.scroll().fill())
                var i = 0
                for i < self.listed {
                    var row = ui.row().w_fill().h_px(20.0 as f32).px(6.0 as f32).items_center()
                    if i == self.marked { row = row.bg(r.color_hex(0x3574f0).alpha(0.3 as f32)) }
                    row.children(fn(ptr<core.ui_core_t> ui) { ui.text(short(self.rows[i])).no_wrap().show() })
                    i += 1
                }
                ui.container_end()
            })
        })
    })
    if self.popup {
        ui.overlay(core.place_at(self.popup_x, self.popup_y)).p(8.0 as f32).gap(4.0 as f32).rounded(8.0 as f32).bg(theme.background).border(1.0 as f32, theme.border)
            .shadow(12.0 as f32, 3.0 as f32, r.color_hex(0x000000).alpha(0.3 as f32)).children(fn(ptr<core.ui_core_t> ui) {
                ui.text(short(self.marked)).show()
                ui.text('Popup').muted().show()
            })
    }
}

fn change(ptr<item_t> item):void {
    item.kind = random(KINDS)
    item.text = random(70)
    item.ink = random(7)
    item.fill = random(14)
    item.round = random(4) * 4
    item.border = random(3)
    item.look = random(9)
    item.height = 12 + random(24)
    item.seed = random(100000)
    item.revised = random(2) == 0
    item.revision += 1
    item.opacity = 1.0 as f32
    if random(6) == 0 { item.opacity = random(10) as f32 / 10.0 }
    item.dx = 0.0 as f32
    item.dy = 0.0 as f32
}

const WINDOWS = 3

type window_t = struct {
    ptr<page_t> page
    core.offscreen_t target
    core.app_runner_t runner
}

// What a step does beside the page itself.
type step_t = struct {
    string what
    string also
    bool has_pointer
    f32 x
    f32 y
    bool down
    bool up
    f32 wheel
    int key
    bool shift
    string typed
    bool composes
    string preedit
}

fn page_t.step(*self, ptr<step_t> step, f32 width, f32 height):void {
    var what = random(44)
    var i = random(self.count)
    var item = &self.items[i]
    if what == 0 {
        step.what = 'nothing'
    } else if what < 3 {
        step.what = 'an item more'
        if self.count == ITEMS { return }
        if random(3) == 0 { i = 0 }
        var k = self.count
        for k > i {
            self.items[k] = self.items[k - 1]
            k -= 1
        }
        self.count += 1
        var added = item_t{id: 1000 as u64 + (random(1000000000) as u64)}
        change(&added)
        self.items[i] = added
    } else if what == 3 {
        step.what = 'an item less'
        if self.count < 4 { return }
        var k = i
        for k + 1 < self.count {
            self.items[k] = self.items[k + 1]
            k += 1
        }
        self.count -= 1
    } else if what == 4 {
        step.what = 'items swapped'
        var other = random(self.count)
        var held = self.items[i]
        self.items[i] = self.items[other]
        self.items[other] = held
    } else if what < 7 {
        step.what = 'an item changed'
        change(item)
    } else if what == 7 {
        step.what = 'another text'
        item.text = random(70)
        if random(2) == 0 { item.ink = random(7) }
    } else if what == 8 {
        step.what = 'a drawing or an area changed'
        item.seed = random(100000)
        item.revision += 1
    } else if what == 9 {
        step.what = 'the section'
        self.section = !self.section
    } else if what == 10 {
        step.what = 'the hint'
        self.hint = !self.hint
    } else if what == 11 {
        step.what = 'the banner'
        self.banner = !self.banner
    } else if what == 12 {
        step.what = 'the popup'
        if self.popup && random(3) == 0 {
            self.popup = false
        } else {
            self.popup = true
            self.popup_x = random(width as int) as f32
            self.popup_y = random(height as int) as f32 + (random(4) as f32) / 4.0
        }
    } else if what == 13 {
        step.what = 'the top'
        // Whole pixels more often than not.
        self.top = random(20) * 3
        if random(3) == 0 { self.top = random(60) }
    } else if what < 16 {
        step.what = 'a slide'
        item.dx += (random(30) - 15) as f32 / 7.0
        item.dy += (random(30) - 15) as f32 / 7.0
    } else if what == 16 {
        step.what = 'opacity'
        item.opacity = random(11) as f32 / 10.0
    } else if what < 19 {
        step.what = 'rows of the list'
        var at = random(3)
        if self.listed == ROWS {
            self.listed -= 1 + random(4)
        } else {
            var k = self.listed
            for k > at {
                self.rows[k] = self.rows[k - 1]
                k -= 1
            }
            self.rows[at] = random(SHORTS)
            self.listed += 1
        }
    } else if what == 19 {
        step.what = 'the marked row'
        self.marked = random(ROWS)
    } else if what == 20 {
        step.what = 'the highlight'
        self.mark_from = random(40)
        self.mark_to = self.mark_from + random(40)
    } else if what == 21 {
        step.what = 'the editor'
        if random(4) == 0 { self.editor = !self.editor }
    } else if what < 30 {
        step.what = 'a scroll'
        step.has_pointer = true
        step.x = random(width as int) as f32
        step.y = (150 + random(150)) as f32
        step.wheel = (random(90) - 40) as f32
    } else if what < 40 {
        step.what = 'input'
    } else if what < 43 {
        step.what = 'the width'
        // A little more or less, as when a window is dragged.
        self.room += random(9) - 4
        if self.room < 0 || self.room > 60 { self.room = random(60) }
    } else {
        // Into the label beside the page, where the next steps drag.
        step.what = 'a press'
        step.has_pointer = true
        step.down = true
        step.x = width - 144.0 + random(130) as f32
        step.y = LABEL_Y
        if self.banner { step.y += 21.0 }
    }
}

fn step_t.input(*self, f32 width):void {
    var what = random(12)
    [string; 7] typed = ['a', ' ', 'words ', '字', 'של', '🙂', '\n']
    [int; 10] keys = [
        core.KEY_LEFT, core.KEY_RIGHT, core.KEY_UP, core.KEY_DOWN, core.KEY_BACKSPACE, core.KEY_ENTER, core.KEY_WORD_LEFT, core.KEY_HOME, core.KEY_DELETE,
        core.KEY_END,
    ]
    [string; 4] composed = ['', 'に', 'ni hao', 'של']
    if what < 4 {
        self.typed = typed[random(7)]
    } else if what < 8 {
        self.key = keys[random(10)]
        self.shift = random(3) == 0
    } else if what == 8 {
        self.composes = true
        self.preedit = composed[random(4)]
    } else {
        self.has_pointer = true
        self.x = random(width as int) as f32
        self.y = random(300) as f32
        self.down = random(3) == 0
    }
}

fn feed(ptr<window_t> w, ptr<step_t> step):void {
    var input = &w.runner.ui.ctx.input
    if step.has_pointer { w.runner.push_pointer_move(step.x, step.y) }
    if step.down { w.runner.push_pointer_down(step.x, step.y) }
    if step.up { w.runner.push_pointer_up(step.x, step.y) }
    if step.wheel != 0.0 as f32 { w.runner.push_scroll(step.wheel, 0.0 as f32, false) }
    input.shift = step.shift
    if step.key >= 0 { input.push_key(step.key) }
    if step.typed.len() > 0 { input.push_text(step.typed) }
    if step.composes { input.preedit = step.preedit }
}

fn far(u32 a, u32 b):int {
    var most = 0
    var shift = 0
    for shift < 32 {
        var d = ((a >> (shift as u32)) & 255) as int - ((b >> (shift as u32)) & 255) as int
        if d < 0 { d = -d }
        if d > most { most = d }
        shift += 8
    }
    return most
}

// Whether a line is drawn around the pixel x, y: by a drawing, as a ring, or as the border of round corners. The masks of
// lines are kept by their shape in 64ths of a pixel, and the first drawn of those that round alike is used for all, in CPUI
// as here: which one that is depends on what was drawn before, and so may a level or two of what it covers.
fn drawn_at(ptr<core.ui_core_t> ui, f32 scale, int x, int y):bool {
    var i = 0
    var px = x as f32 / scale
    var py = y as f32 / scale
    for i < ui.elements.len() {
        var style = &ui.tree.nodes[i].style
        if ui.elements[i].kind == core.UI_CORE_CONTENT_DRAWING || style.has_ring || (style.has_border && style.radius.top_left > 0.0 as f32) {
            var ink = ui.tree.nodes[i].rect
            if px >= ink.x - 3.0 && px <= ink.x + ink.w + 3.0 && py >= ink.y - 3.0 && py <= ink.y + ink.h + 3.0 { return true }
        }
        i += 1
    }
    return false
}

// More than that is off where zeno cuts a curve in two that it otherwise takes for a line. It does so by points in 256ths of
// a pixel, rounded toward zero from the corner of what is drawn: those above a part of the window go the other way than in
// a whole one. That is a few pixels at a corner.
const CURVE_LEVELS = 40
const CURVE_PIXELS = 24

// Whether the row y lies where a box between two pixels cuts off what it holds. CPUI rounds that edge up for what it draws, to
// the nearest for what it fills along with the background, and from where the box is unscrolled for a node, from where it is
// for the damage: what is in that row goes by how the frame came about.
fn cut_at(ptr<core.ui_core_t> ui, f32 scale, int x, int y):bool {
    var i = 0
    for i < ui.elements.len() {
        var node = &ui.tree.nodes[i]
        i += 1
        if !node.style.clip || (x as f32) < node.rect.x * scale - 1.0 || (x as f32) > (node.rect.x + node.rect.w) * scale + 1.0 { continue }
        var top = node.rect.y * scale
        var end = (node.rect.y + node.rect.h) * scale
        if top != libc.floorf(top) && y as f32 > top - 1.5 && (y as f32) < top + 0.5 { return true }
        if end != libc.floorf(end) && y as f32 > end - 1.5 && (y as f32) < end + 0.5 { return true }
    }
    return false
}

// The first pixel that differs, -1 for none.
fn first_difference(ptr<window_t> a, ptr<window_t> b, f32 scale):int {
    var p = a.target.target.pixels
    var q = b.target.target.pixels
    if p.len() != q.len() { return 0 }
    if libc.memcmp(&p[0] as anyptr, &q[0] as anyptr, (p.len() * 4) as u64) == 0 { return -1 }
    var w = a.target.target.width as int
    var curves = 0
    var i = 0
    for i < p.len() {
        if p[i] != q[i] && !cut_at(&a.runner.ui, scale, i % w, i / w) {
            var off = far(p[i], q[i])
            if off > 2 { curves += 1 }
            if off > CURVE_LEVELS || curves > CURVE_PIXELS || !drawn_at(&a.runner.ui, scale, i % w, i / w) { return i }
        }
        i += 1
    }
    return -1
}

fn resize(ptr<window_t> w, f32 width, f32 height, f32 scale):void {
    w.runner.width = width
    w.runner.height = height
    w.runner.scale = scale
    w.target.target.resize_surface((width * scale) as i32, (height * scale) as i32, scale)
}

fn run(u64 seed, int steps):void {
    g_seed = seed
    var is_mac = core.platform_native_backend_name() == 'appkit-dynamic'
    [f32; 5] scales = [1.0 as f32, 2.0 as f32, 1.25 as f32, 1.5 as f32, 3.0 as f32]
    [u8; 1536] rgba = [0; 1536]
    var i = 0
    for i < 1536 {
        rgba[i] = (random(156) + 100) as u8
        i += 1
    }
    var page = page_t{count: 6, listed: 9, editor: true, marked: 2, text: '', bitmap: core.bitmap_from_rgba(24, 16, &rgba[0] as anyptr, 1536).bitmap}
    i = 0
    for i < ITEMS {
        page.items[i].id = (i + 1) as u64
        change(&page.items[i])
        i += 1
    }
    [anyptr; 3] windows = [null, null, null]
    [int; 3] threads = [1, 4, 1]
    [string; 2] names = ['one thread', 'four threads']
    var width = 390.0 as f32
    var height = 330.0 as f32
    i = 0
    for i < WINDOWS {
        var held = libc.malloc(@sizeof(page_t) as u64) as ptr<page_t>
        *held = page
        held.text = 'The first line\nand more of it, long enough to wrap\n第三行\nthe last'
        var target = core.offscreen_new(width, height, 1.0 as f32)
        var w = libc.malloc(@sizeof(window_t) as u64) as ptr<window_t>
        *w = window_t{
            page: held,
            target: target.with_threads(threads[i]),
            runner: core.app_runner_new_theme(core.app_runner_app_with_paint(held), width, height, core.theme_light(is_mac)),
        }
        w.runner.start()
        windows[i] = w as anyptr
        i += 1
    }
    var whole = windows[2] as ptr<window_t>
    var now = 0.0
    var bad = 0
    var partial = 0
    var moved = 0
    var scale = 1.0 as f32
    var dark = false
    var down = false
    var last = ''
    var n = 0
    for n < steps {
        var step = step_t{what: 'the first frame', also: '', key: -1, typed: '', preedit: ''}
        if n > 0 { page.step(&step, width, height) }
        // Two changes at once.
        if n > 0 && random(8) == 0 {
            step.also = step.what
            page.step(&step, width, height)
        }
        if step.what == 'input' { step.input(width) }
        if down {
            step.up = random(4) == 0
            step.down = false
            step.has_pointer = true
            step.x = random(width as int) as f32
            step.y = random(300) as f32
            if random(3) > 0 { step.x = width - 144.0 + random(130) as f32 }
        }
        down = step.down || (down && !step.up)
        if n * 5 / steps != (n - 1) * 5 / steps || random(200) == 0 {
            scale = scales[n * 5 / steps]
            width = 390.0 as f32 + (random(3) * 16) as f32
            height = 330.0 as f32 + (random(3) * 16) as f32
            step.what = 'another size'
            i = 0
            for i < WINDOWS {
                resize(windows[i] as ptr<window_t>, width, height, scale)
                i += 1
            }
        } else if random(90) == 0 {
            dark = !dark
            step.what = 'another theme'
        }
        now += 0.016
        i = 0
        for i < WINDOWS {
            var w = windows[i] as ptr<window_t>
            var text = w.page.text
            *w.page = page
            w.page.text = text
            var theme = core.theme_light(is_mac)
            if dark { theme = core.theme_dark(is_mac) }
            w.runner.ui.ctx.settings.theme = theme
            feed(w, &step)
            if i == 2 { w.target.invalidate() }
            w.target.frame(&w.runner, now)
            i += 1
        }
        i = 0
        for i < 2 {
            var w = windows[i] as ptr<window_t>
            var at = first_difference(w, whole, scale)
            if at >= 0 {
                bad += 1
                if bad < 6 {
                    var across = w.target.target.width as int
                    println('seed', seed, 'step', n, step.what, step.also, 'after', last, 'scale', scale, names[i], 'differs at', at % across, at / across)
                }
                // Not again in the frames that follow.
                w.target.invalidate()
            }
            i += 1
        }
        var target = &(windows[0] as ptr<window_t>).target.target
        if target.last_partial { partial += 1 }
        if target.last_had_move { moved += 1 }
        last = step.what
        n += 1
    }
    check(bad == 0, 'what changed alone gives the pixels of a whole frame')
    // That there was something to check.
    var damage = (windows[0] as ptr<window_t>).runner.ui.ctx.damage_state()
    check(partial > steps / 3, 'frames draw parts')
    check(moved > steps / 250, 'pixels move')
    check(damage.shifts > steps / 250, 'content moves without a scroll area')
    check(damage.rows_alone > steps / 250, 'rows of a text are declared alone')
    check(damage.resteps > steps / 20, 'nodes come into step again')
    println('seed', seed, 'of', steps, 'in parts', partial, 'moved', moved, 'shifted', damage.shifts, 'rows alone', damage.rows_alone, 'steps', damage.resteps)
}

fn main() {
    var more = libc.getenv('DAMAGE_STEPS'.to_cstr())
    if more as anyptr != null {
        var steps = libc.atoi(more) as int
        var i = 0
        for i < 8 {
            run((88172645463325 + i * 1000003) as u64, steps)
            i += 1
        }
    } else {
        run(88172645463325252, 3000)
        run(2463534242, 3000)
    }
    println('damage_random tests:', g_pass, 'passed,', g_fail, 'failed')
    assert(g_fail == 0)
}
