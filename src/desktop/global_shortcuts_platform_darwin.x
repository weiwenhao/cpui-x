#!target darwin
mod desktop

import libc
import allocator as ac
import cpui.src.core

// Port of cpui-desktop/src/global_shortcuts/platform/macos.rs: Carbon hot keys, which the system
// reports to a handler on the application's event target, on the main thread. A character key
// is found in the current ASCII-capable keyboard layout (Text Input Services).

#linkid dlopen
fn gs_dlopen(anyptr path, i32 mode):anyptr
#linkid dlsym
fn gs_dlsym(anyptr handle, anyptr name):anyptr
#linkid pthread_main_np
fn gs_main_np():i32

type gs_closure_t = struct {
    anyptr addr
    anyptr env
}

type gs_target_fn_t = fn():anyptr
type gs_install_fn_t = fn(anyptr, anyptr, u32, anyptr, anyptr, anyptr):i32
type gs_remove_fn_t = fn(anyptr):i32
type gs_register_fn_t = fn(u32, u32, u64, anyptr, u32, anyptr):i32
type gs_param_fn_t = fn(anyptr, u32, u32, anyptr, u32, anyptr, anyptr):i32
type gs_copy_source_fn_t = fn():anyptr
type gs_property_fn_t = fn(anyptr, anyptr):anyptr
type gs_translate_fn_t = fn(anyptr, u16, u16, u32, u32, u32, anyptr, u64, anyptr, anyptr):i32
type gs_kbd_type_fn_t = fn():u8

// 'cpui', the signature of this library's hot keys.
const GS_SIGNATURE = 0x63707569
// kEventClassKeyboard and kEventHotKeyPressed.
const GS_CLASS_KEYBOARD = 0x6b657962
const GS_HOT_KEY_PRESSED = 5
// kEventParamDirectObject and typeEventHotKeyID.
const GS_PARAM_DIRECT_OBJECT = 0x2d2d2d2d
const GS_TYPE_HOT_KEY_ID = 0x686b6964
// eventNotHandledErr and eventHotKeyExistsErr.
const GS_NOT_HANDLED = -9874
const GS_EXISTS = -9878
// cmdKey, shiftKey, optionKey and controlKey.
const GS_CMD = 256
const GS_SHIFT = 512
const GS_OPTION = 2048
const GS_CONTROL = 4096
const GS_INBOX = 64

int g_gs_state = 0
u64 g_gs_carbon = 0
u64 g_gs_handler = 0
u32 g_gs_next = 1
// Hot key ids pressed, oldest first, not yet taken.
[u32; 64] g_gs_pressed = []
int g_gs_pressed_n = 0
// The waker, the element of a vec of one kept for good; 0 without.
u64 g_gs_waker_cell = 0

fn gs_cstr(string s):anyptr {
    var c = s.to_cstr()
    return c as anyptr
}

fn gs_sym(string name):anyptr {
    return gs_dlsym(-2 as anyptr, gs_cstr(name))
}

fn gs_init():bool {
    if g_gs_state == 1 { return true }
    if g_gs_state == -1 { return false }
    g_gs_state = -1
    var carbon = gs_dlopen(gs_cstr('/System/Library/Frameworks/Carbon.framework/Carbon'), 2)
    if carbon == (0 as anyptr) { return false }
    g_gs_carbon = carbon as u64
    if gs_sym('RegisterEventHotKey') == (0 as anyptr) { return false }
    g_gs_state = 1
    return true
}

fn gs_app_target():anyptr {
    var c = gs_closure_t{addr: gs_sym('GetApplicationEventTarget')}
    var f = (&c as anyptr) as gs_target_fn_t
    return f()
}

pub fn gs_is_apple():bool { return true }

