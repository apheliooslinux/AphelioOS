pragma Singleton

import QtQuick
import Quickshell

QtObject {
    id: theme

    // Opacidades y cristal configurables
    property real glassOpacity: 0.62
    readonly property real panelOpacity: Math.min(0.96, glassOpacity + 0.24)

    // Paleta dinámica adaptativa al wallpaper (Material-You)
    property color surfaceBase: "#0a0e18"
    property string customBarColor: ""
    property string customDockColor: ""
    readonly property color barSurfaceColor: (customBarColor && customBarColor.length > 0) ? Qt.color(customBarColor) : surfaceBase
    readonly property color dockSurfaceColor: (customDockColor && customDockColor.length > 0) ? Qt.color(customDockColor) : surfaceBase
    property color accent: "#38bdf8"
    property color accentLight: "#bae6fd"
    property color textPrimary: "#f8fafc"
    property color textSecondary: "#cbd5e1"
    property color textMuted: "#94a3b8"

    Behavior on surfaceBase { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on accent { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on accentLight { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on textPrimary { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on textSecondary { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on textMuted { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }

    readonly property color glassBg: Qt.rgba(surfaceBase.r, surfaceBase.g, surfaceBase.b, glassOpacity)
    readonly property color glassTop: Qt.rgba(Math.min(1, surfaceBase.r + 0.03), Math.min(1, surfaceBase.g + 0.03), Math.min(1, surfaceBase.b + 0.05), Math.min(0.96, glassOpacity + 0.08))
    readonly property color glassBottom: Qt.rgba(surfaceBase.r, surfaceBase.g, surfaceBase.b, Math.min(0.96, glassOpacity + 0.04))
    readonly property color panelBg: Qt.rgba(surfaceBase.r, surfaceBase.g, surfaceBase.b, panelOpacity)
    readonly property color panelTop: Qt.rgba(Math.min(1, surfaceBase.r + 0.025), Math.min(1, surfaceBase.g + 0.025), Math.min(1, surfaceBase.b + 0.045), panelOpacity)
    readonly property color panelBottom: Qt.rgba(surfaceBase.r, surfaceBase.g, surfaceBase.b, Math.min(0.98, panelOpacity + 0.06))
    readonly property color specularLine: Qt.rgba(1, 1, 1, 0.16)
    readonly property color cardBg: Qt.rgba(1, 1, 1, 0.045)
    readonly property color cardHoverBg: Qt.rgba(1, 1, 1, 0.085)
    readonly property color borderSubtle: Qt.rgba(accent.r * 0.4 + 0.6, accent.g * 0.4 + 0.6, accent.b * 0.4 + 0.6, 0.14)
    readonly property color accentSoft: Qt.rgba(accent.r, accent.g, accent.b, 0.16)
    readonly property color accentGlow: Qt.rgba(accent.r, accent.g, accent.b, 0.30)

    function applyPalette(pal) {
        if (!pal) return;
        customBarColor = "";
        customDockColor = "";
        if (pal.accent) accent = pal.accent;
        if (pal.accentLight) accentLight = pal.accentLight;
        if (pal.surfaceBase) surfaceBase = pal.surfaceBase;
        if (pal.textPrimary) textPrimary = pal.textPrimary;
        if (pal.textSecondary) textSecondary = pal.textSecondary;
        if (pal.textMuted) textMuted = pal.textMuted;
    }

    readonly property int radiusPill: 22
    readonly property int radiusPanel: 28

    readonly property string fontSans: "Inter Variable"
    readonly property string fontMono: "JetBrainsMono Nerd Font Mono"

    // Estado de popovers y ventanas flotantes
    property bool ccOpen: false
    property bool hubOpen: false
    property bool leftDrawerOpen: false
    property string leftDrawerTab: "draw"
    property bool launcherOpen: false
    property bool settingsOpen: false
    property bool welcomeOpen: false
    property bool firstBootDone: false
    property bool screenshotEditorOpen: false
    property string screenshotPath: ""
    property bool screenshotFlash: false
    property string activeCompositor: "labwc"
    property string bigBangPhase: Quickshell.env("APHELIO_BIGBANG_IN") === "1" ? "explode" : "none"   // "none" | "implode" | "explode"
    property string pendingCompositor: ""
    property bool taskMgrOpen: false
    property bool ctxMenuOpen: false
    property real ctxMenuX: 0
    property real ctxMenuY: 0
    property bool carouselOpen: false
    property bool overviewOpen: false
    property bool snapOpen: false
    property bool folderPickerActive: false
    property bool locked: Quickshell.env("APHELIO_START_LOCKED") === "1"

    // Configuración de Barra, Dock, Ventanas, Pantalla y Bloqueo
    property string layoutProfile: "aphelio" // aphelio | windows
    property var savedAphelioProfile: null
    property string barStyle: "pills"       // pills | drop | floating | rectangular | compact | minimal | trapezoid | split | notch_center | ribbon | arc | hud
    property string barPosition: "top"      // top | bottom
    property int barHeight: 46              // 34..58
    property int barMargin: 12              // 0..24
    property int barWidthPct: 100           // 50..100
    property real barIconScale: 1.0         // 0.8..1.25
    property bool barAutohide: false
    property bool barItemBubbles: true
    property string barWorkspaceStyle: "pills" // pills | circles | dots | roman | blocks
    property bool barShowBrand: true
    property bool barShowWorkspaces: true
    property bool barShowWindowTitle: true
    property bool barShowOverview: true
    property bool barShowSnap: true
    property bool barShowClock: true
    property bool barShowMedia: true
    property bool barShowWinCount: true
    property bool barShowUpdates: true
    property bool barShowWayland: true
    property bool barShowSystem: true
    property bool barShowTray: true

    property bool dockEnabled: true
    property string dockMode: "intellihide"
    property string dockStyle: "drop"       // drop | pill | bar
    property bool dockShowPinned: false
    property bool dockShowLauncher: true
    property var dockPinnedApps: ["kitty", "dolphin", "zen", "kate", "obsidian", "btop", "settings"]
    property real dockScale: 1.0
    property int dockIconSize: 32           // 26..54
    property int dockMargin: 0              // 0..24
    property int dockSpacing: 8             // 2..20
    property int dockRadius: 24             // 0..32
    property bool dockConcave: true
    property real dockBorderWidth: 0.0      // 0..4
    property real dockOpacity: 0.88         // 0..1
    property bool dockShowDots: true
    property bool dockMagnify: true
    property real dockMagnifyScale: 1.35    // 1.0..1.7
    property string dockHoverStyle: "magnify" // magnify | border
    property bool naturalScroll: false
    property bool screenCornersEnabled: false
    property int screenCornerRadius: 24
    property string wallFitMode: "fill"     // center | fill | fit | stretch
    property int menuRadius: 24             // 10..32
    property int cornerRadius: 14

    property int screenTempK: 6500          // 2800..7500
    property bool oledBlack: false
    property real animScale: 1.0            // 0.0 (off), 0.6 (fast), 1.0 (normal), 1.4 (smooth)
    property bool desktopClockEnabled: true
    property bool lockClock24h: true
    property bool lockClockAccent: false
    property string lockClockStyle: "bold"  // bold | mono | minimal
    property bool lockShowSeconds: true
    property bool lockShowMedia: true
    property real lockBlurIntensity: 0.85
    property real lockTintIntensity: 0.45
    property bool lockDnd: false
    property int lockGraceSec: 0
    property int idleLockMin: 5
    property bool lockOnBoot: true
    signal idleConfigChanged()
    signal screenshotRequested()
    signal switchCompositorRequested(string targetComp)
    property int idleScreenOffMin: 0
    property int idleSleepMin: 0
    property bool lockBeforeSleep: true

    // Editor visual e individualización de Pantalla de Bloqueo
    property bool lockEditMode: false
    property bool lockShowTopPill: true
    property bool lockShowClock: true
    property bool lockShowTelemetry: true
    property bool lockShowPower: true
    property bool lockShowAvatar: true
    property bool lockShowQuote: false
    property string lockCustomText: "Aphelio OS • Wayland"
    property real lockAuthX: 0
    property real lockAuthY: 0
    property real lockAuthScale: 1.0
    property real lockTelX: 0
    property real lockTelY: 0
    property real lockTelScale: 1.0
    property real lockMediaX: 0
    property real lockMediaY: 0
    property real lockMediaScale: 1.0
    property real lockQuoteX: 0
    property real lockQuoteY: 0
    property real lockQuoteScale: 1.0

    function resetLockLayout() {
        lockAuthX = 0; lockAuthY = 0; lockAuthScale = 1.0;
        lockTelX = 0; lockTelY = 0; lockTelScale = 1.0;
        lockMediaX = 0; lockMediaY = 0; lockMediaScale = 1.0;
        lockQuoteX = 0; lockQuoteY = 0; lockQuoteScale = 1.0;
        settingsChanged();
    }
    property int notifDurationMs: 4500
    property bool osdEnabled: true
    property int osdDurationMs: 2200
    property int launcherCols: 5
    property bool shotCopyClipboard: true
    property bool shotSaveFile: true
    property bool shotShowCursor: false
    property bool shotFreezeScreen: true
    property string shotFormat: "png"
    property string shotDir: "~/Imágenes/Capturas"
    property string shellAvatarPath: "/usr/share/aphelio/assets/aphelio-icon-256.png"
    property bool shellCircularAvatar: true
    property int clipHistorySize: 100
    property string kbdLayout: "latam"

    property bool ufwActive: true
    property bool dndActive: false
    property string hubInitialTab: "dashboard"
    property string powerProfile: "balanced"

    // Capacidades reales de hardware detectadas al iniciar
    property bool hasBacklight: false
    property bool hasAudioSink: false
    property bool hasWifi: false
    property bool hasBluetooth: false
    property bool hasPerformanceProfile: false
    property string netDeviceType: "ethernet"
    property string cpuModel: "CPU"
    property string cpuFreqMhz: ""
    property string gpuModel: "GPU Wayland"

    signal settingsChanged()
    signal notifyRequested(string appName, string summary, string body)
    signal osdRequested(string icon, string label, int value)
    signal wallpaperApplyRequested(string path)
    signal folderScanRequested()
    signal folderPickerRequested()
    signal colorSchemeApplyRequested(string scheme)
    property string draggingWidgetId: ""
    property real draggingWidgetX: 0
    property real draggingWidgetY: 0
    signal widgetDroppedFromDock(string wid, real screenX, real screenY)
    property real snapDragX: -1
    property real snapDragY: -1
    signal snapDropRequested(real nx, real ny)

    function notify(appName, summary, body) {
        notifyRequested(appName, summary, body);
    }

    function showOsd(icon, label, value) {
        osdRequested(icon, label, value);
    }

    function applyWallpaper(path) {
        wallpaperApplyRequested(path);
    }

    function setWallpaperFolder(folder) {
        wallpaperFolder = folder;
        folderScanRequested();
        settingsChanged();
    }

    function openFolderPicker() {
        folderPickerRequested();
    }

    function setColorScheme(scheme) {
        const s = String(scheme || "vibrant").trim();
        if (!s) return;
        colorScheme = s;
        colorSchemeApplyRequested(s);
        settingsChanged();
    }

    function isVideoFile(path) {
        const s = String(path || "").toLowerCase();
        return s.endsWith(".mp4") || s.endsWith(".mkv") || s.endsWith(".webm") || s.endsWith(".mov");
    }

    function cleanWallName(path) {
        const p = String(path || "");
        if (!p) return "";
        const base = p.split("/").pop() || "";
        const dot = base.lastIndexOf(".");
        return dot > 0 ? base.slice(0, dot) : base;
    }

    // Telemetría en vivo
    property int cpuPct: 0
    property string ramUsed: "0.0G"
    property int ramPct: 15
    property int gpuPct: 10
    property string tempStr: "24°C"
    property var cpuHist: []
    property var ramHist: []
    property var gpuHist: []

    function pushTelemetrySample() {
        const c = (cpuHist || []).slice(-23); c.push(Math.max(0, Math.min(100, Number(cpuPct) || 0))); cpuHist = c;
        const r = (ramHist || []).slice(-23); r.push(Math.max(0, Math.min(100, Number(ramPct) || 0))); ramHist = r;
        const g = (gpuHist || []).slice(-23); g.push(Math.max(0, Math.min(100, Number(gpuPct) || 0))); gpuHist = g;
    }

    property int volumePct: 75
    property bool muted: false
    property int brightnessPct: 100

    property string wifiSsid: "Conectado"
    property bool wifiEnabled: true
    property bool btEnabled: true
    property string btStatus: "Activo"
    property bool vpnActive: false
    property string vpnName: "Aphelio Shield • UFW"
    property string batteryPct: "AC"

    property int openWindows: 0
    property string activeWindowTitle: "Escritorio — Wayland"
    property int activeWorkspace: 1
    property int pendingUpdates: 0

    property string currentWallpaper: "/usr/share/aphelio/assets/wallpapers/aphelio-eclipse.jpg"
    property string videoThumbPath: ""
    readonly property string wallpaperImagePath: isVideoFile(currentWallpaper) ? videoThumbPath : currentWallpaper
    property bool settingsLoaded: false
    property string wallpaperFolder: "/usr/share/aphelio/assets/wallpapers"
    property string colorScheme: "vibrant"
    property string wallpaperViewerStyle: "carousel" // "carousel" | "hexagon" | "compact"
    property string launcherStyle: "modern"          // "modern" | "traditional" | "panel"
    property var recentWallpapers: []
    property var folderWallpapers: []

    // Widgets fijables y arrastrables en el escritorio (solo Reloj activo por defecto)
    property bool widgetEditMode: false
    property bool widgetClockPinned: true
    property bool widgetTelemetryPinned: false
    property bool widgetMediaPinned: false
    property bool widgetWeatherPinned: false
    property bool widgetDatePinned: false
    property bool widgetNotesPinned: false
    property bool widgetNetworkPinned: false
    property bool widgetAudioPinned: false
    property bool widgetCalendarPinned: false
    property bool widgetGpuPinned: false
    property bool widgetShortcutsPinned: false
    property bool widgetGamePinned: false
    property bool widgetPomodoroPinned: false
    property bool widgetGalleryPinned: false
    property bool widgetVisualizerPinned: false
    property bool widgetOrbPinned: false
    property bool widgetCompassPinned: false
    property bool widgetQuotePinned: false
    property bool widgetTodoPinned: false
    property bool widgetTimeProgPinned: false
    property bool widgetGaugePinned: false
    property bool widgetWeatherPillPinned: false
    property bool widgetCircleVisPinned: false
    property bool widgetAphelioDiscPinned: false
    property string widgetTodoJson: '[{"text":"Revisar Aphelio Store","done":true},{"text":"Personalizar widgets","done":false},{"text":"Explorar Wayland","done":false}]'
    property string widgetGalleryFolder: ""
    signal galleryFolderPickerRequested()
    property int widgetClockStyle: 0
    property string stickyNoteText: "Nota rápida:\nHaz clic para escribir aquí..."
    property string stickyNoteColor: "#fef08a"
    property real widgetClockX: -1
    property real widgetClockY: -1
    property real widgetTelemetryX: -1
    property real widgetTelemetryY: -1
    property real widgetMediaX: -1
    property real widgetMediaY: -1
    property real widgetWeatherX: -1
    property real widgetWeatherY: -1
    property real widgetDateX: -1
    property real widgetDateY: -1
    property real widgetNotesX: -1
    property real widgetNotesY: -1
    property real widgetNetworkX: -1
    property real widgetNetworkY: -1
    property real widgetAudioX: -1
    property real widgetAudioY: -1
    property real widgetCalendarX: -1
    property real widgetCalendarY: -1
    property real widgetGpuX: -1
    property real widgetGpuY: -1
    property real widgetShortcutsX: -1
    property real widgetShortcutsY: -1
    property real widgetGameX: -1
    property real widgetGameY: -1
    property real widgetPomodoroX: -1
    property real widgetPomodoroY: -1
    property real widgetGalleryX: -1
    property real widgetGalleryY: -1
    property real widgetVisualizerX: -1
    property real widgetVisualizerY: -1
    property real widgetOrbX: -1
    property real widgetOrbY: -1
    property real widgetCompassX: -1
    property real widgetCompassY: -1
    property real widgetQuoteX: -1
    property real widgetQuoteY: -1
    property real widgetTodoX: -1
    property real widgetTodoY: -1
    property real widgetTimeProgX: -1
    property real widgetTimeProgY: -1
    property real widgetGaugeX: -1
    property real widgetGaugeY: -1
    property real widgetWeatherPillX: -1
    property real widgetWeatherPillY: -1
    property real widgetCircleVisX: -1
    property real widgetCircleVisY: -1
    property real widgetAphelioDiscX: -1
    property real widgetAphelioDiscY: -1
    property real widgetClockScale: 1.0
    property real widgetTelemetryScale: 1.0
    property real widgetMediaScale: 1.0
    property real widgetWeatherScale: 1.0
    property real widgetDateScale: 1.0
    property real widgetNotesScale: 1.0
    property real widgetNetworkScale: 1.0
    property real widgetAudioScale: 1.0
    property real widgetCalendarScale: 1.0
    property real widgetGpuScale: 1.0
    property real widgetShortcutsScale: 1.0
    property real widgetGameScale: 1.0
    property real widgetPomodoroScale: 1.0
    property real widgetGalleryScale: 1.0
    property real widgetVisualizerScale: 1.0
    property real widgetVisualizerW: 420
    property real widgetVisualizerH: 110
    property bool audioStreamActive: false
    property real widgetOrbScale: 1.0
    property real widgetCompassScale: 1.0
    property real widgetQuoteScale: 1.0
    property real widgetTodoScale: 1.0
    property real widgetTimeProgScale: 1.0
    property real widgetGaugeScale: 1.0
    property real widgetWeatherPillScale: 1.0
    property real widgetCircleVisScale: 1.0
    property real widgetAphelioDiscScale: 1.0
    property var audioBands: [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    property bool audioHasSignal: false

    function resetWidgetPositions() {
        widgetClockPinned = true;
        widgetTelemetryPinned = false;
        widgetMediaPinned = false;
        widgetWeatherPinned = false;
        widgetDatePinned = false;
        widgetNotesPinned = false;
        widgetNetworkPinned = false;
        widgetAudioPinned = false;
        widgetCalendarPinned = false;
        widgetGpuPinned = false;
        widgetShortcutsPinned = false;
        widgetGamePinned = false;
        widgetPomodoroPinned = false;
        widgetGalleryPinned = false;
        widgetVisualizerPinned = false;
        widgetOrbPinned = false;
        widgetCompassPinned = false;
        widgetQuotePinned = false;
        widgetTodoPinned = false;
        widgetTimeProgPinned = false;
        widgetGaugePinned = false;
        widgetWeatherPillPinned = false;
        widgetCircleVisPinned = false;
        widgetAphelioDiscPinned = false;
        widgetTodoX = -1; widgetTodoY = -1; widgetTodoScale = 1.0;
        widgetTimeProgX = -1; widgetTimeProgY = -1; widgetTimeProgScale = 1.0;
        widgetGaugeX = -1; widgetGaugeY = -1; widgetGaugeScale = 1.0;
        widgetWeatherPillX = -1; widgetWeatherPillY = -1; widgetWeatherPillScale = 1.0;
        widgetCircleVisX = -1; widgetCircleVisY = -1; widgetCircleVisScale = 1.0;
        widgetAphelioDiscX = -1; widgetAphelioDiscY = -1; widgetAphelioDiscScale = 1.0;
        widgetGalleryX = -1; widgetGalleryY = -1; widgetGalleryScale = 1.0;
        widgetVisualizerX = -1; widgetVisualizerY = -1; widgetVisualizerScale = 1.0;
        widgetVisualizerW = 420; widgetVisualizerH = 110;
        widgetOrbX = -1; widgetOrbY = -1; widgetOrbScale = 1.0;
        widgetCompassX = -1; widgetCompassY = -1; widgetCompassScale = 1.0;
        widgetQuoteX = -1; widgetQuoteY = -1; widgetQuoteScale = 1.0;
        widgetClockX = -1; widgetClockY = -1; widgetClockScale = 1.0;
        widgetTelemetryX = -1; widgetTelemetryY = -1; widgetTelemetryScale = 1.0;
        widgetMediaX = -1; widgetMediaY = -1; widgetMediaScale = 1.0;
        widgetWeatherX = -1; widgetWeatherY = -1; widgetWeatherScale = 1.0;
        widgetDateX = -1; widgetDateY = -1; widgetDateScale = 1.0;
        widgetNotesX = -1; widgetNotesY = -1; widgetNotesScale = 1.0;
        widgetNetworkX = -1; widgetNetworkY = -1; widgetNetworkScale = 1.0;
        widgetAudioX = -1; widgetAudioY = -1; widgetAudioScale = 1.0;
        widgetCalendarX = -1; widgetCalendarY = -1; widgetCalendarScale = 1.0;
        widgetGpuX = -1; widgetGpuY = -1; widgetGpuScale = 1.0;
        widgetShortcutsX = -1; widgetShortcutsY = -1; widgetShortcutsScale = 1.0;
        widgetGameX = -1; widgetGameY = -1; widgetGameScale = 1.0;
        widgetPomodoroX = -1; widgetPomodoroY = -1; widgetPomodoroScale = 1.0;
        settingsChanged();
    }

    // Estados rápidos
    property bool awakeActive: false
    property bool nightLightActive: false
    property bool airplaneActive: false
    property bool recordingActive: false
    property bool turboActive: false
    property bool gameModeActive: false

    // Notificaciones de ejemplo si D-Bus está vacío
    property var initialNotifications: [
        { appName: "Aphelio Shell", summary: "Compositor Wayland listo", body: "Quickshell nativo activo con aceleración GPU.", time: "Ahora" },
        { appName: "Aphelio Shield", summary: "Seguridad máxima activa", body: "Firewall UFW + AppArmor + Kernel Tuning.", time: "Sistema" }
    ]

    function applyLayoutProfile(prof) {
        if (prof === layoutProfile) return;
        if (prof === "windows") {
            savedAphelioProfile = {
                barStyle: barStyle, barPosition: barPosition, barHeight: barHeight,
                barMargin: barMargin, barWidthPct: barWidthPct, barItemBubbles: barItemBubbles,
                barWorkspaceStyle: barWorkspaceStyle,
                barShowBrand: barShowBrand, barShowWorkspaces: barShowWorkspaces,
                barShowWindowTitle: barShowWindowTitle, barShowOverview: barShowOverview,
                barShowSnap: barShowSnap, barShowClock: barShowClock, barShowMedia: barShowMedia,
                barShowWinCount: barShowWinCount, barShowUpdates: barShowUpdates,
                barShowWayland: barShowWayland, barShowSystem: barShowSystem, barShowTray: barShowTray,
                dockEnabled: dockEnabled, launcherStyle: launcherStyle, desktopClockEnabled: desktopClockEnabled
            };
            barStyle = "rectangular";
            barPosition = "bottom";
            barHeight = 44;
            barMargin = 0;
            barWidthPct = 100;
            barItemBubbles = false;
            barWorkspaceStyle = "blocks";
            barShowBrand = true;
            barShowWorkspaces = true;
            barShowWindowTitle = true;
            barShowOverview = true;
            barShowSnap = false;
            barShowClock = true;
            barShowMedia = false;
            barShowWinCount = false;
            barShowUpdates = false;
            barShowWayland = false;
            barShowSystem = false;
            barShowTray = true;
            dockEnabled = false;
            launcherStyle = "traditional";
            desktopClockEnabled = false;
            layoutProfile = "windows";
        } else {
            const p = savedAphelioProfile;
            if (p) {
                if (p.barStyle !== undefined) barStyle = p.barStyle;
                if (p.barPosition !== undefined) barPosition = p.barPosition;
                if (p.barHeight !== undefined) barHeight = p.barHeight;
                if (p.barMargin !== undefined) barMargin = p.barMargin;
                if (p.barWidthPct !== undefined) barWidthPct = p.barWidthPct;
                if (p.barItemBubbles !== undefined) barItemBubbles = p.barItemBubbles;
                if (p.barWorkspaceStyle !== undefined) barWorkspaceStyle = p.barWorkspaceStyle;
                if (p.barShowBrand !== undefined) barShowBrand = p.barShowBrand;
                if (p.barShowWorkspaces !== undefined) barShowWorkspaces = p.barShowWorkspaces;
                if (p.barShowWindowTitle !== undefined) barShowWindowTitle = p.barShowWindowTitle;
                if (p.barShowOverview !== undefined) barShowOverview = p.barShowOverview;
                if (p.barShowSnap !== undefined) barShowSnap = p.barShowSnap;
                if (p.barShowClock !== undefined) barShowClock = p.barShowClock;
                if (p.barShowMedia !== undefined) barShowMedia = p.barShowMedia;
                if (p.barShowWinCount !== undefined) barShowWinCount = p.barShowWinCount;
                if (p.barShowUpdates !== undefined) barShowUpdates = p.barShowUpdates;
                if (p.barShowWayland !== undefined) barShowWayland = p.barShowWayland;
                if (p.barShowSystem !== undefined) barShowSystem = p.barShowSystem;
                if (p.barShowTray !== undefined) barShowTray = p.barShowTray;
                if (p.dockEnabled !== undefined) dockEnabled = p.dockEnabled;
                if (p.launcherStyle !== undefined) launcherStyle = p.launcherStyle;
                if (p.desktopClockEnabled !== undefined) desktopClockEnabled = p.desktopClockEnabled;
            } else {
                barStyle = "pills"; barPosition = "top"; barHeight = 46; barMargin = 12;
                barWidthPct = 100; barItemBubbles = true; barWorkspaceStyle = "pills";
                barShowBrand = true; barShowWorkspaces = true; barShowWindowTitle = true;
                barShowOverview = true; barShowSnap = true; barShowClock = true;
                barShowMedia = true; barShowWinCount = true; barShowUpdates = true;
                barShowWayland = true; barShowSystem = true; barShowTray = true;
                dockEnabled = true; launcherStyle = "modern"; desktopClockEnabled = true;
            }
            layoutProfile = "aphelio";
        }
        settingsChanged();
    }

    function closePopovers() {
        ccOpen = false;
        hubOpen = false;
        launcherOpen = false;
        ctxMenuOpen = false;
        carouselOpen = false;
        overviewOpen = false;
        snapOpen = false;
    }
}
