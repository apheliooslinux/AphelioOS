#!/usr/bin/env python3
"""Aphelio AppGallery — Backend real de tienda de aplicaciones (Pacman + Flathub)."""

import hashlib
import http.server
import json
import os
import shutil
import socketserver
import subprocess
import threading
import time
import urllib.parse
from pathlib import Path

PORT = 8767
BASE_DIR = Path(__file__).resolve().parent
STATIC_DIR = BASE_DIR / "static"
REVIEWS_FILE = Path.home() / ".local" / "share" / "aphelio-store" / "reviews.json"
REVIEWS_LOCK = threading.Lock()
PKG_INFO_CACHE = {}
PKG_INFO_LOCK = threading.Lock()

CATALOG = [
    {
        "id": "steam",
        "name": "Steam",
        "developer": "Valve Corporation",
        "category": "juegos",
        "source": "pacman",
        "pkg": "steam",
        "exec": "steam",
        "rating": "4.9",
        "size": "180 MB",
        "color": "#1b2838",
        "icon": "🎮",
        "desc": "Plataforma líder de videojuegos PC con Proton para títulos Windows en Linux.",
        "featured": True,
    },
    {
        "id": "lutris",
        "name": "Lutris",
        "developer": "Lutris Team",
        "category": "juegos",
        "source": "pacman",
        "pkg": "lutris",
        "exec": "lutris",
        "rating": "4.8",
        "size": "45 MB",
        "color": "#f59e0b",
        "icon": "🕹️",
        "desc": "Gestor unificado para Epic Games, GOG, EA App y emuladores con Wine-GE.",
        "featured": True,
    },
    {
        "id": "heroic",
        "name": "Heroic Games",
        "developer": "Heroic Team",
        "category": "flatpak",
        "pkg": "com.heroicgameslauncher.hgl",
        "exec": "flatpak run com.heroicgameslauncher.hgl",
        "rating": "4.8",
        "size": "140 MB",
        "color": "#06b6d4",
        "icon": "⚔️",
        "desc": "Cliente nativo ultra rápido para Epic Games, GOG y Amazon Prime Gaming.",
        "featured": False,
    },
    {
        "id": "prismlauncher",
        "name": "Prism Launcher",
        "developer": "Prism Team",
        "category": "juegos",
        "source": "pacman",
        "pkg": "prismlauncher",
        "exec": "prismlauncher",
        "rating": "4.9",
        "size": "32 MB",
        "color": "#10b981",
        "icon": "🧊",
        "desc": "Launcher moderno de Minecraft con soporte de mods CurseForge y Modrinth.",
        "featured": False,
    },
    {
        "id": "obs-studio",
        "name": "OBS Studio",
        "developer": "OBS Project",
        "category": "multimedia",
        "source": "pacman",
        "pkg": "obs-studio",
        "exec": "obs",
        "rating": "4.9",
        "size": "120 MB",
        "color": "#334155",
        "icon": "🎥",
        "desc": "Grabación de pantalla profesional y streaming en Wayland con PipeWire.",
        "featured": True,
    },
    {
        "id": "blender",
        "name": "Blender",
        "developer": "Blender Foundation",
        "category": "graficos",
        "source": "pacman",
        "pkg": "blender",
        "exec": "blender",
        "rating": "4.9",
        "size": "390 MB",
        "color": "#ea580c",
        "icon": "🧊",
        "desc": "Suite profesional de modelado 3D, animación, escultura, VFX y renderizado.",
        "featured": True,
    },
    {
        "id": "gimp",
        "name": "GIMP",
        "developer": "GIMP Team",
        "category": "graficos",
        "source": "pacman",
        "pkg": "gimp",
        "exec": "gimp",
        "rating": "4.7",
        "size": "95 MB",
        "color": "#64748b",
        "icon": "🎨",
        "desc": "Editor avanzado de fotografía, retoque digital y diseño gráfico.",
        "featured": False,
    },
    {
        "id": "krita",
        "name": "Krita",
        "developer": "KDE / Krita",
        "category": "graficos",
        "source": "pacman",
        "pkg": "krita",
        "exec": "krita",
        "rating": "4.9",
        "size": "160 MB",
        "color": "#8b5cf6",
        "icon": "🖌️",
        "desc": "Pintura digital, ilustración y animación 2D profesional.",
        "featured": False,
    },
    {
        "id": "vscode",
        "name": "Code OSS",
        "developer": "Open Source",
        "category": "graficos",
        "source": "pacman",
        "pkg": "code",
        "exec": "code",
        "rating": "4.9",
        "size": "110 MB",
        "color": "#2563eb",
        "icon": "💻",
        "desc": "Editor de código extensible para desarrollo web, Python, C++ y Rust.",
        "featured": False,
    },
    {
        "id": "libreoffice",
        "name": "LibreOffice",
        "developer": "The Document Foundation",
        "category": "productividad",
        "source": "pacman",
        "pkg": "libreoffice-fresh",
        "exec": "libreoffice",
        "rating": "4.7",
        "size": "280 MB",
        "color": "#16a34a",
        "icon": "📄",
        "desc": "Suite ofimática completa compatible con Word, Excel y PowerPoint.",
        "featured": False,
    },
    {
        "id": "obsidian",
        "name": "Obsidian",
        "developer": "Dynalist Inc.",
        "category": "productividad",
        "source": "pacman",
        "pkg": "obsidian",
        "exec": "obsidian",
        "rating": "4.9",
        "size": "130 MB",
        "color": "#7c3aed",
        "icon": "💎",
        "desc": "Base de conocimiento Markdown con grafos de ideas y plugins.",
        "featured": False,
    },
    {
        "id": "discord",
        "name": "Discord",
        "developer": "Discord Inc.",
        "category": "productividad",
        "source": "pacman",
        "pkg": "discord",
        "exec": "discord",
        "rating": "4.6",
        "size": "105 MB",
        "color": "#5865f2",
        "icon": "💬",
        "desc": "Chat de voz, video y comunidades gaming con baja latencia.",
        "featured": False,
    },
    {
        "id": "spotify",
        "name": "Spotify",
        "developer": "Spotify AB",
        "category": "multimedia",
        "source": "flatpak",
        "pkg": "com.spotify.Client",
        "exec": "flatpak run com.spotify.Client",
        "rating": "4.7",
        "size": "165 MB",
        "color": "#1db954",
        "icon": "🎵",
        "desc": "Música y podcasts en streaming integrados con MPRIS en Aphelio OS.",
        "featured": False,
    },
    {
        "id": "vlc",
        "name": "VLC Media Player",
        "developer": "VideoLAN",
        "category": "multimedia",
        "source": "pacman",
        "pkg": "vlc",
        "exec": "vlc",
        "rating": "4.9",
        "size": "55 MB",
        "color": "#f97316",
        "icon": "🎬",
        "desc": "Reproductor multimedia universal con aceleración por hardware.",
        "featured": False,
    },
    {
        "id": "timeshift",
        "name": "Timeshift",
        "developer": "Linux Mint / Tony George",
        "category": "sistema",
        "source": "pacman",
        "pkg": "timeshift",
        "exec": "timeshift-gtk",
        "rating": "4.8",
        "size": "18 MB",
        "color": "#0ea5e9",
        "icon": "🕒",
        "desc": "Crea instantáneas y puntos de restauración seguros de tu sistema.",
        "featured": False,
    },
    {
        "id": "cups",
        "name": "Soporte Impresoras",
        "developer": "OpenPrinting CUPS",
        "category": "sistema",
        "source": "pacman",
        "pkg": "cups",
        "exec": "system-config-printer",
        "rating": "4.6",
        "size": "24 MB",
        "color": "#475569",
        "icon": "🖨️",
        "desc": "Servicio CUPS para detectar e imprimir en impresoras USB y WiFi.",
        "featured": False,
    },
    {"id": "firefox", "name": "Firefox", "developer": "Mozilla", "category": "oficina", "source": "pacman", "pkg": "firefox", "exec": "firefox", "rating": "4.8", "size": "88 MB", "color": "#ea580c", "icon": "🦊", "desc": "Navegador rápido, privado y de código abierto con aceleración Wayland.", "featured": True},
    {"id": "brave", "name": "Brave Browser", "developer": "Brave Software", "category": "oficina", "source": "flatpak", "pkg": "com.brave.Browser", "exec": "flatpak run com.brave.Browser", "rating": "4.8", "size": "155 MB", "color": "#f97316", "icon": "🦁", "desc": "Navegador enfocado en privacidad con bloqueo integrado de rastreadores.", "featured": False},
    {"id": "chromium", "name": "Chromium", "developer": "Chromium Project", "category": "oficina", "source": "pacman", "pkg": "chromium", "exec": "chromium", "rating": "4.7", "size": "110 MB", "color": "#2563eb", "icon": "🌐", "desc": "Navegador web base de código abierto de alto rendimiento.", "featured": False},
    {"id": "telegram", "name": "Telegram Desktop", "developer": "Telegram FZ-LLC", "category": "oficina", "source": "pacman", "pkg": "telegram-desktop", "exec": "Telegram", "rating": "4.9", "size": "52 MB", "color": "#0ea5e9", "icon": "✈️", "desc": "Mensajería instantánea ultrarrápida sincronizada en la nube.", "featured": True},
    {"id": "thunderbird", "name": "Thunderbird", "developer": "Mozilla", "category": "oficina", "source": "pacman", "pkg": "thunderbird", "exec": "thunderbird", "rating": "4.6", "size": "78 MB", "color": "#0284c7", "icon": "📧", "desc": "Cliente profesional de correo electrónico, calendario y contactos.", "featured": False},
    {"id": "onlyoffice", "name": "ONLYOFFICE", "developer": "Ascensio System", "category": "oficina", "source": "flatpak", "pkg": "org.onlyoffice.desktopeditors", "exec": "flatpak run org.onlyoffice.desktopeditors", "rating": "4.8", "size": "320 MB", "color": "#f97316", "icon": "📄", "desc": "Suite ofimática con máxima compatibilidad con Microsoft Word, Excel y PowerPoint.", "featured": False},
    {"id": "qbittorrent", "name": "qBittorrent", "developer": "qBittorrent Team", "category": "oficina", "source": "pacman", "pkg": "qbittorrent", "exec": "qbittorrent", "rating": "4.9", "size": "18 MB", "color": "#2563eb", "icon": "⬇️", "desc": "Cliente BitTorrent ligero, limpio y sin publicidad.", "featured": False},
    {"id": "inkscape", "name": "Inkscape", "developer": "Inkscape Team", "category": "graficos", "source": "pacman", "pkg": "inkscape", "exec": "inkscape", "rating": "4.8", "size": "85 MB", "color": "#334155", "icon": "✒️", "desc": "Editor profesional de gráficos vectoriales SVG e ilustración.", "featured": False},
    {"id": "kdenlive", "name": "Kdenlive", "developer": "KDE", "category": "multimedia", "source": "pacman", "pkg": "kdenlive", "exec": "kdenlive", "rating": "4.8", "size": "145 MB", "color": "#3b82f6", "icon": "🎞️", "desc": "Editor de video multipista no lineal potente y nativo de KDE.", "featured": True},
    {"id": "darktable", "name": "Darktable", "developer": "Darktable Team", "category": "graficos", "source": "pacman", "pkg": "darktable", "exec": "darktable", "rating": "4.7", "size": "62 MB", "color": "#475569", "icon": "📷", "desc": "Revelado fotográfico RAW profesional estilo Lightroom.", "featured": False},
    {"id": "shotcut", "name": "Shotcut", "developer": "Meltytech", "category": "multimedia", "source": "pacman", "pkg": "shotcut", "exec": "shotcut", "rating": "4.6", "size": "95 MB", "color": "#0284c7", "icon": "🎬", "desc": "Editor de video multiplataforma con soporte 4K y filtros GPU.", "featured": False},
    {"id": "audacity", "name": "Audacity", "developer": "Muse Group", "category": "multimedia", "source": "pacman", "pkg": "audacity", "exec": "audacity", "rating": "4.7", "size": "48 MB", "color": "#1d4ed8", "icon": "🎙️", "desc": "Editor y grabador de audio multipista clásico y versátil.", "featured": False},
    {"id": "mpv", "name": "MPV Player", "developer": "mpv.io", "category": "multimedia", "source": "pacman", "pkg": "mpv", "exec": "mpv", "rating": "4.9", "size": "14 MB", "color": "#7c3aed", "icon": "▶️", "desc": "Reproductor de video minimalista con aceleración por hardware Vulkan/VAAPI.", "featured": False},
    {"id": "handbrake", "name": "HandBrake", "developer": "HandBrake Team", "category": "multimedia", "source": "pacman", "pkg": "handbrake", "exec": "ghb", "rating": "4.8", "size": "34 MB", "color": "#0ea5e9", "icon": "🍍", "desc": "Transcodificador de video de alta velocidad a H.265/AV1.", "featured": False},
    {"id": "bottles", "name": "Bottles", "developer": "usebottles", "category": "juegos", "source": "flatpak", "pkg": "com.usebottles.bottles", "exec": "flatpak run com.usebottles.bottles", "rating": "4.8", "size": "125 MB", "color": "#dc2626", "icon": "🍾", "desc": "Ejecuta aplicaciones y juegos de Windows fácilmente con prefijos Wine aislados.", "featured": False},
    {"id": "retroarch", "name": "RetroArch", "developer": "Libretro", "category": "juegos", "source": "pacman", "pkg": "retroarch", "exec": "retroarch", "rating": "4.8", "size": "68 MB", "color": "#334155", "icon": "👾", "desc": "Frontend todo-en-uno para consolas retro, shaders CRT y logros.", "featured": False},
    {"id": "protonup-qt", "name": "ProtonUp-Qt", "developer": "DavidoTek", "category": "juegos", "source": "flatpak", "pkg": "net.davidotek.pupgui2", "exec": "flatpak run net.davidotek.pupgui2", "rating": "4.9", "size": "42 MB", "color": "#2563eb", "icon": "🚀", "desc": "Instala y gestiona versiones Proton-GE y Wine-GE para Steam y Lutris.", "featured": False},
    {"id": "mangohud", "name": "MangoHud", "developer": "flightlessmango", "category": "juegos", "source": "pacman", "pkg": "mangohud", "exec": "mangohud", "rating": "4.9", "size": "8 MB", "color": "#ea580c", "icon": "📊", "desc": "Overlay Vulkan/OpenGL de FPS, temperaturas, CPU y GPU en tiempo real.", "featured": False},
    {"id": "zed", "name": "Zed Editor", "developer": "Zed Industries", "category": "graficos", "source": "pacman", "pkg": "zed", "exec": "zeditor", "rating": "4.9", "size": "64 MB", "color": "#0284c7", "icon": "⚡", "desc": "Editor de código ultrarrápido escrito en Rust con GPU e IA integrada.", "featured": True},
    {"id": "neovim", "name": "Neovim", "developer": "Neovim Project", "category": "graficos", "source": "pacman", "pkg": "neovim", "exec": "kitty -e nvim", "rating": "4.9", "size": "12 MB", "color": "#16a34a", "icon": "💚", "desc": "Editor modal extensible en terminal con Lua y LSP nativo.", "featured": False},
    {"id": "postman", "name": "Postman", "developer": "Postman Inc.", "category": "graficos", "source": "flatpak", "pkg": "com.getpostman.Postman", "exec": "flatpak run com.getpostman.Postman", "rating": "4.7", "size": "165 MB", "color": "#f97316", "icon": "🚀", "desc": "Plataforma completa para probar y documentar APIs REST y GraphQL.", "featured": False},
    {"id": "gparted", "name": "GParted", "developer": "GNOME / GParted", "category": "sistema", "source": "pacman", "pkg": "gparted", "exec": "gparted", "rating": "4.8", "size": "16 MB", "color": "#0ea5e9", "icon": "💽", "desc": "Editor visual avanzado de particiones Btrfs, ext4, NTFS y FAT32.", "featured": False},
    {"id": "virtualbox", "name": "VirtualBox", "developer": "Oracle", "category": "sistema", "source": "pacman", "pkg": "virtualbox", "exec": "virtualbox", "rating": "4.6", "size": "140 MB", "color": "#2563eb", "icon": "📦", "desc": "Hipervisor de máquinas virtuales para probar sistemas operativos.", "featured": False},
    {"id": "wine", "name": "Wine", "developer": "WineHQ", "category": "sistema", "source": "pacman", "pkg": "wine", "exec": "winecfg", "rating": "4.7", "size": "220 MB", "color": "#dc2626", "icon": "🍷", "desc": "Capa de compatibilidad para ejecutar ejecutables .exe de Windows en Linux.", "featured": False},
    {"id": "vesktop", "name": "Vesktop", "developer": "Vencord", "category": "oficina", "source": "flatpak", "pkg": "dev.vencord.Vesktop", "exec": "flatpak run dev.vencord.Vesktop", "rating": "4.9", "size": "115 MB", "color": "#5865f2", "icon": "💬", "desc": "Cliente Discord optimizado para Wayland con audio en screen-share y Vencord.", "featured": False},
    {"id": "docker", "name": "Docker", "developer": "Docker Inc.", "category": "sistema", "source": "pacman", "pkg": "docker", "exec": "kitty -e docker ps", "rating": "4.9", "size": "95 MB", "color": "#0284c7", "icon": "🐳", "desc": "Contenedores de desarrollo ligeros y reproducibles.", "featured": False},
    {"id": "vivaldi", "name": "Vivaldi", "developer": "Vivaldi Tech", "category": "oficina", "source": "pacman", "pkg": "vivaldi", "exec": "vivaldi", "rating": "4.8", "size": "130 MB", "color": "#ef4444", "icon": "🌐", "desc": "Navegador altamente personalizable con pestañas verticales y notas integradas.", "featured": False},
    {"id": "librewolf", "name": "LibreWolf", "developer": "LibreWolf", "category": "oficina", "source": "flatpak", "pkg": "io.gitlab.librewolf-community", "exec": "flatpak run io.gitlab.librewolf-community", "rating": "4.9", "size": "92 MB", "color": "#0ea5e9", "icon": "🐺", "desc": "Fork de Firefox endurecido para máxima privacidad y cero telemetría.", "featured": False},
    {"id": "floorp", "name": "Floorp", "developer": "Ablaze", "category": "oficina", "source": "flatpak", "pkg": "one.ablaze.floorp", "exec": "flatpak run one.ablaze.floorp", "rating": "4.8", "size": "105 MB", "color": "#6366f1", "icon": "🦊", "desc": "Navegador moderno basado en Firefox con barra lateral y espacios de trabajo.", "featured": False},
    {"id": "vscodium", "name": "VSCodium", "developer": "VSCodium", "category": "graficos", "source": "flatpak", "pkg": "com.vscodium.codium", "exec": "flatpak run com.vscodium.codium", "rating": "4.8", "size": "120 MB", "color": "#2563eb", "icon": "💻", "desc": "VS Code 100% libre y sin telemetría de Microsoft.", "featured": False},
    {"id": "intellij", "name": "IntelliJ IDEA", "developer": "JetBrains", "category": "graficos", "source": "flatpak", "pkg": "com.jetbrains.IntelliJ-IDEA-Community", "exec": "flatpak run com.jetbrains.IntelliJ-IDEA-Community", "rating": "4.9", "size": "680 MB", "color": "#e11d48", "icon": "☕", "desc": "IDE profesional para Java, Kotlin, Spring y desarrollo backend.", "featured": False},
    {"id": "pycharm", "name": "PyCharm CE", "developer": "JetBrains", "category": "graficos", "source": "flatpak", "pkg": "com.jetbrains.PyCharm-Community", "exec": "flatpak run com.jetbrains.PyCharm-Community", "rating": "4.8", "size": "540 MB", "color": "#22c55e", "icon": "🐍", "desc": "IDE inteligente de JetBrains dedicado a Python y ciencia de datos.", "featured": False},
    {"id": "android-studio", "name": "Android Studio", "developer": "Google", "category": "graficos", "source": "flatpak", "pkg": "com.google.AndroidStudio", "exec": "flatpak run com.google.AndroidStudio", "rating": "4.8", "size": "980 MB", "color": "#16a34a", "icon": "🤖", "desc": "Entorno oficial para desarrollo Android, Compose y emulador.", "featured": False},
    {"id": "sublime", "name": "Sublime Text", "developer": "Sublime HQ", "category": "graficos", "source": "flatpak", "pkg": "com.sublimetext.three", "exec": "flatpak run com.sublimetext.three", "rating": "4.8", "size": "38 MB", "color": "#f97316", "icon": "📝", "desc": "Editor de texto y código ultrarrápido con edición multicursor.", "featured": False},
    {"id": "dolphin-emu", "name": "Dolphin Emulator", "developer": "Dolphin Team", "category": "juegos", "source": "pacman", "pkg": "dolphin-emu", "exec": "dolphin-emu", "rating": "4.9", "size": "54 MB", "color": "#0284c7", "icon": "🐬", "desc": "Emulador de GameCube y Wii en alta definición 4K con Vulkan.", "featured": False},
    {"id": "pcsx2", "name": "PCSX2", "developer": "PCSX2 Team", "category": "juegos", "source": "flatpak", "pkg": "net.pcsx2.PCSX2", "exec": "flatpak run net.pcsx2.PCSX2", "rating": "4.9", "size": "85 MB", "color": "#2563eb", "icon": "🎮", "desc": "Emulador de PlayStation 2 con escalado 4K y logros RetroAchievements.", "featured": False},
    {"id": "rpcs3", "name": "RPCS3", "developer": "RPCS3 Team", "category": "juegos", "source": "flatpak", "pkg": "net.rpcs3.RPCS3", "exec": "flatpak run net.rpcs3.RPCS3", "rating": "4.8", "size": "110 MB", "color": "#7c3aed", "icon": "🕹️", "desc": "Emulador avanzado de PlayStation 3 con renderizador Vulkan.", "featured": False},
    {"id": "joplin", "name": "Joplin", "developer": "Laurent Cozic", "category": "oficina", "source": "flatpak", "pkg": "net.cozic.joplin_desktop", "exec": "flatpak run net.cozic.joplin_desktop", "rating": "4.8", "size": "140 MB", "color": "#2563eb", "icon": "📓", "desc": "App de notas Markdown y listas de tareas cifradas y sincronizables.", "featured": False},
    {"id": "logseq", "name": "Logseq", "developer": "Logseq Team", "category": "oficina", "source": "flatpak", "pkg": "com.logseq.Logseq", "exec": "flatpak run com.logseq.Logseq", "rating": "4.8", "size": "135 MB", "color": "#0ea5e9", "icon": "🧠", "desc": "Base de conocimiento local en grafo y esquemas diarios.", "featured": False},
    {"id": "okular", "name": "Okular", "developer": "KDE", "category": "oficina", "source": "pacman", "pkg": "okular", "exec": "okular", "rating": "4.8", "size": "32 MB", "color": "#0284c7", "icon": "📑", "desc": "Visor avanzado de PDF, EPUB y documentos con anotaciones.", "featured": False},
    {"id": "calibre", "name": "Calibre", "developer": "Kovid Goyal", "category": "oficina", "source": "pacman", "pkg": "calibre", "exec": "calibre", "rating": "4.8", "size": "150 MB", "color": "#b45309", "icon": "📚", "desc": "Gestor completo de biblioteca de libros electrónicos y lector EPUB.", "featured": False},
    {"id": "signal", "name": "Signal", "developer": "Signal Foundation", "category": "oficina", "source": "pacman", "pkg": "signal-desktop", "exec": "signal-desktop", "rating": "4.9", "size": "145 MB", "color": "#2563eb", "icon": "🔒", "desc": "Mensajería privada con cifrado de extremo a extremo.", "featured": False},
    {"id": "ardour", "name": "Ardour", "developer": "Ardour Team", "category": "multimedia", "source": "pacman", "pkg": "ardour", "exec": "ardour8", "rating": "4.8", "size": "120 MB", "color": "#dc2626", "icon": "🎛️", "desc": "Estación de trabajo de audio digital (DAW) profesional para grabación y mezcla.", "featured": False},
    {"id": "variety", "name": "Variety Wallpapers", "developer": "Peter Levi", "category": "sistema", "source": "pacman", "pkg": "variety", "exec": "variety", "rating": "4.7", "size": "14 MB", "color": "#8b5cf6", "icon": "🖼️", "desc": "Gestor y rotador automático de fondos de pantalla desde carpetas o Unsplash.", "featured": False},
    {"id": "flatseal", "name": "Flatseal", "developer": "Martin Abente", "category": "sistema", "source": "flatpak", "pkg": "com.github.tchx84.Flatseal", "exec": "flatpak run com.github.tchx84.Flatseal", "rating": "4.9", "size": "8 MB", "color": "#3b82f6", "icon": "🛡️", "desc": "Control gráfico de permisos para todas tus aplicaciones Flatpak.", "featured": False},
    {"id": "partitionmanager", "name": "KDE Partition", "developer": "KDE", "category": "sistema", "source": "pacman", "pkg": "partitionmanager", "exec": "partitionmanager", "rating": "4.8", "size": "22 MB", "color": "#0284c7", "icon": "💾", "desc": "Gestor gráfico de discos, particiones Btrfs, NVMe y volúmenes.", "featured": False},
    {"id": "bleachbit", "name": "BleachBit", "developer": "BleachBit", "category": "sistema", "source": "pacman", "pkg": "bleachbit", "exec": "bleachbit", "rating": "4.7", "size": "10 MB", "color": "#dc2626", "icon": "🧹", "desc": "Limpiador profundo de cachés de navegadores, logs y archivos temporales.", "featured": False},
]

