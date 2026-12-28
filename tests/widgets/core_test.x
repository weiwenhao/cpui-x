import libc
import cpui.src.core
import cpui.src.font.{
    FONT_KIND_MONO, FONT_KIND_UI, font_sfnt_metrics, font_sfnt_open, font_ui, font_weight_bold, font_weight_normal,
    text_metrics_t,
}
import cpui.src.render
import cpui.src.testkit as tk

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn nearf(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d < (0.02 as f32)
}
fn same_color(render.color_t a, render.color_t b):bool {
    return a.r == b.r && a.g == b.g && a.b == b.b && a.a == b.a
}
fn near_color(render.color_t a, render.color_t b):bool {
    return nearf(a.r, b.r) && nearf(a.g, b.g) && nearf(a.b, b.b) && nearf(a.a, b.a)
}

fn test_frame_text_storage() {
    var ui = core.ui_core_new(core.theme_light(true))
    ui.begin_build(100.0, 100.0)
    var prefix = ui.push_text('中文')
    var empty = ui.push_text('')
    check(prefix.end == 6 && empty.start == 6 && empty.end == 6, 'arena uses UTF-8 byte offsets')
    var repeat = 0
    for repeat < 6 {
        ui.push_text(ui.strings)
        repeat += 1
    }
    var first = ui.text_slice(prefix)
    var last = ui.text_slice(core.ui_core_range_t{start: 378, end: 384})
    check(ui.strings.len() == 384 && first == '中文' && last == first, 'arena preserves aliased suffix across growth')
    var data = ui.strings.ref()
    var terminator = (data as int + ui.strings.len()) as anyptr as ptr<u8>
    check(*terminator == 0, 'arena terminates appended text')
    ui.end_build()
    ui.begin_build(100.0, 100.0)
    check(ui.strings.len() == 0 && ui.strings.ref() == data && *(data as ptr<u8>) == 0, 'arena resets length and reuses storage')
    ui.push_text('new')
    check(ui.strings == 'new' && first == '中文', 'owned slice survives a new frame')
    first.deinit()
    last.deinit()
    ui.end_build()
    ui.deinit()
}

fn test_build_ids() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    check(ui.parent == core.id_root(), 'Ui::new parent is Id::ROOT')
    check(ui.scope_len == 0 && ui.tree.nodes.len() == 0 && ui.elements.len() == 0, 'Ui::new empty build state')
    var ci = 0
    for ci < 27 {
        if ui.count_of(ci) != 0 { check(false, 'Ui::new counts zero') }
        ci += 1
    }

    var root = ui.begin_build( 320.0 as f32, 200.0 as f32)
    check(root == 0 as u32 && ui.tree.nodes.len() == 1 && ui.tree.open_len == 1, 'begin_build opens root')
    check(ui.tree.nodes[root].parent == core.layout_none(), 'root has no layout parent')
    check(ui.tree.nodes[root].style.direction == core.DIRECTION_COLUMN, 'root column')
    check(ui.tree.nodes[root].style.width.kind == core.SIZING_FIXED && ui.tree.nodes[root].style.width.value == 320.0, 'root fixed width')
    check(ui.tree.nodes[root].style.height.kind == core.SIZING_FIXED && ui.tree.nodes[root].style.height.value == 200.0, 'root fixed height')
    check(ui.elements.len() == 1 && ui.elements[0].kind == core.UI_CORE_CONTENT_BOX, 'root Box element')
    check(ui.parent == core.id_root() && ui.count_of(core.UI_KIND_CONTAINER) == 0, 'root id scope after begin_build')

    var first_container = core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_CONTAINER, 0 as u32)
    check(ui.peek_id( core.UI_KIND_CONTAINER) == first_container, 'peek_id uses (kind,count)')
    check(core.ui_core_with_kind_count(core.id_root(), 0, 0 as u32) == first_container, 'kind 0 is Container')

    var col = core.ui_core_column().gap(8.0 as f32).p(4.0 as f32).bg(theme.surface)
    var cid = ui.container_begin( col)
    var cnode = ui.tree.current()
    check(cid == first_container && cid == ui.parent, 'container id allocated and becomes parent')
    check(cnode == 1 as u32 && ui.tree.nodes[cnode].parent == root, 'container node child of root')
    check(ui.tree.nodes[cnode].style.direction == core.DIRECTION_COLUMN, 'container keeps column style')
    check(ui.tree.nodes[cnode].style.gap == 8.0, 'container gap applied')
    check(ui.tree.nodes[cnode].style.padding.left == 4.0 && ui.tree.nodes[cnode].style.padding.top == 4.0, 'container padding applied')
    check(ui.tree.nodes[cnode].style.has_background && ui.tree.nodes[cnode].style.background.r == theme.surface.r, 'container background applied')
    check(ui.count_of(core.UI_KIND_CONTAINER) == 0 && ui.count_of(core.UI_KIND_TEXT) == 0, 'nested scope resets counts')

    var t1 = ui.text( 'Hello')
    check(t1.id == core.ui_core_with_kind_count(cid, core.UI_KIND_TEXT, 0 as u32), 'first text id from container text count 0')
    check(t1.spec.text.start == 0 as u32 && t1.spec.text.end == 5 as u32, 'push_text returns byte range')
    check(t1.spec.font.size == theme.font_size && t1.spec.color.r == theme.foreground.r, 'text defaults from theme')
    check(t1.spec.wrap && t1.spec.shrink && t1.spec.align == core.ALIGN_START && t1.spec.width.kind == core.SIZING_FIT, 'text default spec')
    check(!t1.spec.has_line_clamp && !t1.spec.has_line_height && !t1.is_heading && !t1.is_selectable, 'text optional flags off')

    var m = text_metrics_t{ascent: 8.0 as f32, descent: 2.0 as f32, cell: 10.0 as f32, x_height: 5.0 as f32, cap_height: 7.0 as f32}
    var before = ui.tree.nodes.len()
    var tr = ui.text_place_with_metrics( t1, m, 40.2 as f32, true, 12.2 as f32)
    var n1 = before as u32
    check(tr.id == t1.id && n1 == 2 as u32, 'text placement declares the next node')
    check(ui.tree.nodes[n1].content_w == 41.0 && ui.tree.nodes[n1].content_h == 10.0, 'text content ceil width and LineBox line height')
    check(ui.tree.nodes[n1].shrink && ui.tree.nodes[n1].min_content == 13.0, 'wrap_leaf min content ceil')
    check(ui.tree.nodes[n1].parent == cnode, 'text node nested under container node')
    check(ui.tree.nodes[n1].baseline == core.paint_baseline_in(m, 10.0 as f32), 'text baseline set from metrics')
    check(ui.tree.nodes[n1].style.width.kind == core.SIZING_FIT, 'text leaf width Sizing::Fit')
    check(ui.elements.len() == ui.tree.nodes.len() && ui.elements[n1].kind == core.UI_CORE_CONTENT_TEXT, 'text element parallel to node')
    check(ui.elements[n1].font.size == theme.font_size && ui.elements[n1].wrap && ui.elements[n1].shrink, 'text content mirrors spec')
    var hs = ui.text_slice( ui.elements[n1].text)
    check(hs == 'Hello', 'text arena slice matches input')
    hs.deinit()

    var t2 = ui.text( 'World')
    check(t2.id == core.ui_core_with_kind_count(cid, core.UI_KIND_TEXT, 1 as u32), 'second text id increments count')
    check(t2.spec.text.start == 5 as u32 && t2.spec.text.end == 10 as u32, 'text arena appends after prior text')
    var tr2 = ui.text_place( t2)
    var n2 = ui.tree.nodes.len() as u32 - 1
    check(tr2.id == t2.id, 'text place response id')
    check(ui.tree.nodes[n2].content_h == theme.font_size && ui.tree.nodes[n2].content_w == 0.0, 'unmeasured text fallback uses font size line')
    check(ui.tree.nodes[n2].parent == cnode, 'second text parent')
    var ws = ui.text_slice( ui.elements[n2].text)
    check(ws == 'World', 'second text arena slice')
    ws.deinit()

    var cr = ui.container_end()
    check(cr.id == cid, 'container response id')
    check(ui.parent == core.id_root(), 'container end restores parent')
    check(ui.tree.current() == root, 'container end closes node')
    check(ui.tree.nodes[cnode].end == 4 as u32, 'container end recorded node end')
    check(ui.count_of(core.UI_KIND_CONTAINER) == 1 && ui.count_of(core.UI_KIND_TEXT) == 0, 'container end restores root counts')

    var t3 = ui.text( 'After')
    check(t3.id == core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_TEXT, 0 as u32), 'root text id independent of child counts')
    ui.text_place( t3)
    var n3 = ui.tree.nodes.len() as u32 - 1
    check(ui.tree.nodes[n3].parent == root, 'root text node child of root')

    ui.spacer()
    check(ui.count_of(core.UI_KIND_SPACER) == 1, 'spacer increments Spacer count')
    var sp = ui.tree.nodes.len() as u32 - 1
    check(ui.tree.nodes[sp].style.width.kind == core.SIZING_GROW && ui.tree.nodes[sp].style.height.kind == core.SIZING_GROW, 'spacer fills')
    ui.separator()
    check(ui.count_of(core.UI_KIND_SEPARATOR) == 1, 'separator increments Separator count')
    var sn = ui.tree.nodes.len() as u32 - 1
    check(ui.elements[sn].kind == core.UI_CORE_CONTENT_RULE, 'separator rule element')
    check(ui.tree.nodes[sn].style.height.kind == core.SIZING_FIXED && ui.tree.nodes[sn].style.height.value == 1.0, 'separator one pixel high')
    check(ui.tree.nodes[sn].style.has_background && ui.tree.nodes[sn].style.background.r == theme.border.r, 'separator theme border color')
    check(ui.tree.nodes[sn].style.width.kind == core.SIZING_GROW, 'separator fills width')

    check(ui.end_build(), 'end_build checks scope/node/element consistency')
    check(ui.tree.open_len == 0 && ui.tree.nodes.len() == ui.elements.len(), 'end_build closes root')
    check(!ui.end_build(), 'end_build rejects already closed tree')
    ui.deinit()
}

fn test_scopes_locals() {
    var ui = core.ui_core_new(core.theme_light(true))
    ui.begin_build( 100.0 as f32, 100.0 as f32)

    var key_id = core.ui_core_key_id_u64(core.id_root(), 7 as u64)
    var k1 = ui.key_enter( 7 as u64)
    check(k1 == key_id, 'key id = parent.with((key,value))')
    check(ui.parent == k1 && ui.count_of(core.UI_KIND_TEXT) == 0, 'key enters nested scope')
    var kt = ui.text( 'Keyed')
    check(kt.id == core.ui_core_with_kind_count(k1, core.UI_KIND_TEXT, 0 as u32), 'widget id inside key scope')
    ui.text_place( kt)
    var knode = ui.tree.nodes.len() as u32 - 1
    check(ui.tree.nodes[knode].parent == 0 as u32, 'key changes id scope only, not layout parent')
    ui.key_leave()
    check(ui.parent == core.id_root() && ui.tree.current() == 0 as u32, 'key leave restores parent and tree')
    check(ui.count_of(core.UI_KIND_TEXT) == 0, 'key leave restores counts')

    var k1b = ui.key_enter( 7 as u64)
    check(k1b == k1, 'same key yields same id')
    // Context::check_key reports duplicates only in a debug build of CPUI; a release build, which
    // ui_core matches, records no key.
    check(ui.warned.len() == 0, 'release build records no duplicate key')
    ui.key_leave()
    var k1c = ui.key_enter( 7 as u64)
    check(k1c == k1, 'duplicate key still same id')
    ui.key_leave()
    check(ui.warned.len() == 0, 'release build warns about no duplicate key')
    check(ui.keys.len() == 0, 'release build records no key')

    var ks = ui.key_enter_str( 'row')
    check(ks == core.ui_core_key_id_str(core.id_root(), 'row'), 'string key id = parent.with((key,str))')
    check(ks != k1, 'string and integer key spaces differ')
    ui.key_leave()
    check(ui.keys.len() == 0, 'release build records no distinct key either')

    var nid = core.ui_core_key_id_u64(core.id_root(), 99 as u64)
    ui.nested_enter( nid)
    check(ui.parent == nid && ui.count_of(core.UI_KIND_TEXT) == 0, 'nested enter sets parent and zero counts')
    ui.nested_leave()
    check(ui.parent == core.id_root(), 'nested leave restores parent')

    check(ui.local_i64( 5 as u64, 42) == 42, 'local creates with init')
    check(ui.local_i64_set( 5 as u64, 43), 'local set')
    check(ui.local_i64( 5 as u64, 0) == 43, 'local keeps value while declared')
    check(ui.local_f32( 6 as u64, 1.5 as f32) == 1.5 as f32, 'local f32 init')
    check(ui.local_f32_set( 6 as u64, 2.5 as f32), 'local f32 set')
    check(ui.local_f32( 6 as u64, 0.0 as f32) == 2.5 as f32, 'local f32 keeps value')
    check(ui.local_i64( 99 as u64, 7) == 7, 'local i64 for type-change test')
    check(ui.local_f32( 99 as u64, 1.25 as f32) == 1.25 as f32, 'local type change resets to f32 init')
    check(ui.local_i64( 99 as u64, 9) == 9, 'local type change resets to i64 init')

    var local_key = core.ui_core_local_id_u64(core.id_root(), 5 as u64)
    var at = -1
    var i = 0
    for i < ui.locals.len() {
        if ui.locals[i].id == local_key { at = i }
        i += 1
    }
    check(at >= 0 && ui.locals[at].ivalue == 43, 'local slot keyed by parent.with((local,key))')

    var lk = ui.key_enter( 123 as u64)
    check(lk == core.ui_core_key_id_u64(core.id_root(), 123 as u64), 'key id for local scope')
    check(ui.local_i64( 5 as u64, 100) == 100, 'local key scoped to current parent')
    check(ui.local_i64_set( 5 as u64, 101), 'local set inside key scope')
    ui.key_leave()
    check(ui.local_i64( 5 as u64, 0) == 43, 'outer local unaffected by inner key local')

    check(ui.end_build(), 'end_build after scopes')

    ui.begin_build( 100.0 as f32, 100.0 as f32)
    check(ui.peek_id( core.UI_KIND_CONTAINER) == core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_CONTAINER, 0 as u32), 'counts reset each build')
    check(ui.local_i64( 5 as u64, 0) == 43, 'local persists into next frame while redeclared')
    check(ui.end_build(), 'end_build second frame')

    ui.begin_build( 100.0 as f32, 100.0 as f32)
    check(ui.local_f32( 6 as u64, 9.0 as f32) == 9.0 as f32, 'undeclared local pruned after a frame')
    check(ui.local_i64( 5 as u64, 0) == 43, 'local 5 was declared last frame and survives')
    check(ui.end_build(), 'end_build third frame')
    ui.begin_build( 100.0 as f32, 100.0 as f32)
    check(ui.end_build(), 'end_build empty fourth frame')
    ui.begin_build( 100.0 as f32, 100.0 as f32)
    check(ui.local_i64( 5 as u64, 0) == 0, 'local 5 pruned after an undeclared frame')
    check(ui.end_build(), 'end_build fifth frame')
    ui.deinit()
}

