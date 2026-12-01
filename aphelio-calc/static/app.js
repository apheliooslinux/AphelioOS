(() => {
  "use strict";

  const E = window.AphelioEngine;
  const $ = (id) => document.getElementById(id);

  function createStarterWorkbook() {
    const cells = {
      A1: { raw: "Producto", style: { bold: true, bg: "#252526", fg: "#f3f3f3" } },
      B1: { raw: "Enero", style: { bold: true, bg: "#252526", fg: "#f3f3f3", align: "right" } },
      C1: { raw: "Febrero", style: { bold: true, bg: "#252526", fg: "#f3f3f3", align: "right" } },
      D1: { raw: "Marzo", style: { bold: true, bg: "#252526", fg: "#f3f3f3", align: "right" } },
      E1: { raw: "Total Trimestre", style: { bold: true, bg: "#252526", fg: "#21a366", align: "right" } },
      F1: { raw: "Estado Meta", style: { bold: true, bg: "#252526", fg: "#f3f3f3", align: "center" } },
      G1: { raw: "Tendencia", style: { bold: true, bg: "#252526", fg: "#21a366", align: "center" } },

      A2: { raw: "Laptops ROG" }, B2: { raw: "12500", style: { numFmt: "currency" } }, C2: { raw: "14800", style: { numFmt: "currency" } }, D2: { raw: "16200", style: { numFmt: "currency" } },
      E2: { raw: "=SUMA(B2:D2)", style: { bold: true, numFmt: "currency" } }, F2: { raw: '=SI(E2>=40000;"Cumplida";"En curso")', style: { align: "center" } }, G2: { raw: "=SPARKLINE(B2:D2)", style: { align: "center" } },

      A3: { raw: "Monitores 144Hz" }, B3: { raw: "8400", style: { numFmt: "currency" } }, C3: { raw: "7900", style: { numFmt: "currency" } }, D3: { raw: "9600", style: { numFmt: "currency" } },
      E3: { raw: "=SUMA(B3:D3)", style: { bold: true, numFmt: "currency" } }, F3: { raw: '=SI(E3>=40000;"Cumplida";"En curso")', style: { align: "center" } }, G3: { raw: "=SPARKLINE(B3:D3)", style: { align: "center" } },

      A4: { raw: "Periféricos RGB" }, B4: { raw: "4200", style: { numFmt: "currency" } }, C4: { raw: "5100", style: { numFmt: "currency" } }, D4: { raw: "6350", style: { numFmt: "currency" } },
      E4: { raw: "=SUMA(B4:D4)", style: { bold: true, numFmt: "currency" } }, F4: { raw: '=SI(E4>=40000;"Cumplida";"En curso")', style: { align: "center" } }, G4: { raw: "=SPARKLINE(B4:D4)", style: { align: "center" } },

      A5: { raw: "Impresoras Kyocera" }, B5: { raw: "15200", style: { numFmt: "currency" } }, C5: { raw: "16400", style: { numFmt: "currency" } }, D5: { raw: "18900", style: { numFmt: "currency" } },
      E5: { raw: "=SUMA(B5:D5)", style: { bold: true, numFmt: "currency" } }, F5: { raw: '=SI(E5>=40000;"Cumplida";"En curso")', style: { align: "center" } }, G5: { raw: "=SPARKLINE(B5:D5)", style: { align: "center" } },

      A6: { raw: "TOTAL GENERAL", style: { bold: true, bg: "#14532d", fg: "#ecfdf5" } },
      B6: { raw: "=SUMA(B2:B5)", style: { bold: true, numFmt: "currency", bg: "#14532d", fg: "#ecfdf5" } },
      C6: { raw: "=SUMA(C2:C5)", style: { bold: true, numFmt: "currency", bg: "#14532d", fg: "#ecfdf5" } },
      D6: { raw: "=SUMA(D2:D5)", style: { bold: true, numFmt: "currency", bg: "#14532d", fg: "#ecfdf5" } },
      E6: { raw: "=SUMA(E2:E5)", style: { bold: true, numFmt: "currency", bg: "#14532d", fg: "#ecfdf5" } },
      F6: { raw: '=CONTAR.SI(F2:F5;"Cumplida") & " / " & CONTARA(F2:F5)', style: { bold: true, align: "center", bg: "#14532d", fg: "#ecfdf5" } },
      G6: { raw: "=SPARKLINE(B6:D6)", style: { align: "center", bg: "#14532d", fg: "#ecfdf5" } },
    };

    return {
      name: "Ventas_Demo",
      sheets: [
        {
          id: "sheet-1",
          name: "Ventas",
          rows: 60,
          cols: 26,
          cells,
          colWidths: { 0: 170, 1: 112, 2: 112, 3: 112, 4: 138, 5: 120, 6: 110 },
          freezeRow: 1,
          freezeCol: 0,
          condFormats: [],
          validations: {},
          merges: [],
          charts: [
            { id: "chart-demo-1", type: "bar", range: "A1:D5", title: "Ventas Mensuales por Producto", x: 56, y: 215, w: 520, h: 265 },
          ],
        },
        {
          id: "sheet-2",
          name: "Parametros",
          rows: 40,
          cols: 16,
          cells: {
            A1: { raw: "Meta Mensual", style: { bold: true } },
            B1: { raw: "40000", style: { numFmt: "currency" } },
          },
          colWidths: {},
          freezeRow: 0,
          freezeCol: 0,
          condFormats: [],
          validations: {},
          merges: [],
          charts: [],
        },
      ],
    };
  }

  const state = {
    wb: createStarterWorkbook(),
    activeSheet: 0,
    sel: { r1: 0, c1: 0, r2: 0, c2: 0 },
    editing: null,
    dragging: false,
    fillDrag: false,
    formulaPickMode: false,
    formulaPickAnchor: null,
    showFormulas: false,
    fmtPainterStyle: null,
    undoStack: [],
    redoStack: [],
    activeChart: null,
    activeImage: null,
    eyedropActive: false,
    findCursor: -1,
  };

  function curSheet() { return state.wb.sheets[state.activeSheet]; }
  function refAt(r, c) { return `${E.idxToCol(c)}${r + 1}`; }

  function normSel() {
    return {
      r1: Math.min(state.sel.r1, state.sel.r2),
      r2: Math.max(state.sel.r1, state.sel.r2),
      c1: Math.min(state.sel.c1, state.sel.c2),
      c2: Math.max(state.sel.c1, state.sel.c2),
    };
  }

  function selRangeText() {
    const s = normSel();
    const a = refAt(s.r1, s.c1), b = refAt(s.r2, s.c2);
    return a === b ? a : `${a}:${b}`;
  }

  function toast(msg) {
    const t = $("toast");
    t.textContent = msg;
    t.classList.add("show");
    clearTimeout(toast._t);
    toast._t = setTimeout(() => t.classList.remove("show"), 2500);
  }

  function pushUndo() {
    state.undoStack.push(JSON.stringify(state.wb));
    if (state.undoStack.length > 40) state.undoStack.shift();
    state.redoStack = [];
    $("saveStatus").textContent = "Sin guardar";
  }

  function formatDisplayValue(cellObj) {
    if (!cellObj) return "";
    if (state.showFormulas && String(cellObj.raw || "").startsWith("=")) return cellObj.raw;
    const v = cellObj.val !== undefined ? cellObj.val : cellObj.raw;
    if (v === undefined || v === null || v === "") return "";
    if (E.isErr(v)) return v;
    if (typeof v === "boolean") return v ? "VERDADERO" : "FALSO";
    const fmt = cellObj.style?.numFmt || "general";
    const dec = cellObj.style?.decimals;
    if (typeof v === "number") {
      const d = typeof dec === "number" ? dec : (fmt === "currency" || fmt === "number" ? 2 : fmt === "percent" ? 1 : null);
      if (fmt === "currency") return `$${v.toLocaleString("es-CO", { minimumFractionDigits: d, maximumFractionDigits: d })}`;
      if (fmt === "percent") return `${(v * 100).toFixed(d)}%`;
      if (fmt === "number" || fmt === "thousands") {
        const dd = fmt === "thousands" && typeof dec !== "number" ? 0 : (d ?? 2);
        return v.toLocaleString("es-CO", { minimumFractionDigits: dd, maximumFractionDigits: dd });
      }
      if (fmt === "date") return E.serialToDate(v).toLocaleDateString("es-CO");
      if (typeof dec === "number") return v.toFixed(dec);
      return Number.isInteger(v) ? String(v) : String(Number(v.toFixed(6)));
    }
    return String(v);
  }

  function evalCondBg(sh, ref, cellObj) {
    const rules = sh.condFormats || [];
    if (!rules.length) return null;
    const rc = E.parseCellRef(ref);
    if (!rc) return null;
    const val = cellObj?.val !== undefined ? cellObj.val : "";
    for (const rule of rules) {
      const [p1raw, p2raw] = String(rule.range || "").split(":");
      const p1 = E.parseCellRef(p1raw), p2 = E.parseCellRef(p2raw || p1raw);
      if (!p1 || !p2) continue;
      if (rc.row < Math.min(p1.row, p2.row) || rc.row > Math.max(p1.row, p2.row)) continue;
      if (rc.col < Math.min(p1.col, p2.col) || rc.col > Math.max(p1.col, p2.col)) continue;
      if (rule.op === "gt" && typeof val === "number" && val > Number(rule.val)) return rule.color;
      if (rule.op === "gte" && typeof val === "number" && val >= Number(rule.val)) return rule.color;
      if (rule.op === "lt" && typeof val === "number" && val < Number(rule.val)) return rule.color;
      if (rule.op === "lte" && typeof val === "number" && val <= Number(rule.val)) return rule.color;
      if (rule.op === "eq" && String(val).toLowerCase() === String(rule.val).toLowerCase()) return rule.color;
      if (rule.op === "neq" && String(val).toLowerCase() !== String(rule.val).toLowerCase()) return rule.color;
      if (rule.op === "between" && typeof val === "number") {
        const [a, b] = String(rule.val || "").split(/[-,;]/).map(Number);
        if (!Number.isNaN(a) && !Number.isNaN(b) && val >= Math.min(a, b) && val <= Math.max(a, b)) return rule.color;
      }
      if (rule.op === "contains" && String(val).toLowerCase().includes(String(rule.val).toLowerCase())) return rule.color;
    }
    return null;
  }

  // ======================== GRID RENDERING & FAST SELECTION ========================

  function recalcAndRender() {
    E.recalculateWorkbook(state.wb.sheets);
    renderGrid();
    renderSheetTabs();
    updateSelectionUI();
    renderEmbeddedCharts();
    const sh = curSheet();
    const locked = Boolean(sh.protected || state.wb.protected);
    $("lockStatus").classList.toggle("hidden", !locked);
    $("lockStatus").textContent = state.wb.protected ? "Libro protegido" : "Hoja protegida";
    $("btnProtectSheet").classList.toggle("active", Boolean(sh.protected));
    $("btnProtectWb").classList.toggle("active", Boolean(state.wb.protected));
    $("btnAutoFilter").classList.toggle("active", Boolean(sh.filterQuery));
  }

  function updateSelectionClasses() {
    const s = normSel();
    document.querySelectorAll("#colHeaderTrack .col-hdr-cell[data-col]").forEach((th) => {
      const c = Number(th.dataset.col);
      th.classList.toggle("col-active", c >= s.c1 && c <= s.c2);
    });
    document.querySelectorAll("#sheetBody th.row-hdr").forEach((rh) => {
      const r = Number(rh.dataset.row);
      rh.classList.toggle("row-active", r >= s.r1 && r <= s.r2);
    });
    document.querySelectorAll("#sheetBody td.cell-td").forEach((td) => {
      const r = Number(td.dataset.r);
      const c = Number(td.dataset.c);
      const inSel = r >= s.r1 && r <= s.r2 && c >= s.c1 && c <= s.c2;
      const isAct = r === state.sel.r1 && c === state.sel.c1;
      td.classList.toggle("selected", inSel);
      td.classList.toggle("active-cell", isAct);
      const oldHandle = td.querySelector(".fill-handle");
      if (r === s.r2 && c === s.c2) {
        if (!oldHandle && !(state.editing && state.editing.r === r && state.editing.c === c)) {
          const fh = document.createElement("div");
          fh.className = "fill-handle";
          td.appendChild(fh);
        }
      } else if (oldHandle) {
        oldHandle.remove();
      }
    });
    updateSelectionUI();
  }

  function renderGrid() {
    const sh = curSheet();
    const track = $("colHeaderTrack");
    const colGroup = $("sheetColGroup");
    const body = $("sheetBody");
    track.replaceChildren();
    colGroup.replaceChildren();
    body.replaceChildren();

    const s = normSel();
    const corner = document.createElement("div");
    corner.className = "col-hdr-corner";
    corner.title = "Seleccionar todo";
    corner.addEventListener("click", () => {
      state.sel = { r1: 0, c1: 0, r2: sh.rows - 1, c2: sh.cols - 1 };
      updateSelectionClasses();
    });
    track.appendChild(corner);

    const rowHdrCol = document.createElement("col");
    rowHdrCol.style.width = "48px";
    colGroup.appendChild(rowHdrCol);

    const syncTableWidth = () => {
      let totalW = 48;
      for (let i = 0; i < sh.cols; i++) totalW += (sh.colWidths?.[i] || 98);
      $("sheetTable").style.width = `${totalW}px`;
      track.style.width = `${totalW + 24}px`;
    };

    for (let c = 0; c < sh.cols; c++) {
      const w = sh.colWidths?.[c] || 98;
      const colEl = document.createElement("col");
      colEl.style.width = `${w}px`;
      colGroup.appendChild(colEl);

      const th = document.createElement("div");
      th.className = "col-hdr-cell";
      th.dataset.col = String(c);
      th.style.width = `${w}px`;
      th.textContent = E.idxToCol(c);
      if (c >= s.c1 && c <= s.c2) th.classList.add("col-active");
      th.addEventListener("click", (ev) => {
        if (ev.target.classList.contains("col-resizer")) return;
        state.sel = { r1: 0, c1: c, r2: sh.rows - 1, c2: c };
        updateSelectionClasses();
      });

      const resizer = document.createElement("div");
      resizer.className = "col-resizer";
      resizer.addEventListener("mousedown", (ev) => {
        ev.stopPropagation();
        const startX = ev.clientX;
        const startW = sh.colWidths?.[c] || 98;
        const onMove = (mEv) => {
          sh.colWidths = sh.colWidths || {};
          sh.colWidths[c] = Math.max(48, startW + (mEv.clientX - startX));
          th.style.width = `${sh.colWidths[c]}px`;
          colEl.style.width = `${sh.colWidths[c]}px`;
          const fTd = body.querySelector(`tr:first-child td[data-c="${c}"]`);
          if (fTd) { fTd.style.width = `${sh.colWidths[c]}px`; fTd.style.minWidth = `${sh.colWidths[c]}px`; fTd.style.maxWidth = `${sh.colWidths[c]}px`; }
          syncTableWidth();
        };
        const onUp = () => {
          document.removeEventListener("mousemove", onMove);
          document.removeEventListener("mouseup", onUp);
        };
        document.addEventListener("mousemove", onMove);
        document.addEventListener("mouseup", onUp);
      });
      resizer.addEventListener("dblclick", (ev) => {
        ev.stopPropagation();
        let maxLen = 4;
        for (let r = 0; r < sh.rows; r++) {
          const txt = formatDisplayValue(sh.cells?.[refAt(r, c)]);
          if (txt.length > maxLen) maxLen = txt.length;
        }
        sh.colWidths = sh.colWidths || {};
        sh.colWidths[c] = Math.min(340, Math.max(76, maxLen * 8 + 24));
        th.style.width = `${sh.colWidths[c]}px`;
        colEl.style.width = `${sh.colWidths[c]}px`;
        const fTd = body.querySelector(`tr:first-child td[data-c="${c}"]`);
        if (fTd) { fTd.style.width = `${sh.colWidths[c]}px`; fTd.style.minWidth = `${sh.colWidths[c]}px`; fTd.style.maxWidth = `${sh.colWidths[c]}px`; }
        syncTableWidth();
      });
      th.appendChild(resizer);
      track.appendChild(th);
    }
    syncTableWidth();

    const skipCells = new Set();
    const mergeOrigins = new Map();
    (sh.merges || []).forEach((m) => {
      mergeOrigins.set(`${m.r1}:${m.c1}`, { colspan: m.c2 - m.c1 + 1, rowspan: m.r2 - m.r1 + 1 });
      for (let mr = m.r1; mr <= m.r2; mr++) {
        for (let mc = m.c1; mc <= m.c2; mc++) {
          if (mr !== m.r1 || mc !== m.c1) skipCells.add(`${mr}:${mc}`);
        }
      }
    });

    const rowHeightPx = parseInt(getComputedStyle(document.documentElement).getPropertyValue("--row-h"), 10) || 26;
    const freezeRows = sh.freezeRow || 0;
    const freezeCols = sh.freezeCol || 0;
    const colLeftOffsets = [];
    let accLeft = 48;
    for (let c = 0; c < sh.cols; c++) {
      colLeftOffsets.push(accLeft);
      accLeft += sh.colWidths?.[c] || 98;
    }

    const bodyFrag = document.createDocumentFragment();
    for (let r = 0; r < sh.rows; r++) {
      if (sh.filterQuery && r > 0) {
        const fv = String(sh.cells?.[refAt(r, sh.filterCol || 0)]?.val ?? "").toLowerCase();
        if (!fv.includes(sh.filterQuery.toLowerCase())) continue;
      }
      const tr = document.createElement("tr");
      const isFrozenR = r < freezeRows;
      if (isFrozenR) {
        tr.classList.add("freeze-row");
        if (r === freezeRows - 1) tr.classList.add("freeze-row-last");
      }

      const rh = document.createElement("th");
      rh.className = "row-hdr";
      rh.dataset.row = String(r);
      rh.textContent = String(r + 1);
      if (r === 0) { rh.style.width = "48px"; rh.style.minWidth = "48px"; rh.style.maxWidth = "48px"; }
      if (isFrozenR) rh.style.top = `${r * rowHeightPx}px`;
      if (r >= s.r1 && r <= s.r2) rh.classList.add("row-active");
      tr.appendChild(rh);

      for (let c = 0; c < sh.cols; c++) {
        if (skipCells.has(`${r}:${c}`)) continue;
        const td = document.createElement("td");
        td.className = "cell-td";
        if (r === 0) {
          const cw = sh.colWidths?.[c] || 98;
          td.style.width = `${cw}px`;
          td.style.minWidth = `${cw}px`;
          td.style.maxWidth = `${cw}px`;
        }
        if (isFrozenR) td.style.top = `${r * rowHeightPx}px`;
        if (c < freezeCols) {
          td.classList.add("freeze-col");
          if (c === freezeCols - 1) td.classList.add("freeze-col-last");
          td.style.left = `${colLeftOffsets[c]}px`;
        }
        const mSpan = mergeOrigins.get(`${r}:${c}`);
        if (mSpan) {
          if (mSpan.colspan > 1) td.colSpan = mSpan.colspan;
          if (mSpan.rowspan > 1) td.rowSpan = mSpan.rowspan;
        }
        td.dataset.r = String(r);
        td.dataset.c = String(c);

        const ref = refAt(r, c);
        const cellObj = (sh.cells || {})[ref];
        const st = cellObj?.style || {};

        if (st.fontFamily) td.style.fontFamily = st.fontFamily;
        if (st.fontSize) td.style.fontSize = `${st.fontSize}px`;
        if (st.bold) td.style.fontWeight = "700";
        if (st.italic) td.style.fontStyle = "italic";
        const decos = [];
        if (st.underline) decos.push("underline");
        if (st.strike) decos.push("line-through");
        if (decos.length) td.style.textDecoration = decos.join(" ");
        if (st.wrap) td.classList.add("wrap-text");
        if (st.border && st.border !== "none") td.classList.add(`border-${st.border}`);
        if (st.fg) td.style.color = st.fg;
        const cfBg = evalCondBg(sh, ref, cellObj);
        if (cfBg) td.style.backgroundColor = cfBg;
        else if (st.bg) td.style.backgroundColor = st.bg;

        const val = cellObj?.val;
        if (st.align) td.style.textAlign = st.align;
        else if (typeof val === "number" && !state.showFormulas) td.style.textAlign = "right";

        if (E.isErr(val) && !state.showFormulas) td.classList.add("error-cell");
        if (r >= s.r1 && r <= s.r2 && c >= s.c1 && c <= s.c2) td.classList.add("selected");
        const isActive = r === state.sel.r1 && c === state.sel.c1;
        if (isActive) td.classList.add("active-cell");

        if (state.editing && state.editing.r === r && state.editing.c === c) {
          const inp = document.createElement("input");
          inp.className = "cell-editor mono";
          inp.value = cellObj?.raw || "";
          inp.addEventListener("input", () => {
            $("formulaInput").value = inp.value;
            highlightFormulaRefs(inp.value);
          });
          inp.addEventListener("blur", () => {
            if (!state.formulaPickMode) {
              highlightFormulaRefs("");
              commitInlineEdit(r, c, inp.value);
            }
          });
          inp.addEventListener("keydown", (kev) => {
            if (kev.key === "Enter") {
              kev.preventDefault();
              commitInlineEdit(r, c, inp.value);
              moveSelection(1, 0);
            } else if (kev.key === "Tab") {
              kev.preventDefault();
              commitInlineEdit(r, c, inp.value);
              moveSelection(0, kev.shiftKey ? -1 : 1);
            } else if (kev.key === "Escape") {
              state.editing = null;
              renderGrid();
            }
          });
          td.appendChild(inp);
          setTimeout(() => { inp.focus(); highlightFormulaRefs(inp.value); }, 0);
        } else {
          td.textContent = formatDisplayValue(cellObj);
          if (cellObj?.comment) {
            td.title = cellObj.comment;
            const dot = document.createElement("div");
            dot.className = "cell-comment-dot";
            td.appendChild(dot);
          }
          const vList = (sh.validations || {})[ref];
          if (Array.isArray(vList) && isActive) {
            const drop = document.createElement("select");
            drop.className = "cell-select-btn";
            const blank = document.createElement("option");
            blank.value = "";
            blank.textContent = "▼";
            drop.appendChild(blank);
            vList.forEach((optVal) => {
              const o = document.createElement("option");
              o.value = optVal;
              o.textContent = optVal;
              drop.appendChild(o);
            });
            drop.addEventListener("change", () => {
              if (drop.value) {
                setCellRaw(r, c, drop.value);
                recalcAndRender();
              }
            });
            td.appendChild(drop);
          }

          if (r === s.r2 && c === s.c2) {
            const fh = document.createElement("div");
            fh.className = "fill-handle";
            td.appendChild(fh);
          }
        }
        tr.appendChild(td);
      }
      bodyFrag.appendChild(tr);
    }
    body.appendChild(bodyFrag);
  }

  function setCellRaw(r, c, rawVal, stylePatch = null) {
    const sh = curSheet();
    if (sh.protected) {
      toast("Hoja protegida · Desprotégela en Revisar");
      return;
    }
    const ref = refAt(r, c);
    sh.cells = sh.cells || {};
    const cur = sh.cells[ref] || { raw: "" };
    cur.raw = String(rawVal ?? "");
    if (stylePatch) cur.style = { ...(cur.style || {}), ...stylePatch };
    if (cur.raw === "" && (!cur.style || !Object.keys(cur.style).length)) {
      delete sh.cells[ref];
    } else {
      sh.cells[ref] = cur;
    }
  }

  function commitInlineEdit(r, c, val) {
    const sh = curSheet();
    const old = sh.cells?.[refAt(r, c)]?.raw || "";
    state.editing = null;
    if (old !== val) {
      pushUndo();
      setCellRaw(r, c, val);
    }
    recalcAndRender();
  }

  function applyFillDrag() {
    const s = normSel();
    const sh = curSheet();
    pushUndo();
    const srcCell = sh.cells?.[refAt(s.r1, s.c1)];
    const srcRaw = srcCell?.raw || "";
    const srcNum = Number(srcRaw);
    const isNum = srcRaw !== "" && !Number.isNaN(srcNum);

    let step = 0;
    for (let r = s.r1; r <= s.r2; r++) {
      for (let c = s.c1; c <= s.c2; c++) {
        if (r === s.r1 && c === s.c1) continue;
        if (srcRaw.startsWith("=")) {
          setCellRaw(r, c, E.shiftFormulaRefs(srcRaw, c - s.c1, r - s.r1), srcCell?.style);
        } else if (isNum) {
          step++;
          setCellRaw(r, c, String(srcNum + step), srcCell?.style);
        } else {
          setCellRaw(r, c, srcRaw, srcCell?.style);
        }
      }
    }
    recalcAndRender();
  }

  function moveSelection(dr, dc) {
    const sh = curSheet();
    const r = Math.max(0, Math.min(sh.rows - 1, state.sel.r1 + dr));
    const c = Math.max(0, Math.min(sh.cols - 1, state.sel.c1 + dc));
    state.sel = { r1: r, c1: c, r2: r, c2: c };
    updateSelectionClasses();
  }

  function updateSelectionUI() {
    $("nameBox").value = selRangeText();
    const sh = curSheet();
    const activeCell = sh.cells?.[refAt(state.sel.r1, state.sel.c1)];
    if (document.activeElement !== $("formulaInput")) {
      $("formulaInput").value = activeCell?.raw || "";
    }

    $("btnBold").classList.toggle("active", Boolean(activeCell?.style?.bold));
    $("btnItalic").classList.toggle("active", Boolean(activeCell?.style?.italic));
    $("btnUnderline").classList.toggle("active", Boolean(activeCell?.style?.underline));
    $("btnStrike").classList.toggle("active", Boolean(activeCell?.style?.strike));
    $("btnWrapText").classList.toggle("active", Boolean(activeCell?.style?.wrap));
    $("btnFreezeRow").classList.toggle("active", Boolean(sh.freezeRow));
    $("btnFreezeCol").classList.toggle("active", Boolean(sh.freezeCol));
    $("selNumFormat").value = activeCell?.style?.numFmt || "general";
    if (activeCell?.style?.fontFamily) $("selFontFamily").value = activeCell.style.fontFamily;
    if (activeCell?.style?.fontSize) $("selFontSize").value = String(activeCell.style.fontSize);

    const s = normSel();
    const nums = [];
    let countNonEmpty = 0;
    for (let r = s.r1; r <= s.r2; r++) {
      for (let c = s.c1; c <= s.c2; c++) {
        const cell = sh.cells?.[refAt(r, c)];
        const v = cell?.val;
        if (v !== undefined && v !== "") {
          countNonEmpty++;
          if (typeof v === "number") nums.push(v);
        }
      }
    }
    if (nums.length > 0) {
      const sum = nums.reduce((a, b) => a + b, 0);
      const avg = sum / nums.length;
      $("aggStats").textContent = `Conteo: ${countNonEmpty}  |  Suma: ${sum.toLocaleString("es-CO")}  |  Promedio: ${avg.toLocaleString("es-CO", { maximumFractionDigits: 2 })}  |  Mín: ${Math.min(...nums)}  |  Máx: ${Math.max(...nums)}`;
    } else {
      $("aggStats").textContent = countNonEmpty ? `Conteo: ${countNonEmpty}` : "Listo";
    }
  }

  function renderSheetTabs() {
    const wrap = $("sheetTabs");
    wrap.replaceChildren();
    state.wb.sheets.forEach((sh, idx) => {
      const btn = document.createElement("button");
      btn.className = `sheet-tab${idx === state.activeSheet ? " active" : ""}`;
      btn.type = "button";
      btn.textContent = sh.name;
      btn.addEventListener("click", () => {
        state.activeSheet = idx;
        state.sel = { r1: 0, c1: 0, r2: 0, c2: 0 };
        recalcAndRender();
      });
      btn.addEventListener("dblclick", () => {
        const next = prompt("Nuevo nombre de hoja:", sh.name);
        if (next && next.trim()) {
          pushUndo();
          sh.name = next.trim().slice(0, 31);
          recalcAndRender();
        }
      });
      wrap.appendChild(btn);
    });
  }

  // ======================== EMBEDDED FLOATING CHARTS & PIVOT ========================

  function addEmbeddedChart(type) {
    const sh = curSheet();
    sh.charts = sh.charts || [];
    const rng = selRangeText().includes(":") ? selRangeText() : "A1:D5";
    const offset = (sh.charts.length % 4) * 28;
    const chartObj = {
      id: `chart-${Date.now()}`,
      type,
      range: rng,
      title: `Gráfico (${rng})`,
      x: 70 + offset,
      y: 220 + offset,
      w: 480,
      h: 260,
    };
    pushUndo();
    sh.charts.push(chartObj);
    state.activeChart = chartObj.id;
    renderEmbeddedCharts();
    toast("Gráfico añadido al libro (arrástralo o redimensiónalo)");
  }

  function renderEmbeddedCharts() {
    const layer = $("chartsLayer");
    if (!layer) return;
    layer.replaceChildren();
    const sh = curSheet();
    const charts = sh.charts || [];

    charts.forEach((ch) => {
      const box = document.createElement("div");
      const cStyle = ch.cardStyle || "solid";
      box.className = `chart-float chart-${cStyle}${state.activeChart === ch.id ? " selected" : ""}`;
      box.dataset.chartId = ch.id;
      box.style.left = `${ch.x}px`;
      box.style.top = `${ch.y}px`;
      box.style.width = `${ch.w}px`;
      box.style.height = `${ch.h}px`;
      box.style.zIndex = String(ch.z || 4);
      if (ch.bgColor) box.style.background = ch.bgColor;
      if (ch.borderW) box.style.border = `${ch.borderW}px solid var(--accent-bright)`;
      box.addEventListener("mousedown", (ev) => {
        if (state.activeChart !== ch.id) selectChart(ch.id);
        if (ev.target.closest("input,select,button,.rh")) return;
        ev.preventDefault();
        const sx = ev.clientX, sy = ev.clientY;
        const ox = ch.x, oy = ch.y;
        const onMove = (m) => {
          ch.x = Math.max(48, ox + (m.clientX - sx));
          ch.y = Math.max(26, oy + (m.clientY - sy));
          box.style.left = `${ch.x}px`;
          box.style.top = `${ch.y}px`;
        };
        const onUp = () => {
          document.removeEventListener("mousemove", onMove);
          document.removeEventListener("mouseup", onUp);
        };
        document.addEventListener("mousemove", onMove);
        document.addEventListener("mouseup", onUp);
      });

      const head = document.createElement("div");
      head.className = "chart-float-head";

      const titleIn = document.createElement("input");
      titleIn.className = "chart-title-input";
      titleIn.value = ch.title || `Gráfico (${ch.range})`;
      titleIn.addEventListener("mousedown", (e) => e.stopPropagation());
      titleIn.addEventListener("change", () => { ch.title = titleIn.value; });

      const acts = document.createElement("div");
      acts.className = "chart-float-actions";

      const typeSel = document.createElement("select");
      typeSel.className = "rib-select";
      [["bar", "Barras"], ["hbar", "Horiz."], ["stacked", "Apiladas"], ["line", "Líneas"], ["area", "Área"], ["pie", "Anillo"], ["fullpie", "Pastel"], ["radar", "Radar"], ["scatter", "Puntos"]].forEach(([val, lbl]) => {
        const o = document.createElement("option");
        o.value = val;
        o.textContent = lbl;
        if (ch.type === val) o.selected = true;
        typeSel.appendChild(o);
      });
      typeSel.addEventListener("mousedown", (e) => e.stopPropagation());
      typeSel.addEventListener("change", () => {
        ch.type = typeSel.value;
        drawChartIntoCanvas(ch, canvas);
      });

      const pngBtn = document.createElement("button");
      pngBtn.className = "rib-sm";
      pngBtn.type = "button";
      pngBtn.textContent = "PNG";
      pngBtn.title = "Descargar imagen del gráfico";
      pngBtn.addEventListener("mousedown", (e) => e.stopPropagation());
      pngBtn.addEventListener("click", () => {
        const a = document.createElement("a");
        a.href = canvas.toDataURL("image/png");
        a.download = `${(ch.title || "grafico").replace(/[^a-zA-Z0-9_-]/g, "_")}.png`;
        a.click();
      });

      const delBtn = document.createElement("button");
      delBtn.className = "rib-sm";
      delBtn.type = "button";
      delBtn.textContent = "×";
      delBtn.title = "Eliminar gráfico";
      delBtn.addEventListener("mousedown", (e) => e.stopPropagation());
      delBtn.addEventListener("click", () => {
        pushUndo();
        sh.charts = sh.charts.filter((item) => item.id !== ch.id);
        renderEmbeddedCharts();
      });

      acts.append(typeSel, pngBtn, delBtn);
      head.append(titleIn, acts);

      const body = document.createElement("div");
      body.className = "chart-float-body";
      const canvas = document.createElement("canvas");
      body.appendChild(canvas);

      const attach8WayResize = (targetBox, item, minW, minH, onResize) => {
        ["nw", "n", "ne", "e", "se", "s", "sw", "w"].forEach((dir) => {
          const rh = document.createElement("div");
          rh.className = `rh rh-${dir}`;
          rh.addEventListener("mousedown", (ev) => {
            ev.stopPropagation();
            ev.preventDefault();
            const sx = ev.clientX, sy = ev.clientY;
            const ox = item.x, oy = item.y, ow = item.w, oh = item.h;
            const onMove = (m) => {
              const dx = m.clientX - sx, dy = m.clientY - sy;
              let nx = ox, ny = oy, nw = ow, nh = oh;
              if (dir.includes("e")) nw = Math.max(minW, ow + dx);
              if (dir.includes("s")) nh = Math.max(minH, oh + dy);
              if (dir.includes("w")) {
                nw = Math.max(minW, ow - dx);
                nx = ox + (ow - nw);
              }
              if (dir.includes("n")) {
                nh = Math.max(minH, oh - dy);
                ny = oy + (oh - nh);
              }
              item.x = Math.max(0, nx);
              item.y = Math.max(0, ny);
              item.w = nw;
              item.h = nh;
              targetBox.style.left = `${item.x}px`;
              targetBox.style.top = `${item.y}px`;
              targetBox.style.width = `${item.w}px`;
              targetBox.style.height = `${item.h}px`;
              if (onResize) onResize();
            };
            const onUp = () => {
              document.removeEventListener("mousemove", onMove);
              document.removeEventListener("mouseup", onUp);
            };
            document.addEventListener("mousemove", onMove);
            document.addEventListener("mouseup", onUp);
          });
          targetBox.appendChild(rh);
        });
      };

      box.append(head, body);
      attach8WayResize(box, ch, 260, 180, () => drawChartIntoCanvas(ch, canvas));
      layer.appendChild(box);
      drawChartIntoCanvas(ch, canvas);
    });

    (sh.images || []).forEach((imgObj) => {
      const box = document.createElement("div");
      box.className = "img-float";
      if (state.activeImage === imgObj.id) box.classList.add("active-chart");
      if (state.cropMode && state.activeImage === imgObj.id) box.classList.add("crop-mode");
      box.style.left = `${imgObj.x}px`;
      box.style.top = `${imgObj.y}px`;
      box.style.width = `${imgObj.w}px`;
      box.style.height = `${imgObj.h}px`;
      box.style.zIndex = imgObj.wrap === "behind" ? "0" : String(imgObj.z || 2);
      box.style.opacity = String(imgObj.opacity ?? 1);
      if (imgObj.bgColor) box.style.background = imgObj.bgColor;
      if (imgObj.locked) box.style.cursor = "default";

      // Frame presets (12 total)
      const fr = imgObj.frame || "none";
      if (fr === "white") { box.style.padding = "6px"; box.style.background = imgObj.bgColor || "#ffffff"; }
      else if (fr === "polaroid") { box.style.padding = "8px 8px 28px"; box.style.background = imgObj.bgColor || "#ffffff"; }
      else if (fr === "dark") { box.style.padding = "6px"; box.style.background = imgObj.bgColor || "#18181b"; box.style.border = "1px solid rgba(255,255,255,0.24)"; }
      else if (fr === "accent") { box.style.padding = "5px"; box.style.background = imgObj.bgColor || "var(--accent)"; }
      else if (fr === "double") { box.style.padding = "4px"; box.style.border = `3px double ${imgObj.borderColor || "#ffffff"}`; }
      else if (fr === "bevel") { box.style.padding = "5px"; box.style.borderTop = "2px solid rgba(255,255,255,0.45)"; box.style.borderLeft = "2px solid rgba(255,255,255,0.35)"; box.style.borderRight = "2px solid rgba(0,0,0,0.6)"; box.style.borderBottom = "2px solid rgba(0,0,0,0.7)"; }
      else if (fr === "card") { box.style.padding = "10px"; box.style.borderRadius = "14px"; box.style.background = imgObj.bgColor || "var(--surface-2)"; box.style.border = "1px solid var(--border-strong)"; }
      else if (fr === "neon") { box.style.padding = "4px"; box.style.border = "2px solid #22d3ee"; box.style.boxShadow = "0 0 18px rgba(34,211,238,0.65)"; }
      else if (fr === "minimal") { box.style.padding = "3px"; box.style.border = "1px solid rgba(255,255,255,0.3)"; }
      else if (fr === "vintagecream") { box.style.padding = "8px"; box.style.background = "#fef3c7"; box.style.border = "1px solid #d97706"; }
      else if (fr === "insetframe") { box.style.padding = "8px"; box.style.background = "#0f172a"; box.style.outline = "2px inset #64748b"; }

      // Effects (9 total)
      const eff = imgObj.effect || "none";
      if (eff === "shadow-sm") box.style.boxShadow = "0 6px 18px rgba(0,0,0,0.42)";
      else if (eff === "shadow-lg" || fr === "polaroid") box.style.boxShadow = "0 18px 42px rgba(0,0,0,0.68)";
      else if (eff === "glow") box.style.boxShadow = "0 0 22px var(--accent-bright)";
      else if (eff === "halowhite") box.style.boxShadow = "0 0 22px rgba(255,255,255,0.42)";
      else if (eff === "reflect") box.style.webkitBoxReflect = "below 4px linear-gradient(transparent, rgba(0,0,0,0.35))";
      else if (eff === "float3d") box.style.boxShadow = "8px 12px 24px rgba(0,0,0,0.58), -2px -2px 8px rgba(255,255,255,0.08)";
      else if (eff === "vignette") box.style.boxShadow = "inset 0 0 36px rgba(0,0,0,0.75)";
      else if (eff === "softblur") box.style.boxShadow = "0 0 14px 4px rgba(15,23,42,0.75)";

      const delBtn = document.createElement("button");
      delBtn.className = "img-del-btn";
      delBtn.type = "button";
      delBtn.title = "Eliminar imagen";
      delBtn.textContent = "×";
      delBtn.addEventListener("click", (ev) => {
        ev.stopPropagation();
        sh.images = (sh.images || []).filter((x) => x.id !== imgObj.id);
        if (state.activeImage === imgObj.id) selectImage(null);
        renderEmbeddedCharts();
      });

      const imgEl = document.createElement("img");
      imgEl.src = imgObj.src;
      imgEl.alt = imgObj.caption || imgObj.name || "Imagen";

      // Border width, style & color
      const bw = Number(imgObj.borderW || 0);
      if (bw > 0) imgEl.style.border = `${bw}px ${imgObj.borderStyle || "solid"} ${imgObj.borderColor || "#ffffff"}`;

      // Crop + Shape clip-path
      const cT = imgObj.cropT || 0, cR = imgObj.cropR || 0, cB = imgObj.cropB || 0, cL = imgObj.cropL || 0;
      const shape = imgObj.shape || "rect";
      const shapeClips = {
        round: `inset(${cT}% ${cR}% ${cB}% ${cL}% round 18px)`,
        pill: `inset(${cT}% ${cR}% ${cB}% ${cL}% round 999px)`,
        circle: "ellipse(48% 48% at 50% 50%)",
        diamond: "polygon(50% 0%, 100% 50%, 50% 100%, 0% 50%)",
        hex: "polygon(25% 0%, 75% 0%, 100% 50%, 75% 100%, 25% 100%, 0% 50%)",
        oct: "polygon(30% 0%, 70% 0%, 100% 30%, 100% 70%, 70% 100%, 30% 100%, 0% 70%, 0% 30%)",
        star: "polygon(50% 0%, 61% 35%, 98% 35%, 68% 57%, 79% 91%, 50% 70%, 21% 91%, 32% 57%, 2% 35%, 39% 35%)",
        triangle: "polygon(50% 0%, 0% 100%, 100% 100%)",
        arrow: "polygon(0% 25%, 65% 25%, 65% 0%, 100% 50%, 65% 100%, 65% 75%, 0% 75%)",
        parallelogram: "polygon(16% 0%, 100% 0%, 84% 100%, 0% 100%)",
      };
      if (shape !== "rect") imgEl.style.clipPath = shapeClips[shape];
      else if (cT || cR || cB || cL) imgEl.style.clipPath = `inset(${cT}% ${cR}% ${cB}% ${cL}%)`;

      // Filters & Adjustments (12 filters)
      const fMap = {
        none: "",
        gray: "grayscale(100%) ",
        sepia: "sepia(85%) ",
        vivid: "saturate(165%) contrast(112%) ",
        vintage: "sepia(45%) contrast(95%) brightness(105%) ",
        cool: "hue-rotate(190deg) saturate(120%) ",
        dramatic: "grayscale(100%) contrast(155%) ",
        invert: "invert(100%) ",
        cinema: "contrast(122%) saturate(85%) sepia(15%) ",
        pastel: "saturate(70%) brightness(115%) contrast(90%) ",
        warmgold: "sepia(35%) saturate(145%) brightness(106%) ",
        cyber: "hue-rotate(155deg) saturate(160%) contrast(120%) ",
      };
      const baseF = fMap[imgObj.filter || "none"] || "";
      const br = imgObj.bright ?? 100, co = imgObj.contrast ?? 100, sa = imgObj.sat ?? 100, hu = imgObj.hue ?? 0, bl = imgObj.blur ?? 0;
      imgEl.style.filter = `${baseF}brightness(${br}%) contrast(${co}%) saturate(${sa}%) hue-rotate(${hu}deg) blur(${bl}px)`.trim();
      if (imgObj.blend) imgEl.style.mixBlendMode = "multiply";
      const sx = imgObj.flipH ? -1 : 1, sy = imgObj.flipV ? -1 : 1, rot = imgObj.rot || 0;
      imgEl.style.transform = `rotate(${rot}deg) scale(${sx}, ${sy})`;

      box.addEventListener("mousedown", (ev) => {
        if (ev.target.tagName === "BUTTON" || ev.target.classList.contains("rh")) return;
        ev.preventDefault();
        // Direct Eyedropper Mode: sample exact pixel from un-dimmed image!
        if (state.eyedropActive) {
          const rect = imgEl.getBoundingClientRect();
          const nxRatio = Math.max(0, Math.min(0.999, (ev.clientX - rect.left) / Math.max(1, rect.width)));
          const nyRatio = Math.max(0, Math.min(0.999, (ev.clientY - rect.top) / Math.max(1, rect.height)));
          if (!imgObj.origSrc) imgObj.origSrc = imgObj.src;
          const probe = new Image();
          probe.onload = () => {
            const cv = document.createElement("canvas");
            cv.width = probe.naturalWidth;
            cv.height = probe.naturalHeight;
            const c = cv.getContext("2d");
            c.drawImage(probe, 0, 0);
            const px = c.getImageData(Math.floor(nxRatio * cv.width), Math.floor(nyRatio * cv.height), 1, 1).data;
            const hex = `#${[px[0], px[1], px[2]].map((v) => v.toString(16).padStart(2, "0")).join("")}`;
            $("inpRemoveBgColor").value = hex;
            state.eyedropActive = false;
            document.body.classList.remove("eyedrop-active");
            $("btnEyedropImg").classList.remove("active");
            $("btnRemoveBgApply").click();
          };
          probe.src = imgObj.origSrc;
          return;
        }
        selectImage(imgObj.id);
        document.querySelectorAll(".img-float").forEach((el) => el.classList.remove("active-chart"));
        box.classList.add("active-chart");
        if (imgObj.locked || (state.cropMode && state.activeImage === imgObj.id)) return;
        const sx0 = ev.clientX, sy0 = ev.clientY, ox = imgObj.x, oy = imgObj.y;
        const onMove = (m) => {
          imgObj.x = Math.max(0, ox + (m.clientX - sx0));
          imgObj.y = Math.max(0, oy + (m.clientY - sy0));
          box.style.left = `${imgObj.x}px`;
          box.style.top = `${imgObj.y}px`;
        };
        const onUp = () => {
          document.removeEventListener("mousemove", onMove);
          document.removeEventListener("mouseup", onUp);
        };
        document.addEventListener("mousemove", onMove);
        document.addEventListener("mouseup", onUp);
      });

      box.append(imgEl, delBtn);
      if (imgObj.caption) {
        const cap = document.createElement("div");
        cap.className = "img-caption";
        cap.textContent = imgObj.caption;
        box.appendChild(cap);
      }
      ["nw", "n", "ne", "e", "se", "s", "sw", "w"].forEach((dir) => {
        const rh = document.createElement("div");
        rh.className = `rh rh-${dir}`;
        rh.addEventListener("mousedown", (ev) => {
          ev.stopPropagation();
          ev.preventDefault();
          if (imgObj.locked || (state.cropMode && state.activeImage === imgObj.id)) return;
          const sx = ev.clientX, sy = ev.clientY;
          const ox = imgObj.x, oy = imgObj.y, ow = imgObj.w, oh = imgObj.h;
          const oCT = imgObj.cropT || 0, oCR = imgObj.cropR || 0, oCB = imgObj.cropB || 0, oCL = imgObj.cropL || 0;
          const onMove = (m) => {
            const dx = m.clientX - sx, dy = m.clientY - sy;
            if (state.cropMode && state.activeImage === imgObj.id) {
              if (dir.includes("n")) imgObj.cropT = Math.max(0, Math.min(45, Math.round(oCT + (dy / Math.max(40, oh)) * 100)));
              if (dir.includes("s")) imgObj.cropB = Math.max(0, Math.min(45, Math.round(oCB - (dy / Math.max(40, oh)) * 100)));
              if (dir.includes("w")) imgObj.cropL = Math.max(0, Math.min(45, Math.round(oCL + (dx / Math.max(40, ow)) * 100)));
              if (dir.includes("e")) imgObj.cropR = Math.max(0, Math.min(45, Math.round(oCR - (dx / Math.max(40, ow)) * 100)));
              const imgEl = box.querySelector("img");
              if (imgEl) imgEl.style.clipPath = `inset(${imgObj.cropT || 0}% ${imgObj.cropR || 0}% ${imgObj.cropB || 0}% ${imgObj.cropL || 0}%)`;
              const t = imgObj.cropT || 0, r = imgObj.cropR || 0, b = imgObj.cropB || 0, l = imgObj.cropL || 0;
              box.querySelectorAll(".rh").forEach((h) => {
                const cls = h.className;
                if (cls.includes("rh-nw")) { h.style.top = `${t}%`; h.style.left = `${l}%`; }
                else if (cls.includes("rh-ne")) { h.style.top = `${t}%`; h.style.right = `${r}%`; h.style.left = "auto"; }
                else if (cls.includes("rh-sw")) { h.style.bottom = `${b}%`; h.style.left = `${l}%`; h.style.top = "auto"; }
                else if (cls.includes("rh-se")) { h.style.bottom = `${b}%`; h.style.right = `${r}%`; h.style.top = "auto"; h.style.left = "auto"; }
                else if (cls.includes("rh-n")) { h.style.top = `${t}%`; }
                else if (cls.includes("rh-s")) { h.style.bottom = `${b}%`; h.style.top = "auto"; }
                else if (cls.includes("rh-w")) { h.style.left = `${l}%`; }
                else if (cls.includes("rh-e")) { h.style.right = `${r}%`; h.style.left = "auto"; }
              });
              $("rngCropT").value = t; $("lblCropT").textContent = `${t}%`;
              $("rngCropR").value = r; $("lblCropR").textContent = `${r}%`;
              $("rngCropB").value = b; $("lblCropB").textContent = `${b}%`;
              $("rngCropL").value = l; $("lblCropL").textContent = `${l}%`;
              return;
            }
            let nx = ox, ny = oy, nw = ow, nh = oh;
            if (dir.includes("e")) nw = Math.max(60, ow + dx);
            if (dir.includes("s")) nh = Math.max(60, oh + dy);
            if (dir.includes("w")) {
              nw = Math.max(60, ow - dx);
              nx = ox + (ow - nw);
            }
            if (dir.includes("n")) {
              nh = Math.max(60, oh - dy);
              ny = oy + (oh - nh);
            }
            imgObj.x = Math.max(0, nx);
            imgObj.y = Math.max(0, ny);
            imgObj.w = nw;
            imgObj.h = nh;
            box.style.left = `${imgObj.x}px`;
            box.style.top = `${imgObj.y}px`;
            box.style.width = `${imgObj.w}px`;
            box.style.height = `${imgObj.h}px`;
            if (state.activeImage === imgObj.id) {
              $("inpImgW").value = String(Math.round(nw));
              $("inpImgH").value = String(Math.round(nh));
            }
          };
          const onUp = () => {
            document.removeEventListener("mousemove", onMove);
            document.removeEventListener("mouseup", onUp);
          };
          document.addEventListener("mousemove", onMove);
          document.addEventListener("mouseup", onUp);
        });
        box.appendChild(rh);
      });
      layer.appendChild(box);
    });
  }

  const CHART_PALETTES = {
    aphelio: ["#21a366", "#3b82f6", "#f59e0b", "#ef4444", "#8b5cf6", "#06b6d4", "#ec4899"],
    corp: ["#1d4ed8", "#0284c7", "#0f766e", "#334155", "#6366f1", "#0ea5e9", "#475569"],
    sunset: ["#f97316", "#ef4444", "#ec4899", "#f59e0b", "#8b5cf6", "#fb7185", "#eab308"],
    neon: ["#06b6d4", "#22d3ee", "#a855f7", "#ec4899", "#10b981", "#facc15", "#f43f5e"],
    mono: ["#e2e8f0", "#cbd5e1", "#94a3b8", "#64748b", "#475569", "#334155", "#1e293b"],
    pastel: ["#86efac", "#93c5fd", "#fde68a", "#fca5a5", "#c4b5fd", "#a5f3fc", "#f9a8d4"],
    ocean: ["#0369a1", "#0284c7", "#0d9488", "#2dd4bf", "#38bdf8", "#818cf8", "#0f766e"],
    exec: ["#b45309", "#d97706", "#166534", "#1e40af", "#6b21a8", "#9f1239", "#374151"],
  };

  function drawChartIntoCanvas(ch, canvas) {
    const sh = curSheet();
    const [p1raw, p2raw] = String(ch.range || "A1:D5").split(":");
    const p1 = E.parseCellRef(p1raw), p2 = E.parseCellRef(p2raw || p1raw);
    if (!p1 || !p2) return;
    const s = {
      r1: Math.min(p1.row, p2.row), r2: Math.max(p1.row, p2.row),
      c1: Math.min(p1.col, p2.col), c2: Math.max(p1.col, p2.col),
    };

    const hasHeader = typeof sh.cells?.[refAt(s.r1, Math.min(s.c2, s.c1 + 1))]?.val === "string";
    const startRow = hasHeader && s.r2 > s.r1 ? s.r1 + 1 : s.r1;
    let labels = [];
    let seriesList = [];
    const colStart = s.c2 > s.c1 ? s.c1 + 1 : s.c1;

    for (let c = colStart; c <= s.c2; c++) {
      seriesList.push({
        name: hasHeader ? String(sh.cells?.[refAt(s.r1, c)]?.val ?? E.idxToCol(c)) : E.idxToCol(c),
        data: [],
      });
    }
    for (let r = startRow; r <= s.r2; r++) {
      labels.push(String(sh.cells?.[refAt(r, s.c1)]?.val ?? refAt(r, s.c1)));
      seriesList.forEach((ser, idx) => {
        const v = Number(sh.cells?.[refAt(r, colStart + idx)]?.val ?? 0);
        ser.data.push(Number.isNaN(v) ? 0 : v);
      });
    }

    if (ch.swapAxes && seriesList.length && labels.length) {
      const newLabels = seriesList.map((sr) => sr.name);
      const newSeries = labels.map((lbl, rIdx) => ({
        name: lbl,
        data: seriesList.map((sr) => sr.data[rIdx] ?? 0),
      }));
      labels = newLabels;
      seriesList = newSeries;
    }

    const dpr = window.devicePixelRatio || 1;
    const W = Math.max(240, ch.w - 14);
    const H = Math.max(150, ch.h - 44);
    canvas.width = Math.round(W * dpr);
    canvas.height = Math.round(H * dpr);
    const ctx = canvas.getContext("2d");
    ctx.scale(dpr, dpr);
    ctx.clearRect(0, 0, W, H);
    if (!labels.length || !seriesList.length) return;

    const colors = CHART_PALETTES[ch.palette || "aphelio"] || CHART_PALETTES.aphelio;
    const fgColor = getComputedStyle(document.documentElement).getPropertyValue("--fg").trim() || "#f3f3f3";
    const mutedColor = getComputedStyle(document.documentElement).getPropertyValue("--fg-muted").trim() || "#9ca3af";
    const type = ch.type || "bar";
    const showGrid = ch.showGrid !== false;
    const showLabels = Boolean(ch.dataLabels);
    const smooth = Boolean(ch.smooth);

    if (type === "pie" || type === "fullpie") {
      const vals = seriesList[0].data;
      const total = vals.reduce((a, b) => a + Math.max(0, b), 0) || 1;
      const cx = ch.showLegend !== false ? Math.min(W * 0.34, 130) : W / 2, cy = H / 2, rad = Math.min(cx - 12, H * 0.42);
      let start = -Math.PI / 2;
      vals.forEach((v, i) => {
        const ang = (Math.max(0, v) / total) * Math.PI * 2;
        ctx.beginPath();
        ctx.moveTo(cx, cy);
        ctx.arc(cx, cy, rad, start, start + ang);
        ctx.closePath();
        ctx.fillStyle = colors[i % colors.length];
        ctx.fill();
        if (ang > 0.25) {
          const mid = start + ang / 2;
          ctx.fillStyle = "#ffffff";
          ctx.font = "bold 10.5px sans-serif";
          ctx.textAlign = "center";
          const lblTxt = showLabels ? `${Math.round(v).toLocaleString("es-CO")}` : `${Math.round((v / total) * 100)}%`;
          ctx.fillText(lblTxt, cx + Math.cos(mid) * (rad * 0.68), cy + Math.sin(mid) * (rad * 0.68) + 4);
        }
        start += ang;
      });
      if (type === "pie") {
        ctx.beginPath();
        ctx.arc(cx, cy, rad * 0.42, 0, Math.PI * 2);
        ctx.fillStyle = ch.bgColor || getComputedStyle(document.documentElement).getPropertyValue("--surface-2").trim() || "#2d2d30";
        ctx.fill();
      }

      if (ch.showLegend !== false) {
        ctx.textAlign = "left";
        ctx.font = "11px sans-serif";
        const legX = cx + rad + 18;
        labels.slice(0, 7).forEach((l, i) => {
          const y = 26 + i * 20;
          ctx.fillStyle = colors[i % colors.length];
          ctx.fillRect(legX, y - 9, 9, 9);
          ctx.fillStyle = fgColor;
          ctx.fillText(`${l.slice(0, 14)} (${Math.round((vals[i] / total) * 100)}%)`, legX + 14, y);
        });
      }
      return;
    }

    if (type === "radar") {
      const cx = W / 2, cy = H / 2 + 8, rad = Math.min(W, H) * 0.34;
      const maxV = Math.max(...seriesList.flatMap((sr) => sr.data), 1);
      const n = Math.max(3, labels.length);
      if (showGrid) {
        for (let ring = 1; ring <= 4; ring++) {
          ctx.beginPath();
          for (let i = 0; i < n; i++) {
            const ang = -Math.PI / 2 + (i * Math.PI * 2) / n;
            const r = (rad * ring) / 4;
            const x = cx + Math.cos(ang) * r, y = cy + Math.sin(ang) * r;
            if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
          }
          ctx.closePath();
          ctx.strokeStyle = "rgba(148,163,184,0.22)";
          ctx.stroke();
        }
      }
      seriesList.forEach((sr, sIdx) => {
        const col = colors[sIdx % colors.length];
        ctx.beginPath();
        labels.forEach((_, i) => {
          const ang = -Math.PI / 2 + (i * Math.PI * 2) / n;
          const r = rad * ((sr.data[i] || 0) / maxV);
          const x = cx + Math.cos(ang) * r, y = cy + Math.sin(ang) * r;
          if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
        });
        ctx.closePath();
        ctx.strokeStyle = col;
        ctx.lineWidth = 2;
        ctx.stroke();
        ctx.fillStyle = `${col}35`;
        ctx.fill();
      });
      ctx.fillStyle = mutedColor;
      ctx.font = "10px sans-serif";
      ctx.textAlign = "center";
      labels.forEach((lbl, i) => {
        const ang = -Math.PI / 2 + (i * Math.PI * 2) / n;
        ctx.fillText(lbl.slice(0, 10), cx + Math.cos(ang) * (rad + 14), cy + Math.sin(ang) * (rad + 14) + 3);
      });
      return;
    }

    const allVals = seriesList.flatMap((sr) => sr.data);
    const stackedTotals = labels.map((_, i) => seriesList.reduce((acc, sr) => acc + Math.max(0, sr.data[i] || 0), 0));
    const maxV = type === "stacked" ? Math.max(...stackedTotals, 1) : Math.max(...allVals, 1);
    const padL = type === "hbar" ? 80 : (ch.yAxisTitle ? 62 : 52);
    const padB = ch.xAxisTitle ? 44 : 34;
    const padT = ch.showLegend !== false ? 26 : 12;
    const padR = 14;
    const pw = W - padL - padR, ph = H - padT - padB;

    if (ch.showLegend !== false) {
      ctx.font = "10.5px sans-serif";
      let lx = padL;
      seriesList.forEach((sr, i) => {
        ctx.fillStyle = colors[i % colors.length];
        ctx.fillRect(lx, 6, 9, 9);
        ctx.fillStyle = fgColor;
        ctx.fillText(sr.name, lx + 13, 14);
        lx += ctx.measureText(sr.name).width + 24;
      });
    }

    if (type === "hbar") {
      if (showGrid) {
        for (let t = 0; t <= 4; t++) {
          const x = padL + (pw * t) / 4;
          ctx.strokeStyle = "rgba(148,163,184,0.16)";
          ctx.beginPath(); ctx.moveTo(x, padT); ctx.lineTo(x, padT + ph); ctx.stroke();
          ctx.fillStyle = mutedColor; ctx.textAlign = "center";
          ctx.fillText(Math.round((maxV * t) / 4).toLocaleString("es-CO"), x, padT + ph + 14);
        }
      }
      const groupH = ph / labels.length;
      const bh = Math.max(4, (groupH * 0.72) / seriesList.length);
      labels.forEach((lbl, i) => {
        const gy = padT + i * groupH + groupH * 0.14;
        ctx.fillStyle = mutedColor; ctx.textAlign = "right"; ctx.font = "10.5px sans-serif";
        ctx.fillText(lbl.slice(0, 12), padL - 6, gy + (groupH * 0.36) + 3);
        seriesList.forEach((sr, sIdx) => {
          const bw = Math.max(2, (sr.data[i] / maxV) * pw);
          ctx.fillStyle = colors[sIdx % colors.length];
          ctx.fillRect(padL, gy + sIdx * bh, bw, bh - 2);
          if (showLabels) {
            ctx.fillStyle = fgColor; ctx.textAlign = "left"; ctx.font = "9.5px sans-serif";
            ctx.fillText(String(Math.round(sr.data[i])), padL + bw + 4, gy + sIdx * bh + bh * 0.7);
          }
        });
      });
      return;
    }

    if (showGrid) {
      for (let t = 0; t <= 4; t++) {
        const y = padT + (ph * t) / 4;
        ctx.strokeStyle = "rgba(148,163,184,0.16)";
        ctx.beginPath();
        ctx.moveTo(padL, y);
        ctx.lineTo(padL + pw, y);
        ctx.stroke();
        ctx.fillStyle = mutedColor;
        ctx.textAlign = "right";
        ctx.fillText(Math.round(maxV * (1 - t / 4)).toLocaleString("es-CO"), padL - 6, y + 4);
      }
    }

    if (type === "scatter") {
      seriesList.forEach((sr, sIdx) => {
        ctx.fillStyle = colors[sIdx % colors.length];
        sr.data.forEach((v, i) => {
          const x = padL + (labels.length === 1 ? pw / 2 : (i / (labels.length - 1)) * pw);
          const y = padT + ph - (v / maxV) * ph;
          ctx.beginPath();
          ctx.arc(x, y, 4.5, 0, Math.PI * 2);
          ctx.fill();
          if (showLabels) {
            ctx.fillStyle = fgColor; ctx.textAlign = "center"; ctx.font = "9.5px sans-serif";
            ctx.fillText(String(Math.round(v)), x, y - 7);
            ctx.fillStyle = colors[sIdx % colors.length];
          }
        });
      });
    } else if (type === "line" || type === "area") {
      seriesList.forEach((sr, sIdx) => {
        const col = colors[sIdx % colors.length];
        const pts = sr.data.map((v, i) => ({
          x: padL + (labels.length === 1 ? pw / 2 : (i / (labels.length - 1)) * pw),
          y: padT + ph - (v / maxV) * ph,
          v,
        }));
        ctx.beginPath();
        pts.forEach((pt, i) => {
          if (i === 0) ctx.moveTo(pt.x, pt.y);
          else if (smooth) {
            const prev = pts[i - 1];
            const mx = (prev.x + pt.x) / 2;
            ctx.bezierCurveTo(mx, prev.y, mx, pt.y, pt.x, pt.y);
          } else ctx.lineTo(pt.x, pt.y);
        });
        ctx.strokeStyle = col;
        ctx.lineWidth = 2.4;
        ctx.stroke();
        if (type === "area") {
          ctx.lineTo(padL + pw, padT + ph);
          ctx.lineTo(padL, padT + ph);
          ctx.closePath();
          ctx.fillStyle = `${col}30`;
          ctx.fill();
        }
        if (showLabels) {
          ctx.fillStyle = fgColor; ctx.textAlign = "center"; ctx.font = "9.5px sans-serif";
          pts.forEach((pt) => ctx.fillText(String(Math.round(pt.v)), pt.x, pt.y - 6));
        }
      });
    } else if (type === "stacked") {
      const groupW = pw / labels.length;
      const bw = Math.max(8, groupW * 0.56);
      labels.forEach((_, i) => {
        const gx = padL + i * groupW + (groupW - bw) / 2;
        let curY = padT + ph;
        seriesList.forEach((sr, sIdx) => {
          const bh = Math.max(1, (Math.max(0, sr.data[i]) / maxV) * ph);
          curY -= bh;
          ctx.fillStyle = colors[sIdx % colors.length];
          ctx.fillRect(gx, curY, bw, bh);
        });
        if (showLabels) {
          ctx.fillStyle = fgColor; ctx.textAlign = "center"; ctx.font = "9.5px sans-serif";
          ctx.fillText(String(Math.round(stackedTotals[i])), gx + bw / 2, curY - 4);
        }
      });
    } else {
      const groupW = pw / labels.length;
      const bw = Math.max(5, (groupW * 0.72) / seriesList.length);
      labels.forEach((_, i) => {
        const gx = padL + i * groupW + groupW * 0.14;
        seriesList.forEach((sr, sIdx) => {
          const bh = Math.max(2, (sr.data[i] / maxV) * ph);
          const bx = gx + sIdx * bw, by = padT + ph - bh;
          ctx.fillStyle = colors[sIdx % colors.length];
          if (smooth && ctx.roundRect) {
            ctx.beginPath(); ctx.roundRect(bx, by, bw - 2, bh, [4, 4, 0, 0]); ctx.fill();
          } else {
            ctx.fillRect(bx, by, bw - 2, bh);
          }
          if (showLabels) {
            ctx.fillStyle = fgColor; ctx.textAlign = "center"; ctx.font = "9px sans-serif";
            ctx.fillText(String(Math.round(sr.data[i])), bx + (bw - 2) / 2, by - 4);
          }
        });
      });
    }

    ctx.fillStyle = mutedColor;
    ctx.font = "10.5px sans-serif";
    ctx.textAlign = "center";
    labels.forEach((lbl, i) => {
      const x = (type === "bar" || type === "stacked") ? padL + (i + 0.5) * (pw / labels.length) : padL + (labels.length === 1 ? pw / 2 : (i / (labels.length - 1)) * pw);
      ctx.fillText(lbl.slice(0, 10), x, padT + ph + 15);
    });
    if (ch.xAxisTitle) {
      ctx.fillStyle = fgColor;
      ctx.font = "bold 10px sans-serif";
      ctx.fillText(ch.xAxisTitle, padL + pw / 2, H - 4);
    }
    if (ch.yAxisTitle) {
      ctx.save();
      ctx.translate(12, padT + ph / 2);
      ctx.rotate(-Math.PI / 2);
      ctx.fillStyle = fgColor;
      ctx.font = "bold 10px sans-serif";
      ctx.fillText(ch.yAxisTitle, 0, 0);
      ctx.restore();
    }
  }

  function buildPivotTable() {
    const sh = curSheet();
    const [p1raw, p2raw] = $("pivRange").value.trim().split(":");
    const p1 = E.parseCellRef(p1raw), p2 = E.parseCellRef(p2raw || p1raw);
    if (!p1 || !p2) { toast("Rango inválido"); return; }

    const c1 = Math.min(p1.col, p2.col), c2 = Math.max(p1.col, p2.col);
    const r1 = Math.min(p1.row, p2.row), r2 = Math.max(p1.row, p2.row);
    const headers = [];
    for (let c = c1; c <= c2; c++) headers.push(String(sh.cells?.[refAt(r1, c)]?.val ?? E.idxToCol(c)));

    const findCol = (q) => {
      const u = q.trim().toLowerCase();
      const byName = headers.findIndex((h) => h.toLowerCase() === u);
      if (byName !== -1) return c1 + byName;
      return E.colToIdx(q.trim());
    };

    const gCol = findCol($("pivRowCol").value || headers[0]);
    const vCol = findCol($("pivValCol").value || headers[headers.length - 1]);
    const agg = $("pivAgg").value;

    const groups = new Map();
    for (let r = r1 + 1; r <= r2; r++) {
      const gk = String(sh.cells?.[refAt(r, gCol)]?.val ?? "(Vacío)");
      const vv = Number(sh.cells?.[refAt(r, vCol)]?.val ?? 0);
      if (!groups.has(gk)) groups.set(gk, []);
      if (!Number.isNaN(vv)) groups.get(gk).push(vv);
    }

    pushUndo();
    const pCells = {
      A1: { raw: $("pivRowCol").value || "Grupo", style: { bold: true, bg: "#252526", fg: "#f3f3f3" } },
      B1: { raw: `${agg.toUpperCase()}(${$("pivValCol").value || "Valor"})`, style: { bold: true, bg: "#252526", fg: "#21a366" } },
    };
    let rowIdx = 2;
    groups.forEach((arr, k) => {
      let res = 0;
      if (agg === "sum") res = arr.reduce((a, b) => a + b, 0);
      else if (agg === "avg") res = arr.length ? arr.reduce((a, b) => a + b, 0) / arr.length : 0;
      else if (agg === "count") res = arr.length;
      else if (agg === "max") res = arr.length ? Math.max(...arr) : 0;
      else if (agg === "min") res = arr.length ? Math.min(...arr) : 0;
      pCells[`A${rowIdx}`] = { raw: k };
      pCells[`B${rowIdx}`] = { raw: String(Number(res.toFixed(4))) };
      rowIdx++;
    });

    state.wb.sheets.push({
      id: `sheet-${Date.now()}`,
      name: `Dinámica_${state.wb.sheets.length + 1}`,
      rows: Math.max(40, rowIdx + 10),
      cols: 16,
      cells: pCells,
      colWidths: { 0: 180, 1: 140 },
      freezeRow: 1,
      condFormats: [],
      validations: {},
    });
    state.activeSheet = state.wb.sheets.length - 1;
    $("pivotDialog").close();
    recalcAndRender();
    toast("Tabla dinámica generada");
  }

  // ======================== IMPORT / EXPORT / API ========================

  async function saveWorkbook() {
    state.wb.name = $("workbookNameInput").value.trim() || "Libro1";
    const res = await fetch("/api/workbooks/save", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ workbook: state.wb }),
    }).then((r) => r.json());
    if (res.ok) {
      $("saveStatus").textContent = "Guardado";
      toast(`Libro guardado: ${res.name}`);
    }
  }

  async function exportXlsx() {
    const resp = await fetch("/api/export/xlsx", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ workbook: state.wb, filename: $("workbookNameInput").value || "Libro" }),
    });
    const blob = await resp.blob();
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = `${$("workbookNameInput").value || "Libro"}.xlsx`;
    a.click();
    URL.revokeObjectURL(url);
  }

  function exportCsv() {
    const sh = curSheet();
    let maxR = 0, maxC = 0;
    Object.keys(sh.cells || {}).forEach((ref) => {
      const p = E.parseCellRef(ref);
      if (p) { maxR = Math.max(maxR, p.row); maxC = Math.max(maxC, p.col); }
    });
    const lines = [];
    for (let r = 0; r <= maxR; r++) {
      const cols = [];
      for (let c = 0; c <= maxC; c++) {
        const v = String(sh.cells?.[refAt(r, c)]?.val ?? "");
        cols.push(v.includes(",") || v.includes('"') ? `"${v.replace(/"/g, '""')}"` : v);
      }
      lines.push(cols.join(","));
    }
    const blob = new Blob([lines.join("\n")], { type: "text/csv;charset=utf-8" });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = `${sh.name}.csv`;
    a.click();
    URL.revokeObjectURL(url);
  }

  // ======================== EVENTS & INIT ========================

  function initDialogs() {
    const supportsClosedBy = "closedBy" in HTMLDialogElement.prototype;
    document.querySelectorAll("dialog.calc-dialog").forEach((dlg) => {
      if (!supportsClosedBy) {
        let downOut = false;
        dlg.addEventListener("pointerdown", (e) => {
          const r = dlg.getBoundingClientRect();
          downOut = e.clientX < r.left || e.clientX > r.right || e.clientY < r.top || e.clientY > r.bottom;
        });
        dlg.addEventListener("pointerup", (e) => {
          if (!downOut) return;
          const r = dlg.getBoundingClientRect();
          downOut = false;
          if (e.clientX < r.left || e.clientX > r.right || e.clientY < r.top || e.clientY > r.bottom) dlg.close();
        });
      }
    });
    document.querySelectorAll("[data-close]").forEach((b) => {
      b.addEventListener("click", () => $(b.dataset.close)?.close());
    });
  }

  function applyStyleToSelection(patch) {
    const s = normSel();
    pushUndo();
    for (let r = s.r1; r <= s.r2; r++) {
      for (let c = s.c1; c <= s.c2; c++) {
        const cur = curSheet().cells?.[refAt(r, c)]?.raw || "";
        setCellRaw(r, c, cur, patch);
      }
    }
    recalcAndRender();
  }

  function highlightFormulaRefs(expr) {
    document.querySelectorAll("#sheetBody td.fref-cell").forEach((td) => {
      td.classList.remove("fref-cell", "fref-0", "fref-1", "fref-2", "fref-3", "fref-4");
    });
    const tip = $("fnHintTip");
    const str = String(expr || "");
    if (!str.startsWith("=")) {
      tip.classList.add("hidden");
      return;
    }
    const fnMatch = /([A-Z.\u00C0-\u024F]+)\([^()]*$/i.exec(str);
    if (fnMatch) {
      const fnName = fnMatch[1].toUpperCase();
      const meta = E.AUTOCOMPLETE_LIST.find((f) => f.name === fnName);
      tip.replaceChildren();
      const b = document.createElement("strong");
      b.textContent = meta ? meta.sig : `${fnName}(...)`;
      const sp = document.createElement("span");
      sp.textContent = "· Haz clic o arrastra celdas en la hoja y pulsa Enter";
      tip.append(b, sp);
      tip.classList.remove("hidden");
    } else {
      tip.classList.add("hidden");
    }
    // Strip string literals so quoted text like "A1" isn't highlighted
    const clean = str.replace(/"(?:""|[^"])*"/g, " ");
    const re = /\$?([A-Za-z]+)\$?(\d+)(?::\$?([A-Za-z]+)\$?(\d+))?/g;
    let m;
    let idx = 0;
    while ((m = re.exec(clean)) !== null) {
      const p1 = E.parseCellRef(`${m[1]}${m[2]}`);
      const p2 = m[3] ? E.parseCellRef(`${m[3]}${m[4]}`) : p1;
      if (!p1 || !p2) continue;
      const r1 = Math.min(p1.row, p2.row), r2 = Math.max(p1.row, p2.row);
      const c1 = Math.min(p1.col, p2.col), c2 = Math.max(p1.col, p2.col);
      const cls = `fref-${idx % 5}`;
      for (let r = r1; r <= r2; r++) {
        for (let c = c1; c <= c2; c++) {
          const td = document.querySelector(`#sheetBody td.cell-td[data-r="${r}"][data-c="${c}"]`);
          if (td) td.classList.add("fref-cell", cls);
        }
      }
      idx++;
    }
  }

  function insertRefIntoFormulaInput(rangeStr, targetInput = $("formulaInput")) {
    const fInput = targetInput;
    const pos = fInput.selectionStart ?? fInput.value.length;
    const before = fInput.value.slice(0, pos);
    const after = fInput.value.slice(fInput.selectionEnd ?? pos);
    // Replace trailing ref if user drags over a range while picking
    const replacedBefore = before.replace(/([A-Z]+\d+(?::[A-Z]+\d+)?)$/, "");
    fInput.value = replacedBefore + rangeStr + after;
    const nextPos = replacedBefore.length + rangeStr.length;
    fInput.setSelectionRange(nextPos, nextPos);
    fInput.focus();
    if (fInput !== $("formulaInput")) $("formulaInput").value = fInput.value;
    highlightFormulaRefs(fInput.value);
  }

  function getActiveImageObj() {
    if (!state.activeImage) return null;
    return (curSheet().images || []).find((x) => x.id === state.activeImage) || null;
  }

  function getActiveChartObj() {
    return (curSheet().charts || []).find((x) => x.id === state.activeChart) || null;
  }

  function selectChart(chartId) {
    state.activeChart = chartId || null;
    const tab = $("tabChartDesign");
    document.querySelectorAll(".chart-float").forEach((el) => {
      el.classList.toggle("selected", Boolean(chartId && el.dataset.chartId === chartId));
    });
    if (!chartId) {
      tab.classList.add("hidden");
      if (tab.classList.contains("active")) {
        document.querySelector('.r-tab[data-rtab="home"]')?.click();
      }
      return;
    }
    selectImage(null);
    tab.classList.remove("hidden");
    tab.click();
    const ch = getActiveChartObj();
    if (!ch) return;
    $("selChartType").value = ch.type || "bar";
    $("inpChartTitle").value = ch.title || "";
    $("inpChartXAxis").value = ch.xAxisTitle || "";
    $("inpChartYAxis").value = ch.yAxisTitle || "";
    $("selChartStyle").value = ch.cardStyle || "solid";
    $("selChartBorder").value = String(ch.borderW || 0);
    $("inpChartBg").value = ch.bgColor || "#1e293b";
    $("chkChartLegend").checked = ch.showLegend !== false;
    $("chkChartDataLabels").checked = Boolean(ch.dataLabels);
    $("chkChartGrid").checked = ch.showGrid !== false;
    $("chkChartSmooth").checked = Boolean(ch.smooth);
    $("inpChartRange").value = ch.range || "A1:D5";
    $("inpChartW").value = String(Math.round(ch.w || 380));
    $("inpChartH").value = String(Math.round(ch.h || 240));
  }

  function selectImage(imgId) {
    state.activeImage = imgId || null;
    const tab = $("tabImgFormat");
    if (!imgId) {
      tab.classList.add("hidden");
      $("imgStudioBar").classList.add("hidden");
      state.eyedropActive = false;
      document.body.classList.remove("eyedrop-active");
      document.querySelectorAll(".img-float").forEach((el) => el.classList.remove("active-chart"));
      if (tab.classList.contains("active")) {
        document.querySelector('.r-tab[data-rtab="home"]')?.click();
      }
      return;
    }
    selectChart(null);
    tab.classList.remove("hidden");
    tab.click();
    const img = getActiveImageObj();
    if (!img) return;
    $("selImgOpacity").value = String(img.opacity ?? 1);
    $("btnImgBlend").classList.toggle("active", Boolean(img.blend));
    $("inpImgBorderColor").value = img.borderColor || "#ffffff";
    $("inpImgBgColor").value = img.bgColor || "#1e293b";
    $("inpImgW").value = String(Math.round(img.w || 280));
    $("inpImgH").value = String(Math.round(img.h || 200));
    $("selImgWrap").value = img.wrap || "front";
    $("btnImgLock").classList.toggle("active", Boolean(img.locked));
  }

  function bindEvents() {
    const tbody = $("sheetBody");
    const ctxMenu = $("cellContextMenu");

    document.addEventListener("click", (ev) => {
      if (!ev.target.closest("#cellContextMenu")) ctxMenu.classList.add("hidden");
    });

    tbody.addEventListener("contextmenu", (ev) => {
      const td = ev.target.closest("td.cell-td");
      if (!td) return;
      ev.preventDefault();
      const r = Number(td.dataset.r), c = Number(td.dataset.c);
      const s = normSel();
      if (r < s.r1 || r > s.r2 || c < s.c1 || c > s.c2) {
        state.sel = { r1: r, c1: c, r2: r, c2: c };
        updateSelectionClasses();
      }
      ctxMenu.style.left = `${Math.min(window.innerWidth - 190, ev.clientX)}px`;
      ctxMenu.style.top = `${Math.min(window.innerHeight - 250, ev.clientY)}px`;
      ctxMenu.classList.remove("hidden");
    });

    ctxMenu.addEventListener("click", (ev) => {
      const btn = ev.target.closest("button[data-ctx]");
      if (!btn) return;
      ctxMenu.classList.add("hidden");
      const act = btn.dataset.ctx;
      if (act === "edit") { state.editing = { r: state.sel.r1, c: state.sel.c1 }; renderGrid(); }
      else if (act === "copy") $("btnCopy").click();
      else if (act === "paste") $("btnPaste").click();
      else if (act === "clear") {
        const s = normSel();
        pushUndo();
        for (let r = s.r1; r <= s.r2; r++) for (let c = s.c1; c <= s.c2; c++) setCellRaw(r, c, "");
        recalcAndRender();
      }
      else if (act === "ins-row") $("btnAddRow").click();
      else if (act === "del-row") $("btnDelRow").click();
      else if (act === "sort-asc") $("btnSortAsc").click();
      else if (act === "sort-desc") $("btnSortDesc").click();
    });

    tbody.addEventListener("mousedown", (ev) => {
      if (ev.button === 2) return;
      if (ev.target.classList.contains("fill-handle")) {
        ev.stopPropagation();
        state.fillDrag = true;
        return;
      }
      const td = ev.target.closest("td.cell-td");
      if (!td) return;
      if (state.activeImage) selectImage(null);
      if (ev.target.tagName === "INPUT" || ev.target.tagName === "SELECT") return;

      const r = Number(td.dataset.r), c = Number(td.dataset.c);

      // Click-to-insert reference when formula bar or inline cell editor is editing a formula
      const fInput = $("formulaInput");
      const activeEd = document.querySelector(".cell-editor");
      const pickTarget = (document.activeElement === fInput && fInput.value.startsWith("="))
        ? fInput
        : (state.editing && activeEd && activeEd.value.startsWith("=")) ? activeEd : null;
      if (pickTarget && /[(,+\-*/=:&;]$/.test(pickTarget.value.slice(0, pickTarget.selectionStart ?? pickTarget.value.length))) {
        ev.preventDefault();
        state.formulaPickMode = true;
        state.formulaPickTarget = pickTarget;
        state.formulaPickAnchor = { r, c };
        insertRefIntoFormulaInput(refAt(r, c), pickTarget);
        return;
      }

      if (state.editing && (state.editing.r !== r || state.editing.c !== c)) {
        if (activeEd) commitInlineEdit(state.editing.r, state.editing.c, activeEd.value);
      }

      if (state.fmtPainterStyle) {
        const curRaw = curSheet().cells?.[refAt(r, c)]?.raw || "";
        pushUndo();
        setCellRaw(r, c, curRaw, state.fmtPainterStyle);
        state.fmtPainterStyle = null;
        $("btnFmtPainter").classList.remove("active");
        recalcAndRender();
        return;
      }

      if (ev.shiftKey) {
        state.sel.r2 = r;
        state.sel.c2 = c;
      } else {
        state.sel = { r1: r, c1: c, r2: r, c2: c };
      }
      state.dragging = true;
      updateSelectionClasses();
    });

    tbody.addEventListener("mouseover", (ev) => {
      const td = ev.target.closest("td.cell-td");
      if (!td) return;
      const r = Number(td.dataset.r), c = Number(td.dataset.c);
      if (state.formulaPickMode && state.formulaPickAnchor) {
        const a = state.formulaPickAnchor;
        const r1 = Math.min(a.r, r), r2 = Math.max(a.r, r), c1 = Math.min(a.c, c), c2 = Math.max(a.c, c);
        const rng = r1 === r2 && c1 === c2 ? refAt(r1, c1) : `${refAt(r1, c1)}:${refAt(r2, c2)}`;
        insertRefIntoFormulaInput(rng, state.formulaPickTarget || $("formulaInput"));
        return;
      }
      if (!state.dragging && !state.fillDrag) return;
      state.sel.r2 = r;
      state.sel.c2 = c;
      updateSelectionClasses();
    });

    tbody.addEventListener("dblclick", (ev) => {
      const td = ev.target.closest("td.cell-td");
      if (!td) return;
      state.editing = { r: Number(td.dataset.r), c: Number(td.dataset.c) };
      renderGrid();
    });

    document.addEventListener("mouseup", () => {
      state.formulaPickMode = false;
      state.formulaPickTarget = null;
      state.formulaPickAnchor = null;
      if (state.fillDrag) {
        state.fillDrag = false;
        applyFillDrag();
      }
      state.dragging = false;
    });

    // Ribbon tabs
    document.querySelectorAll(".r-tab[data-rtab]").forEach((t) => {
      t.addEventListener("click", () => {
        document.querySelectorAll(".r-tab[data-rtab]").forEach((x) => x.classList.remove("active"));
        document.querySelectorAll(".r-panel").forEach((x) => x.classList.remove("active"));
        t.classList.add("active");
        $(`rpanel-${t.dataset.rtab}`).classList.add("active");
      });
    });

    // Formula bar & autocomplete
    const fInput = $("formulaInput");
    const acBox = $("fnAutocomplete");
    fInput.addEventListener("focus", () => highlightFormulaRefs(fInput.value));
    fInput.addEventListener("blur", () => { if (!state.formulaPickMode) highlightFormulaRefs(""); });
    fInput.addEventListener("input", () => {
      highlightFormulaRefs(fInput.value);
      const m = /^=([A-Za-z.]+)$/.exec(fInput.value.trim());
      if (m) {
        const q = m[1].toUpperCase();
        const hits = E.AUTOCOMPLETE_LIST.filter((f) => f.name.startsWith(q)).slice(0, 8);
        if (hits.length) {
          acBox.replaceChildren();
          hits.forEach((h) => {
            const row = document.createElement("div");
            row.className = "fn-item";
            const sig = document.createElement("div");
            sig.className = "fn-item-sig mono";
            sig.textContent = h.sig;
            const desc = document.createElement("div");
            desc.className = "fn-item-desc";
            desc.textContent = h.desc;
            row.append(sig, desc);
            row.addEventListener("mousedown", (ev) => {
              ev.preventDefault();
              fInput.value = `=${h.name}(`;
              acBox.classList.add("hidden");
              fInput.focus();
            });
            acBox.appendChild(row);
          });
          acBox.classList.remove("hidden");
          return;
        }
      }
      acBox.classList.add("hidden");
    });

    fInput.addEventListener("keydown", (ev) => {
      if (ev.key === "Enter") {
        ev.preventDefault();
        acBox.classList.add("hidden");
        pushUndo();
        setCellRaw(state.sel.r1, state.sel.c1, fInput.value);
        fInput.blur();
        recalcAndRender();
        moveSelection(1, 0);
      }
    });

    $("nameBox").addEventListener("keydown", (ev) => {
      if (ev.key === "Enter") {
        const p = E.parseCellRef($("nameBox").value);
        if (p) {
          state.sel = { r1: p.row, c1: p.col, r2: p.row, c2: p.col };
          updateSelectionClasses();
        }
      }
    });

    // Native Desktop Lockdown: block browser context menu & DevTools/reload shortcuts
    document.addEventListener("contextmenu", (ev) => {
      if (ev.target.closest("#sheetBody")) return;
      if (ev.target.closest("input, textarea")) return;
      ev.preventDefault();
    });

    document.addEventListener("keydown", (ev) => {
      const k = ev.key.toLowerCase();
      const mod = ev.ctrlKey || ev.metaKey;
      if (ev.key === "F12") {
        ev.preventDefault();
        $("btnFileSaveAs").click();
        return;
      }
      if ((mod && ev.shiftKey && (k === "i" || k === "j" || k === "c")) || (mod && k === "u")) {
        ev.preventDefault();
        return;
      }
      if (ev.key === "F5" || (mod && k === "r")) {
        ev.preventDefault();
        recalcAndRender();
        toast("Hoja actualizada");
        return;
      }
      if (mod && k === "p") {
        ev.preventDefault();
        if (!$("fileDialog").open) $("btnFileMenu").click();
        document.querySelector('.bs-nav-btn[data-bspane="print"]')?.click();
        return;
      }
      if (mod && k === "o") {
        ev.preventDefault();
        $("btnOpenWb").click();
      }
    }, true);

    // Keyboard shortcuts
    document.addEventListener("keydown", (ev) => {
      if (state.editing) return;
      const activeTag = document.activeElement?.tagName;
      if (activeTag === "INPUT" || activeTag === "TEXTAREA" || activeTag === "SELECT") return;

      if ((ev.ctrlKey || ev.metaKey) && ev.key.toLowerCase() === "s") { ev.preventDefault(); saveWorkbook(); return; }
      if ((ev.ctrlKey || ev.metaKey) && ev.key.toLowerCase() === "f") { ev.preventDefault(); $("findDialog").showModal(); return; }
      if ((ev.ctrlKey || ev.metaKey) && ev.key === "`") { ev.preventDefault(); $("btnToggleFormulas").click(); return; }
      if ((ev.ctrlKey || ev.metaKey) && ev.key.toLowerCase() === "z") {
        ev.preventDefault();
        if (state.undoStack.length) {
          state.redoStack.push(JSON.stringify(state.wb));
          state.wb = JSON.parse(state.undoStack.pop());
          recalcAndRender();
        }
        return;
      }
      if ((ev.ctrlKey || ev.metaKey) && ev.key.toLowerCase() === "y") {
        ev.preventDefault();
        if (state.redoStack.length) {
          state.undoStack.push(JSON.stringify(state.wb));
          state.wb = JSON.parse(state.redoStack.pop());
          recalcAndRender();
        }
        return;
      }
      if ((ev.ctrlKey || ev.metaKey) && ev.key.toLowerCase() === "b") { ev.preventDefault(); $("btnBold").click(); return; }
      if ((ev.ctrlKey || ev.metaKey) && ev.key.toLowerCase() === "c") { $("btnCopy").click(); return; }
      if ((ev.ctrlKey || ev.metaKey) && ev.key.toLowerCase() === "v") { $("btnPaste").click(); return; }
      if (ev.key === "Delete" || ev.key === "Backspace") {
        ev.preventDefault();
        const s = normSel();
        pushUndo();
        for (let r = s.r1; r <= s.r2; r++) for (let c = s.c1; c <= s.c2; c++) setCellRaw(r, c, "");
        recalcAndRender();
        return;
      }
      if (ev.key === "F2" || ev.key === "Enter") {
        ev.preventDefault();
        state.editing = { r: state.sel.r1, c: state.sel.c1 };
        renderGrid();
        return;
      }
      if (ev.key === "ArrowDown") { ev.preventDefault(); moveSelection(1, 0); return; }
      if (ev.key === "ArrowUp") { ev.preventDefault(); moveSelection(-1, 0); return; }
      if (ev.key === "ArrowRight" || ev.key === "Tab") { ev.preventDefault(); moveSelection(0, 1); return; }
      if (ev.key === "ArrowLeft") { ev.preventDefault(); moveSelection(0, -1); return; }
      if (ev.key.length === 1 && !ev.ctrlKey && !ev.metaKey && !ev.altKey) {
        state.editing = { r: state.sel.r1, c: state.sel.c1 };
        setCellRaw(state.sel.r1, state.sel.c1, "");
        renderGrid();
        const ed = document.querySelector(".cell-editor");
        if (ed) ed.value = ev.key;
      }
    });

    // Clipboard & Format Painter
    $("btnCopy").addEventListener("click", () => {
      const s = normSel();
      const lines = [];
      for (let r = s.r1; r <= s.r2; r++) {
        const cols = [];
        for (let c = s.c1; c <= s.c2; c++) cols.push(curSheet().cells?.[refAt(r, c)]?.raw || "");
        lines.push(cols.join("\t"));
      }
      navigator.clipboard?.writeText(lines.join("\n"));
      toast("Rango copiado");
    });
    $("btnPaste").addEventListener("click", () => {
      navigator.clipboard?.readText().then((txt) => {
        if (!txt) return;
        pushUndo();
        txt.split(/\r?\n/).forEach((line, dr) => line.split("\t").forEach((val, dc) => setCellRaw(state.sel.r1 + dr, state.sel.c1 + dc, val)));
        recalcAndRender();
      });
    });
    $("btnFmtPainter").addEventListener("click", () => {
      const st = curSheet().cells?.[refAt(state.sel.r1, state.sel.c1)]?.style;
      state.fmtPainterStyle = st ? { ...st } : {};
      $("btnFmtPainter").classList.add("active");
      toast("Haz clic en la celda destino para aplicar formato");
    });
    const clearSelectionValues = () => {
      const s = normSel();
      pushUndo();
      for (let r = s.r1; r <= s.r2; r++) for (let c = s.c1; c <= s.c2; c++) setCellRaw(r, c, "");
      recalcAndRender();
    };
    $("btnCut").addEventListener("click", () => {
      $("btnCopy").click();
      clearSelectionValues();
      toast("Cortado al portapapeles");
    });

    // Formatting & Borders & Decimals
    $("btnUndo").addEventListener("click", () => {
      if (!state.undoStack.length) return;
      state.redoStack.push(JSON.stringify(state.wb));
      state.wb = JSON.parse(state.undoStack.pop());
      recalcAndRender();
    });
    $("btnRedo").addEventListener("click", () => {
      if (!state.redoStack.length) return;
      state.undoStack.push(JSON.stringify(state.wb));
      state.wb = JSON.parse(state.redoStack.pop());
      recalcAndRender();
    });
    $("selFontFamily").addEventListener("change", () => applyStyleToSelection({ fontFamily: $("selFontFamily").value }));
    $("selFontSize").addEventListener("change", () => applyStyleToSelection({ fontSize: Number($("selFontSize").value) }));
    $("btnBold").addEventListener("click", () => applyStyleToSelection({ bold: !curSheet().cells?.[refAt(state.sel.r1, state.sel.c1)]?.style?.bold }));
    $("btnItalic").addEventListener("click", () => applyStyleToSelection({ italic: !curSheet().cells?.[refAt(state.sel.r1, state.sel.c1)]?.style?.italic }));
    $("btnUnderline").addEventListener("click", () => applyStyleToSelection({ underline: !curSheet().cells?.[refAt(state.sel.r1, state.sel.c1)]?.style?.underline }));
    $("btnStrike").addEventListener("click", () => applyStyleToSelection({ strike: !curSheet().cells?.[refAt(state.sel.r1, state.sel.c1)]?.style?.strike }));
    $("btnWrapText").addEventListener("click", () => applyStyleToSelection({ wrap: !curSheet().cells?.[refAt(state.sel.r1, state.sel.c1)]?.style?.wrap }));
    $("btnMergeCells").addEventListener("click", () => {
      const sh = curSheet();
      if (!sh.merges) sh.merges = [];
      const s = normSel();
      const idx = sh.merges.findIndex((m) => !(m.r2 < s.r1 || m.r1 > s.r2 || m.c2 < s.c1 || m.c1 > s.c2));
      if (idx >= 0) {
        sh.merges.splice(idx, 1);
      } else if (s.r2 > s.r1 || s.c2 > s.c1) {
        sh.merges.push({ r1: s.r1, c1: s.c1, r2: s.r2, c2: s.c2 });
      }
      renderGrid();
      saveWorkbook(true);
    });
    // Visual Gallery Popover engine
    const vPop = $("visualPopover");
    const openVisualPopover = (anchorEl, title, buildFn) => {
      vPop.replaceChildren();
      const hd = document.createElement("div");
      hd.className = "vp-head";
      hd.textContent = title;
      vPop.appendChild(hd);
      buildFn(vPop);
      const r = anchorEl.getBoundingClientRect();
      vPop.style.left = `${Math.min(window.innerWidth - 385, Math.max(8, r.left))}px`;
      vPop.style.top = `${r.bottom + 6}px`;
      vPop.classList.remove("hidden");
    };
    document.addEventListener("click", (ev) => {
      if (!vPop.classList.contains("hidden") && !vPop.contains(ev.target) && !ev.target.closest("#btnCellBorderGallery,#btnCellStylesGallery,#btnImgFrameGallery,#btnImgBorderGallery,#btnImgEffectGallery,#btnImgShapeGallery,#btnImgFilterGallery,#btnFormatTable,#btnChartPaletteGallery")) {
        vPop.classList.add("hidden");
      }
    });

    const mkSvg = (svgBody) => {
      const ns = "http://www.w3.org/2000/svg";
      const s = document.createElementNS(ns, "svg");
      s.setAttribute("viewBox", "0 0 24 24");
      s.setAttribute("width", "24");
      s.setAttribute("height", "24");
      s.setAttribute("fill", "none");
      s.setAttribute("stroke", "currentColor");
      s.setAttribute("stroke-width", "1.8");
      s.innerHTML = svgBody;
      return s;
    };

    $("btnCellBorderGallery").addEventListener("click", (ev) => {
      ev.stopPropagation();
      openVisualPopover($("btnCellBorderGallery"), "Bordes de Celda (12 estilos)", (box) => {
        const grid = document.createElement("div");
        grid.className = "vp-grid cols-4";
        const borders = [
          ["all", "Todos", '<rect x="3" y="3" width="18" height="18"/><line x1="3" y1="12" x2="21" y2="12"/><line x1="12" y1="3" x2="12" y2="21"/>'],
          ["thick", "Grueso", '<rect x="3" y="3" width="18" height="18" stroke-width="3.2"/>'],
          ["outer", "Exterior", '<rect x="3" y="3" width="18" height="18" stroke-width="2.5"/>'],
          ["bottom", "Inferior", '<rect x="3" y="3" width="18" height="18" stroke-opacity="0.25"/><line x1="3" y1="21" x2="21" y2="21" stroke-width="3"/>'],
          ["double", "Doble Inf.", '<rect x="3" y="3" width="18" height="18" stroke-opacity="0.25"/><line x1="3" y1="18" x2="21" y2="18"/><line x1="3" y1="21" x2="21" y2="21"/>'],
          ["topbottom", "Sup. e Inf.", '<rect x="3" y="3" width="18" height="18" stroke-opacity="0.2"/><line x1="3" y1="3" x2="21" y2="3" stroke-width="2.5"/><line x1="3" y1="21" x2="21" y2="21" stroke-width="2.5"/>'],
          ["topdouble", "Sup.+Doble", '<line x1="3" y1="3" x2="21" y2="3" stroke-width="2.2"/><line x1="3" y1="18" x2="21" y2="18"/><line x1="3" y1="21" x2="21" y2="21"/>'],
          ["top", "Superior", '<rect x="3" y="3" width="18" height="18" stroke-opacity="0.25"/><line x1="3" y1="3" x2="21" y2="3" stroke-width="3"/>'],
          ["left", "Izquierdo", '<rect x="3" y="3" width="18" height="18" stroke-opacity="0.25"/><line x1="3" y1="3" x2="3" y2="21" stroke-width="3"/>'],
          ["right", "Derecho", '<rect x="3" y="3" width="18" height="18" stroke-opacity="0.25"/><line x1="21" y1="3" x2="21" y2="21" stroke-width="3"/>'],
          ["dotted", "Punteado", '<rect x="3" y="3" width="18" height="18" stroke-dasharray="1.5 3" stroke-width="2.2"/>'],
          ["none", "Sin borde", '<rect x="3" y="3" width="18" height="18" stroke-dasharray="2 3" stroke-opacity="0.45"/><line x1="4" y1="4" x2="20" y2="20"/>'],
        ];
        borders.forEach(([val, lbl, svg]) => {
          const btn = document.createElement("button");
          btn.type = "button";
          btn.className = "vp-tile";
          const sp = document.createElement("span");
          sp.textContent = lbl;
          btn.append(mkSvg(svg), sp);
          btn.addEventListener("click", () => { vPop.classList.add("hidden"); applyStyleToSelection({ border: val }); });
          grid.appendChild(btn);
        });
        box.appendChild(grid);
      });
    });

    $("btnCellStylesGallery").addEventListener("click", (ev) => {
      ev.stopPropagation();
      openVisualPopover($("btnCellStylesGallery"), "Estilos de Celda y Títulos", (box) => {
        const grid = document.createElement("div");
        grid.className = "vp-grid";
        const styles = [
          ["Título Principal", { bold: true, fontSize: 18, fg: "#ffffff", bg: "#0f172a", border: "bottom" }],
          ["Título 1", { bold: true, fontSize: 15, fg: "#34d399", bg: "#111827", border: "bottom" }],
          ["Título 2", { bold: true, fontSize: 14, fg: "#60a5fa", bg: "#111827", border: "bottom" }],
          ["Subtítulo", { italic: true, fontSize: 12, fg: "#cbd5e1", bg: "#1e293b" }],
          ["Encabezado Tabla", { bold: true, bg: "#217346", fg: "#ffffff", align: "center" }],
          ["Total", { bold: true, bg: "#14532d", fg: "#ecfdf5", border: "double" }],
          ["Bueno", { bold: true, bg: "#064e3b", fg: "#6ee7b7" }],
          ["Alerta", { bold: true, bg: "#78350f", fg: "#fcd34d" }],
          ["Incorrecto", { bold: true, bg: "#7f1d1d", fg: "#fca5a5" }],
          ["Nota", { italic: true, bg: "#422006", fg: "#fde68a", border: "all" }],
          ["Cálculo", { bold: true, fg: "#fb923c", bg: "#18181b", fontFamily: "Consolas, monospace" }],
          ["Normal", { bold: false, italic: false, fontSize: 13, bg: "", fg: "", border: "none" }],
        ];
        styles.forEach(([label, patch]) => {
          const btn = document.createElement("button");
          btn.type = "button";
          btn.className = "vp-style-chip";
          btn.textContent = label;
          btn.style.background = patch.bg || "var(--surface-3)";
          btn.style.color = patch.fg || "var(--fg)";
          if (patch.bold) btn.style.fontWeight = "700";
          if (patch.italic) btn.style.fontStyle = "italic";
          if (patch.fontSize) btn.style.fontSize = `${Math.min(14, Math.max(11, patch.fontSize - 2))}px`;
          if (patch.border === "bottom" || patch.border === "double") btn.style.borderBottom = `2px solid ${patch.fg || "var(--accent-bright)"}`;
          btn.addEventListener("click", () => { vPop.classList.add("hidden"); applyStyleToSelection(patch); });
          grid.appendChild(btn);
        });
        box.appendChild(grid);
      });
    });
    $("inpFgColor").addEventListener("change", () => applyStyleToSelection({ fg: $("inpFgColor").value }));
    $("inpBgColor").addEventListener("change", () => applyStyleToSelection({ bg: $("inpBgColor").value }));
    $("btnClearFmt").addEventListener("click", () => {
      const s = normSel();
      pushUndo();
      for (let r = s.r1; r <= s.r2; r++) for (let c = s.c1; c <= s.c2; c++) {
        const cell = curSheet().cells?.[refAt(r, c)];
        if (cell) delete cell.style;
      }
      recalcAndRender();
    });
    document.querySelectorAll("[data-align]").forEach((b) => b.addEventListener("click", () => applyStyleToSelection({ align: b.dataset.align })));
    $("selNumFormat").addEventListener("change", () => applyStyleToSelection({ numFmt: $("selNumFormat").value }));
    $("btnQuickCurrency").addEventListener("click", () => applyStyleToSelection({ numFmt: "currency" }));
    $("btnQuickPercent").addEventListener("click", () => applyStyleToSelection({ numFmt: "percent" }));
    const adjustDecimals = (delta) => {
      const curDec = curSheet().cells?.[refAt(state.sel.r1, state.sel.c1)]?.style?.decimals;
      const next = Math.max(0, Math.min(6, (typeof curDec === "number" ? curDec : 2) + delta));
      applyStyleToSelection({ decimals: next });
    };
    $("btnDecInc").addEventListener("click", () => adjustDecimals(1));
    $("btnDecDec").addEventListener("click", () => adjustDecimals(-1));

    const triggerSmartAutoSum = () => {
      const s = normSel();
      const sh = curSheet();
      if (s.r2 > s.r1 || s.c2 > s.c1) {
        pushUndo();
        if (s.r2 > s.r1) for (let c = s.c1; c <= s.c2; c++) setCellRaw(s.r2 + 1, c, `=SUMA(${refAt(s.r1, c)}:${refAt(s.r2, c)})`, { bold: true });
        else setCellRaw(s.r1, s.c2 + 1, `=SUMA(${refAt(s.r1, s.c1)}:${refAt(s.r1, s.c2)})`, { bold: true });
        recalcAndRender();
        return;
      }
      // Single cell selected: scan upward then leftward for contiguous numbers
      const isNum = (rr, cc) => typeof sh.cells?.[refAt(rr, cc)]?.val === "number";
      let range = "";
      let rTop = s.r1 - 1;
      while (rTop >= 0 && isNum(rTop, s.c1)) rTop--;
      if (rTop < s.r1 - 1) {
        range = `${refAt(rTop + 1, s.c1)}:${refAt(s.r1 - 1, s.c1)}`;
      } else {
        let cLeft = s.c1 - 1;
        while (cLeft >= 0 && isNum(s.r1, cLeft)) cLeft--;
        if (cLeft < s.c1 - 1) range = `${refAt(s.r1, cLeft + 1)}:${refAt(s.r1, s.c1 - 1)}`;
      }
      const fInput = $("formulaInput");
      if (range) {
        fInput.value = `=SUMA(${range})`;
        fInput.focus();
        fInput.setSelectionRange(6, 6 + range.length);
      } else {
        fInput.value = "=SUMA(";
        fInput.focus();
      }
      highlightFormulaRefs(fInput.value);
    };

    $("btnAutoSum").addEventListener("click", triggerSmartAutoSum);

    // Formulas Ribbon
    document.querySelectorAll("[data-insert-fn]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const fn = btn.dataset.insertFn;
        if (fn === "SUMA(") { triggerSmartAutoSum(); return; }
        const fInput = $("formulaInput");
        fInput.value = `=${fn}`;
        fInput.focus();
        highlightFormulaRefs(fInput.value);
      });
    });
    $("btnToggleFormulas").addEventListener("click", () => {
      state.showFormulas = !state.showFormulas;
      $("btnToggleFormulas").classList.toggle("active", state.showFormulas);
      renderGrid();
    });
    $("btnRecalcAll").addEventListener("click", () => { recalcAndRender(); toast("Libro recalculado"); });

    // Rows / Cols / Freeze / View
    $("btnAddRow").addEventListener("click", () => { curSheet().rows += 10; renderGrid(); });
    $("btnDelRow").addEventListener("click", () => { if (curSheet().rows > 10) { curSheet().rows -= 1; renderGrid(); } });
    $("btnAddCol").addEventListener("click", () => { curSheet().cols += 2; renderGrid(); });
    $("btnDelCol").addEventListener("click", () => { if (curSheet().cols > 4) { curSheet().cols -= 1; renderGrid(); } });
    $("btnFreezeRow").addEventListener("click", () => {
      curSheet().freezeRow = curSheet().freezeRow ? 0 : 1;
      recalcAndRender();
      toast(curSheet().freezeRow ? "Fila 1 inmovilizada (Y)" : "Fila 1 desinmovilizada");
    });
    $("btnFreezeCol").addEventListener("click", () => {
      curSheet().freezeCol = curSheet().freezeCol ? 0 : 1;
      recalcAndRender();
      toast(curSheet().freezeCol ? "Columna A inmovilizada (X)" : "Columna A desinmovilizada");
    });
    $("btnFreezeBoth").addEventListener("click", () => {
      curSheet().freezeRow = 1;
      curSheet().freezeCol = 1;
      recalcAndRender();
      toast("Fila 1 y Columna A inmovilizadas (X + Y)");
    });
    $("btnFreezeAtSel").addEventListener("click", () => {
      curSheet().freezeRow = Math.max(1, state.sel.r1);
      curSheet().freezeCol = Math.max(1, state.sel.c1);
      recalcAndRender();
      toast(`Paneles inmovilizados hasta ${refAt(state.sel.r1, state.sel.c1)}`);
    });
    $("btnUnfreeze").addEventListener("click", () => {
      curSheet().freezeRow = 0;
      curSheet().freezeCol = 0;
      recalcAndRender();
      toast("Paneles desinmovilizados");
    });
    $("btnToggleGrid").addEventListener("click", () => {
      const hidden = $("sheetTable").classList.toggle("no-gridlines");
      $("btnToggleGrid").classList.toggle("active", !hidden);
    });
    $("btnToggleFormulaBar").addEventListener("click", () => {
      const hidden = $("formulaBar").classList.toggle("hidden");
      $("btnToggleFormulaBar").classList.toggle("active", !hidden);
    });
    $("btnToggleStatus").addEventListener("click", () => {
      const hidden = document.querySelector(".statusbar").classList.toggle("hidden");
      $("btnToggleStatus").classList.toggle("active", !hidden);
    });
    $("btnZoom100").addEventListener("click", () => {
      $("selZoom").value = "1";
      document.documentElement.style.setProperty("--grid-zoom", "1");
    });
    $("btnFocusMode").addEventListener("click", () => {
      const on = document.body.classList.toggle("focus-mode");
      document.querySelector(".ribbon").classList.toggle("hidden", on);
      $("btnFocusMode").classList.toggle("active", on);
      toast(on ? "Modo Foco activado (clic de nuevo o F11 para salir)" : "Modo Foco desactivado");
    });

    // Extra Insert, Formulas, Data, Review actions
    $("btnInsertLink").addEventListener("click", () => {
      const cell = curSheet().cells?.[refAt(state.sel.r1, state.sel.c1)];
      const cur = cell?.raw || "https://";
      setCellRaw(state.sel.r1, state.sel.c1, cur.startsWith("http") ? cur : "https://aphelio.local");
      applyStyleToSelection({ fg: "#60a5fa", underline: true });
      recalcAndRender();
      toast("Enlace insertado en celda activa");
    });
    $("btnInsertSymbol").addEventListener("click", () => {
      const syms = ["Ω", "€", "£", "¥", "±", "≥", "≤", "≠", "°", "™", "©", "★"];
      const s = syms[Math.floor(Math.random() * syms.length)];
      const cur = String(curSheet().cells?.[refAt(state.sel.r1, state.sel.c1)]?.raw || "");
      setCellRaw(state.sel.r1, state.sel.c1, cur + s);
      recalcAndRender();
    });

    const scanSheetErrors = () => {
      const sh = curSheet();
      const errs = Object.entries(sh.cells || {}).filter(([, c]) => E.isErr(c?.val)).map(([r]) => r);
      toast(errs.length ? `Errores detectados en: ${errs.slice(0, 6).join(", ")}` : "0 errores de fórmula en esta hoja");
    };
    $("btnAuditErrors").addEventListener("click", scanSheetErrors);
    $("btnRevCheckErrors").addEventListener("click", scanSheetErrors);
    $("btnEvalCell").addEventListener("click", () => {
      const ref = refAt(state.sel.r1, state.sel.c1);
      const c = curSheet().cells?.[ref];
      toast(c ? `${ref}: ${c.raw || "(vacío)"} => ${c.val ?? ""}` : `${ref}: celda vacía`);
    });
    $("btnHighlightFormulas").addEventListener("click", () => {
      const sh = curSheet();
      let count = 0;
      Object.values(sh.cells || {}).forEach((c) => {
        if (String(c.raw || "").startsWith("=")) {
          c.style = c.style || {};
          c.style.bg = "#1e3a8a";
          count += 1;
        }
      });
      recalcAndRender();
      toast(`${count} celda(s) con fórmula resaltadas`);
    });
    $("btnTraceRefs").addEventListener("click", () => {
      const raw = String(curSheet().cells?.[refAt(state.sel.r1, state.sel.c1)]?.raw || "");
      highlightFormulaRefs(raw);
      toast(raw.startsWith("=") ? `Referencias resaltadas para ${raw}` : "Selecciona una celda con fórmula (=...)");
    });

    const trimSheetSpaces = () => {
      const s = normSel();
      const sh = curSheet();
      pushUndo();
      let fixed = 0;
      for (let r = s.r1; r <= s.r2; r++) for (let c = s.c1; c <= s.c2; c++) {
        const cell = sh.cells?.[refAt(r, c)];
        if (cell && typeof cell.raw === "string" && !cell.raw.startsWith("=")) {
          const clean = cell.raw.trim().replace(/\s{2,}/g, " ");
          if (clean !== cell.raw) { setCellRaw(r, c, clean); fixed += 1; }
        }
      }
      recalcAndRender();
      toast(`${fixed} celda(s) limpiadas de espacios extra`);
    };
    $("btnTrimSpaces").addEventListener("click", trimSheetSpaces);
    $("btnRevCheckSpaces").addEventListener("click", trimSheetSpaces);
    $("btnClearFilter").addEventListener("click", () => {
      curSheet().filterQuery = "";
      recalcAndRender();
      toast("Filtro limpiado");
    });
    $("btnProperCase").addEventListener("click", () => {
      const s = normSel();
      pushUndo();
      for (let r = s.r1; r <= s.r2; r++) for (let c = s.c1; c <= s.c2; c++) {
        const raw = String(curSheet().cells?.[refAt(r, c)]?.raw || "");
        if (raw && !raw.startsWith("=")) {
          setCellRaw(r, c, raw.replace(/\w\S*/g, (w) => w[0].toUpperCase() + w.slice(1).toLowerCase()));
        }
      }
      recalcAndRender();
    });
    $("btnFlashFill").addEventListener("click", () => {
      const s = normSel();
      const sh = curSheet();
      const base = String(sh.cells?.[refAt(s.r1, s.c1)]?.raw || "");
      if (!base) { toast("Escribe un patrón en la primera celda"); return; }
      pushUndo();
      const m = base.match(/^(.*?)(\d+)$/);
      for (let r = s.r1 + 1; r <= s.r2; r++) {
        const nextVal = m ? `${m[1]}${Number(m[2]) + (r - s.r1)}` : base;
        setCellRaw(r, s.c1, nextVal);
      }
      recalcAndRender();
      toast("Relleno rápido aplicado");
    });
    $("btnShowAllNotes").addEventListener("click", () => {
      const notes = Object.entries(curSheet().cells || {}).filter(([, c]) => c?.comment).map(([r, c]) => `${r}: ${c.comment}`);
      toast(notes.length ? notes.slice(0, 4).join(" | ") : "No hay notas en esta hoja");
    });
    $("btnClearAllNotes").addEventListener("click", () => $("btnFileClearNotes").click());
    $("gridViewport").addEventListener("scroll", () => {
      $("colHeaderStrip").scrollLeft = $("gridViewport").scrollLeft;
    });
    $("btnToggleHeaders").addEventListener("click", () => {
      const hidden = document.querySelector(".workspace").classList.toggle("hide-headers");
      $("btnToggleHeaders").classList.toggle("active", !hidden);
    });
    $("btnFullscreen").addEventListener("click", () => {
      if (!document.fullscreenElement) document.documentElement.requestFullscreen?.();
      else document.exitFullscreen?.();
    });
    $("selZoom").addEventListener("change", () => document.documentElement.style.setProperty("--grid-zoom", $("selZoom").value));
    const stepZoom = (delta) => {
      const opts = ["0.85", "1", "1.15", "1.3"];
      const idx = opts.indexOf($("selZoom").value);
      const next = Math.max(0, Math.min(opts.length - 1, (idx === -1 ? 1 : idx) + delta));
      $("selZoom").value = opts[next];
      document.documentElement.style.setProperty("--grid-zoom", opts[next]);
    };
    $("btnZoomOut").addEventListener("click", () => stepZoom(-1));
    $("btnZoomIn").addEventListener("click", () => stepZoom(1));

    // Quick styles & Number comma & Insert helpers
    $("btnQuickComma").addEventListener("click", () => applyStyleToSelection({ numFmt: "thousands" }));
    $("btnPresetHeader").addEventListener("click", () => applyStyleToSelection({ bold: true, bg: "#1e3a5f", fg: "#f8fafc", align: "center" }));
    $("btnPresetTotal").addEventListener("click", () => applyStyleToSelection({ bold: true, bg: "#14532d", fg: "#ecfdf5", border: "bottom" }));
    $("btnPresetGood").addEventListener("click", () => applyStyleToSelection({ bg: "#064e3b", fg: "#6ee7b7", bold: true }));
    $("btnPresetWarn").addEventListener("click", () => applyStyleToSelection({ bg: "#78350f", fg: "#fcd34d", bold: true }));
    $("btnClearCells").addEventListener("click", clearSelectionValues);
    $("btnClearAll").addEventListener("click", () => {
      const s = normSel();
      const sh = curSheet();
      if (sh.protected) { toast("Hoja protegida"); return; }
      pushUndo();
      for (let r = s.r1; r <= s.r2; r++) for (let c = s.c1; c <= s.c2; c++) delete sh.cells[refAt(r, c)];
      recalcAndRender();
      toast("Celdas y formatos borrados");
    });
    const transformCase = (upper) => {
      const s = normSel();
      const sh = curSheet();
      if (sh.protected) { toast("Hoja protegida"); return; }
      pushUndo();
      for (let r = s.r1; r <= s.r2; r++) {
        for (let c = s.c1; c <= s.c2; c++) {
          const ref = refAt(r, c);
          const cur = sh.cells?.[ref];
          if (cur && cur.raw && !String(cur.raw).startsWith("=")) {
            cur.raw = upper ? String(cur.raw).toUpperCase() : String(cur.raw).toLowerCase();
          }
        }
      }
      recalcAndRender();
    };
    $("btnUpperCase").addEventListener("click", () => transformCase(true));
    $("btnLowerCase").addEventListener("click", () => transformCase(false));
    $("btnRenameSheet").addEventListener("click", () => {
      if (state.wb.protected) { toast("Libro protegido"); return; }
      const sh = curSheet();
      const name = window.prompt("Nuevo nombre de la hoja:", sh.name);
      if (name && name.trim()) {
        sh.name = name.trim();
        renderSheetTabs();
        saveWorkbook(true);
      }
    });

    $("btnFormatTable").addEventListener("click", (ev) => {
      ev.stopPropagation();
      const applyTableTheme = (hdrBg, hdrFg, oddBg, evenBg, totBg, totFg, includeTotal) => {
        const s = normSel();
        const sh = curSheet();
        pushUndo();
        for (let r = s.r1; r <= s.r2; r++) {
          for (let c = s.c1; c <= s.c2; c++) {
            const ref = refAt(r, c);
            if (!sh.cells[ref]) sh.cells[ref] = { raw: "", style: {} };
            sh.cells[ref].style = sh.cells[ref].style || {};
            if (r === s.r1) {
              Object.assign(sh.cells[ref].style, { bold: true, bg: hdrBg, fg: hdrFg, border: "bottom" });
            } else if (includeTotal && r === s.r2 && s.r2 > s.r1 + 1) {
              Object.assign(sh.cells[ref].style, { bold: true, bg: totBg, fg: totFg, border: "top" });
            } else {
              Object.assign(sh.cells[ref].style, { bold: false, fg: "", bg: (r - s.r1) % 2 === 1 ? oddBg : evenBg, border: "all" });
            }
          }
        }
        recalcAndRender();
      };
      openVisualPopover($("btnFormatTable"), "Diseño de Tabla Profesional", (box) => {
        const chkWrap = document.createElement("label");
        chkWrap.className = "bs-check";
        chkWrap.style.margin = "0 0 8px 0";
        const chkTot = document.createElement("input");
        chkTot.type = "checkbox";
        chkTot.checked = true;
        chkWrap.append(chkTot, document.createTextNode("Última fila como Fila de Totales"));
        box.appendChild(chkWrap);

        const grid = document.createElement("div");
        grid.className = "vp-grid";
        const themes = [
          ["Aphelio Esmeralda", "#163329", "#34d399", "#111820", "#151e28", "#166534", "#ffffff"],
          ["Corporativo Azul", "#1e3a8a", "#93c5fd", "#0f172a", "#1e293b", "#1d4ed8", "#ffffff"],
          ["Pizarra Oscura", "#27272a", "#f4f4f5", "#18181b", "#202024", "#3f3f46", "#ffffff"],
          ["Ámbar Ejecutivo", "#451a03", "#fbbf24", "#1c1917", "#292524", "#78350f", "#fef3c7"],
          ["Minimalista Claro", "#e2e8f0", "#0f172a", "#ffffff", "#f8fafc", "#cbd5e1", "#0f172a"],
          ["Vino Elegante", "#4c0519", "#fda4af", "#18181b", "#27141d", "#881337", "#ffe4e6"],
        ];
        themes.forEach(([lbl, hBg, hFg, oBg, eBg, tBg, tFg]) => {
          const btn = document.createElement("button");
          btn.type = "button";
          btn.className = "vp-tile";
          const th = document.createElement("div");
          th.className = "vp-thumb";
          th.style.background = `linear-gradient(180deg, ${hBg} 0%, ${hBg} 38%, ${oBg} 38%, ${oBg} 68%, ${eBg} 68%, ${eBg} 100%)`;
          th.style.border = `1px solid ${hFg}`;
          const sp = document.createElement("span");
          sp.textContent = lbl;
          btn.append(th, sp);
          btn.addEventListener("click", () => {
            vPop.classList.add("hidden");
            applyTableTheme(hBg, hFg, oBg, eBg, tBg, tFg, chkTot.checked);
            toast(`Diseño "${lbl}" aplicado a la tabla`);
          });
          grid.appendChild(btn);
        });
        box.appendChild(grid);
      });
    });
    $("btnInsertToday").addEventListener("click", () => {
      pushUndo();
      setCellRaw(state.sel.r1, state.sel.c1, "=HOY()");
      applyStyleToSelection({ numFmt: "date" });
      recalcAndRender();
    });
    $("btnInsertNow").addEventListener("click", () => {
      pushUndo();
      setCellRaw(state.sel.r1, state.sel.c1, "=AHORA()");
      applyStyleToSelection({ numFmt: "date" });
      recalcAndRender();
    });
    $("btnFillSeries").addEventListener("click", () => {
      const s = normSel();
      pushUndo();
      let n = 1;
      for (let r = s.r1; r <= s.r2; r++) {
        for (let c = s.c1; c <= s.c2; c++) {
          setCellRaw(r, c, String(n++));
        }
      }
      recalcAndRender();
      toast("Serie numérica generada");
    });
    const openPyWithTpl = (tpl) => {
      $("pyTemplateSel").value = tpl;
      $("pyTemplateSel").dispatchEvent(new Event("change"));
      $("pythonDialog").showModal();
    };
    $("pyQuickSummary").addEventListener("click", () => openPyWithTpl("summary"));
    $("pyQuickClean").addEventListener("click", () => openPyWithTpl("clean"));
    $("pyQuickReport").addEventListener("click", () => openPyWithTpl("report"));

    // Find & Replace
    $("btnFindReplace").addEventListener("click", () => $("findDialog").showModal());
    $("btnFindNext").addEventListener("click", () => {
      const q = $("findInput").value.trim().toLowerCase();
      if (!q) return;
      const sh = curSheet();
      const matches = Object.keys(sh.cells || {}).filter((ref) => String(sh.cells[ref]?.val ?? "").toLowerCase().includes(q));
      if (!matches.length) { toast("Sin coincidencias"); return; }
      state.findCursor = (state.findCursor + 1) % matches.length;
      const p = E.parseCellRef(matches[state.findCursor]);
      if (p) { state.sel = { r1: p.row, c1: p.col, r2: p.row, c2: p.col }; updateSelectionClasses(); }
    });
    $("btnReplaceAll").addEventListener("click", () => {
      const q = $("findInput").value, rep = $("replaceInput").value;
      if (!q) return;
      pushUndo();
      let cnt = 0;
      const sh = curSheet();
      Object.keys(sh.cells || {}).forEach((ref) => {
        const raw = String(sh.cells[ref]?.raw || "");
        if (raw.includes(q)) { sh.cells[ref].raw = raw.split(q).join(rep); cnt++; }
      });
      recalcAndRender();
      toast(`Reemplazadas ${cnt} celdas`);
    });

    // Charts & Pivot & Sparkline
    document.querySelectorAll("[data-chart]").forEach((b) => b.addEventListener("click", () => addEmbeddedChart(b.dataset.chart)));
    $("btnInsertSparkline").addEventListener("click", () => {
      const s = normSel();
      pushUndo();
      setCellRaw(s.r1, s.c2 + 1, `=SPARKLINE(${refAt(s.r1, s.c1)}:${refAt(s.r1, s.c2)})`);
      recalcAndRender();
    });
    $("btnOpenPivot").addEventListener("click", () => {
      $("pivRange").value = selRangeText().includes(":") ? selRangeText() : "A1:E5";
      $("pivotDialog").showModal();
    });
    $("btnBuildPivot").addEventListener("click", buildPivotTable);

    // Data tab
    const sortSelection = (asc) => {
      const s = normSel();
      const sh = curSheet();
      pushUndo();
      const rows = [];
      for (let r = s.r1; r <= s.r2; r++) {
        const rowCells = [];
        for (let c = s.c1; c <= s.c2; c++) rowCells.push(sh.cells?.[refAt(r, c)] ? { ...sh.cells[refAt(r, c)] } : null);
        rows.push(rowCells);
      }
      rows.sort((a, b) => {
        const va = a[0]?.val ?? "", vb = b[0]?.val ?? "";
        const cmp = (typeof va === "number" && typeof vb === "number") ? va - vb : String(va).localeCompare(String(vb), "es");
        return asc ? cmp : -cmp;
      });
      rows.forEach((rowCells, idx) => rowCells.forEach((cellObj, dc) => {
        const ref = refAt(s.r1 + idx, s.c1 + dc);
        if (cellObj) sh.cells[ref] = cellObj;
        else delete sh.cells[ref];
      }));
      recalcAndRender();
    };
    $("btnSortAsc").addEventListener("click", () => sortSelection(true));
    $("btnSortAscHome").addEventListener("click", () => sortSelection(true));
    $("btnSortDesc").addEventListener("click", () => sortSelection(false));
    $("btnDedup").addEventListener("click", () => {
      const s = normSel();
      const sh = curSheet();
      pushUndo();
      const seen = new Set();
      let removed = 0;
      for (let r = s.r1; r <= s.r2; r++) {
        const val = String(sh.cells?.[refAt(r, s.c1)]?.val ?? "");
        if (!val) continue;
        if (seen.has(val)) {
          for (let c = s.c1; c <= s.c2; c++) delete sh.cells[refAt(r, c)];
          removed++;
        } else seen.add(val);
      }
      recalcAndRender();
      toast(`Duplicados eliminados: ${removed}`);
    });
    $("btnSplitCols").addEventListener("click", () => {
      const delim = prompt("Separador para dividir columnas (ej. , o ; o espacio):", ",");
      if (delim === null) return;
      const s = normSel();
      const sh = curSheet();
      pushUndo();
      for (let r = s.r1; r <= s.r2; r++) {
        const raw = String(sh.cells?.[refAt(r, s.c1)]?.val ?? "");
        raw.split(delim).forEach((part, idx) => setCellRaw(r, s.c1 + idx, part.trim()));
      }
      recalcAndRender();
    });

    const renderCondRules = () => {
      const list = $("condRuleList");
      list.replaceChildren();
      const rules = curSheet().condFormats || [];
      if (!rules.length) {
        const em = document.createElement("div");
        em.style.cssText = "font-size:11.5px;color:var(--fg-muted);padding:4px 0;";
        em.textContent = "Sin reglas activas en esta hoja.";
        list.appendChild(em);
        return;
      }
      rules.forEach((rule, idx) => {
        const row = document.createElement("div");
        row.className = "cond-rule-item";
        const sw = document.createElement("span");
        sw.className = "cond-swatch";
        sw.style.background = rule.color;
        const txt = document.createElement("span");
        txt.style.flex = "1";
        txt.textContent = `${rule.range}: ${rule.op} "${rule.val}"`;
        const del = document.createElement("button");
        del.type = "button";
        del.className = "qat-text-btn";
        del.textContent = "×";
        del.addEventListener("click", () => {
          curSheet().condFormats.splice(idx, 1);
          renderCondRules();
          recalcAndRender();
        });
        row.append(sw, txt, del);
        list.appendChild(row);
      });
    };
    const openCond = () => {
      $("cfRange").value = selRangeText();
      renderCondRules();
      $("condDialog").showModal();
    };
    $("btnCondFmt").addEventListener("click", openCond);
    $("btnCondFmtHome").addEventListener("click", openCond);
    $("btnCondPresetPos").addEventListener("click", () => { $("cfOp").value = "gt"; $("cfVal").value = "0"; $("cfColor").value = "#14532d"; });
    $("btnCondPresetNeg").addEventListener("click", () => { $("cfOp").value = "lt"; $("cfVal").value = "0"; $("cfColor").value = "#7f1d1d"; });
    $("btnCondPresetHigh").addEventListener("click", () => { $("cfOp").value = "gte"; $("cfVal").value = "10000"; $("cfColor").value = "#78350f"; });
    $("btnCondPresetOk").addEventListener("click", () => { $("cfOp").value = "contains"; $("cfVal").value = "Cumplida"; $("cfColor").value = "#1e3a8a"; });
    $("btnAddCond").addEventListener("click", () => {
      const sh = curSheet();
      sh.condFormats = sh.condFormats || [];
      sh.condFormats.push({ range: $("cfRange").value || selRangeText(), op: $("cfOp").value, val: $("cfVal").value, color: $("cfColor").value });
      renderCondRules();
      recalcAndRender();
      toast("Regla condicional agregada");
    });
    $("btnClearCond").addEventListener("click", () => { curSheet().condFormats = []; renderCondRules(); recalcAndRender(); toast("Reglas eliminadas"); });

    $("btnValidation").addEventListener("click", () => $("valDialog").showModal());
    $("btnValidationIns").addEventListener("click", () => $("valDialog").showModal());
    $("btnApplyVal").addEventListener("click", () => {
      const opts = $("valOptionsInput").value.split(",").map((x) => x.trim()).filter(Boolean);
      const s = normSel();
      const sh = curSheet();
      sh.validations = sh.validations || {};
      for (let r = s.r1; r <= s.r2; r++) for (let c = s.c1; c <= s.c2; c++) {
        if (opts.length) sh.validations[refAt(r, c)] = opts;
        else delete sh.validations[refAt(r, c)];
      }
      $("valDialog").close();
      recalcAndRender();
    });

    $("btnImportUrl").addEventListener("click", () => $("urlDialog").showModal());
    $("btnFetchUrl").addEventListener("click", async () => {
      const url = $("urlInput").value.trim();
      if (!url) return;
      const res = await fetch("/api/import/url", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ url }) }).then((r) => r.json());
      if (!res.ok) { toast(res.message || "Error"); return; }
      const newCells = {};
      (res.rows || []).forEach((row, r) => row.forEach((v, c) => { if (v !== "") newCells[refAt(r, c)] = { raw: String(v), style: r === 0 ? { bold: true } : {} }; }));
      state.wb.sheets.push({
        id: `sheet-${Date.now()}`,
        name: `API_${state.wb.sheets.length + 1}`,
        rows: Math.max(60, (res.rows?.length || 20) + 10),
        cols: Math.max(20, (res.rows?.[0]?.length || 10) + 4),
        cells: newCells,
        colWidths: {},
        freezeRow: 1,
        condFormats: [],
        validations: {},
      });
      state.activeSheet = state.wb.sheets.length - 1;
      $("urlDialog").close();
      recalcAndRender();
      toast(res.message);
    });

    // Python Studio
    $("btnOpenPython").addEventListener("click", () => $("pythonDialog").showModal());
    $("pyTemplateSel").addEventListener("change", () => {
      const tpl = $("pyTemplateSel").value;
      if (tpl === "summary") $("pyCodeEditor").value = 'rango = range_values("B2:D5")\nfor i, fila in enumerate(rango, start=2):\n    nums = [x for x in fila if isinstance(x, (int, float))]\n    set_cell(f"E{i}", round(sum(nums), 2), bold=True)\nlog("Totales calculados en E2:E5")';
      else if (tpl === "clean") $("pyCodeEditor").value = 'for i in range(2, 6):\n    set_cell(f"A{i}", str(cell(f"A{i}")).strip().title())\nlog("Textos limpiados en A2:A5")';
      else if (tpl === "report") $("pyCodeEditor").value = 'add_sheet("Resumen_Auto")\nset_cell("A1", "Reporte Generado por Python", sheet="Resumen_Auto", bold=True)\nset_cell("A2", "Total Ventas", sheet="Resumen_Auto")\nset_cell("B2", cell("E6", "Ventas"), sheet="Resumen_Auto", bold=True)\nlog("Hoja Resumen_Auto actualizada")';
    });
    $("btnRunPython").addEventListener("click", async () => {
      pushUndo();
      const res = await fetch("/api/script/run", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ code: $("pyCodeEditor").value, workbook: state.wb, activeSheet: state.activeSheet }),
      }).then((r) => r.json());
      if (res.sheets) state.wb.sheets = res.sheets;
      $("pyConsole").textContent = (res.logs || []).join("\n") + (res.logs?.length ? "\n" : "") + `[${res.ok ? "OK" : "ERROR"}] ${res.message}`;
      recalcAndRender();
    });

    // Header actions
    $("btnNewWb").addEventListener("click", () => {
      pushUndo();
      state.wb = { name: "NuevoLibro", sheets: [{ id: "sheet-1", name: "Hoja1", rows: 80, cols: 26, cells: {}, colWidths: {}, freezeRow: 0, freezeCol: 0, merges: [], charts: [], condFormats: [], validations: {} }] };
      state.activeSheet = 0;
      $("workbookNameInput").value = state.wb.name;
      recalcAndRender();
    });
    $("btnTemplates").addEventListener("click", () => {
      $("btnFileMenu").click();
      document.querySelector('.bs-nav-btn[data-bspane="new"]')?.click();
    });
    document.querySelectorAll(".tpl-pick[data-tpl]").forEach((btn) => {
      btn.addEventListener("click", () => {
        pushUndo();
        const tpl = btn.dataset.tpl;
        if (tpl === "budget") {
          state.wb = {
            name: "Presupuesto_Mensual",
            sheets: [{
              id: "sheet-1",
              name: "Presupuesto",
              rows: 80,
              cols: 26,
              colWidths: { 0: 190, 1: 125, 2: 125, 3: 125, 4: 130 },
              freezeRow: 1,
              freezeCol: 1,
              merges: [],
              condFormats: [],
              validations: {},
              charts: [{ id: `ch-${Date.now()}`, type: "bar", range: "A1:C6", title: "Presupuestado vs Real", x: 560, y: 28, w: 390, h: 245 }],
              cells: {
                A1: { raw: "Categoría", style: { bold: true, bg: "#1c2832" } },
                B1: { raw: "Presupuestado", style: { bold: true, align: "right", bg: "#1c2832" } },
                C1: { raw: "Real", style: { bold: true, align: "right", bg: "#1c2832" } },
                D1: { raw: "Diferencia", style: { bold: true, align: "right", bg: "#1c2832", color: "#34d399" } },
                E1: { raw: "Estado", style: { bold: true, align: "center", bg: "#1c2832" } },
                A2: { raw: "Nómina" }, B2: { raw: "8500", style: { numFmt: "currency" } }, C2: { raw: "8400", style: { numFmt: "currency" } }, D2: { raw: "=B2-C2", style: { numFmt: "currency", bold: true } }, E2: { raw: '=SI(D2>=0,"Bajo control","Excedido")', style: { align: "center" } },
                A3: { raw: "Infraestructura Cloud" }, B3: { raw: "2200", style: { numFmt: "currency" } }, C3: { raw: "2450", style: { numFmt: "currency" } }, D3: { raw: "=B3-C3", style: { numFmt: "currency", bold: true } }, E3: { raw: '=SI(D3>=0,"Bajo control","Excedido")', style: { align: "center" } },
                A4: { raw: "Marketing Digital" }, B4: { raw: "1800", style: { numFmt: "currency" } }, C4: { raw: "1650", style: { numFmt: "currency" } }, D4: { raw: "=B4-C4", style: { numFmt: "currency", bold: true } }, E4: { raw: '=SI(D4>=0,"Bajo control","Excedido")', style: { align: "center" } },
                A5: { raw: "Licencias Software" }, B5: { raw: "950", style: { numFmt: "currency" } }, C5: { raw: "920", style: { numFmt: "currency" } }, D5: { raw: "=B5-C5", style: { numFmt: "currency", bold: true } }, E5: { raw: '=SI(D5>=0,"Bajo control","Excedido")', style: { align: "center" } },
                A6: { raw: "Logística" }, B6: { raw: "1400", style: { numFmt: "currency" } }, C6: { raw: "1380", style: { numFmt: "currency" } }, D6: { raw: "=B6-C6", style: { numFmt: "currency", bold: true } }, E6: { raw: '=SI(D6>=0,"Bajo control","Excedido")', style: { align: "center" } },
                A7: { raw: "TOTAL", style: { bold: true, bg: "#184c35" } },
                B7: { raw: "=SUMA(B2:B6)", style: { bold: true, bg: "#184c35", numFmt: "currency" } },
                C7: { raw: "=SUMA(C2:C6)", style: { bold: true, bg: "#184c35", numFmt: "currency" } },
                D7: { raw: "=SUMA(D2:D6)", style: { bold: true, bg: "#184c35", numFmt: "currency" } },
                E7: { raw: '=CONTAR.SI(E2:E6,"Bajo control")&" / 5 OK"', style: { bold: true, bg: "#184c35", align: "center" } },
              },
            }],
          };
        } else if (tpl === "inventory") {
          state.wb = {
            name: "Inventario_Stock",
            sheets: [{
              id: "sheet-1",
              name: "Inventario",
              rows: 80,
              cols: 26,
              colWidths: { 0: 110, 1: 185, 2: 95, 3: 95, 4: 115, 5: 130 },
              freezeRow: 1,
              freezeCol: 0,
              merges: [],
              condFormats: [],
              validations: {},
              charts: [{ id: `ch-${Date.now()}`, type: "pie", range: "B1:C5", title: "Distribución de Stock", x: 580, y: 28, w: 360, h: 245 }],
              cells: {
                A1: { raw: "SKU", style: { bold: true, bg: "#1c2832" } },
                B1: { raw: "Artículo", style: { bold: true, bg: "#1c2832" } },
                C1: { raw: "Stock", style: { bold: true, align: "right", bg: "#1c2832" } },
                D1: { raw: "Mínimo", style: { bold: true, align: "right", bg: "#1c2832" } },
                E1: { raw: "Costo Unit.", style: { bold: true, align: "right", bg: "#1c2832" } },
                F1: { raw: "Valor Total", style: { bold: true, align: "right", bg: "#1c2832", color: "#34d399" } },
                A2: { raw: "SKU-101" }, B2: { raw: "Router WiFi 6" }, C2: { raw: "42", style: { numFmt: "integer" } }, D2: { raw: "15", style: { numFmt: "integer" } }, E2: { raw: "89.5", style: { numFmt: "currency" } }, F2: { raw: "=C2*E2", style: { numFmt: "currency", bold: true } },
                A3: { raw: "SKU-102" }, B3: { raw: "Switch 24P PoE" }, C3: { raw: "12", style: { numFmt: "integer" } }, D3: { raw: "10", style: { numFmt: "integer" } }, E3: { raw: "240", style: { numFmt: "currency" } }, F3: { raw: "=C3*E3", style: { numFmt: "currency", bold: true } },
                A4: { raw: "SKU-103" }, B4: { raw: "Cámara IP 4K" }, C4: { raw: "65", style: { numFmt: "integer" } }, D4: { raw: "20", style: { numFmt: "integer" } }, E4: { raw: "115", style: { numFmt: "currency" } }, F4: { raw: "=C4*E4", style: { numFmt: "currency", bold: true } },
                A5: { raw: "SKU-104" }, B5: { raw: "UPS 1500VA" }, C5: { raw: "8", style: { numFmt: "integer" } }, D5: { raw: "10", style: { numFmt: "integer" } }, E5: { raw: "195", style: { numFmt: "currency" } }, F5: { raw: "=C5*E5", style: { numFmt: "currency", bold: true } },
                A6: { raw: "TOTALES", style: { bold: true, bg: "#184c35" } }, B6: { raw: '=CONTARA(A2:A5)&" ítems"', style: { bold: true, bg: "#184c35" } }, C6: { raw: "=SUMA(C2:C5)", style: { bold: true, bg: "#184c35", numFmt: "integer" } }, D6: { raw: "", style: { bg: "#184c35" } }, E6: { raw: "=PROMEDIO(E2:E5)", style: { bold: true, bg: "#184c35", numFmt: "currency" } }, F6: { raw: "=SUMA(F2:F5)", style: { bold: true, bg: "#184c35", numFmt: "currency" } },
              },
            }],
          };
        } else {
          state.wb = {
            name: "Factura_Pro",
            sheets: [{
              id: "sheet-1",
              name: "Factura",
              rows: 80,
              cols: 26,
              colWidths: { 0: 210, 1: 95, 2: 120, 3: 130 },
              freezeRow: 0,
              freezeCol: 0,
              merges: [{ r1: 0, c1: 0, r2: 0, c2: 3 }],
              condFormats: [],
              validations: {},
              charts: [],
              cells: {
                A1: { raw: "FACTURA COMERCIAL #001-2026", style: { bold: true, fontSize: 15, bg: "#184c35", align: "center" } },
                A3: { raw: "Descripción", style: { bold: true, bg: "#1c2832" } },
                B3: { raw: "Cant.", style: { bold: true, align: "right", bg: "#1c2832" } },
                C3: { raw: "Precio Unit.", style: { bold: true, align: "right", bg: "#1c2832" } },
                D3: { raw: "Subtotal", style: { bold: true, align: "right", bg: "#1c2832", color: "#34d399" } },
                A4: { raw: "Licencia Aphelio Pro" }, B4: { raw: "5", style: { numFmt: "integer" } }, C4: { raw: "120", style: { numFmt: "currency" } }, D4: { raw: "=B4*C4", style: { numFmt: "currency" } },
                A5: { raw: "Implementación & Soporte" }, B5: { raw: "1", style: { numFmt: "integer" } }, C5: { raw: "450", style: { numFmt: "currency" } }, D5: { raw: "=B5*C5", style: { numFmt: "currency" } },
                A6: { raw: "Capacitación Equipo" }, B6: { raw: "2", style: { numFmt: "integer" } }, C6: { raw: "180", style: { numFmt: "currency" } }, D6: { raw: "=B6*C6", style: { numFmt: "currency" } },
                C8: { raw: "Subtotal", style: { bold: true, align: "right" } }, D8: { raw: "=SUMA(D4:D6)", style: { bold: true, numFmt: "currency" } },
                C9: { raw: "IVA (19%)", style: { bold: true, align: "right" } }, D9: { raw: "=D8*0.19", style: { bold: true, numFmt: "currency" } },
                C10: { raw: "TOTAL", style: { bold: true, align: "right", bg: "#184c35" } }, D10: { raw: "=D8+D9", style: { bold: true, bg: "#184c35", numFmt: "currency" } },
              },
            }],
          };
        }
        state.activeSheet = 0;
        $("workbookNameInput").value = state.wb.name;
        $("templateDialog").close();
        recalcAndRender();
        toast(`Plantilla "${state.wb.name}" cargada`);
      });
    });
    $("btnSaveWb").addEventListener("click", saveWorkbook);
    $("btnOpenWb").addEventListener("click", async () => {
      const data = await fetch("/api/workbooks").then((r) => r.json());
      const box = $("wbListContainer");
      box.replaceChildren();
      if (!(data.workbooks || []).length) {
        box.textContent = "Aún no hay libros guardados. Usa Guardar (Ctrl+S).";
      } else {
        data.workbooks.forEach((w) => {
          const row = document.createElement("div");
          row.className = "wb-item";
          const lbl = document.createElement("span");
          lbl.textContent = w.name;
          const btn = document.createElement("button");
          btn.className = "qat-text-btn strong";
          btn.type = "button";
          btn.textContent = "Abrir";
          btn.addEventListener("click", async () => {
            const loaded = await fetch(`/api/workbooks/${encodeURIComponent(w.name)}`).then((r) => r.json());
            if (loaded.ok && loaded.workbook) {
              state.wb = loaded.workbook;
              state.activeSheet = 0;
              $("workbookNameInput").value = state.wb.name || w.name;
              $("openWbDialog").close();
              recalcAndRender();
            }
          });
          row.append(lbl, btn);
          box.appendChild(row);
        });
      }
      $("openWbDialog").showModal();
    });

    $("importFileInput").addEventListener("change", async (ev) => {
      const file = ev.target.files?.[0];
      if (!file) return;
      if (file.name.toLowerCase().endsWith(".csv")) {
        const txt = await file.text();
        const cells = {};
        const lines = txt.split(/\r?\n/);
        lines.forEach((line, r) => line.split(",").forEach((v, c) => { if (v !== "") cells[refAt(r, c)] = { raw: v.replace(/^"|"$/g, "") }; }));
        state.wb = { name: file.name.replace(/\.csv$/i, ""), sheets: [{ id: "sheet-1", name: "Importado", rows: Math.max(80, lines.length + 10), cols: 26, cells, colWidths: {}, freezeRow: 1, condFormats: [], validations: {} }] };
      } else {
        const buf = await file.arrayBuffer();
        const res = await fetch("/api/import/xlsx", { method: "POST", body: buf }).then((r) => r.json());
        if (!res.ok) { toast(res.error || "Error al importar XLSX"); return; }
        state.wb = res.workbook;
        state.wb.name = file.name.replace(/\.xlsx$/i, "");
      }
      state.activeSheet = 0;
      $("workbookNameInput").value = state.wb.name;
      recalcAndRender();
      toast(`Importado: ${file.name}`);
      ev.target.value = "";
    });

    $("btnExportXlsx").addEventListener("click", exportXlsx);
    $("btnExportCsv").addEventListener("click", exportCsv);
    $("btnPrint").addEventListener("click", () => window.print());

    const toggleTheme = () => {
      const isLight = !document.documentElement.classList.contains("light");
      saveOfficePrefs({ theme: isLight ? "light" : "dark" });
    };
    $("btnTheme").addEventListener("click", toggleTheme);
    $("btnThemeView").addEventListener("click", toggleTheme);

    const addSheet = () => {
      if (state.wb.protected) { toast("Libro protegido · No se pueden añadir hojas"); return; }
      pushUndo();
      state.wb.sheets.push({ id: `sheet-${Date.now()}`, name: `Hoja${state.wb.sheets.length + 1}`, rows: 80, cols: 26, cells: {}, colWidths: {}, freezeRow: 0, freezeCol: 0, merges: [], charts: [], images: [], condFormats: [], validations: {} });
      state.activeSheet = state.wb.sheets.length - 1;
      recalcAndRender();
    };
    $("btnAddSheet").addEventListener("click", addSheet);
    $("btnAddSheetRibbon").addEventListener("click", addSheet);
    $("btnDupSheet").addEventListener("click", () => {
      if (state.wb.protected) { toast("Libro protegido · No se pueden duplicar hojas"); return; }
      pushUndo();
      const copy = JSON.parse(JSON.stringify(curSheet()));
      copy.id = `sheet-${Date.now()}`;
      copy.name = `${copy.name}_copia`;
      state.wb.sheets.splice(state.activeSheet + 1, 0, copy);
      state.activeSheet += 1;
      recalcAndRender();
      toast(`Hoja duplicada: ${copy.name}`);
    });
    $("btnDelSheet").addEventListener("click", () => {
      if (state.wb.protected) { toast("Libro protegido · No se pueden eliminar hojas"); return; }
      if (state.wb.sheets.length <= 1) {
        toast("Debe haber al menos una hoja en el libro");
        return;
      }
      pushUndo();
      const removed = curSheet().name;
      state.wb.sheets.splice(state.activeSheet, 1);
      state.activeSheet = Math.max(0, state.activeSheet - 1);
      recalcAndRender();
      toast(`Hoja eliminada: ${removed}`);
    });

    // Image insert, Data AutoFilter / Subtotals / JSON Export, Review Protection & Comments & Stats
    $("imageFileInput").addEventListener("change", (ev) => {
      const file = ev.target.files?.[0];
      if (!file) return;
      const reader = new FileReader();
      reader.onload = () => {
        const sh = curSheet();
        sh.images = sh.images || [];
        sh.images.push({
          id: `img-${Date.now()}`,
          name: file.name,
          src: String(reader.result || ""),
          x: 520,
          y: 44 + (sh.images.length % 4) * 28,
          w: 280,
          h: 200,
        });
        renderEmbeddedCharts();
        saveWorkbook(true);
        toast(`Imagen insertada: ${file.name}`);
      };
      reader.readAsDataURL(file);
      ev.target.value = "";
    });

    $("btnAutoFilter").addEventListener("click", () => {
      const sh = curSheet();
      if (sh.filterQuery) {
        sh.filterQuery = "";
        recalcAndRender();
        toast("Filtro desactivado");
        return;
      }
      const colName = E.idxToCol(state.sel.c1);
      const q = window.prompt(`Filtrar columna ${colName} (texto o valor a mostrar):`, "");
      if (q && q.trim()) {
        sh.filterCol = state.sel.c1;
        sh.filterQuery = q.trim();
        recalcAndRender();
        toast(`Filtrando ${colName} por "${sh.filterQuery}"`);
      }
    });

    $("btnQuickSubtotals").addEventListener("click", () => {
      const s = normSel();
      pushUndo();
      for (let c = s.c1; c <= s.c2; c++) {
        setCellRaw(s.r2 + 1, c, `=SUBTOTALES(9,${refAt(s.r1, c)}:${refAt(s.r2, c)})`, { bold: true, bg: "#14532d" });
      }
      recalcAndRender();
      toast("Subtotales insertados");
    });

    $("btnExportJson").addEventListener("click", () => {
      const blob = new Blob([JSON.stringify(state.wb, null, 2)], { type: "application/json" });
      const a = document.createElement("a");
      a.href = URL.createObjectURL(blob);
      a.download = `${state.wb.name || "AphelioLibro"}.json`;
      a.click();
      URL.revokeObjectURL(a.href);
      toast("Libro exportado en JSON");
    });

    $("btnProtectSheet").addEventListener("click", () => {
      const sh = curSheet();
      sh.protected = !sh.protected;
      recalcAndRender();
      saveWorkbook(true);
      toast(sh.protected ? `Hoja "${sh.name}" protegida contra edición` : `Hoja "${sh.name}" desprotegida`);
    });

    $("btnProtectWb").addEventListener("click", () => {
      state.wb.protected = !state.wb.protected;
      recalcAndRender();
      saveWorkbook(true);
      toast(state.wb.protected ? "Estructura del libro protegida" : "Libro desprotegido");
    });

    $("btnAddComment").addEventListener("click", () => {
      const sh = curSheet();
      const ref = refAt(state.sel.r1, state.sel.c1);
      sh.cells = sh.cells || {};
      const cur = sh.cells[ref] || { raw: "" };
      const note = window.prompt(`Nota para la celda ${ref}:`, cur.comment || "");
      if (note !== null) {
        cur.comment = note.trim();
        if (!cur.comment) delete cur.comment;
        sh.cells[ref] = cur;
        renderGrid();
        saveWorkbook(true);
        toast(cur.comment ? `Nota guardada en ${ref}` : `Nota eliminada en ${ref}`);
      }
    });

    $("btnDelComment").addEventListener("click", () => {
      const sh = curSheet();
      const ref = refAt(state.sel.r1, state.sel.c1);
      if (sh.cells?.[ref]?.comment) {
        delete sh.cells[ref].comment;
        renderGrid();
        saveWorkbook(true);
        toast(`Nota eliminada de ${ref}`);
      }
    });

    // Categorized Formula Library Popover
    const FORMULA_CATS = {
      math: {
        title: "Matemáticas y Estadística",
        items: [
          { fn: "SUMA(", sig: "SUMA(rango)", desc: "Suma todos los valores numéricos" },
          { fn: "PROMEDIO(", sig: "PROMEDIO(rango)", desc: "Media aritmética" },
          { fn: "SUMAR.SI(", sig: "SUMAR.SI(rango; criterio)", desc: "Suma condicional" },
          { fn: "CONTAR.SI(", sig: "CONTAR.SI(rango; criterio)", desc: "Conteo condicional" },
          { fn: "SUBTOTALES(9,", sig: "SUBTOTALES(cod; rango)", desc: "Subtotal dinámico (9 = Suma, 1 = Promedio)" },
          { fn: "REDOND.MULT(", sig: "REDOND.MULT(num; mult)", desc: "Redondea al múltiplo más cercano" },
          { fn: "MAX(", sig: "MAX(rango)", desc: "Valor máximo del rango" },
          { fn: "MIN(", sig: "MIN(rango)", desc: "Valor mínimo del rango" },
          { fn: "ZSCORE(", sig: "ZSCORE(valor; rango)", desc: "Puntuación Z estadística" },
        ],
      },
      logic: {
        title: "Lógicas y Control",
        items: [
          { fn: "SI(", sig: "SI(condición; si_verdadero; si_falso)", desc: "Evalúa condición lógica" },
          { fn: "SI.ERROR(", sig: "SI.ERROR(valor; alternativa)", desc: "Captura errores (#N/A, #DIV/0!)" },
          { fn: "Y(", sig: "Y(cond1; cond2)", desc: "Verdadero si todas se cumplen" },
          { fn: "O(", sig: "O(cond1; cond2)", desc: "Verdadero si alguna se cumple" },
          { fn: "ES.PAR(", sig: "ES.PAR(num)", desc: "Comprueba si es par" },
          { fn: "ES.IMPAR(", sig: "ES.IMPAR(num)", desc: "Comprueba si es impar" },
        ],
      },
      lookup: {
        title: "Búsqueda y Matrices Dinámicas",
        items: [
          { fn: "BUSCARX(", sig: "BUSCARX(valor; buscar_en; devolver)", desc: "Búsqueda moderna bidireccional" },
          { fn: "BUSCARV(", sig: "BUSCARV(valor; tabla; col; 0)", desc: "Búsqueda vertical clásica" },
          { fn: "INDICE(", sig: "INDICE(matriz; fila; [col])", desc: "Extrae valor por posición" },
          { fn: "COINCIDIR(", sig: "COINCIDIR(valor; rango)", desc: "Devuelve posición de un elemento" },
          { fn: "FILTRAR(", sig: "FILTRAR(rango; criterio)", desc: "Filtra dinámicamente un rango" },
          { fn: "UNICOS(", sig: "UNICOS(rango)", desc: "Extrae valores únicos" },
          { fn: "ORDENAR(", sig: "ORDENAR(rango)", desc: "Ordena un rango dinámicamente" },
        ],
      },
      textdate: {
        title: "Texto y Fecha",
        items: [
          { fn: "CONCATENAR(", sig: "CONCATENAR(t1; t2; ...)", desc: "Une varios textos" },
          { fn: "TEXTOANTES(", sig: "TEXTOANTES(texto; delim)", desc: "Extrae texto antes del delimitador" },
          { fn: "TEXTODESPUES(", sig: "TEXTODESPUES(texto; delim)", desc: "Extrae texto después del delimitador" },
          { fn: "HOY()", sig: "HOY()", desc: "Fecha actual" },
          { fn: "AHORA()", sig: "AHORA()", desc: "Fecha y hora actual" },
          { fn: "DIAS(", sig: "DIAS(fecha_fin; fecha_ini)", desc: "Días transcurridos entre dos fechas" },
          { fn: "SIFECHA(", sig: "SIFECHA(ini; fin; \"D\")", desc: "Diferencia de fechas en días/meses/años" },
        ],
      },
      finance: {
        title: "Finanzas y Negocio",
        items: [
          { fn: "PAGO(", sig: "PAGO(tasa; periodos; monto)", desc: "Cuota periódica de préstamo" },
          { fn: "VNA(", sig: "VNA(tasa; flujo1; ...)", desc: "Valor neto actual" },
          { fn: "TIR(", sig: "TIR(rango_flujos)", desc: "Tasa interna de retorno" },
          { fn: "CAGR(", sig: "CAGR(inicio; fin; periodos)", desc: "Tasa de crecimiento anual compuesta (TCAC)" },
          { fn: "MARGEN(", sig: "MARGEN(ingreso; costo)", desc: "Margen bruto porcentual" },
          { fn: "MARKUP(", sig: "MARKUP(costo; margen)", desc: "Precio de venta objetivo" },
        ],
      },
      pro: {
        title: "Funciones Pro (Exclusivas Aphelio)",
        items: [
          { fn: "SENTIMENT(", sig: "SENTIMENT(texto)", desc: "Clasifica sentimiento: Positivo / Neutral / Negativo" },
          { fn: "SLUGIFY(", sig: "SLUGIFY(texto)", desc: "Convierte texto a slug URL limpio" },
          { fn: "WORDCOUNT(", sig: "WORDCOUNT(texto)", desc: "Cuenta palabras en celda" },
          { fn: "HASH(", sig: "HASH(texto)", desc: "Huella hash hexadecimal única" },
          { fn: "BASE64(", sig: "BASE64(texto)", desc: "Codifica texto a Base64" },
          { fn: "UNBASE64(", sig: "UNBASE64(base64)", desc: "Decodifica Base64 a texto" },
          { fn: "REGEXMATCH(", sig: "REGEXMATCH(texto; patron)", desc: "Valida expresión regular" },
          { fn: "REGEXREPLACE(", sig: "REGEXREPLACE(texto; patron; nuevo)", desc: "Reemplaza con expresión regular" },
          { fn: "JSONGET(", sig: "JSONGET(json; ruta)", desc: "Extrae campo de objeto JSON" },
          { fn: "SPARKLINE(", sig: "SPARKLINE(rango)", desc: "Mini gráfico dentro de la celda" },
          { fn: "RANGEJOIN(", sig: "RANGEJOIN(rango; sep)", desc: "Une valores no vacíos de un rango" },
        ],
      },
    };

    const fnCatMenu = $("fnCatMenu");
    const openFormulaMenu = (anchorEl, initialCat = "all") => {
      let activeCat = initialCat;
      fnCatMenu.replaceChildren();

      const searchIn = document.createElement("input");
      searchIn.type = "search";
      searchIn.className = "fn-cat-search";
      searchIn.placeholder = "Buscar función (ej. BUSCARX, MARGEN, SENTIMENT)...";

      const pillsRow = document.createElement("div");
      pillsRow.className = "fn-cat-pills";
      const listBox = document.createElement("div");

      const catLabels = [
        ["all", "Todas"],
        ["math", "Mat."],
        ["logic", "Lógica"],
        ["lookup", "Búsqueda"],
        ["textdate", "Texto/Fecha"],
        ["finance", "Finanzas"],
        ["pro", "Pro/IA"],
      ];

      const renderItems = () => {
        listBox.replaceChildren();
        const q = searchIn.value.trim().toLowerCase();
        const keys = activeCat === "all" ? Object.keys(FORMULA_CATS) : [activeCat];
        keys.forEach((k) => {
          const cat = FORMULA_CATS[k];
          if (!cat) return;
          cat.items.forEach((it) => {
            if (q && !it.sig.toLowerCase().includes(q) && !it.desc.toLowerCase().includes(q)) return;
            const itemBtn = document.createElement("button");
            itemBtn.type = "button";
            itemBtn.className = "fn-cat-item";
            const sig = document.createElement("div");
            sig.className = "fn-cat-sig mono";
            sig.textContent = it.sig;
            const desc = document.createElement("div");
            desc.className = "fn-cat-desc";
            desc.textContent = it.desc;
            itemBtn.append(sig, desc);
            itemBtn.addEventListener("click", () => {
              fnCatMenu.classList.add("hidden");
              const curVal = $("formulaInput").value;
              $("formulaInput").value = curVal.startsWith("=") && curVal.length > 1 ? `${curVal}${it.fn}` : `=${it.fn}`;
              $("formulaInput").focus();
            });
            listBox.appendChild(itemBtn);
          });
        });
      };

      catLabels.forEach(([key, label]) => {
        const p = document.createElement("button");
        p.type = "button";
        p.className = `fn-cat-pill${key === activeCat ? " active" : ""}`;
        p.textContent = label;
        p.addEventListener("click", (ev) => {
          ev.stopPropagation();
          activeCat = key;
          pillsRow.querySelectorAll(".fn-cat-pill").forEach((el) => el.classList.remove("active"));
          p.classList.add("active");
          renderItems();
        });
        pillsRow.appendChild(p);
      });

      searchIn.addEventListener("input", renderItems);
      fnCatMenu.append(searchIn, pillsRow, listBox);
      renderItems();

      const rect = anchorEl.getBoundingClientRect();
      fnCatMenu.style.left = `${Math.min(window.innerWidth - 375, Math.max(8, rect.left))}px`;
      fnCatMenu.style.top = `${rect.bottom + 6}px`;
      fnCatMenu.classList.remove("hidden");
      setTimeout(() => searchIn.focus(), 0);
    };

    document.querySelectorAll(".fn-cat-btn[data-fcat]").forEach((btn) => {
      btn.addEventListener("click", (ev) => {
        ev.stopPropagation();
        openFormulaMenu(btn, btn.dataset.fcat);
      });
    });
    $("btnFxHelper").addEventListener("click", (ev) => { ev.stopPropagation(); openFormulaMenu($("btnFxHelper"), "all"); });
    $("btnFxQuick").addEventListener("click", (ev) => { ev.stopPropagation(); openFormulaMenu($("btnFxQuick"), "all"); });

    document.addEventListener("click", (ev) => {
      if (!fnCatMenu.classList.contains("hidden") && !fnCatMenu.contains(ev.target) && !ev.target.closest(".fn-cat-btn") && ev.target.id !== "btnFxHelper" && ev.target.id !== "btnFxQuick") {
        fnCatMenu.classList.add("hidden");
      }
    });

    $("btnWbStats").addEventListener("click", () => {
      let cells = 0, formulas = 0, charts = 0, images = 0;
      state.wb.sheets.forEach((s) => {
        const vals = Object.values(s.cells || {});
        cells += vals.filter((v) => v.raw !== "").length;
        formulas += vals.filter((v) => String(v.raw || "").startsWith("=")).length;
        charts += (s.charts || []).length;
        images += (s.images || []).length;
      });
      toast(`Hojas: ${state.wb.sheets.length} · Celdas: ${cells} · Fórmulas: ${formulas} · Gráficos: ${charts} · Imágenes: ${images}`);
    });

    // Extra Ribbon Options: Fill Down / Right, Insert Check / Dash, Transpose, Quick Stats
    $("btnFillDown").addEventListener("click", () => {
      const s = normSel();
      const sh = curSheet();
      if (s.r2 <= s.r1) { toast("Selecciona al menos 2 filas"); return; }
      pushUndo();
      for (let c = s.c1; c <= s.c2; c++) {
        const src = sh.cells?.[refAt(s.r1, c)]?.raw || "";
        for (let r = s.r1 + 1; r <= s.r2; r++) {
          setCellRaw(r, c, src.startsWith("=") ? E.shiftFormulaRefs(src, r - s.r1, 0) : src);
        }
      }
      recalcAndRender();
    });
    $("btnFillRight").addEventListener("click", () => {
      const s = normSel();
      const sh = curSheet();
      if (s.c2 <= s.c1) { toast("Selecciona al menos 2 columnas"); return; }
      pushUndo();
      for (let r = s.r1; r <= s.r2; r++) {
        const src = sh.cells?.[refAt(r, s.c1)]?.raw || "";
        for (let c = s.c1 + 1; c <= s.c2; c++) {
          setCellRaw(r, c, src.startsWith("=") ? E.shiftFormulaRefs(src, 0, c - s.c1) : src);
        }
      }
      recalcAndRender();
    });
    $("btnInsertCheck").addEventListener("click", () => {
      pushUndo();
      setCellRaw(state.sel.r1, state.sel.c1, "✓", { bold: true, align: "center", fg: "#22c55e" });
      recalcAndRender();
    });
    $("btnInsertDash").addEventListener("click", () => {
      pushUndo();
      setCellRaw(state.sel.r1, state.sel.c1, "—", { align: "center" });
      recalcAndRender();
    });
    $("btnTranspose").addEventListener("click", () => {
      const s = normSel();
      const sh = curSheet();
      pushUndo();
      const mat = [];
      for (let r = s.r1; r <= s.r2; r++) {
        const row = [];
        for (let c = s.c1; c <= s.c2; c++) row.push(sh.cells?.[refAt(r, c)] ? { ...sh.cells[refAt(r, c)] } : null);
        mat.push(row);
      }
      for (let r = s.r1; r <= s.r2; r++) for (let c = s.c1; c <= s.c2; c++) delete sh.cells[refAt(r, c)];
      mat.forEach((row, dr) => row.forEach((cellObj, dc) => {
        const ref = refAt(s.r1 + dc, s.c1 + dr);
        if (cellObj) sh.cells[ref] = cellObj;
      }));
      recalcAndRender();
      toast("Rango transpuesto (filas ↔ columnas)");
    });
    $("btnQuickStats").addEventListener("click", () => {
      const s = normSel();
      const rng = `${refAt(s.r1, s.c1)}:${refAt(s.r2, s.c2)}`;
      const rOut = s.r2 + 2;
      pushUndo();
      setCellRaw(rOut, s.c1, "Suma", { bold: true });
      setCellRaw(rOut, s.c1 + 1, `=SUMA(${rng})`, { bold: true });
      setCellRaw(rOut + 1, s.c1, "Promedio", { bold: true });
      setCellRaw(rOut + 1, s.c1 + 1, `=PROMEDIO(${rng})`);
      setCellRaw(rOut + 2, s.c1, "Mínimo", { bold: true });
      setCellRaw(rOut + 2, s.c1 + 1, `=MIN(${rng})`);
      setCellRaw(rOut + 3, s.c1, "Máximo", { bold: true });
      setCellRaw(rOut + 3, s.c1 + 1, `=MAX(${rng})`);
      recalcAndRender();
      toast("Resumen estadístico insertado");
    });

    // Contextual Ribbon: Formato de Imagen
    const patchActiveImg = (fn) => {
      const img = getActiveImageObj();
      if (!img) return;
      fn(img);
      renderEmbeddedCharts();
      selectImage(img.id);
    };
    const attachGalleryHover = (container, applyFn, restoreFn) => {
      let committed = false;
      container.addEventListener("mouseleave", () => {
        if (!committed) restoreFn();
      });
      return {
        preview: (val) => { if (!committed) applyFn(val); },
        commit: (val) => { committed = true; vPop.classList.add("hidden"); applyFn(val); },
      };
    };

    $("btnImgFilterGallery").addEventListener("click", (ev) => {
      ev.stopPropagation();
      const curF = getActiveImageObj()?.filter || "none";
      openVisualPopover($("btnImgFilterGallery"), "Color y Filtros de Imagen", (box) => {
        const grid = document.createElement("div");
        grid.className = "vp-grid cols-4";
        const gh = attachGalleryHover(grid, (val) => patchActiveImg((im) => { im.filter = val; }), () => patchActiveImg((im) => { im.filter = curF; }));
        const filters = [
          ["none", "Original", "linear-gradient(135deg,#22c55e,#3b82f6)"],
          ["gray", "Grises", "linear-gradient(135deg,#94a3b8,#334155)"],
          ["sepia", "Sepia", "linear-gradient(135deg,#d6b384,#785936)"],
          ["vivid", "Vívido", "linear-gradient(135deg,#f43f5e,#f59e0b)"],
          ["vintage", "Vintage", "linear-gradient(135deg,#b45309,#475569)"],
          ["cool", "Frío", "linear-gradient(135deg,#38bdf8,#1e3a8a)"],
          ["dramatic", "Dramático", "linear-gradient(135deg,#e2e8f0,#09090b)"],
          ["invert", "Negativo", "linear-gradient(135deg,#06b6d4,#ec4899)"],
          ["cinema", "Cine", "linear-gradient(135deg,#0f172a,#f59e0b)"],
          ["pastel", "Pastel", "linear-gradient(135deg,#fbcfe8,#bae6fd)"],
          ["warmgold", "Dorado", "linear-gradient(135deg,#fbbf24,#78350f)"],
          ["cyber", "Cyber", "linear-gradient(135deg,#06b6d4,#7c3aed)"],
        ];
        filters.forEach(([val, lbl, grad]) => {
          const btn = document.createElement("button");
          btn.type = "button";
          btn.className = `vp-tile${val === curF ? " active" : ""}`;
          const th = document.createElement("div");
          th.className = "vp-thumb";
          th.style.background = grad;
          const sp = document.createElement("span");
          sp.textContent = lbl;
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
      const curFr = getActiveImageObj()?.frame || "none";
      openVisualPopover($("btnImgFrameGallery"), "Marcos y Estilos Visuales", (box) => {
        const grid = document.createElement("div");
        grid.className = "vp-grid cols-4";
        const gh = attachGalleryHover(grid, (val) => patchActiveImg((im) => { im.frame = val; }), () => patchActiveImg((im) => { im.frame = curFr; }));
        const frames = [
          ["none", "Sin marco", "border:1px dashed rgba(255,255,255,0.2)"],
          ["white", "Blanco", "border:4px solid #ffffff"],
          ["polaroid", "Polaroid", "border:4px solid #ffffff; border-bottom:11px solid #ffffff"],
          ["dark", "Oscuro", "border:4px solid #18181b; outline:1px solid rgba(255,255,255,0.25)"],
          ["accent", "Acento", "border:4px solid var(--accent-bright)"],
          ["double", "Doble", "border:4px double #f8fafc"],
          ["bevel", "Bisel 3D", "border-top:3px solid #e2e8f0;border-left:3px solid #cbd5e1;border-right:3px solid #0f172a;border-bottom:3px solid #020617"],
          ["card", "Tarjeta", "border:1px solid var(--border-strong); padding:4px; border-radius:8px"],
          ["neon", "Neón Cian", "border:2px solid #22d3ee; box-shadow:0 0 8px #22d3ee"],
          ["minimal", "Minimal", "border:1px solid rgba(255,255,255,0.35)"],
          ["vintagecream", "Crema", "border:4px solid #fef3c7"],
          ["insetframe", "Empotrado", "border:3px inset #64748b"],
        ];
        frames.forEach(([val, lbl, css]) => {
          const btn = document.createElement("button");
          btn.type = "button";
          btn.className = `vp-tile${val === curFr ? " active" : ""}`;
          const th = document.createElement("div");
          th.className = "vp-thumb";
          th.style.cssText = css;
          const sp = document.createElement("span");
          sp.textContent = lbl;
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
      const cur = getActiveImageObj();
      const origW = cur?.borderW || 0, origSt = cur?.borderStyle || "solid";
      openVisualPopover($("btnImgBorderGallery"), "Bordes Visuales de Imagen", (box) => {
        const list = document.createElement("div");
        list.className = "vp-list";
        const gh = attachGalleryHover(
          list,
          ([w, st]) => patchActiveImg((im) => { im.borderW = w; im.borderStyle = st; }),
          () => patchActiveImg((im) => { im.borderW = origW; im.borderStyle = origSt; }),
        );
        const lines = [
          [0, "solid", "Sin borde", "0px solid transparent"],
          [1, "solid", "Ultra fino (1px)", "1px solid currentColor"],
          [2, "solid", "Sólido fino (2px)", "2px solid currentColor"],
          [4, "solid", "Sólido medio (4px)", "4px solid currentColor"],
          [8, "solid", "Sólido grueso (8px)", "8px solid currentColor"],
          [12, "solid", "Marco pesado (12px)", "10px solid currentColor"],
          [2, "dashed", "Guiones finos (2px)", "2px dashed currentColor"],
          [4, "dashed", "Guiones gruesos (4px)", "4px dashed currentColor"],
          [4, "dotted", "Punteado (4px)", "3px dotted currentColor"],
          [6, "double", "Doble línea (6px)", "6px double currentColor"],
          [6, "groove", "Relieve Groove (6px)", "6px groove currentColor"],
          [6, "ridge", "Relieve Ridge (6px)", "6px ridge currentColor"],
        ];
        lines.forEach(([w, st, lbl, borderCss]) => {
          const row = document.createElement("button");
          row.type = "button";
          const isAct = origW === w && (w === 0 || origSt === st);
          row.className = `vp-line-row${isAct ? " active" : ""}`;
          const tx = document.createElement("span");
          tx.textContent = lbl;
          const line = document.createElement("div");
          line.className = "vp-line-sample";
          line.style.borderTop = borderCss;
          row.append(tx, line);
          row.addEventListener("mouseenter", () => gh.preview([w, st]));
          row.addEventListener("click", () => gh.commit([w, st]));
          list.appendChild(row);
        });
        box.appendChild(list);
      });
    });

    $("btnImgEffectGallery").addEventListener("click", (ev) => {
      ev.stopPropagation();
      const curEf = getActiveImageObj()?.effect || "none";
      openVisualPopover($("btnImgEffectGallery"), "Efectos de Sombra, Brillo y 3D", (box) => {
        const grid = document.createElement("div");
        grid.className = "vp-grid";
        const gh = attachGalleryHover(grid, (val) => patchActiveImg((im) => { im.effect = val; }), () => patchActiveImg((im) => { im.effect = curEf; }));
        const effects = [
          ["none", "Sin efecto", ""],
          ["shadow-sm", "Sombra suave", "box-shadow: 0 4px 10px rgba(0,0,0,0.6)"],
          ["shadow-lg", "Sombra intensa", "box-shadow: 0 8px 20px rgba(0,0,0,0.85)"],
          ["glow", "Iluminado", "box-shadow: 0 0 12px var(--accent-bright)"],
          ["halowhite", "Halo blanco", "box-shadow: 0 0 12px rgba(255,255,255,0.6)"],
          ["reflect", "Reflejo", "border-bottom: 4px solid rgba(255,255,255,0.22)"],
          ["float3d", "Elevación 3D", "box-shadow: 5px 7px 14px rgba(0,0,0,0.75)"],
          ["vignette", "Viñeta interior", "box-shadow: inset 0 0 14px rgba(0,0,0,0.9)"],
          ["softblur", "Borde suave", "box-shadow: 0 0 10px 3px rgba(15,23,42,0.8)"],
        ];
        effects.forEach(([val, lbl, css]) => {
          const btn = document.createElement("button");
          btn.type = "button";
          btn.className = `vp-tile${val === curEf ? " active" : ""}`;
          const th = document.createElement("div");
          th.className = "vp-thumb";
          th.style.cssText = css;
          const sp = document.createElement("span");
          sp.textContent = lbl;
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
      const curSh = getActiveImageObj()?.shape || "rect";
      openVisualPopover($("btnImgShapeGallery"), "Recortar a Forma Visual", (box) => {
        const grid = document.createElement("div");
        grid.className = "vp-grid cols-4";
        const gh = attachGalleryHover(grid, (val) => patchActiveImg((im) => { im.shape = val; }), () => patchActiveImg((im) => { im.shape = curSh; }));
        const shapes = [
          ["rect", "Rectáng.", '<rect x="3" y="5" width="18" height="14"/>'],
          ["round", "Redond.", '<rect x="3" y="5" width="18" height="14" rx="4"/>'],
          ["pill", "Cápsula", '<rect x="2" y="6" width="20" height="12" rx="6"/>'],
          ["circle", "Círculo", '<circle cx="12" cy="12" r="8"/>'],
          ["diamond", "Rombo", '<polygon points="12,3 21,12 12,21 3,12"/>'],
          ["hex", "Hexág.", '<polygon points="7,4 17,4 21,12 17,20 7,20 3,12"/>'],
          ["oct", "Octág.", '<polygon points="8,3 16,3 21,8 21,16 16,21 8,21 3,16 3,8"/>'],
          ["star", "Estrella", '<polygon points="12,2 15,9 22,9 16,14 18,21 12,17 6,21 8,14 2,9 9,9"/>'],
          ["triangle", "Triáng.", '<polygon points="12,4 21,20 3,20"/>'],
          ["arrow", "Flecha", '<polygon points="3,8 14,8 14,4 21,12 14,20 14,16 3,16"/>'],
          ["parallelogram", "Romboide", '<polygon points="6,5 21,5 18,19 3,19"/>'],
        ];
        shapes.forEach(([val, lbl, svg]) => {
          const btn = document.createElement("button");
          btn.type = "button";
          btn.className = `vp-tile${val === curSh ? " active" : ""}`;
          const sp = document.createElement("span");
          sp.textContent = lbl;
          btn.append(mkSvg(svg), sp);
          btn.addEventListener("mouseenter", () => gh.preview(val));
          btn.addEventListener("click", () => gh.commit(val));
          grid.appendChild(btn);
        });
        box.appendChild(grid);
      });
    });

    $("selImgOpacity").addEventListener("change", () => patchActiveImg((im) => { im.opacity = Number($("selImgOpacity").value); }));
    $("btnImgBlend").addEventListener("click", () => patchActiveImg((im) => { im.blend = !im.blend; }));
    $("inpImgBorderColor").addEventListener("input", () => patchActiveImg((im) => { im.borderColor = $("inpImgBorderColor").value; if (!im.borderW) im.borderW = 4; }));
    $("inpImgBgColor").addEventListener("input", () => patchActiveImg((im) => { im.bgColor = $("inpImgBgColor").value; }));
    $("btnImgBgClear").addEventListener("click", () => patchActiveImg((im) => { im.bgColor = ""; }));
    $("btnImgRotL").addEventListener("click", () => patchActiveImg((im) => { im.rot = ((im.rot || 0) + 270) % 360; }));
    $("btnImgRotR").addEventListener("click", () => patchActiveImg((im) => { im.rot = ((im.rot || 0) + 90) % 360; }));
    $("btnImgFlipH").addEventListener("click", () => patchActiveImg((im) => { im.flipH = !im.flipH; }));
    $("btnImgFlipV").addEventListener("click", () => patchActiveImg((im) => { im.flipV = !im.flipV; }));
    state.imgLockRatio = true;
    $("btnImgLockRatio").addEventListener("click", () => {
      state.imgLockRatio = !state.imgLockRatio;
      $("btnImgLockRatio").classList.toggle("active", state.imgLockRatio);
      $("btnImgLockRatio").setAttribute("aria-pressed", String(state.imgLockRatio));
      $("btnImgLockRatio").textContent = state.imgLockRatio ? "🔒" : "🔓";
    });
    $("inpImgW").addEventListener("change", () => patchActiveImg((im) => {
      const nw = Math.max(40, Math.min(2000, Number($("inpImgW").value) || 280));
      if (state.imgLockRatio && im.w > 0) {
        const nh = Math.max(40, Math.min(2000, Math.round(nw * (im.h / im.w))));
        im.h = nh;
        $("inpImgH").value = String(nh);
      }
      im.w = nw;
      $("inpImgW").value = String(nw);
    }));
    $("inpImgH").addEventListener("change", () => patchActiveImg((im) => {
      const nh = Math.max(40, Math.min(2000, Number($("inpImgH").value) || 200));
      if (state.imgLockRatio && im.h > 0) {
        const nw = Math.max(40, Math.min(2000, Math.round(nh * (im.w / im.h))));
        im.w = nw;
        $("inpImgW").value = String(nw);
      }
      im.h = nh;
      $("inpImgH").value = String(nh);
    }));
    $("selImgWrap").addEventListener("change", () => patchActiveImg((im) => { im.wrap = $("selImgWrap").value; }));
    $("btnImgAlignLeft").addEventListener("click", () => patchActiveImg((im) => { im.x = 56; }));
    $("btnImgAlignCenter").addEventListener("click", () => patchActiveImg((im) => { im.x = Math.max(48, Math.round(($("gridViewport").clientWidth - im.w) / 2)); }));
    $("btnImgAlignRight").addEventListener("click", () => patchActiveImg((im) => { im.x = Math.max(48, $("gridViewport").clientWidth - im.w - 24); }));
    $("btnImgAlignMid").addEventListener("click", () => patchActiveImg((im) => { im.y = Math.max(24, Math.round(($("gridViewport").clientHeight - im.h) / 2) + $("gridViewport").scrollTop); }));
    $("btnImgFront").addEventListener("click", () => patchActiveImg((im) => { im.z = (im.z || 2) + 5; im.wrap = "front"; }));
    $("btnImgBack").addEventListener("click", () => patchActiveImg((im) => { im.z = Math.max(1, (im.z || 2) - 5); }));
    $("btnImgLock").addEventListener("click", () => patchActiveImg((im) => { im.locked = !im.locked; toast(im.locked ? "Posición de imagen bloqueada" : "Imagen desbloqueada"); }));
    $("btnImgAlt").addEventListener("click", () => {
      const img = getActiveImageObj();
      if (!img) return;
      const txt = window.prompt("Pie de foto / Texto alternativo:", img.caption || "");
      if (txt !== null) patchActiveImg((im) => { im.caption = txt.trim(); });
    });
    $("imgReplaceInput").addEventListener("change", (ev) => {
      const file = ev.target.files?.[0];
      if (!file) return;
      const rd = new FileReader();
      rd.onload = () => patchActiveImg((im) => { im.src = String(rd.result || ""); im.origSrc = im.src; im.name = file.name; });
      rd.readAsDataURL(file);
      ev.target.value = "";
    });
    $("btnImgDownload").addEventListener("click", () => {
      const imgObj = getActiveImageObj();
      if (!imgObj) return;
      const im = new Image();
      im.onload = () => {
        const cv = document.createElement("canvas");
        cv.width = im.naturalWidth || imgObj.w;
        cv.height = im.naturalHeight || imgObj.h;
        const c = cv.getContext("2d");
        c.globalAlpha = imgObj.opacity ?? 1;
        c.filter = `brightness(${imgObj.bright ?? 100}%) contrast(${imgObj.contrast ?? 100}%) saturate(${imgObj.sat ?? 100}%) hue-rotate(${imgObj.hue ?? 0}deg) blur(${imgObj.blur ?? 0}px)`;
        c.translate(cv.width / 2, cv.height / 2);
        c.rotate(((imgObj.rot || 0) * Math.PI) / 180);
        c.scale(imgObj.flipH ? -1 : 1, imgObj.flipV ? -1 : 1);
        c.drawImage(im, -cv.width / 2, -cv.height / 2);
        const a = document.createElement("a");
        a.href = cv.toDataURL("image/png");
        a.download = `${(imgObj.name || "imagen").replace(/\.[^.]+$/, "")}_editada.png`;
        a.click();
      };
      im.src = imgObj.src;
    });
    $("btnImgDup").addEventListener("click", () => {
      const img = getActiveImageObj();
      if (!img) return;
      const copy = { ...img, id: `img-${Date.now()}`, x: img.x + 28, y: img.y + 28 };
      curSheet().images.push(copy);
      renderEmbeddedCharts();
      selectImage(copy.id);
    });
    $("btnImgReset").addEventListener("click", () => patchActiveImg((im) => {
      if (im.origSrc) im.src = im.origSrc;
      im.rot = 0; im.flipH = false; im.flipV = false; im.shape = "rect"; im.frame = "none"; im.effect = "none";
      im.borderW = 0; im.borderStyle = "solid"; im.bgColor = ""; im.opacity = 1; im.filter = "none";
      im.blend = false; im.wrap = "front"; im.cropT = 0; im.cropR = 0; im.cropB = 0; im.cropL = 0;
      im.bright = 100; im.contrast = 100; im.sat = 100; im.hue = 0; im.blur = 0; im.caption = ""; im.locked = false;
    }));

    // Horizontal Non-Blocking Image Studio Bar (Adjust / Crop / Remove Background)
    const openImgStudioBar = (mode) => {
      const img = getActiveImageObj();
      if (!img) return;
      $("imgStudioBar").classList.remove("hidden");
      document.querySelectorAll(".isb-tab[data-isb]").forEach((t) => t.classList.toggle("active", t.dataset.isb === mode));
      document.querySelectorAll(".isb-pane").forEach((p) => p.classList.toggle("active", p.id === `isbpane-${mode}`));
      // Sync current image values
      $("rngImgBright").value = img.bright ?? 100; $("lblImgBright").textContent = `${img.bright ?? 100}%`;
      $("rngImgContrast").value = img.contrast ?? 100; $("lblImgContrast").textContent = `${img.contrast ?? 100}%`;
      $("rngImgSat").value = img.sat ?? 100; $("lblImgSat").textContent = `${img.sat ?? 100}%`;
      $("rngImgHue").value = img.hue ?? 0; $("lblImgHue").textContent = `${img.hue ?? 0}°`;
      $("rngImgBlur").value = img.blur ?? 0; $("lblImgBlur").textContent = `${img.blur ?? 0}px`;
      $("rngCropT").value = img.cropT || 0; $("lblCropT").textContent = `${img.cropT || 0}%`;
      $("rngCropR").value = img.cropR || 0; $("lblCropR").textContent = `${img.cropR || 0}%`;
      $("rngCropB").value = img.cropB || 0; $("lblCropB").textContent = `${img.cropB || 0}%`;
      $("rngCropL").value = img.cropL || 0; $("lblCropL").textContent = `${img.cropL || 0}%`;
    };
    document.querySelectorAll(".isb-tab[data-isb]").forEach((t) => {
      t.addEventListener("click", () => openImgStudioBar(t.dataset.isb));
    });
    $("btnCloseImgStudio").addEventListener("click", () => {
      $("imgStudioBar").classList.add("hidden");
      state.eyedropActive = false;
      document.body.classList.remove("eyedrop-active");
      $("btnEyedropImg").classList.remove("active");
    });

    state.removeBgActiveColor = null;
    const runChromaRemove = (hexColor, tolVal) => {
      const imgObj = getActiveImageObj();
      if (!imgObj) return;
      state.removeBgActiveColor = hexColor;
      if (!imgObj.origSrc) imgObj.origSrc = imgObj.src;
      const tr = parseInt(hexColor.slice(1, 3), 16), tg = parseInt(hexColor.slice(3, 5), 16), tb = parseInt(hexColor.slice(5, 7), 16);
      const tol = Number(tolVal) * 2.6;
      const feather = $("chkRemoveFeather").checked;
      const invert = $("chkRemoveInvert").checked;
      const im = new Image();
      im.onload = () => {
        const cv = document.createElement("canvas");
        cv.width = im.naturalWidth;
        cv.height = im.naturalHeight;
        const ctx = cv.getContext("2d");
        ctx.drawImage(im, 0, 0);
        const imgData = ctx.getImageData(0, 0, cv.width, cv.height);
        const d = imgData.data;
        const lo = tol * 0.72, hi = tol * 1.18;
        for (let i = 0; i < d.length; i += 4) {
          const dist = Math.abs(d[i] - tr) + Math.abs(d[i + 1] - tg) + Math.abs(d[i + 2] - tb);
          let alpha = 255;
          if (feather && hi > lo) {
            if (dist <= lo) alpha = 0;
            else if (dist < hi) alpha = Math.round(((dist - lo) / (hi - lo)) * 255);
          } else {
            if (dist <= tol) alpha = 0;
          }
          if (invert) alpha = 255 - alpha;
          d[i + 3] = Math.min(d[i + 3], alpha);
        }
        ctx.putImageData(imgData, 0, 0);
        patchActiveImg((obj) => { obj.src = cv.toDataURL("image/png"); });
      };
      im.src = imgObj.origSrc;
    };

    $("btnImgRemoveBg").addEventListener("click", () => openImgStudioBar("removebg"));
    $("btnEyedropImg").addEventListener("click", () => {
      state.eyedropActive = !state.eyedropActive;
      document.body.classList.toggle("eyedrop-active", state.eyedropActive);
      $("btnEyedropImg").classList.toggle("active", state.eyedropActive);
      if (state.eyedropActive) toast("Haz clic directamente sobre el color de fondo en tu imagen");
    });
    $("btnRemoveBgAuto").addEventListener("click", () => {
      const imgObj = getActiveImageObj();
      if (!imgObj) return;
      if (!imgObj.origSrc) imgObj.origSrc = imgObj.src;
      const im = new Image();
      im.onload = () => {
        const cv = document.createElement("canvas");
        cv.width = im.naturalWidth; cv.height = im.naturalHeight;
        const c = cv.getContext("2d");
        c.drawImage(im, 0, 0);
        const px = c.getImageData(2, 2, 1, 1).data;
        const hex = `#${[px[0], px[1], px[2]].map((v) => v.toString(16).padStart(2, "0")).join("")}`;
        $("inpRemoveBgColor").value = hex;
        runChromaRemove(hex, $("rngRemoveTol").value);
        toast("Fondo detectado por esquina y eliminado");
      };
      im.src = imgObj.origSrc;
    });
    $("rngRemoveTol").addEventListener("input", () => {
      $("lblRemoveTol").textContent = $("rngRemoveTol").value;
      if (state.removeBgActiveColor) runChromaRemove($("inpRemoveBgColor").value, $("rngRemoveTol").value);
    });
    $("chkRemoveFeather").addEventListener("change", () => {
      if (state.removeBgActiveColor) runChromaRemove($("inpRemoveBgColor").value, $("rngRemoveTol").value);
    });
    $("chkRemoveInvert").addEventListener("change", () => {
      if (state.removeBgActiveColor) runChromaRemove($("inpRemoveBgColor").value, $("rngRemoveTol").value);
    });
    $("inpRemoveBgColor").addEventListener("input", () => {
      runChromaRemove($("inpRemoveBgColor").value, $("rngRemoveTol").value);
    });
    $("btnRemoveBgRestore").addEventListener("click", () => {
      state.removeBgActiveColor = null;
      patchActiveImg((im) => { if (im.origSrc) im.src = im.origSrc; });
      toast("Imagen original restaurada");
    });
    $("btnRemoveBgApply").addEventListener("click", () => {
      runChromaRemove($("inpRemoveBgColor").value, $("rngRemoveTol").value);
      toast("Fondo eliminado en transparencia real");
    });

    $("btnImgCrop").addEventListener("click", () => {
      state.cropMode = !state.cropMode;
      $("btnImgCrop").classList.toggle("active", state.cropMode);
      renderEmbeddedCharts();
      if (state.cropMode) {
        openImgStudioBar("crop");
        toast("Modo Recortar activo: arrastra los bordes o esquinas directo en la imagen");
      }
    });
    document.querySelectorAll("[data-aspect]").forEach((b) => {
      b.addEventListener("click", () => {
        const a = b.dataset.aspect;
        patchActiveImg((im) => {
          if (a === "1:1") im.h = im.w;
          else if (a === "16:9") im.h = Math.round(im.w * 9 / 16);
          else if (a === "4:3") im.h = Math.round(im.w * 3 / 4);
        });
      });
    });
    [["rngCropT", "lblCropT", "cropT"], ["rngCropR", "lblCropR", "cropR"], ["rngCropB", "lblCropB", "cropB"], ["rngCropL", "lblCropL", "cropL"]].forEach(([rngId, lblId, key]) => {
      $(rngId).addEventListener("input", () => {
        $(lblId).textContent = `${$(rngId).value}%`;
        patchActiveImg((im) => { im[key] = Number($(rngId).value); });
      });
    });
    $("btnCropReset").addEventListener("click", () => {
      ["rngCropT", "rngCropR", "rngCropB", "rngCropL"].forEach((id) => { $(id).value = 0; });
      ["lblCropT", "lblCropR", "lblCropB", "lblCropL"].forEach((id) => { $(id).textContent = "0%"; });
      patchActiveImg((im) => { im.cropT = 0; im.cropR = 0; im.cropB = 0; im.cropL = 0; });
    });

    $("btnImgAdjust").addEventListener("click", () => openImgStudioBar("adjust"));
    [["rngImgBright", "lblImgBright", "bright", "%"], ["rngImgContrast", "lblImgContrast", "contrast", "%"], ["rngImgSat", "lblImgSat", "sat", "%"], ["rngImgHue", "lblImgHue", "hue", "°"], ["rngImgBlur", "lblImgBlur", "blur", "px"]].forEach(([rngId, lblId, key, unit]) => {
      $(rngId).addEventListener("input", () => {
        $(lblId).textContent = `${$(rngId).value}${unit}`;
        patchActiveImg((im) => { im[key] = Number($(rngId).value); });
      });
    });
    $("btnAdjustReset").addEventListener("click", () => {
      $("rngImgBright").value = 100; $("lblImgBright").textContent = "100%";
      $("rngImgContrast").value = 100; $("lblImgContrast").textContent = "100%";
      $("rngImgSat").value = 100; $("lblImgSat").textContent = "100%";
      $("rngImgHue").value = 0; $("lblImgHue").textContent = "0°";
      $("rngImgBlur").value = 0; $("lblImgBlur").textContent = "0px";
      patchActiveImg((im) => { im.bright = 100; im.contrast = 100; im.sat = 100; im.hue = 0; im.blur = 0; });
    });

    // Backstage Sidebar Navigation & Office Personalization + Layout Edit Mode
    const switchBsPane = (bsKey) => {
      document.querySelectorAll(".bs-nav[data-bs]").forEach((x) => x.classList.remove("active"));
      document.querySelectorAll(".bs-pane").forEach((x) => x.classList.remove("active"));
      document.querySelector(`.bs-nav[data-bs="${bsKey}"]`)?.classList.add("active");
      $(`bspane-${bsKey}`)?.classList.add("active");
    };
    document.querySelectorAll(".bs-nav[data-bs]").forEach((nav) => {
      nav.addEventListener("click", () => switchBsPane(nav.dataset.bs));
    });

    const loadOfficePrefs = () => {
      try { return JSON.parse(localStorage.getItem("aphelio_office_prefs") || "{}"); }
      catch { return {}; }
    };
    const applyOfficePrefs = (prefs) => {
      const root = document.documentElement;
      root.classList.remove("light", "dark", "theme-oled", "theme-slate", "theme-midnight", "theme-forest");
      const th = prefs.theme || "dark";
      if (th === "light") root.classList.add("light");
      else if (th === "oled") root.classList.add("dark", "theme-oled");
      else if (th === "slate") root.classList.add("dark", "theme-slate");
      else if (th === "midnight") root.classList.add("dark", "theme-midnight");
      else if (th === "forest") root.classList.add("dark", "theme-forest");
      else root.classList.add("dark");

      if (prefs.accent) {
        const [acc, bri] = prefs.accent.split("|");
        root.style.setProperty("--accent", acc);
        root.style.setProperty("--accent-bright", th === "light" ? acc : bri);
        root.style.setProperty("--accent-soft", `${acc}26`);
      }
      if (prefs.density) root.style.setProperty("--row-h", `${prefs.density}px`);
      if (prefs.defFont) document.body.style.fontFamily = prefs.defFont;
      if (prefs.showFx !== undefined) $("formulaBar").classList.toggle("hidden", !prefs.showFx);
      if (prefs.showStatus !== undefined) document.querySelector(".statusbar").classList.toggle("hidden", !prefs.showStatus);

      // Layout positioning (order inside .calc-shell)
      const hdr = document.querySelector(".app-header");
      const rib = document.querySelector(".ribbon");
      const fx = $("formulaBar");
      const isb = $("imgStudioBar");
      const ws = document.querySelector(".workspace");
      const st = document.querySelector(".statusbar");
      hdr.style.order = "0";
      const fxPos = prefs.fxPos || "below";
      const ribPos = prefs.ribbonPos || "top";
      const stPos = prefs.statusPos || "bottom";
      rib.style.order = ribPos === "bottom" ? "8" : "2";
      fx.style.order = fxPos === "above" ? "1" : fxPos === "bottom" ? "7" : "3";
      isb.style.order = "4";
      st.style.order = stPos === "top" ? "5" : "9";
      ws.style.order = "6";

      if (prefs.radius) {
        document.querySelectorAll(".rib-lg,.rib-sm,.qat-text-btn,.r-tab,.ribbon-body").forEach((el) => {
          el.style.borderRadius = `${prefs.radius}px`;
        });
      }
    };
    const saveOfficePrefs = (patch) => {
      const next = { ...loadOfficePrefs(), ...patch };
      localStorage.setItem("aphelio_office_prefs", JSON.stringify(next));
      applyOfficePrefs(next);
    };
    applyOfficePrefs(loadOfficePrefs());

    // Layout Edit Mode (drag & drop ribbon tabs + ribbon groups)
    let layoutDragEl = null;
    const setLayoutEditMode = (on) => {
      document.body.classList.toggle("layout-edit-mode", on);
      $("btnLayoutEditToggle").classList.toggle("active", on);
      $("optLayoutEditMode").checked = on;
      document.querySelectorAll(".r-tab[data-rtab], .r-group").forEach((el) => {
        el.draggable = on;
      });
      if (on) toast("Modo Edición activado: arrastra pestañas o grupos de la cinta para moverlos");
    };
    document.querySelector(".ribbon-tabs").addEventListener("dragstart", (ev) => {
      if (!document.body.classList.contains("layout-edit-mode")) return;
      layoutDragEl = ev.target.closest(".r-tab[data-rtab]");
    });
    document.querySelector(".ribbon-tabs").addEventListener("dragover", (ev) => {
      if (layoutDragEl && layoutDragEl.classList.contains("r-tab")) ev.preventDefault();
    });
    document.querySelector(".ribbon-tabs").addEventListener("drop", (ev) => {
      if (!layoutDragEl || !layoutDragEl.classList.contains("r-tab")) return;
      const target = ev.target.closest(".r-tab[data-rtab]");
      if (target && target !== layoutDragEl) {
        target.parentNode.insertBefore(layoutDragEl, target);
      }
      layoutDragEl = null;
    });
    document.querySelector(".ribbon-body").addEventListener("dragstart", (ev) => {
      if (!document.body.classList.contains("layout-edit-mode")) return;
      layoutDragEl = ev.target.closest(".r-group");
    });
    document.querySelector(".ribbon-body").addEventListener("dragover", (ev) => {
      if (layoutDragEl && layoutDragEl.classList.contains("r-group")) ev.preventDefault();
    });
    document.querySelector(".ribbon-body").addEventListener("drop", (ev) => {
      if (!layoutDragEl || !layoutDragEl.classList.contains("r-group")) return;
      const target = ev.target.closest(".r-group");
      if (target && target !== layoutDragEl && target.parentNode === layoutDragEl.parentNode) {
        target.parentNode.insertBefore(layoutDragEl, target);
      }
      layoutDragEl = null;
    });

    $("btnLayoutEditToggle").addEventListener("click", () => setLayoutEditMode(!document.body.classList.contains("layout-edit-mode")));
    $("optLayoutEditMode").addEventListener("change", () => setLayoutEditMode($("optLayoutEditMode").checked));
    $("optRibbonPos").addEventListener("change", () => saveOfficePrefs({ ribbonPos: $("optRibbonPos").value }));
    $("optFxPos").addEventListener("change", () => saveOfficePrefs({ fxPos: $("optFxPos").value }));
    $("optStatusPos").addEventListener("change", () => saveOfficePrefs({ statusPos: $("optStatusPos").value }));
    $("optRadius").addEventListener("change", () => saveOfficePrefs({ radius: Number($("optRadius").value) }));
    $("btnResetLayout").addEventListener("click", () => {
      saveOfficePrefs({ ribbonPos: "top", fxPos: "below", statusPos: "bottom", radius: 7, theme: "dark", accent: "#217346|#33a366" });
      setLayoutEditMode(false);
      toast("Diseño restablecido");
    });

    document.querySelectorAll("[data-otheme]").forEach((btn) => {
      btn.addEventListener("click", () => {
        document.querySelectorAll("[data-otheme]").forEach((x) => x.classList.remove("active"));
        btn.classList.add("active");
        saveOfficePrefs({ theme: btn.dataset.otheme });
      });
    });
    document.querySelectorAll("[data-oaccent]").forEach((btn) => {
      btn.addEventListener("click", () => {
        document.querySelectorAll("[data-oaccent]").forEach((x) => x.classList.remove("active"));
        btn.classList.add("active");
        saveOfficePrefs({ accent: btn.dataset.oaccent });
      });
    });
    $("optUserName").addEventListener("change", () => saveOfficePrefs({ userName: $("optUserName").value }));
    $("optCurrency").addEventListener("change", () => saveOfficePrefs({ currency: $("optCurrency").value }));
    $("optDensity").addEventListener("change", () => saveOfficePrefs({ density: Number($("optDensity").value) }));
    $("optDefFont").addEventListener("change", () => saveOfficePrefs({ defFont: $("optDefFont").value }));
    $("optAutoSave").addEventListener("change", () => saveOfficePrefs({ autoSave: $("optAutoSave").checked }));
    $("optShowFx").addEventListener("change", () => saveOfficePrefs({ showFx: $("optShowFx").checked }));
    $("optShowStatus").addEventListener("change", () => saveOfficePrefs({ showStatus: $("optShowStatus").checked }));

    // File Backstage Menu (Archivo)
    const closeFileDlg = () => $("fileDialog").close();
    $("btnFileMenu").addEventListener("click", async () => {
      let cells = 0, formulas = 0, charts = 0, images = 0;
      state.wb.sheets.forEach((s) => {
        const vals = Object.values(s.cells || {});
        cells += vals.filter((v) => v.raw !== "").length;
        formulas += vals.filter((v) => String(v.raw || "").startsWith("=")).length;
        charts += (s.charts || []).length;
        images += (s.images || []).length;
      });
      $("fileInfoBox").replaceChildren();
      [
        `Libro: ${state.wb.name || "Sin título"} · Hoja activa: ${curSheet().name}`,
        `Hojas: ${state.wb.sheets.length} · Celdas: ${cells} · Fórmulas: ${formulas} · Gráficos: ${charts} · Imágenes: ${images}`,
        `Protección: ${state.wb.protected ? "Libro bloqueado" : curSheet().protected ? "Hoja bloqueada" : "Sin bloqueo"}`,
      ].forEach((line) => {
        const div = document.createElement("div");
        div.textContent = line;
        $("fileInfoBox").appendChild(div);
      });
      $("inpMetaAuthor").value = state.wb.author || loadOfficePrefs().userName || "";
      $("inpMetaCompany").value = state.wb.company || "";

      const listEl = $("bsOpenList");
      listEl.replaceChildren();
      try {
        const data = await fetch("/api/workbooks").then((r) => r.json());
        if (!(data.workbooks || []).length) {
          const empty = document.createElement("div");
          empty.className = "file-info-card";
          empty.textContent = "Aún no hay libros guardados. Usa Guardar (Ctrl+S).";
          listEl.appendChild(empty);
        } else {
          data.workbooks.forEach((w) => {
            const row = document.createElement("button");
            row.type = "button";
            row.className = "bs-row-btn";
            const info = document.createElement("div");
            const st = document.createElement("strong");
            st.textContent = w.name;
            const sp = document.createElement("span");
            sp.textContent = "Abrir libro guardado localmente";
            info.append(st, sp);
            row.appendChild(info);
            row.addEventListener("click", async () => {
              const loaded = await fetch(`/api/workbooks/${encodeURIComponent(w.name)}`).then((r) => r.json());
              if (loaded.ok && loaded.workbook) {
                state.wb = loaded.workbook;
                state.activeSheet = 0;
                $("workbookNameInput").value = state.wb.name || w.name;
                closeFileDlg();
                recalcAndRender();
              }
            });
            listEl.appendChild(row);
          });
        }
      } catch { /* ignore */ }
      $("fileDialog").showModal();
    });
    $("btnFileNew").addEventListener("click", () => { closeFileDlg(); $("btnNewWb").click(); });
    $("btnFileTemplates").addEventListener("click", () => switchBsPane("new"));
    $("btnFileGoOptions").addEventListener("click", () => switchBsPane("options"));
    $("btnFileOpen").addEventListener("click", () => switchBsPane("open"));
    $("btnFileImport").addEventListener("click", () => { closeFileDlg(); $("importFileInput").click(); });
    $("btnFileImport2").addEventListener("click", () => { closeFileDlg(); $("importFileInput").click(); });
    $("btnFileApi").addEventListener("click", () => { closeFileDlg(); $("btnImportUrl").click(); });
    $("btnFileApi2").addEventListener("click", () => { closeFileDlg(); $("btnImportUrl").click(); });
    $("btnFileSave").addEventListener("click", () => { closeFileDlg(); saveWorkbook(); });
    const buildCsvString = () => {
      const sh = curSheet();
      let maxR = 0, maxC = 0;
      Object.keys(sh.cells || {}).forEach((ref) => {
        const p = E.parseCellRef(ref);
        if (p) { maxR = Math.max(maxR, p.row); maxC = Math.max(maxC, p.col); }
      });
      const lines = [];
      for (let r = 0; r <= maxR; r++) {
        const cols = [];
        for (let c = 0; c <= maxC; c++) {
          const v = String(sh.cells?.[refAt(r, c)]?.val ?? "");
          cols.push(v.includes(",") || v.includes('"') ? `"${v.replace(/"/g, '""')}"` : v);
        }
        lines.push(cols.join(","));
      }
      return lines.join("\n");
    };
    const buildHtmlReportString = () => {
      const sh = curSheet();
      const rowsHtml = [];
      for (let r = 0; r < 60; r++) {
        const tds = [];
        let has = false;
        for (let c = 0; c < 20; c++) {
          const val = formatDisplayValue(sh.cells?.[refAt(r, c)]);
          if (val) has = true;
          tds.push(`<td style="border:1px solid #ccc;padding:4px 8px;">${val}</td>`);
        }
        if (has) rowsHtml.push(`<tr>${tds.join("")}</tr>`);
      }
      return `<!doctype html><html><meta charset="utf-8"><title>${state.wb.name}</title><body style="font-family:sans-serif"><h2>${state.wb.name} - ${sh.name}</h2><table style="border-collapse:collapse">${rowsHtml.join("")}</table></body></html>`;
    };

    let saveAsParentDir = "";
    const loadSaveAsDir = async (dirPath = "") => {
      const url = `/api/fs/list${dirPath ? `?path=${encodeURIComponent(dirPath)}` : ""}`;
      const data = await fetch(url).then((r) => r.json());
      if (!data.ok) return;
      saveAsParentDir = data.parent || "";
      $("inpSaveAsDir").value = data.path;
      $("btnSaveAsUp").disabled = !saveAsParentDir;

      const placesEl = $("saveAsPlaces");
      placesEl.replaceChildren();
      (data.places || []).forEach((pl) => {
        const b = document.createElement("button");
        b.type = "button";
        b.className = `saveas-place-btn${pl.path === data.path ? " active" : ""}`;
        const ico = pl.name === "Inicio" ? "🏠" : pl.name === "Escritorio" ? "🖥" : pl.name === "Descargas" ? "⬇" : pl.name.includes("Aphelio") ? "📊" : "📄";
        b.textContent = `${ico} ${pl.name}`;
        b.addEventListener("click", () => loadSaveAsDir(pl.path));
        placesEl.appendChild(b);
      });

      const entriesEl = $("saveAsEntries");
      entriesEl.replaceChildren();
      if (!(data.entries || []).length) {
        const empty = document.createElement("div");
        empty.className = "saveas-entry-meta";
        empty.style.padding = "14px";
        empty.textContent = "Carpeta vacía";
        entriesEl.appendChild(empty);
      } else {
        data.entries.forEach((ent) => {
          const row = document.createElement("button");
          row.type = "button";
          row.className = `saveas-entry${ent.is_dir ? " is-dir" : ""}`;
          const left = document.createElement("div");
          left.className = "saveas-entry-left";
          const ic = document.createElement("span");
          ic.textContent = ent.is_dir ? "📁" : ent.name.endsWith(".xlsx") ? "📗" : ent.name.endsWith(".csv") ? "📄" : "📝";
          const nm = document.createElement("span");
          nm.className = "saveas-entry-name";
          nm.textContent = ent.name;
          left.append(ic, nm);
          const meta = document.createElement("span");
          meta.className = "saveas-entry-meta";
          meta.textContent = ent.is_dir ? "Carpeta" : `${Math.max(1, Math.round(ent.size / 1024))} KB`;
          row.append(left, meta);
          row.addEventListener("click", () => {
            if (ent.is_dir) {
              loadSaveAsDir(`${data.path.replace(/\/$/, "")}/${ent.name}`);
            } else {
              $("inpSaveAsName").value = ent.name.replace(/\.(xlsx|csv|json|html)$/i, "");
            }
          });
          entriesEl.appendChild(row);
        });
      }
    };

    $("btnSaveAsUp").addEventListener("click", () => {
      if (saveAsParentDir) loadSaveAsDir(saveAsParentDir);
    });
    $("inpSaveAsDir").addEventListener("keydown", (ev) => {
      if (ev.key === "Enter") {
        ev.preventDefault();
        loadSaveAsDir($("inpSaveAsDir").value.trim());
      }
    });
    $("btnSaveAsMkdirToggle").addEventListener("click", () => {
      $("saveAsMkdirRow").classList.toggle("hidden");
      $("inpSaveAsNewFolder").value = "";
      $("inpSaveAsNewFolder").focus();
    });
    $("btnSaveAsMkdirCancel").addEventListener("click", () => $("saveAsMkdirRow").classList.add("hidden"));
    $("btnSaveAsMkdirCreate").addEventListener("click", async () => {
      const name = $("inpSaveAsNewFolder").value.trim();
      if (!name) return;
      const res = await fetch("/api/fs/mkdir", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ path: $("inpSaveAsDir").value, name }),
      }).then((r) => r.json());
      if (res.ok) {
        $("saveAsMkdirRow").classList.add("hidden");
        loadSaveAsDir(res.path);
        toast(`Carpeta "${name}" creada`);
      } else {
        toast(res.error || "No se pudo crear la carpeta");
      }
    });

    $("btnFileSaveAs").addEventListener("click", async () => {
      $("inpSaveAsName").value = state.wb.name || "MiLibro";
      $("selSaveAsFmt").value = "xlsx";
      $("saveAsMkdirRow").classList.add("hidden");
      $("saveAsDialog").showModal();
      await loadSaveAsDir($("inpSaveAsDir").value || "");
    });
    $("btnSaveAsConfirm").addEventListener("click", async () => {
      const nextName = $("inpSaveAsName").value.trim();
      const targetDir = $("inpSaveAsDir").value.trim();
      if (!nextName) { toast("Escribe un nombre para el archivo"); return; }
      const ext = $("selSaveAsFmt").value;
      const baseName = nextName.replace(/\.(xlsx|csv|json|html)$/i, "");
      state.wb.name = baseName;
      $("workbookNameInput").value = baseName;

      let textContent = "";
      if (ext === "csv") textContent = buildCsvString();
      else if (ext === "json") textContent = JSON.stringify(state.wb, null, 2);
      else if (ext === "html") textContent = buildHtmlReportString();

      const res = await fetch("/api/fs/save", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ dir: targetDir, filename: baseName, ext, workbook: state.wb, textContent }),
      }).then((r) => r.json());

      if (res.ok) {
        saveWorkbook(true);
        $("saveAsDialog").close();
        closeFileDlg();
        toast(`Guardado en: ${res.savedPath}`);
      } else {
        toast(res.error || "Error al guardar el archivo");
      }
    });
    $("btnFileExportXlsx").addEventListener("click", () => { closeFileDlg(); $("btnExportXlsx").click(); });
    $("btnFileExportCsv").addEventListener("click", () => { closeFileDlg(); $("btnExportCsv").click(); });
    $("btnFileExportJson").addEventListener("click", () => { closeFileDlg(); $("btnExportJson").click(); });
    $("btnFileExportHtml").addEventListener("click", () => {
      const sh = curSheet();
      const rowsHtml = [];
      for (let r = 0; r < 40; r++) {
        const tds = [];
        let has = false;
        for (let c = 0; c < 15; c++) {
          const val = formatDisplayValue(sh.cells?.[refAt(r, c)]);
          if (val) has = true;
          tds.push(`<td style="border:1px solid #ccc;padding:4px 8px;">${val}</td>`);
        }
        if (has) rowsHtml.push(`<tr>${tds.join("")}</tr>`);
      }
      const doc = `<!doctype html><html><meta charset="utf-8"><title>${state.wb.name}</title><body style="font-family:sans-serif"><h2>${state.wb.name} - ${sh.name}</h2><table style="border-collapse:collapse">${rowsHtml.join("")}</table></body></html>`;
      const a = document.createElement("a");
      a.href = URL.createObjectURL(new Blob([doc], { type: "text/html" }));
      a.download = `${state.wb.name || "Reporte"}.html`;
      a.click();
    });
    $("btnFilePrint").addEventListener("click", () => { closeFileDlg(); $("btnPrint").click(); });
    const loadPrinters = async () => {
      try {
        const data = await fetch("/api/printers").then((r) => r.json());
        const sel = $("selPrintDest");
        const prev = sel.value;
        sel.replaceChildren();
        const pdfOpt = document.createElement("option");
        pdfOpt.value = "pdf";
        pdfOpt.textContent = "📄 Guardar como PDF (Aphelio PDF)";
        sel.appendChild(pdfOpt);
        (data.printers || []).forEach((p) => {
          const opt = document.createElement("option");
          opt.value = p.name;
          opt.dataset.status = p.status;
          opt.textContent = `🖨 ${p.label} (${p.status})${p.is_default ? " ★" : ""}`;
          sel.appendChild(opt);
        });
        if ([...sel.options].some((o) => o.value === prev)) sel.value = prev;
        const chosen = sel.selectedOptions[0];
        $("lblPrinterStatus").textContent = chosen?.value === "pdf"
          ? `PDF listo · ${(data.printers || []).length} impresora(s) detectada(s)`
          : `${chosen?.textContent || "Impresora"} · Lista para imprimir`;
      } catch {
        $("lblPrinterStatus").textContent = "Exportación PDF disponible";
      }
    };
    $("btnRefreshPrinters").addEventListener("click", loadPrinters);
    $("selPrintDest").addEventListener("change", () => {
      const chosen = $("selPrintDest").selectedOptions[0];
      $("lblPrinterStatus").textContent = chosen?.value === "pdf" ? "Exportación a PDF lista" : `${chosen?.textContent} · Seleccionada`;
    });
    loadPrinters();

    document.querySelectorAll(".print-preset-chip[data-ppreset]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const p = btn.dataset.ppreset;
        if (p === "exec") {
          $("selPrintOrient").value = "portrait"; $("selPrintMargins").value = "15mm"; $("selPrintScale").value = "fit";
          $("selPrintQuality").value = "color"; $("chkPrintGrid").checked = true; $("chkPrintPageHf").checked = true;
        } else if (p === "wide") {
          $("selPrintOrient").value = "landscape"; $("selPrintMargins").value = "6mm"; $("selPrintScale").value = "fit";
          $("selPrintQuality").value = "color"; $("chkPrintGrid").checked = true; $("chkPrintPageHf").checked = true;
        } else if (p === "draft") {
          $("selPrintOrient").value = "portrait"; $("selPrintMargins").value = "6mm"; $("selPrintScale").value = "0.85";
          $("selPrintQuality").value = "draft"; $("chkPrintGrid").checked = true; $("chkPrintPageHf").checked = false;
        } else {
          $("selPrintOrient").value = "portrait"; $("selPrintMargins").value = "15mm"; $("selPrintScale").value = "fit";
          $("selPrintQuality").value = "color"; $("chkPrintGrid").checked = false; $("chkPrintPageHf").checked = false;
        }
        updatePrintConfig();
        toast(`Perfil "${btn.textContent}" aplicado`);
      });
    });

    const renderPrintPreview = () => {
      const sh = curSheet();
      const orient = $("selPrintOrient").value === "landscape" ? "landscape" : "portrait";
      const margins = $("selPrintMargins").value || "15mm";
      const scaleMode = $("selPrintScale").value || "fit";
      const showGrid = $("chkPrintGrid").checked;
      const showHdrs = $("chkPrintHeaders").checked;
      const showHf = $("chkPrintPageHf").checked;
      const showCharts = $("chkPrintCharts").checked;
      const centerH = $("chkPrintCenterH").checked;
      const centerV = $("chkPrintCenterV").checked;
      const quality = $("selPrintQuality").value || "color";
      const wm = $("inpPrintWatermark").value.trim();
      const area = $("selPrintArea").value;
      const zoomPct = Number($("rngPrintZoom").value || 100) / 100;

      const paperEl = $("printPaperSheet");
      paperEl.classList.toggle("landscape", orient === "landscape");
      paperEl.classList.toggle("bw", quality === "bw");
      paperEl.classList.toggle("draft", quality === "draft");
      paperEl.classList.toggle("center-h", centerH);
      paperEl.classList.toggle("center-v", centerV);
      paperEl.style.transform = `scale(${zoomPct})`;
      const padMap = { "0mm": "4px", "6mm": "8px", "15mm": "16px", "25mm": "24px" };
      paperEl.style.padding = padMap[margins] || "16px";
      $("printWatermarkEl").textContent = wm;

      const hdrEl = $("printPaperHdr");
      const ftrEl = $("printPaperFtr");
      hdrEl.classList.toggle("hidden", !showHf);
      ftrEl.classList.toggle("hidden", !showHf);
      if (showHf) {
        hdrEl.textContent = $("inpPrintHeaderText").value.trim() || `${state.wb.name || "Libro"} — ${sh.name}`;
        ftrEl.textContent = $("inpPrintFooterText").value.trim() || `Aphelio Calc · ${new Date().toLocaleDateString("es-CO")} · Pág. 1`;
      }

      let r1 = 0, c1 = 0, r2 = 0, c2 = 0;
      if (area === "selection") {
        const s = normSel();
        ({ r1, c1, r2, c2 } = s);
      } else {
        Object.keys(sh.cells || {}).forEach((ref) => {
          if (String(sh.cells[ref]?.raw || "") === "") return;
          const p = E.parseCellRef(ref);
          if (p) { r2 = Math.max(r2, p.row); c2 = Math.max(c2, p.col); }
        });
        r2 = Math.min(28, Math.max(4, r2));
        c2 = Math.min(10, Math.max(3, c2));
      }

      const numCols = c2 - c1 + 1 + (showHdrs ? 1 : 0);
      const effectiveScale = scaleMode === "fit" ? Math.min(1, Math.max(0.52, (orient === "landscape" ? 7.5 : 5.2) / Math.max(1, numCols))) : Number(scaleMode);

      const bodyEl = $("printPaperBody");
      bodyEl.replaceChildren();
      bodyEl.style.transform = `scale(${effectiveScale})`;
      bodyEl.style.width = `${Math.round(100 / effectiveScale)}%`;

      const tbl = document.createElement("table");
      tbl.className = `print-mini-table${showGrid ? " with-grid" : ""}`;
      if (showHdrs) {
        const thead = document.createElement("thead");
        const tr = document.createElement("tr");
        const corner = document.createElement("th");
        corner.className = "pm-hdr";
        tr.appendChild(corner);
        for (let c = c1; c <= c2; c++) {
          const th = document.createElement("th");
          th.className = "pm-hdr";
          th.textContent = E.idxToCol(c);
          tr.appendChild(th);
        }
        thead.appendChild(tr);
        tbl.appendChild(thead);
      }

      const tbody = document.createElement("tbody");
      for (let r = r1; r <= r2; r++) {
        const tr = document.createElement("tr");
        if (showHdrs) {
          const rh = document.createElement("th");
          rh.className = "pm-hdr";
          rh.textContent = String(r + 1);
          tr.appendChild(rh);
        }
        for (let c = c1; c <= c2; c++) {
          const td = document.createElement("td");
          const cell = sh.cells?.[refAt(r, c)];
          td.textContent = formatDisplayValue(cell);
          if (cell?.style?.bold) td.style.fontWeight = "700";
          if (cell?.style?.bg) td.style.background = cell.style.bg;
          if (cell?.style?.fg) td.style.color = cell.style.fg;
          tr.appendChild(td);
        }
        tbody.appendChild(tr);
      }
      tbl.appendChild(tbody);
      bodyEl.appendChild(tbl);

      if (showCharts) {
        document.querySelectorAll(".chart-float canvas").forEach((cv) => {
          const img = document.createElement("img");
          img.className = "print-mini-chart-img";
          img.src = cv.toDataURL("image/png");
          bodyEl.appendChild(img);
        });
        (sh.images || []).forEach((imObj) => {
          if (!imObj.src) return;
          const img = document.createElement("img");
          img.className = "print-mini-chart-img";
          img.src = imObj.src;
          bodyEl.appendChild(img);
        });
      }
      const dimsMap = { A4: "210 × 297 mm", letter: "216 × 279 mm", legal: "216 × 356 mm", A3: "297 × 420 mm" };
      const paperKey = $("selPrintPaper").value || "A4";
      $("lblPrintDims").textContent = `${dimsMap[paperKey] || "210 × 297 mm"} · ${orient === "landscape" ? "Horizontal" : "Vertical"} · Guías de margen visibles`;
    };

    const updatePrintConfig = () => {
      const orient = $("selPrintOrient").value === "landscape" ? "landscape" : "portrait";
      const paper = $("selPrintPaper").value || "A4";
      const margins = $("selPrintMargins").value || "15mm";
      const scaleVal = $("selPrintScale").value || "fit";
      const scaleCss = scaleVal === "fit" ? "0.85" : scaleVal;
      const showHdrs = $("chkPrintHeaders").checked;
      const quality = $("selPrintQuality").value || "color";
      const showCharts = $("chkPrintCharts").checked;

      let st = document.getElementById("dynamicPrintStyle");
      if (!st) {
        st = document.createElement("style");
        st.id = "dynamicPrintStyle";
        document.head.appendChild(st);
      }
      st.textContent = `@media print {
        @page { size: ${paper} ${orient}; margin: ${margins}; }
        .grid-viewport { zoom: ${scaleCss}; }
        ${!showHdrs ? ".col-header-strip, .row-hdr, .corner-hdr { display: none !important; }" : ""}
        ${!showCharts ? ".charts-layer { display: none !important; }" : ""}
        ${quality === "bw" ? ".sheet-table, .charts-layer { filter: grayscale(100%) contrast(1.1); }" : quality === "draft" ? ".sheet-table, .charts-layer { opacity: 0.78; }" : ""}
      }`;
      $("printPreviewSummary").textContent = `${paper} · ${orient === "landscape" ? "Horizontal" : "Vertical"} · Márgenes ${margins} · ${scaleVal === "fit" ? "Auto" : `${Math.round(Number(scaleVal) * 100)}%`}`;
      renderPrintPreview();
    };
    ["selPrintDest", "selPrintOrient", "selPrintPaper", "selPrintMargins", "selPrintScale", "selPrintArea", "selPrintCollate", "selPrintQuality", "chkPrintGrid", "chkPrintHeaders", "chkPrintPageHf", "chkPrintCharts", "chkPrintRepeatHdr", "chkPrintCenterH", "chkPrintCenterV", "inpPrintCopies"].forEach((id) => {
      $(id).addEventListener("change", updatePrintConfig);
    });
    ["inpPrintWatermark", "inpPrintHeaderText", "inpPrintFooterText"].forEach((id) => {
      $(id).addEventListener("input", renderPrintPreview);
    });
    $("rngPrintZoom").addEventListener("input", () => {
      $("lblPrintZoom").textContent = `${$("rngPrintZoom").value}%`;
      renderPrintPreview();
    });
    document.querySelector('.bs-nav-btn[data-bspane="print"]')?.addEventListener("click", renderPrintPreview);
    updatePrintConfig();
    $("chkPrintGrid").addEventListener("change", () => {
      $("sheetTable").classList.toggle("no-gridlines", !$("chkPrintGrid").checked);
    });
    $("inpMetaAuthor").addEventListener("change", () => { state.wb.author = $("inpMetaAuthor").value; });
    $("inpMetaCompany").addEventListener("change", () => { state.wb.company = $("inpMetaCompany").value; });
    $("btnFileProtectSheet").addEventListener("click", () => { $("btnProtectSheet").click(); });
    $("btnFileProtectWb").addEventListener("click", () => { $("btnProtectWb").click(); });
    $("btnFileClearNotes").addEventListener("click", () => {
      const sh = curSheet();
      Object.values(sh.cells || {}).forEach((c) => { delete c.comment; });
      renderGrid();
      toast("Notas eliminadas de la hoja actual");
    });
    $("btnFileFullscreen").addEventListener("click", () => { closeFileDlg(); $("btnFullscreen").click(); });

    // Backstage 24 Excel-Grade Visual Templates Studio
    const EXCEL_TEMPLATES = [
      {
        id: "blank", cat: "Todas", color: "#334155", title: "Libro en blanco",
        desc: "Hoja de cálculo limpia lista para empezar desde cero.",
        headers: ["A", "B", "C", "D"],
        rows: [["", "", "", ""], ["", "", "", ""], ["", "", "", ""]],
      },
      {
        id: "invoice", cat: "Negocios", color: "#0284c7", title: "Factura Comercial Pro",
        desc: "Encabezado de empresa, cliente, detalle de ítems, Subtotal, IVA 19% y Total.",
        headers: ["Descripción", "Cant.", "Precio Unit.", "Importe"],
        rows: [
          ["Consultoría ERP Mensual", "2", { raw: "850", fmt: "currency" }, { raw: "=B4*C4", fmt: "currency" }],
          ["Licencia Aphelio Cloud", "5", { raw: "120", fmt: "currency" }, { raw: "=B5*C5", fmt: "currency" }],
          ["Soporte Prioritario 24/7", "1", { raw: "350", fmt: "currency" }, { raw: "=B6*C6", fmt: "currency" }],
          ["SUBTOTAL", "", "", { raw: "=SUMA(D4:D6)", fmt: "currency", bold: true }],
          ["IVA (19%)", "", "", { raw: "=D7*0.19", fmt: "currency" }],
          ["TOTAL A PAGAR", "", "", { raw: "=D7+D8", fmt: "currency", bold: true }],
        ],
        banner: "FACTURA DE VENTA N° 1042 · EMPRESA S.A.S.",
        metaRow: ["Facturar a: Cliente Corporativo", "NIT: 900.451.220", "Fecha: 2026-12-01", "Vence: 30 días"],
      },
      {
        id: "receipt", cat: "Negocios", color: "#0f766e", title: "Recibo de Ventas",
        desc: "Comprobante de caja con método de pago, ítems vendidos y total recibido.",
        headers: ["Código", "Concepto", "Cant.", "Total"],
        rows: [
          ["RV-01", "Impresora Kyocera MA5500", "1", { raw: "1450", fmt: "currency" }],
          ["RV-02", "Tóner Original Negro", "2", { raw: "180", fmt: "currency" }],
          ["RV-03", "Resma Papel Carta x500", "4", { raw: "28", fmt: "currency" }],
          ["TOTAL RECIBIDO", "", "", { raw: "=SUMA(D4:D6)", fmt: "currency", bold: true }],
        ],
        banner: "RECIBO DE VENTAS N° 00891",
        metaRow: ["Recibido de: Distribuidora Norte", "Pago: Transferencia", "Caja: Principal", "Estado: Pagado"],
      },
      {
        id: "inventory", cat: "Negocios", color: "#15803d", title: "Lista de Inventario",
        desc: "Control de bodega con ubicación, stock mínimo, alerta SI() y valorización.",
        headers: ["SKU", "Artículo", "Ubicación", "Stock", "Mín.", "Estado"],
        rows: [
          ["INV-01", "Laptops ROG 16\"", "Estante A1", "14", "5", '=SI(D4<=E4;"Reponer";"Óptimo")'],
          ["INV-02", "Monitores 27\" 144Hz", "Estante A2", "4", "6", '=SI(D5<=E5;"Reponer";"Óptimo")'],
          ["INV-03", "Teclados Mecánicos", "Estante B1", "28", "10", '=SI(D6<=E6;"Reponer";"Óptimo")'],
          ["INV-04", "Sillas Ergonómicas", "Bodega Sur", "3", "4", '=SI(D7<=E7;"Reponer";"Óptimo")'],
          ["TOTAL UNIDADES", "", "", { raw: "=SUMA(D4:D7)", bold: true }, "", ""],
        ],
        banner: "LISTA DE INVENTARIO GENERAL DE BODEGA",
        metaRow: ["Bodega: Central", "Responsable: Logística", "Total Ítems: 4", "Revisión: Mensual"],
      },
      {
        id: "pnl", cat: "Finanzas", color: "#1d4ed8", title: "Balance de Pérdidas y Ganancias",
        desc: "Estado de resultados comparando período anterior, presupuesto y real.",
        headers: ["Cuenta", "Anterior", "Presupuesto", "Real", "Variación"],
        rows: [
          ["Ingresos por Ventas", { raw: "48000", fmt: "currency" }, { raw: "52000", fmt: "currency" }, { raw: "56400", fmt: "currency" }, { raw: "=D4-C4", fmt: "currency" }],
          ["Ingresos por Servicios", { raw: "14500", fmt: "currency" }, { raw: "16000", fmt: "currency" }, { raw: "18200", fmt: "currency" }, { raw: "=D5-C5", fmt: "currency" }],
          ["Costo de Ventas", { raw: "19000", fmt: "currency" }, { raw: "20500", fmt: "currency" }, { raw: "21100", fmt: "currency" }, { raw: "=D6-C6", fmt: "currency" }],
          ["Gastos Operativos", { raw: "11200", fmt: "currency" }, { raw: "11500", fmt: "currency" }, { raw: "10900", fmt: "currency" }, { raw: "=D7-C7", fmt: "currency" }],
          ["UTILIDAD NETA", { raw: "=B4+B5-B6-B7", fmt: "currency", bold: true }, { raw: "=C4+C5-C6-C7", fmt: "currency", bold: true }, { raw: "=D4+D5-D6-D7", fmt: "currency", bold: true }, { raw: "=D8-C8", fmt: "currency", bold: true }],
        ],
        banner: "BALANCE DE PÉRDIDAS Y GANANCIAS",
        metaRow: ["Moneda: USD", "Periodo: Q4 2026", "Auditoría: Aprobada", ""],
        chart: { type: "bar", range: "A3:D7", title: "Comparativo Financiero", x: 540, y: 28, w: 360, h: 220 },
      },
      {
        id: "budget", cat: "Finanzas", color: "#059669", title: "Presupuesto Mensual Personal",
        desc: "Ingresos vs gastos por categoría con saldo disponible y gráfico circular.",
        headers: ["Categoría", "Estimado", "Real", "Diferencia"],
        rows: [
          ["Salario / Ingresos", { raw: "4200", fmt: "currency" }, { raw: "4200", fmt: "currency" }, { raw: "=C4-B4", fmt: "currency" }],
          ["Vivienda y Servicios", { raw: "1350", fmt: "currency" }, { raw: "1320", fmt: "currency" }, { raw: "=B5-C5", fmt: "currency" }],
          ["Alimentación", { raw: "600", fmt: "currency" }, { raw: "645", fmt: "currency" }, { raw: "=B6-C6", fmt: "currency" }],
          ["Transporte", { raw: "280", fmt: "currency" }, { raw: "250", fmt: "currency" }, { raw: "=B7-C7", fmt: "currency" }],
          ["Ahorro Mensual", { raw: "900", fmt: "currency" }, { raw: "950", fmt: "currency" }, { raw: "=C8-B8", fmt: "currency" }],
        ],
        banner: "PRESUPUESTO MENSUAL PERSONAL",
        metaRow: ["Mes: Diciembre", "Meta Ahorro: 20%", "Estado: En orden", ""],
        chart: { type: "pie", range: "A4:C8", title: "Distribución Mensual", x: 480, y: 28, w: 340, h: 220 },
      },
      {
        id: "biweekly", cat: "Finanzas", color: "#ca8a04", title: "Presupuesto Familiar Quincenal",
        desc: "Control por quincena con totales automáticos y disponibilidad.",
        headers: ["Rubro", "Quincena 1", "Quincena 2", "Total Mes"],
        rows: [
          ["Ingresos Hogar", { raw: "2400", fmt: "currency" }, { raw: "2400", fmt: "currency" }, { raw: "=B4+C4", fmt: "currency" }],
          ["Mercado y Hogar", { raw: "420", fmt: "currency" }, { raw: "390", fmt: "currency" }, { raw: "=B5+C5", fmt: "currency" }],
          ["Colegio y Salud", { raw: "550", fmt: "currency" }, { raw: "210", fmt: "currency" }, { raw: "=B6+C6", fmt: "currency" }],
          ["Ocio y Salidas", { raw: "180", fmt: "currency" }, { raw: "220", fmt: "currency" }, { raw: "=B7+C7", fmt: "currency" }],
          ["SALDO LIBRE", { raw: "=B4-SUMA(B5:B7)", fmt: "currency", bold: true }, { raw: "=C4-SUMA(C5:C7)", fmt: "currency", bold: true }, { raw: "=D4-SUMA(D5:D7)", fmt: "currency", bold: true }],
        ],
        banner: "PRESUPUESTO FAMILIAR QUINCENAL",
        metaRow: ["Familia: Principal", "Año: 2026", "Quincenas: 2", ""],
      },
      {
        id: "checkbook", cat: "Finanzas", color: "#475569", title: "Registro de Cheques y Bancos",
        desc: "Libro auxiliar bancario con débitos, créditos y saldo corrido.",
        headers: ["Fecha", "Ref.", "Descripción", "Débito", "Crédito", "Saldo"],
        rows: [
          ["2026-12-01", "INI", "Saldo inicial cuenta", { raw: "0", fmt: "currency" }, { raw: "8500", fmt: "currency" }, { raw: "=E4-D4", fmt: "currency" }],
          ["2026-12-02", "CH-101", "Pago Proveedor Papel", { raw: "640", fmt: "currency" }, { raw: "0", fmt: "currency" }, { raw: "=F4+E5-D5", fmt: "currency" }],
          ["2026-12-03", "DEP-22", "Cobro Factura #1040", { raw: "0", fmt: "currency" }, { raw: "2300", fmt: "currency" }, { raw: "=F5+E6-D6", fmt: "currency" }],
          ["2026-12-04", "CH-102", "Servicios Públicos", { raw: "410", fmt: "currency" }, { raw: "0", fmt: "currency" }, { raw: "=F6+E7-D7", fmt: "currency" }],
        ],
        banner: "REGISTRO DE CHEQUES Y MOVIMIENTOS BANCARIOS",
        metaRow: ["Banco: Central", "Cuenta: ****4821", "Moneda: USD", ""],
      },
      {
        id: "invtrack", cat: "Finanzas", color: "#6d28d9", title: "Seguimiento de Facturas",
        desc: "Control de cartera por cobrar con estados de pago y total pendiente.",
        headers: ["Factura N°", "Cliente", "Vencimiento", "Importe", "Estado"],
        rows: [
          ["F-2026-01", "TechCorp S.A.", "2026-12-05", { raw: "3400", fmt: "currency" }, "Pagada"],
          ["F-2026-02", "Grupo Alfa", "2026-12-10", { raw: "5200", fmt: "currency" }, "Pendiente"],
          ["F-2026-03", "Inversiones Sur", "2026-11-28", { raw: "1850", fmt: "currency" }, "Vencida"],
          ["F-2026-04", "Nova Retail", "2026-12-18", { raw: "4100", fmt: "currency" }, "Pendiente"],
          ["TOTAL CARTERA", "", "", { raw: "=SUMA(D4:D7)", fmt: "currency", bold: true }, ""],
        ],
        banner: "SEGUIMIENTO DE FACTURAS POR COBRAR",
        metaRow: ["Área: Cartera", "Corte: Diciembre", "Facturas: 4", ""],
      },
      {
        id: "autoloan", cat: "Finanzas", color: "#b45309", title: "Calculadora Préstamo Vehículo",
        desc: "Calcula cuota mensual exacta y costo total de financiamiento.",
        headers: ["Concepto", "Valor", "Observación"],
        rows: [
          ["Precio del vehículo", { raw: "28000", fmt: "currency" }, "Valor comercial"],
          ["Cuota inicial", { raw: "5000", fmt: "currency" }, "Pago de entrada"],
          ["Monto a financiar", { raw: "=B4-B5", fmt: "currency", bold: true }, "Capital préstamo"],
          ["Tasa mensual", { raw: "0.011", fmt: "percent" }, "1.1% mes vencido"],
          ["Plazo (meses)", "48", "4 años"],
          ["CUOTA MENSUAL", { raw: "=(B6*B7)/(1-(1+B7)^(-B8))", fmt: "currency", bold: true }, "Cuota fija"],
          ["TOTAL INTERESES", { raw: "=(B9*B8)-B6", fmt: "currency" }, "Costo financiero"],
        ],
        banner: "CALCULADORA DE PRÉSTAMO DE VEHÍCULO",
        metaRow: ["Simulador Financiero", "Fórmulas activas", "", ""],
      },
      {
        id: "calendar", cat: "Calendarios", color: "#0369a1", title: "Calendario Mensual Visual",
        desc: "Vista semanal de lunes a domingo para planificar eventos del mes.",
        headers: ["Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado", "Domingo"],
        rows: [
          ["1 · Reunión Q4", "2", "3 · Entrega UX", "4", "5 · Demo", "6", "7"],
          ["8", "9 · Auditoría", "10", "11 · Cierre", "12", "13", "14"],
          ["15 · Pago Nómina", "16", "17", "18 · Comité", "19", "20", "21"],
          ["22", "23", "24 · Festivo", "25 · Navidad", "26", "27", "28"],
        ],
        banner: "CALENDARIO MENSUAL — DICIEMBRE 2026",
        metaRow: ["Semana 1 a 4", "Zona: Local", "", ""],
      },
      {
        id: "lessons", cat: "Calendarios", color: "#db2777", title: "Planificador Semanal de Clases",
        desc: "Horario semanal de materias, temas y actividades por día.",
        headers: ["Hora", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes"],
        rows: [
          ["08:00", "Matemáticas", "Física", "Matemáticas", "Química", "Taller"],
          ["10:00", "Historia", "Inglés", "Literatura", "Inglés", "Deportes"],
          ["12:00", "Programación", "Datos", "Programación", "Laboratorio", "Proyecto"],
          ["14:00", "Tutoría", "Arte", "Club Ciencia", "Repaso", "Evaluación"],
        ],
        banner: "PLANIFICADOR DE LECCIONES SEMANAL",
        metaRow: ["Periodo: Semestre II", "Curso: General", "", ""],
      },
      {
        id: "socialcal", cat: "Calendarios", color: "#2563eb", title: "Calendario Redes Sociales",
        desc: "Organiza publicaciones por fecha, red social, tema y estado.",
        headers: ["Fecha", "Red Social", "Tema de Publicación", "Formato", "Estado"],
        rows: [
          ["2026-12-02", "Instagram", "Lanzamiento Versión 2.0", "Reel", "Programado"],
          ["2026-12-04", "LinkedIn", "Caso de éxito cliente", "Carrusel", "Publicado"],
          ["2026-12-06", "TikTok", "Tips de productividad", "Video 60s", "En edición"],
          ["2026-12-09", "YouTube", "Tutorial completo", "Video HD", "Guión"],
        ],
        banner: "CALENDARIO DE CONTENIDO EN REDES SOCIALES",
        metaRow: ["Marca: Aphelio", "Mes: Diciembre", "Canales: 4", ""],
      },
      {
        id: "todolist", cat: "Listas", color: "#dc2626", title: "Lista de Tareas Pendientes",
        desc: "Seguimiento de tareas con prioridad, responsable, fecha y % avance.",
        headers: ["Prioridad", "Tarea", "Responsable", "Fecha Límite", "Avance"],
        rows: [
          ["Alta", "Cerrar balance anual", "Finanzas", "2026-12-10", { raw: "0.8", fmt: "percent" }],
          ["Alta", "Actualizar servidores", "TI / DevOps", "2026-12-06", { raw: "1", fmt: "percent" }],
          ["Media", "Renovar pólizas", "Admin.", "2026-12-15", { raw: "0.4", fmt: "percent" }],
          ["Baja", "Organizar archivo físico", "Recepción", "2026-12-22", { raw: "0.1", fmt: "percent" }],
        ],
        banner: "LISTA DE TAREAS PENDIENTES DEL EQUIPO",
        metaRow: ["Tareas: 4", "Completadas: 1", "En curso: 3", ""],
      },
      {
        id: "shopping", cat: "Listas", color: "#16a34a", title: "Lista de la Compra",
        desc: "Lista de supermercado con cantidades, precios estimados y total.",
        headers: ["Categoría", "Producto", "Cantidad", "Precio Est.", "Subtotal"],
        rows: [
          ["Frutas", "Manzanas y Banano", "3", { raw: "4.5", fmt: "currency" }, { raw: "=C4*D4", fmt: "currency" }],
          ["Lácteos", "Leche y Queso", "2", { raw: "6.2", fmt: "currency" }, { raw: "=C5*D5", fmt: "currency" }],
          ["Despensa", "Arroz, Pasta y Aceite", "4", { raw: "5.8", fmt: "currency" }, { raw: "=C6*D6", fmt: "currency" }],
          ["Aseo", "Detergente y Jabón", "2", { raw: "7.5", fmt: "currency" }, { raw: "=C7*D7", fmt: "currency" }],
          ["TOTAL COMPRA", "", "", "", { raw: "=SUMA(E4:E7)", fmt: "currency", bold: true }],
        ],
        banner: "LISTA DE LA COMPRA Y PRESUPUESTO",
        metaRow: ["Supermercado", "Semana 1", "", ""],
      },
      {
        id: "travel", cat: "Listas", color: "#0891b2", title: "Planificador de Viaje Familiar",
        desc: "Itinerario de vuelo/hotel, presupuesto de viaje y lista de equipaje.",
        headers: ["Día", "Actividad / Reserva", "Ubicación", "Costo Est.", "Confirmado"],
        rows: [
          ["Día 1", "Vuelo Ida + Traslado", "Aeropuerto", { raw: "420", fmt: "currency" }, "Sí"],
          ["Día 1", "Check-in Hotel Central", "Centro", { raw: "380", fmt: "currency" }, "Sí"],
          ["Día 2", "Tour Museo y Ciudad", "Zona Histórica", { raw: "110", fmt: "currency" }, "Pendiente"],
          ["Día 3", "Vuelo Regreso", "Aeropuerto", { raw: "420", fmt: "currency" }, "Sí"],
          ["TOTAL VIAJE", "", "", { raw: "=SUMA(D4:D7)", fmt: "currency", bold: true }, ""],
        ],
        banner: "PLANIFICADOR DE VIAJE FAMILIAR",
        metaRow: ["Destino: Cartagena", "Viajeros: 4", "Días: 3", ""],
      },
      {
        id: "classlist", cat: "Listas", color: "#ea580c", title: "Lista de Clase y Calificaciones",
        desc: "Registro académico con 3 parciales, promedio automático y estado.",
        headers: ["Estudiante", "Parcial 1", "Parcial 2", "Final", "Promedio", "Estado"],
        rows: [
          ["Camila Torres", "4.5", "4.8", "4.7", "=REDONDEAR(PROMEDIO(B4:D4);2)", '=SI(E4>=3;"Aprobado";"Reprobado")'],
          ["Juan Pérez", "3.2", "3.5", "3.8", "=REDONDEAR(PROMEDIO(B5:D5);2)", '=SI(E5>=3;"Aprobado";"Reprobado")'],
          ["Lucía Gómez", "2.4", "2.8", "2.9", "=REDONDEAR(PROMEDIO(B6:D6);2)", '=SI(E6>=3;"Aprobado";"Reprobado")'],
          ["Andrés Silva", "4.9", "4.7", "5.0", "=REDONDEAR(PROMEDIO(B7:D7);2)", '=SI(E7>=3;"Aprobado";"Reprobado")'],
        ],
        banner: "LISTA DE CLASE Y CALIFICACIONES",
        metaRow: ["Asignatura: Analítica", "Nota mínima: 3.0", "", ""],
      },
      {
        id: "homeinv", cat: "Personal", color: "#334155", title: "Inventario Doméstico (Hogar)",
        desc: "Registro de bienes del hogar por habitación, marca, serie y valor.",
        headers: ["Habitación", "Artículo", "Marca / Modelo", "N° Serie", "Valor Est."],
        rows: [
          ["Sala", "Smart TV 65\" OLED", "LG C3", "SN-882190", { raw: "1600", fmt: "currency" }],
          ["Estudio", "Computador Escritorio", "Custom Ryzen 7", "SN-441209", { raw: "1450", fmt: "currency" }],
          ["Cocina", "Nevera No-Frost", "Samsung 420L", "SN-119034", { raw: "980", fmt: "currency" }],
          ["TOTAL ASEGURADO", "", "", "", { raw: "=SUMA(E4:E6)", fmt: "currency", bold: true }],
        ],
        banner: "INVENTARIO DOMÉSTICO — LISTA DE CONTENIDO",
        metaRow: ["Vivienda: Principal", "Póliza Hogar", "", ""],
      },
      {
        id: "party", cat: "Personal", color: "#ec4899", title: "Planificador de Fiestas y Eventos",
        desc: "Presupuesto de evento, proveedores, invitados y control de costos.",
        headers: ["Partida", "Proveedor", "Presupuesto", "Real", "Diferencia"],
        rows: [
          ["Salón y Mesas", "Eventos Plaza", { raw: "1200", fmt: "currency" }, { raw: "1150", fmt: "currency" }, { raw: "=C4-D4", fmt: "currency" }],
          ["Catering (50 pers.)", "Chef Gourmet", { raw: "1500", fmt: "currency" }, { raw: "1580", fmt: "currency" }, { raw: "=C5-D5", fmt: "currency" }],
          ["Música y Luces", "DJ Mix Pro", { raw: "450", fmt: "currency" }, { raw: "450", fmt: "currency" }, { raw: "=C6-D6", fmt: "currency" }],
          ["Decoración", "Flores & Arte", { raw: "350", fmt: "currency" }, { raw: "320", fmt: "currency" }, { raw: "=C7-D7", fmt: "currency" }],
          ["TOTAL EVENTO", "", { raw: "=SUMA(C4:C7)", fmt: "currency", bold: true }, { raw: "=SUMA(D4:D7)", fmt: "currency", bold: true }, { raw: "=C8-D8", fmt: "currency", bold: true }],
        ],
        banner: "PLANIFICADOR DE FIESTAS Y EVENTOS",
        metaRow: ["Invitados: 50", "Fecha: 2026-12-20", "", ""],
      },
      {
        id: "school", cat: "Personal", color: "#0284c7", title: "Vuelta al Colegio Planificador",
        desc: "Presupuesto de útiles, libros y uniformes con avance de compras.",
        headers: ["Artículo", "Categoría", "Cant.", "Costo", "Comprado"],
        rows: [
          ["Morral Ergonómico", "Equipaje", "1", { raw: "65", fmt: "currency" }, "✓"],
          ["Cuadernos Cosidos", "Papelería", "8", { raw: "24", fmt: "currency" }, "✓"],
          ["Uniforme Diario", "Vestuario", "2", { raw: "90", fmt: "currency" }, "Pendiente"],
          ["Calculadora Científica", "Tecnología", "1", { raw: "35", fmt: "currency" }, "✓"],
          ["TOTAL PRESUPUESTO", "", "", { raw: "=SUMA(D4:D7)", fmt: "currency", bold: true }, ""],
        ],
        banner: "VUELTA AL COLEGIO — PLANIFICADOR",
        metaRow: ["Estudiante: Sofía", "Año Escolar 2027", "", ""],
      },
      {
        id: "gantt", cat: "Proyectos", color: "#4f46e5", title: "Planificador de Proyectos (Gantt)",
        desc: "Fases, fechas de inicio/fin, días calculados (=DIAS) y % de avance.",
        headers: ["Fase / Tarea", "Responsable", "Inicio", "Fin", "Días", "Avance"],
        rows: [
          ["1. Levantamiento", "Ana M.", "2026-12-01", "2026-12-05", "=DIAS(D4;C4)", { raw: "1", fmt: "percent" }],
          ["2. Diseño UX/UI", "Carlos R.", "2026-12-06", "2026-12-14", "=DIAS(D5;C5)", { raw: "0.8", fmt: "percent" }],
          ["3. Desarrollo Backend", "Equipo Dev", "2026-12-10", "2026-12-24", "=DIAS(D6;C6)", { raw: "0.45", fmt: "percent" }],
          ["4. Pruebas QA", "Laura D.", "2026-12-25", "2026-12-30", "=DIAS(D7;C7)", { raw: "0.1", fmt: "percent" }],
        ],
        banner: "PLANIFICADOR DE PROYECTOS Y CRONOGRAMA",
        metaRow: ["Proyecto: Aphelio 2.0", "Duración: 30 días", "", ""],
      },
      {
        id: "ideas", cat: "Proyectos", color: "#7c3aed", title: "Organizador / Lluvia de Ideas",
        desc: "Evalúa ideas por ventajas, impacto, esfuerzo y prioridad.",
        headers: ["Idea / Iniciativa", "Ventaja Principal", "Impacto (1-10)", "Esfuerzo (1-10)", "Score"],
        rows: [
          ["App Móvil Clientes", "Mayor retención", "9", "7", "=C4-D4"],
          ["Automatizar Facturas", "Ahorro 12h/sem", "10", "4", "=C5-D5"],
          ["Chat Soporte IA", "Respuesta 24/7", "8", "5", "=C6-D6"],
          ["Programa Referidos", "Nuevos leads", "8", "3", "=C7-D7"],
        ],
        banner: "ORGANIZADOR Y LLUVIA DE IDEAS",
        metaRow: ["Sesión: Innovación", "Equipo: Producto", "", ""],
      },
      {
        id: "timesheet", cat: "Negocios", color: "#0d9488", title: "Parte de Horas Semanal",
        desc: "Control de horas diarias por colaborador, total semanal y pago.",
        headers: ["Colaborador", "Lun", "Mar", "Mié", "Jue", "Vie", "Total Hrs", "Pago ($25/h)"],
        rows: [
          ["Sofía Martínez", "8", "9", "8", "8", "8", { raw: "=SUMA(B4:F4)", bold: true }, { raw: "=G4*25", fmt: "currency" }],
          ["Mateo López", "8", "8", "10", "8", "7", { raw: "=SUMA(B5:F5)", bold: true }, { raw: "=G5*25", fmt: "currency" }],
          ["Elena Rojas", "7", "8", "8", "9", "8", { raw: "=SUMA(B6:F6)", bold: true }, { raw: "=G6*25", fmt: "currency" }],
          ["TOTAL SEMANA", "", "", "", "", "", { raw: "=SUMA(G4:G6)", bold: true }, { raw: "=SUMA(H4:H6)", fmt: "currency", bold: true }],
        ],
        banner: "PARTE DE HORAS SEMANAL DEL EQUIPO",
        metaRow: ["Tarifa Base: $25/h", "Semana 49", "", ""],
      },
      {
        id: "kpi", cat: "Negocios", color: "#15803d", title: "Tablero KPIs y Márgenes",
        desc: "Métricas ejecutivas con MARGEN(), evaluación SI() y gráfico de barras.",
        headers: ["Línea de Negocio", "Ingresos", "Costos", "Margen %", "Salud"],
        rows: [
          ["Cloud SaaS", { raw: "45000", fmt: "currency" }, { raw: "14000", fmt: "currency" }, { raw: "=MARGEN(B4;C4)", fmt: "percent", bold: true }, '=SI(D4>0.5;"Excelente";"Revisar")'],
          ["Soporte Pro", { raw: "22000", fmt: "currency" }, { raw: "9000", fmt: "currency" }, { raw: "=MARGEN(B5;C5)", fmt: "percent", bold: true }, '=SI(D5>0.5;"Excelente";"Revisar")'],
          ["Licencias", { raw: "31000", fmt: "currency" }, { raw: "8500", fmt: "currency" }, { raw: "=MARGEN(B6;C6)", fmt: "percent", bold: true }, '=SI(D6>0.5;"Excelente";"Revisar")'],
          ["Consultoría", { raw: "18500", fmt: "currency" }, { raw: "12000", fmt: "currency" }, { raw: "=MARGEN(B7;C7)", fmt: "percent", bold: true }, '=SI(D7>0.5;"Excelente";"Revisar")'],
        ],
        banner: "TABLERO EJECUTIVO DE KPIs Y MÁRGENES",
        metaRow: ["Periodo: Q4 2026", "Meta Margen: >50%", "", ""],
        chart: { type: "bar", range: "A3:C7", title: "Ingresos vs Costos", x: 540, y: 28, w: 370, h: 225 },
      },
    ];

    let selectedTemplateKey = "blank";
    let activeTplCat = "Todas";

    const buildTemplateWorkbook = (tpl) => {
      const cells = {};
      const merges = [];
      const cols = Math.max(12, tpl.headers.length + 4);
      const colWidths = {};
      for (let c = 0; c < tpl.headers.length; c++) colWidths[c] = c === 0 ? 185 : 118;

      if (tpl.id === "blank") {
        return {
          name: "NuevoLibro",
          sheets: [{ id: "sheet-1", name: "Hoja1", rows: 80, cols: 26, cells: {}, colWidths: {}, freezeRow: 0, freezeCol: 0, merges: [], charts: [], condFormats: [], validations: {} }],
        };
      }

      // Row 0: Excel Title Banner (merged across table width)
      cells.A1 = { raw: tpl.banner || tpl.title.toUpperCase(), style: { bold: true, fontSize: 15, bg: tpl.color, fg: "#ffffff", align: "left" } };
      if (tpl.headers.length > 1) merges.push({ r1: 0, c1: 0, r2: 0, c2: tpl.headers.length - 1 });

      // Row 1: Meta / KPI strip
      (tpl.metaRow || []).forEach((m, cIdx) => {
        cells[refAt(1, cIdx)] = { raw: m, style: { italic: true, fontSize: 11, bg: "#1e293b", fg: "#cbd5e1" } };
      });

      // Row 2: Styled Table Header
      tpl.headers.forEach((h, cIdx) => {
        cells[refAt(2, cIdx)] = { raw: h, style: { bold: true, bg: tpl.color, fg: "#ffffff", border: "bottom" } };
      });

      // Rows 3+: Data & Formulas
      tpl.rows.forEach((row, rIdx) => {
        const firstTxt = String(typeof row[0] === "object" ? row[0].raw : row[0]).toUpperCase();
        const isLastTotal = rIdx === tpl.rows.length - 1 && (firstTxt.includes("TOTAL") || firstTxt.includes("UTILIDAD") || firstTxt.includes("SALDO") || firstTxt.includes("CUOTA"));
        row.forEach((cell, cIdx) => {
          const obj = typeof cell === "object" ? cell : { raw: String(cell) };
          const st = {
            ...(obj.fmt ? { numFmt: obj.fmt } : {}),
            ...(obj.bold || isLastTotal ? { bold: true } : {}),
            bg: isLastTotal ? `${tpl.color}33` : (rIdx % 2 === 1 ? "#111827" : ""),
            border: isLastTotal ? "double" : "all",
          };
          cells[refAt(3 + rIdx, cIdx)] = { raw: String(obj.raw), style: st };
        });
      });

      const condFormats = [];
      if (tpl.id === "inventory") {
        condFormats.push({ range: "F4:F8", op: "contains", val: "Reponer", color: "#7f1d1d" });
        condFormats.push({ range: "F4:F8", op: "contains", val: "Óptimo", color: "#14532d" });
      } else if (tpl.id === "invtrack") {
        condFormats.push({ range: "E4:E8", op: "contains", val: "Vencida", color: "#7f1d1d" });
        condFormats.push({ range: "E4:E8", op: "contains", val: "Pagada", color: "#14532d" });
        condFormats.push({ range: "E4:E8", op: "contains", val: "Pendiente", color: "#78350f" });
      } else if (tpl.id === "classlist") {
        condFormats.push({ range: "F4:F8", op: "contains", val: "Aprobado", color: "#14532d" });
        condFormats.push({ range: "F4:F8", op: "contains", val: "Reprobado", color: "#7f1d1d" });
      } else if (tpl.id === "kpi") {
        condFormats.push({ range: "E4:E8", op: "contains", val: "Excelente", color: "#14532d" });
        condFormats.push({ range: "E4:E8", op: "contains", val: "Revisar", color: "#78350f" });
      }

      const charts = tpl.chart ? [{ id: `ch-${Date.now()}`, ...tpl.chart }] : [];
      const wb = {
        name: tpl.title.replace(/[^a-zA-Z0-9_-]/g, "_"),
        sheets: [{
          id: "sheet-1", name: tpl.title.slice(0, 20), rows: 60, cols, colWidths,
          freezeRow: 3, freezeCol: 0, merges, condFormats, validations: {}, charts, cells,
        }],
      };
      E.evaluateWorkbook(wb);
      return wb;
    };

    const previewTemplate = (key) => {
      selectedTemplateKey = key;
      const tpl = EXCEL_TEMPLATES.find((t) => t.id === key) || EXCEL_TEMPLATES[0];
      document.querySelectorAll(".tpl-thumb-card").forEach((b) => b.classList.toggle("active", b.dataset.bstpl === key));
      $("tplPrevTitle").textContent = tpl.title;
      $("tplPrevDesc").textContent = tpl.desc;

      const box = $("tplPrevBox");
      box.replaceChildren();
      const wb = buildTemplateWorkbook(tpl);
      const sh = wb.sheets[0];
      const maxCols = tpl.headers.length;
      const maxRows = tpl.id === "blank" ? 5 : 3 + tpl.rows.length;

      const tbl = document.createElement("table");
      tbl.className = "tpl-mini-table";
      const thead = document.createElement("thead");
      const hTr = document.createElement("tr");
      const cornerTh = document.createElement("th");
      cornerTh.className = "tpl-col-hdr";
      cornerTh.style.width = "22px";
      hTr.appendChild(cornerTh);
      for (let c = 0; c < maxCols; c++) {
        const th = document.createElement("th");
        th.className = "tpl-col-hdr";
        th.textContent = E.idxToCol(c);
        hTr.appendChild(th);
      }
      thead.appendChild(hTr);
      tbl.appendChild(thead);

      const tbody = document.createElement("tbody");
      for (let r = 0; r < maxRows; r++) {
        const tr = document.createElement("tr");
        const rTh = document.createElement("th");
        rTh.className = "tpl-col-hdr";
        rTh.textContent = String(r + 1);
        tr.appendChild(rTh);
        for (let c = 0; c < maxCols; c++) {
          if (r === 0 && c > 0 && tpl.id !== "blank") continue;
          const td = document.createElement("td");
          if (r === 0 && tpl.id !== "blank" && maxCols > 1) td.colSpan = maxCols;
          const cellObj = sh.cells?.[refAt(r, c)];
          const st = cellObj?.style || {};
          td.textContent = formatDisplayValue(cellObj);
          if (st.bold) td.style.fontWeight = "700";
          if (st.italic) td.style.fontStyle = "italic";
          if (st.bg) td.style.background = st.bg;
          if (st.fg) td.style.color = st.fg;
          const cf = evalCondBg(sh, refAt(r, c), cellObj);
          if (cf) td.style.background = cf;
          if (typeof cellObj?.val === "number") td.style.textAlign = "right";
          if (st.border === "double") td.style.borderBottom = `2px double ${tpl.color}`;
          tr.appendChild(td);
        }
        tbody.appendChild(tr);
      }
      tbl.appendChild(tbody);
      box.appendChild(tbl);

      if (tpl.chart) {
        const chCard = document.createElement("div");
        chCard.className = "tpl-chart-preview";
        const chTitle = document.createElement("div");
        chTitle.style.cssText = "font-size:10px;font-weight:700;color:var(--fg);";
        chTitle.textContent = `📊 ${tpl.chart.title} (incluido)`;
        const bars = document.createElement("div");
        bars.className = "tpl-chart-bars";
        [72, 48, 88, 60, 95].forEach((h, i) => {
          const b = document.createElement("span");
          b.style.height = `${h}%`;
          b.style.background = i % 2 === 0 ? tpl.color : "#3b82f6";
          bars.appendChild(b);
        });
        chCard.append(chTitle, bars);
        box.appendChild(chCard);
      }
    };

    const renderTemplateGallery = () => {
      const q = ($("inpTplSearch").value || "").trim().toLowerCase();
      const grid = $("tplListGrid");
      grid.replaceChildren();
      const filtered = EXCEL_TEMPLATES.filter((t) => {
        const catOk = activeTplCat === "Todas" || t.cat === activeTplCat || t.id === "blank";
        const qOk = !q || t.title.toLowerCase().includes(q) || t.desc.toLowerCase().includes(q) || t.cat.toLowerCase().includes(q);
        return catOk && qOk;
      });
      filtered.forEach((tpl) => {
        const card = document.createElement("button");
        card.type = "button";
        card.className = `tpl-thumb-card${tpl.id === selectedTemplateKey ? " active" : ""}`;
        card.dataset.bstpl = tpl.id;

        const paper = document.createElement("div");
        paper.className = "tpl-thumb-paper";
        const banner = document.createElement("div");
        banner.className = "tpl-tp-banner";
        banner.style.background = tpl.color;
        banner.textContent = tpl.title.toUpperCase().slice(0, 22);
        const rowsBox = document.createElement("div");
        rowsBox.className = "tpl-tp-rows";
        for (let r = 0; r < 4; r++) {
          const rEl = document.createElement("div");
          rEl.className = "tpl-tp-row";
          for (let c = 0; c < 4; c++) {
            const cEl = document.createElement("div");
            cEl.className = `tpl-tp-cell${r === 0 ? " hdr" : r % 2 === 1 ? " stripe" : ""}`;
            rEl.appendChild(cEl);
          }
          rowsBox.appendChild(rEl);
        }
        paper.append(banner, rowsBox);

        const titleEl = document.createElement("div");
        titleEl.className = "tpl-thumb-title";
        titleEl.textContent = tpl.title;
        const catEl = document.createElement("div");
        catEl.className = "tpl-thumb-cat";
        catEl.textContent = tpl.cat;

        card.append(paper, titleEl, catEl);
        card.addEventListener("mouseenter", () => previewTemplate(tpl.id));
        card.addEventListener("click", () => previewTemplate(tpl.id));
        card.addEventListener("dblclick", () => applyTemplateByKey(tpl.id));
        grid.appendChild(card);
      });
    };

    const applyTemplateByKey = (t) => {
      closeFileDlg();
      if (t === "blank") { $("btnNewWb").click(); return; }
      const tpl = EXCEL_TEMPLATES.find((x) => x.id === t);
      if (!tpl) return;
      pushUndo();
      state.wb = buildTemplateWorkbook(tpl);
      state.activeSheet = 0;
      $("workbookNameInput").value = state.wb.name;
      recalcAndRender();
      toast(`Plantilla "${tpl.title}" creada`);
    };

    document.querySelectorAll("#tplCatPills .tpl-cat-pill").forEach((pill) => {
      pill.addEventListener("click", () => {
        activeTplCat = pill.dataset.tcat;
        document.querySelectorAll("#tplCatPills .tpl-cat-pill").forEach((p) => p.classList.toggle("active", p === pill));
        renderTemplateGallery();
      });
    });
    $("inpTplSearch").addEventListener("input", renderTemplateGallery);
    $("btnUseTemplate").addEventListener("click", () => applyTemplateByKey(selectedTemplateKey));
    renderTemplateGallery();
    previewTemplate("blank");

    $("btnImgDel").addEventListener("click", () => {
      const sh = curSheet();
      sh.images = (sh.images || []).filter((x) => x.id !== state.activeImage);
      selectImage(null);
      renderEmbeddedCharts();
    });

    // Contextual Ribbon: Diseño de Gráfico
    const patchActiveChart = (fn) => {
      const ch = getActiveChartObj();
      if (!ch) return;
      fn(ch);
      renderEmbeddedCharts();
      saveWorkbook(true);
    };
    state.chartLockRatio = true;
    $("selChartType").addEventListener("change", () => patchActiveChart((c) => { c.type = $("selChartType").value; }));
    $("inpChartTitle").addEventListener("change", () => patchActiveChart((c) => { c.title = $("inpChartTitle").value; }));
    $("inpChartXAxis").addEventListener("change", () => patchActiveChart((c) => { c.xAxisTitle = $("inpChartXAxis").value; }));
    $("inpChartYAxis").addEventListener("change", () => patchActiveChart((c) => { c.yAxisTitle = $("inpChartYAxis").value; }));
    $("selChartStyle").addEventListener("change", () => patchActiveChart((c) => { c.cardStyle = $("selChartStyle").value; }));
    $("selChartBorder").addEventListener("change", () => patchActiveChart((c) => { c.borderW = Number($("selChartBorder").value) || 0; }));
    $("inpChartBg").addEventListener("input", () => patchActiveChart((c) => { c.bgColor = $("inpChartBg").value; }));
    $("btnChartBgReset").addEventListener("click", () => patchActiveChart((c) => { c.bgColor = ""; }));
    $("chkChartLegend").addEventListener("change", () => patchActiveChart((c) => { c.showLegend = $("chkChartLegend").checked; }));
    $("chkChartDataLabels").addEventListener("change", () => patchActiveChart((c) => { c.dataLabels = $("chkChartDataLabels").checked; }));
    $("chkChartGrid").addEventListener("change", () => patchActiveChart((c) => { c.showGrid = $("chkChartGrid").checked; }));
    $("chkChartSmooth").addEventListener("change", () => patchActiveChart((c) => { c.smooth = $("chkChartSmooth").checked; }));
    $("btnChartSwapAxes").addEventListener("click", () => patchActiveChart((c) => { c.swapAxes = !c.swapAxes; toast(c.swapAxes ? "Filas y columnas intercambiadas" : "Orientación original restaurada"); }));
    $("btnChartFront").addEventListener("click", () => patchActiveChart((c) => { c.z = (c.z || 4) + 3; }));
    $("btnChartBack").addEventListener("click", () => patchActiveChart((c) => { c.z = Math.max(1, (c.z || 4) - 3); }));
    $("inpChartRange").addEventListener("change", () => patchActiveChart((c) => { c.range = $("inpChartRange").value.trim().toUpperCase() || c.range; }));
    $("btnChartLockRatio").addEventListener("click", () => {
      state.chartLockRatio = !state.chartLockRatio;
      $("btnChartLockRatio").classList.toggle("active", state.chartLockRatio);
      $("btnChartLockRatio").setAttribute("aria-pressed", String(state.chartLockRatio));
      $("btnChartLockRatio").textContent = state.chartLockRatio ? "🔒" : "🔓";
    });
    $("inpChartW").addEventListener("change", () => patchActiveChart((c) => {
      const nw = Math.max(180, Math.min(1400, Number($("inpChartW").value) || 380));
      if (state.chartLockRatio && c.w > 0) {
        const nh = Math.max(140, Math.min(1000, Math.round(nw * (c.h / c.w))));
        c.h = nh;
        $("inpChartH").value = String(nh);
      }
      c.w = nw;
      $("inpChartW").value = String(nw);
    }));
    $("inpChartH").addEventListener("change", () => patchActiveChart((c) => {
      const nh = Math.max(140, Math.min(1000, Number($("inpChartH").value) || 240));
      if (state.chartLockRatio && c.h > 0) {
        const nw = Math.max(180, Math.min(1400, Math.round(nh * (c.w / c.h))));
        c.w = nw;
        $("inpChartW").value = String(nw);
      }
      c.h = nh;
      $("inpChartH").value = String(nh);
    }));
    $("btnChartPaletteGallery").addEventListener("click", (ev) => {
      ev.stopPropagation();
      const curP = getActiveChartObj()?.palette || "aphelio";
      openVisualPopover($("btnChartPaletteGallery"), "Paleta de Colores del Gráfico", (box) => {
        const grid = document.createElement("div");
        grid.className = "vp-grid";
        const gh = attachGalleryHover(grid, (val) => patchActiveChart((c) => { c.palette = val; }), () => patchActiveChart((c) => { c.palette = curP; }));
        const palettes = [
          ["aphelio", "Aphelio"],
          ["corp", "Corporativo"],
          ["sunset", "Atardecer"],
          ["neon", "Neón"],
          ["pastel", "Pastel"],
          ["ocean", "Océano"],
          ["exec", "Ejecutivo"],
          ["mono", "Monocromo"],
        ];
        palettes.forEach(([val, lbl]) => {
          const btn = document.createElement("button");
          btn.type = "button";
          btn.className = `vp-tile${val === curP ? " active" : ""}`;
          const th = document.createElement("div");
          th.className = "vp-thumb";
          const cols = CHART_PALETTES[val];
          th.style.background = `linear-gradient(90deg, ${cols[0]} 0%, ${cols[0]} 25%, ${cols[1]} 25%, ${cols[1]} 50%, ${cols[2]} 50%, ${cols[2]} 75%, ${cols[3]} 75%, ${cols[3]} 100%)`;
          const sp = document.createElement("span");
          sp.textContent = lbl;
          btn.append(th, sp);
          btn.addEventListener("mouseenter", () => gh.preview(val));
          btn.addEventListener("click", () => gh.commit(val));
          grid.appendChild(btn);
        });
        box.appendChild(grid);
      });
    });
    $("btnChartPng").addEventListener("click", () => {
      const box = document.querySelector(`.chart-float[data-chart-id="${state.activeChart}"] canvas`);
      const ch = getActiveChartObj();
      if (!box || !ch) return;
      const a = document.createElement("a");
      a.href = box.toDataURL("image/png");
      a.download = `${(ch.title || "grafico").replace(/[^a-zA-Z0-9_-]/g, "_")}.png`;
      a.click();
    });
    $("btnChartDup").addEventListener("click", () => {
      const ch = getActiveChartObj();
      if (!ch) return;
      const copy = { ...JSON.parse(JSON.stringify(ch)), id: `ch-${Date.now()}`, x: ch.x + 28, y: ch.y + 28 };
      curSheet().charts.push(copy);
      renderEmbeddedCharts();
      selectChart(copy.id);
    });
    $("btnChartDel").addEventListener("click", () => {
      const sh = curSheet();
      sh.charts = (sh.charts || []).filter((x) => x.id !== state.activeChart);
      selectChart(null);
      renderEmbeddedCharts();
    });
  }

  initDialogs();
  bindEvents();
  $("workbookNameInput").value = state.wb.name;
  recalcAndRender();
})();
