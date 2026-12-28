mod render

// Port of cpui-render/src/text/punctuation.rs: the character predicates,
// unicode::in_cjk_block, and PunctuationContext, which picks the font of
// ambiguous-width punctuation from its CJK neighbours.

pub fn punctuation_contextual(int code):bool {
    if code < 0xA1 || code > 0x203E { return false }
    return code == 0xA1 || code == 0xA7 || (code >= 0xB6 && code <= 0xB7) || code == 0xBF || code == 0x2010 || (code >= 0x2013 && code <= 0x2016) || (code >= 0x2018 && code <= 0x2019) || (code >= 0x201C && code <= 0x201D) || (code >= 0x2020 && code <= 0x2022) || (code >= 0x2024 && code <= 0x2027) || code == 0x2030 || (code >= 0x2032 && code <= 0x2033) || code == 0x2035 || code == 0x203B || code == 0x203E
}
pub fn punctuation_line_break(int c):bool { return c == 10 || c == 13 || c == 0x2028 || c == 0x2029 }

pub fn unicode_in_cjk_block(int c):bool {
    return (c >= 0x2E80 && c <= 0x2EFF) || (c >= 0x2F00 && c <= 0x2FDF) || (c >= 0x2FF0 && c <= 0x2FFF) || (c >= 0x3000 && c <= 0x30FF) || (c >= 0x3190 && c <= 0x319F) || (c >= 0x31C0 && c <= 0x31EF) || (c >= 0x3200 && c <= 0x33FF) || (c >= 0xFE10 && c <= 0xFE1F) || (c >= 0xFE30 && c <= 0xFE6F) || (c >= 0x1F200 && c <= 0x1F2FF)
}

// punctuation.rs `is_cjk` beyond ASCII: harfrust 0.16.2 script Han, Hiragana,
// Katakana, Hangul or Bopomofo, `in_cjk_block`, or U+FF01..FF9F / U+FFE0..FFE6.
[u32; 92] g_punctuation_cjk_ranges = [
    0x175001, 0x8800ff, 0x174015f, 0x17f810f, 0x188282a, 0x189885d, 0x18c87ff, 0x1cc87ff, 0x20c87ff, 0x24c842f,
    0x27007ff, 0x2b007ff, 0x2f007ff, 0x33007ff, 0x37007ff, 0x3b007ff, 0x3f007ff, 0x43007ff, 0x47007ff, 0x4b007ff,
    0x4f001ff, 0x54b001c, 0x56007ff, 0x5a007ff, 0x5e007ff, 0x62007ff, 0x66007ff, 0x6a003a3, 0x6bd8016, 0x6be5830,
    0x7c8016d, 0x7d38069, 0x7f0800f, 0x7f1803f, 0x7f808bd, 0x7fe1005, 0x7fe5005, 0x7fe9005, 0x7fed002, 0x7ff0006,
    0xb7f1001, 0xb7f8006, 0xd7f8003, 0xd7fa806, 0xd7fe801, 0xd800128, 0xd899000, 0xd8a8002, 0xd8aa800, 0xd8b2004,
    0xf9000ff, 0x100007ff, 0x104007ff, 0x108007ff, 0x10c007ff, 0x110007ff, 0x114007ff, 0x118007ff, 0x11c007ff,
    0x120007ff, 0x124007ff, 0x128007ff, 0x12c007ff, 0x130007ff, 0x134007ff, 0x138007ff, 0x13c007ff, 0x140007ff,
    0x144007ff, 0x148007ff, 0x14c007ff, 0x150006df, 0x153807ff, 0x157807ff, 0x15b8011e, 0x15c107ff, 0x160107ff,
    0x1641068d, 0x167587ff, 0x16b587ff, 0x16f587ff, 0x17358530, 0x175f826d, 0x17c0021d, 0x180007ff, 0x184007ff,
    0x1880034a, 0x189a87ff, 0x18da87ff, 0x191a87ff, 0x195a87ff, 0x199a8129,
]
const PUNCTUATION_CJK_RANGES = 92

pub fn punctuation_is_cjk(int c):bool {
    return char_in_ranges(&g_punctuation_cjk_ranges[0], PUNCTUATION_CJK_RANGES, c)
}

