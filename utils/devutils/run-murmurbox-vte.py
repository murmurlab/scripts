#!/usr/bin/python3
"""Capture the current murmurBOX menu using the user's GNOME Terminal profile."""

import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time


REPO = Path(__file__).resolve().parents[2]


def menu_output():
    """Render the actual menu without running startup, updates or installers."""
    bootstrap = (REPO / 'bootstrap.bash').read_text()
    version = re.search(r'^ver="([^"]+)"', (REPO / 'murmurbox.bash').read_text(), re.M)
    start = bootstrap.find('b="|')
    end = bootstrap.find('choice=""', start)
    if version is None or start < 0 or end < 0:
        raise RuntimeError('Menu initialization has changed; update the capture utility.')
    script = (
        'source "$1/utils.bash"\nver="$2"\n'
        + bootstrap[start:end]
        + 'top_banner "$msg" "$color" "$style" "$msg2" "$color2" "$style2" "$banner_main"\n'
    )
    env = os.environ.copy()
    env.pop('BASH_ENV', None)
    return subprocess.run(
        ['bash', '--noprofile', '--norc', '-c', script, 'murmurbox.bash', str(REPO), version[1]],
        env=env, capture_output=True, check=True, timeout=10,
    ).stdout


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=REPO / 'assets/menu.png')
    parser.add_argument('--padding', type=int, default=12)
    parser.add_argument('--radius', type=int, default=16)
    args = parser.parse_args()
    if args.padding < 0 or args.radius < 0:
        parser.error('padding and radius must be nonnegative')
    if not shutil.which('broadwayd'):
        parser.error('broadwayd is required (GTK 3 Broadway backend).')

    ansi = menu_output()
    with tempfile.TemporaryDirectory(prefix='murmurbox-vte-') as directory:
        runtime = Path(directory)
        ansi_file = runtime / 'menu.ansi'
        ansi_file.write_bytes(ansi)
        env = os.environ.copy()
        env.update(XDG_RUNTIME_DIR=directory, GDK_BACKEND='broadway', BROADWAY_DISPLAY=':17')
        socket = runtime / 'http.sock'
        with tempfile.TemporaryFile() as log:
            server = subprocess.Popen(
                ['broadwayd', ':17', '--unixsocket', str(socket)],
                env=env, stdout=subprocess.DEVNULL, stderr=log,
            )
            try:
                deadline = time.monotonic() + 5
                while not socket.exists():
                    if server.poll() is not None:
                        log.seek(0)
                        raise RuntimeError(log.read().decode(errors='replace'))
                    if time.monotonic() >= deadline:
                        raise RuntimeError('Timed out waiting for Broadway.')
                    time.sleep(.05)
                worker = Path(__file__).with_name('capture-murmurbox-vte.py')
                result = subprocess.run(
                    [sys.executable, str(worker), '--ansi', str(ansi_file),
                     '--output', str(args.output.resolve()), '--padding', str(args.padding),
                     '--radius', str(args.radius)],
                    env=env, timeout=15,
                )
                return result.returncode
            finally:
                if server.poll() is None:
                    server.terminate()
                    try:
                        server.wait(timeout=5)
                    except subprocess.TimeoutExpired:
                        server.kill()
                        server.wait()


if __name__ == '__main__':
    try:
        raise SystemExit(main())
    except (OSError, RuntimeError, subprocess.SubprocessError) as error:
        print(f'Capture failed: {error}', file=sys.stderr)
        raise SystemExit(1)
