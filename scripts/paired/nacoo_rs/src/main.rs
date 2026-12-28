//! `examples/nacoo/main.x` line by line in Rust: a launcher in the style of macOS Spotlight. It reads the same list
//! of apps (`examples/nacoo/prep.sh`) and takes the same environment variables.
//!
//! SNAPSHOT=out.png QUERY=snipaste ./nacoo-rs     draws one frame to a PNG instead of a window
//! BENCH=1 ./nacoo-rs                               types and chooses without a window and tells the times

use std::process::Command;
use std::time::{Duration, Instant};

use cpui::{App, Bitmap, Color, Context, IconName, Input, Key, Offscreen, Options, Response, Theme, Ui};

const WIDTH: f32 = 640.0;
const HEIGHT: f32 = 468.0;
const HEADER: f32 = 56.0;
const ROW: f32 = 56.0;
// The icons' pictures leave a margin inside them, as the system draws them.
const ROW_ICON: f32 = 36.0;
const HEAD_ICON: f32 = 32.0;
const QUERY_PX: f32 = 26.0;

struct Entry {
    name: String,
    path: String,
    /// Lowercase ASCII, for matching.
    lower: String,
    bundle_lower: String,
    icon: Option<Bitmap>,
}

struct Nacoo {
    apps: Vec<Entry>,
    /// Indices into `apps`, in the order they are listed.
    shown: Vec<usize>,
    query: String,
    /// The query `shown` was made for.
    seen: Option<String>,
    selected: usize,
    scroll_selected: bool,
    hover: Option<(f32, f32)>,
    /// Frames until the window gets the system's shadow; `None` when it has it or takes none.
    shadow_in: Option<u32>,
}

fn env_or(name: &str, fallback: &str) -> String {
    match std::env::var(name) {
        Ok(v) if !v.is_empty() => v,
        _ => fallback.to_owned(),
    }
}

// ---- The apps ----

fn load_apps(cache: &str) -> Vec<Entry> {
    let list = format!("{cache}/apps.tsv");
    let data = std::fs::read_to_string(&list).or_else(|_| {
        println!("listing the installed apps once, into {cache}");
        let prep = env_or("NACOO_PREP", "examples/nacoo/prep.sh");
        let _ = Command::new("zsh").arg(prep).arg(cache).status();
        std::fs::read_to_string(&list)
    });
    let Ok(data) = data else { return Vec::new() };
    let mut apps = Vec::new();
    // name \t path \t icon \n
    for line in data.lines() {
        let mut fields = line.split('\t');
        let (Some(name), Some(path)) = (fields.next(), fields.next()) else { continue };
        if name.is_empty() {
            continue;
        }
        let icon = fields.next().filter(|f| !f.is_empty());
        let icon = icon.and_then(|f| std::fs::read(f).ok()).and_then(|png| Bitmap::from_png(&png).ok());
        let base = path.rsplit('/').next().unwrap_or(path);
        let base = base.strip_suffix(".app").unwrap_or(base);
        apps.push(Entry {
            name: name.to_owned(),
            path: path.to_owned(),
            lower: name.to_ascii_lowercase(),
            bundle_lower: base.to_ascii_lowercase(),
            icon,
        });
    }
    apps
}

/// How well `app` matches the lowercase query `q`: 0 the name starts with it, 1 the bundle name does, 2 a word of the
/// name does, 3 it is somewhere in either.
fn rank(app: &Entry, q: &str) -> Option<u8> {
    if app.lower.starts_with(q) {
        return Some(0);
    }
    if app.bundle_lower.starts_with(q) {
        return Some(1);
    }
    let at = app.lower.find(q);
    if let Some(at) = at
        && matches!(app.lower.as_bytes()[at - 1], b' ' | b'-')
    {
        return Some(2);
    }
    (at.is_some() || app.bundle_lower.contains(q)).then_some(3)
}

