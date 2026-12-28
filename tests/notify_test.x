import cpui.notify as notify
import allocator as ac

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn count_occ(string hay, string needle):int {
    var n = 0
    if needle.len() == 0 { return 0 }
    var i = 0
    for i + needle.len() <= hay.len() {
        var j = 0
        var same = true
        for j < needle.len() {
            if hay[i + j] != needle[j] { same = false; break }
            j += 1
        }
        if same { n += 1; i += needle.len() - 1 }
        i += 1
    }
    return n
}

fn has_sub(string hay, string needle):bool { return count_occ(hay, needle) > 0 }

fn starts_with_s(string hay, string prefix):bool {
    if prefix.len() > hay.len() { return false }
    var i = 0
    for i < prefix.len() {
        if hay[i] != prefix[i] { return false }
        i += 1
    }
    return true
}

fn repeat_str(string s, int n):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var k = 0
    for k < n {
        var i = 0
        for i < s.len() {
            out.push(s[i])
            i += 1
        }
        k += 1
    }
    if out.len() == 0 { out.deinit(); return '' }
    var text = string.alloc(&ac.heap, &out[0] as anyptr, out.len())
    out.deinit()
    return text
}

fn main() {
    // Notification builder.
    var n0 = notify.notification_new('Approval needed')
    check(n0.title == 'Approval needed' && !n0.has_body && !n0.show_in_front && !n0.silent, 'notification defaults')
    var n1 = n0.with_body('Run it?').with_show_in_front(true).with_silent(true)
    check(n1.has_body && n1.body == 'Run it?' && n1.show_in_front && n1.silent, 'notification builders')

    // Permission encode/decode and shared mailbox/permission state.
    check(notify.notify_permission_decode(notify.notify_permission_encode(notify.PERMISSION_GRANTED)) == notify.PERMISSION_GRANTED, 'permission granted roundtrip')
    check(notify.notify_permission_decode(notify.notify_permission_encode(notify.PERMISSION_DENIED)) == notify.PERMISSION_DENIED, 'permission denied roundtrip')
    check(notify.notify_permission_decode(notify.notify_permission_encode(notify.PERMISSION_UNDETERMINED)) == notify.PERMISSION_UNDETERMINED, 'permission undetermined roundtrip')
    check(notify.notify_permission_decode(99) == notify.PERMISSION_UNDETERMINED, 'permission unknown decodes undetermined')
    var sh = notify.notify_shared_new()
    check(sh.permission() == notify.PERMISSION_GRANTED && sh.wakes == 0, 'shared starts granted')
    var empty = sh.take_clicks()
    check(empty.len() == 0, 'clicks initially empty')
    sh.click('a')
    sh.click('b')
    sh.click('a')
    check(sh.wakes == 3, 'click wakes once each')
    var clicks = sh.take_clicks()
    check(clicks.len() == 3 && clicks[0] == 'a' && clicks[1] == 'b' && clicks[2] == 'a', 'clicks kept in order')
    check(sh.take_clicks().len() == 0, 'clicks taken once')
    sh.set_permission(notify.PERMISSION_GRANTED)
    check(sh.wakes == 3, 'same permission no wake')
    sh.set_permission(notify.PERMISSION_UNDETERMINED)
    sh.set_permission(notify.PERMISSION_UNDETERMINED)
    check(sh.wakes == 4, 'permission change wakes once')
    sh.set_permission(notify.PERMISSION_DENIED)
    check(sh.permission() == notify.PERMISSION_DENIED && sh.wakes == 5, 'permission denied after change')

    // Error Display strings.
    check(notify.notify_error_message(notify.notify_error_new(notify.NOTIFY_ERROR_UNSUPPORTED, '')) == 'notifications are not supported on this platform', 'unsupported error text')
    check(notify.notify_error_message(notify.notify_error_new(notify.NOTIFY_ERROR_DENIED, '')) == 'notifications are turned off for this application', 'denied error text')
    check(notify.notify_error_message(notify.notify_error_new(notify.NOTIFY_ERROR_UNAVAILABLE, 'no bus')) == 'the notification service is unavailable: no bus', 'unavailable error text')
    check(notify.notify_error_message(notify.notify_error_new(notify.NOTIFY_ERROR_SYSTEM, 'boom')) == 'the notification service failed: boom', 'system error text')
    check(notify.notify_error_message(notify.notify_error_new(notify.NOTIFY_ERROR_NOT_BUNDLED, '')) == 'notifications need the application to run from an app bundle with a bundle identifier', 'not bundled error text')

    // Toast tag rules.
    check(notify.notify_toast_group() == 'cpui', 'toast group')
    check(notify.notify_toast_tag('task-42') == 'task-42', 'short key is own tag')
    var long64 = repeat_str('k', 64)
    check(notify.notify_toast_tag(long64) == long64, '64 UTF-16 units kept')
    var wide = repeat_str('😀', 32)
    check(notify.notify_utf16_len(wide) == 64 && notify.notify_toast_tag(wide) == wide, 'surrogate pairs counted in UTF-16')
    var long65 = repeat_str('k', 65)
    var hashed = notify.notify_toast_tag(long65)
    check(hashed.len() == 17 && starts_with_s(hashed, '#'), 'long key hashed to # + 16 hex')
    check(notify.notify_toast_tag(long65) == hashed, 'long key hash stable')
    var long66 = repeat_str('k', 66)
    check(notify.notify_toast_tag(long66) != hashed, 'different long key differs')
    check(notify.notify_toast_tag(hashed) != hashed, 'hash key hashed again')
    var h1 = notify.notify_toast_tag('#1')
    check(h1.len() == 17 && starts_with_s(h1, '#'), '# key hashed')
    var fnv_empty = ((0xcbf29ce4 as u64) << 32) | (0x84222325 as u64)
    var fnv_a = ((0xaf63dc4c as u64) << 32) | (0x8601ec8c as u64)
    check(notify.notify_fnv1a('') == fnv_empty, 'fnv1a empty vector')
    check(notify.notify_fnv1a('a') == fnv_a, 'fnv1a a vector')

    // Toast XML exact templates.
    check(notify.notify_toast_xml('task-42', n1) == '<toast launch="task-42"><visual><binding template="ToastGeneric"><text>Approval needed</text><text>Run it?</text></binding></visual><audio silent="true"/></toast>', 'toast with body and silent')
    var silent = notify.notification_new('Done').with_silent(true)
    check(notify.notify_toast_xml('k', silent) == '<toast launch="k"><visual><binding template="ToastGeneric"><text>Done</text></binding></visual><audio silent="true"/></toast>', 'silent toast without body')
    var esc = notify.notification_new('<a href="x">R&D</a>').with_body("it's\tok")
    var xml = notify.notify_toast_xml('"quoted" & <key>', esc)
    check(starts_with_s(xml, '<toast launch="&quot;quoted&quot; &amp; &lt;key&gt;">'), 'xml launch escaping')
    check(has_sub(xml, '<text>&lt;a href=&quot;x&quot;&gt;R&amp;D&lt;/a&gt;</text>'), 'xml element text escaping')
    check(has_sub(xml, "<text>it&apos;s\tok</text>"), 'xml apostrophe and tab text kept')
    var ws = notify.notify_toast_xml('a\tb\nc\rd', notify.notification_new('Title\twith\ttabs'))
    check(starts_with_s(ws, '<toast launch="a&#9;b&#10;c&#13;d">'), 'attribute whitespace as references')
    check(has_sub(ws, '<text>Title\twith\ttabs</text>'), 'element whitespace kept as is')

    // AppUserModelID derivation.
    check(notify.notify_toast_app_id('agent-console') == 'agent-console', 'app id kept')
    check(notify.notify_toast_app_id('Agent Console 2.0') == 'Agent_Console_2.0', 'app id spaces replaced')
    check(notify.notify_toast_app_id('控制台') == '___', 'app id nonascii per scalar')
    check(notify.notify_toast_app_id('') == 'cpui-app', 'app id empty fallback')
    check(notify.notify_toast_app_id(repeat_str('a', 200)).len() == 128, 'app id capped 128 chars')

    println('notify tests:', g_pass, 'passed,', g_fail, 'failed')
}
