mod core

import libc
import reflect.{vec_t}
import cpui.src.font.{FONT_KIND_MONO, FONT_KIND_UI, font_new, font_ui, font_weight_bold, font_weight_normal}
import cpui.src.render

// Port of crates/cpui/src/ui/rich_text.rs: paragraphs of styled runs, with bold, italic, inline
// code, links and tags in one paragraph.
//
// Rust's key type K is generic (any Hash + Clone). As with Ui::key / Ui::key_str, a link's or
// tag's key is here either a string (`link`, `tag`) or a number (`link_id`, `tag_id`), for the
// paths, names, ids and enums of Rust's examples; the option of a clicked key holds both. Ui::rich_text takes the closure that declares the runs, as Rust does, and
// returns the paragraph, which its Element methods set up and `show`, `response`, `clicked`,
// `clicked_key`, `middle_clicked_key` or `key_with_response` place (Element's Drop).

// Option<K> of a link or tag's key.
pub type rich_key_option_t = struct {
    bool some
    // The key of `link` and `tag`; '' for one given a number.
    string key
    // The key of `link_id` and `tag_id`; 0 for one given a string.
    u64 id
}

// ui/text.rs InheritedFont: what the containers around give text that sets no font of its own.
pub type rich_inherited_font_t = struct {
    bool has_weight
    u16 weight
    bool has_italic
    bool italic
    bool has_kind
    int kind
}

// RichText<K> in an Element: a paragraph of runs in different styles, made by Ui::rich_text.
//
// The runs wrap together as one text, select together and copy as plain text. Links and tags
// report the key they were given when clicked, also with the middle button.
pub type ui_rich_text_t = struct {
    ptr<ui_core_t> ui
    u64 id
    ui_core_range_t text
    ui_core_range_t runs
    ui_core_range_t links
    // The key of the link or tag clicked this frame, until taken by clicked_key.
    rich_key_option_t key_clicked
    bool any_clicked
    // The key of the link or tag middle-clicked this frame, until taken.
    rich_key_option_t middle_clicked
    bool any_middle_clicked
    bool any_hovered
    f32 size
    render.color_t color
    bool has_line_height
    f32 lh
    bool digits
    // What the containers around give runs that set no font of their own.
    rich_inherited_font_t font
    int align
    bool wrap
    bool has_line_clamp
    u32 clamp
    sizing_t width
    bool can_select
    ui_element_t el
}

// RichTextUi: declares the runs of a paragraph, passed to the closure of Ui::rich_text. Runs follow
// one another with nothing between them: put spaces in their text.
pub type ui_rich_text_ui_t = struct {
    ptr<ui_core_t> ui
    u64 id
    // The paragraph's first link in Context::links.
    int links
    rich_key_option_t clicked
    bool any_clicked
    rich_key_option_t middle_clicked
    bool any_middle_clicked
    bool hovered
}

// TextRun: a run of a paragraph, returned by the methods of RichTextUi; its settings chain and
// combine. It is run `run` of Context::runs.
pub type ui_text_run_t = struct {
    ptr<ui_core_t> ui
    int run
    render.color_t muted
}