fn test_text_styles() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    ui.begin_build( 300.0 as f32, 200.0 as f32)
    var red = render.color_hex(0xff0000)
    var col = core.ui_core_column().text_color(red).text_size(20.0 as f32).line_height(24.0 as f32).font_bold().tabular_nums(true).font_italic(true).mono()
    ui.container_begin( col)

    var tx = ui.text( 'Styled')
    check(tx.spec.font.size == 20.0, 'inherited text size applied')
    check(tx.spec.font.weight == font_weight_bold(), 'inherited bold applied')
    check(tx.spec.font.italic && tx.spec.font.tabular_nums, 'inherited italic and tabular nums applied')
    check(tx.spec.font.kind == FONT_KIND_MONO, 'inherited font kind applied')
    check(tx.spec.color.r == red.r && tx.spec.color.g == red.g && tx.spec.color.b == red.b && tx.spec.color.a == red.a, 'inherited text color applied')
    check(tx.spec.has_line_height && tx.spec.line_height == 24.0, 'inherited line height applied')

    var m = text_metrics_t{ascent: 8.0 as f32, descent: 2.0 as f32, cell: 10.0 as f32, x_height: 5.0 as f32, cap_height: 7.0 as f32}
    ui.text_place_with_metrics( tx, m, 50.0 as f32, true, 10.0 as f32)
    var tn = ui.tree.nodes.len() as u32 - 1
    check(ui.tree.nodes[tn].content_h == 24.0, 'line height controls text node line box')
    check(ui.tree.nodes[tn].baseline == core.paint_baseline_in(m, 24.0 as f32), 'baseline with explicit line height')
    check(ui.tree.nodes[tn].style.width.kind == core.SIZING_FIT, 'text leaf fit width')

    var tx2 = ui.text( 'Small').text_color(render.color_hex(0x00ff00)).text_px(9.0 as f32).font_italic(false).wrap(false).shrink(false).line_height(11.0 as f32).line_clamp(2 as u32).align(core.ALIGN_CENTER).width(core.sizing_fixed(50.0 as f32)).selectable()
    check(tx2.spec.font.size == 9.0 && !tx2.spec.font.italic && tx2.spec.font.tabular_nums, 'text builder overrides size/italic, keeps inherited tabular_nums')
    check(tx2.spec.color.g == 1.0 && tx2.spec.color.r == 0.0, 'text builder color')
    // line_clamp wraps again (Element<Text>::line_clamp sets wrap).
    check(tx2.spec.wrap && !tx2.spec.shrink, 'text builder wrap/shrink')
    check(tx2.spec.has_line_height && tx2.spec.line_height == 11.0, 'text builder line_height')
    check(tx2.spec.has_line_clamp && tx2.spec.line_clamp == 2 as u32, 'text builder line_clamp')
    check(tx2.spec.align == core.ALIGN_CENTER && tx2.spec.width.kind == core.SIZING_FIXED && tx2.spec.width.value == 50.0, 'text builder align/width')
    check(tx2.is_selectable, 'text builder selectable')

    var wbefore = ui.widgets.len()
    var sbefore = ui.ctx.selectables.len()
    var r2 = ui.text_place_with_metrics( tx2, m, 30.0 as f32, false, 0.0 as f32)
    var tn2 = ui.tree.nodes.len() as u32 - 1
    check(r2.id == tx2.id, 'second text response id')
    check(ui.tree.nodes[tn2].content_h == 11.0, 'explicit line height on unwrapped text')
    check(ui.tree.nodes[tn2].shrink == false, 'no wrap_leaf when has_min_content false')
    check(ui.widgets.len() == wbefore + 1 && ui.widgets[wbefore].id == tx2.id, 'selectable text registers widget')
    check(ui.ctx.selectables.len() == sbefore + 1 && ui.ctx.selectables[sbefore].id == tx2.id && ui.ctx.selectables[sbefore].node == tn2, 'selectable text registers selectable')
    check(ui.elements[tn2].is_selectable && !ui.elements[tn2].heading, 'content carries selectable/heading flags')
    var hd_in = ui.heading( 'HeadIn')
    check(!hd_in.spec.has_line_height, 'heading does not inherit container line height')

    var ce = ui.container_end()
    check(ce.id != 0 as u64, 'container end after inherited styles')
    var back = ui.text( 'Default')
    check(back.spec.font.size == theme.font_size, 'container end restores text size')
    check(back.spec.color.r == theme.foreground.r && back.spec.color.g == theme.foreground.g && back.spec.color.b == theme.foreground.b, 'container end restores text color')
    check(!back.spec.has_line_height, 'container end clears inherited line height')
    check(back.spec.font.weight == font_weight_normal() && !back.spec.font.tabular_nums && !back.spec.font.italic && back.spec.font.kind == FONT_KIND_UI, 'container end restores inherited font')
    ui.text_place( back)

    var hd = ui.heading( 'Head')
    check(hd.is_heading && hd.spec.font.size == theme.font_size_heading, 'heading size')
    check(hd.spec.font.weight == font_weight_bold() && !hd.spec.font.italic && hd.spec.font.kind == FONT_KIND_UI, 'heading bold UI')
    check(hd.spec.color.r == theme.foreground.r && hd.spec.color.g == theme.foreground.g && hd.spec.color.b == theme.foreground.b, 'heading foreground')
    var tt = ui.title( 'Title')
    check(tt.is_heading && tt.spec.font.size == theme.font_size_title, 'title size and heading flag')
    check(tt.spec.font.weight == font_weight_bold(), 'title bold')

    var muted = core.ui_core_text_muted(ui, ui.text( 'Muted'))
    check(muted.spec.color.r == theme.muted_foreground.r && muted.spec.color.g == theme.muted_foreground.g && muted.spec.color.b == theme.muted_foreground.b, 'muted uses theme muted foreground')
    var scaled = core.ui_core_text_size(ui, ui.text( 'Scaled'), 15.0 as f32)
    check(scaled.spec.font.size == theme.text_size(15.0 as f32), 'text_size uses theme.text_size')
    var small = core.ui_core_text_sm(ui, ui.text( 'Small size'))
    check(small.spec.font.size == theme.font_size_sm, 'text_sm uses theme small font')

    var ms = ui.text_slice( muted.spec.text)
    check(ms == 'Muted', 'text arena slice after several appends')
    ms.deinit()

    check(ui.end_build(), 'end_build after text styles')
    ui.deinit()
}

fn test_responses() {
    var ui = core.ui_core_new(core.theme_light(true))
    ui.begin_build( 200.0 as f32, 100.0 as f32)
    var tx = ui.text( 'Hit')
    ui.text_place( tx)
    var r = render.rect_new(10.0 as f32, 20.0 as f32, 100.0 as f32, 30.0 as f32)
    ui.set_rect( tx.id, r)
    var found = ui.rect_of( tx.id)
    check(found[0] && found[1].x == 10.0 && found[1].w == 100.0, 'ui rect table lookup')

    ui.interaction.hovered = core.ui_core_opt_id_t{has: true, id: tx.id}
    ui.interaction.active = core.ui_core_opt_id_t{has: true, id: tx.id}
    ui.interaction.clicked = core.ui_core_opt_id_t{has: true, id: tx.id}
    ui.interaction.clicks = 2
    ui.ctx.focus.focus_set = true
    ui.ctx.focus.focus = tx.id
    ui.interaction.released = core.ui_core_opt_id_t{has: true, id: tx.id}
    ui.interaction.press_started = core.ui_core_opt_id_t{has: true, id: tx.id}
    ui.interaction.secondary = core.ui_core_opt_id_t{has: true, id: tx.id}
    ui.interaction.middle_clicked = core.ui_core_opt_id_t{has: true, id: tx.id}

    var rr = ui.respond( tx.id, true)
    check(rr.id == tx.id && rr.widget_id() == tx.id, 'Response id')
    check(rr.last_rect.x == 10.0 && rr.last_rect.y == 20.0 && rr.last_rect.w == 100.0 && rr.last_rect.h == 30.0, 'Response last_rect from last layout')
    check(rr.rect().w == 100.0, 'Response rect accessor')
    check(rr.hovered && rr.pressed && rr.clicked && rr.press_started, 'Response pointer down fields')
    check(rr.secondary_clicked && rr.middle_clicked && rr.is_secondary_clicked() && rr.is_middle_clicked(), 'Response secondary/middle')
    check(rr.focused && !rr.lost_focus && rr.released, 'Response focus/released')
    check(rr.clicks == 2 && rr.double_clicked(), 'Response clicks and double_clicked')
    check(rr.ring == 0.0 && !rr.changed && !rr.submitted && !rr.pasted && !rr.closed, 'Response other fields default')
    check(rr.focus_ring() == 0.0, 'Response focus_ring accessor')

    ui.disabled = true
    var rd = ui.respond( tx.id, !ui.disabled)
    check(!rd.hovered && !rd.pressed && !rd.clicked && !rd.focused && !rd.released, 'disabled Response is not live')
    check(rd.clicks == 0, 'disabled Response clicks zero')
    ui.disabled = false
    var rnf = ui.respond( tx.id, false)
    check(!rnf.focused, 'non-focusable Response not focused')

    var r2 = core.ui_core_response_new(5)
    r2.activate()
    check(r2.clicked && r2.clicks == 1, 'Response::activate sets clicked and clicks 1')
    var r3 = core.ui_core_response_new(5)
    r3.clicked = true
    r3.clicks = 3
    r2.merge_clicks(r3)
    check(r2.clicked && r2.clicks == 3, 'Response::merge_clicks max')
    r2.mark_changed()
    check(r2.changed, 'Response mark_changed')

    ui.interaction = core.ui_core_interaction_t{}
    var card = core.ui_core_row().respond()
    var cid = ui.container_begin( card)
    check(ui.widgets.len() == 1 && ui.widgets[0].id == cid, 'respond container registers widget')
    check(ui.focusables.len() == 0, 'container does not add itself to focus order')
    var child = ui.text( 'Child').selectable()
    ui.text_place( child)
    ui.interaction.hovered = core.ui_core_opt_id_t{has: true, id: child.id}
    ui.interaction.active = core.ui_core_opt_id_t{has: true, id: child.id}
    var rc = ui.container_end()
    check(rc.id == cid && rc.hovered && rc.pressed, 'respond container takes hover/press within')
    check(ui.parent == core.id_root(), 'respond container restored scope')

    ui.interaction = core.ui_core_interaction_t{}
    var plain = core.ui_core_column()
    var pcid = ui.container_begin( plain)
    var pchild = ui.text( 'Plain child')
    ui.text_place( pchild)
    ui.interaction.hovered = core.ui_core_opt_id_t{has: true, id: pchild.id}
    var pr = ui.container_end()
    check(pr.id == pcid && !pr.hovered, 'plain container does not take child hover')
    check(ui.respond( pcid, true).hovered == false, 'plain container itself not hovered by child')
    ui.interaction.hovered = core.ui_core_opt_id_t{has: true, id: pcid}
    check(ui.respond( pcid, true).hovered, 'plain container responds when hovered itself')

    ui.interaction = core.ui_core_interaction_t{}
    var wbefore = ui.widgets.len()
    var fbefore = ui.focusables.len()
    var dis = core.ui_core_row().disabled(true).respond()
    var did = ui.container_begin( dis)
    check(ui.disabled, 'container disabled applies to children')
    check(ui.widgets.len() == wbefore && ui.focusables.len() == fbefore, 'disabled respond container not registered')
    var dt = ui.text( 'Dis')
    ui.interaction.hovered = core.ui_core_opt_id_t{has: true, id: did}
    var dr = ui.text_place( dt)
    check(!dr.hovered && !dr.clicked, 'disabled child Response not live')
    var dre = ui.container_end()
    check(!ui.disabled, 'container end restores outer disabled')
    check(!dre.hovered && dre.id == did, 'disabled container response not live')

    ui.interaction = core.ui_core_interaction_t{}
    ui.ctx.focus.focus_set = false
    ui.focus_hold( tx.id)
    var rl = ui.respond( tx.id, true)
    check(!rl.focused && rl.lost_focus, 'lost_focus via focus_held when not focused')
    // Ui::respond_with_focus reads the focus as it is now, not as the build began: focus moved earlier in this
    // build is lost at once, and the widget that has it holds it for the pass.
    ui.interaction.focus = core.ui_core_opt_id_t{has: true, id: tx.id}
    ui.ctx.focus.focus_set = true
    ui.ctx.focus.focus = did
    var moved = ui.respond( tx.id, true)
    check(!moved.focused && moved.lost_focus, 'focus moved earlier in the build is lost at once')
    var holders = ui.ctx.focus_holders.len()
    var taker = ui.respond( did, true)
    check(taker.focused && ui.ctx.focus_holders.len() == holders + 1 && ui.ctx.focus_holders[holders] == did, 'focused response holds the focus')
    ui.ctx.focus.focus_set = false

    check(ui.end_build(), 'end_build after responses')
    ui.deinit()
}

