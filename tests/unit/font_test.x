#!target darwin

import allocator as ac
import libc
import cpui.src.core
import cpui.src.font.{
    FONT_KIND_CUSTOM, FONT_KIND_UI, FONT_PLATFORM_APPLE, FONT_SYSTEM_FIRST_STACK, FONT_SYSTEM_MONO_FAMILY,
    FONT_SYSTEM_UI_FAMILY, FONT_SYSTEM_UI_SLOT, emoji_presentation, font_candidates_apple, font_candidates_file_equal,
    font_candidates_file_in, font_candidates_han_of, font_candidates_han_preferred, font_candidates_load,
    font_catalog_find_file, font_catalog_resolve_spec, font_file_first, font_file_t, font_italic_candidates,
    font_set_default, font_set_t, font_sfnt_face_metrics, font_sfnt_glyph, font_sfnt_open, font_sfnt_postscript_name,
    font_spec_bytes, font_spec_path, font_spec_t, font_stack_monospaced, font_stack_proportional, font_str_ends_with,
    font_str_starts_with, font_system_metrics_from_face, font_system_resolved_glyph_t, font_system_t,
    font_system_weighted_glyph_t, font_weight_prefix, g_font_system_lookups, system_languages, text_utf8_at,
}
import cpui.src.render as r
import cpui.src.testkit as tk

// cpui-render/src/text/font/tests.rs: tests of fallbacks, italics, weights, bold and the fast
// paths, through the nax Fonts (font/font_system.x, font/font_resolve.x) loaded as a window
// loads them (core.native_font_resources_load_set).
//
// Rust names → nax: Fonts::resolve → font_system_t.resolve (a glyph of 0 is `found` false),
// resolve_weighted → resolve_weighted (step before italic), FontKind → (kind, custom index),
// Fonts::face(slot) → slots[slot] with has_face, Loaded::origin's file → slots[slot].opened,
// fallback_slots → fallback_slot_ids, Fonts::system → picks.fonts, SYSTEM_LOOKUPS →
// r.g_font_system_lookups, Fonts::resolved → resolving.resolved.
//
// Left out, for Linux only (fontconfig and its test fonts, DejaVu files):
// a_missing_font_does_not_take_the_place_of_the_next_one, the_cjk_slot_skips_fonts_without_chinese,
// chinese_text_finds_a_font_on_linux, bold_uses_the_bold_file_next_to_the_regular_one,
// the_default_monospace_font_falls_back_in_the_configured_order.

// Kinds as one number: the interface, monospaced and math fonts, then the stacks.
const UI = 0
const MONO = 1
const MATH = 2
// The stack of fonts_with: FontKind::Custom(0).
const STACK = 3

fn custom(int index):int {
    return STACK + index
}

fn kind_of(int kind):int {
    if kind < STACK { return kind }
    return FONT_KIND_CUSTOM
}

fn index_of(int kind):int {
    if kind < STACK { return 0 }
    return kind - STACK
}

fn resolve(ptr<font_system_t> fonts, int kind, bool italic, int c):font_system_resolved_glyph_t {
    return fonts.resolve(kind_of(kind), index_of(kind), italic, c)
}

fn weighted(ptr<font_system_t> fonts, int kind, int step, bool italic, int c):font_system_weighted_glyph_t {
    return fonts.resolve_weighted(kind_of(kind), index_of(kind), step, italic, c)
}

fn primary(ptr<font_system_t> fonts, int kind):u8 {
    return fonts.primary_slot(kind_of(kind), index_of(kind)) as u8
}

fn same(font_system_resolved_glyph_t a, font_system_resolved_glyph_t b):bool {
    return a.slot == b.slot && a.glyph == b.glyph
}

fn contains(vec<u8> slots, u8 slot):bool {
    var i = 0
    for i < slots.len() {
        if slots[i] == slot { return true }
        i += 1
    }
    return false
}

fn specs():vec<font_spec_t> {
    return vec<font_spec_t>.alloc(&ac.heap, font_spec_t{}, 0)
}

fn one(font_spec_t spec):vec<font_spec_t> {
    var out = specs()
    out.push(spec)
    return out
}

fn load(font_set_t fset):font_system_t {
    return core.native_font_resources_load_set('appkit-dynamic', fset).system
}

// Loads `mono`, `ui` and one monospaced stack of `stack` with weights (ui, mono, stack).
fn fonts_with(vec<font_spec_t> mono, vec<font_spec_t> ui, vec<font_spec_t> stack, int ui_weight, int mono_weight, int stack_weight):font_system_t {
    var fset = font_set_default()
    fset.mono = mono
    fset.ui = ui
    // Not the languages of whoever runs the tests, which pick other CJK fonts.
    fset.cjk_language = 'zh-CN'
    fset.weights.ui = ui_weight as u16
    fset.weights.mono = mono_weight as u16
    var own = font_stack_monospaced()
    var i = 0
    for i < stack.len() {
        own.add(stack[i])
        i += 1
    }
    tk.check(fset.add(own.with_weight(stack_weight as u16)) == 0, 'fonts_with: the stack is Custom(0)')
    var fonts = load(fset)
    tk.check(fonts.ok, 'fonts_with: the system has fonts')
    return fonts
}

// Loads the platform defaults.
fn defaults():font_system_t {
    return fonts_with(specs(), specs(), specs(), 400, 400, 400)
}

// The platform fallback slots at the weight of `kind`.
fn fallbacks(ptr<font_system_t> fonts, int kind):vec<u8> {
    var shift = fonts.families[fonts.family_index(kind_of(kind), index_of(kind))].shift
    return fonts.fallback_slot_ids(shift)
}

fn path(string p):font_spec_t {
    return font_spec_path(p)
}

const MONACO = '/System/Library/Fonts/Monaco.ttf'
const MENLO = '/System/Library/Fonts/Menlo.ttc'
const HIRAGINO = '/System/Library/Fonts/Hiragino Sans GB.ttc'
const MISSING = '/nonexistent/font.ttf'

// The file the face of `slot` was opened from; '' without a face.
fn file_of(ptr<font_system_t> fonts, u8 slot):string {
    if !fonts.has_face(slot as int) { return '' }
    return fonts.slots[slot as int].opened.path
}

fn kana_does_not_fall_to_the_korean_font_in_chinese() {
    var fonts = defaults()
    var found = resolve(&fonts, UI, false, 0x3042)
    tk.check(fonts.has_face(found.slot as int), 'kana: a face for kana')
    var file = file_of(&fonts, found.slot)
    tk.check(!font_str_ends_with(file, 'AppleSDGothicNeo.ttc'), tk.cat('kana: not the Korean font: ', file))
}

// Path::exists
fn file_exists(string path):bool { return libc.access(path.to_cstr(), 0 as i32) == 0 }

