import allocator as ac
import cpui.src.core
import libc

// For scripts/test-wayland.sh: a window that watches the clipboard and says what other programs copy; a click copies an image, the next
// one files, and the next one a text.

fn read(int what):string {
    var fd = core.platform_native_clipboard_open(what)
    if fd < 0 { return 'nothing' }
    [u8; 256] bytes = []
    var n = 0
    for true {
        var got = libc.read(fd, &bytes[n] as anyptr, (256 - n) as u64) as int
        if got <= 0 { break }
        n += got
    }
    libc.close(fd)
    return string.alloc(&ac.heap, &bytes[0] as anyptr, n)
}

fn main() {
    var window = core.platform_native_window_create_styled(200, 100, false, false, false).handle
    core.platform_native_window_show(window)
    println('told of all', core.platform_native_watch_clipboard(true))
    var clicks = 0
    var image = core.clipboard_image_none()
    for true {
        core.platform_native_wait_events(5000)
        core.platform_native_pump()
        for true {
            var ev = core.platform_native_poll_event()
            if ev.kind == core.PLATFORM_NATIVE_EVENT_NONE { break }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_CLOSE {
                core.platform_native_watch_clipboard(false)
                return
            }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_PAINT {
                var to = core.platform_native_present_begin(window, 200, 100)
                core.platform_native_present_damage(window, 0, 0, 200, 100)
                core.platform_native_present_end(window, to.index)
            }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_CLIPBOARD {
                if core.platform_native_clipboard_has(core.PLATFORM_CLIPBOARD_SECRET) {
                    println('a secret')
                    continue
                }
                if core.platform_native_clipboard_has(core.PLATFORM_CLIPBOARD_FILES) { println('files', read(core.PLATFORM_CLIPBOARD_FILES)) }
                var got = core.platform_native_clipboard_image()
                if got.ok {
                    println('image', got.image.width, got.image.height)
                    image = got.image
                }
                var (some, text) = core.platform_native_clipboard_text()
                if some { println('text', text) }
            }
            if ev.kind == core.PLATFORM_NATIVE_EVENT_MOUSE_DOWN {
                clicks += 1
                if clicks == 1 { core.platform_native_set_clipboard_image(image) } else if clicks == 2 { core.platform_native_set_clipboard_files('file:///a%20b\r\nfile:///c\r\n', '/a b\n/c') } else { core.platform_native_set_clipboard_text('own') }
            }
        }
    }
}
