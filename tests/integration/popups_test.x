import allocator as ac
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/popups.rs: tooltips, hover cards, popovers and dialogs (the tests not yet
// ported elsewhere).

fn large(core.app_runner_app_t app):tk.harness_t {
    return tk.sized(app, 600.0, 400.0)
}

fn animated(core.app_runner_app_t app):tk.harness_t {
    return tk.harness_with(tk.setup_new().size(600.0, 400.0).motion(true), app)
}

fn has_tip(ptr<tk.harness_t> h):bool {
    return h.all(core.ACCESS_ROLE_TOOLTIP).len() > 0
}

fn tip_rect(ptr<tk.harness_t> h):r.rect_t {
    var tips = h.all(core.ACCESS_ROLE_TOOLTIP)
    if tips.len() == 0 { return r.rect_t{} }
    return tips[0].rect()
}

fn rect_eq(r.rect_t a, r.rect_t b):bool {
    return a.x == b.x && a.y == b.y && a.w == b.w && a.h == b.h
}

fn absf(f32 v):f32 {
    if v < 0.0 { return -v }
    return v
}

// ---- Tip ----

type tip_t:core.app_t = struct {
    bool followed
}

pub fn tip_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.button('保存').tooltip('保存到磁盘').show()
        ui.text('未保存').tooltip('上次保存于昨天').show()
        var followed = ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
            t.text('见')
            t.link('保存记录', 'history')
        }).tooltip('全部保存记录').key_with_response()
        self.followed = self.followed || followed.key.some
    })
}

fn tooltips_wait_before_appearing() {
    var app = tip_t{}
    var h = large(core.app_runner_app_for(&app))
    var out = h.hover(core.ACCESS_ROLE_BUTTON, '保存')
    tk.check(out.has_wake && out.wake > h.now, 'tooltip wait: asks for a frame when it is due')
    h.advance(0.048)
    tk.check(!has_tip(&h), 'tooltip wait: not before the delay')
    h.advance(0.4)
    tk.check(has_tip(&h), 'tooltip wait: after the delay')
    var button = h.get(core.ACCESS_ROLE_BUTTON, '保存').rect()
    var tip = tip_rect(&h)
    tk.check(tip.y > button.y + button.h, 'tooltip wait: below the button')
    tk.check(absf(tip.x - button.x) < 0.5, 'tooltip wait: starts where the button starts')
}

fn plain_text_shows_its_tooltip() {
    // So does a paragraph, on its text.
    [bool; 2] cases = [false, true]
    var k = 0
    for k < 2 {
        var paragraph = cases[k]
        k += 1
        var app = tip_t{}
        var h = large(core.app_runner_app_for(&app))
        var history = h.get(core.ACCESS_ROLE_LABEL, '见保存记录')
        var label = h.get(core.ACCESS_ROLE_LABEL, '未保存')
        if paragraph {
            h.move_to(history.rect().x + 3.0, history.center()[1])
        } else {
            var c = label.center()
            h.move_to(c[0], c[1])
        }
        h.advance(0.4)
        tk.check(has_tip(&h), tk.cat('plain text tip: shown, case ', tk.itoa(k)))
        // The paragraph still leaves its link to the pointer.
        var link = h.only(core.ACCESS_ROLE_LINK).center()
        h.click_at(link[0], link[1])
        tk.check(app.followed, tk.cat('plain text tip: the link is followed, case ', tk.itoa(k)))
    }
}

// ---- Settings: a tooltip on a label that a switch's focus also shows ----

const HELP = 'Keeps this device up to date'

type settings_t:core.app_t = struct {
    bool sync
    int row_clicks
    bool use_description
    f32 offset
    bool overlap
    bool cover_clicked
    string text
    core.ui_core_response_t label
    core.ui_core_response_t control
    core.ui_core_response_t input
}

pub fn settings_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var row = ui.column().p(40.0).gap(60.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
        self.label = ui.text('Sync').offset(0.0, self.offset).response()
        if self.overlap {
            if ui.button('Cover').absolute().top(40.0).left(40.0).clicked() { self.cover_clicked = true }
        }
        var control = ui.switch_mut(&self.sync, '').aria_label('Sync')
        if self.use_description { control = control.aria_description('Only on Wi-Fi') }
        self.control = control.response()
        self.input = ui.text_input(&self.text).placeholder('Name').response()
    })
    if row.clicked { self.row_clicks += 1 }
    ui.tooltip_with(self.label, HELP).focus_trigger(self.control).side(core.SIDE_TOP).show()
    var input_label = ui.text('Name help').absolute().top(48.0).left(176.0).response()
    ui.tooltip_with(input_label, 'Your display name').focus_trigger(self.input).show()
}

