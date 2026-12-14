import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami

import "../code/themes.js" as Themes

PlasmoidItem {
    id: root

    readonly property bool isHorizontalPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
    readonly property bool isVerticalPanel: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool inPanel: isHorizontalPanel || isVerticalPanel

    preferredRepresentation: inPanel ? compactRepresentation : fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    readonly property int refreshIntervalMs: Math.max(1, Plasmoid.configuration.refreshMinutes) * 60000
    readonly property int barHeight: Math.max(4, Math.min(16, Plasmoid.configuration.barHeight))
    readonly property int cornerRadius: Math.max(0, Math.min(32, Plasmoid.configuration.cornerRadius))
    readonly property real bgOpacity: Math.max(0, Math.min(100, Plasmoid.configuration.bgOpacity)) / 100.0
    readonly property int heatmapWeeks: Math.max(8, Math.min(26, Plasmoid.configuration.heatmapWeeks))
    readonly property string defaultMetric: Plasmoid.configuration.defaultMetric || "tokens"
    readonly property string colorTheme: Plasmoid.configuration.colorTheme || "colorful"
    readonly property bool showAgy3p: Plasmoid.configuration.showAgy3p

    readonly property var activeTheme: Themes.getTheme(colorTheme)
    readonly property color themeBg: activeTheme.bg ? activeTheme.bg : Kirigami.Theme.backgroundColor
    readonly property color themeText: activeTheme.text ? activeTheme.text : Kirigami.Theme.textColor
    readonly property color themeMuted: Qt.alpha(themeText, 0.58)
    readonly property color themeBorder: activeTheme.border ? activeTheme.border : Qt.alpha(themeText, 0.14)
    readonly property color themeTrack: activeTheme.track ? activeTheme.track : Qt.alpha(themeText, 0.13)

    function barStartColor(index) {
        if (activeTheme.bars) return activeTheme.bars[index % activeTheme.bars.length][0];
        if (activeTheme.monochrome) return Qt.alpha(themeText, 0.65);
        return Qt.lighter(Kirigami.Theme.highlightColor, 1.15);
    }

    function barEndColor(index) {
        if (activeTheme.bars) return activeTheme.bars[index % activeTheme.bars.length][1];
        if (activeTheme.monochrome) return Qt.alpha(themeText, 0.92);
        return Kirigami.Theme.highlightColor;
    }

    readonly property string scriptPath: Qt.resolvedUrl("../scripts/collect_ai_quota.py").toString().replace(/^file:\/\//, "")
    property var quotaData: null
    property bool loading: false

    function poolById(providerKey, poolId) {
        if (!quotaData || !quotaData[providerKey] || !quotaData[providerKey].pools) return null;
        var pools = quotaData[providerKey].pools;
        for (var i = 0; i < pools.length; i++) {
            if (pools[i].id === poolId) return pools[i];
        }
        return null;
    }

    function pctStatusColor(pct, fallback) {
        if (pct === null || pct === undefined) return themeMuted;
        if (pct < 20) return "#EF4444";
        if (pct < 40) return "#F59E0B";
        return fallback;
    }

    function loadCached() {
        dataSource.connectSource("python3 \"" + scriptPath + "\" --cached");
    }

    function refreshLive() {
        if (loading) return;
        loading = true;
        dataSource.connectSource("python3 \"" + scriptPath + "\"");
    }

    Component.onCompleted: {
        loadCached();
        refreshLive();
    }

    Timer {
        id: refreshTimer
        interval: root.refreshIntervalMs
        running: root.visible
        repeat: true
        onTriggered: root.refreshLive()
    }

    Plasma5Support.DataSource {
        id: dataSource
        engine: "executable"
        onNewData: function(sourceName, data) {
            var stdout = (data && data.stdout) ? data.stdout.trim() : "";
            if (stdout.length > 0) {
                try {
                    root.quotaData = JSON.parse(stdout);
                } catch (e) {
                }
            }
            if (sourceName.indexOf("--cached") === -1) {
                root.loading = false;
            }
            disconnectSource(sourceName);
        }
    }

    // Floating Detail Window for Desktop Mode (opens on the same screen as the widget)
    Window {
        id: detailDialog
        flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
        color: "transparent"
        width: detailView.implicitWidth
        height: detailView.implicitHeight
        onActiveChanged: {
            if (!active) visible = false;
        }

        DetailView {
            id: detailView
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: detailDialog.visible = false
            quotaData: root.quotaData
            loading: root.loading
            heatmapWeeks: root.heatmapWeeks
            defaultMetric: root.defaultMetric
            colorTheme: root.colorTheme
            barHeight: root.barHeight
            cornerRadius: root.cornerRadius
            showAgy3p: root.showAgy3p
            showCloseButton: true
            onRefreshRequested: root.refreshLive()
            onCloseRequested: detailDialog.visible = false
        }
    }

    // Panel Compact View
    compactRepresentation: MouseArea {
        id: compactRoot
        Layout.minimumWidth: compactRow.implicitWidth + 16
        Layout.preferredWidth: Layout.minimumWidth
        Layout.minimumHeight: Kirigami.Units.gridUnit
        onClicked: root.expanded = !root.expanded

        readonly property var agy5h: root.poolById("antigravity", "gemini-5h")
        readonly property var codex5h: root.poolById("codex", "codex-5h")

        RowLayout {
            id: compactRow
            anchors.centerIn: parent
            spacing: 8

            QQC2.Label {
                text: "AGY " + (compactRoot.agy5h ? Math.round(compactRoot.agy5h.remainingPct) + "%" : "--")
                color: root.pctStatusColor(compactRoot.agy5h ? compactRoot.agy5h.remainingPct : null, root.barEndColor(0))
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }

            QQC2.Label {
                text: "CDX " + (compactRoot.codex5h ? Math.round(compactRoot.codex5h.remainingPct) + "%" : "--")
                color: root.pctStatusColor(compactRoot.codex5h ? compactRoot.codex5h.remainingPct : null, root.barEndColor(1))
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }
        }
    }

    // Default View:
    // - On Panel popup: shows full DetailView
    // - On Desktop: shows compact 5h + Weekly card matching Time Pulse theme style
    fullRepresentation: Item {
        id: fullRoot
        implicitWidth: root.inPanel ? detailLoader.implicitWidth : 352
        implicitHeight: root.inPanel ? detailLoader.implicitHeight : (desktopCol.implicitHeight + 24)
        Layout.minimumWidth: root.inPanel ? 580 : 260
        Layout.minimumHeight: root.inPanel ? 480 : (desktopCol.implicitHeight + 24)
        Layout.maximumHeight: root.inPanel ? -1 : (desktopCol.implicitHeight + 24)
        Layout.preferredWidth: implicitWidth
        Layout.preferredHeight: implicitHeight

        Loader {
            id: detailLoader
            active: root.inPanel
            anchors.fill: parent
            sourceComponent: DetailView {
                quotaData: root.quotaData
                loading: root.loading
                heatmapWeeks: root.heatmapWeeks
                defaultMetric: root.defaultMetric
                colorTheme: root.colorTheme
                barHeight: root.barHeight
                cornerRadius: root.cornerRadius
                showAgy3p: root.showAgy3p
                showCloseButton: false
                onRefreshRequested: root.refreshLive()
            }
        }

        // Desktop Compact Card (auto-sizes to content, no dead whitespace)
        Rectangle {
            id: desktopCard
            visible: !root.inPanel
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
            }
            height: desktopCol.implicitHeight + 24
            radius: root.cornerRadius
            color: Qt.alpha(root.themeBg, root.bgOpacity)
            border.width: root.bgOpacity > 0 ? 1 : 0
            border.color: root.themeBorder

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (detailDialog.visible) {
                        detailDialog.visible = false;
                    } else {
                        if (desktopCard.Window.window && desktopCard.Window.window.screen) {
                            detailDialog.screen = desktopCard.Window.window.screen;
                        }
                        detailDialog.visible = true;
                        detailDialog.requestActivate();
                    }
                }
            }

            ColumnLayout {
                id: desktopCol
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 12
                }
                spacing: 8

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    QQC2.Label {
                        text: "AI Quota"
                        color: root.themeText
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        Layout.fillWidth: true
                    }

                    QQC2.Label {
                        text: root.loading ? "Syncing..." : (detailDialog.visible ? "Close ✕" : "Details ›")
                        color: root.themeMuted
                        font.pixelSize: 11
                    }

                    MouseArea {
                        width: 20
                        height: 20
                        cursorShape: Qt.PointingHandCursor
                        onClicked: function(mouse) {
                            mouse.accepted = true;
                            root.refreshLive();
                        }
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: 14
                            height: 14
                            source: "view-refresh"
                            color: root.themeMuted
                            opacity: root.loading ? 0.4 : 0.9
                        }
                    }
                }

                // Compact rows: 5h & Weekly with Time Pulse style thicker gradient bars
                Repeater {
                    model: {
                        var rows = [
                            { title: "AGY Gemini", colorIdx: 0, p5: root.poolById("antigravity", "gemini-5h"), pw: root.poolById("antigravity", "gemini-weekly") }
                        ];
                        if (root.showAgy3p) {
                            rows.push({ title: "AGY Claude/GPT", colorIdx: 3, p5: root.poolById("antigravity", "3p-5h"), pw: root.poolById("antigravity", "3p-weekly") });
                        }
                        rows.push({ title: "Codex", colorIdx: 1, p5: root.poolById("codex", "codex-5h"), pw: root.poolById("codex", "codex-weekly") });
                        return rows;
                    }
                    delegate: ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Rectangle {
                                width: 6
                                height: 6
                                radius: 3
                                color: root.barEndColor(modelData.colorIdx)
                            }
                            QQC2.Label {
                                text: modelData.title
                                color: root.themeText
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            // 5h progress
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5
                                QQC2.Label {
                                    text: "5h"
                                    color: root.themeMuted
                                    font.pixelSize: 10
                                }
                                Rectangle {
                                    Layout.fillWidth: true
                                    height: root.barHeight
                                    radius: root.barHeight / 2
                                    color: root.themeTrack
                                    clip: true
                                    Rectangle {
                                        readonly property real pct: modelData.p5 ? modelData.p5.remainingPct : 0
                                        width: Math.max(0, Math.min(parent.width, parent.width * (pct / 100.0)))
                                        height: parent.height
                                        radius: parent.radius
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: root.barStartColor(modelData.colorIdx) }
                                            GradientStop { position: 1.0; color: root.barEndColor(modelData.colorIdx) }
                                        }
                                    }
                                }
                                QQC2.Label {
                                    text: modelData.p5 ? Math.round(modelData.p5.remainingPct) + "%" : "--"
                                    color: root.themeText
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    Layout.minimumWidth: 32
                                    horizontalAlignment: Text.AlignRight
                                }
                            }

                            // Weekly progress
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5
                                QQC2.Label {
                                    text: "Wk"
                                    color: root.themeMuted
                                    font.pixelSize: 10
                                }
                                Rectangle {
                                    Layout.fillWidth: true
                                    height: root.barHeight
                                    radius: root.barHeight / 2
                                    color: root.themeTrack
                                    clip: true
                                    Rectangle {
                                        readonly property real pct: modelData.pw ? modelData.pw.remainingPct : 0
                                        width: Math.max(0, Math.min(parent.width, parent.width * (pct / 100.0)))
                                        height: parent.height
                                        radius: parent.radius
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: root.barStartColor(modelData.colorIdx) }
                                            GradientStop { position: 1.0; color: root.barEndColor(modelData.colorIdx) }
                                        }
                                    }
                                }
                                QQC2.Label {
                                    text: modelData.pw ? Math.round(modelData.pw.remainingPct) + "%" : "--"
                                    color: root.themeText
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    Layout.minimumWidth: 32
                                    horizontalAlignment: Text.AlignRight
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
