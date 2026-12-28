// The Segoe MDL2 glyphs installed by yuno-theme.
function icon(name) {
    return "file:///usr/share/yuno/glyphs/" + name + ".svg"
}

function volume(level, muted) {
    if (muted || level <= 0)
        return icon("volume-muted")
    return icon(level < 34 ? "volume-low" : level < 67 ? "volume-medium" : "volume-high")
}

function wifi(strength) {
    return icon(strength > 70 ? "wifi-three" : strength > 40 ? "wifi-two" : "wifi-one")
}

function connection(name, airplane) {
    if (airplane)
        return icon("network-flight")
    if (name.includes("disconnected") || name.includes("offline"))
        return icon("network-off")
    if (name.includes("wireless")) {
        const percentage = name.match(/-(\d+)$/)
        if (percentage)
            return wifi(Number(percentage[1]))
        if (/weak|low/.test(name))
            return wifi(25)
        if (/medium|good/.test(name))
            return wifi(60)
        if (/none|unavailable/.test(name))
            return icon("wifi-off")
        return wifi(100)
    }
    if (name.includes("wired"))
        return icon("ethernet-connected")
    return name ? name + "-symbolic" : icon("network-off")
}
