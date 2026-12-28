#!target linux
import allocator as ac
import libc
import cpui.src.core

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

#linkid setenv
fn c_setenv(libc.cstr name, libc.cstr value, i32 overwrite):i32

const SHIFT = 1
const LOCK = 2
const NUM = 16
const LEVEL3 = 128

// Keys as libxkbcommon writes them, with names and with numbers: German and Russian.
const KEYMAP = 'xkb_keymap {\nxkb_keycodes "a" {\n\t<AE11> = 20;\n\t<AE12> = 21;\n\t<AD01> = 24;\n\t<AD03> = 26;\n\t<AC10> = 47;\n\t<KP7> = 79;\n\t<I122> = 122;\n\talias <LatQ> = <AD01>;\n};\nxkb_types "b" {\n};\nxkb_symbols "c" {\n\tkey <AE11> {\n\t\ttype[2]= "FOUR_LEVEL_PLUS_LOCK",\n\t\tsymbols[1]= [ minus, underscore ],\n\t\tsymbols[2]= [ ssharp, question, backslash, questiondown ]\n\t};\n\tkey <AE12> {\n\t\tsymbols[1]= [ 0x3d, 0x2b ],\n\t\tsymbols[2]= [ 0xfe51, 0xfe50, 0xfe5b, 0xfe5c ]\n\t};\n\tkey <AD01> {\n\t\tsymbols[1]= [ Cyrillic_shorti, Cyrillic_SHORTI ],\n\t\tsymbols[2]= [ q, Q, at, Greek_OMEGA ]\n\t};\n\tkey <AD03> {\n\t\tsymbols[1]= [ 0x6c5, 0x6e5 ],\n\t\tsymbols[2]= [ e, E, EuroSign, NoSymbol ]\n\t};\n\tkey <AC10> { [ odiaeresis, Odiaeresis ] };\n\tkey <KP7> { type= "KEYPAD", [ KP_Home, KP_7 ] };\n\tkey <I122> { [ 0x1008ff11 ] };\n};\n};\n'

fn typed(int code, u32 mods, int layout, u32 want, string name) {
    var found = core.wl_key_symbol(code, mods, layout)
    if found != want { println('  has', found as int, 'not', want as int) }
    check(found == want, name)
}

fn test_keymap() {
    core.wl_keymap_read(KEYMAP.ref(), KEYMAP.len())
    typed(20, 0, 0, 45, 'the first layout')
    typed(20, 0, 1, 0xDF, 'the second layout')
    typed(20, SHIFT | LEVEL3, 1, 0xBF, 'Shift and AltGr')
    typed(20, LEVEL3, 0, 45, 'AltGr where there is none')
    typed(24, 0, 0, 0x439, 'a Cyrillic name')
    typed(24, LOCK, 0, 0x419, 'Caps Lock in Cyrillic')
    typed(24, SHIFT | LEVEL3, 1, 0x3A9, 'a Greek name')
    typed(20, LOCK, 0, 45, 'Caps Lock does not shift a minus')
    typed(26, 0, 0, 0x435, 'a Cyrillic number')
    typed(26, LEVEL3, 1, 0x20AC, 'the euro')
    typed(26, SHIFT | LEVEL3, 1, 0, 'a level without a symbol')
    typed(47, SHIFT, 1, 0xD6, 'a key with one layout has it in all')
    typed(21, 0, 1, core.WL_DEAD + 0xFE51, 'a dead key')
    typed(79, 0, 0, core.WL_NAMED + core.KEY_HOME, 'the number pad')
    typed(79, NUM, 0, 55, 'the number pad with Num Lock')
    typed(122, 0, 0, 0, 'a key of sound types nothing')
}

fn test_compose() {
    var path = '/tmp/cpui_compose_test'
    var text = '# comment\n<dead_acute> <e> : "é" eacute\n<dead_acute> <space> : "\\302\\264"\n  <Multi_key> <less> <3> : "♥" U2665 # HEART\n<Multi_key> <a> : adiaeresis\n<dead_acute> <e> : "\\"É"\n'
    // O_WRONLY | O_CREAT | O_TRUNC
    var fd = libc.open(path.to_cstr(), 577, 384)
    check(fd >= 0 && libc.write(fd, text.ref(), text.len() as u64) as int == text.len(), 'the file is written')
    libc.close(fd)
    c_setenv('XCOMPOSEFILE'.to_cstr(), path.to_cstr(), 1)
    var acute = core.WL_DEAD as u32 + 0xFE51
    var compose = core.WL_DEAD as u32 + 0xFF20
    check(core.wl_compose(101) == core.WL_COMPOSE_NONE, 'a letter alone')
    check(core.wl_compose(acute) == core.WL_COMPOSE_WAITS, 'a dead key waits')
    check(core.wl_compose(101) == core.WL_COMPOSE_DONE && core.wl_compose_typed() == '"É', 'the last line for the same keys counts')
    check(core.wl_compose(acute) == core.WL_COMPOSE_WAITS && core.wl_compose(32) == core.WL_COMPOSE_DONE && core.wl_compose_typed() == '´', 'a dead key and a space')
    check(core.wl_compose(acute) == core.WL_COMPOSE_WAITS && core.wl_compose(122) == core.WL_COMPOSE_FAILED, 'a letter that does not go with it')
    check(core.wl_compose(122) == core.WL_COMPOSE_NONE, 'and is typed the next time')
    check(core.wl_compose(compose) == core.WL_COMPOSE_WAITS && core.wl_compose(60) == core.WL_COMPOSE_WAITS && core.wl_compose(51) == core.WL_COMPOSE_DONE && core.wl_compose_typed() == '♥', 'Compose and two keys')
    libc.unlink(path.to_cstr())
}

fn main() {
    test_keymap()
    test_compose()
    println('core_wayland_keymap tests:', g_pass, 'passed,', g_fail, 'failed')
}