// Ui::rich_text: a paragraph made of runs that each have their own style: bold, italic, inline
// code, colors, links and tags, declared in order by `build`. It wraps to its container's width in
// the inherited color and size, as Ui::text does.
//
// Links and tags take a key. They are reached with Tab and activated with Enter or Space, like
// buttons; clicked_key returns the key of the one clicked, and middle_clicked_key that of one
// clicked with the middle button.
//
// All runs share the paragraph's size, so every line is as tall as the others.
pub fn ui_core_t.rich_text(*self, fn(ptr<ui_rich_text_ui_t>):void build):ui_rich_text_t {
    var id = self.next_id(UI_KIND_TEXT)
    var size = self.theme.font_size
    if self.has_text_size { size = self.text_size }
    var color = self.theme.foreground
    if self.has_text_color { color = self.text_color }
    var wrap = !self.single_line
    var text = (&self.strings as anyptr as ptr<vec_t>).length as u32
    var runs = self.runs.len() as u32
    var links = self.links.len()
    var t = ui_rich_text_ui_t{ui: self, id: id, links: links}
    build(&t)
    var font = rich_inherited_font_t{has_weight: self.has_font_weight, weight: self.font_weight, has_italic: self.has_font_italic, italic: self.font_italic, has_kind: self.has_font_kind, kind: self.font_kind}
    return ui_rich_text_t{
        ui: self,
        id: id,
        text: ui_core_range_t{start: text, end: (&self.strings as anyptr as ptr<vec_t>).length as u32},
        runs: ui_core_range_t{start: runs, end: self.runs.len() as u32},
        links: ui_core_range_t{start: links as u32, end: self.links.len() as u32},
        key_clicked: t.clicked,
        any_clicked: t.any_clicked,
        middle_clicked: t.middle_clicked,
        any_middle_clicked: t.any_middle_clicked,
        any_hovered: t.hovered,
        size: size,
        color: color,
        has_line_height: self.has_line_height,
        lh: self.line_height,
        digits: self.tabular_nums,
        font: font,
        align: ALIGN_START,
        wrap: wrap,
        width: sizing_fit(),
    }
}

// RichTextUi::push: the run of `text` in `kind`, appended to Context::runs.
fn ui_rich_text_ui_t.push(*self, string text, int kind):int {
    var ui = self.ui
    var range = ui.push_text(text)
    ui.runs.push(rich_run_new(range.start, range.end, kind))
    return ui.runs.len() - 1
}

fn ui_rich_text_ui_t.run(*self, string text, int kind):ui_text_run_t {
    var muted = self.ui.theme.muted_foreground
    var run = self.push(text, kind)
    return ui_text_run_t{ui: self.ui, run: run, muted: muted}
}

// RichTextUi::interactive: a link or tag. It takes focus, and reports `key` when clicked or
// middle-clicked.
fn ui_rich_text_ui_t.interactive(*self, string text, rich_key_option_t key, int kind):ui_text_run_t {
    var ui = self.ui
    var index = ui.links.len() - self.links
    var id = ui_core_with_kind_count(self.id, UI_KIND_BUTTON, index as u32)
    var response = ui.respond(id, !ui.disabled)
    // Focus is taken, and keys claimed, once the paragraph is placed and knows whether it is
    // disabled; a paragraph disabled then reports no click.
    var focused = response.focused
    if response.clicked || ui.activated(focused) {
        self.any_clicked = true
        if !self.clicked.some { self.clicked = key }
    } else if response.middle_clicked {
        self.any_middle_clicked = true
        if !self.middle_clicked.some { self.middle_clicked = key }
    }
    if response.hovered { self.hovered = true }
    var target = 0.0 as f32
    if response.hovered { target = 1.0 }
    var hover = ui.animate(id, 0, target)
    ui.links.push(rich_link_t{id: id, run: ui.runs.len() as u32})
    var muted = ui.theme.muted_foreground
    var run = self.push(text, kind)
    ui.runs[run].hover = hover
    ui.runs[run].pressed = response.pressed
    return ui_text_run_t{ui: ui, run: run, muted: muted}
}

// RichTextUi::text: text in the paragraph's style. It may hold '\n', which starts a new line.
pub fn ui_rich_text_ui_t.text(*self, string text):ui_text_run_t {
    return self.run(text, RUN_KIND_TEXT)
}

// RichTextUi::bold: bold text (FontWeight::BOLD).
pub fn ui_rich_text_ui_t.bold(*self, string text):ui_text_run_t {
    return self.text(text).font_bold()
}

// RichTextUi::italic: italic text.
pub fn ui_rich_text_ui_t.italic(*self, string text):ui_text_run_t {
    return self.text(text).italic()
}