// unicode::is_letter_or_digit beyond ASCII: general category L* or Nd
// (unicode-properties 0.1.5), as ranges from U+0080.
[u32; 803] g_punctuation_letter_ranges = [
    0x55000, 0x5a800, 0x5d000, 0x60016, 0x6c01e, 0x7c1c9, 0x16300b, 0x170004, 0x176000, 0x177000, 0x1b8004,
    0x1bb001, 0x1bd003, 0x1bf800, 0x1c3000, 0x1c4002, 0x1c6000, 0x1c7013, 0x1d1852, 0x1fb88a, 0x2450a5, 0x298825,
    0x2ac001, 0x2b0028, 0x2c5801, 0x2e801a, 0x2f7803, 0x31002a, 0x330009, 0x337001, 0x338862, 0x36a800, 0x372801,
    0x37700e, 0x37f800, 0x388000, 0x38901d, 0x3a6858, 0x3d8800, 0x3e002a, 0x3fa001, 0x3fd000, 0x400015, 0x40d000,
    0x412000, 0x414000, 0x420018, 0x43000a, 0x438017, 0x444806, 0x450029, 0x482035, 0x49e800, 0x4a8000, 0x4ac009,
    0x4b3009, 0x4b880f, 0x4c2807, 0x4c7801, 0x4c9815, 0x4d5006, 0x4d9000, 0x4db003, 0x4de800, 0x4e7000, 0x4ee001,
    0x4ef802, 0x4f300b, 0x4fe000, 0x502805, 0x507801, 0x509815, 0x515006, 0x519001, 0x51a801, 0x51c001, 0x52c803,
    0x52f000, 0x533009, 0x539002, 0x542808, 0x547802, 0x549815, 0x555006, 0x559001, 0x55a804, 0x55e800, 0x568000,
    0x570001, 0x573009, 0x57c800, 0x582807, 0x587801, 0x589815, 0x595006, 0x599001, 0x59a804, 0x59e800, 0x5ae001,
    0x5af802, 0x5b3009, 0x5b8800, 0x5c1800, 0x5c2805, 0x5c7002, 0x5c9003, 0x5cc801, 0x5ce000, 0x5cf001, 0x5d1801,
    0x5d4002, 0x5d700b, 0x5e8000, 0x5f3009, 0x602807, 0x607002, 0x609016, 0x61500f, 0x61e800, 0x62c002, 0x62e001,
    0x630001, 0x633009, 0x640000, 0x642807, 0x647002, 0x649016, 0x655009, 0x65a804, 0x65e800, 0x66e002, 0x670001,
    0x673009, 0x678801, 0x682008, 0x687002, 0x689028, 0x69e800, 0x6a7000, 0x6aa002, 0x6af802, 0x6b3009, 0x6bd005,
    0x6c2811, 0x6cd017, 0x6d9808, 0x6de800, 0x6e0006, 0x6f3009, 0x70082f, 0x719001, 0x720006, 0x728009, 0x740801,
    0x742000, 0x743004, 0x746017, 0x752800, 0x753809, 0x759001, 0x75e800, 0x760004, 0x763000, 0x768009, 0x76e003,
    0x780000, 0x790009, 0x7a0007, 0x7a4823, 0x7c4004, 0x80002a, 0x81f80a, 0x828005, 0x82d003, 0x830800, 0x832801,
    0x837002, 0x83a80c, 0x847000, 0x848009, 0x850025, 0x863800, 0x866800, 0x86802a, 0x87e14c, 0x925003, 0x928006,
    0x92c000, 0x92d003, 0x930028, 0x945003, 0x948020, 0x959003, 0x95c006, 0x960000, 0x961003, 0x96400e, 0x96c038,
    0x989003, 0x98c042, 0x9c000f, 0x9d0055, 0x9fc005, 0xa00a6b, 0xb37810, 0xb40819, 0xb5004a, 0xb78807, 0xb80011,
    0xb8f812, 0xba0011, 0xbb000c, 0xbb7002, 0xbc0033, 0xbeb800, 0xbee000, 0xbf0009, 0xc08009, 0xc10058, 0xc40004,
    0xc43821, 0xc55000, 0xc58045, 0xc8001e, 0xca3027, 0xcb8004, 0xcc002b, 0xcd8019, 0xce8009, 0xd00016, 0xd10034,
    0xd40009, 0xd48009, 0xd53800, 0xd8282e, 0xda2807, 0xda8009, 0xdc181d, 0xdd7037, 0xe00023, 0xe20009, 0xe26830,
    0xe4000a, 0xe4802a, 0xe5e802, 0xe74803, 0xe77005, 0xe7a801, 0xe7d000, 0xe800bf, 0xf00115, 0xf8c005, 0xf90025,
    0xfa4005, 0xfa8007, 0xfac800, 0xfad800, 0xfae800, 0xfaf81e, 0xfc0034, 0xfdb006, 0xfdf000, 0xfe1002, 0xfe3006,
    0xfe8003, 0xfeb005, 0xff000c, 0xff9002, 0xffb006, 0x1038800, 0x103f800, 0x1047810, 0x1081000, 0x1083800,
    0x1085009, 0x108a800, 0x108c804, 0x1092000, 0x1093000, 0x1094000, 0x1095003, 0x109780a, 0x109e003, 0x10a2804,
    0x10a7000, 0x10c1801, 0x16000e4, 0x1675803, 0x1679001, 0x1680025, 0x1693800, 0x1696800, 0x1698037, 0x16b7800,
    0x16c0016, 0x16d0006, 0x16d4006, 0x16d8006, 0x16dc006, 0x16e0006, 0x16e4006, 0x16e8006, 0x16ec006, 0x1717800,
    0x1802801, 0x1818804, 0x181d801, 0x1820855, 0x184e802, 0x1850859, 0x187e003, 0x188282a, 0x189885d, 0x18d001f,
    0x18f800f, 0x1a007ff, 0x1e007ff, 0x22007ff, 0x26001bf, 0x27007ff, 0x2b007ff, 0x2f007ff, 0x33007ff, 0x37007ff,
    0x3b007ff, 0x3f007ff, 0x43007ff, 0x47007ff, 0x4b007ff, 0x4f0068c, 0x526802d, 0x528010c, 0x530801b, 0x532002e,
    0x533f81e, 0x5350045, 0x538b808, 0x5391066, 0x53c5852, 0x53f1000, 0x53f8810, 0x5401802, 0x5403803, 0x5406016,
    0x5420033, 0x5441031, 0x5468009, 0x5479005, 0x547d800, 0x547e801, 0x5480025, 0x5498016, 0x54b001c, 0x54c202e,
    0x54e780a, 0x54f0004, 0x54f3018, 0x5500028, 0x5520002, 0x5522007, 0x5528009, 0x5530016, 0x553d000, 0x553f031,
    0x5558800, 0x555a801, 0x555c804, 0x5560000, 0x5561000, 0x556d802, 0x557000a, 0x5579002, 0x5580805, 0x5584805,
    0x5588805, 0x5590006, 0x5594006, 0x559802a, 0x55ae00d, 0x55b6001, 0x55b8072, 0x55f8009, 0x56007ff, 0x5a007ff,
    0x5e007ff, 0x62007ff, 0x66007ff, 0x6a003a3, 0x6bd8016, 0x6be5830, 0x7c8016d, 0x7d38069, 0x7d80006, 0x7d89804,
    0x7d8e800, 0x7d8f809, 0x7d9500c, 0x7d9c004, 0x7d9f000, 0x7da0001, 0x7da1801, 0x7da306b, 0x7de996a, 0x7ea803f,
    0x7ec9035, 0x7ef800b, 0x7f38004, 0x7f3b086, 0x7f88009, 0x7f90819, 0x7fa0819, 0x7fb3058, 0x7fe1005, 0x7fe5005,
    0x7fe9005, 0x7fed002, 0x800000b, 0x8006819, 0x8014012, 0x801e001, 0x801f80e, 0x802800d, 0x804007a, 0x814001c,
    0x8150030, 0x818001f, 0x8196813, 0x81a1007, 0x81a8025, 0x81c001d, 0x81d0023, 0x81e4007, 0x820009d, 0x8250009,
    0x8258023, 0x826c023, 0x8280027, 0x8298033, 0x82b800a, 0x82be00e, 0x82c6006, 0x82ca001, 0x82cb80a, 0x82d180e,
    0x82d9806, 0x82dd801, 0x82e0033, 0x8300136, 0x83a0015, 0x83b0007, 0x83c0005, 0x83c3829, 0x83d900d, 0x8400005,
    0x8404000, 0x840502b, 0x841b801, 0x841e000, 0x841f816, 0x8430016, 0x844001e, 0x8470012, 0x847a001, 0x8480015,
    0x8490019, 0x84a0019, 0x84c0037, 0x84df001, 0x8500000, 0x8508003, 0x850a802, 0x850c81c, 0x853001c, 0x854001c,
    0x8560007, 0x856481b, 0x8580035, 0x85a0015, 0x85b0012, 0x85c0011, 0x8600048, 0x8640032, 0x8660032, 0x8680023,
    0x8698009, 0x86a0025, 0x86b7816, 0x8740029, 0x8758001, 0x8761005, 0x876c815, 0x878001c, 0x8793800, 0x8798015,
    0x87b8011, 0x87d8014, 0x87f0016, 0x8801834, 0x8833009, 0x8838801, 0x883a800, 0x884182c, 0x8868018, 0x8878009,
    0x8881823, 0x889b009, 0x88a2000, 0x88a3800, 0x88a8022, 0x88bb000, 0x88c182f, 0x88e0803, 0x88e800a, 0x88ee000,
    0x8900011, 0x8909818, 0x891f801, 0x8940006, 0x8944000, 0x8945003, 0x894780e, 0x894f809, 0x895802e, 0x8978009,
    0x8982807, 0x8987801, 0x8989815, 0x8995006, 0x8999001, 0x899a804, 0x899e800, 0x89a8000, 0x89ae804, 0x89c0009,
    0x89c5800, 0x89c7000, 0x89c8025, 0x89db800, 0x89e8800, 0x89e9800, 0x8a00034, 0x8a23803, 0x8a28009, 0x8a2f802,
    0x8a4002f, 0x8a62001, 0x8a63800, 0x8a68009, 0x8ac002e, 0x8aec003, 0x8b0002f, 0x8b22000, 0x8b28009, 0x8b4002a,
    0x8b5c000, 0x8b60009, 0x8b68013, 0x8b8001a, 0x8b98009, 0x8ba0006, 0x8c0002b, 0x8c50049, 0x8c7f807, 0x8c84800,
    0x8c86007, 0x8c8a801, 0x8c8c017, 0x8c9f800, 0x8ca0800, 0x8ca8009, 0x8cd0007, 0x8cd5026, 0x8cf0800, 0x8cf1800,
    0x8d00000, 0x8d05827, 0x8d1d000, 0x8d28000, 0x8d2e02d, 0x8d4e800, 0x8d58048, 0x8d85000, 0x8de0020, 0x8df8009,
    0x8e00008, 0x8e05024, 0x8e20000, 0x8e28009, 0x8e3901d, 0x8e80006, 0x8e84001, 0x8e85825, 0x8ea3000, 0x8ea8009,
    0x8eb0005, 0x8eb3801, 0x8eb501f, 0x8ecc000, 0x8ed0009, 0x8ed802b, 0x8ef0009, 0x8ef8800, 0x8f70012, 0x8f81000,
    0x8f8200c, 0x8f89021, 0x8fa8009, 0x8fd8000, 0x9000399, 0x92400c3, 0x97c8060, 0x980042f, 0x9a20805, 0x9a307ff,
    0x9e3079a, 0xa200246, 0xb08001d, 0xb098009, 0xb400238, 0xb52001e, 0xb530009, 0xb53804e, 0xb560009, 0xb56801d,
    0xb58002f, 0xb5a0003, 0xb5a8009, 0xb5b1814, 0xb5be812, 0xb6a002c, 0xb6b8009, 0xb72003f, 0xb750018, 0xb75d818,
    0xb78004a, 0xb7a8000, 0xb7c980c, 0xb7f0001, 0xb7f1800, 0xb7f9001, 0xb8007ff, 0xbc007ff, 0xc0007ff, 0xc4004da,
    0xc67f821, 0xc6c0072, 0xc700391, 0xc8d0032, 0xd7f8003, 0xd7fa806, 0xd7fe801, 0xd800128, 0xd899000, 0xd8a8002,
    0xd8aa800, 0xd8b2004, 0xd8b818b, 0xde0006a, 0xde3800c, 0xde40008, 0xde48009, 0xe678009, 0xea00054, 0xea2b046,
    0xea4f001, 0xea51000, 0xea52801, 0xea54803, 0xea5700b, 0xea5d800, 0xea5e806, 0xea62840, 0xea83803, 0xea86807,
    0xea8b006, 0xea8f01b, 0xea9d803, 0xeaa0004, 0xeaa3000, 0xeaa5006, 0xeaa9154, 0xeb54018, 0xeb61018, 0xeb6e01e,
    0xeb7e018, 0xeb8b01e, 0xeb9b018, 0xeba801e, 0xebb8018, 0xebc501e, 0xebd5018, 0xebe2007, 0xebe7031, 0xef80081,
    0xefc8006, 0xefe6832, 0xf01803d, 0xf08002c, 0xf09b806, 0xf0a0009, 0xf0a7000, 0xf14801d, 0xf16002b, 0xf178009,
    0xf26801b, 0xf278009, 0xf2e801d, 0xf2f800a, 0xf36001e, 0xf370002, 0xf372001, 0xf373806, 0xf378004, 0xf37f001,
    0xf3f0006, 0xf3f4003, 0xf3f6801, 0xf3f800e, 0xf4000c4, 0xf480043, 0xf4a5800, 0xf4a8009, 0xf700003, 0xf70281a,
    0xf710801, 0xf712000, 0xf713800, 0xf714809, 0xf71a003, 0xf71c800, 0xf71d800, 0xf721000, 0xf723800, 0xf724800,
    0xf725800, 0xf726802, 0xf728801, 0xf72a000, 0xf72b800, 0xf72c800, 0xf72d800, 0xf72e800, 0xf72f800, 0xf730801,
    0xf732000, 0xf733803, 0xf736006, 0xf73a003, 0xf73c803, 0xf73f000, 0xf740009, 0xf745810, 0xf750802, 0xf752804,
    0xf755810, 0xfdf8009, 0x100007ff, 0x104007ff, 0x108007ff, 0x10c007ff, 0x110007ff, 0x114007ff, 0x118007ff,
    0x11c007ff, 0x120007ff, 0x124007ff, 0x128007ff, 0x12c007ff, 0x130007ff, 0x134007ff, 0x138007ff, 0x13c007ff,
    0x140007ff, 0x144007ff, 0x148007ff, 0x14c007ff, 0x150006df, 0x153807ff, 0x157807ff, 0x15b8011e, 0x15c107ff,
    0x160107ff, 0x1641068d, 0x167587ff, 0x16b587ff, 0x16f587ff, 0x17358530, 0x175f826d, 0x17c0021d, 0x180007ff,
    0x184007ff, 0x1880034a, 0x189a87ff, 0x18da87ff, 0x191a87ff, 0x195a87ff, 0x199a8129, 0x1e8007ff, 0x1ec007ff,
    0x1f0007ff, 0x1f4007ff, 0x1f8007ff, 0x1fc0043f,
]