// With the app in Japanese, Han characters come from a Japanese font, and bold ones from its
// own heavier face.
fn japanese_han_and_its_bold_come_from_a_japanese_font() {
    var fset = font_set_default()
    fset.cjk_language = 'ja-JP'
    var none = vec<font_file_t>.alloc(&ac.heap, font_file_t{}, 0)
    var found = font_candidates_load(FONT_PLATFORM_APPLE, font_candidates_han_of('ja'), 'ja', false, '', none, none)
    var files = found.fallbacks[0].files
    var japanese = ''
    var i = 0
    for i < files.len() && japanese.len() == 0 {
        if file_exists(files[i].path) { japanese = files[i].path }
        i += 1
    }
    if japanese.len() == 0 { return }
    var fonts = load(fset)
    [int; 2] kinds = [UI, MONO]
    [int; 3] chars = [0x76f4, 0x753b, 0x9aa8]
    var k = 0
    for k < 2 {
        var c = 0
        for c < 3 {
            var got = resolve(&fonts, kinds[k], false, chars[c])
            tk.check(fonts.has_face(got.slot as int), 'japanese: the face is there')
            tk.check(file_of(&fonts, got.slot) == japanese, tk.cat('japanese: from the Japanese font, not ', file_of(&fonts, got.slot)))
            tk.check(got.glyph != 0, 'japanese: a glyph')
            // MS Gothic, the last resort on Windows, has no bold of its own.
            if !font_str_ends_with(japanese, 'msgothic.ttc') {
                var bold = weighted(&fonts, kinds[k], 3, false, chars[c])
                tk.check(bold.slot != got.slot && bold.widen == 0, 'japanese: a heavier face')
            }
            c += 1
        }
        k += 1
    }
}

#linkid setenv
fn u_font_setenv(anyptr name, anyptr value, i32 overwrite):i32

// Without a language of the app, the system's settings pick the font for Han characters, not the variables of a terminal,
// which a program that Finder starts does not have.
fn the_languages_of_the_system_pick_the_han_font() {
    var tags = system_languages()
    tk.check(tags.len() > 0, 'languages: the system names some')
    if tags.len() == 0 { return }
    var han = font_candidates_han_preferred(tags, false, '')
    [string; 2] locales = ['ja_JP.UTF-8', 'zh_TW.UTF-8']
    var none = vec<font_file_t>.alloc(&ac.heap, font_file_t{}, 0)
    var i = 0
    for i < 2 {
        u_font_setenv('LANG'.to_cstr() as anyptr, locales[i].to_cstr() as anyptr, 1 as i32)
        var fonts = load(font_set_default())
        var got = resolve(&fonts, UI, false, 0x76f4)
        tk.check(fonts.has_face(got.slot as int) && got.glyph != 0, 'languages: a glyph')
        var opened = fonts.slots[got.slot as int].opened
        var files = font_candidates_apple(han).fallbacks[0].files
        tk.check(font_candidates_file_in(files, opened), tk.cat('languages: the font of the first with Han characters, not ', opened.postscript))
        i += 1
    }
}

fn italics_are_found_next_to_the_regular_face() {
    var fonts = defaults()
    // `SFNSMonoItalic.ttf` beside `SFNSMono.ttf`.
    var sf = font_file_first('/System/Library/Fonts/SFNSMono.ttf')
    var at = font_catalog_find_file(fonts.catalog, sf)
    tk.check(at >= 0, 'italics: SF Mono ships with macOS')
    if at < 0 { return }
    var found = font_italic_candidates(sf, fonts.catalog.entries[at].sfnt, fonts.catalog)
    tk.check(found.len() > 0 && found[0].path == '/System/Library/Fonts/SFNSMonoItalic.ttf', 'italics: SFNSMonoItalic.ttf')

    // `Menlo-Italic` in the same collection.
    var menlo = font_file_first(MENLO)
    at = font_catalog_find_file(fonts.catalog, menlo)
    tk.check(at >= 0, 'italics: Menlo opens')
    if at < 0 { return }
    found = font_italic_candidates(menlo, fonts.catalog.entries[at].sfnt, fonts.catalog)
    tk.check(found.len() > 0 && found[0].has_postscript && found[0].postscript == 'Menlo-Italic', 'italics: Menlo-Italic')
    if found.len() == 0 { return }
    var italic = font_catalog_find_file(fonts.catalog, found[0])
    tk.check(italic >= 0, 'italics: Menlo-Italic opens')
    if italic < 0 { return }
    var name = font_sfnt_postscript_name(fonts.catalog.entries[italic].sfnt)
    tk.check(name.has && name.value == 'Menlo-Italic', 'italics: the face is Menlo-Italic')
}

fn italic_ascii_takes_the_fast_path_without_an_italic() {
    // Monaco has no italic: italic text falls on the upright face through the ASCII table.
    var fonts = fonts_with(one(path(MONACO)), specs(), specs(), 400, 400, 400)
    var regular = resolve(&fonts, MONO, false, 97)
    tk.check(same(resolve(&fonts, MONO, true, 97), regular), 'monaco: italic is the upright')
    tk.check(!fonts.families[FONT_SYSTEM_MONO_FAMILY].has_italic, 'monaco: no italic')
    tk.check(fonts.resolving.resolved.count == 0, 'monaco: nothing resolved past the ASCII table')
}

fn a_monospaced_font_draws_italics_with_its_own_italic() {
    // Menlo has an italic with the same cells.
    var fonts = fonts_with(one(path(MENLO)), specs(), specs(), 400, 400, 400)
    var regular = resolve(&fonts, MONO, false, 97)
    var italic = resolve(&fonts, MONO, true, 97)
    tk.check(italic.slot != regular.slot, 'menlo: its own italic')
    tk.check(fonts.is_italic_slot(italic.slot) && !fonts.is_italic_slot(regular.slot), 'menlo: the italic slot')
    // So does its bold, which is then not slanted again.
    var bold = weighted(&fonts, MONO, 3, true, 97)
    tk.check(fonts.is_italic_slot(bold.slot) && bold.widen == 0, 'menlo: an italic bold')
    // Proportional text has no italic of its own: it is slanted.
    var ui = resolve(&fonts, UI, false, 97)
    tk.check(same(resolve(&fonts, UI, true, 97), ui), 'menlo: interface italic is upright')
}

