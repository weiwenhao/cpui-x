// A Wayland compositor for the tests of windows on Linux: it has no screen, plays the input it is given, and says ERROR where a
// program breaks the protocol or shows something it did not report. scripts/test-wayland.sh builds and runs it.
//   server <socket> <step>...
// Steps: enter,X,Y (the window) part,N,X,Y (its Nth subsurface) leave move,X,Y click down up rclick wheel,N focus blur key,N
// hold,N,MS release,N mods,N layout,N size,W,H,STATE... wait,MS save,FILE close clip,TEXT fill,N (a clipboard of N letters) unclip paste
// offer,TYPE,TEXT,... (another program copies; to a program that watches the clipboard also without the keyboard; TEXT may be
// @FILE) paste,TYPE (what the program copied, in that type)
// drop (asks for the copied text and does not read it) preedit,TEXT,BEGIN,END
// commit,TEXT pick,X,Y,TEXT (a click that commits) scale,120THS
// screen (a second one comes, or goes) on,N (the window comes to screen N)
// elsewhere (a click outside of the window) unplug (the screen of a window over all others) dark (its
// screen goes and there is no other, or one comes back)
// program,ID (a window of another program comes) active,N (its Nth gets the keyboard) gone,N
// HIDE=a,b leaves out these globals; KEYMAP is a file with an XKB keymap; SCALE the scale in 120ths; DECORATION=1 answers that
// windows draw their own title bars.
#define _GNU_SOURCE
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <wayland-server.h>
#include "cursor-shape-v1.h"
#include "ext-background-effect-v1.h"
#include "ext-data-control-v1.h"
#include "fractional-scale-v1.h"
#include "hyprland-focus-grab-v1.h"
#include "tablet-v2.h"
#include "text-input-unstable-v3.h"
#include "viewporter.h"
#include "virtual-keyboard-unstable-v1.h"
#include "wlr-foreign-toplevel-management-unstable-v1.h"
#include "wlr-data-control-unstable-v1.h"
#include "wlr-layer-shell-unstable-v1.h"
#include "xdg-decoration-unstable-v1.h"
#include "xdg-foreign-unstable-v2.h"
#include "xdg-output-unstable-v1.h"
#include "xdg-shell.h"

typedef struct wl_client Client;
typedef struct wl_resource Res;
typedef uint32_t u32;

typedef struct Surface {
    Res *res, *next_buffer, *callback, *viewport;
    int attached, x, y, next_x, next_y, part, width, height, view_width, view_height, commits;
    int in_x, in_y, in_width, in_height;
    u32 *pixels;
    struct { int x, y, width, height; } damage[256];
    int damages;
} Surface;

static struct wl_display *display;
static Surface *window, *parts[64];
static int part_count, scale = 120, decoration = 2, acked, sent, mapped, step, steps, geometry[4];
static int layer_width, layer_height;
static char **script, *keymap, *copied;
static Res *decoration_res, *xdg_surface, *toplevel, *pointer, *keyboard, *data_device, *control, *source, *text_input, *fraction, *seat_res, *layer, *grab;
static struct wl_event_source *step_timer, *frame_timer;
static struct wl_global *first; // the first screen
static double began;

static double now() { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1e3 + t.tv_nsec / 1e6; }
static u32 serial() { return wl_display_next_serial(display); }
static void say(const char *what, ...) { va_list a; va_start(a, what); vprintf(what, a); va_end(a); putchar('\n'); }
static void destroy(Client *c, Res *r) { wl_resource_destroy(r); }
static Res *make(Client *c, const struct wl_interface *i, int version, u32 id, const void *calls, void *data) {
    Res *r = wl_resource_create(c, i, version, id);
    wl_resource_set_implementation(r, calls, data, 0);
    return r;
}
static void nothing() {}

