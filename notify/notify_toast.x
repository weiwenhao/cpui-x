mod notify

import allocator as ac

// Port of cpui-notify/src/toast.rs pure helpers: Windows toast tag hashing,
// AppUserModelID derivation and toast XML escaping.

pub fn notify_toast_group():string { return 'cpui' }

pub fn notify_utf8_next(string s, int i, ptr<int> next):int {
    var b = s[i] as int
    if b < 128 {
        *next = i + 1
        return b
    }
    if (b & 224) == 192 {
        var cp = ((b & 31) << 6) | ((s[i + 1] as int) & 63)
        *next = i + 2
        return cp
    }
    if (b & 240) == 224 {
        var cp = ((b & 15) << 12) | (((s[i + 1] as int) & 63) << 6) | ((s[i + 2] as int) & 63)
        *next = i + 3
        return cp
    }
    var cp = ((b & 7) << 18) | (((s[i + 1] as int) & 63) << 12) | (((s[i + 2] as int) & 63) << 6) | ((s[i + 3] as int) & 63)
    *next = i + 4
    return cp
}

pub fn notify_utf16_len(string s):int {
    var n = 0
    var i = 0
    for i < s.len() {
        var next = 0
        var cp = notify_utf8_next(s, i, &next)
        if cp > 65535 { n += 2 } else { n += 1 }
        i = next
    }
    return n
}

pub fn notify_fnv1a(string s):u64 {
    var hash = ((0xcbf29ce4 as u64) << 32) | (0x84222325 as u64)
    var i = 0
    for i < s.len() {
        hash = (hash ^ (s[i] as u64)) * (((1 as u64) << 40) | (0x1b3 as u64))
        i += 1
    }
    return hash
}

fn notify_hex16(u64 value):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var i = 0
    for i < 16 {
        var shift = ((15 - i) * 4) as u64
        var digit = ((value >> shift) & 15 as u64) as int
        if digit < 10 { out.push((48 + digit) as u8) } else { out.push((87 + digit) as u8) }
        i += 1
    }
    var text = string.alloc(&ac.heap, &out[0] as anyptr, out.len())
    out.deinit()
    return text
}

// Toast tag for key: short non-# keys are kept; longer or #-prefixed keys
// become "#" + 16 lowercase hex digits of FNV-1a.
pub fn notify_toast_tag(string key):string {
    if notify_utf16_len(key) <= 64 && (key.len() == 0 || key[0] != 35) { return key }
    return notify_concat('#', notify_hex16(notify_fnv1a(key)))
}

// AppUserModelID from executable stem: ASCII letters/digits . - _ kept, every
// other scalar becomes _, at most 128 characters; empty falls back to cpui-app.
pub fn notify_toast_app_id(string stem):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var count = 0
    var i = 0
    for i < stem.len() {
        if count >= 128 { break }
        var next = 0
        var cp = notify_utf8_next(stem, i, &next)
        var keep = (cp >= 48 && cp <= 57) || (cp >= 65 && cp <= 90) || (cp >= 97 && cp <= 122) || cp == 46 || cp == 45 || cp == 95
        if keep { out.push(cp as u8) } else { out.push(95 as u8) }
        count += 1
        i = next
    }
    if out.len() == 0 {
        out.deinit()
        return 'cpui-app'
    }
    var text = string.alloc(&ac.heap, &out[0] as anyptr, out.len())
    out.deinit()
    return text
}

fn notify_push_text(ptr<vec<u8>> out, string s):void {
    var i = 0
    for i < s.len() {
        out.push(s[i])
        i += 1
    }
}

fn notify_xml_escape(ptr<vec<u8>> out, string text, bool attribute):void {
    var i = 0
    for i < text.len() {
        var start = i
        var next = 0
        var cp = notify_utf8_next(text, i, &next)
        if cp == 38 { notify_push_text(out, '&amp;') } else if cp == 60 { notify_push_text(out, '&lt;') } else if cp == 62 { notify_push_text(out, '&gt;') } else if cp == 34 { notify_push_text(out, '&quot;') } else if cp == 39 { notify_push_text(out, '&apos;') } else if cp == 9 && attribute { notify_push_text(out, '&#9;') } else if cp == 10 && attribute { notify_push_text(out, '&#10;') } else if cp == 13 && attribute { notify_push_text(out, '&#13;') } else if cp == 9 || cp == 10 || cp == 13 { out.push(cp as u8) } else if cp < 32 || cp == 65534 || cp == 65535 { } else {
            var k = start
            for k < next {
                out.push(text[k])
                k += 1
            }
        }
        i = next
    }
}

pub fn notify_toast_xml(string key, notification_t n):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    notify_push_text(&out, '<toast launch="')
    notify_xml_escape(&out, key, true)
    notify_push_text(&out, '"><visual><binding template="ToastGeneric"><text>')
    notify_xml_escape(&out, n.title, false)
    notify_push_text(&out, '</text>')
    if n.has_body {
        notify_push_text(&out, '<text>')
        notify_xml_escape(&out, n.body, false)
        notify_push_text(&out, '</text>')
    }
    notify_push_text(&out, '</binding></visual>')
    if n.silent { notify_push_text(&out, '<audio silent="true"/>') }
    notify_push_text(&out, '</toast>')
    var text = string.alloc(&ac.heap, &out[0] as anyptr, out.len())
    out.deinit()
    return text
}
