import QtQuick

Canvas {
    id: ring
    property real fraction: 1
    property bool running: false
    width: 72
    height: 72

    NumberAnimation on fraction {
        id: sweep
        from: 1
        to: 0
        duration: 30000
        running: ring.running
    }

    onFractionChanged: requestPaint()
    onRunningChanged: if (!running) { sweep.stop(); fraction = 1 }
    Connections { target: Theme; function onPrimaryChanged() { ring.requestPaint() } }

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        const cx = width / 2, cy = height / 2, r = Math.min(width, height) / 2 - 4
        ctx.lineWidth = 4
        ctx.strokeStyle = Qt.alpha(Theme.onSurface, 0.2)
        ctx.beginPath()
        ctx.arc(cx, cy, r, 0, Math.PI * 2)
        ctx.stroke()
        ctx.strokeStyle = Theme.primary
        ctx.beginPath()
        const start = -Math.PI / 2
        ctx.arc(cx, cy, r, start, start + Math.PI * 2 * fraction)
        ctx.stroke()
    }
}