// Surfaces.
static void configure(int width, int height, int count, u32 *states) {
    struct wl_array a;
    wl_array_init(&a);
    for (int i = 0; i < count; i++) *(u32 *)wl_array_add(&a, 4) = states[i];
    xdg_toplevel_send_configure(toplevel, width, height, &a);
    sent = serial();
    xdg_surface_send_configure(xdg_surface, sent);
    wl_array_release(&a);
}
static void surface_attach(Client *c, Res *r, Res *b, int x, int y) { Surface *s = wl_resource_get_user_data(r); s->next_buffer = b; s->attached = 1; }
static void surface_damage(Client *c, Res *r, int x, int y, int width, int height) {
    Surface *s = wl_resource_get_user_data(r);
    if (s->damages == 256) return;
    s->damage[s->damages].x = x; s->damage[s->damages].y = y; s->damage[s->damages].width = width; s->damage[s->damages++].height = height;
}
static void surface_frame(Client *c, Res *r, u32 id) { Surface *s = wl_resource_get_user_data(r); s->callback = wl_resource_create(c, &wl_callback_interface, 1, id); }
static void surface_input(Client *c, Res *r, Res *region) { Surface *s = wl_resource_get_user_data(r); if (region) memcpy(&s->in_x, wl_resource_get_user_data(region), 16); }
static void surface_scale(Client *c, Res *r, int n) { say("buffer scale %d", n); }
static int frame_shown(void *d) { if (window && window->callback) { wl_callback_send_done(window->callback, now()); wl_resource_destroy(window->callback); window->callback = 0; } return 0; }
static void surface_commit(Client *c, Res *r) {
    Surface *s = wl_resource_get_user_data(r);
    s->commits++;
    if (s == window && !mapped && !(s->attached && s->next_buffer)) {
        if (fraction && scale != 120) wp_fractional_scale_v1_send_preferred_scale(fraction, scale);
        if (layer && !first) return;
        if (layer) zwlr_layer_surface_v1_send_configure(layer, sent = serial(), layer_width, layer_height);
        else configure(0, 0, 1, (u32[]){4});
        return;
    }
    if (!s->attached) return;
    s->attached = 0;
    if (!s->next_buffer) { free(s->pixels); s->pixels = 0; s->width = s->height = 0; return; }
    if (s == window && !acked) say("ERROR a buffer before the first ack_configure");
    struct wl_shm_buffer *b = wl_shm_buffer_get(s->next_buffer);
    int width = wl_shm_buffer_get_width(b), height = wl_shm_buffer_get_height(b), stride = wl_shm_buffer_get_stride(b) / 4;
    if (width != s->width || height != s->height) { free(s->pixels); s->pixels = calloc(width * height, 4); s->width = width; s->height = height; }
    wl_shm_buffer_begin_access(b);
    u32 *from = wl_shm_buffer_get_data(b);
    // Only what is reported as damaged is taken over, so that a wrong report shows.
    for (int i = 0; i < s->damages; i++)
        for (long y = s->damage[i].y; y < (long)s->damage[i].y + s->damage[i].height && y < height; y++)
            for (long x = s->damage[i].x; x < (long)s->damage[i].x + s->damage[i].width && x < width; x++)
                if (x >= 0 && y >= 0) s->pixels[y * width + x] = from[y * stride + x];
    long wrong = 0;
    for (int y = 0; y < height; y++) for (int x = 0; x < width; x++) wrong += s->pixels[y * width + x] != from[y * stride + x];
    if (wrong) say("ERROR %ld pixels changed outside of the damage", wrong);
    wl_shm_buffer_end_access(b);
    s->damages = 0;
    wl_buffer_send_release(s->next_buffer);
    if (s != window) return;
    wl_event_source_timer_update(frame_timer, 16);
    if (!mapped) { mapped = 1; say("first frame %dx%d%s", width, height, wl_shm_buffer_get_format(b) == WL_SHM_FORMAT_ARGB8888 ? " transparent" : ""); fprintf(stderr, "first frame after %.1f ms\n", now() - began); wl_event_source_timer_update(step_timer, 100); }
}
static const struct wl_surface_interface surface_calls = {destroy, surface_attach, (void *)nothing, surface_frame, (void *)nothing, surface_input, surface_commit, (void *)nothing, surface_scale, surface_damage};
static void surface_gone(Res *r) { Surface *s = wl_resource_get_user_data(r); if (s == window) window = 0; for (int i = 0; i < part_count; i++) if (parts[i] == s) parts[i] = parts[--part_count]; }
static void create_surface(Client *c, Res *r, u32 id) {
    Surface *s = calloc(1, sizeof *s);
    s->in_width = s->in_height = 1 << 30;
    s->res = make(c, &wl_surface_interface, wl_resource_get_version(r), id, &surface_calls, s);
    wl_resource_set_destructor(s->res, surface_gone);
}
static void region_add(Client *c, Res *r, int x, int y, int width, int height) { int v[4] = {x, y, width, height}; memcpy(wl_resource_get_user_data(r), v, 16); }
static const struct wl_region_interface region_calls = {destroy, region_add, (void *)nothing};
static void create_region(Client *c, Res *r, u32 id) { make(c, &wl_region_interface, 1, id, &region_calls, calloc(1, 16)); }
static const struct wl_compositor_interface compositor_calls = {create_surface, create_region};
static void subsurface_position(Client *c, Res *r, int x, int y) { Surface *s = wl_resource_get_user_data(r); s->x = x; s->y = y; }
static const struct wl_subsurface_interface subsurface_calls = {destroy, subsurface_position, (void *)nothing, (void *)nothing, (void *)nothing, (void *)nothing};
static void get_subsurface(Client *c, Res *r, u32 id, Res *s, Res *parent) { Surface *p = wl_resource_get_user_data(s); parts[part_count++] = p; make(c, &wl_subsurface_interface, 1, id, &subsurface_calls, p); }
static const struct wl_subcompositor_interface subcompositor_calls = {destroy, get_subsurface};
static void view_size(Client *c, Res *r, int width, int height) { Surface *s = wl_resource_get_user_data(r); s->view_width = width; s->view_height = height; }
static const struct wp_viewport_interface viewport_calls = {destroy, (void *)nothing, view_size};
static void get_viewport(Client *c, Res *r, u32 id, Res *s) { make(c, &wp_viewport_interface, 1, id, &viewport_calls, wl_resource_get_user_data(s)); }
static const struct wp_viewporter_interface viewporter_calls = {destroy, get_viewport};
static const struct wp_fractional_scale_v1_interface fraction_calls = {destroy};
static void get_fraction(Client *c, Res *r, u32 id, Res *s) { fraction = make(c, &wp_fractional_scale_v1_interface, 1, id, &fraction_calls, 0); }
static const struct wp_fractional_scale_manager_v1_interface fractions_calls = {destroy, get_fraction};

// The window, over a grey ground, at one pixel a point.
static void blend(u32 *to, u32 from) { u32 a = 255 - (from >> 24), v = 0; for (int k = 0; k < 24; k += 8) v |= (((from >> k) & 255) + ((*to >> k) & 255) * a / 255) << k; *to = v; }
static void save(const char *name) {
    int left = 60, top = 100, wide = window->view_width ? window->view_width : window->width, high = window->view_height ? window->view_height : window->height;
    int width = wide + 120, height = high + 160;
    u32 *all = malloc(width * height * 4);
    for (int i = 0; i < width * height; i++) all[i] = 0xB0C0D0;
    for (int i = -1; i < part_count; i++) {
        Surface *s = i < 0 ? window : parts[i];
        int w = s->view_width ? s->view_width : s->width, h = s->view_height ? s->view_height : s->height;
        if (!s->pixels) continue;
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
            int tx = left + s->x + x, ty = top + s->y + y;
            if (tx < 0 || ty < 0 || tx >= width || ty >= height) continue;
            u32 v = s->pixels[y * s->height / h * s->width + x * s->width / w];
            blend(&all[ty * width + tx], s == window ? v | 0xFF000000 : v);
        }
    }
    FILE *f = fopen(name, "wb");
    fprintf(f, "P6 %d %d 255\n", width, height);
    for (int i = 0; i < width * height; i++) { unsigned char b[3] = {all[i] >> 16, all[i] >> 8, all[i]}; fwrite(b, 3, 1, f); }
    fclose(f);
    free(all);
    say("window %dx%d in %dx%d geometry %d %d %d %d", window->width, window->height, wide, high, geometry[0], geometry[1], geometry[2], geometry[3]);
}