fn focused_id(ptr<tk.harness_t> h):u64 {
    var f = h.focused()
    if !f[0] { return 0 }
    return f[1].id
}

fn a_tooltip_can_keep_its_label_anchor_when_a_switch_has_focus() {
    var app = settings_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 300.0, 240.0)
    var label = h.get(core.ACCESS_ROLE_LABEL, 'Sync')
    var control = h.get(core.ACCESS_ROLE_SWITCH, 'Sync')
    tk.check(control.node.has_description && control.node.description == HELP, 'anchor: the switch is described by the tip')
    tk.check(!label.node.has_description, 'anchor: the label is not')
    h.hover(core.ACCESS_ROLE_LABEL, 'Sync')
    h.advance(0.15)
    var tip = h.only(core.ACCESS_ROLE_TOOLTIP).rect()
    tk.check(tip.y + tip.h <= label.rect().y, 'anchor: above the label')
    tk.check(tip.x == label.rect().x, 'anchor: starts where the label starts')
    var lc = label.center()
    h.click_at(lc[0], lc[1])
    tk.check(app.row_clicks == 1, 'anchor: the press reaches the row')

    h.key(core.KEY_TAB)
    tk.check(focused_id(&h) == h.get(core.ACCESS_ROLE_SWITCH, 'Sync').id, 'anchor: tab focuses the switch')
    tk.check(rect_eq(h.only(core.ACCESS_ROLE_TOOLTIP).rect(), tip), 'anchor: focus shows the tip at the label')
    h.key(core.KEY_ESCAPE)
    h.move_to(lc[0], lc[1])
    h.advance(0.15)
    tk.check(!has_tip(&h), 'anchor: stays closed with focus held')
    tk.check(focused_id(&h) == h.get(core.ACCESS_ROLE_SWITCH, 'Sync').id, 'anchor: the switch keeps focus')
    h.click_at(290.0, 230.0)
    app.use_description = true
    h.key(core.KEY_TAB)
    tk.check(rect_eq(h.only(core.ACCESS_ROLE_TOOLTIP).rect(), tip), 'anchor: tab shows it again')
    h.key(core.KEY_SPACE)
    tk.check(app.sync, 'anchor: space flips the switch')
    tk.check(!has_tip(&h), 'anchor: activation closes the tooltip')
    var described = h.get(core.ACCESS_ROLE_SWITCH, 'Sync').node
    tk.check(described.has_description && described.description == 'Only on Wi-Fi', 'anchor: the app\'s own description wins')

    h.key(core.KEY_TAB)
    var focused = h.focused()
    tk.check(focused[0] && focused[1].node.role == core.ACCESS_ROLE_TEXT_INPUT, 'anchor: tab reaches the input')
    var input_tip = h.only(core.ACCESS_ROLE_TOOLTIP).rect()
    h.input().push_key(core.KEY_SPACE)
    h.input().push_text(' ')
    h.frame()
    tk.check(app.text == ' ', 'anchor: space types into the input')
    tk.check(rect_eq(h.only(core.ACCESS_ROLE_TOOLTIP).rect(), input_tip), 'anchor: typing keeps the input\'s tip')

    h.hold_shift(true)
    h.key(core.KEY_TAB)
    h.hold_shift(false)
    tk.check(rect_eq(h.only(core.ACCESS_ROLE_TOOLTIP).rect(), tip), 'anchor: shift tab back to the switch')
    app.offset = 280.0
    h.frame()
    tk.check(!has_tip(&h), 'anchor: the anchor is outside the window')
    app.offset = 0.0
    h.frame()
    tk.check(rect_eq(h.only(core.ACCESS_ROLE_TOOLTIP).rect(), tip), 'anchor: back with the anchor')

    app.overlap = true
    h.frame()
    h.click_at(lc[0], lc[1])
    tk.check(app.cover_clicked, 'anchor: a later button keeps its click')
    h.move_to(290.0, 230.0)
    h.move_to(lc[0], lc[1])
    h.advance(0.15)
    tk.check(!has_tip(&h), 'anchor: the cover also blocks label hover')
}

// ---- Configured ----