impl Nacoo {
    /// The apps the query finds, best first; all of them by name for an empty query.
    fn refresh(&mut self) {
        let q = self.query.to_ascii_lowercase();
        let mut found: Vec<(u8, usize)> = Vec::new();
        for (i, app) in self.apps.iter().enumerate() {
            let r = if q.is_empty() { Some(0) } else { rank(app, &q) };
            if let Some(r) = r {
                found.push((r, i));
            }
        }
        found.sort_by(|&(ra, a), &(rb, b)| {
            let (a, b) = (&self.apps[a].lower, &self.apps[b].lower);
            let len = if q.is_empty() { std::cmp::Ordering::Equal } else { a.len().cmp(&b.len()) };
            ra.cmp(&rb).then(len).then_with(|| a.cmp(b))
        });
        self.shown.clear();
        self.shown.extend(found.iter().map(|&(_, i)| i));
        self.seen = Some(self.query.clone());
        self.selected = 0;
        self.scroll_selected = true;
    }

    fn open_selected(&self, reveal: bool) -> bool {
        let Some(&i) = self.shown.get(self.selected) else { return false };
        let mut cmd = Command::new("open");
        if reveal {
            cmd.arg("-R");
        }
        cmd.arg(&self.apps[i].path).status().is_ok_and(|s| s.success())
    }
}

// ---- The interface ----

fn gray(v: u32) -> Color {
    Color::hex(v * 0x10101)
}

fn keycap(ui: &mut Ui<'_>, label: &str) {
    ui.row().px(7.0).h(22.0).items_center().bg(gray(0xff)).rounded(6.0).children(|ui| {
        ui.text(label).text_size(13.0).text_color(gray(0x6e)).truncate();
    });
}

fn app_icon(ui: &mut Ui<'_>, app: &Entry, side: f32) {
    if let Some(icon) = &app.icon {
        ui.image(icon).size(side, side);
        return;
    }
    ui.row().w(side).h(side).rounded(side * 0.22).bg(gray(0xc8)).center().children(|ui| {
        ui.icon(IconName::Cube).size(side * 0.6).text_color(gray(0xff));
    });
}

impl Nacoo {
    fn row(&mut self, ui: &mut Ui<'_>, i: usize) {
        let app = &self.apps[self.shown[i]];
        let selected = i == self.selected;
        let bg = if selected { gray(0xdf) } else { gray(0xff).alpha(0.0) };
        let row = ui.row().w_fill().h_fill().mx(10.0).px(11.0).gap(14.0).items_center().rounded(24.0).bg(bg);
        let ((), r) = row.children_with_response(|ui| {
            app_icon(ui, app, ROW_ICON);
            ui.text(&app.name).text_size(17.0).text_color(gray(0x26)).truncate();
            ui.spacer();
            if selected {
                ui.text("在访达中显示").text_size(13.0).text_color(gray(0x8a)).truncate();
                keycap(ui, "tab");
            }
        });
        // The pointer chooses the row it moves onto, as Spotlight's does; a click opens it.
        let moved = ui.pointer() != self.hover;
        if r.hovered() && moved && !selected {
            self.selected = i;
        }
        if r.clicked() {
            self.selected = i;
            if self.open_selected(false) {
                ui.quit();
            }
        }
    }
}