// xdg-shell and the decorations.
static void set_title(Client *c, Res *r, const char *s) { say("title %s", s); }
static void set_app_id(Client *c, Res *r, const char *s) { say("app id %s", s); }
static void show_menu(Client *c, Res *r, Res *s, u32 n, int x, int y) { say("window menu %d %d", x, y); }
static void start_move(Client *c, Res *r, Res *s, u32 n) { say("move"); }
static void start_resize(Client *c, Res *r, Res *s, u32 n, u32 edges) { say("resize %u", edges); }
static void set_max(Client *c, Res *r, int width, int height) { say("largest %dx%d", width, height); }
static void set_min(Client *c, Res *r, int width, int height) { say("smallest %dx%d", width, height); }
static void maximize(Client *c, Res *r) { say("maximize"); configure(900, 700, 2, (u32[]){1, 4}); }
static void unmaximize(Client *c, Res *r) { say("unmaximize"); configure(0, 0, 1, (u32[]){4}); }
static void fullscreen(Client *c, Res *r, Res *o) { say("fullscreen"); configure(1000, 800, 2, (u32[]){2, 4}); }
static void unfullscreen(Client *c, Res *r) { say("unfullscreen"); configure(0, 0, 1, (u32[]){4}); }
static void minimize(Client *c, Res *r) { say("minimize"); }
static const struct xdg_toplevel_interface toplevel_calls = {destroy, (void *)nothing, set_title, set_app_id, show_menu, start_move, start_resize, set_max, set_min, maximize, unmaximize, fullscreen, unfullscreen, minimize};
static void get_toplevel(Client *c, Res *r, u32 id) { toplevel = make(c, &xdg_toplevel_interface, wl_resource_get_version(r), id, &toplevel_calls, 0); }
static void ack(Client *c, Res *r, u32 n) { acked = 1; if ((int)n > sent) say("ERROR ack_configure of %u after %d", n, sent); }
static void set_geometry(Client *c, Res *r, int x, int y, int width, int height) { int v[4] = {x, y, width, height}; if (width <= 0 || height <= 0) say("ERROR geometry %dx%d", width, height); memcpy(geometry, v, 16); }
static const struct xdg_surface_interface xdg_surface_calls = {destroy, get_toplevel, (void *)nothing, set_geometry, ack};
static void get_xdg_surface(Client *c, Res *r, u32 id, Res *s) { window = wl_resource_get_user_data(s); mapped = acked = 0; xdg_surface = make(c, &xdg_surface_interface, wl_resource_get_version(r), id, &xdg_surface_calls, 0); }
static const struct xdg_wm_base_interface wm_calls = {destroy, (void *)nothing, get_xdg_surface, (void *)nothing};
static void set_mode(Client *c, Res *r, u32 mode) { zxdg_toplevel_decoration_v1_send_configure(r, decoration == 1 ? 1 : mode); }
static const struct zxdg_toplevel_decoration_v1_interface decoration_calls = {destroy, set_mode, (void *)nothing};
static void get_decoration(Client *c, Res *r, u32 id, Res *t) { decoration_res = make(c, &zxdg_toplevel_decoration_v1_interface, 1, id, &decoration_calls, 0); }
static const struct zxdg_decoration_manager_v1_interface decorations_calls = {destroy, get_decoration};

// Windows over all others. Without a screen they are closed at once.
static void layer_size(Client *c, Res *r, u32 width, u32 height) { say("layer size %ux%u", width, height); layer_width = width; layer_height = height; }
static void layer_anchor(Client *c, Res *r, u32 anchor) { say("anchor %u", anchor); }
static void layer_margin(Client *c, Res *r, int top, int right, int bottom, int left) { say("margins %d %d", left, top); }
static void layer_keyboard(Client *c, Res *r, u32 mode) { say("keyboard mode %u", mode); }
static void layer_gone(Res *r) { if (layer == r) layer = 0; }
static const struct zwlr_layer_surface_v1_interface layer_calls = {layer_size, layer_anchor, (void *)nothing, layer_margin, layer_keyboard, (void *)nothing, ack, destroy, (void *)nothing, (void *)nothing};
static void get_layer(Client *c, Res *r, u32 id, Res *s, Res *output, u32 which, const char *name) {
    window = wl_resource_get_user_data(s);
    mapped = acked = 0;
    layer = make(c, &zwlr_layer_surface_v1_interface, wl_resource_get_version(r), id, &layer_calls, 0);
    wl_resource_set_destructor(layer, layer_gone);
    say("layer %u named %s", which, name);
    if (!first) zwlr_layer_surface_v1_send_closed(layer);
}
static const struct zwlr_layer_shell_v1_interface layers_calls = {get_layer, destroy};
static void grab_commit(Client *c, Res *r) { say("grab"); }
static void grab_gone(Res *r) { if (grab == r) grab = 0; }
static const struct hyprland_focus_grab_v1_interface grab_calls = {(void *)nothing, (void *)nothing, grab_commit, destroy};
static void create_grab(Client *c, Res *r, u32 id) { grab = make(c, &hyprland_focus_grab_v1_interface, 1, id, &grab_calls, 0); wl_resource_set_destructor(grab, grab_gone); }
static const struct hyprland_focus_grab_manager_v1_interface grabs_calls = {create_grab, destroy};

