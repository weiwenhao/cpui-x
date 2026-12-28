import libc
import allocator as ac
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

// A pixel mixed with `src` by an opacity of its own for each channel.
fn mix_channels(u32 dst, u32 src, u32 ar, u32 ag, u32 ab):u32 {
    u32 limit = 255
    var red = r.div255(((src >> 16) & 255) * ar + ((dst >> 16) & 255) * (limit - ar)) << 16
    var green = r.div255(((src >> 8) & 255) * ag + ((dst >> 8) & 255) * (limit - ag)) << 8
    var blue = r.div255((src & 255) * ab + (dst & 255) * (limit - ab))
    return 0xff000000 | red | green | blue
}

fn test_hash_spans() {
    [u8; 18] bytes = [0, 255, 128, 1, 0, 127, 228, 184, 173, 230, 150, 135, 254, 13, 10, 42, 129, 2]
    [u32; 6] words = [0, 0x80000000, 0x3f800000, 0xffffffff, 0x7fc00123, 0x12345678]
    [u64; 2] seeds = [0, 0x713250df67542310]
    var trial = 0
    for trial < 2 {
        var seed = seeds[trial]
        var reference = r.fx_hasher_new()
        reference.hash = seed
        var count = 0
        for count <= 17 {
            check(r.fx_hash_bytes(seed, &bytes[1] as anyptr, count) == reference.finish(), 'Fx byte span matches write_u8')
            if count < 17 { reference.write_u8(bytes[count + 1]) }
            count += 1
        }
        reference.hash = seed
        count = 0
        for count <= 6 {
            check(r.fx_hash_u32s(seed, &words[0] as anyptr, count) == reference.finish(), 'Fx word span matches write_u32')
            if count < 6 { reference.write_u32(words[count]) }
            count += 1
        }
        reference.hash = seed
        count = 0
        for count <= 17 {
            if count % 8 == 0 {
                check(r.fx_hash_u64s(seed, &bytes[1] as anyptr, count / 8) == reference.finish(), 'unaligned Fx u64 span')
            }
            var actual = r.fx_hasher_t{hash: seed}
            actual.write(&bytes[1] as anyptr, count)
            var expected = reference
            var tail = count - count % 8
            for tail < count {
                expected.write_u8(bytes[tail + 1])
                tail += 1
            }
            check(actual.finish() == expected.finish(), 'Fx byte input keeps LE word grouping and tail order')
            if count % 8 == 7 {
                var word = 0 as u64
                var shift = 0
                for shift < 8 {
                    word = word | ((bytes[count - 6 + shift] as u64) << ((shift * 8) as u64))
                    shift += 1
                }
                reference.write_u64(word)
            }
            count += 1
        }
        trial += 1
    }
}

fn test_row_kernels() {
    var row = vec<u32>.alloc(&ac.heap, 0 as u32, 258)
    var coverage = vec<u8>.alloc(&ac.heap, 0 as u8, 256)
    var count = 0
    for count <= 65 {
        row[count + 1] = 0
        var filled = r.fill_u32(&row[1] as anyptr, count, 0xff123456)
        var valid = filled == count && row[0] == 0 && row[count + 1] == 0
        var offset = 1
        for offset <= count {
            if row[offset] != 0xff123456 { valid = false }
            row[offset] = 0
            offset += 1
        }
        check(valid, 'unaligned vector fill and scalar tail respect bounds')
        count += 1
    }
    [u32; 6] colors = [0x00ffffff, 0x01020304, 0x7f1133ff, 0x80ffaa55, 0xfeab55ef, 0xff123456]
    // widths of whole 8 pixel blocks, of blocks with a tail, which the last block over the row's end covers, and of
    // rows under eight pixels, which a first and a last four pixels cover
    [int; 12] widths = [256, 9, 13, 22, 31, 255, 1, 3, 4, 5, 7, 8]
    var trial = 0
    for trial < 144 {
        var color = colors[(trial / 2) % 6]
        var keep = trial % 2
        var width = widths[trial / 12]
        var index = 0
        for index < 256 {
            coverage[index] = (index * 37 + trial) as u8
            row[index + 1] = (index as u32) * (0x01010101 as u32)
            index += 1
        }
        var written = r.mix_coverage(&row[1] as anyptr, &coverage[0] as anyptr, width, color, keep)
        var valid = written == width && row[0] == 0 && row[257] == 0
        index = 0
        for index < 256 {
            var dst = (index as u32) * (0x01010101 as u32)
            var expected = dst
            if index < width {
                var weight = r.div255((color >> 24) * (coverage[index] as u32))
                expected = r.mix_pixel(dst, color, weight)
                if keep == 1 { expected = r.mix_pixel_alpha(dst, color, weight) }
            }
            if row[index + 1] != expected { valid = false }
            index += 1
        }
        check(valid, 'coverage row matches scalar blending at every width and weight')
        trial += 1
    }
    coverage.deinit()
    row.deinit()
}