# Fix heroic category key
CATALOG[2]["category"] = "juegos"
CATALOG[2]["source"] = "flatpak"

# Catálogo extendido (Navegadores, Música, Exploradores, Terminales, Oficina, Edición, IDEs, Juegos, Sistema)
_EXTENDED_SPECS = [
    # Navegadores Web
    ("chrome", "Google Chrome", "Google", "oficina", "flatpak", "com.google.Chrome", "flatpak run com.google.Chrome", "4.7", "160 MB", "#2563eb", "Navegador web rápido de Google con sincronización completa.", ["google-chrome"]),
    ("edge", "Microsoft Edge", "Microsoft", "oficina", "flatpak", "com.microsoft.Edge", "flatpak run com.microsoft.Edge", "4.6", "175 MB", "#0284c7", "Navegador Chromium de Microsoft con colecciones y herramientas PDF.", ["microsoft-edge"]),
    ("tor-browser", "Tor Browser", "Tor Project", "oficina", "flatpak", "org.torproject.torbrowser-launcher", "flatpak run org.torproject.torbrowser-launcher", "4.8", "120 MB", "#7c3aed", "Navegación anónima en la red Tor contra rastreo y censura.", ["tor-browser"]),
    ("falkon", "Falkon", "KDE", "oficina", "pacman", "falkon", "falkon", "4.5", "28 MB", "#0ea5e9", "Navegador ligero QtWebEngine nativo de KDE.", ["falkon"]),
    ("epiphany", "GNOME Web", "GNOME", "oficina", "pacman", "epiphany", "epiphany", "4.5", "22 MB", "#3b82f6", "Navegador minimalista integrado con GTK4 y Wayland.", ["org.gnome.Epiphany", "web-browser"]),
    # Música y Audio
    ("strawberry", "Strawberry", "Strawberry Team", "multimedia", "pacman", "strawberry", "strawberry", "4.9", "24 MB", "#ec4899", "Reproductor y organizador audiófilo de música local y FLAC.", ["strawberry"]),
    ("rhythmbox", "Rhythmbox", "GNOME", "multimedia", "pacman", "rhythmbox", "rhythmbox", "4.6", "28 MB", "#f97316", "Reproductor de música clásico con radio por internet y podcasts.", ["rhythmbox"]),
    ("elisa", "Elisa", "KDE", "multimedia", "pacman", "elisa", "elisa", "4.8", "26 MB", "#06b6d4", "Reproductor de música moderno y elegante de KDE.", ["elisa"]),
    ("amberol", "Amberol", "Emmanuele Bassi", "multimedia", "flatpak", "io.bassi.Amberol", "flatpak run io.bassi.Amberol", "4.9", "18 MB", "#10b981", "Reproductor de música minimalista con fondo adaptativo al álbum.", ["io.bassi.Amberol", "amberol"]),
    ("lmms", "LMMS", "LMMS Team", "multimedia", "pacman", "lmms", "lmms", "4.7", "65 MB", "#22c55e", "Estación de producción musical con sintetizadores, ritmos y VST.", ["lmms"]),
    ("musescore", "MuseScore", "MuseScore", "multimedia", "pacman", "musescore", "mscore", "4.8", "140 MB", "#2563eb", "Software profesional de composición y notación musical.", ["mscore", "musescore"]),
    ("easyeffects", "EasyEffects", "wwmm", "multimedia", "pacman", "easyeffects", "easyeffects", "4.9", "22 MB", "#8b5cf6", "Ecualizador PipeWire, compresor, limitador y mejora de bajos.", ["easyeffects", "com.github.wwmm.easyeffects"]),
    ("mixxx", "Mixxx DJ", "Mixxx Team", "multimedia", "pacman", "mixxx", "mixxx", "4.8", "68 MB", "#ea580c", "Software DJ open-source con 4 decks, BPM y controladoras MIDI.", ["mixxx"]),
    ("tenacity", "Tenacity", "Tenacity Team", "multimedia", "flatpak", "org.tenacityaudio.Tenacity", "flatpak run org.tenacityaudio.Tenacity", "4.7", "42 MB", "#ef4444", "Editor de audio multipista rápido basado en Audacity sin telemetría.", ["tenacity", "audacity"]),
    # Edición, Video, Foto y 3D
    ("rawtherapee", "RawTherapee", "RawTherapee", "graficos", "pacman", "rawtherapee", "rawtherapee", "4.8", "58 MB", "#0ea5e9", "Revelador RAW de alta precisión para fotografía profesional.", ["rawtherapee"]),
    ("digikam", "digiKam", "KDE", "graficos", "pacman", "digikam", "digikam", "4.8", "190 MB", "#3b82f6", "Organizador profesional de bibliotecas fotográficas y etiquetado.", ["digikam"]),
    ("upscayl", "Upscayl AI", "Upscayl", "graficos", "flatpak", "org.upscayl.Upscayl", "flatpak run org.upscayl.Upscayl", "4.9", "240 MB", "#8b5cf6", "Escalador de imágenes con Inteligencia Artificial Vulkan en local.", ["upscayl"]),
    ("pitivi", "Pitivi", "Pitivi Team", "multimedia", "pacman", "pitivi", "pitivi", "4.5", "38 MB", "#f59e0b", "Editor de video sencillo e intuitivo basado en GStreamer.", ["pitivi"]),
    ("openshot", "OpenShot", "OpenShot Studios", "multimedia", "pacman", "openshot", "openshot-qt", "4.6", "95 MB", "#0284c7", "Editor de video fácil de usar con transiciones y títulos 3D.", ["openshot-qt", "openshot"]),
    ("olive", "Olive Editor", "Olive Team", "multimedia", "flatpak", "org.olivevideoeditor.Olive", "flatpak run org.olivevideoeditor.Olive", "4.7", "72 MB", "#f97316", "Editor de video no lineal moderno por nodos y GPU.", ["olive"]),
    ("fontforge", "FontForge", "FontForge", "graficos", "pacman", "fontforge", "fontforge", "4.6", "34 MB", "#475569", "Editor profesional de tipografías OTF, TTF y WOFF2.", ["fontforge"]),
    ("aseprite", "LibreSprite", "LibreSprite", "graficos", "flatpak", "com.github.libresprite.LibreSprite", "flatpak run com.github.libresprite.LibreSprite", "4.8", "24 MB", "#ec4899", "Editor de pixel art y sprites animados para videojuegos.", ["libresprite"]),
    # Oficina, Notas y Documentos
    ("xournalpp", "Xournal++", "Xournal++", "oficina", "pacman", "xournalpp", "xournalpp", "4.9", "22 MB", "#2563eb", "Toma apuntes a mano alzada, tabletas gráficas y anota PDFs.", ["xournalpp", "com.github.xournalpp.xournalpp"]),
    ("foliate", "Foliate", "John Factotum", "oficina", "pacman", "foliate", "foliate", "4.9", "14 MB", "#10b981", "Lector moderno y elegante de libros EPUB, MOBI y Kindle.", ["com.github.johnfactotum.Foliate", "foliate"]),
    ("zotero", "Zotero", "Digital Scholar", "oficina", "flatpak", "org.zotero.Zotero", "flatpak run org.zotero.Zotero", "4.9", "110 MB", "#dc2626", "Gestor bibliográfico y citas académicas para investigación.", ["zotero"]),
    ("evince", "Evince PDF", "GNOME", "oficina", "pacman", "evince", "evince", "4.6", "18 MB", "#475569", "Visor de documentos PDF, PostScript y DjVu ultraligero.", ["evince", "org.gnome.Evince"]),
    ("pdfarranger", "PDF Arranger", "PDF Arranger", "oficina", "pacman", "pdfarranger", "pdfarranger", "4.8", "12 MB", "#ef4444", "Une, divide, rota y reordena páginas de archivos PDF en segundos.", ["pdfarranger"]),
    ("abiword", "AbiWord", "AbiSource", "oficina", "pacman", "abiword", "abiword", "4.5", "16 MB", "#2563eb", "Procesador de textos ligero y rápido compatible con DOCX.", ["abiword"]),
    ("gnumeric", "Gnumeric", "GNOME", "oficina", "pacman", "gnumeric", "gnumeric", "4.6", "18 MB", "#16a34a", "Hoja de cálculo rápida y precisa compatible con Excel.", ["gnumeric"]),
    ("wps", "WPS Office", "Kingsoft", "oficina", "flatpak", "com.wps.Office", "flatpak run com.wps.Office", "4.7", "420 MB", "#2563eb", "Suite ofimática con interfaz familiar compatible con MS Office.", ["wps-office-wpsmain", "wps"]),
    # Exploradores de Archivo
    ("dolphin", "Dolphin", "KDE", "sistema", "pacman", "dolphin", "dolphin", "4.9", "28 MB", "#0284c7", "Gestor de archivos avanzado con paneles divididos, pestañas y terminal.", ["org.kde.dolphin", "dolphin"]),
    ("thunar", "Thunar", "XFCE", "sistema", "pacman", "thunar", "thunar", "4.8", "14 MB", "#3b82f6", "Explorador de archivos rápido, ligero y personalizable.", ["thunar", "org.xfce.thunar"]),
    ("nautilus", "Archivos (Nautilus)", "GNOME", "sistema", "pacman", "nautilus", "nautilus", "4.8", "24 MB", "#2563eb", "Explorador de archivos moderno de GNOME con diseño limpio.", ["org.gnome.Nautilus", "nautilus"]),
    ("nemo", "Nemo", "Linux Mint", "sistema", "pacman", "nemo", "nemo", "4.8", "20 MB", "#10b981", "Explorador de archivos con vista dual, barra de ruta y acciones.", ["nemo"]),
    ("pcmanfm-qt", "PCManFM-Qt", "LXQt", "sistema", "pacman", "pcmanfm-qt", "pcmanfm-qt", "4.6", "12 MB", "#0ea5e9", "Gestor de archivos Qt ultrarrápido y minimalista.", ["pcmanfm-qt"]),
    ("filelight", "Filelight", "KDE", "sistema", "pacman", "filelight", "filelight", "4.9", "10 MB", "#8b5cf6", "Analizador visual en anillos del espacio ocupado en tu disco.", ["filelight", "org.kde.filelight"]),
    # Terminales
    ("kitty", "Kitty Terminal", "Kovid Goyal", "sistema", "pacman", "kitty", "kitty", "4.9", "22 MB", "#f59e0b", "Terminal GPU ultrarrápida con ligaduras, pestañas e imágenes.", ["kitty"]),
    ("alacritty", "Alacritty", "Alacritty", "sistema", "pacman", "alacritty", "alacritty", "4.9", "14 MB", "#ea580c", "Emulador de terminal acelerado por GPU minimalista en Rust.", ["Alacritty", "alacritty"]),
    ("wezterm", "WezTerm", "Wez Furlong", "sistema", "pacman", "wezterm", "wezterm", "4.9", "36 MB", "#6366f1", "Terminal GPU configurable en Lua con multiplexor integrado.", ["org.wezfurlong.wezterm", "wezterm"]),
    ("konsole", "Konsole", "KDE", "sistema", "pacman", "konsole", "konsole", "4.8", "24 MB", "#0284c7", "Terminal potente de KDE con perfiles, división y búsqueda.", ["utilities-terminal", "org.kde.konsole"]),
    ("foot", "Foot Terminal", "dnkl", "sistema", "pacman", "foot", "foot", "4.8", "6 MB", "#10b981", "Terminal nativa Wayland ultrarrápida y de consumo mínimo.", ["foot"]),
    ("tilix", "Tilix", "Tilix", "sistema", "pacman", "tilix", "tilix", "4.7", "16 MB", "#3b82f6", "Terminal en mosaico GTK para dividir múltiples sesiones.", ["tilix", "com.gexperts.Tilix"]),
    ("terminator", "Terminator", "Terminator", "sistema", "pacman", "terminator", "terminator", "4.7", "12 MB", "#ef4444", "Múltiples terminales en una sola ventana con sincronización.", ["terminator"]),
    # IDEs y Desarrollo
    ("kate", "Editor Kate", "KDE", "graficos", "pacman", "kate", "kate", "4.9", "32 MB", "#0284c7", "Editor avanzado de código con LSP, terminal y multipestaña.", ["kate", "org.kde.kate"]),
    ("geany", "Geany IDE", "Geany", "graficos", "pacman", "geany", "geany", "4.7", "14 MB", "#f59e0b", "IDE ligero y rápido para C, C++, Python, Java y PHP.", ["geany"]),
    ("insomnia", "Insomnia", "Kong", "graficos", "flatpak", "rest.insomnia.Insomnia", "flatpak run rest.insomnia.Insomnia", "4.7", "130 MB", "#7c3aed", "Cliente elegante para diseñar y probar APIs REST/GraphQL.", ["insomnia"]),
    ("dbeaver", "DBeaver", "DBeaver Corp", "graficos", "flatpak", "io.dbeaver.DBeaverCommunity", "flatpak run io.dbeaver.DBeaverCommunity", "4.9", "165 MB", "#8b5cf6", "Gestor universal de bases de datos SQL (PostgreSQL, MySQL, SQLite).", ["dbeaver"]),
    ("podman-desktop", "Podman Desktop", "Red Hat", "sistema", "flatpak", "io.podman_desktop.PodmanDesktop", "flatpak run io.podman_desktop.PodmanDesktop", "4.8", "180 MB", "#7c3aed", "Interfaz gráfica para contenedores Podman, Docker y Kubernetes.", ["podman-desktop"]),
    ("gitkraken", "GitKraken", "Axosoft", "graficos", "flatpak", "com.axosoft.GitKraken", "flatpak run com.axosoft.GitKraken", "4.8", "150 MB", "#10b981", "Cliente visual de Git con árbol de ramas y resolución de conflictos.", ["gitkraken"]),
    ("filezilla", "FileZilla", "Tim Kosse", "oficina", "pacman", "filezilla", "filezilla", "4.7", "18 MB", "#dc2626", "Cliente FTP, FTPS y SFTP rápido para servidores.", ["filezilla"]),
    # Juegos y Emuladores Extra
    ("ppsspp", "PPSSPP", "Henrik Rydgård", "juegos", "pacman", "ppsspp", "PPSSPPSDL", "4.9", "38 MB", "#0284c7", "Emulador de PSP en Full HD/4K con soporte de mandos y Vulkan.", ["ppsspp"]),
    ("duckstation", "DuckStation", "stenzek", "juegos", "flatpak", "org.duckstation.DuckStation", "flatpak run org.duckstation.DuckStation", "4.9", "36 MB", "#f59e0b", "Emulador rápido de PlayStation 1 con mejoras de perspectiva y 4K.", ["duckstation"]),
    ("melonds", "melonDS", "Arisotura", "juegos", "flatpak", "net.kuribo64.melonDS", "flatpak run net.kuribo64.melonDS", "4.8", "22 MB", "#10b981", "Emulador preciso de Nintendo DS / DSi con juego local Wi-Fi.", ["melonds"]),
    ("gamemode", "Feral GameMode", "Feral Interactive", "juegos", "pacman", "gamemode", "gamemoderun", "4.9", "4 MB", "#ef4444", "Daemon de optimización de CPU/GPU y prioridad I/O para juegos.", ["applications-games"]),
    # Comunicación
    ("element", "Element Matrix", "Element", "oficina", "pacman", "element-desktop", "element-desktop", "4.7", "110 MB", "#10b981", "Cliente seguro y descentralizado sobre el protocolo Matrix.", ["element-desktop", "im.riot.Riot"]),
    ("zoom", "Zoom", "Zoom Video", "oficina", "flatpak", "us.zoom.Zoom", "flatpak run us.zoom.Zoom", "4.6", "190 MB", "#2563eb", "Videollamadas, reuniones y pantalla compartida en HD.", ["Zoom", "us.zoom.Zoom"]),
    ("slack", "Slack", "Salesforce", "oficina", "flatpak", "com.slack.Slack", "flatpak run com.slack.Slack", "4.6", "145 MB", "#7c3aed", "Mensajería y colaboración en equipo por canales.", ["slack", "com.slack.Slack"]),
    # Sistema, Wallpapers y Utilidades
    ("missioncenter", "Mission Center", "Mission Center", "sistema", "flatpak", "io.missioncenter.MissionCenter", "flatpak run io.missioncenter.MissionCenter", "4.9", "32 MB", "#3b82f6", "Monitor de sistema moderno estilo Administrador de Tareas para CPU, GPU y red.", ["io.missioncenter.MissionCenter", "utilities-system-monitor"]),
    ("btop", "Monitor btop", "aristocratos", "sistema", "pacman", "btop", "kitty -e btop", "4.9", "4 MB", "#ef4444", "Monitor de recursos en terminal con gráficas de CPU, RAM, discos y red.", ["btop"]),
    ("cpu-x", "CPU-X", "Xorg", "sistema", "pacman", "cpu-x", "cpu-x", "4.8", "12 MB", "#0ea5e9", "Información detallada de procesador, placa base, RAM y GPU estilo CPU-Z.", ["cpu-x"]),
    ("flameshot", "Flameshot", "Flameshot", "sistema", "pacman", "flameshot", "flameshot gui", "4.9", "14 MB", "#ec4899", "Capturas de pantalla con anotaciones, flechas, texto y desenfoque.", ["flameshot", "org.flameshot.Flameshot"]),
    ("keepassxc", "KeePassXC", "KeePassXC Team", "sistema", "pacman", "keepassxc", "keepassxc", "4.9", "24 MB", "#16a34a", "Gestor de contraseñas cifrado offline de código abierto.", ["keepassxc", "org.keepassxc.KeePassXC"]),
    ("remmina", "Remmina", "Remmina", "sistema", "pacman", "remmina", "remmina", "4.8", "20 MB", "#0284c7", "Cliente de escritorio remoto RDP, VNC, SPICE y SSH.", ["remmina", "org.remmina.Remmina"]),
    ("hydrapaper", "HydraPaper", "GabMus", "sistema", "flatpak", "org.gabmus.hydrapaper", "flatpak run org.gabmus.hydrapaper", "4.7", "16 MB", "#8b5cf6", "Gestor de fondos de pantalla para configuraciones multimonitor.", ["org.gabmus.hydrapaper", "preferences-desktop-wallpaper"]),
]

