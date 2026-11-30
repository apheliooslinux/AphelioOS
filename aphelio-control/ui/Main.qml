import QtQuick
import QtQuick.Window
import QtQuick.Layouts

Window {
    id: win
    width: 1180
    height: 760
    minimumWidth: 980
    minimumHeight: 660
    visible: true
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    title: "Aphelio Control Center"

    property string currentTab: "dashboard"
    property color accentColor: "#38bdf8"
    property int activeSlot: 1
    property string toastText: ""

    Connections {
        target: backend
        function onToastMessage(msg) {
            win.toastText = msg;
            toastTimer.restart();
        }
    }

    Timer {
        id: toastTimer
        interval: 3400
        onTriggered: win.toastText = ""
    }

    // Main Obsidian Glass Chassis
    Rectangle {
        id: chassis
        anchors.fill: parent
        radius: win.visibility === Window.Maximized ? 0 : 28
        color: "#090c14"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.11)
        clip: true

        // Soft Dynamic Ambient Orbs
        Rectangle {
            width: 380; height: 380; radius: 190
            x: -110; y: -110
            color: win.accentColor
            opacity: 0.10
        }
        Rectangle {
            width: 320; height: 320; radius: 160
            x: parent.width - 210; y: parent.height - 210
            color: "#fb7185"
            opacity: 0.08
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // FLOATING HEADER (Draggable)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 58
                color: Qt.rgba(0, 0, 0, 0.28)

                MouseArea {
                    anchors.fill: parent
                    onPressed: win.startSystemMove()
                    onDoubleClicked: win.visibility = (win.visibility === Window.Maximized ? Window.Windowed : Window.Maximized)
                }

                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(1,1,1,0.07) }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 18
                    spacing: 12

                    // Brand Icon + Title
                    Rectangle {
                        width: 36; height: 36; radius: 12
                        color: Qt.rgba(1,1,1,0.05); border.width: 1; border.color: Qt.rgba(1,1,1,0.09)
                        VectorIcon { anchors.centerIn: parent; name: "logo"; width: 22; height: 22; strokeColor: win.accentColor }
                    }

                    ColumnLayout {
                        spacing: 1
                        RowLayout {
                            spacing: 8
                            Text { text: "Aphelio Control Center"; color: "#ffffff"; font.pixelSize: 14; font.weight: Font.DemiBold }
                            Rectangle {
                                height: 18; width: kernLbl.implicitWidth + 14; radius: 9
                                color: Qt.rgba(1,1,1,0.06); border.width: 1; border.color: Qt.rgba(1,1,1,0.09)
                                Text { id: kernLbl; anchors.centerIn: parent; text: (backend.telemetry.kernel || "aphelio").split("-")[0]; color: "#d4d4d8"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                            }
                        }
                        Text {
                            text: (backend.telemetry.cpuModel || "CPU") + " · " + (backend.telemetry.isBore ? "BORE 1000Hz" : "Wayland")
                            color: "#71717a"
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Test Carga Pill
                    Rectangle {
                        height: 30; width: stLbl.implicitWidth + 32; radius: 999
                        color: backend.stressActive ? Qt.rgba(251, 113, 133, 0.2) : Qt.rgba(1,1,1,0.05)
                        border.width: 1; border.color: backend.stressActive ? "#fb7185" : Qt.rgba(1,1,1,0.1)
                        Row {
                            anchors.centerIn: parent; spacing: 7
                            Rectangle { width: 7; height: 7; radius: 3.5; anchors.verticalCenter: parent.verticalCenter; color: backend.stressActive ? "#fb7185" : "#a1a1aa" }
                            Text { id: stLbl; text: backend.stressActive ? "Detener Test" : "Test Carga"; color: "#f4f4f5"; font.pixelSize: 11; font.weight: Font.Medium }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: backend.toggleStressTest() }
                    }

                    // Scenario Quick Slots 1-4
                    Rectangle {
                        height: 30; width: slotsRow.width + 8; radius: 999
                        color: Qt.rgba(1,1,1,0.035); border.width: 1; border.color: Qt.rgba(1,1,1,0.08)
                        Row {
                            id: slotsRow; anchors.centerIn: parent; spacing: 3
                            Repeater {
                                model: [1, 2, 3, 4]
                                Rectangle {
                                    width: 22; height: 22; radius: 11
                                    color: win.activeSlot === modelData ? "#f7f2e6" : "transparent"
                                    Text { anchors.centerIn: parent; text: modelData; font.family: "JetBrains Mono"; font.pixelSize: 11; color: win.activeSlot === modelData ? "#090a0d" : "#a1a1aa" }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            win.activeSlot = modelData;
                                            backend.setPowerProfile(modelData === 1 ? "Silent" : (modelData === 2 ? "Performance" : "Turbo"));
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Master GameMode Pill
                    Rectangle {
                        height: 30; width: gmLbl.implicitWidth + 32; radius: 999
                        color: backend.telemetry.gamemodeActive ? Qt.rgba(52, 211, 153, 0.18) : Qt.rgba(1,1,1,0.05)
                        border.width: 1; border.color: backend.telemetry.gamemodeActive ? "#34d399" : Qt.rgba(1,1,1,0.12)
                        Row {
                            anchors.centerIn: parent; spacing: 7
                            Rectangle { width: 7; height: 7; radius: 3.5; anchors.verticalCenter: parent.verticalCenter; color: backend.telemetry.gamemodeActive ? "#34d399" : "#71717a" }
                            Text { id: gmLbl; text: "GameMode"; color: backend.telemetry.gamemodeActive ? "#34d399" : "#e4e4e7"; font.pixelSize: 11; font.weight: Font.Medium }
                        }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: backend.toggleGameMode(!backend.telemetry.gamemodeActive)
                        }
                    }

                    // Minimalist Window Controls
                    Row {
                        spacing: 6
                        Rectangle {
                            width: 28; height: 28; radius: 14; color: Qt.rgba(1,1,1,0.05)
                            VectorIcon { anchors.centerIn: parent; name: "min"; width: 13; height: 13; strokeColor: "#a1a1aa" }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.showMinimized() }
                        }
                        Rectangle {
                            width: 28; height: 28; radius: 14; color: Qt.rgba(1,1,1,0.05)
                            VectorIcon { anchors.centerIn: parent; name: "max"; width: 13; height: 13; strokeColor: "#a1a1aa" }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.visibility = (win.visibility === Window.Maximized ? Window.Windowed : Window.Maximized) }
                        }
                        Rectangle {
                            width: 28; height: 28; radius: 14; color: Qt.rgba(251, 113, 133, 0.14)
                            VectorIcon { anchors.centerIn: parent; name: "close"; width: 13; height: 13; strokeColor: "#fb7185" }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Qt.quit() }
                        }
                    }
                }
            }

            // MAIN BODY: PILL SIDEBAR + WORKSPACE
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Left Navigation Rail
                Rectangle {
                    Layout.preferredWidth: 232
                    Layout.fillHeight: true
                    color: Qt.rgba(0, 0, 0, 0.20)
                    Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Qt.rgba(1,1,1,0.07) }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 6

                        Text { text: "HARDWARE"; color: "#52525b"; font.pixelSize: 10; font.letterSpacing: 1.1; font.bold: true; Layout.leftMargin: 10; Layout.topMargin: 4 }

                        Repeater {
                            model: [
                                { id: "dashboard", label: "Dashboard", icon: "dashboard", badge: "" },
                                { id: "devices", label: "Dispositivos", icon: "devices", badge: backend.devices.length + (backend.missingDriversCount > 0 ? " · " + backend.missingDriversCount + " drv" : "") },
                                { id: "fanxpert", label: "Fan Xpert & OC", icon: "fan", badge: "" }
                            ]
                            Rectangle {
                                Layout.fillWidth: true; height: 38; radius: 14
                                color: win.currentTab === modelData.id ? Qt.rgba(1,1,1,0.09) : "transparent"
                                border.width: 1; border.color: win.currentTab === modelData.id ? Qt.rgba(1,1,1,0.12) : "transparent"
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 10
                                    VectorIcon { name: modelData.icon; width: 16; height: 16; strokeColor: win.currentTab === modelData.id ? win.accentColor : "#a1a1aa" }
                                    Text { text: modelData.label; color: win.currentTab === modelData.id ? "#ffffff" : "#a1a1aa"; font.pixelSize: 12; font.weight: Font.Medium; Layout.fillWidth: true }
                                    Rectangle {
                                        visible: modelData.badge.length > 0
                                        height: 18; width: bLbl.implicitWidth + 12; radius: 9
                                        color: backend.missingDriversCount > 0 ? Qt.rgba(251, 191, 36, 0.16) : Qt.rgba(1,1,1,0.07)
                                        Text { id: bLbl; anchors.centerIn: parent; text: modelData.badge; color: backend.missingDriversCount > 0 ? "#fbbf24" : "#a1a1aa"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                                    }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.currentTab = modelData.id }
                            }
                        }

                        Text { text: "ECOSISTEMA"; color: "#52525b"; font.pixelSize: 10; font.letterSpacing: 1.1; font.bold: true; Layout.leftMargin: 10; Layout.topMargin: 10 }

                        Repeater {
                            model: [
                                { id: "aura", label: "Aura Sync", icon: "aura" },
                                { id: "visual", label: "GameVisual", icon: "visual" }
                            ]
                            Rectangle {
                                Layout.fillWidth: true; height: 38; radius: 14
                                color: win.currentTab === modelData.id ? Qt.rgba(1,1,1,0.09) : "transparent"
                                border.width: 1; border.color: win.currentTab === modelData.id ? Qt.rgba(1,1,1,0.12) : "transparent"
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 10
                                    VectorIcon { name: modelData.icon; width: 16; height: 16; strokeColor: win.currentTab === modelData.id ? win.accentColor : "#a1a1aa" }
                                    Text { text: modelData.label; color: win.currentTab === modelData.id ? "#ffffff" : "#a1a1aa"; font.pixelSize: 12; font.weight: Font.Medium; Layout.fillWidth: true }
                                    Rectangle { visible: modelData.id === "aura"; width: 8; height: 8; radius: 4; color: win.accentColor }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.currentTab = modelData.id }
                            }
                        }

                        Text { text: "GAMING"; color: "#52525b"; font.pixelSize: 10; font.letterSpacing: 1.1; font.bold: true; Layout.leftMargin: 10; Layout.topMargin: 10 }

                        Repeater {
                            model: [
                                { id: "library", label: "Biblioteca", icon: "library", count: backend.games.length },
                                { id: "kernel", label: "Macros & Kernel", icon: "kernel", count: -1 }
                            ]
                            Rectangle {
                                Layout.fillWidth: true; height: 38; radius: 14
                                color: win.currentTab === modelData.id ? Qt.rgba(1,1,1,0.09) : "transparent"
                                border.width: 1; border.color: win.currentTab === modelData.id ? Qt.rgba(1,1,1,0.12) : "transparent"
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 10; spacing: 10
                                    VectorIcon { name: modelData.icon; width: 16; height: 16; strokeColor: win.currentTab === modelData.id ? win.accentColor : "#a1a1aa" }
                                    Text { text: modelData.label; color: win.currentTab === modelData.id ? "#ffffff" : "#a1a1aa"; font.pixelSize: 12; font.weight: Font.Medium; Layout.fillWidth: true }
                                    Rectangle {
                                        visible: modelData.count >= 0
                                        height: 18; width: 22; radius: 9; color: Qt.rgba(1,1,1,0.07)
                                        Text { anchors.centerIn: parent; text: modelData.count; color: "#a1a1aa"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                                    }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.currentTab = modelData.id }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // Sleek Daemon Status Card
                        GlassCard {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 92
                            ColumnLayout {
                                anchors.fill: parent; anchors.margins: 12; spacing: 6
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Perfil"; color: "#71717a"; font.pixelSize: 11; Layout.fillWidth: true }
                                    Text { text: backend.telemetry.powerProfile || "balanced"; color: "#ffffff"; font.pixelSize: 11; font.weight: Font.Medium }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Red QoS"; color: "#71717a"; font.pixelSize: 11; Layout.fillWidth: true }
                                    Text { text: "CAKE · BBRv3"; color: "#34d399"; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Equipos"; color: "#71717a"; font.pixelSize: 11; Layout.fillWidth: true }
                                    Text { text: backend.devices.length + " detectados"; color: win.accentColor; font.family: "JetBrains Mono"; font.pixelSize: 10 }
                                }
                            }
                        }
                    }
                }

                // Dynamic Workspace
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    DashboardView { anchors.fill: parent; anchors.margins: 18; visible: win.currentTab === "dashboard"; accentColor: win.accentColor }
                    DevicesSpaceView { anchors.fill: parent; anchors.margins: 18; visible: win.currentTab === "devices"; accentColor: win.accentColor }
                    FanXpertView { anchors.fill: parent; anchors.margins: 18; visible: win.currentTab === "fanxpert" }
                    AuraSyncView { anchors.fill: parent; anchors.margins: 18; visible: win.currentTab === "aura"; onAccentPicked: (hex) => win.accentColor = hex }
                    GameVisualView { anchors.fill: parent; anchors.margins: 18; visible: win.currentTab === "visual" }
                    GameLibraryView { anchors.fill: parent; anchors.margins: 18; visible: win.currentTab === "library" }
                    MacrosKernelView { anchors.fill: parent; anchors.margins: 18; visible: win.currentTab === "kernel" }

                    // Floating Toast Notification
                    Rectangle {
                        visible: win.toastText.length > 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 18
                        height: 36
                        width: toastLbl.implicitWidth + 32
                        radius: 999
                        color: "#141926"
                        border.width: 1
                        border.color: win.accentColor
                        Text { id: toastLbl; anchors.centerIn: parent; text: win.toastText; color: "#f7f2e6"; font.pixelSize: 12; font.weight: Font.Medium }
                    }
                }
            }
        }
    }
}
