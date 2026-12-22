# Yunagi

Yunagi is an Arch Linux desktop built with Hyprland and Quickshell. You can
install KDE Plasma alongside it and choose your desktop at login.

Version **1.7.19** · [Releases](https://github.com/tech-bob/yunagi/releases) · [Packages guide](docs/packages.md) · [Roadmap](TODO.md)

## Installation

### From the ISO

1. Download the ISO from Releases. Boot it in a VM or write it to a USB drive
   with balenaEtcher and boot from USB.
2. Follow the installer and check the target disk. **Full disk install erases
   everything on the selected disk.**
3. The ISO installs the version of Yunagi it ships with. **After first login,
   open Packages and press `u`** to update Arch and Yunagi.

Disk encryption is on by default. Enter your password at boot to unlock the
disk and sign in automatically. With encryption off, sign in at the login screen.

### On an existing Arch system

Run as a user with sudo access. The installer sets up SDDM, changes your shell
to Fish and backs up replaced configuration files in `~/.yunagi-backup-<date>`.

```sh
git clone https://github.com/tech-bob/yunagi
cd yunagi
./install.sh
```

<details>
<summary>Installer flags</summary>

| Flag | Effect |
|---|---|
| `--kde` | Install Plasma alongside Hyprland |
| `--session hyprland` or `--session plasma` | Choose which desktop starts first (Plasma by default with `--kde`) |
| `--apps` or `--no-apps` | Install or skip the programs in [apps.txt](apps.txt) |
| `--keyboard se` | Set the login and desktop keyboard layout (Swedish in this example) |
| `--user NAME` | Choose the target account when running as root |
| `--config-only` | Set up the user's files without installing system packages |

</details>

## Getting around in Hyprland

| Shortcut | Action |
|---|---|
| `Super+Space` | Open the menu and search for apps or settings |
| `Super+Return` | Open a terminal |
| `Super+Y` | Manage packages and updates |
| `Super+S` | Take a screenshot |
| `Alt+Space` | Start or stop local dictation |
| `Super+U` | Open the AI agents panel |
| `Super+K` | Search shortcuts for the desktop, Neovim and tmux |

## Updates and personal settings

In [Packages](docs/packages.md), press `u` for a full update or `s` for pacman
only. AUR support is optional. **Update Yunagi** in the menu runs
`yunagi-update` to fetch the latest release and install any missing dependencies.

Yunagi runs its bar, scripts and KDE widgets from `~/.local/share/yunagi`.
Keep your changes in `~/.config`. For Hyprland, add them below the `dofile`
line in `~/.config/hypr/hyprland.lua`.

When adding defaults, the updater skips existing files and symlinks, including
linked dotfiles directories. Your firewall and account lockout settings stay
as you set them.

<details>
<summary>Older installations without <code>yunagi-update</code></summary>

Download the updater into an empty directory, review it and run it as your user.

```sh
curl -fLO https://raw.githubusercontent.com/tech-bob/yunagi/main/bin/yunagi-update
bash ./yunagi-update
```

</details>

## Customizing

- **KDE** — Choose a Yunagi colour scheme in System Settings. Kitty, the panel,
  btop and folder icons follow it. Under **Icons**, choose **Yunagi Soft** or **Yunagi Pixel**.
- **SSH** — Turn on the agent in **Menu → Settings → SSH**. Sign out and back in,
  then run [`ssh-add ~/.ssh/id_ed25519`](https://man.archlinux.org/man/ssh-add.1) with your key's path.
- **Firewall** — Open **Menu → System → Config → Firewall**. To allow incoming
  TCP connections on port 53317, add `tcp dport 53317 accept` inside the
  `input` chain. Saving and closing the editor reloads the [rules](default/nftables.conf).
- **Automatic login** — Leaving the [GNOME Keyring](https://wiki.archlinux.org/title/GNOME/Keyring)
  password blank skips the unlock prompt but stores the keyring contents **unencrypted**.

### Login screen

Copy your image or video to `/usr/share/sddm/themes/yunagi/`. In that directory,
edit [`theme.conf.user`](https://github.com/sddm/sddm/wiki/Theming) to use its filename.

```ini
[General]
background=photo.jpg
```

For video, install `qt6-multimedia` and use `background=video.mp4`. Remove the
`background` override to restore the default.

[SDDM](https://man.archlinux.org/man/sddm.conf.5) looks for profile pictures at
`/usr/share/sddm/faces/<username>.face.icon`. Yunagi's current theme shows only the name.

## AI accounts and shared files

In **Menu → AI**, create a separate account without sudo or run agents as
your own user. Agents running as you can access your files. On the separate
account, Yunagi starts Codex without approvals or sandboxing.

Both accounts share `/home/delat`, including the backgrounds linked from
`~/Pictures/wallpapers`. When converting an existing wallpaper folder, Yunagi
keeps the original nonempty folder in `~/Pictures/wallpapers.old-<date>`.

## Where the code lives

| Area | Start here |
|---|---|
| Installation | [ISO installer](iso/airootfs/usr/local/bin/yunagi-install) → [Desktop setup](install.sh) |
| Updates | [Updater](bin/yunagi-update) and [config file handling](home-files.sh) |
| Desktop | [Quickshell panel and menus](default/quickshell/), [Hyprland defaults](default/hypr/hyprland.lua), [KDE](kde/) |
| Apps | [Kaku, Kazu, Utsu and Miru](apps/README.md) and [Packages](yunagi-pkg/) |
| System | [Command-line tools](bin/), [boot](boot/README.md) and [snapshots](bin/yunagi-snapshots) |

## Building the ISO

On Arch, run [`iso/build.sh`](iso/build.sh) from the repo root with `archiso`,
CMake, Qt 6, LayerShellQt and Rust installed. The script uses sudo and writes
the image to `iso/out/`. Add `--offline` to bundle the packages.

## License and credits

[MIT](LICENSE) · [Visual identity](branding/BRAND.md)

- [Unsplash](https://unsplash.com/license) wallpapers by Jonatan Pie
  ([Aurora](https://unsplash.com/photos/3l3RwQdHRHg), [Stars](https://unsplash.com/photos/h8nxGssjQXs))
  and Randy Tarampi ([Dream Big](https://unsplash.com/photos/U2eUlPEKIgU)).
- [Theme backgrounds and licenses](default/themes/backgrounds/CREDITS.md)
- Inter by The Inter Project Authors, [SIL Open Font License 1.1](branding/fonts/LICENSE-Inter.txt)
- [Kuro](https://github.com/bouteillerAlan/kuro) Plasma splash by Bouteiller Alan, [GPLv3](kde/.local/share/plasma/look-and-feel/a2n.kuro/LICENSE)