const DETAIL = '写入磁盘，并把原来的文件另存一份放在旁边，改错了还能找回来，不需要别的工具，也不用再去翻备份'

type configured_t:core.app_t = struct {
    int side
    int align
    f32 pad
    bool content
}

fn configured_new():configured_t {
    return configured_t{side: core.SIDE_BOTTOM, align: core.ALIGN_START, pad: 20.0}
}

pub fn configured_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(self.pad)).children(fn(ptr<core.ui_core_t> ui) {
        var button = ui.button('保存').response()
        var tip = ui.tooltip_with(button, '保存到磁盘').side(self.side).align(self.align)
        if self.content {
            tip.children(fn(ptr<core.ui_core_t> ui) {
                ui.text('保存').show()
                ui.text(DETAIL).show()
                ui.button('打开').show()
            })
        } else {
            tip.show()
        }
    })
}

fn a_tooltip_goes_on_the_side_and_alignment_asked_for() {
    var app = configured_new()
    app.side = core.SIDE_TOP
    app.align = core.ALIGN_END
    app.pad = 160.0
    var h = large(core.app_runner_app_for(&app))
    h.hover(core.ACCESS_ROLE_BUTTON, '保存')
    h.advance(0.4)
    var button = h.get(core.ACCESS_ROLE_BUTTON, '保存').rect()
    tk.check(has_tip(&h), 'tooltip side: shown after the delay')
    var tip = tip_rect(&h)
    tk.check(tip.y + tip.h < button.y, 'tooltip side: above the button')
    tk.check(absf(tip.x + tip.w - (button.x + button.w)) < 0.5, 'tooltip side: ends where the button ends')
}

fn a_tooltip_shows_declared_content_and_keeps_its_text_for_assistive_technology() {
    var app = configured_new()
    app.content = true
    var h = large(core.app_runner_app_for(&app))
    h.hover(core.ACCESS_ROLE_BUTTON, '保存')
    h.advance(0.4)
    tk.check(has_tip(&h), 'tooltip content: shown after the delay')
    var tip = tip_rect(&h)
    var title = h.get(core.ACCESS_ROLE_LABEL, '保存').rect()
    var detail = h.get(core.ACCESS_ROLE_LABEL, DETAIL).rect()
    tk.check(tip.y <= title.y && title.y + title.h <= detail.y && detail.y + detail.h <= tip.y + tip.h, 'tooltip content: one line over the other, in the tooltip')
    tk.check(tip.w <= 320.0, 'tooltip content: a long line wraps')
    var target = h.get(core.ACCESS_ROLE_BUTTON, '保存')
    var inside = h.get(core.ACCESS_ROLE_BUTTON, '打开')
    tk.check(target.node.has_description && target.node.description == '保存到磁盘', 'tooltip content: the target keeps the text')
    tk.check(inside.node.disabled, 'tooltip content: a tooltip is to read, not to click')
}

// ---- Pair ----

type pair_t:core.app_t = struct {
    int unused
}

pub fn pair_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.row().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            var first = ui.button('保存').response()
            ui.tooltip(first, '保存到磁盘')
            var second = ui.button('关闭').response()
            ui.tooltip_with(second, '关闭窗口').delay(0.6).show()
        })
    })
}

fn a_tooltip_waits_for_its_own_delay_even_after_another_tooltip() {
    var app = pair_t{}
    var h = large(core.app_runner_app_for(&app))
    h.hover(core.ACCESS_ROLE_BUTTON, '保存')
    h.advance(0.4)
    tk.check(has_tip(&h), 'own delay: the default one shows after its wait')
    h.hover(core.ACCESS_ROLE_BUTTON, '关闭')
    var hover_at = h.now
    var out = h.advance(0.3)
    tk.check(!has_tip(&h), 'own delay: not at the default delay, nor quickly after another')
    tk.check(out.has_wake && tk.within(out.wake as f32, (hover_at + 0.6) as f32, 0.001), 'own delay: wakes when due')
    h.advance(0.35)
    tk.check(has_tip(&h), 'own delay: shown once its delay has passed')
}

fn a_press_hides_the_tooltip_until_the_pointer_leaves() {
    var app = tip_t{}
    var h = large(core.app_runner_app_for(&app))
    h.click(core.ACCESS_ROLE_BUTTON, '保存')
    h.advance(0.4)
    tk.check(!has_tip(&h), 'press: hidden after a press')
    h.move_to(590.0, 390.0)
    h.hover(core.ACCESS_ROLE_BUTTON, '保存')
    h.advance(0.4)
    tk.check(has_tip(&h), 'press: back once the pointer has left and returned')
}

