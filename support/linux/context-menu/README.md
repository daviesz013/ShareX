# ShareX context menu for Linux file managers

Right-click files or folders → **Send to `<device>`** → the other PC gets the usual accept/decline request.

| File manager | How it appears | Installed at |
|---|---|---|
| Nautilus (GNOME Files) | Scripts → ShareX → Send to ... (or, with `--nautilus-extension`, a "Send with ShareX" submenu) | `~/.local/share/nautilus/scripts/ShareX/`, `~/.local/share/nautilus-python/extensions/` |
| Nemo (Cinnamon) | one action per device in the context menu | `~/.local/share/nemo/actions/sharex-*.nemo_action` |
| Dolphin (KDE) | "Send with ShareX" submenu | `~/.local/share/kio/servicemenus/sharex-send-to.desktop` |
| any (fallback) | "Open With → Send with ShareX..." opens a device chooser | `~/.local/share/applications/sharex-send-to.desktop` |

Files: `sharex-send-to` (helper that runs `sharex-cli send --to fp:<fingerprint> -- <paths>` and shows notifications),
`sharex-context-menu` (installer), `sharex_nautilus.py` (optional Nautilus extension), `tests/test_context_menu.sh`.

## Install

Needs `sharex-cli` (in `PATH`, `~/.local/bin`, or `SHAREX_CLI=/path`) and, for notifications, `notify-send`
(`libnotify-bin`). The chooser dialog needs `zenity`, `yad` or `kdialog`.

```bash
bash support/linux/context-menu/sharex-context-menu install     # searches the network for devices first
nautilus -q                                                      # restart Nautilus; Dolphin/Nemo: reopen
```

Options: `--no-discover` (paired devices only, no network search), `--only nautilus,nemo,dolphin,desktop`,
`--nautilus-extension` (needs nautilus-python; replaces the Nautilus scripts). Run `refresh` (same options) after
pairing or renaming a device. Remove everything with `sharex-context-menu uninstall`.

## Safety

Only the device fingerprint (validated hexadecimal) is written to commands; aliases appear only as display names,
stripped of control characters, `%`, `/` and `\`. Paths reach `sharex-cli` as separate arguments after `--`, never
through a shell. Environment: `SHAREX_SEND_TIMEOUT` (seconds to wait for the receiver).

## Test

```bash
bash support/linux/context-menu/tests/test_context_menu.sh       # fake sharex-cli and notify-send, no network
```

## Known limits

- `sharex-cli send` and `devices --discover` take a free port when the ShareX port (28531) is busy, so they work
  while the app is open on the same PC. Nothing is received in these modes.
- The CLI keeps its own paired-device list (`~/.config/sharex-cli/paired-v2.json`), not the app's favorites.
  `install` therefore searches the network so online devices show up even when not paired.
