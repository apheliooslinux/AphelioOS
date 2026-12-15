import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import ".."
import "../components"

PanelWindow {
    id: bottomDockWin

    visible: Theme.dockEnabled && !Theme.locked

    anchors {
        bottom: true
    }

    implicitWidth: Math.max(600, dockWrap.width + 120)
    implicitHeight: 220
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "aphelio-bottom-dock"

    readonly property bool shouldHide: !dockCtxOpen && ((Theme.dockMode === "hidden" && !dockHover.hovered)
        || (Theme.dockMode === "intellihide" && Theme.openWindows > 0 && !dockHover.hovered && !Theme.launcherOpen && !Theme.settingsOpen && !Theme.taskMgrOpen))
    readonly property bool isDrop: Theme.dockStyle === "drop" || (Theme.dockConcave && Theme.dockMargin === 0)
    readonly property bool isBar: Theme.dockStyle === "bar"

    property bool dockCtxOpen: false
    property real dockCtxX: 0
    property var dockCtxItem: null

    readonly property var pinnedCatalog: ({
        "kitty":    { id: "kitty",    name: "Kitty",         icon: "kitty",            fallback: "utilities-terminal",    cmd: ["kitty"],             match: "kitty" },
        "dolphin":  { id: "dolphin",  name: "Dolphin",       icon: "org.kde.dolphin",  fallback: "system-file-manager",   cmd: ["env", "QT_QPA_PLATFORMTHEME=kde", "QT_STYLE_OVERRIDE=Breeze", "dolphin"],           match: "dolphin" },
        "zen":      { id: "zen",      name: "Zen Browser",   icon: "zen-browser",      fallback: "web-browser",           cmd: ["zen-browser"],       match: "zen" },
        "kate":     { id: "kate",     name: "Kate",          icon: "kate",             fallback: "accessories-text-editor", cmd: ["kate"],            match: "kate" },
        "obsidian": { id: "obsidian", name: "Obsidian",      icon: "obsidian",         fallback: "applications-office",   cmd: ["obsidian"],          match: "obsidian" },
        "btop":     { id: "btop",     name: "Monitor btop",  icon: "btop",             fallback: "applications-system",   cmd: ["kitty", "-e", "btop"], match: "btop" },
        "firefox":  { id: "firefox",  name: "Firefox",       icon: "firefox",          fallback: "web-browser",           cmd: ["firefox"],           match: "firefox" },
        "code":     { id: "code",     name: "VS Code",       icon: "visual-studio-code", fallback: "accessories-text-editor", cmd: ["code"],          match: "code" },
        "spotify":  { id: "spotify",  name: "Spotify",       icon: "spotify",          fallback: "multimedia-player",     cmd: ["spotify"],           match: "spotify" },
        "settings": { id: "settings", name: "Ajustes Shell", icon: "preferences-system", fallback: "emblem-system",       act: "settings",            match: "" }
    })

    readonly property var dockItems: {
        const out = [];
        const covered = {};
        if (Theme.dockShowLauncher) {
            out.push({ id: "launcher", name: "Aplicaciones", icon: "aphelio-os", fallback: "applications-other", directSource: "file:///usr/share/aphelio/assets/aphelio-icon-256.png", act: "launcher", match: "" });
        }
        if (Theme.dockShowPinned && Array.isArray(Theme.dockPinnedApps)) {
            for (let i = 0; i < Theme.dockPinnedApps.length; i++) {
                const entry = Theme.dockPinnedApps[i];
                const def = (typeof entry === "string") ? pinnedCatalog[entry] : entry;
                if (def && def.name) {
                    out.push(def);
                    if (def.match) covered[String(def.match).toLowerCase()] = true;
                    if (def.act === "settings") covered["__settings__"] = true;
                }
            }
        }
        const list = ToplevelManager.toplevels.values;
        for (let i = 0; i < list.length; i++) {
            const tl = list[i];
            const aid = String(tl.appId || "").toLowerCase();
            const ttl = String(tl.title || "").toLowerCase();
            if (!aid) continue;
            // Evitar duplicar "Ajustes — Aphelio OS" (ya cubierto por pinnedCatalog["settings"])
            if ((aid.indexOf("quickshell") !== -1) && ttl.indexOf("ajustes") !== -1) continue;
            let isCov = false;
            for (const mk in covered) {
                if (mk !== "__settings__" && aid.indexOf(mk) !== -1) { isCov = true; break; }
            }
            if (isCov) continue;
            covered[aid] = true;
            let iconName = tl.appId || "application-x-executable";
            if (aid.indexOf("quickshell") !== -1) {
                if (ttl.indexOf("tareas") !== -1) iconName = "utilities-system-monitor";
                else if (ttl.indexOf("captura") !== -1) iconName = "accessories-screenshot";
                else iconName = "aphelio-os";
            }
            out.push({
                id: aid + ":" + i,
                name: tl.title || tl.appId || "Ventana",
                icon: iconName,
                fallback: "application-x-executable",
                cmd: null,
                match: ttl.indexOf("ajustes") !== -1 ? "ajustes" : aid
            });
        }
        if (Theme.settingsOpen && !covered["__settings__"]) {
            out.push(pinnedCatalog["settings"]);
        }
        return out;
    }

    function matchingToplevels(matchKey) {
        if (!matchKey) return [];
        const k = matchKey.toLowerCase();
        const res = [];
        const list = ToplevelManager.toplevels.values;
        for (let i = 0; i < list.length; i++) {
            const tl = list[i];
            const aid = String(tl.appId || "").toLowerCase();
            const ttl = String(tl.title || "").toLowerCase();
            if (aid.indexOf(k) !== -1 || ttl.indexOf(k) !== -1) {
                res.push(tl);
            }
        }
        return res;
    }

    mask: Region {
        item: bottomSensor
        regions: [
            Region { item: dockWrap },
            Region { item: dockCtxMenu }
        ]
    }

    Item {
        id: bottomSensor
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.max(260, dockWrap.width + 64)
        height: 14
    }

    HoverHandler {
        id: dockHover
    }

    // Menú contextual al hacer clic derecho sobre cualquier icono del dock
    Rectangle {
        id: dockCtxMenu
        visible: bottomDockWin.dockCtxOpen && bottomDockWin.dockCtxItem !== null
        x: Math.max(12, Math.min(bottomDockWin.width - width - 12, bottomDockWin.dockCtxX - width / 2))
        anchors.bottom: dockWrap.top
        anchors.bottomMargin: 10
        width: 196
        height: ctxCol.implicitHeight + 16
        radius: 16
        color: Theme.panelBg
        border.width: 1
        border.color: Theme.borderSubtle

        Column {
            id: ctxCol
            anchors.fill: parent
            anchors.margins: 8
            spacing: 4

            Text {
                width: parent.width
                leftPadding: 8
                topPadding: 2
                bottomPadding: 4
                text: bottomDockWin.dockCtxItem ? bottomDockWin.dockCtxItem.name : ""
                color: Theme.accentLight
                font.family: Theme.fontSans
                font.pixelSize: 11
                font.bold: true
                elide: Text.ElideRight
            }

            Rectangle { width: parent.width; height: 1; color: Theme.borderSubtle }

            // Abrir / Nueva ventana
            Rectangle {
                width: parent.width
                height: 30
                radius: 10
                color: c1H.hovered ? Theme.accentSoft : "transparent"
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    text: "󰐊  Abrir / Nueva ventana"
                    color: Theme.textPrimary
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                }
                HoverHandler { id: c1H }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const it = bottomDockWin.dockCtxItem;
                        bottomDockWin.dockCtxOpen = false;
                        if (!it) return;
                        if (it.act === "launcher") { Theme.closePopovers(); Theme.launcherOpen = true; }
                        else if (it.act === "settings") { Theme.closePopovers(); Theme.settingsOpen = true; }
                        else if (it.cmd) { Theme.closePopovers(); Quickshell.execDetached(["env", "-u", "QT_WAYLAND_DISABLE_WINDOWDECORATION"].concat(it.cmd)); }
                    }
                }
            }

            // Enfocar si está abierta
            Rectangle {
                readonly property var wins: bottomDockWin.dockCtxItem ? bottomDockWin.matchingToplevels(bottomDockWin.dockCtxItem.match) : []
                visible: wins.length > 0
                width: parent.width
                height: 30
                radius: 10
                color: c2H.hovered ? Theme.accentSoft : "transparent"
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    text: "󰖯  Enfocar ventana (" + parent.wins.length + ")"
                    color: Theme.textPrimary
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                }
                HoverHandler { id: c2H }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const w = parent.wins;
                        bottomDockWin.dockCtxOpen = false;
                        if (w.length > 0) w[0].activate();
                    }
                }
            }

            // Cerrar todas las ventanas de esta app
            Rectangle {
                readonly property var wins: bottomDockWin.dockCtxItem ? bottomDockWin.matchingToplevels(bottomDockWin.dockCtxItem.match) : []
                visible: wins.length > 0
                width: parent.width
                height: 30
                radius: 10
                color: c3H.hovered ? Qt.rgba(244 / 255, 63 / 255, 94 / 255, 0.25) : "transparent"
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    text: "󰅖  Cerrar (" + parent.wins.length + ")"
                    color: "#fda4af"
                    font.family: Theme.fontSans
                    font.pixelSize: 11
                    font.bold: true
                }
                HoverHandler { id: c3H }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const w = parent.wins;
                        bottomDockWin.dockCtxOpen = false;
                        for (let i = 0; i < w.length; i++) w[i].close();
                    }
                }
            }
        }
    }

    Item {
        id: dockWrap
        height: Theme.dockIconSize + (bottomDockWin.isDrop ? 20 : 16)
        width: dockRow.implicitWidth + (bottomDockWin.isDrop ? 64 : 28)
        scale: Theme.dockScale
        transformOrigin: Item.Bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: bottomDockWin.shouldHide
            ? -(height + 16)
            : (bottomDockWin.isDrop || bottomDockWin.isBar ? 0 : Theme.dockMargin)

        Behavior on anchors.bottomMargin {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }

        // 1. Estilo Gota / Cóncavo inferior (Noctalia)
        Canvas {
            id: dropCanvas
            visible: bottomDockWin.isDrop
            anchors.fill: parent

            property color bgCol: Theme.dockSurfaceColor
            property color accCol: Theme.accent
            property real bgOp: Theme.dockOpacity
            property int rad: Theme.dockRadius
            property real bw: Theme.dockBorderWidth
            onBgColChanged: requestPaint()
            onAccColChanged: requestPaint()
            onBgOpChanged: requestPaint()
            onRadChanged: requestPaint()
            onBwChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                const w = width;
                const h = height;
                const rT = Math.min(h * 0.52, Math.max(6, rad));
                const rB = Math.min(h * 0.48, Math.max(6, rad));

                ctx.beginPath();
                ctx.moveTo(0, h);
                ctx.quadraticCurveTo(rB, h, rB, h - rB);
                ctx.lineTo(rB, rT);
                ctx.quadraticCurveTo(rB, 0, rB + rT, 0);
                ctx.lineTo(w - rB - rT, 0);
                ctx.quadraticCurveTo(w - rB, 0, w - rB, rT);
                ctx.lineTo(w - rB, h - rB);
                ctx.quadraticCurveTo(w - rB, h, w, h);
                ctx.closePath();

                ctx.fillStyle = Qt.rgba(Theme.dockSurfaceColor.r, Theme.dockSurfaceColor.g, Theme.dockSurfaceColor.b, Math.max(0.05, bgOp));
                ctx.fill();

                if (bw > 0.05) {
                    ctx.lineWidth = bw;
                    ctx.strokeStyle = Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.38);
                    ctx.stroke();
                }
            }
        }

        // 2. Estilo Píldora Flotante o Barra Rectangular
        Rectangle {
            visible: !bottomDockWin.isDrop
            anchors.fill: parent
            color: Qt.rgba(Theme.dockSurfaceColor.r, Theme.dockSurfaceColor.g, Theme.dockSurfaceColor.b, Theme.dockOpacity)
            border.width: Theme.dockBorderWidth
            border.color: Theme.borderSubtle
            radius: bottomDockWin.isBar ? 0 : Theme.dockRadius
            topLeftRadius: bottomDockWin.isBar ? 14 : Theme.dockRadius
            topRightRadius: bottomDockWin.isBar ? 14 : Theme.dockRadius
            bottomLeftRadius: bottomDockWin.isBar ? 0 : Theme.dockRadius
            bottomRightRadius: bottomDockWin.isBar ? 0 : Theme.dockRadius
        }

        Row {
            id: dockRow
            anchors.centerIn: parent
            anchors.verticalCenterOffset: bottomDockWin.isDrop ? -2 : 0
            spacing: Theme.dockSpacing

            Repeater {
                model: bottomDockWin.dockItems

                delegate: Item {
                    id: dockDelegate
                    required property var modelData
                    readonly property var openWins: bottomDockWin.matchingToplevels(modelData.match)
                    readonly property int winCount: modelData.act === "settings"
                        ? (Theme.settingsOpen ? 1 : 0)
                        : (modelData.act === "launcher" ? (Theme.launcherOpen ? 1 : 0) : openWins.length)
                    width: Theme.dockIconSize
                    height: Theme.dockIconSize + 8

                    Rectangle {
                        id: iconCard
                        width: Theme.dockIconSize
                        height: Theme.dockIconSize
                        y: itemHover.hovered ? -4 : 0
                        radius: Math.round(Theme.dockIconSize * 0.30)
                        color: (Theme.dockHoverStyle === "border" && itemHover.hovered)
                            ? Qt.rgba(1, 1, 1, 0.14)
                            : "transparent"
                        opacity: Theme.widgetEditMode ? 0.35 : 1.0
                        enabled: !Theme.widgetEditMode
                        border.width: (Theme.dockHoverStyle === "border" && itemHover.hovered) ? 1.5 : 0
                        border.color: Theme.accent
                        scale: itemHover.hovered ? (Theme.dockMagnify ? Theme.dockMagnifyScale : 1.06) : 1.0

                        Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 160 } }

                        IconImage {
                            anchors.centerIn: parent
                            source: modelData.directSource ? modelData.directSource : Quickshell.iconPath(modelData.icon, modelData.fallback)
                            implicitSize: Math.round(Theme.dockIconSize * 0.78)
                            mipmap: true
                        }

                        // Badge numérico de múltiples ventanas abiertas (como Noctalia)
                        Rectangle {
                            visible: dockDelegate.winCount >= 2
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.topMargin: -4
                            anchors.rightMargin: -4
                            width: 16
                            height: 16
                            radius: 8
                            color: Theme.accent
                            Text {
                                anchors.centerIn: parent
                                text: String(dockDelegate.winCount)
                                color: "#090d16"
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                font.bold: true
                            }
                        }
                    }

                    // Puntos indicadores reales debajo de las apps abiertas (1 o 2 puntos como Noctalia)
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        spacing: 3
                        visible: Theme.dockShowDots && dockDelegate.winCount > 0

                        Rectangle {
                            width: 4
                            height: 4
                            radius: 2
                            color: Theme.accentLight
                        }
                        Rectangle {
                            visible: dockDelegate.winCount >= 2
                            width: 4
                            height: 4
                            radius: 2
                            color: Theme.accent
                        }
                    }

                    // Tooltip limpio estilo Noctalia
                    Rectangle {
                        visible: itemHover.hovered && !bottomDockWin.shouldHide && !bottomDockWin.dockCtxOpen
                        anchors.bottom: parent.top
                        anchors.bottomMargin: 12
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: tipText.implicitWidth + 18
                        height: 24
                        radius: 10
                        color: Theme.panelBg
                        border.width: 1
                        border.color: Theme.borderSubtle

                        Text {
                            id: tipText
                            anchors.centerIn: parent
                            text: modelData.name
                            color: Theme.textPrimary
                            font.family: Theme.fontSans
                            font.pixelSize: 10
                            font.bold: true
                        }
                    }

                    HoverHandler { id: itemHover }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: function(m) {
                            if (m.button === Qt.RightButton) {
                                const pt = dockDelegate.mapToItem(bottomDockWin.contentItem, dockDelegate.width / 2, 0);
                                bottomDockWin.dockCtxX = pt.x;
                                bottomDockWin.dockCtxItem = modelData;
                                bottomDockWin.dockCtxOpen = true;
                                return;
                            }
                            bottomDockWin.dockCtxOpen = false;
                            if (modelData.act === "launcher") {
                                const next = !Theme.launcherOpen;
                                Theme.closePopovers();
                                Theme.launcherOpen = next;
                            } else if (modelData.act === "settings") {
                                const next = !Theme.settingsOpen;
                                Theme.closePopovers();
                                Theme.settingsOpen = next;
                            } else if (dockDelegate.winCount > 0) {
                                Theme.closePopovers();
                                const wins = dockDelegate.openWins;
                                let nextIdx = 0;
                                for (let wi = 0; wi < wins.length; wi++) {
                                    if (wins[wi].activated) { nextIdx = (wi + 1) % wins.length; break; }
                                }
                                wins[nextIdx].minimized = false;
                                wins[nextIdx].activate();
                            } else if (modelData.cmd) {
                                Theme.closePopovers();
                                Quickshell.execDetached(["env", "-u", "QT_WAYLAND_DISABLE_WINDOWDECORATION"].concat(modelData.cmd));
                            }
                        }
                    }
                }
            }
        }
    }
}
