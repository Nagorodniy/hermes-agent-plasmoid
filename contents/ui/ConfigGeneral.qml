import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

Kirigami.FormLayout {
    property alias cfg_interval: intervalSpin.value
    property alias cfg_showSessions: showSessionsCheck.checked
    property alias cfg_sessionsCount: sessionsSpin.value
    property alias cfg_hermesHome: hermesHomeField.text

    PlasmaComponents3.SpinBox {
        id: intervalSpin
        Kirigami.FormData.label: i18n("Refresh:")
        from: 5
        to: 300
        stepSize: 5
        textFromValue: function (value) {
            return i18n("%1 s", value);
        }
    }

    PlasmaComponents3.CheckBox {
        id: showSessionsCheck
        Kirigami.FormData.label: i18n("Recent chats:")
        text: i18n("Show list")
    }

    PlasmaComponents3.SpinBox {
        id: sessionsSpin
        Kirigami.FormData.label: i18n("Number of chats:")
        enabled: showSessionsCheck.checked
        from: 1
        to: 5
    }

    PlasmaComponents3.TextField {
        id: hermesHomeField
        Kirigami.FormData.label: i18n("Hermes home:")
        placeholderText: i18n("~/.hermes (default)")
        Layout.minimumWidth: Kirigami.Units.gridUnit * 16
    }
}