fn a_stack_uses_its_own_fonts_then_those_it_is_based_on() {
    // An empty stack is the kind it is based on; so is one whose fonts cannot open.
    var fonts = defaults()
    var mono = resolve(&fonts, MONO, false, 97)
    tk.check(same(resolve(&fonts, STACK, false, 97), mono), 'stack: empty is monospaced')
    tk.check(resolve(&fonts, STACK, true, 97).slot == resolve(&fonts, MONO, true, 97).slot, 'stack: empty italic is monospaced')
    var missing = fonts_with(specs(), specs(), one(path(MISSING)), 400, 400, 400)
    tk.check(same(resolve(&missing, STACK, false, 97), mono), 'stack: missing fonts are monospaced')
    // A stack that is not in the set draws as interface text.
    var ui = resolve(&missing, UI, false, 97)
    tk.check(same(resolve(&missing, custom(7), false, 97), ui), 'stack: one not in the set is interface text')
    tk.check(!missing.is_monospaced(FONT_KIND_CUSTOM, 7), 'stack: one not in the set is proportional')

    // A font of its own is primary. Monaco has no italic, so its italic is the upright.
    var own = fonts_with(specs(), specs(), one(path(MONACO)), 400, 400, 400)
    var got = resolve(&own, STACK, false, 97)
    tk.check(got.slot == primary(&own, STACK), 'stack: its font is primary')
    tk.check(got.slot != primary(&own, MONO), 'stack: not the monospaced primary')
    tk.check(got.glyph != 0, 'stack: a glyph')
    tk.check(same(resolve(&own, STACK, true, 97), got), 'stack: italic is upright')
    tk.check(own.is_monospaced(FONT_KIND_CUSTOM, 0), 'stack: monospaced')
    // Characters it lacks come from the fonts after it.
    var cjk = resolve(&own, STACK, false, 0x5b57)
    tk.check(cjk.glyph != 0, 'stack: Chinese found')
    tk.check(cjk.slot != got.slot, 'stack: Chinese from another font')
    tk.check(resolve(&own, MONO, false, 0x5b57).slot == cjk.slot, 'stack: Chinese as monospaced text')

    // A proportional stack continues with the interface fonts.
    var fset = font_set_default()
    var stack = font_stack_proportional()
    stack.add(path(MONACO))
    var body = custom(fset.add(stack))
    var proportional = load(fset)
    tk.check(resolve(&proportional, body, false, 97).slot == primary(&proportional, body), 'proportional: its font is primary')
    tk.check(primary(&proportional, body) != (FONT_SYSTEM_UI_SLOT as u8), 'proportional: not the interface font')
    tk.check(!proportional.is_monospaced(FONT_KIND_CUSTOM, index_of(body)), 'proportional: not monospaced')
    tk.check(same(resolve(&proportional, body, false, 0x5b57), resolve(&proportional, UI, false, 0x5b57)), 'proportional: Chinese as interface text')
}

fn a_separate_stack_weight_uses_its_own_faces() {
    // The stack gets its own primary and fallbacks; CJK comes from its copy.
    var fonts = fonts_with(specs(), specs(), specs(), 400, 400, 300)
    var shared = fallbacks(&fonts, MONO)
    var own = fallbacks(&fonts, STACK)
    tk.check(primary(&fonts, STACK) != primary(&fonts, MONO), 'stack weight: its own primary')
    tk.check(own.len() == shared.len(), 'stack weight: as many fallbacks')
    var cjk = resolve(&fonts, STACK, false, 0x4e2d)
    tk.check(!contains(shared, cjk.slot), 'stack weight: Chinese from its copy')
    // Color emoji have no weight and share one slot.
    tk.check(contains(own, fonts.emoji), 'stack weight: the emoji slot is shared')
    tk.check(resolve(&fonts, STACK, false, 0x1f600).slot == resolve(&fonts, MONO, false, 0x1f600).slot, 'stack weight: one emoji slot')

    // At the weight of the kind it is based on, the stack shares its fonts.
    var plain = defaults()
    tk.check(primary(&plain, STACK) == primary(&plain, MONO), 'stack weight: shared at the same weight')
    tk.check(plain.fallback_sets.len() == 1, 'stack weight: one fallback set')
}

fn a_separate_monospaced_weight_uses_its_own_fallback_faces() {
    // Monospaced CJK comes from its own copy; interface text keeps the original.
    var fonts = fonts_with(specs(), specs(), specs(), 400, 600, 600)
    var ui_set = fallbacks(&fonts, UI)
    var mono_set = fallbacks(&fonts, MONO)
    tk.check(mono_set.len() == ui_set.len(), 'mono weight: as many fallbacks')
    var mono = resolve(&fonts, MONO, false, 0x4e2d).slot
    var ui = resolve(&fonts, UI, false, 0x4e2d).slot
    // From the fallbacks, or from the interface chain where fontconfig lists a CJK font.
    var ui_chain = fonts.families[FONT_SYSTEM_UI_FAMILY].chain
    tk.check(!contains(ui_set, mono) && !contains(ui_chain, mono), 'mono weight: Chinese from its copy')
    tk.check(contains(ui_set, ui) || contains(ui_chain, ui), 'mono weight: interface Chinese from the original')
    // Color emoji still share one slot.
    tk.check(contains(mono_set, fonts.emoji), 'mono weight: the emoji slot is shared')
    // A stack at the monospaced weight shares its fonts.
    tk.check(primary(&fonts, STACK) == primary(&fonts, MONO), 'mono weight: the stack shares the primary')
    tk.check(resolve(&fonts, STACK, false, 0x4e2d).slot == mono, 'mono weight: the stack shares Chinese')

    // At the interface weight nothing is copied.
    var same_weight = fonts_with(specs(), specs(), specs(), 500, 500, 500)
    tk.check(same_weight.fallback_sets.len() == 1, 'mono weight: one fallback set')
    var other = 0
    var i = 0
    for i < same_weight.placed.len() {
        if same_weight.placed[i].shift != 100 { other += 1 }
        i += 1
    }
    tk.check(other == 0, 'mono weight: every font at the one weight')
}

fn italic_text_falls_back_to_the_regular_face() {
    var fonts = defaults()
    // The italic with one, the upright without; either draws.
    var got = resolve(&fonts, MONO, true, 97)
    tk.check(fonts.is_italic_slot(got.slot) || got.slot == primary(&fonts, MONO), 'italic: the italic or the upright')
    tk.check(got.glyph != 0, 'italic: a glyph')
    // Characters the italic lacks fall back as upright ones do; nothing to compare on systems
    // without Chinese fonts.
    var regular = resolve(&fonts, MONO, false, 0x4e2d)
    if regular.glyph != 0 {
        tk.check(same(resolve(&fonts, MONO, true, 0x4e2d), regular), 'italic: Chinese falls back upright')
    }
}