// RichTextUi::code: inline code, monospaced, on the muted background with a little room on each
// side.
pub fn ui_rich_text_ui_t.code(*self, string text):ui_text_run_t {
    return self.run(text, RUN_KIND_CODE)
}

// RichTextUi::link: a link in the accent color, underlined under the pointer, reporting `key` when
// clicked. It may wrap across lines. A screen reader sees it as a link named by its text.
pub fn ui_rich_text_ui_t.link(*self, string text, string key):ui_text_run_t {
    return self.interactive(text, rich_key_option_t{some: true, key: key}, RUN_KIND_LINK)
}

// RichTextUi::link with a number for its key, reported in the `id` of the clicked key.
pub fn ui_rich_text_ui_t.link_id(*self, string text, u64 key):ui_text_run_t {
    return self.interactive(text, rich_key_option_t{some: true, key: '', id: key}, RUN_KIND_LINK)
}

// RichTextUi::tag: a tag, such as a mention or a topic: a pill in the look of a neutral badge,
// kept on one line, reporting `key` when clicked. A screen reader sees it as a link named by its
// text.
pub fn ui_rich_text_ui_t.tag(*self, string text, string key):ui_text_run_t {
    return self.interactive(text, rich_key_option_t{some: true, key: key}, RUN_KIND_TAG)
}

// RichTextUi::tag with a number for its key, reported in the `id` of the clicked key.
pub fn ui_rich_text_ui_t.tag_id(*self, string text, u64 key):ui_text_run_t {
    return self.interactive(text, rich_key_option_t{some: true, key: '', id: key}, RUN_KIND_TAG)
}

fn ui_text_run_t.at(self):ptr<rich_run_t> {
    return &self.ui.runs[self.run]
}

// TextRun::font_weight: the weight of the strokes, as for text.
pub fn ui_text_run_t.font_weight(self, u16 weight):ui_text_run_t {
    var run = self.at()
    run.has_weight = true
    run.weight = weight
    return self
}

// TextRun::font_bold: weight 700 (FontWeight::BOLD).
pub fn ui_text_run_t.font_bold(self):ui_text_run_t {
    return self.font_weight(font_weight_bold())
}

// TextRun::italic
pub fn ui_text_run_t.italic(self):ui_text_run_t {
    var run = self.at()
    run.has_italic = true
    run.italic = true
    return self
}

// TextRun::not_italic: upright, in place of the italic a container around the paragraph gives.
pub fn ui_text_run_t.not_italic(self):ui_text_run_t {
    var run = self.at()
    run.has_italic = true
    run.italic = false
    return self
}

// TextRun::mono: monospaced font, without the background of code.
pub fn ui_text_run_t.mono(self):ui_text_run_t {
    self.at().mono = true
    return self
}

// TextRun::text_color: the text color, in place of the paragraph's or the kind's own.
pub fn ui_text_run_t.text_color(self, render.color_t color):ui_text_run_t {
    var run = self.at()
    run.has_color = true
    run.color = color
    return self
}

// TextRun::muted: the secondary text color (Theme::muted_foreground).
pub fn ui_text_run_t.muted(self):ui_text_run_t {
    return self.text_color(self.muted)
}

// TextRun::underline: a line under the text. Links show one under the pointer without it.
pub fn ui_text_run_t.underline(self):ui_text_run_t {
    self.at().underline = true
    return self
}

// TextRun::line_through: a line through the text, as for deleted text.
pub fn ui_text_run_t.line_through(self):ui_text_run_t {
    self.at().line_through = true
    return self
}

// TextRun::bg: a background behind the text, such as a highlight; code and tags have their own.
pub fn ui_text_run_t.bg(self, render.color_t color):ui_text_run_t {
    var run = self.at()
    run.has_background = true
    run.background = color
    return self
}