for _id, _name, _dev, _cat, _src, _pkg, _exec, _rat, _sz, _col, _desc, _icons in _EXTENDED_SPECS:
    CATALOG.append({
        "id": _id,
        "name": _name,
        "developer": _dev,
        "category": _cat,
        "source": _src,
        "pkg": _pkg,
        "exec": _exec,
        "rating": _rat,
        "size": _sz,
        "color": _col,
        "icon": "📦",
        "desc": _desc,
        "featured": False,
    })

try:
    from extra_catalog import EXTRA_SPECS as _MORE_SPECS
    for _id, _name, _dev, _cat, _src, _pkg, _exec, _rat, _sz, _col, _desc, _icons in _MORE_SPECS:
        CATALOG.append({
            "id": _id,
            "name": _name,
            "developer": _dev,
            "category": _cat,
            "source": _src,
            "pkg": _pkg,
            "exec": _exec,
            "rating": _rat,
            "size": _sz,
            "color": _col,
            "icon": "📦",
            "desc": _desc,
            "featured": False,
        })
except Exception:
    _MORE_SPECS = []

try:
    from games_catalog import GAMES_SPECS as _GAME_SPECS
    for _id, _name, _dev, _cat, _src, _pkg, _exec, _rat, _sz, _col, _desc, _icons in _GAME_SPECS:
        CATALOG.append({
            "id": _id,
            "name": _name,
            "developer": _dev,
            "category": _cat,
            "source": _src,
            "pkg": _pkg,
            "exec": _exec,
            "rating": _rat,
            "size": _sz,
            "color": _col,
            "icon": "🎮",
            "desc": _desc,
            "featured": False,
        })
