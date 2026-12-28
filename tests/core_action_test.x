import cpui.core as core
import allocator as ac

// Ports of the keymap parts of cpui's tests/integration/actions.rs (shortcuts_parse_and_show,
// keymap_text_round_trips_and_reports_problems, a_later_binding_takes_the_key) and of the doc
// examples of action.rs (Keymap::new, bind, keys, with_overrides, to_text, KeymapProblem) and of
// context/settings.rs (Context::keymap, set_keymap).

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

bool APPLE = true

// cpui::actions! { enum Command { Save = "save", Rescan = "rescan", SelectAll = "select-all", Next = "next" } }
fn commands():vec<string> {
    var all = vec<string>.alloc(&ac.heap, '', 0)
    all.push('save')
    all.push('rescan')
    all.push('select-all')
    all.push('next')
    return all
}

fn command(int ch):core.shortcut_t { return core.shortcut_command(core.keycode_char(ch), APPLE) }

fn parse(string text):core.shortcut_t {
    var p = core.shortcut_parse(text, APPLE)
    return p.value
}

fn same(core.shortcut_t a, core.shortcut_t b):bool {
    return a.key.kind == b.key.kind && a.key.named == b.key.named && a.key.ch == b.key.ch && a.mods.cmd == b.mods.cmd && a.mods.ctrl == b.mods.ctrl && a.mods.alt == b.mods.alt && a.mods.shift == b.mods.shift
}

fn keys_are(ptr<core.action_keymap_t> km, string action, vec<core.shortcut_t> want):bool {
    var got = km.keys(action, APPLE)
    if got.len() != want.len() { return false }
    var i = 0
    for i < got.len() {
        if !same(got[i], want[i]) { return false }
        i += 1
    }
    return true
}

fn shortcuts(core.shortcut_t a, core.shortcut_t b, int n):vec<core.shortcut_t> {
    var out = vec<core.shortcut_t>.alloc(&ac.heap, core.shortcut_t{}, 0)
    if n > 0 { out.push(a) }
    if n > 1 { out.push(b) }
    return out
}

fn problem_is(core.keymap_problem_t p, int kind, int line, string text, string other):bool {
    return p.kind == kind && p.line == line && p.text == text && p.other == other
}

fn test_shortcuts_parse_and_show() {
    check(same(parse('mod--'), command(45)), 'mod-- is Command and minus')
    var up = core.shortcut_parse('Alt-Up', APPLE)
    check(up.ok && up.value.key.kind == 1 && up.value.key.named == core.KEY_UP && up.value.mods.alt && !up.value.mods.cmd && !up.value.mods.ctrl && !up.value.mods.shift, 'Alt-Up')
    check(same(parse('esc'), parse('escape')), 'esc is escape')
    check(!core.shortcut_parse('', APPLE).ok && !core.shortcut_parse('mod-', APPLE).ok && !core.shortcut_parse('f13', APPLE).ok && !core.shortcut_parse('super-s', APPLE).ok && !core.shortcut_parse('mod-shift-enterr', APPLE).ok && !core.shortcut_parse(' ', APPLE).ok, 'unreadable shortcuts')
    // Written as they are parsed, for libraries that register shortcuts with the system. ("é" is
    // not read by this port's shortcut_parse, which takes one byte as a character key.)
    var texts = vec<string>.alloc(&ac.heap, '', 0)
    texts.push('mod-shift-s')
    texts.push('mod--')
    texts.push('ctrl-alt-f2')
    texts.push('cmd-pagedown')
    texts.push('shift-escape')
    var i = 0
    for i < texts.len() {
        var s = parse(texts[i])
        var written = s.to_text(APPLE)
        check(written[0] && same(parse(written[1]), s), texts[i])
        i += 1
    }
    var alt_up = parse('Alt-Up').to_text(APPLE)
    check(alt_up[0] && alt_up[1] == 'alt-up', 'Alt-Up written as alt-up')
    var upper = command(115)
    upper.key.ch = 83
    var u = upper.to_text(APPLE)
    check(u[0] && u[1] == 'mod-s', 'an uppercase key is written lowercase')
    check(!core.shortcut_new_key(core.KEY_SELECT_ALL).to_text(APPLE)[0], 'a key without a name has no text')
    check(!core.shortcut_new(core.keycode_char(32)).to_text(APPLE)[0], 'a space character has no text')
}

fn test_keymap_text_round_trips_and_reports_problems() {
    var defaults = core.action_keymap_new()
    defaults.bind('mod-s', 'save', APPLE)
    defaults.bind('f5', 'rescan', APPLE)
    defaults.bind('mod-r', 'rescan', APPLE)
    defaults.bind('mod-,', 'next', APPLE)
    var text = defaults.to_text(commands(), APPLE)
    check(text == 'save = mod-s\nrescan = f5, mod-r\nselect-all =\nnext = mod-,\n', 'to_text writes every action')
    var empty = core.action_keymap_new()
    var back = empty.with_overrides(commands(), text, APPLE)
    check(back[1].len() == 0, 'its own text has no problems')
    check(back[0].eq(&defaults), 'and reads back the same keymap')

    var custom = '# 我的键位\nsave = mod-k\nrescan =\nnext = mod-,, f6\nselect-all = mod-k\noops\nopen = mod-o\nsave = mod-s, mod-q, hyper-x\n'
    var out = defaults.with_overrides(commands(), custom, APPLE)
    var keymap = out[0]
    var problems = out[1]
    check(keys_are(&keymap, 'rescan', shortcuts(command(0), command(0), 0)), 'no keys unbinds')
    check(keys_are(&keymap, 'next', shortcuts(command(44), core.shortcut_new_key(core.KEY_F6), 2)), 'a comma after a dash is the key')
    check(keys_are(&keymap, 'select-all', shortcuts(command(107), command(0), 1)), 'a taken key moves')
    check(keys_are(&keymap, 'save', shortcuts(command(115), command(113), 2)), 'a later line adds to the action')
    check(problems.len() == 4, 'four problems')
    if problems.len() == 4 {
        check(problem_is(problems[0], core.KEYMAP_PROBLEM_TAKEN, 5, 'mod-k', 'save'), 'taken')
        check(problem_is(problems[1], core.KEYMAP_PROBLEM_SYNTAX, 6, '', ''), 'syntax')
        check(problem_is(problems[2], core.KEYMAP_PROBLEM_UNKNOWN_ACTION, 7, 'open', ''), 'unknown action')
        check(problem_is(problems[3], core.KEYMAP_PROBLEM_UNKNOWN_KEY, 8, 'hyper-x', ''), 'unknown key')
    }
}

