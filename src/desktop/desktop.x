mod desktop

import allocator as ac

// Pure cpui-desktop values: TrayEvent, TrayItem, TrayMenu (an arena-backed
// tree preserving submenus), and Error Display strings. Platform backends and
// window handles remain hooks.

pub const TRAY_EVENT_CLICKED = 0
pub const TRAY_EVENT_MENU = 1

pub type tray_event_t = struct {
    int kind
    string id
}

pub fn tray_event_clicked():tray_event_t {
    return tray_event_t{kind: TRAY_EVENT_CLICKED}
}

pub fn tray_event_menu(string id):tray_event_t {
    return tray_event_t{kind: TRAY_EVENT_MENU, id: id}
}

pub type tray_item_t = struct {
    string id
    string label
    bool has_checked
    bool checked
    bool disabled
}

pub fn tray_item_new(string id, string label):tray_item_t {
    return tray_item_t{id: id, label: label}
}

pub fn tray_item_t.with_checked(self, bool checked):tray_item_t { var item = self; item.has_checked = true; item.checked = checked; return item }

pub fn tray_item_t.with_disabled(self, bool disabled):tray_item_t { var item = self; item.disabled = disabled; return item }

pub const TRAY_ENTRY_ITEM = 0
pub const TRAY_ENTRY_SEPARATOR = 1
pub const TRAY_ENTRY_SUBMENU = 2

pub type tray_node_t = struct {
    int kind
    tray_item_t item
    string label
    // The last entry of the submenu, -1 for none.
    int child
    // The entry before this one, -1 for the first: what follows it may differ from menu to menu.
    int previous
}

// A menu is its last entry, in a list that it shares with the menus made from it: entries are only added to the list, so one
// menu can be the start of several.
pub type tray_menu_t = struct {
    ptr<vec<tray_node_t>> nodes
    int last
}

pub fn tray_menu_new():tray_menu_t { return tray_menu_t{last: -1} }

// Frees the list, so also the menus made from this one and those it was made from: one call for all that share it. with_submenu
// and the tray copy the menu they are given, which is freed on its own. The texts stay the program's.
pub fn tray_menu_t.deinit(*self):void {
    if self.nodes == null { return }
    self.nodes.deinit()
    ac.free(self.nodes)
    self.nodes = null
    self.last = -1
}

fn tray_menu_t.with_node(self, tray_node_t added):tray_menu_t {
    var menu = self
    if menu.nodes == null { menu.nodes = ac.new(vec<tray_node_t>.alloc(&ac.heap, tray_node_t{}, 0)) }
    var node = added
    node.previous = self.last
    menu.nodes.push(node)
    menu.last = menu.nodes.len() - 1
    return menu
}

pub fn tray_menu_t.with_item(self, tray_item_t item):tray_menu_t {
    return self.with_node(tray_node_t{kind: TRAY_ENTRY_ITEM, item: item, child: -1})
}

pub fn tray_menu_t.with_separator(self):tray_menu_t {
    return self.with_node(tray_node_t{kind: TRAY_ENTRY_SEPARATOR, child: -1})
}

pub fn tray_menu_t.with_submenu(self, string label, tray_menu_t child):tray_menu_t {
    var menu = self
    var last = -1
    if child.last >= 0 {
        if menu.nodes == null { menu.nodes = ac.new(vec<tray_node_t>.alloc(&ac.heap, tray_node_t{}, 0)) }
        var offset = menu.nodes.len()
        last = child.last + offset
        // All its entries come before its last one.
        for var i = 0; i <= child.last; i += 1 {
            var node = (*child.nodes)[i]
            if node.previous >= 0 { node.previous += offset }
            if node.child >= 0 { node.child += offset }
            menu.nodes.push(node)
        }
    }
    return menu.with_node(tray_node_t{kind: TRAY_ENTRY_SUBMENU, label: label, child: last})
}

pub fn tray_menu_count(tray_menu_t menu):int {
    var n = 0
    var at = menu.last
    for at >= 0 {
        n += 1
        at = (*menu.nodes)[at].previous
    }
    return n
}

// Writes the i-th entry of this menu into `out`; false if out of range. Submenu entries carry label and the last node of theirs
// in `menu.nodes`.
pub fn tray_menu_node_at(tray_menu_t menu, int index, ptr<tray_node_t> out):bool {
    var after = tray_menu_count(menu) - 1 - index
    if index < 0 || after < 0 { return false }
    var at = menu.last
    for var i = 0; i < after; i += 1 { at = (*menu.nodes)[at].previous }
    *out = (*menu.nodes)[at]
    return true
}

pub const DESKTOP_ERROR_UNAVAILABLE = 0
pub const DESKTOP_ERROR_UNREACHABLE = 1
pub const DESKTOP_ERROR_TAKEN = 2
pub const DESKTOP_ERROR_UNSUPPORTED = 3

pub type desktop_error_t = struct {
    int kind
    string message
}

fn desktop_concat(string a, string b):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    for var i = 0; i < a.len(); i += 1 {
        out.push(a[i])
    }
    for var i = 0; i < b.len(); i += 1 {
        out.push(b[i])
    }
    if out.len() == 0 { out.deinit(); return '' }
    var text = string.alloc(&ac.heap, &out[0] as anyptr, out.len())
    out.deinit()
    return text
}

pub fn desktop_error_message(desktop_error_t e):string {
    if e.kind == DESKTOP_ERROR_UNAVAILABLE { return desktop_concat('unavailable: ', e.message) }
    if e.kind == DESKTOP_ERROR_UNREACHABLE { return 'the running instance did not take the arguments' }
    if e.kind == DESKTOP_ERROR_TAKEN { return 'another application holds the shortcut' }
    if e.kind == DESKTOP_ERROR_UNSUPPORTED { return 'the shortcut cannot be registered on this system' }
    return ''
}
