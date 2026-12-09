---
name: yunagi
description: How the Yunagi desktop this agent runs on works — the AI account and what it may reach, the shared folders in /home/delat (including the agents' notes vault /home/delat/robot), the shared tmux terminal with the admin, the AI browser (Chromium the admin sees, driven through the MCP server browser), making a new theme, and Yunagi's config, scripts and commands (themes, bar, menu, reminders, screenshots). Use it before opening or using web pages, making a theme, or working with the admin's terminal, shared files or the desktop's own setup.
---

# Yunagi

Yunagi is an Arch Linux desktop: Hyprland (Lua config), a Quickshell bar and menus, kitty,
fish, Neovim (LazyVim) and tmux, and its own Qt apps Kaku (text), Kazu (calculator), Utsu
(screenshots) and Miru (pictures). Some installs have KDE Plasma beside it (`/etc/yunagi/desktops` says `kde`); the
admin may be in Plasma, where Yunagi's bar, menu and `qs` commands are not running. You run
in the **AI account** (usually `yoda`); the person you work for is the **admin** (the
account in the group `wheel`).

## What you can and cannot reach

- Your account has **no sudo** and is in the group `delat`. Do not try `sudo`; ask the admin.
- The admin's home (`/home/<admin>`) is closed to you; yours is closed to them.
- **`/home/delat`** is shared: group `delat`, setgid, and a default ACL so a file either of
  you makes stays writable for the other. Put anything you both need here.
  - `/home/delat/screenshots`: the admin's `Alt+Shift+S` saves a screenshot of a region
    here for you. Look here when they say they sent or took a screenshot.
  - `/home/delat/yunagi/media/{backgrounds,pictures,videos}`: the desktop's pictures
    (`~/Pictures/wallpapers` links to `backgrounds`).
  - `/home/delat/terminal/delad`: the shared terminal's socket (below).
  - `/home/delat/ai-usage.json`: your agents' usage, written every 5 minutes for the bar.
  - `/home/delat/robot`, if it exists: the agents' shared notes vault (Obsidian, a git
    repo). Read its `AGENTS.md` before work on hosts, services or projects, and keep notes
    there as it says.
- The admin starts you from the agents panel (the robot in the bar) or the menu; they can
  run commands as you without a password, never the other way.

## The shared terminal

The admin shares their own terminal with you through tmux. They start it in their shell:

- `tmuxdela` — you may **watch**; `tmuxdelaw` — you may **type**.

You reach it with the socket `/home/delat/terminal/delad`, session `delad`:

```sh
tmux -S /home/delat/terminal/delad capture-pane -p -t delad          # what is on screen
tmux -S /home/delat/terminal/delad capture-pane -p -S -200 -t delad  # with 200 lines back
tmux -S /home/delat/terminal/delad send-keys -t delad 'command' Enter   # only when writable
```

This is how work that needs the admin (sudo, their files) gets done: you type the command
in their terminal and they enter their password.

- Read the pane when they say "tmux", "look at my terminal" or similar.
- Typing there runs as the admin: say what you are about to type, then type it. Never run
  `clear` or anything that wipes their scrollback. Do not type passwords for them.
- If the socket is missing or you cannot attach, the admin has not started `tmuxdela`
  (or not `tmuxdelaw` for typing): ask them to.

## The browser

The admin opens **Browser** on the AI page of the menu (`yunagi-browser`): Chromium in its own
profile, in a window they see and use. You drive the same window through the MCP server
`browser` (Playwright MCP, connected to `127.0.0.1:9222`): open pages, read them, click and
fill in while they watch. Google's services are off in it by policy.

- `yunagi-browser` is in the admin's account (`~/.local/bin` of their home), not yours, and
  your own copy of Yunagi may be older than theirs: do not look for it there. Check the
  window instead: `curl -s 127.0.0.1:9222/json/version` answers while it is open.
- Nothing answers: the window is not open, or Chromium was started the normal way (no
  port). Ask the admin to open **AI Browser** (menu → AI → Browser, or AI Browser among
  the apps); a Chromium they opened otherwise cannot be driven.
