# Packages (`yunagi-pkg`)

Terminal UI for searching, installing and removing software on Yunagi.
Official Arch repos only by default; the AUR is opt-in.

Source: [`yunagi-pkg/`](yunagi-pkg/) (Rust, [ratatui](https://crates.io/crates/ratatui)).
Desktop entry name: **Packages** (`yunagi-pkg/yunagi-pkg.desktop`).

## Launch

On Hyprland, `Super+Y` opens Packages or closes it while you browse. During a
package operation it hides the terminal and brings it back on the next press.
The job keeps running unless it needs input. Return to answer prompts or read
the result, then press Enter to resume browsing. Closing the terminal directly
with `Super+C` can still interrupt the job. The menu and application launcher
bring the same window to the front, including when a job is hidden.

```
yunagi-pkg
```

Or: Menu → **Packages** (`Super+Space`), or the **Packages** app
entry. Both use `yunagi-pkg --open` to show the Packages window. Running
`yunagi-pkg` directly starts the full-screen interface in the current terminal.

Install path after `install.sh` / ISO install: `/usr/local/bin/yunagi-pkg`,
desktop file at `/usr/share/applications/yunagi-pkg.desktop`.

## Tabs

| Tab | How to open | Contents |
|---|---|---|
| **Installed** | `1`, or `Tab` | Explicitly installed packages (`pacman -Qe`) |
| **Search** | `2`, `Tab`, or `/` | Search results from `pacman -Ss` (and `paru -Ss --aur` when AUR is on) |

The header shows whether searches include the AUR. Each tab remembers its
selection and scroll position. Click a tab, a package or the search field to
select it. The mouse wheel moves through the list or scrolls the details under
the pointer. Package details load after the selection rests briefly.

Search updates automatically after a 250 ms pause in typing. With AUR search
enabled, partial queries also go to the AUR. Each source shows results as soon
as it responds. Press Enter or ↓ to focus the list, or click a result.
Esc in the search field restores the last accepted query.

## Keys

| Key | Action |
|---|---|
| `/` | Start a new search with a blank field |
| `Enter` | Edit the last query in Search, or accept the query and focus results while typing |
| `Ctrl+U` | Clear the field while typing |
| `Esc` | Discard edits and restore the last query, or quit when not typing |
| `i` | Install the selected package if it is not installed |
| `r` | Remove the selected installed package (`pacman -Rns`) |
| `u` | Update everything: system and AUR (paru when installed, else pacman), then Yunagi (`yunagi-update`) |
| `s` | Update the system with pacman only |
| `Tab` | Toggle Installed ↔ Search and start typing a new query when entering Search |
| `1` | Installed tab |
| `2` | Search tab |
| `j` / `↓` | Move down (↓ also focuses results while typing) |
| `k` / `↑` | Move up |
| `Page Up` / `Page Down` | Move by a page of packages |
| `Home` / `End` | First or last package |
| `←` / `→` | Scroll details up or down |
| `a` | Set up paru, or toggle AUR search when paru is installed |
| `q` | Quit |
| `Ctrl+C` | Quit |

The footer shows actions for the current selection or search field.
Toggling AUR search only affects searches. Update all still uses paru when installed.

## Install, remove and update behaviour

When you press `i`, `r`, `u` or `s`, the TUI exits to the plain terminal so sudo / pacman /
paru can prompt normally, then waits for Enter before restoring the UI.

- **Official package:** `sudo pacman -S <name>`
- **AUR package:** `paru -S <name>` (Search tab only, when AUR is on)
- **Remove:** `sudo pacman -Rns <name>`
- **Update all:** `paru -Syu` (or `sudo pacman -Syu` without paru), then `yunagi-update`
- **Pacman only:** `sudo pacman -Syu`

After success or failure the installed list (and the current search, if any) is
refreshed.

## Enabling the AUR

Press `a` when AUR is off. That runs (as a shell one-liner):

```
sudo pacman -S --needed base-devel git &&
  d=$(mktemp -d) &&
  git clone https://aur.archlinux.org/paru-bin.git "$d" &&
  cd "$d" && makepkg -si
```

With `paru` on `PATH`, AUR search defaults to on. Press `a` to change it.
Packages remembers this choice in `~/.local/state/yunagi/pkg-aur`.

## Search ranking

Results are sorted so exact name matches come first, then prefix matches, then
substring matches on the name, then description-only hits. Official-repo hits
are preferred over AUR at the same rank.

## Building from source

Needs Rust (`rust` package on Arch). From the repo root:

```
cargo build --release --manifest-path yunagi-pkg/Cargo.toml
```

Binary: `yunagi-pkg/target/release/yunagi-pkg`.

`install.sh` builds this automatically when no prebuilt
`yunagi-pkg/yunagi-pkg` binary is present (as on the ISO tree). `iso/build.sh`
always builds a release binary into the ISO under
`/usr/share/yunagi/yunagi-pkg/yunagi-pkg` so the installed system does not need
Rust.

## Examples

1. **Find and install `ripgrep` (official):**
   - Open Packages → press `/` → type `ripgrep` → Enter → select the row → `i`.
2. **Remove an explicitly installed package:**
   - On the Installed tab, select it → `r` → confirm in pacman → Enter to return.
3. **Enable AUR, then install an AUR package:**
   - Press `a`, finish the paru build → `/` search → select an `aur/...` row → `i`.

## What it does not do

- No CLI for scripting (`yunagi-pkg install foo` does not exist).
- No orphan cleanup or mirror management.
- Does not list every installed package dependency — only explicitly installed
  ones (`pacman -Qe`).
