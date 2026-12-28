import cpui.render as r
import allocator as ac
import libc

fn q(f32 v):int {
    var d = (v as f64) * (65536.0 as f64)
    if d < (0.0 as f64) { return -(((-d) + (0.5 as f64)) as int) }
    return (d + (0.5 as f64)) as int
}

fn open(string path, int index):r.font_sfnt_t {
    var file = libc.fopen(path.to_cstr(), 'rb'.to_cstr())
    libc.fseek(file, 0 as i64, libc.SEEK_END)
    var length = libc.ftell(file) as int
    libc.fseek(file, 0 as i64, libc.SEEK_SET)
    var bytes = vec<u8>.alloc(&ac.heap, 0 as u8, length)
    libc.fread(&bytes[0] as anyptr, 1 as u64, length as u64, file)
    libc.fclose(file)
    return r.font_sfnt_open(&bytes[0] as anyptr, length, index as u32)
}

fn label(int si):string {
    if si == 0 { return '0' }
    if si == 1 { return '13' }
    if si == 2 { return '16' }
    return '31.5'
}

fn size(int si):f32 {
    if si == 0 { return 0.0 as f32 }
    if si == 1 { return 13.0 as f32 }
    if si == 2 { return 16.0 as f32 }
    return 31.5 as f32
}

fn cmds(string path, int index, string tag, r.font_coords_t coords, int lo, int hi, int step) {
    var f = open(path, index)
    var top = hi
    var si = 0
    for si < 4 {
        var g = lo
        for g <= top {
            var got = r.font_cff_commands_at(f, g as u16, size(si), coords)
            print(tag, '|', label(si), '|', g, '|')
            if !got.ok {
                print('NONE')
            } else {
                var i = 0
                for i < got.commands.len() {
                    var c = got.commands[i]
                    if i > 0 { print(';') }
                    if c.kind == r.OUTLINE_CMD_MOVE { print('M ', q(c.x0), ' ', q(c.y0)) }
                    if c.kind == r.OUTLINE_CMD_LINE { print('L ', q(c.x0), ' ', q(c.y0)) }
                    if c.kind == r.OUTLINE_CMD_CUBIC { print('C ', q(c.x0), ' ', q(c.y0), ' ', q(c.x1), ' ', q(c.y1), ' ', q(c.x2), ' ', q(c.y2)) }
                    if c.kind == r.OUTLINE_CMD_CLOSE { print('Z') }
                    i += 1
                }
            }
            print('\n')
            got.commands.deinit()
            g += step
        }
        si += 1
    }
}

fn masks(string path, int index, string tag, r.font_coords_t coords, int lo, int hi, int step) {
    var f = open(path, index)
    var top = hi
    var si = 1
    for si < 4 {
        var g = lo
        for g <= top {
            var ppem = size(si)
            var o = r.font_cff_outline_px_at(f, g as u16, coords, ppem)
            var params = r.outline_raster_params_default(ppem)
            var rr = r.outline_rasterize(o.value, params)
            var s = rr.sprite
            print(tag, '|', label(si), '|', g, '|', s.width, ' ', s.height, ' ', s.left, ' ', s.top, '|')
            var i = 0
            var s1 = 0
            var s2 = 0
            var nz = 0
            for i < s.data.len() {
                var v = s.data[i] as int
                s1 += v
                s2 += ((i * 31) % 1000003 + 1) * v
                if v != 0 { nz += 1 }
                i += 1
            }
            print(s1, ' ', s2, ' ', nz, '\n')
            g += step
        }
        si += 1
    }
}

fn advs(string path, int index, string tag, r.font_coords_t coords, int lo, int hi, int step) {
    var f = open(path, index)
    var top = hi
    var g = lo
    for g <= top {
        println(tag, '|', g, '|', q(r.font_var_advance(f, g as u16, coords)))
        g += step
    }
}