fn test_clipped_coverage() {
    var pixels = vec<u32>.alloc(&ac.heap, 0 as u32, 72)
    var coverage = vec<u8>.alloc(&ac.heap, 0 as u8, 88)
    var index = 0
    for index < coverage.len() {
        coverage[index] = (index * 79) as u8
        index += 1
    }
    var canvas = r.canvas_new(&pixels[0], 9, 10, 12)
    canvas.top = 3
    canvas.region = r.irect_new(1, 3, 7, 6)
    var area = r.irect_new(-2, 1, 11, 8)
    var clip = r.irect_new(2, 4, 7, 4)
    [u32; 3] colors = [0xff137fea, 0x71862153, 0x00000000]
    var trial = 0
    for trial < 6 {
        var color = colors[trial / 2]
        canvas.alpha = trial % 2 == 1
        index = 0
        for index < pixels.len() {
            pixels[index] = 0x457019ff
            index += 1
        }
        canvas.coverage(area, &coverage[0] as anyptr, color, clip)
        var valid = true
        index = 0
        for index < pixels.len() {
            var column = index % 12
            var row = 3 + index / 12
            u32 expected = 0x457019ff
            if column >= 2 && column < 8 && row >= 4 && row < 8 && color != 0 {
                var sample = coverage[(row - 1) * 11 + column + 2]
                var weight = r.div255((color >> 24) * (sample as u32))
                if canvas.alpha { expected = r.mix_pixel_alpha(expected, color, weight) } else { expected = r.mix_pixel(expected, color, weight) }
            }
            if pixels[index] != expected { valid = false }
            index += 1
        }
        check(valid, 'coverage respects clipped band, source pitch and destination padding')
        trial += 1
    }
    pixels.deinit()
    coverage.deinit()
}