static void blur_region(Client *c, Res *r, Res *region) { int v[4] = {0}; if (region) memcpy(v, wl_resource_get_user_data(region), 16); say("blur, last %d %d %d %d", v[0], v[1], v[2], v[3]); }
static const struct ext_background_effect_surface_v1_interface blur_calls = {destroy, blur_region};
static void get_effect(Client *c, Res *r, u32 id, Res *s) { make(c, &ext_background_effect_surface_v1_interface, 1, id, &blur_calls, 0); }
static const struct ext_background_effect_manager_v1_interface effects_calls = {destroy, get_effect};

// The seat, the shapes of the pointer, the clipboard and the input method.
static void set_cursor(Client *c, Res *r, u32 n, Res *s, int x, int y) {
    Surface *image = s ? wl_resource_get_user_data(s) : 0;
    long filled = 0;
    if (image) for (int i = 0; i < image->width * image->height; i++) filled += image->pixels[i] != 0;
    if (image) say("cursor image %dx%d for %dx%d at %d %d, %ld pixels", image->width, image->height, image->view_width, image->view_height, x, y, filled);
    else say("no cursor");
}
static const struct wl_pointer_interface pointer_calls = {set_cursor, destroy};
static const struct wl_keyboard_interface keyboard_calls = {destroy};
static void get_pointer(Client *c, Res *r, u32 id) { pointer = make(c, &wl_pointer_interface, wl_resource_get_version(r), id, &pointer_calls, 0); }
static void get_keyboard(Client *c, Res *r, u32 id) {
    keyboard = make(c, &wl_keyboard_interface, wl_resource_get_version(r), id, &keyboard_calls, 0);
    int n = strlen(keymap) + 1, fd = memfd_create("keymap", 1);
    write(fd, keymap, n);
    wl_keyboard_send_keymap(keyboard, 1, fd, n);
    close(fd);
    wl_keyboard_send_repeat_info(keyboard, 25, 300);
}
static const struct wl_seat_interface seat_calls = {get_pointer, get_keyboard, (void *)nothing, destroy};
static void set_shape(Client *c, Res *r, u32 n, u32 shape) { say("cursor %u", shape); }
static const struct wp_cursor_shape_device_v1_interface shape_calls = {destroy, set_shape};
static void get_shape(Client *c, Res *r, u32 id, Res *p) { make(c, &wp_cursor_shape_device_v1_interface, 1, id, &shape_calls, 0); }
static const struct wp_cursor_shape_manager_v1_interface shapes_calls = {destroy, get_shape, (void *)nothing};
// All but the mark by which a program that watches the clipboard knows its own copies.
static void source_offer(Client *c, Res *r, const char *type) { if (strncmp(type, "x-cpui", 6)) say("offers %s", type); }
static void source_destroy(Client *c, Res *r) { if (source == r) source = 0; wl_resource_destroy(r); }
static const struct wl_data_source_interface source_calls = {source_offer, source_destroy, (void *)nothing};
static void create_source(Client *c, Res *r, u32 id) { make(c, &wl_data_source_interface, 3, id, &source_calls, 0); }
static void set_selection(Client *c, Res *r, Res *s, u32 n) { source = s; say("copied"); }
static const struct wl_data_device_interface device_calls = {(void *)nothing, set_selection, destroy};
static void get_device(Client *c, Res *r, u32 id, Res *s) { data_device = make(c, &wl_data_device_interface, 3, id, &device_calls, 0); }
static const struct wl_data_device_manager_interface data_calls = {create_source, get_device};
static void offer_receive(Client *c, Res *r, const char *type, int fd) { 
    long all = strlen(copied), at = 0, put;
    say("asked for %s", type);
    wl_client_flush(c);
    while (at < all && (put = write(fd, copied + at, all - at)) > 0) at += put;
    close(fd);
}
static void offer_destroy(Client *c, Res *r) { say("offer given back"); wl_resource_destroy(r); }
static const struct wl_data_offer_interface offer_calls = {(void *)nothing, offer_receive, offer_destroy, (void *)nothing, (void *)nothing};
// What another program offers, in up to four types: OFFER sends the events of the clipboard or of either protocol of data control.
static char *offered[8];
static int offered_count, control_is_ext;
static void offered_receive(Client *c, Res *r, const char *type, int fd) {
    say("asked for %s", type);
    wl_client_flush(c);
    for (int i = 0; i + 1 < offered_count; i += 2) if (!strcmp(offered[i], type)) {
        if (offered[i + 1][0] != '@') { write(fd, offered[i + 1], strlen(offered[i + 1])); continue; }
        // Another program writes it, while the compositor goes on.
        if (fork()) break;
        char part[65536];
        long got;
        FILE *f = fopen(offered[i + 1] + 1, "rb");
        while (f && (got = fread(part, 1, sizeof part, f)) > 0) write(fd, part, got);
        if (!f) say("ERROR no file %s", offered[i + 1] + 1);
        _exit(0);
    }
    close(fd);
}
static const struct wl_data_offer_interface offered_calls = {(void *)nothing, offered_receive, destroy, (void *)nothing, (void *)nothing};
static const struct ext_data_control_offer_v1_interface control_offer_calls = {offered_receive, destroy};
static void offer_all(void) {
    Res *to = control ? control : data_device;
    const struct wl_interface *kind = !control ? &wl_data_offer_interface : control_is_ext ? &ext_data_control_offer_v1_interface : &zwlr_data_control_offer_v1_interface;
    Res *offer = make(wl_resource_get_client(to), kind, control ? 1 : 3, 0, control ? (void *)&control_offer_calls : (void *)&offered_calls, 0);
    // The events have the same numbers in both protocols of data control.
    wl_resource_post_event(to, 0, offer);
    for (int i = 0; i < offered_count; i += 2) wl_resource_post_event(offer, 0, offered[i]);
    wl_resource_post_event(to, control ? 1 : 5, offer);
}
static void control_selection(Client *c, Res *r, Res *s) { source = s; say("copied"); }
static void control_gone(Res *r) { if (control == r) control = 0; say("no longer watched"); }
static const struct ext_data_control_device_v1_interface control_calls = {control_selection, destroy, (void *)nothing};
static const struct ext_data_control_source_v1_interface control_source_calls = {source_offer, source_destroy};
static void create_control_source(Client *c, Res *r, u32 id) { make(c, control_is_ext ? &ext_data_control_source_v1_interface : &zwlr_data_control_source_v1_interface, 1, id, &control_source_calls, 0); }
static void get_control(Client *c, Res *r, u32 id, Res *s) {
    control_is_ext = !strcmp(wl_resource_get_class(r), "ext_data_control_manager_v1");
    control = make(c, control_is_ext ? &ext_data_control_device_v1_interface : &zwlr_data_control_device_v1_interface, 1, id, &control_calls, 0);
    wl_resource_set_destructor(control, control_gone);
    say("watched with %s", wl_resource_get_class(r));
    // What is there already.
    if (offered_count) offer_all(); else wl_resource_post_event(control, 1, 0);
}
static const struct ext_data_control_manager_v1_interface controls_calls = {create_control_source, get_control, destroy};
static void text_enable(Client *c, Res *r) { say("text on"); }
static void text_disable(Client *c, Res *r) { say("text off"); }
static void text_area(Client *c, Res *r, int x, int y, int width, int height) { say("text at %d %d %d %d", x, y, width, height); }
static const struct zwp_text_input_v3_interface text_calls = {destroy, text_enable, text_disable, (void *)nothing, (void *)nothing, (void *)nothing, text_area, (void *)nothing};
static void get_text(Client *c, Res *r, u32 id, Res *s) { text_input = make(c, &zwp_text_input_v3_interface, 1, id, &text_calls, 0); }
static const struct zwp_text_input_manager_v3_interface texts_calls = {destroy, get_text};
static void exported_destroy(Client *c, Res *r) { say("no longer exported"); wl_resource_destroy(r); }
static const struct zxdg_exported_v2_interface exported_calls = {exported_destroy};
static void export_toplevel(Client *c, Res *r, u32 id, Res *s) { if (layer) { say("ERROR only an xdg_toplevel can be exported"); wl_resource_post_error(r, 0, "surface must be an xdg_toplevel"); return; } zxdg_exported_v2_send_handle(make(c, &zxdg_exported_v2_interface, 1, id, &exported_calls, 0), "window"); }
static const struct zxdg_exporter_v2_interface exporter_calls = {destroy, export_toplevel};

