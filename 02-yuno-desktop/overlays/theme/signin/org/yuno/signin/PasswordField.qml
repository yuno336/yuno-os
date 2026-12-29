// Square password field with an inline reveal button and an attached submit arrow.
//
// In:  placeholder, showSubmit, busy (the arrow turns into a spinner and
//      the field stops taking input)
// Out: accepted(password) on Enter or the arrow
// Do:  clear(), shake() (wrong password), focusField(), insert(text)
//
// The password is only ever in the field and in the accepted() call.
import QtQuick
import QtQuick.Controls.Basic as Basic

FocusScope {
    id: root

    property string placeholder: Strings.tr.password
    property bool showSubmit: true
    property bool busy: false
    property bool revealed: false
    property alias text: input.text
    readonly property bool shaking: shakeAnimation.running
    readonly property alias inputItem: input

    signal accepted(string password)

    implicitWidth: 300
    implicitHeight: 36

    function clear() {
        input.clear()
        revealed = false
    }

    function focusField() {
        input.forceActiveFocus()
    }

    // the first key typed on the lock view lands here
    function insert(t) {
        input.insert(input.cursorPosition, t)
        input.forceActiveFocus()
    }

    function shake() {
        if (Motion.reducedMotion)
            return
        shakeAnimation.restart()
    }

    function submit() {
        if (!busy && enabled)
            root.accepted(input.text)
    }

    Item {
        id: body
        width: root.width
        height: root.height
        transform: Translate { id: offset }

        Rectangle {
            id: frame
            anchors.fill: parent
            radius: 0
            color: YunoPalette.highContrast ? "#000000" : "#CC1E1E1E"
            border.width: YunoPalette.highContrast ? YunoPalette.focusWidth : 2
            border.color: YunoPalette.highContrast && input.activeFocus ? YunoPalette.focus
                          : input.activeFocus ? "#FFFFFF" : "#A6A6A6"
        }

        Basic.TextField {
            id: input
            objectName: "input"
            anchors.left: parent.left
            anchors.right: reveal.visible ? reveal.left : buttons.left
            anchors.verticalCenter: parent.verticalCenter
            height: parent.height
            leftPadding: 12
            rightPadding: 4
            topPadding: 0
            bottomPadding: 0
            verticalAlignment: TextInput.AlignVCenter
            background: null
            focus: true
            enabled: !root.busy
            echoMode: root.revealed ? TextInput.Normal : TextInput.Password
            passwordCharacter: "●"
            passwordMaskDelay: 0
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                              | Qt.ImhNoAutoUppercase | Qt.ImhHiddenText
            placeholderText: root.placeholder
            placeholderTextColor: YunoPalette.textSecondary
            color: YunoPalette.text
            selectionColor: YunoPalette.accent
            selectedTextColor: YunoPalette.textOnAccent
            font.family: YunoPalette.family
            font.pixelSize: Math.round(14 * YunoPalette.textScale)
            selectByMouse: true
            Accessible.name: root.placeholder
            Accessible.passwordEdit: !root.revealed

            onAccepted: root.submit()
            onTextChanged: if (text === "") root.revealed = false
        }

        CornerButton {
            id: reveal
            objectName: "reveal"
            anchors.right: buttons.left
            anchors.rightMargin: 2
            anchors.verticalCenter: parent.verticalCenter
            size: 28
            radius: 0
            iconSize: 16
            visible: input.text.length > 0 && !root.busy
            iconName: root.revealed ? "eye-hide" : "eye-reveal"
            accessibleName: root.revealed ? Strings.tr.hidePassword : Strings.tr.showPassword
            onClicked: {
                root.revealed = !root.revealed
                input.forceActiveFocus()
            }
        }

        Item {
            id: buttons
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.margins: frame.border.width
            width: root.showSubmit ? height : 4

            CornerButton {
                id: submitButton
                objectName: "submitButton"
                anchors.fill: parent
                visible: root.showSubmit && !root.busy
                size: buttons.height
                iconSize: 16
                radius: 0
                background: Rectangle {
                    radius: 0
                    color: submitButton.pressed ? "#005A9E"
                           : submitButton.hovered ? "#0078D7" : "#333333"
                    border.width: submitButton.visualFocus ? YunoPalette.focusWidth : 0
                    border.color: YunoPalette.focus
                }
                iconName: "arrow-right"
                accessibleName: Strings.tr.signIn
                onClicked: root.submit()
            }

            Spinner {
                anchors.centerIn: parent
                size: 18
                visible: root.showSubmit && root.busy
            }
        }
    }

    // 3 times 6 px left and right, then back, in 300 ms
    readonly property int _step: Math.round(Motion.shakeDuration / (2 * Motion.shakeCount + 1))
    readonly property real _d: Motion.shakeDistance

    SequentialAnimation {
        id: shakeAnimation
        onStopped: offset.x = 0

        NumberAnimation { target: offset; property: "x"; to: -root._d; duration: root._step; easing.type: Easing.OutQuad }
        NumberAnimation { target: offset; property: "x"; to: root._d; duration: root._step; easing.type: Easing.InOutQuad }
        NumberAnimation { target: offset; property: "x"; to: -root._d; duration: root._step; easing.type: Easing.InOutQuad }
        NumberAnimation { target: offset; property: "x"; to: root._d; duration: root._step; easing.type: Easing.InOutQuad }
        NumberAnimation { target: offset; property: "x"; to: -root._d; duration: root._step; easing.type: Easing.InOutQuad }
        NumberAnimation { target: offset; property: "x"; to: root._d; duration: root._step; easing.type: Easing.InOutQuad }
        NumberAnimation { target: offset; property: "x"; to: 0; duration: root._step; easing.type: Easing.InQuad }
    }
}