// TextRun::tabular_nums: whether digits have one width. `false` keeps the font's own digits, also
// where the paragraph gives them one width.
pub fn ui_text_run_t.tabular_nums(self, bool tabular):ui_text_run_t {
    var run = self.at()
    run.has_tabular_nums = true
    run.tabular_nums = tabular
    return self
}

// ---- Element<RichText<K>> ----

// Element::text_size: the font size of every run, in logical pixels.
#where L:numeric
pub fn ui_rich_text_t.text_size<L>(self, L size):ui_rich_text_t {
    var r = self
    r.size = self.ui.theme.text_size(size as f32)
    return r
}

// Element::text_sm: the theme's small font size.
pub fn ui_rich_text_t.text_sm(self):ui_rich_text_t {
    var r = self
    r.size = self.ui.theme.font_size_sm
    return r
}

// Element::line_height: the height of each line in logical pixels, with the glyphs centered in it.
#where L:numeric
pub fn ui_rich_text_t.line_height<L>(self, L height):ui_rich_text_t {
    var r = self
    // Grows with the text, so that lines do not overlap.
    r.has_line_height = true
    r.lh = (height as f32) * self.ui.theme.text_scale
    return r
}

// Element::tabular_nums: whether the digits of runs without a setting of their own have one width.
pub fn ui_rich_text_t.tabular_nums(self, bool tabular):ui_rich_text_t {
    var r = self
    r.digits = tabular
    return r
}

// Element::text_color: the color of runs without their own.
pub fn ui_rich_text_t.text_color(self, render.color_t color):ui_rich_text_t {
    var r = self
    r.color = color
    return r
}

// Element::muted: the secondary text color for runs without their own.
pub fn ui_rich_text_t.muted(self):ui_rich_text_t {
    return self.text_color(self.ui.theme.muted_foreground)
}

// Element::text_align: the horizontal alignment of each line: start (default), center or end.
pub fn ui_rich_text_t.text_align(self, int align):ui_rich_text_t {
    var r = self
    r.align = align
    return r
}

// Element::selectable: lets the user select across the runs and copy them as plain text. A press
// on a link or tag clicks it instead.
pub fn ui_rich_text_t.selectable(self):ui_rich_text_t {
    var r = self
    r.can_select = true
    return r
}

// Element::truncate: one line, shortened with an ellipsis when it does not fit.
pub fn ui_rich_text_t.truncate(self):ui_rich_text_t {
    var r = self
    r.wrap = false
    return r
}

// Element::line_clamp: wraps to at most `lines` lines, the last ending with an ellipsis when the
// paragraph goes on.
pub fn ui_rich_text_t.line_clamp(self, u32 lines):ui_rich_text_t {
    var r = self
    r.wrap = true
    r.has_line_clamp = true
    r.clamp = lines
    if lines < 1 { r.clamp = 1 }
    return r
}

// Element::w: the width.
pub fn ui_rich_text_t.w(self, sizing_t width):ui_rich_text_t {
    var r = self
    r.width = width
    return r
}

// Element::w_fill: takes the remaining width.
pub fn ui_rich_text_t.w_fill(self):ui_rich_text_t {
    return self.w(sizing_fill())
}

// Element::clicked_key: places the paragraph and returns the key of the link or tag clicked this
// frame, or activated with Enter or Space.
pub fn ui_rich_text_t.clicked_key(self):rich_key_option_t {
    var key = self.key_clicked
    var response = self.response()
    if !response.clicked { return rich_key_option_t{} }
    return key
}

// Element::middle_clicked_key: places the paragraph and returns the key of the link or tag clicked
// with the middle button this frame, such as one to open in a new tab.
pub fn ui_rich_text_t.middle_clicked_key(self):rich_key_option_t {
    var key = self.middle_clicked
    var response = self.response()
    if !response.middle_clicked { return rich_key_option_t{} }
    return key
}

// The result of Element::key_with_response.
pub type rich_key_response_t = struct {
    rich_key_option_t key
    ui_core_response_t response
}

