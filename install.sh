#!/usr/bin/env bash
# yunagi — installs packages and puts the config in the user's home
#
#   ./install.sh                        as the user, asks for sudo
#   install.sh --user NAME [--kde] [--session hyprland|plasma] [--apps] [--keyboard LAYOUT]
#                                       as root, e.g. in arch-chroot from the ISO
#   install.sh --config-only [--user NAME]
#                                       only the config in the home, no packages or sudo
#                                       (as root for another account, e.g. the AI account)
#
# Yunagi: Hyprland with the Yunagi shell and SDDM. --kde adds KDE Plasma beside it
# (packages-kde.txt, the config in kde/); --session is the one SDDM starts first.
# The choice is kept in /etc/yunagi/desktops for yunagi-update.
set -euo pipefail

cd "$(dirname "$(readlink -f "$0")")"
repo=$PWD

user=$USER
apps=ask
keyboard=
kde=
session=
config_only=no
while [ $# -gt 0 ]; do
    case $1 in
        --user) user=$2; shift ;;
        --apps) apps=yes ;;
        --no-apps) apps=no ;;
        --keyboard) keyboard=$2; shift ;;
        --kde) kde=yes ;;
        --session) session=$2; shift ;;
        --desktop) shift ;;  # older callers; Yunagi is the only desktop
        --config-only) config_only=yes ;;
        *) echo "unknown option: $1" >&2; exit 1 ;;
    esac
    shift
done
home=$(getent passwd "$user" | cut -d: -f6)

if [ "$EUID" -eq 0 ]; then
    chroot=yes
    as_root() { "$@"; }
    as_user() { runuser -u "$user" -- env HOME="$home" "$@"; }
    [ "$apps" = ask ] && apps=no
else
    chroot=no
    as_root() { sudo "$@"; }
    as_user() { "$@"; }
fi

# KDE: as chosen before (a second run), else asked when run by hand
if [ -z "$kde" ]; then
    if grep -qw kde /etc/yunagi/desktops 2>/dev/null; then kde=yes
    elif [ "$chroot" = no ] && [ "$config_only" = no ]; then
        read -rp "Also KDE Plasma beside Hyprland? [y/N] " answer
        [[ $answer == [yY]* ]] && kde=yes || kde=no
    else kde=no; fi
fi
[ -n "$session" ] || { [ "$kde" = yes ] && session=plasma || session=hyprland; }
case $session in hyprland|plasma) ;; *) echo "unknown session: $session" >&2; exit 1 ;; esac
[ "$kde" = yes ] || session=hyprland

pkgs() { grep -hv -e '^#' -e '^$' "$@" | as_root pacman -S --needed --noconfirm -; }
svc_enable() { if [ "$chroot" = yes ]; then systemctl enable "$@"; else sudo systemctl enable --now "$@"; fi; }

# The firewall: nftables, incoming dropped except replies,
# loopback and ping; outgoing open. An existing ruleset of your own is kept.
firewall() {
    # Replaced only when missing, Arch's untouched file or an untouched Yunagi version;
    # rules you added stay
    local f=/etc/nftables.conf c
    if [ ! -f $f ] || ! pacman -Qkk nftables 2>&1 | grep -q " $f "; then
        as_root install -Dm644 default/nftables.conf $f
        return
    fi
    for c in $(git log --format=%H -- default/nftables.conf 2>/dev/null); do
        if git show "$c:default/nftables.conf" | cmp -s - $f; then
            as_root install -Dm644 default/nftables.conf $f
            return
        fi
    done
}

if [ "$config_only" = no ]; then

# --- System -----------------------------------------------------------------

if [ "$apps" = ask ]; then
    read -rp "Also install the programs in apps.txt? [y/N] " answer
    [[ $answer == [yY]* ]] && apps=yes || apps=no
fi
# One pacman run, so its hooks (font and icon caches) run once
lists=(packages-common.txt)
lists+=(packages.txt)
[ "$kde" = yes ] && lists+=(packages-kde.txt)
[ "$apps" = yes ] && lists+=(apps.txt)
pkgs "${lists[@]}"