fn test_widget_declarations() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    var root = ui.begin_build( 360.0 as f32, 300.0 as f32)

    var bn_before = ui.tree.nodes.len()
    var br = ui.button_place( ui.button('Save').primary().w(core.sizing_fixed(120.0 as f32)))
    var bnode = bn_before as u32
    var blabel = (bn_before + 1) as u32
    check(br.id == core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_BUTTON, 0 as u32), 'button id from Button kind count')
    check(ui.count_of(core.UI_KIND_BUTTON) == 1 && ui.count_of(core.UI_KIND_TEXT) == 0, 'button consumes no Text kind count')
    check(ui.tree.nodes[bnode].parent == root && ui.tree.current() == root, 'button node opened and closed under parent')
    check(ui.tree.nodes[bnode].style.direction == core.DIRECTION_ROW && ui.tree.nodes[bnode].style.main == core.ALIGN_CENTER, 'button style row centered')
    check(ui.tree.nodes[bnode].style.width.kind == core.SIZING_FIXED && ui.tree.nodes[bnode].style.width.value == 120.0, 'button fixed width')
    check(ui.tree.nodes[bnode].style.height.kind == core.SIZING_FIXED && ui.tree.nodes[bnode].style.height.value == theme.control_height, 'button theme control height')
    check(ui.tree.nodes[bnode].style.has_background && ui.tree.nodes[bnode].style.background.r == theme.accent.r && ui.tree.nodes[bnode].style.background.g == theme.accent.g, 'primary button accent background')
    check(ui.elements[blabel].kind == core.UI_CORE_CONTENT_TEXT && ui.elements[blabel].font.size == theme.font_size, 'button declares text leaf with medium font')
    check(ui.elements[blabel].color.r == theme.accent_foreground.r && ui.elements[blabel].color.g == theme.accent_foreground.g, 'button text uses variant foreground')
    var btext = ui.text_slice( ui.elements[blabel].text)
    check(btext == 'Save', 'button label bytes in arena')
    btext.deinit()
    check(!br.clicked && !br.focused && br.ring == 0.0, 'idle button response')
    check(ui.focusables.len() == 1 && ui.focusables[0].id == br.id && ui.focusables[0].node == bnode, 'button registers focus stop')
    check(ui.ctx.focus.focusables.len() == 1 && ui.ctx.focus.focusables[0].id == br.id, 'button focus stop reaches context')

    var cb_before = ui.tree.nodes.len()
    var cr = ui.checkbox_place( ui.checkbox(false, 'Accept'))
    var cbnode = cb_before as u32
    var cbbox = (cb_before + 1) as u32
    var cblabel = (cb_before + 2) as u32
    check(cr.response.id == core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_CHECK, 0 as u32), 'checkbox id from Check kind count')
    check(!cr.checked && !cr.response.changed && !cr.response.clicked, 'idle checkbox result')
    check(ui.tree.nodes[cbnode].style.gap == 8.0 && ui.tree.nodes[cbnode].style.direction == core.DIRECTION_ROW, 'checkbox row gap 8')
    check(ui.elements[cbbox].kind == core.UI_CORE_CONTENT_CHECK && ui.elements[cbbox].check_checked == 0.0 && ui.elements[cbbox].check_mixed == 0.0, 'unchecked Check content')
    check(ui.tree.nodes[cbbox].style.width.value == theme.font_size + 2.0 && ui.tree.nodes[cbbox].style.height.value == theme.font_size + 2.0, 'checkbox box size font+2')
    check(ui.tree.nodes[cbbox].style.radius.top_left == theme.radius_sm, 'checkbox box radius_sm')
    var cbtext = ui.text_slice( ui.elements[cblabel].text)
    check(cbtext == 'Accept', 'checkbox label bytes')
    cbtext.deinit()
    check(ui.elements[cblabel].font.size == theme.font_size && ui.elements[cblabel].color.r == theme.foreground.r, 'checkbox label theme font/color')

    var ci_before = ui.tree.nodes.len()
    var cir = ui.checkbox_place( ui.checkbox(false, 'Mixed').indeterminate(true))
    var cibox = (ci_before + 1) as u32
    check(cir.response.id == core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_CHECK, 1 as u32), 'second checkbox count')
    check(!cir.checked && !cir.response.changed && ui.elements[cibox].check_mixed == 1.0 && ui.elements[cibox].check_checked == 1.0, 'indeterminate checkbox mixed/filled content')

    var sw_before = ui.tree.nodes.len()
    var sr = ui.switch_place( ui.switch(false, 'Sync').min_w(72.0 as f32).min_h(40.0 as f32))
    var swnode = sw_before as u32
    var swtrack = (sw_before + 1) as u32
    var swlabel = (sw_before + 2) as u32
    check(sr.response.id == core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_SWITCH, 0 as u32), 'switch id from Switch kind count')
    check(!sr.on && !sr.response.changed && !sr.response.clicked, 'idle switch result')
    check(ui.tree.nodes[swnode].style.min_width == 72.0 && ui.tree.nodes[swnode].style.min_height == 40.0 && ui.tree.nodes[swnode].style.gap == 8.0, 'switch style min target and label gap')
    check(ui.elements[swtrack].kind == core.UI_CORE_CONTENT_SWITCH && ui.elements[swtrack].switch_on == 0.0, 'switch track content off')
    check(ui.elements[swtrack].thumb.r == theme.switch_thumb_off.r && ui.elements[swtrack].thumb.g == theme.switch_thumb_off.g && ui.elements[swtrack].thumb.b == theme.switch_thumb_off.b, 'switch off thumb color')
    check(ui.tree.nodes[swtrack].style.width.value == 36.0 && ui.tree.nodes[swtrack].style.height.value == 20.0, 'switch track 36x20')
    check(ui.focusables[ui.focusables.len() - 1].id == sr.response.id && ui.focusables[ui.focusables.len() - 1].node == swtrack, 'switch focus target is track with min target')
    var swtext = ui.text_slice( ui.elements[swlabel].text)
    check(swtext == 'Sync', 'switch label bytes')
    swtext.deinit()

    var tg_before = ui.tree.nodes.len()
    var tr = ui.toggle_place( ui.toggle(false, 'Bold').outline())
    var tgnode = tg_before as u32
    var tglabel = (tg_before + 1) as u32
    check(tr.response.id == core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_BUTTON, 1 as u32), 'toggle shares Button kind count')
    check(!tr.pressed && !tr.response.changed && !tr.response.clicked, 'idle toggle result')
    check(ui.tree.nodes[tgnode].style.has_border && ui.tree.nodes[tgnode].style.height.value == theme.control_height, 'outline toggle style')
    check(ui.elements[tglabel].color.r == theme.muted_foreground.r && ui.elements[tglabel].color.g == theme.muted_foreground.g, 'unpressed toggle text muted')
    var tgtext = ui.text_slice( ui.elements[tglabel].text)
    check(tgtext == 'Bold', 'toggle label bytes')
    tgtext.deinit()

    var sl_before = ui.tree.nodes.len()
    var slb = ui.slider( 50.0, 0.0, 100.0, true)
    var slr = ui.slider_place( slb)
    var slnode = sl_before as u32
    check(slr.response.id == core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_CANVAS, 0 as u32), 'slider id from Canvas kind count')
    check(slr.value == 50.0 && !slr.response.changed && !slr.response.clicked, 'idle slider result')
    // slider.rs: one canvas, the track and thumb painted in it.
    check(ui.elements[slnode].kind == core.UI_CORE_CONTENT_DRAWING && ui.tree.nodes[slnode].style.height.value == 16.0, 'slider canvas at thumb height')
    check(ui.tree.nodes[slnode].style.width.kind == core.SIZING_GROW, 'slider fills width by default')
    check(slb.min_h(4.0 as f32).height == 16.0 && slb.min_h(40.0 as f32).height == 40.0, 'slider min_h clamps to thumb diameter')
    check(ui.focusables[ui.focusables.len() - 1].id == slr.response.id && ui.focusables[ui.focusables.len() - 1].node == slnode, 'slider focus stop is its box node')
    check(ui.widgets.len() == 6 && ui.focusables.len() == 6, 'six widgets registered')
    check(ui.ctx.focus.focusables.len() == 6, 'six focus stops in context')
    check(ui.end_build(), 'widget declaration build consistent')
    check(ui.tree.nodes.len() == 15 && ui.elements.len() == 15, 'declared node/element count')
    ui.deinit()
}