// Two screens, the second on its side: where they are and how large in points, their pixels and the scale rounded up.
static struct { int x, y, width, height, wide, high, scale; Res *res; } screens[] = {{0, 0, 1600, 1000, 2400, 1500, 2}, {1600, 0, 1080, 1920, 1920, 1080, 1}};
static struct wl_global *second;
static const struct wl_output_interface output_calls = {destroy};
static const struct zxdg_output_v1_interface xdg_output_calls = {destroy};
static void bind_output(Client *c, void *d, u32 version, u32 id) {
    long i = (long)d;
    Res *r = screens[i].res = make(c, &wl_output_interface, version, id, &output_calls, d);
    wl_output_send_geometry(r, screens[i].x, screens[i].y, 300, 200, 0, "", "", i);
    wl_output_send_mode(r, 1, screens[i].wide, screens[i].high, 60000);
    wl_output_send_scale(r, screens[i].scale);
    wl_output_send_done(r);
}
static void get_xdg_output(Client *c, Res *r, u32 id, Res *output) {
    long i = (long)wl_resource_get_user_data(output);
    Res *x = make(c, &zxdg_output_v1_interface, 1, id, &xdg_output_calls, 0);
    zxdg_output_v1_send_logical_position(x, screens[i].x, screens[i].y);
    zxdg_output_v1_send_logical_size(x, screens[i].width, screens[i].height);
    zxdg_output_v1_send_done(x);
}
static const struct zxdg_output_manager_v1_interface xdg_outputs_calls = {destroy, get_xdg_output};

