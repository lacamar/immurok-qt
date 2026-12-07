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

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            Rectangle {
                id: sidebar
                Layout.preferredWidth: 236
                Layout.fillHeight: true
                color: Theme.sidebar

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    anchors.topMargin: 16
                    spacing: 4

                    RowLayout {
                        spacing: 10
                        Layout.leftMargin: 6
                        Layout.bottomMargin: 14
                        Icon { name: "fingerprint"; size: 26; color: Theme.accent }
                        Txt { text: "immurok"; strong: true; font.pixelSize: 17; wrapMode: Text.NoWrap }
                    }

                    Repeater {
                        model: win.pages
                        NavItem {
                            required property int index
                            required property var modelData
                            Layout.fillWidth: true
                            glyph: modelData.icon
                            label: modelData.label
                            selected: win.pageIndex === index
                            onClicked: win.pageIndex = index
                        }
                    }
                    Item { Layout.fillHeight: true }
                    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }
                    SidebarStatus {
                        Layout.fillWidth: true
                        Layout.margins: 2
                        Layout.topMargin: 10
                        dev: win.dev
                    }
                }
            }

            Rectangle { Layout.fillHeight: true; width: 1; color: Theme.border }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                Item {
                    Layout.fillWidth: true
                    Layout.topMargin: 14
                    implicitHeight: 52

                    RowLayout {
                        width: Math.min(parent.width - 48, Theme.contentMaxWidth)
                        x: (parent.width - width) / 2
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Txt {
                            Layout.fillWidth: true
                            text: win.pages[win.pageIndex].label
                            strong: true
                            font.pixelSize: Theme.fontTitle
                            wrapMode: Text.NoWrap
                            Accessible.role: Accessible.Heading
                        }
                        Btn {
                            id: menuButton
                            kind: "flat"
                            iconName: "menu"
                            implicitWidth: 36
                            onClicked: menu.popup(menuButton, 0, menuButton.height)
                            Menu {
                                id: menu
                                MenuItem { text: "Version " + win.appVersion; enabled: false }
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
                }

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
}