fn test_widget_context_interaction() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    var bid = core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_BUTTON, 0 as u32)
    var cid = core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_CHECK, 0 as u32)
    var wid = core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_SWITCH, 0 as u32)
    var tid = core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_BUTTON, 1 as u32)
    var sid = core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_CANVAS, 0 as u32)
    var rb = render.rect_new(0.0, 0.0, 80.0, 32.0)
    var rc = render.rect_new(0.0, 40.0, 100.0, 20.0)
    var rw = render.rect_new(0.0, 70.0, 100.0, 24.0)
    var rt = render.rect_new(0.0, 100.0, 80.0, 32.0)
    var rs = render.rect_new(0.0, 140.0, 120.0, 20.0)
    ui.ctx.add_hit(bid, rb, 0)
    ui.ctx.add_hit(cid, rc, 0)
    ui.ctx.add_hit(wid, rw, 0)
    ui.ctx.add_hit(tid, rt, 0)
    ui.ctx.add_hit(sid, rs, 0)
    ui.ctx.set_widget_rect(bid, rb, rb)
    ui.ctx.set_widget_rect(cid, rc, rc)
    ui.ctx.set_widget_rect(wid, rw, rw)
    ui.ctx.set_widget_rect(tid, rt, rt)
    ui.ctx.set_widget_rect(sid, rs, rs)
    var checked = false
    var on = false
    var pressed = false
    var value = 50.0

    // Frame 1: idle declaration registers five focus stops in context.
    ui.begin_frame(1.0)
    var root = ui.begin_build( 320.0 as f32, 240.0 as f32)
    var b1 = ui.button_place( ui.button('Save'))
    var c1 = ui.checkbox_place( ui.checkbox(checked, 'Accept'))
    var s1 = ui.switch_place( ui.switch(on, 'Sync'))
    var t1 = ui.toggle_place( ui.toggle(pressed, 'Bold'))
    var v1 = ui.slider_place( ui.slider(value, 0.0, 100.0, true))
    check(b1.id == bid && c1.response.id == cid && s1.response.id == wid && t1.response.id == tid && v1.response.id == sid, 'integration widget ids match kind counts')
    check(ui.ctx.focus.focusables.len() == 5, 'five focus stops reach context')
    check(!b1.clicked && !c1.response.changed && !s1.response.changed && !t1.response.changed && !v1.response.changed, 'idle context frame has no activation')
    check(ui.end_build(), 'integration frame 1 build')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 2: pointer press on the button hovers, presses and takes focus.
    ui.ctx.input.has_pointer = true
    ui.ctx.input.pointer_x = 5.0
    ui.ctx.input.pointer_y = 5.0
    ui.ctx.input.pressed = true
    ui.ctx.input.down = true
    ui.begin_frame(1.016)
    ui.begin_build( 320.0 as f32, 240.0 as f32)
    var b2 = ui.button_place( ui.button('Save'))
    var c2 = ui.checkbox_place( ui.checkbox(checked, 'Accept'))
    var s2 = ui.switch_place( ui.switch(on, 'Sync'))
    var t2 = ui.toggle_place( ui.toggle(pressed, 'Bold'))
    var v2 = ui.slider_place( ui.slider(value, 0.0, 100.0, true))
    check(b2.hovered && b2.pressed && !b2.clicked, 'button press state comes from context')
    check(ui.ctx.focus.focus_set && ui.ctx.focus.focus == bid && ui.ctx.focus_claimed, 'pointer press focuses button')
    check(!c2.response.changed && !s2.response.changed && !t2.response.changed && !v2.response.changed, 'other widgets do not react to button press')
    check(ui.end_build(), 'integration frame 2 build')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 3: releasing over the button completes the click.
    ui.ctx.input.pressed = false
    ui.ctx.input.released = true
    ui.ctx.input.down = false
    ui.begin_frame(1.032)
    ui.begin_build( 320.0 as f32, 240.0 as f32)
    var b3 = ui.button_place( ui.button('Save'))
    var c3 = ui.checkbox_place( ui.checkbox(checked, 'Accept'))
    var s3 = ui.switch_place( ui.switch(on, 'Sync'))
    var t3 = ui.toggle_place( ui.toggle(pressed, 'Bold'))
    var v3 = ui.slider_place( ui.slider(value, 0.0, 100.0, true))
    check(b3.clicked && b3.clicks == 1 && b3.released && b3.focused && !b3.changed, 'release clicks focused button')
    check(ui.ctx.focus.focus == bid, 'clicked button keeps focus')
    check(!c3.response.changed && !s3.response.changed && !t3.response.changed && !v3.response.changed, 'button click does not change other controls')
    check(ui.end_build(), 'integration frame 3 build')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 4: keyboard focus + Space activates the checkbox.
    ui.ctx.request_focus(cid, true)
    ui.ctx.input.has_pointer = false
    ui.ctx.input.keys.push(core.KEY_SPACE)
    ui.begin_frame(1.048)
    ui.begin_build( 320.0 as f32, 240.0 as f32)
    var b4 = ui.button_place( ui.button('Save'))
    var cb_prefix = ui.tree.nodes.len()
    var c4 = ui.checkbox_place( ui.checkbox(checked, 'Accept'))
    var cboxnode = (cb_prefix + 1) as u32
    var s4 = ui.switch_place( ui.switch(on, 'Sync'))
    var t4 = ui.toggle_place( ui.toggle(pressed, 'Bold'))
    var v4 = ui.slider_place( ui.slider(value, 0.0, 100.0, true))
    check(b4.lost_focus && !b4.focused, 'button reports lost_focus after focus moves')
    check(c4.response.focused && c4.response.changed && c4.checked && !c4.response.clicked, 'Space toggles focused checkbox')
    check(c4.response.ring > 0.0 && c4.response.ring < 1.0, 'keyboard focus ring starts fading in from zero')
    check(ui.elements[cboxnode].kind == core.UI_CORE_CONTENT_CHECK && ui.elements[cboxnode].check_checked > 0.0 && ui.elements[cboxnode].check_checked < 1.0, 'checkbox checked animation starts between 0 and 1')
    check(!s4.response.changed && !t4.response.changed && !v4.response.changed, 'Space only activates the focused checkbox')
    checked = c4.checked
    check(ui.end_build(), 'integration frame 4 build')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 5: pointer press on the switch focuses it without toggling yet.
    ui.ctx.input.has_pointer = true
    ui.ctx.input.pointer_x = 5.0
    ui.ctx.input.pointer_y = 80.0
    ui.ctx.input.pressed = true
    ui.ctx.input.down = true
    ui.begin_frame(1.064)
    ui.begin_build( 320.0 as f32, 240.0 as f32)
    var b5 = ui.button_place( ui.button('Save'))
    var c5 = ui.checkbox_place( ui.checkbox(checked, 'Accept'))
    var s5 = ui.switch_place( ui.switch(on, 'Sync'))
    var t5 = ui.toggle_place( ui.toggle(pressed, 'Bold'))
    var v5 = ui.slider_place( ui.slider(value, 0.0, 100.0, true))
    check(c5.checked && !c5.response.changed && c5.response.focused, 'checkbox state persists; declared before switch it still sees focus')
    check(s5.response.hovered && s5.response.pressed && !s5.response.changed && !s5.on, 'switch press arms without toggling')
    check(ui.ctx.focus.focus == wid, 'pointer press focuses switch')
    check(ui.end_build(), 'integration frame 5 build')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 6: releasing over the switch toggles it on.
    ui.ctx.input.pressed = false
    ui.ctx.input.released = true
    ui.ctx.input.down = false
    ui.begin_frame(1.08)
    ui.begin_build( 320.0 as f32, 240.0 as f32)
    var b6 = ui.button_place( ui.button('Save'))
    var c6 = ui.checkbox_place( ui.checkbox(checked, 'Accept'))
    var s6 = ui.switch_place( ui.switch(on, 'Sync'))
    var t6 = ui.toggle_place( ui.toggle(pressed, 'Bold'))
    var v6 = ui.slider_place( ui.slider(value, 0.0, 100.0, true))
    check(s6.on && s6.response.changed && s6.response.clicked && s6.response.focused, 'release clicks switch and toggles on')
    check(c6.checked && !c6.response.changed && !c6.response.focused && c6.response.lost_focus, 'checkbox reports lost_focus after switch took focus')
    check(!t6.response.changed && !v6.response.changed, 'switch click does not change other controls')
    on = s6.on
    check(ui.end_build(), 'integration frame 6 build')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 7: keyboard focus + Enter activates the toggle.
    ui.ctx.request_focus(tid, true)
    ui.ctx.input.has_pointer = false
    ui.ctx.input.keys.push(core.KEY_ENTER)
    ui.begin_frame(1.096)
    ui.begin_build( 320.0 as f32, 240.0 as f32)
    var b7 = ui.button_place( ui.button('Save'))
    var c7 = ui.checkbox_place( ui.checkbox(checked, 'Accept'))
    var s7 = ui.switch_place( ui.switch(on, 'Sync'))
    var t7 = ui.toggle_place( ui.toggle(pressed, 'Bold'))
    var v7 = ui.slider_place( ui.slider(value, 0.0, 100.0, true))
    check(t7.pressed && t7.response.changed && t7.response.focused && t7.response.ring > 0.0 && t7.response.ring < 1.0 && !t7.response.clicked, 'Enter toggles focused toggle')
    check(s7.on && !s7.response.changed && c7.checked && !c7.response.changed, 'switch/checkbox state persists unchanged')
    check(v7.value == 50.0 && !v7.response.changed, 'toggle activation leaves slider unchanged')
    pressed = t7.pressed
    check(ui.end_build(), 'integration frame 7 build')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 8: keyboard focus + Right nudges the slider.
    ui.ctx.request_focus(sid, true)
    ui.ctx.input.keys.push(core.KEY_RIGHT)
    ui.begin_frame(1.112)
    ui.begin_build( 320.0 as f32, 240.0 as f32)
    var b8 = ui.button_place( ui.button('Save'))
    var c8 = ui.checkbox_place( ui.checkbox(checked, 'Accept'))
    var s8 = ui.switch_place( ui.switch(on, 'Sync'))
    var t8 = ui.toggle_place( ui.toggle(pressed, 'Bold'))
    var v8 = ui.slider_place( ui.slider(value, 0.0, 100.0, true))
    check(v8.value == 51.0 && v8.response.changed && v8.response.focused && !v8.response.clicked, 'Right nudges focused integer slider by 1')
    check(t8.pressed && t8.response.lost_focus && s8.on && c8.checked, 'other control state persists while focus moves to slider')
    value = v8.value
    check(ui.end_build(), 'integration frame 8 build')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 9: pointer press on the slider uses the context rect and pointer x.
    ui.ctx.input.has_pointer = true
    ui.ctx.input.pointer_x = 60.0
    ui.ctx.input.pointer_y = 150.0
    ui.ctx.input.pressed = true
    ui.ctx.input.down = true
    ui.begin_frame(1.128)
    ui.begin_build( 320.0 as f32, 240.0 as f32)
    var b9 = ui.button_place( ui.button('Save'))
    var c9 = ui.checkbox_place( ui.checkbox(checked, 'Accept'))
    var s9 = ui.switch_place( ui.switch(on, 'Sync'))
    var t9 = ui.toggle_place( ui.toggle(pressed, 'Bold'))
    var v9 = ui.slider_place( ui.slider(value, 0.0, 100.0, true))
    check(v9.response.hovered && v9.response.pressed && !v9.response.clicked, 'slider press state comes from context')
    check(v9.value == 50.0 && v9.response.changed, 'slider pointer x sets snapped value from context rect')
    check(v9.response.last_rect.w == 120.0 && v9.response.last_rect.x == 0.0, 'slider uses context full_rect for pointer math')
    value = v9.value
    check(ui.end_build(), 'integration frame 9 build')
    ui.end_frame()
    ui.ctx.finish_output()

    check(checked && on && pressed && value == 50.0, 'final widget state variables updated')
    ui.deinit()
}

fn test_layout_publish_and_paint() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    var bid = 0 as u64
    var ckid = 0 as u64

    // Frame 1: build real container/button/checkbox tree and run layout.
    ui.begin_frame(1.0)
    ui.begin_build( 240.0 as f32, 160.0 as f32)
    var col = core.ui_core_column().p(12.0 as f32).gap(8.0 as f32).w_fill()
    var cid = ui.container_begin( col)
    bid = core.ui_core_with_kind_count(cid, core.UI_KIND_BUTTON, 0 as u32)
    ckid = core.ui_core_with_kind_count(cid, core.UI_KIND_CHECK, 0 as u32)
    var br = ui.button_place( ui.button('Save').primary().w(core.sizing_fixed(96.0 as f32)))
    var cr = ui.checkbox_place( ui.checkbox(false, 'Accept'))
    var m = text_metrics_t{ascent: 8.0 as f32, descent: 2.0 as f32, cell: 10.0 as f32, x_height: 5.0 as f32, cap_height: 7.0 as f32}
    var mt = ui.text('Hello').width(core.sizing_fixed(50.0 as f32))
    ui.text_place_with_metrics( mt, m, 20.0 as f32, false, 0.0 as f32)
    ui.container_end()
    check(ui.end_build(), 'layout frame 1 build')
    check(ui.layout_and_publish(1.0 as f32), 'layout_and_publish runs layout and context publication')
    var bfound = ui.rect_of( bid)
    check(bfound[0], 'button response rect published after layout')
    var brect = bfound[1]
    check(brect.x == 12.0 && brect.y == 12.0 && brect.w == 96.0 && brect.h == theme.control_height, 'button laid out at padded column origin')
    check(ui.tree.nodes[2].rect.x == brect.x && ui.tree.nodes[2].rect.y == brect.y, 'tree node rect matches button response rect')
    var cf = ui.ctx.full_rect_of( bid)
    check(cf[0] && cf[1].x == brect.x && cf[1].y == brect.y && cf[1].w == brect.w && cf[1].h == brect.h, 'context full rect matches layout')
    var cv = ui.ctx.visible_rect_of( bid)
    check(cv[0] && cv[1].w == brect.w && cv[1].h == brect.h, 'context visible rect published')
    var hit_matches = false
    var hit_count = 0
    var hi = 0
    for hi < ui.ctx.hits.len() {
        var ht = ui.ctx.hits[hi]
        if ht.id == bid {
            hit_count += 1
            if ht.rect.x == brect.x && ht.rect.y == brect.y && ht.rect.w == brect.w && ht.rect.h == brect.h { hit_matches = true }
        }
        hi += 1
    }
    check(hit_count == 1 && hit_matches, 'one context hit published for the laid-out button')
    var ckhit = 0
    hi = 0
    for hi < ui.ctx.hits.len() {
        if ui.ctx.hits[hi].id == ckid { ckhit += 1 }
        hi += 1
    }
    check(ckhit == 1, 'checkbox hit published from layout')
    var center_x = brect.x + brect.w / 2.0 as f32
    var center_y = brect.y + brect.h / 2.0 as f32
    var ph = ui.ctx.pointer_hit( center_x, center_y)
    check(ph.has_widget && ph.widget == bid, 'context pointer_hit resolves button center')
    check(ui.ctx.opacity_of_node(2 as u32) == 1.0, 'node opacity published to context')
    check(ui.ctx.layer_of_node(2 as u32) == 0, 'node layer published to context')

    // Nodes and elements carry the rect, style and content that is painted.
    check(ui.tree.nodes.len() == 8 && ui.elements.len() == 8, 'a node and an element for each box')
    check(ui.tree.nodes[2].style.has_background && ui.tree.nodes[2].style.background.r == theme.accent.r && ui.tree.nodes[2].style.background.g == theme.accent.g, 'button style')
    check(ui.elements[3].kind == core.UI_CORE_CONTENT_TEXT && ui.elements[3].font.size == theme.font_size, 'button label content')
    var ptext = ui.text_slice(ui.elements[3].text)
    check(ptext == 'Save', 'button label text range')
    ptext.deinit()
    check(ui.elements[5].kind == core.UI_CORE_CONTENT_CHECK && ui.elements[5].check_checked == 0.0 && ui.elements[5].check_mixed == 0.0, 'checkbox content')
    check(ui.tree.nodes[5].rect.w == theme.font_size + 2.0 && ui.tree.nodes[5].rect.h == theme.font_size + 2.0, 'checkbox box layout rect')
    check(ui.elements[7].kind == core.UI_CORE_CONTENT_TEXT && ui.tree.nodes[7].rect.w == 50.0, 'measured text with fixed width')
    var mtext = ui.text_slice(ui.elements[7].text)
    check(mtext == 'Hello', 'measured text range')
    mtext.deinit()
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 2: pointer press uses the hit published from frame 1's layout.
    ui.ctx.input.has_pointer = true
    ui.ctx.input.pointer_x = center_x
    ui.ctx.input.pointer_y = center_y
    ui.ctx.input.pressed = true
    ui.ctx.input.down = true
    ui.begin_frame(1.016)
    ui.begin_build( 240.0 as f32, 160.0 as f32)
    ui.container_begin( core.ui_core_column().p(12.0 as f32).gap(8.0 as f32).w_fill())
    var b2 = ui.button_place( ui.button('Save').primary().w(core.sizing_fixed(96.0 as f32)))
    var c2 = ui.checkbox_place( ui.checkbox(false, 'Accept'))
    ui.container_end()
    check(b2.hovered && b2.pressed && !b2.clicked, 'layout hit drives button press on next pass')
    check(b2.last_rect.x == brect.x && b2.last_rect.y == brect.y && b2.last_rect.w == brect.w && b2.last_rect.h == brect.h, 'Response rect comes from last layout')
    check(!c2.response.hovered && c2.response.last_rect.x > 0.0, 'other laid-out widget has its own rect')
    check(ui.ctx.focus.focus == bid, 'pointer press focuses the hit button')
    check(ui.end_build(), 'layout frame 2 build')
    check(ui.layout_and_publish(1.0 as f32), 'layout_and_publish frame 2')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 3: release over the same laid-out rect completes the click.
    ui.ctx.input.pressed = false
    ui.ctx.input.released = true
    ui.ctx.input.down = false
    ui.begin_frame(1.032)
    ui.begin_build( 240.0 as f32, 160.0 as f32)
    ui.container_begin( core.ui_core_column().p(12.0 as f32).gap(8.0 as f32).w_fill())
    var b3 = ui.button_place( ui.button('Save').primary().w(core.sizing_fixed(96.0 as f32)))
    var c3 = ui.checkbox_place( ui.checkbox(false, 'Accept'))
    ui.container_end()
    check(b3.clicked && b3.clicks == 1 && b3.released && b3.focused, 'real layout hit click completes on release')
    check(b3.last_rect.x == brect.x && b3.last_rect.w == brect.w, 'clicked Response keeps layout rect')
    check(!c3.response.clicked && !c3.response.changed, 'click belongs only to hit button')
    check(ui.end_build(), 'layout frame 3 build')
    check(ui.layout_and_publish(1.0 as f32), 'layout_and_publish frame 3')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 4: pointer outside the laid-out rect hits nothing.
    ui.ctx.input.has_pointer = true
    ui.ctx.input.pointer_x = 1.0
    ui.ctx.input.pointer_y = 1.0
    ui.ctx.input.pressed = true
    ui.ctx.input.down = true
    ui.begin_frame(1.048)
    ui.begin_build( 240.0 as f32, 160.0 as f32)
    ui.container_begin( core.ui_core_column().p(12.0 as f32).gap(8.0 as f32).w_fill())
    var b4 = ui.button_place( ui.button('Save').primary().w(core.sizing_fixed(96.0 as f32)))
    var c4 = ui.checkbox_place( ui.checkbox(false, 'Accept'))
    ui.container_end()
    check(!b4.hovered && !b4.pressed && !b4.clicked, 'pointer outside layout rect does not hit button')
    check(!c4.response.hovered, 'pointer outside layout rect does not hit checkbox')
    check(ui.end_build(), 'layout frame 4 build')
    check(ui.layout_and_publish(1.0 as f32), 'layout_and_publish frame 4')
    ui.end_frame()
    ui.ctx.finish_output()
    ui.deinit()
}

