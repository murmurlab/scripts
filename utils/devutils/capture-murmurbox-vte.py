#!/usr/bin/python3
"""Render a menu capture with GNOME Terminal's VTE widget and profile."""

import argparse
from pathlib import Path
import sys
import gi, re, cairo, math

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--ansi', type=Path, required=True)
parser.add_argument('--output', type=Path, required=True)
parser.add_argument('--padding', type=int, default=12)
parser.add_argument('--radius', type=int, default=16)
args = parser.parse_args()
if args.padding < 0 or args.radius < 0:
    parser.error('padding and radius must be nonnegative')

gi.require_version('Gtk', '3.0')
gi.require_version('Vte', '2.91')
from gi.repository import Gtk, Vte, Gdk, Gio, GLib, Pango

def setting(schema, key):
    schema_obj = Gio.SettingsSchemaSource.get_default().lookup(schema, True)
    if not schema_obj.has_key(key):
        raise KeyError(key)
    return Gio.Settings.new(schema).get_value(key).unpack()
profile_id = setting('org.gnome.Terminal.ProfilesList', 'default')
profile = Gio.Settings.new_with_path('org.gnome.Terminal.Legacy.Profile', f'/org/gnome/terminal/legacy/profiles:/:{profile_id}/')
def prop(key):
    return profile.get_value(key).unpack()
def rgba(value):
    color = Gdk.RGBA()
    assert color.parse(value), value
    return color

settings = Gtk.Settings.get_default()
settings.set_property('gtk-theme-name', setting('org.gnome.desktop.interface', 'gtk-theme'))
settings.set_property('gtk-application-prefer-dark-theme', setting('org.gnome.Terminal.Legacy.Settings', 'theme-variant') == 'dark')
scale = setting('org.gnome.desktop.interface', 'text-scaling-factor')
settings.set_property('gtk-xft-dpi', round(96 * scale * 1024))
for source, target in [('antialiasing', 'gtk-xft-antialias'), ('hinting', 'gtk-xft-hinting'), ('hintstyle', 'gtk-xft-hintstyle'), ('rgba-order', 'gtk-xft-rgba')]:
    try:
        value = setting('org.gnome.desktop.interface', source)
    except (GLib.Error, KeyError):
        continue
    if source == 'antialiasing': value = int(value != 'none')
    elif source == 'hinting': value = int(value != 'none')
    settings.set_property(target, value)

terminal = Vte.Terminal()
font_name = setting('org.gnome.desktop.interface', 'monospace-font-name') if prop('use-system-font') else prop('font')
terminal.set_font(Pango.FontDescription.from_string(font_name))
terminal.set_cell_width_scale(prop('cell-width-scale'))
terminal.set_cell_height_scale(prop('cell-height-scale'))
terminal.set_bold_is_bright(prop('bold-is-bright'))
terminal.set_cursor_blink_mode(Vte.CursorBlinkMode.OFF)
terminal.set_cursor_shape(Vte.CursorShape.BLOCK)
terminal.set_scrollback_lines(0)
terminal.set_size(88, 27)
terminal.set_color_bold(None if prop('bold-color-same-as-fg') else rgba(prop('bold-color')))
terminal.set_color_cursor(rgba(prop('cursor-background-color')) if prop('cursor-colors-set') else None)
terminal.set_color_cursor_foreground(rgba(prop('cursor-foreground-color')) if prop('cursor-colors-set') else None)
fg = rgba(prop('foreground-color'))
bg = rgba(prop('background-color'))
if prop('use-theme-colors'):
    context = terminal.get_style_context()
    found, color = context.lookup_color('theme_text_color')
    if found: fg = color
    found, color = context.lookup_color('theme_base_color')
    if found: bg = color
terminal.set_colors(fg, bg, [rgba(c) for c in prop('palette')])
window = Gtk.OffscreenWindow()
window.add(terminal)
window.show_all()
padding = terminal.get_style_context().get_padding(Gtk.StateFlags.NORMAL)
width = 88 * terminal.get_char_width() + padding.left + padding.right
height = 27 * terminal.get_char_height() + padding.top + padding.bottom
terminal.set_size_request(width, height)
window.resize(width, height)

def feed():
    # PTYs normally expand LF to CRLF; VTE.feed receives terminal bytes directly.
    data = args.ansi.read_bytes().replace(b'\n', b'\r\n')
    terminal.feed(data)
    return False

def capture():
    pixbuf = window.get_pixbuf()
    target = str(args.output)
    inset = args.padding
    radius = args.radius
    output_width = pixbuf.get_width() + 2 * inset
    output_height = pixbuf.get_height() + 2 * inset
    surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, output_width, output_height)
    ctx = cairo.Context(surface)
    for cx, cy, start in [
        (output_width - radius, radius, -math.pi / 2),
        (output_width - radius, output_height - radius, 0),
        (radius, output_height - radius, math.pi / 2),
        (radius, radius, math.pi),
    ]:
        ctx.arc(cx, cy, radius, start, start + math.pi / 2)
    ctx.close_path()
    ctx.clip()
    ctx.set_source_rgba(bg.red, bg.green, bg.blue, 1)
    ctx.paint()
    ctx.translate(inset, inset)
    window.draw(ctx)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    surface.write_to_png(target)
    print(f'Saved {target}: {output_width}x{output_height}')
    print(f'VTE cell: {terminal.get_char_width()}x{terminal.get_char_height()} px; font: {font_name}; desktop scale: {scale}; grid: {terminal.get_column_count()}x{terminal.get_row_count()}')
    print(f'GTK theme background: {bg.to_string()}; foreground: {fg.to_string()}')
    window.destroy()
    Gtk.main_quit()
    return False
errors = []
def guarded(callback):
    def run():
        try:
            return callback()
        except Exception as error:
            errors.append(error)
            print(f'Capture failed: {error}', file=sys.stderr)
            window.destroy()
            Gtk.main_quit()
            return False
    return run

GLib.timeout_add(150, guarded(feed))
GLib.timeout_add(700, guarded(capture))
Gtk.main()
if errors:
    raise SystemExit(1)