fn test_a_later_binding_takes_the_key() {
    var empty = core.action_keymap_new()
    var out = empty.with_overrides(commands(), 'save = f2\nnext = f2', APPLE)
    check(out[0].keys('save', APPLE).len() == 0 && out[0].keys('next', APPLE).len() == 1, 'a later binding takes the key')
}

fn test_the_doc_examples() {
    // Keymap::bind and keys.
    var keymap = core.action_keymap_new()
    keymap.bind('mod-s', 'save', APPLE)
    keymap.bind('f5', 'rescan', APPLE)
    keymap.bind('mod-r', 'rescan', APPLE)
    check(keymap.keys('rescan', APPLE).len() == 2, 'Keymap two keys for rescan')
    var find = core.action_keymap_new()
    find.bind('mod-f', 'find', APPLE)
    find.bind('f3', 'find', APPLE)
    check(same(find.keys('find', APPLE)[0], parse('mod-f')), 'keys in binding order')
    // Keymap::with_overrides.
    var defaults = core.action_keymap_new()
    defaults.bind('mod-s', 'save', APPLE)
    defaults.bind('mod-f', 'find', APPLE)
    var names = vec<string>.alloc(&ac.heap, '', 0)
    names.push('save')
    names.push('find')
    var over = defaults.with_overrides(names, '# my keys\nfind = mod-k\nprint = mod-p\n', APPLE)
    check(same(over[0].keys('find', APPLE)[0], parse('mod-k')) && same(over[0].keys('save', APPLE)[0], parse('mod-s')), 'with_overrides replaces only the named action')
    check(over[1].len() == 1 && over[1][0].kind == core.KEYMAP_PROBLEM_UNKNOWN_ACTION && over[1][0].line == 3, 'with_overrides reports the unknown action')
    // Keymap::to_text.
    var save_only = vec<string>.alloc(&ac.heap, '', 0)
    save_only.push('save')
    save_only.push('rescan')
    save_only.push('print')
    check(keymap.to_text(save_only, APPLE) == 'save = mod-s\nrescan = f5, mod-r\nprint =\n', 'to_text')
    // KeymapProblem.
    var one = vec<string>.alloc(&ac.heap, '', 0)
    one.push('save')
    var bad = core.action_keymap_new().with_overrides(one, 'save = mod-s, hyper-x', APPLE)
    check(bad[1].len() == 1 && problem_is(bad[1][0], core.KEYMAP_PROBLEM_UNKNOWN_KEY, 1, 'hyper-x', ''), 'KeymapProblem::UnknownKey')
    check(bad[1].len() == 1 && bad[1][0].to_string() == 'line 1: unknown key `hyper-x`', 'KeymapProblem display')
    // A rebind takes the key; an unreadable key is skipped; Command exists only on Apple systems.
    keymap.bind('mod-s', 'save-as', APPLE)
    check(keymap.action(command(115)) == 'save-as' && keymap.keys('save', APPLE).len() == 0, 'Keymap rebind takeover')
    var before = keymap.bindings.len()
    keymap.bind('hyper-x', 'x', APPLE)
    check(keymap.bindings.len() == before, 'Keymap invalid key ignored')
    var all = core.action_keymap_new()
    all.bind('cmd-a', 'all', false)
    check(all.keys('all', false).len() == 0 && all.keys('all', true).len() == 1, 'Keymap cmd availability')
}

// Context::keymap and set_keymap (context/settings.rs), through the Ui.
fn test_the_context_keymap() {
    var ui = core.ui_core_new(core.theme_light(true))
    check(ui.keymap().bindings.len() == 0, 'Context keymap default empty')
    var km = core.action_keymap_new()
    km.bind('mod-s', 'save', APPLE)
    ui.set_keymap(km)
    check(ui.keymap().keys('save', APPLE).len() == 1, 'set_keymap replaces the keymap')
    check(ui.ctx.focus.settle, 'a new keymap asks for another pass')
    ui.ctx.focus.settle = false
    var again = core.action_keymap_new()
    again.bind('mod-s', 'save', APPLE)
    ui.set_keymap(again)
    check(!ui.ctx.focus.settle, 'the same keymap does not')
}

fn main() {
    test_shortcuts_parse_and_show()
    test_keymap_text_round_trips_and_reports_problems()
    test_a_later_binding_takes_the_key()
    test_the_doc_examples()
    test_the_context_keymap()
    println('core_action tests:', g_pass, 'passed,', g_fail, 'failed')
}
