# Next

- **Dictation in KDE** (bob 2026-12-18): Hyprland has it (yunagi-dictation, Dictation.qml).
  In KDE: the daemon in autostart, `Alt+Space` in kglobalshortcutsrc (taken from KRunner, which
  keeps `Alt+F2`), text only into the clipboard (wtype does not work in KWin), the glow as a small
  Quickshell file of its own, and a Plasma widget like the AI usage one to change the language.
- **SSH agent status in Settings:** Have `yunagi-ssh status` check
  `systemctl --user is-active --quiet gcr-ssh-agent.socket`. If another agent
  provides `SSH_AUTH_SOCK` while GCR is off, the menu should still show “Turn on”.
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
- **KDE** beside Hyprland (`--kde`, in the installer as Yunagi + KDE; GNOME and Minimal
  are gone). KDE without Hyprland is not offered.
- **Kaku: Markdown rendering** (bob 2026-12-06): code fences show their ``` and headings
  their #; tables line up only when the file pads them. glow renders the same files well
  (case4-plan.md).
- **Neovim default** (bob 2026-12-12): close to plain LazyVim, with Yunagi's look, the floating
  terminal and explorer, and `Alt` navigation; `jk` and Swedish spelling go. When bob is
  happy with his own setup.
- **Guide: changing Neovim** (bob 2026-12-12): which file in `~/.config/nvim` holds what (keys,
  options, plugins, look), how to add your own and how to get Yunagi's default back.
- **Dotfiles setup** (bob 2026-12-12): a ready-made one for others to take over: their own
  config in a git repo, linked into `~/.config`, the same on every machine.
- **Language choice** (Swedish, English, Norwegian, Danish).

# Later, maybe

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
