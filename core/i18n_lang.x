mod core

import allocator as ac

// Exact fluent-langneg 0.13.1 Lookup negotiation with unic-langid 0.9.6
// parsing/matching and fluent-langneg's default (no-cldr) MockLikelySubtags.
// CPUI depends on fluent-langneg 0.13 with default features off, so maximize
// uses the small built-in table rather than CLDR likely-subtags data.

pub type langid_t = struct {
    string language // '' = None / "und"
    string script   // canonical titlecase, '' = None
    string region   // canonical uppercase/numeric, '' = None
    vec<string> variants // sorted unique lower (empty = None)
}

fn i18n_lang_alpha(u8 c):bool {
    return (c >= 65 && c <= 90) || (c >= 97 && c <= 122)
}
fn i18n_lang_digit(u8 c):bool { return c >= 48 && c <= 57 }
fn i18n_lang_alnum(u8 c):bool { return i18n_lang_alpha(c) || i18n_lang_digit(c) }
fn i18n_lang_lower(string s):string {
    var b = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var i = 0
    for i < s.len() {
        var c = s[i]
        if c >= 65 && c <= 90 { c = (c + 32) as u8 }
        b.push(c)
        i += 1
    }
    var out = string.alloc(&ac.heap, &b[0] as anyptr, b.len())
    b.deinit()
    return out
}
fn i18n_lang_title(string s):string {
    var b = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var i = 0
    for i < s.len() {
        var c = s[i]
        if i == 0 {
            if c >= 97 && c <= 122 { c = (c - 32) as u8 }
        } else if c >= 65 && c <= 90 { c = (c + 32) as u8 }
        b.push(c)
        i += 1
    }
    var out = string.alloc(&ac.heap, &b[0] as anyptr, b.len())
    b.deinit()
    return out
}

fn i18n_lang_upper(string s):string {
    var b = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var i = 0
    for i < s.len() {
        var c = s[i]
        if c >= 97 && c <= 122 { c = (c - 32) as u8 }
        b.push(c)
        i += 1
    }
    var out = string.alloc(&ac.heap, &b[0] as anyptr, b.len())
    b.deinit()
    return out
}

fn i18n_lang_valid_language(string s):bool {
    var n = s.len()
    if n < 2 || n > 8 || n == 4 { return false }
    var i = 0
    for i < n {
        if !i18n_lang_alpha(s[i]) { return false }
        i += 1
    }
    return true
}
fn i18n_lang_valid_script(string s):bool {
    if s.len() != 4 { return false }
    var i = 0
    for i < 4 {
        if !i18n_lang_alpha(s[i]) { return false }
        i += 1
    }
    return true
}
fn i18n_lang_valid_region(string s):bool {
    var n = s.len()
    if n == 2 {
        var i = 0
        for i < 2 {
            if !i18n_lang_alpha(s[i]) { return false }
            i += 1
        }
        return true
    }
    if n == 3 {
        var j = 0
        for j < 3 {
            if !i18n_lang_digit(s[j]) { return false }
            j += 1
        }
        return true
    }
    return false
}
fn i18n_lang_valid_variant(string s):bool {
    var n = s.len()
    if n < 4 || n > 8 { return false }
    var i = 0
    for i < n {
        if !i18n_lang_alnum(s[i]) { return false }
        i += 1
    }
    return true
}

fn i18n_lang_split(string tag):vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    if tag.len() == 0 {
        out.push('')
        return out
    }
    var start = 0
    var i = 0
    for i <= tag.len() {
        if i == tag.len() || tag[i] == 45 || tag[i] == 95 {
            out.push(string.alloc(&ac.heap, (tag.ref() as int + start) as anyptr, i - start))
            start = i + 1
        }
        i += 1
    }
    return out
}

fn i18n_lang_variants_contains(vec<string> vs, string v):bool {
    var i = 0
    for i < vs.len() {
        if vs[i] == v { return true }
        i += 1
    }
    return false
}