fn test_text_measurement_layout() {
    [u8; 352] latin = [0,1,0,0,0,7,0,64,0,2,0,48,99,109,97,112,0,70,0,205,0,0,1,12,0,0,0,68,103,108,121,102,0,0,0,0,0,0,1,92,0,0,0,1,104,101,97,100,41,193,124,135,0,0,0,124,0,0,0,54,104,104,101,97,7,194,11,156,0,0,0,180,0,0,0,36,104,109,116,120,21,130,2,144,0,0,0,248,0,0,0,20,108,111,99,97,0,0,0,0,0,0,1,80,0,0,0,12,109,97,120,112,1,243,14,161,0,0,0,216,0,0,0,32,0,1,0,0,0,4,0,66,65,67,129,141,95,15,60,245,0,7,8,0,0,0,0,0,227,93,148,50,0,0,0,0,231,70,163,27,0,0,0,0,0,0,0,0,0,0,0,3,0,2,0,0,0,0,0,0,0,1,0,0,7,192,254,18,0,0,5,133,0,0,0,0,0,0,8,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,5,0,1,0,0,0,5,0,0,0,0,0,0,0,0,0,2,0,82,0,147,0,141,0,0,1,14,14,12,0,0,0,0,5,64,1,72,5,133,0,52,5,60,0,180,3,65,0,96,2,64,0,0,0,0,0,2,0,0,0,3,0,0,0,20,0,3,0,1,0,0,0,20,0,4,0,48,0,0,0,8,0,8,0,2,0,0,0,32,0,49,0,66,255,255,0,0,0,32,0,49,0,65,255,255,255,228,255,210,255,192,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    var face = font_sfnt_open(&latin[0] as anyptr, 352, 0 as u32)
    var fonts = tk.font_system_of(&latin[0] as anyptr, 352)
    check(face.ok && fonts.ok, 'tiny latin TTF opens for measurement')
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    ui.set_measure_system(&fonts)
    check(ui.has_measure, 'Ui measures with the font system')
    var f20 = font_ui(20.0 as f32)
    var mr20 = core.ui_core_measure_text(ui.measure_model, f20, 'AB')
    var expected20 = fonts.measure_text(FONT_KIND_UI, 0, 20.0 as f32, 'AB').width
    check(mr20.status == 1 && nearf(mr20.width, expected20) && expected20 > 0.0, 'measure_text gives the width of the line laid out')
    check(mr20.metrics.ascent > 0.0 && mr20.metrics.ascent + mr20.metrics.descent > 0.0, 'measure_text returns real font metrics')
    var invalid_model = core.ui_core_measure_model_t{}
    var inv = core.ui_core_measure_text(invalid_model, f20, 'AB')
    check(inv.status == 0, 'invalid measure model has status zero')

    ui.begin_frame(1.0)
    ui.begin_build(300.0 as f32, 220.0 as f32)
    var size13 = theme.font_size
    var exp13 = fonts.measure_text(FONT_KIND_UI, 0, size13, 'AB').width
    var metrics13 = font_sfnt_metrics(face, size13)
    var lb13 = core.line_box_new(metrics13, size13, false, 0.0 as f32)
    var expected_label_w = libc.ceilf(exp13)
    check(exp13 > 0.0 && lb13.line > 0.0, 'tiny font yields positive advance and line height')

    var before_t = ui.tree.nodes.len()
    var txt = ui.text('AB')
    ui.text_place(txt)
    var tnode = before_t as u32
    check(ui.tree.nodes[tnode].content_w == expected_label_w, 'measured Text leaf content width')
    check(ui.tree.nodes[tnode].content_h == lb13.line, 'measured Text leaf line height')
    check(ui.tree.nodes[tnode].baseline == core.paint_baseline_in(metrics13, lb13.line), 'measured Text leaf baseline')

    var cid = ui.container_begin(core.ui_core_column().p(12.0 as f32).gap(8.0 as f32).w_fill())
    var bid = core.ui_core_with_kind_count(cid, core.UI_KIND_BUTTON, 0 as u32)
    var ckid = core.ui_core_with_kind_count(cid, core.UI_KIND_CHECK, 0 as u32)
    var before_b = ui.tree.nodes.len()
    var br_m = ui.button_place(ui.button('AB'))
    var blabel = (before_b + 1) as u32
    check(br_m.id == bid, 'measured button id')
    check(ui.tree.nodes[blabel].content_w == expected_label_w, 'button label content width measured')
    check(ui.tree.nodes[blabel].content_h == lb13.line, 'button label line height measured')
    check(ui.tree.nodes[blabel].baseline == core.paint_baseline_in(metrics13, lb13.line), 'button label baseline measured')
    var before_c = ui.tree.nodes.len()
    var cr_m = ui.checkbox_place(ui.checkbox(false, 'AB'))
    var clabel = (before_c + 2) as u32
    check(cr_m.response.id == ckid, 'measured checkbox id')
    check(ui.tree.nodes[clabel].content_w == expected_label_w, 'checkbox label content width measured')
    check(ui.tree.nodes[clabel].content_h == lb13.line, 'checkbox label line height measured')
    ui.container_end()
    check(ui.end_build(), 'measurement frame build')
    check(ui.layout_and_publish(1.0 as f32), 'measurement layout publish')
    check(ui.tree.nodes[tnode].rect.w == expected_label_w && ui.tree.nodes[tnode].rect.h == lb13.line, 'measured text width and height flow into layout')
    var bfound = ui.rect_of(bid)
    check(bfound[0], 'measured button rect published')
    var expected_btn = expected_label_w + 2.0 as f32 * core.ui_size_padding(core.UI_SIZE_MEDIUM, theme)
    check(nearf(bfound[1].w, expected_btn), 'fit-width button sizes to measured label')
    check(bfound[1].h == theme.control_height, 'button height remains theme control height')
    var cf = ui.rect_of(ckid)
    check(cf[0], 'measured checkbox row rect published')
    var box_size = theme.font_size + 2.0 as f32
    var expected_cb = box_size + 8.0 as f32 + expected_label_w
    check(nearf(cf[1].w, expected_cb), 'checkbox row sizes to box gap and measured label')
    var expected_h = box_size
    if lb13.line > expected_h { expected_h = lb13.line }
    check(nearf(cf[1].h, expected_h), 'checkbox row height uses measured line height')
    ui.end_frame()
    ui.ctx.finish_output()

    // Rich paragraph measured through per-run advances and code pad.
    ui.begin_frame(1.016)
    ui.begin_build(240.0 as f32, 160.0 as f32)
    var rid = ui.peek_id(core.UI_KIND_TEXT)
    var rres = ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
        t.text('A').underline()
        t.bold('B')
        t.code('A')
        t.link('B', 'go')
    }).text_size(13.0).w(core.sizing_fixed(180.0 as f32)).response()
    check(rres.id == rid && ui.links.len() == 1 && ui.focusables.len() > 0, 'rich measured result id and its link')
    check(ui.end_build() && ui.layout_and_publish(1.0 as f32), 'rich measured frame build/layout')
    var rnode = ui.tree.nodes[1]
    var rrich = ui.rich_of(&ui.elements[1])
    var rexpected = 0.0 as f32
    var rcursor = 0.0 as f32
    var rri = 0
    for rri < 4 {
        var rch = 'A'
        if rri == 1 || rri == 3 { rch = 'B' }
        var rrun = ui.runs[rrich.runs.start as int + rri]
        var rpiece = ui.pieces[rrich.pieces.start as int + rri]
        var rmm = core.ui_core_measure_text(ui.measure_model, rrun.look.font, rch)
        check(rmm.status == 1, 'rich run measured by run font')
        check(nearf(rpiece.w, rmm.width) && nearf(rpiece.x, rcursor + rrun.look.pad), 'rich measured piece records run width/x/pad')
        rexpected = rexpected + rmm.width + rrun.look.pad * 2.0
        rcursor = rcursor + rmm.width + rrun.look.pad * 2.0
        rri += 1
    }
    check(rrich.runs.end - rrich.runs.start == 4 && nearf(rnode.content_w, libc.ceilf(rexpected)), 'rich content width sums run advances and pads')
    var rp2 = ui.pieces[rrich.pieces.start as int + 2]
    var rp3 = ui.pieces[rrich.pieces.start as int + 3]
    check(rrich.pieces.end - rrich.pieces.start == 4 && rp2.pad_left == core.RICH_CODE_PAD && rp3.pad_left == 0.0, 'rich pieces carry code/link pads')
    check(ui.elements[1].text_line_box.glyphs > 0.0 && ui.elements[1].text_line_box.line > 0.0, 'rich content stores its line box')
    check(rnode.rect.w == 180.0 && rnode.rect.h == ui.elements[1].text_line_box.line, 'rich node uses paragraph width and line height')
    ui.end_frame()
    ui.ctx.finish_output()
    ui.clear_measure()
    check(!ui.has_measure, 'clear_measure removes model')
    ui.deinit()
}