// Element::key_with_response: places the paragraph and returns the key of the link or tag
// clicked, activated or middle-clicked this frame, with the paragraph's response. Its `clicked`
// tells a click or activation, which comes first, from a middle click.
pub fn ui_rich_text_t.key_with_response(self):rich_key_response_t {
    var clicked = self.key_clicked
    var middle = self.middle_clicked
    var response = self.response()
    var key = rich_key_option_t{}
    if clicked.some && response.clicked {
        key = clicked
    } else if middle.some && response.middle_clicked {
        key = middle
    }
    return rich_key_response_t{key: key, response: response}
}

// Widget::show for RichText.
fn ui_core_t.rich_text_show(*self, ptr<ui_rich_text_t> r):ui_core_response_t {
    var disabled = self.disabled
    var response = self.respond(r.id, !disabled)
    // Links take focus and claim Space and Enter only when the paragraph is enabled.
    var activate = input_keyset_of(KEY_SPACE) | input_keyset_of(KEY_ENTER)
    var i = r.links.start as int
    for i < r.links.end as int {
        var link = self.links[i]
        var run = &self.runs[link.run as int]
        if run.text_start < run.text_end {
            var taken = self.take_focus(link.id, activate)
            self.runs[link.run as int].ring = taken[1]
        }
        i += 1
    }
    var theme = self.theme
    i = r.runs.start as int
    for i < r.runs.end as int {
        var run2 = &self.runs[i]
        if disabled {
            run2.hover = 0.0
            run2.pressed = false
            run2.ring = 0.0
        }
        run2.look = rich_look(run2, theme, r.size, r.color, r.font)
        run2.look.font.tabular_nums = r.digits
        if run2.has_tabular_nums { run2.look.font.tabular_nums = run2.tabular_nums }
        i += 1
    }
    var face = font_ui(r.size)
    var widths = rich_run_widths_t{ui: self, first: r.runs.start as int, end: r.runs.end as int, base: r.text.start, font: face}
    var line = line_box_t{}
    var content = 0.0 as f32
    var min = 0.0 as f32
    var baseline = -1.0 as f32
    var mm = ui_core_measure_metrics_ref(&self.measure_model, face)
    if mm[0] {
        line = line_box_new(mm[1], r.size, r.has_line_height, r.lh)
        baseline = paint_baseline_in(mm[1], line.line)
        var header = vec_t{}
        var s = self.text_view(&header, r.text)
        // Minimum width: the widest unbreakable part when wrapping, the ellipsis when truncating.
        if r.wrap {
            var ext = text_wrap_measure_extent(s, widths.measure())
            content = libc.ceilf(ext.widest_line)
            min = libc.ceilf(ext.min_width)
        } else {
            content = libc.ceilf(rich_run_widths_width(&widths as anyptr, s, 0, s.len()))
            min = self.measure_ellipsis_width(face)
        }
    } else {
        // Without fonts nothing is measured: one line of the font's size.
        line.line = r.size
        if r.has_line_height { line.line = r.lh }
        line.advance = line.line
        line.glyphs = line.line
    }
    var style = style_default().w(r.width)
    var node = self.tree.wrap_leaf(style, content, line.line, min)
    if baseline >= 0.0 { self.tree.set_baseline(node, baseline) }
    var el = frame_vec_append_zero(&self.elements)
    el.kind = UI_CORE_CONTENT_RICH
    el.text = r.text
    el.font = face
    el.color = r.color
    el.wrap = r.wrap
    el.has_line_clamp = r.has_line_clamp
    el.line_clamp = r.clamp
    el.align = r.align
    el.text_line_box = line
    el.text_overflow = line.overflow()
    el.payload = self.riches.len() as u32
    self.riches.push(ui_core_rich_content_t{runs: r.runs, links: r.links})
    if r.can_select {
        self.widget_add(r.id, node)
        self.ctx.selectables.push(ui_core_widget_t{id: r.id, node: node})
        if (self.ctx.has_hot && self.ctx.hot == r.id) || (self.ctx.has_active && self.ctx.active == r.id) { self.ctx.cursor = CURSOR_TEXT }
    }
    // A link without text has nothing to point at or name.
    if !disabled {
        i = r.links.start as int
        for i < r.links.end as int {
            var link2 = self.links[i]
            var lr = &self.runs[link2.run as int]
            if lr.text_start < lr.text_end {
                self.widget_add(link2.id, node)
                self.focusables.push(ui_core_widget_t{id: link2.id, node: node})
                self.ctx.add_focusable(link2.id, node, true)
            }
            i += 1
        }
        if r.any_hovered { self.ctx.cursor = CURSOR_POINTER }
    }
    var label = self.describe(r.id, node, ACCESS_ROLE_LABEL)
    label.value = r.text
    i = r.links.start as int
    for i < r.links.end as int {
        var link3 = self.links[i]
        var start = self.runs[link3.run as int].text_start
        var end = self.runs[link3.run as int].text_end
        if start != end {
            var access = self.describe(link3.id, node, ACCESS_ROLE_LINK)
            access.label = ui_core_range_t{start: start, end: end}
            access.own_rect = true
            access.disabled = disabled
        }
        i += 1
    }
    response.clicked = r.any_clicked && !disabled
    response.middle_clicked = r.any_middle_clicked && !disabled
    if r.any_hovered && !disabled { response.hovered = true }
    return response
}