// ---- InDialog ----

type in_dialog_t:core.app_t = struct {
    bool open
    bool opened
    bool focused
    core.time_t at
}

pub fn in_dialog_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if !self.opened {
        self.opened = true
        ui.open_dialog('d')
    }
    ui.dialog('d').title('对话框').children(fn(ptr<core.ui_core_t> ui) {
        self.focused = ui.time_input(&self.at).tooltip('保存到磁盘').response().focused
    })
    self.open = ui.is_dialog_open('d')
}

fn keyboard_focus_shows_the_tooltip_and_escape_closes_it_before_the_dialog() {
    var app = in_dialog_t{}
    var h = large(core.app_runner_app_for(&app))
    var tries = 0
    for !app.focused && tries < 20 {
        h.key(core.KEY_TAB)
        tries += 1
    }
    tk.check(app.focused, 'focus tip: the time input takes focus')
    tk.check(has_tip(&h), 'focus tip: at once, without the pointer')
    h.key(core.KEY_ESCAPE)
    tk.check(!has_tip(&h) && app.open, 'focus tip: the tooltip closes first')
    h.key(core.KEY_ESCAPE)
    tk.check(!app.open, 'focus tip: then the dialog')
}

// ---- Card: a hover card ----

type card_t:core.app_t = struct {
    bool open
    bool has_viewport
    r.rect_t viewport
}

pub fn card_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0)).children(fn(ptr<core.ui_core_t> ui) {
        var name = ui.button('@ada').link().response()
        self.open = ui.hover_card(name).children_with_viewport(fn(ptr<core.ui_core_t> ui, bool has_view, r.rect_t view) {
            self.has_viewport = has_view
            self.viewport = view
            ui.button('关注').show()
        })
    })
}

fn a_hover_card_opens_on_a_rest_and_stays_while_the_pointer_moves_into_it() {
    var app = card_t{}
    var h = large(core.app_runner_app_for(&app))
    var name = h.get(core.ACCESS_ROLE_BUTTON, '@ada').rect()
    h.hover(core.ACCESS_ROLE_BUTTON, '@ada')
    var out = h.frame()
    tk.check(!app.open && out.has_wake, 'hover card: waits for the pointer to rest')
    h.advance(0.7)
    tk.check(app.open, 'hover card: opens on a rest')
    var follow = h.get(core.ACCESS_ROLE_BUTTON, '关注').rect()
    tk.check(app.has_viewport && rect_eq(app.viewport.intersect(follow), follow), 'hover card: the viewport holds its content')
    h.move_to(name.x + 2.0, name.y + name.h + 1.0)
    tk.check(app.open, 'hover card: a moment to cross the gap')
    h.hover(core.ACCESS_ROLE_BUTTON, '关注')
    h.advance(0.4)
    tk.check(app.open, 'hover card: open while the pointer is on the card')
    h.move_to(590.0, 390.0)
    h.advance(0.4)
    tk.check(!app.open, 'hover card: closed once the pointer has left both')
}

fn the_keyboard_opens_a_hover_card_and_escape_closes_it() {
    var app = card_t{}
    var h = large(core.app_runner_app_for(&app))
    h.key(core.KEY_TAB)
    tk.check(app.open, 'hover card keys: focusing the trigger opens it at once')
    h.key(core.KEY_TAB)
    h.advance(1.0)
    tk.check(app.open, 'hover card keys: open while focus is in it')
    h.key(core.KEY_ESCAPE)
    tk.check(!app.open, 'hover card keys: escape closes it')
    tk.check(h.focused_name() == '@ada', 'hover card keys: focus back on the trigger')
    h.advance(1.0)
    tk.check(!app.open, 'hover card keys: stays closed while the trigger keeps focus')
}

// ---- Pop: a popover ----

type pop_t:core.app_t = struct {
    bool open
    bool has_viewport
    r.rect_t viewport
    int inside_clicks
}

pub fn pop_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0)).children(fn(ptr<core.ui_core_t> ui) {
        var button = ui.button('更多').response()
        self.has_viewport = false
        self.open = ui.popover(button).children_with_viewport(fn(ptr<core.ui_core_t> ui, bool has_view, r.rect_t view) {
            self.has_viewport = has_view
            self.viewport = view
            if ui.button('面板里的按钮').clicked() { self.inside_clicks += 1 }
        })
    })
}