fn test_clipped_subpixel() {
    var pixels = vec<u32>.alloc(&ac.heap, 0 as u32, 264 * 6)
    var coverage = vec<u8>.alloc(&ac.heap, 0 as u8, 263 * 8 * 3)
    var canvas = r.canvas_new(&pixels[0], 260, 10, 264)
    canvas.top = 3
    canvas.region = r.irect_new(1, 3, 258, 6)
    var area = r.irect_new(-2, 1, 263, 8)
    var clip = r.irect_new(2, 4, 258, 4)
    var column = 0
    for column < 257 {
        var offset = (3 * 263 + column + 4) * 3
        coverage[offset] = column as u8
        coverage[offset + 1] = column as u8
        coverage[offset + 2] = column as u8
        offset += 263 * 3
        coverage[offset] = column as u8
        coverage[offset + 1] = (column * 79) as u8
        coverage[offset + 2] = (column * 137 + 1) as u8
        offset += 263 * 3
        coverage[offset + column % 3] = column as u8
        column += 1
    }
    var alpha = 0
    for alpha <= 255 {
        var color = ((alpha as u32) << 24) | 0x00ff7100
        canvas.alpha = alpha % 2 == 0
        var index = 0
        for index < pixels.len() {
            pixels[index] = (0x45124680 + index * 7919) as u32
            index += 1
        }
        canvas.glyph(r.GLYPH_SUBPIXEL, area, &coverage[0] as anyptr, color, clip)
        var valid = true
        index = 0
        for index < pixels.len() {
            column = index % 264
            var row = 3 + index / 264
            var expected = (0x45124680 + index * 7919) as u32
            if column >= 2 && column < 259 && row >= 4 && row < 8 {
                var offset = ((row - 1) * 263 + column + 2) * 3
                var red = r.div255((alpha as u32) * (coverage[offset] as u32))
                var green = r.div255((alpha as u32) * (coverage[offset + 1] as u32))
                var blue = r.div255((alpha as u32) * (coverage[offset + 2] as u32))
                if red != green || green != blue {
                    expected = mix_channels(expected, color, red, green, blue)
                } else if red != 0 {
                    expected = r.mix_pixel(expected, color, red)
                }
            }
            if pixels[index] != expected { valid = false }
            index += 1
        }
        check(valid, 'LCD glyph matches scalar RGB blend across clipped rows and padding')
        alpha += 1
    }
    pixels.deinit()
    coverage.deinit()
}

// canvas.rs rounded_distance and rounded_coverage with every product rounded on its own, whatever the compiler fuses:
// the f64 product of two f32 is exact, so rounding it to f32 is the f32 product.
fn mul32(f32 a, f32 b):f32 {
    f64 p = (a as f64) * (b as f64)
    return p as f32
}

fn ref_distance(r.irect_t area, f32 radius, f32 px, f32 py):f32 {
    f32 half_w = ((area.x1 - area.x0) as f32) / 2.0
    f32 half_h = ((area.y1 - area.y0) as f32) / 2.0
    f32 qx = px - ((area.x0 as f32) + half_w)
    if qx < 0.0 { qx = -qx }
    qx = qx - (half_w - radius)
    f32 qy = py - ((area.y0 as f32) + half_h)
    if qy < 0.0 { qy = -qy }
    qy = qy - (half_h - radius)
    f32 ox = qx
    if ox < 0.0 { ox = 0.0 }
    f32 oy = qy
    if oy < 0.0 { oy = 0.0 }
    f32 squares = mul32(ox, ox) + mul32(oy, oy)
    f32 outside = libc.sqrtf(squares)
    f32 m = qx
    if qy > m { m = qy }
    if m > 0.0 { m = 0.0 }
    return outside + m - radius
}

fn ref_coverage(r.irect_t area, f32 radius, i32 x, i32 y):u32 {
    f32 fx = x as f32
    f32 fy = y as f32
    var d = ref_distance(area, radius, fx + 0.5, fy + 0.5)
    if d <= -0.75 { return 255 }
    if d >= 0.75 { return 0 }
    f32 sum = 0.0
    var k = 0
    for k < 4 {
        f32 ox = 0.25
        if k % 2 == 1 { ox = 0.75 }
        f32 oy = 0.25
        if k >= 2 { oy = 0.75 }
        var sd = ref_distance(area, radius, fx + ox, fy + oy)
        f32 c = 0.5 - (sd + sd)
        if c < 0.0 { c = 0.0 }
        if c > 1.0 { c = 1.0 }
        sum = sum + c
        k += 1
    }
    f32 v = mul32(sum, 63.75) + 0.5
    return v as u32
}

