"""Waybar playback mixer. Only query PipeWire while the popup is open."""
import logging
import os
import re
import subprocess
from pathlib import Path

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
gi.require_version("GtkLayerShell", "0.1")
from gi.repository import Gdk, Gio, GLib, Gtk, GtkLayerShell as Layer, Pango

MASTER = "@DEFAULT_AUDIO_SINK@"


def wp(*args):
    return subprocess.check_output(
        ["wpctl", *args], text=True, env=dict(os.environ, LC_ALL="C.UTF-8")
    )


def playback():
    # Port rows have their own numeric IDs. Only inspect the parent nodes.
    audio = ("\n" + wp("status")).partition("\nAudio\n")[2].partition("\nVideo\n")[0]
    streams = audio.partition("Streams:")[2]
    for node, label in re.findall(r"^ +(\d+)\. (.+)$", streams, re.M):
        if re.search(r"\s[<>]\s", label):
            continue
        info = wp("inspect", node)
        if 'media.class = "Stream/Output/Audio"' in info:
            name = re.search(r'application.name = "(.+)"', info)
            serial = re.search(r'object.serial = "(\d+)"', info)
            if serial:
                yield (node, serial[1]), name[1] if name else label.strip()


def volume(node):
    text = wp("get-volume", node)
    return round(float(text.split()[1]) * 100), "[MUTED]" in text


class Channel(Gtk.Box):
    def __init__(self, label, nodes):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.nodes = nodes
        top = Gtk.Box(spacing=8)
        self.mute = Gtk.Button(relief=Gtk.ReliefStyle.NONE)
        self.mute.set_tooltip_text("Включить или выключить звук")
        self.mute.connect("clicked", self.toggle)
        top.pack_start(self.mute, False, False, 0)
        title = Gtk.Label(label=label, xalign=0, ellipsize=Pango.EllipsizeMode.END)
        top.pack_start(title, True, True, 0)
        self.value = Gtk.Label()
        top.pack_end(self.value, False, False, 0)
        self.add(top)
        self.scale = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 0, 100, 1)
        self.scale.set_draw_value(False)
        self.scale.set_round_digits(0)
        self.add(self.scale)
        self.handler = self.scale.connect("value-changed", self.change)
        self.refresh()

    def refresh(self):
        values = [volume(node) for node, _ in self.nodes]
        level = max(v for v, _ in values)
        self.muted = all(m for _, m in values)
        self.mute.set_label("󰝟" if self.muted else "󰕾")
        self.value.set_text(f"{level}%")
        with self.scale.handler_block(self.handler):
            self.scale.set_value(level)

    def targets(self):
        # PipeWire can reuse a numeric ID after a player exits.
        for node, serial in self.nodes:
            if node == MASTER or f'object.serial = "{serial}"' in wp("inspect", node):
                yield node

    def toggle(self, button):
        for node in self.targets():
            wp("set-mute", node, "0" if self.muted else "1")
        self.refresh()

    def change(self, scale):
        level = f"{round(scale.get_value())}%"
        for node in self.targets():
            wp("set-volume", node, level)
        self.value.set_text(level)


class Mixer(Gtk.ApplicationWindow):
    def __init__(self, app):
        super().__init__(application=app, title="Микшер громкости")
        Layer.init_for_window(self)
        Layer.set_namespace(self, "waybar-mixer")
        Layer.set_layer(self, Layer.Layer.OVERLAY)
        Layer.set_keyboard_mode(self, Layer.KeyboardMode.NONE)
        for edge, margin in [(Layer.Edge.TOP, 6), (Layer.Edge.RIGHT, 8)]:
            Layer.set_anchor(self, edge, True)
            Layer.set_margin(self, edge, margin)
        self.set_visual(self.get_screen().get_rgba_visual())
        panel = Gtk.Box(name="mixer-panel")
        self.add(panel)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10, margin=16)
        panel.pack_start(box, True, True, 0)
        self.master = Channel("Общая громкость", [(MASTER, None)])
        box.add(self.master)
        box.add(Gtk.Separator())
        heading = Gtk.Label(label="Приложения", xalign=0, name="heading")
        header = Gtk.Box()
        header.pack_start(heading, True, True, 0)
        close = Gtk.Button(label="×", relief=Gtk.ReliefStyle.NONE)
        close.connect("clicked", lambda *_: self.close())
        header.pack_end(close, False, False, 0)
        box.add(header)
        self.scroll = scroll = Gtk.ScrolledWindow()
        scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        scroll.set_size_request(328, -1)
        scroll.set_max_content_height(340)
        scroll.set_propagate_natural_height(True)
        self.apps = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        scroll.add(self.apps)
        box.add(scroll)
        self.groups = None
        self.update_channels()
        timer = GLib.timeout_add(1000, self.update_channels)
        self.connect("destroy", lambda *_: GLib.source_remove(timer))

    def update_channels(self):
        try:
            self.master.refresh()
            groups = {}
            for node, name in playback():
                groups.setdefault(name, []).append(node)
            if groups != self.groups:
                rows = [Channel(name, nodes) for name, nodes in sorted(groups.items())]
                for child in self.apps.get_children():
                    child.destroy()
                for row in rows:
                    self.apps.add(row)
                if not rows:
                    self.apps.add(Gtk.Label(label="Нет активных аудиопотоков", xalign=0))
                self.apps.show_all()
                self.scroll.set_min_content_height(min(340, self.apps.get_preferred_height()[1]))
                self.groups = groups
            elif groups:
                for row in self.apps.get_children():
                    row.refresh()
        except subprocess.CalledProcessError as error:
            # A stream may disappear between status and inspect. Retry next tick.
            logging.warning("%s", error)
        return True


def activate(app):
    if app.get_windows():
        app.get_windows()[0].close()
        return
    css = Gtk.CssProvider()
    css.load_from_path(str(Path(__file__).with_name("mixer.css")))
    Gtk.StyleContext.add_provider_for_screen(
        Gdk.Screen.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_USER + 1
    )
    Mixer(app).show_all()


if __name__ == "__main__":
    app = Gtk.Application(application_id="local.waybar.Mixer", flags=Gio.ApplicationFlags.FLAGS_NONE)
    app.connect("activate", activate)
    raise SystemExit(app.run())