fn i18n_lang_variants_equal(vec<string> a, vec<string> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

fn i18n_lang_sort_variants(ptr<vec<string>> vs):void {
    var i = 1
    for i < (*vs).len() {
        var v = (*vs)[i]
        var j = i - 1
        for j >= 0 && (*vs)[j] > v {
            (*vs)[j + 1] = (*vs)[j]
            j -= 1
        }
        (*vs)[j + 1] = v
        i += 1
    }
}

// Returns (valid, langid). Invalid parsing mirrors CPUI's call sites:
// available tags use unwrap_or_default(), requested tags use filter_map(ok).
pub fn i18n_lang_parse(string tag):(bool, langid_t) {
    var none = langid_t{language: '', script: '', region: '', variants: vec<string>.alloc(&ac.heap, '', 0)}
    if tag.len() == 0 { return (false, none) }
    var subs = i18n_lang_split(tag)
    if !i18n_lang_valid_language(subs[0]) { subs.deinit(); return (false, none) }
    var out = langid_t{language: '', script: '', region: '', variants: vec<string>.alloc(&ac.heap, '', 0)}
    out.language = i18n_lang_lower(subs[0])
    if out.language == 'und' { out.language = '' }
    var pos = 1
    var idx = 1
    for idx < subs.len() {
        var st = subs[idx]
        var accepted = false
        if pos == 1 {
            if i18n_lang_valid_script(st) {
                out.script = i18n_lang_title(st)
                pos = 2
                accepted = true
            } else if i18n_lang_valid_region(st) {
                out.region = i18n_lang_lower(st)
                if out.region.len() == 2 { out.region = i18n_lang_upper(out.region) }
                // Region uppercases both letters; digits unchanged.
                pos = 3
                accepted = true
            } else if i18n_lang_valid_variant(st) {
                out.variants.push(i18n_lang_lower(st))
                pos = 3
                accepted = true
            }
        } else if pos == 2 {
            if i18n_lang_valid_region(st) {
                out.region = i18n_lang_lower(st)
                if out.region.len() == 2 { out.region = i18n_lang_upper(out.region) }
                pos = 3
                accepted = true
            } else if i18n_lang_valid_variant(st) {
                out.variants.push(i18n_lang_lower(st))
                pos = 3
                accepted = true
            }
        } else {
            if i18n_lang_valid_variant(st) {
                out.variants.push(i18n_lang_lower(st))
                accepted = true
            }
        }
        if !accepted { break }
        idx += 1
    }
    subs.deinit()
    if idx != i18n_lang_split_count(tag) { out.variants.deinit(); return (false, none) }
    // deduplicate + sort like unic-langid's Variants collection
    i18n_lang_sort_variants(&out.variants)
    if out.variants.len() > 1 {
        var ded = vec<string>.alloc(&ac.heap, '', 0)
        var k = 0
        for k < out.variants.len() {
            if !i18n_lang_variants_contains(ded, out.variants[k]) { ded.push(out.variants[k]) }
            k += 1
        }
        out.variants.deinit()
        out.variants = ded
    }
    return (true, out)
}

fn i18n_lang_split_count(string tag):int {
    if tag.len() == 0 { return 1 }
    var count = 1
    var i = 0
    for i < tag.len() {
        if tag[i] == 45 || tag[i] == 95 { count += 1 }
        i += 1
    }
    return count
}

fn i18n_lang_append(ptr<vec<u8>> b, string s):void {
    var i = 0
    for i < s.len() {
        (*b).push(s[i])
        i += 1
    }
}

pub fn i18n_lang_to_string(langid_t li):string {
    var b = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    if li.language.len() == 0 { i18n_lang_append(&b, 'und') } else { i18n_lang_append(&b, li.language) }
    if li.script.len() > 0 { b.push(45 as u8); i18n_lang_append(&b, li.script) }
    if li.region.len() > 0 { b.push(45 as u8); i18n_lang_append(&b, li.region) }
    var i = 0
    for i < li.variants.len() {
        b.push(45 as u8)
        i18n_lang_append(&b, li.variants[i])
        i += 1
    }
    var out = string.alloc(&ac.heap, &b[0] as anyptr, b.len())
    b.deinit()
    return out
}

fn i18n_lang_opt_matches(string a, string b, bool a_range, bool b_range):bool {
    if a_range && a.len() == 0 { return true }
    if b_range && b.len() == 0 { return true }
    return a == b
}

// LanguageIdentifier::matches(self=available, other=requested, self_as_range, other_as_range)
pub fn i18n_lang_matches(langid_t a, langid_t b, bool a_range, bool b_range):bool {
    if !i18n_lang_opt_matches(a.language, b.language, a_range, b_range) { return false }
    if !i18n_lang_opt_matches(a.script, b.script, a_range, b_range) { return false }
    if !i18n_lang_opt_matches(a.region, b.region, a_range, b_range) { return false }
    if (a_range && a.variants.len() == 0) || (b_range && b.variants.len() == 0) { return true }
    return i18n_lang_variants_equal(a.variants, b.variants)
}

fn i18n_lang_set_parts(ptr<langid_t> li, string language, string script, string region):void {
    (*li).language = language
    (*li).script = script
    (*li).region = region
}

// fluent-langneg 0.13.1 without the `cldr` feature: MockLikelySubtags.
// Mutates li and returns true when a likely-subtags entry applies.
pub fn i18n_lang_maximize(ptr<langid_t> li):bool {
    var s = i18n_lang_to_string(*li)
    if s == 'en' { i18n_lang_set_parts(li, 'en', 'Latn', 'US'); return true }
    if s == 'fr' { i18n_lang_set_parts(li, 'fr', 'Latn', 'FR'); return true }
    if s == 'sr' { i18n_lang_set_parts(li, 'sr', 'Cyrl', 'SR'); return true }
    if s == 'sr-RU' { i18n_lang_set_parts(li, 'sr', 'Latn', 'SR'); return true }
    if s == 'az-IR' { i18n_lang_set_parts(li, 'az', 'Arab', 'IR'); return true }
    if s == 'zh-GB' { i18n_lang_set_parts(li, 'zh', 'Hant', 'GB'); return true }
    if s == 'zh-US' { i18n_lang_set_parts(li, 'zh', 'Hant', 'US'); return true }
    var lang = (*li).language
    if lang == 'az' || lang == 'bg' || lang == 'cs' || lang == 'de' || lang == 'es' || lang == 'fi' || lang == 'fr' || lang == 'hu' || lang == 'it' || lang == 'lt' || lang == 'lv' || lang == 'nl' || lang == 'pl' || lang == 'ro' || lang == 'ru' {
        (*li).region = i18n_lang_upper(lang)
        return true
    }
    return false
}

fn i18n_lang_find(vec<langid_t> avail, langid_t req, bool a_range, bool b_range):int {
    var i = 0
    for i < avail.len() {
        if i18n_lang_matches(avail[i], req, a_range, b_range) { return i }
        i += 1
    }
    return -1
}

// Exact fluent_langneg::negotiate_languages(requested, available, None, Lookup)
// returning the index into `available`, or -1 when nothing matches.
pub fn i18n_lang_negotiate_lookup(vec<langid_t> available, vec<langid_t> requested):int {
    var ri = 0
    for ri < requested.len() {
        var req = requested[ri]
        var m = i18n_lang_find(available, req, false, false)
        if m >= 0 { return m }
        m = i18n_lang_find(available, req, true, false)
        if m >= 0 { return m }
        if i18n_lang_maximize(&req) {
            m = i18n_lang_find(available, req, true, false)
            if m >= 0 { return m }
        }
        req.variants = vec<string>.alloc(&ac.heap, '', 0)
        m = i18n_lang_find(available, req, true, true)
        if m >= 0 { return m }
        req.region = ''
        if i18n_lang_maximize(&req) {
            m = i18n_lang_find(available, req, true, false)
            if m >= 0 { return m }
        }
        req.region = ''
        m = i18n_lang_find(available, req, true, true)
        if m >= 0 { return m }
        ri += 1
    }
    return -1
}
