# Next

- **Snapshots page in Settings:** list, start and roll back snapshots without the terminal.
- **SDDM on Wayland:** the login screen draws with its own Xorg, which stays running after
  login (about 80 MB). `DisplayServer=wayland` with a small compositor for the greeter
  (Weston, or KWin with KDE) leaves no Xorg running; xorg-server stays installed (sddm needs
  it). The login keyboard layout then moves from the Xorg config in install.sh to the
  compositor's. With the installer work, tried in a VM so the login cannot lock anyone out.
  Try Hyprland as the greeter's compositor first (2026-12-13): it is installed already, so no
  Weston. Omarchy 4.6.1 left SDDM for greetd with Hyprland and a Quickshell greeter; not for
  Yunagi, as the choice of desktop, switching user and the login theme would have to be rebuilt.
- **Firewall:** nftables stays the default (Settings → Config → Firewall). Try
  firewalld in a VM from the ISO; if it fits, offer it as an option.
- **Neovim default** (bob 2026-12-12): close to plain LazyVim, with Yunagi's look, the floating
  terminal and explorer, and `Alt` navigation; `jk` and Swedish spelling go. When bob is
  happy with his own setup.
- **Guide: changing Neovim** (bob 2026-12-12): which file in `~/.config/nvim` holds what (keys,
  options, plugins, look), how to add your own and how to get Yunagi's default back.
- **Dotfiles setup** (bob 2026-12-12): a ready-made one for others to take over: their own
  config in a git repo, linked into `~/.config`, the same on every machine.
- **Language choice** (Swedish, English, Norwegian, Danish).

# Skills for the agents (bob 2026-12-31)

- **Yunagi's skill for Pi:** Pi reads the same `SKILL.md` format, but `install.sh` and
  `bin/yunagi-update` only link the skill for Claude, Codex and Grok. Link it for Pi too and
  try it with a local model; `/skill:yunagi` loads it by hand if the model misses it.
- **Split the skill** into smaller ones (themes, browser, shared terminal), so a small model
  has less to read.
- **New skills** only when the same instructions keep being repeated to an agent.

# Look and effects (bob 2026-12-31)

A bigger visual step, inspired by Omarchy 4. Inspiration only: we write our own and copy none
of their code. Nothing is decided: go through the list with bob and pick before building. The
paths are in Omarchy's repo, to see how something behaves. Video of transitions, the picture
picker and floating windows: https://x.com/dhh/status/2138682578450391199

- **Theme change with a transition:** the old picture is held as a cover and opens with a
  slanted cut or a fade once the new theme is in place
  (`shell/services/BackgroundSwitch.qml`, `BackgroundIntro.qml`).
- **Theme and wallpaper picker with pictures** in place of a list of names
  (`shell/plugins/image-picker/`, `theme-browser/`).
- **Startup and shutdown without black gaps:** a cover in the theme's look that fades into
  the desktop, and into Plymouth on the way out (`shell/startup-cover.qml`,
  `shell/services/ShutdownCover.qml`).
- **Shader screensavers** beside the text ones (`themes/*/screensaver/screensaver.frag`,
  `default/screensavers/medusa/`).
- **Moving wallpapers:** video loops, on burken only, not on laptops
  (`omarchy-theme-bg-loops`).
- **Faster window and menu animations:** Omarchy uses the same curves with about a fifth
  shorter times (a window opens in 0.33 s, ours in 0.41 s). Only numbers in
  `default/hypr/hyprland.lua`.
- **Floating sizes on Super+F:** tiled → fullscreen → floating large → floating small → tiled,
  centred; for example 80 % and 50 % of the screen.
- **Small functions:** emoji picker, QR code from the screen, pop a window out so it stays on
  top, show pressed keys while recording.

# Later, maybe

- **Share the Packages build script** if the build steps change again. Move the
  common steps from `install.sh` and `bin/yunagi-update` into `yunagi-pkg/build.sh`.
  Keep the prebuilt ISO binary and run Cargo without root during updates.
  The benefit is one place to maintain the build, with little change in total lines.

- **Image install** (bob 2026-11-30, on hold 2026-12-02): build.sh pacstraps Arch and Yunagi
  into a folder and packs it as `system.tar.zst` on the ISO; the installer partitions, unpacks
  it and then sets only user, password, hostname, timezone, keyboard, fstab, Limine and the
  initramfs. One ISO, always offline. On hold: the ISO would be about 3.5–4 GB, and a GitHub
  release file may be at most 2 GB. Idea (bob 2026-12-02): it replaces the offline ISO, so two
  ISOs: the online one on GitHub and the image one on techbob.se (only the latest version),
  linked from the release with its sha256. Traffic is fine (20 TB a month, about 5000
  downloads); check the VPS's disk. Released as Yunagi 2.0.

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