fn test_scroll_container() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    var scid = core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_SCROLL, 0 as u32)
    var b0id = core.ui_core_with_kind_count(scid, core.UI_KIND_BUTTON, 0 as u32)
    var b1id = core.ui_core_with_kind_count(scid, core.UI_KIND_BUTTON, 1 as u32)

    // Frame 1: build a column with two buttons and four rows inside a 60px viewport.
    ui.begin_frame(1.0)
    ui.begin_build( 200.0 as f32, 150.0 as f32)
    var sc = ui.scroll().w_fill().h_px(60.0 as f32).gap(4.0 as f32).scrollbar(core.SCROLLBAR_NEVER)
    check(sc.scroll_mode && sc.scrollbar_show == core.SCROLLBAR_NEVER, 'scroll builder stores scroll mode and bar mode')
    ui.container_begin( sc)
    var rb0 = ui.button_place( ui.button('First').w(core.sizing_fixed(100.0 as f32)))
    var rb1 = ui.button_place( ui.button('Second').w(core.sizing_fixed(100.0 as f32)))
    var tx0 = ui.text('row 0'); ui.text_place(tx0)
    var tx1 = ui.text('row 1'); ui.text_place(tx1)
    var tx2 = ui.text('row 2'); ui.text_place(tx2)
    var tx3 = ui.text('row 3'); ui.text_place(tx3)
    var sent = ui.container_end()
    check(rb0.id == b0id && rb1.id == b1id && sent.id == scid, 'scroll container uses Scroll kind count')
    check(ui.end_build(), 'scroll frame 1 build')
    check(ui.layout_and_publish(1.0 as f32), 'scroll frame 1 layout')
    var m0 = ui.scroll_metrics(scid)[1]
    check(m0.offset == 0.0 && m0.viewport == 60.0 && m0.extent == 136.0 && m0.max_offset() == 76.0, 'scroll metrics from laid-out viewport/extent')
    check(ui.ctx.has_scroll(scid), 'context holds scroll state for area')
    check(ui.tree.nodes[1].style.clip, 'scroll container node is clipped')
    var vb = ui.scroll_viewport(scid)
    check(vb[0] && vb[1].x == 0.0 && vb[1].y == 0.0 && vb[1].w == 200.0 && vb[1].h == 60.0, 'scroll viewport clip rect')
    var sh0 = 0
    var si = 0
    for si < ui.ctx.scroll_hits.len() {
        if ui.ctx.scroll_hits[si].id == scid { sh0 += 1 }
        si += 1
    }
    check(sh0 == 1, 'one context scroll hit for viewport')
    var b1node0 = ui.tree.nodes[4].rect
    check(b1node0.y == 36.0 && b1node0.h == 32.0, 'second button laid out after first button and gap')
    var h0 = scroll_hit_rect(ui, b1id)
    check(h0[0] && h0[1].y == 36.0 && h0[1].h == 24.0, 'initial hit rect clipped at viewport bottom')
    check(ui.layout_clips[4].y == 0.0 && ui.layout_clips[4].h == 60.0, 'a child is clipped to the viewport')
    var any_pin = false
    var pi = 0
    for pi < ui.tree.nodes.len() {
        if ui.tree.nodes[pi].has_pin { any_pin = true }
        pi += 1
    }
    check(!any_pin, 'SCROLLBAR_NEVER creates no scrollbar node')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 2: wheel over the viewport scrolls by 20px; hit rects and paint rects shift.
    ui.ctx.input.has_pointer = true
    ui.ctx.input.pointer_x = 50.0
    ui.ctx.input.pointer_y = 30.0
    ui.ctx.input.scroll = 20.0
    ui.begin_frame(1.016)
    ui.begin_build( 200.0 as f32, 150.0 as f32)
    ui.container_begin( ui.scroll().w_fill().h_px(60.0 as f32).gap(4.0 as f32).scrollbar(core.SCROLLBAR_NEVER))
    var rb0b = ui.button_place( ui.button('First').w(core.sizing_fixed(100.0 as f32)))
    var rb1b = ui.button_place( ui.button('Second').w(core.sizing_fixed(100.0 as f32)))
    var tx0b = ui.text('row 0'); ui.text_place(tx0b)
    var tx1b = ui.text('row 1'); ui.text_place(tx1b)
    var tx2b = ui.text('row 2'); ui.text_place(tx2b)
    var tx3b = ui.text('row 3'); ui.text_place(tx3b)
    ui.container_end()
    check(ui.end_build(), 'scroll frame 2 build')
    check(ui.layout_and_publish(1.0 as f32), 'scroll frame 2 layout')
    var m1 = ui.scroll_metrics(scid)[1]
    check(m1.offset == 20.0 && m1.viewport == 60.0 && m1.extent == 136.0, 'wheel updates scroll offset')
    check(ui.tree.nodes[4].rect.y == 16.0 && ui.tree.nodes[4].rect.h == 32.0, 'wheel scroll shifts laid-out child node rect')
    var h1 = scroll_hit_rect(ui, b1id)
    check(h1[0] && h1[1].y == 16.0 && h1[1].h == 32.0, 'hit rect shifts with wheel scroll')
    var h0s = scroll_hit_rect(ui, b0id)
    check(h0s[0] && h0s[1].y == 0.0 && h0s[1].h == 12.0, 'first button hit clipped to scrolled viewport')
    var p1 = ui.ctx.pointer_hit(50.0 as f32, 30.0 as f32)
    check(p1.has_widget && p1.widget == b1id, 'pointer hit resolves shifted second button')
    check(ui.layout_clips[4].y == 0.0 && ui.layout_clips[4].h == 60.0, 'the clip stays the viewport after scroll')
    check(ui.elements[6].kind == core.UI_CORE_CONTENT_TEXT && ui.layout_clips[6].y == 0.0 && ui.layout_clips[6].h == 60.0 && ui.layout_clips[6].w == 200.0, 'a descendant inherits the clipped viewport')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 3: a scroll area takes no keys (Rust has no keyboard scrolling of areas); an offset
    // asked for past the end is clamped to it in the same frame.
    ui.ctx.input.scroll = 0.0
    ui.ctx.input.keys.push(core.KEY_PAGE_DOWN)
    ui.begin_frame(1.032)
    ui.begin_build( 200.0 as f32, 150.0 as f32)
    ui.container_begin( ui.scroll().w_fill().h_px(60.0 as f32).gap(4.0 as f32).scrollbar(core.SCROLLBAR_NEVER))
    ui.button_place( ui.button('First').w(core.sizing_fixed(100.0 as f32)))
    ui.button_place( ui.button('Second').w(core.sizing_fixed(100.0 as f32)))
    var tx0c = ui.text('row 0'); ui.text_place(tx0c)
    var tx1c = ui.text('row 1'); ui.text_place(tx1c)
    var tx2c = ui.text('row 2'); ui.text_place(tx2c)
    var tx3c = ui.text('row 3'); ui.text_place(tx3c)
    ui.container_end()
    check(ui.scroll_offset(scid) == 20.0, 'PageDown leaves the area where it was')
    ui.set_scroll_offset(scid, 999.0 as f32)
    check(ui.end_build(), 'scroll frame 3 build')
    check(ui.layout_and_publish(1.0 as f32), 'scroll frame 3 layout')
    check(ui.scroll_offset(scid) == 76.0, 'set_scroll_offset past the end clamps to it in the same frame')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 4: an offset of 0 returns to the start.
    ui.begin_frame(1.048)
    ui.begin_build( 200.0 as f32, 150.0 as f32)
    ui.container_begin( ui.scroll().w_fill().h_px(60.0 as f32).gap(4.0 as f32).scrollbar(core.SCROLLBAR_NEVER))
    ui.button_place( ui.button('First').w(core.sizing_fixed(100.0 as f32)))
    ui.button_place( ui.button('Second').w(core.sizing_fixed(100.0 as f32)))
    var tx0d = ui.text('row 0'); ui.text_place(tx0d)
    var tx1d = ui.text('row 1'); ui.text_place(tx1d)
    var tx2d = ui.text('row 2'); ui.text_place(tx2d)
    var tx3d = ui.text('row 3'); ui.text_place(tx3d)
    ui.container_end()
    ui.set_scroll_offset(scid, 0.0 as f32)
    check(ui.end_build(), 'scroll frame 4 build')
    check(ui.layout_and_publish(1.0 as f32), 'scroll frame 4 layout')
    check(ui.scroll_offset(scid) == 0.0, 'set_scroll_offset 0 returns scroll to start')
    check(ui.ctx.relayout, 'the request moves the drawn offset after layout: another pass')
    // Context::run_passes: the next pass draws the area at the offset the request took it to.
    ui.ctx.input.end_frame()
    ui.ctx.resume()
    ui.ctx.begin_pass()
    ui.ctx.begin_build()
    ui.begin_build( 200.0 as f32, 150.0 as f32)
    ui.container_begin( ui.scroll().w_fill().h_px(60.0 as f32).gap(4.0 as f32).scrollbar(core.SCROLLBAR_NEVER))
    ui.button_place( ui.button('First').w(core.sizing_fixed(100.0 as f32)))
    ui.button_place( ui.button('Second').w(core.sizing_fixed(100.0 as f32)))
    var tx0p = ui.text('row 0'); ui.text_place(tx0p)
    var tx1p = ui.text('row 1'); ui.text_place(tx1p)
    var tx2p = ui.text('row 2'); ui.text_place(tx2p)
    var tx3p = ui.text('row 3'); ui.text_place(tx3p)
    ui.container_end()
    check(ui.end_build() && ui.layout_and_publish(1.0 as f32) && !ui.ctx.relayout, 'scroll frame 4 second pass settles')
    check(ui.tree.nodes[4].rect.y == 36.0, 'the start restores child layout offset')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 5: optional AUTO scrollbar pins a thumb node when the area overflows.
    ui.ctx.input.has_pointer = false
    ui.begin_frame(1.064)
    ui.begin_build( 200.0 as f32, 150.0 as f32)
    var scauto = ui.scroll().w_fill().h_px(60.0 as f32).gap(4.0 as f32).scrollbar(core.SCROLLBAR_AUTO)
    check(scauto.scrollbar_show == core.SCROLLBAR_AUTO, 'AUTO scrollbar option stored')
    ui.container_begin( scauto)
    ui.button_place( ui.button('First').w(core.sizing_fixed(100.0 as f32)))
    ui.button_place( ui.button('Second').w(core.sizing_fixed(100.0 as f32)))
    var tx0e = ui.text('row 0'); ui.text_place(tx0e)
    var tx1e = ui.text('row 1'); ui.text_place(tx1e)
    var tx2e = ui.text('row 2'); ui.text_place(tx2e)
    var tx3e = ui.text('row 3'); ui.text_place(tx3e)
    ui.container_end()
    check(ui.end_build(), 'scroll frame 5 build')
    check(ui.layout_and_publish(1.0 as f32), 'scroll frame 5 layout')
    var lastn = ui.tree.nodes.len() - 1
    check(ui.tree.nodes[lastn].has_pin, 'AUTO scrollbar creates pinned thumb on overflow')
    check(ui.layout_clips[lastn].h == 60.0 && ui.tree.nodes[lastn].style.has_background, 'the thumb is clipped to the viewport')
    ui.end_frame()
    ui.ctx.finish_output()
    ui.deinit()
}

fn scroll_hit_rect(core.ui_core_t ui, u64 id):(bool, render.rect_t) {
    var i = 0
    for i < ui.ctx.hits.len() {
        if ui.ctx.hits[i].id == id { return (true, ui.ctx.hits[i].rect) }
        i += 1
    }
    return (false, render.rect_t{})
}

// The overlay's inner button, written by overlay_layer.
type overlay_layer_t = struct {
    core.ui_core_response_t button
}

// Ui::overlay(Place::At(60, 30)) holding one button: the layer's response.
fn overlay_layer(ptr<core.ui_core_t> ui, ptr<overlay_layer_t> st, core.style_t style):core.ui_core_response_t {
    return ui.overlay(core.place_at(60.0 as f32, 30.0 as f32)).style(style).children_with_response(fn(ptr<core.ui_core_t> ui) {
        st.button = ui.button_place(ui.button('Overlay').w(core.sizing_fixed(100.0 as f32)))
    })
}

// Ui::overlay: a floating layer above the base content. It takes the pointer inside its rect,
// the base keeps it outside; modal scrims are the dialog's (ui_dialog_test).
fn test_overlay_layers() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    var base_id = core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_BUTTON, 0 as u32)
    var overlay_id = core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_OVERLAY, 0 as u32)
    var overlay_button_id = core.ui_core_with_kind_count(overlay_id, core.UI_KIND_BUTTON, 0 as u32)
    var st = overlay_layer_t{}
    var style = core.style_column().w_px(140.0 as f32).h_px(90.0 as f32).bg(theme.surface).border(1.0 as f32, theme.border_strong)

    // Frame 1: a base button and an overlay with an inner button.
    ui.begin_frame(1.0)
    ui.begin_build( 200.0 as f32, 150.0 as f32)
    var base = ui.button_place( ui.button('Base').w(core.sizing_fixed(80.0 as f32)))
    check(base.id == base_id, 'base button id')
    var ores = overlay_layer(&ui, &st, style)
    check(st.button.id == overlay_button_id, 'overlay child button scoped id')
    check(ores.id == overlay_id && ui.parent == core.id_root(), 'overlay id from Overlay kind; the parent comes back')
    check(ui.end_build(), 'overlay frame 1 build')
    check(ui.tree.nodes.len() == 6, 'base + panel + child nodes')
    check(ui.tree.nodes[3].has_float && !ui.tree.nodes[4].has_float, 'the panel is a float node')
    check(ui.layout_and_publish(1.0 as f32), 'overlay frame 1 layout')
    check(ui.tree.nodes[3].rect.x == 56.0 && ui.tree.nodes[3].rect.y == 30.0 && ui.tree.nodes[3].rect.w == 140.0 && ui.tree.nodes[3].rect.h == 90.0, 'overlay panel placed at clamped float position')
    // Context::after_layout: every float its own layer, in preorder.
    check(ui.ctx.layer_of_node(1 as u32) == 0 && ui.ctx.layer_of_node(3 as u32) == 1 && ui.ctx.layer_of_node(4 as u32) == 1, 'base layer 0, overlay subtree layer 1')
    check(ui.ctx.layer_parents.len() == 2 && ui.ctx.layer_parents[1] == 0, 'the panel layer opens from the base layer')
    var ph_base = ui.ctx.pointer_hit(10.0 as f32, 10.0 as f32)
    check(ph_base.has_widget && ph_base.widget == base_id, 'the base takes the pointer outside the overlay')
    var ph_child = ui.ctx.pointer_hit(70.0 as f32, 40.0 as f32)
    check(ph_child.has_widget && ph_child.widget == overlay_button_id, 'overlay child hit wins inside panel')
    var ph_panel = ui.ctx.pointer_hit(150.0 as f32, 100.0 as f32)
    check(ph_panel.has_widget && ph_panel.widget == overlay_id, 'overlay panel hit above the base')

    check(ui.layout_clips[3].x == 0.0 && ui.layout_clips[3].y == 0.0 && ui.layout_clips[3].w == 200.0 && ui.layout_clips[3].h == 150.0, 'floating panel clips to window')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 2: press the overlay child button where it covers the base button.
    ui.ctx.input.has_pointer = true
    ui.ctx.input.pointer_x = 70.0
    ui.ctx.input.pointer_y = 40.0
    ui.ctx.input.pressed = true
    ui.ctx.input.down = true
    ui.begin_frame(1.016)
    ui.begin_build( 200.0 as f32, 150.0 as f32)
    var base2 = ui.button_place( ui.button('Base').w(core.sizing_fixed(80.0 as f32)))
    overlay_layer(&ui, &st, style)
    check(st.button.hovered && st.button.pressed && !st.button.clicked, 'overlay child receives hover/press')
    check(!base2.hovered && !base2.pressed, 'the base under the overlay is not pressed')
    check(ui.ctx.focus.focus == overlay_button_id, 'pointer press focuses overlay child')
    check(ui.end_build(), 'overlay frame 2 build')
    check(ui.layout_and_publish(1.0 as f32), 'overlay frame 2 layout')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 3: release clicks the overlay child, not the base button.
    ui.ctx.input.pressed = false
    ui.ctx.input.released = true
    ui.ctx.input.down = false
    ui.begin_frame(1.032)
    ui.begin_build( 200.0 as f32, 150.0 as f32)
    var base3 = ui.button_place( ui.button('Base').w(core.sizing_fixed(80.0 as f32)))
    overlay_layer(&ui, &st, style)
    check(st.button.clicked && st.button.clicks == 1 && st.button.focused, 'overlay child click completes')
    check(!base3.clicked, 'base button remains unclicked after overlay child click')
    check(st.button.last_rect.x == 56.0 && st.button.last_rect.y == 30.0 && st.button.last_rect.w == 100.0, 'overlay child Response rect from layout')
    check(ui.end_build(), 'overlay frame 3 build')
    check(ui.layout_and_publish(1.0 as f32), 'overlay frame 3 layout')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 4: a click outside the overlay reaches the base button.
    ui.ctx.input.released = false
    ui.ctx.input.pointer_x = 10.0
    ui.ctx.input.pointer_y = 10.0
    ui.ctx.input.pressed = true
    ui.ctx.input.down = true
    ui.begin_frame(1.048)
    ui.begin_build( 200.0 as f32, 150.0 as f32)
    var base4 = ui.button_place( ui.button('Base').w(core.sizing_fixed(80.0 as f32)))
    overlay_layer(&ui, &st, style)
    check(base4.hovered && base4.pressed, 'the base takes a press outside the overlay')
    check(ui.end_build(), 'overlay frame 4 build')
    check(ui.layout_and_publish(1.0 as f32), 'overlay frame 4 layout')
    ui.end_frame()
    ui.ctx.finish_output()
    ui.ctx.input.pressed = false
    ui.ctx.input.released = true
    ui.ctx.input.down = false
    ui.begin_frame(1.064)
    ui.begin_build( 200.0 as f32, 150.0 as f32)
    var base5 = ui.button_place( ui.button('Base').w(core.sizing_fixed(80.0 as f32)))
    overlay_layer(&ui, &st, style)
    check(base5.clicked && !st.button.clicked, 'the release clicks the base, not the overlay')
    check(ui.end_build(), 'overlay frame 5 build')
    check(ui.layout_and_publish(1.0 as f32), 'overlay frame 5 layout')
    ui.end_frame()
    ui.ctx.finish_output()
    ui.deinit()
}

