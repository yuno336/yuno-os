// Yuno OS default desktop & taskbar layout (ported from Raye shell for Plasma 6.3)
var desktops = desktopsForActivity(currentActivity());
for (var i = 0; i < desktops.length; i++) {
    var d = desktops[i];
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    d.writeConfig("Image", "file:///usr/share/wallpapers/Yuno/contents/images/3840x2160.png");
}

if (typeof fileExists === "function" && fileExists("/usr/share/yuno/taskbar/sync.js")) {
    var actions = ConfigFile(ConfigFile("plasma-org.kde.plasma.desktop-appletsrc", "ActionPlugins"), "1");
    actions.writeEntry("RightButton;NoModifier", "org.yuno.desktopmenu");
    actions.writeEntry("yuno-taskbar-pins", "org.yuno.taskbarpins");
}

var panel = new Panel("org.kde.panel");
panel.screen = 0;
panel.location = "bottom";
panel.height = 48;
panel.hiding = "none";
panel.floating = false;

var hasYunoShell = typeof knownWidgetTypes !== "undefined"
                && knownWidgetTypes.indexOf("org.yuno.start") >= 0
                && knownWidgetTypes.indexOf("org.yuno.taskbar") >= 0
                && knownWidgetTypes.indexOf("org.yuno.clock") >= 0;

if (hasYunoShell) {
    panel.addWidget("org.yuno.start");
    panel.addWidget("org.yuno.taskbar");
    panel.addWidget("org.kde.plasma.systemtray");
    if (knownWidgetTypes.indexOf("org.yuno.quicksettings") >= 0) {
        panel.addWidget("org.yuno.quicksettings");
    }
    panel.addWidget("org.yuno.clock");
} else {
    panel.addWidget("org.kde.plasma.panelspacer");

    var kickoff = panel.addWidget("org.kde.plasma.kickoff");
    kickoff.currentConfigGroup = ["General"];
    kickoff.writeConfig("icon", "yuno-logo");
    kickoff.writeConfig("favoritesPortedToKAstats", "true");
    kickoff.writeConfig("systemFavorites", "suspend,hibernate,reboot,shutdown");

    var tasks = panel.addWidget("org.kde.plasma.icontasks");
    tasks.currentConfigGroup = ["General"];
    tasks.writeConfig("launchers", "applications:org.kde.dolphin.desktop,applications:org.kde.konsole.desktop,applications:firefox-esr.desktop,applications:steam.desktop,applications:net.lutris.Lutris.desktop");
    tasks.writeConfig("groupingStrategy", "1");

    panel.addWidget("org.kde.plasma.panelspacer");

    panel.addWidget("org.kde.plasma.systemtray");
    var clock = panel.addWidget("org.kde.plasma.digitalclock");
    clock.currentConfigGroup = ["Appearance"];
    clock.writeConfig("showDate", "true");
    clock.writeConfig("dateFormat", "isoDate");
}
