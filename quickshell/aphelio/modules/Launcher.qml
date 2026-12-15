import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import ".."

PanelWindow {
    id: launcherWin

    visible: launcherRoot.opacity > 0.01 || Theme.launcherOpen

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Theme.launcherOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "aphelio-launcher"

    property string query: ""
    property string activeCategory: "all"
    property int selectedIndex: 0

    readonly property var featuredActions: [
        { name: "Kitty Terminal",   icon: "kitty",                        fallback: "utilities-terminal",  cat: "system",     act: "cmd",      cmd: ["kitty"], comment: "Terminal GPU rápida" },
        { name: "Archivos",         icon: "org.kde.dolphin",              fallback: "system-file-manager", cat: "system",     act: "cmd",      cmd: ["dolphin"], comment: "Gestor de archivos Dolphin" },
        { name: "Zen Browser",      icon: "zen-browser",                  fallback: "web-browser",         cat: "internet",   act: "cmd",      cmd: ["zen-browser"], comment: "Navegador web privado" },
        { name: "Monitor btop",     icon: "btop",                         fallback: "utilities-system-monitor", cat: "system", act: "cmd",     cmd: ["kitty", "-e", "btop"], comment: "Monitor de recursos" },
        { name: "Administrador de Tareas", icon: "utilities-system-monitor", fallback: "applications-system", cat: "system", act: "taskmgr", cmd: [], comment: "Procesos, CPU, RAM y ventanas" },
        { name: "Ajustes Shell",    icon: "preferences-system",           fallback: "applications-system", cat: "system",     act: "settings", cmd: [], comment: "Personalizar Aphelio OS" },
        { name: "Fondos & Videos",  icon: "preferences-desktop-wallpaper",fallback: "applications-graphics", cat: "utilities", act: "carousel", cmd: [], comment: "Carrusel de wallpapers" },
        { name: "Centro Control",   icon: "configure",                    fallback: "preferences-other",   cat: "system",     act: "cc",       cmd: [], comment: "Red, audio y toggles" },
        { name: "Aphelio Control",  icon: "aphelio-control-center",       fallback: "preferences-system", cat: "system", act: "cmd", cmd: ["aphelio-control-center"], comment: "Hardware, ventiladores y Aura RGB" },
        { name: "Aphelio Store",    icon: "aphelio-store",                fallback: "system-software-install", cat: "system", act: "cmd", cmd: ["aphelio-store"], comment: "Tienda de aplicaciones y juegos" },
        { name: "Aphelio Doctor",   icon: "aphelio-doctor",               fallback: "security-high", cat: "system", act: "cmd", cmd: ["aphelio-doctor"], comment: "Salud, limpieza NVMe y optimización" },
        { name: "Aphelio Connect",  icon: "phone",                        fallback: "network-wireless",         cat: "system", act: "cmd", cmd: ["aphelio-connect"], comment: "Ecosistema móvil-PC y control remoto Wayland" },
        { name: "Editor Kate",      icon: "kate",                         fallback: "accessories-text-editor", cat: "utilities", act: "cmd",   cmd: ["kate"], comment: "Editor de texto y código" },
        { name: "Obsidian",         icon: "obsidian",                     fallback: "applications-office", cat: "utilities",  act: "cmd",      cmd: ["obsidian"], comment: "Notas y conocimiento" },
        { name: "Actualizaciones",  icon: "system-software-update",       fallback: "system-software-install", cat: "system", act: "cmd",    cmd: ["kitty", "-e", "bash", "-c", "sudo pacman -Syu; echo ''; read -p 'Presiona Enter para cerrar...'"], comment: "Actualizar sistema" }
    ]

    function isHiddenClutter(entry) {
        if (!entry || entry.noDisplay) return true;
        const eid = (entry.id || "").toLowerCase();
        if (eid.indexOf("plasma-welcome") !== -1) return true;
        if (eid.startsWith("xfce") || eid.indexOf("xfce4") !== -1) return true;
        if (eid === "kitty" || eid === "org.kde.dolphin" || eid === "zen-browser" || eid === "btop" || eid === "org.kde.kate" || eid === "kate" || eid === "obsidian" || eid === "aphelio-store" || eid === "aphelio-control-center" || eid === "aphelio-doctor" || eid === "aphelio-connect" || eid === "aphelio-shell") return true;
        if (eid.indexOf("gnome-") !== -1 && eid.indexOf("-panel") !== -1) return true;
        if (eid.indexOf("gcm-") !== -1 || eid.indexOf("geoclue") !== -1 || eid.indexOf("cartes-geo") !== -1 || eid.indexOf("breezestyleconfig") !== -1 || eid.indexOf("noctalia") !== -1) return true;
        if (eid === "assistant" || eid === "designer" || eid === "linguist" || eid === "qdbusviewer" || eid === "cups" || eid === "bluetooth-sendto") return true;
        if (eid.indexOf("qv4l2") !== -1 || eid.indexOf("qvidcap") !== -1 || eid.indexOf("bssh") !== -1 || eid.indexOf("bvnc") !== -1 || eid.indexOf("avahi") !== -1 || eid.indexOf("lstopo") !== -1) return true;
        return false;
    }

    function matchesCategory(entry, catId) {
        if (catId === "all") return true;
        const cats = (entry.categories && entry.categories.length) ? Array.from(entry.categories).join(" ").toLowerCase() : "";
        const txt = ((entry.name || "") + " " + (entry.comment || "") + " " + (entry.id || "")).toLowerCase();
        if (catId === "system") {
            return cats.indexOf("system") !== -1 || cats.indexOf("settings") !== -1 || cats.indexOf("terminal") !== -1
                || txt.indexOf("sistema") !== -1 || txt.indexOf("ajuste") !== -1 || txt.indexOf("terminal") !== -1;
        }
        if (catId === "internet") {
            return cats.indexOf("network") !== -1 || cats.indexOf("webbrowser") !== -1 || cats.indexOf("email") !== -1
                || txt.indexOf("browser") !== -1 || txt.indexOf("web") !== -1 || txt.indexOf("red") !== -1;
        }
        if (catId === "utilities") {
            return cats.indexOf("utility") !== -1 || cats.indexOf("accessories") !== -1 || cats.indexOf("office") !== -1 || cats.indexOf("development") !== -1
                || txt.indexOf("editor") !== -1 || txt.indexOf("nota") !== -1 || txt.indexOf("archivo") !== -1;
        }
        if (catId === "multimedia") {
            return cats.indexOf("audiovideo") !== -1 || cats.indexOf("audio") !== -1 || cats.indexOf("video") !== -1 || cats.indexOf("graphics") !== -1
                || txt.indexOf("media") !== -1 || txt.indexOf("mpv") !== -1 || txt.indexOf("vlc") !== -1 || txt.indexOf("imagen") !== -1;
        }
        return true;
    }

    readonly property var filteredApps: {
        const q = query.trim().toLowerCase();
        const result = [];

        for (let i = 0; i < featuredActions.length; i++) {
            const f = featuredActions[i];
            if (activeCategory !== "all" && f.cat !== activeCategory) continue;
            if (q && f.name.toLowerCase().indexOf(q) === -1 && f.comment.toLowerCase().indexOf(q) === -1) continue;
            result.push({
                name: f.name,
                icon: f.icon,
                fallback: f.fallback,
                comment: f.comment,
                cat: f.cat,
                isFeatured: true,
                act: f.act,
                cmd: f.cmd,
                entry: null
            });
        }

        const sys = [...DesktopEntries.applications.values].filter(a => !isHiddenClutter(a));
        sys.sort((a, b) => a.name.localeCompare(b.name));
        for (let i = 0; i < sys.length; i++) {
            const a = sys[i];
            if (!matchesCategory(a, activeCategory)) continue;
            if (q && a.name.toLowerCase().indexOf(q) === -1 && !(a.comment && a.comment.toLowerCase().indexOf(q) !== -1)) continue;
            result.push({
                name: a.name,
                icon: a.icon,
                fallback: "applications-other",
                comment: (a.comment && a.comment.length > 0) ? a.comment : "Aplicación instalada en Aphelio OS",
                cat: activeCategory === "all" ? "app" : activeCategory,
                isFeatured: false,
                act: "entry",
                cmd: [],
                entry: a
            });
        }
        return result;
    }

    onQueryChanged: selectedIndex = 0
    onActiveCategoryChanged: selectedIndex = 0

    onVisibleChanged: {
        if (visible) {
            query = "";
            activeCategory = "all";
            selectedIndex = 0;
            searchInput.text = "";
            searchInput.forceActiveFocus();
        }
    }

    function executeItem(item) {
        if (!item) return;
        if (item.act === "entry" && item.entry) {
            Theme.launcherOpen = false;
            item.entry.execute();
        } else if (item.act === "cmd") {
            Theme.launcherOpen = false;
            Quickshell.execDetached(["env", "-u", "QT_WAYLAND_DISABLE_WINDOWDECORATION", "QT_QPA_PLATFORMTHEME=kde", "QT_STYLE_OVERRIDE=Breeze"].concat(item.cmd));
        } else if (item.act === "settings") {
            Theme.closePopovers();
            Theme.settingsOpen = true;
        } else if (item.act === "taskmgr") {
            Theme.closePopovers();
            Theme.taskMgrOpen = true;
        } else if (item.act === "carousel") {
            Theme.closePopovers();
            Theme.carouselOpen = true;
        } else if (item.act === "cc") {
            Theme.closePopovers();
            Theme.ccOpen = true;
        }
    }

    function launchSelected() {
        if (filteredApps.length > 0) {
            const idx = Math.max(0, Math.min(filteredApps.length - 1, selectedIndex));
            executeItem(filteredApps[idx]);
        }
    }

    Item {
        id: launcherRoot
        anchors.fill: parent
        opacity: Theme.launcherOpen ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        // Fondo borroso ligero SOLO para el lanzador principal ("modern")
        Rectangle {
            anchors.fill: parent
            visible: Theme.launcherStyle === "modern"
            color: Qt.rgba(6 / 255, 9 / 255, 18 / 255, 0.88)
        }

        Item {
            anchors.fill: parent
            visible: Theme.launcherStyle === "modern" && !Theme.isVideoFile(Theme.currentWallpaper) && launchBgWall.status === Image.Ready
            layer.enabled: true

            Image {
                id: launchBgWall
                anchors.fill: parent
                sourceSize: Qt.size(240, 135)
                smooth: true
                visible: false
                source: Theme.isVideoFile(Theme.currentWallpaper) ? "" : ("file://" + Theme.currentWallpaper)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }

            MultiEffect {
                anchors.fill: launchBgWall
                source: launchBgWall
                blurEnabled: true
                blur: 0.85
                blurMax: 18
                autoPaddingEnabled: false
            }
        }

        Rectangle {
            anchors.fill: parent
            visible: Theme.launcherStyle === "modern"
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.72) }
                GradientStop { position: 0.5; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) }
                GradientStop { position: 1.0; color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.84) }
            }
        }

        // Clic fuera del bloque central cierra el menú
        MouseArea {
            anchors.fill: parent
            onClicked: Theme.launcherOpen = false
        }

        Item {
            id: centerBox
            visible: Theme.launcherStyle === "modern"
            anchors.centerIn: parent
            width: Math.min(parent.width - 56, 920)
            height: centerCol.implicitHeight + 44
            scale: Theme.launcherOpen ? 1.0 : 0.96

            Behavior on scale {
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
            }

            // Halo luminoso sutil detrás de la tarjeta principal
            Rectangle {
                anchors.fill: parent
                anchors.margins: -6
                radius: 34
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
            }

            // Tarjeta principal cristalina con borde de acento
            Rectangle {
                anchors.fill: parent
                radius: 28
                color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.78)
                border.width: 1.5
                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.48)
            }

            MouseArea {
                anchors.fill: parent
            }

            // Estrellitas sutiles lejanas en el fondo del menú de aplicaciones
            Canvas {
                anchors.fill: parent
                opacity: 0.5
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    let h = 146527931;
                    for (let i = 0; i < 48; i++) {
                        h = Math.imul(h ^ (i * 89 + 23), 16777619) >>> 0;
                        const sx = (h % 1000) / 1000.0 * width;
                        h = Math.imul(h ^ (i * 41 + 67), 16777619) >>> 0;
                        const sy = (h % 1000) / 1000.0 * height;
                        const r = (i % 6 === 0) ? 1.3 : 0.8;
                        ctx.fillStyle = (i % 8 === 0) ? "rgba(52, 211, 153, 0.55)" : "rgba(244, 244, 245, 0.34)";
                        ctx.beginPath();
                        ctx.arc(sx, sy, r, 0, Math.PI * 2);
                        ctx.fill();
                    }
                }
            }

            Column {
                id: centerCol
                anchors.centerIn: parent
                width: parent.width - 44
                spacing: 14

                // 1. Barra de búsqueda estilo píldora
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width, 620)
                    height: 48
                    radius: 24
                    color: Qt.rgba(12 / 255, 18 / 255, 32 / 255, 0.90)
                    border.width: 1
                    border.color: searchInput.activeFocus ? Theme.accent : Theme.borderSubtle

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 14
                        spacing: 10

                        Text {
                            Layout.alignment: Qt.AlignVCenter
                            text: "󰍉"
                            color: Theme.accent
                            font.family: Theme.fontMono
                            font.pixelSize: 17
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            color: Theme.textPrimary
                            font.family: Theme.fontSans
                            font.pixelSize: 13
                            clip: true
                            onTextChanged: launcherWin.query = text
                            Keys.onEscapePressed: Theme.launcherOpen = false
                            Keys.onRightPressed: function(event) {
                                if (cursorPosition === text.length && launcherWin.filteredApps.length > 0) {
                                    launcherWin.selectedIndex = Math.min(launcherWin.filteredApps.length - 1, launcherWin.selectedIndex + 1);
                                    appGrid.positionViewAtIndex(launcherWin.selectedIndex, GridView.Contain);
                                } else {
                                    event.accepted = false;
                                }
                            }
                            Keys.onLeftPressed: function(event) {
                                if (cursorPosition === 0 && launcherWin.filteredApps.length > 0) {
                                    launcherWin.selectedIndex = Math.max(0, launcherWin.selectedIndex - 1);
                                    appGrid.positionViewAtIndex(launcherWin.selectedIndex, GridView.Contain);
                                } else {
                                    event.accepted = false;
                                }
                            }
                            Keys.onDownPressed: {
                                if (launcherWin.filteredApps.length > 0) {
                                    launcherWin.selectedIndex = Math.min(launcherWin.filteredApps.length - 1, launcherWin.selectedIndex + 4);
                                    appGrid.positionViewAtIndex(launcherWin.selectedIndex, GridView.Contain);
                                }
                            }
                            Keys.onUpPressed: {
                                if (launcherWin.filteredApps.length > 0) {
                                    launcherWin.selectedIndex = Math.max(0, launcherWin.selectedIndex - 4);
                                    appGrid.positionViewAtIndex(launcherWin.selectedIndex, GridView.Contain);
                                }
                            }
                            Keys.onReturnPressed: launcherWin.launchSelected()
                            Keys.onEnterPressed: launcherWin.launchSelected()

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Buscar aplicaciones en Aphelio OS..."
                                color: Theme.textMuted
                                font.family: Theme.fontSans
                                font.pixelSize: 13
                                visible: searchInput.text.length === 0
                            }
                        }

                        Rectangle {
                            Layout.alignment: Qt.AlignVCenter
                            implicitWidth: cntTxt.implicitWidth + 12
                            implicitHeight: 22
                            radius: 11
                            color: Theme.accentSoft
                            Text {
                                id: cntTxt
                                anchors.centerIn: parent
                                text: launcherWin.filteredApps.length + " apps"
                                color: Theme.accentLight
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }

                        Rectangle {
                            Layout.alignment: Qt.AlignVCenter
                            implicitWidth: 34
                            implicitHeight: 22
                            radius: 11
                            color: escHov.hovered ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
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
                                onClicked: Theme.launcherOpen = false
                            }
                        }
                    }
                }

                // 2. Filtros de categorías con iconos
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8

                    Repeater {
                        model: [
                            { id: "all",        ico: "󰀻", label: "Todas" },
                            { id: "system",     ico: "󰒓", label: "Sistema" },
                            { id: "internet",   ico: "󰖟", label: "Internet" },
                            { id: "utilities",  ico: "󰏗", label: "Utilidades" },
                            { id: "multimedia", ico: "󰎈", label: "Multimedia" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isAct: launcherWin.activeCategory === modelData.id
                            height: 30
                            width: catRow.implicitWidth + 24
                            radius: 15
                            color: isAct ? Theme.accent : (catHov.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(12 / 255, 18 / 255, 32 / 255, 0.82))
                            border.width: 1
                            border.color: isAct ? Theme.accentLight : Theme.borderSubtle

                            Row {
                                id: catRow
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.ico
                                    color: isAct ? "#090d16" : Theme.accent
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label
                                    color: isAct ? "#090d16" : Theme.textSecondary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }
                            HoverHandler { id: catHov }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    launcherWin.activeCategory = modelData.id;
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }

                // 3. Vista Split Pro: Cuadrícula 4 columnas + Inspector lateral
                Row {
                    width: parent.width
                    height: 368
                    spacing: 16

                    GridView {
                        id: appGrid
                        width: parent.width - 252
                        height: parent.height
                        cellWidth: width / 4
                        cellHeight: 116
                        clip: true
                        model: launcherWin.filteredApps

                    delegate: Item {
                        required property var modelData
                        required property int index
                        readonly property bool isSel: index === launcherWin.selectedIndex
                        width: GridView.view.cellWidth
                        height: GridView.view.cellHeight

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 6
                            radius: 18
                            color: (isSel || appHover.hovered)
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                                : Qt.rgba(14 / 255, 20 / 255, 35 / 255, 0.78)
                            border.width: (isSel || appHover.hovered) ? 1.5 : 1
                            border.color: (isSel || appHover.hovered) ? Theme.accent : Theme.borderSubtle
                            scale: appHover.hovered ? 1.03 : 1.0

                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                            Column {
                                anchors.centerIn: parent
                                width: parent.width - 18
                                spacing: 9

                                IconImage {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    source: Quickshell.iconPath(modelData.icon, modelData.fallback)
                                    implicitSize: 44
                                    mipmap: true
                                }

                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: modelData.name
                                    color: Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 11
                                    font.weight: isSel ? Font.Bold : Font.Medium
                                    elide: Text.ElideRight
                                }
                            }

                            HoverHandler {
                                id: appHover
                                onHoveredChanged: {
                                    if (hovered) launcherWin.selectedIndex = index;
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: launcherWin.executeItem(modelData)
                            }
                        }
                    }
                    } // end appGrid

                    // Panel lateral de vista previa / inspector de aplicación
                    Rectangle {
                        id: previewPane
                        width: 236
                        height: parent.height
                        radius: 20
                        color: Qt.rgba(12 / 255, 18 / 255, 32 / 255, 0.85)
                        border.width: 1
                        border.color: Theme.borderSubtle

                        readonly property var selItem: (launcherWin.filteredApps.length > 0)
                            ? launcherWin.filteredApps[Math.max(0, Math.min(launcherWin.filteredApps.length - 1, launcherWin.selectedIndex))]
                            : null

                        Column {
                            anchors.fill: parent
                            anchors.margins: 18
                            spacing: 12
                            visible: previewPane.selItem !== null

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 84
                                height: 84
                                radius: 22
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                                border.width: 1
                                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                                IconImage {
                                    anchors.centerIn: parent
                                    source: previewPane.selItem ? Quickshell.iconPath(previewPane.selItem.icon, previewPane.selItem.fallback) : ""
                                    implicitSize: 54
                                    mipmap: true
                                }
                            }

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: previewPane.selItem ? previewPane.selItem.name : ""
                                color: Theme.textPrimary
                                font.family: Theme.fontSans
                                font.pixelSize: 15
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                height: 22
                                width: pCatTxt.implicitWidth + 16
                                radius: 11
                                color: Theme.accentSoft
                                Text {
                                    id: pCatTxt
                                    anchors.centerIn: parent
                                    text: previewPane.selItem ? (previewPane.selItem.isFeatured ? "★ Recomendada" : previewPane.selItem.cat.toUpperCase()) : ""
                                    color: Theme.accentLight
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }

                            Text {
                                width: parent.width
                                height: 56
                                horizontalAlignment: Text.AlignHCenter
                                text: previewPane.selItem ? previewPane.selItem.comment : ""
                                color: Theme.textMuted
                                font.family: Theme.fontSans
                                font.pixelSize: 11
                                wrapMode: Text.WordWrap
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                width: parent.width
                                height: 38
                                radius: 14
                                color: openBtnHov.hovered ? Theme.accentLight : Theme.accent
                                Text {
                                    anchors.centerIn: parent
                                    text: "Abrir aplicación  ↵"
                                    color: "#090d16"
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                                HoverHandler { id: openBtnHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: launcherWin.launchSelected()
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 1
                                color: Theme.borderSubtle
                            }

                            // Accesos rápidos del sistema
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 8
                                Repeater {
                                    model: [
                                        { ico: "󰒓", tip: "Ajustes", act: "settings" },
                                        { ico: "󰌾", tip: "Bloquear", act: "lock" },
                                        { ico: "󰆍", tip: "Terminal", act: "term" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: 34
                                        height: 34
                                        radius: 17
                                        color: sBtnHov.hovered ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.06)
                                        border.width: 1
                                        border.color: Theme.borderSubtle
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.ico
                                            color: Theme.textPrimary
                                            font.family: Theme.fontMono
                                            font.pixelSize: 14
                                        }
                                        HoverHandler { id: sBtnHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Theme.closePopovers();
                                                if (modelData.act === "settings") Theme.settingsOpen = true;
                                                else if (modelData.act === "taskmgr") Theme.taskMgrOpen = true;
                                                else if (modelData.act === "lock") Theme.locked = true;
                                                else Quickshell.execDetached(["kitty"]);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                } // end Split Row

                // 4. Ayuda rápida inferior
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: lHintTxt.implicitWidth + 24
                    height: 26
                    radius: 13
                    color: Qt.rgba(12 / 255, 18 / 255, 32 / 255, 0.80)
                    border.width: 1
                    border.color: Theme.borderSubtle

                    Text {
                        id: lHintTxt
                        anchors.centerIn: parent
                        text: "← ↑ ↓ → navegar • Enter abrir • ESC cerrar"
                        color: Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                    }
                }
            }
        }

        // MODO 2: TRADICIONAL (lista clásica compacta con búsqueda arriba y categorías)
        Rectangle {
            id: traditionalBox
            visible: Theme.launcherStyle === "traditional"
            anchors.bottom: Theme.barPosition === "bottom" ? parent.bottom : undefined
            anchors.left: (Theme.barPosition === "bottom" && Theme.layoutProfile === "windows") ? parent.left : undefined
            anchors.centerIn: Theme.barPosition === "bottom" ? undefined : parent
            anchors.horizontalCenter: (Theme.barPosition === "bottom" && Theme.layoutProfile !== "windows") ? parent.horizontalCenter : undefined
            anchors.bottomMargin: Theme.barHeight + 10
            anchors.leftMargin: 10
            width: Math.min(parent.width - 80, 500)
            height: Math.min(parent.height - Theme.barHeight - 28, 560)
            radius: Theme.layoutProfile === "windows" ? 14 : 22
            color: Theme.layoutProfile === "windows"
                ? Qt.rgba(Math.min(1, Theme.surfaceBase.r + 0.03), Math.min(1, Theme.surfaceBase.g + 0.03), Math.min(1, Theme.surfaceBase.b + 0.04), 0.98)
                : Theme.panelBottom
            border.width: 1
            border.color: Theme.borderSubtle
            scale: Theme.launcherOpen ? 1.0 : 0.96
            transform: Translate {
                y: Theme.barPosition === "bottom" ? (Theme.launcherOpen ? 0 : 28) : 0
                Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            MouseArea { anchors.fill: parent }

            Column {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                // Buscador superior
                Rectangle {
                    width: parent.width
                    height: 44
                    radius: 14
                    color: Qt.rgba(0, 0, 0, 0.28)
                    border.width: tradInput.activeFocus ? 2 : 1
                    border.color: tradInput.activeFocus ? Theme.accent : Theme.borderSubtle

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 10
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "󰍉"; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: 16 }
                        TextInput {
                            id: tradInput
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 30
                            color: Theme.textPrimary
                            font.family: Theme.fontSans
                            font.pixelSize: 13
                            clip: true
                            text: launcherWin.query
                            onTextChanged: { if (launcherWin.query !== text) { launcherWin.query = text; launcherWin.selectedIndex = 0; } }
                            Keys.onEscapePressed: Theme.launcherOpen = false
                            Keys.onReturnPressed: launcherWin.launchSelected()
                            Keys.onDownPressed: launcherWin.selectedIndex = Math.min(launcherWin.filteredApps.length - 1, launcherWin.selectedIndex + 1)
                            Keys.onUpPressed: launcherWin.selectedIndex = Math.max(0, launcherWin.selectedIndex - 1)
                            focus: Theme.launcherOpen && Theme.launcherStyle === "traditional"

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: "Buscar aplicación..."
                                color: Theme.textMuted
                                font.family: Theme.fontSans
                                font.pixelSize: 13
                                visible: tradInput.text.length === 0
                            }
                        }
                    }
                }

                // Lista tradicional de aplicaciones
                ListView {
                    width: parent.width
                    height: parent.height - 96
                    clip: true
                    spacing: 4
                    model: launcherWin.filteredApps
                    currentIndex: launcherWin.selectedIndex

                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        readonly property bool isSel: launcherWin.selectedIndex === index
                        width: ListView.view.width - 4
                        height: 48
                        radius: 12
                        color: isSel ? Theme.accent : (trRowHov.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent")

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 12

                            IconImage {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 28; height: 28
                                source: Quickshell.iconPath(modelData.icon, modelData.fallback || "application-x-executable")
                                asynchronous: true
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 44
                                Text {
                                    width: parent.width; elide: Text.ElideRight
                                    text: modelData.name
                                    color: isSel ? "#090d16" : Theme.textPrimary
                                    font.family: Theme.fontSans; font.pixelSize: 13; font.bold: true
                                }
                                Text {
                                    width: parent.width; elide: Text.ElideRight
                                    text: modelData.comment || ""
                                    color: isSel ? "#1e293b" : Theme.textMuted
                                    font.family: Theme.fontSans; font.pixelSize: 10
                                    visible: text.length > 0
                                }
                            }
                        }
                        HoverHandler { id: trRowHov; onHoveredChanged: if (hovered) launcherWin.selectedIndex = index }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: launcherWin.executeItem(modelData) }
                    }
                }

                // Barra inferior de categorías rápidas
                Row {
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: [
                            { id: "all", label: "Todas" },
                            { id: "system", label: "Sistema" },
                            { id: "internet", label: "Internet" },
                            { id: "utilities", label: "Utilidades" },
                            { id: "multimedia", label: "Media" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool act: launcherWin.activeCategory === modelData.id
                            width: tcLbl.implicitWidth + 18
                            height: 28; radius: 14
                            color: act ? Theme.accent : Qt.rgba(1, 1, 1, 0.06)
                            Text { id: tcLbl; anchors.centerIn: parent; text: modelData.label; color: act ? "#090d16" : Theme.textSecondary; font.pixelSize: 11; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { launcherWin.activeCategory = modelData.id; launcherWin.selectedIndex = 0; } }
                        }
                    }
                }
            }
        }

        // MODO 3: PANEL CON WALLPAPER (estilo Lexx arch+hyprland)
        Rectangle {
            id: panelBox
            visible: Theme.launcherStyle === "panel"
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, 900)
            height: Math.min(parent.height - 96, 540)
            radius: 24
            color: Theme.panelBottom
            border.width: 1
            border.color: Theme.borderSubtle
            scale: Theme.launcherOpen ? 1.0 : 0.96
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            MouseArea { anchors.fill: parent }

            Row {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 14

                // Lado izquierdo: Rail de acciones + Preview del Wallpaper
                ClippingRectangle {
                    width: parent.width * 0.54
                    height: parent.height
                    radius: 18
                    color: "#0b1220"
                    border.width: 1
                    border.color: Theme.borderSubtle

                    Image {
                        anchors.fill: parent
                        source: Theme.isVideoFile(Theme.currentWallpaper) ? "" : ("file://" + Theme.currentWallpaper)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.15) }
                            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.65) }
                        }
                    }

                    // Rail flotante de acciones rápidas a la izquierda
                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: 44
                        height: 188
                        radius: 22
                        color: Qt.rgba(10 / 255, 14 / 255, 24 / 255, 0.80)
                        border.width: 1
                        border.color: Theme.borderSubtle

                        Column {
                            anchors.centerIn: parent
                            spacing: 10
                            Repeater {
                                model: [
                                    { glyph: "󰒓", act: "settings" },
                                    { glyph: "󰸉", act: "carousel" },
                                    { glyph: "󰌾", act: "lock" },
                                    { glyph: "󰐥", act: "power" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    width: 32; height: 32; radius: 16
                                    color: pRailHov.hovered ? Theme.accent : Qt.rgba(1, 1, 1, 0.08)
                                    Text { anchors.centerIn: parent; text: modelData.glyph; color: pRailHov.hovered ? "#090d16" : Theme.textPrimary; font.family: Theme.fontMono; font.pixelSize: 15 }
                                    HoverHandler { id: pRailHov }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Theme.launcherOpen = false;
                                            if (modelData.act === "settings") Theme.settingsOpen = true;
                                            else if (modelData.act === "carousel") Theme.carouselOpen = true;
                                            else if (modelData.act === "lock") Theme.locked = true;
                                            else if (modelData.act === "power") Quickshell.execDetached(["systemctl", "poweroff"]);
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Pie con nombre del sistema
                    Text {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.margins: 16
                        text: "Aphelio OS • " + Theme.cleanWallName(Theme.currentWallpaper)
                        color: Theme.textPrimary
                        font.family: Theme.fontSans
                        font.pixelSize: 12
                        font.bold: true
                    }
                }

                // Lado derecho: Buscador + Lista limpia de Apps
                Column {
                    width: parent.width * 0.46 - 14
                    height: parent.height
                    spacing: 10

                    Rectangle {
                        width: parent.width
                        height: 42
                        radius: 14
                        color: Qt.rgba(0, 0, 0, 0.28)
                        border.width: panInput.activeFocus ? 2 : 1
                        border.color: panInput.activeFocus ? Theme.accent : Theme.borderSubtle

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8
                            Text { anchors.verticalCenter: parent.verticalCenter; text: "󰍉"; color: Theme.accent; font.family: Theme.fontMono; font.pixelSize: 15 }
                            TextInput {
                                id: panInput
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 26
                                color: Theme.textPrimary
                                font.family: Theme.fontSans
                                font.pixelSize: 12
                                clip: true
                                text: launcherWin.query
                                onTextChanged: { if (launcherWin.query !== text) { launcherWin.query = text; launcherWin.selectedIndex = 0; } }
                                Keys.onEscapePressed: Theme.launcherOpen = false
                                Keys.onReturnPressed: launcherWin.launchSelected()
                                Keys.onDownPressed: launcherWin.selectedIndex = Math.min(launcherWin.filteredApps.length - 1, launcherWin.selectedIndex + 1)
                                Keys.onUpPressed: launcherWin.selectedIndex = Math.max(0, launcherWin.selectedIndex - 1)
                                focus: Theme.launcherOpen && Theme.launcherStyle === "panel"

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Buscar..."
                                    color: Theme.textMuted
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    visible: panInput.text.length === 0
                                }
                            }
                        }
                    }

                    ListView {
                        width: parent.width
                        height: parent.height - 52
                        clip: true
                        spacing: 4
                        model: launcherWin.filteredApps
                        currentIndex: launcherWin.selectedIndex

                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool isSel: launcherWin.selectedIndex === index
                            width: ListView.view.width - 4
                            height: 42
                            radius: 12
                            color: isSel ? Theme.accent : (pnRowHov.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent")

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10

                                IconImage {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 24; height: 24
                                    source: Quickshell.iconPath(modelData.icon, modelData.fallback || "application-x-executable")
                                    asynchronous: true
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 36
                                    elide: Text.ElideRight
                                    text: modelData.name
                                    color: isSel ? "#090d16" : Theme.textPrimary
                                    font.family: Theme.fontSans
                                    font.pixelSize: 12
                                    font.bold: isSel
                                }
                            }
                            HoverHandler { id: pnRowHov; onHoveredChanged: if (hovered) launcherWin.selectedIndex = index }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: launcherWin.executeItem(modelData) }
                        }
                    }
                }
            }
        }
    }
}