fn test_image_content() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    var imgid = core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_IMAGE, 0 as u32)
    [u8; 8] rgba = [255, 0, 0, 255, 0, 255, 0, 255]
    var made = core.bitmap_from_rgba(2 as u32, 1 as u32, &rgba[0] as anyptr, 8)
    check(made.ok && made.bitmap.width == 2 as u32 && made.bitmap.height == 1 as u32, 'bitmap fixture 2x1 RGBA')
    var bmp = made.bitmap
    ui.begin_frame(1.0)
    ui.begin_build( 100.0 as f32, 60.0 as f32)
    var im = ui.image(bmp).size(core.sizing_fixed(8.0 as f32), core.sizing_fixed(4.0 as f32)).alt('pixels')
    var ir = ui.image_place( im)
    check(ir.id == imgid, 'image id from Image kind count')
    check(ui.count_of(core.UI_KIND_IMAGE) == 1, 'image kind count incremented')
    var inode = ui.tree.nodes.len() - 1
    check(ui.tree.nodes[inode].content_w == 2.0 && ui.tree.nodes[inode].content_h == 1.0, 'image leaf content is bitmap pixel size')
    check(ui.elements[inode].kind == core.UI_CORE_CONTENT_IMAGE, 'image content kind recorded')
    check(ui.image_of(&ui.elements[inode]).bitmap.width == 2 as u32 && ui.image_of(&ui.elements[inode]).bitmap.height == 1 as u32 && ui.image_of(&ui.elements[inode]).bitmap.rgba.len() == 8, 'image content holds bitmap')
    check(ui.image_of(&ui.elements[inode]).alt_text == 'pixels', 'image alt text recorded')
    check(ui.end_build(), 'image frame build')
    check(ui.layout_and_publish(1.0 as f32), 'image frame layout')
    var found = ui.rect_of(imgid)
    check(found[0] && found[1].x == 0.0 && found[1].y == 0.0 && found[1].w == 8.0 && found[1].h == 4.0, 'image style size flows into layout')
    var ph = ui.ctx.pointer_hit(4.0 as f32, 2.0 as f32)
    check(ph.has_widget && ph.widget == imgid, 'image decoration has a hit rect')
    check(ui.image_of(&ui.elements[inode]).bitmap.width == 2 as u32 && ui.image_of(&ui.elements[inode]).bitmap.height == 1 as u32 && ui.image_of(&ui.elements[inode]).bitmap.rgba.len() == 8, 'image element carries the bitmap')
    var integrated = render.renderer_software_new(100.0 as f32, 60.0 as f32, 1.0 as f32, render.color_hex(0xffffff))
    core.paint_ui_to_software(&integrated, &ui)
    check(integrated.pixel_at(0, 0) == 0xffff0000 && integrated.pixel_at(3, 0) == 0xffff0000 && integrated.pixel_at(4, 0) == 0xff00ff00 && integrated.pixel_at(7, 0) == 0xff00ff00, 'the scaled image has a red and a green half')
    check(integrated.pixel_at(0, 1) == 0xffff0000 && integrated.pixel_at(7, 3) == 0xff00ff00, 'the scaled image repeats its row')
    ui.end_frame()
    ui.ctx.finish_output()
    ui.deinit()
}

fn test_animation_transitions() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)

    // Frame 1: idle button creates hover transition at 0.
    ui.begin_frame(1.0)
    ui.begin_build( 200.0 as f32, 100.0 as f32)
    var b1 = ui.button_place( ui.button('A').primary().w(core.sizing_fixed(100.0 as f32)))
    var bid = b1.id
    check(ui.end_build(), 'animation frame 1 build')
    check(ui.layout_and_publish(1.0 as f32), 'animation frame 1 layout')
    check(same_color(ui.tree.nodes[1].style.background, theme.accent), 'idle button starts at accent background')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 2: hover starts the transition; it is strictly between endpoints.
    ui.ctx.input.has_pointer = true
    ui.ctx.input.pointer_x = 10.0
    ui.ctx.input.pointer_y = 10.0
    ui.begin_frame(1.016)
    ui.begin_build( 200.0 as f32, 100.0 as f32)
    var b2 = ui.button_place( ui.button('A').primary().w(core.sizing_fixed(100.0 as f32)))
    check(ui.end_build(), 'animation frame 2 build')
    check(ui.layout_and_publish(1.0 as f32), 'animation frame 2 layout')
    var mid_bg = ui.tree.nodes[1].style.background
    check(b2.hovered, 'pointer hover reaches button')
    check(!same_color(mid_bg, theme.accent) && !same_color(mid_bg, theme.accent_hover), 'hover background is mid-transition, not binary')
    ui.end_frame()
    ui.ctx.finish_output()

    var frame_i = 0
    var last_bg = mid_bg
    for frame_i < 12 {
        ui.begin_frame(1.032 + (frame_i as f64) * 0.016)
        ui.begin_build( 200.0 as f32, 100.0 as f32)
        ui.button_place( ui.button('A').primary().w(core.sizing_fixed(100.0 as f32)))
        ui.end_build()
        ui.layout_and_publish(1.0 as f32)
        last_bg = ui.tree.nodes[1].style.background
        ui.end_frame()
        ui.ctx.finish_output()
        frame_i += 1
    }
    check(same_color(last_bg, theme.accent_hover), 'hover transition settles at accent_hover')

    // Focus ring fades from 0 to 1 with transition timing.
    ui.ctx.input.has_pointer = false
    ui.ctx.request_focus(bid, true)
    var focus_now = 1.032 + 12.0 * 0.016
    ui.begin_frame(focus_now)
    ui.begin_build( 200.0 as f32, 100.0 as f32)
    var fb = ui.button_place( ui.button('A').primary().w(core.sizing_fixed(100.0 as f32)))
    ui.end_build()
    ui.layout_and_publish(1.0 as f32)
    check(fb.focused && fb.ring > 0.0 && fb.ring < 1.0, 'focus ring fades in from zero')
    check(ui.tree.nodes[1].style.has_ring, 'mid-fade focus ring is drawn')
    ui.end_frame()
    ui.ctx.finish_output()
    frame_i = 0
    var last_ring = fb.ring
    for frame_i < 12 {
        focus_now = focus_now + 0.016
        ui.begin_frame(focus_now)
        ui.begin_build( 200.0 as f32, 100.0 as f32)
        var fr = ui.button_place( ui.button('A').primary().w(core.sizing_fixed(100.0 as f32)))
        ui.end_build()
        ui.layout_and_publish(1.0 as f32)
        last_ring = fr.ring
        ui.end_frame()
        ui.ctx.finish_output()
        frame_i += 1
    }
    check(last_ring == 1.0, 'focus ring fade settles at 1')
    ui.deinit()

    // Checkbox checked progress animates over frames too.
    var ui2 = core.ui_core_new(theme)
    ui2.begin_frame(2.0)
    ui2.begin_build( 100.0 as f32, 60.0 as f32)
    var c1 = ui2.checkbox_place( ui2.checkbox(false, 'A'))
    var cid = c1.response.id
    ui2.end_build()
    ui2.layout_and_publish(1.0 as f32)
    check(ui2.elements[2].kind == core.UI_CORE_CONTENT_CHECK && ui2.elements[2].check_checked == 0.0, 'checkbox animation starts at 0')
    ui2.end_frame()
    ui2.ctx.finish_output()
    ui2.ctx.request_focus(cid, true)
    ui2.ctx.input.keys.push(core.KEY_SPACE)
    ui2.begin_frame(2.016)
    ui2.begin_build( 100.0 as f32, 60.0 as f32)
    var c2 = ui2.checkbox_place( ui2.checkbox(false, 'A'))
    ui2.end_build()
    ui2.layout_and_publish(1.0 as f32)
    var checked_state = c2.checked
    check(c2.response.changed && checked_state, 'Space toggles checkbox state')
    check(ui2.elements[2].check_checked > 0.0 && ui2.elements[2].check_checked < 1.0, 'checkbox checked progress is mid-transition')
    ui2.end_frame()
    ui2.ctx.finish_output()
    frame_i = 0
    var last_checked = ui2.elements[2].check_checked
    var cnow = 2.032
    for frame_i < 14 {
        ui2.begin_frame(cnow)
        ui2.begin_build( 100.0 as f32, 60.0 as f32)
        var cr = ui2.checkbox_place( ui2.checkbox(checked_state, 'A'))
        checked_state = cr.checked
        ui2.end_build()
        ui2.layout_and_publish(1.0 as f32)
        last_checked = ui2.elements[2].check_checked
        ui2.end_frame()
        ui2.ctx.finish_output()
        cnow = cnow + 0.016
        frame_i += 1
    }
    check(last_checked == 1.0, 'checkbox checked transition settles at 1')
    ui2.deinit()
}

fn test_container_look_animations() {
    var theme = core.theme_light(true)
    var base = core.style_column().w_px(80.0 as f32).h_px(40.0 as f32).bg(theme.surface)
    var hover_s = base.bg(theme.muted)
    var active_s = base.bg(theme.danger)
    var focus_s = base.ring(2.0 as f32, theme.ring)
    var ui = core.ui_core_new(theme)
    var cid = core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_CONTAINER, 0 as u32)

    // Frame 1: idle container, no look applied yet.
    ui.begin_frame(1.0)
    ui.begin_build( 200.0 as f32, 120.0 as f32)
    var c = core.ui_core_column().style(base).hover_style(hover_s).active_style(active_s).focus_within_style(focus_s)
    var rid = ui.container_begin( c)
    var r0 = ui.container_end()
    check(rid == cid && !r0.hovered && !r0.pressed, 'look container id and idle response')
    check(ui.end_build(), 'look frame 1 build')
    check(ui.layout_and_publish(1.0 as f32), 'look frame 1 layout')
    check(same_color(ui.tree.nodes[1].style.background, theme.surface), 'idle container keeps base style')
    var ph = ui.ctx.pointer_hit(10.0 as f32, 10.0 as f32)
    check(ph.has_widget && ph.widget == cid, 'Look states register pointer widget')
    ui.end_frame()
    ui.ctx.finish_output()

    // Frame 2: hover starts Look blend strictly between base and hover styles.
    ui.ctx.input.has_pointer = true
    ui.ctx.input.pointer_x = 10.0
    ui.ctx.input.pointer_y = 10.0
    ui.begin_frame(1.016)
    ui.begin_build( 200.0 as f32, 120.0 as f32)
    ui.container_begin( c)
    var r2 = ui.container_end()
    check(r2.hovered && !r2.pressed, 'Look states give container hover/press response')
    var mid_bg = ui.tree.nodes[1].style.background
    check(!same_color(mid_bg, theme.surface) && !same_color(mid_bg, theme.muted), 'hover Look blends mid-animation')
    check(ui.end_build(), 'look frame 2 build')
    check(ui.layout_and_publish(1.0 as f32), 'look frame 2 layout')
    ui.end_frame()
    ui.ctx.finish_output()

    var fi = 0
    var last_bg = mid_bg
    for fi < 12 {
        ui.begin_frame(1.032 + (fi as f64) * 0.016)
        ui.begin_build( 200.0 as f32, 120.0 as f32)
        ui.container_begin( c)
        ui.container_end()
        ui.end_build()
        ui.layout_and_publish(1.0 as f32)
        last_bg = ui.tree.nodes[1].style.background
        ui.end_frame()
        ui.ctx.finish_output()
        fi += 1
    }
    check(near_color(last_bg, theme.muted), 'hover Look settles at hover background')

    // Press: active Look blends on top of hover.
    ui.ctx.input.pressed = true
    ui.ctx.input.down = true
    var now = 1.032 + 12.0 * 0.016
    ui.begin_frame(now)
    ui.begin_build( 200.0 as f32, 120.0 as f32)
    ui.container_begin( c)
    var rp = ui.container_end()
    check(rp.hovered && rp.pressed, 'pressed Look container response')
    var active_mid = ui.tree.nodes[1].style.background
    check(!same_color(active_mid, theme.muted) && !same_color(active_mid, theme.danger), 'active Look blends mid-animation')
    check(ui.end_build(), 'look press build')
    check(ui.layout_and_publish(1.0 as f32), 'look press layout')
    ui.end_frame()
    ui.ctx.finish_output()
    fi = 0
    for fi < 12 {
        ui.begin_frame(now + 0.016 + (fi as f64) * 0.016)
        ui.begin_build( 200.0 as f32, 120.0 as f32)
        ui.container_begin( c)
        ui.container_end()
        ui.end_build()
        ui.layout_and_publish(1.0 as f32)
        last_bg = ui.tree.nodes[1].style.background
        ui.end_frame()
        ui.ctx.finish_output()
        fi += 1
    }
    check(near_color(last_bg, theme.danger), 'active Look settles at active background')

    // Release: active Look fades back to hover.
    ui.ctx.input.released = true
    ui.ctx.input.down = false
    var release_now = now + 0.016 + 12.0 * 0.016
    ui.begin_frame(release_now)
    ui.begin_build( 200.0 as f32, 120.0 as f32)
    ui.container_begin( c)
    var rr = ui.container_end()
    check(rr.hovered && !rr.pressed, 'released Look container response')
    var release_mid = ui.tree.nodes[1].style.background
    check(!same_color(release_mid, theme.muted) && !same_color(release_mid, theme.danger), 'active Look fades back mid-animation')
    check(ui.end_build(), 'look release build')
    check(ui.layout_and_publish(1.0 as f32), 'look release layout')
    ui.end_frame()
    ui.ctx.finish_output()
    fi = 0
    for fi < 12 {
        ui.begin_frame(release_now + 0.016 + (fi as f64) * 0.016)
        ui.begin_build( 200.0 as f32, 120.0 as f32)
        ui.container_begin( c)
        ui.container_end()
        ui.end_build()
        ui.layout_and_publish(1.0 as f32)
        last_bg = ui.tree.nodes[1].style.background
        ui.end_frame()
        ui.ctx.finish_output()
        fi += 1
    }
    check(near_color(last_bg, theme.muted), 'active Look returns to hover background')
    ui.deinit()

    // Focus-within Look: a focused child animates the container ring in.
    var ui2 = core.ui_core_new(theme)
    var base2 = core.style_column().w_px(100.0 as f32).h_px(50.0 as f32).bg(theme.surface)
    var focus2 = base2.ring(2.0 as f32, theme.ring)
    ui2.begin_frame(2.0)
    ui2.begin_build( 160.0 as f32, 100.0 as f32)
    var cfocus = core.ui_core_column().style(base2).focus_within_style(focus2)
    ui2.container_begin( cfocus)
    var child = ui2.button_place( ui2.button('Child').w(core.sizing_fixed(80.0 as f32)))
    ui2.container_end()
    check(ui2.end_build(), 'focus-within frame 1 build')
    check(ui2.layout_and_publish(1.0 as f32), 'focus-within frame 1 layout')
    check(!ui2.tree.nodes[1].style.has_ring, 'focus-within Look idle has no ring')
    ui2.end_frame()
    ui2.ctx.finish_output()
    ui2.ctx.request_focus(child.id, true)
    ui2.begin_frame(2.016)
    ui2.begin_build( 160.0 as f32, 100.0 as f32)
    ui2.container_begin( cfocus)
    ui2.button_place( ui2.button('Child').w(core.sizing_fixed(80.0 as f32)))
    ui2.container_end()
    check(ui2.end_build(), 'focus-within frame 2 build')
    check(ui2.layout_and_publish(1.0 as f32), 'focus-within frame 2 layout')
    var fstyle = ui2.tree.nodes[1].style
    check(fstyle.has_ring && fstyle.ring_color.a > 0.0 && fstyle.ring_color.a < theme.ring.a, 'focus-within ring fades in from zero alpha')
    ui2.end_frame()
    ui2.ctx.finish_output()
    fi = 0
    for fi < 12 {
        ui2.begin_frame(2.032 + (fi as f64) * 0.016)
        ui2.begin_build( 160.0 as f32, 100.0 as f32)
        ui2.container_begin( cfocus)
        ui2.button_place( ui2.button('Child').w(core.sizing_fixed(80.0 as f32)))
        ui2.container_end()
        ui2.end_build()
        ui2.layout_and_publish(1.0 as f32)
        fstyle = ui2.tree.nodes[1].style
        ui2.end_frame()
        ui2.ctx.finish_output()
        fi += 1
    }
    check(fstyle.has_ring && fstyle.ring_width == 2.0 && nearf(fstyle.ring_color.a, theme.ring.a), 'focus-within Look settles at target ring')
    ui2.deinit()
}

