let currentTab = "explore";
let searchTimer = null;
let allApps = [];
let detailHistory = [];
let currentDetailAppId = null;
let selectedStars = 5;

const titles = {
  explore: "Ranking Popular",
  juegos: "Juegos y Launchers",
  graficos: "Diseño, 3D y Desarrollo",
  productividad: "Oficina y Productividad",
  multimedia: "Multimedia y Streaming",
  sistema: "Herramientas del Sistema",
  installed: "Aplicaciones Instaladas"
};

const catLabels = {
  juegos: "Juegos",
  graficos: "Diseño & Dev",
  productividad: "Oficina y Productividad",
  multimedia: "Multimedia",
  sistema: "Sistema"
};

function escapeHtml(str) {
  return String(str ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

function renderStars(n) {
  const full = Math.max(1, Math.min(5, Math.round(Number(n) || 5)));
  return "★".repeat(full) + "☆".repeat(5 - full);
}

async function loadCatalog(query = "") {
  const url = query ? `/api/search?q=${encodeURIComponent(query)}` : "/api/catalog";
  const res = await fetch(url);
  const data = await res.json();
  allApps = data.apps || [];
  const installedNum = allApps.filter(a => a.installed).length;
  document.getElementById("installedCount").textContent = `${installedNum} instaladas`;
  renderApps(query);
  if (currentDetailAppId) {
    const updated = allApps.find(a => a.id === currentDetailAppId);
    if (updated) openDetail(updated, false);
  }
}

function showCatalogView() {
  currentDetailAppId = null;
  detailHistory = [];
  document.getElementById("appDetailView").classList.add("hidden");
  document.getElementById("listHeader").classList.remove("hidden");
  document.getElementById("appGrid").classList.remove("hidden");
  const query = document.getElementById("searchInput").value.trim();
  const exploreBlocks = document.getElementById("exploreBlocks");
  exploreBlocks.style.display = (!query && currentTab === "explore") ? "block" : "none";
}

function selectTab(tab) {
  currentTab = tab;
  document.querySelectorAll(".nav-item").forEach(b => {
    b.classList.toggle("active", b.dataset.tab === tab);
  });
  showCatalogView();
  renderApps(document.getElementById("searchInput").value.trim());
}

function renderApps(query = "") {
  const grid = document.getElementById("appGrid");
  const exploreBlocks = document.getElementById("exploreBlocks");
  if (!currentDetailAppId) {
    exploreBlocks.style.display = (!query && currentTab === "explore") ? "block" : "none";
  }
  document.getElementById("sectionTitle").textContent = query
    ? `Resultados para "${query}"`
    : (titles[currentTab] || "Explorar");

  let list = allApps;
  if (!query) {
    if (currentTab === "installed") list = allApps.filter(a => a.installed);
    else if (currentTab !== "explore") list = allApps.filter(a => a.category === currentTab);
  }

  grid.innerHTML = "";
  if (list.length === 0) {
    grid.innerHTML = `<div style="color:var(--muted);font-size:13px;">No se encontraron aplicaciones aquí.</div>`;
    return;
  }

  for (const app of list) {
    const row = document.createElement("div");
    row.className = "app-row";
    row.innerHTML = `
      <div class="app-icon" style="background:rgba(255,255,255,0.06);padding:6px"><img src="/api/icon/${encodeURIComponent(app.id)}" style="width:100%;height:100%;object-fit:contain;border-radius:10px" alt=""></div>
      <div class="app-info">
        <div class="app-name">${escapeHtml(app.name)}</div>
        <div class="app-sub">${escapeHtml(app.developer)} • ★ ${escapeHtml(app.rating)} • ${escapeHtml(app.size)}</div>
      </div>
      <button class="btn-pill ${app.installed ? "open" : ""}">${app.installed ? "Abrir" : "Instalar"}</button>
    `;

    row.querySelector(".btn-pill").addEventListener("click", (e) => {
      e.stopPropagation();
      if (app.installed) launchApp(app.exec);
      else runPkgAction("install", app.source, app.pkg, app.name);
    });

    row.addEventListener("click", () => openDetail(app, true));
    grid.appendChild(row);
  }
}

function findSimilarApps(app) {
  const words = new Set(
    `${app.name} ${app.desc}`.toLowerCase().split(/\W+/).filter(w => w.length > 3)
  );
  const candidates = allApps.filter(a => a.id !== app.id && a.category === app.category);
  candidates.sort((a, b) => {
    const sa = `${a.name} ${a.desc}`.toLowerCase().split(/\W+/).filter(w => words.has(w)).length;
    const sb = `${b.name} ${b.desc}`.toLowerCase().split(/\W+/).filter(w => words.has(w)).length;
    if (sb !== sa) return sb - sa;
    return parseFloat(b.rating || 0) - parseFloat(a.rating || 0);
  });
  return candidates.slice(0, 6);
}

function renderReviewsData(data) {
  const pkgInfo = data.pkgInfo || {};
  const hasReviews = (data.totalCount || 0) > 0;

  document.getElementById("dAvgBig").textContent = hasReviews ? data.average : "—";
  document.getElementById("dAvgStars").textContent = hasReviews ? renderStars(data.average) : "☆☆☆☆☆";
  document.getElementById("dAvgCount").textContent = hasReviews
    ? `${data.totalCount} ${data.totalCount === 1 ? "reseña" : "reseñas"}`
    : "Sin reseñas";
  document.getElementById("dReviewTotal").textContent = hasReviews
    ? `${data.totalCount} opiniones reales`
    : "Reseñas locales de usuarios";

  const statVer = document.getElementById("statVersionVal");
  if (statVer && pkgInfo.version) statVer.textContent = pkgInfo.version;
  const statSize = document.getElementById("statSizeVal");
  if (statSize && pkgInfo.downloadSize) statSize.textContent = pkgInfo.downloadSize;
  const statLic = document.getElementById("statLicenseVal");
  if (statLic && pkgInfo.license) statLic.textContent = pkgInfo.license;
  const statOrig = document.getElementById("statOriginVal");
  if (statOrig && pkgInfo.repo) statOrig.textContent = pkgInfo.repo;

  const specsEl = document.getElementById("dSpecs");
  if (specsEl && pkgInfo.repoUrl) {
    const upUrl = pkgInfo.upstreamUrl || pkgInfo.repoUrl;
    const linksHtml = `
      <div class="official-links-row" style="grid-column: 1 / -1;">
        <button type="button" class="official-link-btn" data-url="${escapeHtml(upUrl)}">🌐 Sitio web oficial</button>
        <button type="button" class="official-link-btn" data-url="${escapeHtml(pkgInfo.repoUrl)}">📦 Ficha en repositorio oficial</button>
      </div>
    `;
    const existing = specsEl.querySelector(".official-links-row");
    if (existing) existing.remove();
    specsEl.insertAdjacentHTML("beforeend", linksHtml);
    specsEl.querySelectorAll(".official-link-btn").forEach(btn => {
      btn.addEventListener("click", () => openExternalUrl(btn.dataset.url));
    });
  }

  const barsEl = document.getElementById("dRatingBars");
  barsEl.innerHTML = [5, 4, 3, 2, 1].map(star => {
    const pct = (data.breakdown && data.breakdown[String(star)]) || 0;
    return `
      <div class="r-bar-row">
        <span class="r-bar-lbl">${star}★</span>
        <div class="r-bar-track"><div class="r-bar-fill" style="width:${pct}%"></div></div>
        <span class="r-bar-pct">${pct}%</span>
      </div>
    `;
  }).join("");

  const listEl = document.getElementById("dReviewsList");
  if (!hasReviews) {
    listEl.innerHTML = `<div class="empty-reviews">Aún no hay comentarios reales para esta aplicación. ¡Sé el primero en dejar tu opinión!</div>`;
    return;
  }

  listEl.innerHTML = (data.reviews || []).map(r => `
    <div class="review-item">
      <div class="rev-head">
        <div class="rev-user">
          <div class="rev-avatar" style="background:${escapeHtml(r.color || "#3b82f6")}">${escapeHtml(r.initials || "U")}</div>
          <div>
            <div class="rev-author">${escapeHtml(r.author)}</div>
            <div class="rev-date">${escapeHtml(r.date)}</div>
          </div>
        </div>
        <div class="rev-stars">${renderStars(r.rating)}</div>
      </div>
      <div class="rev-text">${escapeHtml(r.comment)}</div>
    </div>
  `).join("");
}

async function openExternalUrl(url) {
  if (!url) return;
  await fetch("/api/open-url", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ url })
  });
}