const PUNCTUATION_LETTER_RANGES = 803

// punctuation.rs letter_or_digit.
pub fn punctuation_letter_or_digit(int c):bool {
    if c < 0x80 { return (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122) }
    return char_in_ranges(&g_punctuation_letter_ranges[0], PUNCTUATION_LETTER_RANGES, c)
}

// punctuation.rs cjk: non-ASCII and is_cjk.
fn punctuation_cjk(int c):bool { return c >= 0x80 && punctuation_is_cjk(c) }

fn punctuation_utf8_len(int c):int {
    if c < 0x80 { return 1 }
    if c < 0x800 { return 2 }
    if c < 0x10000 { return 3 }
    return 4
}

// The character ending at byte `at` of `text`: (scalar, its first byte);
// (-1, at) at the start.
fn punctuation_before(string text, int at):(int, int) {
    if at <= 0 { return (-1, at) }
    var start = at - 1
    for start > 0 && (text[start] & 0xC0) == 0x80 && at - start < 4 {
        start -= 1
    }
    var cp = text_utf8_at(text, start)
    return (cp[0], start)
}

// Maximum characters to look in either direction for a neighbour or
// matching quote.
const PUNCTUATION_SCAN_LIMIT = 256

pub type punctuation_neighbour_t = struct {
    bool has
    int character
    int distance
    int repeated
}

