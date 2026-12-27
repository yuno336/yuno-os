// What the Project panel shows: four rows, the one in use marked, and a
// link for wireless displays. Up and Down move, Enter or a click picks, Esc
// leaves. `controller` is the part that knows the screens.
import QtQuick
import QtQuick.Window
import org.yuno.ui
import org.yuno.shell

FocusScope {
    id: panel

    property QtObject controller
    property bool shown: true
    // where the keys are; starts on the choice in use
    property int focusRow: 0

    readonly property var modes: ["pc-only", "duplicate", "extend", "second-only"]
    readonly property bool canChoose: !!controller && controller.canChoose

    signal requestClose()
    signal openDisplaySettings()
    // the closing slide is over
    signal closed()

    width: 360
    height: Screen.height
    focus: true

    function label(mode) {
        switch (mode) {
        case "pc-only": return i18nd("yuno_shell_project", "PC screen only")
        case "duplicate": return i18nd("yuno_shell_project", "Duplicate")
        case "extend": return i18nd("yuno_shell_project", "Extend")
        case "second-only": return i18nd("yuno_shell_project", "Second screen only")
        }
        return ""
    }
    function pick(row) {
        if (controller && canChoose && !controller.busy)
            controller.choose(modes[row])
    }
    function next(step) {
        focusRow = (focusRow + step + modes.length) % modes.length
    }
    function startOnCurrent() {
        const at = controller ? modes.indexOf(controller.currentMode) : -1
        focusRow = at >= 0 ? at : 0
    }

    Component.onCompleted: startOnCurrent()
    Connections {
        target: panel.controller
        function onChanged() { panel.startOnCurrent() }
        function onActivated() { panel.next(1) }
        function onDismissed() { panel.requestClose() }
        function onChosen() { panel.requestClose() }
    }

    Keys.onUpPressed: next(-1)
    Keys.onDownPressed: next(1)
    Keys.onTabPressed: next(1)
    Keys.onBacktabPressed: next(-1)
    Keys.onReturnPressed: pick(focusRow)
    Keys.onEnterPressed: pick(focusRow)
    Keys.onSpacePressed: pick(focusRow)
    Keys.onEscapePressed: requestClose()

    Rectangle {
        anchors.fill: parent
        color: "#1F1F1F"
        opacity: panel.shown ? 1 : 0
        Behavior on opacity {
            SequentialAnimation {
                NumberAnimation { duration: ShellTokens.durationFast }
                ScriptAction { script: if (!panel.shown) panel.closed() }
            }
        }
        Column {
            width: parent.width
            Text {
                x: 12
                height: 55
                verticalAlignment: Text.AlignVCenter
                text: i18nd("yuno_shell_project", "PROJECT")
                color: "white"
                font: ShellTokens.bodyStrong
            }
            Repeater {
                model: panel.modes
                Rectangle {
                    id: row
                    required property string modelData
                    required property int index
                    objectName: "row-" + modelData
                    readonly property bool inUse: !!panel.controller && panel.controller.currentMode === modelData
                    width: panel.width
                    height: Math.min(104, Math.max(56, Math.floor((panel.height - 160) / 4)))
                    enabled: panel.canChoose
                    color: inUse ? "#0063B1" : mouse.containsMouse ? "#353535" : "transparent"
                    border.width: panel.activeFocus && enabled && panel.focusRow === index && !inUse ? 1 : 0
                    border.color: "white"
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: title.text
                    Accessible.checkable: true
                    Accessible.checked: inUse
                    ProjectGlyph {
                        x: 16
                        anchors.verticalCenter: parent.verticalCenter
                        mode: row.modelData
                    }
                    Text {
                        id: title
                        x: 120
                        width: parent.width - x - 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: panel.label(row.modelData)
                        color: "white"
                        font: ShellTokens.body
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: panel.pick(row.index)
                    }
                }
            }
            Text {
                objectName: "displaySettings"
                x: 12
                height: 72
                verticalAlignment: Text.AlignVCenter
                text: i18nd("yuno_shell_project", "Connect to a wireless display")
                color: link.containsMouse ? "white" : "#99D5FF"
                font: ShellTokens.body
                Accessible.role: Accessible.Link
                Accessible.name: text
                MouseArea {
                    id: link
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        panel.openDisplaySettings()
                        panel.requestClose()
                    }
                }
            }
            Text {
                objectName: "oneScreenHint"
                x: 12
                width: parent.width - 24
                visible: !!panel.controller && panel.controller.ready && !panel.canChoose
                text: i18nd("yuno_shell_project", "Connect another screen to use these.")
                wrapMode: Text.WordWrap
                color: "#CCCCCC"
                font: ShellTokens.caption
            }
        }
    }
}
