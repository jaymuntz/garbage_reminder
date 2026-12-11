# Trash reminder

A daily desktop reminder that says **"Take out the trash"**. It opens a small window that stays on
top of your other windows until you click **OK**, and it also sends a desktop notification.

It uses only software that comes with Ubuntu-family desktops (systemd, Python 3 with GTK 3, and
`notify-send`). Nothing extra is installed.

## Install

Copy `install-trash-reminder.sh` to the computer, then run it from a terminal inside your desktop
session, as your normal user (not with `sudo`):

```bash
chmod +x install-trash-reminder.sh
./install-trash-reminder.sh
```

The reminder goes off every day at 5:30 PM. To pick a different time, use 24-hour `HH:MM`:

```bash
./install-trash-reminder.sh --time 18:15
```

Running the script again updates an existing install, so this is also how you change the time later.

After installing, test it:

```bash
systemctl --user start trash-reminder.service
```

The window should appear within a few seconds.

## If you miss the reminder

If you're logged out, or the computer is off or asleep at the scheduled time, the reminder appears
shortly after you next log in. If you were away for several days, you get one reminder, not one per
day.

## Check or remove it

| Task                    | Command                                            |
|-------------------------|----------------------------------------------------|
| See the next reminder   | `systemctl --user list-timers trash-reminder.timer` |
| Show the reminder now   | `systemctl --user start trash-reminder.service`     |
| Pause it                | `systemctl --user disable --now trash-reminder.timer` |
| Resume it               | `systemctl --user enable --now trash-reminder.timer` |
| Remove it completely    | `./install-trash-reminder.sh --uninstall`           |
| See its log             | `journalctl --user -u trash-reminder.service`       |

## What gets installed

All files are in your home folder and only affect your user account:

- `~/.local/bin/trash-reminder`: the Python script that shows the window.
- `~/.config/systemd/user/trash-reminder.service`: sends the notification and opens the window.
- `~/.config/systemd/user/trash-reminder.timer`: runs the service every day at the chosen time.

## Requirements

- An Ubuntu-family desktop (or another Linux desktop that uses systemd).
- Python 3 with GTK 3 bindings. Ubuntu desktops include them. If the installer says they're
  missing, they come from the `python3-gi` and `gir1.2-gtk-3.0` packages.
- `notify-send` is optional. Without it you still get the window, just no notification.

## Troubleshooting

- **The notification disappears after a second.** That's normal on some desktops, such as COSMIC.
  The window is the part that stays until you click OK.
- **No window appears.** Run `journalctl --user -u trash-reminder.service` to see the error.
- **No reminder after logging back in.** At login, the reminder waits up to 10 minutes for the
  desktop to finish starting. If your account is set to keep services running after logout
  (`loginctl enable-linger`), a missed reminder can't open its window while you're logged out and
  won't be shown when you log in. Turn that off with `loginctl disable-linger`.
