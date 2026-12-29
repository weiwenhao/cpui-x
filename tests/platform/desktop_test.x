import cpui.src.desktop

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    // Tray events.
    var clicked = desktop.tray_event_clicked()
    check(clicked.kind == desktop.TRAY_EVENT_CLICKED && clicked.id == '', 'clicked tray event')
    var picked = desktop.tray_event_menu('open')
    check(picked.kind == desktop.TRAY_EVENT_MENU && picked.id == 'open', 'menu tray event id')

    // TrayItem builders.
    var base = desktop.tray_item_new('login', 'Open at login')
    check(base.id == 'login' && base.label == 'Open at login' && !base.has_checked && !base.checked && !base.disabled, 'tray item defaults')
    var checked = base.with_checked(true)
    check(checked.has_checked && checked.checked && !checked.disabled, 'tray item checked')
    var off = base.with_checked(false)
    check(off.has_checked && !off.checked, 'tray item explicitly unchecked')
    var disabled = base.with_disabled(true)
    check(disabled.disabled && !disabled.has_checked, 'tray item disabled')
    check(!base.has_checked && !base.disabled, 'tray item builders copy')

    // TrayMenu builder keeps item order, separators and submenu tree.
    var a = desktop.tray_item_new('a', 'a.txt')
    var recent = desktop.tray_menu_new().with_item(a)
    check(desktop.tray_menu_count(recent) == 1, 'submenu one entry')
    check(desktop.tray_menu_count(desktop.tray_menu_new()) == 0, 'empty menu count')
    var tmp_node = desktop.tray_node_t{}
    check(desktop.tray_menu_node_at(recent, 0, &tmp_node) && tmp_node.kind == desktop.TRAY_ENTRY_ITEM && tmp_node.item.id == 'a', 'submenu item node')

    var menu = desktop.tray_menu_new()
        .with_item(desktop.tray_item_new('open', 'Open Notes'))
        .with_item(desktop.tray_item_new('login', 'Open at login').with_checked(true))
        .with_separator()
        .with_submenu('Recent', recent)
        .with_item(desktop.tray_item_new('quit', 'Quit').with_disabled(true))
    check(desktop.tray_menu_count(menu) == 5, 'menu count 5')
    var n0 = desktop.tray_node_t{}
    check(desktop.tray_menu_node_at(menu, 0, &n0) && n0.kind == desktop.TRAY_ENTRY_ITEM && n0.item.id == 'open', 'menu item 0')
    var n1 = desktop.tray_node_t{}
    check(desktop.tray_menu_node_at(menu, 1, &n1) && n1.item.has_checked && n1.item.checked, 'menu checked item 1')
    var n2 = desktop.tray_node_t{}
    check(desktop.tray_menu_node_at(menu, 2, &n2) && n2.kind == desktop.TRAY_ENTRY_SEPARATOR, 'menu separator 2')
    var n3 = desktop.tray_node_t{}
    check(desktop.tray_menu_node_at(menu, 3, &n3) && n3.kind == desktop.TRAY_ENTRY_SUBMENU && n3.label == 'Recent', 'menu submenu 3')
    check(n3.child >= 0 && (*menu.nodes)[n3.child].kind == desktop.TRAY_ENTRY_ITEM && (*menu.nodes)[n3.child].item.id == 'a', 'submenu child linked')
    var n4 = desktop.tray_node_t{}
    check(desktop.tray_menu_node_at(menu, 4, &n4) && n4.item.id == 'quit' && n4.item.disabled, 'menu item 4 disabled')
    var oob = desktop.tray_node_t{}
    check(!desktop.tray_menu_node_at(menu, 5, &oob), 'menu node out of bounds false')
    check(desktop.tray_menu_count(recent) == 1 && recent.nodes.len() == 1, 'submenu source unchanged by embedding')
    var empty_node = desktop.tray_node_t{}
    check(!desktop.tray_menu_node_at(desktop.tray_menu_new(), 0, &empty_node), 'empty menu has no node')

    // A menu that is the start of two others keeps its entries, and so do they. All three share a list.
    var left = recent.with_item(desktop.tray_item_new('b', 'b.txt')).with_separator()
    var right = recent.with_submenu('Self', recent).with_item(desktop.tray_item_new('c', 'c.txt'))
    check(desktop.tray_menu_count(recent) == 1 && desktop.tray_menu_count(left) == 3 && desktop.tray_menu_count(right) == 3, 'a menu is the start of two')
    var last = desktop.tray_node_t{}
    check(desktop.tray_menu_node_at(left, 1, &last) && last.item.id == 'b' && desktop.tray_menu_node_at(right, 2, &last) && last.item.id == 'c', 'each has its own entries')
    check(desktop.tray_menu_node_at(right, 1, &last) && (*right.nodes)[last.child].item.id == 'a' && (*right.nodes)[last.child].previous == -1, 'a menu under itself')
    check(left.nodes == recent.nodes && right.nodes == recent.nodes && menu.nodes != recent.nodes, 'one list for a menu and those made from it')
    recent.deinit()
    menu.deinit()
    check(desktop.tray_menu_count(recent) == 0, 'freed menu is empty')

    // Error Display strings.
    check(desktop.desktop_error_message(desktop.desktop_error_t{kind: desktop.DESKTOP_ERROR_UNAVAILABLE, message: 'no tray'}) == 'unavailable: no tray', 'unavailable error text')
    check(desktop.desktop_error_message(desktop.desktop_error_t{kind: desktop.DESKTOP_ERROR_TAKEN}) == 'another application holds the shortcut', 'taken error text')
    check(desktop.desktop_error_message(desktop.desktop_error_t{kind: desktop.DESKTOP_ERROR_UNSUPPORTED}) == 'the shortcut cannot be registered on this system', 'unsupported error text')
    check(desktop.desktop_error_message(desktop.desktop_error_t{kind: desktop.DESKTOP_ERROR_UNREACHABLE}) == 'the running instance did not take the arguments', 'unreachable error text')

    println('desktop tests:', g_pass, 'passed,', g_fail, 'failed')
}
