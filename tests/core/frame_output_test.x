import cpui.src.core
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var o = core.frame_output_new()
    check(!o.drawn && !o.repaint && !o.quit, 'FrameOutput default flags')
    o.drawn = true; o.repaint = true; o.has_title = true; o.title = 'hello'
    check(o.drawn && o.repaint && o.has_title && o.title == 'hello', 'FrameOutput scalar fields')
    o.has_ime_area = true; o.ime_area = r.rect_new(1.0, 2.0, 3.0, 4.0)
    o.has_window_size = true; o.window_w = 800.0; o.window_h = 600.0
    check(o.ime_area.x == 1.0 && o.window_w == 800.0, 'FrameOutput rect/size optionals')
    o.has_fullscreen = true; o.fullscreen = true; o.has_window_maximized = true; o.window_maximized = false
    check(o.fullscreen && !o.window_maximized, 'FrameOutput boolean optionals')
    o.has_attention = true; o.attention_has = true; o.attention = core.ATTENTION_CRITICAL
    check(o.has_attention && o.attention_has && o.attention == core.ATTENTION_CRITICAL, 'FrameOutput nested attention option')
    o.has_clipboard = true; o.clipboard = 'text'
    check(o.clipboard == 'text', 'FrameOutput clipboard text')
    o.has_drag_out = true; o.drag_out = core.drag_out_text('drag me')
    check(o.has_drag_out && o.drag_out.as_text() == 'drag me', 'FrameOutput drag_out option uses DragOut')
    println('core_frame_output tests:', g_pass, 'passed,', g_fail, 'failed')
}