// pressed: the hot key's id, if it is one of ours, is queued for events.
fn gs_pressed(anyptr call, anyptr event, anyptr data):i32 {
    [u32; 2] id = []
    var c = gs_closure_t{addr: gs_sym('GetEventParameter')}
    var f = (&c as anyptr) as gs_param_fn_t
    var status = f(event, GS_PARAM_DIRECT_OBJECT as u32, GS_TYPE_HOT_KEY_ID as u32, 0 as anyptr, 8 as u32, 0 as anyptr, &id[0] as anyptr)
    if status != 0 || id[0] != (GS_SIGNATURE as u32) { return GS_NOT_HANDLED as i32 }
    if g_gs_pressed_n >= GS_INBOX { return GS_NOT_HANDLED as i32 }
    g_gs_pressed[g_gs_pressed_n] = id[1]
    g_gs_pressed_n += 1
    if g_gs_waker_cell != 0 { (*(g_gs_waker_cell as anyptr as ptr<core.waker_t>)).wake() }
    return 0
}

// Backend::new: made on the main thread, with a handler for hot keys pressed.
fn gs_backend_new(string app_id):desktop_error_t {
    if gs_main_np() != 1 { return desktop_error_t{kind: DESKTOP_ERROR_UNAVAILABLE, message: 'global shortcuts on macOS are made on the main thread'} }
    if !gs_init() { return desktop_error_t{kind: DESKTOP_ERROR_UNAVAILABLE, message: 'no Carbon'} }
    if g_gs_handler != 0 { return desktop_error_t{kind: -1} }
    [u32; 2] types = []
    types[0] = GS_CLASS_KEYBOARD as u32
    types[1] = GS_HOT_KEY_PRESSED as u32
    u64 handler = 0
    var c = gs_closure_t{addr: gs_sym('InstallEventHandler')}
    var f = (&c as anyptr) as gs_install_fn_t
    var status = f(gs_app_target(), libc.to_cfn(gs_pressed as anyptr), 1 as u32, &types[0] as anyptr, 0 as anyptr, &handler as anyptr)
    if status != 0 { return desktop_error_t{kind: DESKTOP_ERROR_UNAVAILABLE, message: 'the system refused an event handler'} }
    g_gs_handler = handler
    return desktop_error_t{kind: -1}
}

// key_code: the virtual key code of a named key, or of a character in the layout; -1 if none.
fn gs_key_code(gs_target_t target):int {
    if !target.named { return gs_layout_code(target.ch) }
    var key = target.key
    if key == core.KEY_ENTER { return 36 }
    if key == core.KEY_TAB { return 48 }
    if key == core.KEY_SPACE { return 49 }
    if key == core.KEY_BACKSPACE { return 51 }
    if key == core.KEY_ESCAPE { return 53 }
    if key == core.KEY_INSERT { return 114 }
    if key == core.KEY_HOME { return 115 }
    if key == core.KEY_PAGE_UP { return 116 }
    if key == core.KEY_DELETE { return 117 }
    if key == core.KEY_END { return 119 }
    if key == core.KEY_PAGE_DOWN { return 121 }
    if key == core.KEY_LEFT { return 123 }
    if key == core.KEY_RIGHT { return 124 }
    if key == core.KEY_DOWN { return 125 }
    if key == core.KEY_UP { return 126 }
    [int; 12] f_keys = [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111]
    if key >= core.KEY_F1 && key <= core.KEY_F12 { return f_keys[key - core.KEY_F1] }
    return -1
}