// A version 1 OS/2 table lacks x-height and cap height, so they are measured from outlines.
fn fonts_without_stated_heights_measure_their_letters() {
    var fonts = defaults()
    var slot = primary(&fonts, MONO) as int
    tk.check(fonts.has_face(slot), 'heights: the monospaced face')
    if !fonts.has_face(slot) { return }
    var face = fonts.slots[slot].sfnt
    var stated = font_system_metrics_from_face(font_sfnt_face_metrics(face), 100.0)

    // A copy of the font with the OS/2 version set to 1.
    tk.check(face.os2_off > 0, 'heights: the font has an OS/2 table')
    var data = vec<u8>.alloc(&ac.heap, 0 as u8, face.len)
    var i = 0
    for i < face.len {
        data[i] = *((face.data as int + i) as anyptr as ptr<u8>)
        i += 1
    }
    data[face.os2_off] = 0 as u8
    data[face.os2_off + 1] = 1 as u8
    var index = fonts.catalog.entries[fonts.slots[slot].origin - 1].index
    var old = font_sfnt_open(&data[0] as anyptr, data.len(), index as u32)
    tk.check(old.ok, 'heights: the copy has the font')
    tk.check(!old.has_x_height || old.x_height == 0, 'heights: no stated x-height')

    var measured = font_system_metrics_from_face(font_sfnt_face_metrics(old), 100.0)
    // Outlines include overshoot, a few percent off the declared values.
    tk.check(tk.within(measured.x_height, stated.x_height, 3.999), 'heights: x-height measured')
    tk.check(tk.within(measured.cap_height, stated.cap_height, 3.999), 'heights: cap height measured')
    tk.check(measured.x_height > 30.0 && measured.cap_height > measured.x_height, 'heights: plausible')
}

// Later listed fonts precede the interface and platform fallbacks, unopenable ones are skipped,
// and a stack shares the monospaced list while interface text does not use it.
fn font_lists_fall_back_in_order() {
    var mono = specs()
    mono.push(path(MONACO))
    mono.push(path(MISSING))
    mono.push(path(HIRAGINO))
    var fonts = fonts_with(mono, specs(), specs(), 400, 400, 400)
    var first = primary(&fonts, MONO)
    tk.check(resolve(&fonts, MONO, false, 97).slot == first, 'lists: Monaco is primary')
    var got = resolve(&fonts, MONO, false, 0x4e2d)
    tk.check(got.glyph != 0, 'lists: Chinese found')
    // The listed font, which comes before the platform fallbacks in the chain.
    var chain = fonts.families[FONT_SYSTEM_MONO_FAMILY].chain
    tk.check(chain.len() >= 2 && chain[0] == first && chain[1] == got.slot, 'lists: the chain starts with the listed fonts')
    tk.check(!contains(fallbacks(&fonts, MONO), got.slot), 'lists: not a platform fallback')
    tk.check(resolve(&fonts, MONO, true, 0x4e2d).slot == got.slot, 'lists: italic Chinese too')
    tk.check(resolve(&fonts, STACK, false, 0x4e2d).slot == got.slot, 'lists: the stack shares the list')
    tk.check(resolve(&fonts, UI, false, 0x4e2d).slot != got.slot, 'lists: interface text does not use it')

    // The first font that opens becomes primary.
    var rest = specs()
    rest.push(path(MISSING))
    rest.push(path(HIRAGINO))
    var later = fonts_with(rest, specs(), specs(), 400, 400, 400)
    tk.check(resolve(&later, MONO, false, 0x4e2d).slot == primary(&later, MONO), 'lists: the first that opens is primary')
}

// The file of `slot` when a chain placed it; '' for others (the platform fallbacks).
fn placed_file(ptr<font_system_t> fonts, u8 slot):string {
    var i = 0
    for i < fonts.placed.len() {
        if fonts.placed[i].slot == slot { return fonts.placed[i].file.path }
        i += 1
    }
    return ''
}

// Configured monospaced and interface fonts are each other's fallbacks only as a last resort.
fn a_configured_font_stays_in_its_own_area() {
    var builtin = defaults()
    var ui = resolve(&builtin, UI, false, 0x4e2d)
    tk.check(contains(fallbacks(&builtin, UI), ui.slot), 'area: interface Chinese from the fallbacks')

    var fonts = fonts_with(one(path(HIRAGINO)), specs(), specs(), 400, 400, 400)
    var first = primary(&fonts, MONO)
    tk.check(resolve(&fonts, MONO, false, 0x4e2d).slot == first, 'area: monospaced Chinese from it')
    tk.check(resolve(&fonts, STACK, false, 0x4e2d).slot == first, 'area: the stack too')
    [int; 2] kinds = [UI, MATH]
    var k = 0
    for k < 2 {
        var slot = resolve(&fonts, kinds[k], false, 0x4e2d).slot
        tk.check(placed_file(&fonts, slot) == '', tk.cat('area: not the configured font in kind ', tk.itoa(kinds[k])))
        tk.check(contains(fallbacks(&fonts, kinds[k]), slot), tk.cat('area: a fallback in kind ', tk.itoa(kinds[k])))
        k += 1
    }

    var ui_fonts = fonts_with(specs(), one(path(HIRAGINO)), specs(), 400, 400, 400)
    tk.check(resolve(&ui_fonts, UI, false, 0x4e2d).slot == (FONT_SYSTEM_UI_SLOT as u8), 'area: interface Chinese from it')
    [int; 2] others = [MONO, STACK]
    k = 0
    for k < 2 {
        var slot = resolve(&ui_fonts, others[k], false, 0x4e2d).slot
        tk.check(contains(fallbacks(&ui_fonts, others[k]), slot), tk.cat('area: a fallback in kind ', tk.itoa(others[k])))
        k += 1
    }

    // Nor at a separate stack weight: it comes only after everything else.
    var light = fonts_with(specs(), one(path(HIRAGINO)), specs(), 400, 400, 300)
    var ui_file = placed_file(&light, FONT_SYSTEM_UI_SLOT as u8)
    var chain = light.families[FONT_SYSTEM_FIRST_STACK].chain
    tk.check(chain.len() > 0 && placed_file(&light, chain[chain.len() - 1]) == ui_file, 'area: the interface font last')
    var i = 0
    for i + 1 < chain.len() {
        tk.check(placed_file(&light, chain[i]) != ui_file, 'area: and only last')
        i += 1
    }
}