// The windows of other programs, and keys pressed by the program for them.
static struct { const char *id; int active; Res *res; } programs[8];
static int program_count;
static Res *toplevels;
static void program_state(int i) {
    struct wl_array a;
    wl_array_init(&a);
    if (programs[i].active) *(u32 *)wl_array_add(&a, 4) = 2;
    zwlr_foreign_toplevel_handle_v1_send_state(programs[i].res, &a);
    zwlr_foreign_toplevel_handle_v1_send_done(programs[i].res);
}
static const char *program_name(Res *r) { for (int i = 0; i < program_count; i++) if (programs[i].res == r) return programs[i].id; return "nothing"; }
static void program_activate(Client *c, Res *r, Res *seat) { say("activate %s", program_name(r)); }
static void program_close(Client *c, Res *r) { say("close %s", program_name(r)); }
static const struct zwlr_foreign_toplevel_handle_v1_interface program_calls = {(void *)nothing, (void *)nothing, (void *)nothing, (void *)nothing, program_activate, program_close, (void *)nothing, destroy};
static void program_tell(int i) {
    Res *r = programs[i].res = make(wl_resource_get_client(toplevels), &zwlr_foreign_toplevel_handle_v1_interface, 1, 0, &program_calls, 0);
    zwlr_foreign_toplevel_manager_v1_send_toplevel(toplevels, r);
    zwlr_foreign_toplevel_handle_v1_send_title(r, "a title");
    zwlr_foreign_toplevel_handle_v1_send_app_id(r, programs[i].id);
    program_state(i);
}
static void toplevels_stop(Client *c, Res *r) { say("windows no longer watched"); zwlr_foreign_toplevel_manager_v1_send_finished(r); wl_resource_destroy(r); toplevels = 0; }
static const struct zwlr_foreign_toplevel_manager_v1_interface toplevels_calls = {toplevels_stop};
static u32 pressed_mods;
static void press_keymap(Client *c, Res *r, u32 format, int fd, u32 size) {
    char text[4096] = "";
    read(fd, text, sizeof text - 1);
    close(fd);
    say("keymap %s%s", strlen(text) + 1 == size ? "" : "of another size: ", strstr(text, "key <"));
}
static void press_key(Client *c, Res *r, u32 time, u32 key, u32 state) { say("key %u %s with %u", key, state ? "down" : "up", pressed_mods); }
static void press_modifiers(Client *c, Res *r, u32 held, u32 latched, u32 locked, u32 group) { pressed_mods = held; }
static const struct zwp_virtual_keyboard_v1_interface press_calls = {press_keymap, press_key, press_modifiers, destroy};
static void create_press(Client *c, Res *r, Res *seat, u32 id) { make(c, &zwp_virtual_keyboard_v1_interface, 1, id, &press_calls, 0); }
static const struct zwp_virtual_keyboard_manager_v1_interface presses_calls = {create_press};

static struct { const char *name; const struct wl_interface *interface; int version; const void *calls; } globals[] = {
    {"wl_compositor", &wl_compositor_interface, 4, &compositor_calls},
    {"wl_subcompositor", &wl_subcompositor_interface, 1, &subcompositor_calls},
    {"xdg_wm_base", &xdg_wm_base_interface, 6, &wm_calls},
    {"wl_seat", &wl_seat_interface, 5, &seat_calls},
    {"wl_data_device_manager", &wl_data_device_manager_interface, 3, &data_calls},
    {"ext_data_control_manager_v1", &ext_data_control_manager_v1_interface, 1, &controls_calls},
    {"zwlr_data_control_manager_v1", &zwlr_data_control_manager_v1_interface, 1, &controls_calls},
    {"zwlr_foreign_toplevel_manager_v1", &zwlr_foreign_toplevel_manager_v1_interface, 1, &toplevels_calls},
    {"zwp_virtual_keyboard_manager_v1", &zwp_virtual_keyboard_manager_v1_interface, 1, &presses_calls},
    {"wp_viewporter", &wp_viewporter_interface, 1, &viewporter_calls},
    {"wp_fractional_scale_manager_v1", &wp_fractional_scale_manager_v1_interface, 1, &fractions_calls},
    {"zxdg_decoration_manager_v1", &zxdg_decoration_manager_v1_interface, 1, &decorations_calls},
    {"wp_cursor_shape_manager_v1", &wp_cursor_shape_manager_v1_interface, 1, &shapes_calls},
    {"zwp_text_input_manager_v3", &zwp_text_input_manager_v3_interface, 1, &texts_calls},
    {"zwlr_layer_shell_v1", &zwlr_layer_shell_v1_interface, 4, &layers_calls},
    {"hyprland_focus_grab_manager_v1", &hyprland_focus_grab_manager_v1_interface, 1, &grabs_calls},
    {"ext_background_effect_manager_v1", &ext_background_effect_manager_v1_interface, 1, &effects_calls},
    {"zxdg_exporter_v2", &zxdg_exporter_v2_interface, 1, &exporter_calls},
    {"zxdg_output_manager_v1", &zxdg_output_manager_v1_interface, 1, &xdg_outputs_calls},
};
static void bind_global(Client *c, void *d, u32 version, u32 id) {
    long i = (long)d;
    Res *r = make(c, globals[i].interface, version, id, globals[i].calls, 0);
    if (globals[i].interface == &wl_seat_interface) { seat_res = r; wl_seat_send_capabilities(r, 3); }
    if (globals[i].interface == &zwlr_foreign_toplevel_manager_v1_interface) { toplevels = r; for (int k = 0; k < program_count; k++) program_tell(k); }
    static int managers;
    if (globals[i].interface == &zwp_virtual_keyboard_manager_v1_interface && managers++) say("ERROR another keyboard manager, and none can be given back");
    if (globals[i].interface == &xdg_wm_base_interface) xdg_wm_base_send_ping(r, 7);
}

