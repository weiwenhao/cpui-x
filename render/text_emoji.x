mod render

// Port of cpui-render/src/text/emoji.rs: emoji sequence rules, which characters combine into one
// image and which show as emoji by default. The Emoji properties come from the EMOJI_STATUS table
// of unicode-properties 0.1.5 (text_emoji_tables.x).

// unicode-properties EmojiStatus, in its declaration order.
pub const EMOJI_STATUS_NON_EMOJI = 0
pub const EMOJI_STATUS_NON_EMOJI_BUT_COMPONENT = 1
pub const EMOJI_STATUS_PRESENTATION = 2
pub const EMOJI_STATUS_MODIFIER_BASE = 3
pub const EMOJI_STATUS_PRESENTATION_AND_MODIFIER_BASE = 4
pub const EMOJI_STATUS_OTHER = 5
pub const EMOJI_STATUS_PRESENTATION_AND_COMPONENT = 6
pub const EMOJI_STATUS_PRESENTATION_AND_MODIFIER_AND_COMPONENT = 7
pub const EMOJI_STATUS_OTHER_AND_COMPONENT = 8

pub const CHAR_VS15 = 0xfe0e
pub const CHAR_VS16 = 0xfe0f
pub const CHAR_ZWJ = 0x200d
pub const CHAR_KEYCAP = 0x20e3

pub fn emoji_modifier(int c):bool { return c >= 0x1f3fb && c <= 0x1f3ff }
pub fn emoji_regional(int c):bool { return c >= 0x1f1e6 && c <= 0x1f1ff }
// Tag characters, which spell regional flags.
pub fn emoji_tag(int c):bool { return c >= 0xe0020 && c <= 0xe007f }
pub fn emoji_keycap_base(int c):bool { return (c >= 48 && c <= 57) || c == 35 || c == 42 }
pub fn emoji_ignorable(int c):bool { return c == CHAR_VS15 || c == CHAR_VS16 || c == CHAR_ZWJ || emoji_tag(c) }

pub fn emoji_may_join(int previous, int c):bool {
    if c < CHAR_ZWJ { return false }
    if previous == CHAR_ZWJ { return true }
    if c == CHAR_VS15 || c == CHAR_VS16 || c == CHAR_ZWJ || c == CHAR_KEYCAP { return true }
    if emoji_modifier(c) || emoji_tag(c) { return true }
    return emoji_regional(previous) && emoji_regional(c)
}

fn emoji_has_bytes(string unit, u8 b0, u8 b1, u8 b2):bool {
    var i = 0
    for i + 2 < unit.len() {
        if unit[i] == b0 && unit[i + 1] == b1 && unit[i + 2] == b2 { return true }
        i += 1
    }
    return false
}

// CPUI emoji::presents_as_emoji: VS15 forces text; ASCII only emoji in a keycap.
pub fn emoji_presents_as_emoji(string unit):bool {
    if emoji_has_bytes(unit, 239, 184, 142) { return false }
    var base = 32
    if unit.len() > 0 { base = unit[0] as int }
    var ascii = base < 128
    if !ascii { return true }
    return emoji_has_bytes(unit, 226, 131, 163)
}

// unicode-properties emoji_status: the status of `c`.
pub fn emoji_status(int c):int {
    return char_run_kind(&g_text_emoji_status_runs[0], TEXT_EMOJI_STATUS_RUNS, c)
}

// presentation: whether `c` shows as emoji by default (not ☺ or ✔): Emoji_Presentation.
pub fn emoji_presentation(int c):bool {
    // The first such character is U+231A.
    if c < 0x231a { return false }
    var s = emoji_status(c)
    return s == EMOJI_STATUS_PRESENTATION || s == EMOJI_STATUS_PRESENTATION_AND_MODIFIER_BASE || s == EMOJI_STATUS_PRESENTATION_AND_COMPONENT || s == EMOJI_STATUS_PRESENTATION_AND_MODIFIER_AND_COMPONENT
}

