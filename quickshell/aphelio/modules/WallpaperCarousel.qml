import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import ".."

PanelWindow {
    id: carouselWin

    readonly property bool isCompactMode: Theme.wallpaperViewerStyle === "compact"

    visible: (rootContainer.opacity > 0.01 || Theme.carouselOpen) && !Theme.folderPickerActive

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    mask: Region {
        regions: carouselWin.isCompactMode
            ? [ compactMainReg, compactPresetReg ]
            : [ fullReg ]
        Region { id: fullReg; item: rootContainer }
        Region { id: compactMainReg; item: mainCol }
        Region { id: compactPresetReg; item: presetPopup }
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: Theme.folderPickerActive ? WlrLayer.Bottom : WlrLayer.Overlay
    WlrLayershell.keyboardFocus: (Theme.carouselOpen && !Theme.folderPickerActive) ? (isCompactMode ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive) : WlrKeyboardFocus.None
    WlrLayershell.namespace: "aphelio-wallpaper-carousel"

    property int currentIndex: 0
    property bool presetOpen: false
    readonly property var items: Theme.folderWallpapers || []
    readonly property var currentItem: (items.length > 0 && currentIndex >= 0 && currentIndex < items.length) ? items[currentIndex] : null

    function shortFolderLabel(dirPath) {
        const s = String(dirPath || "/usr/share/aphelio/assets/wallpapers");
        if (s === "/usr/share/aphelio/assets/wallpapers") return "Aphelio Wallpapers";
        const m = s.match(/^\/home\/[^/]+(.*)$/);
        if (m) return "~" + (m[1] || "");
        return s;
    }

    function syncIndexToCurrent() {
        if (!items || items.length === 0) {
            currentIndex = 0;
            return;
        }
        let found = 0;
        for (let i = 0; i < items.length; i++) {
            if (items[i].path === Theme.currentWallpaper) {
                found = i;
                break;
            }
        }
        currentIndex = found;
    }

    function stepLeft() {
        if (!items || items.length === 0) return;
        if (Theme.wallpaperViewerStyle === "hexagon") {
            currentIndex = (currentIndex - 3 + items.length) % items.length;
        } else {
            currentIndex = (currentIndex - 1 + items.length) % items.length;
        }
    }

    function stepRight() {
        if (!items || items.length === 0) return;
        if (Theme.wallpaperViewerStyle === "hexagon") {
            currentIndex = (currentIndex + 3) % items.length;
        } else {
            currentIndex = (currentIndex + 1) % items.length;
        }
    }

    function stepUp() {
        if (!items || items.length === 0) return;
        currentIndex = (currentIndex - 1 + items.length) % items.length;
    }

    function stepDown() {
        if (!items || items.length === 0) return;
        currentIndex = (currentIndex + 1) % items.length;
    }

    function confirmCurrent() {
        if (!currentItem) return;
        Theme.applyWallpaper(currentItem.path);
        Theme.carouselOpen = false;
    }

    onItemsChanged: {
        currentIndex = 0;
    }

    Connections {
        target: Theme
        function onCarouselOpenChanged() {
            carouselWin.presetOpen = false;
            if (Theme.carouselOpen) {
                carouselWin.syncIndexToCurrent();
                rootContainer.forceActiveFocus();
            }
        }
        function onFolderPickerActiveChanged() {
            if (!Theme.folderPickerActive && Theme.carouselOpen) {
                rootContainer.forceActiveFocus();
            }
        }
    }

    Item {
        id: rootContainer
        anchors.fill: parent
        focus: true
        opacity: Theme.carouselOpen ? 1.0 : 0.0
        scale: Theme.carouselOpen ? 1.0 : 0.97

        Behavior on opacity {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        Keys.onLeftPressed: carouselWin.stepLeft()
        Keys.onRightPressed: carouselWin.stepRight()
        Keys.onUpPressed: if (Theme.wallpaperViewerStyle === "hexagon") carouselWin.stepUp(); else carouselWin.stepLeft()
        Keys.onDownPressed: if (Theme.wallpaperViewerStyle === "hexagon") carouselWin.stepDown(); else carouselWin.stepRight()
        Keys.onReturnPressed: carouselWin.confirmCurrent()
        Keys.onEnterPressed: carouselWin.confirmCurrent()
        Keys.onEscapePressed: {
            if (carouselWin.presetOpen) carouselWin.presetOpen = false;
            else Theme.carouselOpen = false;
        }

        // Fondo transparente (sin difuminar ni oscurecer todo el escritorio)
        // Clic fuera cierra el carrusel
        MouseArea {
            anchors.fill: parent
            onClicked: {
                if (carouselWin.presetOpen) carouselWin.presetOpen = false;
                else Theme.carouselOpen = false;
            }
        }

        WheelHandler {
            onWheel: function(event) {
                if (event.angleDelta.y > 0 || event.angleDelta.x > 0) carouselWin.stepLeft();
                else if (event.angleDelta.y < 0 || event.angleDelta.x < 0) carouselWin.stepRight();
            }
        }

        // Columna principal: centrada en 3D/Hex, anclada abajo en modo Pequeño
        Column {
            id: mainCol
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: carouselWin.isCompactMode ? undefined : parent.verticalCenter
            anchors.bottom: carouselWin.isCompactMode ? parent.bottom : undefined
            anchors.bottomMargin: carouselWin.isCompactMode ? (Theme.barPosition === "bottom" ? Theme.barHeight + 12 : 16) : 0
            width: Math.min(parent.width - 48, 1260)
            spacing: carouselWin.isCompactMode ? 10 : 14

            // 1. Barra superior de carpeta
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: topBarRow.implicitWidth + 18
                height: 44
                radius: 22
                color: Theme.panelBottom
                border.width: 1
                border.color: Theme.borderSubtle

                MouseArea { anchors.fill: parent }

                Row {
                    id: topBarRow
                    anchors.centerIn: parent
                    spacing: 10

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰉋"
                            color: Theme.accent
                            font.family: Theme.fontMono
                            font.pixelSize: 14
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Carpeta:"
                            color: Theme.textSecondary
                            font.family: Theme.fontSans
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 224
                        height: 30
                        radius: 15
                        color: cfHov.hovered ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(1, 1, 1, 0.05)
                        border.width: 1
                        border.color: (carouselWin.presetOpen || cfHov.hovered) ? Theme.accent : Theme.borderSubtle

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 6
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 20
                                text: carouselWin.shortFolderLabel(Theme.wallpaperFolder)
                                color: Theme.textPrimary
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰅀"
                                color: Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                            }
                        }

                        HoverHandler { id: cfHov }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: carouselWin.presetOpen = !carouselWin.presetOpen
                        }
                    }

                    // Selector rápido de modo de visualizador
                    Rectangle { width: 1; height: 18; color: Theme.borderSubtle; anchors.verticalCenter: parent.verticalCenter }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Repeater {
                            model: [
                                { id: "carousel", label: "3D" },
                                { id: "hexagon",  label: "Hex" },
                                { id: "compact",  label: "Pequeño" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool act: Theme.wallpaperViewerStyle === modelData.id
                                width: modeChipTxt.implicitWidth + 16
                                height: 28
                                radius: 14
                                color: act ? Theme.accent : Qt.rgba(1, 1, 1, 0.06)
                                border.width: 1
                                border.color: act ? Theme.accent : Theme.borderSubtle
                                Text {
                                    id: modeChipTxt
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: act ? "#090d16" : Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Theme.wallpaperViewerStyle = modelData.id;
                                        Theme.settingsChanged();
                                    }
                                }
                            }
                        }
                    }

                    Rectangle { width: 1; height: 18; color: Theme.borderSubtle; anchors.verticalCenter: parent.verticalCenter }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: openFldTxt.implicitWidth + 24
                        height: 30
                        radius: 15
                        color: opHov.hovered ? "#ffffff" : "#f7f2e6"
                        Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

                        Text {
                            id: openFldTxt
                            anchors.centerIn: parent
                            text: "Elegir Carpeta"
                            color: "#090d16"
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            font.bold: true
                        }
                        HoverHandler { id: opHov }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                carouselWin.presetOpen = false;
                                Theme.openFolderPicker();
                            }
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: dolphBtnTxt.implicitWidth + 22
                        height: 30
                        radius: 15
                        color: dolphHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Theme.cardBg
                        border.width: 1
                        border.color: dolphHov.hovered ? Theme.accent : Theme.borderSubtle
                        Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }

                        Text {
                            id: dolphBtnTxt
                            anchors.centerIn: parent
                            text: "󰉋  Dolphin"
                            color: Theme.textPrimary
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            font.bold: true
                        }
                        HoverHandler { id: dolphHov }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                carouselWin.presetOpen = false;
                                Theme.carouselOpen = false;
                                const raw = String(Theme.wallpaperFolder || "/usr/share/aphelio/assets/wallpapers").replace(/'/g, "'\\''");
                                Quickshell.execDetached(["bash", "-c", "F='" + raw + "'; case \"$F\" in \"~\"|\"~\"/*) F=\"${HOME}${F#\\~}\" ;; esac; [ -d \"$F\" ] || F=\"$HOME\"; QT_QPA_PLATFORMTHEME=kde QT_STYLE_OVERRIDE=Breeze exec dolphin \"$F\""]);
                            }
                        }
                    }
                }
            }

            // 2. Segunda píldora: nombre del fondo + 6 swatches de acento + ESC
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: metaBarRow.implicitWidth + 24
                height: 38
                radius: 19
                color: Theme.panelBottom
                border.width: 1
                border.color: Theme.borderSubtle

                MouseArea { anchors.fill: parent }

                Row {
                    id: metaBarRow
                    anchors.centerIn: parent
                    spacing: 10

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(200, implicitWidth)
                        text: carouselWin.currentItem ? carouselWin.currentItem.name : "Sin fondos"
                        color: Theme.textPrimary
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    Repeater {
                        model: [
                            { c: "#38bdf8", l: "#bae6fd" },
                            { c: "#a855f7", l: "#e9d5ff" },
                            { c: "#f8fafc", l: "#ffffff" },
                            { c: "#818cf8", l: "#c7d2fe" },
                            { c: "#34d399", l: "#a7f3d0" },
                            { c: "#f43f5e", l: "#fecdd3" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16
                            height: 16
                            radius: 8
                            color: modelData.c
                            border.width: Theme.accent.toString() === Qt.color(modelData.c).toString() ? 2 : 1
                            border.color: "#ffffff"

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Theme.accent = modelData.c;
                                    Theme.accentLight = modelData.l;
                                    Theme.settingsChanged();
                                }
                            }
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        height: 22
                        radius: 11
                        color: escHov.hovered ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.08)
                        border.width: 1
                        border.color: Theme.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: "ESC"
                            color: Theme.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            font.bold: true
                        }
                        HoverHandler { id: escHov }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Theme.carouselOpen = false
                        }
                    }
                }
            }

            // 3A. Coverflow 3D Circular con superposición simétrica y reflejo
            Item {
                visible: Theme.wallpaperViewerStyle === "carousel"
                width: parent.width
                height: 310

                Rectangle {
                    id: leftArrowBtn
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    z: 30
                    width: 42
                    height: 42
                    radius: 21
                    color: lArrHov.hovered ? Theme.accentSoft : Theme.panelBottom
                    border.width: 1
                    border.color: lArrHov.hovered ? Theme.accent : Theme.borderSubtle

                    Text {
                        anchors.centerIn: parent
                        text: "‹"
                        color: lArrHov.hovered ? Theme.accentLight : Theme.textPrimary
                        font.family: Theme.fontSans
                        font.pixelSize: 22
                        font.bold: true
                    }
                    HoverHandler { id: lArrHov }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: carouselWin.stepLeft()
                    }
                }

                Item {
                    id: coverflowStage
                    anchors.left: leftArrowBtn.right
                    anchors.right: rightArrowBtn.left
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    clip: true

                    Repeater {
                        model: carouselWin.items
                        delegate: Item {
                            required property var modelData
                            required property int index
                            readonly property int n: Math.max(1, carouselWin.items.length)
                            readonly property int rawDiff: (index - carouselWin.currentIndex + n) % n
                            readonly property int rel: rawDiff > n / 2 ? rawDiff - n : rawDiff
                            readonly property int absRel: Math.abs(rel)
                            readonly property bool isCur: rel === 0
                            readonly property bool isActiveWp: Theme.currentWallpaper === modelData.path
                            readonly property bool isVis: absRel <= 2

                            visible: isVis
                            width: 420
                            height: 264
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: -14
                            x: (coverflowStage.width - width) / 2 + rel * 238
                            scale: isCur ? 1.0 : (absRel === 1 ? 0.86 : 0.72)
                            opacity: isCur ? 1.0 : (absRel === 1 ? 0.88 : 0.58)
                            z: 20 - absRel * 5

                            Behavior on x { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                            // Reflejo sutil debajo de cada tarjeta
                            Rectangle {
                                anchors.top: cardFrame.bottom
                                anchors.topMargin: 6
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: cardFrame.width * 0.96
                                height: 38
                                radius: 14
                                opacity: isCur ? 0.24 : 0.12
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: isCur ? Theme.accent : "#ffffff" }
                                    GradientStop { position: 1.0; color: "transparent" }
                                }
                            }

                            ClippingRectangle {
                                id: cardFrame
                                anchors.fill: parent
                                radius: 20
                                color: "#0b1220"
                                border.width: isCur ? 2.5 : 1
                                border.color: isCur ? Theme.accent : (cardMouseHov.hovered ? Theme.accentLight : Qt.rgba(1, 1, 1, 0.16))

                                Rectangle {
                                    visible: modelData.isVideo
                                    anchors.fill: parent
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: Theme.accent }
                                        GradientStop { position: 1.0; color: "#0b172e" }
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰕧"
                                        color: Qt.rgba(1, 1, 1, 0.88)
                                        font.family: Theme.fontMono
                                        font.pixelSize: 40
                                    }
                                }

                                Image {
                                    visible: !modelData.isVideo
                                    anchors.fill: parent
                                    sourceSize: Qt.size(560, 380)
                                    source: modelData.isVideo ? "" : ("file://" + modelData.path)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: 54
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "transparent" }
                                        GradientStop { position: 1.0; color: Qt.rgba(5 / 255, 8 / 255, 16 / 255, 0.90) }
                                    }
                                }

                                Rectangle {
                                    visible: modelData.isVideo || isActiveWp
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    anchors.margins: 12
                                    width: cBadgeTxt.implicitWidth + 16
                                    height: 24
                                    radius: 12
                                    color: Qt.rgba(8 / 255, 13 / 255, 24 / 255, 0.86)
                                    border.width: 1
                                    border.color: isActiveWp ? Theme.accent : Theme.borderSubtle

                                    Text {
                                        id: cBadgeTxt
                                        anchors.centerIn: parent
                                        text: modelData.isVideo ? "▶ LIVE" : "✓ Activo"
                                        color: isActiveWp ? Theme.accentLight : Theme.textPrimary
                                        font.family: Theme.fontSans
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                }

                                Text {
                                    visible: isCur
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    anchors.margins: 14
                                    text: modelData.name
                                    color: Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                            }

                            HoverHandler { id: cardMouseHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (isCur) {
                                        Theme.applyWallpaper(modelData.path);
                                    } else {
                                        carouselWin.currentIndex = index;
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    id: rightArrowBtn
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    z: 30
                    width: 42
                    height: 42
                    radius: 21
                    color: rArrHov.hovered ? Theme.accentSoft : Theme.panelBottom
                    border.width: 1
                    border.color: rArrHov.hovered ? Theme.accent : Theme.borderSubtle

                    Text {
                        anchors.centerIn: parent
                        text: "›"
                        color: rArrHov.hovered ? Theme.accentLight : Theme.textPrimary
                        font.family: Theme.fontSans
                        font.pixelSize: 22
                        font.bold: true
                    }
                    HoverHandler { id: rArrHov }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: carouselWin.stepRight()
                    }
                }
            }

            // 3B. Mosaico en Hexágonos con desplazamiento horizontal tipo carrusel
            Item {
                visible: Theme.wallpaperViewerStyle === "hexagon"
                width: parent.width
                height: 364

                Rectangle {
                    id: hexLeftBtn
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    z: 10
                    width: 38; height: 38; radius: 19
                    visible: hexFlick.contentWidth > hexFlick.width
                    color: hexLHov.hovered ? Theme.accentSoft : Theme.panelBottom
                    border.width: 1; border.color: hexLHov.hovered ? Theme.accent : Theme.borderSubtle
                    Text { anchors.centerIn: parent; text: "‹"; color: Theme.textPrimary; font.pixelSize: 20; font.bold: true }
                    HoverHandler { id: hexLHov }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: carouselWin.stepLeft()
                    }
                }

                Flickable {
                    id: hexFlick
                    anchors.left: hexLeftBtn.visible ? hexLeftBtn.right : parent.left
                    anchors.right: hexRightBtn.visible ? hexRightBtn.left : parent.right
                    anchors.leftMargin: hexLeftBtn.visible ? 10 : 0
                    anchors.rightMargin: hexRightBtn.visible ? 10 : 0
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    contentWidth: Math.max(width, hexGridContainer.implicitWidth)
                    contentHeight: height
                    flickableDirection: Flickable.HorizontalFlick
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Behavior on contentX { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                    Connections {
                        target: carouselWin
                        function onCurrentIndexChanged() {
                            if (Theme.wallpaperViewerStyle !== "hexagon") return;
                            const col = Math.floor(carouselWin.currentIndex / 3);
                            const targetX = hexGridContainer.startX + col * hexGridContainer.stepX - hexFlick.width / 2 + hexGridContainer.hexW / 2;
                            hexFlick.contentX = Math.max(0, Math.min(Math.max(0, hexFlick.contentWidth - hexFlick.width), targetX));
                        }
                    }

                    Item {
                        id: hexGridContainer
                        height: parent.height
                        readonly property int rowsCount: 3
                        readonly property int colsCount: Math.max(1, Math.ceil(carouselWin.items.length / rowsCount))
                        readonly property real hexW: 146
                        readonly property real hexH: 128
                        readonly property real stepX: 154
                        readonly property real stepY: 100
                        readonly property real totalW: colsCount * stepX + (stepX * 0.5)
                        readonly property real startX: Math.max(16, (hexFlick.width - totalW) / 2)
                        implicitWidth: totalW + 32
                        width: Math.max(hexFlick.width, implicitWidth)

                        Canvas {
                            id: hexMask
                            width: hexGridContainer.hexW
                            height: hexGridContainer.hexH
                            visible: false
                            layer.enabled: true
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                const cx = width / 2, cy = height / 2, rx = width / 2 - 4, ry = height / 2 - 4;
                                ctx.beginPath();
                                for (let i = 0; i < 6; i++) {
                                    const ang = (Math.PI / 3) * i - Math.PI / 6;
                                    const px = cx + rx * Math.cos(ang);
                                    const py = cy + ry * Math.sin(ang);
                                    if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
                                }
                                ctx.closePath();
                                ctx.fillStyle = "#ffffff";
                                ctx.fill();
                            }
                        }

                        Repeater {
                            model: carouselWin.items
                            delegate: Item {
                                required property var modelData
                                required property int index
                                readonly property int row: index % hexGridContainer.rowsCount
                                readonly property int col: Math.floor(index / hexGridContainer.rowsCount)
                                readonly property bool isCur: carouselWin.currentIndex === index
                                readonly property bool isAct: Theme.currentWallpaper === modelData.path

                                x: hexGridContainer.startX + col * hexGridContainer.stepX + (row % 2 === 1 ? hexGridContainer.stepX * 0.5 : 0)
                                y: 12 + row * hexGridContainer.stepY
                                width: hexGridContainer.hexW
                                height: hexGridContainer.hexH
                                scale: hexHov.hovered ? 1.09 : (isCur || isAct ? 1.05 : 1.0)
                                z: hexHov.hovered ? 20 : (isCur || isAct ? 10 : 1)
                                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                Image {
                                    id: hexThumb
                                    anchors.fill: parent
                                    source: modelData.isVideo ? "" : ("file://" + modelData.path)
                                    sourceSize: Qt.size(220, 190)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    visible: false
                                    onStatusChanged: borderHex.requestPaint()
                                }

                                MultiEffect {
                                    anchors.fill: parent
                                    source: hexThumb
                                    visible: !modelData.isVideo && hexThumb.status === Image.Ready
                                    maskEnabled: true
                                    maskSource: hexMask
                                }

                                Canvas {
                                    id: borderHex
                                    anchors.fill: parent
                                    property bool activeState: isCur || isAct || hexHov.hovered
                                    onActiveStateChanged: requestPaint()
                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        const cx = width / 2, cy = height / 2, rx = width / 2 - 4, ry = height / 2 - 4;
                                        ctx.beginPath();
                                        for (let i = 0; i < 6; i++) {
                                            const ang = (Math.PI / 3) * i - Math.PI / 6;
                                            const px = cx + rx * Math.cos(ang);
                                            const py = cy + ry * Math.sin(ang);
                                            if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
                                        }
                                        ctx.closePath();
                                        if (modelData.isVideo || hexThumb.status !== Image.Ready) {
                                            ctx.fillStyle = "rgba(18, 24, 40, 0.85)";
                                            ctx.fill();
                                        }
                                        ctx.lineWidth = (isCur || isAct) ? 3 : 1.5;
                                        ctx.strokeStyle = (isCur || isAct || hexHov.hovered)
                                            ? Theme.accent.toString()
                                            : "rgba(255,255,255,0.24)";
                                        ctx.stroke();
                                    }
                                }

                                Rectangle {
                                    visible: isAct
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.topMargin: 12
                                    anchors.rightMargin: 18
                                    width: 20; height: 20; radius: 10
                                    color: Theme.accent
                                    Text { anchors.centerIn: parent; text: "✓"; color: "#090d16"; font.family: Theme.fontMono; font.pixelSize: 10; font.bold: true }
                                }

                                Text {
                                    visible: modelData.isVideo
                                    anchors.centerIn: parent
                                    text: "󰕧"
                                    color: Theme.accentLight
                                    font.family: Theme.fontMono
                                    font.pixelSize: 28
                                }

                                HoverHandler { id: hexHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        carouselWin.currentIndex = index;
                                        Theme.applyWallpaper(modelData.path);
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    id: hexRightBtn
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    z: 10
                    width: 38; height: 38; radius: 19
                    visible: hexFlick.contentWidth > hexFlick.width
                    color: hexRHov.hovered ? Theme.accentSoft : Theme.panelBottom
                    border.width: 1; border.color: hexRHov.hovered ? Theme.accent : Theme.borderSubtle
                    Text { anchors.centerIn: parent; text: "›"; color: Theme.textPrimary; font.pixelSize: 20; font.bold: true }
                    HoverHandler { id: hexRHov }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: carouselWin.stepRight()
                    }
                }
            }

            // 3C. Carrusel Pequeño (HUD horizontal compacto estilo Aura / Cosmic)
            Rectangle {
                visible: Theme.wallpaperViewerStyle === "compact"
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width, 760)
                height: 152
                radius: 22
                color: Theme.panelBottom
                border.width: 1
                border.color: Theme.borderSubtle

                MouseArea { anchors.fill: parent }

                Rectangle {
                    id: cmpLeftBtn
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32; height: 32; radius: 16
                    color: cmpLHov.hovered ? Theme.accentSoft : Qt.rgba(1, 1, 1, 0.08)
                    Text { anchors.centerIn: parent; text: "‹"; color: Theme.textPrimary; font.pixelSize: 18; font.bold: true }
                    HoverHandler { id: cmpLHov }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: carouselWin.stepLeft() }
                }

                ListView {
                    anchors.left: cmpLeftBtn.right
                    anchors.right: cmpRightBtn.left
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    height: 124
                    orientation: ListView.Horizontal
                    spacing: 10
                    clip: true
                    model: carouselWin.items
                    currentIndex: carouselWin.currentIndex
                    highlightMoveDuration: 200
                    preferredHighlightBegin: Math.max(0, (width - 170) / 2)
                    preferredHighlightEnd: Math.min(width, (width + 170) / 2)
                    highlightRangeMode: ListView.ApplyRange

                    delegate: Item {
                        required property var modelData
                        required property int index
                        readonly property bool isCur: carouselWin.currentIndex === index
                        width: isCur ? 174 : 112
                        height: 124
                        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                        ClippingRectangle {
                            anchors.centerIn: parent
                            width: parent.width - 4
                            height: isCur ? 110 : 76
                            radius: 14
                            color: "#0b1220"
                            border.width: isCur ? 2 : 1
                            border.color: isCur ? Theme.accent : (cmpItHov.hovered ? Theme.accentLight : Theme.borderSubtle)
                            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                            Image {
                                anchors.fill: parent
                                source: modelData.isVideo ? "" : ("file://" + modelData.path)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize: Qt.size(220, 140)
                            }
                            Text {
                                visible: modelData.isVideo
                                anchors.centerIn: parent
                                text: "󰕧"
                                color: Theme.accentLight
                                font.family: Theme.fontMono
                                font.pixelSize: 22
                            }
                            HoverHandler { id: cmpItHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (isCur) {
                                        Theme.applyWallpaper(modelData.path);
                                        Theme.carouselOpen = false;
                                    } else {
                                        carouselWin.currentIndex = index;
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    id: cmpRightBtn
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32; height: 32; radius: 16
                    color: cmpRHov.hovered ? Theme.accentSoft : Qt.rgba(1, 1, 1, 0.08)
                    Text { anchors.centerIn: parent; text: "›"; color: Theme.textPrimary; font.pixelSize: 18; font.bold: true }
                    HoverHandler { id: cmpRHov }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: carouselWin.stepRight() }
                }
            }

            // 4. Píldora unificada de ayuda y contador (oculta en modo Pequeño para mantenerlo compacto)
            Rectangle {
                visible: !carouselWin.isCompactMode
                anchors.horizontalCenter: parent.horizontalCenter
                width: hintTxt.implicitWidth + 28
                height: 28
                radius: 14
                color: Theme.panelBottom
                border.width: 1
                border.color: Theme.borderSubtle

                Text {
                    id: hintTxt
                    anchors.centerIn: parent
                    text: "← → navegar  ·  Enter aplicar  ·  " + carouselWin.items.length + " fondos"
                    color: Theme.textSecondary
                    font.family: Theme.fontSans
                    font.pixelSize: 10
                }
            }
        }

        // Menú desplegable de carpetas predefinidas dentro del carrusel
        Rectangle {
            id: presetPopup
            visible: carouselWin.presetOpen
            anchors.horizontalCenter: parent.horizontalCenter
            y: carouselWin.isCompactMode ? Math.max(40, mainCol.y - height - 8) : Math.max(80, (parent.height - 480) / 2 + 52)
            z: 30
            width: 248
            height: carPreCol.implicitHeight + 12
            radius: 16
            color: Theme.panelBottom
            border.width: 1
            border.color: Theme.accent

            Column {
                id: carPreCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 6
                spacing: 3

                Repeater {
                    model: [
                        { label: "󰸉  Aphelio Wallpapers", dir: "/usr/share/aphelio/assets/wallpapers" },
                        { label: "󰉏  Imágenes (~/Imágenes)", dir: "~/Imágenes" },
                        { label: "󰉍  Descargas (~/Descargas)", dir: "~/Descargas" },
                        { label: "󰋩  Fondos del Sistema", dir: "/usr/share/backgrounds" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        width: carPreCol.width
                        height: 30
                        radius: 10
                        color: cpHov.hovered ? Theme.accent : "transparent"

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.label
                            color: cpHov.hovered ? "#090d16" : Theme.textPrimary
                            font.family: Theme.fontSans
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }

                        HoverHandler { id: cpHov }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                carouselWin.presetOpen = false;
                                Theme.setWallpaperFolder(modelData.dir);
                            }
                        }
                    }
                }
            }
        }
    }
}
