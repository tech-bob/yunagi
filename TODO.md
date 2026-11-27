# Next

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
- **KDE** beside Hyprland (`--kde`, in the installer as Yunagi + KDE; GNOME and Minimal
  are gone). Left: AI and AI Usage in Plasma are plain (`yunagi-ai menu`,
  `yunagi-ai-usage show`), maybe a Plasma panel widget for usage like the bar's robot;
  ship the panel layout (`kde/panel/opaque.js`: opaque, floating, 36 px; bob's own in
  dotfiles `KDE_DESKTOP`). KDE without Hyprland is not offered.
- **Language choice** (Swedish, English, Norwegian, Danish).

# Later, maybe

- **Network tool:** our own, in Yunagi's look, for what the network panel does not
  do (VLAN, bridges, saved connections). Until then the panel has IPv4 and DNS of
  the current connection, and More settings… opens nm-connection-editor.
- **Themes for SDDM and the lock screen:** a theme is a background (picture or
  video) with the clock, greeting, password field and wordmark placed to fit it.
  Last on the list; bob likes them as they are.
