#!/usr/bin/env bash
# Builds the ShareX .deb (amd64) from an already built Flutter release bundle,
# the release `sharex-cli` and the context menu scripts. No flutter_distributor
# needed. Nothing here (or in the package scripts) touches a user's home.
#
#   fvm flutter build linux --release                      (in app/)
#   CARGO_TARGET_DIR=... cargo build --release -p sharex-cli
#   support/scripts/build_linux_deb.sh [OUTPUT_DIR]
#
# Environment: BUNDLE_DIR, CLI_BIN, MIN_LIBC (default 2.34).
#
# Layout:
#   /usr/lib/sharex/              Flutter bundle (sharex_app, lib/, data/)
#   /usr/bin/sharex               -> /usr/lib/sharex/sharex_app
#   /usr/bin/sharex-cli
#   /usr/bin/sharex-context-menu  -> /usr/share/sharex/context-menu/sharex-context-menu
#   /usr/share/sharex/context-menu/{sharex-context-menu,sharex-send-to,sharex_nautilus.py,README.md}
#   /usr/share/applications/org.sharex.sharex_app.desktop, icons in hicolor

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
OUT=${1:-$ROOT/../../dist}
BUNDLE_DIR=${BUNDLE_DIR:-$ROOT/app/build/linux/x64/release/bundle}
CARGO_TARGET=${CARGO_TARGET_DIR:-$ROOT/target}
CLI_BIN=${CLI_BIN:-$CARGO_TARGET/release/sharex-cli}
MIN_LIBC=${MIN_LIBC:-2.34}
VERSION=$(sed -n 's/^version: \([0-9]*\.[0-9]*\.[0-9]*\).*/\1/p' "$ROOT/app/pubspec.yaml")
PKG=sharex
APP_ID=org.sharex.sharex_app

[ -x "$BUNDLE_DIR/sharex_app" ] || { echo "Missing $BUNDLE_DIR/sharex_app (run flutter build linux --release)" >&2; exit 1; }
[ -x "$CLI_BIN" ] || { echo "Missing $CLI_BIN (run cargo build --release -p sharex-cli)" >&2; exit 1; }
[ -n "$VERSION" ] || { echo "Could not read the version from app/pubspec.yaml" >&2; exit 1; }

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
D=$STAGE/pkg
mkdir -p "$D/DEBIAN" "$D/usr/lib/sharex" "$D/usr/bin" "$D/usr/share/sharex/context-menu" \
    "$D/usr/share/applications" "$D/usr/share/doc/$PKG"

cp -a "$BUNDLE_DIR/." "$D/usr/lib/sharex/"
install -m 755 "$CLI_BIN" "$D/usr/bin/sharex-cli"
strip --strip-unneeded "$D/usr/bin/sharex-cli" 2>/dev/null || true
ln -s ../lib/sharex/sharex_app "$D/usr/bin/sharex"
ln -s ../share/sharex/context-menu/sharex-context-menu "$D/usr/bin/sharex-context-menu"

CM=$ROOT/support/linux/context-menu
install -m 755 "$CM/sharex-context-menu" "$CM/sharex-send-to" "$D/usr/share/sharex/context-menu/"
install -m 644 "$CM/sharex_nautilus.py" "$CM/README.md" "$D/usr/share/sharex/context-menu/"

for size in 32 128 256 512; do
    src=$ROOT/app/assets/img/logo-$size.png
    [ -f "$src" ] || continue
    install -D -m 644 "$src" "$D/usr/share/icons/hicolor/${size}x${size}/apps/sharex.png"
done

cat >"$D/usr/share/applications/$APP_ID.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=ShareX
GenericName=Local network file sharing
Comment=Send files and messages to nearby devices over your local network
Exec=/usr/bin/sharex
Icon=sharex
Terminal=false
Categories=GTK;FileTransfer;Network;Utility;
Keywords=Sharing;LAN;Files;Transfer;
StartupNotify=true
StartupWMClass=$APP_ID
DESKTOP

install -m 644 "$ROOT/LICENSE" "$D/usr/share/doc/$PKG/LICENSE"
[ -f "$ROOT/NOTICE" ] && install -m 644 "$ROOT/NOTICE" "$D/usr/share/doc/$PKG/NOTICE"
cat >"$D/usr/share/doc/$PKG/copyright" <<COPYRIGHT
ShareX is licensed under the Apache License 2.0 (see LICENSE) and is based on
LocalSend (https://github.com/localsend/localsend); see NOTICE for the credits
and the list of changes.
COPYRIGHT

# Only system-wide caches, never a user's home: the context menu entries are
# installed by the user with `sharex-context-menu install`.
cat >"$D/DEBIAN/postinst" <<'POSTINST'
#!/bin/sh
set -e
if [ "$1" = "configure" ]; then
    command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor || true
    command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database -q /usr/share/applications || true
fi
exit 0
POSTINST
cat >"$D/DEBIAN/postrm" <<'POSTRM'
#!/bin/sh
set -e
if [ "$1" = "remove" ] || [ "$1" = "purge" ]; then
    command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor || true
    command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database -q /usr/share/applications || true
fi
exit 0
POSTRM
chmod 755 "$D/DEBIAN/postinst" "$D/DEBIAN/postrm"

find "$D" -type d -exec chmod 755 {} +
find "$D" -type f ! -perm -u+x -exec chmod 644 {} +
INSTALLED_SIZE=$(du -sk --exclude=DEBIAN "$D" | cut -f1)

cat >"$D/DEBIAN/control" <<CONTROL
Package: $PKG
Version: $VERSION
Architecture: amd64
Maintainer: ShareX <noreply@sharex.example>
Installed-Size: $INSTALLED_SIZE
Depends: libc6 (>= $MIN_LIBC), libgtk-3-0, libayatana-appindicator3-1, libayatana-ido3-0.4-0, libegl1, libgles2, xdg-user-dirs
Recommends: libnotify-bin, zenity | kdialog
Section: net
Priority: optional
Homepage: https://sharex.example
Description: Share files with nearby devices over your local network
 ShareX sends files and messages to other devices on the same network over
 encrypted connections, without internet or third-party servers. Includes the
 sharex-cli command line client and file manager integration scripts
 (run "sharex-context-menu install" to add "Send to" entries to the context
 menu of Nautilus, Nemo and Dolphin).
CONTROL

mkdir -p "$OUT"
DEB=$OUT/${PKG}_${VERSION}_amd64.deb
dpkg-deb --root-owner-group -Zxz --build "$D" "$DEB" >/dev/null
echo "$DEB"