// One build of a container that looks as `c` says once the pointer is on it, and the red it has then.
fn placed_red(ptr<core.ui_core_t> ui, ptr<core.ui_core_container_t> c, f64 now):f32 {
    ui.begin_frame(now)
    ui.begin_build( 200.0 as f32, 120.0 as f32)
    ui.container_begin( *c)
    ui.container_end()
    ui.end_build()
    ui.layout_and_publish(1.0 as f32)
    ui.end_frame()
    ui.ctx.finish_output()
    return ui.tree.nodes[1].style.background.r
}

// A color that fades gives a container made without a Ui another look in every frame. None of them is kept for longer than
// the build, and a container that is kept has its look in whichever build it is placed.
fn test_looks_that_change_all_the_time() {
    var theme = core.theme_light(true)
    var base = core.style_column().w_px(80.0 as f32).h_px(40.0 as f32).bg(theme.surface)
    var red = render.color_t{r: 0.75, a: 1.0}
    var kept = core.ui_core_column().style(base).hover_style(base.bg(red))
    var ui = core.ui_core_new(theme)
    ui.ctx.input.has_pointer = true
    ui.ctx.input.pointer_x = 10.0
    ui.ctx.input.pointer_y = 10.0
    var now = 1.0
    var i = 0
    for i < 60 {
        placed_red(&ui, &kept, now)
        now += 0.016
        i += 1
    }
    check(nearf(placed_red(&ui, &kept, now), 0.75), 'a kept container takes on its look')
    var steps = 100000
    var first = 0 as u64
    var last = 0 as u64
    var right = 0
    var most = 0
    var start = core.monotonic_now_ns()
    i = 0
    for i < steps {
        now += 0.016
        var fade = (i as f32) / (steps as f32)
        var c = core.ui_core_column().style(base).hover_style(base.bg(render.color_t{r: fade, g: 0.5, a: 1.0}))
        if nearf(placed_red(&ui, &c, now), fade) { right += 1 }
        if ui.looks.len() > most { most = ui.looks.len() }
        i += 1
        if i == steps / 10 { first = core.monotonic_now_ns() - start }
        if i == steps - steps / 10 { start = core.monotonic_now_ns() }
    }
    last = core.monotonic_now_ns() - start
    check(right == steps, 'each of the looks is taken on')
    check(most == 1, 'the looks of a build go with it')
    check(last < first * 3, 'a look costs the same after a hundred thousand others')
    check(nearf(placed_red(&ui, &kept, now + 0.016), 0.75), 'a kept container has its look after them')
    println('looks: the first ten thousand', first / 1000000, 'ms, the last', last / 1000000, 'ms')
    ui.deinit()
}

fn test_radio_content() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    var rid = core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_RADIO, 0 as u32)
    var plan = 0
    ui.begin_frame(1.5)
    ui.begin_build( 200.0 as f32, 120.0 as f32)
    var r1 = ui.radio(&plan, 1, 'One').response()
    check(r1.id == rid && plan == 0 && !r1.changed, 'radio id and initial state')
    check(ui.count_of(core.UI_KIND_RADIO) == 1, 'radio kind count incremented')
    check(ui.elements[2].kind == core.UI_CORE_CONTENT_RADIO && ui.elements[2].radio_on == 0.0 && ui.elements[2].radio_hover == 0.0, 'radio circle content idle values')
    var size = theme.font_size + 2.0
    check(ui.end_build(), 'radio frame 1 build')
    check(ui.layout_and_publish(1.0 as f32), 'radio frame 1 layout')
    check(ui.tree.nodes[2].rect.w == size && ui.tree.nodes[2].rect.h == size, 'radio circle is square of font_size + 2')
    var ph = ui.ctx.pointer_hit(5.0 as f32, 5.0 as f32)
    check(ph.has_widget && ph.widget == rid, 'radio row has a hit rect')
    ui.end_frame()
    ui.ctx.finish_output()

    // Pointer hover fades the radio hover slot.
    ui.ctx.input.has_pointer = true
    ui.ctx.input.pointer_x = 5.0
    ui.ctx.input.pointer_y = 5.0
    ui.begin_frame(1.516)
    ui.begin_build( 200.0 as f32, 120.0 as f32)
    var r2 = ui.radio(&plan, 1, 'One').response()
    check(r2.hovered && !r2.pressed && plan == 0, 'radio hover response')
    check(ui.elements[2].radio_hover > 0.0 && ui.elements[2].radio_hover < 1.0 && ui.elements[2].radio_on == 0.0, 'radio hover starts mid-fade')
    check(ui.end_build(), 'radio hover build')
    check(ui.layout_and_publish(1.0 as f32), 'radio hover layout')
    ui.end_frame()
    ui.ctx.finish_output()
    var fi = 0
    for fi < 12 {
        ui.begin_frame(1.532 + (fi as f64) * 0.016)
        ui.begin_build( 200.0 as f32, 120.0 as f32)
        ui.radio(&plan, 1, 'One').show()
        ui.end_build()
        ui.layout_and_publish(1.0 as f32)
        ui.end_frame()
        ui.ctx.finish_output()
        fi += 1
    }
    check(nearf(ui.elements[2].radio_hover, 1.0), 'radio hover fade settles at 1')

    // Press and release selects; on slot animates from 0 to 1.
    ui.ctx.input.pressed = true
    ui.ctx.input.down = true
    ui.begin_frame(1.532 + 12.0 * 0.016)
    ui.begin_build( 200.0 as f32, 120.0 as f32)
    var r3 = ui.radio(&plan, 1, 'One').response()
    check(r3.pressed && plan == 0 && !r3.changed && ui.elements[2].radio_on == 0.0, 'radio press before selection')
    ui.end_build()
    ui.layout_and_publish(1.0 as f32)
    ui.end_frame()
    ui.ctx.finish_output()
    ui.ctx.input.pressed = false
    ui.ctx.input.released = true
    ui.ctx.input.down = false
    ui.begin_frame(1.532 + 13.0 * 0.016)
    ui.begin_build( 200.0 as f32, 120.0 as f32)
    var r4 = ui.radio(&plan, 1, 'One').response()
    check(plan == 1 && r4.changed && r4.clicked && r4.hovered, 'radio release selects and changes')
    check(ui.elements[2].radio_on > 0.0 && ui.elements[2].radio_on < 1.0, 'radio on slot animates mid-transition')
    check(ui.end_build(), 'radio select build')
    check(ui.layout_and_publish(1.0 as f32), 'radio select layout')
    ui.end_frame()
    ui.ctx.finish_output()
    fi = 0
    var now = 1.532 + 14.0 * 0.016
    for fi < 12 {
        ui.begin_frame(now)
        ui.begin_build( 200.0 as f32, 120.0 as f32)
        var rs = ui.radio(&plan, 1, 'One').response()
        check(!rs.changed, 'a chosen radio stays chosen')
        ui.end_build()
        ui.layout_and_publish(1.0 as f32)
        ui.end_frame()
        ui.ctx.finish_output()
        now = now + 0.016
        fi += 1
    }
    check(nearf(ui.elements[2].radio_on, 1.0), 'radio on animation settles at 1')
    check(nearf(ui.elements[2].radio_hover, 1.0), 'radio hover remains at 1 while pointer stays')

    // The selected radio has a dot in its center.
    var rr = render.renderer_software_new(200.0 as f32, 120.0 as f32, 1.0 as f32, render.color_hex(0xffffff))
    core.paint_ui_to_software(&rr, &ui)
    var circle = ui.tree.nodes[2].rect
    check(rr.pixel_at((circle.x + circle.w / 2.0) as int, (circle.y + circle.h / 2.0) as int) == theme.accent_foreground.argb(), 'the selected radio is painted with its center dot')
    ui.deinit()
}

fn test_rich_text_content() {
    var theme = core.theme_light(true)
    var ui = core.ui_core_new(theme)
    var rid = core.ui_core_with_kind_count(core.id_root(), core.UI_KIND_TEXT, 0 as u32)
    ui.begin_frame(2.0)
    ui.begin_build( 240.0 as f32, 160.0 as f32)
    var shown = ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
        t.text('Hello ').underline()
        t.bold('world')
        t.code(' code')
        t.link('Docs', 'docs')
        t.tag('beta', 'beta-key')
    }).text_size(16.0).text_color(theme.foreground).w(core.sizing_fixed(200.0 as f32)).tabular_nums(true).text_align(core.ALIGN_CENTER).response()
    check(shown.id == rid && ui.count_of(core.UI_KIND_TEXT) == 1, 'rich text consumes one Text kind')
    check(ui.elements[1].kind == core.UI_CORE_CONTENT_RICH, 'rich content kind recorded')
    var rich = ui.rich_of(&ui.elements[1])
    var r0 = rich.runs.start as int
    check(rich.runs.end - rich.runs.start == 5 && rich.links.end - rich.links.start == 2, 'rich paragraph carries five runs and two links')
    check(ui.links[0].id == core.ui_core_with_kind_count(rid, core.UI_KIND_BUTTON, 0 as u32) && ui.links[1].id == core.ui_core_with_kind_count(rid, core.UI_KIND_BUTTON, 1 as u32), 'rich link ids derive from paragraph id')
    check(ui.links[0].run == (r0 + 3) as u32 && ui.links[1].run == (r0 + 4) as u32, 'links name their runs')
    check(ui.focusables.len() == 2, 'links and tags are focusable')
    check(ui.runs[r0 + 1].look.font.weight == font_weight_bold(), 'bold run resolved bold font')
    check(ui.runs[r0 + 2].kind == core.RUN_KIND_CODE && ui.runs[r0 + 2].look.has_background && ui.runs[r0 + 2].look.pad == core.RICH_CODE_PAD, 'code run resolved code look and pad')
    check(ui.runs[r0 + 3].kind == core.RUN_KIND_LINK && ui.runs[r0 + 3].look.underline == 0.0, 'link run resolved link look')
    check(ui.runs[r0 + 4].kind == core.RUN_KIND_TAG && ui.runs[r0 + 4].look.has_background && ui.runs[r0 + 4].look.pad == core.RICH_TAG_PAD, 'tag run resolved tag look and pad')
    check(ui.runs[r0].look.underline == 1.0 && ui.runs[r0].look.font.size == 16.0 && ui.runs[r0].look.font.tabular_nums, 'runs take the paragraph size and tabular digits')
    check(ui.elements[1].text.end - ui.elements[1].text.start == 24 && ui.elements[1].align == core.ALIGN_CENTER && ui.elements[1].wrap, 'rich text range and modifiers')
    check(ui.end_build(), 'rich text frame build')
    check(ui.layout_and_publish(1.0 as f32), 'rich text frame layout')
    check(ui.tree.nodes[1].rect.w == 200.0 && ui.tree.nodes[1].rect.h == 16.0, 'rich text width/height fallback without measure model')
    ui.end_frame()
    ui.ctx.finish_output()
    ui.deinit()
}

fn main() {
    test_frame_text_storage()
    test_build_ids()
    test_scopes_locals()
    test_text_styles()
    test_responses()
    test_widget_declarations()
    test_widget_context_interaction()
    test_layout_publish_and_paint()
    test_text_measurement_layout()
    test_scroll_container()
    test_overlay_layers()
    test_image_content()
    test_animation_transitions()
    test_container_look_animations()
    test_looks_that_change_all_the_time()
    test_radio_content()
    test_rich_text_content()
    println('ui_core tests:', g_pass, 'passed,', g_fail, 'failed')
}
