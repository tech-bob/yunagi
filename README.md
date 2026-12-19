# Yunagi

A desktop for Arch Linux: Hyprland with a custom Quickshell shell. Packages come
only from Arch's official repositories; the AUR is opt-in through the Packages
tool (`yunagi-pkg`).

Version **1.7.12**. See [`TODO.md`](TODO.md) for what comes next.

## Installation

### From the ISO

Download the ISO from [Releases](https://github.com/tech-bob/yunagi/releases),
write it to a USB stick and boot from it; it runs just as well in a virtual
machine. To write it, copy it onto a [Ventoy](https://www.ventoy.net) stick, use
balenaEtcher, or:

```
sudo dd if=yunagi-*.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

The installer starts by itself. It asks for language, keyboard, time zone, user,
password, encryption, computer name, desktop and disk (erase the whole disk, use
free space or existing partitions), then installs Arch and the version of Yunagi
included on the ISO. After first login, open **Packages** and press `u` to update
Arch and Yunagi. The desktop is
**Yunagi** (Hyprland) or **Yunagi + KDE** (KDE Plasma beside it, with the one that
starts first chosen there; in KDE, kitty, the bar, btop and the folders follow the colour
scheme chosen in System Settings, and **Yunagi Soft** and **Yunagi Pixel** are among its Icons). For plain Arch, press Esc on the welcome screen and run
`archinstall`.

Disk encryption is chosen by default: the root is encrypted with LUKS2 using the
user's password, asked for at boot, and after that you are logged in
automatically. Without encryption the login screen asks for the password.

### Already on Arch

With a sudo user:

```
git clone https://github.com/tech-bob/yunagi
cd yunagi
./install.sh
```

It asks whether to add **KDE Plasma** beside Hyprland.

Yunagi is kept in `~/.local/share/yunagi`, and the bar and menus (Quickshell), the
Hyprland defaults and the `yunagi-*` scripts run from there, so an update only
replaces that folder. `~/.config/quickshell` and the scripts in `~/.local/bin` are
links into it. The rest of `~/.config` (kitty, fish, nvim, tmux, btop, GTK, matugen) are
copies you own; files they replace are moved to `~/.yunagi-backup-<date>`.

### Updating

`yunagi-update`, or **Update Yunagi** in the main menu: moves to the latest release
(tag `v*`) on GitHub, installs new
packages and the system files, adds config files that are new and restarts the bar.
When copying defaults, the updater skips existing files and any path containing a
symlink inside your home. This keeps new defaults out of linked dotfiles directories.
The AI account's copy and config are updated in the same run. The first run on an install from the ISO turns
`~/.local/share/yunagi` into a git clone and applies what changed since the ISO's release.

In KDE, the AI usage and dictation widgets link to Yunagi's copy of the code.
The first update that links them saves the previous widget folders in
`~/.yunagi-backup-plasmoids-*`. Existing widget links and your panel layout stay in place.

Yunagi sets firewall and account lockout defaults on first installation only.
Updates, including the first update after an ISO install, leave the firewall service
and both files alone. To review new defaults, compare `/etc/nftables.conf` and
`/etc/security/faillock.conf` with `default/nftables.conf` and `default/faillock.conf`
in `~/.local/share/yunagi`. Apply the changes you want manually.

Older installs without `yunagi-update`:

```
curl -fsSLo /tmp/yunagi-update https://raw.githubusercontent.com/tech-bob/yunagi/main/bin/yunagi-update && bash /tmp/yunagi-update
```

Optional flags (useful from the ISO chroot or scripts):

```
./install.sh --user NAME [--kde] [--session hyprland|plasma] [--apps|--no-apps] [--keyboard LAYOUT]
```

- `--user` — install for this user (required when run as root)
- `--kde` — add KDE Plasma (`packages-kde.txt`, the config in `kde/`); kept in `/etc/yunagi/desktops`
- `--session` — the session SDDM offers first (default: plasma with `--kde`)
- `--apps` / `--no-apps` — install or skip the programs in `apps.txt`
- `--keyboard` — set the login-screen and desktop keyboard layout

## Keybindings

| Key | Action |
|---|---|
| `Super+Return` | Terminal |
| `Super+Space` | Menu |
| `Super+Ctrl+Space` | Launcher |
| `Super+K` | Keybinds |
| `Super+U` | AI usage |
| `Super+E` | File manager |
| `Super+W` | Firefox |
| `Super+H` | Hermes (when installed from the AI page) |
| `Super+F` | Fullscreen, then floating, then tiled again |
| `Super+Page_Up` | Maximize (the bar stays) |
| `Super`+arrows | Focus (`+Shift` moves the window) |
| `Super+Tab` | Next workspace (`+Shift`: previous, `+Alt`: the last one) |
| `Super`+left drag | Move a floating window |
| `Super`+right drag, `Super+Alt`+left drag | Resize a window (the second for touchpads) |
| `Super+V` | Clipboard history |
| `Super+B` | System information |
| `Super+Y` | Packages |
| `Super+M` | Power menu |
| `Super+L` | Lock |
| `Super+T` | Night light |
| `Super+J` | Toggle half/full column width |
| `Super+C` | Close window |
| `Super+1–0` | Workspace (`+Shift` moves the window, `+Shift+Alt` sends it and stays) |
| `Super+Ctrl+Tab` | Window map: every workspace and its windows |
| `Super+A` | Scratchpad (`+Shift` moves the window there) |
| `Super+S`, `Print` | Screenshot of a region (`Super+Print`, `Ctrl+Print`: the screen); in Utsu: drag an area, click a window, or beside them for the screen |
| `Super+Shift+T` | Text from the screen: drag over it, and it is copied (Utsu, tesseract) |
| `Super+Shift+S`, `Shift+Print` | Screenshot of a window you click |
| `Alt+Shift+S` | Screenshot of a region into /home/delat/screenshots, for the AI account |
| `Alt+Space` | Start or stop local dictation with Voxtype and Whisper. In Hyprland, the panel also offers hold to talk and text is pasted automatically. In KDE, use the same shortcut or open the microphone widget to start and stop; the text is pasted too (eitype, through KDE's portal for input). Both desktops share your language choice and downloaded models. |
| `Ctrl` twice | Find the pointer |

Open Settings → Keybinds (`Super+K`) and press `Tab` or `Shift+Tab` to switch
between Desktop, Neovim and tmux. Search by action or key. Desktop shows the
current Hyprland bindings. Neovim and tmux show selected defaults.
In tmux, `Ctrl+b → c` means press `Ctrl+b`, release it, then press `c`.
`Alt+t` toggles the tmux popup directly. `Ctrl+/` opens Neovim's own terminal.

To list personal shortcuts first, create `~/.config/yunagi/keybinds.json`.
This file only changes the list. Define the mappings in Neovim separately.

```json
{
  "neovim": [
    { "label": "Close file", "value": "ö" }
  ]
}
```

### Neovim and tmux

Neovim is LazyVim; these are Yunagi's own keys on top of it and of tmux (`Space` alone lists the rest):

| Key | Action |
|---|---|
| `Space e` | Explorer, floating (closes when a file opens) |
| `Space E` | Explorer as a sidebar |
| `Space h` | Start page |
| `Alt+h/j/k/l`, `Alt`+arrows | Between Neovim windows and tmux panes |
| `Alt+t` | Floating terminal in tmux |
| `jk` | Esc in insert mode |

## Menu

`Super+Space`, or a click on the mark in the bar.

| Page | What is on it |
|---|---|
| Apps | The app launcher (`Super+Ctrl+Space`) |
| Packages | The Packages tool |
| AI | The account the agents run in (the AI account or your own, switch either way), the shared folders in /home/delat, Grok Bot and Hermes; the agents are in the panel under the robot in the bar |
| Appearance | Theme, background, style (rounded or square), font, icons (soft folders and files, or pixel with the apps too), pointer, menu size, transparency (the bar, panels and menus, windows) |
| Settings | Screensaver and night light, lock screen, sounds; keyboard, mouse & touchpad, keybinds; git, SSH |
| System | Audio, display, Bluetooth, network; system information, config files (Hyprland, kitty, fish, Neovim, the firewall …) |

Esc goes back; the button in the corner opens the power menu. Searching on the first
page finds apps as well.
The panels in the bar (audio, network and so on) close with Esc or a click beside
them.

Your own Hyprland lines go in `~/.config/hypr/hyprland.lua`, below the line that
loads Yunagi's defaults; they win over the defaults.

## AI

Menu → AI sets up an AI account without sudo, which shares `/home/delat` with you.
Create account comes first: the user, the group `delat` and Yunagi's config in its
home. The account can log in on a tty of its own (e.g. Ctrl+Alt+F3) and start its
desktop with `start-hyprland`; Power → Switch user opens the login screen instead.
**Use my own account** makes the agents panel install, sign in and start the agents as
you, with access to your files; **Switch back** returns to the AI account. Neither removes
the other account's files or sign-ins, and each account signs in on its own. Codex runs
without approvals and sandbox only in the AI account.
The page also lists the shared folders in `/home/delat`, installs Grok Bot and Hermes
(from the AUR) and the shared terminal (`tmuxdela`, `tmuxdelaw`) through which you let
an agent into your tmux. A sudo rule lets you run commands as the AI account (not
the other way, and not as root), so the agents panel needs no terminal.

The robot on the right of the bar (`Super+U`) opens the agents panel: Claude Code, Codex
and Grok CLI install, sign in (open the page, type the code) and start there, in kitty
as the AI account, with each plan's usage under them. The robot turns yellow from
70 % and red from 90 % of the most used limit; Menu → AI → Usage shows every window
with its pace. A timer reads the numbers every 5 minutes; only the percentages leave
the AI account. In KDE the same robot sits in Plasma's panel (the widget AI usage), with
the usage and a button for the AI menu.

The agents get a Yunagi skill (`default/agents/skills/yunagi`, linked into
`~/.claude/skills` and `~/.codex/skills`): the account, `/home/delat`, the shared
terminal and Yunagi's files and commands, so they know how this desktop works.

## Apps

Yunagi's own apps (`apps/`, Qt), among the apps in the launcher:

| App | What it does |
|---|---|
| Kaku | Notes and text files |
| Kazu | Calculator |
| Utsu | Screenshots of an area, a window or the screen, and marking them up (`Super+S`) |
| Miru | The pictures in a folder |

## Weather

Right of the clock: the weather's icon and temperature from Open-Meteo (free, no key),
read every 15 minutes. A click opens the forecast: feels like, wind and humidity, the
next hours and five days, and the place (Trollhättan, Göteborg or Ulricehamn).

## Network

The network panel in the bar connects to Wi-Fi and VPNs. The network you are on
is at the top; a click on it sets IPv4 (automatic or manual) and DNS. More
settings…, and Menu → System → Network, open NetworkManager's connection editor.

## Password prompt

When something needs the admin password (polkit), Yunagi asks for it in its own
prompt over the whole screen. Enter confirms, Esc cancels.

## Packages

Menu → Packages (`Super+Y`), or **Packages** among the apps in KDE. The tool is
the TUI binary `yunagi-pkg`; full usage in [`docs/packages.md`](docs/packages.md).

| Key | Action |
|---|---|
| `/` | Search |
| `i` / `r` | Install / remove |
| `u` | Update everything: system, AUR and Yunagi |
| `s` | Update the system with pacman only |
| `Tab` | Switch between Installed and Search |
| `1` / `2` | Jump to Installed / Search |
| `j` / `k` | Move down / up |
| `a` | Enable the AUR (builds paru) |
| `q` | Quit |

On a normal `install.sh` run the binary is built from `yunagi-pkg/` (Rust is
installed only for the build if it was not already present). On the ISO the
binary is prebuilt, so neither Rust nor the network is needed at install time.

## Boot look

The ISO installs Limine with the **Ion** theme and a Plymouth splash;
`install.sh` applies the same theme where Limine is already in use. Details and a live Plymouth preview live in
[`boot/README.md`](boot/README.md). Visual identity (mark, palette, wordmark) is
documented in [`branding/BRAND.md`](branding/BRAND.md); the locked mark is
`branding/neon/diamant.svg`.

## Keyring and SSH

With automatic login, the first app that needs gnome-keyring asks for a password
for a new keyring: leave it empty and it stays unlocked from then on.

The SSH agent (gcr-ssh-agent) is off until you turn it on under Menu → Settings →
SSH; it is per user and asks for key passphrases in a window. Add keys with
`ssh-add`, or `AddKeysToAgent yes` in `~/.ssh/config`. The same page makes a new
ed25519 key and prints its public half.

## Firewall

nftables is on from the start: incoming connections are dropped except replies
and ping, SSH included; outgoing traffic is open. Menu → System → Config →
Firewall opens `/etc/nftables.conf` and reloads it after saving. To open a port, add a line to the `input` chain:

```
tcp dport 53317 accept
```

## Wallpaper and profile picture

Put the image in `~/Pictures/wallpapers` and choose it under Menu → Appearance →
Background; with the Yunagi theme the colours follow the picture. The lock screen's
background is chosen under Menu → Settings → Lock screen.

Yunagi shares this wallpaper folder with the AI account via
`/home/delat/yunagi/media/backgrounds`. When converting an existing folder,
Yunagi copies only visible regular files with new names to the shared folder.
It keeps the original nonempty folder, including hidden files and subfolders,
in `~/Pictures/wallpapers.old-<date>`.

The login screen shows `/usr/share/sddm/faces/<user>.face.icon`:

```
sudo cp picture.png /usr/share/sddm/faces/$USER.face.icon
```

The login screen's background can be another picture, or a video (mp4, webm, mkv or mov,
played as is; it needs qt6-multimedia). Back to the default: remove `theme.conf.user`.

```
sudo pacman -S qt6-multimedia
sudo cp video.mp4 /usr/share/sddm/themes/yunagi/
echo 'background=video.mp4' | sudo tee /usr/share/sddm/themes/yunagi/theme.conf.user
```

## Building the ISO

On Arch with `archiso` installed (needs root, about 10 GB free):

```
iso/build.sh
```

The ISO ends up in `iso/out/`. `iso/build.sh --offline` builds
`yunagi-offline-*.iso` with every package on it, for machines without a network
(several GB, so it is not on Releases).

## License

MIT, see `LICENSE`.

## Credits

Wallpapers in `home/Pictures/wallpapers`, from Unsplash (Unsplash License):
`aurora.jpg` (also SDDM's background) by Jonatan Pie, https://unsplash.com/photos/3l3RwQdHRHg;
`stars.jpg` by Jonatan Pie, https://unsplash.com/photos/h8nxGssjQXs;
`dream-big.jpg` by Randy Tarampi, https://unsplash.com/photos/U2eUlPEKIgU.
Theme backgrounds from Wikimedia Commons: Kristoffer Trolle (CC BY 2.0), sergejf
(CC BY-SA 2.0), Milan Bališin and Pavel.shyshkouski (CC BY-SA 4.0), NASA, ESA and the
Hubble Heritage Team (CC BY 4.0); see `default/themes/backgrounds/CREDITS.md`.
Inter (`branding/fonts`) by The Inter Project Authors, SIL Open Font License 1.1, see
`branding/fonts/LICENSE-Inter.txt`.
