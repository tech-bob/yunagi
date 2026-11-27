# Next

- **More desktop themes:** besides Neon Dusk and Nordic Winter Dusk, each a
  `default/themes/NAME.toml` and a picture from Wikimedia Commons (free licence,
  credit in CREDITS.md). Next two: a cyan and black one, and a green one.
- **Licenses:** every picture and video that ships must be free to
  redistribute, with credit in the README. The cat video and the other
  wallsflow clips are personal use only; the Death Star picture cannot ship.
  Milky way lake (Pexels, Wilson Mallmann) needs a credit if it ships.
  Rename the shipped pictures by what they show (`aurora.jpg`, `stars.jpg`,
  `dream-big.jpg`), photographer in the credits; update hyprlock.conf,
  hyprpaper.conf, install.sh, `default/gnome/00-yunagi` and `kde/`.
- **Video desktop backgrounds:** mp4 as the desktop background, for desktops
  such as burken; on laptops only if the battery cost is small.
- **btrfs and snapshots:** btrfs by default with subvolumes (`@`, `@home`, `@log`,
  `@pkg`), snapper and snap-pac for a snapshot before and after every pacman run,
  and snapshots as Limine boot entries (our own, since `limine-snapper-sync` is
  only in the AUR).
- **Image install:** build a zstd-compressed btrfs image of Arch and Yunagi with
  the ISO and write it to disk, instead of installing packages one by one
  (Omarchy installs in under a minute this way). This also makes every ISO
  offline.
- **UEFI boot menu** of the ISO in Yunagi's look.
- **Installer disk wipe:** erase any disk from the disk step, not only the
  install disk, without dropping to the shell.
- **Firewall:** nftables stays the default (Settings → Config → Firewall). Try
  firewalld in a VM from the ISO; if it fits, offer it as an option.
- **KDE** as a third desktop (`packages-kde.txt`): KDE only, Hyprland not installed
  unless chosen beside it, as with GNOME; KWallet off, gnome-keyring in every desktop;
  `~/.config/plasma-workspace/env/yunagi.sh` for Plasma after Hyprland. Config to
  copy into ~/.config is in `kde/` (window rule, shortcuts as in Hyprland, KWallet off,
  screensaver via hypridle at 5 min, lock 10 min, screens off 30 s after lock).
  AI and AI Usage (`yunagi-ai menu`, `yunagi-ai-usage show`) work but are plain;
  make them nicer, maybe a Plasma panel widget for usage like the bar's robot.
  Panel: no Panel Colorizer; opaque (dark Plasma style), floating, 36 px via
  `kde/panel/opaque.js` (bob 2026-11-22); ship a layout template. bob's own panel is
  in dotfiles `KDE_DESKTOP`. The earlier Panel Colorizer looks are kept in
  `kde/panel/` (`yunagi-style.json`, `kde-native.json`).
  yunagi-update picks the desktop from the login manager (SDDM → Yunagi), so a
  KDE-only install would get Hyprland's packages: record the chosen desktops at
  install (e.g. /etc/yunagi/desktops) and update by that; `kde/` is not updated yet.
- **Language choice** (Swedish, English, Norwegian, Danish).

# Later, maybe

- **Network tool:** our own, in Yunagi's look, for what the network panel does not
  do (VLAN, bridges, saved connections). Until then the panel has IPv4 and DNS of
  the current connection, and More settings… opens nm-connection-editor.
- **Themes for SDDM and the lock screen:** a theme is a background (picture or
  video) with the clock, greeting, password field and wordmark placed to fit it.
  Last on the list; bob likes them as they are.
