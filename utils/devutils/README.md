# Menu screenshot utilities

Run from the repository root:

```bash
/usr/bin/python3 utils/devutils/run-murmurbox-vte.py
```

This writes `assets/menu.png` using the default GNOME Terminal profile, desktop
text scale, GTK theme and VTE font metrics. It reads the current menu and version
from the repository without running application startup or installers.

Requires Linux with GNOME Terminal settings, Bash, GTK 3 (`broadwayd`),
PyGObject, VTE 2.91 and Pycairo available to `/usr/bin/python3`.
The capture runs offscreen; it does not open a terminal window.

The default layout is 88 columns by 27 rows, with 12 px padding, 16 px rounded
corners and transparent corners. To save elsewhere or adjust the frame:

```bash
/usr/bin/python3 utils/devutils/run-murmurbox-vte.py --output /tmp/menu.png --padding 12 --radius 16
```

`run-murmurbox-vte.py` captures the ANSI output and manages the temporary Broadway
server. `capture-murmurbox-vte.py` renders that output with VTE and Cairo.
Temporary files and the server are cleaned up after each run.
