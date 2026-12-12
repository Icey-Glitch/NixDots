import QtQuick
import QtQuick.Controls
import qs.components
import qs.utils

Loader {
    id: root

    required property string text
    property bool show: false

    active: show && text !== ""
    visible: active

    anchors.fill: parent

    sourceComponent: Component {
        ToolTip {
            id: tooltip

            visible: root.visible
            popupType: Popup.Window

            text: root.text
            delay: 500

            x: root.x + root.width / 2 - width / 2
            y: root.y + root.height + Config.padding

            contentItem: Text {
                text: tooltip.text
                font: tooltip.font
            }

            background: Squircle {
                color: Colors.bgBlur
                strokeWidth: 1
                strokeColor: Colors.border
                useInnerStroke: true
            }
        }
    }
}
