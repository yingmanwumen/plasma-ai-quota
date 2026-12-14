import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    property alias cfg_refreshMinutes: refreshSpin.value
    property alias cfg_cornerRadius: radiusSpin.value
    property alias cfg_bgOpacity: opacitySpin.value
    property alias cfg_heatmapWeeks: weeksSpin.value
    property string cfg_defaultMetric: "tokens"

    Kirigami.FormLayout {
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