static void pointer_frame() { wl_pointer_send_frame(pointer); }
static void button(int which, int down) { wl_pointer_send_button(pointer, serial(), now(), which, down); pointer_frame(); }
static Surface *pointed;
static void enter(Surface *s, int x, int y) {
    pointed = s;
    if (x < s->in_x || y < s->in_y || x >= s->in_x + s->in_width || y >= s->in_y + s->in_height) say("no input at %d %d", x, y);
    else { wl_pointer_send_enter(pointer, serial(), s->res, wl_fixed_from_int(x), wl_fixed_from_int(y)); pointer_frame(); }
}
static int play(void *d) {
    if (step >= steps) { wl_display_terminate(display); return 0; }
    char *a = script[step++], *rest = strchr(a, ',');
    int wait = 50, x = 0, y = 0, n = 0;
    rest = rest ? rest + 1 : a + strlen(a);
    #define IS(word) (!strncmp(a, word, strlen(word)) && (a[strlen(word)] == ',' || !a[strlen(word)]))
    if (IS("enter") && sscanf(rest, "%d,%d", &x, &y) == 2) enter(window, x, y);
    else if (IS("part") && sscanf(rest, "%d,%d,%d", &n, &x, &y) == 3) { if (n < part_count) enter(parts[n], x, y); else say("ERROR no part %d", n); }
    else if (IS("leave")) { if (pointed) wl_pointer_send_leave(pointer, serial(), pointed->res); pointer_frame(); }
    else if (IS("move") && sscanf(rest, "%d,%d", &x, &y) == 2) { wl_pointer_send_motion(pointer, now(), wl_fixed_from_int(x), wl_fixed_from_int(y)); pointer_frame(); }
    else if (IS("click")) { button(0x110, 1); button(0x110, 0); }
    else if (IS("rclick")) { button(0x111, 1); button(0x111, 0); }
    else if (IS("down")) button(0x110, 1);
    else if (IS("up")) button(0x110, 0);
    else if (IS("wheel")) { n = atoi(rest); wl_pointer_send_axis_source(pointer, 0); wl_pointer_send_axis_discrete(pointer, 0, n); wl_pointer_send_axis(pointer, now(), 0, wl_fixed_from_int(15 * n)); pointer_frame(); }
    else if (IS("focus")) {
        struct wl_array k;
        wl_array_init(&k);
        wl_keyboard_send_enter(keyboard, serial(), window->res, &k);
        wl_keyboard_send_modifiers(keyboard, serial(), 0, 0, 0, 0);
        if (text_input) zwp_text_input_v3_send_enter(text_input, window->res);
    }
    else if (IS("blur")) { wl_keyboard_send_leave(keyboard, serial(), window->res); if (text_input) zwp_text_input_v3_send_leave(text_input, window->res); }
    // A click elsewhere, and the screen of a layer pulled out.
    else if (IS("elsewhere")) { if (grab) hyprland_focus_grab_v1_send_cleared(grab); wl_keyboard_send_leave(keyboard, serial(), window->res); }
    else if (IS("screen")) {
        if (second) wl_global_destroy(second);
        second = second ? 0 : wl_global_create(display, &wl_output_interface, 3, (void *)1, bind_output);
    }
    else if (IS("program")) { programs[program_count].id = rest; programs[program_count++].active = 0; if (toplevels) program_tell(program_count - 1); }
    else if (IS("active")) for (n = 0; n < program_count; n++) { if (programs[n].active != (n == atoi(rest))) { programs[n].active = !programs[n].active; if (toplevels) program_state(n); } }
    else if (IS("gone")) { zwlr_foreign_toplevel_handle_v1_send_closed(programs[atoi(rest)].res); programs[atoi(rest)].res = 0; }
    else if (IS("on")) wl_surface_send_enter(window->res, screens[atoi(rest)].res);
    else if (IS("unplug")) zwlr_layer_surface_v1_send_closed(layer);
    else if (IS("dark")) {
        if (first) { wl_global_destroy(first); zwlr_layer_surface_v1_send_closed(layer); }
        first = first ? 0 : wl_global_create(display, &wl_output_interface, 3, 0, bind_output);
    }
    else if (IS("key")) { n = atoi(rest); wl_keyboard_send_key(keyboard, serial(), now(), n, 1); wl_keyboard_send_key(keyboard, serial(), now(), n, 0); wait = 20; }
    else if (IS("hold") && sscanf(rest, "%d,%d", &n, &wait) == 2) wl_keyboard_send_key(keyboard, serial(), now(), n, 1);
    else if (IS("release")) wl_keyboard_send_key(keyboard, serial(), now(), atoi(rest), 0);
    else if (IS("mods")) { wl_keyboard_send_modifiers(keyboard, serial(), atoi(rest), 0, 0, 0); wait = 20; }
    else if (IS("layout")) wl_keyboard_send_modifiers(keyboard, serial(), 0, 0, 0, atoi(rest));
    else if (IS("size") && sscanf(rest, "%d,%d%n", &x, &y, &n) == 2) {
        u32 states[8];
        int count = 0;
        for (char *p = rest + n; *p == ',' && count < 8; ) states[count++] = strtol(p + 1, &p, 10);
        configure(x, y, count, states);
    }
    else if (IS("scale")) { scale = atoi(rest); wp_fractional_scale_v1_send_preferred_scale(fraction, scale); }
    else if (IS("clip") || IS("fill")) {
        copied = rest;
        if (IS("fill")) { n = atoi(rest); copied = memset(calloc(1, n + 1), 'x', n); }
        if (source) wl_data_source_send_cancelled(source);
        source = 0;
        Res *offer = make(wl_resource_get_client(data_device), &wl_data_offer_interface, 3, 0, &offer_calls, 0);
        wl_data_device_send_data_offer(data_device, offer);
        wl_data_offer_send_offer(offer, "text/html");
        wl_data_offer_send_offer(offer, "text/plain");
        wl_data_offer_send_offer(offer, "text/plain;charset=utf-8");
        wl_data_device_send_selection(data_device, offer);
    }
    else if (IS("offer")) {
        offered_count = 0;
        for (char *p = strtok(rest, ","); p && offered_count < 8; p = strtok(0, ",")) offered[offered_count++] = p;
        if (source) wl_resource_post_event(source, control ? 1 : 2);
        source = 0;
        offer_all();
    }
    else if (IS("unclip")) wl_data_device_send_selection(data_device, 0);
    else if (IS("drop")) {
        int fds[2];
        pipe(fds);
        if (source) wl_data_source_send_send(source, "text/plain;charset=utf-8", fds[1]);
        else say("nothing copied");
        close(fds[0]);
        close(fds[1]);
    }
    else if (IS("paste")) {
        int fds[2];
        char text[65536];
        long all = 0, got;
        if (!source) say("nothing copied");
        else {
            pipe(fds);
            wl_resource_post_event(source, control ? 0 : 1, *rest ? rest : "text/plain;charset=utf-8", fds[1]);
            wl_client_flush(wl_resource_get_client(source));
            close(fds[1]);
            for (;;) { struct pollfd p = {fds[0], POLLIN}; if (poll(&p, 1, 2000) <= 0) { say("ERROR no answer"); break; } got = read(fds[0], text + (all < 65000 ? all : 0), 500); if (got <= 0) break; all += got; }
            close(fds[0]);
            text[all < 65000 ? all : 0] = 0;
            for (char *p = text; *p; p++) if (*p == '\r') *p = '|'; else if (*p == '\n') *p = '/';
            say("pasted %ld bytes: %.60s", all, text);
        }
    }
    else if (IS("preedit")) {
        char *begin = strchr(rest, ',');
        *begin++ = 0;
        sscanf(begin, "%d,%d", &x, &y);
        zwp_text_input_v3_send_preedit_string(text_input, *rest ? rest : 0, x, y);
        zwp_text_input_v3_send_done(text_input, 1);
    }
    else if (IS("commit")) { zwp_text_input_v3_send_commit_string(text_input, rest); zwp_text_input_v3_send_done(text_input, 1); }
    else if (IS("pick") && sscanf(rest, "%d,%d,%n", &x, &y, &n) == 2) {
        // As KWin does: what was composed is committed as the pointer goes down, and both come at once.
        zwp_text_input_v3_send_commit_string(text_input, rest + n);
        zwp_text_input_v3_send_done(text_input, 1);
        wl_pointer_send_motion(pointer, now(), wl_fixed_from_int(x), wl_fixed_from_int(y));
        button(0x110, 1);
        button(0x110, 0);
    }
    else if (IS("wait")) wait = atoi(rest);
    else if (IS("save")) { save(rest); wait = 1; }
    // close,2 asks twice at once, before the program can have answered.
    else if (IS("close")) { n = atoi(rest); do xdg_toplevel_send_close(toplevel); while (--n > 0); wait = 300; }
    else if (IS("decorate")) { zxdg_toplevel_decoration_v1_send_configure(decoration_res, atoi(rest)); configure(0, 0, 1, (u32[]){4}); }
    else if (IS("repeat") && sscanf(rest, "%d,%d", &x, &y) == 2) wl_keyboard_send_repeat_info(keyboard, x, y);
    else if (IS("late")) {
        // A key that copies, and before the server reads that the old source is gone, someone asks that for its text.
        int fds[2];
        char text[64];
        struct pollfd p;
        n = atoi(rest);
        pipe(fds);
        wl_keyboard_send_key(keyboard, serial(), now(), n, 1);
        wl_keyboard_send_key(keyboard, serial(), now(), n, 0);
        wl_display_flush_clients(display);
        usleep(200000);
        wl_data_source_send_send(source, "text/plain;charset=utf-8", fds[1]);
        wl_display_flush_clients(display);
        close(fds[1]);
        p = (struct pollfd){fds[0], POLLIN};
        if (poll(&p, 1, 1000) <= 0) say("ERROR the file of the late message stays open");
        else say("late: %ld bytes", (long)read(fds[0], text, 64));
        close(fds[0]);
    }
    else if (IS("replug")) {
        // The keyboard goes and comes, and a keymap for the one that is gone was still on its way.
        int fd = memfd_create("late", 1);
        write(fd, "x", 2);
        wl_seat_send_capabilities(seat_res, 1);
        wl_display_flush_clients(display);
        usleep(200000);
        wl_keyboard_send_keymap(keyboard, 1, fd, 2);
        close(fd);
        wl_seat_send_capabilities(seat_res, 3);
        wait = 100;
    }
    else say("ERROR unknown step %s", a);
    wl_event_source_timer_update(step_timer, wait);
    return 0;
}