@ui_element(ui_rich_text_t, self, rich_text_show)

// rich_text.rs CODE_PAD: room on each side of inline code, in logical pixels.
pub const RICH_CODE_PAD = 4.0
// rich_text.rs TAG_PAD: room on each side of a tag's text.
pub const RICH_TAG_PAD = 6.0

// look: how `run` is drawn in a paragraph of `size` in `color` whose containers give `inherited`,
// from its settings, its kind and the theme.
pub fn rich_look(ptr<rich_run_t> run, theme_t t, f32 size, render.color_t color, rich_inherited_font_t inherited):rich_look_t {
    var kind = FONT_KIND_UI
    if run.mono || run.kind == RUN_KIND_CODE {
        kind = FONT_KIND_MONO
    } else if inherited.has_kind {
        kind = inherited.kind
    }
    var weight = font_weight_normal()
    if run.has_weight {
        weight = run.weight
    } else if inherited.has_weight {
        weight = inherited.weight
    }
    var font = font_new(kind, size)
    font.weight = weight
    if run.has_italic {
        font.italic = run.italic
    } else if inherited.has_italic {
        font.italic = inherited.italic
    }
    var hover = run.hover
    var ink = color
    var has_background = false
    var background = render.color_hex(0)
    var pad = 0.0 as f32
    var radius = t.radius_sm
    if run.kind == RUN_KIND_CODE {
        has_background = true
        background = t.muted
        pad = RICH_CODE_PAD
    } else if run.kind == RUN_KIND_LINK {
        // As a link button.
        ink = t.accent.mix(t.accent_hover, hover)
    } else if run.kind == RUN_KIND_TAG {
        // A neutral badge, darker under the pointer and more when held.
        var tone = ui_tone_colors(TONE_NEUTRAL, t)
        var shade = (0.06 as f32) * hover
        if run.pressed { shade = 0.1 }
        ink = tone[1]
        has_background = true
        background = tone[0].mix(tone[1], shade)
        pad = RICH_TAG_PAD
        radius = 3.4028235e38 as f32
    }
    var underline = 0.0 as f32
    if run.kind == RUN_KIND_LINK { underline = hover }
    if run.underline { underline = 1.0 }
    var look = rich_look_t{font: font, color: ink, has_background: has_background, background: background, pad: pad, radius: radius, underline: underline, line_through: run.line_through}
    if run.has_color { look.color = run.color }
    if run.has_background {
        look.has_background = true
        look.background = run.background
    }
    return look
}