fn main() {
    var c = r.font_coords_t{}
    c = r.font_coords_t{}
    c.count = 0
    cmds('/System/Library/Fonts/LastResort.otf', 0, 'lr', c, 0, 7, 1)
    c = r.font_coords_t{}
    c.count = 0
    masks('/System/Library/Fonts/LastResort.otf', 0, 'masklr', c, 0, 7, 1)
    c = r.font_coords_t{}
    c.count = 0
    cmds('/System/Library/Fonts/Supplemental/Tamil Sangam MN.ttc', 0, 'tam0', c, 0, 1522, 1)
    c = r.font_coords_t{}
    c.count = 0
    cmds('/System/Library/Fonts/Supplemental/Tamil Sangam MN.ttc', 1, 'tam1', c, 0, 1522, 1)
    c = r.font_coords_t{}
    c.count = 0
    cmds('/System/Library/Fonts/Supplemental/Tamil Sangam MN.ttc', 2, 'tam2', c, 0, 1522, 1)
    c = r.font_coords_t{}
    c.count = 0
    cmds('/System/Library/Fonts/Supplemental/Tamil Sangam MN.ttc', 3, 'tam3', c, 0, 1522, 1)
    c = r.font_coords_t{}
    c.count = 0
    masks('/System/Library/Fonts/Supplemental/Tamil Sangam MN.ttc', 0, 'masktam0', c, 0, 1522, 1)
    c = r.font_coords_t{}
    c.count = 0
    masks('/System/Library/Fonts/Supplemental/Tamil Sangam MN.ttc', 3, 'masktam3', c, 0, 1522, 7)
    c = r.font_coords_t{}
    c.count = 0
    cmds('/System/Library/AssetsV2/com_apple_MobileAsset_Font8/5f4c23e4a0c7b70597730d79e252955e973ead7d.asset/AssetData/BiauKai.ttc', 0, 'bk0_a', c, 0, 300, 1)
    c = r.font_coords_t{}
    c.count = 0
    cmds('/System/Library/AssetsV2/com_apple_MobileAsset_Font8/5f4c23e4a0c7b70597730d79e252955e973ead7d.asset/AssetData/BiauKai.ttc', 0, 'bk0_b', c, 301, 28806, 97)
    c = r.font_coords_t{}
    c.count = 0
    cmds('/System/Library/AssetsV2/com_apple_MobileAsset_Font8/5f4c23e4a0c7b70597730d79e252955e973ead7d.asset/AssetData/BiauKai.ttc', 1, 'bk1_a', c, 0, 300, 1)
    c = r.font_coords_t{}
    c.count = 0
    cmds('/System/Library/AssetsV2/com_apple_MobileAsset_Font8/5f4c23e4a0c7b70597730d79e252955e973ead7d.asset/AssetData/BiauKai.ttc', 1, 'bk1_b', c, 301, 28806, 97)
    c = r.font_coords_t{}
    c.count = 0
    masks('/System/Library/AssetsV2/com_apple_MobileAsset_Font8/5f4c23e4a0c7b70597730d79e252955e973ead7d.asset/AssetData/BiauKai.ttc', 0, 'maskbk0', c, 0, 28806, 293)
    c = r.font_coords_t{}
    c.count = 0
    cmds('/System/Library/AssetsV2/com_apple_MobileAsset_Font8/86ba2c91f017a3749571a82f2c6d890ac7ffb2fb.asset/AssetData/PingFang.ttc', 0, 'pf0_a', c, 0, 200, 1)
    c = r.font_coords_t{}
    c.count = 0
    cmds('/System/Library/AssetsV2/com_apple_MobileAsset_Font8/86ba2c91f017a3749571a82f2c6d890ac7ffb2fb.asset/AssetData/PingFang.ttc', 0, 'pf0_b', c, 201, 49533, 211)
    c = r.font_coords_t{}
    c.count = 0
    cmds('/System/Library/AssetsV2/com_apple_MobileAsset_Font8/86ba2c91f017a3749571a82f2c6d890ac7ffb2fb.asset/AssetData/PingFang.ttc', 5, 'pf5_a', c, 0, 200, 1)
    c = r.font_coords_t{}
    c.count = 0
    cmds('/System/Library/AssetsV2/com_apple_MobileAsset_Font8/86ba2c91f017a3749571a82f2c6d890ac7ffb2fb.asset/AssetData/PingFang.ttc', 5, 'pf5_b', c, 201, 49533, 211)
    c = r.font_coords_t{}
    c.count = 0
    cmds('/System/Library/AssetsV2/com_apple_MobileAsset_Font8/86ba2c91f017a3749571a82f2c6d890ac7ffb2fb.asset/AssetData/PingFang.ttc', 11, 'pf11_a', c, 0, 200, 1)
    c = r.font_coords_t{}
    c.count = 0
    cmds('/System/Library/AssetsV2/com_apple_MobileAsset_Font8/86ba2c91f017a3749571a82f2c6d890ac7ffb2fb.asset/AssetData/PingFang.ttc', 11, 'pf11_b', c, 201, 49533, 211)
    c = r.font_coords_t{}
    c.count = 0
    cmds('/System/Library/AssetsV2/com_apple_MobileAsset_Font8/86ba2c91f017a3749571a82f2c6d890ac7ffb2fb.asset/AssetData/PingFang.ttc', 23, 'pf23_a', c, 0, 200, 1)
    c = r.font_coords_t{}
    c.count = 0
    cmds('/System/Library/AssetsV2/com_apple_MobileAsset_Font8/86ba2c91f017a3749571a82f2c6d890ac7ffb2fb.asset/AssetData/PingFang.ttc', 23, 'pf23_b', c, 201, 49533, 211)
    c = r.font_coords_t{}
    c.count = 0
    masks('/System/Library/AssetsV2/com_apple_MobileAsset_Font8/86ba2c91f017a3749571a82f2c6d890ac7ffb2fb.asset/AssetData/PingFang.ttc', 0, 'maskpf0', c, 0, 49533, 397)
    c = r.font_coords_t{}
    c.count = 0
    masks('/System/Library/AssetsV2/com_apple_MobileAsset_Font8/86ba2c91f017a3749571a82f2c6d890ac7ffb2fb.asset/AssetData/PingFang.ttc', 23, 'maskpf23', c, 5, 49533, 499)
}