// rounded_rect's corner pixels on one side of one row, as canvas.rs blends them: rounded_coverage, then blend (an opaque
// color, flags bit 1, at full coverage is the color itself).
fn edge_reference(ptr<u32> span, int len, i32 start, u32 color, int flags, r.irect_t area, f32 radius, i32 y) {
    var alpha = (flags & 1) != 0
    var i = 0
    for i < len {
        var slot = ((span as anyptr as int) + i * 4) as anyptr as ptr<u32>
        var cov = ref_coverage(area, radius, start + (i as i32), y)
        if cov > 0 {
            if alpha {
                *slot = r.blend_pixel_alpha(*slot, color, cov)
            } else {
                *slot = r.blend_pixel(*slot, color, cov)
            }
        }
        i += 1
    }
}

fn test_rounded_edge_span() {
    [u32; 64] a = []
    [u32; 64] b = []
    [u32; 64] c = []
    [u32; 5] colors = [0xff3366cc, 0x80ff8040, 0x01020304, 0x00ffffff, 0xfeab55ef]
    [r.irect_t; 4] areas = [r.irect_new(0, 0, 60, 40), r.irect_new(3, -2, 26, 19), r.irect_new(-7, 5, 40, 12), r.irect_new(1, 1, 8, 30)]
    var bad = 0
    var bad_scalar = 0
    var bad_cov = 0
    var runs = 0
    var ai = 0
    for ai < 4 {
        var area = areas[ai]
        var limit = area.max_radius()
        var ci = 0
        for ci < 5 {
            var flags = 0
            for flags < 2 {
                var f = flags
                if (colors[ci] >> 24) == 255 { f = f | 2 }
                var step = 0
                for step < 48 {
                    // radii from a quarter pixel up to the limit, whole and fractional
                    f32 radius = (step as f32) * 0.37 + 0.25
                    if radius > limit { radius = limit }
                    var y = area.y0 - 1
                    for y <= area.y1 {
                        var side = r.rounded_side_of(area, radius, y)
                        var start = area.x0 - 2
                        var k = 0
                        for k < 64 {
                            var seed = (k as u32) * (2654435761 as u32) + (y as u32) * (40503 as u32) + (step as u32)
                            a[k] = seed
                            b[k] = seed
                            c[k] = seed
                            k += 1
                        }
                        var len = (area.x1 - area.x0 + 4) as int
                        if len > 64 { len = 64 }
                        edge_reference(&a[0], len, start, colors[ci], f, area, radius, y)
                        r.rounded_edge_span(&b[0] as anyptr, len, start, colors[ci], f, &side as anyptr)
                        r.rounded_edge_span_scalar(&c[0] as anyptr, len, start, colors[ci], f, &side as anyptr)
                        var m = 0
                        for m < 64 {
                            if a[m] != b[m] { bad += 1 }
                            if a[m] != c[m] { bad_scalar += 1 }
                            m += 1
                        }
                        m = 0
                        for m < len {
                            var x = start + (m as i32)
                            if r.rounded_coverage_at(&side as anyptr, x) != ref_coverage(area, radius, x, y) { bad_cov += 1 }
                            if r.rounded_coverage(area, radius, x, y) != ref_coverage(area, radius, x, y) { bad_cov += 1 }
                            m += 1
                        }
                        runs += 1
                        y += 1
                    }
                    step += 1
                }
                flags += 1
            }
            ci += 1
        }
        ai += 1
    }
    check(bad == 0 && runs > 0, 'rounded edge span matches rounded_coverage and blend')
    check(bad_scalar == 0, 'rounded edge span (scalar asm) matches rounded_coverage and blend')
    check(bad_cov == 0, 'rounded_coverage_at matches canvas.rs rounded_coverage')
    // A pixel straddling a small arc gets a partial 2×2 coverage, a pixel well inside 255, one well outside 0.
    var sq = r.irect_new(0, 0, 20, 20)
    check(r.rounded_coverage(sq, 4.0, 10, 10) == 255 && r.rounded_coverage(sq, 4.0, 0, 0) == 0, 'rounded_coverage inside and outside')
    var corner = r.rounded_coverage(sq, 4.0, 1, 1)
    check(corner > 0 && corner < 255 && corner == r.rounded_coverage(sq, 4.0, 18, 18), 'rounded_coverage partial and symmetric')
}

