import cpui.render as render
import cpui.core as core

fn bits(f32 v):u32 {
    var x = v
    var p = &x as anyptr
    return *(p as ptr<u32>)
}

fn run(string name, string path, [f32; 16] sizes) {
    var fset = render.font_set_default()
    if path.len() > 0 {
        fset.ui.push(render.font_spec_path(path))
        fset.mono.push(render.font_spec_path(path))
    }
    var res = core.native_font_resources_load_set('appkit-dynamic', fset)
    var system = res.system
    var i = 0
    for i < 16 {
        var k = 0
        for k < 2 {
            var kind = render.FONT_KIND_UI
            var kn = 'ui'
            if k == 1 {
                kind = render.FONT_KIND_MONO
                kn = 'mono'
            }
            var m = system.metrics_loaded_ref(kind, 0, sizes[i])
            println(name, '|', kn, '|', sizes[i], '|', bits(m.ascent), '|', bits(m.descent), '|', bits(m.cell), '|', bits(m.x_height), '|', bits(m.cap_height))
            k += 1
        }
        i += 1
    }
}

fn main() {
    [f32; 16] sizes = [6.0, 9.0, 11.0, 12.0, 13.0, 14.0, 15.5, 17.0, 20.0, 24.0, 28.0, 36.0, 48.0, 64.0, 100.0, 300.0]
    run('default', '', sizes)
    run('newyork', '/System/Library/Fonts/NewYork.ttf', sizes)
    run('skia', '/System/Library/Fonts/Supplemental/Skia.ttf', sizes)
    run('kohinoor', '/System/Library/Fonts/KohinoorGujarati.ttc', sizes)
    run('stix', '/System/Library/Fonts/Supplemental/STIXIntUpSmReg.otf', sizes)
    run('optima', '/System/Library/Fonts/Optima.ttc', sizes)
    run('charter', '/System/Library/Fonts/Supplemental/Charter.ttc', sizes)
    run('corsiva', '/System/Library/Fonts/Supplemental/Corsiva.ttc', sizes)
    run('kokonor', '/System/Library/Fonts/Supplemental/Kokonor.ttf', sizes)
    run('courier', '/System/Library/Fonts/Courier.ttc', sizes)
    run('nastaleeq', '/System/Library/Fonts/DecoTypeNastaleeqUrdu.ttc', sizes)
    run('trebuchet', '/System/Library/Fonts/Supplemental/Trebuchet MS.ttf', sizes)
    run('symbol', '/System/Library/Fonts/Symbol.ttf', sizes)
    run('cjksym', '/System/Library/Fonts/CJKSymbolsFallback.ttc', sizes)
    run('lastresort', '/System/Library/Fonts/LastResort.otf', sizes)
    run('sfindia', '/System/Library/Fonts/SFIndia.ttc', sizes)
    run('thonburi', '/System/Library/Fonts/ThonburiUI.ttc', sizes)
}
