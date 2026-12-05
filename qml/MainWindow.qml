import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import com.immurok.settings

AppWindow {
    id: win
    objectName: "main"
    property var dev: null
    property alias devicePage: devicePage
    property alias keysPage: keysPage
    property alias logsPage: logsPage
    property bool polling: false
    property int pageIndex: 0
    signal actionRequested(string name)
    readonly property bool daemonUp: dev !== null && !dev.down
    readonly property bool connected: daemonUp && dev.status.connected
    readonly property string appVersion: Rpc.local("version")
    readonly property var pages: [
        { label: "Device", icon: "bluetooth" },
        { label: "Features", icon: "tune" },
        { label: "Keys", icon: "key" },
        { label: "Fingerprints", icon: "fingerprint" },
        { label: "PAM", icon: "shield" },
        { label: "Logs", icon: "terminal" }
    ]

    title: "immurok app v" + appVersion
    width: 900
    height: 620
    minimumWidth: 640
    minimumHeight: 420

    function poll() {
        if (polling) return
        polling = true
        Rpc.call("poll", {}, function(ok, value) {
            polling = false
            if (ok) dev = value
        })
    }

    Timer {
        interval: 2000
        repeat: true
        running: win.visible
        triggeredOnStart: true
        onTriggered: win.poll()
    }

    Shortcut { sequences: ["Ctrl+Q"]; onActivated: win.actionRequested("quit") }

    onClosing: function(close) {
        if (Rpc.local("fw_updating")) {
            close.accepted = false
            toast("Firmware update in progress — please wait.")
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 46
            color: Theme.surface
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.border }
            Txt { anchors.centerIn: parent; text: win.title; strong: true; wrapMode: Text.NoWrap }
            Btn {
                id: menuButton
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                kind: "flat"
                iconName: "menu"
                implicitWidth: 36
                onClicked: menu.popup(menuButton, 0, menuButton.height)
                Menu {
                    id: menu
                    MenuItem { text: "Setup Wizard…"; onTriggered: win.actionRequested("setup") }
                    Menu {
                        title: "Theme"
                        ButtonGroup { id: themeGroup }
                        MenuItem { text: "System"; checkable: true; ButtonGroup.group: themeGroup; checked: Theme.mode === "system"; onTriggered: ThemeSource.setTheme("system") }
                        MenuItem { text: "Light"; checkable: true; ButtonGroup.group: themeGroup; checked: Theme.mode === "light"; onTriggered: ThemeSource.setTheme("light") }
                        MenuItem { text: "Dark"; checkable: true; ButtonGroup.group: themeGroup; checked: Theme.mode === "dark"; onTriggered: ThemeSource.setTheme("dark") }
                    }
                    MenuItem { text: "Quit"; onTriggered: win.actionRequested("quit") }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            ColumnLayout {
                Layout.preferredWidth: 236
                Layout.maximumWidth: 236
                Layout.fillHeight: true
                spacing: 0

                SidebarStatus {
                    Layout.fillWidth: true
                    Layout.margins: 14
                    Layout.topMargin: 14
                    dev: win.dev
                }
                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

                Repeater {
                    model: win.pages
                    Rectangle {
                        id: nav
                        required property int index
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.leftMargin: 8
                        Layout.rightMargin: 8
                        Layout.topMargin: index === 0 ? 8 : 0
                        implicitHeight: 40
                        radius: 8
                        color: win.pageIndex === index ? Theme.accentSoft : navHover.hovered ? Theme.hover : "transparent"
                        HoverHandler { id: navHover }
                        TapHandler { onTapped: win.pageIndex = nav.index }
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            spacing: 12
                            Icon { name: nav.modelData.icon; size: 18; color: win.pageIndex === nav.index ? Theme.accent : Theme.textPrimary }
                            Txt { Layout.fillWidth: true; text: nav.modelData.label; wrapMode: Text.NoWrap; strong: win.pageIndex === nav.index }
                        }
                    }
                }
                Item { Layout.fillHeight: true }
            }

            Rectangle { Layout.fillHeight: true; width: 1; color: Theme.border }

            StackLayout {
                id: stack
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: win.pageIndex

                DevicePage { id: devicePage; win: win; active: win.pageIndex === 0 && win.visible }
                FeaturesPage { win: win }
                KeysPage { id: keysPage; win: win; active: win.pageIndex === 2 && win.visible }
                FingerprintsPage { win: win; active: win.pageIndex === 3 && win.visible }
                PamPage { win: win; active: win.pageIndex === 4 && win.visible }
                LogsPage { id: logsPage; active: win.pageIndex === 5 && win.visible; windowShown: win.visible }
            }
        }
    }
}