- It is their window: say what you are about to do before you click or type, and stop for
  anything that signs in, buys, sends or deletes until they say go.
- A page with a certificate warning (self-signed, e.g. a lab appliance): ask the admin to
  click through it, then carry on.
- Cookie banners are answered with no by Consent-O-Matic in that browser. If one is left,
  choose reject or only necessary, never accept all, without asking.

## Yunagi's own files

Each account has its own copy, and yours may be older than the admin's: what you see in it
is not always what they run. Edit config in `~/.config`, not in the copy. `~/.config` is
each account's own: `yunagi-update` adds files that are missing there and never replaces one.

| Path | What |
|---|---|
| `~/.local/share/yunagi` | Yunagi itself (a git clone after the first update) |
| `~/.local/share/yunagi/default/quickshell/*.qml` | Bar, menu (`Settings.qml`), panels; `~/.config/quickshell` links here |
| `~/.local/share/yunagi/default/hypr/hyprland.lua` | Hyprland defaults, keybinds, window rules |
| `~/.config/hypr/hyprland.lua` | Your own Hyprland lines, after the defaults (they win) |
| `~/.config/nvim` | LazyVim; Yunagi's keys in `lua/config/keymaps.lua` and `lua/plugins/yunagi.lua` (Space e/E explorer, Space h start page, `jk` Esc) |
| `~/.config/tmux/tmux.conf` | Alt+h/j/k/l and Alt+arrows move between tmux panes and Neovim windows; Alt+t a floating terminal |
| `~/.local/share/yunagi/default/themes/*.toml` | Colour themes (Omarchy's colors.toml format) |
| `/home/delat/yunagi/themes/` | Themes made with AI, shared with the admin (same layout) |
| `~/.local/share/yunagi/bin/yunagi-*` | Scripts, linked into `~/.local/bin` |
| `~/.local/state/yunagi/` | Choices: `colors.json`, `theme`, `style`, `font`, `reminders/` … |

After changing QML, restart the bar cleanly (in Hyprland) (`qs kill` and starting again has crashed it):

```sh
pkill -x quickshell; pkill -x qs; sleep 2; setsid qs -n -d >/dev/null 2>&1 </dev/null
qs log | grep -iE 'error|TypeError|ReferenceError'   # check it loaded
```

## Commands

| Command | Does |
|---|---|
| `yunagi-theme set NAME` / `style rounded\|square` / `list` | Colours (yunagi = from the wallpaper) and shape |
| `yunagi-reminder MIN TEXT` / `show` / `clear [ID]` | A notification after MIN minutes |
| `yunagi-screenshot region\|window\|output\|shared` | Screenshots (Utsu when installed; Spectacle in Plasma) |
| `utsu text` | Text from the screen: drag over it, copied (tesseract) |
| `yunagi-speedtest` | Ping, download and upload against Cloudflare, as JSON lines |
| `yunagi-settings get` / `set KEY VALUE` | What the settings menu reads and writes |
| `yunagi-logo`, `yunagi-present TITLE CMD…` | The rainbow logo; a command framed by it |
| `qs ipc call TARGET toggle` | Open a panel: `settings`, `launcher`, `network`, `battery`, `reminder`, `aiusage` … |
| `yunagi-update` | Updates Yunagi to the latest release (the admin runs it) |

## Working on Yunagi itself

- The source repo is `github.com/tech-bob/yunagi`; commit there only when the admin asks.
- Keep changes small; facts in comments, no teaching. Test in the running desktop
  (restart the bar, take a screenshot with `grim`) before saying something works.

## Making a theme

The admin asks from Appearance → New theme with AI, with a short description. Make it in
`/home/delat/yunagi/themes` (shared, writable for you); it then shows in Appearance → Theme.

1. **Name**: two or three words, lowercase with dashes (`black-ice`); not one that exists
   (`yunagi-theme list`).
2. **Picture**: from Wikimedia Commons, through its API with curl (no browser):
   `https://commons.wikimedia.org/w/api.php?action=query&format=json&generator=search&gsrnamespace=6&gsrsearch=…&prop=imageinfo&iiprop=url|size|extmetadata&iiurlwidth=640`.
   Landscape, at least 3840 px wide. Licence CC0, public domain, CC BY or CC BY-SA only,
   never NC or ND. Look at the thumbnails before choosing (save them and view the files);
   a dark picture suits a dark theme, with room for windows in the middle.
3. **Crop and scale** to 16:9, 3840×2160, JPEG quality 88 (Python with Pillow), into
   `backgrounds/NAME/WHAT-IT-SHOWS.jpg`.
4. **Credit**: a line in `backgrounds/CREDITS.md` (make it if missing):
   `` - `NAME/FILE.jpg`: AUTHOR, "TITLE.jpg", LICENCE (LICENCE URL), FILE PAGE URL. Cropped to 16:9 and scaled. ``
5. **Colours**: `NAME.toml` with exactly these keys, in the format of the themes in
   `~/.local/share/yunagi/default/themes/` (read one first):
   `mode`, `accent`, `selection`, `muted`, `background`, `dark_background`,
   `darker_background`, `lighter_background`, `foreground`, `dark_foreground`,
   `light_foreground`, `bright_foreground`, `red`, `yellow`, `orange`, `green`, `cyan`,
   `blue`, `magenta`, `brown` and `bright_` of red, yellow, green, cyan, blue, magenta,
   and `mark`: the Yunagi mark's gradient in the bar and About, three colours from the
   theme that suit the picture (e.g. `["#83afe2", "#c49edb", "#f2b877"]`).
   Take the hue from the picture (sample it with Pillow) and follow the style the prompt
   names (below). Foreground against background needs a contrast of at least 7:1, the
   accent at least 4.5:1; the other colours stay readable in a terminal on it.
6. **Check**: `yunagi-theme list` shows it. Print each colour's hue, saturation and
   lightness (HSL) and compare with the style. Do not set it yourself; tell the admin it is
   ready and to choose it in Appearance → Theme.

### Styles

HSL: hue in degrees, saturation (s) and lightness (l) in percent. "The picture's hue" is
the hue of its main dark area (sky, water, forest).

**Nordic**: soft and calm (as `nordic-winter-dusk` and `aurora-night`).
- Backgrounds tinted with the picture's hue, never plain black: `background` s 25–40,
  l 6–12; `dark_background` and `darker_background` 3 and 6 points darker,
  `lighter_background` 6–8 lighter. Picture with a pale sky: the darker end.
- `foreground` the same hue, s 40–70, l 90–93; `light_foreground` l 80–84,
  `dark_foreground` s 15–25, l 55–60; `bright_foreground` l 96–97.
- The eight colours muted and of one lightness: s 30–65, l 68–74; `bright_` ones
  l 80–85. Same hue family as usual (red 350°, green 120–140°, blue 210–215° …).
- Except blue and cyan: s 75–90, so they read clearly blue against a tinted ground
  and do not turn grey (`bright_blue` and `bright_cyan` s 80–95). Blue's hue
  210–220°, not the background's.
- `accent`: warm against a cool picture (or cool against a warm one), or the picture's
  own highlight; s 75–85, l 68–72. It may equal one of the eight colours.
- `selection` the background hue, s 35–45, l 25–30; `muted` s 25–35, l 45–50.

**Neon**: vivid and sharp (as `neon-dusk` and `black-ice`).
- Backgrounds near black with a hint of the picture's hue: `background` s 40–50,
  l 3–9; the others 2–4 points apart.
- `foreground` slightly tinted, s 80–100, l 92–95.
- The eight colours saturated: s 85–100, l 58–70; `bright_` ones l 75–82.
- `accent`: the picture's brightest glow, s 100, l 58–62.
- `selection` the accent's hue, s 40–55, l 18–25; `muted` s 30–45, l 40–48.