fn emoji_use_the_color_font_before_symbol_fonts() {
    var fonts = defaults()
    var emoji = fonts.emoji
    tk.check(contains(fallbacks(&fonts, UI), emoji), 'emoji: a fallback')
    fonts.ensure_loaded(emoji as int)
    // Nothing to compare without a color emoji font.
    if !fonts.has_face(emoji as int) { return }
    var face = fonts.slots[emoji as int].sfnt
    [int; 8] chars = [0x1f600, 0x2b50, 0x2705, 0x274c, 0x26a1, 0x2615, 0x2714, 97]
    [int; 3] kinds = [MONO, UI, STACK]
    var i = 0
    for i < 8 {
        var c = chars[i]
        var glyph = font_sfnt_glyph(face, c)
        if glyph != 0 {
            var k = 0
            for k < 3 {
                var found = resolve(&fonts, kinds[k], false, c)
                if emoji_presentation(c) {
                    // The color font wins over earlier fonts that also have the character.
                    tk.check(found.slot == emoji && found.glyph == glyph, tk.cat('emoji: the color font for ', tk.itoa(c)))
                } else if c == 97 {
                    tk.check(found.slot != emoji, 'emoji: not for text')
                }
                k += 1
            }
        }
        i += 1
    }
}

// ---- Generated fonts (text/test_font.rs emoji_font) ----

fn be16(ptr<vec<u8>> out, int v) {
    out.push(((v >> 8) & 255) as u8)
    out.push((v & 255) as u8)
}

fn be32(ptr<vec<u8>> out, int v) {
    be16(out, (v >> 16) & 0xffff)
    be16(out, v & 0xffff)
}

fn zeros(ptr<vec<u8>> out, int n) {
    var i = 0
    for i < n {
        out.push(0 as u8)
        i += 1
    }
}

fn utf16_name(ptr<vec<u8>> records, ptr<vec<u8>> storage, int id, string s) {
    be16(records, 3)
    be16(records, 1)
    be16(records, 0x0409)
    be16(records, id)
    be16(records, s.len() * 2)
    be16(records, storage.len())
    var j = 0
    for j < s.len() {
        storage.push(0 as u8)
        storage.push(s[j])
        j += 1
    }
}

type table_t = struct {
    string tag
    vec<u8> data
}

// A font mapping each of `chars` (ascending) to a blank glyph 500 units wide, with an empty
// `COLR` table when `colored`: what tells a color emoji font from a text font.
fn emoji_font(string family, vec<int> chars, bool colored):vec<u8> {
    var count = chars.len() + 1
    var tables = vec<table_t>.alloc(&ac.heap, table_t{}, 0)
    if colored {
        // Version 0 without base glyphs or layers.
        var colr = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
        be16(&colr, 0)
        be16(&colr, 0)
        be32(&colr, 14)
        be32(&colr, 14)
        be16(&colr, 0)
        tables.push(table_t{tag: 'COLR', data: colr})
    }
    var os2 = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    be16(&os2, 4)
    be16(&os2, 500)
    be16(&os2, 400)
    be16(&os2, 5)
    zeros(&os2, 22)
    zeros(&os2, 10)
    zeros(&os2, 16)
    os2.push(67)
    os2.push(80)
    os2.push(85)
    os2.push(73)
    be16(&os2, 0x40)
    be16(&os2, 0xffff)
    be16(&os2, 0)
    be16(&os2, 800)
    be16(&os2, 0xff38)
    be16(&os2, 0)
    be16(&os2, 800)
    be16(&os2, 200)
    be32(&os2, 1)
    be32(&os2, 0)
    be16(&os2, 500)
    be16(&os2, 700)
    be16(&os2, 0)
    be16(&os2, 32)
    be16(&os2, 1)
    tables.push(table_t{tag: 'OS/2', data: os2})
    var cmap = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    be16(&cmap, 0)
    be16(&cmap, 1)
    be16(&cmap, 3)
    be16(&cmap, 10)
    be32(&cmap, 12)
    be16(&cmap, 12)
    be16(&cmap, 0)
    be32(&cmap, 16 + 12 * chars.len())
    be32(&cmap, 0)
    be32(&cmap, chars.len())
    var i = 0
    for i < chars.len() {
        be32(&cmap, chars[i])
        be32(&cmap, chars[i])
        be32(&cmap, i + 1)
        i += 1
    }
    tables.push(table_t{tag: 'cmap', data: cmap})
    tables.push(table_t{tag: 'glyf', data: vec<u8>.alloc(&ac.heap, 0 as u8, 0)})
    var head = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    be32(&head, 0x00010000)
    be32(&head, 0x00010000)
    be32(&head, 0)
    be32(&head, 0x5f0f3cf5)
    be16(&head, 3)
    be16(&head, 1000)
    zeros(&head, 16)
    be16(&head, 0)
    be16(&head, 0)
    be16(&head, 1000)
    be16(&head, 1000)
    be16(&head, 0)
    be16(&head, 8)
    be16(&head, 2)
    be16(&head, 0)
    be16(&head, 0)
    tables.push(table_t{tag: 'head', data: head})
    var hhea = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    be32(&hhea, 0x00010000)
    be16(&hhea, 800)
    be16(&hhea, 0xff38)
    be16(&hhea, 0)
    be16(&hhea, 500)
    be16(&hhea, 0)
    be16(&hhea, 0)
    be16(&hhea, 500)
    be16(&hhea, 1)
    be16(&hhea, 0)
    be16(&hhea, 0)
    zeros(&hhea, 8)
    be16(&hhea, 0)
    be16(&hhea, count)
    tables.push(table_t{tag: 'hhea', data: hhea})
    var hmtx = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    i = 0
    for i < count {
        be16(&hmtx, 500)
        be16(&hmtx, 0)
        i += 1
    }
    tables.push(table_t{tag: 'hmtx', data: hmtx})
    var loca = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    i = 0
    for i <= count {
        be16(&loca, 0)
        i += 1
    }
    tables.push(table_t{tag: 'loca', data: loca})
    var maxp = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    be32(&maxp, 0x00010000)
    be16(&maxp, count)
    zeros(&maxp, 26)
    tables.push(table_t{tag: 'maxp', data: maxp})
    var records = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var storage = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    utf16_name(&records, &storage, 1, family)
    utf16_name(&records, &storage, 2, 'Regular')
    utf16_name(&records, &storage, 4, tk.cat(family, ' Regular'))
    utf16_name(&records, &storage, 6, tk.cat(family, '-Regular'))
    utf16_name(&records, &storage, 16, family)
    utf16_name(&records, &storage, 17, 'Regular')
    var name = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    be16(&name, 0)
    be16(&name, 6)
    be16(&name, 6 + 12 * 6)
    i = 0
    for i < records.len() {
        name.push(records[i])
        i += 1
    }
    i = 0
    for i < storage.len() {
        name.push(storage[i])
        i += 1
    }
    tables.push(table_t{tag: 'name', data: name})
    var post = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    be32(&post, 0x00030000)
    zeros(&post, 28)
    tables.push(table_t{tag: 'post', data: post})

    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    be32(&out, 0x00010000)
    be16(&out, tables.len())
    var power = 1
    var log = 0
    for power * 2 <= tables.len() {
        power = power * 2
        log += 1
    }
    be16(&out, power * 16)
    be16(&out, log)
    be16(&out, tables.len() * 16 - power * 16)
    var offset = 12 + 16 * tables.len()
    var body = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    i = 0
    for i < tables.len() {
        var tag = tables[i].tag
        var j = 0
        for j < 4 {
            out.push(tag[j])
            j += 1
        }
        be32(&out, 0)
        be32(&out, offset)
        be32(&out, tables[i].data.len())
        j = 0
        for j < tables[i].data.len() {
            body.push(tables[i].data[j])
            j += 1
        }
        var pad = (4 - (tables[i].data.len() % 4)) % 4
        zeros(&body, pad)
        offset += tables[i].data.len() + pad
        i += 1
    }
    i = 0
    for i < body.len() {
        out.push(body[i])
        i += 1
    }
    return out
}

