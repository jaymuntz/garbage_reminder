# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A single self-contained installer, `install-trash-reminder.sh`, that sets up a daily "Take out the
trash" desktop reminder for the current user. `README.md` is the user-facing guide; keep it in sync
when changing options, file paths, or behavior.

Hard constraint from the user: **no third-party software**. Use only what ships with
Ubuntu-family desktops (bash, systemd user units, `python3` + GTK 3 via `python3-gi`,
`notify-send`). Don't add dependencies such as zenity, yad, or pip packages.

## How it works

The installer embeds three files as heredocs and writes them into the user's home folder:

- `~/.local/bin/trash-reminder`: Python/GTK 3 `MessageDialog` that stays on top until OK is clicked.
- `~/.config/systemd/user/trash-reminder.service`: waits for the desktop, sends a `notify-send`
  notification (optional, `-` prefixed), then runs the dialog script.
- `~/.config/systemd/user/trash-reminder.timer`: `OnCalendar` at the chosen time,
  `Persistent=true`.

Why it's built this way:

- **The window is the real reminder.** The primary machine runs COSMIC (Pop!_OS), whose
  notification server ignores `--urgency=critical` and `--expire-time=0` and doesn't support
  actions, so notifications vanish in about a second.
- **Catch-up after logout depends on lingering being off.** With `Persistent=true`, a run missed
  while logged out, powered off, or asleep fires once at the next login, when the user manager
  starts. The dialog needs a display, so the first `ExecStartPre` loops until
  `graphical-session.target` is active or `WAYLAND_DISPLAY`/`DISPLAY` appears in the user manager
  environment (up to `TimeoutStartSec=600`). The display check is a fallback for desktops that
  don't activate `graphical-session.target`. If lingering is enabled, a missed run fires with no
  desktop to show the window on.
- **Only the timer heredoc is unquoted.** It expands `$TIME`; the others use `<<'EOF'`. Keep it
  that way, and escape `%` and `$` in unit files if you add user-supplied text.

## Commands

There is no build step and no test suite.

```bash
bash -n install-trash-reminder.sh                     # syntax check (shellcheck isn't installed)
./install-trash-reminder.sh [--time HH:MM]            # install or update (run as the user, not root)
./install-trash-reminder.sh --uninstall               # remove the units, the script and the timer
systemd-analyze --user verify ~/.config/systemd/user/trash-reminder.{service,timer}
systemctl --user start trash-reminder.service         # show the reminder now (pops up a window)
systemctl --user list-timers trash-reminder.timer     # next and last run
journalctl --user -u trash-reminder.service           # logs
```

Running the installer on this machine modifies the user's live reminder. It's idempotent, but
`--uninstall` really removes it, so reinstall afterwards. Testing the catch-up-at-login path needs a
real logout and login, which only the user can do.
