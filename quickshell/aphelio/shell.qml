//@ pragma Env QS_NO_RELOAD_POPUP=1

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland
import "."
import "modules"

ShellRoot {
    id: root

    property real prevCpuTot: 0
    property real prevCpuIdle: 0
    property string pendingSavePayload: ""
    property bool telemetryInitialized: false

    function pushNotification(appName, summary, body, showToast) {
        const a = String(appName || "Aphelio OS");
        const s = String(summary || "Notificación");
        const b = String(body || "");
        notificationsList.insert(0, {
            appName: a,
            summary: s,
            body: b,
            time: "Ahora"
        });
        while (notificationsList.count > 25) {
            notificationsList.remove(notificationsList.count - 1);
        }
        if (showToast) {
            toastOverlay.show(a, s, b);
        }
    }

    ListModel {
        id: notificationsList
        Component.onCompleted: {
            for (let i = 0; i < Theme.initialNotifications.length; i++) {
                append(Theme.initialNotifications[i]);
            }
        }
    }

    NotificationServer {
        id: notifServer
        keepOnReload: true
        onNotification: function(n) {
            n.tracked = true;
            root.pushNotification(n.appName || "Sistema", n.summary || "Notificación", n.body || "", true);
        }
    }

    IpcHandler {
        target: "aphelio"

        function toggleLauncher(): void {
            if (Theme.widgetEditMode) return;
            const next = !Theme.launcherOpen;
            Theme.closePopovers();
            Theme.launcherOpen = next;
        }

        function toggleControlCenter(): void {
            if (Theme.widgetEditMode) return;
            const next = !Theme.ccOpen;
            Theme.closePopovers();
            Theme.ccOpen = next;
        }

        function toggleHub(): void {
            if (Theme.widgetEditMode) return;
            const next = !Theme.hubOpen;
            Theme.closePopovers();
            Theme.hubOpen = next;
        }

        function openHubTab(tab: string): void {
            if (Theme.widgetEditMode) return;
            Theme.closePopovers();
            Theme.hubInitialTab = tab || "dashboard";
            Theme.hubOpen = true;
        }

        function toggleSettings(): void {
            if (Theme.widgetEditMode) return;
            const next = !Theme.settingsOpen;
            Theme.closePopovers();
            Theme.settingsOpen = next;
        }

        function toggleTaskManager(): void {
            if (Theme.widgetEditMode) return;
            const next = !Theme.taskMgrOpen;
            Theme.closePopovers();
            Theme.taskMgrOpen = next;
        }

        function toggleCarousel(): void {
            if (Theme.widgetEditMode) return;
            const next = !Theme.carouselOpen;
            Theme.closePopovers();
            Theme.carouselOpen = next;
        }

        function toggleOverview(): void {
            if (Theme.widgetEditMode) return;
            const next = !Theme.overviewOpen;
            Theme.closePopovers();
            if (next) {
                overviewSnapProc.running = false;
                overviewSnapProc.running = true;
            } else {
                Theme.overviewOpen = false;
            }
        }

        function toggleSnap(): void {
            const next = !Theme.snapOpen;
            Theme.closePopovers();
            Theme.snapOpen = next;
        }

        function openSnap(): void {
            if (!Theme.snapOpen) {
                Theme.closePopovers();
                Theme.snapOpen = true;
            }
        }

        function lock(): void {
            Theme.closePopovers();
            Theme.locked = true;
        }

        function unlock(): void {
            Theme.locked = false;
        }

        function openWelcome(): void {
            Theme.closePopovers();
            Theme.welcomeOpen = true;
        }

        function takeScreenshot(): void {
            Theme.closePopovers();
            Theme.screenshotRequested();
        }
    }

    Process {
        id: loadSettingsProc
        command: ["bash", "-c", "cat \"$HOME/.config/aphelio/settings.json\" 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const txt = text.trim();
                    if (txt.startsWith("{")) {
                        const cfg = JSON.parse(txt);
                        if (cfg.accent) Theme.accent = cfg.accent;
                        if (cfg.accentLight) Theme.accentLight = cfg.accentLight;
                        if (cfg.surfaceBase) Theme.surfaceBase = cfg.surfaceBase;
                        if (typeof cfg.customBarColor === "string") Theme.customBarColor = cfg.customBarColor;
                        if (typeof cfg.customDockColor === "string") Theme.customDockColor = cfg.customDockColor;
                        if (cfg.textPrimary) Theme.textPrimary = cfg.textPrimary;
                        if (cfg.textSecondary) Theme.textSecondary = cfg.textSecondary;
                        if (cfg.textMuted) Theme.textMuted = cfg.textMuted;
                        if (typeof cfg.glassOpacity === "number") Theme.glassOpacity = cfg.glassOpacity;
                        if (cfg.layoutProfile) Theme.layoutProfile = cfg.layoutProfile;
                        if (cfg.savedAphelioProfile) Theme.savedAphelioProfile = cfg.savedAphelioProfile;
                        if (cfg.barStyle) Theme.barStyle = cfg.barStyle;
                        if (cfg.barPosition) Theme.barPosition = cfg.barPosition;
                        if (typeof cfg.barHeight === "number") Theme.barHeight = cfg.barHeight;
                        if (typeof cfg.barMargin === "number") Theme.barMargin = cfg.barMargin;
                        if (typeof cfg.barWidthPct === "number") Theme.barWidthPct = cfg.barWidthPct;
                        if (typeof cfg.barIconScale === "number") Theme.barIconScale = cfg.barIconScale;
                        if (typeof cfg.barAutohide === "boolean") Theme.barAutohide = cfg.barAutohide;
                        if (typeof cfg.barItemBubbles === "boolean") Theme.barItemBubbles = cfg.barItemBubbles;
                        if (cfg.barWorkspaceStyle) Theme.barWorkspaceStyle = cfg.barWorkspaceStyle;
                        if (typeof cfg.barShowBrand === "boolean") Theme.barShowBrand = cfg.barShowBrand;
                        if (typeof cfg.barShowWorkspaces === "boolean") Theme.barShowWorkspaces = cfg.barShowWorkspaces;
                        if (typeof cfg.barShowWindowTitle === "boolean") Theme.barShowWindowTitle = cfg.barShowWindowTitle;
                        if (typeof cfg.barShowOverview === "boolean") Theme.barShowOverview = cfg.barShowOverview;
                        if (typeof cfg.barShowSnap === "boolean") Theme.barShowSnap = cfg.barShowSnap;
                        if (typeof cfg.barShowClock === "boolean") Theme.barShowClock = cfg.barShowClock;
                        if (typeof cfg.barShowMedia === "boolean") Theme.barShowMedia = cfg.barShowMedia;
                        if (typeof cfg.barShowWinCount === "boolean") Theme.barShowWinCount = cfg.barShowWinCount;
                        if (typeof cfg.barShowUpdates === "boolean") Theme.barShowUpdates = cfg.barShowUpdates;
                        if (typeof cfg.barShowWayland === "boolean") Theme.barShowWayland = cfg.barShowWayland;
                        if (typeof cfg.barShowSystem === "boolean") Theme.barShowSystem = cfg.barShowSystem;
                        if (typeof cfg.barShowTray === "boolean") Theme.barShowTray = cfg.barShowTray;
                        if (typeof cfg.dockEnabled === "boolean") Theme.dockEnabled = cfg.dockEnabled;
                        if (cfg.dockMode) Theme.dockMode = cfg.dockMode;
                        if (cfg.dockStyle) Theme.dockStyle = cfg.dockStyle;
                        if (typeof cfg.dockShowPinned === "boolean") Theme.dockShowPinned = cfg.dockShowPinned;
                        if (typeof cfg.dockShowLauncher === "boolean") Theme.dockShowLauncher = cfg.dockShowLauncher;
                        if (Array.isArray(cfg.dockPinnedApps)) Theme.dockPinnedApps = cfg.dockPinnedApps;
                        if (typeof cfg.dockScale === "number") Theme.dockScale = cfg.dockScale;
                        if (typeof cfg.dockIconSize === "number") Theme.dockIconSize = cfg.dockIconSize;
                        if (typeof cfg.dockMargin === "number") Theme.dockMargin = cfg.dockMargin;
                        if (typeof cfg.dockSpacing === "number") Theme.dockSpacing = cfg.dockSpacing;
                        if (typeof cfg.dockRadius === "number") Theme.dockRadius = cfg.dockRadius;
                        if (typeof cfg.dockConcave === "boolean") Theme.dockConcave = cfg.dockConcave;
                        if (typeof cfg.dockBorderWidth === "number") Theme.dockBorderWidth = cfg.dockBorderWidth;
                        if (typeof cfg.dockOpacity === "number") Theme.dockOpacity = cfg.dockOpacity;
                        if (typeof cfg.dockShowDots === "boolean") Theme.dockShowDots = cfg.dockShowDots;
                        if (typeof cfg.dockMagnify === "boolean") Theme.dockMagnify = cfg.dockMagnify;
                        if (typeof cfg.dockMagnifyScale === "number") Theme.dockMagnifyScale = cfg.dockMagnifyScale;
                        if (cfg.dockHoverStyle) Theme.dockHoverStyle = cfg.dockHoverStyle;
                        if (typeof cfg.naturalScroll === "boolean") Theme.naturalScroll = cfg.naturalScroll;
                        if (typeof cfg.screenCornersEnabled === "boolean") Theme.screenCornersEnabled = cfg.screenCornersEnabled;
                        if (typeof cfg.screenCornerRadius === "number") Theme.screenCornerRadius = cfg.screenCornerRadius;
                        if (cfg.wallFitMode) Theme.wallFitMode = cfg.wallFitMode;
                        if (typeof cfg.menuRadius === "number") Theme.menuRadius = cfg.menuRadius;
                        if (typeof cfg.cornerRadius === "number") Theme.cornerRadius = cfg.cornerRadius;
                        if (typeof cfg.screenTempK === "number") Theme.screenTempK = cfg.screenTempK;
                        if (typeof cfg.oledBlack === "boolean") Theme.oledBlack = cfg.oledBlack;
                        if (typeof cfg.animScale === "number") Theme.animScale = cfg.animScale;
                        if (typeof cfg.desktopClockEnabled === "boolean") Theme.desktopClockEnabled = cfg.desktopClockEnabled;
                        if (typeof cfg.lockClock24h === "boolean") Theme.lockClock24h = cfg.lockClock24h;
                        if (typeof cfg.lockClockAccent === "boolean") Theme.lockClockAccent = cfg.lockClockAccent;
                        if (cfg.lockClockStyle) Theme.lockClockStyle = cfg.lockClockStyle;
                        if (typeof cfg.lockShowSeconds === "boolean") Theme.lockShowSeconds = cfg.lockShowSeconds;
                        if (typeof cfg.lockShowMedia === "boolean") Theme.lockShowMedia = cfg.lockShowMedia;
                        if (typeof cfg.lockShowTopPill === "boolean") Theme.lockShowTopPill = cfg.lockShowTopPill;
                        if (typeof cfg.lockShowClock === "boolean") Theme.lockShowClock = cfg.lockShowClock;
                        if (typeof cfg.lockShowTelemetry === "boolean") Theme.lockShowTelemetry = cfg.lockShowTelemetry;
                        if (typeof cfg.lockShowPower === "boolean") Theme.lockShowPower = cfg.lockShowPower;
                        if (typeof cfg.lockShowAvatar === "boolean") Theme.lockShowAvatar = cfg.lockShowAvatar;
                        if (typeof cfg.lockShowQuote === "boolean") Theme.lockShowQuote = cfg.lockShowQuote;
                        if (typeof cfg.lockCustomText === "string") Theme.lockCustomText = cfg.lockCustomText;
                        if (typeof cfg.lockAuthX === "number") Theme.lockAuthX = cfg.lockAuthX;
                        if (typeof cfg.lockAuthY === "number") Theme.lockAuthY = cfg.lockAuthY;
                        if (typeof cfg.lockAuthScale === "number") Theme.lockAuthScale = cfg.lockAuthScale;
                        if (typeof cfg.lockTelX === "number") Theme.lockTelX = cfg.lockTelX;
                        if (typeof cfg.lockTelY === "number") Theme.lockTelY = cfg.lockTelY;
                        if (typeof cfg.lockTelScale === "number") Theme.lockTelScale = cfg.lockTelScale;
                        if (typeof cfg.lockMediaX === "number") Theme.lockMediaX = cfg.lockMediaX;
                        if (typeof cfg.lockMediaY === "number") Theme.lockMediaY = cfg.lockMediaY;
                        if (typeof cfg.lockMediaScale === "number") Theme.lockMediaScale = cfg.lockMediaScale;
                        if (typeof cfg.lockQuoteX === "number") Theme.lockQuoteX = cfg.lockQuoteX;
                        if (typeof cfg.lockQuoteY === "number") Theme.lockQuoteY = cfg.lockQuoteY;
                        if (typeof cfg.lockQuoteScale === "number") Theme.lockQuoteScale = cfg.lockQuoteScale;
                        if (typeof cfg.lockBlurIntensity === "number") Theme.lockBlurIntensity = cfg.lockBlurIntensity;
                        if (typeof cfg.lockTintIntensity === "number") Theme.lockTintIntensity = cfg.lockTintIntensity;
                        if (typeof cfg.lockDnd === "boolean") Theme.lockDnd = cfg.lockDnd;
                        if (typeof cfg.lockGraceSec === "number") Theme.lockGraceSec = cfg.lockGraceSec;
                        if (typeof cfg.idleLockMin === "number") Theme.idleLockMin = cfg.idleLockMin;
                        if (typeof cfg.lockOnBoot === "boolean") Theme.lockOnBoot = cfg.lockOnBoot;
                        if (typeof cfg.idleScreenOffMin === "number") Theme.idleScreenOffMin = cfg.idleScreenOffMin;
                        if (typeof cfg.idleSleepMin === "number") Theme.idleSleepMin = cfg.idleSleepMin;
                        if (typeof cfg.lockBeforeSleep === "boolean") Theme.lockBeforeSleep = cfg.lockBeforeSleep;
                        if (typeof cfg.notifDurationMs === "number") Theme.notifDurationMs = cfg.notifDurationMs;
                        if (typeof cfg.osdEnabled === "boolean") Theme.osdEnabled = cfg.osdEnabled;
                        if (typeof cfg.osdDurationMs === "number") Theme.osdDurationMs = cfg.osdDurationMs;
                        if (typeof cfg.launcherCols === "number") Theme.launcherCols = cfg.launcherCols;
                        if (typeof cfg.shotCopyClipboard === "boolean") Theme.shotCopyClipboard = cfg.shotCopyClipboard;
                        if (typeof cfg.shotSaveFile === "boolean") Theme.shotSaveFile = cfg.shotSaveFile;
                        if (typeof cfg.shotShowCursor === "boolean") Theme.shotShowCursor = cfg.shotShowCursor;
                        if (typeof cfg.shotFreezeScreen === "boolean") Theme.shotFreezeScreen = cfg.shotFreezeScreen;
                        if (cfg.shotFormat) Theme.shotFormat = cfg.shotFormat;
                        if (cfg.shotDir) Theme.shotDir = cfg.shotDir;
                        if (cfg.shellAvatarPath) Theme.shellAvatarPath = cfg.shellAvatarPath;
                        if (typeof cfg.shellCircularAvatar === "boolean") Theme.shellCircularAvatar = cfg.shellCircularAvatar;
                        if (typeof cfg.clipHistorySize === "number") Theme.clipHistorySize = cfg.clipHistorySize;
                        if (cfg.kbdLayout) Theme.kbdLayout = cfg.kbdLayout;
                        if (cfg.wallpaperFolder && String(cfg.wallpaperFolder).trim().length > 0) {
                            Theme.wallpaperFolder = String(cfg.wallpaperFolder).trim();
                        }
                        if (cfg.colorScheme && String(cfg.colorScheme).trim().length > 0) {
                            Theme.colorScheme = String(cfg.colorScheme).trim();
                        }
                        if (cfg.accent || cfg.surfaceBase) {
                            Theme.applyPalette({
                                accent: cfg.accent,
                                accentLight: cfg.accentLight,
                                surfaceBase: cfg.surfaceBase,
                                textPrimary: cfg.textPrimary,
                                textSecondary: cfg.textSecondary,
                                textMuted: cfg.textMuted
                            });
                        }
                        if (cfg.wallpaperViewerStyle) Theme.wallpaperViewerStyle = String(cfg.wallpaperViewerStyle);
                        if (cfg.launcherStyle) Theme.launcherStyle = String(cfg.launcherStyle);
                        if (typeof cfg.widgetClockPinned === "boolean") Theme.widgetClockPinned = cfg.widgetClockPinned;
                        if (typeof cfg.widgetTelemetryPinned === "boolean") Theme.widgetTelemetryPinned = cfg.widgetTelemetryPinned;
                        if (typeof cfg.widgetMediaPinned === "boolean") Theme.widgetMediaPinned = cfg.widgetMediaPinned;
                        if (typeof cfg.widgetWeatherPinned === "boolean") Theme.widgetWeatherPinned = cfg.widgetWeatherPinned;
                        if (typeof cfg.widgetDatePinned === "boolean") Theme.widgetDatePinned = cfg.widgetDatePinned;
                        if (typeof cfg.widgetNotesPinned === "boolean") Theme.widgetNotesPinned = cfg.widgetNotesPinned;
                        if (typeof cfg.widgetNetworkPinned === "boolean") Theme.widgetNetworkPinned = cfg.widgetNetworkPinned;
                        if (typeof cfg.widgetAudioPinned === "boolean") Theme.widgetAudioPinned = cfg.widgetAudioPinned;
                        if (typeof cfg.widgetCalendarPinned === "boolean") Theme.widgetCalendarPinned = cfg.widgetCalendarPinned;
                        if (typeof cfg.widgetGpuPinned === "boolean") Theme.widgetGpuPinned = cfg.widgetGpuPinned;
                        if (typeof cfg.widgetShortcutsPinned === "boolean") Theme.widgetShortcutsPinned = cfg.widgetShortcutsPinned;
                        if (typeof cfg.widgetGamePinned === "boolean") Theme.widgetGamePinned = cfg.widgetGamePinned;
                        if (typeof cfg.widgetPomodoroPinned === "boolean") Theme.widgetPomodoroPinned = cfg.widgetPomodoroPinned;
                        if (typeof cfg.widgetGalleryPinned === "boolean") Theme.widgetGalleryPinned = cfg.widgetGalleryPinned;
                        if (typeof cfg.widgetVisualizerPinned === "boolean") Theme.widgetVisualizerPinned = cfg.widgetVisualizerPinned;
                        if (typeof cfg.widgetOrbPinned === "boolean") Theme.widgetOrbPinned = cfg.widgetOrbPinned;
                        if (typeof cfg.widgetCompassPinned === "boolean") Theme.widgetCompassPinned = cfg.widgetCompassPinned;
                        if (typeof cfg.widgetQuotePinned === "boolean") Theme.widgetQuotePinned = cfg.widgetQuotePinned;
                        if (typeof cfg.widgetGalleryFolder === "string") Theme.widgetGalleryFolder = cfg.widgetGalleryFolder;
                        if (typeof cfg.widgetClockStyle === "number") Theme.widgetClockStyle = cfg.widgetClockStyle;
                        if (typeof cfg.stickyNoteText === "string") Theme.stickyNoteText = cfg.stickyNoteText;
                        if (typeof cfg.stickyNoteColor === "string") Theme.stickyNoteColor = cfg.stickyNoteColor;
                        if (typeof cfg.widgetClockX === "number") Theme.widgetClockX = cfg.widgetClockX;
                        if (typeof cfg.widgetClockY === "number") Theme.widgetClockY = cfg.widgetClockY;
                        if (typeof cfg.widgetTelemetryX === "number") Theme.widgetTelemetryX = cfg.widgetTelemetryX;
                        if (typeof cfg.widgetTelemetryY === "number") Theme.widgetTelemetryY = cfg.widgetTelemetryY;
                        if (typeof cfg.widgetMediaX === "number") Theme.widgetMediaX = cfg.widgetMediaX;
                        if (typeof cfg.widgetMediaY === "number") Theme.widgetMediaY = cfg.widgetMediaY;
                        if (typeof cfg.widgetWeatherX === "number") Theme.widgetWeatherX = cfg.widgetWeatherX;
                        if (typeof cfg.widgetWeatherY === "number") Theme.widgetWeatherY = cfg.widgetWeatherY;
                        if (typeof cfg.widgetDateX === "number") Theme.widgetDateX = cfg.widgetDateX;
                        if (typeof cfg.widgetDateY === "number") Theme.widgetDateY = cfg.widgetDateY;
                        if (typeof cfg.widgetNotesX === "number") Theme.widgetNotesX = cfg.widgetNotesX;
                        if (typeof cfg.widgetNotesY === "number") Theme.widgetNotesY = cfg.widgetNotesY;
                        if (typeof cfg.widgetNetworkX === "number") Theme.widgetNetworkX = cfg.widgetNetworkX;
                        if (typeof cfg.widgetNetworkY === "number") Theme.widgetNetworkY = cfg.widgetNetworkY;
                        if (typeof cfg.widgetAudioX === "number") Theme.widgetAudioX = cfg.widgetAudioX;
                        if (typeof cfg.widgetAudioY === "number") Theme.widgetAudioY = cfg.widgetAudioY;
                        if (typeof cfg.widgetCalendarX === "number") Theme.widgetCalendarX = cfg.widgetCalendarX;
                        if (typeof cfg.widgetCalendarY === "number") Theme.widgetCalendarY = cfg.widgetCalendarY;
                        if (typeof cfg.widgetClockScale === "number") Theme.widgetClockScale = cfg.widgetClockScale;
                        if (typeof cfg.widgetTelemetryScale === "number") Theme.widgetTelemetryScale = cfg.widgetTelemetryScale;
                        if (typeof cfg.widgetMediaScale === "number") Theme.widgetMediaScale = cfg.widgetMediaScale;
                        if (typeof cfg.widgetWeatherScale === "number") Theme.widgetWeatherScale = cfg.widgetWeatherScale;
                        if (typeof cfg.widgetDateScale === "number") Theme.widgetDateScale = cfg.widgetDateScale;
                        if (typeof cfg.widgetNotesScale === "number") Theme.widgetNotesScale = cfg.widgetNotesScale;
                        if (typeof cfg.widgetNetworkScale === "number") Theme.widgetNetworkScale = cfg.widgetNetworkScale;
                        if (typeof cfg.widgetAudioScale === "number") Theme.widgetAudioScale = cfg.widgetAudioScale;
                        if (typeof cfg.widgetCalendarScale === "number") Theme.widgetCalendarScale = cfg.widgetCalendarScale;
                        if (typeof cfg.widgetGpuX === "number") Theme.widgetGpuX = cfg.widgetGpuX;
                        if (typeof cfg.widgetGpuY === "number") Theme.widgetGpuY = cfg.widgetGpuY;
                        if (typeof cfg.widgetGpuScale === "number") Theme.widgetGpuScale = cfg.widgetGpuScale;
                        if (typeof cfg.widgetShortcutsX === "number") Theme.widgetShortcutsX = cfg.widgetShortcutsX;
                        if (typeof cfg.widgetShortcutsY === "number") Theme.widgetShortcutsY = cfg.widgetShortcutsY;
                        if (typeof cfg.widgetShortcutsScale === "number") Theme.widgetShortcutsScale = cfg.widgetShortcutsScale;
                        if (typeof cfg.widgetGameX === "number") Theme.widgetGameX = cfg.widgetGameX;
                        if (typeof cfg.widgetGameY === "number") Theme.widgetGameY = cfg.widgetGameY;
                        if (typeof cfg.widgetGameScale === "number") Theme.widgetGameScale = cfg.widgetGameScale;
                        if (typeof cfg.widgetPomodoroX === "number") Theme.widgetPomodoroX = cfg.widgetPomodoroX;
                        if (typeof cfg.widgetPomodoroY === "number") Theme.widgetPomodoroY = cfg.widgetPomodoroY;
                        if (typeof cfg.widgetPomodoroScale === "number") Theme.widgetPomodoroScale = cfg.widgetPomodoroScale;
                        if (typeof cfg.widgetGalleryX === "number") Theme.widgetGalleryX = cfg.widgetGalleryX;
                        if (typeof cfg.widgetGalleryY === "number") Theme.widgetGalleryY = cfg.widgetGalleryY;
                        if (typeof cfg.widgetGalleryScale === "number") Theme.widgetGalleryScale = cfg.widgetGalleryScale;
                        if (typeof cfg.widgetVisualizerX === "number") Theme.widgetVisualizerX = cfg.widgetVisualizerX;
                        if (typeof cfg.widgetVisualizerY === "number") Theme.widgetVisualizerY = cfg.widgetVisualizerY;
                        if (typeof cfg.widgetVisualizerScale === "number") Theme.widgetVisualizerScale = cfg.widgetVisualizerScale;
                        if (typeof cfg.widgetVisualizerW === "number") Theme.widgetVisualizerW = cfg.widgetVisualizerW;
                        if (typeof cfg.widgetVisualizerH === "number") Theme.widgetVisualizerH = cfg.widgetVisualizerH;
                        if (typeof cfg.widgetOrbX === "number") Theme.widgetOrbX = cfg.widgetOrbX;
                        if (typeof cfg.widgetOrbY === "number") Theme.widgetOrbY = cfg.widgetOrbY;
                        if (typeof cfg.widgetOrbScale === "number") Theme.widgetOrbScale = cfg.widgetOrbScale;
                        if (typeof cfg.widgetCompassX === "number") Theme.widgetCompassX = cfg.widgetCompassX;
                        if (typeof cfg.widgetCompassY === "number") Theme.widgetCompassY = cfg.widgetCompassY;
                        if (typeof cfg.widgetCompassScale === "number") Theme.widgetCompassScale = cfg.widgetCompassScale;
                        if (typeof cfg.widgetQuoteX === "number") Theme.widgetQuoteX = cfg.widgetQuoteX;
                        if (typeof cfg.widgetQuoteY === "number") Theme.widgetQuoteY = cfg.widgetQuoteY;
                        if (typeof cfg.widgetQuoteScale === "number") Theme.widgetQuoteScale = cfg.widgetQuoteScale;
                        if (typeof cfg.firstBootDone === "boolean") Theme.firstBootDone = cfg.firstBootDone;
                        if (Array.isArray(cfg.recentWallpapers)) {
                            Theme.recentWallpapers = cfg.recentWallpapers
                                .map(x => String(x || "").trim())
                                .filter(x => x.length > 0)
                                .slice(0, 5);
                        }
                        if (cfg.powerProfile) {
                            Theme.powerProfile = cfg.powerProfile;
                            Theme.turboActive = (cfg.powerProfile === "performance");
                            Quickshell.execDetached(["bash", "-c", "powerprofilesctl set '" + String(cfg.powerProfile).replace(/'/g, "'\\''") + "' 2>/dev/null || true"]);
                        }
                        if (cfg.currentWallpaper) {
                            const wp = String(cfg.currentWallpaper);
                            Theme.currentWallpaper = wp;
                            if (wp !== "/usr/share/aphelio/assets/aphelio-wallpaper.png") {
                                const qwp = wp.replace(/'/g, "'\\''");
                                if (Theme.isVideoFile(wp)) {
                                    Quickshell.execDetached(["bash", "-c", "pkill -x mpvpaper 2>/dev/null; pkill -x swaybg 2>/dev/null || true"]);
                                    videoThumbProc.targetVideo = wp;
                                    videoThumbProc.running = true;
                                } else {
                                    Quickshell.execDetached(["bash", "-c", "if [ -f '" + qwp + "' ]; then if command -v swww >/dev/null && pgrep -x swww-daemon >/dev/null; then swww img '" + qwp + "' --transition-type fade; else pkill -x mpvpaper 2>/dev/null; pkill -x swaybg 2>/dev/null; setsid swaybg -i '" + qwp + "' -m fill </dev/null >/dev/null 2>&1 & fi; fi"]);
                                }
                            }
                        }
                        root.applyDynamicTheme(Theme.currentWallpaper);
                    } else {
                        root.applyDynamicTheme(Theme.currentWallpaper);
                    }
                } catch (e) {}
                Theme.settingsLoaded = true;
                root.applyIdleConfig();
                if (Theme.lockOnBoot) {
                    bootLockCheckProc.running = true;
                }
                root.scanWallpapers();
            }
        }
    }

    function applyIdleConfig() {
        const lockS = Theme.idleLockMin * 60;
        const offS = Theme.idleScreenOffMin * 60;
        const slpS = Theme.idleSleepMin * 60;
        let cmd = "pkill -x swayidle 2>/dev/null || true; ";
        if (lockS > 0 || offS > 0 || slpS > 0) {
            let parts = ["setsid swayidle -w"];
            if (lockS > 0) parts.push("timeout " + lockS + " '/usr/local/bin/aphelio-shell --lock 2>/dev/null || true'");
            if (offS > 0) parts.push("timeout " + offS + " 'wlopm --off \"*\" 2>/dev/null || true' resume 'wlopm --on \"*\" 2>/dev/null || true'");
            if (slpS > 0) parts.push("timeout " + slpS + " 'systemctl suspend'");
            if (Theme.lockBeforeSleep) parts.push("before-sleep '/usr/local/bin/aphelio-shell --lock 2>/dev/null || true'");
            cmd += "if command -v swayidle >/dev/null 2>&1; then " + parts.join(" ") + " </dev/null >/dev/null 2>&1 & fi";
        }
        Quickshell.execDetached(["bash", "-c", cmd]);
    }

    Process {
        id: bootLockCheckProc
        command: ["bash", "-c", "if [ ! -d /run/archiso/bootmnt ] && [ ! -f /tmp/.aphelio_session_unlocked ]; then echo LOCK; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "LOCK") Theme.locked = true;
            }
        }
    }

    Timer {
        id: saveDebounceTimer
        interval: 200
        repeat: false
        onTriggered: {
            if (!root.pendingSavePayload) return;
            const safePayload = root.pendingSavePayload.replace(/'/g, "'\\''");
            Quickshell.execDetached(["bash", "-c", "mkdir -p \"$HOME/.config/aphelio\" && printf '%s' '" + safePayload + "' > \"$HOME/.config/aphelio/settings.json\""]);
        }
    }

    function scanWallpapers() {
        const rawDir = String(Theme.wallpaperFolder || "/usr/share/aphelio/assets/wallpapers").replace(/'/g, "'\\''");
        wallScanProc.command = [
            "bash", "-c",
            "FOLDER='" + rawDir + "'; "
            + "case \"$FOLDER\" in \"~\"|\"~\"/*) FOLDER=\"${HOME}${FOLDER#\\~}\" ;; esac; "
            + "[ -d \"$FOLDER\" ] || FOLDER='/usr/share/aphelio/assets/wallpapers'; "
            + "printf 'RESOLVED:%s\\n' \"$FOLDER\"; "
            + "if [ \"$FOLDER\" = '/usr/share/aphelio/assets/wallpapers' ] && [ -f /usr/share/aphelio/assets/aphelio-wallpaper.png ]; then "
            + "printf '/usr/share/aphelio/assets/aphelio-wallpaper.png\\n'; "
            + "fi; "
            + "find \"$FOLDER\" -maxdepth 2 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.mp4' -o -iname '*.mkv' -o -iname '*.webm' -o -iname '*.mov' \\) 2>/dev/null | sort -u | head -n 60"
        ];
        wallScanProc.running = true;
    }

    Process {
        id: themerProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const txt = text.trim();
                    const idx = txt.indexOf("{");
                    if (idx < 0) return;
                    const end = txt.lastIndexOf("}");
                    const raw = end >= idx ? txt.slice(idx, end + 1) : txt.slice(idx);
                    const pal = JSON.parse(raw);
                    Theme.applyPalette(pal);
                    Theme.settingsChanged();
                } catch (e) {}
            }
        }
    }

    function applyDynamicTheme(wpPath) {
        const wp = String(wpPath || "").trim();
        if (!wp) return;
        if (themerProc.running) themerProc.running = false;
        themerProc.command = ["/usr/local/bin/aphelio-themer", wp, Theme.colorScheme || "vibrant"];
        themerProc.running = true;
    }

    function applyWallpaperImpl(path) {
        const wp = String(path || "").trim();
        if (!wp) return;
        Theme.currentWallpaper = wp;
        const nextRec = [wp];
        for (let i = 0; i < Theme.recentWallpapers.length && nextRec.length < 5; i++) {
            const p = String(Theme.recentWallpapers[i] || "").trim();
            if (p && p !== wp) nextRec.push(p);
        }
        Theme.recentWallpapers = nextRec;
        Theme.settingsChanged();

        const safePath = wp.replace(/'/g, "'\\''");
        if (Theme.isVideoFile(wp)) {
            Quickshell.execDetached(["bash", "-c", "pkill -x mpvpaper 2>/dev/null; pkill -x swaybg 2>/dev/null || true"]);
            videoThumbProc.targetVideo = wp;
            videoThumbProc.running = true;
        } else {
            Quickshell.execDetached(["bash", "-c", "if command -v swww >/dev/null && pgrep -x swww-daemon >/dev/null; then swww img '" + safePath + "' --transition-type fade; else pkill -x mpvpaper 2>/dev/null; pkill -x swaybg 2>/dev/null; setsid swaybg -i '" + safePath + "' -m fill </dev/null >/dev/null 2>&1 & fi"]);
            root.applyDynamicTheme(wp);
        }
        Theme.notify("Wallpaper", "Fondo y paleta actualizados", Theme.cleanWallName(wp));
    }

    Process {
        id: videoThumbProc
        property string targetVideo: ""
        command: ["bash", "-c", "mkdir -p \"$HOME/.cache/aphelio\" && out=\"$HOME/.cache/aphelio/video_wall_thumb.jpg\" && ffmpeg -y -loglevel error -ss 00:00:01 -i '" + targetVideo.replace(/'/g, "'\\''") + "' -vframes 1 -vf 'scale=960:-1' \"$out\" 2>/dev/null && echo \"$out\" || true"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                const out = String(text || "").trim();
                if (out.length > 0) {
                    Theme.videoThumbPath = out;
                    root.applyDynamicTheme(out);
                }
            }
        }
    }

    Process {
        id: wallScanProc
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const items = [];
                const seen = {};
                for (let i = 0; i < lines.length; i++) {
                    const p = lines[i].trim();
                    if (!p) continue;
                    if (p.startsWith("RESOLVED:")) {
                        const res = p.slice(9).trim();
                        if (res && Theme.wallpaperFolder !== res) {
                            Theme.wallpaperFolder = res;
                        }
                        continue;
                    }
                    if (p.indexOf("aphelio-icon") !== -1 || p.indexOf("/previews/") !== -1 || p.endsWith("aphelio-logo.jpg")) continue;
                    if (seen[p]) continue;
                    seen[p] = true;
                    items.push({
                        path: p,
                        name: Theme.cleanWallName(p),
                        isVideo: Theme.isVideoFile(p)
                    });
                }
                const prev = Theme.folderWallpapers || [];
                let changed = (prev.length !== items.length);
                if (!changed) {
                    for (let j = 0; j < items.length; j++) {
                        if (prev[j].path !== items[j].path) {
                            changed = true;
                            break;
                        }
                    }
                }
                if (changed) {
                    Theme.folderWallpapers = items;
                }

                // Garantizar hasta 5 fondos recientes con miniaturas válidas
                const rec = [];
                const recSeen = {};
                function pushRec(candidate) {
                    const c = String(candidate || "").trim();
                    if (!c || recSeen[c] || rec.length >= 5) return;
                    recSeen[c] = true;
                    rec.push(c);
                }
                for (let i = 0; i < Theme.recentWallpapers.length; i++) {
                    pushRec(Theme.recentWallpapers[i]);
                }
                pushRec(Theme.currentWallpaper);
                for (let i = 0; i < items.length && rec.length < 5; i++) {
                    pushRec(items[i].path);
                }
                Theme.recentWallpapers = rec;
            }
        }
    }

    Timer {
        id: wallAutoRefreshTimer
        interval: 2200
        repeat: true
        running: Theme.carouselOpen || Theme.hubOpen || Theme.settingsOpen
        onTriggered: {
            if (!wallScanProc.running) root.scanWallpapers();
        }
    }

    // Detectar si hay audio reproduciéndose en PipeWire (para activar ondas solo con audio real)
    Process {
        id: audioProbeProc
        command: ["bash", "-c", "pactl list sink-inputs 2>/dev/null | grep -q 'Corked: no' && echo 1 || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: {
                Theme.audioStreamActive = (text.trim() === "1");
            }
        }
    }
    Timer {
        interval: 900
        repeat: true
        running: Theme.widgetVisualizerPinned
        onTriggered: {
            if (!audioProbeProc.running) audioProbeProc.running = true;
        }
    }

    Binding {
        target: Theme
        property: "folderPickerActive"
        value: folderPickerProc.running
    }

    Process {
        id: folderPickerProc
        stdout: StdioCollector {
            onStreamFinished: {
                const chosen = text.trim();
                if (chosen.length > 0) {
                    Theme.setWallpaperFolder(chosen);
                    Theme.notify("Wallpapers", "Carpeta actualizada", chosen);
                }
            }
        }
    }

    Connections {
        target: Theme
        function onSettingsChanged() {
            root.pendingSavePayload = JSON.stringify({
                accent: Theme.accent.toString(),
                accentLight: Theme.accentLight.toString(),
                surfaceBase: Theme.surfaceBase.toString(),
                customBarColor: Theme.customBarColor,
                customDockColor: Theme.customDockColor,
                textPrimary: Theme.textPrimary.toString(),
                textSecondary: Theme.textSecondary.toString(),
                textMuted: Theme.textMuted.toString(),
                glassOpacity: Theme.glassOpacity,
                layoutProfile: Theme.layoutProfile,
                savedAphelioProfile: Theme.savedAphelioProfile,
                barStyle: Theme.barStyle,
                barPosition: Theme.barPosition,
                barHeight: Theme.barHeight,
                barMargin: Theme.barMargin,
                barWidthPct: Theme.barWidthPct,
                barIconScale: Theme.barIconScale,
                barAutohide: Theme.barAutohide,
                barItemBubbles: Theme.barItemBubbles,
                barWorkspaceStyle: Theme.barWorkspaceStyle,
                barShowBrand: Theme.barShowBrand,
                barShowWorkspaces: Theme.barShowWorkspaces,
                barShowWindowTitle: Theme.barShowWindowTitle,
                barShowOverview: Theme.barShowOverview,
                barShowSnap: Theme.barShowSnap,
                barShowClock: Theme.barShowClock,
                barShowMedia: Theme.barShowMedia,
                barShowWinCount: Theme.barShowWinCount,
                barShowUpdates: Theme.barShowUpdates,
                barShowWayland: Theme.barShowWayland,
                barShowSystem: Theme.barShowSystem,
                barShowTray: Theme.barShowTray,
                dockEnabled: Theme.dockEnabled,
                dockMode: Theme.dockMode,
                dockStyle: Theme.dockStyle,
                dockShowPinned: Theme.dockShowPinned,
                dockShowLauncher: Theme.dockShowLauncher,
                dockPinnedApps: Theme.dockPinnedApps,
                dockScale: Theme.dockScale,
                dockIconSize: Theme.dockIconSize,
                dockMargin: Theme.dockMargin,
                dockSpacing: Theme.dockSpacing,
                dockRadius: Theme.dockRadius,
                dockConcave: Theme.dockConcave,
                dockBorderWidth: Theme.dockBorderWidth,
                dockOpacity: Theme.dockOpacity,
                dockShowDots: Theme.dockShowDots,
                dockMagnify: Theme.dockMagnify,
                dockMagnifyScale: Theme.dockMagnifyScale,
                dockHoverStyle: Theme.dockHoverStyle,
                naturalScroll: Theme.naturalScroll,
                screenCornersEnabled: Theme.screenCornersEnabled,
                screenCornerRadius: Theme.screenCornerRadius,
                wallFitMode: Theme.wallFitMode,
                menuRadius: Theme.menuRadius,
                cornerRadius: Theme.cornerRadius,
                screenTempK: Theme.screenTempK,
                oledBlack: Theme.oledBlack,
                animScale: Theme.animScale,
                desktopClockEnabled: Theme.desktopClockEnabled,
                lockClock24h: Theme.lockClock24h,
                lockClockAccent: Theme.lockClockAccent,
                lockClockStyle: Theme.lockClockStyle,
                lockShowSeconds: Theme.lockShowSeconds,
                lockShowMedia: Theme.lockShowMedia,
                lockShowTopPill: Theme.lockShowTopPill,
                lockShowClock: Theme.lockShowClock,
                lockShowTelemetry: Theme.lockShowTelemetry,
                lockShowPower: Theme.lockShowPower,
                lockShowAvatar: Theme.lockShowAvatar,
                lockShowQuote: Theme.lockShowQuote,
                lockCustomText: Theme.lockCustomText,
                lockAuthX: Theme.lockAuthX,
                lockAuthY: Theme.lockAuthY,
                lockAuthScale: Theme.lockAuthScale,
                lockTelX: Theme.lockTelX,
                lockTelY: Theme.lockTelY,
                lockTelScale: Theme.lockTelScale,
                lockMediaX: Theme.lockMediaX,
                lockMediaY: Theme.lockMediaY,
                lockMediaScale: Theme.lockMediaScale,
                lockQuoteX: Theme.lockQuoteX,
                lockQuoteY: Theme.lockQuoteY,
                lockQuoteScale: Theme.lockQuoteScale,
                lockBlurIntensity: Theme.lockBlurIntensity,
                lockTintIntensity: Theme.lockTintIntensity,
                lockDnd: Theme.lockDnd,
                lockGraceSec: Theme.lockGraceSec,
                idleLockMin: Theme.idleLockMin,
                lockOnBoot: Theme.lockOnBoot,
                idleScreenOffMin: Theme.idleScreenOffMin,
                idleSleepMin: Theme.idleSleepMin,
                lockBeforeSleep: Theme.lockBeforeSleep,
                notifDurationMs: Theme.notifDurationMs,
                osdEnabled: Theme.osdEnabled,
                osdDurationMs: Theme.osdDurationMs,
                launcherCols: Theme.launcherCols,
                shotCopyClipboard: Theme.shotCopyClipboard,
                shotSaveFile: Theme.shotSaveFile,
                shotShowCursor: Theme.shotShowCursor,
                shotFreezeScreen: Theme.shotFreezeScreen,
                shotFormat: Theme.shotFormat,
                shotDir: Theme.shotDir,
                shellAvatarPath: Theme.shellAvatarPath,
                shellCircularAvatar: Theme.shellCircularAvatar,
                clipHistorySize: Theme.clipHistorySize,
                kbdLayout: Theme.kbdLayout,
                currentWallpaper: Theme.currentWallpaper,
                wallpaperFolder: Theme.wallpaperFolder,
                colorScheme: Theme.colorScheme,
                wallpaperViewerStyle: Theme.wallpaperViewerStyle,
                launcherStyle: Theme.launcherStyle,
                widgetClockPinned: Theme.widgetClockPinned,
                widgetTelemetryPinned: Theme.widgetTelemetryPinned,
                widgetMediaPinned: Theme.widgetMediaPinned,
                widgetWeatherPinned: Theme.widgetWeatherPinned,
                widgetDatePinned: Theme.widgetDatePinned,
                widgetNotesPinned: Theme.widgetNotesPinned,
                widgetNetworkPinned: Theme.widgetNetworkPinned,
                widgetAudioPinned: Theme.widgetAudioPinned,
                widgetCalendarPinned: Theme.widgetCalendarPinned,
                widgetGpuPinned: Theme.widgetGpuPinned,
                widgetShortcutsPinned: Theme.widgetShortcutsPinned,
                widgetGamePinned: Theme.widgetGamePinned,
                widgetPomodoroPinned: Theme.widgetPomodoroPinned,
                widgetGalleryPinned: Theme.widgetGalleryPinned,
                widgetVisualizerPinned: Theme.widgetVisualizerPinned,
                widgetOrbPinned: Theme.widgetOrbPinned,
                widgetCompassPinned: Theme.widgetCompassPinned,
                widgetQuotePinned: Theme.widgetQuotePinned,
                widgetGalleryFolder: Theme.widgetGalleryFolder,
                widgetClockStyle: Theme.widgetClockStyle,
                stickyNoteText: Theme.stickyNoteText,
                stickyNoteColor: Theme.stickyNoteColor,
                widgetClockX: Theme.widgetClockX,
                widgetClockY: Theme.widgetClockY,
                widgetTelemetryX: Theme.widgetTelemetryX,
                widgetTelemetryY: Theme.widgetTelemetryY,
                widgetMediaX: Theme.widgetMediaX,
                widgetMediaY: Theme.widgetMediaY,
                widgetWeatherX: Theme.widgetWeatherX,
                widgetWeatherY: Theme.widgetWeatherY,
                widgetDateX: Theme.widgetDateX,
                widgetDateY: Theme.widgetDateY,
                widgetNotesX: Theme.widgetNotesX,
                widgetNotesY: Theme.widgetNotesY,
                widgetNetworkX: Theme.widgetNetworkX,
                widgetNetworkY: Theme.widgetNetworkY,
                widgetAudioX: Theme.widgetAudioX,
                widgetAudioY: Theme.widgetAudioY,
                widgetCalendarX: Theme.widgetCalendarX,
                widgetCalendarY: Theme.widgetCalendarY,
                widgetClockScale: Theme.widgetClockScale,
                widgetTelemetryScale: Theme.widgetTelemetryScale,
                widgetMediaScale: Theme.widgetMediaScale,
                widgetWeatherScale: Theme.widgetWeatherScale,
                widgetDateScale: Theme.widgetDateScale,
                widgetNotesScale: Theme.widgetNotesScale,
                widgetNetworkScale: Theme.widgetNetworkScale,
                widgetAudioScale: Theme.widgetAudioScale,
                widgetCalendarScale: Theme.widgetCalendarScale,
                widgetGpuX: Theme.widgetGpuX,
                widgetGpuY: Theme.widgetGpuY,
                widgetGpuScale: Theme.widgetGpuScale,
                widgetShortcutsX: Theme.widgetShortcutsX,
                widgetShortcutsY: Theme.widgetShortcutsY,
                widgetShortcutsScale: Theme.widgetShortcutsScale,
                widgetGameX: Theme.widgetGameX,
                widgetGameY: Theme.widgetGameY,
                widgetGameScale: Theme.widgetGameScale,
                widgetPomodoroX: Theme.widgetPomodoroX,
                widgetPomodoroY: Theme.widgetPomodoroY,
                widgetPomodoroScale: Theme.widgetPomodoroScale,
                widgetGalleryX: Theme.widgetGalleryX,
                widgetGalleryY: Theme.widgetGalleryY,
                widgetGalleryScale: Theme.widgetGalleryScale,
                widgetVisualizerX: Theme.widgetVisualizerX,
                widgetVisualizerY: Theme.widgetVisualizerY,
                widgetVisualizerScale: Theme.widgetVisualizerScale,
                widgetVisualizerW: Theme.widgetVisualizerW,
                widgetVisualizerH: Theme.widgetVisualizerH,
                widgetOrbX: Theme.widgetOrbX,
                widgetOrbY: Theme.widgetOrbY,
                widgetOrbScale: Theme.widgetOrbScale,
                widgetCompassX: Theme.widgetCompassX,
                widgetCompassY: Theme.widgetCompassY,
                widgetCompassScale: Theme.widgetCompassScale,
                widgetQuoteX: Theme.widgetQuoteX,
                widgetQuoteY: Theme.widgetQuoteY,
                widgetQuoteScale: Theme.widgetQuoteScale,
                recentWallpapers: Theme.recentWallpapers,
                firstBootDone: Theme.firstBootDone,
                powerProfile: Theme.powerProfile,
                accent: Theme.accent.toString(),
                accentLight: Theme.accentLight.toString(),
                surfaceBase: Theme.surfaceBase.toString(),
                customBarColor: Theme.customBarColor,
                customDockColor: Theme.customDockColor,
                textPrimary: Theme.textPrimary.toString(),
                textSecondary: Theme.textSecondary.toString(),
                textMuted: Theme.textMuted.toString()
            });
            saveDebounceTimer.restart();
        }

        function onIdleConfigChanged() {
            root.applyIdleConfig();
        }

        function onScreenshotRequested() {
            shotDelayTimer.restart();
        }

        function onSwitchCompositorRequested(targetComp) {
            const c = String(targetComp || "").trim();
            if (!c || c === Theme.activeCompositor) return;
            Theme.pendingCompositor = c;
            Theme.closePopovers();
            Theme.bigBangPhase = "implode";
        }

        function onSettingsLoadedChanged() {
            if (Theme.settingsLoaded && !Theme.firstBootDone && !Theme.locked) {
                Theme.welcomeOpen = true;
            }
        }

        function onLockedChanged() {
            if (!Theme.locked && Theme.settingsLoaded && !Theme.firstBootDone) {
                Theme.welcomeOpen = true;
            }
        }

        function onNotifyRequested(appName, summary, body) {
            root.pushNotification(appName, summary, body, true);
        }

        function onWallpaperApplyRequested(path) {
            root.applyWallpaperImpl(path);
        }

        function onColorSchemeApplyRequested(scheme) {
            root.applyDynamicTheme(Theme.currentWallpaper);
        }

        function onFolderScanRequested() {
            root.scanWallpapers();
        }

        function onFolderPickerRequested() {
            if (folderPickerProc.running) return;
            const cur = String(Theme.wallpaperFolder || "").replace(/'/g, "'\\''");
            folderPickerProc.command = [
                "bash", "-c",
                "CUR='" + cur + "'; "
                + "case \"$CUR\" in \"~\"|\"~\"/*) CUR=\"${HOME}${CUR#\\~}\" ;; esac; "
                + "[ -d \"$CUR\" ] || CUR=\"$HOME\"; "
                + "if command -v kdialog >/dev/null 2>&1; then "
                + "QT_QPA_PLATFORM=wayland QT_QPA_PLATFORMTHEME=kde QT_STYLE_OVERRIDE=Breeze kdialog --getexistingdirectory \"$CUR\" --title 'Elegir carpeta de Wallpapers' 2>/dev/null || true; "
                + "elif python3 -c 'import PySide6.QtWidgets' >/dev/null 2>&1; then "
                + "QT_QPA_PLATFORM=wayland QT_QPA_PLATFORMTHEME=kde QT_STYLE_OVERRIDE=Breeze python3 - \"$CUR\" <<'PY'\nimport sys\nfrom PySide6.QtCore import QTimer\nfrom PySide6.QtWidgets import QApplication, QFileDialog\napp = QApplication(sys.argv)\ndlg = QFileDialog(None, 'Elegir carpeta de Wallpapers', sys.argv[1])\ndlg.setFileMode(QFileDialog.Directory)\ndlg.setOption(QFileDialog.ShowDirsOnly, True)\nQTimer.singleShot(80, lambda: (dlg.raise_(), dlg.activateWindow()))\nif dlg.exec():\n    files = dlg.selectedFiles()\n    if files: print(files[0])\nPY\n"
                + "elif command -v zenity >/dev/null 2>&1; then "
                + "zenity --file-selection --directory --title='Elegir carpeta de Wallpapers (Fotos / Videos)' --filename=\"$CUR/\" 2>/dev/null || true; "
                + "fi"
            ];
            folderPickerProc.running = true;
        }
    }

    // Detección de capacidades reales del sistema al arranque
    Process {
        id: initHardwareProc
        command: [
            "bash", "-c",
            "printf 'BACKLIGHT:%s\\n' \"$( [ -n \"$(ls -A /sys/class/backlight 2>/dev/null)\" ] && echo 1 || echo 0 )\"; "
            + "printf 'WIFI:%s\\n' \"$( nmcli -t -f TYPE device 2>/dev/null | grep -qx wifi && echo 1 || echo 0 )\"; "
            + "printf 'BT:%s\\n' \"$( [ -n \"$(ls -A /sys/class/bluetooth 2>/dev/null)\" ] && echo 1 || echo 0 )\"; "
            + "printf 'PERF:%s\\n' \"$( powerprofilesctl list 2>/dev/null | grep -q 'performance:' && echo 1 || echo 0 )\"; "
            + "printf 'PPROF:%s\\n' \"$( powerprofilesctl get 2>/dev/null || echo balanced )\"; "
            + "printf 'UFW:%s\\n' \"$( sudo -n ufw status 2>/dev/null | grep -qi 'Status: active' && echo 1 || echo 0 )\"; "
            + "printf 'CPUMODEL:%s\\n' \"$( awk -F: '/model name/{gsub(/^[ \\t]+/, \"\", $2); print $2; exit}' /proc/cpuinfo )\"; "
            + "printf 'GPUMODEL:%s\\n' \"$( lspci 2>/dev/null | grep -iE 'vga|3d|display' | head -n1 | sed 's/.*: //' )\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const ln = lines[i].trim();
                    if (ln.startsWith("BACKLIGHT:")) {
                        Theme.hasBacklight = (ln.slice(10) === "1");
                    } else if (ln.startsWith("WIFI:")) {
                        Theme.hasWifi = (ln.slice(5) === "1");
                    } else if (ln.startsWith("BT:")) {
                        Theme.hasBluetooth = (ln.slice(3) === "1");
                        if (!Theme.hasBluetooth) {
                            Theme.btEnabled = false;
                            Theme.btStatus = "Sin adaptador";
                        }
                    } else if (ln.startsWith("PERF:")) {
                        Theme.hasPerformanceProfile = (ln.slice(5) === "1");
                    } else if (ln.startsWith("PPROF:")) {
                        const prof = ln.slice(6).trim();
                        if (prof === "performance" || prof === "balanced" || prof === "power-saver") {
                            if (Theme.hasPerformanceProfile || prof === "power-saver") {
                                Theme.powerProfile = prof;
                                Theme.turboActive = (prof === "performance");
                            }
                        }
                    } else if (ln.startsWith("UFW:")) {
                        Theme.ufwActive = (ln.slice(4) === "1");
                    } else if (ln.startsWith("CPUMODEL:")) {
                        const cm = ln.slice(9).trim();
                        if (cm.length > 0) Theme.cpuModel = cm;
                    } else if (ln.startsWith("GPUMODEL:")) {
                        const gm = ln.slice(9).trim();
                        if (gm.length > 0) Theme.gpuModel = gm;
                    }
                }
            }
        }
    }

    Process {
        id: overviewSnapProc
        command: ["/usr/local/bin/aphelio-winshot"]
        onExited: Theme.overviewOpen = true
    }

    Component.onCompleted: {
        loadSettingsProc.running = true;
        initHardwareProc.running = true;
    }

    // Espectro de audio real en vivo (PipeWire FFT via aphelio-spectrum)
    Process {
        id: spectrumProc
        running: Theme.widgetVisualizerPinned || Theme.widgetCircleVisPinned || Theme.widgetAphelioDiscPinned || Theme.hubOpen || Theme.widgetMediaPinned
        command: ["/usr/local/bin/aphelio-spectrum"]
        stdout: SplitParser {
            onRead: function(line) {
                const parts = line.trim().split(",");
                if (parts.length >= 24) {
                    const arr = [];
                    let maxVal = 0;
                    for (let i = 0; i < 24; i++) {
                        const v = Math.max(0, Math.min(100, parseInt(parts[i], 10) || 0));
                        if (v > maxVal) maxVal = v;
                        arr.push(v);
                    }
                    Theme.audioBands = arr;
                    Theme.audioHasSignal = (maxVal > 3);
                }
            }
        }
    }

    // Telemetría periódica en vivo (sin falsos positivos de LED ni sinks inexistentes)
    Process {
        id: telemetryProc
        command: [
            "bash", "-c",
            "awk '/^cpu /{tot=$2+$3+$4+$5+$6+$7+$8; idle=$5+$6; printf \"CPU:%d:%d\\n\", tot, idle}' /proc/stat; "
            + "awk -F: '/cpu MHz/{gsub(/^[ \\t]+/, \"\", $2); printf \"CPUFREQ:%.0f MHz\\n\", $2; exit}' /proc/cpuinfo; "
            + "awk '/MemTotal/{t=$2} /MemAvailable/{a=$2} END{u=(t-a)/1048576; p=int((t-a)*100/t); printf \"RAM:%.1fG:%d\\n\", u, p}' /proc/meminfo; "
            + "wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk '/^Volume:/{printf \"VOL:%d:%s\\n\", int($2*100+0.5), ($3==\"[MUTED]\"?1:0)}' || true; "
            + "if [ -n \"$(ls -A /sys/class/backlight 2>/dev/null)\" ]; then brightnessctl -c backlight -m 2>/dev/null | awk -F, '{gsub(\"%\",\"\",$4); printf \"BRI:%d\\n\", $4}'; fi; "
            + "printf 'NETSTATE:%s\\n' \"$(nmcli networking 2>/dev/null || true)\"; "
            + "printf 'WIFIRADIO:%s\\n' \"$(nmcli radio wifi 2>/dev/null || true)\"; "
            + "nmcli -t -f NAME,TYPE connection show --active 2>/dev/null | grep -v ':loopback$' | head -n1 | awk '{printf \"NET:%s\\n\", $0}' || true; "
            + "cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n1 | awk '{printf \"BAT:%s%%\\n\", $1}' || true; "
            + "for z in /sys/class/thermal/thermal_zone*/temp; do v=$(cat \"$z\" 2>/dev/null); if [ -n \"$v\" ] && [ \"$v\" -ge 15000 ] && [ \"$v\" -le 115000 ]; then printf \"TEMP:%d°C\\n\" $((v/1000)); break; fi; done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const prevVol = Theme.volumePct;
                const prevMuted = Theme.muted;
                const prevBri = Theme.brightnessPct;
                let sawAudio = false;
                let sawBri = false;
                let sawNet = false;
                let netName = "";
                let netType = "";
                let netState = "";
                let wifiRadio = "";

                for (let i = 0; i < lines.length; i++) {
                    const ln = lines[i];
                    if (ln.startsWith("CPU:")) {
                        const p = ln.split(":");
                        const tot = Number(p[1]);
                        const idle = Number(p[2]);
                        const dt = tot - root.prevCpuTot;
                        const di = idle - root.prevCpuIdle;
                        if (root.prevCpuTot > 0 && dt > 0) {
                            Theme.cpuPct = Math.max(0, Math.min(100, Math.round(100 * (dt - di) / dt)));
                        }
                        root.prevCpuTot = tot;
                        root.prevCpuIdle = idle;
                    } else if (ln.startsWith("RAM:")) {
                        const p = ln.split(":");
                        Theme.ramUsed = p[1];
                        Theme.ramPct = Number(p[2]);
                        Theme.pushTelemetrySample();
                    } else if (ln.startsWith("VOL:")) {
                        sawAudio = true;
                        const p = ln.split(":");
                        Theme.volumePct = Math.max(0, Math.min(100, Number(p[1])));
                        Theme.muted = (p[2] === "1");
                    } else if (ln.startsWith("BRI:")) {
                        sawBri = true;
                        Theme.hasBacklight = true;
                        const b = Number(ln.slice(4));
                        if (!isNaN(b) && b >= 1) Theme.brightnessPct = Math.max(15, Math.min(100, b));
                    } else if (ln.startsWith("NETSTATE:")) {
                        netState = ln.slice(9).trim();
                    } else if (ln.startsWith("WIFIRADIO:")) {
                        wifiRadio = ln.slice(10).trim();
                    } else if (ln.startsWith("NET:")) {
                        const raw = ln.slice(4).trim();
                        if (raw.length > 0) {
                            sawNet = true;
                            const idx = raw.lastIndexOf(":");
                            netName = idx > 0 ? raw.slice(0, idx).trim() : raw;
                            netType = idx > 0 ? raw.slice(idx + 1).trim() : "";
                        }
                    } else if (ln.startsWith("BAT:")) {
                        Theme.batteryPct = ln.slice(4);
                    } else if (ln.startsWith("TEMP:")) {
                        Theme.tempStr = ln.slice(5);
                    } else if (ln.startsWith("CPUFREQ:")) {
                        Theme.cpuFreqMhz = ln.slice(8).trim();
                    }
                }

                Theme.hasAudioSink = sawAudio;

                if (root.telemetryInitialized) {
                    if (sawAudio && (Theme.volumePct !== prevVol || Theme.muted !== prevMuted)) {
                        Theme.showOsd(Theme.muted ? "󰖁" : "󰕾", Theme.muted ? "Silencio" : "Volumen", Theme.muted ? 0 : Theme.volumePct);
                    } else if (sawBri && Theme.brightnessPct !== prevBri) {
                        Theme.showOsd("󰃠", "Brillo", Theme.brightnessPct);
                    }
                }
                root.telemetryInitialized = true;

                if (sawNet) {
                    Theme.wifiSsid = netName || "Conectado";
                    if (netType.indexOf("wireless") !== -1 || netType.indexOf("wifi") !== -1) {
                        Theme.netDeviceType = "wifi";
                        Theme.hasWifi = true;
                    } else {
                        Theme.netDeviceType = "ethernet";
                    }
                    Theme.wifiEnabled = (netState !== "disabled");
                    Theme.airplaneActive = (netState === "disabled");
                } else {
                    Theme.netDeviceType = Theme.hasWifi ? "wifi" : "ethernet";
                    if (netState === "disabled") {
                        Theme.wifiSsid = "Red desactivada";
                        Theme.wifiEnabled = false;
                        Theme.airplaneActive = true;
                    } else if (Theme.hasWifi && wifiRadio === "disabled") {
                        Theme.wifiSsid = "Wi-Fi apagado";
                        Theme.wifiEnabled = false;
                        Theme.airplaneActive = true;
                    } else {
                        Theme.wifiSsid = "Sin conexión";
                        Theme.wifiEnabled = (netState === "enabled");
                        Theme.airplaneActive = false;
                    }
                }
            }
        }
    }

    Binding {
        target: Theme
        property: "openWindows"
        value: ToplevelManager.toplevels.values.length
    }

    Binding {
        target: Theme
        property: "activeWindowTitle"
        value: (ToplevelManager.activeToplevel && ToplevelManager.activeToplevel.title && !ToplevelManager.activeToplevel.title.startsWith("aphelio-"))
            ? ToplevelManager.activeToplevel.title
            : "Escritorio — Aphelio Wayland"
    }

    Process {
        id: updatesProc
        command: ["bash", "-c", "(checkupdates 2>/dev/null || pacman -Qu 2>/dev/null) | wc -l"]
        stdout: StdioCollector {
            onStreamFinished: {
                const n = Number(text.trim());
                if (!isNaN(n)) {
                    if (n > 0 && n !== Theme.pendingUpdates) {
                        Quickshell.execDetached(["notify-send", "-a", "Aphelio OS", "-i", "system-software-update", "Actualizaciones disponibles", "Hay " + n + " paquete(s) listos para actualizar. Haz clic en 'act.' en la barra superior."]);
                    }
                    Theme.pendingUpdates = n;
                }
            }
        }
    }

    Timer {
        interval: 2500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!telemetryProc.running) telemetryProc.running = true;
        }
    }

    Timer {
        interval: 120000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!updatesProc.running) updatesProc.running = true;
        }
    }

    DesktopSurface {}
    ScreenOverlay {}
    ToastOverlay { id: toastOverlay }
    OsdOverlay {}
    TopBar {}
    EdgeDocks {}
    BottomDock {}

    // Carga bajo demanda (Loader) para ahorrar RAM y contextos GL en reposo
    Timer {
        id: gcTimer
        interval: 1200
        repeat: false
        onTriggered: gc()
    }
    Loader {
        active: Theme.ccOpen
        onActiveChanged: if (!active) gcTimer.restart()
        sourceComponent: ControlCenter { notifModel: notificationsList }
    }
    Loader {
        active: Theme.hubOpen
        onActiveChanged: if (!active) gcTimer.restart()
        source: "modules/CentralHub.qml"
    }
    Loader {
        active: Theme.carouselOpen
        onActiveChanged: if (!active) gcTimer.restart()
        source: "modules/WallpaperCarousel.qml"
    }
    Loader {
        active: Theme.launcherOpen
        onActiveChanged: if (!active) gcTimer.restart()
        source: "modules/Launcher.qml"
    }
    Loader {
        active: Theme.overviewOpen
        onActiveChanged: if (!active) gcTimer.restart()
        source: "modules/TaskView.qml"
    }
    Loader {
        active: Theme.snapOpen
        onActiveChanged: if (!active) gcTimer.restart()
        source: "modules/SnapLayouts.qml"
    }
    Process {
        id: snapWatchProc
        command: ["/usr/local/bin/aphelio-snap-watch"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                const line = String(data || "").trim();
                if (!line) return;
                if (line === "OPEN") {
                    const hasActiveWin = Theme.openWindows > 0
                        && ToplevelManager.activeToplevel
                        && ToplevelManager.activeToplevel.activated;
                    const busyUi = Theme.widgetEditMode
                        || Theme.draggingWidgetId !== ""
                        || Theme.hubOpen || Theme.ccOpen || Theme.launcherOpen
                        || Theme.carouselOpen || Theme.overviewOpen;
                    if (hasActiveWin && !busyUi && !Theme.snapOpen && !Theme.locked) {
                        Theme.closePopovers();
                        Theme.snapOpen = true;
                    }
                } else if (line.startsWith("MOVE ")) {
                    const p = line.split(" ");
                    if (p.length >= 3) {
                        Theme.snapDragX = parseFloat(p[1]);
                        Theme.snapDragY = parseFloat(p[2]);
                    }
                } else if (line.startsWith("DROP ")) {
                    const p = line.split(" ");
                    if (p.length >= 3) {
                        Theme.snapDropRequested(parseFloat(p[1]), parseFloat(p[2]));
                    }
                    Theme.snapDragX = -1;
                    Theme.snapDragY = -1;
                }
            }
        }
    }
    Timer {
        id: settingsWarmupTimer
        interval: 3500
        running: true
        repeat: false
        onTriggered: settingsLoader.warmed = true
    }
    Loader {
        id: settingsLoader
        property bool warmed: false
        active: warmed || Theme.settingsOpen
        asynchronous: true
        source: "modules/SettingsModal.qml"
    }
    Loader {
        active: Theme.taskMgrOpen
        onActiveChanged: if (!active) gcTimer.restart()
        source: "modules/TaskManager.qml"
    }
    Loader {
        active: Theme.welcomeOpen
        onActiveChanged: if (!active) gcTimer.restart()
        source: "modules/WelcomeWizard.qml"
    }
    Loader {
        active: Theme.screenshotEditorOpen
        onActiveChanged: if (!active) gcTimer.restart()
        source: "modules/ScreenshotEditor.qml"
    }

    Timer {
        id: shotDelayTimer
        interval: 260
        repeat: false
        onTriggered: shotCaptureProc.running = true
    }

    Process {
        id: shotCaptureProc
        command: ["bash", "-c", "mkdir -p \"$HOME/Imágenes/Capturas\" && FILE=\"$HOME/Imágenes/Capturas/aphelio-$(date +%Y%m%d-%H%M%S).png\" && grim \"$FILE\" && (wl-copy < \"$FILE\" 2>/dev/null || true) && echo \"$FILE\""]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                const file = String(text || "").trim();
                if (file.length > 0) {
                    Theme.screenshotFlash = true;
                    shotFlashTimer.restart();
                    Theme.screenshotPath = file;
                    Theme.screenshotEditorOpen = true;
                }
            }
        }
    }

    Timer {
        id: shotFlashTimer
        interval: 260
        repeat: false
        onTriggered: Theme.screenshotFlash = false
    }

    // Detectar compositor activo y explosión Big Bang si venimos de un cambio
    Process {
        id: detectCompositorProc
        command: ["bash", "-c", "if [ -n \"$NIRI_SOCKET\" ]; then echo COMP:niri; elif [ -n \"$HYPRLAND_INSTANCE_SIGNATURE\" ]; then echo COMP:hyprland; else echo COMP:labwc; fi; if [ -f /tmp/.aphelio_bigbang_in ]; then rm -f /tmp/.aphelio_bigbang_in; echo BIGBANG:1; fi"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = String(text || "").trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const l = lines[i].trim();
                    if (l.indexOf("COMP:") === 0) Theme.activeCompositor = l.slice(5);
                    else if (l === "BIGBANG:1") Theme.bigBangPhase = "explode";
                }
            }
        }
    }

    Loader {
        active: Theme.bigBangPhase !== "none"
        sourceComponent: BigBangOverlay {
            onImplosionCompleted: {
                const tc = Theme.pendingCompositor || "labwc";
                Quickshell.execDetached(["bash", "-c", "mkdir -p \"$HOME/.config/aphelio\"; echo '" + tc + "' > \"$HOME/.config/aphelio/compositor\"; touch /tmp/.aphelio_bigbang_in; pkill -f '[l]abwc/autostart' 2>/dev/null; pkill -TERM -x start-hyprland 2>/dev/null; pkill -TERM -x labwc 2>/dev/null; pkill -TERM -x niri 2>/dev/null; pkill -TERM -x Hyprland 2>/dev/null; true"]);
            }
        }
    }

    // Flash cinemático de obturador al capturar pantalla
    PanelWindow {
        visible: Theme.screenshotFlash
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "aphelio-shot-flash"

        Rectangle {
            anchors.fill: parent
            color: "#ffffff"
            opacity: Theme.screenshotFlash ? 0.65 : 0.0
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }
    }
    Loader {
        active: Theme.locked
        onActiveChanged: if (!active) gcTimer.restart()
        sourceComponent: LockScreen { notifModel: notificationsList }
    }
}