except Exception:
    _GAME_SPECS = []

JOBS = {}
JOBS_LOCK = threading.Lock()


def get_installed_sets():
    pac_set = set()
    flat_set = set()
    try:
        out = subprocess.check_output(["pacman", "-Qq"], text=True, stderr=subprocess.DEVNULL)
        pac_set = set(line.strip() for line in out.splitlines() if line.strip())
    except Exception:
        pass
    if shutil.which("flatpak"):
        try:
            out = subprocess.check_output(
                ["flatpak", "list", "--app", "--columns=application"],
                text=True,
                stderr=subprocess.DEVNULL,
            )
            flat_set = set(line.strip() for line in out.splitlines() if line.strip())
        except Exception:
            pass
    return pac_set, flat_set


def enrich_catalog():
    pac_set, flat_set = get_installed_sets()
    items = []
    for app in CATALOG:
        d = dict(app)
        if d["source"] == "flatpak":
            d["installed"] = d["pkg"] in flat_set
        else:
            d["installed"] = d["pkg"] in pac_set
        items.append(d)
    return items


def run_job(job_id: str, action: str, source: str, pkg: str):
    with JOBS_LOCK:
        JOBS[job_id] = {"status": "running", "progress": 15, "log": f"Preparando {action} de {pkg}..."}

    try:
        if source == "flatpak":
            if action == "install":
                subprocess.run(["flatpak", "remote-add", "--if-not-exists", "flathub", "https://dl.flathub.org/repo/flathub.flatpakrepo"], check=False)
                cmd = ["flatpak", "install", "-y", "flathub", pkg]
            else:
                cmd = ["flatpak", "uninstall", "-y", pkg]
        else:
            if action == "install":
                cmd = ["bash", "-c", f"if sudo -n true 2>/dev/null; then sudo pacman -S --noconfirm --needed {pkg}; else pkexec pacman -S --noconfirm --needed {pkg}; fi"]
            else:
                cmd = ["bash", "-c", f"if sudo -n true 2>/dev/null; then sudo pacman -Rns --noconfirm {pkg}; else pkexec pacman -Rns --noconfirm {pkg}; fi"]

        with JOBS_LOCK:
            JOBS[job_id]["progress"] = 45
            JOBS[job_id]["log"] = f"Ejecutando {action}..."

        proc = subprocess.run(cmd, capture_output=True, text=True, timeout=600)
        if proc.returncode == 0:
            with JOBS_LOCK:
                JOBS[job_id] = {"status": "done", "progress": 100, "log": f"{pkg} completado."}
        else:
            err = (proc.stderr or proc.stdout or "Error").strip().splitlines()[-1:] or ["Error"]
            with JOBS_LOCK:
                JOBS[job_id] = {"status": "error", "progress": 100, "log": err[0]}
    except Exception as exc:
        with JOBS_LOCK:
            JOBS[job_id] = {"status": "error", "progress": 100, "log": str(exc)}


