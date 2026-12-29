// The Yuno on-screen display: a frameless overlay anchored top-left like
// Windows 10 (40 px inset, above fullscreen windows). What it shows is in
// OsdItem.qml.
//
// plasmashell creates it once and drives it through the properties below.
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.kde.layershell as LayerShell
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.volume
import org.yuno.shell

PlasmaCore.Dialog {
    id: root

    property alias timeout: osd.timeout
    property alias osdValue: osd.osdValue
    property alias osdMaxValue: osd.osdMaxValue
    property alias osdAdditionalText: osd.osdAdditionalText
    property alias icon: osd.icon
    property alias showingProgress: osd.showingProgress
    property bool animateOpacity: false
    // read by plasmashell when it places the window
    readonly property int shadowMargin: osd.shadowRoom

    location: PlasmaCore.Types.Floating
    type: PlasmaCore.Dialog.OnScreenDisplay
    backgroundHints: PlasmaCore.Dialog.NoBackground
    // no `flags` here: assigning them drops the OnScreenDisplay role, and KWin
    // then stacks the OSD under fullscreen games
    hideOnWindowDeactivate: false
    // clicks go through, except on the media card's buttons
    outputOnly: !osd.interactive

    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorLeft
    LayerShell.Window.margins.top: 40
    LayerShell.Window.margins.left: 40
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.scope: "yuno-osd"

    mainItem: OsdItem {
        id: osd
        shownWindow: root.visible

        // the volume keys: a short sound on the output in use, once per
        // press, and once more when a held key lets go
        VolumeFeedback { id: feedback }
        // one volume key press calls volumeChanged twice with the same value
        QtObject {
            id: lastVolume
            property real value: -1
            property double at: 0
        }
        VolumeChime {
            id: chime
            objectName: "volumeChime"
            enabled: ShellSettings.volumeChime
            onRing: {
                const sink = PreferredDevice.sink;
                if (sink && !sink.muted && osd.number > 0 && !osd.icon.startsWith("audio-volume-muted"))
                    feedback.play(sink.index);
            }
        }
    }

    onAnimateOpacityChanged: {
        if (animateOpacity) {
            osd.show();
            if (osd.volume) {
                const now = Date.now();
                if (osd.number !== lastVolume.value || now - lastVolume.at > 100)
                    chime.changed();
                lastVolume.value = osd.number;
                lastVolume.at = now;
            }
        }
    }

    onVisibleChanged: {
        if (visible) {
            osd.show();
        } else {
            osd.hidden();
        }
    }

    // opaque until plasmashell hides the window
    Behavior on opacity {
        enabled: root.animateOpacity
        SequentialAnimation {
            PauseAnimation { duration: root.timeout }
            NumberAnimation { duration: 0 }
        }
    }
}
