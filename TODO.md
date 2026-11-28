# Next

- **btrfs and snapshots:** btrfs by default with subvolumes (`@`, `@home`, `@log`,
  `@pkg`), snapper and snap-pac for a snapshot before and after every pacman run,
  and snapshots as Limine boot entries (our own, since `limine-snapper-sync` is
  only in the AUR).
- **Image install:** build a zstd-compressed btrfs image of Arch and Yunagi with
  the ISO and write it to disk, instead of installing packages one by one
  (Omarchy installs in under a minute this way). This also makes every ISO
  offline.
- **UEFI boot menu** of the ISO in Yunagi's look.
- **Installer, look and disk step** (bob 2026-11-27, from Omarchy's installer): the whole
  installer in Yunagi's rainbow colours, a big pixel-style YUNAGI wordmark on top as
  Omarchy's, and not a plain black background (Omarchy's has a coloured one). Disk step
  as Omarchy's: "Select installation mode on /dev/nvme0n1" → Full disk install / Free
  space install (alongside existing data) / Choose a different disk, plus **Manual
  partitioning** (make the partitions yourself). Erase any disk from there too, without
  dropping to the shell. More on the colours to come from bob.
- **Firewall:** nftables stays the default (Settings → Config → Firewall). Try
  firewalld in a VM from the ISO; if it fits, offer it as an option.
- **KDE** beside Hyprland (`--kde`, in the installer as Yunagi + KDE; GNOME and Minimal
  are gone). Left: AI and AI Usage in Plasma are plain (`yunagi-ai menu`,
  `yunagi-ai-usage show`), maybe a Plasma panel widget for usage like the bar's robot.
  KDE without Hyprland is not offered.
- **Yunagi's own pointer theme** (no third party): drawn as SVG in the repo, rendered to
  Xcursor files at a few sizes (rsvg-convert + xcursorgen), with links for every pointer
  name (arrow, hand, text, busy, resize, move, crosshair, not allowed …). Xcursor works in
  both Hyprland and KDE; set by install.sh and yunagi-plasma-setup. Plan: bob takes 2–3
  style ideas from Grok as pictures, picks one; the pointers are then drawn as SVG in that
  style (12–15 shapes, a spinning Yunagi diamond for busy) and tried live.
- **An icon for Kaku** (the text editor, yunagi-edit), made in the same round as the
  pointers: style from Grok, drawn as SVG. Until then it borrows accessories-text-editor.
- **Our own calculator**, C++ and Qt Quick like Kaku, in place of borrowing Omarchy's
  omacalc: a floating window at a fixed size, Yunagi's theme.
- **Our own screenshot tool**, so Yunagi does not build on Omasnap (bin/yunagi-omasnap,
  bin/yunagi-screenshot): very close to Omasnap in what it does and how it feels
  (region, window, full screen, annotate, OCR, a notice with Open and Edit), but ours.
- **Clock app in the bar:** timer, stopwatch and alarms in a panel from the clock, in the
  look of the other panels, with the time left shown in the bar while one runs. Could take
  in the reminders (ReminderPanel, yunagi-reminder) so time things are in one place, and
  let a reminder be set for a chosen time (in 1 h 30, or at 14:30), not only the presets.
  Wheels in the reminder panel were tried 2026-11-28 and felt too much there.
- **Notifications redone:** the popups and the list (Notifications.qml) in the newer
  look of the panels and menus.
- **Sounds for things:** a small set of Yunagi sounds (notification, reminder, end of an
  eye break, screenshot, plugged in, volume) instead of the freedesktop theme, with a
  setting to turn them off. Today: camera-shutter for screenshots; bell at the end of an eye break and when
  volume or brightness reaches the top.
- **Language choice** (Swedish, English, Norwegian, Danish).

# Later, maybe

- **Network tool:** our own, in Yunagi's look, for what the network panel does not
  do (VLAN, bridges, saved connections). Until then the panel has IPv4 and DNS of
  the current connection, and More settings… opens nm-connection-editor.
- **Themes for SDDM and the lock screen:** a theme is a background (picture or
  video) with the clock, greeting, password field and wordmark placed to fit it.
  Last on the list; bob likes them as they are.
- **A thin accent frame around windows in KDE**, as in Hyprland but subtler. Tried
  2026-11-27: Breeze's border size Tiny and outline Maximum show no difference (reverted);
  an Aurorae decoration is slower than Breeze; a C++ fork of Breeze must be rebuilt for every
  Plasma release; Klassy (a Breeze fork that draws accent frames) is AUR only. None taken.
- **Klassy on burken only** (bob 2026-11-27): maybe try it locally from AUR for the accent
  frames, outside Yunagi.