// punctuation.rs neighbour over the characters before byte `at` (backward)
// or from it (forward).
fn punctuation_neighbour(string text, int at, bool backward, int mark):punctuation_neighbour_t {
    var distance = 0
    var repeated = 0
    var p = at
    for distance < PUNCTUATION_SCAN_LIMIT {
        var c = -1
        if backward {
            var b = punctuation_before(text, p)
            if b[0] < 0 { break }
            c = b[0]
            p = b[1]
        } else {
            if p >= text.len() { break }
            var f = text_utf8_at(text, p)
            c = f[0]
            p = f[1]
        }
        distance += 1
        if punctuation_line_break(c) { return punctuation_neighbour_t{distance: distance, repeated: repeated} }
        if !punctuation_contextual(c) && !glyph_char_is_whitespace(c) { return punctuation_neighbour_t{has: true, character: c, distance: distance, repeated: repeated} }
        if c == mark && repeated == distance - 1 { repeated += 1 }
    }
    return punctuation_neighbour_t{distance: distance + 1, repeated: repeated}
}

pub type punctuation_glyph_t = struct {
    bool ok
    u8 slot
    u16 glyph
    int widen
}

// PunctuationContext: resolves contextual punctuation in `text` and shares
// decisions across repeated marks.
pub type punctuation_context_t = struct {
    string text
    int repeated_start
    int repeated_end
    punctuation_glyph_t repeated_glyph
}