fn chars2(int a, int b):vec<int> {
    var out = vec<int>.alloc(&ac.heap, 0, 0)
    out.push(a)
    out.push(b)
    return out
}

fn chars3(int a, int b, int c):vec<int> {
    var out = chars2(a, b)
    out.push(c)
    return out
}

// A generated font as a configured one. Kept: configured fonts live as long as the program.
fn generated(vec<u8> bytes):font_spec_t {
    return font_spec_bytes(&bytes[0] as anyptr, bytes.len())
}

// The file of the configured color emoji font; false when no configured font is one.
fn configured_emoji(ptr<font_system_t> fonts):(bool, font_file_t) {
    if !fonts.has_configured_emoji { return (false, font_file_t{}) }
    var slot = fonts.configured_emoji as int
    fonts.ensure_loaded(slot)
    if !fonts.has_face(slot) { return (false, font_file_t{}) }
    return (true, fonts.slots[slot].opened)
}

// Wherever it is configured, a color emoji font draws the emoji it has in every kind, ahead of
// the platform's emoji font, and leaves the rest to the fonts that drew them before.
fn a_configured_color_emoji_font_draws_its_emoji_in_every_kind() {
    var font = generated(emoji_font('CpuiEmoji', chars3(97, 0x2b50, 0x1f600), true))
    var k = 0
    for k < 3 {
        var ui = specs()
        var mono = specs()
        var stack = specs()
        if k == 0 { ui.push(font) }
        if k == 1 { mono.push(font) }
        if k == 2 { stack.push(font) }
        var fonts = fonts_with(mono, ui, stack, 400, 500, 600)
        var file = font_catalog_resolve_spec(fonts.catalog, font, FONT_PLATFORM_APPLE)
        var found = configured_emoji(&fonts)
        tk.check(found[0] && font_candidates_file_equal(found[1], file), tk.cat('configured emoji: taken, case ', tk.itoa(k)))
        var slot = fonts.configured_emoji
        tk.check(fonts.is_emoji_slot(slot) && fonts.is_emoji_slot(fonts.emoji), 'configured emoji: both are emoji slots')
        var face = fonts.emoji_face('😀')
        tk.check(face[0] && face[1] == slot, 'configured emoji: draws the smiley')
        [int; 3] kinds = [UI, MONO, STACK]
        var j = 0
        for j < 3 {
            [int; 2] own = [0x2b50, 0x1f600]
            var i = 0
            for i < 2 {
                tk.check(resolve(&fonts, kinds[j], false, own[i]).slot == slot, tk.cat('configured emoji: its emoji in kind ', tk.itoa(kinds[j])))
                // Color emoji have no weight.
                tk.check(weighted(&fonts, kinds[j], 3, false, own[i]).slot == slot, 'configured emoji: no weight')
                i += 1
            }
            // An emoji it lacks, and text, come from the fonts that have them.
            [int; 2] others = [0x2705, 97]
            i = 0
            for i < 2 {
                tk.check(resolve(&fonts, kinds[j], false, others[i]).slot != slot, tk.cat('configured emoji: not for ', tk.itoa(others[i])))
                i += 1
            }
            j += 1
        }
        var lacking = fonts.emoji_face('✅')
        tk.check(!(lacking[0] && lacking[1] == slot), 'configured emoji: not for an emoji it lacks')
        k += 1
    }
}

// The first color emoji font is taken, reading the interface fonts, the monospaced ones, then
// the stacks; one of flags alone counts.
fn the_first_configured_color_emoji_font_is_taken() {
    var text = generated(emoji_font('CpuiText', chars2(97, 0x1f600), false))
    var flags = generated(emoji_font('CpuiFlags', chars2(0x1f1e6, 0x1f1e8), true))
    var emoji = generated(emoji_font('CpuiLater', chars2(0x1f600, 0x1f601), true))
    var fonts = fonts_with(one(flags), one(text), one(emoji), 400, 400, 400)
    var file = font_catalog_resolve_spec(fonts.catalog, flags, FONT_PLATFORM_APPLE)
    var found = configured_emoji(&fonts)
    tk.check(found[0] && font_candidates_file_equal(found[1], file), 'first emoji: the flags font')
    var slot = fonts.configured_emoji
    tk.check(resolve(&fonts, UI, false, 0x1f1e8).slot == slot, 'first emoji: draws its flags')
    // What the flags font lacks is not looked for in a later color font.
    tk.check(resolve(&fonts, UI, false, 0x1f600).slot != slot, 'first emoji: not what it lacks')
}

// A text font is no emoji font, whether it has a glyph for an emoji or color glyphs for text.
fn configured_text_fonts_are_not_emoji_fonts() {
    var plain_defaults = defaults()
    tk.check(!plain_defaults.has_configured_emoji, 'text fonts: none configured')
    var missing = fonts_with(one(path(MISSING)), one(path(MISSING)), one(path(MISSING)), 400, 400, 400)
    tk.check(!missing.has_configured_emoji, 'text fonts: none that opens')
    var plain = generated(emoji_font('CpuiPlain', chars2(97, 0x1f600), false))
    var colored = generated(emoji_font('CpuiColored', chars2(97, 0x2b50), true))
    var fonts = fonts_with(one(plain), one(colored), specs(), 400, 400, 400)
    tk.check(!configured_emoji(&fonts)[0], 'text fonts: no emoji font')
    tk.check(fonts.has_configured_emoji, 'text fonts: the slot is there')
    var slot = fonts.configured_emoji
    [int; 2] chars = [0x2b50, 0x1f600]
    var i = 0
    for i < 2 {
        tk.check(resolve(&fonts, UI, false, chars[i]).slot != slot, 'text fonts: not drawn by it')
        i += 1
    }
    var platform = fonts.emoji
    var face = fonts.emoji_face('😀')
    tk.check(!face[0] || face[1] == platform, 'text fonts: the platform emoji font')
}