# Boot: Ion for existing Limine installs (Limine menu and Plymouth splash).
as_root python3 boot/configure.py

firewall
# Milder lockout after wrong passwords (5 tries, 2 minutes)
as_root install -Dm644 default/faillock.conf /etc/security/faillock.conf
# Chromium without Google's services (Safe Browsing, updates, sync, translate, suggestions)
as_root install -Dm644 default/chromium-policy.json /etc/chromium/policies/managed/yunagi.json
svc_enable NetworkManager bluetooth power-profiles-daemon nftables

# The SSH agent (gcr-ssh-agent) is off until you turn it on: System → SSH in the menu
# Packages tool (yunagi-pkg): prebuilt on the ISO, otherwise built from source;
# Rust stays only if it was already installed
if [ -x yunagi-pkg/yunagi-pkg ]; then
    as_root install -Dm755 yunagi-pkg/yunagi-pkg /usr/local/bin/yunagi-pkg
else
    had_rust=$(pacman -Q rust 2>/dev/null || true)
    as_root pacman -S --needed --noconfirm rust
    build=$(mktemp -d)
    as_root env CARGO_HOME="$build/cargo" cargo build --release --manifest-path yunagi-pkg/Cargo.toml --target-dir "$build/target"
    as_root install -Dm755 "$build/target/release/yunagi-pkg" /usr/local/bin/yunagi-pkg
    as_root rm -rf "$build"
    [ -n "$had_rust" ] || as_root pacman -Rns --noconfirm rust
fi
as_root install -Dm644 yunagi-pkg/yunagi-pkg.desktop /usr/share/applications/yunagi-pkg.desktop
as_root install -Dm644 yunagi-pkg/yunagi-pkg.svg /usr/share/icons/hicolor/scalable/apps/yunagi-pkg.svg
# Kaku, Kazu and Utsu (apps/)
appsdir="$repo/apps"
if [ -f "$appsdir/dist/kaku" ]; then  # -f: archiso makes ISO files 644
    # Built when the ISO was made: copied in, no compiler needed
    for a in kaku kazu utsu miru; do
        as_root install -Dm755 "$appsdir/dist/$a" "/usr/local/bin/$a"
        as_root install -Dm644 "$appsdir/$a/$a.desktop" "/usr/share/applications/$a.desktop"
        as_root install -Dm644 "$appsdir/$a/$a.svg" "/usr/share/icons/hicolor/scalable/apps/yunagi-$a.svg"
    done
    as_root gtk-update-icon-cache -q /usr/share/icons/hicolor 2>/dev/null || true
    # Only for this install: a later version is built from source by yunagi-update
    as_user rm -rf "$appsdir/dist"
else
    as_root sh "$appsdir/build.sh"
fi
# AI page and usage (root runs yunagi-ai through pkexec, so it lives where only root writes)
as_root install -Dm755 -t /usr/local/bin bin/yunagi-ai bin/yunagi-ai-login bin/yunagi-ai-usage
# Dictation (Alt+Space): Voxtype's binary; the speech model downloads on first use
as_root bash bin/yunagi-dictation install ||
    echo "Voxtype not installed; later: sudo ~/.local/bin/yunagi-dictation install"

# Login: SDDM with the Yunagi theme, active from the next boot
# Files of your own there (theme.conf.user, a video) stay
as_root install -d /usr/share/sddm/themes/yunagi
as_root cp -r sddm/yunagi/. /usr/share/sddm/themes/yunagi/
as_root install -Dm644 sddm/sddm.conf.d/yunagi.conf /etc/sddm.conf.d/yunagi.conf
as_root systemctl enable sddm
# The desktops for yunagi-update, and the session SDDM offers first (it remembers the last one)
printf 'hyprland%s\n' "$([ "$kde" = yes ] && echo ' kde')" | as_root install -Dm644 /dev/stdin /etc/yunagi/desktops
if ! as_root test -s /var/lib/sddm/state.conf; then
    printf '[Last]\nSession=/usr/share/wayland-sessions/%s.desktop\nUser=%s\n' "$session" "$user" |
        as_root install -D -m644 -o sddm -g sddm /dev/stdin /var/lib/sddm/state.conf 2>/dev/null || true
