import QtQuick
import "winglyphs.js" as WinGlyphs
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import org.yuno.shell
import org.yuno.ui

Rectangle {
    id: network
    readonly property var backend: systemBackend
    property string selectedKey: ""
    property string passphrase: ""
    function connectionKey(c) {
        return JSON.stringify([c.device, c.specific, c.name, c.secured])
    }
    onSelectedKeyChanged: passphrase = ""
    Connections {
        target: network.backend
        function onNetworkConnectionsChanged() {
            // Scans replace the array. Never submit a saved key to a different AP.
            if (network.selectedKey && !network.backend.networkConnections.some(c =>
                network.connectionKey(c) === network.selectedKey && !c.state))
                network.selectedKey = ""
        }
    }
    implicitWidth: 360
    implicitHeight: Math.min(room, 580)
    color: ShellTokens.acrylicSolid
    Component.onCompleted: if (backend.wifiOn) backend.scanNetworks()

    ListView {
        id: networks
        anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 10; bottom: settings.top }
        model: network.backend.networkConnections
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar {}
        delegate: Rectangle {
            id: entry
            required property int index
            required property var modelData
            readonly property string key: network.connectionKey(modelData)
            readonly property bool connected: modelData.state === "active"
            readonly property bool busy: modelData.state === "connecting"
            readonly property bool chosen: network.selectedKey === key
            readonly property bool expanded: connected || busy || chosen
            readonly property bool ask: chosen && !connected && !busy && modelData.askPassword
            width: networks.width
            height: ask ? 168 : expanded ? 136 : 54
            color: expanded ? ShellTokens.accent : hover.hovered ? ShellTokens.hoverFill : "transparent"
            HoverHandler { id: hover }
            function submit() {
                network.backend.connectNetwork(index, ask ? password.text : "")
                network.selectedKey = ""
            }
            FlatButton {
                id: networkButton
                width: parent.width
                height: 54
                accentBackground: entry.expanded
                fill: "transparent"
                Accessible.name: entry.modelData.name
                onClicked: {
                    network.selectedKey = entry.chosen || entry.connected || entry.busy ? "" : entry.key
                    networks.positionViewAtIndex(entry.index, ListView.Contain)
                }
                Kirigami.Icon {
                    x: 10
                    y: 15
                    width: 24
                    height: 24
                    source: entry.modelData.kind === "wired" ? WinGlyphs.icon("ethernet-connected")
                        : WinGlyphs.wifi(entry.modelData.signal)
                    isMask: true
                    color: networkButton.foreground
                }
                Kirigami.Icon {
                    visible: entry.modelData.secured
                    x: 6
                    y: 7
                    width: 12
                    height: 12
                    source: "object-locked-symbolic"
                    isMask: true
                    color: networkButton.foreground
                }
                Text {
                    x: 45
                    y: entry.expanded ? 6 : 17
                    width: 295
                    text: entry.modelData.name
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: networkButton.foreground
                    font.pixelSize: 14
                }
                Text {
                    x: 45
                    y: 26
                    visible: entry.expanded
                    color: ShellTokens.textOnAccent
                    text: entry.busy ? qsTr("Connecting?") : entry.connected
                        ? (entry.modelData.secured ? qsTr("Connected, secured") : qsTr("Connected"))
                        : entry.modelData.secured ? qsTr("Secured") : qsTr("Open")
                }
            }
            FlatButton {
                visible: entry.connected
                x: 45
                y: 55
                link: true
                accentBackground: true
                text: qsTr("Properties")
                onClicked: Launcher.openSettings(entry.modelData.kind === "wired" ? "network/ethernet" : "network/wifi")
            }
            Text {
                visible: entry.ask
                x: 45
                y: 60
                text: qsTr("Enter the network security key")
                color: ShellTokens.textOnAccent
            }
            Controls.TextField {
                id: password
                visible: entry.ask
                x: 45
                y: 82
                width: 299
                height: 32
                leftPadding: 10
                color: ShellTokens.text
                selectionColor: ShellTokens.accent
                selectedTextColor: ShellTokens.textOnAccent
                echoMode: TextInput.Password
                text: entry.ask ? network.passphrase : ""
                background: Rectangle {
                    color: Tokens.fillInputActive
                    border.width: 2
                    border.color: password.activeFocus ? Tokens.accentText : ShellTokens.textSecondary
                }
                onVisibleChanged: if (visible) forceActiveFocus()
                Component.onCompleted: if (visible) forceActiveFocus()
                onTextEdited: network.passphrase = text
                onAccepted: if (text.length) entry.submit()
            }
            Row {
                visible: entry.expanded
                anchors { right: parent.right; bottom: parent.bottom; margins: 16 }
                spacing: 4
                FlatButton {
                    width: 148
                    visible: !entry.busy
                    enabled: !entry.ask || password.text.length > 0
                    text: entry.connected ? qsTr("Disconnect") : entry.ask ? qsTr("Next") : qsTr("Connect")
                    onClicked: entry.submit()
                }
                FlatButton {
                    width: 147
                    visible: !entry.connected
                    text: qsTr("Cancel")
                    onClicked: {
                        if (entry.busy) entry.submit()
                        else network.selectedKey = ""
                    }
                }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: !networks.count
            color: ShellTokens.text
            text: network.backend.wifiOn ? qsTr("No networks found") : qsTr("Wi-Fi is off")
        }
    }
    FlatButton {
        id: settings
        x: 10
        y: parent.height - 124
        text: qsTr("Network & Internet settings")
        link: true
        onClicked: Launcher.openSettings("network")
    }
    Text {
        x: 10
        y: parent.height - 94
        color: ShellTokens.textSecondary
        font.pixelSize: 12
        text: qsTr("Change settings, such as making a connection metered.")
    }
    ActionTiles {
        x: 4
        y: parent.height - 68
        width: parent.width - 8
        networkOnly: true
        backend: network.backend
    }
}