ICON_ALIASES = {
    "steam": ["steam"],
    "lutris": ["lutris"],
    "heroic": ["com.heroicgameslauncher.hgl", "heroic"],
    "prismlauncher": ["org.prismlauncher.PrismLauncher", "prismlauncher"],
    "obs-studio": ["com.obsproject.Studio", "obs"],
    "blender": ["blender"],
    "gimp": ["gimp"],
    "krita": ["krita", "org.kde.krita"],
    "vscode": ["visual-studio-code", "code", "vscode"],
    "libreoffice": ["libreoffice-startcenter", "libreoffice-main"],
    "obsidian": ["obsidian"],
    "discord": ["discord"],
    "spotify": ["spotify", "spotify-client"],
    "vlc": ["vlc"],
    "timeshift": ["timeshift"],
    "cups": ["printer", "cups"],
    "firefox": ["firefox"],
    "brave": ["brave-browser", "brave"],
    "chromium": ["chromium"],
    "telegram": ["telegram", "org.telegram.desktop"],
    "thunderbird": ["thunderbird"],
    "onlyoffice": ["onlyoffice-desktopeditors"],
    "qbittorrent": ["qbittorrent"],
    "inkscape": ["inkscape", "org.inkscape.Inkscape"],
    "kdenlive": ["kdenlive", "org.kde.kdenlive"],
    "darktable": ["darktable"],
    "shotcut": ["shotcut"],
    "audacity": ["audacity"],
    "mpv": ["mpv"],
    "handbrake": ["fr.handbrake.ghb", "handbrake"],
    "bottles": ["com.usebottles.bottles", "bottles"],
    "retroarch": ["retroarch"],
    "protonup-qt": ["net.davidotek.pupgui2", "protonup-qt"],
    "mangohud": ["utilities-system-monitor"],
    "zed": ["zed", "dev.zed.Zed"],
    "neovim": ["nvim", "neovim"],
    "postman": ["postman"],
    "gparted": ["gparted"],
    "virtualbox": ["virtualbox"],
    "wine": ["wine"],
    "vesktop": ["vesktop", "discord"],
    "docker": ["docker", "docker-desktop"],
    "vivaldi": ["vivaldi"],
    "librewolf": ["librewolf", "io.gitlab.librewolf-community"],
    "floorp": ["floorp", "one.ablaze.floorp"],
    "vscodium": ["vscodium", "com.vscodium.codium"],
    "intellij": ["intellij-idea-community", "intellij"],
    "pycharm": ["pycharm-community", "pycharm"],
    "android-studio": ["android-studio", "androidstudio"],
    "sublime": ["sublime-text"],
    "dolphin-emu": ["dolphin-emu"],
    "pcsx2": ["pcsx2"],
    "rpcs3": ["rpcs3"],
    "joplin": ["joplin"],
    "logseq": ["logseq"],
    "okular": ["okular"],
    "calibre": ["calibre-gui", "calibre"],
    "signal": ["signal-desktop"],
    "ardour": ["ardour"],
    "variety": ["variety"],
    "flatseal": ["com.github.tchx84.Flatseal", "flatseal"],
    "partitionmanager": ["partitionmanager"],
    "bleachbit": ["bleachbit"],
}
for _spec in _EXTENDED_SPECS:
    ICON_ALIASES[_spec[0]] = _spec[11]
