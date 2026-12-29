"""A stand-in for the desktop portal, for scripts/test-wayland.sh. Settings: a dark desktop with text 1.5 times as large.
FileChooser: says what it is asked, then chooses a file named as the dialog's title in the folder asked for, two if several may
be; fails for the title "fail", and then the desktop becomes light with text 1.25 times as large; saving is ended by closing the
dialog. Another program answers first, with a path of its own."""
import urllib.parse

import dbus
import dbus.mainloop.glib
import dbus.service
from gi.repository import GLib

CHOOSER = 'org.freedesktop.portal.FileChooser'


class Portal(dbus.service.Object):
    @dbus.service.method('org.freedesktop.portal.Settings', in_signature='ss', out_signature='v')
    def Read(self, space, key):
        value = {'color-scheme': dbus.UInt32(1), 'text-scaling-factor': dbus.Double(1.5)}[key]
        return type(value)(value, variant_level=2)

    @dbus.service.signal('org.freedesktop.portal.Settings', signature='ssv')
    def SettingChanged(self, space, key, value):
        pass

    def change(self):
        self.SettingChanged('org.freedesktop.appearance', 'color-scheme', dbus.UInt32(2))
        self.SettingChanged('org.gnome.desktop.interface', 'text-scaling-factor', dbus.Double(1.25))

    @dbus.service.method(CHOOSER, in_signature='ssa{sv}', out_signature='o', sender_keyword='sender')
    def OpenFile(self, parent, title, options, sender):
        self.say('open', parent, title, options)
        if title == 'fail':
            GLib.timeout_add(50, self.change)
            raise dbus.DBusException('no dialog', name='org.freedesktop.portal.Error.Failed')
        folder = bytes(options.get('current_folder', b'')).rstrip(b'\0')
        names = [title, title + '2'] if options.get('multiple') else [title]
        uris = ['file://' + urllib.parse.quote(folder + b'/' + name.encode()) for name in names]
        results = {
            'choices': dbus.Array([('a', 'b')], signature='(ss)'),
            'uris': dbus.Array(uris, signature='s'),
            'current_filter': dbus.Struct(('x', dbus.Array([(dbus.UInt32(0), '*')], signature='(us)')), signature='sa(us)'),
        }
        return self.answer(sender, options, 0, results)

    @dbus.service.method(CHOOSER, in_signature='ssa{sv}', out_signature='o', sender_keyword='sender')
    def SaveFile(self, parent, title, options, sender):
        self.say('save', parent, title, options)
        return self.answer(sender, options, 2, {})

    def say(self, what, parent, title, options):
        parts = [what, 'over', parent or 'nothing', title]
        for key in sorted(options):
            value = options[key]
            if key == 'current_folder':
                value = bytes(value)
            if key == 'filters':
                value = [(str(name), [(int(kind), str(glob)) for kind, glob in globs]) for name, globs in value]
            if key != 'handle_token':
                parts.append(f'{key}={value}')
        print(*parts, flush=True)

    def answer(self, sender, options, code, results):
        path = f"/org/freedesktop/portal/desktop/request/{sender[1:].replace('.', '_')}/{options['handle_token']}"
        forged = Request(other, path)
        forged.Response(0, {'uris': dbus.Array(['file:///forged'], signature='s')})
        forged.remove_from_connection()
        request = Request(bus, path)
        GLib.timeout_add(50, lambda: request.Response(code, results) and False)
        return dbus.ObjectPath(path)


class Request(dbus.service.Object):
    @dbus.service.signal('org.freedesktop.portal.Request', signature='ua{sv}')
    def Response(self, code, results):
        pass


dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
other = dbus.SessionBus(private=True)
name = dbus.service.BusName('org.freedesktop.portal.Desktop', bus)
portal = Portal(bus, '/org/freedesktop/portal/desktop')
print('portal ready', flush=True)
GLib.MainLoop().run()
