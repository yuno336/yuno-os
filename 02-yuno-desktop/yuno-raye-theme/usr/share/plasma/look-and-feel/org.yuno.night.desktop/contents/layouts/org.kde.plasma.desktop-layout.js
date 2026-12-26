// Yuno OS - Raye-inspired centered taskbar layout for Debian 13 Plasma 6.3
// Pure Plasma scripting (no C++ patches).
var desktops = desktopsForActivity(currentActivity());
for (var i = 0; i < desktops.length; i++) {
    var d = desktops[i];
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    d.writeConfig("Image", "file:///usr/share/wallpapers/Raye/contents/images/3840x2160.png");
}

var panel = new Panel("org.kde.panel");
panel.location = "bottom";
panel.height = 48;
panel.floating = true;
panel.hiding = "none";

// Left spacer pushes Start + Task Manager to the center like Raye/Windows 11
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

// Right spacer balances the centered dock
panel.addWidget("org.kde.plasma.panelspacer");

panel.addWidget("org.yuno.shell");
panel.addWidget("org.kde.plasma.marginsseparator");

var tray = panel.addWidget("org.kde.plasma.systemtray");
var clock = panel.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("showDate", "true");
clock.writeConfig("dateFormat", "isoDate");