pub fn punctuation_context_new(string text):punctuation_context_t {
    return punctuation_context_t{text: text}
}

// A right single quote between letters or digits is an apostrophe.
fn punctuation_context_t.apostrophe(*self, int at):bool {
    var before = punctuation_before(self.text, at)
    if before[0] < 0 || !punctuation_letter_or_digit(before[0]) { return false }
    var after_at = at + 3
    if after_at >= self.text.len() { return false }
    var after = text_utf8_at(self.text, after_at)
    return punctuation_letter_or_digit(after[0])
}

// The byte of the quote `mate` matching `c`, scanning forward from `from` or
// backward from before it; -1 without one.
fn punctuation_context_t.mate(*self, int from, bool backward, int c, int mate):int {
    var depth = 0
    var count = 0
    var p = from
    for count < PUNCTUATION_SCAN_LIMIT {
        var near = -1
        var at = p
        if backward {
            var b = punctuation_before(self.text, p)
            if b[0] < 0 { break }
            near = b[0]
            at = b[1]
            p = b[1]
        } else {
            if p >= self.text.len() { break }
            var f = text_utf8_at(self.text, p)
            near = f[0]
            p = f[1]
        }
        count += 1
        if punctuation_line_break(near) { break }
        if near == 0x2019 && (near == c || near == mate) && self.apostrophe(at) { continue }
        if near == c {
            depth += 1
        } else if near == mate {
            if depth == 0 { return at }
            depth -= 1
        }
    }
    return -1
}

