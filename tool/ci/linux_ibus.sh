#!/usr/bin/env bash
# Starts IBus with an English and a Persian engine in a private D-Bus session
# and runs the Linux integration tests against it. Run it under xvfb-run:
# IBus calls setxkbmap, which needs a display.
set -euo pipefail

ibus-daemon --daemonize --replace --xim
for i in $(seq 1 30); do ibus engine >/dev/null 2>&1 && break; sleep 0.5; done
gsettings set org.freedesktop.ibus.general preload-engines "['xkb:us::eng', 'xkb:ir::fas']"
ibus engine xkb:us::eng
echo "ibus engine: $(ibus engine)"
ibus read-config | grep preload || true

XDG_CURRENT_DESKTOP=XFCE flutter test integration_test -d linux --dart-define=KL_SECOND=fa