fn popovers_close_on_escape_or_outside_press_and_fade_out() {
    var app = pop_t{}
    var h = animated(core.app_runner_app_for(&app))
    h.click(core.ACCESS_ROLE_BUTTON, '更多')
    h.settle()
    tk.check(app.open, 'popover: a click opens it')
    var button = h.get(core.ACCESS_ROLE_BUTTON, '面板里的按钮').rect()
    tk.check(app.has_viewport && rect_eq(app.viewport.intersect(button), button), 'popover: the viewport holds its content')
    h.click(core.ACCESS_ROLE_BUTTON, '面板里的按钮')
    tk.check(app.open, 'popover: a click inside keeps it open')
    h.click_at(590.0, 390.0)
    tk.check(!app.open, 'popover: a press outside closes it')
    tk.check(!app.has_viewport, 'popover: no viewport during fade-out')
    h.settle()
    h.click(core.ACCESS_ROLE_BUTTON, '更多')
    h.settle()
    tk.check(app.open, 'popover: opens again')
    var at = h.get(core.ACCESS_ROLE_BUTTON, '面板里的按钮').center()
    var shown = h.pixel(at[0], at[1])
    h.key(core.KEY_ESCAPE)
    tk.check(!app.open, 'popover: escape closes it')
    h.advance(0.016)
    var fading = h.pixel(at[0], at[1])
    var clicks = app.inside_clicks
    h.click_at(at[0], at[1])
    tk.check(app.inside_clicks == clicks, 'popover: no clicks while fading out')
    h.settle()
    var gone = h.pixel(at[0], at[1])
    tk.check(shown != fading && fading != gone, 'popover: it fades out')
    h.click(core.ACCESS_ROLE_BUTTON, '更多')
    h.settle()
    tk.check(app.open, 'popover: opens once more')
    h.click(core.ACCESS_ROLE_BUTTON, '更多')
    tk.check(!app.open, 'popover: its trigger closes it')
}

// ---- Modal ----

type modal_t:core.app_t = struct {
    bool open
    int base_clicks
    r.rect_t base
    r.rect_t inside
    int inside_clicks
    bool close
    int dismissed
}

pub fn modal_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0).w_fill().h_fill()).children(fn(ptr<core.ui_core_t> ui) {
        var b = ui.button('底层按钮').response()
        self.base = b.rect()
        if b.clicked { self.base_clicks += 1 }
        if self.open { ui.open_dialog('modal') }
        ui.dialog('modal').title('确认').children(fn(ptr<core.ui_core_t> ui) {
            var inside = ui.button('确定').response()
            self.inside = inside.rect()
            if inside.clicked { self.inside_clicks += 1 }
        })
        if self.close {
            self.close = false
            ui.close_dialog('modal')
        }
        if ui.dialog_dismissed('modal') { self.dismissed += 1 }
        self.open = ui.is_dialog_open('modal')
    })
}

fn click_center(ptr<tk.harness_t> h, r.rect_t rect) {
    var c = tk.rect_center(rect)
    h.click_at(c[0], c[1])
}

fn dialogs_block_the_window_and_close_on_escape_or_scrim() {
    var app = modal_t{open: true}
    var h = large(core.app_runner_app_for(&app))
    h.frame()
    click_center(&h, app.base)
    tk.check(app.base_clicks == 0 && !app.open && app.dismissed == 1, 'dialog: a click on the scrim closes it, not the button under')
    app.open = true
    h.frame()
    h.frame()
    click_center(&h, app.inside)
    tk.check(app.inside_clicks == 1 && app.open, 'dialog: its own button takes the click')
    h.key(core.KEY_ESCAPE)
    tk.check(!app.open && app.dismissed == 2, 'dialog: escape dismisses it')
    app.open = true
    h.frame()
    app.close = true
    h.frame()
    h.frame()
    tk.check(!app.open && app.dismissed == 2, 'dialog: closed by the app, not dismissed')
    click_center(&h, app.base)
    tk.check(app.base_clicks == 1, 'dialog: the window takes clicks again')
}

// ---- Opener ----

type opener_t:core.app_t = struct {
    bool open
    r.rect_t base
    int dismissed
}