async function loadAppReviews(appId) {
  try {
    const res = await fetch(`/api/reviews/${encodeURIComponent(appId)}`);
    if (!res.ok) return;
    const data = await res.json();
    if (currentDetailAppId === appId) renderReviewsData(data);
  } catch (err) {
    console.error(err);
  }
}

function openDetail(app, pushHistory = true) {
  if (pushHistory && currentDetailAppId && currentDetailAppId !== app.id) {
    detailHistory.push(currentDetailAppId);
  }
  currentDetailAppId = app.id;

  document.getElementById("exploreBlocks").style.display = "none";
  document.getElementById("listHeader").classList.add("hidden");
  document.getElementById("appGrid").classList.add("hidden");
  document.getElementById("appDetailView").classList.remove("hidden");

  const catName = catLabels[app.category] || app.category;
  document.getElementById("dCrumbCat").textContent = `${catName} › ${app.name}`;
  document.getElementById("detailBackBtn").textContent = detailHistory.length
    ? "← Volver a la app anterior"
    : "← Volver al catálogo";

  document.getElementById("dIconWrap").innerHTML = `<img src="/api/icon/${encodeURIComponent(app.id)}" alt="">`;
  document.getElementById("dName").textContent = app.name;
  document.getElementById("dDev").textContent = app.developer;

  const srcName = app.source === "flatpak" ? "Flathub" : "Arch Repository";
  document.getElementById("dTags").innerHTML = `
    <span class="d-tag">${escapeHtml(catName)}</span>
    <span class="d-tag">${escapeHtml(srcName)}</span>
    <span class="d-tag">${escapeHtml(app.pkg)}</span>
  `;

  const actions = document.getElementById("dActions");
  actions.innerHTML = app.installed
    ? `<button class="d-btn open" id="dOpenBtn">Abrir aplicación</button>
       <button class="d-btn danger" id="dDelBtn">Desinstalar</button>`
    : `<button class="d-btn primary" id="dInstBtn">Instalar ahora</button>`;

  if (app.installed) {
    document.getElementById("dOpenBtn").onclick = () => launchApp(app.exec);
    document.getElementById("dDelBtn").onclick = () => runPkgAction("uninstall", app.source, app.pkg, app.name);
  } else {
    document.getElementById("dInstBtn").onclick = () => runPkgAction("install", app.source, app.pkg, app.name);
  }

  document.getElementById("dStatsStrip").innerHTML = `
    <div class="stat-box"><span class="stat-val" id="statVersionVal">Consultando...</span><span class="stat-lbl">Versión real</span></div>
    <div class="stat-box"><span class="stat-val" id="statSizeVal">${escapeHtml(app.size)}</span><span class="stat-lbl">Tamaño real</span></div>
    <div class="stat-box"><span class="stat-val" id="statLicenseVal">Verificando...</span><span class="stat-lbl">Licencia</span></div>
    <div class="stat-box"><span class="stat-val" id="statOriginVal">${escapeHtml(srcName)}</span><span class="stat-lbl">Origen verificado</span></div>
  `;

  document.getElementById("dDesc").textContent = app.desc;
  document.getElementById("dSpecs").innerHTML = `
    <div class="spec-item"><span class="spec-k">Desarrollador / Editor</span><span class="spec-v">${escapeHtml(app.developer)}</span></div>
    <div class="spec-item"><span class="spec-k">Paquete del sistema</span><span class="spec-v">${escapeHtml(app.pkg)}</span></div>
    <div class="spec-item"><span class="spec-k">Origen de descarga</span><span class="spec-v">${escapeHtml(srcName)}</span></div>
    <div class="spec-item"><span class="spec-k">Comando de lanzamiento</span><span class="spec-v">${escapeHtml(app.exec)}</span></div>
  `;

  document.getElementById("dDevAvatar").textContent = (app.developer || "A")[0].toUpperCase();
  document.getElementById("dDevName").textContent = app.developer;
  document.getElementById("dDevSub").textContent = `Paquete mantenido vía ${srcName}`;
  document.getElementById("dMoreCatBtn").onclick = () => selectTab(app.category);

  const simList = findSimilarApps(app);
  const simEl = document.getElementById("dSimilarList");
  simEl.innerHTML = "";
  for (const s of simList) {
    const item = document.createElement("div");
    item.className = "sim-row";
    item.innerHTML = `
      <div class="sim-ico"><img src="/api/icon/${encodeURIComponent(s.id)}" alt=""></div>
      <div class="sim-info">
        <div class="sim-name">${escapeHtml(s.name)}</div>
        <div class="sim-meta">${escapeHtml(s.developer)} • ★ ${escapeHtml(s.rating)}</div>
      </div>
      <button class="sim-pill ${s.installed ? "open" : ""}">${s.installed ? "Abrir" : "Instalar"}</button>
    `;
    item.querySelector(".sim-pill").addEventListener("click", (e) => {
      e.stopPropagation();
      if (s.installed) launchApp(s.exec);
      else runPkgAction("install", s.source, s.pkg, s.name);
    });
    item.addEventListener("click", () => openDetail(s, true));
    simEl.appendChild(item);
  }

  document.querySelector(".main").scrollTo({ top: 0, behavior: "smooth" });
  loadAppReviews(app.id);
}

