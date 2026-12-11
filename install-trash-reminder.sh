#!/usr/bin/env bash
# Install (or remove) a daily "Take out the trash" reminder for the current user.
#
# Uses only what ships with Ubuntu-family desktops: systemd user timers,
# python3 + GTK 3 bindings (python3-gi), and optionally notify-send.
#
# Usage:
#   ./install-trash-reminder.sh                # install, reminder at 17:30
#   ./install-trash-reminder.sh --time 18:15   # install with a different time
#   ./install-trash-reminder.sh --uninstall    # remove everything
#
# Run as your normal user (not with sudo).

set -euo pipefail

NAME="trash-reminder"
TIME="17:30"
ACTION="install"

UNIT_DIR="$HOME/.config/systemd/user"
BIN_DIR="$HOME/.local/bin"
SCRIPT="$BIN_DIR/$NAME"
SERVICE="$UNIT_DIR/$NAME.service"
TIMER="$UNIT_DIR/$NAME.timer"

usage() { sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; }

die() { echo "Error: $*" >&2; exit 1; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    --time)      [[ $# -ge 2 ]] || die "--time needs a value like 17:30"; TIME="$2"; shift 2 ;;
    --uninstall) ACTION="uninstall"; shift ;;
    -h|--help)   usage; exit 0 ;;
    *)           usage >&2; die "unknown option: $1" ;;
  esac
done

[[ $EUID -ne 0 ]] || die "run this as your normal user, not root/sudo."
command -v systemctl >/dev/null || die "systemctl not found; this needs a systemd-based system."
systemctl --user show-environment >/dev/null 2>&1 \
  || die "can't reach your systemd user session. Run this from a terminal inside your desktop login."

if [[ "$ACTION" == "uninstall" ]]; then
  systemctl --user disable --now "$NAME.timer" 2>/dev/null || true
  systemctl --user stop "$NAME.service" 2>/dev/null || true
  rm -f "$SERVICE" "$TIMER" "$SCRIPT"
  systemctl --user daemon-reload
  systemctl --user reset-failed "$NAME.service" "$NAME.timer" 2>/dev/null || true
  echo "Removed the $NAME reminder."
  exit 0
fi

# --- validate inputs and prerequisites --------------------------------------

[[ "$TIME" =~ ^([01]?[0-9]|2[0-3]):[0-5][0-9]$ ]] || die "time must be HH:MM in 24-hour format, e.g. 17:30"

command -v python3 >/dev/null || die "python3 not found."
python3 - <<'PY' 2>/dev/null || die "GTK 3 Python bindings are missing (Ubuntu package: python3-gi, gir1.2-gtk-3.0)."
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk
PY

if ! command -v notify-send >/dev/null; then
  echo "Note: notify-send not found; you'll get the reminder window but no desktop notification."
fi

# --- write files -------------------------------------------------------------

mkdir -p "$UNIT_DIR" "$BIN_DIR"

cat > "$SCRIPT" <<'EOF'
#!/usr/bin/python3
# Shows a "Take out the trash" window that stays open until dismissed.
import gi
gi.require_version("Gtk", "3.0")
from gi.repository import Gtk

dialog = Gtk.MessageDialog(
    message_type=Gtk.MessageType.WARNING,
    buttons=Gtk.ButtonsType.OK,
    text="Take out the trash",
)
dialog.set_title("Reminder")
dialog.set_keep_above(True)
dialog.set_position(Gtk.WindowPosition.CENTER)
dialog.run()
EOF
chmod +x "$SCRIPT"

cat > "$SERVICE" <<'EOF'
[Unit]
Description=Take out the trash reminder
After=graphical-session.target

[Service]
Type=simple
# On a catch-up run at login, wait (up to 10 min) for the desktop to be ready:
# either the graphical session target is up, or a display has been exported.
TimeoutStartSec=600
ExecStartPre=/bin/sh -c 'until systemctl --user -q is-active graphical-session.target || systemctl --user show-environment | grep -qE "^(WAYLAND_)?DISPLAY="; do sleep 3; done; sleep 5'
ExecStartPre=-/usr/bin/env notify-send --urgency=critical --app-name=Reminder --icon=user-trash "Take out the trash"
ExecStart=%h/.local/bin/trash-reminder
EOF

cat > "$TIMER" <<EOF
[Unit]
Description=Daily $TIME trash reminder

[Timer]
OnCalendar=*-*-* $TIME:00
# Fire at next login if the scheduled time was missed (logged out, off, asleep).
Persistent=true

[Install]
WantedBy=timers.target
EOF

# --- activate ----------------------------------------------------------------

systemctl --user daemon-reload
systemctl --user enable --now "$NAME.timer" >/dev/null
systemctl --user restart "$NAME.timer"

echo "Installed: daily reminder at $TIME."
systemctl --user list-timers "$NAME.timer" --no-pager | head -2
echo
echo "Test it now:  systemctl --user start $NAME.service"
echo "Remove it:    $0 --uninstall"
