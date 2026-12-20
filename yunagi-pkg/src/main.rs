use std::collections::HashMap;
use std::io::{self, Read, Write};
use std::os::unix::process::CommandExt;
use std::process::{Child, Command, Stdio};
use std::sync::mpsc::{self, Receiver, TryRecvError};
use std::time::{Duration, Instant};

use ratatui::crossterm::event::{
    self, DisableMouseCapture, EnableMouseCapture, Event, KeyCode, KeyEventKind, KeyModifiers, MouseButton,
    MouseEventKind,
};
use ratatui::crossterm::execute;
use ratatui::crossterm::terminal::SetTitle;
use ratatui::layout::{Constraint, Layout, Margin, Position, Rect};
use ratatui::style::{Color, Style, Stylize};
use ratatui::text::{Line, Span};
use ratatui::widgets::{Block, BorderType, List, ListItem, ListState, Padding, Paragraph, Wrap};
use ratatui::{DefaultTerminal, Frame};

#[derive(Clone)]
struct Pkg {
    repo: String,
    name: String,
    version: String,
    installed: bool,
}

#[derive(PartialEq)]
enum Tab {
    Installed,
    Search,
}

const PAUSE: Duration = Duration::from_millis(250);

// Drain stdout while the command runs so even large result sets cannot fill the pipe.
// Replacing a job cancels it and discards its output, including late AUR replies.
struct Job {
    child: Child,
    output: Receiver<String>,
}

impl Job {
    fn start(cmd: &str, args: &[&str]) -> Option<Self> {
        let mut child = Command::new(cmd).args(args)
            .stdin(Stdio::null()).stderr(Stdio::null()).stdout(Stdio::piped())
            .spawn().ok()?;
        let mut stdout = child.stdout.take().unwrap();
        let (tx, output) = mpsc::channel();
        std::thread::spawn(move || {
            let mut bytes = Vec::new();
            let _ = stdout.read_to_end(&mut bytes);
            let _ = tx.send(String::from_utf8_lossy(&bytes).into_owned());
        });
        Some(Self { child, output })
    }

    fn finished(slot: &mut Option<Self>) -> Option<String> {
        let text = match slot.as_ref()?.output.try_recv() {
            Ok(text) => text,
            Err(TryRecvError::Empty) => return None,
            Err(TryRecvError::Disconnected) => String::new(),
        };
        *slot = None;
        Some(text)
    }
}