function goBackDetail() {
  if (detailHistory.length > 0) {
    const prevId = detailHistory.pop();
    const prevApp = allApps.find(a => a.id === prevId);
    if (prevApp) {
      openDetail(prevApp, false);
      return;
    }
  }
  if (currentDetailAppId) {
    showCatalogView();
    return;
  }
  document.getElementById("searchInput").value = "";
  selectTab("explore");
}

async function runPkgAction(action, source, pkg, name) {
  const banner = document.getElementById("jobBanner");
  const txt = document.getElementById("jobText");
  const fill = document.getElementById("jobFill");
  banner.classList.remove("hidden");
  txt.textContent = `${action === "install" ? "Instalando" : "Desinstalando"} ${name} (${pkg})...`;
  fill.style.width = "25%";

  const res = await fetch(`/api/${action}`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ pkg, source })
  });
  const { jobId } = await res.json();

  const poll = setInterval(async () => {
    const r = await fetch(`/api/jobs/${encodeURIComponent(jobId)}`);
    const j = await r.json();
    fill.style.width = `${j.progress || 50}%`;
    txt.textContent = `${name}: ${j.log || j.status}`;
    if (j.status === "done" || j.status === "error") {
      clearInterval(poll);
      await loadCatalog(document.getElementById("searchInput").value.trim());
      setTimeout(() => banner.classList.add("hidden"), 2500);
    }
  }, 800);
}

