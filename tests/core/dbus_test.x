#!target linux
import allocator as ac
import cpui.src.core

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

// Goes past a value of the type `signature` in `bytes`: whether that is taken for good, and how much is left.
fn past(ptr<vec<u8>> bytes, string signature):(bool, int) {
    var r = core.dbus_reader_t{base: &(*bytes)[0] as anyptr as int, end: bytes.len()}
    r.skip(signature)
    return (!r.bad, r.end - r.at)
}

// A byte in `count` variants, one in the other.
fn variants(int count):vec<u8> {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    for i in 1..count { core.dbus_put_signature(&out, 'v') }
    core.dbus_put_signature(&out, 'y')
    out.push(7)
    return out
}

fn main() {
    // 64 deep is what the specification allows.
    var deep = variants(64)
    var got = past(&deep, 'v')
    check(got[0] && got[1] == 0, 'as deep as allowed')
    got = past(&deep, '(v)')
    check(!got[0], 'a struct counts too')
    deep.deinit()
    deep = variants(65)
    got = past(&deep, 'v')
    check(!got[0], 'one deeper')
    deep.deinit()
    deep = variants(1000000)
    got = past(&deep, 'v')
    check(!got[0], 'far deeper')
    deep.deinit()

    var bytes = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    core.dbus_put_word(&bytes, 0)
    got = past(&bytes, 'a')
    check(!got[0], 'an array of nothing')
    bytes.deinit()

    // A struct after a struct, and what comes after them.
    bytes = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    core.dbus_put_text(&bytes, 'ab')
    core.dbus_align(&bytes, 8)
    core.dbus_put_word(&bytes, 1)
    var all = core.dbus_array_begin(&bytes, 8)
    core.dbus_put_entry(&bytes, 'key', 'u')
    core.dbus_put_word(&bytes, 5)
    core.dbus_array_end(&bytes, all, 8)
    bytes.push(9)
    got = past(&bytes, '(s)(ua{sv})')
    check(got[0] && got[1] == 1, 'structs and a dictionary')
    bytes.deinit()
    println(g_pass, 'passed,', g_fail, 'failed')
}