// from_font: `mark` (and `other`, when not 0) in the font `near` resolves to
// at `step`.
fn punctuation_from_font(ptr<font_system_t> system, int kind, int custom_index, bool italic, int step, int near, int mark, int other):punctuation_glyph_t {
    var slot = 0 as u8
    var id = 0 as u16
    var widen = 0
    if step == 0 {
        var got = system.resolve(kind, custom_index, italic, near)
        slot = got.slot
        id = got.glyph
    } else {
        var weighted = system.resolve_weighted(kind, custom_index, step, italic, near)
        slot = weighted.slot
        id = weighted.glyph
        widen = weighted.widen
    }
    var sid = slot as int
    if id == 0 || sid >= (*system).slots.len() || !(*system).slots[sid].has_loaded { return punctuation_glyph_t{} }
    var face = (*system).slots[sid].sfnt
    var glyph = font_sfnt_glyph(face, mark)
    if glyph == 0 || (other != 0 && font_sfnt_glyph(face, other) == 0) { return punctuation_glyph_t{} }
    return punctuation_glyph_t{ok: true, slot: slot, glyph: glyph, widen: widen}
}

// PunctuationContext::glyph: the font for punctuation `c` at byte `at`, or
// none for the first font with it, in `kind` upright or `italic`.
pub fn punctuation_context_t.glyph(*self, ptr<font_system_t> system, int kind, int custom_index, bool italic, int step, int at, int c):punctuation_glyph_t {
    if self.repeated_start <= at && at < self.repeated_end { return self.repeated_glyph }
    var end = at + punctuation_utf8_len(c)
    var other = 0
    var opening = false
    if c == 0x2018 {
        other = 0x2019
        opening = true
    } else if c == 0x201C {
        other = 0x201D
        opening = true
    } else if c == 0x2019 && !self.apostrophe(at) {
        other = 0x2018
    } else if c == 0x201D {
        other = 0x201C
    }
    if other != 0 {
        var mate = -1
        if opening { mate = self.mate(end, false, c, other) } else { mate = self.mate(at, true, c, other) }
        if mate >= 0 {
            var left = at
            var inside_start = end
            var inside_end = mate
            var right = mate + punctuation_utf8_len(other)
            if !opening {
                left = mate
                inside_start = mate + punctuation_utf8_len(other)
                inside_end = at
                right = end
            }
            var outer_before = punctuation_neighbour(self.text, left, true, c)
            var outer_after = punctuation_neighbour(self.text, right, false, c)
            if !outer_before.has && !outer_after.has {
                var p = inside_start
                for p < inside_end {
                    var f = text_utf8_at(self.text, p)
                    if punctuation_cjk(f[0]) {
                        var inside = punctuation_from_font(system, kind, custom_index, italic, step, f[0], c, other)
                        if inside.ok { return inside }
                    }
                    p = f[1]
                }
                return punctuation_glyph_t{}
            }
            if outer_before.has && punctuation_cjk(outer_before.character) {
                var g = punctuation_from_font(system, kind, custom_index, italic, step, outer_before.character, c, other)
                if g.ok { return g }
            }
            if outer_after.has && punctuation_cjk(outer_after.character) {
                var g2 = punctuation_from_font(system, kind, custom_index, italic, step, outer_after.character, c, other)
                if g2.ok { return g2 }
            }
            return punctuation_glyph_t{}
        }
        var nb = punctuation_neighbour(self.text, at, true, c)
        var na = punctuation_neighbour(self.text, end, false, c)
        var near = nb
        if opening {
            if !nb.has { near = na }
        } else {
            near = na
            if !na.has { near = nb }
        }
        if !near.has || !punctuation_cjk(near.character) { return punctuation_glyph_t{} }
        return punctuation_from_font(system, kind, custom_index, italic, step, near.character, c, 0)
    }
    var before = punctuation_neighbour(self.text, at, true, c)
    var after = punctuation_neighbour(self.text, end, false, c)
    var repeated = (c == 0x2013 || c == 0x2014 || c == 0x2015 || c == 0x2025 || c == 0x2026) && (before.repeated > 0 || after.repeated > 0)
    var any_cjk = repeated || c == 0xB7 || c == 0x2027
    var glyph = punctuation_glyph_t{}
    var non_cjk = (before.has && !punctuation_cjk(before.character)) || (after.has && !punctuation_cjk(after.character))
    if any_cjk || !non_cjk {
        if before.has && punctuation_cjk(before.character) {
            glyph = punctuation_from_font(system, kind, custom_index, italic, step, before.character, c, 0)
        }
        if !glyph.ok && after.has && punctuation_cjk(after.character) {
            glyph = punctuation_from_font(system, kind, custom_index, italic, step, after.character, c, 0)
        }
    }
    // A later copy can reuse the decision while both searches reach the same
    // boundaries.
    if after.distance <= PUNCTUATION_SCAN_LIMIT && after.repeated > 0 {
        var room = PUNCTUATION_SCAN_LIMIT - before.distance
        if room < 0 { room = 0 }
        var extra = after.repeated
        if extra > room { extra = room }
        self.repeated_start = at
        self.repeated_end = end + extra * punctuation_utf8_len(c)
        self.repeated_glyph = glyph
    }
    return glyph
}