// Every width from 1 to 21 (one by one under four pixels, a last quad over pixels already done otherwise), quads
// without coverage, of full coverage and of one coverage in all three channels next to mixed ones, coverage that ends
// short of a 16 byte load, and four opacities, against the scalar RGB blend.
fn test_subpixel_widths() {
    var pixels = vec<u32>.alloc(&ac.heap, 0 as u32, 24 * 5)
    [u32; 4] alphas = [255, 254, 128, 3]
    var bad = 0
    var runs = 0
    var width = 1
    for width <= 21 {
        var coverage = vec<u8>.alloc(&ac.heap, 0 as u8, width * 5 * 3)
        var ai = 0
        for ai < 4 {
            var alpha = alphas[ai]
            var color = (alpha << 24) | 0x00ff7110
            var y = 0
            for y < 5 {
                var x = 0
                for x < width {
                    var kind = (x / 4 + y + width + ai) % 5
                    var at = (y * width + x) * 3
                    var c = 0
                    for c < 3 {
                        var v = 0
                        if kind == 1 {
                            v = 255
                        } else if kind == 2 {
                            v = (x * 37 + y * 11) & 255
                        } else if kind == 3 {
                            v = (at * 89 + c * 53 + width) & 255
                        } else if kind == 4 && x % 2 == 1 {
                            v = (at * 131 + c * 7) & 255
                        }
                        coverage[at + c] = v as u8
                        c += 1
                    }
                    x += 1
                }
                y += 1
            }
            var index = 0
            for index < pixels.len() {
                pixels[index] = (0x45124680 + index * 7919) as u32
                index += 1
            }
            var canvas = r.canvas_new(&pixels[0], 22, 5, 24)
            var area = r.irect_new(1, 0, width as i32, 5)
            canvas.glyph(r.GLYPH_SUBPIXEL, area, &coverage[0] as anyptr, color, area)
            index = 0
            for index < pixels.len() {
                var column = index % 24
                var row = index / 24
                var expected = (0x45124680 + index * 7919) as u32
                if column >= 1 && column < 1 + width && column < 22 {
                    var offset = (row * width + column - 1) * 3
                    var red = r.div255(alpha * (coverage[offset] as u32))
                    var green = r.div255(alpha * (coverage[offset + 1] as u32))
                    var blue = r.div255(alpha * (coverage[offset + 2] as u32))
                    if red != green || green != blue {
                        expected = mix_channels(expected, color, red, green, blue)
                    } else if red != 0 {
                        expected = r.mix_pixel(expected, color, red)
                    }
                }
                if pixels[index] != expected { bad += 1 }
                index += 1
            }
            runs += 1
            ai += 1
        }
        coverage.deinit()
        width += 1
    }
    check(bad == 0 && runs == 84, 'LCD glyph of every width matches scalar RGB blend')
    pixels.deinit()
}

// fill_layered of a frame past CANVAS_STREAM_BYTES, whose rows it copies with move_stream on amd64: a stride of
// 2901 pixels starts the rows at every 4 byte offset of a cache line.
fn test_layered_stream() {
    var width = 2901
    var height = 2900
    check(width * height * 4 >= r.CANVAS_STREAM_BYTES, 'layered stream frame is past the stream size')
    var pixels = vec<u32>.alloc(&ac.heap, 0 as u32, width * height)
    [r.rect_color_t; 3] rects = [
        r.rect_color_t{area: r.irect_new(3, 5, 2000, 900), color: 0x00123456},
        r.rect_color_t{area: r.irect_new(1001, 700, 1900, 1500), color: 0x80abcdef},
        r.rect_color_t{area: r.irect_new(0, 2899, 33, 1), color: 0xff010203},
    ]
    var canvas = r.canvas_new(&pixels[0], width, height, width)
    canvas.fill_layered(0x00445566, &rects[0], 3)
    var bad = 0
    var y = 0
    for y < height {
        var x = 0
        for x < width {
            u32 expected = 0x00445566
            var k = 0
            for k < 3 {
                var a = rects[k].area
                if x >= a.x0 as int && x < a.x1 as int && y >= a.y0 as int && y < a.y1 as int { expected = rects[k].color }
                k += 1
            }
            if pixels[y * width + x] != (expected | 0xff000000) { bad += 1 }
            x += 1
        }
        y += 1
    }
    check(bad == 0, 'fill_layered of a frame past the caches fills every row')
    pixels.deinit()
}

