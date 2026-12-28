import allocator as ac
import cpui.src.font.{
    CHAR_KEYCAP, CHAR_VS16, CHAR_ZWJ, emoji_ignorable, emoji_joined, emoji_presentation, emoji_presents_as_emoji,
    emoji_sequence_len, text_utf8_at,
}
import cpui.src.testkit as tk

// Port of cpui-render/src/text/emoji/tests.rs: tests of emoji sequences (font/text_emoji.x).
// Characters Rust writes as \u{...} are built from their code points.

// `c` as UTF-8.
fn enc(int c):string {
    var b = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    if c < 0x80 {
        b.push(c as u8)
    } else if c < 0x800 {
        b.push((0xc0 | (c >> 6)) as u8)
        b.push((0x80 | (c & 63)) as u8)
    } else if c < 0x10000 {
        b.push((0xe0 | (c >> 12)) as u8)
        b.push((0x80 | ((c >> 6) & 63)) as u8)
        b.push((0x80 | (c & 63)) as u8)
    } else {
        b.push((0xf0 | (c >> 18)) as u8)
        b.push((0x80 | ((c >> 12) & 63)) as u8)
        b.push((0x80 | ((c >> 6) & 63)) as u8)
        b.push((0x80 | (c & 63)) as u8)
    }
    return string.alloc(&ac.heap, &b[0] as anyptr, b.len())
}

fn s2(int a, int b):string { return tk.cat(enc(a), enc(b)) }
fn s3(int a, int b, int c):string { return tk.cat3(enc(a), enc(b), enc(c)) }

fn seq(vec<int> cps):string {
    var out = ''
    var i = 0
    for i < cps.len() {
        out = tk.cat(out, enc(cps[i]))
        i += 1
    }
    return out
}

fn cps(string text):vec<int> {
    return tk.test_font_chars(text)
}

// The units `text` is drawn in: emoji sequences and single characters.
fn split(string text):vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    var at = 0
    for at < text.len() {
        var end = at
        for _ in 0..emoji_sequence_len(text, at) { end = text_utf8_at(text, end)[1] }
        out.push(string.alloc(&ac.heap, (text.ref() as int + at) as anyptr, end - at))
        at = end
    }
    return out
}

fn same(vec<string> got, vec<string> want):bool {
    if got.len() != want.len() { return false }
    var i = 0
    for i < got.len() {
        if got[i] != want[i] { return false }
        i += 1
    }
    return true
}

fn l1(string a):vec<string> {
    var v = vec<string>.alloc(&ac.heap, '', 0)
    v.push(a)
    return v
}

fn l2(string a, string b):vec<string> {
    var v = l1(a)
    v.push(b)
    return v
}

fn l3(string a, string b, string c):vec<string> {
    var v = l2(a, b)
    v.push(c)
    return v
}

fn ints(int a, int b):vec<int> {
    var v = vec<int>.alloc(&ac.heap, 0, 0)
    v.push(a)
    v.push(b)
    return v
}

fn ints3(int a, int b, int c):vec<int> {
    var v = ints(a, b)
    v.push(c)
    return v
}

fn wholes():vec<string> {
    var v = vec<string>.alloc(&ac.heap, '', 0)
    v.push(s2(0x2764, 0xfe0f))
    v.push(s2(0x263a, 0xfe0e))
    v.push(s2(0x1f44d, 0x1f3fd))
    var family = ints3(0x1f468, 0x200d, 0x1f469)
    family.push(0x200d)
    family.push(0x1f467)
    v.push(seq(family))
    var couple = ints3(0x1f468, 0x200d, 0x2764)
    couple.push(0xfe0f)
    couple.push(0x200d)
    couple.push(0x1f468)
    v.push(seq(couple))
    v.push(s3(0x1f9d1, 0x200d, 0x1f4bb))
    var rainbow = ints3(0x1f3f3, 0xfe0f, 0x200d)
    rainbow.push(0x1f308)
    v.push(seq(rainbow))
    v.push(s2(0x1f1e8, 0x1f1f3))
    v.push(s3(49, 0xfe0f, 0x20e3))
    v.push(s2(35, 0x20e3))
    var england = ints3(0x1f3f4, 0xe0067, 0xe0062)
    england.push(0xe0065)
    england.push(0xe006e)
    england.push(0xe0067)
    england.push(0xe007f)
    v.push(seq(england))
    return v
}

fn sequences_are_kept_whole_and_other_text_is_split_by_character() {
    var all = wholes()
    var i = 0
    for i < all.len() {
        var whole = all[i]
        tk.check(same(split(whole), l1(whole)), tk.cat('kept whole: ', whole))
        tk.check(emoji_sequence_len(whole, 0) == cps(whole).len(), tk.cat('sequence_len counts every char: ', whole))
        var around = tk.cat3('a', whole, '中')
        tk.check(same(split(around), l3('a', whole, '中')), tk.cat('split around: ', whole))
        i += 1
    }
    var plain = split('ab 中😀⭐')
    var want = l3('a', 'b', ' ')
    want.push('中')
    want.push('😀')
    want.push('⭐')
    tk.check(same(plain, want), 'other text splits by character')
    // Three regional indicators: a flag, then a single.
    tk.check(same(split(s3(0x1f1e8, 0x1f1f3, 0x1f1fa)), l2(s2(0x1f1e8, 0x1f1f3), enc(0x1f1fa))), 'three regional indicators: a flag, then a single')
    // Joiners connect only emoji.
    tk.check(same(split(s3(0x915, 0x200d, 0x937)), l3(enc(0x915), enc(0x200d), enc(0x937))), 'a joiner between Devanagari letters is split')
    tk.check(same(split(s2(0x1f468, 0x200d)), l1(s2(0x1f468, 0x200d))), 'a trailing joiner stays with its emoji')
    tk.check(same(split(s3(0x1f468, 0x200d, 97)), l2(s2(0x1f468, 0x200d), 'a')), 'a joiner does not take a letter')
    // Skin tones follow only emoji, keycaps only digits, # and *.
    tk.check(same(split(s2(97, 0x1f3fd)), l2('a', enc(0x1f3fd))), 'a skin tone after a letter is split')
    tk.check(same(split(s2(97, 0x20e3)), l2('a', enc(0x20e3))), 'a keycap after a letter is split')
    tk.check(emoji_sequence_len('', 0) == 0, 'sequence_len of nothing is 0')
    tk.check(emoji_sequence_len('ab', 0) == 1, 'sequence_len of plain text is 1')
}

