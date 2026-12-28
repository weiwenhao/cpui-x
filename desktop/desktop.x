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

pub fn tray_item_t.with_checked(self, bool checked):tray_item_t {
    var item = self
    item.has_checked = true
    item.checked = checked
    return item
}

pub fn tray_item_t.with_disabled(self, bool disabled):tray_item_t {
    var item = self
    item.disabled = disabled
    return item
}

pub const TRAY_ENTRY_ITEM = 0
pub const TRAY_ENTRY_SEPARATOR = 1
pub const TRAY_ENTRY_SUBMENU = 2

pub type tray_node_t = struct {
    int kind
    tray_item_t item
    string label
    int child
    int next
}

pub type tray_menu_t = struct {
    vec<tray_node_t> nodes
    int root
}

pub fn tray_menu_new():tray_menu_t {
    return tray_menu_t{nodes: vec<tray_node_t>.alloc(&ac.heap, tray_node_t{}, 0), root: -1}
}

fn tray_clone_nodes(vec<tray_node_t> src):vec<tray_node_t> {
    var out = vec<tray_node_t>.alloc(&ac.heap, tray_node_t{}, 0)
    var i = 0
    for i < src.len() {
        out.push(src[i])
        i += 1
    }
    return out
}

fn tray_link_last(vec<tray_node_t> nodes, int root, int added):void {
    if root < 0 { return }
    var at = root
    for nodes[at].next >= 0 {
        at = nodes[at].next
    }
    nodes[at].next = added
}

pub fn tray_menu_t.with_item(self, tray_item_t item):tray_menu_t {
    var nodes = tray_clone_nodes(self.nodes)
    var at = nodes.len()
    nodes.push(tray_node_t{kind: TRAY_ENTRY_ITEM, item: item, next: -1})
    if self.root < 0 {
        return tray_menu_t{nodes: nodes, root: at}
    }
    tray_link_last(nodes, self.root, at)
    return tray_menu_t{nodes: nodes, root: self.root}
}

pub fn tray_menu_t.with_separator(self):tray_menu_t {
    var nodes = tray_clone_nodes(self.nodes)
    var at = nodes.len()
    nodes.push(tray_node_t{kind: TRAY_ENTRY_SEPARATOR, next: -1})
    if self.root < 0 {
        return tray_menu_t{nodes: nodes, root: at}
    }
    tray_link_last(nodes, self.root, at)
    return tray_menu_t{nodes: nodes, root: self.root}
}

pub fn tray_menu_t.with_submenu(self, string label, tray_menu_t child):tray_menu_t {
    var nodes = tray_clone_nodes(self.nodes)
    var offset = nodes.len()
    var child_root = -1
    if child.root >= 0 { child_root = child.root + offset }
    var i = 0
    for i < child.nodes.len() {
        var c = child.nodes[i]
        if c.next >= 0 { c.next = c.next + offset }
        if c.child >= 0 { c.child = c.child + offset }
        nodes.push(c)
        i += 1
    }
    var at = nodes.len()
    nodes.push(tray_node_t{kind: TRAY_ENTRY_SUBMENU, label: label, child: child_root, next: -1})
    if self.root < 0 {
        return tray_menu_t{nodes: nodes, root: at}
    }
    tray_link_last(nodes, self.root, at)
    return tray_menu_t{nodes: nodes, root: self.root}
}

pub fn tray_menu_count(tray_menu_t menu):int {
    var n = 0
    var at = menu.root
    for at >= 0 {
        n += 1
        at = menu.nodes[at].next
    }
    return n
}

// Writes the i-th entry along this menu's linked list into `out`; false if
// out of range. Submenu entries carry label and the root node of `menu.nodes`.
pub fn tray_menu_node_at(tray_menu_t menu, int index, ptr<tray_node_t> out):bool {
    var at = menu.root
    var i = 0
    for at >= 0 {
        if i == index {
            *out = menu.nodes[at]
            return true
        }
        at = menu.nodes[at].next
        i += 1
    }
    return false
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
    var i = 0
    for i < a.len() {
        out.push(a[i])
        i += 1
    }
    i = 0
    for i < b.len() {
        out.push(b[i])
        i += 1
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
