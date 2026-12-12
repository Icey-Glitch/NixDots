import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.utils

WrapperMouseArea {
    id: root

    Layout.fillHeight: true

    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(QsWindow.window?.screen)
    readonly property int activeWorkspace: monitor?.activeWorkspace?.id ?? 1
    property int shownWorkspaces: 10
    property int baseWorkspace: Math.floor((activeWorkspace - 1) / shownWorkspaces) * shownWorkspaces + 1

    property int scrollAccumulator: 0

    acceptedButtons: Qt.NoButton

    onWheel: event => {
        event.accepted = true;
        let acc = scrollAccumulator - event.angleDelta.x - event.angleDelta.y;
        const sign = Math.sign(acc);
        acc = Math.abs(acc);

        const offset = sign * Math.floor(acc / 120);
        scrollAccumulator = sign * (acc % 120);

        if (offset) {
            const currentWorkspace = root.activeWorkspace;
            const targetWorkspace = currentWorkspace + offset;
            const id = Math.max(baseWorkspace, Math.min(baseWorkspace + shownWorkspaces - 1, targetWorkspace));
            if (id != currentWorkspace)
                Hyprland.dispatch(`hl.dsp.focus({workspace = ${id}})`);
        }
    }

    Row {
        spacing: height / 7

        Repeater {
            id: repeater

            model: root.shownWorkspaces

            Rectangle {
                id: pill

                color: "transparent"
                required property int index
                readonly property int wsId: root.baseWorkspace + index
                readonly property var workspace: Hyprland.workspaces.values.find(w => w.id === wsId) ?? null
                readonly property bool isFocused: workspace?.focused ?? false

                implicitHeight: parent.height
                implicitWidth: isFocused ? parent.height : parent.height * 0.3

                Behavior on implicitWidth {
                    NumberAnimation {
                        duration: 325
                        easing.type: Easing.OutQuint
                    }
                }

                WrapperMouseArea {
                    id: ws

                    anchors {
                        fill: parent
                        margins: pill.isFocused ? parent.height * 0.3 : parent.height * 0.35
                        leftMargin: 0
                        rightMargin: 0

                        Behavior on margins {
                            NumberAnimation {
                                duration: 325
                                easing.type: Easing.OutQuint
                            }
                        }
                    }

                    onPressed: Hyprland.dispatch(`hl.dsp.focus({workspace = ${pill.wsId}})`)

                    Rectangle {
                        id: wsRect
                        radius: height / 2
                        anchors.fill: parent

                        Behavior on color {
                            ColorAnimation {
                                duration: 325
                                easing.type: Easing.OutQuint
                            }
                        }
                        color: pill.workspace ? (Colors.monitorColors[pill.workspace.monitor?.id ?? 0] ?? Colors.foreground) : Colors.bgBar
                    }
                }
            }
        }
    }
}