// emoji: whether `c` is an emoji other than a digit, # or *: it may follow a joiner
// (is_emoji_char: Emoji=YES).
fn emoji_is_emoji(int c):bool {
    if c < 128 { return false }
    var s = emoji_status(c)
    return s != EMOJI_STATUS_NON_EMOJI && s != EMOJI_STATUS_NON_EMOJI_BUT_COMPONENT
}

// modifier_base: whether a skin tone may follow `c`.
fn emoji_modifier_base(int c):bool {
    var s = emoji_status(c)
    return s == EMOJI_STATUS_MODIFIER_BASE || s == EMOJI_STATUS_PRESENTATION_AND_MODIFIER_BASE
}

// ends_emoji: whether a zero-width joiner may follow `c`.
fn emoji_ends(int c):bool {
    return emoji_presentation(c) || c == CHAR_VS16 || emoji_modifier(c) || c == 0xe007f
}

// char::is_whitespace (White_Space).
fn emoji_whitespace(int c):bool {
    if c >= 9 && c <= 13 { return true }
    if c == 32 || c == 0x85 || c == 0xa0 || c == 0x1680 { return true }
    if c >= 0x2000 && c <= 0x200a { return true }
    return c == 0x2028 || c == 0x2029 || c == 0x202f || c == 0x205f || c == 0x3000
}

// char::is_control (Cc).
fn emoji_control(int c):bool {
    return c < 0x20 || (c >= 0x7f && c <= 0x9f)
}

// joined: whether `c` continues the emoji sequence after the two characters before it, `earlier`
// the farther (has_* false when absent).
//  - A variation selector follows any visible character.
//  - A skin tone follows an emoji that takes one, or VS16.
//  - A keycap follows a digit, # or *, optionally with VS16 between.
//  - A tag character follows U+1F3F4 or another tag character.
//  - A zero-width joiner follows an emoji, and joins an emoji after it. Joiners in Indic scripts do
//    not count.
// For regional indicator pairs see emoji_sequence_len.
pub fn emoji_joined(bool has_earlier, int earlier, bool has_previous, int previous, int c):bool {
    if !has_previous { return false }
    // Everything that continues a sequence is at least ZWJ.
    if c < CHAR_ZWJ { return false }
    if c == CHAR_VS15 || c == CHAR_VS16 {
        return !(emoji_whitespace(previous) || emoji_control(previous) || previous == CHAR_ZWJ)
    }
    if c == CHAR_ZWJ { return emoji_ends(previous) }
    if c == CHAR_KEYCAP {
        return emoji_keycap_base(previous) || (previous == CHAR_VS16 && has_earlier && emoji_keycap_base(earlier))
    }
    if emoji_modifier(c) { return emoji_modifier_base(previous) || previous == CHAR_VS16 }
    if emoji_tag(c) { return emoji_tag(previous) || previous == 0x1f3f4 }
    return previous == CHAR_ZWJ && emoji_is_emoji(c) && has_earlier && emoji_ends(earlier)
}

// sequence_len: the length in characters of the emoji sequence at byte `start` of `text`: 1
// without a multi-character sequence, 0 when empty.
pub fn emoji_sequence_len(string text, int start):int {
    if start >= text.len() { return 0 }
    var first = text_utf8_at(text, start)
    var base = first[0]
    var at = first[1]
    if emoji_regional(base) {
        if at < text.len() && emoji_regional(text_utf8_at(text, at)[0]) { return 2 }
        return 1
    }
    var has_earlier = false
    var earlier = 0
    var previous = base
    var len = 1
    for at < text.len() {
        var next = text_utf8_at(text, at)
        var c = next[0]
        if !emoji_joined(has_earlier, earlier, true, previous, c) { break }
        has_earlier = true
        earlier = previous
        previous = c
        len += 1
        at = next[1]
    }
    return len
}
