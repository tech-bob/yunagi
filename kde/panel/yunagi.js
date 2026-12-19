// Yunagi's Plasma panel on every screen: on top, floating, opaque (the Plasma style's dark
// ground), 36 px. Tasks on the left, the menu (Yunagi mark) and the clock in the middle, the
// AI usage robot, dictation and the tray on the right (Power and Battery always shown); the
// clock without date or bold, week numbers in its calendar. Replaces the panels there are.
// Run by yunagi-plasma-setup.
for (const p of panels()) p.remove();
for (let s = 0; s < screenCount; s++) {
    const p = new Panel();
    p.screen = s;
    p.location = "top";
    p.height = 36;
    p.floating = true;
    p.opacity = "opaque";
    const tasks = p.addWidget("org.kde.plasma.icontasks");
    tasks.currentConfigGroup = ["General"];
    tasks.writeConfig("launchers", "preferred://browser");
    p.addWidget("org.kde.plasma.panelspacer");
    const menu = p.addWidget("org.kde.plasma.kickoff");
    menu.currentConfigGroup = ["General"];
    menu.writeConfig("icon", "yunagi");
    // The time alone, not bold
    const clock = p.addWidget("org.kde.plasma.digitalclock");
    clock.currentConfigGroup = ["Appearance"];
    clock.writeConfig("showDate", false);
    clock.writeConfig("fontWeight", 400);
    clock.writeConfig("showWeekNumbers", true);
    p.addWidget("org.kde.plasma.panelspacer");
    p.addWidget("org.kde.plasma.marginsseparator");
    // Meta+U opens it, as the robot in Hyprland (one shortcut: the first screen's)
    const ai = p.addWidget("se.techbob.yunagi.aiusage");
    if (s === 0) ai.globalShortcut = "Meta+U";
    // Alt+Space dictates (KRunner keeps Alt+F2, kglobalshortcutsrc)
    const dictation = p.addWidget("se.techbob.yunagi.dictation");
    if (s === 0) dictation.globalShortcut = "Alt+Space";
    // Power and Battery always shown: the mouse's battery (UPower), as in Hyprland's bar
    const tray = p.addWidget("org.kde.plasma.systemtray");
    tray.currentConfigGroup = ["General"];
    tray.writeConfig("shownItems", ["org.kde.plasma.battery"]);
}
