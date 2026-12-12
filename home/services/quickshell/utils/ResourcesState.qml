pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property int cpu_percent: 0
    property string cpu_freq: ""
    property int mem_percent: 0
    property string mem_used: ""

    property real _prevActive: 0
    property real _prevTotal: 0

    Process {
        id: statsProc
        running: true
        command: [
            "awk",
            'FILENAME=="/proc/stat"&&$1=="cpu"{print "CPU",$2+$3+$4+$7+$8+$9,$2+$3+$4+$5+$6+$7+$8+$9;nextfile} FILENAME=="/proc/meminfo"&&$1=="MemTotal:"{mt=$2} FILENAME=="/proc/meminfo"&&$1=="MemAvailable:"{ma=$2;print "MEM",mt,ma;nextfile} FILENAME=="/proc/cpuinfo"&&$1=="cpu"&&$2=="MHz"{s+=$4;n++} END{if(n>0)printf "MHZ %.0f\\n",s/n}',
            "/proc/stat",
            "/proc/meminfo",
            "/proc/cpuinfo"
        ]
        stdout: StdioCollector {
            id: collector
            onStreamFinished: () => {
                for (const line of collector.text.trim().split("\n")) {
                    const f = line.split(" ");
                    if (f[0] === "CPU") {
                        const active = Number(f[1]);
                        const total = Number(f[2]);
                        if (root._prevTotal > 0 && total > root._prevTotal)
                            root.cpu_percent = Math.round(((active - root._prevActive) / (total - root._prevTotal)) * 100);
                        root._prevActive = active;
                        root._prevTotal = total;
                    } else if (f[0] === "MEM") {
                        const mt = Number(f[1]);
                        const ma = Number(f[2]);
                        if (mt > 0) {
                            const usedKB = Math.max(0, mt - ma);
                            root.mem_percent = Math.round((usedKB / mt) * 100);
                            const usedBytes = usedKB * 1024;
                            root.mem_used = usedBytes >= 1e9 ? `${(usedBytes / 1e9).toFixed(1)}G` : `${Math.round(usedBytes / 1e6)}M`;
                        }
                    } else if (f[0] === "MHZ") {
                        root.cpu_freq = `${f[1]} MHz`;
                    }
                }
            }
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: statsProc.running = true
    }
}