fi

# Encrypted root: the disk password already proved who you are, so log in automatically
root_src=$(findmnt -no SOURCE / | sed 's/\[.*//')
if [ "$(lsblk -no TYPE "$root_src" 2>/dev/null)" = crypt ]; then
    printf '[Autologin]\nUser=%s\nSession=%s.desktop\n' "$user" "$session" |
        as_root install -Dm644 /dev/stdin /etc/sddm.conf.d/autologin.conf
fi

# Keyboard layout for the login screen (X11 config, read by SDDM)
if [ -n "$keyboard" ]; then
    printf 'Section "InputClass"\n    Identifier "keyboard"\n    MatchIsKeyboard "on"\n    Option "XkbLayout" "%s"\nEndSection\n' "$keyboard" |
        as_root install -Dm644 /dev/stdin /etc/X11/xorg.conf.d/00-keyboard.conf
fi

# Snapshots before every pacman run, startable from Limine; only on the installer's btrfs layout
if [ "$(findmnt -no FSTYPE /)" = btrfs ] && [ -d /.snapshots ]; then
    as_root pacman -S --needed --noconfirm snapper snap-pac
    as_root python3 bin/yunagi-snapshots setup
fi

fi # config_only

# fish as the shell; config-only too when run as root (the AI account)
if [ "$config_only" = no ] || [ "$EUID" -eq 0 ]; then
    [ "$(getent passwd "$user" | cut -d: -f7)" = /usr/bin/fish ] || as_root chsh -s /usr/bin/fish "$user"
fi

# --- User -------------------------------------------------------------------

# Yunagi lives in ~/.local/share/yunagi; the files in ~/.config are the user's own copies
share="$home/.local/share/yunagi"
# Run from that copy with Yunagi (1.0 or later) already set up: the first yunagi-update after
# an ISO install. As in later updates, only files you do not have are added
keep=no
[ "$repo" = "$share" ] && [ -L "$home/.config/quickshell" ] && keep=yes
if [ "$repo" != "$share" ]; then
    as_user mkdir -p "$(dirname "$share")"
    as_user rm -rf "$share"
    if [ "$EUID" -eq 0 ]; then
        # The repo may sit in another home the user cannot read
        cp -a "$repo" "$share"
        chown -R "$user:" "$share"
    else
        cp -a "$repo" "$share"
    fi
fi

# Yunagi's pointer themes (cursors/, made by cursors/make.py) in ~/.local/share/icons:
# Hyprland starts without XDG_DATA_DIRS and finds pointers only there, not in /usr/share/icons
as_user mkdir -p "$home/.local/share/icons"
for t in $(cd "$share/cursors" && ls -d Yunagi*); do
    as_user rm -rf "$home/.local/share/icons/$t"
    as_user cp -r "$share/cursors/$t" "$home/.local/share/icons/$t"
done

# Shared media in /home/delat; ~/Pictures/wallpapers becomes a link there (needs root,
# so not for --config-only as the user)
if [ "$config_only" = no ] || [ "$EUID" -eq 0 ]; then as_root bash "$repo/shared-media.sh" "$user"; fi