async function launchApp(cmd) {
  await fetch("/api/launch", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ exec: cmd })
  });
}

document.querySelectorAll(".nav-item").forEach(btn => {
  btn.addEventListener("click", () => selectTab(btn.dataset.tab));
});

document.querySelectorAll(".hero-card, .col-tile").forEach(el => {
  el.addEventListener("click", () => {
    const f = el.dataset.filter || "explore";
    selectTab(f);
  });
});

document.getElementById("backBtn").addEventListener("click", goBackDetail);
document.getElementById("detailBackBtn").addEventListener("click", goBackDetail);

document.getElementById("resetFilterBtn").addEventListener("click", () => {
  document.getElementById("searchInput").value = "";
  selectTab("explore");
});

document.getElementById("themeBtn").addEventListener("click", () => {
  document.body.classList.toggle("light");
});

document.querySelectorAll("#starPicker .star-btn").forEach(btn => {
  btn.addEventListener("click", () => {
    selectedStars = Number(btn.dataset.star) || 5;
    document.querySelectorAll("#starPicker .star-btn").forEach(b => {
      b.classList.toggle("active", Number(b.dataset.star) <= selectedStars);
    });
  });
});

document.getElementById("reviewForm").addEventListener("submit", async (e) => {
  e.preventDefault();
  if (!currentDetailAppId) return;
  const commentEl = document.getElementById("reviewComment");
  const authorEl = document.getElementById("reviewAuthor");
  const comment = commentEl.value.trim();
  if (!comment) return;

  const res = await fetch(`/api/reviews/${encodeURIComponent(currentDetailAppId)}`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      author: authorEl.value.trim() || "Usuario Aphelio",
      rating: selectedStars,
      comment
    })
  });
  if (res.ok) {
    const data = await res.json();
    commentEl.value = "";
    renderReviewsData(data);
  }
});

document.getElementById("searchInput").addEventListener("input", e => {
  clearTimeout(searchTimer);
  const val = e.target.value.trim();
  searchTimer = setTimeout(() => {
    showCatalogView();
    loadCatalog(val);
  }, 280);
});

loadCatalog();