impl App for Nacoo {
    fn ui(&mut self, ui: &mut Ui<'_>) {
        if self.seen.as_ref() != Some(&self.query) {
            self.refresh();
        }
        let n = self.shown.len();
        // Keys the list takes before the search field sees them.
        if ui.take_key(Key::Down) && self.selected + 1 < n {
            self.selected += 1;
            self.scroll_selected = true;
        }
        if ui.take_key(Key::Up) && self.selected > 0 {
            self.selected -= 1;
            self.scroll_selected = true;
        }
        if ui.take_key(Key::Enter) && self.open_selected(false) {
            ui.quit();
        }
        if ui.take_key(Key::Tab) {
            self.open_selected(true);
        }
        if ui.take_key(Key::Escape) {
            if self.query.is_empty() {
                ui.quit();
            } else {
                self.query.clear();
            }
        }
        let has_top = n > 0 && !self.query.is_empty();
        let top = self.shown.get(self.selected).copied().unwrap_or(0);
        // Spotlight completes the query with the rest of the chosen name, highlighted, then says what Return does; a
        // name that does not start with the query follows it instead.
        let mut completion = String::new();
        let mut then = String::new();
        if has_top {
            let app = &self.apps[top];
            if app.lower.starts_with(&self.query.to_ascii_lowercase()) {
                completion = app.name[self.query.len()..].to_owned();
                then = " — 打开".to_owned();
            } else {
                then = format!(" — {}", app.name);
            }
        }

        // The panel: the window is clear around its round corners.
        let mut list: Option<Response> = None;
        let panel = ui.column().fill().bg(gray(0xf6)).rounded(26.0).border(1.0, Color::hex(0).alpha(0.12));
        panel.overflow_hidden().children(|ui| {
            let header = ui.row().w_fill().h(HEADER).pl(20.0).pr(20.0).gap(12.0).items_center();
            header.drag_window().children(|ui| {
                ui.icon(IconName::Search).size(26.0).text_color(gray(0x70));
                let mut big = ui.theme();
                big.font_size = QUERY_PX;
                big.foreground = gray(0x3c);
                big.muted_foreground = gray(0xb4);
                // The query and its completion touch.
                ui.with_theme(big, |ui| {
                    ui.row().items_center().children(|ui| {
                        // As wide as what it shows, so that the completion follows the query.
                        let shown = if self.query.is_empty() { "聚焦搜索" } else { &self.query };
                        let range = ui.push_text(shown);
                        let wide = (ui.measure(range, QUERY_PX) + 1.0).min(440.0);
                        let input = ui.text_input(&mut self.query).bare().placeholder("聚焦搜索");
                        let field = input.autofocus().w(wide).response();
                        // As Spotlight's, the field keeps the keyboard: a click elsewhere does not take it.
                        if !field.focused() {
                            ui.focus(&field);
                        }
                        if has_top {
                            let rest = ui.row().h(32.0).pr(4.0).items_center().bg(gray(0xff)).rounded(8.0);
                            rest.children(|ui| {
                                if !completion.is_empty() {
                                    ui.text(&completion).text_size(QUERY_PX).text_color(gray(0x3c)).truncate();
                                }
                                ui.text(&then).text_size(17.0).text_color(gray(0xad)).truncate();
                            });
                        }
                    });
                });
                ui.spacer();
                if has_top {
                    app_icon(ui, &self.apps[top], HEAD_ICON);
                }
            });
            ui.row().w_fill().h(1.0).mx(20.0).bg(gray(0xdc));
            if n == 0 {
                ui.column().fill().center().children(|ui| {
                    ui.text("没有结果").text_size(15.0).text_color(gray(0x9a));
                });
                return;
            }
            ui.column().fill().pt(10.0).children(|ui| {
                list = Some(ui.list(n).row_height(ROW).fill().show(|ui, i| self.row(ui, i)));
            });
        });
        if self.scroll_selected
            && let Some(list) = &list
        {
            ui.scroll_to_row(list, self.selected);
            self.scroll_selected = false;
        }
        self.hover = ui.pointer();
        // CPUI keeps a clear window without the system's shadow; Spotlight's panel has one, which the system takes
        // from the panel's pixels once they are on the screen.
        if let Some(left) = self.shadow_in {
            if left == 0 {
                window_shadow();
                self.shadow_in = None;
            } else {
                self.shadow_in = Some(left - 1);
                ui.request_repaint();
            }
        }
    }
}

#[cfg(not(target_os = "macos"))]
fn window_shadow() {}

#[cfg(target_os = "macos")]
fn window_shadow() {
    use objc2::runtime::AnyObject;
    use objc2::{class, msg_send};
    // SAFETY: called on the main thread, in a frame of the app's window.
    unsafe {
        let app: *mut AnyObject = msg_send![class!(NSApplication), sharedApplication];
        let windows: *mut AnyObject = msg_send![app, windows];
        let count: usize = msg_send![windows, count];
        for i in 0..count {
            let window: *mut AnyObject = msg_send![windows, objectAtIndex: i];
            let _: () = msg_send![window, setHasShadow: true];
        }
    }
}

// ---- Running ----

fn theme() -> Theme {
    let mut t = Theme::light();
    // Clear outside the panel's corners.
    t.background = gray(0xff).alpha(0.0);
    t.selection = Color::hex(0xb3d7ff);
    t
}

fn write_png(path: &str, target: &Offscreen) -> bool {
    let snap = target.snapshot();
    let mut rgba = Vec::with_capacity(snap.pixels.len() * 4);
    for &p in snap.pixels.iter() {
        let a = (p >> 24) & 255;
        // Over a desktop gray, as the window shows over the desktop.
        let over = |c: u32| ((c + 0x9a * (255 - a) / 255) & 255) as u8;
        rgba.extend([over((p >> 16) & 255), over((p >> 8) & 255), over(p & 255), 255]);
    }
    std::fs::write(path, cpui_render::png::encode(snap.width, snap.height, &rgba)).is_ok()
}

