pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Laptop power from /sys/class/power_supply. The batteries measure real
// power: on battery that is the whole system's draw, on AC it is only the
// charge rate. Nothing measures the system's draw while on AC, and USB-C
// chargers report just the negotiated PD contract, which is shown as the
// charger's rating.
Singleton {
    id: root

    property bool hasBattery: false
    property bool onAC: false
    // watts out of the batteries (on battery) / into them (on AC)
    property real draw: 0
    property real charge: 0
    // negotiated USB-C PD contract in watts, 0 if unknown (barrel charger)
    property real chargerWatts: 0
    // one "NAME: status, X.X W" line per system battery
    property list<string> batteries: []

    Process {
        id: proc
        running: true
        // BAT <name> <status> <watts> | MAINS <online> | USB <online> <watts>
        // Batteries with scope=Device (mice, headsets) don't power the laptop.
        command: ["sh", "-c", `
            for d in /sys/class/power_supply/*; do
                [ "$(cat "$d/scope" 2>/dev/null)" = Device ] && continue
                case "$(cat "$d/type" 2>/dev/null)" in
                Battery)
                    if [ -r "$d/power_now" ]; then
                        uw=$(cat "$d/power_now")
                    else
                        uw=$(( $(cat "$d/current_now" 2>/dev/null || echo 0) * $(cat "$d/voltage_now" 2>/dev/null || echo 0) / 1000000 ))
                    fi
                    echo "BAT $(basename "$d") $(cat "$d/status" | tr ' ' _) $uw" ;;
                Mains)
                    echo "MAINS $(cat "$d/online")" ;;
                USB)
                    echo "USB $(cat "$d/online") $(( $(cat "$d/voltage_max" 2>/dev/null || echo 0) / 1000 * $(cat "$d/current_max" 2>/dev/null || echo 0) / 1000 ))" ;;
                esac
            done`]
        stdout: StdioCollector {
            id: collector
            onStreamFinished: () => {
                let hasBattery = false, onAC = false, draw = 0, charge = 0, chargerWatts = 0;
                const batteries = [];

                for (const line of collector.text.trim().split("\n")) {
                    const f = line.split(" ");
                    if (f[0] === "BAT") {
                        hasBattery = true;
                        const status = f[2].replace(/_/g, " ");
                        const watts = Math.abs(Number(f[3]) || 0) / 1e6;
                        if (status === "Discharging")
                            draw += watts;
                        else if (status === "Charging")
                            charge += watts;
                        batteries.push(`${f[1]}: ${status}, ${watts.toFixed(1)} W`);
                    } else if (f[0] === "MAINS" && f[1] === "1") {
                        onAC = true;
                    } else if (f[0] === "USB" && f[1] === "1") {
                        onAC = true;
                        chargerWatts = Math.max(chargerWatts, (Number(f[2]) || 0) / 1e6);
                    }
                }

                root.hasBattery = hasBattery;
                root.onAC = onAC;
                root.draw = draw;
                root.charge = charge;
                root.chargerWatts = chargerWatts;
                root.batteries = batteries;
            }
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: proc.running = true
    }
}
