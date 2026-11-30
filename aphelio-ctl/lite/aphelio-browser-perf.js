// Aphelio OS Lite — Browser Performance, Video Hardware Decoding & Security (Zen Browser & Firefox)

// 1. Arranque rápido y bajo consumo de RAM en portátiles antiguos
pref("dom.ipc.processCount", 2);
pref("dom.ipc.processCount.webIsolated", 1);
pref("fission.webContentIsolationStrategy", 0);
pref("browser.tabs.unloadOnLowMemory", true);
pref("browser.sessionstore.interval", 60000);
pref("browser.startup.preXulSkeletonUI", true);
pref("accessibility.force_disabled", 1);

// 2. Búsquedas y DNS ultra rápidos (prefetched + caché ampliada + sin bloqueos IPv6/HTTP3 en Wi-Fi antiguo)
pref("network.http.http3.enable", false);
pref("network.dns.disableIPv6", true);
pref("network.dns.disablePrefetch", false);
pref("network.dns.disablePrefetchFromHTTPS", false);
pref("network.predictor.enabled", true);
pref("network.dnsCacheEntries", 4000);
pref("network.dnsCacheExpiration", 3600);
pref("network.http.speculative-parallel-limit", 6);

// 3. Caché equilibrada para discos HDD y poca RAM
pref("browser.cache.disk.enable", true);
pref("browser.cache.disk.capacity", 524288);
pref("browser.cache.memory.enable", true);
pref("browser.cache.memory.capacity", 131072);

// 4. Interfaz ágil sin animaciones pesadas
pref("general.smoothScroll", false);
pref("toolkit.cosmeticAnimations.enabled", false);
pref("browser.tabs.animate", false);
pref("browser.fullscreen.animate", false);

// 5. Reproducción de video fluida sin cortes (VA-API hardware decoding + evitar AV1 por software en CPUs viejas)
pref("media.hardware-video-decoding.enabled", true);
pref("media.hardware-video-decoding.force-enabled", true);
pref("media.ffmpeg.vaapi.enabled", true);
pref("media.rdd-ffmpeg.enabled", true);
pref("media.av1.enabled", false);
pref("media.ffvpx.enabled", false);
pref("media.rdd-ffvpx.enabled", false);
pref("media.navigator.mediacapabilities.enabled", false);
pref("gfx.webrender.software", false);

// 6. Seguridad, privacidad y cero telemetría
pref("dom.security.https_only_mode", true);
pref("privacy.trackingprotection.enabled", true);
pref("privacy.trackingprotection.socialtracking.enabled", true);
pref("network.IDN_show_punycode", true);
pref("extensions.autoDisableScopes", 0);
pref("extensions.enabledScopes", 15);
pref("datareporting.healthreport.uploadEnabled", false);
pref("toolkit.telemetry.enabled", false);
pref("browser.newtabpage.activity-stream.feeds.telemetry", false);
pref("browser.newtabpage.activity-stream.telemetry", false);
