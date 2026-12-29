mod core

import allocator as ac

// The plural categories of CLDR 37 for whole and decimal numbers, in 212 languages (the table of intl_pluralrules 7.0.2).

const PLURAL_ZERO = 0
const PLURAL_ONE = 1
const PLURAL_TWO = 2
const PLURAL_FEW = 3
const PLURAL_MANY = 4
const PLURAL_OTHER = 5

fn i18n_within(i64 v, i64 low, i64 high):bool { return v >= low && v <= high }

// Whether `tag` is one of `tags`, which are separated by spaces.
fn i18n_listed(string tag, string tags):bool {
    var at = 0
    for at < tags.len() {
        var k = 0
        for k < tag.len() && at + k < tags.len() && tags[at + k] == tag[k] && tag[k] != 32 { k += 1 }
        if k == tag.len() && (at + k == tags.len() || tags[at + k] == 32) { return true }
        for at < tags.len() && tags[at] != 32 { at += 1 }
        at += 1
    }
    return false
}

// The category of a number in the language `tag`, -1 for a language that is not known. The operands are CLDR's: the number,
// its whole part, how many decimals are shown, those decimals with and without the zeros they end in.
fn i18n_cldr_rule(string tag, f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if i18n_listed(tag, 'af an asa az bem bez bg brx ce cgg chr ckb dv ee el eo es eu fo fur gsw ha haw hu jgo jmc ka kaj kcg kk') ||
        i18n_listed(tag, 'kkj kl ks ksb ku ky lb lg mas mgo ml mn mr nah nb nd ne nn nnh no nr ny nyn om or os pap ps rm rof rwk saq') ||
        i18n_listed(tag, 'sd sdh seh sn so sq ss ssy st syr ta te teo tig tk tn tr ts ug uz ve vo vun wae xh xog') {
        if n == 1.0 { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if i18n_listed(tag, 'ak bho guw ln mg nso pa ti wa') {
        if i18n_within(i, 0, 1) && f == 0 { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if i18n_listed(tag, 'am as bn fa gu hi kn pcm zu') {
        if i == 0 || n == 1.0 { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if i18n_listed(tag, 'ar ars') {
        if i18n_within(i, 3, 10) { return PLURAL_FEW }
        if i18n_within(i, 11, 99) { return PLURAL_MANY }
        if n == 1.0 { return PLURAL_ONE }
        if n == 2.0 { return PLURAL_TWO }
        if n == 0.0 { return PLURAL_ZERO }
        return PLURAL_OTHER
    }
    if i18n_listed(tag, 'ast ca de en et fi fy gl ia io it ji nl pt-pt sc scn sv sw ur yi') {
        if i == 1 && v == 0 { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if tag == 'be' {
        if i18n_within(i, 2, 4) && !i18n_within(i, 12, 14) { return PLURAL_FEW }
        if i % 10 == 0 || i18n_within(i, 5, 9) || i18n_within(i, 11, 14) { return PLURAL_MANY }
        if i % 10 == 1 && i % 100 != 11 { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if i18n_listed(tag, 'bm bo dz id ig ii in ja jbo jv jw kde kea km ko lkt lo ms my nqo osa sah ses sg su th to vi wo yo yue zh') {
        return PLURAL_OTHER
    }
    if tag == 'br' {
        if (i % 10 == 9 || i18n_within(i, 3, 4)) && !i18n_within(i, 10, 19) && !i18n_within(i, 70, 79) && !i18n_within(i, 90, 99) {
            return PLURAL_FEW
        }
        if n != 0.0 && i % 1000000 == 0 { return PLURAL_MANY }
        if i % 10 == 1 && i % 100 != 11 && i % 100 != 71 && i % 100 != 91 { return PLURAL_ONE }
        if i % 10 == 2 && i % 100 != 12 && i % 100 != 72 && i % 100 != 92 { return PLURAL_TWO }
        return PLURAL_OTHER
    }
    if i18n_listed(tag, 'bs hr sh sr') {
        if (v == 0 && i18n_within(i % 10, 2, 4) && !i18n_within(i % 100, 12, 14)) || (i18n_within(f % 10, 2, 4) && !i18n_within(f % 100, 12, 14)) {
            return PLURAL_FEW
        }
        if (v == 0 && i % 10 == 1 && i % 100 != 11) || (f % 10 == 1 && f % 100 != 11) { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if i18n_listed(tag, 'ceb fil tl') {
        if (v == 0 && (i == 1 || i == 2 || i == 3)) || (v == 0 && i % 10 != 4 && i % 10 != 6 && i % 10 != 9) || (v != 0 && f % 10 != 4 && f % 10 != 6 && f % 10 != 9) {
            return PLURAL_ONE
        }
        return PLURAL_OTHER
    }
    if i18n_listed(tag, 'cs sk') {
        if i18n_within(i, 2, 4) && v == 0 { return PLURAL_FEW }
        if v != 0 { return PLURAL_MANY }
        if i == 1 && v == 0 { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if tag == 'cy' {
        if n == 3.0 { return PLURAL_FEW }
        if n == 6.0 { return PLURAL_MANY }
        if n == 1.0 { return PLURAL_ONE }
        if n == 2.0 { return PLURAL_TWO }
        if n == 0.0 { return PLURAL_ZERO }
        return PLURAL_OTHER
    }
    if tag == 'da' {
        if n == 1.0 || (t != 0 && (i == 0 || i == 1)) { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if i18n_listed(tag, 'dsb hsb') {
        if (v == 0 && i18n_within(i % 100, 3, 4)) || i18n_within(f % 100, 3, 4) { return PLURAL_FEW }
        if (v == 0 && i % 100 == 1) || (f % 100 == 1) { return PLURAL_ONE }
        if (v == 0 && i % 100 == 2) || (f % 100 == 2) { return PLURAL_TWO }
        return PLURAL_OTHER
    }
    if i18n_listed(tag, 'ff fr hy kab') {
        if i == 0 || i == 1 { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if tag == 'ga' {
        if i18n_within(i, 3, 6) && f == 0 { return PLURAL_FEW }
        if i18n_within(i, 7, 10) && f == 0 { return PLURAL_MANY }
        if n == 1.0 { return PLURAL_ONE }
        if n == 2.0 { return PLURAL_TWO }
        return PLURAL_OTHER
    }
    if tag == 'gd' {
        if i18n_within(i, 3, 10) && f == 0 || i18n_within(i, 13, 19) && f == 0 { return PLURAL_FEW }
        if n == 1.0 || n == 11.0 { return PLURAL_ONE }
        if n == 2.0 || n == 12.0 { return PLURAL_TWO }
        return PLURAL_OTHER
    }
    if tag == 'gv' {
        if v == 0 && (i % 100 == 0 || i % 100 == 20 || i % 100 == 40 || i % 100 == 60 || i % 100 == 80) {
            return PLURAL_FEW
        }
        if v != 0 { return PLURAL_MANY }
        if v == 0 && i % 10 == 1 { return PLURAL_ONE }
        if v == 0 && i % 10 == 2 { return PLURAL_TWO }
        return PLURAL_OTHER
    }
    if i18n_listed(tag, 'he iw') {
        if v == 0 && !i18n_within(i, 0, 10) && f == 0 && i % 10 == 0 { return PLURAL_MANY }
        if i == 1 && v == 0 { return PLURAL_ONE }
        if i == 2 && v == 0 { return PLURAL_TWO }
        return PLURAL_OTHER
    }
    if tag == 'is' {
        if (t == 0 && i % 10 == 1 && i % 100 != 11) || t != 0 { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if i18n_listed(tag, 'iu naq sat se sma smi smj smn sms') {
        if n == 1.0 { return PLURAL_ONE }
        if n == 2.0 { return PLURAL_TWO }
        return PLURAL_OTHER
    }
    if tag == 'ksh' {
        if n == 1.0 { return PLURAL_ONE }
        if n == 0.0 { return PLURAL_ZERO }
        return PLURAL_OTHER
    }
    if tag == 'kw' {
        if i % 100 == 3 || i % 100 == 23 || i % 100 == 43 || i % 100 == 63 || i % 100 == 83 { return PLURAL_FEW }
        if n != 1.0 && (i % 100 == 1 || i % 100 == 21 || i % 100 == 41 || i % 100 == 61 || i % 100 == 81) {
            return PLURAL_MANY
        }
        if n == 1.0 { return PLURAL_ONE }
        if (i % 100 == 2 || i % 100 == 22 || i % 100 == 42 || i % 100 == 62 || i % 100 == 82) || (i % 1000 == 0 && (i % 100000 == 40000 || i % 100000 == 60000 || i % 100000 == 80000 || i18n_within(i, 1000, 20000))) || (n != 0.0 && i % 1000000 == 100000) {
            return PLURAL_TWO
        }
        if n == 0.0 { return PLURAL_ZERO }
        return PLURAL_OTHER
    }
    if tag == 'lag' {
        if (i == 0 || i == 1) && n != 0.0 { return PLURAL_ONE }
        if n == 0.0 { return PLURAL_ZERO }
        return PLURAL_OTHER
    }
    if tag == 'lt' {
        if i18n_within(i, 2, 9) && !i18n_within(i, 11, 19) { return PLURAL_FEW }
        if f != 0 { return PLURAL_MANY }
        if i % 10 == 1 && !i18n_within(i, 11, 19) { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if i18n_listed(tag, 'lv prg') {
        if (i % 10 == 1 && i % 100 != 11) || (v == 2 && f % 10 == 1 && f % 100 != 11) || (v != 2 && f % 10 == 1) {
            return PLURAL_ONE
        }
        if i % 10 == 0 || i18n_within(i, 11, 19) || (v == 2 && i18n_within(f % 100, 11, 19)) { return PLURAL_ZERO }
        return PLURAL_OTHER
    }
    if tag == 'mk' {
        if (v == 0 && i % 10 == 1 && i % 100 != 11) || (f % 10 == 1 && f % 100 != 11) { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if i18n_listed(tag, 'mo ro') {
        if v != 0 || n == 0.0 || i18n_within(i, 2, 19) { return PLURAL_FEW }
        if i == 1 && v == 0 { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if tag == 'mt' {
        if n == 0.0 || i18n_within(i, 2, 10) { return PLURAL_FEW }
        if i18n_within(i, 11, 19) { return PLURAL_MANY }
        if n == 1.0 { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if tag == 'pl' {
        if v == 0 && i18n_within(i % 10, 2, 4) && !i18n_within(i % 100, 12, 14) { return PLURAL_FEW }
        if (v == 0 && i != 1 && i18n_within(i % 10, 0, 1)) || (v == 0 && i18n_within(i % 10, 5, 9)) || (v == 0 && i18n_within(i % 100, 12, 14)) {
            return PLURAL_MANY
        }
        if i == 1 && v == 0 { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if tag == 'pt' {
        if i18n_within(i, 0, 1) { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if i18n_listed(tag, 'ru uk') {
        if v == 0 && i18n_within(i % 10, 2, 4) && !i18n_within(i % 100, 12, 14) { return PLURAL_FEW }
        if (v == 0 && i % 10 == 0) || (v == 0 && i18n_within(i % 10, 5, 9)) || (v == 0 && i18n_within(i % 100, 11, 14)) {
            return PLURAL_MANY
        }
        if v == 0 && i % 10 == 1 && i % 100 != 11 { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if tag == 'shi' {
        if i18n_within(i, 2, 10) && f == 0 { return PLURAL_FEW }
        if i == 0 || n == 1.0 { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if tag == 'si' {
        if (n == 0.0 || n == 1.0) || (i == 0 && f == 1) { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    if tag == 'sl' {
        if (v == 0 && i18n_within(i % 100, 3, 4)) || v != 0 { return PLURAL_FEW }
        if v == 0 && i % 100 == 1 { return PLURAL_ONE }
        if v == 0 && i % 100 == 2 { return PLURAL_TWO }
        return PLURAL_OTHER
    }
    if tag == 'tzm' {
        if (i18n_within(i, 0, 1) && f == 0) || (i18n_within(i, 11, 99) && f == 0) { return PLURAL_ONE }
        return PLURAL_OTHER
    }
    return -1
}

// Exact CLDR cardinal category for `lang` and the given operands.
pub fn i18n_cldr_plural_category(string lang, f64 n, i64 i, i64 v, i64 f, i64 t):string {
    var buf = vec<u8>.alloc(&ac.heap, 0, 0)
    for var k = 0; k < lang.len(); k += 1 {
        var c = lang[k]
        if c == 46 || c == 64 { break }
        if c >= 65 && c <= 90 { c = (c + 32) as u8 }
        if c == 95 { c = 45 }
        buf.push(c)
    }
    var tag = ''
    if buf.len() > 0 { tag = string.alloc(&ac.heap, &buf[0] as anyptr, buf.len()) }
    buf.deinit()
    var candidate = tag
    defer candidate.deinit()
    for candidate.len() > 0 {
        var r = i18n_cldr_rule(candidate, n, i, v, f, t)
        if r >= 0 {
            if r == PLURAL_ZERO { return 'zero' }
            if r == PLURAL_ONE { return 'one' }
            if r == PLURAL_TWO { return 'two' }
            if r == PLURAL_FEW { return 'few' }
            if r == PLURAL_MANY { return 'many' }
            return 'other'
        }
        var cut = -1
        var j = candidate.len() - 1
        for j >= 0 {
            if candidate[j] == 45 { cut = j; break }
            j -= 1
        }
        if cut <= 0 { break }
        var shorter = string.alloc(&ac.heap, candidate.ref() as anyptr, cut)
        candidate.deinit()
        candidate = shorter
    }
    var er = i18n_cldr_rule('en', n, i, v, f, t)
    if er == PLURAL_ONE { return 'one' }
    return 'other'
}

pub fn fluent_plural_category(string lang, i64 n):string {
    var absn = n
    if absn < 0 { absn = -absn }
    return i18n_cldr_plural_category(lang, absn as f64, absn, 0, 0, 0)
}