impl Drop for Job {
    fn drop(&mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

struct App {
    tab: Tab,
    installed: Vec<Pkg>,
    results: Vec<Pkg>,
    state: ListState,
    query: String,
    draft: Option<String>,
    other_state: ListState,
    details: String,
    cache: HashMap<String, String>,
    details_due: Option<Instant>,
    details_job: Option<Job>,
    search_due: Option<Instant>,
    official: Option<Job>,
    aur_job: Option<Job>,
    status: String,
    aur: bool,
    // Include the AUR in searches; toggled with `a` once paru is installed
    aur_search: bool,
    // Mouse targets and page size follow the current terminal layout.
    tabs: [Rect; 2],
    search_box: Rect,
    rows: Rect,
    info: Rect,
    scroll: u16,
}

fn aur_state_file() -> std::path::PathBuf {
    let home = std::env::var("HOME").unwrap_or_default();
    std::path::PathBuf::from(home).join(".local/state/yunagi/pkg-aur")
}

fn load_aur_search() -> bool {
    std::fs::read_to_string(aur_state_file()).map_or(true, |s| s.trim() != "off")
}

fn save_aur_search(on: bool) {
    let f = aur_state_file();
    if let Some(d) = f.parent() {
        let _ = std::fs::create_dir_all(d);
    }
    let _ = std::fs::write(f, if on { "on\n" } else { "off\n" });
}

fn output(cmd: &str, args: &[&str]) -> String {
    Command::new(cmd)
        .args(args)
        .output()
        .map(|o| String::from_utf8_lossy(&o.stdout).into_owned())
        .unwrap_or_default()
}

fn has_paru() -> bool {
    Command::new("sh")
        .args(["-c", "command -v paru"])
        .output()
        .is_ok_and(|o| o.status.success())
}

fn list_installed() -> Vec<Pkg> {
    output("pacman", &["-Qe"])
        .lines()
        .filter_map(|l| {
            let (name, version) = l.split_once(' ')?;
            Some(Pkg {
                repo: "installed".into(),
                name: name.into(),
                version: version.into(),
                installed: true,
            })
        })
        .collect()
}

// Parses `pacman -Ss` / `paru -Ss --aur` output: "repo/name version [...]" + indented description.
fn parse_search(out: &str) -> Vec<Pkg> {
    out.lines()
        .filter(|l| !l.starts_with(' '))
        .filter_map(|l| {
            let mut it = l.split_whitespace();
            let (repo, name) = it.next()?.split_once('/')?;
            Some(Pkg {
                repo: repo.into(),
                name: name.into(),
                version: it.next().unwrap_or("").into(),
                installed: l.contains("[installed") || l.contains("[Installed"),
            })
        })
        .collect()
}

fn key(p: &Pkg) -> String {
    format!("{}/{}", p.repo, p.name)
}

// Exact name, then prefix, then name contains, then description-only matches.
fn rank(name: &str, q: &str) -> u8 {
    if name == q {
        0
    } else if name.starts_with(q) {
        1
    } else if name.contains(q) {
        2
    } else {
        3
    }
}

impl App {
    fn new() -> Self {
        let mut app = App {
            tab: Tab::Installed,
            installed: list_installed(),
            results: Vec::new(),
            state: ListState::default(),
            query: String::new(),
            draft: None,
            other_state: ListState::default(),
            details: String::new(),
            cache: HashMap::new(),
            details_due: None,
            details_job: None,
            search_due: None,
            official: None,
            aur_job: None,
            status: String::new(),
            aur: has_paru(),
            aur_search: load_aur_search(),
            tabs: [Rect::default(); 2],
            search_box: Rect::default(),
            rows: Rect::default(),
            info: Rect::default(),
            scroll: 0,
        };
        app.state.select((!app.installed.is_empty()).then_some(0));
        app.load_details();
        app
    }

    fn items(&self) -> &[Pkg] {
        match self.tab {
            Tab::Installed => &self.installed,
            Tab::Search => &self.results,
        }
    }

    fn selected(&self) -> Option<Pkg> {
        self.state.selected().and_then(|i| self.items().get(i).cloned())
    }

    fn load_details(&mut self) {
        self.scroll = 0;
        self.details_job = None;
        let selected = self.selected();
        self.details = selected.as_ref()
            .and_then(|p| self.cache.get(&key(p)).cloned())
            .unwrap_or_default();
        self.details_due = (selected.is_some() && self.details.is_empty()).then(|| Instant::now() + PAUSE);
    }

    fn terms(&self) -> &str {
        self.draft.as_deref().unwrap_or(&self.query).trim()
    }

    fn searching(&self) -> bool {
        self.search_due.is_some() || self.official.is_some() || self.aur_job.is_some()
    }

    fn schedule_search(&mut self, delay: Duration) {
        self.official = None;
        self.aur_job = None;
        self.search_due = (!self.terms().is_empty()).then(|| Instant::now() + delay);
        self.results.clear();
        if self.tab == Tab::Search {
            self.state = ListState::default();
            self.load_details();
        } else {
            self.other_state = ListState::default();
        }
    }

    fn edit(&mut self, draft: String) {
        let changed = self.terms() != draft.trim();
        self.draft = Some(draft);
        if changed { self.schedule_search(PAUSE); }
    }

    fn accept(&mut self) {
        if let Some(text) = self.draft.take() {
            self.query = text.trim().to_owned();
            if self.search_due.is_some() { self.search_due = Some(Instant::now()); }
        }
    }

    fn cancel(&mut self) {
        if let Some(text) = self.draft.take() {
            if text.trim() != self.query { self.schedule_search(Duration::ZERO); }
        }
    }

    fn merge_results(&mut self, text: &str) {
        let q = self.terms().split_whitespace().collect::<Vec<_>>().join("-").to_lowercase();
        let state = if self.tab == Tab::Search { &mut self.state } else { &mut self.other_state };
        // Once focus is in the list, late results must not change the target of install/remove.
        let previous = state.selected().and_then(|i| self.results.get(i)).map(key);
        self.results.extend(parse_search(text));
        self.results.sort_by_cached_key(|p| (rank(&p.name.to_lowercase(), &q), p.repo == "aur"));
        let keep = previous.as_ref().filter(|_| self.draft.is_none())
            .and_then(|k| self.results.iter().position(|p| key(p) == *k));
        state.select(keep.or_else(|| (!self.results.is_empty()).then_some(0)));
        if self.tab == Tab::Search && previous != self.selected().as_ref().map(key) { self.load_details(); }
    }

    // A timer tick only requires a redraw when new data is available.
    fn tick(&mut self) -> bool {
        let mut changed = false;
        let now = Instant::now();
        if self.search_due.is_some_and(|due| due <= now) {
            self.search_due = None;
            let terms: Vec<_> = self.terms().split_whitespace().collect();
            let official = Job::start("pacman", &[&["-Ss", "--"], &terms[..]].concat());
            if self.aur && self.aur_search {
                self.aur_job = Job::start("paru", &[&["-Ss", "--aur", "--"], &terms[..]].concat());
            }
            self.official = official;
            changed = true;
        }
        for text in [Job::finished(&mut self.official), Job::finished(&mut self.aur_job)].into_iter().flatten() {
            self.merge_results(&text);
            changed = true;
        }
        if self.details_due.is_some_and(|due| due <= now) {
            self.details_due = None;
            if let Some(p) = self.selected() {
                self.details_job = if p.installed {
                    Job::start("pacman", &["-Qi", &p.name])
                } else if p.repo == "aur" {
                    Job::start("paru", &["-Si", "--aur", &p.name])
                } else {
                    Job::start("pacman", &["-Si", &key(&p)])
                };
            }
        }
        if let Some(text) = Job::finished(&mut self.details_job) {
            if let Some(p) = self.selected() {
                self.cache.insert(key(&p), text.clone());
                self.details = text;
                changed = true;
            }
        }
        changed
    }

    fn timeout(&self) -> Option<Duration> {
        if self.official.is_some() || self.aur_job.is_some() || self.details_job.is_some() {
            Some(Duration::from_millis(35))
        } else {
            self.search_due.into_iter().chain(self.details_due).min().map(|due| due.saturating_duration_since(Instant::now()))
        }
    }

    fn switch(&mut self, tab: Tab) {
        self.cancel();
        self.status.clear();
        if self.tab != tab {
            self.tab = tab;
            std::mem::swap(&mut self.state, &mut self.other_state);
            self.load_details();
        }
    }

    fn select(&mut self, index: usize) {
        let next = self.items().len().checked_sub(1).map(|last| index.min(last));
        if self.state.selected() != next {
            self.state.select(next);
            self.load_details();
        }
    }

    fn step(&mut self, delta: isize) {
        self.select(self.state.selected().unwrap_or(0).saturating_add_signed(delta));
    }

    fn page(&mut self, direction: isize) {
        let height = self.rows.height.max(1) as usize;
        let delta = direction * height as isize;
        let last = self.items().len().saturating_sub(height);
        *self.state.offset_mut() = self.state.offset().saturating_add_signed(delta).min(last);
        self.step(delta);
    }

    fn refresh(&mut self) {
        self.cache.clear();
        self.installed = list_installed();
        let installed = if self.tab == Tab::Installed { &mut self.state } else { &mut self.other_state };
        let index = installed.selected().unwrap_or(0);
        installed.select(self.installed.len().checked_sub(1).map(|last| index.min(last)));
        self.schedule_search(Duration::ZERO);
        if self.tab == Tab::Installed { self.load_details(); }
    }
}

// Super+Y only closes a Packages window with this idle title (hyprland.lua).
const BROWSER_TITLE: &str = "Yunagi Packages";

// Leaves the TUI, runs a command in the plain terminal so sudo/pacman can talk to the user.
// yunagi-present frames it (rainbow logo, title, Done or Failed); without it, plain.
fn run_in_terminal(terminal: &mut DefaultTerminal, title: &str, cmd: &str, args: &[&str]) -> io::Result<()> {
    execute!(io::stdout(), DisableMouseCapture)?;
    ratatui::restore();
    execute!(io::stdout(), SetTitle(title))?;
    let present = std::env::var("HOME").map(|h| format!("{h}/.local/bin/yunagi-present")).unwrap_or_default();
    if std::path::Path::new(&present).exists() {
        let _ = Command::new(&present).arg(title).arg(cmd).args(args).status();
    } else {
        let ok = Command::new(cmd).args(args).status().is_ok_and(|s| s.success());
        print!("\n{} — press Enter to return", if ok { "Done" } else { "Failed" });
        io::stdout().flush()?;
        io::stdin().read_line(&mut String::new())?;
    }
    *terminal = ratatui::init();
    execute!(io::stdout(), SetTitle(BROWSER_TITLE), EnableMouseCapture)?;
    Ok(())
}

// Everything: the system and the AUR (paru when AUR is on), then Yunagi itself
const UPDATE_ALL: &str = "if command -v paru >/dev/null; then paru -Syu; else sudo pacman -Syu; fi && \
    if [ -x ~/.local/bin/yunagi-update ]; then ~/.local/bin/yunagi-update; \
    else bash <(curl -fsSL https://raw.githubusercontent.com/tech-bob/yunagi/main/bin/yunagi-update); fi";

const ENABLE_AUR: &str = "sudo pacman -S --needed base-devel git && d=$(mktemp -d) && \
    git clone https://aur.archlinux.org/paru-bin.git \"$d\" && cd \"$d\" && makepkg -si";

fn main() -> io::Result<()> {
    // The menu and desktop entry ask Hyprland to reuse the window. Only launch
    // Kitty directly when requested by Hyprland or running on another desktop.
    let arg = std::env::args().nth(1);
    if arg.as_deref() == Some("--open") && std::env::var_os("HYPRLAND_INSTANCE_SIGNATURE").is_some()
        && Command::new("hyprctl").args(["eval", "yunagi_packages()"])
            .stdout(Stdio::null()).status().is_ok_and(|s| s.success())
    {
        return Ok(());
    }
    if matches!(arg.as_deref(), Some("--open" | "--window")) {
        return Err(Command::new("kitty").args(["--class", "yunagi-pkg", "-o", "confirm_os_window_close=0",
            "-o", "window_padding_width=0", "-o", "remember_window_size=no",
            "-o", "initial_window_width=1100", "-o", "initial_window_height=760", "-e", "yunagi-pkg"]).exec());
    }
    let mut terminal = ratatui::init();
    execute!(io::stdout(), SetTitle(BROWSER_TITLE), EnableMouseCapture)?;
    let res = run(&mut terminal);
    execute!(io::stdout(), DisableMouseCapture)?;
    ratatui::restore();
    res
}

fn run(terminal: &mut DefaultTerminal) -> io::Result<()> {
    let mut app = App::new();
    loop {
        app.tick();
        terminal.draw(|f| draw(f, &mut app))?;
        while let Some(wait) = app.timeout() {
            if event::poll(wait)? { break; }
            if app.tick() { terminal.draw(|f| draw(f, &mut app))?; }
        }
        let key = match event::read()? {
            Event::Key(key) => key,
            Event::Mouse(m) if m.kind == MouseEventKind::Moved => continue,
            Event::Mouse(m) => {
                let pos = Position::new(m.column, m.row);
                match m.kind {
                    MouseEventKind::Down(MouseButton::Left) => {
                        if app.tabs[0].contains(pos) {
                            app.switch(Tab::Installed);
                        } else if app.tabs[1].contains(pos) {
                            app.switch(Tab::Search);
                            if app.query.is_empty() { app.edit(String::new()); }
                        } else if app.search_box.contains(pos) {
                            if app.draft.is_none() { app.edit(app.query.clone()); }
                        } else if app.rows.contains(pos) {
                            let index = app.state.offset() + (m.row - app.rows.y) as usize;
                            if index < app.items().len() {
                                app.accept();
                                app.select(index);
                            }
                        }
                    }
                    MouseEventKind::ScrollDown if app.info.contains(pos) => app.scroll = app.scroll.saturating_add(3),
                    MouseEventKind::ScrollUp if app.info.contains(pos) => app.scroll = app.scroll.saturating_sub(3),
                    MouseEventKind::ScrollDown if app.rows.contains(pos) => app.step(3),
                    MouseEventKind::ScrollUp if app.rows.contains(pos) => app.step(-3),
                    _ => {}
                }
                continue;
            }
            _ => continue,
        };
        if key.kind != KeyEventKind::Press {
            continue;
        }
        if key.code == KeyCode::Char('c') && key.modifiers.contains(KeyModifiers::CONTROL) {
            return Ok(());
        }
        app.status.clear();
        if let Some(draft) = &mut app.draft {
            match key.code {
                KeyCode::Enter | KeyCode::Down => app.accept(),
                KeyCode::Esc => app.cancel(),
                KeyCode::Tab | KeyCode::BackTab => app.switch(Tab::Installed),
                _ => {
                    match key.code {
                        KeyCode::Backspace => { draft.pop(); }
                        KeyCode::Char('u') if key.modifiers.contains(KeyModifiers::CONTROL) => draft.clear(),
                        KeyCode::Char(c) => draft.push(c),
                        _ => continue,
                    }
                    app.schedule_search(PAUSE);
                }
            }
            continue;
        }
        match key.code {
            KeyCode::Char('q') | KeyCode::Esc => return Ok(()),
            KeyCode::Char('1') => app.switch(Tab::Installed),
            KeyCode::Char('2') => app.switch(Tab::Search),
            KeyCode::Tab | KeyCode::BackTab if app.tab == Tab::Search => app.switch(Tab::Installed),
            KeyCode::Tab | KeyCode::BackTab | KeyCode::Char('/') => {
                app.switch(Tab::Search);
                app.edit(String::new());
            }
            KeyCode::Enter if app.tab == Tab::Search => app.edit(app.query.clone()),
            KeyCode::Down | KeyCode::Char('j') => app.step(1),
            KeyCode::Up | KeyCode::Char('k') => app.step(-1),
            KeyCode::Right => app.scroll = app.scroll.saturating_add(3),
            KeyCode::Left => app.scroll = app.scroll.saturating_sub(3),
            KeyCode::PageDown => app.page(1),
            KeyCode::PageUp => app.page(-1),
            KeyCode::Home => app.select(0),
            KeyCode::End => app.select(usize::MAX),
            KeyCode::Char('i') => {
                if let Some(p) = app.selected().filter(|p| !p.installed) {
                    if p.repo == "aur" {
                        run_in_terminal(terminal, &format!("Installing {}…", p.name), "paru", &["-S", &p.name])?;
                    } else {
                        run_in_terminal(terminal, &format!("Installing {}…", p.name), "sudo", &["pacman", "-S", &p.name])?;
                    }
                    app.refresh();
                }
            }
            KeyCode::Char('r') => {
                if let Some(p) = app.selected().filter(|p| p.installed) {
                    run_in_terminal(terminal, &format!("Removing {}…", p.name), "sudo", &["pacman", "-Rns", &p.name])?;
                    app.refresh();
                }
            }
            KeyCode::Char('u') => {
                run_in_terminal(terminal, "Updating everything…", "bash", &["-c", UPDATE_ALL])?;
                app.aur = has_paru();
                app.refresh();
            }
            KeyCode::Char('s') => {
                run_in_terminal(terminal, "Updating the system packages…", "sudo", &["pacman", "-Syu"])?;
                app.refresh();
            }
            KeyCode::Char('a') if !app.aur => {
                run_in_terminal(terminal, "Turning on the AUR…", "sh", &["-c", ENABLE_AUR])?;
                app.aur = has_paru();
                app.status = if app.aur { "AUR enabled".into() } else { "AUR not enabled".into() };
            }
            KeyCode::Char('a') => {
                app.aur_search = !app.aur_search;
                save_aur_search(app.aur_search);
                app.status.clear();
                app.schedule_search(Duration::ZERO);
            }
            _ => {}
        }
    }
}

const ACCENT: Color = Color::Cyan;

const BANNER: [&str; 6] = [
    "██╗   ██╗██╗   ██╗███╗   ██╗ █████╗  ██████╗ ██╗",
    "╚██╗ ██╔╝██║   ██║████╗  ██║██╔══██╗██╔════╝ ██║",
    " ╚████╔╝ ██║   ██║██╔██╗ ██║███████║██║  ███╗██║",
    "  ╚██╔╝  ██║   ██║██║╚██╗██║██╔══██║██║   ██║██║",
    "   ██║   ╚██████╔╝██║ ╚████║██║  ██║╚██████╔╝██║",
    "   ╚═╝    ╚═════╝ ╚═╝  ╚═══╝╚═╝  ╚═╝ ╚═════╝ ╚═╝",
];

// Match bin/yunagi-logo: HSV rainbow shifted by row, with darker shadows.
fn rainbow(row: usize, text: &str) -> Line<'_> {
    let width = text.chars().count() as f64;
    text.chars().enumerate().map(|(x, ch)| {
        let hue = (x as f64 / width * 0.85 + row as f64 * 0.01) * 6.0;
        let value = if ch == '█' || ch.is_ascii() { 1.0 } else { 0.45 };
        let channel = |offset: f64| {
            let k = (hue + offset) % 6.0;
            (255.0 * value * (1.0 - 0.75 * k.min(4.0 - k).clamp(0.0, 1.0))) as u8
        };
        Span::from(ch.to_string()).fg(Color::Rgb(channel(5.0), channel(3.0), channel(1.0)))
    }).collect()
}

fn panel(title: &str) -> Block<'_> {
    Block::bordered()
        .border_type(BorderType::Rounded)
        .border_style(Style::new().dark_gray())
        .title(Span::from(format!(" {title} ")).bold())
        .padding(Padding::horizontal(1))
}