// layout_code: the key that types `c` without modifiers in the current ASCII-capable layout.
fn gs_layout_code(int c):int {
    var copy = gs_sym('TISCopyCurrentASCIICapableKeyboardLayoutInputSource')
    var property = gs_sym('TISGetInputSourceProperty')
    var key_at = gs_sym('kTISPropertyUnicodeKeyLayoutData')
    var bytes_of = gs_sym('CFDataGetBytePtr')
    var kbd_type = gs_sym('LMGetKbdType')
    var translate = gs_sym('UCKeyTranslate')
    var release = gs_sym('CFRelease')
    if copy == (0 as anyptr) || property == (0 as anyptr) || key_at == (0 as anyptr) || bytes_of == (0 as anyptr) || kbd_type == (0 as anyptr) || translate == (0 as anyptr) || release == (0 as anyptr) { return -1 }
    var cc = gs_closure_t{addr: copy}
    var copy_fn = (&cc as anyptr) as gs_copy_source_fn_t
    var source = copy_fn()
    if source == (0 as anyptr) { return -1 }
    var pc = gs_closure_t{addr: property}
    var property_fn = (&pc as anyptr) as gs_property_fn_t
    var data = property_fn(source, *(key_at as ptr<anyptr>))
    var found = -1
    if data != (0 as anyptr) {
        var bc = gs_closure_t{addr: bytes_of}
        var bytes_fn = (&bc as anyptr) as gs_property_fn_t
        var layout = bytes_fn(data, 0 as anyptr)
        var kc = gs_closure_t{addr: kbd_type}
        var kbd_fn = (&kc as anyptr) as gs_kbd_type_fn_t
        var keyboard = kbd_fn() as u32
        var tc = gs_closure_t{addr: translate}
        var translate_fn = (&tc as anyptr) as gs_translate_fn_t
        var code = 0
        for code < 128 {
            u32 dead = 0
            u64 length = 0
            [u16; 4] text = []
            // kUCKeyActionDown, no modifiers, kUCKeyTranslateNoDeadKeysMask.
            var status = translate_fn(layout, code as u16, 0 as u16, 0 as u32, keyboard, 1 as u32, &dead as anyptr, 4 as u64, &length as anyptr, &text[0] as anyptr)
            if status == 0 && length == 1 && text[0] as int == c {
                found = code
                break
            }
            code += 1
        }
    }
    var rc = gs_closure_t{addr: release}
    var release_fn = (&rc as anyptr) as gs_remove_fn_t
    release_fn(source)
    return found
}

// Backend::register: the id and the system's hot key, or why not.
fn gs_backend_register(gs_target_t target, string description):(desktop_error_t, u32, u64) {
    var code = gs_key_code(target)
    if code < 0 { return (desktop_error_t{kind: DESKTOP_ERROR_UNSUPPORTED}, 0 as u32, 0 as u64) }
    u32 mods = 0
    if target.mods.cmd { mods = mods | (GS_CMD as u32) }
    if target.mods.ctrl { mods = mods | (GS_CONTROL as u32) }
    if target.mods.alt { mods = mods | (GS_OPTION as u32) }
    if target.mods.shift { mods = mods | (GS_SHIFT as u32) }
    var id = g_gs_next
    u64 hot_key = 0
    // EventHotKeyID { signature, id }, passed in one register.
    var hot_id = (GS_SIGNATURE as u64) | ((id as u64) << 32)
    var c = gs_closure_t{addr: gs_sym('RegisterEventHotKey')}
    var f = (&c as anyptr) as gs_register_fn_t
    var status = f(code as u32, mods, hot_id, gs_app_target(), 0 as u32, &hot_key as anyptr)
    if status == GS_EXISTS { return (desktop_error_t{kind: DESKTOP_ERROR_TAKEN}, 0 as u32, 0 as u64) }
    if status != 0 { return (desktop_error_t{kind: DESKTOP_ERROR_UNAVAILABLE, message: 'the system refused the shortcut'}, 0 as u32, 0 as u64) }
    g_gs_next = id + 1
    return (desktop_error_t{kind: -1}, id, hot_key)
}

fn gs_backend_unregister(u64 hot_key):void {
    if hot_key == 0 { return }
    var c = gs_closure_t{addr: gs_sym('UnregisterEventHotKey')}
    var f = (&c as anyptr) as gs_remove_fn_t
    f(hot_key as anyptr)
}

fn gs_backend_take():vec<u32> {
    var out = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    var i = 0
    for i < g_gs_pressed_n {
        out.push(g_gs_pressed[i])
        i += 1
    }
    g_gs_pressed_n = 0
    return out
}

fn gs_backend_wake_with(core.waker_t waker):void {
    if g_gs_waker_cell != 0 { return }
    var cell = vec<core.waker_t>.alloc(&ac.heap, waker, 1)
    g_gs_waker_cell = &cell[0] as anyptr as u64
}

fn gs_backend_drop():void {
    if g_gs_handler == 0 { return }
    var c = gs_closure_t{addr: gs_sym('RemoveEventHandler')}
    var f = (&c as anyptr) as gs_remove_fn_t
    f(g_gs_handler as anyptr)
    g_gs_handler = 0
    g_gs_waker_cell = 0
}
