import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

import "../code/themes.js" as Themes

KCM.SimpleKCM {
    property alias cfg_refreshMinutes: refreshSpin.value
    property alias cfg_barHeight: barHeightSpin.value
    property alias cfg_cornerRadius: radiusSpin.value
    property alias cfg_bgOpacity: opacitySpin.value
    property alias cfg_heatmapWeeks: weeksSpin.value
    property string cfg_defaultMetric: "tokens"
    property string cfg_colorTheme: "colorful"
    property alias cfg_showAgy3p: showAgy3pCheck.checked

    readonly property var themeModel: {
        var keys = Themes.themeKeys();
        var items = [];
        for (var i = 0; i < keys.length; i++) {
            items.push({ key: keys[i], label: Themes.getTheme(keys[i]).label });
        }
        return items;
    }

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: themeCombo
            Kirigami.FormData.label: "Color theme:"
            model: themeModel
            textRole: "label"
            valueRole: "key"
            currentIndex: {
                for (var i = 0; i < themeModel.length; i++) {
                    if (themeModel[i].key === cfg_colorTheme) return i;
                }
                return 0;
            }
            onActivated: cfg_colorTheme = currentValue
        }

        QQC2.CheckBox {
            id: showAgy3pCheck
            Kirigami.FormData.label: "Antigravity pools:"
            text: "Show Claude / GPT (3P) pool"
        }

        QQC2.SpinBox {
            id: refreshSpin
            Kirigami.FormData.label: "Refresh interval (minutes):"
            from: 1
            to: 60
        }

        QQC2.SpinBox {
            id: weeksSpin
            Kirigami.FormData.label: "Heatmap weeks:"
            from: 8
            to: 26
        }

        QQC2.ComboBox {
            id: metricCombo
            Kirigami.FormData.label: "Default chart metric:"
            model: ["tokens", "requests"]
            currentIndex: cfg_defaultMetric === "requests" ? 1 : 0
            onActivated: cfg_defaultMetric = currentText
        }

        QQC2.SpinBox {
            id: barHeightSpin
            Kirigami.FormData.label: "Bar thickness (px):"
            from: 4
            to: 16
        }

        QQC2.SpinBox {
            id: radiusSpin
            Kirigami.FormData.label: "Card corner radius (px):"
            from: 0
            to: 32
        }

        QQC2.SpinBox {
            id: opacitySpin
            Kirigami.FormData.label: "Background opacity (%):"
            from: 0
            to: 100
        }
    }
}