fn repo_color(repo: &str) -> Color {
    match repo {
        "aur" => Color::Magenta,
        "installed" => Color::Green,
        _ => Color::Blue,
    }
}

// Preserve both the prefix and distinguishing suffix of long package names.
fn column(text: &str, width: usize) -> String {
    if text.chars().count() <= width {
        return format!("{text:<width$}");
    }
    let tail = width / 3;
    let prefix = width.saturating_sub(tail + 1);
    let suffix = text.chars().skip(text.chars().count() - tail).collect::<String>();
    format!("{text:.prefix$}…{suffix}")
}

fn draw(f: &mut Frame, app: &mut App) {
    let area = f.area().inner(Margin::new(1, 0));
    let big = area.height >= 28 && area.width >= 50;
    let [banner, header, search, body, footer] = Layout::vertical([
        Constraint::Length(if big { 8 } else { 0 }),
        Constraint::Length(2),
        Constraint::Length(if app.tab == Tab::Search { 3 } else { 0 }),
        Constraint::Fill(1),
        Constraint::Length(1),
    ]).areas(area);

    if big {
        let lines: Vec<_> = BANNER.iter().enumerate().map(|(y, row)| rainbow(y, row)).collect();
        f.render_widget(Paragraph::new(lines).centered().block(Block::new().padding(Padding::top(1))), banner);
    }

    let [brand, installed, results, info] = Layout::horizontal([
        Constraint::Length(if !big && area.width >= 55 { 9 } else { 0 }),
        Constraint::Length(13), Constraint::Length(10), Constraint::Fill(1),
    ]).areas(Rect { height: header.height.min(1), ..header });
    f.render_widget(rainbow(0, "YUNAGI").bold(), brand);
    app.tabs = [installed, results];
    for (rect, label, active) in [
        (installed, "1 Installed", app.tab == Tab::Installed),
        (results, "2 Search", app.tab == Tab::Search),
    ] {
        let tab = Line::from(label).centered();
        f.render_widget(if active { tab.bold().black().bg(ACCENT) } else { tab.gray() }, rect);
    }
    let aur = if info.width < 18 {
        if app.aur && app.aur_search { "AUR on".magenta() } else { "AUR off".gray() }
    } else if !app.aur {
        Span::from("a  Enable AUR").gray()
    } else if app.aur_search {
        Span::from("a  AUR search on").magenta()
    } else {
        Span::from("a  AUR search off").gray()
    };
    f.render_widget(Line::from(aur).right_aligned(), info);

    app.search_box = search;
    if app.tab == Tab::Search {
        let text = match &app.draft {
            Some(draft) => Line::from(format!("{draft}▏")),
            None if app.query.is_empty() => Line::from("Press / to search").gray(),
            None => Line::from(app.query.as_str()),
        };
        let border = if app.draft.is_some() { ACCENT } else { Color::DarkGray };
        let scroll = text.width().saturating_sub(search.width.saturating_sub(4) as usize);
        f.render_widget(
            Paragraph::new(text).scroll((0, scroll as u16))
                .block(panel("Search").border_style(Style::new().fg(border))),
            search,
        );
    }

    // Package list
    let [list, details] =
        Layout::horizontal([Constraint::Percentage(45), Constraint::Fill(1)]).areas(body);
    let count = app.items().len();
    let position = app.state.selected().map_or(0, |i| i + 1);
    let title = if app.tab == Tab::Installed { "Installed" } else { "Results" };
    let title = if app.tab == Tab::Search && app.searching() { "Searching…" } else { title };
    let mut block = panel(title);
    let counter = format!(" {position} / {count} ");
    if title.len() + counter.len() + 4 < list.width as usize {
        block = block.title_top(Line::from(counter).right_aligned().gray());
    }
    app.rows = block.inner(list);
    let available = (app.rows.width as usize).saturating_sub(3);
    let show_repo = app.tab == Tab::Search && available >= 24;
    let columns = available.saturating_sub(if show_repo { 7 } else { 0 });
    let version_width = if columns >= 26 { (columns * 2 / 5).min(16) } else { 0 };
    let name_width = columns.saturating_sub(version_width + 1);
    let items: Vec<_> = app.items().iter().map(|p| {
        let mark = if p.installed && app.tab == Tab::Search { "● " } else { "  " };
        let mut spans = vec![
            Span::from(mark).green(),
            Span::from(format!("{} ", column(&p.name, name_width))).bold(),
        ];
        if show_repo {
            spans.push(Span::from(format!("{} ", column(&p.repo, 6))).fg(repo_color(&p.repo)));
        }
        if version_width > 0 {
            spans.push(Span::from(column(&p.version, version_width)).gray());
        }
        ListItem::new(Line::from(spans))
    }).collect();
    f.render_stateful_widget(
        List::new(items).block(block)
            .highlight_style(Style::new().bg(ACCENT).fg(Color::Black).bold())
            .highlight_symbol("▌"),
        list, &mut app.state,
    );
    if count == 0 && app.status.is_empty() {
        let message = if app.tab == Tab::Installed { "No packages" }
            else if app.terms().is_empty() { "Search by name or description" }
            else if app.searching() { "" }
            else if app.draft.is_some() { "No matches" }
            else { "No matches. Press / to try again" };
        f.render_widget(Line::from(message).gray(), app.rows);
    }

    // Keep the description and useful metadata above long dependency lists.
    let mut lines = Vec::new();
    let mut deps = Vec::new();
    let mut dependency = false;
    for line in app.details.lines().filter(|l| !l.trim().is_empty()) {
        if let Some((label, value)) = line.split_once(" : ").filter(|_| !line.starts_with(' ')) {
            let label = label.trim_end();
            dependency = matches!(label, "Depends On" | "Optional Deps" | "Required By" | "Optional For");
            if label == "Name" || value.trim() == "None" { continue; }
            if label == "Description" {
                lines.insert(0, Line::from(value.trim()).bold());
                lines.insert(1, Line::default());
                continue;
            }
            let target = if dependency { &mut deps } else { &mut lines };
            target.push(Line::from(vec![
                Span::from(format!("{label:<16}")).fg(ACCENT),
                Span::from(value.trim()),
            ]));
        } else {
            let target = if dependency { &mut deps } else { &mut lines };
            target.push(Line::from(line.trim()).gray());
        }
    }
    if !deps.is_empty() {
        lines.push(Line::default());
        lines.extend(deps);
    }
    let selected = app.selected();
    let name = selected.as_ref().map_or("Details", |p| p.name.as_str());
    let mut block = panel(name);
    if let Some(p) = &selected {
        let badge = if p.installed { " ● Installed ".green() } else { " Available ".cyan() };
        if name.len() + badge.width() + 6 < details.width as usize {
            block = block.title_top(Line::from(badge).right_aligned());
        }
    }
    app.info = block.inner(details);
    let text = Paragraph::new(lines).wrap(Wrap { trim: true });
    let max_scroll = text.line_count(app.info.width).saturating_sub(app.info.height as usize);
    // Keep an early scroll until the delayed package details arrive.
    if app.details_due.is_none() && app.details_job.is_none() {
        app.scroll = app.scroll.min(max_scroll as u16);
    }
    if max_scroll > 0 {
        block = block.title_bottom(Line::from(" ← → scroll ").right_aligned().gray());
    }
    f.render_widget(block, details);
    f.render_widget(text.scroll((app.scroll, 0)), app.info);

    let mut spans = Vec::new();
    let mut hint = |key: &'static str, action: &'static str| {
        spans.push(Span::from(key).fg(ACCENT).bold());
        spans.push(Span::from(format!(" {action}   ")).gray());
    };
    if !app.status.is_empty() {
        spans.push(Span::from(app.status.as_str()).fg(ACCENT).bold());
    } else if app.draft.is_some() {
        hint("Enter/↓", "results");
        hint("Esc", "cancel");
        if area.width >= 42 { hint("Ctrl+U", "clear"); }
    } else if area.width < 70 {
        hint("/", "search");
        hint("q", "quit");
        if area.width >= 36 { hint("u", "update all"); }
        if area.width >= 50 { hint("Tab", "switch"); }
    } else {
        hint("/", "search");
        if let Some(p) = selected {
            if p.installed { hint("r", "remove"); } else { hint("i", "install"); }
        }
        hint("u", "update all");
        hint("s", "pacman only");
        hint("Tab", "switch");
        hint("q", "quit");
        if app.tab == Tab::Search && area.width >= 84 { hint("Enter", "edit"); }
        if area.width >= 102 { hint("PgUp/Dn", "page"); }
    }
    f.render_widget(Line::from(spans), footer);
}
