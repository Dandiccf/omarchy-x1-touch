pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "components"

Item {
    id: root
    PluginTranslations { id: strings }
    property var shell: null
    property var manifest: null
    property bool opened: false
    property string page: "fingers"
    property string hand: "right"
    property string selectedFinger: "right-index-finger"
    property bool confirmingDelete: false
    readonly property bool enrolled: controller.snapshot.fingers.indexOf(selectedFinger) >= 0
    readonly property bool ready: controller.snapshot.present && !controller.snapshot.error && !controller.busy && !controller.refreshing && !controller.saving
    readonly property var fingerNames: ["thumb", "index-finger", "middle-finger", "ring-finger", "little-finger"]
    readonly property color line: Qt.alpha(Commons.Color.foreground, 0.13)
    readonly property color faint: Qt.alpha(Commons.Color.foreground, 0.55)
    readonly property string selectedName: pretty(selectedFinger)

    function pretty(value) { return strings.t(value, value) }
    function open(payload) {
        var options = {}
        try { options = JSON.parse(payload || "{}") } catch (e) {}
        if (options && ["fingers", "preferences", "system"].indexOf(options.page) >= 0) page = options.page
        opened = true
        confirmingDelete = false
        controller.refresh()
        Qt.callLater(function() { keyRoot.forceActiveFocus() })
    }
    function close() {
        controller.cancel()
        opened = false
    }
    function dismiss() {
        close()
        if (shell) shell.hide("io.github.dandiccf.x1-touch")
    }
    function chooseHand(value) {
        if (controller.busy) return
        hand = value
        selectedFinger = value + "-index-finger"
        confirmingDelete = false
    }
    function chooseFinger(value) {
        if (controller.busy) return
        selectedFinger = value
        confirmingDelete = false
    }
    Controller {
        id: controller
        onLoaded: root.chooseHand(preferences.defaultHand)
    }

    PanelWindow {
        id: window
        visible: root.opened
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "x1-touch"
        WlrLayershell.layer: WlrLayer.Overlay
        // OnDemand lets Omarchy's Polkit prompt receive focus during enrollment.
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, .48)
            MouseArea { anchors.fill: parent; onClicked: root.dismiss() }
        }
        FocusScope {
            id: keyRoot
            LayoutMirroring.enabled: strings.rightToLeft
            LayoutMirroring.childrenInherit: true
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: {
                if (root.confirmingDelete) root.confirmingDelete = false
                else if (controller.busy) controller.cancel()
                else root.dismiss()
            }
            Rectangle {
                id: card
                objectName: "x1StudioCard"
                width: Style.space(900)
                height: Style.space(740)
                anchors.centerIn: parent
                scale: Math.min(1, (keyRoot.width - 32) / width, (keyRoot.height - 32) / height)
                color: Commons.Color.background
                border.width: 1
                border.color: Qt.alpha(Commons.Color.accent, .6)
                radius: Style.cornerRadius
                MouseArea { anchors.fill: parent; onClicked: keyRoot.forceActiveFocus() }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Style.space(28)
                    spacing: Style.space(22)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Style.space(14)
                        Rectangle {
                            implicitWidth: Style.space(40); implicitHeight: implicitWidth
                            color: Commons.Color.accent
                            radius: Style.cornerRadius
                            TouchText { anchors.centerIn: parent; text: "X1"; color: Commons.Color.background; font.bold: true; font.pixelSize: Style.font.heading }
                        }
                        ColumnLayout {
                            spacing: 2
                            TouchText { text: "TOUCH"; font.pixelSize: Style.font.heading; font.bold: true; font.letterSpacing: 4 }
                            TouchText { text: strings.t("Your fingerprint studio"); color: root.faint; font.pixelSize: Style.font.caption }
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle { implicitWidth: 6; implicitHeight: 6; radius: 3; color: controller.snapshot.present ? Commons.Color.accent : Commons.Color.urgent }
                        TouchText { text: controller.refreshing ? strings.t("CHECKING") : controller.snapshot.present ? strings.t("READER ONLINE") : strings.t("READER OFFLINE"); color: root.faint; font.pixelSize: Style.font.caption; font.letterSpacing: 1 }
                        TouchButton { text: strings.t("Refresh"); compact: true; enabled: !controller.busy && !controller.refreshing; onClicked: controller.refresh() }
                        TouchButton { text: "×"; compact: true; implicitWidth: Style.space(32); Accessible.name: strings.t("Close fingerprint studio"); onClicked: root.dismiss() }
                    }
                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: root.line }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: Style.space(28)

                        ColumnLayout {
                            Layout.preferredWidth: Style.space(246)
                            Layout.minimumWidth: 0
                            Layout.maximumWidth: Style.space(246)
                            Layout.fillHeight: true
                            spacing: Style.space(10)
                            TouchText { text: strings.t("FINGERPRINT / FPRINTD"); color: root.faint; font.pixelSize: Style.font.caption; font.letterSpacing: 1 }
                            PrintVisual {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: Style.space(218)
                                Layout.preferredHeight: Style.space(235)
                                scanning: controller.busy && controller.phase === "scanning"
                                animated: controller.preferences.animations
                                success: controller.result === "success"
                                failed: controller.result === "error"
                            }
                            TouchText { text: controller.busy ? strings.t("Listening to the reader") : strings.t("Your print. Your machine."); font.bold: true; font.pixelSize: Style.font.body }
                            TouchText {
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                                text: (controller.snapshot.name || strings.t("No reader detected")) + "\n" + strings.t("%1 / 10 fingers enrolled").arg(strings.formatNumber(controller.snapshot.fingers.length))
                                color: root.faint
                                font.pixelSize: Style.font.caption
                                lineHeight: 1.5
                            }
                            Item { Layout.fillHeight: true }
                            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: root.line }
                            TouchText {
                                Layout.fillWidth: true
                                visible: controller.preferences.showHints
                                text: controller.snapshot.scanType === "swipe" ? strings.t("Swipe your fingertip steadily across the sensor. Lift fully between swipes. Keep the sensor clean and dry.") : controller.snapshot.scanType === "press" ? strings.t("Rest your fingertip flat. Lift fully between touches. A clean, dry sensor works best.") : strings.t("Follow your reader’s scan instructions. Keep your finger and sensor clean and dry.")
                                wrapMode: Text.WordWrap
                                color: root.faint
                                font.pixelSize: Style.font.caption
                                lineHeight: 1.4
                            }
                            TouchText { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: strings.t("Illustration · no fingerprint image stored"); color: root.faint; font.pixelSize: Style.font.caption * .85 }
                        }
                        Rectangle { Layout.fillHeight: true; implicitWidth: 1; color: root.line }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: Style.space(16)
                            RowLayout {
                                spacing: Style.space(6)
                                Repeater {
                                    model: [{id: "fingers", label: strings.t("Fingerprints")}, {id: "preferences", label: strings.t("Preferences")}, {id: "system", label: strings.t("System")}]
                                    TouchButton {
                                        required property var modelData
                                        text: modelData.label
                                        selected: root.page === modelData.id
                                        compact: true
                                        onClicked: { root.page = modelData.id; root.confirmingDelete = false }
                                    }
                                }
                            }

                            ColumnLayout {
                                visible: root.page === "fingers"
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: Style.space(10)
                                RowLayout {
                                    Layout.fillWidth: true
                                    TouchText { text: strings.t("Choose a finger"); font.bold: true; Layout.fillWidth: true }
                                    TouchButton { text: strings.t("Left"); selected: root.hand === "left"; compact: true; enabled: !controller.busy; onClicked: root.chooseHand("left") }
                                    TouchButton { text: strings.t("Right"); selected: root.hand === "right"; compact: true; enabled: !controller.busy; onClicked: root.chooseHand("right") }
                                }
                                // Five distinct touch targets form a stylized hand. Labels and
                                // the list below provide an accessible equivalent to the diagram.
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Style.space(106)
                                    LayoutMirroring.enabled: false
                                    LayoutMirroring.childrenInherit: true
                                    spacing: Style.space(7)
                                    Repeater {
                                        model: root.hand === "right" ? [0, 1, 2, 3, 4] : [4, 3, 2, 1, 0]
                                        Button {
                                            id: fingerButton
                                            required property int modelData
                                            readonly property string finger: root.hand + "-" + root.fingerNames[modelData]
                                            readonly property bool registered: controller.snapshot.fingers.indexOf(finger) >= 0
                                            readonly property bool chosen: root.selectedFinger === finger
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: Style.space([65, 94, 106, 96, 77][modelData])
                                            Layout.alignment: Qt.AlignBottom
                                            enabled: !controller.busy
                                            hoverEnabled: true
                                            Accessible.name: strings.t(registered ? "%1, enrolled" : "%1, not enrolled").arg(root.pretty(finger))
                                            onClicked: root.chooseFinger(finger)
                                            background: Rectangle {
                                                radius: width / 2
                                                color: fingerButton.chosen ? Qt.alpha(Commons.Color.accent, .14) : Qt.alpha(Commons.Color.foreground, .025)
                                                border.width: fingerButton.chosen ? 2 : 1
                                                border.color: fingerButton.chosen || fingerButton.activeFocus ? Commons.Color.accent : fingerButton.hovered ? Qt.alpha(Commons.Color.accent, .65) : root.line
                                            }
                                            contentItem: Column {
                                                anchors.centerIn: parent
                                                spacing: Style.space(5)
                                                TouchText { anchors.horizontalCenter: parent.horizontalCenter; text: strings.t(["finger.thumb.short", "finger.index.short", "finger.middle.short", "finger.ring.short", "finger.little.short"][fingerButton.modelData]); font.pixelSize: Style.font.caption; color: fingerButton.chosen ? Commons.Color.accent : root.faint }
                                                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 5; height: 5; radius: 3; color: fingerButton.registered ? Commons.Color.accent : "transparent"; border.width: 1; border.color: fingerButton.registered ? Commons.Color.accent : root.faint }
                                            }
                                        }
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    Repeater {
                                        model: root.fingerNames
                                        Button {
                                            id: fingerRow
                                            required property string modelData
                                            readonly property string finger: root.hand + "-" + modelData
                                            readonly property bool registered: controller.snapshot.fingers.indexOf(finger) >= 0
                                            Layout.fillWidth: true
                                            implicitHeight: Style.space(31)
                                            enabled: !controller.busy
                                            hoverEnabled: true
                                            Accessible.name: strings.t(registered ? "%1, enrolled" : "%1, not enrolled").arg(root.pretty(finger))
                                            onClicked: root.chooseFinger(finger)
                                            background: Rectangle { color: root.selectedFinger === fingerRow.finger || fingerRow.hovered || fingerRow.activeFocus ? Qt.alpha(Commons.Color.accent, .08) : "transparent"; radius: Style.cornerRadius }
                                            contentItem: RowLayout {
                                                spacing: 10
                                                TouchText { text: root.selectedFinger === fingerRow.finger ? (strings.rightToLeft ? "‹" : "›") : " "; color: Commons.Color.accent; Layout.leftMargin: Style.space(8) }
                                                TouchText { text: root.pretty(fingerRow.finger); font.pixelSize: Style.font.bodySmall; Layout.fillWidth: true }
                                                TouchText { text: fingerRow.registered ? strings.t("ENROLLED") : strings.t("EMPTY"); color: fingerRow.registered ? Commons.Color.accent : root.faint; font.pixelSize: Style.font.caption * .9; Layout.rightMargin: Style.space(8) }
                                            }
                                        }
                                    }
                                }
                                Item { Layout.fillHeight: true }
                                RowLayout {
                                    visible: !root.confirmingDelete
                                    Layout.fillWidth: true
                                    TouchButton { text: root.enrolled ? strings.t("Test fingerprint") : strings.t("Enroll fingerprint"); primary: true; enabled: root.ready; onClicked: controller.start(root.enrolled ? "verify" : "enroll", root.selectedFinger) }
                                    TouchButton { text: strings.t("Remove"); danger: true; visible: root.enrolled; enabled: root.ready; onClicked: root.confirmingDelete = true }
                                    Item { Layout.fillWidth: true }
                                }
                                ColumnLayout {
                                    visible: root.confirmingDelete
                                    Layout.fillWidth: true
                                    spacing: Style.space(6)
                                    TouchText { Layout.fillWidth: true; text: strings.t("Remove %1? You’ll need to enroll it again to use it.").arg(root.selectedName); wrapMode: Text.WordWrap; color: Commons.Color.urgent; font.pixelSize: Style.font.caption }
                                    RowLayout {
                                        TouchButton { text: strings.t("Remove this finger"); danger: true; enabled: root.ready; onClicked: { root.confirmingDelete = false; controller.start("delete", root.selectedFinger) } }
                                        TouchButton { text: strings.t("Keep it"); onClicked: root.confirmingDelete = false }
                                    }
                                }
                            }

                            ColumnLayout {
                                visible: root.page === "preferences"
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: Style.space(14)
                                TouchText { text: strings.t("Make it feel like yours"); font.bold: true }
                                TouchText { text: strings.t("These settings apply to scans inside X1 Touch."); color: root.faint; font.pixelSize: Style.font.caption; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                                SettingRow {
                                    Layout.fillWidth: true
                                    title: strings.t("Test timeout"); detail: strings.t("Time to present your finger")
                                    value: strings.formatNumber(controller.preferences.verifyTimeout) + "s"
                                    onMinus: controller.save("verifyTimeout", Math.max(10, controller.preferences.verifyTimeout - 5))
                                    onPlus: controller.save("verifyTimeout", Math.min(60, controller.preferences.verifyTimeout + 5))
                                }
                                SettingRow {
                                    Layout.fillWidth: true
                                    title: strings.t("Enrollment timeout"); detail: strings.t("Time for all enrollment stages")
                                    value: strings.formatNumber(controller.preferences.enrollTimeout) + "s"
                                    onMinus: controller.save("enrollTimeout", Math.max(30, controller.preferences.enrollTimeout - 15))
                                    onPlus: controller.save("enrollTimeout", Math.min(180, controller.preferences.enrollTimeout + 15))
                                }
                                PreferenceToggle { title: strings.t("Scan animation"); detail: strings.t("A moving guide while the reader waits"); checked: controller.preferences.animations; onToggled: controller.save("animations", !checked) }
                                PreferenceToggle { title: strings.t("Helpful hints"); detail: strings.t("Show placement tips beside the reader"); checked: controller.preferences.showHints; onToggled: controller.save("showHints", !checked) }
                                RowLayout {
                                    Layout.fillWidth: true
                                    TouchText { text: strings.t("Start with"); Layout.fillWidth: true; font.pixelSize: Style.font.bodySmall }
                                    TouchButton { text: strings.t("Left hand"); compact: true; selected: controller.preferences.defaultHand === "left"; enabled: !controller.busy && !controller.saving; onClicked: controller.save("defaultHand", "left") }
                                    TouchButton { text: strings.t("Right hand"); compact: true; selected: controller.preferences.defaultHand === "right"; enabled: !controller.busy && !controller.saving; onClicked: controller.save("defaultHand", "right") }
                                }
                                Item { Layout.fillHeight: true }
                                TouchText { text: controller.saving ? strings.t("Saving…") : strings.t("Saved automatically · follows your Omarchy theme"); color: root.faint; font.pixelSize: Style.font.caption }
                            }

                            ColumnLayout {
                                visible: root.page === "system"
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: Style.space(12)
                                TouchText { text: strings.t("The reader, at a glance"); font.bold: true }
                                SystemRow { label: strings.t("Machine"); value: controller.snapshot.model || strings.t("This computer") }
                                SystemRow { label: strings.t("Sensor"); value: controller.snapshot.name || strings.t("Not detected") }
                                SystemRow { label: strings.t("Backend"); value: "fprintd / libfprint" }
                                SystemRow { label: strings.t("Scan method"); value: controller.snapshot.scanType === "swipe" ? strings.t("Swipe") : controller.snapshot.scanType === "press" ? strings.t("Press") : strings.t("Unknown") }
                                SystemRow { label: strings.t("Account"); value: controller.snapshot.user || strings.t("Current user") }
                                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: root.line }
                                TouchText { text: strings.t("AUTHENTICATION"); font.pixelSize: Style.font.caption; color: root.faint; font.letterSpacing: 1 }
                                SystemRow { label: "sudo"; value: root.authLabel("sudo") }
                                SystemRow { label: strings.t("Authorization dialogs"); value: root.authLabel("polkit") }
                                SystemRow { label: strings.t("Lock screen"); value: root.authLabel("lock") }
                                TouchText { Layout.fillWidth: true; text: strings.t("Configuration detected on disk. Actual login behavior is managed by Omarchy."); wrapMode: Text.WordWrap; color: root.faint; font.pixelSize: Style.font.caption }
                                Item { Layout.fillHeight: true }
                                TouchText { Layout.fillWidth: true; text: (controller.snapshot.packages || []).join("\n"); color: root.faint; font.pixelSize: Style.font.caption * .9; wrapMode: Text.WrapAnywhere }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Style.space(76)
                        color: Qt.alpha(controller.result === "error" || controller.snapshot.error ? Commons.Color.urgent : Commons.Color.accent, .045)
                        border.width: 1
                        border.color: controller.result === "error" ? Qt.alpha(Commons.Color.urgent, .45) : root.line
                        radius: Style.cornerRadius
                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: Style.space(14)
                            spacing: Style.space(12)
                            TouchText { text: controller.busy ? "◎" : controller.result === "success" ? "✓" : controller.result === "error" || controller.snapshot.error ? "!" : "◌"; font.pixelSize: Style.space(25); color: controller.result === "error" || controller.snapshot.error ? Commons.Color.urgent : Commons.Color.accent }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: Style.space(6)
                                TouchText {
                                    Layout.fillWidth: true
                                    text: controller.snapshot.error && !controller.busy ? strings.t(controller.snapshot.error, controller.snapshot.error) : controller.phase === "scanning" && controller.messageCode === "scanning" ? strings.t(controller.snapshot.scanType === "swipe" ? "Swipe %1 across the sensor." : "Scan %1 on the sensor.").arg(root.selectedName) : strings.t(controller.message, controller.message)
                                    font.pixelSize: Style.font.bodySmall
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }
                                Rectangle {
                                    visible: controller.busy && controller.phase === "scanning"
                                    Layout.fillWidth: true
                                    implicitHeight: 3
                                    color: root.line
                                    Rectangle {
                                        height: parent.height
                                        width: parent.width * (controller.action === "enroll" && controller.stages > 0 ? Math.min(1, controller.passed / controller.stages) : Math.min(1, controller.elapsed / controller.limit))
                                        color: Commons.Color.accent
                                        Behavior on width { NumberAnimation { duration: controller.preferences.animations ? 180 : 0 } }
                                    }
                                }
                                TouchText {
                                    visible: controller.busy
                                    text: controller.phase === "authorizing" ? strings.t("Approve the system dialog if prompted") : controller.phase === "scanning" ? (controller.action === "enroll" && controller.stages > 0 ? strings.t("%1 / %2 scans · %3s remaining").arg(strings.formatNumber(controller.passed)).arg(strings.formatNumber(controller.stages)).arg(strings.formatNumber(Math.max(0, controller.limit - controller.elapsed))) : strings.t("%1s remaining").arg(strings.formatNumber(Math.max(0, controller.limit - controller.elapsed)))) : strings.t("Finishing…")
                                    color: root.faint; font.pixelSize: Style.font.caption
                                }
                            }
                            TouchButton { text: strings.t("Cancel"); compact: true; visible: controller.busy; enabled: controller.phase !== "cancelling"; onClicked: controller.cancel() }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        TouchText { text: "X1 TOUCH  /  0.3.0"; color: root.faint; font.pixelSize: Style.font.caption * .85; font.letterSpacing: 1 }
                        Item { Layout.fillWidth: true }
                        TouchText { text: strings.t(controller.busy ? "Tab to navigate · Esc to cancel" : "Tab to navigate · Esc to close"); color: root.faint; font.pixelSize: Style.font.caption }
                    }
                }
            }
        }
    }
    function authLabel(key) { return controller.snapshot.auth[key] === "configured" ? strings.t("Configured") : strings.t("Not configured") }

    component SystemRow: RowLayout {
        id: systemRow
        property string label: ""
        property string value: ""
        Layout.fillWidth: true
        spacing: Style.space(16)
        TouchText { text: systemRow.label; color: root.faint; font.pixelSize: Style.font.caption; Layout.preferredWidth: Style.space(153) }
        TouchText { text: systemRow.value; font.pixelSize: Style.font.caption; Layout.fillWidth: true; wrapMode: Text.WordWrap }
    }
    component SettingRow: RowLayout {
        property string title: ""
        property string detail: ""
        property string value: ""
        signal minus()
        signal plus()
        id: row
        Layout.fillWidth: true
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            TouchText { text: row.title; font.pixelSize: Style.font.bodySmall }
            TouchText { text: row.detail; color: root.faint; font.pixelSize: Style.font.caption }
        }
        TouchButton { text: "−"; compact: true; enabled: !controller.busy && !controller.saving; Accessible.name: strings.t("Decrease %1").arg(row.title); onClicked: row.minus() }
        TouchText { text: row.value; Layout.preferredWidth: Style.space(40); horizontalAlignment: Text.AlignHCenter; font.pixelSize: Style.font.bodySmall }
        TouchButton { text: "+"; compact: true; enabled: !controller.busy && !controller.saving; Accessible.name: strings.t("Increase %1").arg(row.title); onClicked: row.plus() }
    }
    component PreferenceToggle: RowLayout {
        id: row
        property string title: ""
        property string detail: ""
        property bool checked: false
        signal toggled()
        Layout.fillWidth: true
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            TouchText { text: row.title; font.pixelSize: Style.font.bodySmall }
            TouchText { text: row.detail; color: root.faint; font.pixelSize: Style.font.caption }
        }
        TouchButton { text: row.checked ? strings.t("On") : strings.t("Off"); selected: row.checked; compact: true; implicitWidth: Style.space(64); enabled: !controller.busy && !controller.saving; Accessible.name: row.title + ": " + text; onClicked: row.toggled() }
    }
}