fn text_presentation_and_plain_ascii_are_not_emoji() {
    var yes = vec<string>.alloc(&ac.heap, '', 0)
    yes.push(s2(0x2764, 0xfe0f))
    yes.push(s2(0x1f44d, 0x1f3fd))
    yes.push(s2(0x1f1e8, 0x1f1f3))
    yes.push(s3(49, 0xfe0f, 0x20e3))
    yes.push(s2(35, 0x20e3))
    var i = 0
    for i < yes.len() {
        tk.check(emoji_presents_as_emoji(yes[i]), tk.cat('presents as emoji: ', yes[i]))
        i += 1
    }
    var no = vec<string>.alloc(&ac.heap, '', 0)
    no.push(s2(0x263a, 0xfe0e))
    no.push(s2(49, 0xfe0f))
    no.push(s2(97, 0xfe0f))
    i = 0
    for i < no.len() {
        tk.check(!emoji_presents_as_emoji(no[i]), tk.cat('does not present as emoji: ', no[i]))
        i += 1
    }
    tk.check(emoji_ignorable(CHAR_VS16) && emoji_ignorable(CHAR_ZWJ) && emoji_ignorable(0xe007f), 'VS16, ZWJ and the cancel tag are ignorable')
    tk.check(!emoji_ignorable(0x1f3fd) && !emoji_ignorable(CHAR_KEYCAP) && !emoji_ignorable(97), 'skin tones, keycaps and letters are not ignorable')
}

// joined(before, chars[index]) with the two characters before `index`.
fn at(string text, int index):bool {
    var chars = cps(text)
    var has_earlier = index >= 2
    var earlier = 0
    if has_earlier { earlier = chars[index - 2] }
    var has_previous = index >= 1
    var previous = 0
    if has_previous { previous = chars[index - 1] }
    return emoji_joined(has_earlier, earlier, has_previous, previous, chars[index])
}

fn membership_is_decided_from_the_two_characters_before() {
    var texts = vec<string>.alloc(&ac.heap, '', 0)
    texts.push(s2(0x2764, 0xfe0f))
    texts.push(s2(0x270c, 0x1f3fd))
    var family = ints3(0x1f468, 0x200d, 0x1f469)
    family.push(0x200d)
    family.push(0x1f467)
    texts.push(seq(family))
    var couple = ints3(0x1f469, 0x200d, 0x2764)
    couple.push(0xfe0f)
    couple.push(0x200d)
    couple.push(0x1f468)
    texts.push(seq(couple))
    texts.push(s3(49, 0xfe0f, 0x20e3))
    texts.push(s3(0x1f3f4, 0xe0067, 0xe007f))
    var t = 0
    for t < texts.len() {
        var text = texts[t]
        tk.check(!at(text, 0), tk.cat('the first character joins nothing: ', text))
        var index = 1
        for index < cps(text).len() {
            tk.check(at(text, index), tk.cat3(text, ' joins at ', tk.itoa(index)))
            index += 1
        }
        t += 1
    }
    var indic = s3(0x915, 0x200d, 0x937)
    tk.check(!at(indic, 1) && !at(indic, 2), 'Indic joiners do not count')
    tk.check(!at(s3(0x1f468, 0x200d, 97), 2) && !at(s3(97, 0x200d, 0x1f600), 2), 'a joiner joins only emoji on both sides')
    tk.check(!at(s2(97, 0x1f3fd), 1) && !at(s2(97, 0x20e3), 1) && !at(s2(32, 0xfe0f), 1), 'skin tones, keycaps and selectors need a base')
    tk.check(!at('😀😀', 1) && !at('ab', 1), 'neighbouring characters do not join')
}

fn only_emoji_presentation_characters_show_as_emoji_alone() {
    var yes = vec<int>.alloc(&ac.heap, 0, 0)
    yes.push(0x1f600)
    yes.push(0x2b50)
    yes.push(0x2705)
    yes.push(0x274c)
    yes.push(0x231a)
    yes.push(0x26a1)
    yes.push(0x1f680)
    yes.push(0x1f1e8)
    yes.push(0x1fae0)
    yes.push(0x1f3fb)
    var i = 0
    for i < yes.len() {
        tk.check(emoji_presentation(yes[i]), tk.cat('shows as emoji: ', enc(yes[i])))
        i += 1
    }
    var no = cps('☺✔❤⚠©←★a中#')
    no.push(0xfe0f)
    i = 0
    for i < no.len() {
        tk.check(!emoji_presentation(no[i]), tk.cat('does not show as emoji alone: ', enc(no[i])))
        i += 1
    }
}

fn main() {
    sequences_are_kept_whole_and_other_text_is_split_by_character()
    text_presentation_and_plain_ascii_are_not_emoji()
    membership_is_decided_from_the_two_characters_before()
    only_emoji_presentation_characters_show_as_emoji_alone()
    tk.report('u_text_emoji')
}
