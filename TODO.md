# Next

- **btrfs and snapshots, test in a VM:** written 2026-11-29, not run yet. Installer: btrfs
  first in the list, subvolumes `@`, `@home`, `@log`, `@pkg`, `@snapshots`; snapper and
  snap-pac; `bin/yunagi-snapshots` keeps each snapshot's kernel in /boot/yunagi-snapshots,
  writes Limine's Snapshots entries and does `rollback`; a started snapshot gets a tmpfs
  overlay (boot/snapshots, udev-based initramfs only). Check: fstab after archinstall,
  starting a snapshot, rollback, encrypted root, BIOS. Later a Snapshots page in Settings.
- **Image install:** build a zstd-compressed btrfs image of Arch and Yunagi with
  the ISO and write it to disk, instead of installing packages one by one
  (Omarchy installs in under a minute this way). This also makes every ISO
  offline.
- **Installer, look and disk step, test in a VM:** written 2026-11-29. Background `BG` at the
  top of yunagi-install (navy #0f1226 to try; grey as Omarchy's if it does not fit), the logo
  stays in the rainbow, each question takes the next rainbow colour, the maze way is drawn in
  the rainbow. Disk step: Full disk install (with a confirm) / Free space install / Manual
  partitioning (cfdisk, then pick root and EFI) / Choose a different disk.
- **SDDM on Wayland:** the login screen draws with its own Xorg, which stays running after
  login (about 80 MB). `DisplayServer=wayland` with a small compositor for the greeter
  (Weston, or KWin with KDE) leaves no Xorg running; xorg-server stays installed (sddm needs
  it). The login keyboard layout then moves from the Xorg config in install.sh to the
  compositor's. With the installer work, tried in a VM so the login cannot lock anyone out.
- **Firewall:** nftables stays the default (Settings → Config → Firewall). Try
  firewalld in a VM from the ISO; if it fits, offer it as an option.
- **KDE** beside Hyprland (`--kde`, in the installer as Yunagi + KDE; GNOME and Minimal
  are gone). Left: AI and AI Usage in Plasma are plain (`yunagi-ai menu`,
  `yunagi-ai-usage show`), maybe a Plasma panel widget for usage like the bar's robot.
  KDE without Hyprland is not offered.
- **Icons in four colours** (bob 2026-11-30): our own icons, drawn the way the pointers are
  (`cursors/make.py`: SVG on a grid, rendered by a script), in four colour variants to choose
  between. Show examples in an artifact first, as with the pointers. bob is happy with the
  pointers and likes the pixel style a lot.
- **Language choice** (Swedish, English, Norwegian, Danish).

# Later, maybe

- **yunagi-apps: own repo or into Yunagi?** (bob 2026-11-30) Kaku, Kazu and Utsu are in
  their own repo so they can be used without Yunagi, but it is only local (no GitHub, tag
  v0.1 set on e11b96f 2026-11-30). Either push it with its tags, or move the apps into this
  repo (`apps/`) and drop apps.version and the clone in install.sh, yunagi-update and the ISO.
  bob doubts anyone wants them standalone.

- **UEFI boot menu** of the ISO in Yunagi's look; probably not our own.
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
