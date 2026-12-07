import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: page
    property bool active: false
    property bool windowShown: false
    property string phase: "connecting"
    property int pausedLines: 0
    property string badge: "● Connecting…"
    property bool follow: true
    property int streamId: -1
    property int generation: 0
    readonly property int cap: 1000

    ListModel { id: lines }

    function closeStream() {
        if (streamId >= 0) Rpc.stop(streamId)
        streamId = -1
    }

    function connectStream() {
        closeStream()
        generation += 1
        const mine = generation
        phase = "connecting"
        badge = "● Connecting…"
        follow = true
        streamId = Rpc.stream("logs", {}, function(ev) {
            if (mine !== page.generation) return
            if (ev.t === "live") {
                page.phase = "live"
                page.badge = ev.badge
            } else if (ev.t === "lines") {
                page.append(ev.lines)
            }
        }, function() {
            if (mine !== page.generation) return
            page.streamId = -1
            page.phase = "closed"
            page.badge = "● Stream closed"
        })
    }

    function append(batch) {
        for (const l of batch) lines.append({ line: l.text, level: l.level })
        const drop = lines.count - (cap + 1)
        if (drop > 0) lines.remove(0, drop)
        if (follow) Qt.callLater(function() { view.positionViewAtEnd() })
        else {
            pausedLines += batch.length
            phase = "paused"
            badge = "⏸ Paused (" + pausedLines + " new lines)"
        }
    }

    function sample() {
        append([
            { text: "2026-12-03 09:12:01 INFO  daemon: connected to immurok IK-1", level: "plain" },
            { text: "2026-12-03 09:12:02 DEBUG ble: poll status", level: "dim" },
            { text: "2026-12-03 09:12:04 WARN  ble: slow response (412 ms)", level: "warn" },
            { text: "2026-12-03 09:12:09 ERROR socket: read failed: timed out", level: "error" },
            { text: "2026-12-03 09:12:10 INFO  daemon: gate approved", level: "plain" }
        ])
        phase = "live"
        badge = "● Live (debug)"
    }

    function jumpToEnd() {
        follow = true
        pausedLines = 0
        view.positionViewAtEnd()
        phase = "live"
        badge = "● Live"
    }

    onActiveChanged: if (active && streamId < 0 && phase === "connecting") connectStream()
    onWindowShownChanged: if (!windowShown) { closeStream(); lines.clear(); phase = "connecting"; badge = "● Connecting…"; pausedLines = 0 }
    Component.onDestruction: closeStream()

    function levelColor(level) {
        return level === "error" ? Theme.danger : level === "warn" ? Theme.warning : level === "dim" ? Theme.textSecondary : Theme.textPrimary
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        anchors.topMargin: 8
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Chip {
                text: page.badge.replace(/^[●⏸] /, "")
                tone: page.phase === "live" ? "success" : page.phase === "closed" ? "danger" : page.phase === "paused" ? "accent" : "warning"
            }
            Item { Layout.fillWidth: true }
            Btn { text: "Jump to latest"; enabled: page.phase === "paused"; onClicked: page.jumpToEnd() }
            Btn { text: "Reconnect"; enabled: page.phase === "closed"; onClicked: page.connectStream() }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: Theme.surfaceSunken
            border.color: Theme.border
            radius: 8
            clip: true

            ListView {
                id: view
                anchors.fill: parent
                anchors.margins: 6
                model: lines
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                onMovementEnded: {
                    if (view.atYEnd) {
                        page.follow = true
                        if (page.phase === "paused") page.jumpToEnd()
                    } else {
                        page.follow = false
                        if (page.phase === "live") { page.pausedLines = 0; page.phase = "paused"; page.badge = "⏸ Paused (0 new lines)" }
                    }
                }
                delegate: Text {
                    required property string line
                    required property string level
                    text: line
                    width: view.width - 12
                    textFormat: Text.PlainText
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                    font.family: Theme.mono
                    font.pixelSize: 12
                    font.bold: level === "error"
                    color: page.levelColor(level)
                }
            }
        }
    }
}