fn a_family_uses_the_ui_font_when_none_of_its_own_opens() {
    // As monospaced and math text do on a system without such fonts.
    var fonts = defaults()
    var missing = vec<font_file_t>.alloc(&ac.heap, font_file_t{}, 0)
    missing.push(font_file_first(MISSING))
    var none = vec<font_file_t>.alloc(&ac.heap, font_file_t{}, 0)
    fonts.add_family_catalog(missing, none, none, 0 as i16, true, fonts.catalog)
    var kind = custom(fonts.families.len() - 1 - FONT_SYSTEM_FIRST_STACK)
    var ui_slot = FONT_SYSTEM_UI_SLOT as u8
    tk.check(resolve(&fonts, kind, false, 97).slot == ui_slot, 'no font: the interface font')
    // Italic takes the interface font's own italic where it has one.
    var italic = resolve(&fonts, kind, true, 97).slot
    var own = false
    var i = 0
    for i < fonts.italics.len() {
        if fonts.italics[i].italic == italic && fonts.italics[i].upright == ui_slot { own = true }
        i += 1
    }
    tk.check(italic == ui_slot || own, 'no font: italic is the interface font or its italic')
    // The primary face is the interface font's (Rust compares the faces by address).
    tk.check(primary(&fonts, kind) == ui_slot && fonts.has_face(ui_slot as int), 'no font: the primary is the interface font')
    tk.check(same(resolve(&fonts, kind, false, 97), resolve(&fonts, UI, false, 97)), 'no font: as interface text')
}

fn sibling_files_share_the_name_up_to_the_first_hyphen() {
    tk.check(font_weight_prefix('JetBrainsMono-Regular.ttf') == 'jetbrainsmono-', 'prefix: up to the hyphen')
    // A longer family name in the same directory is not a sibling.
    tk.check(!font_str_starts_with('notosansmono-bold.ttf', font_weight_prefix('NotoSans-Regular.ttf')), 'prefix: a longer family')
    // Without `-`, three characters: weights of a family often share only the start.
    tk.check(font_weight_prefix('segoeui.ttf') == 'seg', 'prefix: three characters')
    tk.check(font_str_starts_with('seguisb.ttf', font_weight_prefix('segoeui.ttf')), 'prefix: segoe')
    tk.check(font_str_starts_with('msyhbd.ttc', font_weight_prefix('msyh.ttc')), 'prefix: yahei')
    tk.check(font_str_starts_with('dejavusansmono-bold.ttf', font_weight_prefix('DejaVuSansMono.ttf')), 'prefix: dejavu')
    tk.check(font_weight_prefix('ab') == '', 'prefix: too short')
}

// Bold takes a derived slot when the font has a weight axis, a heavier sibling or a heavier
// system instance; otherwise it keeps the slot and widens strokes.
fn bold_uses_the_weight_the_font_provides() {
    var fonts = defaults()
    // Interface Latin comes from SF (axis), Chinese from PingFang (instances up to Semibold 600).
    [int; 2] chars = [65, 0x4e2d]
    [f32; 2] gains = [300.0, 200.0]
    var i = 0
    for i < 2 {
        var regular = resolve(&fonts, UI, false, chars[i]).slot
        var bold = weighted(&fonts, UI, 3, false, chars[i])
        tk.check(bold.widen == 0, tk.cat('bold: not widened ', tk.itoa(chars[i])))
        tk.check(bold.slot != regular, tk.cat('bold: another slot ', tk.itoa(chars[i])))
        tk.check(bold.glyph != 0, 'bold: a glyph')
        tk.check(fonts.is_derived_slot(bold.slot), 'bold: a derived slot')
        tk.check(fonts.slots[bold.slot as int].gained == gains[i], tk.cat('bold: the weight gained for ', tk.itoa(chars[i])))
        i += 1
    }
    var regular = resolve(&fonts, STACK, false, 65).slot
    var bold = weighted(&fonts, STACK, 3, false, 65)
    tk.check(bold.widen == 0, 'bold stack: not widened')
    tk.check(bold.slot != regular, 'bold stack: another slot')
    // A derived bold is its own end: it derives nothing more.
    var count = fonts.slots.len()
    tk.check(fonts.weighted(bold.slot, 3) == -1, 'bold: no bolder bold')
    tk.check(fonts.slots.len() == count, 'bold: no slot added')

    // Monaco has no siblings: bold keeps the slot, even below regular weight.
    [int; 2] weights = [400, 300]
    i = 0
    for i < 2 {
        var monaco = fonts_with(one(path(MONACO)), specs(), specs(), 400, weights[i], weights[i])
        var got = resolve(&monaco, MONO, false, 65)
        var heavy = weighted(&monaco, MONO, 3, false, 65)
        tk.check(heavy.slot == got.slot && heavy.glyph == got.glyph && heavy.widen == 3, tk.cat('bold monaco: widened at ', tk.itoa(weights[i])))
        i += 1
    }
}

// Color emoji keep their slot and are never widened.
fn bold_emoji_keep_their_glyph() {
    var fonts = defaults()
    var emoji = resolve(&fonts, UI, false, 0x1f600)
    if emoji.glyph != 0 {
        var bold = weighted(&fonts, UI, 3, false, 0x1f600)
        tk.check(bold.slot == emoji.slot && bold.glyph == emoji.glyph && bold.widen == 0, 'bold emoji: kept')
    }
}

// `PingFang` has no axis to follow: the weight setting takes a named instance.
fn system_outlined_fonts_follow_the_weight_with_named_instances() {
    var fonts = fonts_with(specs(), specs(), specs(), 600, 600, 600)
    var slot = resolve(&fonts, UI, false, 0x4e2d).slot as int
    tk.check(fonts.has_face(slot), 'named instance: a face')
    if !fonts.has_face(slot) || fonts.slots[slot].system == null { return }
    tk.check(fonts.slots[slot].gained == 200.0 && fonts.slots[slot].embolden == 0.0, 'named instance: semibold, not widened')
}

// Configured fonts that are all missing fall back to the defaults without an error.
fn missing_configured_fonts_are_no_error() {
    var fset = font_set_default()
    fset.ui.push(path(MISSING))
    fset.mono.push(path(MISSING))
    var terminal_stack = font_stack_monospaced()
    terminal_stack.add(path(MISSING))
    var terminal = custom(fset.add(terminal_stack))
    var body_stack = font_stack_proportional()
    body_stack.add(path(MISSING))
    var body = custom(fset.add(body_stack))
    var fonts = load(fset)
    tk.check(fonts.ok, 'missing: the defaults load')
    [int; 4] kinds = [UI, MONO, terminal, body]
    var i = 0
    for i < 4 {
        tk.check(resolve(&fonts, kinds[i], false, 97).glyph != 0, tk.cat('missing: a glyph in kind ', tk.itoa(kinds[i])))
        i += 1
    }
}

