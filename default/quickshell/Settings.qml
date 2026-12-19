import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects

Scope {
    id: root

    property bool open: false
    ScreenTarget { id: popupTarget }
    readonly property var screen: popupTarget.screen
    property string page: "root"
    property string query: ""
    property int selected: 0
    property var settings: ({})
    property string error: ""
    property string optionKey: ""
    property string optionTitle: ""
    property var optionList: []
    // Last pointer position; rows moving under a still pointer must not steal the selection
    property point pointer: Qt.point(-1, -1)
    property string optionReturn: "root"
    readonly property string helper: Quickshell.env("HOME") + "/.local/bin/yunagi-settings"
    // AI page: state from yunagi-ai, the item being worked on and its progress
    property var aiStatus: ({})
    property string aiName: "yoda"
    // New theme with AI: the agent chosen first, then the style and the description
    property string aiThemeAgent: "claude"
    readonly property var themeAgentOptions: [["Claude", "claude"], ["Codex", "codex"], ["Grok", "grok"]]
    property string aiThemeStyle: "nordic"
    readonly property var themeStyleOptions: [["Nordic · soft colours", "nordic"], ["Neon · bright colours", "neon"]]
    // Three of these at random after the style, beside your own
    readonly property var themeIdeas: ({
        nordic: ["misty pine forest", "frozen lake", "fjord at dusk", "snowy village", "autumn fog",
                 "northern lighthouse", "mossy stream", "calm sea", "lavender dusk", "harbour in rain"],
        neon: ["rainy city night", "glowing jellyfish", "lightning storm", "Tokyo at night", "Milky Way",
               "lava at night", "fireworks", "glowing cave", "vivid aurora", "foggy neon bridge"]
    })
    function themeIdeaOptions(style) {
        const pool = themeIdeas[style].slice();
        const out = [];
        for (let i = 0; i < 3; i++) out.push(pool.splice(Math.floor(Math.random() * pool.length), 1)[0]);
        return out.map(t => [t.charAt(0).toUpperCase() + t.slice(1), t]).concat([["Your own…", ""]]);
    }
    // Creating the AI account from your own account (switch) rather than from none
    property bool aiSwitching: false
    property string aiBusy: ""
    // SSH page: the agent and the keys, from yunagi-ssh
    property var sshStatus: ({})
    onSshStatusChanged: if (page === "ssh") Qt.callLater(() => selected = firstRow())
    property bool sshBusy: false

    function sshRefresh() {
        if (!sshStatusProc.running) sshStatusProc.running = true;
    }
    // Adding or making a key, or turning the agent on, happens in a terminal
    function sshRun(row) {
        if (sshBusy) return;
        sshBusy = true;
        sshProc.command = ["kitty", "--class", "bar-tui", "-o", "confirm_os_window_close=0", "-e",
                           Quickshell.env("HOME") + "/.local/bin/yunagi-ssh", "do"].concat(row.sshDo);
        sshProc.running = true;
        open = false;
    }

    // Keybinds page: rows from hyprctl binds -j, read when the page opens
    property var keybinds: []
    readonly property var shortcutTabs: ["Desktop", "Neovim", "tmux"]
    property int shortcutIndex: 0
    readonly property string shortcutTab: shortcutTabs[shortcutIndex]
    property var personalKeys: []
    function readPersonalKeys(text) {
        try {
            const rows = JSON.parse(text).neovim;
            if (!Array.isArray(rows)) return [];
            return rows.filter(row => typeof row?.label === "string" && row.label.trim()
                && typeof row.value === "string" && row.value.trim())
                .map(row => ({ label: row.label.trim(), value: row.value.trim(), info: true }));
        } catch (e) {
            return [];
        }
    }
    FileView {
        id: personalKeyFile
        path: Quickshell.env("HOME") + "/.config/yunagi/keybinds.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.personalKeys = root.readPersonalKeys(text())
        onLoadFailed: root.personalKeys = []
    }
    // A selection from Yunagi's default config and LazyVim, not the user's live mappings.
    readonly property var neovimKeys: [
        ["Start page", "Space h"], ["Neovim terminal", "Ctrl + /"],
        ["Floating explorer", "Space e"], ["Explorer sidebar", "Space E"],
        ["Find files", "Space f f"], ["Search project", "Space s g"],
        ["Recent files", "Space f r"], ["Search in explorer", "/"],
        ["Focus window or tmux pane", "Alt + h / j / k / l"], ["Focus window or tmux pane", "Alt + ← ↓ ↑ →"],
        ["Explorer to left tmux pane", "Alt + h"], ["Explorer to file", "Alt + l"],
        ["Insert before cursor", "i"], ["Leave insert mode", "jk or Esc"],
        ["Save file", "Ctrl + s"], ["Quit window", ":q Enter"],
        ["Undo", "u"], ["Redo", "Ctrl + r"],
        ["Copy line", "yy"], ["Delete line", "dd"],
        ["Paste after cursor", "p"], ["Select text", "v"],
        ["Search in file", "/"], ["Next or previous match", "n / N"]
    ].map(pair => ({ label: pair[0], value: pair[1], info: true }))
    readonly property var tmuxKeys: [
        ["Toggle floating terminal", "Alt + t"], ["Zoom or restore pane", "Ctrl + b → z"],
        ["Focus pane or Neovim window", "Alt + h / j / k / l"], ["Focus pane or Neovim window", "Alt + ← ↓ ↑ →"],
        ["Split left and right", "Ctrl + b → %"], ["Split top and bottom", 'Ctrl + b → "'],
        ["New window", "Ctrl + b → c"], ["Choose window", "Ctrl + b → w"],
        ["Previous window", "Ctrl + b → p"], ["Next window", "Ctrl + b → n"],
        ["Enter copy mode", "Ctrl + b → ["], ["Paste buffer", "Ctrl + b → ]"],
        ["Choose session", "Ctrl + b → s"], ["Detach from session", "Ctrl + b → d"]
    ].map(pair => ({ label: pair[0], value: pair[1], info: true }))
    readonly property var shortcutRows: shortcutTab === "Neovim" ? personalKeys.concat(neovimKeys)
        : shortcutTab === "tmux" ? tmuxKeys : keybinds

    readonly property string title: ({
        root: "Yunagi", prefs: "Settings", appearance: "Appearance", transparency: "Transparency", pointer: "Pointer", screen: "Screen", lock: "Lock screen", sounds: "Sounds", config: "Config",
        keyboard: "Keyboard", mouse: "Mouse & touchpad", git: "Git", system: "System", ai: "AI", aiapps: "AI apps", aiusage: "Usage", keybinds: "Keybinds", ssh: "SSH",
        choice: optionTitle, input: optionTitle
    })[page] || ""
    // [label, value] lists for the choice page
    readonly property var minuteOptions: [1, 2, 5, 10, 15, 30, 60].map(n => [n + (n === 1 ? " minute" : " minutes"), n * 60])
    readonly property var startOptions: ["17:00", "18:00", "19:00", "20:00", "21:00", "22:00"].map(t => [t, t])
    readonly property var tempOptions: [[ "Warm · 2500 K", 2500], ["2750 K", 2750], ["3000 K", 3000], ["3500 K", 3500], ["Mild · 4500 K", 4500]]
    readonly property var layoutOptions: [["Swedish", "se"], ["English (US)", "us"], ["English (UK)", "gb"], ["Norwegian", "no"],
                                          ["Danish", "dk"], ["Finnish", "fi"], ["German", "de"], ["French", "fr"], ["Spanish", "es"]]
    readonly property var rateOptions: [["Slow · 20/s", 20], ["Normal · 25/s", 25], ["Fast · 35/s", 35], ["Faster · 50/s", 50]]
    // Pictures in ~/Pictures/wallpapers, by file name
    // Unsplash and Pexels names lose the site and the photo id: "jonatan-pie-3l3RwQdHRHg-unsplash" → "Jonatan Pie";
    // the same name twice gets a number
    readonly property var lockBackgroundOptions: {
        const seen = {};
        return (settings.lock_backgrounds || []).map(f => {
            let n = f.replace(/\.[^.]+$/, "").replace(/[-_](unsplash|pexels)$/i, "").replace(/[-_][A-Za-z0-9]{11}$/, "")
                .split(/[-_ ]+/).map(w => w ? w[0].toUpperCase() + w.slice(1) : w).join(" ");
            seen[n] = (seen[n] || 0) + 1;
            return [seen[n] > 1 ? n + " " + seen[n] : n, f];
        });
    }
    // The theme's own picture first, while a theme that has one is chosen
    readonly property var desktopBackgroundOptions: (settings.theme_picture ? [[optionLabel(themeOptions, settings.theme), "theme"]] : [])
        .concat(lockBackgroundOptions)
    readonly property var lockBlurOptions: [["Off", 0], ["Light", 1], ["Medium", 2], ["Strong", 3]]
    // Themes from yunagi-theme list: "neon-dusk" → "Neon Dusk"; yunagi takes its colours from the wallpaper
    readonly property var themeOptions: (settings.themes || ["yunagi"]).map(t =>
        [t === "yunagi" ? "Yunagi · from the wallpaper" : t.split("-").map(w => w[0].toUpperCase() + w.slice(1)).join(" "), t])
    // The Theme list ends with making a new one
    readonly property var themeChoiceOptions: themeOptions.concat([["New theme with AI…", "__ai"]])
    readonly property var styleOptions: [["Rounded", "rounded"], ["Square · corners off, accent frames", "square"]]
    readonly property var transparencyOptions: [["Off · solid", "off"], ["Light", "light"], ["Medium", "medium"], ["Strong", "strong"]]
    readonly property var iconOptions: [["Soft", "soft"], ["Pixel", "pixel"]]
    readonly property var pointerOptions: [["White", "Yunagi"], ["Black", "Yunagi-Black"], ["Outline", "Yunagi-Outline"], ["Pixel", "Yunagi-Pixel"]]
    readonly property var pointerSizeOptions: [["24 px", 24], ["28 px", 28], ["32 px", 32], ["36 px", 36], ["42 px", 42]]
    readonly property var fontOptions: [["Hack", "Hack Nerd Font"], ["JetBrains Mono", "JetBrainsMono Nerd Font"]]
    readonly property var menuSizeOptions: [["Small · 80 %", 0.8], ["90 %", 0.9], ["Normal · 100 %", 1]]
    // Menu size from yunagi-settings; the launcher reads the same file
    readonly property real menuSize: Number(menuSizeFile.text().trim()) || 1
    // For each kind: Yunagi's own, freedesktop's, or none
    readonly property var soundOptions: [["Yunagi", "yunagi"], ["Freedesktop", "freedesktop"], ["Off", "off"]]
    readonly property var notifySoundOptions: [["Yunagi · two soft tones", "yunagi"], ["Yunagi · lower", "low"],
        ["Yunagi · wood", "wood"], ["Yunagi · electric piano", "piano"], ["Freedesktop", "freedesktop"], ["Off", "off"]]
    readonly property var restSoundOptions: [["Yunagi · glide", "yunagi"], ["Yunagi · pad", "pad"], ["Yunagi · wood", "wood"],
        ["Yunagi · arpeggio", "arpeggio"],
        ["Freedesktop", "freedesktop"], ["Off", "off"]]
    readonly property var delayOptions: [["Short · 250 ms", 250], ["400 ms", 400], ["Long · 600 ms", 600]]
    // Slider being dragged: its key and value until release
    property string dragKey: ""
    property real dragValue: 0
    onSettingsChanged: dragKey = ""
    readonly property var entries: {
        if (page === "root") return [
            { label: "Apps", detail: "Find and launch applications", icon: "\uf00a", target: "launcher" },
            { label: "Packages", detail: "Search, install and remove software", icon: "\uf187", packages: true },
            { label: "AI", detail: "Agents, desktop apps and the shared terminal", icon: "\uee0d", page: "ai" },
            { label: "Appearance", detail: "Theme, style, font and sizes", icon: "\udb80\udfd8", page: "appearance" },
            { label: "Settings", detail: "Screen, lock screen, sounds, input, git and SSH", icon: "\uf1de", page: "prefs" },
            { label: "System", detail: "Devices, this computer and config files", icon: "\uf013", page: "system" },
            { label: "Update Yunagi", detail: "From GitHub; your own config stays", icon: "\uf021",
              // Closes when done; stays open on an error until Enter
              run: ["kitty", "--class", "bar-tui", "-o", "confirm_os_window_close=0", "-e", "bash", "-c",
                    "\"$0\" || read -rp $'\\nUpdate failed. Enter closes. '",
                    Quickshell.env("HOME") + "/.local/bin/yunagi-update"] }
        ];
        if (page === "appearance") return [
            { label: "Theme", detail: "Colours of the bar, menus, terminal, apps and window borders", icon: "\uf1fc",
              key: "theme", kind: "choice", options: themeChoiceOptions, value: optionLabel(themeOptions, settings.theme) },
            { label: "Background", detail: "Pictures in ~/Pictures/wallpapers; with the Yunagi theme the colours follow", icon: "\uf03e",
              key: "desktop_background", kind: "choice", options: desktopBackgroundOptions,
              value: optionLabel(desktopBackgroundOptions, settings.desktop_background) || "Other" },
            { label: "Style", detail: "Rounded corners or square with accent frames", icon: "\uf0c8",
              key: "style", kind: "choice", options: styleOptions, value: optionLabel(styleOptions, settings.style) },
            { label: "Font", detail: "Bar, menus, panels and the terminal", icon: "\uf031",
              key: "font", kind: "choice", options: fontOptions, value: optionLabel(fontOptions, settings.font) },
            { label: "Icons", detail: "Folders in the theme's colour; Soft has files too, Pixel files and apps", icon: "\uf07b",
              key: "icons", kind: "choice", options: iconOptions, value: optionLabel(iconOptions, settings.icons) },
            { label: "Pointer", detail: "Look and size of the mouse pointer", icon: "\uf245", page: "pointer" },
            { label: "Menu size", detail: "This menu and the app launcher; the bar keeps its size", icon: "\uf065",
              key: "menu_size", kind: "choice", options: menuSizeOptions, value: optionLabel(menuSizeOptions, settings.menu_size) },
            { label: "Transparency", detail: "How much of the desktop shows through the bar, panels and windows", icon: "\uf042", page: "transparency" }
        ];
        if (page === "pointer") return [
            { label: "Look", detail: "Windows already open, and the bar, change at the next login", icon: "\uf245",
              key: "pointer", kind: "choice", options: pointerOptions, value: optionLabel(pointerOptions, settings.pointer) },
            { label: "Size", detail: "From 24 to 42 px; open windows change when started again", icon: "\uf0b2",
              key: "pointer_size", kind: "choice", options: pointerSizeOptions, value: optionLabel(pointerSizeOptions, settings.pointer_size) }
        ];
        if (page === "transparency") return [
            { label: "Bar", detail: "How much of the desktop shows through the bar", icon: "\uf2d1",
              key: "bar_transparency", kind: "choice", options: transparencyOptions, value: optionLabel(transparencyOptions, settings.bar_transparency) },
            { label: "Panels & menus", detail: "How much shows through the panels, menus and the app launcher", icon: "\uf009",
              key: "panel_transparency", kind: "choice", options: transparencyOptions, value: optionLabel(transparencyOptions, settings.panel_transparency) },
            { label: "Windows", detail: "How much shows through kitty, Files and the terminal windows", icon: "\uf2d0",
              key: "window_transparency", kind: "choice", options: transparencyOptions, value: optionLabel(transparencyOptions, settings.window_transparency) }
        ];
        if (page === "prefs") return [
            { head: "Screen" },
            { label: "Screen", detail: "Screensaver and night light", icon: "\uf108", page: "screen" },
            { label: "Lock screen", detail: "Locking, background, blur and greeting", icon: "\uf023", page: "lock" },
            { label: "Sounds", detail: "Notifications, reminders, eye breaks, updates, charger, screenshots and volume", icon: "\uf028", page: "sounds" },
            { head: "Input" },
            { label: "Keyboard", detail: "Layout and key repeat", icon: "\uf11c", page: "keyboard" },
            { label: "Mouse & touchpad", detail: "Speed, scrolling and tapping", icon: "\uf245", page: "mouse" },
            { label: "Keybinds", detail: "Desktop, Neovim and tmux · Super+K", icon: "\udb80\udf0c", page: "keybinds" },
            { head: "Accounts" },
            { label: "Git", detail: "Name and email for commits", icon: "\uf1d3", page: "git" },
            { label: "SSH", detail: "The SSH agent and new keys", icon: "\uf084", page: "ssh" }
        ];
        if (page === "config") return [
            { label: "Git", icon: "\uf1d3", file: ".gitconfig" },
            { label: "Hyprland", icon: "\uf2d2", file: ".config/hypr/hyprland.lua" },
            { label: "Hypridle", icon: "\uf186", file: ".config/hypr/hypridle.conf" },
            { label: "Hyprlock", icon: "\uf023", file: ".config/hypr/hyprlock.conf" },
            { label: "Hyprpaper", icon: "\uf03e", file: ".config/hypr/hyprpaper.conf" },
            { label: "Hyprsunset", icon: "\uf043", file: ".config/hypr/hyprsunset.conf" },
            { label: "Kitty", icon: "\uf120", file: ".config/kitty/kitty.conf" },
            { label: "Fish", icon: "\uf489", file: ".config/fish/config.fish" },
            { label: "Neovim", icon: "\ue62b", file: ".config/nvim/init.lua" },
            { label: "Firewall", detail: "nftables; asks for your password", icon: "\uf132", system: "/etc/nftables.conf" }
        ];
        if (page === "screen") return [
            { label: "Screensaver", key: "screensaver_enabled", kind: "toggle", value: settings.screensaver_enabled ? "On" : "Off" },
            { label: "Start after", key: "screensaver_seconds", kind: "choice", options: minuteOptions, value: minutes(settings.screensaver_seconds), disabled: !settings.screensaver_enabled },
            { label: "Night light in the evening", detail: (settings.night_start || "20:00") + " to 07:00; Super+T switches it by hand", key: "night_auto", kind: "toggle", value: settings.night_auto ? "On" : "Off" },
            { label: "Night light from", key: "night_start", kind: "choice", options: startOptions, value: settings.night_start || "—", disabled: !settings.night_auto },
            { label: "Night light temperature", key: "night_temperature", kind: "choice", options: tempOptions, value: settings.night_temperature ? settings.night_temperature + " K" : "—" },
            { label: "Preview screensaver", icon: "\uf04b", preview: true }
        ];
        if (page === "sounds") {
            const sound = (key, label, detail) => {
                const options = key === "notify" || key === "critical" ? notifySoundOptions
                    : key === "rest" ? restSoundOptions : soundOptions;
                return { label: label, detail: detail, key: "sound_" + key, kind: "choice",
                         options: options, value: optionLabel(options, settings["sound_" + key]) };
            };
            return [
                sound("notify", "Notification", "Four of Yunagi's · freedesktop: dialog-warning"),
                sound("critical", "Critical notification", "Four of Yunagi's · freedesktop: complete"),
                sound("eyes", "Start of an eye break", "Yunagi: two soft rising notes · freedesktop: dialog-information"),
                sound("rest", "End of an eye break", "Four of Yunagi's · freedesktop: bell"),
                sound("reminder", "Reminder and timer", "Yunagi: two notes on electric piano · freedesktop: alarm-clock-elapsed"),
                sound("update", "Update finished", "Yunagi: three quick rising notes · freedesktop: complete"),
                sound("plug", "Charger plugged in", "Yunagi: two quick rising notes · freedesktop: power-plug"),
                sound("screenshot", "Screenshot", "Yunagi: Utsu's soft click · freedesktop: camera shutter"),
                sound("top", "Volume at the top", "Also brightness · Yunagi: a soft tick · freedesktop: audio-volume-change")
            ];
        }
        if (page === "lock") return [
            { label: "Lock after", key: "lock_seconds", kind: "choice", options: minuteOptions, value: minutes(settings.lock_seconds) },
            { label: "Turn screens off on lock", key: "screen_off_on_lock", kind: "toggle", value: settings.screen_off_on_lock ? "On" : "Off" },
            { label: "Background", detail: "Pictures in ~/Pictures/wallpapers", key: "lock_background", kind: "choice", options: lockBackgroundOptions,
              value: optionLabel(lockBackgroundOptions, settings.lock_background) },
            { label: "Blur", key: "lock_blur", kind: "choice", options: lockBlurOptions, value: optionLabel(lockBlurOptions, settings.lock_blur) },
            { label: "Your name", detail: "In the greeting; empty uses " + Quickshell.env("USER"), key: "display_name", kind: "text", value: settings.display_name || "—" }
        ];
        if (page === "keyboard") return [
            { label: "Layout", key: "kb_layout", kind: "choice", options: layoutOptions, value: optionLabel(layoutOptions, settings.kb_layout) },
            { label: "Repeat rate", key: "repeat_rate", kind: "choice", options: rateOptions, value: optionLabel(rateOptions, settings.repeat_rate) },
            { label: "Repeat delay", key: "repeat_delay", kind: "choice", options: delayOptions, value: optionLabel(delayOptions, settings.repeat_delay) }
        ];
        if (page === "mouse") return [
            { label: "Pointer speed", detail: "0 is Hyprland's default", key: "sensitivity", kind: "slider", min: -1, max: 1, num: settings.sensitivity ?? 0 },
            { label: "Natural scrolling", detail: "Touchpad", key: "natural_scroll", kind: "toggle", value: settings.natural_scroll ? "On" : "Off" },
            { label: "Tap to click", detail: "Touchpad", key: "tap_to_click", kind: "toggle", value: settings.tap_to_click ? "On" : "Off" }
        ];
        if (page === "git") return [
            { label: "Name", key: "git_name", kind: "text", value: settings.git_name || "—" },
            { label: "Email", key: "git_email", kind: "text", value: settings.git_email || "—" }
        ];
        if (page === "input") return [];
        if (page === "keybinds") return shortcutRows;
        if (page === "ssh") return [
            sshStatus.agent
                ? { label: "SSH agent", detail: "On: keys you add with ssh-add are kept", icon: "\uf011", value: "Turn off", sshDo: ["disable"] }
                : { label: "SSH agent", detail: "Off: keys are asked for every time", icon: "\uf011", value: "Turn on", sshDo: ["enable"] },
            { label: "New key", detail: "ed25519, shows the public key for GitHub and servers", icon: "\uf067", sshDo: ["new"] }
        ];
        if (page === "aiusage") return [];
        if (page === "ai" || page === "aiapps") {
            const account = aiStatus.account || "";
            const self = !!aiStatus.self;
            const own = self && !!aiStatus.own;
            const action = (key, label, detail, icon, value) => ({
                label: label, detail: detail, aiItem: key, icon: aiBusy === key ? "\uf110" : icon,
                value: aiBusy === key ? "…" : value, disabled: aiBusy !== "" && aiBusy !== key
            });
            const app = (key, label, detail) => ({
                label: label, aiItem: key, detail: detail,
                icon: aiBusy === key ? "\uf110" : aiStatus[key] === "ready" ? "\uf00c" : "\uf019",
                value: aiBusy === key ? "…" : aiStatus[key] === "ready" ? "Ready" : "Install",
                disabled: aiBusy !== "" && aiBusy !== key
            });
            if (page === "aiapps") return [{ head: "Apps" }, app("grokbot", "Grok Bot"), app("hermes", "Hermes", "Never starts by itself")];
            const apps = [{ label: "Apps", detail: "Grok Bot and Hermes", icon: "\uf00a", page: "aiapps" }];
            // The agents themselves are in the panel under the robot in the bar
            const panel = { label: "Agents", detail: "Install, sign in and start Claude, Codex and Grok · the robot in the bar",
                            icon: "\udb81\udea9", run: ["qs", "ipc", "call", "aiusage", "toggle"] };
            // Each agent's windows in detail, as before
            const usage = { label: "Usage", detail: "Each agent's limits, pace and resets", icon: "\uf080", page: "aiusage" };
            // Chromium you see and the agents drive together (Playwright MCP in the AI account)
            const browser = aiStatus.browser === "ready"
                ? { label: "Browser", detail: "Chromium that you and the agents use together", icon: "\uf0ac",
                    run: [Quickshell.env("HOME") + "/.local/bin/yunagi-browser"] }
                : action("browser", "Browser for the agents", "Chromium you see and the agents drive (Playwright)", "\uf0ac", "Set up");
            // One folder both accounts can write to; opens in Files
            const folders = [{ label: "Shared folder", detail: "/home/delat · files between you and " + (account || "the AI account"),
                               icon: "\uf07b", run: ["nautilus", "/home/delat"] }];
            // Logged in as the AI account itself: only its agents
            if (self && !own) return [{ head: "Agents · " + account + " (you)" }, panel, usage];
            // No AI account: create one (or let the agents work as you)
            if (!self && !account) return [
                { head: "Account" },
                { label: "AI agents run commands on this computer by themselves",
                  detail: "Give them their own account, or let them work as you", info: true },
                { label: "Create AI account", detail: "Safer: a user without sudo that cannot reach your files",
                  icon: aiBusy === "account" ? "\uf110" : "\uf067", aiCreate: true,
                  value: aiBusy === "account" ? "…" : "Recommended", disabled: aiBusy !== "" && aiBusy !== "account" },
                action("own", "Use my own account", "Risky: the agents can read your files and use sudo", "\uf071", "")
            ].concat(apps);
            // Your own account in use: move to an AI account
            if (own) return [
                { head: "Account" },
                { label: "The agents run as you (" + account + ")", detail: "They can read your files and use sudo", icon: "\uf071", info: true },
                aiStatus.previous
                    ? action("switch", "Switch back to " + aiStatus.previous, "Keep both accounts and their sign-ins", "\uf007", "")
                    : { label: "Create a separate AI account", detail: "The agents will run as a user without sudo",
                        icon: aiBusy === "switch" ? "\uf110" : "\uf067", aiCreate: true, aiSwitch: true,
                        value: aiBusy === "switch" ? "…" : "Recommended", disabled: aiBusy !== "" },
                { head: "Agents" }, panel, usage, browser
            ].concat(folders, apps);
            // The AI account: what is left to set up, the panel, folders and apps
            const accountRows = [{ label: account, detail: "No sudo · in the group delat", icon: "\uf007", value: "Ready", info: true }]
                .concat([action("own", "Use my own account", "Agents can access your files. Keep " + account + " for later.", "\uf071", "")])
                .concat(aiStatus.direct ? [] : [action("direct", "Let the agents panel run the agents", "A sudo rule: you may run commands as " + account, "\uf084", "Set up")])
                .concat([action("password", aiStatus.password === "ready" ? "Change password" : "Set password", "For logging in and su " + account, "\uf084")])
                .concat(aiStatus.config === "ready" ? [] : [action("config", "Yunagi config", "Copies Hyprland, fish and kitty config to " + account, "\uf0c5", "Install")])
                .concat(aiStatus.tmux === "ready" ? [] : [action("tmux", "Shared terminal", "tmuxdela lets it watch, tmuxdelaw lets it type", "\uf120", "Install")]);
            return [{ head: "Account" }].concat(accountRows, [{ head: "Agents" }, panel, usage, browser], folders, apps);
        }

        // Backgrounds show a thumbnail of the picture
        if (page === "choice") return optionList.map(o => ({
            label: o[0], choice: o[1], value: String(settings[optionKey]) === String(o[1]) ? "Current" : "",
            picture: o[1] === "theme" && optionKey === "desktop_background" ? "file://" + settings.theme_picture
                : optionKey === "lock_background" || optionKey === "desktop_background" ? "file://" + Quickshell.env("HOME") + "/Pictures/wallpapers/" + o[1] : ""
        }));
        return [
            { head: "Devices" },
            { label: "Audio", detail: "Volume, outputs and inputs", icon: "\uf028", target: "audio", center: true },
            { label: "Display", detail: "Brightness and screens", icon: "\uf108", target: "brightness", center: true },
            { label: "Bluetooth", detail: "Devices and pairing", icon: "\uf293", target: "bt", center: true },
            { label: "Network", detail: "Connections: Wi-Fi, wired, VPN, IP and DNS", icon: "\uf1eb", run: ["nm-connection-editor"] },
            { head: "This computer" },
            { label: "System information", detail: "Hardware", icon: "\uf05a", target: "info" },
            { label: "Config", detail: "Edit configuration files", icon: "\uf121", page: "config" }
        ];
    }
    readonly property var shownShortcuts: {
        if (page !== "keybinds") return [];
        const q = query.trim().toLowerCase();
        if (!q) return shortcutRows;
        const keys = q.replace(/\s/g, "");
        return shortcutRows.filter(row => row.label.toLowerCase().includes(q)
            || row.value.toLowerCase().replace(/\s/g, "").includes(keys));
    }
    readonly property var shown: {
        if (page === "input") return [];
        if (page === "keybinds") return shownShortcuts;
        const q = query.trim().toLowerCase();
        return entries.filter(row => row.head ? !q : row.label.toLowerCase().includes(q)).concat(appMatches);
    }
    // Searching on the first page also finds apps, ranked as in the launcher
    readonly property var appMatches: {
        const q = query.trim().toLowerCase();
        if (page !== "root" || q === "") return [];
        const score = a => {
            const n = a.name.toLowerCase();
            if (n.startsWith(q)) return 0;
            if (n.includes(q)) return 1;
            return [a.genericName, a.comment].concat(a.keywords).join(" ").toLowerCase().includes(q) ? 2 : -1;
        };
        return DesktopEntries.applications.values.filter(a => !a.noDisplay)
            .map(a => ({ a: a, s: score(a) }))
            .filter(x => x.s >= 0)
            .sort((x, y) => x.s - y.s || x.a.name.localeCompare(y.a.name))
            .slice(0, 8)
            .map(x => ({ label: x.a.name, detail: x.a.genericName || x.a.comment || "", app: x.a,
                         appIcon: Quickshell.iconPath(x.a.icon, true) || Quickshell.iconPath("application-x-executable", true), value: "App" }));
    }
    // Section heads are skipped by the selection
    onShownChanged: if (shown[selected]?.head || shown[selected]?.info) selected = nextRow(selected, 1)
    function firstRow() {
        return shown[0]?.head || shown[0]?.info ? nextRow(0, 1) : 0;
    }
    function nextRow(from, dir) {
        const n = shown.length;
        for (let i = from, k = 0; k < n; k++) {
            i = (i + dir + n) % n;
            if (!shown[i].head && !shown[i].info) return i;
        }
        return from;
    }

    function optionLabel(list, v) {
        const o = list.find(o => String(o[1]) === String(v));
        return o ? o[0].split(" · ")[0] : (v === undefined ? "—" : String(v));
    }

    function saveInput() {
        const text = search.text.trim();
        if (optionKey === "ai_create") {
            aiName = text || "yoda";
            navigate("ai");
            aiRun({ aiItem: aiSwitching ? "switch" : "account" });
            return;
        }
        // The agent opens in its own terminal; the theme shows up in Theme when it is done
        if (optionKey === "ai_theme") {
            if (text === "") return;
            open = false;
            Quickshell.execDetached(["/usr/local/bin/yunagi-ai", "theme", aiThemeAgent, aiThemeStyle, text]);
            return;
        }
        request(["set", optionKey, text]);
        navigate(optionReturn);
    }

    // The first time on the AI page: the account's name, then it is created
    function aiAsk(switching) {
        aiSwitching = !!switching;
        optionKey = "ai_create";
        optionTitle = "Create an AI account: its name";
        optionReturn = "ai";
        navigate("input");
        search.text = aiName;
        search.selectAll();
    }

    function aiRefresh() {
        if (!aiStatusProc.running) aiStatusProc.running = true;
    }

    // A terminal sets the item up (sudo, sign-in links and codes happen there); the page
    // reads the states again when it closes
    function aiRun(row) {
        if (aiBusy !== "" || row.disabled || (row.aiItem !== "password" && row.aiItem !== "config" && aiStatus[row.aiItem] === "ready")) return;
        aiBusy = row.aiItem;
        error = "";
        aiProc.command = ["kitty", "--class", "bar-tui", "-o", "confirm_os_window_close=0", "-e",
                          "/usr/local/bin/yunagi-ai", "do", row.aiItem,
                          row.aiItem === "account" || row.aiItem === "switch" ? aiName : aiStatus.account || aiName];
        aiProc.running = true;
        open = false;
    }

    function signed(v) {
        return (v > 0 ? "+" : "") + v.toFixed(1);
    }

    // Slider value to a step of 0.1 within the row's range, then saved
    function setSlider(row, v) {
        v = Math.max(row.min, Math.min(row.max, Math.round(v * 10) / 10));
        if (v !== row.num) request(["set", row.key, String(v)]);
    }

    function minutes(seconds) {
        return seconds ? Math.round(seconds / 60) + " min" : "—";
    }

    function navigate(next) {
        if (next === "keybinds") {
            shortcutIndex = 0;
            personalKeyFile.reload();
        }
        page = next;
        dragKey = "";
        pointer = Qt.point(-1, -1);
        query = "";
        search.text = "";
        selected = firstRow();
        error = "";
        search.forceActiveFocus();
    }

    function toggle() {
        if (open) { open = false; return; }
        if (!popupTarget.select())
            return;
        // Back to the AI page while something is in progress there
        navigate(aiBusy ? "ai" : "root");
        open = true;
        request(["get"]);
        search.forceActiveFocus();
    }

    function request(args) {
        if (backend.running) return;
        error = "";
        backend.command = [helper].concat(args);
        backend.running = true;
    }

    function activate(row) {
        if (!row || row.head || row.info || row.disabled || backend.running) return;
        if (row.app) {
            open = false;
            if (row.app.runInTerminal) Quickshell.execDetached(["kitty", "-e"].concat(row.app.command));
            else row.app.execute();
            return;
        }
        if (row.page) { navigate(row.page); if (row.page === "ai") aiRefresh(); if (row.page === "aiusage") AiUsage.now = Date.now(); if (row.page === "keybinds") kbProc.running = true; if (row.page === "ssh") sshRefresh(); return; }
        if (row.sshDo) { sshRun(row); return; }
        if (row.aiItem) { aiRun(row); return; }
        if (row.aiCreate) { aiAsk(row.aiSwitch); return; }
        if (row.kind === "slider") return;
        if (row.kind === "toggle") {
            request(["set", row.key, String(!settings[row.key])]);
        } else if (row.kind === "choice" || row.kind === "text") {
            optionKey = row.key;
            optionTitle = row.label;
            optionList = row.options || [];
            optionReturn = page;
            navigate(row.kind === "choice" ? "choice" : "input");
            if (row.kind === "text") search.text = settings[row.key] || "";
        } else if (row.choice === "__ai" && optionKey === "theme") {
            optionKey = "ai_theme_agent";
            optionTitle = "New theme with AI";
            optionList = themeAgentOptions;
            navigate("choice");
        } else if (row.choice !== undefined && optionKey === "ai_theme_agent") {
            aiThemeAgent = String(row.choice);
            optionKey = "ai_theme_style";
            optionTitle = "New theme with " + row.label;
            optionList = themeStyleOptions;
            navigate("choice");
        } else if (row.choice !== undefined && optionKey === "ai_theme_style") {
            aiThemeStyle = String(row.choice);
            optionKey = "ai_theme_idea";
            optionTitle = "New " + (aiThemeStyle === "neon" ? "Neon" : "Nordic") + " theme";
            optionList = themeIdeaOptions(aiThemeStyle);
            navigate("choice");
        } else if (row.choice !== undefined && optionKey === "ai_theme_idea") {
            if (row.choice !== "") {
                open = false;
                Quickshell.execDetached(["/usr/local/bin/yunagi-ai", "theme", aiThemeAgent, aiThemeStyle, String(row.choice)]);
                return;
            }
            optionKey = "ai_theme";
            navigate("input");
            search.text = "";
        } else if (row.choice !== undefined) {
            request(["set", optionKey, String(row.choice)]);
            // A sound is heard once as it is picked
            if (optionKey.startsWith("sound_"))
                Sounds.preview(optionKey.slice(6), String(row.choice));
            navigate(optionReturn);
        } else {
            open = false;
            if (row.preview) Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/yunagi-screensaver"]);
            // System file: edited as root, then the firewall reloads; an error stays on screen
            else if (row.system) Quickshell.execDetached(["kitty", "-e", "sh", "-c",
                'SUDO_EDITOR="nvim -u $HOME/.config/nvim/init.lua" sudoedit "$1" && sudo systemctl restart nftables || { echo; read -r -p "Press Return to close" _; }', "sh", row.system]);
            else if (row.file) Quickshell.execDetached(["kitty", "-e", "nvim", Quickshell.env("HOME") + "/" + row.file]);
            else if (row.run) Quickshell.execDetached(row.run);
            else if (row.packages) Quickshell.execDetached(["kitty", "--class", "yunagi-pkg", "-o", "confirm_os_window_close=0", "-o", "window_padding_width=0", "-e", "yunagi-pkg"]);
            else Quickshell.execDetached(["qs", "ipc", "call", row.target, row.center ? "center" : "toggle"]);
        }
    }

    function back() {
        if (page === "root") open = false;
        else navigate(page === "choice" || page === "input" ? optionReturn
                      : page === "config" ? "system"
                      : page === "aiusage" || page === "aiapps" ? "ai"
                      : page === "transparency" || page === "pointer" ? "appearance"
                      : ["screen", "lock", "sounds", "keyboard", "mouse", "git", "keybinds", "ssh"].includes(page) ? "prefs" : "root");
    }

    FileView {
        id: menuSizeFile
        path: Quickshell.env("HOME") + "/.local/state/yunagi/menu-size"
        // Missing until a size is chosen in Settings
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    Process {
        id: aiStatusProc
        command: ["/usr/local/bin/yunagi-ai", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.aiStatus = JSON.parse(text); }
                catch (e) { root.error = "Could not read the AI status."; }
            }
        }
    }

    Process {
        id: sshStatusProc
        command: [Quickshell.env("HOME") + "/.local/bin/yunagi-ssh", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.sshStatus = JSON.parse(text); }
                catch (e) { root.error = "Could not read the SSH keys."; }
            }
        }
    }

    Process {
        id: sshProc
        onExited: { root.sshBusy = false; root.sshRefresh(); }
    }

    Process {
        id: aiProc
        onExited: { root.aiBusy = ""; root.aiRefresh(); }
    }

    IpcHandler {
        target: "settings"
        function toggle(): void { root.toggle(); }
        // Opens the menu on a page, e.g. "ai"
        function page(name: string): void {
            if (!root.open) { root.toggle(); if (!root.open) return; }
            root.navigate(name);
            if (name === "ai") root.aiRefresh();
            if (name === "keybinds") kbProc.running = true;
            if (name === "ssh") root.sshRefresh();
        }
        function keybinds(): void {
            if (root.open && root.page === "keybinds") { root.open = false; return; }
            if (!root.open) { root.toggle(); if (!root.open) return; }
            root.navigate("keybinds");
            kbProc.running = true;
        }
    }

    // "Super + Shift + F"; the workspace binds 1–10 fold into one row each
    function combo(b) {
        const mods = [[64, "Super"], [4, "Ctrl"], [8, "Alt"], [1, "Shift"]].filter(m => b.modmask & m[0]).map(m => m[1]);
        const keys = { "mouse:272": "Left drag", "mouse:273": "Right drag", mouse_down: "Scroll down", mouse_up: "Scroll up",
                       Return: "Enter", Space: "Space", Page_Up: "Page Up", left: "←", right: "→", up: "↑", down: "↓", less: "<",
                       PRINT: "Print", XF86Display: "Display key", XF86AudioRaiseVolume: "Volume up key", XF86AudioLowerVolume: "Volume down key",
                       XF86AudioMute: "Mute key", XF86AudioMicMute: "Mic mute key", XF86MonBrightnessUp: "Brightness up key",
                       XF86MonBrightnessDown: "Brightness down key" };
        return mods.concat([keys[b.key] || (b.key.length === 1 ? b.key.toUpperCase() : b.key)]).join(" + ");
    }
    function keybindRows(binds) {
        const rows = [], folded = {};
        for (const b of binds) {
            if (!b.description || b.submap) continue;
            const m = b.description.match(/^(.*workspace) (\d+)(.*)$/i);
            if (m && /^[0-9]$/.test(b.key)) {
                const label = m[1] + " 1–10" + m[3];
                if (folded[label]) continue;
                folded[label] = true;
                rows.push({ label: label, value: combo(b).replace(/ \+ [0-9]$/, " + 1…0"), info: true });
            } else rows.push({ label: b.description, value: combo(b), info: true });
        }
        return rows;
    }

    Process {
        id: kbProc
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.keybinds = root.keybindRows(JSON.parse(text)); }
                catch (e) { root.error = "Could not read the keybinds."; }
            }
        }
    }

    Process {
        id: backend
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim()) {
                    try { root.settings = JSON.parse(text); }
                    catch (e) { root.error = "Could not read settings."; }
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim()) root.error = text.trim()
        }
    }

    PanelWindow {
        visible: root.screen !== null && (root.open || card.opacity > 0)
        screen: root.screen
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        WlrLayershell.namespace: "yunagi-settings"
        anchors { top: true; bottom: true; left: true; right: true }

        MouseArea {
            anchors.fill: parent
            onClicked: root.open = false
        }

        RectangularShadow {
            anchors.fill: card
            opacity: card.opacity
            scale: card.scale
            offset: Qt.vector2d(0, 12)
            radius: card.radius
            blur: 48
            color: Qt.rgba(0, 0, 0, 0.45)
        }

        // Fades and grows in, and glides to each page's height, as the app launcher
        Rectangle {
            id: card
            width: Math.min(root.page === "keybinds" ? 960 : 460, parent.width - 48)
            height: content.height + 48
            anchors.centerIn: parent
            opacity: root.open ? 1 : 0
            scale: (root.open ? 1 : 0.96) * root.menuSize
            clip: true
            Behavior on opacity {
                NumberAnimation { duration: 220; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] }
            }
            Behavior on scale {
                NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] }
            }
            Behavior on height {
                NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] }
            }
            color: Qt.alpha(Colors.surface, Colors.menuAlpha)
            radius: Colors.r(18)
            border.color: Colors.frame
            border.width: Colors.frameWidth

            MouseArea { anchors.fill: parent }

            Column {
                id: content
                x: 24
                y: 24
                width: parent.width - 48
                spacing: 14

                Item {
                    width: parent.width
                    height: tabs.visible ? tabs.height : 20
                    // The Yunagi mark on the first page, a back arrow below it
                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 20
                        height: 20
                        Mark {
                            visible: root.page === "root"
                            anchors.fill: parent
                            sourceSize: Qt.size(40, 40)
                        }
                        Text {
                            visible: root.page !== "root"
                            anchors.fill: parent
                            text: "\uf104"
                            color: Colors.primary
                            font.family: Colors.mono
                            font.pixelSize: 20
                            verticalAlignment: Text.AlignVCenter
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.back()
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 30
                        visible: !tabs.visible || content.width >= 300
                        text: root.title
                        color: Colors.textDim
                        font.family: Colors.mono
                        font.pixelSize: 15
                    }
                    Row {
                        id: tabs
                        anchors.right: parent.right
                        visible: root.page === "keybinds"
                        spacing: 4
                        Repeater {
                            model: root.shortcutTabs
                            Rectangle {
                                required property int index
                                required property string modelData
                                readonly property bool active: root.shortcutIndex === index
                                width: Math.min(84, (content.width - (content.width >= 300 ? 112 : 40)) / root.shortcutTabs.length)
                                height: 28
                                radius: Colors.r(8)
                                color: active ? Colors.secondaryContainer : tabMouse.containsMouse ? Colors.surfaceContainerHigh : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: parent.modelData
                                    color: parent.active ? Colors.primary : Colors.textDim
                                    font.family: Colors.mono
                                    font.pixelSize: 13
                                }
                                MouseArea {
                                    id: tabMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.shortcutIndex = parent.index
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 40
                    radius: Colors.r(10)
                    color: Colors.surfaceContainer
                    Text {
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.page === "input" ? root.optionTitle + "…" : root.page === "root" ? "Search settings and apps…"
                            : root.page === "keybinds" ? "Search actions or keys…" : "Search settings…"
                        color: Colors.textDim
                        font.family: Colors.mono
                        font.pixelSize: 14
                        visible: search.text === ""
                    }
                    TextInput {
                        id: search
                        anchors.fill: parent
                        anchors.margins: 12
                        verticalAlignment: TextInput.AlignVCenter
                        color: Colors.text
                        selectionColor: Colors.secondaryContainer
                        font.family: Colors.mono
                        font.pixelSize: 14
                        clip: true
                        focus: true
                        onTextChanged: { root.query = text; root.selected = root.firstRow(); }
                        Keys.onPressed: event => {
                            if (root.page === "input" && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) root.saveInput();
                            else if (event.key === Qt.Key_Escape) root.back();
                            else if (event.key === Qt.Key_Backspace && text === "") root.back();
                            else if (root.page === "keybinds" && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
                                const count = root.shortcutTabs.length;
                                const step = event.key === Qt.Key_Backtab ? -1 : 1;
                                root.shortcutIndex = (root.shortcutIndex + step + count) % count;
                            }
                            else if (root.page === "keybinds" && (event.key === Qt.Key_Down || event.key === Qt.Key_Up))
                                rowsView.contentY = Math.max(0, Math.min(rowsView.contentHeight - rowsView.height,
                                                                          rowsView.contentY + (event.key === Qt.Key_Down ? 76 : -76)));
                            else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab)
                                root.selected = root.nextRow(root.selected, 1);
                            else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab)
                                root.selected = root.nextRow(root.selected, -1);
                            else if ((event.key === Qt.Key_Left || event.key === Qt.Key_Right) && root.shown[root.selected]?.kind === "slider") {
                                const row = root.shown[root.selected];
                                root.setSlider(row, row.num + (event.key === Qt.Key_Right ? 0.1 : -0.1));
                            }
                            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                                root.activate(root.shown[root.selected]);
                            else return;
                            event.accepted = true;
                        }
                    }
                }

                Flickable {
                    id: rowsView
                    width: parent.width
                    height: Math.min(rows.implicitHeight, (root.screen ? root.screen.height : 1080) - 300)
                    contentHeight: rows.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Connections {
                        target: root
                        function onPageChanged() { rowsView.contentY = 0; }
                        function onShownChanged() {
                            if (root.page === "keybinds") {
                                rowsView.cancelFlick();
                                rowsView.contentY = 0;
                            }
                        }
                    }

                Column {
                    id: rows
                    width: parent.width
                    spacing: 4
                    AiUsageList {
                        visible: root.page === "aiusage"
                        width: parent.width
                        topPadding: 6
                        bottomPadding: 6
                    }
                    KeybindGrid {
                        visible: root.page === "keybinds"
                        width: content.width
                        shortcuts: root.shownShortcuts
                    }
                    Repeater {
                        model: root.page === "keybinds" ? [] : root.shown
                        Rectangle {
                            id: entry
                            required property var modelData
                            required property int index
                            readonly property bool current: root.selected === index && !modelData.info && !modelData.head
                            width: content.width
                            height: modelData.head ? (index === 0 ? 22 : 34) : modelData.picture ? 74 : modelData.info && !modelData.detail ? 34 : modelData.info ? 64 : 48
                            radius: Colors.r(10)
                            color: current ? Colors.surfaceContainerHigh : Qt.alpha(Colors.surfaceContainerHigh, 0)
                            Behavior on color { ColorAnimation { duration: 150 } }
                            opacity: modelData.disabled ? 0.4 : 1

                            Text {
                                visible: !!entry.modelData.head
                                x: 14
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 4
                                text: (entry.modelData.head || "").toUpperCase()
                                color: Colors.textDim
                                font.family: Colors.mono
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                font.letterSpacing: 1
                            }
                            Image {
                                visible: !!entry.modelData.picture
                                x: 14
                                anchors.verticalCenter: parent.verticalCenter
                                width: 96
                                height: 54
                                source: entry.modelData.picture || ""
                                sourceSize: Qt.size(192, 108)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                clip: true
                            }
                            Image {
                                visible: !!entry.modelData.appIcon
                                x: 13
                                anchors.verticalCenter: parent.verticalCenter
                                width: 18
                                height: 18
                                sourceSize: Qt.size(36, 36)
                                source: entry.modelData.appIcon || ""
                                asynchronous: true
                            }
                            Text {
                                visible: !entry.modelData.head && !entry.modelData.picture && !entry.modelData.appIcon
                                x: 14
                                anchors.verticalCenter: parent.verticalCenter
                                text: entry.modelData.icon || (entry.modelData.info ? "" : "\uf105")
                                color: entry.current ? Colors.primary : Colors.text
                                font.family: Colors.mono
                                font.pixelSize: 16
                            }
                            Column {
                                visible: !entry.modelData.head
                                x: entry.modelData.picture ? 124 : entry.modelData.info && !entry.modelData.icon ? 14 : 44
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3
                                Text {
                                    // Room for the value on the right
                                    width: Math.min(implicitWidth, entry.width - parent.x - 100)
                                    elide: Text.ElideRight
                                    text: entry.modelData.label || ""
                                    color: entry.current ? Colors.primary : Colors.text
                                    font.family: Colors.mono
                                    font.pixelSize: 15
                                }
                                Text {
                                    visible: !!entry.modelData.detail && !!entry.modelData.info
                                    text: entry.modelData.detail || ""
                                    color: Colors.textDim
                                    font.family: Colors.mono
                                    font.pixelSize: 12
                                }
                            }
                            Text {
                                visible: !entry.modelData.head
                                anchors.right: parent.right
                                anchors.rightMargin: entry.modelData.kind === "slider" ? 204 : 14
                                anchors.verticalCenter: parent.verticalCenter
                                text: entry.modelData.kind === "slider"
                                    ? root.signed(root.dragKey === entry.modelData.key ? root.dragValue : entry.modelData.num)
                                    : entry.modelData.value !== undefined ? entry.modelData.value : "›"
                                color: entry.current || entry.modelData.value === "On" || entry.modelData.value === "Ready" ? Colors.primary : Colors.textDim
                                font.family: Colors.mono
                                font.pixelSize: 13
                            }
                            MouseArea {
                                enabled: !entry.modelData.head && !entry.modelData.info
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: entry.modelData.disabled ? Qt.ArrowCursor : Qt.PointingHandCursor
                                onPositionChanged: mouse => {
                                    const p = mapToGlobal(mouse.x, mouse.y);
                                    if (root.pointer.x >= 0 && (p.x !== root.pointer.x || p.y !== root.pointer.y))
                                        root.selected = entry.index;
                                    root.pointer = p;
                                }
                                onClicked: root.activate(entry.modelData)
                            }
                            // Drag or click to set; ← → on the keyboard step by 0.1
                            Item {
                                id: slider
                                visible: entry.modelData.kind === "slider"
                                readonly property var row: entry.modelData
                                readonly property real at: row.kind === "slider"
                                    ? ((root.dragKey === row.key ? root.dragValue : row.num) - row.min) / (row.max - row.min) : 0
                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                width: 180
                                height: 22
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    height: 4
                                    color: Colors.outlineVariant
                                    Rectangle {
                                        width: parent.width * slider.at
                                        height: parent.height
                                        color: entry.current ? Colors.primary : Colors.text
                                    }
                                }
                                // Mark at the default (0)
                                Rectangle {
                                    visible: slider.row.min < 0
                                    x: slider.width * (0 - slider.row.min) / (slider.row.max - slider.row.min) - 1
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 2
                                    height: 10
                                    color: Colors.textDim
                                }
                                Rectangle {
                                    x: (slider.width - width) * slider.at
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 14
                                    height: 14
                                    color: entry.current ? Colors.primary : Colors.text
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    cursorShape: Qt.PointingHandCursor
                                    function valueAt(x) {
                                        const r = slider.row;
                                        const v = r.min + Math.max(0, Math.min(1, (x - 6) / slider.width)) * (r.max - r.min);
                                        return Math.round(v * 10) / 10;
                                    }
                                    onPressed: mouse => { root.selected = entry.index; root.dragKey = slider.row.key; root.dragValue = valueAt(mouse.x); }
                                    onPositionChanged: mouse => { if (pressed) root.dragValue = valueAt(mouse.x); }
                                    // The dragged value stays shown until the saved settings come back
                                    onReleased: {
                                        if (root.dragValue === slider.row.num) root.dragKey = "";
                                        else root.setSlider(slider.row, root.dragValue);
                                    }
                                }
                            }
                        }
                    }
                    Text {
                        visible: root.shown.length === 0 && root.page !== "aiusage"
                        text: root.page === "root" ? "Nothing matches"
                            : root.page === "keybinds" ? "No matching shortcuts" : "No matching settings"
                        color: Colors.textDim
                        font.family: Colors.mono
                        font.pixelSize: 14
                        height: 48
                        verticalAlignment: Text.AlignVCenter
                    }
                }
                }

                Text {
                    width: parent.width
                    visible: root.error !== ""
                    text: root.error
                    color: "#f87171"
                    font.family: Colors.mono
                    font.pixelSize: 13
                    wrapMode: Text.Wrap
                }
                Rectangle { width: parent.width; height: 1; color: Qt.alpha(Colors.outlineVariant, 0.6) }
                Item {
                    width: parent.width
                    height: footer.implicitHeight
                Text {
                    id: footer
                    width: parent.width - 30
                    elide: Text.ElideRight
                    readonly property var sel: root.shown[root.selected]
                    text: backend.running ? "Loading…"
                        : sel && sel.detail && !sel.info ? sel.detail
                        : root.page === "input" ? (root.optionKey === "ai_create" || root.optionKey === "ai_theme" ? "Enter create   ·   Esc back" : "Enter save   ·   Esc back")
                        : ["screen", "lock", "keyboard", "mouse", "git"].includes(root.page) ? "Changes are saved immediately"
                        : root.page === "keybinds" ? "Tab switch · ↑ ↓ scroll · Esc back"
                            + (root.shortcutTab === "Neovim" && width > 390 ? (root.personalKeys.length ? " · Personal + defaults" : " · Yunagi defaults") : "")
                        : root.page === "ai" || root.page === "aiapps" ? "Enter opens a terminal for it   ·   Esc back"
                        : root.page === "aiusage" ? "Updates every 5 minutes   ·   Esc back"
                        : root.page === "ssh" ? "Enter opens a terminal for it   ·   Esc back"
                        : "↑ ↓ navigate   ·   Enter select   ·   Esc back"
                    color: Colors.textDim
                    font.family: Colors.mono
                    font.pixelSize: 12
                }
                // Power menu, as in the app launcher
                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\uf011"
                    color: powerHover.hovered ? Colors.primary : Colors.textDim
                    font.family: Colors.mono
                    font.pixelSize: 18
                    HoverHandler { id: powerHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            root.open = false;
                            Quickshell.execDetached(["qs", "ipc", "call", "power", "toggle"]);
                        }
                    }
                }
                }
            }
        }
    }
}