// move_rect of a frame past CANVAS_STREAM_BYTES in parallel bands, which parallel_move_rows moves with move_stream
// on amd64: up and down, the full width (one move a band, forward and backward over itself) and a column range (one
// a row).
fn test_move_stream() {
    var width = 2901
    var height = 2950
    var pixels = vec<u32>.alloc(&ac.heap, 0 as u32, width * height)
    [i32; 4] dys = [-7, 5, -3, 9]
    var trial = 0
    for trial < 4 {
        var i = 0
        for i < pixels.len() {
            pixels[i] = (i * 2654435761) as u32
            i += 1
        }
        var canvas = r.canvas_new(&pixels[0], width, height, width)
        canvas.threads = 4
        var dy = dys[trial]
        var x0 = 0
        var w = width
        if trial >= 2 {
            x0 = 1
            w = 2900
        }
        canvas.move_rect(r.irect_new(x0 as i32, 0, w as i32, height as i32), 0, dy)
        var bad = 0
        var y = 0
        for y < height {
            var x = 0
            for x < width {
                var at = y * width + x
                if x >= x0 && x < x0 + w {
                    var from = y - (dy as int)
                    if from >= 0 && from < height { at = from * width + x }
                }
                if pixels[y * width + x] != ((at * 2654435761) as u32) { bad += 1 }
                x += 1
            }
            y += 1
        }
        check(w * (height - 9) * 4 >= r.CANVAS_STREAM_BYTES, 'moved area is past the stream size')
        check(bad == 0, 'move_rect of a frame past the caches moves every row')
        trial += 1
    }
    pixels.deinit()
}

// fade_row against (channel * m + 128) * 257 >> 16: every value at every weight, rows of any length, with runs of nothing.
fn test_fade_row() {
    [u32; 80] row = [0; 80]
    [u32; 80] want = [0; 80]
    u64 seed = 7
    var ok = true
    var m = 0
    for m < 256 {
        var count = 0
        for count <= 72 {
            var i = 0
            for i < 80 {
                seed = seed * 6364136223846793005 + 1442695040888963407
                var v = (seed >> 32) as u32
                // Every value in turn, and nothing in one of three stretches.
                if count == 64 { v = ((i + m) * 0x01010101) as u32 }
                if ((seed >> 20) & 3) == 0 || (i / 16 + count) % 3 == 0 { v = 0 }
                row[i] = v
                want[i] = v
                if i < count {
                    want[i] = 0
                    var shift = 0 as u32
                    for shift < 32 {
                        want[i] = want[i] | (((((v >> shift) & 255) * (m as u32) + 128) * 257 >> 16) << shift)
                        shift += 8
                    }
                }
                i += 1
            }
            r.fade_row(&row[0] as anyptr, count, m as u32)
            i = 0
            for i < 80 {
                if row[i] != want[i] { ok = false }
                i += 1
            }
            count += 1
        }
        m += 1
    }
    check(ok, 'fade_row matches the plain arithmetic')
}