# Copy the config into the home directory; existing files that differ are backed up,
# or left alone with keep
backup="$home/.yunagi-backup-$(date +%F-%H%M%S)"
while IFS= read -r -d '' f; do
    rel=${f#*/}  # home/… or kde/…
    [[ $rel == Pictures/wallpapers/* && -L $home/Pictures/wallpapers ]] && continue
    dst="$home/$rel"
    # Links from older installs that used stow
    p=$dst
    while [ "$p" != "$home" ]; do
        if [ -L "$p" ] && [[ $(readlink "$p") == *yunagi/home/* ]]; then as_user rm "$p"; fi
        p=$(dirname "$p")
    done
    [ "$keep" = yes ] && [ -e "$dst" ] && continue
    if [ -e "$dst" ] && ! cmp -s "$f" "$dst"; then
        as_user mkdir -p "$backup/$(dirname "$rel")"
        as_user mv "$dst" "$backup/$rel"
    fi
    as_user install -D -m "$(stat -c %a "$f")" "$f" "$dst"
done < <(find home -type f -print0
         if [ "$kde" = yes ]; then
             if [ "$config_only" = yes ]; then
                 printf '%s\0' kde/.config/plasma-workspace/env/yunagi.sh
             else
                 find kde -path kde/panel -prune -o -type f -print0
             fi
         fi)
[ -d "$backup" ] && echo "Old files moved to $backup"

# Quickshell (bar and menus) runs from Yunagi's copy, so updates reach it; copies in
# ~/.config/quickshell from older installs are moved to the backup
qs="$home/.config/quickshell"
if [ -d "$qs" ] && [ ! -L "$qs" ]; then
    as_user mkdir -p "$backup/.config"
    as_user mv "$qs" "$backup/.config/quickshell"
    echo "Old Quickshell files moved to $backup/.config/quickshell"
fi
as_user ln -sfn "$share/default/quickshell" "$qs"
as_user mkdir -p "$home/.local/state/yunagi"

# The scripts are links into Yunagi's copy as well (yunagi-ai and its usage timer are in
# /usr/local/bin, where the AI account reaches them); older copies go to the backup
as_user mkdir -p "$home/.local/bin"
for f in "$share"/bin/yunagi-*; do
    n=${f##*/}
    case $n in yunagi-ai|yunagi-ai-login|yunagi-ai-usage) continue ;; esac
    dst="$home/.local/bin/$n"
    if [ -e "$dst" ] && [ ! -L "$dst" ]; then
        as_user mkdir -p "$backup/.local/bin"
        as_user mv "$dst" "$backup/.local/bin/$n"
    fi
    as_user ln -sfn "$f" "$dst"
done

# Yunagi's skill for AI agents: Claude and Grok read ~/.claude/skills, Codex ~/.codex/skills
for d in .claude/skills .codex/skills; do
    as_user mkdir -p "$home/$d"
    as_user ln -sfn "$share/default/agents/skills/yunagi" "$home/$d/yunagi"
done

# KDE: Yunagi's themes as colour schemes in Settings → Colours
[ "$kde" = yes ] && [ "$config_only" = no ] && as_user "$share/bin/yunagi-theme" kde --all >/dev/null

# Keyboard layout for Hyprland, in settings.lua where the settings menu changes it
if [ -n "$keyboard" ] && [ ! -e "$home/.config/hypr/settings.lua" ]; then
    as_user "$home/.local/bin/yunagi-settings" set kb_layout "$keyboard" >/dev/null
fi

# TerminalTextEffects for the screensaver (MIT, only on PyPI and AUR): its own venv
as_user sh -c 'python3 -m venv "$HOME/.local/lib/yunagi-tte" && "$HOME/.local/lib/yunagi-tte/bin/pip" install -q terminaltexteffects==0.15.0' \
    || echo "TerminalTextEffects not installed; the screensaver shows the logo without effects"

if [ "$keep" = no ]; then  # the theme chosen since stays
as_user matugen image "$home/Pictures/wallpapers/stars.jpg" \
    -m dark -t scheme-vibrant --source-color-index 0

gs="gsettings"
[ "$chroot" = yes ] && gs="dbus-run-session gsettings"
as_user $gs set org.gnome.desktop.interface gtk-theme adw-gtk3-dark
as_user $gs set org.gnome.desktop.interface color-scheme prefer-dark
as_user "$share/bin/yunagi-icon-colors" || true
as_user $gs set org.gnome.desktop.interface icon-theme Yunagi-Papirus-Dark
as_user $gs set org.gnome.desktop.interface cursor-theme Yunagi
as_user $gs set org.gnome.desktop.interface cursor-size "$(cat "$home/.local/state/yunagi/pointer-size" 2>/dev/null || echo 32)"
else
"$share/bin/yunagi-icon-colors" || true
[ "$(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null)" != "'Papirus-Dark'" ] ||
    gsettings set org.gnome.desktop.interface icon-theme Yunagi-Papirus-Dark
fi # keep

[ "$config_only" = yes ] && echo "Done." || echo "Done. Reboot to log in."