pub fn opener_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var b = ui.button('打开文件').response()
    self.base = b.rect()
    if b.clicked { self.open = true }
    if self.open { ui.open_dialog('d') }
    ui.dialog('d').title('打开这个文件？').children(fn(ptr<core.ui_core_t> ui) {
        ui.button('打开').show()
    })
    if ui.dialog_dismissed('d') { self.dismissed += 1 }
    self.open = ui.is_dialog_open('d')
}

fn the_second_click_of_a_double_click_that_opened_a_dialog_leaves_it_open() {
    var app = opener_t{}
    var h = large(core.app_runner_app_for(&app))
    h.frame()
    click_center(&h, app.base)
    tk.check(app.open, 'double click: the first click opens it')
    click_center(&h, app.base)
    tk.check(app.open && app.dismissed == 0, 'double click: the second leaves it open')
    h.advance(0.6)
    click_center(&h, app.base)
    tk.check(!app.open && app.dismissed == 1, 'double click: a later click on the scrim closes it')
}

fn has_dialog(ptr<tk.harness_t> h):bool {
    return h.all(core.ACCESS_ROLE_DIALOG).len() > 0
}

fn corner(ptr<tk.harness_t> h):u32 {
    var image = h.snapshot()
    return image.pixels[((image.height - 2) * image.width + 1) as int] & (0xff as u32)
}

fn dialogs_fade_in_and_out_without_taking_input_while_closing() {
    var app = modal_t{}
    var h = animated(core.app_runner_app_for(&app))
    var clear = corner(&h)
    app.open = true
    h.advance(0.016)
    tk.check(has_dialog(&h), 'dialog fade: shown from the first frame')
    var fading = corner(&h)
    h.settle()
    var dimmed = corner(&h)
    tk.check(clear > fading && fading > dimmed, 'dialog fade: the scrim darkens over frames')
    h.key(core.KEY_ESCAPE)
    tk.check(!app.open, 'dialog fade: escape closes it')
    tk.check(has_dialog(&h), 'dialog fade: still drawn while it fades out')
    click_center(&h, app.inside)
    tk.check(app.inside_clicks == 0, 'dialog fade: no clicks while closing')
    h.settle()
    tk.check(!has_dialog(&h), 'dialog fade: gone once faded out')
}

// ---- Downloads: a dialog's viewport ----

type downloads_t:core.app_t = struct {
    bool open
    bool close
    // nested: 0 none, 1 Some(None), 2 Some(Some(view)).
    int nested
    bool insert_overlay
    bool close_and_reopen
    r.rect_t first
    bool has_view
    r.rect_t view
    bool awaiting_layout
    bool returned
    bool is_open
}

pub fn downloads_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if self.open {
        self.open = false
        ui.open_dialog('downloads')
    }
    if self.insert_overlay {
        ui.overlay(core.place_at(0.0, 0.0)).children(fn(ptr<core.ui_core_t> ui) {
        })
    }
    if self.close_and_reopen {
        self.close_and_reopen = false
        ui.close_dialog('downloads')
        ui.open_dialog('downloads')
    }
    if self.close {
        self.close = false
        ui.close_dialog('downloads')
    }
    self.nested = 0
    self.has_view = false
    self.is_open = ui.is_dialog_open('downloads')
    self.returned = ui.dialog('downloads').title('Downloads').children_with_viewport(fn(ptr<core.ui_core_t> ui, bool has_view, r.rect_t view) {
        self.awaiting_layout = self.awaiting_layout || (self.is_open && !has_view)
        self.has_view = has_view
        self.view = view
        var first = ui.button('First').response()
        self.first = first.rect()
        ui.popover(first).children_with_viewport(fn(ptr<core.ui_core_t> ui, bool has_inner, r.rect_t inner) {
            self.nested = 1
            if has_inner { self.nested = 2 }
            ui.text('Details').show()
        })
        ui.column().h_px(400.0).children(fn(ptr<core.ui_core_t> ui) {
        })
        ui.button('Last').show()
    })
}