for _spec in _MORE_SPECS:
    ICON_ALIASES[_spec[0]] = _spec[11]
for _spec in _GAME_SPECS:
    ICON_ALIASES[_spec[0]] = _spec[11]


def find_real_icon(app_id: str) -> tuple[bytes, str] | None:
    names = ICON_ALIASES.get(app_id, [app_id.replace("aur-", "")])
    search_dirs = [
        Path("/usr/share/icons/Papirus-Dark/64x64/apps"),
        Path("/usr/share/icons/Papirus-Dark/48x48/apps"),
        Path("/usr/share/icons/Papirus/64x64/apps"),
        Path("/usr/share/icons/hicolor/scalable/apps"),
        Path("/usr/share/icons/hicolor/128x128/apps"),
        Path("/usr/share/icons/hicolor/64x64/apps"),
        Path("/usr/share/icons/hicolor/48x48/apps"),
        Path("/usr/share/pixmaps"),
    ]
    for name in names:
        for d in search_dirs:
            for ext, mime in ((".svg", "image/svg+xml"), (".png", "image/png")):
                p = d / f"{name}{ext}"
                if p.exists():
                    try:
                        return p.read_bytes(), mime
                    except OSError:
                        pass
    return None


def make_fallback_svg(app_id: str) -> bytes:
    app = next((a for a in CATALOG if a["id"] == app_id), None)
    col = app["color"] if app else "#38bdf8"
    letter = (app["name"][0] if app else app_id[0]).upper()
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <rect width="64" height="64" rx="16" fill="{col}"/>
  <rect x="2" y="2" width="60" height="60" rx="14" fill="none" stroke="#ffffff" stroke-opacity="0.22" stroke-width="2"/>
  <text x="32" y="42" text-anchor="middle" font-family="Inter, sans-serif" font-size="30" font-weight="700" fill="#ffffff">{letter}</text>
