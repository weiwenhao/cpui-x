import allocator as ac
import cpui.src.core
import cpui.src.font.{FONT_KIND_MONO, FONT_KIND_UI, font_set_default}
import cpui.src.render as r
import cpui.src.testkit as tk

// Lines of ASCII, Han and kana take a way of their own (render/text_simple.x): each has to be the line that the way for all text gives.

fn same(r.text_pipeline_layout_t a, r.text_pipeline_layout_t b):bool {
    if a.status != b.status || a.width != b.width || a.ascent != b.ascent || a.descent != b.descent || a.size != b.size || a.glyph_count != b.glyph_count || a.missing != b.missing { return false }
    var p = a.line
    var q = b.line
    if p.dir != q.dir || p.rtl != q.rtl || p.width != q.width || p.glyphs.len() != q.glyphs.len() || p.clusters.len() != q.clusters.len() { return false }
    var i = 0
    for i < p.glyphs.len() {
        var g = p.glyphs[i]
        var h = q.glyphs[i]
        if g.slot != h.slot || g.widen != h.widen || g.oblique != h.oblique || g.id != h.id || g.x != h.x || g.y != h.y || g.base != h.base { return false }
        i += 1
    }
    i = 0
    for i < p.clusters.len() {
        var c = p.clusters[i]
        var d = q.clusters[i]
        if c.start != d.start || c.end != d.end || c.x != d.x || c.w != d.w || c.rtl != d.rtl || c.pen != d.pen || c.glyph != d.glyph { return false }
        i += 1
    }
    return true
}

int g_seed = 20261228

fn random(int below):int {
    g_seed = (g_seed * 1103515245 + 12345) % 2147483648
    return (g_seed / 65536) % below
}

// A number, with the signs that stand in one, up to twenty characters long.
fn random_number(ptr<vec<u8>> bytes):void {
    var signs = '0123456789012345678901234567890123456789.,:%+-/$'
    var n = 1 + random(20)
    for n > 0 {
        bytes.push(signs[random(signs.len())])
        n -= 1
    }
}

// A line of up to `most` pieces: words, numbers, signs, spaces, Han, kana and their punctuation, few of each so that they
// come again, but for some numbers.
fn random_line(int most):string {
    [string; 34] pieces = ['layout', 'fi', 'office', 'AVA', 'internationalization', 'supercalifragilistic-expialidocious', 'x', 'I', '12', '3.50', '7', '(', ')', '"', '->', ',', '.', ' ', ' ', ' ', ' ', '  ', '窗', '口', '文字', '漢', 'の', 'ひら', 'カナ', '，', '。', '「', '」', '（']
    var bytes = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var n = 1 + random(most)
    for n > 0 {
        if random(12) == 0 { random_number(&bytes) }
        var piece = pieces[random(34)]
        var i = 0
        for i < piece.len() {
            bytes.push(piece[i])
            i += 1
        }
        n -= 1
    }
    var out = string.alloc(&ac.heap, &bytes[0] as anyptr, bytes.len())
    bytes.deinit()
    return out
}

fn main() {
    var fonts = font_set_default()
    var target = core.offscreen_with_fonts(80.0, 40.0, 1.0, fonts)
    var system = target.font_system
    [string; 29] texts = ['Quarterly report', 'office affiliate fjord', 'AVATAR To. We, "quoted" (x) [y] {z}', '1,284.50', '-12% +3.4', 'a', ' ', '  two  spaces ', 'a -> b != c <= d', 'user@example.com', '~!@#$%^&*()_+`=;:<>/?|', 'x1 2y 3', 'The quick brown fox jumps over the lazy dog 0123456789',
        '窗口 layout 文字', '打开 12 个文件', '(窗口) abc', '「引用」，然后。（注）', 'render，窗口：a！', 'ひらがな カタカナ 漢字 kana', '１２', '第3章 Intro (v2.0) — no', '价格: 128.50元', '，，。。', 'a中b文c', '中文', '。', '“双引号” x', '设置 > 通用 / 关于', 'Tab bar 标签栏: 100% ok']
    [int; 2] kinds = [FONT_KIND_UI, FONT_KIND_MONO]
    var bad = 0
    var direct = 0
    var k = 0
    for k < 2 {
        var step = -1
        for step <= 3 {
            var slant = 0
            for slant < 2 {
                var half = 0
                for half < 5 {
                    var size = 9.0 as f32 + (half as f32) * 4.25
                    var t = 0
                    for t < 29 {
                        r.text_simple_set_off(false)
                        var before = r.text_simple_lines()
                        var a = r.text_system_layout_style(&system, kinds[k], 0, step, slant == 1, false, 0.0, size, texts[t], true, true, true, -1)
                        direct += r.text_simple_lines() - before
                        r.text_simple_set_off(true)
                        var b = r.text_system_layout_style(&system, kinds[k], 0, step, slant == 1, false, 0.0, size, texts[t], true, true, true, -1)
                        if !same(a, b) {
                            if bad < 5 { println('differs:', texts[t], 'kind', kinds[k], 'step', step, 'size', size, 'slant', slant) }
                            bad += 1
                        }
                        t += 1
                    }
                    half += 1
                }
                slant += 1
            }
            step += 1
        }
        k += 1
    }
    var t = 0
    for t < 6000 {
        var line = random_line(40)
        var kind = kinds[random(2)]
        var step = random(5) - 1
        var slant = random(4) == 0
        var size = 9.0 as f32 + (random(12) as f32) * 0.75
        r.text_simple_set_off(false)
        var a = r.text_system_layout_style(&system, kind, 0, step, slant, false, 0.0, size, line, true, true, true, -1)
        r.text_simple_set_off(true)
        // Both ways keep words at one place: without this the second finds what the first made.
        if t % 4 == 0 {
            r.text_word_cache_rotate()
            r.text_word_cache_rotate()
        }
        var b = r.text_system_layout_style(&system, kind, 0, step, slant, false, 0.0, size, line, true, true, true, -1)
        if !same(a, b) {
            if bad < 5 { println('differs:', line, 'kind', kind, 'step', step, 'size', size, 'slant', slant) }
            bad += 1
        }
        if random(500) == 0 { r.text_word_cache_rotate() }
        line.deinit()
        t += 1
    }
    r.text_simple_set_off(false)
    tk.check(bad == 0, 'the lines are those of the way for all text')
    println('direct lines:', direct)
    tk.check(direct > 1000, 'most of them were made directly')
    tk.report('text_simple')
}
