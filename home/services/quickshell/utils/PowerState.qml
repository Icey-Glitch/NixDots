pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Laptop power from /sys/class/power_supply and the RAPL energy counters.
//
// The batteries measure real power: on battery that is the whole system's
// draw, on AC only the charge rate. RAPL measures the CPU package (cores and
// integrated graphics inside it), DRAM, and on many Intel laptops `psys`, the
// whole platform as the SoC sees it, which also works on AC. The screen,
// Wi-Fi, SSD etc. have no meter of their own; on battery they are what is
// left after the RAPL domains. USB-C chargers report just the negotiated PD
// contract, shown as the charger's rating.
//
// RAPL counters are root-only unless a udev rule opens them up (see the
// thinkpad host); unreadable domains are simply absent.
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

    // RAPL domain name ("package-0", "core", "uncore", "dram", "psys") -> W
    property var rapl: ({})
    readonly property real cpuWatts: rapl["package-0"] ?? -1
    readonly property real psysWatts: rapl["psys"] ?? -1

    // whole-system draw, if anything measures it: the batteries on battery,
    // psys on AC
    readonly property real systemWatts: !onAC ? draw : psysWatts

    // domain -> { energy (µJ), time (ms) } from the previous sample
    property var _raplLast: ({})

    Process {
        id: proc
        running: true
        // BAT <name> <status> <µW> | MAINS <online> | USB <online> <µW>
        // | RAPL <name> <energy µJ> <range µJ>
        // Batteries with scope=Device (mice, headsets) don't power the laptop.
        command: ["bash", "-c", `
            for d in /sys/class/power_supply/*; do
                [ -e "$d" ] || continue
                read -r scope < "$d/scope" 2>/dev/null || scope=""
                [ "$scope" = Device ] && continue
                read -r type < "$d/type" 2>/dev/null || continue
                case "$type" in
                Battery)
                    if [ -r "$d/power_now" ]; then
                        read -r uw < "$d/power_now" 2>/dev/null || uw=0
                    else
                        read -r cur < "$d/current_now" 2>/dev/null || cur=0
                        read -r volt < "$d/voltage_now" 2>/dev/null || volt=0
                        uw=$(( cur * volt / 1000000 ))
                    fi
                    read -r status < "$d/status" 2>/dev/null || status=""
                    echo "BAT \${d##*/} \${status// /_} $uw" ;;
                Mains)
                    read -r online < "$d/online" 2>/dev/null || online=0
                    echo "MAINS $online" ;;
                USB)
                    read -r online < "$d/online" 2>/dev/null || online=0
                    read -r vmax < "$d/voltage_max" 2>/dev/null || vmax=0
                    read -r cmax < "$d/current_max" 2>/dev/null || cmax=0
                    echo "USB $online $(( vmax / 1000 * cmax / 1000 ))" ;;
                esac
            done
            for d in /sys/class/powercap/intel-rapl:*; do
                read -r e < "$d/energy_uj" 2>/dev/null || continue
                read -r name < "$d/name" 2>/dev/null || continue
                read -r range < "$d/max_energy_range_uj" 2>/dev/null || continue
                echo "RAPL $name $e $range"
            done`]
        stdout: StdioCollector {
            id: collector
            onStreamFinished: () => {
                const now = Date.now();
                let hasBattery = false, onAC = false, draw = 0, charge = 0, chargerWatts = 0;
                const batteries = [];
                const rapl = {}, raplLast = {};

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
                    } else if (f[0] === "RAPL") {
                        const [name, energy, range] = [f[1], Number(f[2]), Number(f[3])];
                        raplLast[name] = { energy, time: now };
                        const prev = root._raplLast[name];
                        if (prev && now > prev.time) {
                            let delta = energy - prev.energy;
                            if (delta < 0)
                                delta += range; // counter wrapped
                            rapl[name] = delta / 1e6 / ((now - prev.time) / 1000);
                        }
                    }
                }

                root.hasBattery = hasBattery;
                root.onAC = onAC;
                root.draw = draw;
                root.charge = charge;
                root.chargerWatts = chargerWatts;
                root.batteries = batteries;
                root.rapl = rapl;
                root._raplLast = raplLast;
            }
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: () => {
            proc.running = true;
            if (root.detailed)
                devicesProc.running = true;
        }
    }

    // USB and PCI devices, scanned only while something shows them (the
    // power tooltip sets `detailed`). Neither bus reports real power: USB
    // devices declare the most they may draw (bMaxPower), PCI devices only
    // whether they're awake.
    property bool detailed: false
    // [{ bus: "USB"|"PCI", name, maxWatts (USB, else -1), status }]
    property var devices: []

    onDetailedChanged: if (detailed)
        devicesProc.running = true

    Process {
        id: devicesProc
        // tab-separated: USB <name> <max mA> <status> | PCI <class> <name> <status>
        command: ["sh", "-c", `
            for d in /sys/bus/usb/devices/*; do
                [ -f "$d/bMaxPower" ] || continue
                [ "$(cat "$d/bDeviceClass")" = 09 ] && continue  # hubs
                name="$(cat "$d/manufacturer" 2>/dev/null) $(cat "$d/product" 2>/dev/null)"
                case "$name" in *[!\\ ]*) ;; *)
                    name=$(lsusb -d "$(cat "$d/idVendor"):$(cat "$d/idProduct")" 2>/dev/null | awk '{ sub(/.*ID [0-9a-f]+:[0-9a-f]+ /, ""); print; exit }') ;;
                esac
                printf 'USB\\t%s\\t%s\\t%s\\n' "$name" "$(cat "$d/bMaxPower" | tr -dc 0-9)" "$(cat "$d/power/runtime_status" 2>/dev/null)"
            done
            lspci -mm | while read -r slot rest; do
                eval "set -- $rest"   # "class" "vendor" "device" ...
                case "$1" in *bridge*) continue ;; esac
                printf 'PCI\\t%s\\t%s\\t%s\\n' "$1" "$3" "$(cat /sys/bus/pci/devices/0000:$slot/power/runtime_status 2>/dev/null)"
            done`]
        stdout: StdioCollector {
            id: devicesCollector
            onStreamFinished: () => {
                const devices = [];
                for (const line of devicesCollector.text.trim().split("\n")) {
                    const f = line.split("\t");
                    if (f[0] === "USB")
                        devices.push({ bus: "USB", name: f[1].trim() || "Unknown USB device", maxWatts: (Number(f[2]) || 0) * 5 / 1000, status: f[3] || "?" });
                    else if (f[0] === "PCI") {
                        // the bracket holds a marketing name for GPUs ("Kaby Lake-R GT2
                        // [UHD Graphics 620]") but a codename elsewhere ("[Typhoon Peak]")
                        const m = f[2].match(/^(.*?)\s*\[([^\]]+)\]\s*$/);
                        let name = m ? (/VGA|Display|3D/.test(f[1]) ? m[2] : m[1]) : f[2];
                        if (name.length > 48)
                            name = name.slice(0, 47) + "…";
                        devices.push({ bus: "PCI", name, maxWatts: -1, status: f[3] || "?" });
                    }
                }
                root.devices = devices;
            }
        }
    }
}
