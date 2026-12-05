import QtQuick
import QtQuick.Layouts
import qs.utils
import qs.components

// On battery: BAT + the system's draw. On AC: AC (+ charger rating) and the
// power going into the batteries.
Item {
    id: root

    visible: PowerState.hasBattery

    Layout.fillHeight: true
    implicitWidth: virtualColumn.width

    readonly property int valueSize: 7
    readonly property int textSize: 5

    // Prevents this component making the bar's elements shift around
    ColumnLayout {
        id: virtualColumn
        opacity: 0
        anchors.centerIn: parent
        spacing: 0

        Text {
            font.pointSize: root.textSize
            text: "AC 100W"
        }
        Text {
            font.pointSize: root.valueSize
            text: "+88.8W"
        }
    }

    HoverTooltip {
        anchors.centerIn: parent

        text: {
            const lines = [];
            if (PowerState.onAC) {
                if (PowerState.chargerWatts > 0)
                    lines.push(`Charger: ${Math.round(PowerState.chargerWatts)} W USB-C PD`);
                lines.push(`Charging the batteries at ${PowerState.charge.toFixed(1)} W`);
                lines.push("System draw isn't measured while on AC");
            } else {
                lines.push(`Drawing ${PowerState.draw.toFixed(1)} W from the batteries`);
            }
            return lines.concat(PowerState.batteries).join("\n");
        }

        ColumnLayout {
            spacing: 0

            Text {
                color: Colors.overlay
                font.pointSize: root.textSize
                text: !PowerState.onAC ? "BAT" : PowerState.chargerWatts > 0 ? `AC ${Math.round(PowerState.chargerWatts)}W` : "AC"
                Layout.alignment: Qt.AlignCenter
            }
            Text {
                color: Colors.foreground
                font.pointSize: root.valueSize
                text: PowerState.onAC ? `+${PowerState.charge.toFixed(1)}W` : `${PowerState.draw.toFixed(1)}W`
                Layout.alignment: Qt.AlignCenter
            }
        }
    }
}
