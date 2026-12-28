import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn hi(u64 v):u64 { return v >> 32 }
fn lo(u64 v):u64 { return v & 0xffffffff }
fn main() {
    var ins = core.title_bar_insets_new(78.0, 0.0, 28.0)
    check(ins.left == 78.0 && ins.right == 0.0 && ins.height == 28.0, 'TitleBarInsets::new')
    var ins0 = core.title_bar_insets_t{}
    check(ins0.height == 0.0, 'TitleBarInsets default')
    var m = core.monitor_t{scale: 2.0, primary: true}
    check(m.scale == 2.0 && m.primary, 'Monitor fields')
    check(core.window_main().id == core.id_root(), 'Window::MAIN')
    var a = core.window_named('settings')
    var b = core.window_named('settings')
    check(a.id == b.id && a.id != core.id_root(), 'named window stable')
    check(core.window_named('other').id != a.id, 'named window distinct')
    // Window::named(("document", 1)): several windows of one kind told apart by number, with the
    // ids Rust's FxHasher gives them.
    var d1 = core.window_named_n('document', 1)
    var d2 = core.window_named_n('document', 2)
    check(d1.id != d2.id && d1.id == core.window_named_n('document', 1).id, 'numbered windows distinct and stable')
    check(hi(d1.id) == 0x23f48bd2 && lo(d1.id) == 0x58013099, 'named(("document", 1)) as Rust hashes it')
    check(hi(d2.id) == 0x75714d89 && lo(d2.id) == 0x7f233b2e, 'named(("document", 2)) as Rust hashes it')
    check(hi(a.id) == 0xdab76e58 && lo(a.id) == 0xf1c2d8d3, 'named("settings") as Rust hashes it')
    var n7 = core.window_named_int(7)
    check(hi(n7.id) == 0xd610d98b && lo(n7.id) == 0x15c29e95, 'named(7) as Rust hashes it')
    check(n7.id != core.window_named_n('', 7).id, 'a number alone is not an empty name with it')
    check(core.ATTENTION_INFORMATIONAL != core.ATTENTION_CRITICAL, 'Attention tags')
    println('core_window tests:', g_pass, 'passed,', g_fail, 'failed')
}
