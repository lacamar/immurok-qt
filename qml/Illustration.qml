import QtQuick

Item {
    id: root
    property string scene: "press"
    property bool animated: true
    property real elapsed: 0
    property var phases: ({ ripple: 0, pressed: 0, led_on: true })
    width: 340
    height: 190

    function tick() {
        if (!animated) {
            phases = { ripple: 0, pressed: 0, led_on: true }
        } else {
            const cycle = (elapsed % 1.4) / 1.4
            phases = {
                ripple: 1 - (1 - cycle) * (1 - cycle),
                pressed: 0.5 - 0.5 * Math.cos(cycle * 2 * Math.PI),
                led_on: (elapsed % 1.8) < 0.9
            }
        }
        canvas.requestPaint()
    }

    Timer {
        interval: 33
        repeat: true
        running: root.animated && root.visible
        onTriggered: { root.elapsed += 0.033; root.tick() }
    }
    onSceneChanged: tick()
    onAnimatedChanged: tick()
    Component.onCompleted: tick()
    Connections { target: Theme; function onSurfaceChanged() { root.tick() } }

    Canvas {
        id: canvas
        anchors.fill: parent

        function rr(ctx, x, y, w, h, r) {
            r = Math.min(r, w / 2, h / 2)
            ctx.beginPath()
            ctx.moveTo(x + r, y)
            ctx.arcTo(x + w, y, x + w, y + h, r)
            ctx.arcTo(x + w, y + h, x, y + h, r)
            ctx.arcTo(x, y + h, x, y, r)
            ctx.arcTo(x, y, x + w, y, r)
            ctx.closePath()
        }

        function circle(ctx, cx, cy, r) {
            ctx.beginPath()
            ctx.arc(cx, cy, r, 0, Math.PI * 2)
        }

        function capsule(ctx, cx, cy, w, h) {
            rr(ctx, cx - w / 2, cy - h / 2, w, h, Math.min(w, h) / 2)
        }

        function bottomFace(ctx, cx, cy, s, ripple) {
            const fg = Theme.textPrimary, sec = Qt.alpha(Theme.textPrimary, 0.55)
            const r = s * 0.22, inset = s * 0.06, x = cx - s / 2, y = cy - s / 2
            ctx.lineWidth = 2
            ctx.strokeStyle = fg
            rr(ctx, x, y, s, s, r); ctx.stroke()
            ctx.lineWidth = 1.2
            ctx.strokeStyle = sec
            rr(ctx, x + inset, y + inset, s - 2 * inset, s - 2 * inset, r - inset * 0.8); ctx.stroke()
            const corners = [[-1, -1], [1, -1], [-1, 1], [1, 1]]
            for (const c of corners) { circle(ctx, cx + c[0] * s * 0.36, cy + c[1] * s * 0.36, s * 0.03); ctx.stroke() }
            circle(ctx, cx, cy, s * 0.34); ctx.stroke()
            capsule(ctx, cx, cy - s * 0.24, s * 0.07, s * 0.13); ctx.stroke()
            ctx.fillStyle = sec
            circle(ctx, cx, cy - s * 0.24 - s * 0.03, s * 0.0225); ctx.fill()
            const by = cy + s * 0.25, br = s * 0.11 / 2
            if (ripple !== null) {
                ctx.lineWidth = 2
                ctx.strokeStyle = Qt.alpha(Theme.accent, (1 - ripple) * 0.9)
                circle(ctx, cx, by, br * (1 + ripple * 2.2)); ctx.stroke()
                ctx.fillStyle = Qt.alpha(Theme.accent, 0.25)
                circle(ctx, cx, by, br); ctx.fill()
            }
            ctx.lineWidth = 2
            ctx.strokeStyle = fg
            circle(ctx, cx, by, br); ctx.stroke()
        }

        function topFace(ctx, cx, cy, s, glow, led) {
            const fg = Theme.textPrimary, sec = Qt.alpha(Theme.textPrimary, 0.55)
            const r = s * 0.24, sensor = s * 0.32, x = cx - s / 2, y = cy - s / 2
            ctx.lineWidth = 2
            ctx.strokeStyle = fg
            rr(ctx, x, y, s, s, r); ctx.stroke()
            if (glow) {
                ctx.fillStyle = Qt.rgba(glow[0], glow[1], glow[2], 0.25)
                circle(ctx, cx, cy, sensor * 0.7); ctx.fill()
            }
            ctx.lineWidth = 1.6
            ctx.strokeStyle = fg
            circle(ctx, cx, cy, sensor / 2); ctx.stroke()
            ctx.lineWidth = 1.2
            ctx.strokeStyle = sec
            circle(ctx, cx, cy, sensor * 0.36); ctx.stroke()
            if (led !== null) {
                ctx.fillStyle = Qt.rgba(0, 0.48, 1, led ? 1 : 0.15)
                const w = s * 0.14, h = s * 0.05
                rr(ctx, cx - w / 2, cy + s * 0.5 + s * 0.07 - h / 2, w, h, h / 2); ctx.fill()
            }
        }

        function fingerDown(ctx, cx, padY, length) {
            const w = length * 0.42, half = w / 2, top = padY - length
            function body() {
                ctx.beginPath()
                ctx.moveTo(cx - half, top)
                ctx.lineTo(cx - half, padY)
                ctx.arc(cx, padY, half, Math.PI, 0, true)
                ctx.lineTo(cx + half, top)
            }
            body(); ctx.closePath()
            ctx.fillStyle = Theme.surface
            ctx.fill()
            body()
            ctx.lineWidth = 2
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            ctx.strokeStyle = Theme.textPrimary
            ctx.stroke()
            ctx.beginPath()
            ctx.arc(cx, padY - w * 0.12, w * 0.3, 20 * Math.PI / 180, 160 * Math.PI / 180)
            ctx.lineWidth = 1.2
            ctx.strokeStyle = Qt.alpha(Theme.textPrimary, 0.55)
            ctx.stroke()
            ctx.lineCap = "butt"
        }

        function bluetoothMock(ctx, x, y, w, h) {
            ctx.lineWidth = 2
            ctx.strokeStyle = Theme.textPrimary
            rr(ctx, x, y, w, h, 10); ctx.stroke()
            ctx.lineWidth = 1
            ctx.strokeStyle = Qt.alpha(Theme.textPrimary, 0.55)
            for (let i = 0; i < 3; i++) { circle(ctx, x + 13.5 + i * 12, y + 11.5, 3.5); ctx.stroke() }
            ctx.lineWidth = 1.2
            rr(ctx, x + 10, y + 51, w - 20, 30, 6); ctx.stroke()
            ctx.strokeStyle = Theme.accent
            rr(ctx, x + 112, y + 55, 66, 22, 11); ctx.stroke()
        }

        function arrow(ctx, fx, fy, tx, ty) {
            ctx.lineWidth = 1.5
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            ctx.strokeStyle = Qt.alpha(Theme.textPrimary, 0.55)
            ctx.beginPath()
            ctx.moveTo(fx, fy); ctx.lineTo(tx, ty)
            ctx.moveTo(tx - 7, ty - 6); ctx.lineTo(tx, ty); ctx.lineTo(tx - 7, ty + 6)
            ctx.stroke()
            ctx.lineCap = "butt"
        }

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const ph = root.phases
            if (root.scene === "bluetooth") {
                bluetoothMock(ctx, 6, 44, 190, 96)
                arrow(ctx, 204, 92, 232, 92)
                topFace(ctx, 288, 88, 96, null, ph.led_on)
            } else if (root.scene === "press") {
                bottomFace(ctx, 170, 84, 140, root.animated ? ph.ripple : 0)
            } else {
                topFace(ctx, 170, 100, 140, [0.20, 0.72, 0.36], null)
                fingerDown(ctx, 170, 94 + 2 - 7 * ph.pressed, 64)
            }
        }
    }

    Txt { visible: root.scene === "bluetooth"; x: 18; y: 66; text: "Bluetooth"; small: true; strong: true }
    Txt { visible: root.scene === "bluetooth"; x: 26; y: 100; text: "immurok IK-1"; small: true; strong: true }
    Txt { visible: root.scene === "bluetooth"; x: 126; y: 101; text: "Connect"; small: true; strong: true; tone: Theme.accent }
    Txt {
        visible: root.scene !== "bluetooth"
        x: 20
        y: root.scene === "press" ? 162 : 170
        width: root.width - 40
        horizontalAlignment: Text.AlignHCenter
        text: root.scene === "press" ? "Flip it over and short-press this button" : "Touch an enrolled finger"
        small: true
        strong: true
    }
}
