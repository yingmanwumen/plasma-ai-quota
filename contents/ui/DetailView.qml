import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

import "../code/themes.js" as Themes

Item {
    id: detailRoot

    required property var quotaData
    required property bool loading
    required property int heatmapWeeks
    required property string defaultMetric
    required property string colorTheme
    required property bool showAgy3p
    property bool showCloseButton: true
    signal refreshRequested()
    signal closeRequested()

    property string selectedSource: "all"       // "all" | "antigravity" | "codex"
    property string selectedMetric: defaultMetric || "tokens" // "tokens" | "requests"
    property int barDays: 14
    property string hoveredHeatmapText: ""
    property string hoveredBarText: ""

    implicitWidth: 540
    implicitHeight: mainCol.implicitHeight + 32

    readonly property var activeTheme: Themes.getTheme(colorTheme)
    readonly property color bgColor: activeTheme.bg ? activeTheme.bg : Kirigami.Theme.backgroundColor
    readonly property color cardColor: activeTheme.card ? activeTheme.card : Qt.lighter(Kirigami.Theme.backgroundColor, 1.08)
    readonly property color borderColor: activeTheme.border ? activeTheme.border : Qt.alpha(Kirigami.Theme.textColor, 0.16)
    readonly property color textColor: activeTheme.text ? activeTheme.text : Kirigami.Theme.textColor
    readonly property color mutedColor: activeTheme.muted ? activeTheme.muted : Qt.alpha(Kirigami.Theme.textColor, 0.62)
    readonly property color trackColor: activeTheme.track ? activeTheme.track : Qt.alpha(Kirigami.Theme.textColor, 0.12)
    readonly property color accentColor: activeTheme.accent ? activeTheme.accent : Kirigami.Theme.highlightColor
    readonly property color codexAccentColor: activeTheme.codexAccent || "#40916c"

    function formatTokens(val) {
        var n = Number(val) || 0;
        if (n >= 1e9) return (n / 1e9).toFixed(2) + "B";
        if (n >= 1e6) return (n / 1e6).toFixed(1) + "M";
        if (n >= 1e3) return (n / 1e3).toFixed(1) + "K";
        return String(Math.round(n));
    }

    function formatCount(val) {
        var n = Number(val) || 0;
        if (n >= 1e6) return (n / 1e6).toFixed(1) + "M";
        if (n >= 1e3) return (n / 1e3).toFixed(1) + "K";
        return String(Math.round(n));
    }

    function formatReset(epochSec) {
        if (!epochSec) return "--";
        var nowSec = Math.floor(Date.now() / 1000);
        var diff = Math.max(0, Number(epochSec) - nowSec);
        if (diff === 0) return "Soon";
        var d = Math.floor(diff / 86400);
        var h = Math.floor((diff % 86400) / 3600);
        var m = Math.floor((diff % 3600) / 60);
        if (d > 0) return d + "d " + h + "h";
        if (h > 0) return h + "h " + m + "m";
        return m + "m";
    }

    function formatUpdated(epochSec) {
        if (!epochSec) return "Never";
        var d = new Date(Number(epochSec) * 1000);
        var hh = ("0" + d.getHours()).slice(-2);
        var mm = ("0" + d.getMinutes()).slice(-2);
        return hh + ":" + mm;
    }

    function poolColor(pct) {
        if (pct >= 50) return "#34d399";
        if (pct >= 20) return "#fbbf24";
        return "#f87171";
    }

    function allPools() {
        var list = [];
        if (!quotaData) return list;
        var agy = quotaData.antigravity;
        if (agy && agy.pools) {
            for (var i = 0; i < agy.pools.length; i++) {
                var p = agy.pools[i];
                if (!detailRoot.showAgy3p && p.id.indexOf("3p") === 0) continue;
                var shortGroup = p.id.indexOf("gemini") === 0 ? "Antigravity · Gemini" : "Antigravity · 3P";
                list.push({
                    title: shortGroup + " (" + p.label + ")",
                    remainingPct: p.remainingPct,
                    usedPct: p.usedPct,
                    resetsAt: p.resetsAt
                });
            }
        }
        var codex = quotaData.codex;
        if (codex && codex.pools) {
            for (var j = 0; j < codex.pools.length; j++) {
                var cp = codex.pools[j];
                list.push({
                    title: (cp.group || "Codex") + " (" + cp.label + ")",
                    remainingPct: cp.remainingPct,
                    usedPct: cp.usedPct,
                    resetsAt: cp.resetsAt
                });
            }
        }
        return list;
    }

    function dailyMapForSource() {
        if (!quotaData) return ({});
        if (selectedSource === "antigravity") return (quotaData.antigravity && quotaData.antigravity.daily) || ({});
        if (selectedSource === "codex") return (quotaData.codex && quotaData.codex.daily) || ({});
        return quotaData.combinedDaily || ({});
    }

    function metricValue(dayObj) {
        if (!dayObj) return 0;
        return selectedMetric === "requests" ? (Number(dayObj.requests) || 0) : (Number(dayObj.tokens) || 0);
    }

    function dateKey(d) {
        var y = d.getFullYear();
        var m = ("0" + (d.getMonth() + 1)).slice(-2);
        var day = ("0" + d.getDate()).slice(-2);
        return y + "-" + m + "-" + day;
    }

    readonly property var heatmapCells: {
        var map = dailyMapForSource();
        var weeks = Math.max(8, Math.min(26, heatmapWeeks));
        var today = new Date();
        today.setHours(0, 0, 0, 0);
        // Monday=0 .. Sunday=6
        var dow = (today.getDay() + 6) % 7;
        var totalDays = (weeks - 1) * 7 + (dow + 1);
        var start = new Date(today.getTime() - (totalDays - 1) * 86400000);

        var cells = [];
        var maxVal = 0;
        for (var i = 0; i < totalDays; i++) {
            var cur = new Date(start.getTime() + i * 86400000);
            var key = dateKey(cur);
            var entry = map[key];
            var val = metricValue(entry);
            if (val > maxVal) maxVal = val;
            cells.push({
                date: key,
                val: val,
                tokens: entry ? (entry.tokens || 0) : 0,
                requests: entry ? (entry.requests || 0) : 0,
                col: Math.floor(i / 7),
                row: i % 7
            });
        }
        return { cells: cells, maxVal: maxVal, weeks: weeks };
    }

    readonly property var barEntries: {
        var map = dailyMapForSource();
        var today = new Date();
        today.setHours(0, 0, 0, 0);
        var list = [];
        var maxVal = 0;
        for (var i = barDays - 1; i >= 0; i--) {
            var cur = new Date(today.getTime() - i * 86400000);
            var key = dateKey(cur);
            var entry = map[key];
            var val = metricValue(entry);
            if (val > maxVal) maxVal = val;
            list.push({
                date: key,
                shortDate: key.slice(5),
                val: val,
                tokens: entry ? (entry.tokens || 0) : 0,
                requests: entry ? (entry.requests || 0) : 0
            });
        }
        return { items: list, maxVal: maxVal };
    }

    readonly property var summaryTotals: {
        var map = dailyMapForSource();
        var tokens = 0;
        var requests = 0;
        var activeDays = 0;
        var keys = Object.keys(map);
        for (var i = 0; i < keys.length; i++) {
            var e = map[keys[i]];
            if (e) {
                tokens += Number(e.tokens) || 0;
                requests += Number(e.requests) || 0;
                if ((Number(e.tokens) || 0) > 0 || (Number(e.requests) || 0) > 0) activeDays++;
            }
        }
        return { tokens: tokens, requests: requests, activeDays: activeDays };
    }

    function heatColor(val, maxVal) {
        if (val <= 0 || maxVal <= 0) return detailRoot.trackColor;
        var r = val / maxVal;
        if (selectedSource === "codex") {
            if (r < 0.25) return Qt.alpha(detailRoot.codexAccentColor, 0.35);
            if (r < 0.50) return Qt.alpha(detailRoot.codexAccentColor, 0.55);
            if (r < 0.75) return Qt.alpha(detailRoot.codexAccentColor, 0.78);
            return detailRoot.codexAccentColor;
        }
        if (r < 0.25) return Qt.alpha(detailRoot.accentColor, 0.35);
        if (r < 0.50) return Qt.alpha(detailRoot.accentColor, 0.55);
        if (r < 0.75) return Qt.alpha(detailRoot.accentColor, 0.78);
        return detailRoot.accentColor;
    }

    Rectangle {
        anchors.fill: parent
        radius: 14
        color: detailRoot.bgColor
        border.width: 1
        border.color: detailRoot.borderColor
    }

    ColumnLayout {
        id: mainCol
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: 16
        }
        spacing: 12

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            QQC2.Label {
                text: "AI Quota & Local Telemetry"
                color: detailRoot.textColor
                font.pixelSize: 15
                font.weight: Font.DemiBold
                Layout.fillWidth: true
            }

            QQC2.Label {
                text: detailRoot.loading ? "Refreshing..." : ("Updated " + detailRoot.formatUpdated(detailRoot.quotaData ? detailRoot.quotaData.updatedAt : 0))
                color: detailRoot.mutedColor
                font.pixelSize: 11
            }

            QQC2.ToolButton {
                icon.name: "view-refresh"
                enabled: !detailRoot.loading
                onClicked: detailRoot.refreshRequested()
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.text: "Refresh now"
            }

            QQC2.ToolButton {
                visible: detailRoot.showCloseButton
                icon.name: "window-close"
                onClicked: detailRoot.closeRequested()
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.text: "Close (Esc)"
            }
        }

        // Quota Pools Card
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: poolsCol.implicitHeight + 20
            radius: 10
            color: detailRoot.cardColor
            border.width: 1
            border.color: detailRoot.borderColor

            ColumnLayout {
                id: poolsCol
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 10
                }
                spacing: 8

                Repeater {
                    model: detailRoot.allPools()
                    delegate: ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            QQC2.Label {
                                text: modelData.title
                                color: detailRoot.textColor
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                Layout.fillWidth: true
                            }
                            QQC2.Label {
                                text: "Reset " + detailRoot.formatReset(modelData.resetsAt)
                                color: detailRoot.mutedColor
                                font.pixelSize: 11
                            }
                            QQC2.Label {
                                text: modelData.remainingPct.toFixed(1) + "% left"
                                color: detailRoot.poolColor(modelData.remainingPct)
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                Layout.minimumWidth: 68
                                horizontalAlignment: Text.AlignRight
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 6
                            radius: 3
                            color: detailRoot.trackColor

                            Rectangle {
                                width: Math.max(0, Math.min(parent.width, parent.width * (modelData.remainingPct / 100.0)))
                                height: parent.height
                                radius: 3
                                color: detailRoot.poolColor(modelData.remainingPct)
                            }
                        }
                    }
                }
            }
        }

        // Filter & Summary Row
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: [
                    { key: "all", label: "All" },
                    { key: "antigravity", label: "Antigravity" },
                    { key: "codex", label: "Codex" }
                ]
                delegate: QQC2.Button {
                    required property var modelData
                    text: modelData.label
                    checkable: true
                    checked: detailRoot.selectedSource === modelData.key
                    onClicked: detailRoot.selectedSource = modelData.key
                    implicitHeight: 26
                    font.pixelSize: 11
                }
            }

            Item { Layout.fillWidth: true }

            Repeater {
                model: [
                    { key: "tokens", label: "Tokens" },
                    { key: "requests", label: "Requests" }
                ]
                delegate: QQC2.Button {
                    required property var modelData
                    text: modelData.label
                    checkable: true
                    checked: detailRoot.selectedMetric === modelData.key
                    onClicked: detailRoot.selectedMetric = modelData.key
                    implicitHeight: 26
                    font.pixelSize: 11
                }
            }
        }

        // Totals Strip
        RowLayout {
            Layout.fillWidth: true
            spacing: 16

            QQC2.Label {
                text: "Total Tokens: " + detailRoot.formatTokens(detailRoot.summaryTotals.tokens)
                color: detailRoot.textColor
                font.pixelSize: 11
            }
            QQC2.Label {
                text: "Requests / Sessions: " + detailRoot.formatCount(detailRoot.summaryTotals.requests)
                color: detailRoot.textColor
                font.pixelSize: 11
            }
            QQC2.Label {
                text: "Active Days: " + detailRoot.summaryTotals.activeDays
                color: detailRoot.mutedColor
                font.pixelSize: 11
            }
        }

        // Heatmap Card
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: heatCol.implicitHeight + 20
            radius: 10
            color: detailRoot.cardColor
            border.width: 1
            border.color: detailRoot.borderColor

            ColumnLayout {
                id: heatCol
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 10
                }
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    QQC2.Label {
                        text: "Activity Heatmap (" + detailRoot.heatmapCells.weeks + "w)"
                        color: detailRoot.textColor
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        Layout.fillWidth: true
                    }
                    QQC2.Label {
                        text: detailRoot.hoveredHeatmapText !== "" ? detailRoot.hoveredHeatmapText : "Hover cell for details"
                        color: detailRoot.mutedColor
                        font.pixelSize: 11
                    }
                }

                Grid {
                    Layout.alignment: Qt.AlignHCenter
                    flow: Grid.TopToBottom
                    rows: 7
                    columns: detailRoot.heatmapCells.weeks
                    rowSpacing: 3
                    columnSpacing: 3

                    Repeater {
                        model: detailRoot.heatmapCells.cells
                        delegate: Rectangle {
                            required property var modelData
                            width: 14
                            height: 14
                            radius: 3
                            color: detailRoot.heatColor(modelData.val, detailRoot.heatmapCells.maxVal)
                            border.width: cellHover.containsMouse ? 1 : 0
                            border.color: "#ffffff"

                            MouseArea {
                                id: cellHover
                                anchors.fill: parent
                                hoverEnabled: true
                                onEntered: {
                                    detailRoot.hoveredHeatmapText = modelData.date + " · " + detailRoot.formatTokens(modelData.tokens) + " tok · " + modelData.requests + " req";
                                }
                                onExited: {
                                    detailRoot.hoveredHeatmapText = "";
                                }
                            }
                        }
                    }
                }
            }
        }

        // Bar Chart Card (Last 14 Days)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: barCol.implicitHeight + 20
            radius: 10
            color: detailRoot.cardColor
            border.width: 1
            border.color: detailRoot.borderColor

            ColumnLayout {
                id: barCol
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 10
                }
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    QQC2.Label {
                        text: "Daily Usage (Last " + detailRoot.barDays + "d)"
                        color: detailRoot.textColor
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        Layout.fillWidth: true
                    }
                    QQC2.Label {
                        text: detailRoot.hoveredBarText !== "" ? detailRoot.hoveredBarText : ("Peak: " + (detailRoot.selectedMetric === "requests" ? detailRoot.formatCount(detailRoot.barEntries.maxVal) : detailRoot.formatTokens(detailRoot.barEntries.maxVal)))
                        color: detailRoot.mutedColor
                        font.pixelSize: 11
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 96
                    spacing: 4

                    Repeater {
                        model: detailRoot.barEntries.items
                        delegate: Item {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            readonly property real ratio: detailRoot.barEntries.maxVal > 0 ? (modelData.val / detailRoot.barEntries.maxVal) : 0
                            readonly property int barH: modelData.val > 0 ? Math.max(4, Math.round(ratio * (height - 18))) : 2

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: dayLbl.top
                                anchors.bottomMargin: 4
                                width: Math.max(8, parent.width - 6)
                                height: parent.barH
                                radius: 3
                                color: modelData.val > 0 ? (detailRoot.selectedSource === "codex" ? detailRoot.codexAccentColor : detailRoot.accentColor) : detailRoot.trackColor
                                opacity: barHover.containsMouse ? 1.0 : 0.85
                            }

                            QQC2.Label {
                                id: dayLbl
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                text: modelData.shortDate.slice(3)
                                color: detailRoot.mutedColor
                                font.pixelSize: 9
                            }

                            MouseArea {
                                id: barHover
                                anchors.fill: parent
                                hoverEnabled: true
                                onEntered: {
                                    detailRoot.hoveredBarText = modelData.date + " · " + detailRoot.formatTokens(modelData.tokens) + " tok · " + modelData.requests + " req";
                                }
                                onExited: {
                                    detailRoot.hoveredBarText = "";
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