// mix_rows against (color * weight + under * (255 - weight) + 128) * 257 >> 16: rows of any length and distance, at every
// weight, with and without alpha, and nothing written beside them.
fn test_mix_rows() {
    [u32; 320] px = [0; 320]
    [u32; 320] want = [0; 320]
    u64 seed = 11
    var ok = true
    var weight = 0
    for weight < 256 {
        var count = 0
        for count <= 70 {
            seed = seed * 6364136223846793005 + 1442695040888963407
            var color = (seed >> 32) as u32
            var keep = count % 2
            var rows = 1 + (weight + count) % 4
            var stride = 80
            var i = 0
            for i < 320 {
                seed = seed * 6364136223846793005 + 1442695040888963407
                var v = (seed >> 32) as u32
                if i % 7 == 0 { v = 0xffffffff }
                if i % 11 == 0 { v = 0 }
                px[i] = v
                want[i] = v
                if i % stride < count && i / stride < rows {
                    want[i] = 0
                    var shift = 0 as u32
                    for shift < 32 {
                        var over = (color >> shift) & 255
                        var w = weight as u32
                        if shift == 24 {
                            over = 255
                            if keep == 0 { w = 255 }
                        }
                        want[i] = want[i] | (((over * w + ((v >> shift) & 255) * (255 - w) + 128) * 257 >> 16) << shift)
                        shift += 8
                    }
                }
                i += 1
            }
            r.mix_rows(&px[0] as anyptr, count, color, weight as u32, keep, rows, stride * 4)
            i = 0
            for i < 320 {
                if px[i] != want[i] { ok = false }
                i += 1
            }
            count += 1
        }
        weight += 1
    }
    check(ok, 'mix_rows matches the plain arithmetic')
}

fn main() {
    test_mix_rows()
    test_fade_row()
    test_clipped_subpixel()
    test_subpixel_widths()
    test_layered_stream()
    test_move_stream()
    test_clipped_coverage()
    test_row_kernels()
    test_rounded_edge_span()
    test_hash_spans()
    [u32; 11] px = [0,0,0,0,0,0,0,0,0,0,0]
    var n = r.fill_u32(&px[0] as anyptr, 10, 0x11223344)
    check(n == 10, 'fill_u32 returns count')
    check(px[0] == 0x11223344 && px[3] == 0x11223344 && px[4] == 0x11223344, 'fill_u32 vector groups')
    check(px[7] == 0x11223344 && px[8] == 0x11223344 && px[9] == 0x11223344, 'fill_u32 scalar tail')
    check(px[10] == 0, 'fill_u32 writes exactly count')
    var one = r.fill_u32(&px[0] as anyptr, 1, 0xaabbccdd)
    check(one == 1 && px[0] == 0xaabbccdd, 'fill_u32 count 1')
    var zero = r.fill_u32(&px[0] as anyptr, 0, 0)
    check(zero == 0, 'fill_u32 zero')
    [u32; 4] mix = [0xff000000, 0xffffffff, 0xff123456, 0xffabcdef]
    var expect0 = r.mix_pixel(mix[0], 0x80ff8040, 128)
    var expect1 = r.mix_pixel(mix[1], 0x80ff8040, 128)
    var m = r.mix_span(&mix[0] as anyptr, 4, 0x80ff8040, 128, 0)
    check(m == 4 && mix[0] == expect0 && mix[1] == expect1, 'asm mix_span matches mix_pixel')
    [u32; 2] amix = [0x80123456, 0xffabcdef]
    var aexpect = r.mix_pixel_alpha(amix[0], 0x80ff8040, 128)
    var am = r.mix_span(&amix[0] as anyptr, 2, 0x80ff8040, 128, 1)
    check(am == 2 && amix[0] == aexpect, 'asm mix_span keep_alpha matches mix_pixel_alpha')
    var mz = r.mix_span(&mix[0] as anyptr, 0, 0x80ff8040, 128, 0)
    check(mz == 0, 'asm mix_span zero')
    println('asm tests:', g_pass, 'passed,', g_fail, 'failed')
}
