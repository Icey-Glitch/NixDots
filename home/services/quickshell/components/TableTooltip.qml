import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.components
import qs.utils

// Like TextTooltip, but shows `tables` side by side, each a list of rows:
//   ["Section title"]               a heading across all columns
//   ["Device", "Power", "State"]    a row; a table's first row is its header
// Every non-heading row needs `columns` cells.
Loader {
    id: root

    property var tables: []
    property int columns: 3
    property bool show: false

    // flatten one table's rows into grid cells: { text, span, kind }
    function cells(rows) {
        const out = [];
        rows.forEach((row, i) => {
            if (row.length === 1) {
                out.push({ text: row[0], span: root.columns, kind: "section" });
            } else {
                row.forEach((cell, c) => out.push({ text: cell, span: 1, kind: i === 0 ? "header" : c === 0 ? "name" : c === 1 ? "value" : "note" }));
            }
        });
        return out;
    }

    active: show && tables.length > 0
    visible: active

    anchors.fill: parent

    sourceComponent: Component {
        ToolTip {
            id: tooltip

            visible: root.visible
            popupType: Popup.Window
            delay: 500

            x: root.x + root.width / 2 - width / 2
            y: root.y + root.height + Config.padding

            contentItem: RowLayout {
                spacing: Config.spacing * 4

                Repeater {
                    model: root.tables

                    GridLayout {
                        id: grid
                        required property var modelData

                        Layout.alignment: Qt.AlignTop
                        columns: root.columns
                        columnSpacing: Config.spacing * 2
                        rowSpacing: 1

                        Repeater {
                            model: root.cells(grid.modelData)

                            Text {
                                required property var modelData

                                Layout.columnSpan: modelData.span
                                Layout.fillWidth: modelData.kind === "section"
                                Layout.topMargin: modelData.kind === "section" ? Config.padding * 2 : 0
                                horizontalAlignment: modelData.kind === "value" ? Text.AlignRight : Text.AlignLeft

                                text: modelData.text
                                font.bold: modelData.kind === "section" || modelData.kind === "header"
                                color: modelData.kind === "note" || modelData.kind === "header" ? Colors.overlay : Colors.foreground
                            }
                        }
                    }
                }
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
