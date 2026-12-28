mod core

import libc

// Environment-gated visible-window path. Default remains hidden/headless.
//   CPUI_SHOW_WINDOW=1 / true / yes / on  -> make an existing native window visible
//   CPUI_HEADLESS=1 (or any truthy value) -> force hidden even if SHOW_WINDOW is set
// Tests stay hidden by leaving both unset.

pub fn app_runner_env_show_window_value(string value):bool {
    if value.len() == 0 { return false }
    if value == '0' { return false }
    if value == 'false' { return false }
    if value == 'FALSE' { return false }
    if value == 'False' { return false }
    if value == 'no' { return false }
    if value == 'off' { return false }
    return true
}

fn app_runner_env_byte(ptr<u8> p, int at):int {
    return *( (p as anyptr as int + at) as anyptr as ptr<u8> ) as int
}

fn app_runner_env_eq_ci(anyptr raw, string known):bool {
    if raw == (0 as anyptr) { return false }
    var p = (raw as anyptr) as ptr<u8>
    var n = 0
    for n < known.len() {
        var c = app_runner_env_byte(p, n)
        if c == 0 { return false }
        if c >= 65 && c <= 90 { c = c + 32 }
        var k = known[n] as int
        if k >= 65 && k <= 90 { k = k + 32 }
        if c != k { return false }
        n += 1
    }
    return app_runner_env_byte(p, known.len()) == 0
}

fn app_runner_env_raw_truthy(anyptr raw):bool {
    if raw == (0 as anyptr) { return false }
    var p = (raw as anyptr) as ptr<u8>
    if app_runner_env_byte(p, 0) == 0 { return false }
    if app_runner_env_eq_ci(raw, '0') { return false }
    if app_runner_env_eq_ci(raw, 'false') { return false }
    if app_runner_env_eq_ci(raw, 'no') { return false }
    if app_runner_env_eq_ci(raw, 'off') { return false }
    return true
}

pub fn app_runner_env_visible_window():bool {
    [u8; 14] hname = [67, 80, 85, 73, 95, 72, 69, 65, 68, 76, 69, 83, 83, 0]
    var hraw = libc.getenv(&hname[0] as anyptr as libc.cstr)
    if app_runner_env_raw_truthy(hraw as anyptr) { return false }
    [u8; 17] sname = [67, 80, 85, 73, 95, 83, 72, 79, 87, 95, 87, 73, 78, 68, 79, 87, 0]
    var sraw = libc.getenv(&sname[0] as anyptr as libc.cstr)
    return app_runner_env_raw_truthy(sraw as anyptr)
}

// Explicit show action, only when the environment asks for it. Returns true
// when the window is now visible (or was already visible).
pub fn app_runner_native_t.apply_env_visibility(*self):bool {
    if !app_runner_env_visible_window() { return false }
    if !self.has_window { return false }
    if self.window_visible { return true }
    if !platform_native_window_show(self.handle) { return false }
    self.window_visible = true
    self.runner.window_open = true
    self.runner.window_visible = true
    self.runner.ui.ctx.repaint = true
    return true
}