fn a_dialog_viewport_tracks_layout_and_expires_when_closed() {
    var app = downloads_t{}
    var h = tk.harness_with(tk.setup_new().size(400.0, 240.0).motion(true), core.app_runner_app_for(&app))
    app.open = true
    h.advance(0.016)
    tk.check(app.awaiting_layout, 'dialog view: awaits layout when it opens')
    tk.check(app.has_view, 'dialog view: measured in the opening frame')
    h.settle()
    var view = app.view
    var panel = h.only(core.ACCESS_ROLE_DIALOG).rect()
    var first = h.get(core.ACCESS_ROLE_BUTTON, 'First').rect()
    tk.check(rect_eq(view, panel), 'dialog view: the clip includes padding inside the panel')
    tk.check(rect_eq(view.intersect(first), first), 'dialog view: the first button is inside')
    tk.check(view.intersect(h.get(core.ACCESS_ROLE_BUTTON, 'Last').rect()).h == 0.0, 'dialog view: the last button is outside')
    app.insert_overlay = true
    app.awaiting_layout = false
    h.frame()
    tk.check(app.awaiting_layout, 'dialog view: a new scroll identity')
    tk.check(app.has_view && rect_eq(app.view, view) && rect_eq(app.first, first), 'dialog view: the same place')

    app.close_and_reopen = true
    app.awaiting_layout = false
    h.frame()
    tk.check(app.awaiting_layout, 'dialog view: close invalidates the viewport')
    tk.check(app.has_view && rect_eq(app.view, view), 'dialog view: kept across close and reopen')
    var title = h.get(core.ACCESS_ROLE_HEADING, 'Downloads').rect()
    var vc = tk.rect_center(view)
    h.scroll_at(vc[0], vc[1], 0.0, 48.0)
    tk.check(h.get(core.ACCESS_ROLE_HEADING, 'Downloads').rect().y < title.y, 'dialog view: the title scrolls')
    tk.check(app.has_view && rect_eq(app.view, view), 'dialog view: the title scrolls, not the viewport')
    first = h.get(core.ACCESS_ROLE_BUTTON, 'First').rect()
    var top = first.y
    if view.y > top { top = view.y }
    var bottom = first.y + first.h
    if title.y < bottom { bottom = title.y }
    var y = (top + bottom) / 2.0
    tk.check(y < title.y && first.contains(first.x + 4.0, y), 'dialog view: a point on the first button above the title')
    tk.check(view.contains(first.x + 4.0, y), 'dialog view: inside the viewport')
    h.click_at(first.x + 4.0, y)
    tk.check(h.focused_name() == 'First', 'dialog view: the click focuses the first button')

    h.resize(360.0, 180.0)
    tk.check(app.has_view && app.view.w < view.w && app.view.h < view.h, 'dialog view: shrinks with the window')
    h.settle()
    tk.check(app.nested == 2, 'dialog view: the nested popover has its viewport')
    app.close = true
    h.frame()
    tk.check(app.nested == 1, 'dialog view: closing the ancestor clears the nested viewport')
    tk.check(!app.returned && !app.has_view, 'dialog view: none once closed')
}

// ---- Placed: a popover's side and alignment ----

type placed_t:core.app_t = struct {
    int side
    int align
    f32 pad
}

pub fn placed_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(self.pad)).children(fn(ptr<core.ui_core_t> ui) {
        var button = ui.button('Open').response()
        ui.popover(button).side(self.side).align(self.align).w_px(200.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.button('Inside').w_fill().show()
        })
    })
}

// (the button, the button inside the panel)
fn placed(int side, int align, f32 pad):(r.rect_t, r.rect_t) {
    var app = placed_t{side: side, align: align, pad: pad}
    var h = large(core.app_runner_app_for(&app))
    h.click(core.ACCESS_ROLE_BUTTON, 'Open')
    h.frame()
    return (h.get(core.ACCESS_ROLE_BUTTON, 'Open').rect(), h.get(core.ACCESS_ROLE_BUTTON, 'Inside').rect())
}

fn a_popover_goes_on_the_side_asked_for() {
    var p = placed(core.SIDE_BOTTOM, core.ALIGN_START, 160.0)
    tk.check(p[1].y > p[0].y + p[0].h && p[1].x >= p[0].x, 'popover side: below')
    p = placed(core.SIDE_TOP, core.ALIGN_START, 160.0)
    tk.check(p[1].y + p[1].h < p[0].y, 'popover side: above')
    p = placed(core.SIDE_RIGHT, core.ALIGN_START, 160.0)
    tk.check(p[1].x > p[0].x + p[0].w, 'popover side: right')
    p = placed(core.SIDE_LEFT, core.ALIGN_START, 240.0)
    tk.check(p[1].x + p[1].w < p[0].x, 'popover side: left')
    p = placed(core.SIDE_TOP, core.ALIGN_START, 20.0)
    tk.check(p[1].y > p[0].y + p[0].h, 'popover side: flips below without room above')
}

