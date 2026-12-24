/*
    Hermes Agent — Plasma 6 widget (plasmoid).

    Data: Plasma5Support.DataSource (engine "executable") periodically runs
    contents/scripts/hermes_status.py, which reads the Hermes home directory
    (gateway_state.json, config.yaml, state.db in read-only mode) and prints a
    single JSON object. Actions (open the desktop app, terminal chat) go
    through contents/scripts/hermes_action.py.

    Look: self-drawn dark "glass" card matching the Hermes app and the
    wallpaper palette (graphite + amber/violet gradient), system font. The
    widget paints its own background, hence Plasmoid.backgroundHints —
    NoBackground. UI strings use English msgids; Russian lives in
    contents/locale/ru/LC_MESSAGES/plasma_applet_org.viktor.hermesagent.mo.
*/

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // ------------------------------------------------------------------
    // Palette
    // ------------------------------------------------------------------
    readonly property color colText: "#F5F2EE"
    readonly property color colMuted: "#CECBE0"
    readonly property color colDim: "#B5B2CA"
    readonly property color colFaint: "#A19EB8"
    readonly property color colAccent: "#FFA95C"
    readonly property color colViolet: "#8B7CFF"
    readonly property color colGreen: "#6BF0A6"
    readonly property color colGreenText: "#8CF5B8"
    readonly property color colOffline: "#A9A6BD"
    readonly property color colInk: "#231508"

    readonly property string markSource: Qt.resolvedUrl("../images/hermes-mark.svg")
    readonly property string chatGlyphSource: Qt.resolvedUrl("../images/chat-glyph.svg")

    // ------------------------------------------------------------------
    // State
    // ------------------------------------------------------------------
    property var snap: emptySnap()
    property string lastUpdateText: ""
    property bool refreshing: false

    readonly property bool gatewayRunning: snap && snap.gateway ? snap.gateway.running === true : false
    readonly property bool gatewayWorking: snap && snap.gateway ? snap.gateway.working === true : false
    readonly property bool showSessions: Plasmoid.configuration.showSessions !== false
    readonly property var sessions: (snap && snap.sessions) ? snap.sessions : []
    readonly property var today: (snap && snap.today) ? snap.today : ({ in: 0, out: 0, total: 0, cache_read: 0, cache_hit: 0, sessions: 0 })
    readonly property var totals: (snap && snap.totals) ? snap.totals : ({ sessions: 0, tokens: 0 })

    readonly property int intervalSec: {
        var i = Math.round(Number(Plasmoid.configuration.interval));
        return (!isFinite(i) || i < 5) ? 15 : i;
    }
    readonly property int sessionsCount: {
        var c = Math.round(Number(Plasmoid.configuration.sessionsCount));
        return (!isFinite(c) || c < 1) ? 3 : Math.min(c, 5);
    }
    readonly property var visibleSessions: {
        if (!showSessions) {
            return [];
        }
        return sessions.slice(0, sessionsCount);
    }
    readonly property string modelLine: {
        var m = (snap && snap.model) ? String(snap.model) : "—";
        var p = (snap && snap.provider) ? String(snap.provider) : "";
        return p.length > 0 ? (m + " · " + p) : m;
    }
    readonly property string updatedLabel: lastUpdateText.length > 0 ? i18n("updated %1", lastUpdateText) : ""

    // Custom Hermes home from settings; empty means ~/.hermes. Quotes are
    // stripped because the value is passed as a single argv token.
    readonly property string hermesHome: {
        var h = String(Plasmoid.configuration.hermesHome || "").trim();
        return h.replace(/'/g, "");
    }
    readonly property string hermesHomeDisplay: hermesHome.length > 0 ? hermesHome : "~/.hermes"
    readonly property string homeArg: hermesHome.length > 0 ? (" '" + hermesHome + "'") : ""

    switchWidth: Kirigami.Units.gridUnit * 12
    switchHeight: Kirigami.Units.gridUnit * 12
    preferredRepresentation: (Plasmoid.formFactor === PlasmaCore.Types.Planar) ? fullRepresentation : compactRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.title: i18n("Hermes Agent")
    Plasmoid.status: root.gatewayRunning ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.PassiveStatus
    hideOnWindowDeactivate: true

    function emptySnap() {
        return {
            ok: false,
            code: "",
            error: "",
            ts: 0,
            gateway: { running: false, working: false, state: "unknown", pid: null },
            model: "—",
            provider: "",
            today: { in: 0, out: 0, total: 0, cache_read: 0, cache_hit: 0, sessions: 0, cost: 0 },
            totals: { sessions: 0, tokens: 0 },
            sessions: []
        };
    }

    // ------------------------------------------------------------------
    // Data polling and actions
    // ------------------------------------------------------------------
    readonly property string scriptsDir: decodeURIComponent(
        Qt.resolvedUrl("../scripts").toString().replace(/^file:\/\//, ""))
    readonly property string statusCommand: "python3 '" + scriptsDir + "/hermes_status.py'" + homeArg
    readonly property string actionCommand: "python3 '" + scriptsDir + "/hermes_action.py' "

    P5Support.DataSource {
        id: statusSource
        engine: "executable"
        interval: root.intervalSec * 1000
        connectedSources: []

        onNewData: (sourceName, data) => {
            var stdout = (data && data["stdout"] !== undefined) ? String(data["stdout"]) : "";
            var parsed = null;
            try {
                parsed = JSON.parse(stdout);
            } catch (e) {
                parsed = null;
            }
            if (parsed && parsed.gateway) {
                root.snap = parsed;
                root.lastUpdateText = Qt.formatDateTime(new Date(), "HH:mm");
            }
            root.refreshing = false;
        }
    }

    P5Support.DataSource {
        id: actionSource
        engine: "executable"
        interval: 0
        connectedSources: []

        onNewData: (sourceName, data) => {
            // One-shot run: disconnect right after the script prints.
            actionSource.disconnectSource(sourceName);
        }
    }

    function reload() {
        refreshing = true;
        var sources = statusSource.connectedSources.slice();
        for (var i = 0; i < sources.length; i++) {
            statusSource.disconnectSource(sources[i]);
        }
        statusSource.connectSource(statusCommand);
    }

    function runAction(name) {
        var sources = actionSource.connectedSources.slice();
        for (var i = 0; i < sources.length; i++) {
            actionSource.disconnectSource(sources[i]);
        }
        actionSource.connectSource(actionCommand + name + homeArg);
    }

    onStatusCommandChanged: reload()
    Component.onCompleted: reload()

    // ------------------------------------------------------------------
    // Formatting
    // ------------------------------------------------------------------
    function fixed(value, digits) {
        var sep = Qt.locale().decimalPoint || ".";
        return Number(value).toFixed(digits).replace(".", sep);
    }

    function fmtTokens(value) {
        var n = Number(value);
        if (!isFinite(n) || n <= 0) {
            return "0";
        }
        if (n < 1000) {
            return String(Math.round(n));
        }
        if (n < 10000) {
            return fixed(n / 1000, 1) + "K";
        }
        if (n < 1000000) {
            return Math.round(n / 1000) + "K";
        }
        if (n < 10000000) {
            return fixed(n / 1000000, 2) + "M";
        }
        return fixed(n / 1000000, 1) + "M";
    }

    function fmtCacheHit(value) {
        var n = Number(value);
        if (!isFinite(n) || n <= 0) {
            return "—";
        }
        return Math.round(n) + "%";
    }

    function ageLabel(sec) {
        if (sec === null || sec === undefined) {
            return "";
        }
        var s = Number(sec);
        if (!isFinite(s)) {
            return "";
        }
        if (s < 60) {
            return i18n("now");
        }
        if (s < 3600) {
            return i18n("%1 min", Math.max(1, Math.round(s / 60)));
        }
        if (s < 86400) {
            return i18n("%1 h", Math.round(s / 3600));
        }
        return i18n("%1 d", Math.round(s / 86400));
    }

    function sessionSubtitle(s) {
        if (!s) {
            return "";
        }
        var parts = [];
        var a = ageLabel(s.age);
        if (a.length > 0) {
            parts.push(a);
        }
        if (Number(s.messages) > 0) {
            parts.push(i18n("%1 msgs", Number(s.messages)));
        }
        parts.push(i18n("%1 tokens", fmtTokens(s.tokens)));
        return parts.join(" · ");
    }

    function emptyText() {
        var code = root.snap ? String(root.snap.code || "") : "";
        if (code === "not_installed") {
            return i18n("Hermes Agent not found in %1", root.hermesHomeDisplay);
        }
        if (code === "no_db") {
            return i18n("Hermes state.db not found in %1", root.hermesHomeDisplay);
        }
        if (root.snap && root.snap.error) {
            return i18n("No data: %1", String(root.snap.error));
        }
        return i18n("No chats yet");
    }

    // ------------------------------------------------------------------
    // Compact representation (panel)
    // ------------------------------------------------------------------
    compactRepresentation: Item {
        id: compact
        Layout.minimumWidth: 36
        Layout.minimumHeight: 36
        Layout.preferredWidth: 36
        Layout.preferredHeight: 36

        Rectangle {
            anchors.centerIn: parent
            width: 30
            height: 30
            radius: 10
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#F5A048" }
                GradientStop { position: 0.52; color: "#F06845" }
                GradientStop { position: 1.0; color: "#6A5AF0" }
            }
            Image {
                anchors.centerIn: parent
                width: 18
                height: 18
                source: root.markSource
                sourceSize.width: 36
                sourceSize.height: 36
                smooth: true
            }
        }

        Rectangle {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 2
            anchors.bottomMargin: 2
            width: 9
            height: 9
            radius: 4.5
            color: root.gatewayRunning ? (root.gatewayWorking ? root.colAccent : root.colGreen) : root.colOffline
            border.width: 2
            border.color: "#14131D"
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = !root.expanded
        }

        PlasmaCore.ToolTipArea {
            anchors.fill: parent
            mainText: "Hermes Agent"
            subText: root.gatewayRunning
                     ? i18n("%1 · online", root.modelLine)
                     : i18n("Gateway is not running")
        }
    }

    // ------------------------------------------------------------------
    // Full representation
    // ------------------------------------------------------------------
    fullRepresentation: Item {
        id: fullRoot
        Layout.minimumWidth: Kirigami.Units.gridUnit * 19
        Layout.preferredWidth: Kirigami.Units.gridUnit * 21
        Layout.minimumHeight: 440
        Layout.preferredHeight: 458

        // Soft shadow under the card (kept inside the 10 px margins).
        Rectangle {
            anchors.fill: card
            anchors.margins: -3
            radius: card.radius + 3
            color: Qt.rgba(0, 0, 0, 0.16)
        }
        Rectangle {
            anchors.fill: card
            anchors.margins: -7
            radius: card.radius + 7
            color: Qt.rgba(0, 0, 0, 0.10)
        }

        Rectangle {
            id: card
            anchors.fill: parent
            anchors.margins: 10
            radius: 22
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#231E33" }
                GradientStop { position: 0.5; color: "#181623" }
                GradientStop { position: 1.0; color: "#100F17" }
            }
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.10)

            // Thin gradient highlight along the top edge.
            Rectangle {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width * 0.42, 170)
                height: 2.5
                radius: 1.25
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#00FFB45E" }
                    GradientStop { position: 0.28; color: "#FFFFA85C" }
                    GradientStop { position: 0.72; color: "#FF8B7CFF" }
                    GradientStop { position: 1.0; color: "#008B7CFF" }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.topMargin: 18
                anchors.bottomMargin: 18
                spacing: 13

                // ---------------- Header ----------------
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Item {
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40

                        Rectangle {
                            anchors.fill: parent
                            radius: 13
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#F5A048" }
                                GradientStop { position: 0.52; color: "#F06845" }
                                GradientStop { position: 1.0; color: "#6A5AF0" }
                            }
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: 13
                            color: "transparent"
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.26)
                        }
                        Image {
                            anchors.centerIn: parent
                            width: 24
                            height: 24
                            source: root.markSource
                            sourceSize.width: 48
                            sourceSize.height: 48
                            smooth: true
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            Layout.fillWidth: true
                            text: "Hermes Agent"
                            color: root.colText
                            font.pointSize: 13
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                        Text {
                            Layout.fillWidth: true
                            Layout.topMargin: 1
                            text: root.modelLine
                            color: root.colMuted
                            font.pointSize: 8.6
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 27
                        Layout.preferredWidth: pillRow.implicitWidth + 20
                        Layout.alignment: Qt.AlignVCenter
                        radius: 13
                        color: root.gatewayRunning ? Qt.rgba(0.373, 0.898, 0.608, 0.16) : Qt.rgba(1, 1, 1, 0.06)
                        border.width: 1
                        border.color: root.gatewayRunning ? Qt.rgba(0.373, 0.898, 0.608, 0.38) : Qt.rgba(1, 1, 1, 0.09)

                        RowLayout {
                            id: pillRow
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                width: 7
                                height: 7
                                radius: 3.5
                                color: root.gatewayRunning
                                       ? (root.gatewayWorking ? root.colAccent : root.colGreen)
                                       : root.colOffline
                            }
                            Text {
                                text: root.gatewayRunning
                                      ? (root.gatewayWorking ? i18n("Working") : i18n("Online"))
                                      : i18n("Offline")
                                color: root.gatewayRunning
                                       ? (root.gatewayWorking ? root.colAccent : root.colGreenText)
                                       : root.colOffline
                                font.pointSize: 8.5
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }

                // ---------------- Today metrics ----------------
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    StatTile {
                        Layout.fillWidth: true
                        accentColor: "#FFAE63"
                        label: i18n("TOKENS")
                        value: root.fmtTokens(root.today.total)
                        sub: "↑" + root.fmtTokens(root.today.in) + "  ↓" + root.fmtTokens(root.today.out)
                        hint: i18n("Input: %1 · Output: %2 · Total: %3",
                                   root.fmtTokens(root.today.in),
                                   root.fmtTokens(root.today.out),
                                   root.fmtTokens(root.today.total))
                    }
                    StatTile {
                        Layout.fillWidth: true
                        accentColor: "#8B7CFF"
                        label: i18n("CACHE")
                        value: root.fmtCacheHit(root.today.cache_hit)
                        sub: i18n("%1 reads", root.fmtTokens(root.today.cache_read))
                        hint: i18n("Cache hit rate: %1 · %2 tokens read from cache",
                                   root.fmtCacheHit(root.today.cache_hit),
                                   root.fmtTokens(root.today.cache_read))
                    }
                    StatTile {
                        Layout.fillWidth: true
                        accentColor: "#5FE59B"
                        label: i18n("SESSIONS")
                        value: String(root.today.sessions || 0)
                        sub: (Number(root.totals.sessions) > Number(root.today.sessions))
                             ? i18n("total %1", String(root.totals.sessions))
                             : i18n("today")
                        hint: i18n("Chats today: %1 · total: %2",
                                   String(root.today.sessions),
                                   String(root.totals.sessions))
                    }
                }

                // ---------------- Recent chats ----------------
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    spacing: 8
                    visible: root.showSessions

                    Text {
                        text: i18n("RECENT CHATS")
                        color: root.colDim
                        font.pointSize: 8.6
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.8
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    Text {
                        text: root.updatedLabel
                        color: root.colFaint
                        font.pointSize: 8.6
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 8
                    visible: root.showSessions

                    Repeater {
                        model: root.visibleSessions
                        delegate: SessionRow {
                            session: modelData
                        }
                    }

                    Text {
                        visible: root.visibleSessions.length === 0
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: root.emptyText()
                        color: root.colDim
                        font.pointSize: 8.5
                        wrapMode: Text.Wrap
                        elide: Text.ElideRight
                    }
                }

                // ---------------- Actions ----------------
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    ActionBtn {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 42
                        primary: true
                        text: i18n("Open Hermes")
                        onClicked: root.runAction("open")
                    }
                    ActionBtn {
                        Layout.preferredWidth: 42
                        Layout.preferredHeight: 42
                        iconName: "utilities-terminal"
                        iconSize: 20
                        tip: i18n("Chat in terminal (hermes chat)")
                        onClicked: root.runAction("chat")
                    }
                    ActionBtn {
                        Layout.preferredWidth: 42
                        Layout.preferredHeight: 42
                        iconName: "view-refresh-symbolic"
                        tip: i18n("Refresh data")
                        spinning: root.refreshing
                        onClicked: root.reload()
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------------
    // Components
    // ------------------------------------------------------------------
    component StatTile: Rectangle {
        id: tile
        property color accentColor: "#FFA95C"
        property string label: ""
        property string value: "—"
        property string sub: ""
        property string hint: ""

        Layout.preferredHeight: 72
        radius: 14
        color: Qt.rgba(1, 1, 1, 0.052)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.062)

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            anchors.topMargin: 9
            anchors.bottomMargin: 9
            spacing: 0

            RowLayout {
                spacing: 5
                Layout.fillWidth: true

                Rectangle {
                    width: 5
                    height: 5
                    radius: 2.5
                    color: tile.accentColor
                }
                Text {
                    Layout.fillWidth: true
                    text: tile.label
                    color: root.colDim
                    font.pointSize: 8.3
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.6
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }
            Text {
                Layout.fillWidth: true
                Layout.topMargin: 2
                text: tile.value
                color: root.colText
                font.pointSize: 17
                font.weight: Font.Bold
                elide: Text.ElideRight
                maximumLineCount: 1
            }
            Text {
                Layout.fillWidth: true
                text: tile.sub
                color: root.colMuted
                font.pointSize: 8.6
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }

        HoverHandler {
            id: tileHover
        }

        PlasmaComponents3.ToolTip {
            visible: tileHover.hovered && tile.hint.length > 0
            text: tile.hint
            delay: 500
            Kirigami.Theme.colorSet: Kirigami.Theme.Window
            Kirigami.Theme.inherit: false
        }
    }

    component SessionRow: Rectangle {
        id: row
        property var session: ({})
        readonly property string origin: String(session.origin || session.source || "").toLowerCase()
        readonly property bool isGui: origin === "gui"
                                     || origin.indexOf("desktop") === 0
                                     || origin.indexOf("web") === 0
                                     || origin.indexOf("app") === 0
        readonly property bool isRecent: (session.age !== null && session.age !== undefined && Number(session.age) < 180)
        readonly property string titleText: (session.title && String(session.title).length > 0)
                                             ? String(session.title) : i18n("Untitled")

        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 46
        Layout.preferredHeight: 56
        Layout.maximumHeight: 96
        radius: 13
        color: hoverArea.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.062)
        border.width: 1
        border.color: hoverArea.containsMouse ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(1, 1, 1, 0.085)
        Behavior on color { ColorAnimation { duration: 120 } }

        MouseArea {
            id: hoverArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.runAction("open")
        }

        PlasmaComponents3.ToolTip {
            visible: hoverArea.containsMouse
            delay: 700
            text: row.titleText
                  + (row.isRecent ? "\n" + i18n("Active now") : "")
                  + "\n" + String(row.session.source || i18n("chat"))
            Kirigami.Theme.colorSet: Kirigami.Theme.Window
            Kirigami.Theme.inherit: false
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 11
            anchors.rightMargin: 11
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                Layout.alignment: Qt.AlignVCenter
                radius: 10
                color: row.isGui ? Qt.rgba(0.545, 0.486, 1.0, 0.16) : Qt.rgba(1.0, 0.663, 0.361, 0.14)
                border.width: 1
                border.color: row.isGui ? Qt.rgba(0.545, 0.486, 1.0, 0.26) : Qt.rgba(1.0, 0.663, 0.361, 0.22)

                Image {
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    visible: row.isGui
                    source: root.chatGlyphSource
                    sourceSize.width: 36
                    sourceSize.height: 36
                    smooth: true
                }
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    visible: !row.isGui
                    source: "utilities-terminal"
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: row.titleText
                    color: "#F2EFF8"
                    font.pointSize: 9.6
                    font.weight: Font.Medium
                    wrapMode: Text.Wrap
                    elide: Text.ElideRight
                    maximumLineCount: 2
                    lineHeight: 0.92
                }
                Text {
                    Layout.fillWidth: true
                    text: root.sessionSubtitle(row.session)
                    color: root.colMuted
                    font.pointSize: 8.8
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }

            Item {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 7
                Layout.preferredHeight: 7
                Rectangle {
                    anchors.fill: parent
                    visible: row.isRecent
                    radius: 3.5
                    color: root.colGreen
                }
            }

            Kirigami.Icon {
                Layout.alignment: Qt.AlignVCenter
                width: 13
                height: 13
                source: "go-next-symbolic"
                color: "#C2BFD8"
                opacity: hoverArea.containsMouse ? 1.0 : 0.7
                Behavior on opacity { NumberAnimation { duration: 120 } }
            }
        }
    }

    component ActionBtn: Rectangle {
        id: btn
        property string text: ""
        property string iconName: ""
        property string tip: ""
        property bool primary: false
        property bool spinning: false
        property int iconSize: 18
        signal clicked()

        implicitWidth: primary ? 170 : 42
        implicitHeight: 42
        radius: 13
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: btn.radius
            visible: btn.primary
            opacity: btnMouse.pressed ? 0.86 : 1.0
            gradient: Gradient {
                GradientStop { position: 0.0; color: (btn.primary && btnMouse.containsMouse) ? "#FFC885" : "#FFB665" }
                GradientStop { position: 1.0; color: (btn.primary && btnMouse.containsMouse) ? "#FF9B74" : "#FF7A4D" }
            }
            Behavior on opacity { NumberAnimation { duration: 80 } }
        }

        Rectangle {
            anchors.fill: parent
            radius: btn.radius
            visible: !btn.primary
            color: btnMouse.pressed
                   ? Qt.rgba(1, 1, 1, 0.17)
                   : (btnMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.065))
            border.width: 1
            border.color: btnMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.10)
            Behavior on color { ColorAnimation { duration: 120 } }
        }

        RowLayout {
            anchors.centerIn: parent
            spacing: 8
            visible: btn.primary

            Text {
                text: btn.text
                color: root.colInk
                font.pointSize: 10
                font.weight: Font.DemiBold
            }
            Kirigami.Icon {
                Layout.preferredWidth: 14
                Layout.preferredHeight: 14
                source: "go-next-symbolic"
                color: root.colInk
            }
        }

        Kirigami.Icon {
            anchors.centerIn: parent
            visible: !btn.primary
            width: btn.iconSize
            height: btn.iconSize
            source: btn.iconName
            color: "#EDE9F8"

            RotationAnimation on rotation {
                running: btn.spinning
                loops: Animation.Infinite
                from: 0
                to: 360
                duration: 900
            }
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }

        PlasmaComponents3.ToolTip {
            visible: btnMouse.containsMouse && btn.tip.length > 0
            text: btn.tip
            delay: 350
            Kirigami.Theme.colorSet: Kirigami.Theme.Window
            Kirigami.Theme.inherit: false
        }
    }
}
