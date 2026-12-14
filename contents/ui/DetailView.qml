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
    property string selectedTab: "overview"   // "overview" | "trends" | "models"
    property int barDays: 14
    property string hoveredHeatmapText: ""
    property string hoveredBarText: ""
    property string hoveredHourText: ""

    implicitWidth: 600
    implicitHeight: mainCol.implicitHeight + 36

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

    readonly property var tokenBreakdown: {
        var cacheR = 0;
        var uncachedIn = 0;
        var outTok = 0;
        if (selectedSource !== "codex") {
            cacheR += Number(agyTotals.cacheReadTokens) || 0;
            uncachedIn += Number(agyTotals.inputTokens) || 0;
            outTok += Number(agyTotals.outputTokens) || 0;
        }
        if (selectedSource !== "antigravity") {
            cacheR += Number(codexTotals.cacheReadTokens) || 0;
            uncachedIn += Number(codexTotals.inputTokens) || 0;
            outTok += Number(codexTotals.outputTokens) || 0;
        }
        var sum = cacheR + uncachedIn + outTok;
        return {
            cacheRead: cacheR,
            uncachedIn: uncachedIn,
            output: outTok,
            total: sum,
            cachePct: sum > 0 ? (cacheR / sum) * 100.0 : 0,
            inPct: sum > 0 ? (uncachedIn / sum) * 100.0 : 0,
            outPct: sum > 0 ? (outTok / sum) * 100.0 : 0
        };
    }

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
                    sub: "In " + formatTokens(codexTotals.inputTokens) + " · Out " + formatTokens(codexTotals.outputTokens),
                    colorIdx: 0
                },
                {
                    title: "Today Pulse",
                    value: formatTokens(codexToday.tokens || 0),
                    sub: (codexToday.requests || 0) + " sessions",
                    colorIdx: 2
                },
                {
                    title: "Total Usage",
                    value: formatTokens(codexTotals.tokens),
                    sub: formatCount(codexTotals.sessions) + " sessions",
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
                    title: "Total Usage",
                    value: formatTokens(agyTotals.tokens),
                    sub: formatCount(agyTotals.requests) + " req · " + formatCount(agyTotals.sessions) + " sess",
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
                title: "Today Pulse",
                value: formatTokens(todayTokensAll),
                sub: todayReqAll + " req/sess",
                colorIdx: 2
            },
            {
                title: "Total Usage",
                value: formatTokens(totalTokensAll),
                sub: formatCount(agyTotals.requests) + " req · " + formatCount(codexTotals.sessions) + " sess",
                colorIdx: 3
            }
        ];
    }

    readonly property var topModelsList: {
        if (!quotaData) return [];
        var merged = [];
        var maxTok = 0;
        var sumTok = 0;
        var addFrom = function(srcMap, tag, cIdx) {
            if (!srcMap) return;
            var keys = Object.keys(srcMap);
            for (var i = 0; i < keys.length; i++) {
                var k = keys[i];
                var m = srcMap[k];
                var t = m ? (Number(m.tokens) || 0) : 0;
                if (t > 0) {
                    sumTok += t;
                    if (t > maxTok) maxTok = t;
                    merged.push({ name: k, tag: tag, colorIdx: cIdx, tokens: t, requests: m.requests || 0 });
                }
            }
        };
        if (selectedSource !== "codex" && quotaData.antigravity) addFrom(quotaData.antigravity.models, "Antigravity", 0);
        if (selectedSource !== "antigravity" && quotaData.codex) addFrom(quotaData.codex.models, "Codex", 1);
        merged.sort(function(a, b) { return b.tokens - a.tokens; });
        var top = merged.slice(0, 4);
        for (var j = 0; j < top.length; j++) {
            top[j].ratio = maxTok > 0 ? (top[j].tokens / maxTok) : 0;
            top[j].sharePct = sumTok > 0 ? ((top[j].tokens / sumTok) * 100).toFixed(1) : "0.0";
        }
        return top;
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
        var cum = 0;
        for (var i = barDays - 1; i >= 0; i--) {
            var cur = new Date(today.getTime() - i * 86400000);
            var key = dateKey(cur);
            var entry = map[key];
            var val = metricValue(entry);
            var agyVal = 0;
            var cdxVal = 0;
            if (entry) {
                if (selectedSource === "all") {
                    agyVal = selectedMetric === "requests" ? (Number(entry.agyRequests) || 0) : (Number(entry.agyTokens) || 0);
                    cdxVal = selectedMetric === "requests" ? (Number(entry.codexRequests) || 0) : (Number(entry.codexTokens) || 0);
                } else if (selectedSource === "antigravity") {
                    agyVal = val;
                } else {
                    cdxVal = val;
                }
            }
            cum += val;
            if (val > maxVal) maxVal = val;
            list.push({
                date: key,
                shortDate: key.slice(5),
                val: val,
                agyVal: agyVal,
                cdxVal: cdxVal,
                cumVal: cum,
                tokens: entry ? (entry.tokens || 0) : 0,
                requests: entry ? (entry.requests || 0) : 0
            });
        }
        return { items: list, maxVal: maxVal, maxCum: cum };
    }

    readonly property var hourlyEntries: {
        var agyH = (quotaData && quotaData.antigravity && quotaData.antigravity.hourly) ? quotaData.antigravity.hourly : [];
        var cdxH = (quotaData && quotaData.codex && quotaData.codex.hourly) ? quotaData.codex.hourly : [];
        var list = [];
        var maxVal = 0;
        for (var h = 0; h < 24; h++) {
            var a = agyH[h] || ({ tokens: 0, requests: 0 });
            var c = cdxH[h] || ({ tokens: 0, requests: 0 });
            var tok = (selectedSource !== "codex" ? (Number(a.tokens) || 0) : 0) + (selectedSource !== "antigravity" ? (Number(c.tokens) || 0) : 0);
            var req = (selectedSource !== "codex" ? (Number(a.requests) || 0) : 0) + (selectedSource !== "antigravity" ? (Number(c.requests) || 0) : 0);
            var v = selectedMetric === "requests" ? req : tok;
            if (v > maxVal) maxVal = v;
            list.push({ hour: h, label: ("0" + h).slice(-2), val: v, tokens: tok, requests: req });
        }
        return { items: list, maxVal: maxVal };
    }

    onTokenBreakdownChanged: donutCanvas.requestPaint()
    onBarEntriesChanged: cumCanvas.requestPaint()
    onColorThemeChanged: {
        donutCanvas.requestPaint();
        cumCanvas.requestPaint();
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
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
        spacing: 12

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

        // Quota Pools (compact 2-column grid)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: poolsGrid.implicitHeight + 18
            radius: 12
            color: detailRoot.cardColor
            border.width: 1
            border.color: detailRoot.borderColor

            GridLayout {
                id: poolsGrid
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 9 }
                columns: 2
                columnSpacing: 14
                rowSpacing: 7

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
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                            QQC2.Label {
                                text: detailRoot.formatReset(modelData.resetsAt)
                                color: detailRoot.mutedColor
                                font.pixelSize: 10
                            }
                            QQC2.Label {
                                text: modelData.remainingPct.toFixed(1) + "%"
                                color: detailRoot.textColor
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                Layout.minimumWidth: 42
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

        // Row 1: Source & Metric Filter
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
                    implicitHeight: 28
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
                    implicitHeight: 28
                    font.pixelSize: 11
                }
            }
        }

        // Row 2: Sub-tabs (equal width, never overflows)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: [
                    { key: "overview", label: "Overview" },
                    { key: "trends", label: "Trends & Rhythm" },
                    { key: "models", label: "Cache & Models" }
                ]
                delegate: QQC2.Button {
                    required property var modelData
                    text: modelData.label
                    checkable: true
                    checked: detailRoot.selectedTab === modelData.key
                    onClicked: detailRoot.selectedTab = modelData.key
                    Layout.fillWidth: true
                    implicitHeight: 28
                    font.pixelSize: 11
                }
            }
        }

        // TAB 1: Overview (Heatmap + Daily Stacked Bar Chart)
        ColumnLayout {
            visible: detailRoot.selectedTab === "overview"
            Layout.fillWidth: true
            spacing: 12

            // 1. Activity Heatmap (16w)
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: heatCol.implicitHeight + 24
                radius: 12
                color: detailRoot.cardColor
                border.width: 1
                border.color: detailRoot.borderColor

                ColumnLayout {
                    id: heatCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                    spacing: 8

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
                        rowSpacing: 4
                        columnSpacing: 4

                        Repeater {
                            model: detailRoot.heatmapCells.cells
                            delegate: Rectangle {
                                required property var modelData
                                width: 15
                                height: 15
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

            // 2. Dual-Series Stacked Daily Bar Chart (14d)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 156
                radius: 12
                color: detailRoot.cardColor
                border.width: 1
                border.color: detailRoot.borderColor

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        QQC2.Label {
                            text: "Daily Usage (Last 14d)"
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
                        Layout.fillHeight: true
                        spacing: 5

                        Repeater {
                            model: detailRoot.barEntries.items
                            delegate: Item {
                                id: barDel
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                readonly property int usableH: Math.max(8, height - 18)
                                readonly property int totalH: detailRoot.barEntries.maxVal > 0 && modelData.val > 0 ? Math.max(4, Math.round((modelData.val / detailRoot.barEntries.maxVal) * usableH)) : 0
                                readonly property int cdxH: modelData.val > 0 ? Math.round((modelData.cdxVal / modelData.val) * totalH) : 0
                                readonly property int agyH: Math.max(0, totalH - cdxH)

                                Column {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: dayLbl.top
                                    anchors.bottomMargin: 4
                                    width: Math.max(12, parent.width - 6)
                                    spacing: 0

                                    Rectangle {
                                        visible: barDel.totalH === 0
                                        width: parent.width
                                        height: 2
                                        radius: 1
                                        color: detailRoot.trackColor
                                    }
                                    Rectangle {
                                        visible: barDel.cdxH > 0
                                        width: parent.width
                                        height: barDel.cdxH
                                        radius: 3
                                        color: detailRoot.barEndColor(1)
                                        opacity: barHover.containsMouse ? 1.0 : 0.88
                                    }
                                    Rectangle {
                                        visible: barDel.agyH > 0
                                        width: parent.width
                                        height: barDel.agyH
                                        radius: 3
                                        color: detailRoot.barEndColor(0)
                                        opacity: barHover.containsMouse ? 1.0 : 0.88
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
                                    onEntered: detailRoot.hoveredBarText = modelData.date + " · " + detailRoot.formatTokens(modelData.tokens) + " · " + modelData.requests + " req"
                                    onExited: detailRoot.hoveredBarText = ""
                                }
                            }
                        }
                    }
                }
            }
        }

        // TAB 2: Trends (Cumulative Trend + 24h Rhythm)
        ColumnLayout {
            visible: detailRoot.selectedTab === "trends"
            Layout.fillWidth: true
            spacing: 12

            // 3. 14d Cumulative Growth Area Chart
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 164
                radius: 12
                color: detailRoot.cardColor
                border.width: 1
                border.color: detailRoot.borderColor

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        QQC2.Label {
                            text: "14d Cumulative Trend"
                            color: detailRoot.textColor
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            Layout.fillWidth: true
                        }
                        QQC2.Label {
                            text: "Total: " + (detailRoot.selectedMetric === "requests" ? detailRoot.formatCount(detailRoot.barEntries.maxCum) : detailRoot.formatTokens(detailRoot.barEntries.maxCum))
                            color: detailRoot.barEndColor(0)
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                    }

                    Canvas {
                        id: cumCanvas
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.reset();
                            var items = detailRoot.barEntries.items;
                            var maxC = detailRoot.barEntries.maxCum;
                            if (!items || items.length < 2 || maxC <= 0) return;

                            var pad = 8;
                            var w = width - pad * 2;
                            var h = height - pad * 2;
                            var lineColor = detailRoot.barEndColor(detailRoot.selectedSource === "codex" ? 1 : 0);

                            ctx.beginPath();
                            for (var i = 0; i < items.length; i++) {
                                var x = pad + (i / (items.length - 1)) * w;
                                var y = pad + h - (items[i].cumVal / maxC) * h;
                                if (i === 0) ctx.moveTo(x, y);
                                else ctx.lineTo(x, y);
                            }
                            ctx.lineWidth = 2.5;
                            ctx.strokeStyle = lineColor;
                            ctx.stroke();

                            ctx.lineTo(pad + w, pad + h);
                            ctx.lineTo(pad, pad + h);
                            ctx.closePath();
                            var grad = ctx.createLinearGradient(0, pad, 0, pad + h);
                            grad.addColorStop(0, Qt.alpha(lineColor, 0.35));
                            grad.addColorStop(1, Qt.alpha(lineColor, 0.02));
                            ctx.fillStyle = grad;
                            ctx.fill();
                        }
                    }
                }
            }

            // 4. 24h Activity Rhythm
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 156
                radius: 12
                color: detailRoot.cardColor
                border.width: 1
                border.color: detailRoot.borderColor

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        QQC2.Label {
                            text: "24h Activity Rhythm"
                            color: detailRoot.textColor
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            Layout.fillWidth: true
                        }
                        QQC2.Label {
                            text: detailRoot.hoveredHourText !== "" ? detailRoot.hoveredHourText : "00–23h local time"
                            color: detailRoot.mutedColor
                            font.pixelSize: 11
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 3

                        Repeater {
                            model: detailRoot.hourlyEntries.items
                            delegate: Item {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                readonly property real ratio: detailRoot.hourlyEntries.maxVal > 0 ? (modelData.val / detailRoot.hourlyEntries.maxVal) : 0
                                readonly property int barH: modelData.val > 0 ? Math.max(4, Math.round(ratio * (height - 18))) : 2

                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: hrLbl.top
                                    anchors.bottomMargin: 4
                                    width: Math.max(8, parent.width - 4)
                                    height: parent.barH
                                    radius: 3
                                    color: modelData.val > 0 ? detailRoot.barEndColor(2) : detailRoot.trackColor
                                    opacity: hrHover.containsMouse ? 1.0 : 0.86
                                }

                                QQC2.Label {
                                    id: hrLbl
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    text: (modelData.hour % 3 === 0) ? modelData.label : ""
                                    color: detailRoot.mutedColor
                                    font.pixelSize: 9
                                }

                                MouseArea {
                                    id: hrHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onEntered: detailRoot.hoveredHourText = modelData.label + ":00 · " + detailRoot.formatTokens(modelData.tokens) + " · " + modelData.requests + " req"
                                    onExited: detailRoot.hoveredHourText = ""
                                }
                            }
                        }
                    }
                }
            }
        }

        // TAB 3: Cache & Models (Token Composition Donut + Top Models Share)
        ColumnLayout {
            visible: detailRoot.selectedTab === "models"
            Layout.fillWidth: true
            spacing: 12

            // 5. Token Composition Donut Chart
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 158
                radius: 12
                color: detailRoot.cardColor
                border.width: 1
                border.color: detailRoot.borderColor

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    QQC2.Label {
                        text: "Token Composition"
                        color: detailRoot.textColor
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 20

                        Item {
                            width: 106
                            height: 106
                            Canvas {
                                id: donutCanvas
                                anchors.fill: parent
                                onPaint: {
                                    var ctx = getContext("2d");
                                    ctx.reset();
                                    var cx = width / 2;
                                    var cy = height / 2;
                                    var r = 40;
                                    var lw = 14;
                                    var tb = detailRoot.tokenBreakdown;
                                    var segs = [
                                        { val: tb.cacheRead, color: detailRoot.barEndColor(1) },
                                        { val: tb.uncachedIn, color: detailRoot.barEndColor(0) },
                                        { val: tb.output, color: detailRoot.barEndColor(2) }
                                    ];
                                    ctx.lineWidth = lw;
                                    ctx.lineCap = "butt";
                                    ctx.beginPath();
                                    ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                    ctx.strokeStyle = detailRoot.trackColor;
                                    ctx.stroke();

                                    if (tb.total > 0) {
                                        var ang = -Math.PI / 2;
                                        for (var i = 0; i < segs.length; i++) {
                                            if (segs[i].val <= 0) continue;
                                            var sweep = (segs[i].val / tb.total) * Math.PI * 2;
                                            ctx.beginPath();
                                            ctx.arc(cx, cy, r, ang, ang + sweep);
                                            ctx.strokeStyle = segs[i].color;
                                            ctx.stroke();
                                            ang += sweep;
                                        }
                                    }
                                }
                            }
                            Column {
                                anchors.centerIn: parent
                                QQC2.Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: detailRoot.tokenBreakdown.cachePct.toFixed(1) + "%"
                                    color: detailRoot.textColor
                                    font.pixelSize: 15
                                    font.weight: Font.Bold
                                }
                                QQC2.Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "Cache"
                                    color: detailRoot.mutedColor
                                    font.pixelSize: 10
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Repeater {
                                model: [
                                    { label: "Cache Read", val: detailRoot.tokenBreakdown.cacheRead, pct: detailRoot.tokenBreakdown.cachePct, cIdx: 1 },
                                    { label: "Uncached Input", val: detailRoot.tokenBreakdown.uncachedIn, pct: detailRoot.tokenBreakdown.inPct, cIdx: 0 },
                                    { label: "Output", val: detailRoot.tokenBreakdown.output, pct: detailRoot.tokenBreakdown.outPct, cIdx: 2 }
                                ]
                                delegate: RowLayout {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Rectangle { width: 8; height: 8; radius: 4; color: detailRoot.barEndColor(modelData.cIdx) }
                                    QQC2.Label { text: modelData.label; color: detailRoot.textColor; font.pixelSize: 11; Layout.fillWidth: true }
                                    QQC2.Label { text: detailRoot.formatTokens(modelData.val); color: detailRoot.textColor; font.pixelSize: 11; font.weight: Font.DemiBold }
                                    QQC2.Label { text: "(" + modelData.pct.toFixed(1) + "%)"; color: detailRoot.mutedColor; font.pixelSize: 11; Layout.minimumWidth: 52; horizontalAlignment: Text.AlignRight }
                                }
                            }
                        }
                    }
                }
            }

            // 6. Top Models Horizontal Bar Chart
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: modCol.implicitHeight + 24
                radius: 12
                color: detailRoot.cardColor
                border.width: 1
                border.color: detailRoot.borderColor

                ColumnLayout {
                    id: modCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                    spacing: 8

                    QQC2.Label {
                        text: "Top Models Share"
                        color: detailRoot.textColor
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    Repeater {
                        model: detailRoot.topModelsList
                        delegate: ColumnLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 3

                            RowLayout {
                                Layout.fillWidth: true
                                QQC2.Label {
                                    text: "[" + modelData.tag + "] " + modelData.name
                                    color: detailRoot.textColor
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                QQC2.Label {
                                    text: modelData.sharePct + "% · " + detailRoot.formatTokens(modelData.tokens) + " · " + detailRoot.formatCount(modelData.requests) + " req"
                                    color: detailRoot.mutedColor
                                    font.pixelSize: 10
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 6
                                radius: 3
                                color: detailRoot.trackColor
                                Rectangle {
                                    width: Math.max(4, parent.width * modelData.ratio)
                                    height: parent.height
                                    radius: 3
                                    color: detailRoot.barEndColor(modelData.colorIdx)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Unified Bottom KPI Strip (identical 4 fields across All / Antigravity / Codex)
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
    }
}