</svg>'''
    return svg.encode("utf-8")


def _load_user_reviews() -> dict:
    if not REVIEWS_FILE.exists():
        return {}
    try:
        return json.loads(REVIEWS_FILE.read_text(encoding="utf-8"))
    except Exception:
        return {}


def _parse_kv_output(text: str) -> dict:
    info = {}
    last_key = None
    for line in text.splitlines():
        if ":" in line and not line.startswith(" "):
            k, v = line.split(":", 1)
            key = k.strip().lower()
            info[key] = v.strip()
            last_key = key
        elif last_key and line.startswith(" "):
            info[last_key] = (info[last_key] + " " + line.strip()).strip()
    return info


def get_real_pkg_info(app_id: str) -> dict:
    with PKG_INFO_LOCK:
        if app_id in PKG_INFO_CACHE:
            return PKG_INFO_CACHE[app_id]

    app = next((a for a in CATALOG if a["id"] == app_id), None)
    if not app and app_id.startswith("aur-"):
        pkg_name = app_id[4:]
        app = {"pkg": pkg_name, "source": "pacman", "size": "Repo"}
    pkg = app["pkg"] if app else app_id
    source = app["source"] if app else "pacman"

    result = {
        "version": "Última estable",
        "repo": "Flathub Oficial" if source == "flatpak" else "Arch Linux Oficial",
        "license": "Ver enlace oficial",
        "downloadSize": app.get("size", "Repo") if app else "Repo",
        "installedSize": app.get("size", "Repo") if app else "Repo",
        "upstreamUrl": "",
        "repoUrl": (
            f"https://flathub.org/apps/{urllib.parse.quote(pkg)}"
            if source == "flatpak"
            else f"https://archlinux.org/packages/?q={urllib.parse.quote(pkg)}"
        ),
        "originVerified": source in ("pacman", "flatpak"),
    }

    if source == "pacman":
        for cmd in (["pacman", "-Si", pkg], ["pacman", "-Qi", pkg]):
            try:
                out = subprocess.check_output(
                    cmd,
                    text=True,
                    stderr=subprocess.DEVNULL,
                    timeout=3,
                    env={**os.environ, "LC_ALL": "C"},
                )
                kv = _parse_kv_output(out)
                if kv.get("version"):
                    result["version"] = kv["version"]
                if kv.get("repository"):
                    result["repo"] = f"Arch ({kv['repository']})"
                if kv.get("licenses"):
                    result["license"] = kv["licenses"]
                if kv.get("download size"):
                    result["downloadSize"] = kv["download size"]
                if kv.get("installed size"):
                    result["installedSize"] = kv["installed size"]
                if kv.get("url") and kv["url"].startswith(("http://", "https://")):
                    result["upstreamUrl"] = kv["url"]
                break
            except Exception:
                continue
        if not result["upstreamUrl"]:
            result["upstreamUrl"] = result["repoUrl"]
    else:
        try:
            out = subprocess.check_output(
                ["flatpak", "remote-info", "flathub", pkg],
                text=True,
                stderr=subprocess.DEVNULL,
                timeout=4,
                env={**os.environ, "LC_ALL": "C"},
            )
            kv = _parse_kv_output(out)
            if kv.get("version"):
                result["version"] = kv["version"]
            elif kv.get("branch"):
                result["version"] = kv["branch"]
            if kv.get("license"):
                result["license"] = kv["license"]
            if kv.get("download"):
                result["downloadSize"] = kv["download"]
            if kv.get("installed"):
                result["installedSize"] = kv["installed"]
            if kv.get("homepage") and kv["homepage"].startswith(("http://", "https://")):
                result["upstreamUrl"] = kv["homepage"]
        except Exception:
            pass
        if not result["upstreamUrl"]:
            result["upstreamUrl"] = result["repoUrl"]

    with PKG_INFO_LOCK:
        PKG_INFO_CACHE[app_id] = result
    return result


def get_app_reviews(app_id: str) -> dict:
    with REVIEWS_LOCK:
        user_map = _load_user_reviews()
        user_list = list(reversed(user_map.get(app_id, [])))

    total_count = len(user_list)
    counts = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
    for r in user_list:
        s = max(1, min(5, int(r.get("rating", 5))))
        counts[s] += 1

    if total_count > 0:
        avg_num = sum(r.get("rating", 5) for r in user_list) / total_count
        average = f"{avg_num:.1f}"
        breakdown = {str(k): round((counts[k] / total_count) * 100) for k in range(1, 6)}
    else:
        average = None
        breakdown = {"5": 0, "4": 0, "3": 0, "2": 0, "1": 0}

    return {
        "appId": app_id,
        "average": average,
        "totalCount": total_count,
        "breakdown": breakdown,
        "reviews": user_list,
        "pkgInfo": get_real_pkg_info(app_id),
    }


def add_app_review(app_id: str, author: str, rating: int, comment: str) -> dict:
    clean_author = (author or "Usuario Aphelio").strip()[:40] or "Usuario Aphelio"
    clean_comment = (comment or "").strip()[:500]
    clean_rating = max(1, min(5, int(rating)))
    parts = clean_author.split()
    initials = "".join(p[0].upper() for p in parts[:2]) or "UA"
    entry = {
        "author": clean_author,
        "initials": initials,
        "color": "#3b82f6",
        "rating": clean_rating,
        "comment": clean_comment,
        "date": "Ahora mismo",
        "helpful": 0,
        "userPosted": True,
    }
    with REVIEWS_LOCK:
        REVIEWS_FILE.parent.mkdir(parents=True, exist_ok=True)
        data = _load_user_reviews()
        data.setdefault(app_id, []).append(entry)
        REVIEWS_FILE.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
    return get_app_reviews(app_id)


class StoreHandler(http.server.BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        pass

    def _send_json(self, code: int, payload):
        body = json.dumps(payload).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        parsed = urllib.parse.urlparse(self.path)
        if parsed.path.startswith("/api/icon/"):
            app_id = urllib.parse.unquote(parsed.path.split("/api/icon/", 1)[1]).strip()
            found = find_real_icon(app_id)
            data, mime = found if found else (make_fallback_svg(app_id), "image/svg+xml")
            self.send_response(200)
            self.send_header("Content-Type", mime)
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Cache-Control", "public, max-age=86400")
            self.end_headers()
            self.wfile.write(data)
            return

        if parsed.path == "/api/catalog":
            self._send_json(200, {"apps": enrich_catalog()})
            return

        if parsed.path == "/api/search":
            qs = urllib.parse.parse_qs(parsed.query)
            q = (qs.get("q", [""])[0] or "").strip().lower()
            items = enrich_catalog()
            if q:
                items = [a for a in items if q in a["name"].lower() or q in a["desc"].lower() or q in a["pkg"].lower()]
                if len(items) < 4 and len(q) >= 2:
                    try:
                        out = subprocess.check_output(["pacman", "-Ssq", q], text=True, stderr=subprocess.DEVNULL, timeout=3)
                        pac_set, _ = get_installed_sets()
                        existing = {a["pkg"] for a in items}
                        for pkg in out.splitlines()[:12]:
                            pkg = pkg.strip()
                            if not pkg or pkg in existing:
                                continue
                            items.append({
                                "id": f"aur-{pkg}",
                                "name": pkg,
                                "developer": "Arch Repository",
                                "category": "sistema",
                                "source": "pacman",
                                "pkg": pkg,
                                "exec": pkg,
                                "rating": "4.5",
                                "size": "Repo",
                                "color": "#334155",
                                "icon": "📦",
                                "desc": f"Paquete oficial de repositorio Arch Linux ({pkg}).",
                                "featured": False,
                                "installed": pkg in pac_set,
                            })
                    except Exception:
                        pass
            self._send_json(200, {"apps": items})
            return

        if parsed.path.startswith("/api/jobs/"):
            jid = parsed.path.split("/")[-1]
            with JOBS_LOCK:
                job = JOBS.get(jid, {"status": "unknown", "progress": 0, "log": ""})
            self._send_json(200, job)
            return

        if parsed.path.startswith("/api/reviews/"):
            app_id = urllib.parse.unquote(parsed.path.split("/api/reviews/", 1)[1]).strip()
            self._send_json(200, get_app_reviews(app_id))
            return

        rel = parsed.path.lstrip("/") or "index.html"
        target = (STATIC_DIR / rel).resolve()
        if not str(target).startswith(str(STATIC_DIR.resolve())) or not target.is_file():
            target = STATIC_DIR / "index.html"
        ctype = "text/html; charset=utf-8"
        if target.suffix == ".css":
            ctype = "text/css; charset=utf-8"
        elif target.suffix == ".js":
            ctype = "application/javascript; charset=utf-8"
        elif target.suffix == ".svg":
            ctype = "image/svg+xml"
        data = target.read_bytes()
        self.send_response(200)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_POST(self):
        parsed = urllib.parse.urlparse(self.path)
        length = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(length) if length > 0 else b"{}"
        try:
            body = json.loads(raw.decode("utf-8"))
        except Exception:
            body = {}

        if parsed.path in ("/api/install", "/api/uninstall"):
            action = "install" if parsed.path.endswith("/install") else "uninstall"
            pkg = str(body.get("pkg", "")).strip()
            source = str(body.get("source", "pacman")).strip()
            if not pkg:
                self._send_json(400, {"error": "missing pkg"})
                return
            jid = f"{int(time.time() * 1000)}-{pkg}"
            t = threading.Thread(target=run_job, args=(jid, action, source, pkg), daemon=True)
            t.start()
            self._send_json(200, {"jobId": jid})
            return

        if parsed.path == "/api/launch":
            cmd = str(body.get("exec", "")).strip()
            if cmd:
                subprocess.Popen(
                    ["bash", "-c", f"setsid {cmd} </dev/null >/dev/null 2>&1 &"],
                    start_new_session=True,
                )
            self._send_json(200, {"ok": True})
            return

        if parsed.path == "/api/open-url":
            url = str(body.get("url", "")).strip()
            if url.startswith(("http://", "https://")):
                subprocess.Popen(
                    ["xdg-open", url],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                    start_new_session=True,
                )
                self._send_json(200, {"ok": True})
            else:
                self._send_json(400, {"error": "invalid url"})
            return

        if parsed.path.startswith("/api/reviews/"):
            app_id = urllib.parse.unquote(parsed.path.split("/api/reviews/", 1)[1]).strip()
            comment = str(body.get("comment", "")).strip()
            if not comment:
                self._send_json(400, {"error": "missing comment"})
                return
            author = str(body.get("author", "Usuario Aphelio")).strip()
            try:
                rating = int(body.get("rating", 5))
            except Exception:
                rating = 5
            res = add_app_review(app_id, author, rating, comment)
            self._send_json(200, res)
            return

        self._send_json(404, {"error": "not found"})


class ReusableTCPServer(socketserver.ThreadingMixIn, socketserver.TCPServer):
    allow_reuse_address = True


if __name__ == "__main__":
    with ReusableTCPServer(("127.0.0.1", PORT), StoreHandler) as httpd:
        httpd.serve_forever()
