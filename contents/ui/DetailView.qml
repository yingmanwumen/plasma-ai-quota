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
    required property int barHeight
    required property int cornerRadius
    required property bool showAgy3p
    property bool showCloseButton: true
    signal refreshRequested()
    signal closeRequested()

    property string selectedSource: "all"       // "all" | "antigravity" | "codex"
    property string selectedMetric: defaultMetric || "tokens" // "tokens" | "requests"
    property int barDays: 14
    property string hoveredHeatmapText: ""
    property string hoveredBarText: ""

    implicitWidth: 580
    implicitHeight: mainCol.implicitHeight + 32

    readonly property var activeTheme: Themes.getTheme(colorTheme)
    readonly property color bgColor: activeTheme.bg ? activeTheme.bg : Kirigami.Theme.backgroundColor
    readonly property color textColor: activeTheme.text ? activeTheme.text : Kirigami.Theme.textColor
    readonly property color mutedColor: Qt.alpha(textColor, 0.60)
    readonly property color borderColor: activeTheme.border ? activeTheme.border : Qt.alpha(textColor, 0.14)
    readonly property color cardColor: Qt.alpha(textColor, 0.045)
    readonly property color trackColor: activeTheme.track ? activeTheme.track : Qt.alpha(textColor, 0.13)

    function barStartColor(index) {
        if (activeTheme.bars) return activeTheme.bars[index % activeTheme.bars.length][0];
        if (activeTheme.monochrome) return Qt.alpha(textColor, 0.65);
        return Qt.lighter(Kirigami.Theme.highlightColor, 1.15);
    }

    function barEndColor(index) {
        if (activeTheme.bars) return activeTheme.bars[index % activeTheme.bars.length][1];
        if (activeTheme.monochrome) return Qt.alpha(textColor, 0.92);
        return Kirigami.Theme.highlightColor;
    }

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

    function formatDuration(ms) {
        var v = Number(ms) || 0;
        if (v <= 0) return "--";
        if (v >= 1000) return (v / 1000).toFixed(1) + "s";
        return Math.round(v) + "ms";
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
        return ("0" + d.getHours()).slice(-2) + ":" + ("0" + d.getMinutes()).slice(-2);
    }

    function allPools() {
        var list = [];
        if (!quotaData) return list;
        var agy = quotaData.antigravity;
        if (agy && agy.pools) {
            for (var i = 0; i < agy.pools.length; i++) {
                var p = agy.pools[i];
                if (!detailRoot.showAgy3p && p.id.indexOf("3p") === 0) continue;
                var isGem = p.id.indexOf("gemini") === 0;
                list.push({
                    title: (isGem ? "Antigravity · Gemini" : "Antigravity · 3P") + " (" + p.label + ")",
                    colorIdx: isGem ? 0 : 3,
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
                    colorIdx: 1,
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
        return d.getFullYear() + "-" + ("0" + (d.getMonth() + 1)).slice(-2) + "-" + ("0" + d.getDate()).slice(-2);
    }

    readonly property var agyTotals: (quotaData && quotaData.antigravity && quotaData.antigravity.totals) ? quotaData.antigravity.totals : ({})
    readonly property var agyToday: (quotaData && quotaData.antigravity && quotaData.antigravity.today) ? quotaData.antigravity.today : ({})
    readonly property var codexTotals: (quotaData && quotaData.codex && quotaData.codex.totals) ? quotaData.codex.totals : ({})

    readonly property var kpiCards: {
        var todayKey = dateKey(new Date());
        var codexToday = (quotaData && quotaData.codex && quotaData.codex.daily && quotaData.codex.daily[todayKey]) ? quotaData.codex.daily[todayKey] : ({});
        if (selectedSource === "codex") {
            return [
                {
                    title: "Cache Hit",
                    value: (codexTotals.cacheRate !== undefined ? codexTotals.cacheRate + "%" : "--"),
                    sub: "Uncached In " + formatTokens(codexTotals.inputTokens),
                    colorIdx: 1
                },
                {
                    title: "Cache Read",
                    value: formatTokens(codexTotals.cacheReadTokens),
                    sub: "Out " + formatTokens(codexTotals.outputTokens) + " · Reas " + formatTokens(codexTotals.reasoningTokens),
                    colorIdx: 0
                },
                {
                    title: "Codex Sessions",
                    value: formatCount(codexTotals.sessions),
                    sub: "Plan: " + ((quotaData && quotaData.codex && quotaData.codex.planType) ? quotaData.codex.planType.toUpperCase() : "--"),
                    colorIdx: 2
                },
                {
                    title: "Today Tokens",
                    value: formatTokens(codexToday.tokens || 0),
                    sub: (codexToday.requests || 0) + " sessions today",
                    colorIdx: 3
                }
            ];
        }
        if (selectedSource === "antigravity") {
            return [
                {
                    title: "Cache Hit",
                    value: (agyTotals.cacheRate !== undefined ? agyTotals.cacheRate + "%" : "--"),
                    sub: "Saved " + (agyTotals.cacheSavings !== undefined ? agyTotals.cacheSavings + "%" : "--"),
                    colorIdx: 1
                },
                {
                    title: "Cache Read",
                    value: formatTokens(agyTotals.cacheReadTokens),
                    sub: "In " + formatTokens(agyTotals.inputTokens) + " · Out " + formatTokens(agyTotals.outputTokens),
                    colorIdx: 0
                },
                {
                    title: "Today Pulse",
                    value: formatTokens(agyToday.tokens),
                    sub: (agyToday.requests || 0) + " req · " + (agyToday.tools || 0) + " tools",
                    colorIdx: 2
                },
                {
                    title: "Speed & TTFT",
                    value: (agyTotals.avgTokPerSec || "--") + " t/s",
                    sub: "TTFT " + formatDuration(agyTotals.avgTtftMs) + " · p50 " + formatDuration(agyTotals.medianDurationMs),
                    colorIdx: 3
                }
            ];
        }
        var totalTokensAll = (Number(agyTotals.tokens) || 0) + (Number(codexTotals.tokens) || 0);
        var totalCacheRead = (Number(agyTotals.cacheReadTokens) || 0) + (Number(codexTotals.cacheReadTokens) || 0);
        var totalUncachedIn = (Number(agyTotals.inputTokens) || 0) + (Number(codexTotals.inputTokens) || 0);
        var totalOut = (Number(agyTotals.outputTokens) || 0) + (Number(codexTotals.outputTokens) || 0);
        var denom = totalCacheRead + totalUncachedIn;
        var combinedCacheHit = denom > 0 ? ((totalCacheRead / denom) * 100).toFixed(1) + "%" : "--";
        var todayTokensAll = (Number(agyToday.tokens) || 0) + (Number(codexToday.tokens) || 0);
        var todayReqAll = (Number(agyToday.requests) || 0) + (Number(codexToday.requests) || 0);
        return [
            {
                title: "Cache Hit",
                value: combinedCacheHit,
                sub: "AGY " + (agyTotals.cacheRate || 0) + "% · Codex " + (codexTotals.cacheRate || 0) + "%",
                colorIdx: 1
            },
            {
                title: "Cache Read",
                value: formatTokens(totalCacheRead),
                sub: "In " + formatTokens(totalUncachedIn) + " · Out " + formatTokens(totalOut),
                colorIdx: 0
            },
            {
                title: "Today Combined",
                value: formatTokens(todayTokensAll),
                sub: todayReqAll + " req/sess today",
                colorIdx: 2
            },
            {
                title: "Total Footprint",
                value: formatTokens(totalTokensAll),
                sub: formatCount(agyTotals.requests) + " req · " + formatCount(codexTotals.sessions) + " sess",
                colorIdx: 3
            }
        ];
    }

    readonly property var topModelsList: {
        if (!quotaData) return [];
        var merged = [];
        var addFrom = function(srcMap, tag, cIdx) {
            if (!srcMap) return;
            var keys = Object.keys(srcMap);
            for (var i = 0; i < keys.length; i++) {
                var k = keys[i];
                var m = srcMap[k];
                if (m && (m.tokens || 0) > 0) {
                    merged.push({ name: k, tag: tag, colorIdx: cIdx, tokens: m.tokens || 0, requests: m.requests || 0 });
                }
            }
        };
        if (selectedSource !== "codex" && quotaData.antigravity) addFrom(quotaData.antigravity.models, "Antigravity", 0);
        if (selectedSource !== "antigravity" && quotaData.codex) addFrom(quotaData.codex.models, "Codex", 1);
        merged.sort(function(a, b) { return b.tokens - a.tokens; });
        return merged.slice(0, 4);
    }

    readonly property var heatmapCells: {
        var map = dailyMapForSource();
        var weeks = Math.max(8, Math.min(26, heatmapWeeks));
        var today = new Date();
        today.setHours(0, 0, 0, 0);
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
                requests: entry ? (entry.requests || 0) : 0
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

    function heatColor(val, maxVal) {
        if (val <= 0 || maxVal <= 0) return detailRoot.trackColor;
        var base = detailRoot.barEndColor(selectedSource === "codex" ? 1 : 0);
        var r = val / maxVal;
        if (r < 0.25) return Qt.alpha(base, 0.30);
        if (r < 0.50) return Qt.alpha(base, 0.55);
        if (r < 0.75) return Qt.alpha(base, 0.78);
        return base;
    }

    Rectangle {
        anchors.fill: parent
        radius: detailRoot.cornerRadius
        color: Qt.alpha(detailRoot.bgColor, 0.96)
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
        spacing: 10

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            QQC2.Label {
                text: "AI Quota & Telemetry"
                color: detailRoot.textColor
                font.pixelSize: 15
                font.weight: Font.DemiBold
                Layout.fillWidth: true
            }

            QQC2.Label {
                text: detailRoot.loading ? "Syncing..." : ("Updated " + detailRoot.formatUpdated(detailRoot.quotaData ? detailRoot.quotaData.updatedAt : 0))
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
            radius: 12
            color: detailRoot.cardColor
            border.width: 1
            border.color: detailRoot.borderColor

            ColumnLayout {
                id: poolsCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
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
                                text: modelData.remainingPct.toFixed(1) + "%"
                                color: detailRoot.textColor
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                Layout.minimumWidth: 48
                                horizontalAlignment: Text.AlignRight
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: detailRoot.barHeight
                            radius: detailRoot.barHeight / 2
                            color: detailRoot.trackColor
                            clip: true

                            Rectangle {
                                width: Math.max(0, Math.min(parent.width, parent.width * (modelData.remainingPct / 100.0)))
                                height: parent.height
                                radius: parent.radius
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: detailRoot.barStartColor(modelData.colorIdx) }
                                    GradientStop { position: 1.0; color: detailRoot.barEndColor(modelData.colorIdx) }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Source & Metric Filter Row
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

        // Heatmap Card
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: heatCol.implicitHeight + 18
            radius: 12
            color: detailRoot.cardColor
            border.width: 1
            border.color: detailRoot.borderColor

            ColumnLayout {
                id: heatCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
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
                            border.color: detailRoot.textColor

                            MouseArea {
                                id: cellHover
                                anchors.fill: parent
                                hoverEnabled: true
                                onEntered: detailRoot.hoveredHeatmapText = modelData.date + " · " + detailRoot.formatTokens(modelData.tokens) + " tok · " + modelData.requests + " req"
                                onExited: detailRoot.hoveredHeatmapText = ""
                            }
                        }
                    }
                }
            }
        }

        // Bar Chart Card (Last 14 Days)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: barCol.implicitHeight + 18
            radius: 12
            color: detailRoot.cardColor
            border.width: 1
            border.color: detailRoot.borderColor

            ColumnLayout {
                id: barCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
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
                    Layout.preferredHeight: 84
                    spacing: 4

                    Repeater {
                        model: detailRoot.barEntries.items
                        delegate: Item {
                            id: barDelegate
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            readonly property real ratio: detailRoot.barEntries.maxVal > 0 ? (modelData.val / detailRoot.barEntries.maxVal) : 0
                            readonly property int barH: modelData.val > 0 ? Math.max(4, Math.round(ratio * (height - 16))) : 2
                            readonly property int cIdx: detailRoot.selectedSource === "codex" ? 1 : 0

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: dayLbl.top
                                anchors.bottomMargin: 4
                                width: Math.max(10, parent.width - 6)
                                height: barDelegate.barH
                                radius: 3
                                opacity: barHover.containsMouse ? 1.0 : 0.88
                                color: modelData.val > 0 ? detailRoot.barEndColor(barDelegate.cIdx) : detailRoot.trackColor
                                gradient: modelData.val > 0 ? barGrad : null
                                Gradient {
                                    id: barGrad
                                    orientation: Gradient.Vertical
                                    GradientStop { position: 0.0; color: detailRoot.barStartColor(barDelegate.cIdx) }
                                    GradientStop { position: 1.0; color: detailRoot.barEndColor(barDelegate.cIdx) }
                                }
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
                                onEntered: detailRoot.hoveredBarText = modelData.date + " · " + detailRoot.formatTokens(modelData.tokens) + " tok · " + modelData.requests + " req"
                                onExited: detailRoot.hoveredBarText = ""
                            }
                        }
                    }
                }
            }
        }

        // Tool-specific Cache & Performance KPI Grid (placed below charts)
        GridLayout {
            Layout.fillWidth: true
            columns: 4
            columnSpacing: 8
            rowSpacing: 8

            Repeater {
                model: detailRoot.kpiCards
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: kpiCol.implicitHeight + 14
                    radius: 10
                    color: detailRoot.cardColor
                    border.width: 1
                    border.color: detailRoot.borderColor

                    ColumnLayout {
                        id: kpiCol
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                        spacing: 2
                        QQC2.Label {
                            text: modelData.title
                            color: detailRoot.mutedColor
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        QQC2.Label {
                            text: modelData.value
                            color: detailRoot.barEndColor(modelData.colorIdx)
                            font.pixelSize: 14
                            font.weight: Font.Bold
                        }
                        QQC2.Label {
                            text: modelData.sub
                            color: detailRoot.mutedColor
                            font.pixelSize: 9
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }
            }
        }

        // Top Models Strip
        Rectangle {
            Layout.fillWidth: true
            visible: detailRoot.topModelsList.length > 0
            implicitHeight: modCol.implicitHeight + 16
            radius: 12
            color: detailRoot.cardColor
            border.width: 1
            border.color: detailRoot.borderColor

            ColumnLayout {
                id: modCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                spacing: 4

                QQC2.Label {
                    text: "Top Models"
                    color: detailRoot.textColor
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }

                Repeater {
                    model: detailRoot.topModelsList
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 6
                        Rectangle {
                            width: 6
                            height: 6
                            radius: 3
                            color: detailRoot.barEndColor(modelData.colorIdx)
                        }
                        QQC2.Label {
                            text: "[" + modelData.tag + "] " + modelData.name
                            color: detailRoot.textColor
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        QQC2.Label {
                            text: detailRoot.formatTokens(modelData.tokens) + " · " + detailRoot.formatCount(modelData.requests) + " req"
                            color: detailRoot.mutedColor
                            font.pixelSize: 10
                        }
                    }
                }
            }
        }
    }
}