// ---- Measuring ----

const BENCH_WARMUP: usize = 4;
const BENCH_STEPS: usize = 40;
const BENCH_ROUNDS: usize = 25;

/// The input of step `at` of a round, and what it is: 0 typing, 1 choosing with the keys, 2 with the pointer, 3 nothing.
fn bench_input(input: &mut Input, at: usize) -> usize {
    match at {
        0..6 => {
            input.text.push("safari".as_bytes()[at] as char);
            0
        }
        6..11 => {
            input.keys.push(Key::Backspace);
            0
        }
        11..23 => {
            input.keys.push(if at < 18 { Key::Down } else { Key::Up });
            1
        }
        23..35 => {
            input.pointer = Some((300.0, 80.0 + (at * 5 % 12) as f32 * 30.0));
            2
        }
        35 => {
            input.keys.push(Key::Escape);
            0
        }
        _ => 3,
    }
}

/// Rounds of the same input with a frame for each, timed one by one, but for the first; the nax program does the same.
/// CHECK=1 tells a hash of the pixels of every frame.
fn bench(app: &mut Nacoo, began: Instant) -> Result<(), cpui::Error> {
    let check = std::env::var("CHECK").is_ok();
    let mut target = Offscreen::new_transparent(WIDTH, HEIGHT, 2.0)?;
    let mut ctx = Context::new(theme());
    let mut times: [Vec<f64>; 3] = Default::default();
    let mut first = 0.0;
    let base = Instant::now();
    for i in 0..BENCH_WARMUP + BENCH_STEPS * BENCH_ROUNDS {
        ctx.input.time = Some(base + Duration::from_micros(16_667) * i as u32);
        let kind = if i < BENCH_WARMUP { 3 } else { bench_input(&mut ctx.input, (i - BENCH_WARMUP) % BENCH_STEPS) };
        let start = Instant::now();
        ctx.frame(&mut target, app);
        let us = start.elapsed().as_secs_f64() * 1e6;
        if i == 0 {
            first = began.elapsed().as_secs_f64() * 1e3;
        }
        if i >= BENCH_WARMUP + BENCH_STEPS && kind < 3 {
            times[kind].push(us);
        }
        if check {
            let mut hash: u64 = 0xcbf29ce484222325;
            for &p in target.snapshot().pixels.iter() {
                hash = (hash ^ (p & 0xffffff) as u64).wrapping_mul(0x100000001b3);
            }
            println!("FRAME| {i} | {hash}");
        }
    }
    let [typing, keys, pointer] = times.map(|mut t| {
        t.sort_by(f64::total_cmp);
        t[t.len() / 2]
    });
    println!("NACOO| {typing:.6} | {keys:.6} | {pointer:.6} | {first:.6}");
    Ok(())
}

fn main() -> Result<(), cpui::Error> {
    let began = Instant::now();
    let apps = load_apps(&env_or("NACOO_CACHE", "/tmp/nacoo"));
    if apps.is_empty() {
        println!("no apps found; examples/nacoo/prep.sh lists them");
        return Ok(());
    }
    let mut app = Nacoo {
        apps,
        shown: Vec::new(),
        query: String::new(),
        seen: None,
        selected: 0,
        scroll_selected: false,
        hover: None,
        shadow_in: None,
    };

    let snapshot = env_or("SNAPSHOT", "");
    if !snapshot.is_empty() {
        app.query = env_or("QUERY", "");
        let mut target = Offscreen::new_transparent(WIDTH, HEIGHT, 2.0)?;
        let mut ctx = Context::new(theme());
        for _ in 0..30 {
            ctx.frame(&mut target, &mut app);
            std::thread::sleep(Duration::from_millis(16));
        }
        if write_png(&snapshot, &target) {
            println!("wrote {snapshot}");
        }
        return Ok(());
    }

    if std::env::var("BENCH").is_ok() {
        return bench(&mut app, began);
    }

    let plain = !env_or("NACOO_PLAIN", "").is_empty();
    app.shadow_in = (!plain).then_some(2);
    let options = Options::new("nacoo")
        .size(WIDTH, HEIGHT)
        .decorations(plain)
        .transparent(!plain)
        .resizable(false)
        .always_on_top(true)
        .centered()
        .theme(theme());
    cpui::run(options, app)
}