fn middle(r.rect_t rect):f32 {
    return rect.x + rect.w / 2.0
}

fn a_popover_is_aligned_along_its_side() {
    var start = placed(core.SIDE_BOTTOM, core.ALIGN_START, 240.0)
    var centered = placed(core.SIDE_BOTTOM, core.ALIGN_CENTER, 240.0)
    var end = placed(core.SIDE_BOTTOM, core.ALIGN_END, 240.0)
    var button = start[0]
    tk.check(absf(middle(centered[1]) - middle(button)) < 1.0, 'popover align: centered')
    tk.check(start[1].x > centered[1].x && centered[1].x > end[1].x, 'popover align: start, center, end in order')
    var inset = start[1].x - button.x
    tk.check(absf(button.x + button.w - (end[1].x + end[1].w) - inset) < 1.0, 'popover align: end mirrors start')
}

// ---- FormPop: a form in a popover ----

type form_pop_t:core.app_t = struct {
    string name
    int plan
    bool open
    bool has_saved
    string saved
    vec<core.select_option_t> plans
}

pub fn form_pop_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(20.0)).children(fn(ptr<core.ui_core_t> ui) {
        var button = ui.button('Rename').response()
        self.open = ui.popover(button).w_px(260.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.field('Name').children(fn(ptr<core.ui_core_t> ui) {
                ui.text_input(&self.name).w_fill().show()
            })
            ui.field('Plan').children(fn(ptr<core.ui_core_t> ui) {
                ui.select_box(&self.plan, self.plans).w_fill().show()
            })
            if ui.button('Save').primary().clicked() {
                self.has_saved = true
                self.saved = self.name
                ui.close_popover()
            }
        })
    })
}

fn a_form_in_a_popover_takes_text_and_opens_its_own_popups() {
    var plans = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    plans.push(core.select_option(0, 'Free'))
    plans.push(core.select_option(1, 'Pro'))
    var app = form_pop_t{plans: plans}
    var h = large(core.app_runner_app_for(&app))
    h.click(core.ACCESS_ROLE_BUTTON, 'Rename')
    tk.check(app.open, 'form popover: opens')
    h.click(core.ACCESS_ROLE_TEXT_INPUT, 'Name')
    h.type_text('Report')
    tk.check(app.name == 'Report', 'form popover: takes text')
    tk.check(app.open, 'form popover: stays open while typing')
    h.click(core.ACCESS_ROLE_COMBO_BOX, 'Plan')
    h.click(core.ACCESS_ROLE_LIST_BOX_OPTION, 'Pro')
    tk.check(app.plan == 1, 'form popover: its select chooses')
    tk.check(app.open, 'form popover: choosing an option keeps the popover')
    h.click(core.ACCESS_ROLE_BUTTON, 'Save')
    tk.check(app.has_saved && app.saved == 'Report', 'form popover: saved')
    tk.check(!app.open, 'form popover: closed by close_popover')
}

fn main() {
    tooltips_wait_before_appearing()
    plain_text_shows_its_tooltip()
    a_tooltip_can_keep_its_label_anchor_when_a_switch_has_focus()
    a_tooltip_goes_on_the_side_and_alignment_asked_for()
    a_tooltip_shows_declared_content_and_keeps_its_text_for_assistive_technology()
    a_tooltip_waits_for_its_own_delay_even_after_another_tooltip()
    a_press_hides_the_tooltip_until_the_pointer_leaves()
    keyboard_focus_shows_the_tooltip_and_escape_closes_it_before_the_dialog()
    a_hover_card_opens_on_a_rest_and_stays_while_the_pointer_moves_into_it()
    the_keyboard_opens_a_hover_card_and_escape_closes_it()
    popovers_close_on_escape_or_outside_press_and_fade_out()
    dialogs_block_the_window_and_close_on_escape_or_scrim()
    the_second_click_of_a_double_click_that_opened_a_dialog_leaves_it_open()
    dialogs_fade_in_and_out_without_taking_input_while_closing()
    a_dialog_viewport_tracks_layout_and_expires_when_closed()
    a_popover_goes_on_the_side_asked_for()
    a_popover_is_aligned_along_its_side()
    a_form_in_a_popover_takes_text_and_opens_its_own_popups()
    tk.report('popups')
}