// A character only the other kind's configured font has still shows: that font comes after
// the platform's, which a browser lacks altogether.
//
// Rust configures its built-in Inter and Geist Mono; cpui-x ships no fonts, so two generated
// text fonts stand in for them.
fn a_configured_font_is_the_other_kinds_last_resort() {
    var letters = vec<int>.alloc(&ac.heap, 0, 0)
    var c = 32
    for c < 127 {
        letters.push(c)
        c += 1
    }
    var fset = font_set_default()
    fset.ui.push(generated(emoji_font('CpuiInter', letters, false)))
    fset.mono.push(generated(emoji_font('CpuiGeistMono', letters, false)))
    var fonts = load(fset)
    tk.check(fonts.ok, 'last resort: the fonts are built in')
    var chain = fonts.families[FONT_SYSTEM_MONO_FAMILY].chain
    tk.check(chain.len() > 0 && chain[0] == primary(&fonts, MONO), 'last resort: the monospaced font first')
    tk.check(chain.len() > 0 && chain[chain.len() - 1] == primary(&fonts, UI), 'last resort: the interface font last')
}

// Scripts outside the fixed fallback fonts come from whichever installed font the system
// names for them, at both kinds; a character nothing has stays the missing glyph.
fn the_system_names_a_font_for_scripts_the_fallbacks_lack() {
    [string; 22] names = ['Thai', 'Thai mark', 'Lao', 'Mongolian', 'Syriac', 'Thaana', 'Armenian', 'Devanagari', 'Bengali', 'Gurmukhi', 'Gujarati', 'Oriya', 'Tamil', 'Telugu', 'Kannada', 'Malayalam', 'Sinhala', 'Khmer', 'Myanmar', 'Tibetan', 'Ethiopic', 'Cherokee']
    [int; 22] samples = [0x0e01, 0x0e35, 0x0eaa, 0x182e, 0x0710, 0x078b, 0x0561, 0x0915, 0x0995, 0x0a15, 0x0a95, 0x0b15, 0x0b95, 0x0c15, 0x0c95, 0x0d15, 0x0d9a, 0x1780, 0x1000, 0x0f40, 0x12a0, 0x13a0]
    var fonts = defaults()
    [int; 2] kinds = [UI, MONO]
    var k = 0
    for k < 2 {
        var i = 0
        for i < 22 {
            if resolve(&fonts, kinds[k], false, samples[i]).glyph == 0 {
                tk.fail(tk.cat('system fallback: blank in kind ', tk.itoa(kinds[k])), names[i])
            } else {
                tk.check(true, names[i])
            }
            i += 1
        }
        k += 1
    }
    // Bold keeps the font found, widened or at its own weight.
    var bold = weighted(&fonts, UI, 3, false, 0x0e01)
    tk.check(bold.glyph != 0 && fonts.has_face(bold.slot as int), 'system fallback: bold Thai')
}

// Thai takes the system's font, whose own tables place its marks, `morx` alone included.
fn thai_marks_are_placed_by_the_font() {
    var fonts = defaults()
    // A tone mark over a vowel over a consonant.
    var text = 'ที่'
    var layout = r.text_system_layout_ref(&fonts, FONT_KIND_UI, 0, 40.0, text)
    var plain = vec<font_system_resolved_glyph_t>.alloc(&ac.heap, font_system_resolved_glyph_t{}, 0)
    var i = 0
    for i < text.len() {
        var cp = text_utf8_at(text, i)
        plain.push(resolve(&fonts, UI, false, cp[0]))
        i = cp[1]
    }
    var glyphs = layout.line.glyphs
    var one_font = glyphs.len() > 0
    i = 0
    for i < glyphs.len() {
        if glyphs[i].slot != plain[0].slot { one_font = false }
        i += 1
    }
    tk.check(one_font, 'thai: every glyph from the font of the consonant')
    // Composed or substituted: not the glyphs each character maps to.
    var mapped = glyphs.len() == plain.len()
    i = 0
    for mapped && i < glyphs.len() {
        if glyphs[i].slot != plain[i].slot || glyphs[i].id != plain[i].glyph { mapped = false }
        i += 1
    }
    tk.check(!mapped, 'thai: shaped by the font')
    tk.check(layout.line.clusters.len() == 1, 'thai: one cluster')
}

fn a_font_already_open_serves_a_character_before_the_system_is_asked() {
    var fonts = defaults()
    // The interface font stands in for a fallback the system opened for an earlier character.
    var placed = fonts.placed[0]
    fonts.picks.fonts.push(placed)
    tk.check(fonts.has_face(placed.slot as int), 'open: opened')
    var glyph = font_sfnt_glyph(fonts.slots[placed.slot as int].sfnt, 65)
    tk.check(glyph != 0, 'open: the face has A')
    var asked = g_font_system_lookups
    var got = fonts.system_font_for(placed.shift, 65)
    tk.check(got.found && got.slot == placed.slot && got.glyph == glyph, 'open: served by the open face')
    tk.check(g_font_system_lookups == asked, 'open: no lookup for a face already open')
}

fn main() {
    kana_does_not_fall_to_the_korean_font_in_chinese()
    japanese_han_and_its_bold_come_from_a_japanese_font()
    the_languages_of_the_system_pick_the_han_font()
    italics_are_found_next_to_the_regular_face()
    italic_ascii_takes_the_fast_path_without_an_italic()
    a_monospaced_font_draws_italics_with_its_own_italic()
    a_stack_uses_its_own_fonts_then_those_it_is_based_on()
    a_separate_stack_weight_uses_its_own_faces()
    a_separate_monospaced_weight_uses_its_own_fallback_faces()
    italic_text_falls_back_to_the_regular_face()
    fonts_without_stated_heights_measure_their_letters()
    font_lists_fall_back_in_order()
    a_configured_font_stays_in_its_own_area()
    emoji_use_the_color_font_before_symbol_fonts()
    a_configured_color_emoji_font_draws_its_emoji_in_every_kind()
    the_first_configured_color_emoji_font_is_taken()
    configured_text_fonts_are_not_emoji_fonts()
    a_family_uses_the_ui_font_when_none_of_its_own_opens()
    sibling_files_share_the_name_up_to_the_first_hyphen()
    bold_uses_the_weight_the_font_provides()
    bold_emoji_keep_their_glyph()
    system_outlined_fonts_follow_the_weight_with_named_instances()
    missing_configured_fonts_are_no_error()
    a_configured_font_is_the_other_kinds_last_resort()
    the_system_names_a_font_for_scripts_the_fallbacks_lack()
    thai_marks_are_placed_by_the_font()
    a_font_already_open_serves_a_character_before_the_system_is_asked()
    tk.report('u_font')
}