static void client_gone(struct wl_listener *l, void *d) { say("program ended"); wl_display_terminate(display); }
static struct wl_listener gone = {.notify = client_gone};
static void client_came(struct wl_listener *l, void *d) { began = now(); wl_client_add_destroy_listener(d, &gone); }
static struct wl_listener came = {.notify = client_came};

int main(int count, char **args) {
    setvbuf(stdout, 0, _IOLBF, 0);
    signal(SIGCHLD, SIG_IGN);
    if (getenv("SCALE")) scale = atoi(getenv("SCALE"));
    if (getenv("DECORATION")) decoration = atoi(getenv("DECORATION"));
    keymap = calloc(1, 1 << 20);
    FILE *f = fopen(getenv("KEYMAP"), "rb");
    if (!f) { say("ERROR no keymap"); return 1; }
    fread(keymap, 1, (1 << 20) - 1, f);
    fclose(f);
    display = wl_display_create();
    if (wl_display_add_socket(display, args[1])) return 1;
    script = args + 2;
    steps = count - 2;
    wl_display_init_shm(display);
    const char *hide = getenv("HIDE") ? getenv("HIDE") : "";
    for (long i = 0; i < (long)(sizeof globals / sizeof *globals); i++)
        if (!strstr(hide, globals[i].name)) wl_global_create(display, globals[i].interface, globals[i].version, (void *)i, bind_global);
    first = wl_global_create(display, &wl_output_interface, 3, 0, bind_output);
    struct wl_event_loop *loop = wl_display_get_event_loop(display);
    step_timer = wl_event_loop_add_timer(loop, play, 0);
    frame_timer = wl_event_loop_add_timer(loop, frame_shown, 0);
    wl_display_add_client_created_listener(display, &came);
    alarm(60);
    wl_display_run(display);
    wl_display_destroy_clients(display);
    return 0;
}
