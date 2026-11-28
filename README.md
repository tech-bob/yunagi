# yunagi-apps

The apps made for [Yunagi](https://github.com/tech-bob/yunagi). Each also runs on its own.

| App | | What |
|---|---|---|
| **Kaku** | 書く | Text editor: tabs, Markdown, search and replace, a code mode, crash recovery |
| **Kazu** | 数 | Calculator: keyboard and numpad, percent, copy and paste |
| **Utsu** | 写す | Screenshots on Hyprland: an area, a window or the screen, straight to the clipboard; arrows, boxes, pen, highlighter, text, numbers, redaction and OCR |

C++ and Qt Quick.

## Theme

In Yunagi the apps follow its theme live: colours, monospace font, rounded or square
style and panel transparency, from `~/.local/state/yunagi`. Without those files they
keep Yunagi's dark defaults.

## Build

```sh
sudo sh build.sh              # all three
sudo sh build.sh kaku kazu    # some
```

Installs to `/usr/local/bin` and `/usr/share/applications`. CMake and GCC are removed
again afterwards unless they were already installed.

Needs Qt 6.5 or later (`qt6-declarative`). Utsu also needs Hyprland, `layer-shell-qt`,
`grim` and `wl-clipboard`; for OCR `tesseract` with `tesseract-data-eng` (and
`tesseract-data-swe`).

By hand:

```sh
cmake -S . -B build -DBUILD_UTSU=OFF
cmake --build build
```

## Use

```sh
kaku [FILE…]        # opens in the running Kaku when there is one
kazu
utsu                # drag an area, click a window, or click beside them for the screen
utsu region | window | screen
utsu --file IMAGE   # mark up an image
```

Icons in a theme's colours: `common/icons.py --colors colors.json --out DIR` (Yunagi does it on a theme change).

Settings: `~/.config/kaku/kaku.conf`. Kaku's unsaved texts: `~/.local/state/kaku/recovery`.
Screenshots: `~/Pictures/Screenshots`.

## License

MIT, © techBob.
