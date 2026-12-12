import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.utils
import qs.components

// On battery: BAT + the system's draw. On AC: AC (+ charger rating) and the
// power going into the batteries. Hover for a per-device table.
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

    WrapperMouseArea {
        id: hover
        anchors.centerIn: parent

        hoverEnabled: true
        acceptedButtons: Qt.NoButton

        // the device scan only runs while the table is open
        onEntered: {
            table.show = true;
            PowerState.detailed = true;
        }
        onExited: {
            table.show = false;
            PowerState.detailed = false;
        }

        Item {
            implicitWidth: label.implicitWidth
            implicitHeight: label.implicitHeight

            ColumnLayout {
                id: label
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

            TableTooltip {
                id: table
                tables: PowerState.devices.length > 0 ? [root.powerRows(), root.deviceRows()] : [root.powerRows()]
            }
        }
    }

    function powerRows() {
        const w = x => `${x.toFixed(1)} W`;
        const rapl = PowerState.rapl;
        const system = PowerState.systemWatts;
        const rows = [["Device", "Power", "Source"]];

        rows.push(["Total"]);
        if (PowerState.onAC) {
            if (PowerState.chargerWatts > 0)
                rows.push(["Charger (USB-C PD)", `${Math.round(PowerState.chargerWatts)} W`, "rating"]);
            rows.push(["System draw", system >= 0 ? w(system) : "—", system >= 0 ? "psys" : "not measured on AC"]);
            rows.push(["Into the batteries", w(PowerState.charge), "measured"]);
        } else {
            rows.push(["System draw", w(PowerState.draw), "batteries"]);
            if (PowerState.psysWatts >= 0)
                rows.push(["Platform", w(PowerState.psysWatts), "psys"]);
        }

        if (rapl["package-0"] !== undefined) {
            rows.push(["Components"]);
            rows.push(["CPU package", w(rapl["package-0"]), "RAPL"]);
            if (rapl["core"] !== undefined)
                rows.push(["    cores", w(rapl["core"]), "RAPL"]);
            if (rapl["uncore"] !== undefined)
                rows.push(["    graphics", w(rapl["uncore"]), "RAPL"]);
            if (rapl["dram"] !== undefined)
                rows.push(["Memory", w(rapl["dram"]), "RAPL"]);
            // screen, Wi-Fi, SSD, ... have no meter of their own
            if (system >= 0)
                rows.push(["Rest (screen, Wi-Fi, SSD, …)", w(Math.max(0, system - rapl["package-0"] - (rapl["dram"] ?? 0))), "remainder"]);
        }

        rows.push(["Batteries"]);
        for (const b of PowerState.batteries) {
            // "BAT0: Discharging, 9.8 W"
            const m = b.match(/^([^:]+): (.*), ([\d.]+ W)$/);
            rows.push(m ? [m[1], m[3], m[2].toLowerCase()] : [b, "", ""]);
        }

        return rows;
    }

    function deviceRows() {
        const w = x => `${x.toFixed(1)} W`;
        const rows = [["Device", "Power", "State"]];

        const usb = PowerState.devices.filter(d => d.bus === "USB");
        if (usb.length > 0) {
            // USB reports no real power. Active devices show the most they declared
            // they may draw; suspended ones are held to 2.5 mA (~0.01 W) by the spec.
            rows.push(["USB devices (not measured)"]);
            for (const d of usb)
                rows.push(d.status === "suspended" ? [d.name, "≈ 0 W", "suspended"] : [d.name, `≤ ${w(d.maxWatts)}`, `${d.status}, max`]);
        }

        const pci = PowerState.devices.filter(d => d.bus === "PCI");
        if (pci.length > 0) {
            rows.push(["PCI devices (no power reporting)"]);
            for (const d of pci)
                rows.push([d.name, "—", d.status]);
        }

        return rows;
    }
}
