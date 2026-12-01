(() => {
  "use strict";
  const $ = (id) => document.getElementById(id);
  const editor = $("wordEditor");
  const page = $("wordPage");
  let activeImg = null;
  let dirty = false;
  let saveTimer = null;

  const toast = (msg) => {
    const el = $("toast");
    el.textContent = msg;
    el.classList.add("show");
    clearTimeout(el._t);
    el._t = setTimeout(() => el.classList.remove("show"), 2600);
  };

  const setSaveStatus = (isSaved) => {
    dirty = !isSaved;
    $("saveStatus").textContent = isSaved ? "● Guardado" : "● Sin guardar";
  };

  const updateStatsAndOutline = () => {
    const text = (editor.innerText || "").trim();
    const words = text ? text.split(/\s+/).length : 0;
    const chars = text.length;
    const mins = Math.max(1, Math.ceil(words / 200));
    $("sbWords").textContent = `${words} palabras`;
    $("sbChars").textContent = `${chars} caracteres`;
    $("sbReadTime").textContent = `~${mins} min lectura`;

    const list = $("outlineList");
    list.replaceChildren();
    editor.querySelectorAll("h1, h2, h3").forEach((h) => {
      const btn = document.createElement("button");
      btn.type = "button";
      const lvl = h.tagName === "H1" ? 1 : h.tagName === "H2" ? 2 : 3;
      btn.className = `outline-item lvl-${lvl}`;
      btn.textContent = h.textContent.trim() || "(Título vacío)";
      btn.addEventListener("click", () => h.scrollIntoView({ behavior: "smooth", block: "center" }));
      list.appendChild(btn);
    });
  };

  const saveDocument = async (silent = false) => {
    const name = ($("docNameInput").value || "Documento_Sin_Titulo").trim();
    const doc = {
      name,
      html: editor.innerHTML,
      orient: $("selPageOrient").value,
      margins: $("selPageMargins").value,
      pageBg: $("inpPageBg").value,
      watermark: $("inpDocWatermark").value,
      lineHeight: $("selLineHeight").value,
    };
    try {
      const res = await fetch("/api/docs/save", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ doc }),
      }).then((r) => r.json());
      if (res.ok) {
        setSaveStatus(true);
        if (!silent) toast(`Documento "${name}" guardado`);
      }
    } catch {
      if (!silent) toast("Error al guardar");
    }
  };

  const markDirty = () => {
    setSaveStatus(false);
    updateStatsAndOutline();
    clearTimeout(saveTimer);
    saveTimer = setTimeout(() => saveDocument(true), 1800);
  };

  const cmd = (c, val = null) => {
    editor.focus();
    document.execCommand(c, false, val);
    markDirty();
  };

  let eyedropActive = false;
  let removeBgActiveColor = null;
  let imgLockRatio = true;
  let cropMode = false;

  const syncImgOverlay = () => {
    const ov = $("wordImgOverlay");
    if (!activeImg || !editor.contains(activeImg)) {
      ov.classList.add("hidden");
      return;
    }
    const pr = page.getBoundingClientRect();
    const ir = activeImg.getBoundingClientRect();
    const z = Number($("selZoom").value || 1);
    const m = getImgMeta(activeImg);
    const iw = ir.width / z, ih = ir.height / z;
    const t = cropMode ? (m.cropT || 0) / 100 : 0;
    const r = cropMode ? (m.cropR || 0) / 100 : 0;
    const b = cropMode ? (m.cropB || 0) / 100 : 0;
    const l = cropMode ? (m.cropL || 0) / 100 : 0;
    ov.style.left = `${(ir.left - pr.left) / z + iw * l}px`;
    ov.style.top = `${(ir.top - pr.top) / z + ih * t}px`;
    ov.style.width = `${Math.max(24, iw * (1 - l - r))}px`;
    ov.style.height = `${Math.max(24, ih * (1 - t - b))}px`;
    ov.classList.toggle("crop-mode", cropMode);
    ov.classList.remove("hidden");
  };

  // Build 8 interactive resize / direct-crop handles on #wordImgOverlay
  ["nw", "n", "ne", "e", "se", "s", "sw", "w"].forEach((dir) => {
    const rh = document.createElement("div");
    rh.className = `w-rh w-rh-${dir}`;
    rh.addEventListener("mousedown", (ev) => {
      if (!activeImg) return;
      ev.stopPropagation();
      ev.preventDefault();
      const m = getImgMeta(activeImg);
      const rect = activeImg.getBoundingClientRect();
      const z = Number($("selZoom").value || 1);
      const ow = m.w || Math.round(rect.width / z), oh = m.h || Math.round(rect.height / z);
      const oCT = m.cropT || 0, oCR = m.cropR || 0, oCB = m.cropB || 0, oCL = m.cropL || 0;
      const sx = ev.clientX, sy = ev.clientY;
      const onMove = (mv) => {
        const dx = (mv.clientX - sx) / z, dy = (mv.clientY - sy) / z;
        if (cropMode) {
          if (dir.includes("n")) m.cropT = Math.max(0, Math.min(45, Math.round(oCT + (dy / Math.max(40, oh)) * 100)));
          if (dir.includes("s")) m.cropB = Math.max(0, Math.min(45, Math.round(oCB - (dy / Math.max(40, oh)) * 100)));
          if (dir.includes("w")) m.cropL = Math.max(0, Math.min(45, Math.round(oCL + (dx / Math.max(40, ow)) * 100)));
          if (dir.includes("e")) m.cropR = Math.max(0, Math.min(45, Math.round(oCR - (dx / Math.max(40, ow)) * 100)));
          activeImg.dataset.imgMeta = JSON.stringify(m);
          applyWordImgStyles(activeImg);
          syncImgOverlay();
          $("rngCropT").value = m.cropT || 0; $("lblCropT").textContent = `${m.cropT || 0}%`;
          $("rngCropR").value = m.cropR || 0; $("lblCropR").textContent = `${m.cropR || 0}%`;
          $("rngCropB").value = m.cropB || 0; $("lblCropB").textContent = `${m.cropB || 0}%`;
          $("rngCropL").value = m.cropL || 0; $("lblCropL").textContent = `${m.cropL || 0}%`;
          return;
        }
        let nw = ow, nh = oh;
        if (dir.includes("e") || dir.includes("w")) nw = Math.max(40, Math.min(900, Math.round(ow + (dir.includes("e") ? dx : -dx))));
        if (dir.includes("s") || dir.includes("n")) nh = Math.max(40, Math.min(900, Math.round(oh + (dir.includes("s") ? dy : -dy))));
        m.w = nw; m.h = nh;
        activeImg.dataset.imgMeta = JSON.stringify(m);
        applyWordImgStyles(activeImg);
        $("inpImgW").value = String(nw);
        $("inpImgH").value = String(nh);
        syncImgOverlay();
      };
      const onUp = () => {
        document.removeEventListener("mousemove", onMove);
        document.removeEventListener("mouseup", onUp);
        markDirty();
      };
      document.addEventListener("mousemove", onMove);
      document.addEventListener("mouseup", onUp);
    });
    $("wordImgOverlay").appendChild(rh);
  });

  const getImgMeta = (img) => {
    try { return JSON.parse(img.dataset.imgMeta || "{}"); } catch { return {}; }
  };
  const applyWordImgStyles = (img) => {
    if (!img) return;
    const m = getImgMeta(img);
    if (!img.dataset.origSrc) img.dataset.origSrc = img.src;
    if (m.w) img.style.width = `${m.w}px`;
    if (m.h) img.style.height = `${m.h}px`;
    img.style.objectFit = m.h ? "cover" : "";

    const filterMap = {
      none: "", gray: "grayscale(100%)", sepia: "sepia(85%)", vivid: "saturate(175%) contrast(112%)",
      vintage: "sepia(45%) contrast(92%) brightness(105%)", cool: "hue-rotate(175deg) saturate(110%)",
      dramatic: "contrast(145%) grayscale(35%)", invert: "invert(100%)", cinema: "contrast(120%) saturate(85%) sepia(15%)",
      pastel: "brightness(112%) saturate(75%)", warmgold: "sepia(60%) saturate(140%)", cyber: "hue-rotate(270deg) saturate(160%)",
    };
    const fParts = [];
    if (filterMap[m.filter || "none"]) fParts.push(filterMap[m.filter]);
    if (m.bright && m.bright !== 100) fParts.push(`brightness(${m.bright}%)`);
    if (m.contrast && m.contrast !== 100) fParts.push(`contrast(${m.contrast}%)`);
    if (m.sat !== undefined && m.sat !== 100) fParts.push(`saturate(${m.sat}%)`);
    if (m.hue) fParts.push(`hue-rotate(${m.hue}deg)`);
    if (m.blur) fParts.push(`blur(${m.blur}px)`);
    img.style.filter = fParts.join(" ");

    const shapeMap = {
      rect: "", round: "inset(0 round 14px)", pill: "inset(0 round 999px)", circle: "circle(48% at 50% 50%)",
      diamond: "polygon(50% 0%, 100% 50%, 50% 100%, 0% 50%)", hex: "polygon(25% 0%, 75% 0%, 100% 50%, 75% 100%, 25% 100%, 0% 50%)",
      oct: "polygon(30% 0%, 70% 0%, 100% 30%, 100% 70%, 70% 100%, 30% 100%, 0% 70%, 0% 30%)",
      star: "polygon(50% 0%, 61% 35%, 98% 35%, 68% 57%, 79% 91%, 50% 70%, 21% 91%, 32% 57%, 2% 35%, 39% 35%)",
      triangle: "polygon(50% 0%, 100% 100%, 0% 100%)", arrow: "polygon(0% 30%, 65% 30%, 65% 0%, 100% 50%, 65% 100%, 65% 70%, 0% 70%)",
      parallelogram: "polygon(15% 0%, 100% 0%, 85% 100%, 0% 100%)",
    };
    if (m.cropT || m.cropR || m.cropB || m.cropL) {
      img.style.clipPath = `inset(${m.cropT || 0}% ${m.cropR || 0}% ${m.cropB || 0}% ${m.cropL || 0}%)`;
    } else {
      img.style.clipPath = shapeMap[m.shape || "rect"] || "";
    }

    const effMap = {
      none: "", "shadow-sm": "0 4px 12px rgba(0,0,0,0.28)", "shadow-lg": "0 12px 28px rgba(0,0,0,0.45)",
      glow: "0 0 16px var(--accent-bright)", halowhite: "0 0 16px rgba(255,255,255,0.8)",
      reflect: "0 14px 12px -8px rgba(0,0,0,0.4)", float3d: "8px 10px 18px rgba(0,0,0,0.45)",
      vignette: "inset 0 0 24px rgba(0,0,0,0.7)", softblur: "0 0 12px 4px rgba(15,23,42,0.45)",
    };
    const frameMap = {
      none: { border: "", pad: "", bg: "", rad: "4px" },
      white: { border: "5px solid #ffffff", pad: "", bg: "#fff", rad: "4px" },
      polaroid: { border: "6px solid #ffffff", pad: "0 0 18px 0", bg: "#ffffff", rad: "2px" },
      dark: { border: "5px solid #18181b", pad: "", bg: "#18181b", rad: "4px" },
      accent: { border: "4px solid var(--accent)", pad: "", bg: "", rad: "6px" },
      double: { border: "5px double #334155", pad: "", bg: "", rad: "4px" },
      bevel: { border: "4px ridge #cbd5e1", pad: "", bg: "", rad: "4px" },
      card: { border: "1px solid #cbd5e1", pad: "6px", bg: "#f8fafc", rad: "10px" },
      neon: { border: "2px solid #22d3ee", pad: "", bg: "", rad: "6px" },
      minimal: { border: "1px solid #94a3b8", pad: "", bg: "", rad: "2px" },
      vintagecream: { border: "5px solid #fef3c7", pad: "", bg: "#fef3c7", rad: "4px" },
      insetframe: { border: "4px inset #64748b", pad: "", bg: "", rad: "4px" },
    };
    const fr = frameMap[m.frame || "none"] || frameMap.none;
    img.style.border = m.borderW ? `${m.borderW}px ${m.borderStyle || "solid"} ${m.borderColor || "#ffffff"}` : fr.border;
    img.style.padding = fr.pad;
    img.style.background = m.bgColor || fr.bg;
    img.style.borderRadius = m.shape === "round" ? "16px" : fr.rad;
    img.style.boxShadow = m.frame === "neon" ? "0 0 14px #22d3ee" : (effMap[m.effect || "none"] || "");
    img.style.opacity = String(m.opacity ?? 1);
    img.style.mixBlendMode = m.blend ? "multiply" : "";
    const tr = [];
    if (m.rot) tr.push(`rotate(${m.rot}deg)`);
    if (m.flipH) tr.push("scaleX(-1)");
    if (m.flipV) tr.push("scaleY(-1)");
    img.style.transform = tr.join(" ");

    if (m.wrap === "float-left") { img.style.float = "left"; img.style.margin = "4px 16px 10px 0"; img.style.display = "inline-block"; }
    else if (m.wrap === "float-right") { img.style.float = "right"; img.style.margin = "4px 0 10px 16px"; img.style.display = "inline-block"; }
    else { img.style.float = "none"; }
  };

  const patchActiveImg = (fn) => {
    if (!activeImg) return;
    const m = getImgMeta(activeImg);
    fn(m, activeImg);
    activeImg.dataset.imgMeta = JSON.stringify(m);
    applyWordImgStyles(activeImg);
    markDirty();
  };

  const selectEditorImage = (img) => {
    editor.querySelectorAll("img").forEach((im) => im.classList.remove("selected-img"));
    activeImg = img || null;
    const tab = $("tabImgFormat");
    if (!img) {
      tab.classList.add("hidden");
      $("imgStudioBar").classList.add("hidden");
      $("wordImgOverlay").classList.add("hidden");
      cropMode = false;
      $("btnImgCrop").classList.remove("active");
      eyedropActive = false;
      document.body.classList.remove("eyedrop-active");
      if (tab.classList.contains("active")) document.querySelector('.r-tab[data-rtab="home"]')?.click();
      return;
    }
    img.classList.add("selected-img");
    if (!img.dataset.origSrc) img.dataset.origSrc = img.src;
    const m = getImgMeta(img);
    const rect = img.getBoundingClientRect();
    if (!m.w) m.w = Math.round(rect.width || 320);
    if (!m.h) m.h = Math.round(rect.height || 220);
    img.dataset.imgMeta = JSON.stringify(m);
    tab.classList.remove("hidden");
    tab.click();
    $("inpImgW").value = String(Math.round(m.w));
    $("inpImgH").value = String(Math.round(m.h));
    $("selImgOpacity").value = String(m.opacity ?? 1);
    $("btnImgBlend").classList.toggle("active", Boolean(m.blend));
    $("inpImgBorderColor").value = m.borderColor || "#ffffff";
    $("inpImgBgColor").value = m.bgColor || "#1e293b";
    $("selImgWrap").value = m.wrap || "block";
    requestAnimationFrame(syncImgOverlay);
  };

  // Native Desktop Lockdown
  document.addEventListener("contextmenu", (ev) => {
    if (ev.target.closest("#wordEditor")) return;
    if (ev.target.closest("input, textarea")) return;
    ev.preventDefault();
  });

  document.addEventListener("keydown", (ev) => {
    const k = ev.key.toLowerCase();
    const mod = ev.ctrlKey || ev.metaKey;
    if (ev.key === "F12") { ev.preventDefault(); $("btnFileSaveAs").click(); return; }
    if ((mod && ev.shiftKey && (k === "i" || k === "j" || k === "c")) || (mod && k === "u")) { ev.preventDefault(); return; }
    if (ev.key === "F5" || (mod && k === "r")) { ev.preventDefault(); updateStatsAndOutline(); toast("Documento actualizado"); return; }
    if (mod && k === "s") { ev.preventDefault(); saveDocument(); return; }
    if (mod && k === "p") {
      ev.preventDefault();
      if (!$("fileDialog").open) $("btnFileMenu").click();
      document.querySelector('.bs-nav-btn[data-bspane="print"]')?.click();
      return;
    }
    if (mod && k === "o") { ev.preventDefault(); $("btnOpenDoc").click(); return; }
    if (mod && k === "f") { ev.preventDefault(); $("findDialog").showModal(); }
  }, true);

  // Ribbon Tabs
  document.querySelectorAll(".r-tab[data-rtab]").forEach((tab) => {
    tab.addEventListener("click", () => {
      document.querySelectorAll(".r-tab[data-rtab]").forEach((t) => t.classList.remove("active"));
      document.querySelectorAll(".r-panel").forEach((p) => p.classList.remove("active"));
      tab.classList.add("active");
      $(`rpanel-${tab.dataset.rtab}`)?.classList.add("active");
    });
  });

  // Backstage Tabs
  const switchBsPane = (name) => {
    document.querySelectorAll(".bs-nav-btn[data-bspane]").forEach((b) => b.classList.toggle("active", b.dataset.bspane === name));
    document.querySelectorAll(".bs-pane").forEach((p) => p.classList.toggle("active", p.id === `bspane-${name}`));
    if (name === "print") renderPrintPreview();
  };
  document.querySelectorAll(".bs-nav-btn[data-bspane]").forEach((b) => b.addEventListener("click", () => switchBsPane(b.dataset.bspane)));
  document.querySelectorAll("[data-close]").forEach((b) => b.addEventListener("click", () => $(b.dataset.close)?.close()));
  document.querySelectorAll("dialog.calc-dialog").forEach((dlg) => {
    dlg.addEventListener("click", (ev) => { if (ev.target === dlg) dlg.close(); });
  });

  // Editor events (including free drag-to-move for images!)
  editor.addEventListener("input", markDirty);
  editor.addEventListener("mousedown", (ev) => {
    if (ev.target.tagName !== "IMG" || eyedropActive || cropMode) return;
    ev.preventDefault();
    const img = ev.target;
    selectEditorImage(img);
    const z = Number($("selZoom").value || 1);
    const pr = page.getBoundingClientRect();
    const ir = img.getBoundingClientRect();
    const ox = (ir.left - pr.left) / z;
    const oy = (ir.top - pr.top) / z;
    const sx = ev.clientX, sy = ev.clientY;
    let moved = false;
    const onMove = (mv) => {
      const dx = (mv.clientX - sx) / z, dy = (mv.clientY - sy) / z;
      if (!moved && Math.abs(dx) + Math.abs(dy) < 4) return;
      moved = true;
      img.classList.add("free-pos");
      img.style.left = `${Math.max(0, ox + dx)}px`;
      img.style.top = `${Math.max(0, oy + dy)}px`;
      syncImgOverlay();
    };
    const onUp = () => {
      document.removeEventListener("mousemove", onMove);
      document.removeEventListener("mouseup", onUp);
      if (moved) markDirty();
    };
    document.addEventListener("mousemove", onMove);
    document.addEventListener("mouseup", onUp);
  });
  editor.addEventListener("click", (ev) => {
    if (ev.target.tagName === "IMG") {
      if (eyedropActive) {
        ev.preventDefault();
        const img = ev.target;
        activeImg = img;
        const rect = img.getBoundingClientRect();
        const cv = document.createElement("canvas");
        const im = new Image();
        im.onload = () => {
          cv.width = im.naturalWidth; cv.height = im.naturalHeight;
          const ctx = cv.getContext("2d");
          ctx.drawImage(im, 0, 0);
          const x = Math.min(cv.width - 1, Math.max(0, Math.round(((ev.clientX - rect.left) / rect.width) * cv.width)));
          const y = Math.min(cv.height - 1, Math.max(0, Math.round(((ev.clientY - rect.top) / rect.height) * cv.height)));
          const px = ctx.getImageData(x, y, 1, 1).data;
          const hex = `#${[px[0], px[1], px[2]].map((v) => v.toString(16).padStart(2, "0")).join("")}`;
          $("inpRemoveBgColor").value = hex;
          eyedropActive = false;
          document.body.classList.remove("eyedrop-active");
          $("btnEyedropImg").classList.remove("active");
          runChromaRemove(hex, $("rngRemoveTol").value);
          toast(`Color ${hex} eliminado`);
        };
        im.src = img.dataset.origSrc || img.src;
        return;
      }
      selectEditorImage(ev.target);
    } else if (!eyedropActive) {
      selectEditorImage(null);
    }
  });
  $("docNameInput").addEventListener("change", () => markDirty());

  // Quick Access & Formatting
  $("btnSaveDoc").addEventListener("click", () => saveDocument());
  $("btnUndo").addEventListener("click", () => cmd("undo"));
  $("btnRedo").addEventListener("click", () => cmd("redo"));
  $("btnQuickPrint").addEventListener("click", () => { $("btnFileMenu").click(); switchBsPane("print"); });
  $("btnCopy").addEventListener("click", () => cmd("copy"));
  $("btnCut").addEventListener("click", () => cmd("cut"));
  $("btnPaste").addEventListener("click", async () => {
    try {
      const txt = await navigator.clipboard.readText();
      if (txt) cmd("insertText", txt);
    } catch { cmd("paste"); }
  });

  $("selFontFamily").addEventListener("change", () => cmd("fontName", $("selFontFamily").value));
  $("selFontSize").addEventListener("change", () => cmd("fontSize", $("selFontSize").value));
  $("btnBold").addEventListener("click", () => cmd("bold"));
  $("btnItalic").addEventListener("click", () => cmd("italic"));
  $("btnUnderline").addEventListener("click", () => cmd("underline"));
  $("btnStrike").addEventListener("click", () => cmd("strikeThrough"));
  $("btnSub").addEventListener("click", () => cmd("subscript"));
  $("btnSup").addEventListener("click", () => cmd("superscript"));
  $("inpForeColor").addEventListener("input", () => cmd("foreColor", $("inpForeColor").value));
  $("inpHiliteColor").addEventListener("input", () => cmd("hiliteColor", $("inpHiliteColor").value));
  $("btnClearFmt").addEventListener("click", () => cmd("removeFormat"));
  $("btnAlignLeft").addEventListener("click", () => cmd("justifyLeft"));
  $("btnAlignCenter").addEventListener("click", () => cmd("justifyCenter"));
  $("btnAlignRight").addEventListener("click", () => cmd("justifyRight"));
  $("btnAlignJustify").addEventListener("click", () => cmd("justifyFull"));
  $("btnUl").addEventListener("click", () => cmd("insertUnorderedList"));
  $("btnOl").addEventListener("click", () => cmd("insertOrderedList"));
  $("btnIndent").addEventListener("click", () => cmd("indent"));
  $("btnOutdent").addEventListener("click", () => cmd("outdent"));
  document.querySelectorAll("[data-block]").forEach((b) => {
    b.addEventListener("click", () => cmd("formatBlock", b.dataset.block));
  });

  // Insert Actions & Visual Table Picker
  const vPop = $("visualPopover");
  document.addEventListener("click", (ev) => {
    if (!vPop.classList.contains("hidden") && !vPop.contains(ev.target) && !ev.target.closest("#btnInsTable,#btnImgFilterGallery,#btnImgFrameGallery,#btnImgBorderGallery,#btnImgEffectGallery,#btnImgShapeGallery")) {
      vPop.classList.add("hidden");
    }
  });
  $("btnCaseCycle").addEventListener("click", () => {
    const sel = window.getSelection()?.toString();
    if (!sel) { toast("Selecciona texto primero"); return; }
    const next = sel === sel.toUpperCase() ? sel.toLowerCase() : sel.toUpperCase();
    cmd("insertText", next);
  });
  $("btnSelectAll").addEventListener("click", () => cmd("selectAll"));
  $("btnInsCover").addEventListener("click", () => cmd("insertHTML", '<div class="w-hero"><h1>PORTADA DE DOCUMENTO</h1><p>Subtítulo del proyecto · Autor · 2026</p></div><div class="page-break">— Salto de página —</div><p><br></p>'));
  $("btnInsHero").addEventListener("click", () => cmd("insertHTML", '<div class="w-hero"><h1>Título Destacado</h1><p>Resumen breve de la sección principal</p></div><p><br></p>'));
  $("btnInsKpi").addEventListener("click", () => cmd("insertHTML", '<div class="w-kpi-row"><div class="w-kpi-card"><b>$114.200</b><span>Ingresos Totales</span></div><div class="w-kpi-card"><b>+18.4%</b><span>Crecimiento</span></div><div class="w-kpi-card"><b>96.4%</b><span>Satisfacción</span></div></div><p><br></p>'));
  $("btnInsCols2").addEventListener("click", () => cmd("insertHTML", '<div class="w-cols-2"><div><h3>Columna Izquierda</h3><p>Contenido de la primera columna.</p></div><div><h3>Columna Derecha</h3><p>Contenido de la segunda columna.</p></div></div><p><br></p>'));
  $("btnToggleDocHf").addEventListener("click", () => {
    const h = $("wordPageHdr").classList.toggle("hidden");
    $("wordPageFtr").classList.toggle("hidden", h);
    toast(h ? "Encabezado y pie ocultos" : "Encabezado y pie activados (haz clic para editar)");
  });
  $("btnInsPageBreak").addEventListener("click", () => cmd("insertHTML", '<div class="page-break">— Salto de página —</div><p><br></p>'));
  $("btnInsTable").addEventListener("click", (ev) => {
    ev.stopPropagation();
    vPop.replaceChildren();
    const hd = document.createElement("div");
    hd.className = "vp-head";
    hd.textContent = "Insertar Tabla (elige filas × columnas)";
    const grid = document.createElement("div");
    grid.className = "tbl-picker-grid";
    for (let r = 1; r <= 6; r++) {
      for (let c = 1; c <= 8; c++) {
        const cell = document.createElement("button");
        cell.type = "button";
        cell.className = "tbl-picker-cell";
        cell.dataset.r = String(r);
        cell.dataset.c = String(c);
        cell.addEventListener("mouseenter", () => {
          hd.textContent = `Tabla de ${r} filas × ${c} columnas`;
          grid.querySelectorAll(".tbl-picker-cell").forEach((x) => {
            x.classList.toggle("hot", Number(x.dataset.r) <= r && Number(x.dataset.c) <= c);
          });
        });
        cell.addEventListener("click", () => {
          vPop.classList.add("hidden");
          const ths = Array.from({ length: c }, (_, i) => `<th>Columna ${i + 1}</th>`).join("");
          const tds = Array.from({ length: c }, () => "<td>Dato</td>").join("");
          const trs = Array.from({ length: Math.max(1, r - 1) }, () => `<tr>${tds}</tr>`).join("");
          cmd("insertHTML", `<table><thead><tr>${ths}</tr></thead><tbody>${trs}</tbody></table><p><br></p>`);
        });
        grid.appendChild(cell);
      }
    }
    vPop.append(hd, grid);
    const rect = $("btnInsTable").getBoundingClientRect();
    vPop.style.left = `${rect.left}px`;
    vPop.style.top = `${rect.bottom + 6}px`;
    vPop.classList.remove("hidden");
  });
  $("imgInsertInput").addEventListener("change", (ev) => {
    const f = ev.target.files?.[0];
    if (!f) return;
    const rd = new FileReader();
    rd.onload = () => cmd("insertHTML", `<p><img src="${rd.result}" style="width:320px;"></p>`);
    rd.readAsDataURL(f);
    ev.target.value = "";
  });
  $("btnInsCallout").addEventListener("click", () => cmd("insertHTML", '<div class="word-callout"><b>Nota destacada:</b> Escribe aquí información importante para el lector.</div><p><br></p>'));
  $("btnInsLink").addEventListener("click", () => cmd("insertHTML", '<a href="https://aphelio.local" target="_blank">Enlace de referencia</a>'));
  $("btnInsHr").addEventListener("click", () => cmd("insertHorizontalRule"));
  $("btnInsDate").addEventListener("click", () => cmd("insertText", new Date().toLocaleDateString("es-CO", { dateStyle: "long" })));
  $("btnInsSymbol").addEventListener("click", () => cmd("insertText", "© ™ ® § • — "));
  $("btnInsSign").addEventListener("click", () => cmd("insertHTML", '<p><br></p><p>___________________________<br><b>Firma Autorizada</b><br>Cargo / Departamento</p>'));
  $("btnInsChecklist").addEventListener("click", () => cmd("insertHTML", '<p>☐ Elemento de lista por completar</p>'));
  $("btnInsMath").addEventListener("click", () => cmd("insertText", "∑(xᵢ) = √(a² + b²) · π · Δ ≈ ∞ "));
  $("btnInsToc").addEventListener("click", () => {
    const hs = [...editor.querySelectorAll("h1, h2, h3")];
    if (!hs.length) { toast("Agrega títulos (Título 1/2/3) primero"); return; }
    const items = hs.map((h) => `<div style="margin-left:${h.tagName === "H1" ? 0 : h.tagName === "H2" ? 14 : 28}px;">• ${h.textContent.trim()}</div>`).join("");
    editor.insertAdjacentHTML("afterbegin", `<div class="word-toc"><strong>TABLA DE CONTENIDO</strong>${items}</div><p><br></p>`);
    markDirty();
    toast("Índice automático generado");
  });

  // Image Contextual Studio (Calc Parity: 5 Hover Galleries + Studio Bar + Eyedropper)
  const openVisualPopover = (anchorEl, title, buildFn) => {
    vPop.replaceChildren();
    const hd = document.createElement("div");
    hd.className = "vp-head";
    hd.textContent = title;
    vPop.appendChild(hd);
    buildFn(vPop);
    const r = anchorEl.getBoundingClientRect();
    vPop.style.left = `${Math.min(window.innerWidth - 375, Math.max(8, r.left))}px`;
    vPop.style.top = `${r.bottom + 6}px`;
    vPop.classList.remove("hidden");
  };
  const attachGalleryHover = (container, applyFn, restoreFn) => {
    let committed = false;
    container.addEventListener("mouseleave", () => { if (!committed) restoreFn(); });
    return {
      preview: (val) => { if (!committed) applyFn(val); },
      commit: (val) => { committed = true; vPop.classList.add("hidden"); applyFn(val); },
    };
  };

  $("btnImgFilterGallery").addEventListener("click", (ev) => {
    ev.stopPropagation();
    const curF = activeImg ? (getImgMeta(activeImg).filter || "none") : "none";
    openVisualPopover($("btnImgFilterGallery"), "Color y Filtros de Imagen", (box) => {
      const grid = document.createElement("div"); grid.className = "vp-grid cols-4";
      const gh = attachGalleryHover(grid, (val) => patchActiveImg((m) => { m.filter = val; }), () => patchActiveImg((m) => { m.filter = curF; }));
      [
        ["none", "Original", "linear-gradient(135deg,#22c55e,#3b82f6)"], ["gray", "Grises", "linear-gradient(135deg,#94a3b8,#334155)"],
        ["sepia", "Sepia", "linear-gradient(135deg,#d6b384,#785936)"], ["vivid", "Vívido", "linear-gradient(135deg,#f43f5e,#f59e0b)"],
        ["vintage", "Vintage", "linear-gradient(135deg,#b45309,#475569)"], ["cool", "Frío", "linear-gradient(135deg,#38bdf8,#1e3a8a)"],
        ["dramatic", "Dramático", "linear-gradient(135deg,#e2e8f0,#09090b)"], ["invert", "Negativo", "linear-gradient(135deg,#06b6d4,#ec4899)"],
        ["cinema", "Cine", "linear-gradient(135deg,#0f172a,#f59e0b)"], ["pastel", "Pastel", "linear-gradient(135deg,#fbcfe8,#bae6fd)"],
        ["warmgold", "Dorado", "linear-gradient(135deg,#fbbf24,#78350f)"], ["cyber", "Cyber", "linear-gradient(135deg,#06b6d4,#7c3aed)"],
      ].forEach(([val, lbl, grad]) => {
        const btn = document.createElement("button"); btn.type = "button"; btn.className = `vp-tile${val === curF ? " active" : ""}`;
        const th = document.createElement("div"); th.className = "vp-thumb"; th.style.background = grad;
        const sp = document.createElement("span"); sp.textContent = lbl;
        btn.append(th, sp);
        btn.addEventListener("mouseenter", () => gh.preview(val));
        btn.addEventListener("click", () => gh.commit(val));
        grid.appendChild(btn);
      });
      box.appendChild(grid);
    });
  });

  $("btnImgFrameGallery").addEventListener("click", (ev) => {
    ev.stopPropagation();
    const curFr = activeImg ? (getImgMeta(activeImg).frame || "none") : "none";
    openVisualPopover($("btnImgFrameGallery"), "Marcos y Estilos Visuales", (box) => {
      const grid = document.createElement("div"); grid.className = "vp-grid cols-4";
      const gh = attachGalleryHover(grid, (val) => patchActiveImg((m) => { m.frame = val; }), () => patchActiveImg((m) => { m.frame = curFr; }));
      [
        ["none", "Sin marco", "border:1px dashed rgba(255,255,255,0.2)"], ["white", "Blanco", "border:4px solid #ffffff"],
        ["polaroid", "Polaroid", "border:4px solid #ffffff;border-bottom:10px solid #ffffff"], ["dark", "Oscuro", "border:4px solid #18181b"],
        ["accent", "Acento", "border:4px solid var(--accent-bright)"], ["double", "Doble", "border:4px double #f8fafc"],
        ["bevel", "Bisel 3D", "border:3px ridge #cbd5e1"], ["card", "Tarjeta", "border:1px solid #cbd5e1;border-radius:8px"],
        ["neon", "Neón Cian", "border:2px solid #22d3ee;box-shadow:0 0 8px #22d3ee"], ["minimal", "Minimal", "border:1px solid rgba(255,255,255,0.35)"],
        ["vintagecream", "Crema", "border:4px solid #fef3c7"], ["insetframe", "Empotrado", "border:3px inset #64748b"],
      ].forEach(([val, lbl, css]) => {
        const btn = document.createElement("button"); btn.type = "button"; btn.className = `vp-tile${val === curFr ? " active" : ""}`;
        const th = document.createElement("div"); th.className = "vp-thumb"; th.style.cssText = css;
        const sp = document.createElement("span"); sp.textContent = lbl;
        btn.append(th, sp);
        btn.addEventListener("mouseenter", () => gh.preview(val));
        btn.addEventListener("click", () => gh.commit(val));
        grid.appendChild(btn);
      });
      box.appendChild(grid);
    });
  });

  $("btnImgBorderGallery").addEventListener("click", (ev) => {
    ev.stopPropagation();
    const cur = activeImg ? getImgMeta(activeImg) : {};
    const origW = cur.borderW || 0, origSt = cur.borderStyle || "solid";
    openVisualPopover($("btnImgBorderGallery"), "Bordes Visuales de Imagen", (box) => {
      const list = document.createElement("div"); list.className = "vp-list";
      const gh = attachGalleryHover(list, ([w, st]) => patchActiveImg((m) => { m.borderW = w; m.borderStyle = st; }), () => patchActiveImg((m) => { m.borderW = origW; m.borderStyle = origSt; }));
      [
        [0, "solid", "Sin borde", "0px solid transparent"], [1, "solid", "Ultra fino (1px)", "1px solid currentColor"],
        [2, "solid", "Sólido fino (2px)", "2px solid currentColor"], [4, "solid", "Sólido medio (4px)", "4px solid currentColor"],
        [8, "solid", "Sólido grueso (8px)", "8px solid currentColor"], [12, "solid", "Marco pesado (12px)", "10px solid currentColor"],
        [2, "dashed", "Guiones finos (2px)", "2px dashed currentColor"], [4, "dashed", "Guiones gruesos (4px)", "4px dashed currentColor"],
        [4, "dotted", "Punteado (4px)", "3px dotted currentColor"], [6, "double", "Doble línea (6px)", "6px double currentColor"],
      ].forEach(([w, st, lbl, borderCss]) => {
        const row = document.createElement("button"); row.type = "button";
        row.className = `vp-line-row${origW === w && (w === 0 || origSt === st) ? " active" : ""}`;
        const tx = document.createElement("span"); tx.textContent = lbl;
        const ln = document.createElement("div"); ln.className = "vp-line-sample"; ln.style.borderTop = borderCss;
        row.append(tx, ln);
        row.addEventListener("mouseenter", () => gh.preview([w, st]));
        row.addEventListener("click", () => gh.commit([w, st]));
        list.appendChild(row);
      });
      box.appendChild(list);
    });
  });

  $("btnImgEffectGallery").addEventListener("click", (ev) => {
    ev.stopPropagation();
    const curEf = activeImg ? (getImgMeta(activeImg).effect || "none") : "none";
    openVisualPopover($("btnImgEffectGallery"), "Efectos de Sombra y Brillo", (box) => {
      const grid = document.createElement("div"); grid.className = "vp-grid";
      const gh = attachGalleryHover(grid, (val) => patchActiveImg((m) => { m.effect = val; }), () => patchActiveImg((m) => { m.effect = curEf; }));
      [
        ["none", "Sin efecto", ""], ["shadow-sm", "Sombra suave", "box-shadow:0 4px 10px rgba(0,0,0,0.6)"],
        ["shadow-lg", "Sombra intensa", "box-shadow:0 8px 20px rgba(0,0,0,0.85)"], ["glow", "Iluminado", "box-shadow:0 0 12px var(--accent-bright)"],
        ["halowhite", "Halo blanco", "box-shadow:0 0 12px rgba(255,255,255,0.6)"], ["reflect", "Reflejo", "border-bottom:4px solid rgba(255,255,255,0.22)"],
        ["float3d", "Elevación 3D", "box-shadow:5px 7px 14px rgba(0,0,0,0.75)"], ["vignette", "Viñeta", "box-shadow:inset 0 0 14px rgba(0,0,0,0.9)"],
        ["softblur", "Borde suave", "box-shadow:0 0 10px 3px rgba(15,23,42,0.8)"],
      ].forEach(([val, lbl, css]) => {
        const btn = document.createElement("button"); btn.type = "button"; btn.className = `vp-tile${val === curEf ? " active" : ""}`;
        const th = document.createElement("div"); th.className = "vp-thumb"; th.style.cssText = css;
        const sp = document.createElement("span"); sp.textContent = lbl;
        btn.append(th, sp);
        btn.addEventListener("mouseenter", () => gh.preview(val));
        btn.addEventListener("click", () => gh.commit(val));
        grid.appendChild(btn);
      });
      box.appendChild(grid);
    });
  });

  $("btnImgShapeGallery").addEventListener("click", (ev) => {
    ev.stopPropagation();
    const curSh = activeImg ? (getImgMeta(activeImg).shape || "rect") : "rect";
    openVisualPopover($("btnImgShapeGallery"), "Recortar a Forma Visual", (box) => {
      const grid = document.createElement("div"); grid.className = "vp-grid cols-4";
      const gh = attachGalleryHover(grid, (val) => patchActiveImg((m) => { m.shape = val; }), () => patchActiveImg((m) => { m.shape = curSh; }));
      [
        ["rect", "Rectáng."], ["round", "Redond."], ["pill", "Cápsula"], ["circle", "Círculo"],
        ["diamond", "Rombo"], ["hex", "Hexág."], ["oct", "Octág."], ["star", "Estrella"],
        ["triangle", "Triáng."], ["arrow", "Flecha"], ["parallelogram", "Romboide"],
      ].forEach(([val, lbl]) => {
        const btn = document.createElement("button"); btn.type = "button"; btn.className = `vp-tile${val === curSh ? " active" : ""}`;
        btn.textContent = lbl;
        btn.addEventListener("mouseenter", () => gh.preview(val));
        btn.addEventListener("click", () => gh.commit(val));
        grid.appendChild(btn);
      });
      box.appendChild(grid);
    });
  });

  const openImgStudioBar = (pane) => {
    if (!activeImg) return;
    const m = getImgMeta(activeImg);
    $("imgStudioBar").classList.remove("hidden");
    document.querySelectorAll(".isb-tab[data-isb]").forEach((t) => t.classList.toggle("active", t.dataset.isb === pane));
    document.querySelectorAll(".isb-pane").forEach((p) => p.classList.toggle("active", p.id === `isbpane-${pane}`));
    $("rngImgBright").value = m.bright ?? 100; $("lblImgBright").textContent = `${m.bright ?? 100}%`;
    $("rngImgContrast").value = m.contrast ?? 100; $("lblImgContrast").textContent = `${m.contrast ?? 100}%`;
    $("rngImgSat").value = m.sat ?? 100; $("lblImgSat").textContent = `${m.sat ?? 100}%`;
    $("rngImgHue").value = m.hue ?? 0; $("lblImgHue").textContent = `${m.hue ?? 0}°`;
    $("rngImgBlur").value = m.blur ?? 0; $("lblImgBlur").textContent = `${m.blur ?? 0}px`;
    $("rngCropT").value = m.cropT || 0; $("lblCropT").textContent = `${m.cropT || 0}%`;
    $("rngCropR").value = m.cropR || 0; $("lblCropR").textContent = `${m.cropR || 0}%`;
    $("rngCropB").value = m.cropB || 0; $("lblCropB").textContent = `${m.cropB || 0}%`;
    $("rngCropL").value = m.cropL || 0; $("lblCropL").textContent = `${m.cropL || 0}%`;
  };
  document.querySelectorAll(".isb-tab[data-isb]").forEach((t) => t.addEventListener("click", () => openImgStudioBar(t.dataset.isb)));
  $("btnCloseImgStudio").addEventListener("click", () => {
    $("imgStudioBar").classList.add("hidden");
    eyedropActive = false; document.body.classList.remove("eyedrop-active"); $("btnEyedropImg").classList.remove("active");
  });
  $("btnImgAdjust").addEventListener("click", () => openImgStudioBar("adjust"));
  $("btnImgCrop").addEventListener("click", () => {
    cropMode = !cropMode;
    $("btnImgCrop").classList.toggle("active", cropMode);
    syncImgOverlay();
    if (cropMode) {
      openImgStudioBar("crop");
      toast("Modo Recortar activo: arrastra los bordes o esquinas directo en la imagen");
    }
  });
  $("btnImgRemoveBg").addEventListener("click", () => openImgStudioBar("removebg"));

  [["rngImgBright", "lblImgBright", "bright", "%"], ["rngImgContrast", "lblImgContrast", "contrast", "%"], ["rngImgSat", "lblImgSat", "sat", "%"], ["rngImgHue", "lblImgHue", "hue", "°"], ["rngImgBlur", "lblImgBlur", "blur", "px"]].forEach(([rng, lbl, key, suf]) => {
    $(rng).addEventListener("input", () => { $(lbl).textContent = `${$(rng).value}${suf}`; patchActiveImg((m) => { m[key] = Number($(rng).value); }); });
  });
  $("btnAdjustReset").addEventListener("click", () => {
    patchActiveImg((m) => { m.bright = 100; m.contrast = 100; m.sat = 100; m.hue = 0; m.blur = 0; });
    openImgStudioBar("adjust");
  });
  [["rngCropT", "lblCropT", "cropT"], ["rngCropR", "lblCropR", "cropR"], ["rngCropB", "lblCropB", "cropB"], ["rngCropL", "lblCropL", "cropL"]].forEach(([rng, lbl, key]) => {
    $(rng).addEventListener("input", () => { $(lbl).textContent = `${$(rng).value}%`; patchActiveImg((m) => { m[key] = Number($(rng).value); }); });
  });
  $("btnCropReset").addEventListener("click", () => {
    patchActiveImg((m) => { m.cropT = 0; m.cropR = 0; m.cropB = 0; m.cropL = 0; });
    openImgStudioBar("crop");
  });

  const runChromaRemove = (hexColor, tolVal) => {
    if (!activeImg) return;
    removeBgActiveColor = hexColor;
    const orig = activeImg.dataset.origSrc || activeImg.src;
    const tr = parseInt(hexColor.slice(1, 3), 16), tg = parseInt(hexColor.slice(3, 5), 16), tb = parseInt(hexColor.slice(5, 7), 16);
    const tol = Number(tolVal) * 2.6;
    const feather = $("chkRemoveFeather").checked;
    const invert = $("chkRemoveInvert").checked;
    const im = new Image();
    im.onload = () => {
      const cv = document.createElement("canvas"); cv.width = im.naturalWidth; cv.height = im.naturalHeight;
      const ctx = cv.getContext("2d"); ctx.drawImage(im, 0, 0);
      const imgData = ctx.getImageData(0, 0, cv.width, cv.height);
      const d = imgData.data;
      const lo = tol * 0.72, hi = tol * 1.18;
      for (let i = 0; i < d.length; i += 4) {
        const dist = Math.abs(d[i] - tr) + Math.abs(d[i + 1] - tg) + Math.abs(d[i + 2] - tb);
        let alpha = 255;
        if (feather && hi > lo) { if (dist <= lo) alpha = 0; else if (dist < hi) alpha = Math.round(((dist - lo) / (hi - lo)) * 255); }
        else if (dist <= tol) alpha = 0;
        if (invert) alpha = 255 - alpha;
        d[i + 3] = Math.min(d[i + 3], alpha);
      }
      ctx.putImageData(imgData, 0, 0);
      if (activeImg) { activeImg.src = cv.toDataURL("image/png"); markDirty(); }
    };
    im.src = orig;
  };
  $("btnEyedropImg").addEventListener("click", () => {
    eyedropActive = !eyedropActive;
    document.body.classList.toggle("eyedrop-active", eyedropActive);
    $("btnEyedropImg").classList.toggle("active", eyedropActive);
    if (eyedropActive) toast("Haz clic directamente sobre el color de fondo en tu imagen");
  });
  $("btnRemoveBgAuto").addEventListener("click", () => {
    if (!activeImg) return;
    const im = new Image();
    im.onload = () => {
      const cv = document.createElement("canvas"); cv.width = im.naturalWidth; cv.height = im.naturalHeight;
      const c = cv.getContext("2d"); c.drawImage(im, 0, 0);
      const px = c.getImageData(2, 2, 1, 1).data;
      const hex = `#${[px[0], px[1], px[2]].map((v) => v.toString(16).padStart(2, "0")).join("")}`;
      $("inpRemoveBgColor").value = hex;
      runChromaRemove(hex, $("rngRemoveTol").value);
    };
    im.src = activeImg.dataset.origSrc || activeImg.src;
  });
  $("rngRemoveTol").addEventListener("input", () => { $("lblRemoveTol").textContent = $("rngRemoveTol").value; if (removeBgActiveColor) runChromaRemove($("inpRemoveBgColor").value, $("rngRemoveTol").value); });
  $("chkRemoveFeather").addEventListener("change", () => { if (removeBgActiveColor) runChromaRemove($("inpRemoveBgColor").value, $("rngRemoveTol").value); });
  $("chkRemoveInvert").addEventListener("change", () => { if (removeBgActiveColor) runChromaRemove($("inpRemoveBgColor").value, $("rngRemoveTol").value); });
  $("inpRemoveBgColor").addEventListener("input", () => runChromaRemove($("inpRemoveBgColor").value, $("rngRemoveTol").value));
  $("btnRemoveBgApply").addEventListener("click", () => { runChromaRemove($("inpRemoveBgColor").value, $("rngRemoveTol").value); toast("Fondo eliminado"); });
  $("btnRemoveBgRestore").addEventListener("click", () => { removeBgActiveColor = null; if (activeImg?.dataset.origSrc) { activeImg.src = activeImg.dataset.origSrc; markDirty(); } });

  $("selImgOpacity").addEventListener("change", () => patchActiveImg((m) => { m.opacity = Number($("selImgOpacity").value); }));
  $("btnImgBlend").addEventListener("click", () => patchActiveImg((m) => { m.blend = !m.blend; $("btnImgBlend").classList.toggle("active", m.blend); }));
  $("inpImgBorderColor").addEventListener("input", () => patchActiveImg((m) => { m.borderColor = $("inpImgBorderColor").value; if (!m.borderW) m.borderW = 4; }));
  $("inpImgBgColor").addEventListener("input", () => patchActiveImg((m) => { m.bgColor = $("inpImgBgColor").value; }));
  $("btnImgBgClear").addEventListener("click", () => patchActiveImg((m) => { m.bgColor = ""; }));
  $("btnImgRotL").addEventListener("click", () => patchActiveImg((m) => { m.rot = ((m.rot || 0) + 270) % 360; }));
  $("btnImgRotR").addEventListener("click", () => patchActiveImg((m) => { m.rot = ((m.rot || 0) + 90) % 360; }));
  $("btnImgFlipH").addEventListener("click", () => patchActiveImg((m) => { m.flipH = !m.flipH; }));
  $("btnImgFlipV").addEventListener("click", () => patchActiveImg((m) => { m.flipV = !m.flipV; }));
  $("btnImgLockRatio").addEventListener("click", () => {
    imgLockRatio = !imgLockRatio;
    $("btnImgLockRatio").classList.toggle("active", imgLockRatio);
    $("btnImgLockRatio").textContent = imgLockRatio ? "🔒" : "🔓";
  });
  $("inpImgW").addEventListener("change", () => patchActiveImg((m) => {
    const nw = Math.max(40, Math.min(900, Number($("inpImgW").value) || 320));
    if (imgLockRatio && m.w > 0 && m.h > 0) { m.h = Math.max(40, Math.min(900, Math.round(nw * (m.h / m.w)))); $("inpImgH").value = String(m.h); }
    m.w = nw; $("inpImgW").value = String(nw);
  }));
  $("inpImgH").addEventListener("change", () => patchActiveImg((m) => {
    const nh = Math.max(40, Math.min(900, Number($("inpImgH").value) || 220));
    if (imgLockRatio && m.h > 0 && m.w > 0) { m.w = Math.max(40, Math.min(900, Math.round(nh * (m.w / m.h)))); $("inpImgW").value = String(m.w); }
    m.h = nh; $("inpImgH").value = String(nh);
  }));
  $("selImgWrap").addEventListener("change", () => patchActiveImg((m) => { m.wrap = $("selImgWrap").value; }));
  $("btnImgLeft").addEventListener("click", () => patchActiveImg((m, im) => { m.wrap = "block"; im.style.display = "block"; im.style.margin = "8px auto 8px 0"; }));
  $("btnImgCenter").addEventListener("click", () => patchActiveImg((m, im) => { m.wrap = "block"; im.style.display = "block"; im.style.margin = "8px auto"; }));
  $("btnImgRight").addEventListener("click", () => patchActiveImg((m, im) => { m.wrap = "block"; im.style.display = "block"; im.style.margin = "8px 0 8px auto"; }));
  $("imgReplaceInput").addEventListener("change", (ev) => {
    const f = ev.target.files?.[0];
    if (!f || !activeImg) return;
    const rd = new FileReader();
    rd.onload = () => { activeImg.src = String(rd.result || ""); activeImg.dataset.origSrc = activeImg.src; markDirty(); };
    rd.readAsDataURL(f);
    ev.target.value = "";
  });
  $("btnImgAlt").addEventListener("click", () => {
    if (!activeImg) return;
    const cap = prompt("Texto alternativo / Pie de foto:", activeImg.alt || "");
    if (cap !== null) { activeImg.alt = cap; markDirty(); }
  });
  $("btnImgDownload").addEventListener("click", () => {
    if (!activeImg) return;
    const a = document.createElement("a"); a.href = activeImg.src; a.download = "imagen_word.png"; a.click();
  });
  $("btnImgReset").addEventListener("click", () => {
    if (!activeImg) return;
    activeImg.dataset.imgMeta = JSON.stringify({ w: 320, h: 220 });
    if (activeImg.dataset.origSrc) activeImg.src = activeImg.dataset.origSrc;
    applyWordImgStyles(activeImg);
    selectEditorImage(activeImg);
    markDirty();
  });
  $("btnImgDup").addEventListener("click", () => {
    if (!activeImg) return;
    const copy = activeImg.cloneNode(true);
    copy.classList.remove("selected-img");
    activeImg.parentNode?.insertBefore(copy, activeImg.nextSibling);
    markDirty();
  });
  $("btnImgDel").addEventListener("click", () => { if (activeImg) { activeImg.remove(); selectEditorImage(null); markDirty(); } });

  // Design & Page
  $("selPageOrient").addEventListener("change", () => { page.classList.toggle("landscape", $("selPageOrient").value === "landscape"); markDirty(); });
  $("selPageMargins").addEventListener("change", () => { page.style.padding = `${$("selPageMargins").value} 76px`; markDirty(); });
  $("selPageCols").addEventListener("change", () => {
    editor.classList.remove("cols-2", "cols-3");
    if ($("selPageCols").value === "2") editor.classList.add("cols-2");
    if ($("selPageCols").value === "3") editor.classList.add("cols-3");
    markDirty();
  });
  $("inpPageBg").addEventListener("input", () => { page.style.background = $("inpPageBg").value; markDirty(); });
  $("btnPageBorderToggle").addEventListener("click", () => { page.classList.toggle("bordered"); $("btnPageBorderToggle").classList.toggle("active", page.classList.contains("bordered")); });
  $("inpDocWatermark").addEventListener("input", () => { $("wordWatermark").textContent = $("inpDocWatermark").value; markDirty(); });
  $("btnWmPreset").addEventListener("click", () => {
    const next = $("inpDocWatermark").value === "CONFIDENCIAL" ? "" : "CONFIDENCIAL";
    $("inpDocWatermark").value = next;
    $("wordWatermark").textContent = next;
    markDirty();
  });
  $("btnWmDraft").addEventListener("click", () => {
    const next = $("inpDocWatermark").value === "BORRADOR" ? "" : "BORRADOR";
    $("inpDocWatermark").value = next;
    $("wordWatermark").textContent = next;
    markDirty();
  });
  $("selDocThemeColor").addEventListener("change", () => {
    const [pri, sec] = $("selDocThemeColor").value.split("|");
    editor.querySelectorAll(".w-hero").forEach((el) => { el.style.background = `linear-gradient(135deg, ${sec}, ${pri})`; });
    editor.querySelectorAll("h1").forEach((el) => { el.style.borderBottomColor = pri; });
    editor.querySelectorAll("h2").forEach((el) => { el.style.color = sec; });
    editor.querySelectorAll(".w-kpi-card").forEach((el) => { el.style.borderTopColor = pri; });
    editor.querySelectorAll("table th").forEach((el) => { el.style.background = sec; });
    toast("Tema de color aplicado al documento");
  });
  $("selPagePaper").addEventListener("change", () => {
    const p = $("selPagePaper").value;
    $("selPrintPaper").value = p;
    toast(`Papel ajustado a ${p}`);
  });
  $("btnResetDesign").addEventListener("click", () => {
    page.style.background = "#ffffff";
    page.style.padding = "72px 76px";
    page.classList.remove("landscape", "bordered");
    editor.classList.remove("cols-2", "cols-3");
    $("wordWatermark").textContent = "";
    $("inpDocWatermark").value = "";
    toast("Diseño de página restablecido");
  });
  $("btnToggleNotesPane").addEventListener("click", () => {
    const hid = $("notesPane").classList.toggle("hidden");
    $("btnToggleNotesPane").classList.toggle("active", !hid);
  });
  $("btnClearHighlights").addEventListener("click", () => {
    editor.querySelectorAll("[style*='background']").forEach((el) => {
      if (!el.classList.contains("w-hero") && !el.classList.contains("w-cv-side") && !el.classList.contains("w-kpi-card") && el.tagName !== "TH") {
        el.style.backgroundColor = "";
      }
    });
    markDirty();
    toast("Resaltados limpiados");
  });
  $("btnNightPaper").addEventListener("click", () => {
    const on = page.classList.toggle("night-paper");
    $("btnNightPaper").classList.toggle("active", on);
  });
  $("btnToggleStatus").addEventListener("click", () => {
    const hid = document.querySelector(".statusbar").classList.toggle("hidden");
    $("btnToggleStatus").classList.toggle("active", !hid);
  });
  $("selLineHeight").addEventListener("change", () => { editor.style.lineHeight = $("selLineHeight").value; markDirty(); });

  // Review
  $("btnReadAloud").addEventListener("click", () => {
    if (!window.speechSynthesis) { toast("Síntesis de voz no disponible"); return; }
    if (window.speechSynthesis.speaking) { window.speechSynthesis.cancel(); toast("Lectura detenida"); return; }
    const ut = new SpeechSynthesisUtterance((editor.innerText || "").slice(0, 1200));
    ut.lang = "es-ES";
    window.speechSynthesis.speak(ut);
    toast("Leyendo documento en voz alta...");
  });
  $("btnReadOnlyToggle").addEventListener("click", () => {
    const ro = editor.getAttribute("contenteditable") === "true";
    editor.setAttribute("contenteditable", ro ? "false" : "true");
    editor.classList.toggle("readonly", ro);
    $("btnReadOnlyToggle").classList.toggle("active", ro);
    toast(ro ? "Modo Solo Lectura activado" : "Modo Edición activado");
  });
  $("btnToggleMarginGuides").addEventListener("click", () => {
    const on = page.classList.toggle("show-margins");
    $("btnToggleMarginGuides").classList.toggle("active", on);
  });
  $("btnZoom100").addEventListener("click", () => applyZoom(1));
  $("btnQuickBanner").addEventListener("click", () => $("btnInsHero").click());
  $("btnQuickCallout").addEventListener("click", () => $("btnInsCallout").click());
  $("btnQuickKpi").addEventListener("click", () => $("btnInsKpi").click());
  $("btnQuickTable").addEventListener("click", () => cmd("insertHTML", "<table><thead><tr><th>Col 1</th><th>Col 2</th><th>Col 3</th></tr></thead><tbody><tr><td>Dato</td><td>Dato</td><td>Dato</td></tr><tr><td>Dato</td><td>Dato</td><td>Dato</td></tr></tbody></table><p><br></p>"));
  $("btnQuickVoice").addEventListener("click", () => $("btnReadAloud").click());
  $("btnQuickNotes").addEventListener("click", () => $("btnToggleNotesPane").click());
  $("btnQuickExportWord").addEventListener("click", () => $("btnExportDocx").click());
  $("btnInsApaCite").addEventListener("click", () => cmd("insertHTML", "<blockquote>Autor, A. (2026). <i>Título de la obra</i>. Editorial.</blockquote><p><br></p>"));
  $("btnInsFootnote").addEventListener("click", () => cmd("insertHTML", "<sup>[1]</sup><p style='font-size:11.5px;color:#64748b;'>[1] Nota al pie: referencia o aclaración.</p>"));
  $("btnInsCodeBlock").addEventListener("click", () => cmd("insertHTML", "<pre>// Escribe tu código aquí\nconsole.log('Aphelio Word');</pre><p><br></p>"));
  $("btnInsCompTable").addEventListener("click", () => cmd("insertHTML", "<table><thead><tr><th>Criterio</th><th>Opción A</th><th>Opción B</th></tr></thead><tbody><tr><td>Ventaja</td><td>Alta velocidad</td><td>Bajo costo</td></tr><tr><td>Alcance</td><td>Corporativo</td><td>Individual</td></tr></tbody></table><p><br></p>"));
  document.querySelectorAll("[data-doctypo]").forEach((b) => b.addEventListener("click", () => {
    editor.style.fontFamily = b.dataset.doctypo;
    markDirty();
    toast(`Tipografía cambiada: ${b.textContent}`);
  }));
  $("btnProperCase").addEventListener("click", () => {
    const sel = window.getSelection()?.toString();
    if (sel) cmd("insertText", sel.replace(/\w\S*/g, (w) => w[0].toUpperCase() + w.slice(1).toLowerCase()));
  });
  $("btnNumberHeadings").addEventListener("click", () => {
    let h1n = 0, h2n = 0;
    editor.querySelectorAll("h1, h2").forEach((el) => {
      const clean = el.textContent.replace(/^\d+(\.\d+)?\.\s*/, "");
      if (el.tagName === "H1") { h1n += 1; h2n = 0; el.textContent = `${h1n}. ${clean}`; }
      else { h2n += 1; el.textContent = `${Math.max(1, h1n)}.${h2n}. ${clean}`; }
    });
    markDirty();
    toast("Títulos numerados automáticamente");
  });
  $("btnStripLinks").addEventListener("click", () => {
    editor.querySelectorAll("a").forEach((a) => { a.replaceWith(document.createTextNode(a.textContent)); });
    markDirty();
    toast("Enlaces removidos");
  });
  $("btnRevPrint").addEventListener("click", () => $("btnQuickPrint").click());
  $("btnGoTop").addEventListener("click", () => $("pageViewport").scrollTo({ top: 0, behavior: "smooth" }));
  $("btnGoBottom").addEventListener("click", () => $("pageViewport").scrollTo({ top: $("pageViewport").scrollHeight, behavior: "smooth" }));
  $("btnViewNotes").addEventListener("click", () => $("btnToggleNotesPane").click());
  $("btnViewHf").addEventListener("click", () => $("btnToggleDocHf").click());
  $("btnWordCountDlg").addEventListener("click", () => {
    const txt = (editor.innerText || "").trim();
    const words = txt ? txt.split(/\s+/).length : 0;
    const paras = editor.querySelectorAll("p,h1,h2,h3,li,blockquote").length;
    toast(`Palabras: ${words} · Caracteres: ${txt.length} · Párrafos: ${paras}`);
  });
  $("btnUpperCase").addEventListener("click", () => {
    const sel = window.getSelection()?.toString();
    if (sel) cmd("insertText", sel.toUpperCase());
  });
  $("btnLowerCase").addEventListener("click", () => {
    const sel = window.getSelection()?.toString();
    if (sel) cmd("insertText", sel.toLowerCase());
  });
  $("btnCleanSpaces").addEventListener("click", () => {
    editor.innerHTML = editor.innerHTML.replace(/&nbsp;{2,}/g, " ");
    markDirty();
    toast("Espacios múltiples limpiados");
  });
  $("btnInsComment").addEventListener("click", () => cmd("hiliteColor", "#fef08a"));

  // Find & Replace
  $("btnFindReplace").addEventListener("click", () => $("findDialog").showModal());
  $("btnReplaceAll").addEventListener("click", () => {
    const f = $("findInput").value;
    const r = $("replaceInput").value;
    if (!f) return;
    editor.innerHTML = editor.innerHTML.split(f).join(r);
    $("findDialog").close();
    markDirty();
    toast(`Reemplazado "${f}" por "${r}"`);
  });

  // View
  $("btnToggleOutline").addEventListener("click", () => {
    const hid = $("outlinePane").classList.toggle("hidden");
    $("btnToggleOutline").classList.toggle("active", !hid);
  });
  $("btnToggleRuler").addEventListener("click", () => {
    const hid = $("rulerBar").classList.toggle("hidden");
    $("btnToggleRuler").classList.toggle("active", !hid);
  });
  $("btnFocusMode").addEventListener("click", () => {
    const on = document.body.classList.toggle("focus-mode");
    document.querySelector(".ribbon").classList.toggle("hidden", on);
    $("btnFocusMode").classList.toggle("active", on);
  });
  const applyZoom = (z) => {
    $("selZoom").value = String(z);
    page.style.transform = `scale(${z})`;
    $("sbZoomLbl").textContent = `Zoom ${Math.round(z * 100)}%`;
  };
  $("selZoom").addEventListener("change", () => applyZoom(Number($("selZoom").value)));
  $("btnZoomOut").addEventListener("click", () => applyZoom(Math.max(0.6, Number($("selZoom").value) - 0.1)));
  $("btnZoomIn").addEventListener("click", () => applyZoom(Math.min(1.6, Number($("selZoom").value) + 0.1)));
  $("btnFullscreen").addEventListener("click", () => {
    if (!document.fullscreenElement) document.documentElement.requestFullscreen?.();
    else document.exitFullscreen?.();
  });

  // Office Personalization
  const loadPrefs = () => { try { return JSON.parse(localStorage.getItem("aphelio_word_prefs") || "{}"); } catch { return {}; } };
  const applyPrefs = (prefs) => {
    const root = document.documentElement;
    root.classList.remove("light", "dark", "theme-oled", "theme-slate", "theme-midnight", "theme-forest");
    const th = prefs.theme || "dark";
    if (th === "light") root.classList.add("light");
    else if (th === "dark") root.classList.add("dark");
    else root.classList.add("dark", `theme-${th}`);
    if (prefs.accent) {
      const [acc, bri] = prefs.accent.split("|");
      root.style.setProperty("--accent", acc);
      root.style.setProperty("--accent-bright", th === "light" ? acc : bri);
      root.style.setProperty("--accent-soft", `${acc}26`);
    }
    const shell = document.querySelector(".word-shell");
    const hdr = document.querySelector(".app-header");
    const rib = document.querySelector(".ribbon");
    const ws = document.querySelector(".workspace");
    const st = document.querySelector(".statusbar");
    if (shell && hdr && rib && ws && st) {
      hdr.style.order = "0";
      rib.style.order = prefs.ribbonPos === "bottom" ? "3" : "1";
      ws.style.order = "2";
      st.style.order = "4";
    }
    if (prefs.radius) {
      document.querySelectorAll(".rib-lg,.rib-sm,.qat-text-btn,.r-tab").forEach((el) => {
        el.style.borderRadius = `${prefs.radius}px`;
      });
    }
    if (prefs.defFont) editor.style.fontFamily = prefs.defFont;
    if (prefs.defSize) editor.style.fontSize = prefs.defSize;
    if (prefs.showOutline !== undefined) $("outlinePane").classList.toggle("hidden", !prefs.showOutline);
    if (prefs.showRuler !== undefined) $("rulerBar").classList.toggle("hidden", !prefs.showRuler);
    if (prefs.showStatus !== undefined) st.classList.toggle("hidden", !prefs.showStatus);
  };
  const savePrefs = (patch) => {
    const next = { ...loadPrefs(), ...patch };
    localStorage.setItem("aphelio_word_prefs", JSON.stringify(next));
    applyPrefs(next);
  };
  applyPrefs(loadPrefs());
  document.querySelectorAll("[data-otheme]").forEach((b) => b.addEventListener("click", () => {
    document.querySelectorAll("[data-otheme]").forEach((x) => x.classList.remove("active"));
    b.classList.add("active");
    savePrefs({ theme: b.dataset.otheme });
  }));
  document.querySelectorAll("[data-oaccent]").forEach((b) => b.addEventListener("click", () => {
    document.querySelectorAll("[data-oaccent]").forEach((x) => x.classList.remove("active"));
    b.classList.add("active");
    savePrefs({ accent: b.dataset.oaccent });
  }));
  $("optRibbonPos").addEventListener("change", () => savePrefs({ ribbonPos: $("optRibbonPos").value }));
  $("optRadius").addEventListener("change", () => savePrefs({ radius: Number($("optRadius").value) }));
  $("optDefFont").addEventListener("change", () => savePrefs({ defFont: $("optDefFont").value }));
  $("optDefSize").addEventListener("change", () => savePrefs({ defSize: $("optDefSize").value }));
  $("optShowOutline").addEventListener("change", () => savePrefs({ showOutline: $("optShowOutline").checked }));
  $("optShowRuler").addEventListener("change", () => savePrefs({ showRuler: $("optShowRuler").checked }));
  $("optShowStatus").addEventListener("change", () => savePrefs({ showStatus: $("optShowStatus").checked }));
  $("btnResetPrefs").addEventListener("click", () => {
    localStorage.removeItem("aphelio_word_prefs");
    applyPrefs({});
    toast("Personalización restablecida");
  });
  $("btnThemeToggle").addEventListener("click", () => savePrefs({ theme: document.documentElement.classList.contains("light") ? "dark" : "light" }));

  // 24 Rich Visual Word Templates (Hojas de Vida, U. y Colegio, Trabajo, Marketing)
  const WORD_TEMPLATES = [
    { id: "blank", cat: "Todas", color: "#2563eb", title: "Documento en blanco", desc: "Página limpia lista para redactar.", html: "<p><br></p>" },
    // Hojas de Vida (3 estilos distintos)
    { id: "cv_exec", cat: "Hojas de Vida", color: "#1d4ed8", title: "Hoja de Vida Ejecutiva", desc: "CV moderno de 2 columnas con barra lateral de habilidades e idiomas.", html: "<div class='w-hero'><h1>CARLOS ANDRÉS MENDOZA</h1><p>Ingeniero de Software Senior · carlos@correo.com · +57 310 555 0199</p></div><div class='w-cv-grid'><div class='w-cv-side'><h3>Habilidades</h3><p>• Arquitectura Cloud<br>• Python &amp; TypeScript<br>• Liderazgo Ágil<br>• SQL &amp; Analítica</p><h3>Idiomas</h3><p>Español (Nativo)<br>Inglés (C1 Avanzado)</p></div><div><h2>Perfil Profesional</h2><p>Especialista con 6+ años diseñando plataformas de alto rendimiento.</p><h2>Experiencia</h2><p><b>TechGlobal S.A.</b> (2023–Actual)<br>Líder técnico de equipo de 8 desarrolladores.</p><h2>Formación</h2><p>Ingeniería de Sistemas — Universidad Nacional</p></div></div>" },
    { id: "cv_creative", cat: "Hojas de Vida", color: "#db2777", title: "Hoja de Vida Creativa", desc: "Diseño vibrante ideal para diseño gráfico, marketing y comunicación.", html: "<div class='w-hero' style='background:linear-gradient(135deg,#9d174d,#db2777)'><h1>VALENTINA ROJAS GÓMEZ</h1><p>Diseñadora UX/UI &amp; Estratega Digital · portafolio.co</p></div><div class='w-kpi-row'><div class='w-kpi-card' style='border-top-color:#db2777'><b>5+ Años</b><span>Experiencia UX</span></div><div class='w-kpi-card' style='border-top-color:#db2777'><b>32 Apps</b><span>Lanzamientos</span></div><div class='w-kpi-card' style='border-top-color:#db2777'><b>Figma / AI</b><span>Especialidad</span></div></div><h2>Experiencia Destacada</h2><p><b>Estudio Creativo Nébula</b> — Product Designer Lead (2024–Actual)</p>" },
    { id: "cv_ats", cat: "Hojas de Vida", color: "#334155", title: "Hoja de Vida Minimalista ATS", desc: "Formato limpio de una columna optimizado para filtros de selección.", html: "<h1>MATEO LÓPEZ HERRERA</h1><p><b>Analista Financiero</b> · Medellín, Colombia · mateo.lopez@correo.com</p><h2>RESUMEN PROFESIONAL</h2><p>Profesional en Finanzas con sólida experiencia en modelado financiero, presupuestos y control de gestión.</p><h2>EXPERIENCIA LABORAL</h2><p><b>Grupo Financiero Andino</b> — Analista Senior (2022–2026)</p><ul><li>Reducción de desviaciones presupuestales en un 18%.</li></ul><h2>EDUCACIÓN</h2><p>Economía y Finanzas — Universidad de Antioquia</p>" },
    // Universidad y Colegio (7 plantillas)
    { id: "thesis", cat: "U. y Colegio", color: "#0369a1", title: "Trabajo de Grado / Tesis", desc: "Portada formal universitaria, dedicatoria, resumen e índice de capítulos.", html: "<div class='w-hero' style='background:#0369a1;text-align:center;padding:30px 24px;'><h1>TRABAJO DE GRADO</h1><p>Sistema Inteligente para la Optimización Energética en Edificios</p></div><p style='text-align:center'><br><b>Presentado por:</b> Laura Sofía Díaz<br><b>Director:</b> Dr. Ricardo Morales<br><b>Facultad de Ingeniería · 2026</b></p><div class='page-break'>— Salto de página —</div><h2>Resumen</h2><p>Esta investigación propone un modelo predictivo aplicado a redes eléctricas locales.</p>" },
    { id: "apa", cat: "U. y Colegio", color: "#4f46e5", title: "Ensayo Universitario APA 7", desc: "Estructura académica con Abstract, Palabras clave, Desarrollo y Bibliografía.", html: "<h1>Impacto de la Inteligencia Artificial en la Educación</h1><p><i>Estudiante Universitario · Facultad de Humanidades · 2026</i></p><h2>Resumen (Abstract)</h2><p>Este ensayo analiza cómo las herramientas generativas transforman el aprendizaje autónomo.</p><p><b>Palabras clave:</b> educación, IA, pedagogía.</p><h2>Desarrollo Argumentativo</h2><p>De acuerdo con estudios recientes, la personalización del ritmo de estudio mejora la retención.</p><h2>Referencias (APA 7)</h2><p>Martínez, A. (2026). <i>Pedagogía Digital</i>. Editorial Académica.</p>" },
    { id: "labreport", cat: "U. y Colegio", color: "#0f766e", title: "Informe de Laboratorio", desc: "Objetivos, materiales, procedimiento, tabla de mediciones y conclusiones.", html: "<div class='w-hero' style='background:#0f766e'><h1>INFORME DE LABORATORIO N° 03</h1><p>Asignatura: Física / Química Experimental · Grupo B</p></div><h2>1. Objetivos y Materiales</h2><p>Determinar la relación experimental entre voltaje e intensidad de corriente.</p><table><thead><tr><th>Medición</th><th>Voltaje (V)</th><th>Corriente (A)</th></tr></thead><tbody><tr><td>Prueba 1</td><td>5.0 V</td><td>0.25 A</td></tr><tr><td>Prueba 2</td><td>10.0 V</td><td>0.50 A</td></tr></tbody></table><h2>2. Conclusiones</h2><p>Se confirma experimentalmente la proporcionalidad directa de la Ley de Ohm.</p>" },
    { id: "homework", cat: "U. y Colegio", color: "#ea580c", title: "Tarea / Taller Escolar", desc: "Encabezado de colegio con nombre, grado, materia y preguntas resueltas.", html: "<div class='w-hero' style='background:linear-gradient(135deg,#c2410c,#ea580c)'><h1>TALLER DE CIENCIAS NATURALES</h1><p>Nombre: _________________ · Grado: 10°B · Fecha: " + new Date().toLocaleDateString("es-CO") + "</p></div><h2>Desarrollo de Actividades</h2><p><b>1. Explica la función principal de la fotosíntesis:</b></p><div class='word-callout'>Es el proceso mediante el cual las plantas transforman la energía solar en energía química.</div>" },
    { id: "study", cat: "U. y Colegio", color: "#6d28d9", title: "Guía de Estudio / Apuntes", desc: "Resumen de examen con ideas clave, definiciones y lista de repaso.", html: "<div class='w-hero' style='background:#6d28d9'><h1>GUÍA DE ESTUDIO — PARCIAL FINAL</h1><p>Conceptos Fundamentales y Fórmulas Clave</p></div><div class='word-callout'><b>Idea Clave:</b> Repasa los 3 teoremas principales antes de resolver los ejercicios.</div><h2>Glosario Rápido</h2><ul><li><b>Concepto A:</b> Definición clara y concisa.</li><li><b>Concepto B:</b> Ejemplo práctico resuelto.</li></ul>" },
    { id: "comparative", cat: "U. y Colegio", color: "#0891b2", title: "Cuadro Comparativo", desc: "Tabla estructurada para comparar teorías, autores o tecnologías.", html: "<h1>CUADRO COMPARATIVO DE ANÁLISIS</h1><p>Comparación sistemática por criterios clave:</p><table><thead><tr><th>Criterio</th><th>Enfoque A</th><th>Enfoque B</th></tr></thead><tbody><tr><td>Definición</td><td>Modelo tradicional secuencial</td><td>Modelo ágil iterativo</td></tr><tr><td>Ventaja</td><td>Documentación exhaustiva</td><td>Entregas rápidas al usuario</td></tr><tr><td>Desventaja</td><td>Menor flexibilidad</td><td>Requiere alta coordinación</td></tr></tbody></table>" },
    { id: "readingnote", cat: "U. y Colegio", color: "#b45309", title: "Ficha de Lectura / Reseña", desc: "Datos bibliográficos del libro, tesis central, citas y opinión crítica.", html: "<h1>FICHA DE LECTURA CRÍTICA</h1><p><span class='w-badge'>RESEÑA ACADÉMICA</span></p><table><thead><tr><th>Autor</th><th>Obra</th><th>Año</th></tr></thead><tbody><tr><td>Gabriel García M.</td><td>Cien Años de Soledad</td><td>1967</td></tr></tbody></table><h2>Idea Principal</h2><p>Análisis de los ciclos históricos y la memoria colectiva en Macondo.</p><blockquote>\"El mundo era tan reciente, que muchas cosas carecían de nombre...\"</blockquote>" },
    // Trabajo y Empresa (10 plantillas)
    { id: "report", cat: "Trabajo", color: "#1e40af", title: "Informe Ejecutivo + KPIs", desc: "Portada superior, tarjetas de métricas KPI, tabla comparativa y conclusiones.", html: "<div class='w-hero'><h1>INFORME EJECUTIVO Q4 2026</h1><p>Dirección General · Análisis de Desempeño y Proyecciones</p></div><div class='w-kpi-row'><div class='w-kpi-card'><b>$114.200</b><span>Ingresos Q4</span></div><div class='w-kpi-card'><b>+18.4%</b><span>Crecimiento</span></div><div class='w-kpi-card'><b>96.4%</b><span>Retención</span></div></div><h2>1. Comparativo por Área</h2><table><thead><tr><th>Unidad</th><th>Meta</th><th>Real</th></tr></thead><tbody><tr><td>Cloud SaaS</td><td>$60.000</td><td>$71.200</td></tr><tr><td>Consultoría</td><td>$40.000</td><td>$43.000</td></tr></tbody></table><blockquote>Recomendación: Ampliar capacidad de infraestructura en Q1 2027.</blockquote>" },
    { id: "proposal", cat: "Trabajo", color: "#7c3aed", title: "Propuesta Comercial", desc: "Banner de marca, solución propuesta, tabla de entregables e inversión.", html: "<div class='w-hero' style='background:linear-gradient(135deg,#5b21b6,#7c3aed)'><h1>PROPUESTA COMERCIAL 2026</h1><p>Solución Integral de Transformación Digital</p></div><h2>1. Alcance del Servicio</h2><p>Implementación completa en 4 semanas con soporte dedicado y capacitación.</p><table><thead><tr><th>Fase</th><th>Entregable</th><th>Inversión</th></tr></thead><tbody><tr><td>Fase 1</td><td>Diagnóstico e Instalación</td><td>$2.400</td></tr><tr><td>Fase 2</td><td>Capacitación Equipo</td><td>$900</td></tr></tbody></table>" },
    { id: "quote", cat: "Trabajo", color: "#0284c7", title: "Cotización Formal", desc: "Presupuesto detallado con validez, condiciones comerciales y totales.", html: "<div class='w-hero' style='background:#0284c7'><h1>COTIZACIÓN N° COT-2026-088</h1><p>Válida por 15 días · Moneda: USD</p></div><table><thead><tr><th>Ítem</th><th>Cant.</th><th>Valor Unit.</th><th>Total</th></tr></thead><tbody><tr><td>Licencia Empresarial</td><td>10</td><td>$120</td><td>$1.200</td></tr><tr><td>Soporte Anual</td><td>1</td><td>$450</td><td>$450</td></tr></tbody></table><p><b>Total Cotización: $1.650 USD + IVA</b></p>" },
    { id: "letter", cat: "Trabajo", color: "#0f766e", title: "Carta Formal Corporativa", desc: "Membrete superior, fecha, destinatario, cuerpo formal y firma.", html: "<div class='w-hero' style='background:#0f766e'><h1>EMPRESA CORPORATIVA S.A.S.</h1><p>Departamento de Dirección · Calle 100 #15-20</p></div><p>" + new Date().toLocaleDateString("es-CO", { dateStyle: "long" }) + "</p><p><b>Estimado/a Sr(a). Director/a:</b></p><p>Por medio de la presente formalizamos nuestra propuesta de alianza estratégica para el próximo período fiscal.</p><p>Atentamente,<br><b>Dirección General</b></p>" },
    { id: "resignation", cat: "Trabajo", color: "#475569", title: "Carta de Solicitud / Renuncia", desc: "Comunicación laboral formal con preaviso y agradecimiento.", html: "<p>" + new Date().toLocaleDateString("es-CO", { dateStyle: "long" }) + "</p><p><b>Señores Recursos Humanos / Gerencia</b><br>Presente</p><h2>Asunto: Comunicación Laboral Formal</h2><p>Por medio de la presente comunico formalmente mi decisión respecto al cargo que desempeño desde el año ____, agradeciendo el apoyo brindado durante este tiempo.</p><p><br>Cordialmente,<br><b>Nombre Completo</b></p>" },
    { id: "contract", cat: "Trabajo", color: "#334155", title: "Contrato de Servicios", desc: "Cláusulas legales numeradas, honorarios y bloque doble de firmas.", html: "<h1>CONTRATO DE PRESTACIÓN DE SERVICIOS</h1><p><span class='w-badge'>DOCUMENTO LEGAL</span></p><p>Entre <b>LA EMPRESA</b> y <b>EL CONTRATISTA</b> se acuerdan las siguientes cláusulas:</p><h2>Primera. Objeto</h2><p>Prestación de servicios profesionales especializados según anexo técnico.</p><h2>Segunda. Honorarios</h2><p>Se acuerda el pago mensual contra entrega de informe.</p><div class='w-cols-2'><div><br>_____________________<br><b>LA EMPRESA</b></div><div><br>_____________________<br><b>EL CONTRATISTA</b></div></div>" },
    { id: "minutes", cat: "Trabajo", color: "#0284c7", title: "Acta de Reunión / Comité", desc: "Asistentes, orden del día y tabla de compromisos con responsables.", html: "<div class='w-hero' style='background:#0284c7'><h1>ACTA DE REUNIÓN N° 014</h1><p>Comité Operativo · " + new Date().toLocaleDateString("es-CO") + "</p></div><h2>Acuerdos y Tareas</h2><table><thead><tr><th>Compromiso</th><th>Responsable</th><th>Entrega</th></tr></thead><tbody><tr><td>Aprobar presupuesto 2027</td><td>Finanzas</td><td>Viernes</td></tr><tr><td>Desplegar versión final</td><td>Ingeniería</td><td>Martes</td></tr></tbody></table>" },
    { id: "okrs", cat: "Trabajo", color: "#15803d", title: "Plan Estratégico OKRs", desc: "Objetivos trimestrales, resultados clave y métricas de avance.", html: "<div class='w-hero' style='background:#15803d'><h1>PLAN ESTRATÉGICO — OKRs Q1 2027</h1><p>Objetivos y Resultados Clave de la Organización</p></div><h2>Objetivo 1: Acelerar Crecimiento Comercial</h2><ul><li><b>KR1:</b> Alcanzar 150 nuevos clientes corporativos.</li><li><b>KR2:</b> Aumentar retención neta al 96%.</li></ul>" },
    { id: "sop", cat: "Trabajo", color: "#475569", title: "Manual de Procedimiento (SOP)", desc: "Documento estándar de procesos con pasos numerados y responsables.", html: "<h1>MANUAL DE PROCEDIMIENTO ESTÁNDAR (SOP)</h1><p><b>Código:</b> SOP-TI-04 · <b>Versión:</b> 2.0</p><h2>1. Propósito</h2><p>Estandarizar el proceso de respaldo y verificación de datos semanales.</p><h2>2. Pasos Operativos</h2><ol><li>Verificar integridad de la base de datos.</li><li>Generar copia de seguridad cifrada.</li><li>Registrar resultado en la bitácora.</li></ol>" },
    { id: "memo", cat: "Trabajo", color: "#b45309", title: "Memorando Interno", desc: "Formato ejecutivo Para / De / Asunto con aviso destacado.", html: "<h1>MEMORANDO INTERNO</h1><p><b>PARA:</b> Todo el equipo &nbsp; | &nbsp; <b>DE:</b> Gerencia &nbsp; | &nbsp; <b>FECHA:</b> " + new Date().toLocaleDateString("es-CO") + "</p><hr><div class='word-callout'><b>Asunto:</b> Actualización de calendario de cierres de fin de año.</div><p>Agradecemos tener en cuenta las fechas publicadas en la intranet.</p>" },
    // Marketing (4 plantillas)
    { id: "newsletter", cat: "Marketing", color: "#db2777", title: "Boletín / Newsletter", desc: "Diseño tipo revista de 2 columnas con llamado destacado.", html: "<div class='w-hero' style='background:linear-gradient(135deg,#be185d,#db2777)'><h1>BOLETÍN MENSUAL</h1><p>Edición Diciembre 2026 · Novedades y Lanzamientos</p></div><div class='word-callout'><b>Lanzamiento Destacado:</b> Nueva suite Aphelio Office con hojas de cálculo y documentos integrados.</div><div class='w-cols-2'><div><h3>Novedades</h3><p>Descubre las nuevas plantillas visuales y exportación directa.</p></div><div><h3>Próximos Eventos</h3><p>Webinar gratuito este jueves a las 10:00 AM.</p></div></div>" },
    { id: "brochure", cat: "Marketing", color: "#059669", title: "Folleto / Catálogo de Planes", desc: "Tarjetas comparativas de planes y precios para clientes.", html: "<div class='w-hero' style='background:#059669'><h1>CATÁLOGO DE SERVICIOS</h1><p>Calidad, velocidad y soporte garantizado</p></div><div class='w-kpi-row'><div class='w-kpi-card'><b>Plan Básico</b><span>$29 / mes</span></div><div class='w-kpi-card'><b>Plan Pro</b><span>$79 / mes</span></div><div class='w-kpi-card'><b>Enterprise</b><span>A medida</span></div></div>" },
    { id: "press", cat: "Marketing", color: "#0891b2", title: "Comunicado de Prensa", desc: "Nota de prensa oficial con titular, lugar, fecha y contacto.", html: "<p><span class='w-badge'>COMUNICADO DE PRENSA</span></p><h1>Aphelio Presenta Nueva Suite de Productividad</h1><p><b>BOGOTÁ, 2026 —</b> La compañía anunció hoy la disponibilidad general de Aphelio Calc y Aphelio Word para escritorio.</p><blockquote>\"Nuestro objetivo es ofrecer herramientas rápidas, modernas y sin fricciones.\" — Dirección de Producto.</blockquote>" },
    { id: "bizplan", cat: "Marketing", color: "#15803d", title: "Plan de Negocio", desc: "Propuesta de valor, KPIs objetivo y modelo de monetización.", html: "<div class='w-hero' style='background:#15803d'><h1>PLAN DE NEGOCIO</h1><p>Estrategia Comercial y Proyección Financiera 2027</p></div><div class='w-kpi-row'><div class='w-kpi-card'><b>$250K</b><span>Meta Año 1</span></div><div class='w-kpi-card'><b>35%</b><span>Margen Neto</span></div><div class='w-kpi-card'><b>1.200</b><span>Clientes Obj.</span></div></div><h2>Modelo de Ingresos</h2><ul><li>Suscripción SaaS mensual recurrente.</li><li>Servicios de implementación empresarial.</li></ul>" },
  ];

  let selectedTplId = "blank";
  let activeTplCat = "Todas";
  const previewTemplate = (id) => {
    selectedTplId = id;
    const tpl = WORD_TEMPLATES.find((t) => t.id === id) || WORD_TEMPLATES[0];
    document.querySelectorAll(".tpl-thumb-card").forEach((c) => c.classList.toggle("active", c.dataset.wtpl === id));
    $("tplPrevTitle").textContent = tpl.title;
    $("tplPrevDesc").textContent = tpl.desc;
    $("tplPrevBox").innerHTML = tpl.html;
  };
  const renderTemplates = () => {
    const q = ($("inpTplSearch").value || "").trim().toLowerCase();
    const grid = $("tplListGrid");
    grid.replaceChildren();
    WORD_TEMPLATES.filter((t) => (activeTplCat === "Todas" || t.cat === activeTplCat || t.id === "blank") && (!q || t.title.toLowerCase().includes(q) || t.desc.toLowerCase().includes(q))).forEach((tpl) => {
      const card = document.createElement("button");
      card.type = "button";
      card.className = `tpl-thumb-card${tpl.id === selectedTplId ? " active" : ""}`;
      card.dataset.wtpl = tpl.id;
      const paper = document.createElement("div");
      paper.className = "tpl-thumb-paper";
      const mini = document.createElement("div");
      mini.className = "tpl-mini-scaled";
      mini.innerHTML = tpl.id === "blank" ? `<div style="border-top:4px solid ${tpl.color};padding-top:12px;color:#64748b;font-size:16px;">Documento en blanco...</div>` : tpl.html;
      paper.appendChild(mini);
      const tit = document.createElement("div");
      tit.style.cssText = "font-size:12px;font-weight:700;";
      tit.textContent = tpl.title;
      const cat = document.createElement("div");
      cat.style.cssText = "font-size:10.5px;color:var(--fg-muted);";
      cat.textContent = tpl.cat;
      card.append(paper, tit, cat);
      card.addEventListener("mouseenter", () => previewTemplate(tpl.id));
      card.addEventListener("click", () => previewTemplate(tpl.id));
      card.addEventListener("dblclick", () => applyTemplate(tpl.id));
      grid.appendChild(card);
    });
  };
  const applyTemplate = (id) => {
    const tpl = WORD_TEMPLATES.find((t) => t.id === id);
    if (!tpl) return;
    $("fileDialog").close();
    editor.innerHTML = tpl.html;
    $("docNameInput").value = tpl.id === "blank" ? "Documento_Sin_Titulo" : tpl.title.replace(/[^a-zA-Z0-9_-]/g, "_");
    updateStatsAndOutline();
    setSaveStatus(false);
    toast(`Plantilla "${tpl.title}" cargada`);
  };
  document.querySelectorAll("#tplCatPills .tpl-cat-pill").forEach((p) => p.addEventListener("click", () => {
    activeTplCat = p.dataset.tcat;
    document.querySelectorAll("#tplCatPills .tpl-cat-pill").forEach((x) => x.classList.toggle("active", x === p));
    renderTemplates();
  }));
  $("inpTplSearch").addEventListener("input", renderTemplates);
  $("btnUseTemplate").addEventListener("click", () => applyTemplate(selectedTplId));
  renderTemplates();
  previewTemplate("blank");

  // File Menu & Open/New/Import/Export
  const openFileDlg = async (pane = "home") => {
    $("fileInfoBox").textContent = `Documento: ${$("docNameInput").value} · ${$("sbWords").textContent} · ${$("sbChars").textContent}`;
    try {
      const data = await fetch("/api/docs").then((r) => r.json());
      const list = $("bsOpenList");
      list.replaceChildren();
      (data.docs || []).forEach((d) => {
        const b = document.createElement("button");
        b.type = "button";
        b.className = "bs-row-btn";
        const dv = document.createElement("div");
        const st = document.createElement("strong");
        st.textContent = d.name;
        const sp = document.createElement("span");
        sp.textContent = "Abrir documento guardado";
        dv.append(st, sp);
        b.appendChild(dv);
        b.addEventListener("click", async () => {
          const loaded = await fetch(`/api/docs/${encodeURIComponent(d.name)}`).then((r) => r.json());
          if (loaded.ok && loaded.doc) {
            editor.innerHTML = loaded.doc.html || "<p></p>";
            $("docNameInput").value = loaded.doc.name || d.name;
            $("fileDialog").close();
            updateStatsAndOutline();
            setSaveStatus(true);
          }
        });
        list.appendChild(b);
      });
    } catch { /* ignore */ }
    switchBsPane(pane);
    $("fileDialog").showModal();
  };
  $("btnFileMenu").addEventListener("click", () => openFileDlg("home"));
  $("btnNewDoc").addEventListener("click", () => applyTemplate("blank"));
  $("btnFileNew").addEventListener("click", () => applyTemplate("blank"));
  $("btnTemplates").addEventListener("click", () => openFileDlg("new"));
  $("btnFileTemplates").addEventListener("click", () => switchBsPane("new"));
  $("btnOpenDoc").addEventListener("click", () => openFileDlg("open"));
  $("btnFileOpen").addEventListener("click", () => switchBsPane("open"));
  $("btnFileImportDocx").addEventListener("click", () => { $("fileDialog").close(); $("importDocxInput").click(); });

  $("importDocxInput").addEventListener("change", async (ev) => {
    const file = ev.target.files?.[0];
    if (!file) return;
    if (file.name.toLowerCase().endsWith(".docx")) {
      const buf = await file.arrayBuffer();
      const res = await fetch("/api/import/docx", { method: "POST", body: buf }).then((r) => r.json());
      if (res.ok) {
        editor.innerHTML = res.html;
        $("docNameInput").value = file.name.replace(/\.docx$/i, "");
        updateStatsAndOutline();
        toast(`Importado: ${file.name}`);
      }
    } else {
      const txt = await file.text();
      editor.innerHTML = file.name.endsWith(".html") ? txt : `<p>${txt.replace(/\n/g, "</p><p>")}</p>`;
      $("docNameInput").value = file.name.replace(/\.(html|txt|md)$/i, "");
      updateStatsAndOutline();
      toast(`Importado: ${file.name}`);
    }
    ev.target.value = "";
  });

  const exportDocx = async () => {
    const resp = await fetch("/api/export/docx", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ html: editor.innerHTML, title: $("docNameInput").value || "Documento" }),
    });
    const blob = await resp.blob();
    const a = document.createElement("a");
    a.href = URL.createObjectURL(blob);
    a.download = `${$("docNameInput").value || "Documento"}.docx`;
    a.click();
  };
  $("btnExportDocx").addEventListener("click", exportDocx);
  $("btnFileExportDocx").addEventListener("click", () => { $("fileDialog").close(); exportDocx(); });
  $("btnFileSave").addEventListener("click", () => { $("fileDialog").close(); saveDocument(); });
  $("btnFileExportHtml").addEventListener("click", () => {
    const html = `<!doctype html><html><meta charset="utf-8"><title>${$("docNameInput").value}</title><body style="font-family:sans-serif;max-width:780px;margin:40px auto;">${editor.innerHTML}</body></html>`;
    const a = document.createElement("a");
    a.href = URL.createObjectURL(new Blob([html], { type: "text/html" }));
    a.download = `${$("docNameInput").value || "Documento"}.html`;
    a.click();
  });
  $("btnFileExportTxt").addEventListener("click", () => {
    const a = document.createElement("a");
    a.href = URL.createObjectURL(new Blob([editor.innerText], { type: "text/plain" }));
    a.download = `${$("docNameInput").value || "Documento"}.txt`;
    a.click();
  });

  // File Explorer Save As
  let saveAsParent = "";
  const loadSaveAsDir = async (dir = "") => {
    const data = await fetch(`/api/fs/list${dir ? `?path=${encodeURIComponent(dir)}` : ""}`).then((r) => r.json());
    if (!data.ok) return;
    saveAsParent = data.parent || "";
    $("inpSaveAsDir").value = data.path;
    $("btnSaveAsUp").disabled = !saveAsParent;
    const plEl = $("saveAsPlaces");
    plEl.replaceChildren();
    (data.places || []).forEach((p) => {
      const b = document.createElement("button");
      b.type = "button";
      b.className = `saveas-place-btn${p.path === data.path ? " active" : ""}`;
      b.textContent = `📁 ${p.name}`;
      b.addEventListener("click", () => loadSaveAsDir(p.path));
      plEl.appendChild(b);
    });
    const entEl = $("saveAsEntries");
    entEl.replaceChildren();
    (data.entries || []).forEach((e) => {
      const b = document.createElement("button");
      b.type = "button";
      b.className = "saveas-entry";
      b.innerHTML = `<span>${e.is_dir ? "📁" : "📄"} ${e.name}</span><span style="font-size:11px;color:var(--fg-muted)">${e.is_dir ? "Carpeta" : `${Math.max(1, Math.round(e.size / 1024))} KB`}</span>`;
      b.addEventListener("click", () => {
        if (e.is_dir) loadSaveAsDir(`${data.path.replace(/\/$/, "")}/${e.name}`);
        else $("inpSaveAsName").value = e.name.replace(/\.(docx|html|txt|md)$/i, "");
      });
      entEl.appendChild(b);
    });
  };
  $("btnSaveAsUp").addEventListener("click", () => { if (saveAsParent) loadSaveAsDir(saveAsParent); });
  $("inpSaveAsDir").addEventListener("keydown", (ev) => { if (ev.key === "Enter") { ev.preventDefault(); loadSaveAsDir($("inpSaveAsDir").value.trim()); } });
  $("btnSaveAsMkdirToggle").addEventListener("click", () => $("saveAsMkdirRow").classList.toggle("hidden"));
  $("btnSaveAsMkdirCancel").addEventListener("click", () => $("saveAsMkdirRow").classList.add("hidden"));
  $("btnSaveAsMkdirCreate").addEventListener("click", async () => {
    const name = $("inpSaveAsNewFolder").value.trim();
    if (!name) return;
    const res = await fetch("/api/fs/mkdir", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ path: $("inpSaveAsDir").value, name }) }).then((r) => r.json());
    if (res.ok) { $("saveAsMkdirRow").classList.add("hidden"); loadSaveAsDir(res.path); }
  });
  $("btnFileSaveAs").addEventListener("click", async () => {
    $("inpSaveAsName").value = $("docNameInput").value || "Documento";
    $("saveAsDialog").showModal();
    await loadSaveAsDir($("inpSaveAsDir").value || "");
  });
  $("btnSaveAsConfirm").addEventListener("click", async () => {
    const name = $("inpSaveAsName").value.trim();
    if (!name) return;
    const ext = $("selSaveAsFmt").value;
    const base = name.replace(/\.(docx|html|txt|md)$/i, "");
    $("docNameInput").value = base;
    const textContent = ext === "html" ? `<!doctype html><html><meta charset="utf-8"><body>${editor.innerHTML}</body></html>` : editor.innerText;
    const res = await fetch("/api/fs/save", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ dir: $("inpSaveAsDir").value, filename: base, ext, html: editor.innerHTML, textContent }),
    }).then((r) => r.json());
    if (res.ok) {
      saveDocument(true);
      $("saveAsDialog").close();
      $("fileDialog").close();
      toast(`Guardado en: ${res.savedPath}`);
    }
  });

  // Print Studio & Printers
  const loadPrinters = async () => {
    try {
      const data = await fetch("/api/printers").then((r) => r.json());
      const sel = $("selPrintDest");
      sel.replaceChildren();
      const pdf = document.createElement("option");
      pdf.value = "pdf"; pdf.textContent = "📄 Guardar como PDF (Aphelio PDF)";
      sel.appendChild(pdf);
      (data.printers || []).forEach((p) => {
        const o = document.createElement("option");
        o.value = p.name; o.textContent = `🖨 ${p.label} (${p.status})`;
        sel.appendChild(o);
      });
      $("lblPrinterStatus").textContent = `${(data.printers || []).length} impresora(s) detectada(s)`;
    } catch { /* ignore */ }
  };
  const renderPrintPreview = () => {
    const orient = $("selPrintOrient").value === "landscape" ? "landscape" : "portrait";
    const paper = $("selPrintPaper").value || "A4";
    const margins = $("selPrintMargins").value || "18mm";
    const bw = $("selPrintQuality").value === "bw";
    const sh = $("printPaperSheet");
    sh.classList.toggle("landscape", orient === "landscape");
    sh.classList.toggle("bw", bw);
    sh.style.padding = margins === "8mm" ? "10px" : margins === "28mm" ? "26px" : "18px";
    sh.innerHTML = editor.innerHTML;
    $("printPreviewSummary").textContent = `${paper} · ${orient === "landscape" ? "Horizontal" : "Vertical"} · Márgenes ${margins}`;
    let st = document.getElementById("dynamicPrintStyle");
    if (!st) { st = document.createElement("style"); st.id = "dynamicPrintStyle"; document.head.appendChild(st); }
    st.textContent = `@media print { @page { size: ${paper} ${orient}; margin: ${margins}; } ${bw ? ".word-page { filter: grayscale(100%); }" : ""} }`;
  };
  $("btnRefreshPrinters").addEventListener("click", loadPrinters);
  ["selPrintOrient", "selPrintPaper", "selPrintMargins", "selPrintQuality"].forEach((id) => $(id).addEventListener("change", renderPrintPreview));
  $("btnFilePrint").addEventListener("click", () => { $("fileDialog").close(); setTimeout(() => window.print(), 80); });
  loadPrinters();
  updateStatsAndOutline();
})();
