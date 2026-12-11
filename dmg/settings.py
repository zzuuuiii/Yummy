# dmgbuild settings: app on the left, arrow, Applications on the right, a note about the first launch below.
#   dmgbuild -s dmg/settings.py -D app=build/Name.app [-D filesystem=HFS+] [-D format=UDZO] Name build/Name.dmg
# Layout matches background.tiff (640 x 400 pt, icon centres at x 170 / 470, y 160).
# The Finder always draws windows with a background picture in light mode, so the background is white.
import os, subprocess, tempfile

app = defines["app"]  # noqa: F821 (set by dmgbuild)
here = defines.get("dir", "dmg")  # noqa: F821
name = os.path.basename(app)

files = [app]
symlinks = {"Applications": "/Applications"}
format = defines.get("format", "ULFO")  # noqa: F821
filesystem = defines.get("filesystem", "APFS")  # noqa: F821  (APFS keeps signatures valid with non-ASCII file names)
size = None

# Volume icon = app icon
_icns = os.path.join(tempfile.mkdtemp(), "volume.icns")
if subprocess.run(["swift", os.path.join(here, "volume_icon.swift"), app, _icns],
                  stderr=subprocess.DEVNULL).returncode == 0 and os.path.getsize(_icns) > 0:
    icon = _icns

background = defines.get("background", os.path.join(here, "background.tiff"))  # noqa: F821
window_rect = ((200, 160), (640, 428))  # outer frame, includes the 28 pt title bar
default_view = "icon-view"
show_toolbar = False
show_status_bar = False
show_pathbar = False
show_sidebar = False
show_tab_view = False
show_icon_preview = False
include_icon_view_settings = True
arrange_by = None
icon_size = 112
text_size = 13
icon_locations = {name: (170, 160), "Applications": (470, 160)}
