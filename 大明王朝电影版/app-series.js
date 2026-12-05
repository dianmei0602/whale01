(() => {
  "use strict";

  const PROGRESS_KEY = "daming-full-series-progress-v1";
  const LEGACY_PROGRESS_KEY = "daming-cinema-reading-v1";
  const APP_ICON = "../大明王朝iOS/assets/app-icon-192.png";
  const THREADS = ["边患线", "财政线", "党争线"];
  const THREAD_SHORT = { 边患线: "边患", 财政线: "财政", 党争线: "党争" };
  const EPISODE_QUESTIONS = [
    "一支求生起事的队伍，怎样变成能收税、能派役的王朝？",
    "长江只能有一个主人，朱元璋为什么能赢下决战？",
    "新朝怎样把人、兵和钱重新写进账册？",
    "废掉丞相之后，谁来承接皇帝的权力？",
    "削藩为何反而把兵权推回藩王手里？",
    "皇帝亲自守边，能补上被拆掉的功臣与藩王吗？",
    "收缩海外工程省下的钱，去了哪里？",
    "一支久未整训的大军，为什么被一个内官推上绝路？",
    "皇帝被俘后，谁有权替一座城决定存亡？",
    "夺门后的朝廷，怎样把皇权交给身边人？",
    "没有强人的修补，能撑住不断扩大的账吗？",
    "皇帝绕过外朝，会把国家带向哪里？",
    "一场礼制之争，为什么变成几十年党争？",
    "海禁、私贸与倭患，刀从哪里来？",
    "一条鞭与开关，为什么成了唯一真正有效的应对？",
    "张居正死后，留下的银额为什么反而更容易被加派？",
    "一个边地政权怎样在明朝的账册外长大？",
    "厂卫与党争合流后，谁还能替国家担责？",
    "每一次救急的加派，为什么把王朝推得更近煤山？",
    "北京已失，南明还能靠什么维持一个朝廷？"
  ];

  const ICONS = {
    film: '<svg viewBox="0 0 24 24" aria-hidden="true"><rect x="3" y="4" width="18" height="16" rx="2"/><path d="M7 4v16M17 4v16M3 9h4M3 15h4M17 9h4M17 15h4"/></svg>',
    list: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M8 6h12M8 12h12M8 18h12"/><path d="M4 6h.01M4 12h.01M4 18h.01" stroke-width="2.5"/></svg>',
    people: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="9" cy="8" r="3"/><path d="M3.5 19c.8-3.4 2.7-5 5.5-5s4.7 1.6 5.5 5"/><circle cx="17" cy="9" r="2.2"/><path d="M16 14c2.5 0 4 1.4 4.5 4"/></svg>',
    atlas: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="8.5"/><path d="M3.8 12h16.4M12 3.5c2.2 2.4 3.3 5.2 3.3 8.5S14.2 18.1 12 20.5C9.8 18.1 8.7 15.3 8.7 12S9.8 5.9 12 3.5Z"/></svg>',
    arrow: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M9 5l7 7-7 7"/></svg>',
    left: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M15 5l-7 7 7 7"/></svg>',
    close: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 6l12 12M18 6L6 18"/></svg>',
    info: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="M12 10.5V17M12 7h.01"/></svg>',
    graph: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="6" cy="12" r="2.5"/><circle cx="18" cy="6" r="2.5"/><circle cx="18" cy="18" r="2.5"/><path d="M8.3 10.9l7.4-3.8M8.3 13.1l7.4 3.8"/></svg>',
    map: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 6.5l5-2.2 6 2.2 5-2.2v13.2l-5 2.2-6-2.2-5 2.2V6.5Z"/><path d="M9 4.3v13.2M15 6.5v13.2"/></svg>',
    search: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="10.8" cy="10.8" r="6.3"/><path d="M15.5 15.5L20 20"/></svg>'
  };

  const els = {
    app: document.getElementById("app"),
    topbar: document.getElementById("topbar"),
    content: document.getElementById("content"),
    tabbar: document.getElementById("tabbar"),
    progress: document.getElementById("globalProgress"),
    dock: document.getElementById("readingDock"),
    overlay: document.getElementById("overlayRoot"),
    toast: document.getElementById("toast"),
    routeStatus: document.getElementById("routeStatus"),
    statusTime: document.getElementById("statusTime")
  };

  const state = {
    atlas: null,
    series: null,
    metrics: null,
    rawMetrics: null,
    fallbacks: { PERSON_FALLBACK: {}, PERSON_STAGE_DOSSIERS: {}, EVENT_FALLBACK: {} },
    route: parseRoute(location.hash),
    sheetStack: [],
    activeScene: 0,
    peopleScope: "episode",
    scrollPositions: new Map(),
    scrollFrame: 0,
    saveTimer: 0,
    loading: true,
    error: ""
  };

  let progressStore = loadProgressStore();

  function parseRoute(hash) {
    const clean = String(hash || "").replace(/^#\/?/, "");
    const [name = "home", episodeId = "", scene = ""] = clean.split("/");
    if (name === "reader") {
      return { name, episodeId: episodeId || null, scene: Math.max(0, Number(scene) || 0) };
    }
    if (name === "episode" || name === "people") {
      return { name, episodeId: episodeId || null };
    }
    if (["home", "catalog", "atlas"].includes(name)) return { name };
    return { name: "home" };
  }

  function routeHash(route) {
    if (route.name === "reader") return `#reader/${route.episodeId || "ep01"}/${route.scene || 0}`;
    if (route.name === "episode" || route.name === "people") {
      return `#${route.name}/${route.episodeId || progressStore.activeEpisodeId || "ep01"}`;
    }
    return `#${route.name}`;
  }

  function routeKey(route) {
    return `${route.name}:${route.episodeId || ""}:${route.scene ?? ""}`;
  }

  function makeProgress(episodeId) {
    return { episodeId, scene: 0, ratio: 0, total: 0, updatedAt: null };
  }

  function loadProgressStore() {
    try {
      const saved = JSON.parse(localStorage.getItem(PROGRESS_KEY) || "null");
      if (saved?.episodes) {
        return {
          activeEpisodeId: saved.activeEpisodeId || "ep01",
          episodes: saved.episodes
        };
      }
      const legacy = JSON.parse(localStorage.getItem(LEGACY_PROGRESS_KEY) || "null");
      if (legacy) {
        const migrated = {
          episodeId: "ep09",
          scene: Math.max(0, Number(legacy.scene) || 0),
          ratio: Math.max(0, Number(legacy.ratio) || 0),
          total: Math.max(0, Number(legacy.total) || 0),
          updatedAt: legacy.updatedAt || null
        };
        return { activeEpisodeId: "ep09", episodes: { ep09: migrated } };
      }
    } catch {
      // Start clean if storage is malformed.
    }
    return { activeEpisodeId: "ep01", episodes: {} };
  }

  function saveProgressStore() {
    try {
      localStorage.setItem(PROGRESS_KEY, JSON.stringify(progressStore));
    } catch {
      // Reading remains available when storage is unavailable.
    }
  }

  function progressFor(episodeId) {
    return progressStore.episodes[episodeId] || makeProgress(episodeId);
  }

  function currentProgress() {
    return progressFor(currentEpisodeId());
  }

  function currentEpisodeId() {
    return state.route.episodeId || progressStore.activeEpisodeId || "ep01";
  }

  function episodeById(id) {
    return state.series?.episodes.find((episode) => episode.id === id)
      || state.series?.episodes[0]
      || null;
  }

  function currentEpisode() {
    return episodeById(currentEpisodeId());
  }

  function setActiveEpisode(episodeId) {
    if (!episodeId) return;
    progressStore.activeEpisodeId = episodeId;
    saveProgressStore();
  }

  function escapeHtml(value) {
    return String(value ?? "")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
      .replace(/'/g, "&#39;");
  }

  function shortText(value, max = 36) {
    const text = String(value || "").replace(/\s+/g, " ").trim();
    return text.length > max ? `${text.slice(0, max)}…` : text;
  }

  function initialOf(name) {
    return String(name || "史").slice(-1);
  }

  function splitParagraphs(text, target = 180) {
    const source = String(text || "").trim();
    if (!source) return [];
    const sentences = source.match(/[^。！？；]+[。！？；]?/g) || [source];
    const paragraphs = [];
    let current = "";
    for (const sentence of sentences) {
      if (current.length && current.length + sentence.length > target) {
        paragraphs.push(current);
        current = sentence;
      } else {
        current += sentence;
      }
    }
    if (current) paragraphs.push(current);
    return paragraphs;
  }

  function episodeLabel(episode) {
    return `EP.${String(episode.no).padStart(2, "0")} / 20`;
  }

  function episodeQuestion(episode) {
    return EPISODE_QUESTIONS[episode.no - 1] || "这一步最终由谁付账？";
  }

  function minutesLabel(episode) {
    return `约${episode.metrics.estimatedMinutes}分钟`;
  }

  function phaseClass(phase) {
    return `phase-${String(phase || "").replace(/[^\u4e00-\u9fa5]/g, "")}`;
  }

  function personById(id) {
    const atlasPerson = state.atlas?.people?.find((person) => person.id === id);
    const fallback = state.fallbacks.PERSON_FALLBACK?.[id] || {};
    if (!atlasPerson && !fallback.name) return null;
    const merged = { ...fallback, ...(atlasPerson || {}), id };
    if ((!Array.isArray(merged.stages) || !merged.stages.length) && state.fallbacks.PERSON_STAGE_DOSSIERS?.[id]) {
      merged.stages = state.fallbacks.PERSON_STAGE_DOSSIERS[id];
    }
    return merged;
  }

  function eventById(id) {
    const atlasEvent = state.atlas?.events?.find((event) => event.id === id);
    const fallback = state.fallbacks.EVENT_FALLBACK?.[id] || {};
    const event = { ...fallback, ...(atlasEvent || {}), id };
    event.date = event.date || event.time?.display || (event.year ? String(event.year) : "");
    return event;
  }

  function sourceLabel() {
    const sourceMap = new Map((state.atlas?.sources || []).map((source) => [source.id, source]));
    const names = [sourceMap.get("mingshi")?.title, sourceMap.get("mingshilu")?.title].filter(Boolean);
    return names.length
      ? `${names.join("、")}｜卷次、篇目与页码待史料校录`
      : "《明史》《明实录》书目级引用｜卷次、篇目与页码待史料校录";
  }

  function castUsage(episode) {
    const usage = new Map();
    for (const scene of episode.scenes) {
      for (const id of scene.castIds) usage.set(id, (usage.get(id) || 0) + 1);
    }
    return usage;
  }

  function topThreads(scene) {
    return Object.entries(scene.metrics.threads || {})
      .filter(([, count]) => count > 0)
      .sort((a, b) => b[1] - a[1]);
  }

  function episodeFromRoute(route = state.route) {
    return episodeById(route.episodeId || progressStore.activeEpisodeId || "ep01");
  }

  function posterRouteSvg(episode) {
    const places = (episode.placeNames.length ? episode.placeNames : [episode.title]).slice(0, 5);
    const points = places.map((name, index) => {
      const x = 55 + index * (280 / Math.max(1, places.length - 1));
      const y = 145 + Math.sin((index + episode.no) * 1.15) * 46 + index * 11;
      return { name, x, y };
    });
    const path = points.map((point, index) => `${index ? "L" : "M"}${point.x.toFixed(1)} ${point.y.toFixed(1)}`).join(" ");
    return `
      <svg class="film-card-map" viewBox="0 0 393 454" role="img" aria-label="${escapeHtml(episode.title)}行动路线示意图，节点按场景顺序排列">
        <rect width="393" height="454" fill="#11100e"/>
        <g opacity=".5" stroke="#392f27" fill="none">
          <path d="M38 88H355M38 178H355M38 268H355M38 358H355"/>
          <path d="M75 45V406M155 45V406M235 45V406M315 45V406"/>
        </g>
        <path d="${path}" fill="none" stroke="#70baa8" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
        ${points.map((point, index) => `
          <circle cx="${point.x}" cy="${point.y}" r="${index === 0 ? 6 : 4}" fill="${index === 0 ? "#70baa8" : "#b3aa9c"}"/>
        `).join("")}
        <text x="345" y="35" text-anchor="end" fill="#8a8175" font-size="11" font-family="PingFang SC, sans-serif">行动路线示意</text>
      </svg>
    `;
  }

  function actionChartSvg(episode) {
    const scenes = episode.scenes;
    const width = 360;
    const height = 180;
    const left = 24;
    const right = 14;
    const top = 18;
    const chartHeight = 112;
    const denominator = Math.max(1, scenes.length - 1);
    const xAt = (index) => left + (index / denominator) * (width - left - right);
    const yAt = (load) => top + (1 - load) * chartHeight;
    const stroke = { 边患线: "#70baa8", 财政线: "#b1b1b1", 党争线: "#625c54" };
    const dash = { 边患线: "", 财政线: "5 5", 党争线: "2 5" };
    const maxBeats = Math.max(1, ...scenes.map((scene) => scene.metrics.beatCount));

    return `
      <svg class="action-svg" viewBox="0 0 ${width} ${height}" role="img" aria-label="${escapeHtml(episode.title)}三线行动动线图">
        <g stroke="#2e2822">
          ${[0, .5, 1].map((tick) => `<path d="M${left} ${top + tick * chartHeight}H${width - right}"/>`).join("")}
        </g>
        ${THREADS.map((thread) => {
          const points = scenes.map((scene, index) => `${xAt(index).toFixed(1)},${yAt(scene.metrics.threadLoads?.[thread] || 0).toFixed(1)}`).join(" ");
          return `<polyline points="${points}" fill="none" stroke="${stroke[thread]}" stroke-width="${thread === "边患线" ? 2.5 : 1.6}" stroke-dasharray="${dash[thread]}" stroke-linejoin="round" stroke-linecap="round"/>`;
        }).join("")}
        ${scenes.map((scene, index) => `
          <rect x="${xAt(index) - 6}" y="${145 - (scene.metrics.beatCount / maxBeats) * 18}" width="12" height="${(scene.metrics.beatCount / maxBeats) * 18}" rx="2" fill="#302a23"/>
        `).join("")}
        <text x="${left}" y="12" fill="#8a8378" font-size="11">三线强度</text>
        <text x="${width - right}" y="12" text-anchor="end" fill="#8a8378" font-size="11">Beat密度</text>
        <text x="${left}" y="174" fill="#8a8378" font-size="11">场1</text>
        <text x="${width - right}" y="174" text-anchor="end" fill="#8a8378" font-size="11">场${scenes.length}</text>
      </svg>
    `;
  }

  function threadLegendMarkup(episode) {
    const totals = Object.fromEntries(THREADS.map((thread) => [thread, 0]));
    for (const scene of episode.scenes) {
      for (const thread of THREADS) totals[thread] += scene.metrics.threadLoads?.[thread] || 0;
    }
    return THREADS.map((thread) => `<span><i class="thread-mark ${thread === "边患线" ? "accent" : thread === "财政线" ? "neutral" : "faint"}"></i>${THREAD_SHORT[thread]} ${Math.round((totals[thread] / Math.max(1, episode.scenes.length)) * 100)}</span>`).join("");
  }

  function routeStripMarkup(episode) {
    const places = episode.placeNames.slice(0, 8);
    if (!places.length) return `<p class="atlas-note">本集原事件未提供明确地点。</p>`;
    return `
      <div class="route-strip" aria-label="本集地点顺序">
        ${places.map((place, index) => `
          <span class="route-node"><i>${index + 1}</i><b>${escapeHtml(shortText(place, 9))}</b></span>
        `).join("")}
      </div>
    `;
  }

  function seriesThreadSvg() {
    const series = state.metrics.series;
    const width = Math.max(900, series.length * 46 + 70);
    const height = 250;
    const left = 36;
    const right = 20;
    const top = 28;
    const chartHeight = 142;
    const denominator = Math.max(1, series.length - 1);
    const xAt = (index) => left + (index / denominator) * (width - left - right);
    const yAt = (load) => top + (1 - load) * chartHeight;
    const stroke = { 边患线: "#70baa8", 财政线: "#b1b1b1", 党争线: "#625c54" };
    const dash = { 边患线: "", 财政线: "6 5", 党争线: "2 5" };
    return `
      <svg class="series-svg" viewBox="0 0 ${width} ${height}" role="img" aria-label="二十集边患、财政、党争三线行动动线">
        <g stroke="#2c2721">
          ${[0, .5, 1].map((tick) => `<path d="M${left} ${top + tick * chartHeight}H${width - right}"/>`).join("")}
        </g>
        ${THREADS.map((thread) => {
          const values = series.map((episode) => episode.threadLoads?.[thread] || 0);
          const points = values.map((load, index) => `${xAt(index).toFixed(1)},${yAt(load).toFixed(1)}`).join(" ");
          return `<polyline points="${points}" fill="none" stroke="${stroke[thread]}" stroke-width="${thread === "边患线" ? 2.5 : 1.5}" stroke-dasharray="${dash[thread]}" stroke-linejoin="round"/>`;
        }).join("")}
        ${series.map((episode, index) => `
          <circle cx="${xAt(index)}" cy="${yAt(Math.max(...THREADS.map((thread) => episode.threadLoads?.[thread] || 0)))}" r="${episode.id === currentEpisodeId() ? 5 : 2.5}" fill="${episode.id === currentEpisodeId() ? "#70baa8" : "#766c60"}"/>
          <text x="${xAt(index)}" y="201" text-anchor="middle" fill="#8a8378" font-size="11">${episode.no}</text>
        `).join("")}
        <text x="${left}" y="226" fill="#8a8378" font-size="11">1351</text>
        <text x="${width - right}" y="226" text-anchor="end" fill="#8a8378" font-size="11">1662</text>
      </svg>
    `;
  }

  function seriesDensitySvg() {
    const series = state.metrics.series;
    const width = Math.max(900, series.length * 46 + 70);
    const height = 128;
    const left = 36;
    const right = 20;
    const base = 96;
    const top = 18;
    const denominator = Math.max(1, series.length - 1);
    const maxBeats = Math.max(...series.map((episode) => episode.beats));
    const xAt = (index) => left + (index / denominator) * (width - left - right);
    return `
      <svg class="series-svg density-svg" viewBox="0 0 ${width} ${height}" role="img" aria-label="二十集Beat数量分布">
        <path d="M${left} ${base}H${width - right}" stroke="#3a322a"/>
        ${series.map((episode, index) => {
          const barHeight = (episode.beats / maxBeats) * (base - top);
          return `<rect x="${xAt(index) - 9}" y="${base - barHeight}" width="18" height="${barHeight}" rx="2" fill="${episode.id === currentEpisodeId() ? "#70baa8" : "#40382f"}"/>`;
        }).join("")}
        ${series.map((episode, index) => `<text x="${xAt(index)}" y="114" text-anchor="middle" fill="#8a8378" font-size="11">${episode.no}</text>`).join("")}
      </svg>
    `;
  }

  function seriesYearPulseSvg() {
    const years = state.rawMetrics?.timeline?.years || [];
    const width = Math.max(1180, years.length * 4 + 72);
    const height = 150;
    const left = 36;
    const right = 20;
    const base = 112;
    const top = 22;
    const maxEvents = Math.max(1, ...years.map((year) => year.eventCount || 0));
    const xAt = (index) => left + (index / Math.max(1, years.length - 1)) * (width - left - right);
    const markers = [1351, 1368, 1425, 1449, 1450, 1583, 1644, 1662];
    return `
      <svg class="series-svg year-pulse-svg" viewBox="0 0 ${width} ${height}" role="img" aria-label="1351至1662逐年事件密度">
        <path d="M${left} ${base}H${width - right}" stroke="#3a322a"/>
        ${years.map((year, index) => {
          const barHeight = (year.eventCount / maxEvents) * (base - top);
          return barHeight ? `<rect x="${xAt(index) - 1.5}" y="${base - barHeight}" width="3" height="${barHeight}" fill="${year.episodeNos?.includes(currentEpisode().no) ? "#70baa8" : "#50463b"}"/>` : "";
        }).join("")}
        ${markers.map((year) => {
          const index = years.findIndex((item) => item.year === year);
          const x = xAt(Math.max(0, index));
          return `<text x="${x}" y="132" text-anchor="middle" fill="#8a8378" font-size="11">${year}</text>`;
        }).join("")}
      </svg>
    `;
  }

  function actSummaryRows() {
    return state.series.acts.map((act) => {
      const episodes = state.series.episodes.filter((episode) => episode.actNo === act.no);
      const beats = episodes.reduce((sum, episode) => sum + episode.metrics.beatCount, 0);
      const chars = episodes.reduce((sum, episode) => sum + episode.metrics.chars, 0);
      return { ...act, episodes, beats, chars };
    });
  }

  function phaseForScene(index, count) {
    if (index === 0) return "起势";
    if (index === count - 1) return "余波";
    if (index === count - 2) return "代价";
    if (index === count - 3) return "反转";
    if (index < Math.ceil(count / 2)) return "加压";
    return "交汇";
  }

  function derivedQuestion(phase, events) {
    if (!events.length) return "这一步改变了什么？";
    if (events.length === 1) {
      return {
        起势: "局面从何处开始？",
        加压: "压力在这一步怎样形成？",
        交汇: "这一节点让哪几条线交汇？",
        反转: "局面为什么在这里转向？",
        代价: "谁为这一步付账？",
        余波: "这次转折留下了什么？"
      }[phase] || "这一节点改变了什么？";
    }
    return phase === "余波"
      ? "这些余波怎样进入下一幕？"
      : `从“${shortText(events[0].title, 12)}”到“${shortText(events.at(-1).title, 12)}”，局势怎样改变？`;
  }

  function beatRoleFor(beat, index, count) {
    if (index === 0) return "setup";
    if (index === count - 1) return "hook";
    if (/杀|斩|死|败|籍没|贬|罢|清算|代价/.test(beat.text)) return "cost";
    if (/决定|诏|立|请|拥立|夺门|议|不许|拒绝/.test(beat.text)) return "choice";
    if (/但|却|反|然而|于是|此后|明年|随即/.test(beat.text)) return "turn";
    return "pressure";
  }

  function actionLabelForBeat(text, index, count, event) {
    if (index === count - 1) return "危机移交";
    if (/粮|税|赋|银|钞|饷|漕|仓|户部|太仓/.test(text)) return "钱粮承压";
    if (/战|攻|围|败|守|退|骑|军|兵/.test(text)) return "军情逼近";
    if (/杀|斩|死|诛|狱|籍没|杖|罢|贬/.test(text)) return "生死立判";
    if (/诏|命|谕|立|废|封|册|议礼/.test(text)) return "名分落笔";
    if (/任|擢|迁|入阁|党|劾|荐/.test(text)) return "人事翻面";
    if (/于是|此后|随即|然而|但|却|反/.test(text)) return "局面转向";
    const categoryLabels = {
      外交: "贡市生变",
      制度: "制度落笔",
      财政: "财政收紧",
      战役: "战局推进",
      政变: "权力易手",
      人事: "人事翻面",
      宫斗: "宫闱加压",
      疑案: "疑云加深",
      暗杀: "生死立判",
      造反: "乱局扩散"
    };
    if (index === 0) return categoryLabels[event?.cat] || "局势铺开";
    return index < count / 2 ? "压力累积" : "后果扩散";
  }

  function normalizeNarrative(rawSeries, rawMetrics, atlas) {
    const ranges = [[1, 6], [7, 8], [9, 9], [10, 15], [16, 20]];
    const acts = atlas.editorial.acts.map((act, index) => {
      const [from, to] = ranges[index];
      return {
        ...act,
        no: index + 1,
        episodeIds: rawSeries.episodes.filter((episode) => episode.no >= from && episode.no <= to).map((episode) => episode.id)
      };
    });
    const episodes = rawSeries.episodes.map((rawEpisode) => {
      const actIndex = acts.findIndex((act) => act.episodeIds.includes(rawEpisode.id));
      const sceneCount = rawEpisode.scenes.length;
      const scenes = rawEpisode.scenes.map((rawScene, sceneIndex) => {
        const phase = phaseForScene(sceneIndex, sceneCount);
        const events = rawScene.events || [];
        const beats = events.flatMap((event) => event.beats.map((beat, beatIndex, list) => {
          const role = beatRoleFor(beat, beatIndex, list.length);
          return {
            id: beat.id,
            order: beat.beatIndex,
            role,
            actionLabel: actionLabelForBeat(beat.text, beatIndex, list.length, event),
            text: beat.text,
            segments: [{ eventId: event.id, text: beat.text }],
            sourceEventIds: [event.id],
            castIds: event.peopleIds || [],
            place: event.place || "",
            threads: event.threads || [],
            uncertaintyFlags: event.uncertaintyFlags || [],
            sourceRefs: event.sourceRefs || []
          };
        }));
        const threadCounts = Object.fromEntries(THREADS.map((thread) => [thread, 0]));
        for (const event of events) {
          for (const thread of event.threads || []) {
            if (thread in threadCounts) threadCounts[thread] += 1;
          }
        }
        const placeNames = [...new Set(events.flatMap((event) => String(event.place || "").split(/[；;、]/).map((value) => value.trim()).filter(Boolean)))];
        const chars = events.reduce((sum, event) => sum + (event.textLength || 0), 0);
        return {
          id: rawScene.id,
          no: rawScene.no,
          phase,
          title: rawScene.title,
          question: derivedQuestion(phase, events),
          date: rawScene.time?.display || "",
          eventIds: rawScene.eventIds,
          castIds: rawScene.castIds || [],
          placeNames,
          placeRefs: events.flatMap((event) => event.placeRefs || []),
          threads: [...new Set(events.flatMap((event) => event.threads || []))],
          cost: events.at(-1)?.cost || "",
          hook: events.at(-1)?.hook || "",
          beats,
          metrics: {
            eventCount: rawScene.eventCount,
            beatCount: beats.length,
            castCount: rawScene.castCount,
            placeCount: rawScene.placeCount,
            threads: threadCounts,
            threadLoads: Object.fromEntries(THREADS.map((thread) => [thread, (rawScene.threadIntensity?.[thread]?.score || 0) / 100])),
            uncertaintyCount: rawScene.uncertaintyCount || 0,
            chars,
            estimatedMinutes: Math.max(1, Math.round(chars / 420))
          }
        };
      });
      const sceneEventIds = scenes.flatMap((scene) => scene.eventIds);
      const sceneEvents = rawEpisode.scenes.flatMap((scene) => scene.events || []);
      const threadCounts = Object.fromEntries(THREADS.map((thread) => [thread, 0]));
      for (const event of sceneEvents) {
        for (const thread of event.threads || []) if (thread in threadCounts) threadCounts[thread] += 1;
      }
      const chars = scenes.reduce((sum, scene) => sum + scene.metrics.chars, 0);
      const placeNames = [...new Set(scenes.flatMap((scene) => scene.placeNames))];
      return {
        id: rawEpisode.id,
        no: rawEpisode.no,
        actNo: actIndex + 1,
        act: acts[actIndex]?.title || "",
        actYears: acts[actIndex]?.years || "",
        volume: rawEpisode.volume,
        title: rawEpisode.title,
        years: rawEpisode.years,
        yearsFrom: rawEpisode.yearStart,
        yearsTo: rawEpisode.yearEnd,
        intro: rawEpisode.intro,
        question: rawEpisode.hook,
        hook: rawEpisode.hook,
        eventIds: rawEpisode.eventIds || sceneEventIds,
        castIds: rawEpisode.castIds || [],
        placeNames,
        scenes,
        metrics: {
          sceneCount: scenes.length,
          eventCount: rawEpisode.stats?.events || rawEpisode.eventIds.length,
          beatCount: scenes.reduce((sum, scene) => sum + scene.metrics.beatCount, 0),
          castCount: rawEpisode.castIds?.length || 0,
          placeCount: placeNames.length,
          chars,
          estimatedMinutes: Math.max(1, Math.round(chars / 420)),
          threads: threadCounts,
          threadLoads: Object.fromEntries(THREADS.map((thread) => [thread, (rawEpisode.threadIntensity?.[thread]?.score || 0) / 100])),
          uncertaintyCount: rawEpisode.uncertaintyCount || 0
        }
      };
    });
    const totalChars = episodes.reduce((sum, episode) => sum + episode.metrics.chars, 0);
    const normalizedSeries = {
      meta: {
        episodeCount: episodes.length,
        sceneCount: episodes.reduce((sum, episode) => sum + episode.metrics.sceneCount, 0),
        beatCount: episodes.reduce((sum, episode) => sum + episode.metrics.beatCount, 0),
        eventCount: new Set(episodes.flatMap((episode) => episode.eventIds)).size,
        personCount: atlas.people.length,
        relationCount: atlas.relations.length,
        totalChars
      },
      acts,
      episodes
    };
    const normalizedMetrics = {
      meta: normalizedSeries.meta,
      series: episodes.map((episode) => ({
        id: episode.id,
        no: episode.no,
        act: episode.act,
        title: episode.title,
        years: episode.years,
        from: episode.yearsFrom,
        to: episode.yearsTo,
        scenes: episode.metrics.sceneCount,
        events: episode.metrics.eventCount,
        beats: episode.metrics.beatCount,
        chars: episode.metrics.chars,
        estimatedMinutes: episode.metrics.estimatedMinutes,
        cast: episode.metrics.castCount,
        places: episode.metrics.placeCount,
        threads: episode.metrics.threads,
        threadLoads: episode.metrics.threadLoads,
        uncertainty: episode.metrics.uncertaintyCount
      })),
      scenes: episodes.flatMap((episode) => episode.scenes.map((scene) => ({
        episodeId: episode.id,
        episodeNo: episode.no,
        sceneId: scene.id,
        sceneNo: scene.no,
        title: scene.title,
        phase: scene.phase,
        ...scene.metrics
      })))
    };
    return { series: normalizedSeries, metrics: normalizedMetrics };
  }

  function renderTopbar() {
    if (!state.series) {
      els.topbar.innerHTML = brandTopbar();
      return;
    }
    if (state.route.name === "home") {
      els.topbar.innerHTML = brandTopbar();
      return;
    }
    if (state.route.name === "reader") {
      const episode = currentEpisode();
      const progress = progressFor(episode.id);
      els.topbar.innerHTML = `
        <button class="icon-button" type="button" data-action="back-from-reader" aria-label="返回集页">${ICONS.left}</button>
        <div class="topbar-title">
          <span>第${episode.actNo}幕 · ${escapeHtml(episode.act)}</span>
          <b>${escapeHtml(episode.title)}</b>
        </div>
        <span class="topbar-meta" id="readerPercent">${Math.round(progress.total * 100)}%</span>
        <button class="icon-button" type="button" data-action="open-action" aria-label="查看本集行动动线">${ICONS.graph}</button>
      `;
      return;
    }

    const episode = currentEpisode();
    const titles = {
      catalog: ["五幕二十集", "全片篇目"],
      episode: [`第${episode?.actNo || "-"}幕 · ${episode?.act || ""}`, episode ? `${episodeLabel(episode)} · ${episode.title}` : "集页"],
      people: ["人物层", episode ? `${episodeLabel(episode)} · 本集人物` : "人物"],
      atlas: ["全片数据", "行动总图"]
    };
    const [subtitle, title] = titles[state.route.name] || ["大明王朝", "阅读"];
    const backAction = state.route.name === "catalog" ? "back-home" : "back-home";
    els.topbar.innerHTML = `
      <button class="icon-button" type="button" data-action="${backAction}" aria-label="返回">${ICONS.left}</button>
      <div class="topbar-title"><span>${escapeHtml(subtitle)}</span><b>${escapeHtml(title)}</b></div>
      <span class="topbar-meta">${state.route.name === "catalog" || state.route.name === "atlas" ? "20集" : state.route.name === "episode" ? `${episode?.scenes.length || 0}场` : episode ? `EP.${String(episode.no).padStart(2, "0")}` : ""}</span>
      <button class="icon-button" type="button" data-action="toast" data-message="可在篇目、人物、行动总图之间切换" aria-label="页面说明">${ICONS.info}</button>
    `;
  }

  function brandTopbar() {
    return `
      <div class="brand">
        <img src="${APP_ICON}" alt="">
        <div class="brand-copy"><b>大明王朝</b><span>二十集电影化阅读</span></div>
      </div>
      <div class="topbar-spacer"></div>
      <button class="icon-button" type="button" data-action="toast" data-message="全库检索可在下一步接入人物、事件、地点与史料字段" aria-label="搜索">${ICONS.search}</button>
    `;
  }

  function renderTabs() {
    const catalogActive = ["catalog", "episode", "reader"].includes(state.route.name);
    const items = [
      ["home", "放映", ICONS.film, state.route.name === "home"],
      ["catalog", "20集", ICONS.list, catalogActive],
      ["people", "人物", ICONS.people, state.route.name === "people"],
      ["atlas", "全图", ICONS.atlas, state.route.name === "atlas"]
    ];
    els.tabbar.innerHTML = items.map(([route, label, icon, active]) => `
      <button class="tab ${active ? "active" : ""}" type="button" data-route="${route}" aria-current="${active ? "page" : "false"}">
        ${icon}<span>${label}</span>
      </button>
    `).join("");
  }

  function renderHome() {
    const episode = episodeById(progressStore.activeEpisodeId || state.series.episodes[0].id);
    const progress = progressFor(episode.id);
    const scenes = episode.scenes;
    const resumeScene = scenes[Math.min(progress.scene, scenes.length - 1)];
    const hasProgress = progress.updatedAt || progress.scene > 0;
    const act = state.series.acts.find((item) => item.no === episode.actNo);
    return `
      <section class="page home-page">
        <header class="home-lead">
          <div>
            <h1>${hasProgress ? "继续放映" : "从第一集开始"}</h1>
            <p>${escapeHtml(episode.act)} · ${escapeHtml(episode.years)}</p>
          </div>
          <div class="home-count">五幕<br>二十集</div>
        </header>

        <article class="film-card">
          ${posterRouteSvg(episode)}
          <div class="film-meta"><span>第${episode.actNo}幕 · ${escapeHtml(episode.act)}</span><strong>EP.${String(episode.no).padStart(2, "0")}</strong></div>
          <div class="film-stamp" aria-hidden="true">第${episode.actNo}<br>幕</div>
          <div class="film-copy">
            <p class="film-years">${escapeHtml(episode.years)}</p>
            <h2>${escapeHtml(episode.title)}</h2>
            <p>${escapeHtml(episodeQuestion(episode))}</p>
          </div>
        </article>

        <button class="primary-action" type="button" data-action="resume">
          <span>${hasProgress ? "继续放映" : "开始第一场"}<small>${escapeHtml(resumeScene?.title || "进入本集")} · 第${episode.no}集</small></span>
          ${ICONS.arrow}
        </button>
        <button class="quiet-action" type="button" data-route="catalog">看完整篇目、${state.series.meta.sceneCount}场与${state.series.meta.beatCount}个Beat</button>

        <section class="act-strip" aria-label="五幕结构">
          <h2 class="section-heading">全片结构</h2>
          <div class="acts">
            ${state.series.acts.map((item) => `
              <button class="act ${item.no === episode.actNo ? "active" : ""}" type="button" data-action="open-act" data-act="${item.no}">
                <b>${escapeHtml(shortText(item.title.replace("·", ""), 4))}</b><span>${escapeHtml(item.years)}</span>
              </button>
            `).join("")}
          </div>
        </section>

        <section class="home-question">
          <span>当前这一幕</span>
          <p>${escapeHtml(shortText(act?.opening || episode.intro, 88))}</p>
        </section>

        <div class="facts" aria-label="全片规模">
          <div class="fact"><b>${state.series.meta.episodeCount}</b><span>集</span></div>
          <div class="fact"><b>${state.series.meta.sceneCount}</b><span>场</span></div>
          <div class="fact"><b>${state.series.meta.beatCount}</b><span>Beat</span></div>
        </div>
      </section>
    `;
  }

  function renderCatalog() {
    const activeId = currentEpisodeId();
    return `
      <section class="page catalog-page">
        <header class="catalog-head">
          <h1>五幕二十集</h1>
          <p>二十集覆盖 1351—1662，${state.series.meta.eventCount} 个事件分成 ${state.series.meta.sceneCount} 场、${state.series.meta.beatCount} 个可追溯 Beat；每个来源事件拆成 2–5 段，正文不改写。</p>
        </header>
        ${actSummaryRows().map((act) => `
          <section class="catalog-act" id="act-${act.no}">
            <header class="catalog-act-head">
              <span>第${act.no}幕 · ${escapeHtml(act.years)}</span>
              <h2>${escapeHtml(act.title)}</h2>
              <p>${escapeHtml(shortText(act.opening, 92))}</p>
              <div class="act-stats"><span>${act.episodes.length}集</span><span>${act.beats}个Beat</span><span>${Math.round(act.chars / 1000)}k字</span></div>
            </header>
            ${act.episodes.map((episode) => {
              const progress = progressFor(episode.id);
              const read = Math.round(progress.total * 100);
              return `
                <button class="catalog-episode ${episode.id === activeId ? "current" : ""}" type="button" data-action="open-episode" data-episode="${episode.id}">
                  <span class="catalog-no">${String(episode.no).padStart(2, "0")}</span>
                  <span class="catalog-copy"><b>${escapeHtml(episode.title)}</b><span>${escapeHtml(episode.years)} · ${episode.metrics.eventCount}事件 · ${episode.metrics.sceneCount}场 · ${episode.metrics.beatCount}Beat</span></span>
                  <span class="catalog-read">${read ? `${read}%` : "未读"}</span>
                </button>
              `;
            }).join("")}
          </section>
        `).join("")}
      </section>
    `;
  }

  function renderEpisode() {
    const episode = currentEpisode();
    const progress = progressFor(episode.id);
    const resumeIndex = Math.min(progress.scene, episode.scenes.length - 1);
    const resumeScene = episode.scenes[resumeIndex];
    const cast = [...episode.castIds].sort((a, b) => {
      const usage = castUsage(episode);
      return (usage.get(b) || 0) - (usage.get(a) || 0);
    });
    const topCast = cast.slice(0, 12);
    return `
      <section class="page episode-page">
        <header class="episode-head">
          <div class="episode-meta"><span>第${episode.actNo}幕 · ${escapeHtml(episode.act)}</span><span>${episodeLabel(episode)}</span></div>
          <h1>${escapeHtml(episode.title)}</h1>
          <p class="episode-question">${escapeHtml(episodeQuestion(episode))}</p>
          <p class="episode-hook">${escapeHtml(shortText(episode.intro, 126))}</p>
          <div class="episode-actions">
            <button class="primary-action" type="button" data-action="${progress.updatedAt || progress.scene > 0 ? "resume" : "start-episode"}">
              <span>${progress.updatedAt || progress.scene > 0 ? "继续放映" : "从第一场开始"}<small>${escapeHtml(resumeScene.title)}</small></span>
              ${ICONS.arrow}
            </button>
            <button class="round-secondary" type="button" data-action="open-action" aria-label="查看行动动线">${ICONS.graph}</button>
          </div>
        </header>

        <section class="episode-stats" aria-label="本集数据">
          <div><b>${episode.metrics.eventCount}</b><span>事件</span></div>
          <div><b>${episode.metrics.sceneCount}</b><span>场</span></div>
          <div><b>${episode.metrics.beatCount}</b><span>Beat</span></div>
          <div><b>${episode.metrics.estimatedMinutes}</b><span>分钟</span></div>
        </section>

        <section class="action-panel">
          <div class="action-panel-head"><h2>行动动线</h2><button type="button" data-action="open-action">展开数据</button></div>
          <div class="chart-scroll">${actionChartSvg(episode)}</div>
          <div class="thread-legend">${threadLegendMarkup(episode)}</div>
          ${routeStripMarkup(episode)}
        </section>

        <section class="scene-index" aria-labelledby="sceneIndexTitle">
          <h2 class="section-heading" id="sceneIndexTitle">${episode.scenes.length}场 · ${episode.metrics.beatCount}个Beat</h2>
          ${episode.scenes.map((scene, index) => `
            <button class="scene-row" type="button" data-action="open-scene" data-scene="${index}">
              <span class="scene-no">${String(scene.no).padStart(2, "0")}</span>
              <span class="scene-copy">
                <b>${escapeHtml(scene.title)}</b>
                <span><i class="phase-badge ${phaseClass(scene.phase)}">${escapeHtml(scene.phase)}</i>${scene.metrics.beatCount} Beat · ${scene.metrics.eventCount}事件 · ${escapeHtml(shortText(scene.question, 20))}</span>
              </span>
              <span class="scene-time">${scene.metrics.estimatedMinutes}分钟</span>
            </button>
          `).join("")}
        </section>

        <section class="cast-block">
          <div class="section-row"><h2 class="section-heading">本集人物 ${cast.length}</h2><button type="button" data-route="people">查看全部</button></div>
          <div class="cast-strip">
            ${topCast.map((id) => {
              const person = personById(id);
              return `<button class="cast-chip" type="button" data-action="open-person" data-person="${id}"><span class="cast-initial">${initialOf(person?.name)}</span><b>${escapeHtml(person?.name || id)}</b><span>${escapeHtml(shortText(person?.role || "", 10))}</span></button>`;
            }).join("")}
          </div>
        </section>

        <div class="utility-grid">
          <button class="utility-button" type="button" data-action="open-route">${ICONS.map}<span>按场次看地点转移</span></button>
          <button class="utility-button" type="button" data-action="open-action">${ICONS.graph}<span>三线强度、Beat与人物密度</span></button>
        </div>
      </section>
    `;
  }

  function renderBeat(beat, beatIndex, scene) {
    const segments = beat.segments.map((segment) => {
      const event = eventById(segment.eventId);
      return `
        <div class="beat-segment">
          <button class="beat-source" type="button" data-action="open-event" data-event="${segment.eventId}">
            <span>${escapeHtml(event.title || segment.eventId)}</span>
            ${ICONS.info}
          </button>
          <p>${escapeHtml(segment.text)}</p>
        </div>
      `;
    }).join("");
    const threads = (beat.threads || []).map((thread) => `<span>${escapeHtml(THREAD_SHORT[thread] || thread)}</span>`).join("");
    const people = beat.castIds.slice(0, 4).map((id) => {
      const person = personById(id);
      return `<button type="button" data-action="open-person" data-person="${id}">${escapeHtml(person?.name || id)}</button>`;
    }).join("");

    return `
      <article class="narrative-beat" data-beat-role="${beat.role}">
        <header>
          <span class="beat-number">${String(beatIndex + 1).padStart(2, "0")}</span>
          <b>${escapeHtml(beat.actionLabel)}</b>
          <div class="beat-threads">${threads}</div>
        </header>
        <div class="beat-body">${segments}</div>
        ${people ? `<footer class="beat-cast">${people}</footer>` : ""}
      </article>
    `;
  }

  function renderSceneFull(scene, index) {
    const episode = currentEpisode();
    const next = episode.scenes[index + 1];
    return `
      <section class="scene scene-phase ${phaseClass(scene.phase)}" id="scene-${index}" data-scene-index="${index}">
        <header class="scene-header">
          <div class="scene-heading-row">
            <div class="scene-marker"><b>第${String(scene.no).padStart(2, "0")}场</b><span>${escapeHtml(scene.phase)}</span></div>
            <h2>${escapeHtml(scene.title)}</h2>
          </div>
          <p class="scene-question">${escapeHtml(scene.question)}</p>
          <div class="scene-cast" aria-label="本场人物">
            ${scene.castIds.slice(0, 7).map((id) => {
              const person = personById(id);
              return `<button class="person-pill" type="button" data-action="open-person" data-person="${id}">${escapeHtml(person?.name || id)}</button>`;
            }).join("")}
          </div>
        </header>
        <div class="reading-body">
          <div class="narrative-beats">${scene.beats.map((beat, beatIndex) => renderBeat(beat, beatIndex, scene)).join("")}</div>
          <aside class="scene-ledger"><span>这一幕的代价</span><p>${escapeHtml(scene.cost || "原事件未单列代价。")}</p></aside>
          ${scene.hook ? `<p class="scene-hook">${escapeHtml(scene.hook)}</p>` : ""}
          <button class="scene-next" type="button" data-action="${next ? "next-scene" : "finish-episode"}" data-scene="${index + 1}">
            <span>${next ? "下一场" : "看完本集"}<b>${escapeHtml(next?.title || "回到集页")}</b></span>${ICONS.arrow}
          </button>
        </div>
      </section>
    `;
  }

  function renderReader() {
    const episode = currentEpisode();
    const nextEpisode = state.series.episodes.find((item) => item.no === episode.no + 1);
    return `
      <div class="reader-page">
        <header class="reader-opening">
          <div class="episode-meta"><span>第${episode.actNo}幕 · ${escapeHtml(episode.act)}</span><span>${episodeLabel(episode)}</span></div>
          <h1>${escapeHtml(episode.title)}</h1>
          <p class="reader-question">${escapeHtml(episodeQuestion(episode))}</p>
          <p>${escapeHtml(episode.intro)}</p>
          <div class="opening-metrics">
            <span class="metric-tag">${episode.metrics.sceneCount}场</span>
            <span class="metric-tag">${episode.metrics.eventCount}个史实节点</span>
            <span class="metric-tag">${episode.metrics.beatCount}个Beat</span>
            <span class="metric-tag">${minutesLabel(episode)}</span>
          </div>
        </header>
        ${episode.scenes.map(renderSceneFull).join("")}
        <footer class="reader-footer">
          <span class="ending-label">片尾结账</span>
          <h2>${escapeHtml(episode.hook ? shortText(episode.hook, 42) : "这一集留下的账单")}</h2>
          <p>${escapeHtml(shortText(episode.intro.slice(-150), 120))}</p>
          ${nextEpisode ? `<button class="next-episode" type="button" data-action="next-episode" data-episode="${nextEpisode.id}"><span><small>下一集</small><b>${escapeHtml(nextEpisode.title)}</b></span>${ICONS.arrow}</button>` : `<button class="next-episode" type="button" data-action="finish-series"><span><small>全片结束</small><b>明亡与南明余波</b></span>${ICONS.arrow}</button>`}
        </footer>
      </div>
    `;
  }

  function renderPeople() {
    const episode = currentEpisode();
    const usage = castUsage(episode);
    const people = state.peopleScope === "all"
      ? [...(state.atlas?.people || [])]
      : [...episode.castIds].sort((a, b) => (usage.get(b) || 0) - (usage.get(a) || 0));
    return `
      <section class="page people-page">
        <h1>${state.peopleScope === "all" ? "全库人物" : "本集人物"}</h1>
        <p class="page-intro">${state.peopleScope === "all" ? `内容库共 ${people.length} 人。` : `${escapeHtml(episode.title)}共 ${people.length} 人，按本集场景出现次数排序。`}</p>
        <div class="scope-switch">
          <button class="${state.peopleScope === "episode" ? "active" : ""}" type="button" data-action="people-scope" data-scope="episode">本集 ${episode.castIds.length}</button>
          <button class="${state.peopleScope === "all" ? "active" : ""}" type="button" data-action="people-scope" data-scope="all">全库 ${state.atlas?.people?.length || 0}</button>
        </div>
        <div class="people-list">
          ${people.map((item) => {
            const person = typeof item === "string" ? personById(item) : item;
            if (!person) return "";
            const count = usage.get(person.id) || 0;
            return `
              <button class="person-row" type="button" data-action="open-person" data-person="${person.id}">
                <span class="person-seal">${initialOf(person.name)}</span>
                <span><b>${escapeHtml(person.name)}</b><span>${escapeHtml(person.arc || person.role || "史料人物")}</span></span>
                <em>${state.peopleScope === "episode" ? `${count}场` : escapeHtml(person.years || "")}</em>
              </button>
            `;
          }).join("")}
        </div>
      </section>
    `;
  }

  function renderAtlas() {
    const totals = state.metrics.meta;
    const peaks = THREADS.map((thread) => {
      const top = [...state.metrics.series].sort((a, b) => (b.threadLoads?.[thread] || 0) - (a.threadLoads?.[thread] || 0)).slice(0, 3);
      return { thread, top };
    });
    return `
      <section class="page atlas-page">
        <h1>全片行动总图</h1>
        <p class="page-intro">从 1351 到 1662：${totals.episodeCount}集、${totals.sceneCount}场、${totals.beatCount}个Beat、${totals.eventCount}个史实节点。下图只使用事件中已有的三线与人物数据。</p>
        <div class="series-facts">
          <div><b>${Math.round(totals.totalChars / 1000)}k</b><span>正文汉字</span></div>
          <div><b>${totals.personCount}</b><span>人物</span></div>
          <div><b>${totals.relationCount}</b><span>关系</span></div>
        </div>
        <section class="series-panel">
          <div class="series-panel-head"><h2>五幕三线</h2><span>横向滑动 · 横轴为集</span></div>
          <div class="chart-scroll wide">${seriesThreadSvg()}</div>
          <div class="thread-legend">${THREADS.map((thread) => `<span><i class="thread-mark ${thread === "边患线" ? "accent" : thread === "财政线" ? "neutral" : "faint"}"></i>${THREAD_SHORT[thread]}</span>`).join("")}</div>
        </section>
        <section class="series-panel">
          <div class="series-panel-head"><h2>Beat密度</h2><span>横向滑动 · 每集Beat</span></div>
          <div class="chart-scroll wide">${seriesDensitySvg()}</div>
        </section>
        <section class="series-panel">
          <div class="series-panel-head"><h2>逐年事件脉冲</h2><span>横向滑动 · ${state.rawMetrics?.timeline?.years?.length || 0}年</span></div>
          <div class="chart-scroll wide">${seriesYearPulseSvg()}</div>
        </section>
        <section class="data-notes">
          <h2>三线峰值</h2>
          ${peaks.map((row) => `<div class="peak-row"><b>${escapeHtml(THREAD_SHORT[row.thread])}</b><span>${row.top.map((episode) => `EP.${String(episode.no).padStart(2, "0")} ${escapeHtml(shortText(episode.title, 9))} · ${Math.round((episode.threadLoads?.[row.thread] || 0) * 100)}`).join("　")}</span></div>`).join("")}
        </section>
        <section class="data-notes">
          <h2>读法</h2>
          <p>三线强度来自事件 threads 字段的计数；Beat密度来自正文切段；地点按事件顺序显示。它们用于理解叙事压力，不替代史料校订。</p>
        </section>
      </section>
    `;
  }

  function renderLoading() {
    return `<section class="page loading-page"><div><b>正在装订二十集</b><p>${state.error || "读取事件、Beat与行动动线…"}</p></div></section>`;
  }

  function renderRoute(options = {}) {
    closeOverlayNow();
    renderTopbar();
    renderTabs();
    if (!state.series) {
      els.tabbar.hidden = true;
      els.dock.hidden = true;
      els.content.className = "content";
      els.content.innerHTML = renderLoading();
      els.progress.style.width = "0%";
      return;
    }
    const isReader = state.route.name === "reader";
    els.tabbar.hidden = isReader;
    els.dock.hidden = !isReader;
    els.content.className = `content${isReader ? " reader-content" : ""}`;
    if (state.route.name === "home") els.content.innerHTML = renderHome();
    else if (state.route.name === "catalog") els.content.innerHTML = renderCatalog();
    else if (state.route.name === "episode") els.content.innerHTML = renderEpisode();
    else if (state.route.name === "reader") els.content.innerHTML = renderReader();
    else if (state.route.name === "people") els.content.innerHTML = renderPeople();
    else els.content.innerHTML = renderAtlas();

    if (isReader) {
      const episode = currentEpisode();
      const progress = progressFor(episode.id);
      state.activeScene = Math.min(Number(state.route.scene) || progress.scene, episode.scenes.length - 1);
      renderReadingDock();
      els.progress.style.width = `${Math.round(progress.total * 100)}%`;
      requestAnimationFrame(() => {
        if (options.restoreScroll && state.scrollPositions.has(routeKey(state.route))) {
          els.content.scrollTop = state.scrollPositions.get(routeKey(state.route));
        } else {
          scrollToScene(state.activeScene, false);
        }
        updateReadingPosition();
      });
    } else {
      els.progress.style.width = "0%";
      requestAnimationFrame(() => {
        els.content.scrollTop = state.scrollPositions.get(routeKey(state.route)) || 0;
      });
    }
    els.routeStatus.textContent = `${state.route.name}已打开`;
  }

  function renderReadingDock() {
    const episode = currentEpisode();
    const scenes = episode.scenes;
    const active = Math.min(state.activeScene, scenes.length - 1);
    els.dock.innerHTML = `
      <button type="button" data-action="prev-scene" aria-label="上一场" ${active <= 0 ? "disabled" : ""}>${ICONS.left}</button>
      <div class="dock-center"><span>${episode.no}集 · ${scenes.length}场 · ${episode.metrics.beatCount} Beat</span><b id="dockSceneTitle">${escapeHtml(scenes[active]?.title || "")}</b></div>
      <button type="button" data-action="next-scene" data-scene="${active + 1}" aria-label="下一场" ${active >= scenes.length - 1 ? "disabled" : ""}>${ICONS.arrow}</button>
    `;
  }

  function updateDock() {
    if (state.route.name !== "reader" || !state.series) return;
    const episode = currentEpisode();
    const title = document.getElementById("dockSceneTitle");
    if (title) title.textContent = episode.scenes[state.activeScene]?.title || "";
    const [prevButton, nextButton] = els.dock.querySelectorAll("button");
    if (prevButton) prevButton.disabled = state.activeScene <= 0;
    if (nextButton) {
      nextButton.disabled = state.activeScene >= episode.scenes.length - 1;
      nextButton.dataset.scene = String(state.activeScene + 1);
    }
    const percent = document.getElementById("readerPercent");
    if (percent) percent.textContent = `${Math.round(progressFor(episode.id).total * 100)}%`;
  }

  function scrollToScene(index, smooth = true) {
    const episode = currentEpisode();
    const bounded = Math.max(0, Math.min(episode.scenes.length - 1, Number(index) || 0));
    const scene = document.getElementById(`scene-${bounded}`);
    if (!scene) return;
    const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    scene.scrollIntoView({ behavior: smooth && !reduced ? "smooth" : "auto", block: "start" });
    state.activeScene = bounded;
    const progress = progressFor(episode.id);
    progress.scene = bounded;
    progress.ratio = 0;
    saveProgressStore();
    updateDock();
  }

  function updateReadingPosition() {
    if (state.route.name !== "reader" || !state.series) return;
    const episode = currentEpisode();
    const scenes = [...els.content.querySelectorAll("[data-scene-index]")];
    if (!scenes.length) return;
    const anchor = els.content.getBoundingClientRect().top + 90;
    let active = state.activeScene;
    let ratioInScene = 0;
    scenes.forEach((scene, index) => {
      const rect = scene.getBoundingClientRect();
      if (rect.top <= anchor) {
        active = index;
        ratioInScene = Math.max(0, Math.min(1, (anchor - rect.top) / Math.max(rect.height, 1)));
      }
    });
    const total = Math.max(0, Math.min(1, (active + ratioInScene) / episode.scenes.length));
    state.activeScene = active;
    progressStore.episodes[episode.id] = {
      episodeId: episode.id,
      scene: active,
      ratio: ratioInScene,
      total,
      updatedAt: new Date().toISOString()
    };
    progressStore.activeEpisodeId = episode.id;
    els.progress.style.width = `${Math.round(total * 100)}%`;
    updateDock();
    window.clearTimeout(state.saveTimer);
    state.saveTimer = window.setTimeout(saveProgressStore, 180);
  }

  function navigate(name, options = {}) {
    const episode = options.episodeId ? episodeById(options.episodeId) : currentEpisode();
    const episodeId = episode?.id || progressStore.activeEpisodeId || "ep01";
    const next = name === "reader"
      ? { name, episodeId, scene: Math.max(0, Number(options.scene ?? progressFor(episodeId).scene) || 0) }
      : { name, episodeId: ["episode", "people"].includes(name) ? episodeId : undefined };
    state.scrollPositions.set(routeKey(state.route), els.content.scrollTop);
    setActiveEpisode(episodeId);
    state.route = next;
    state.sheetStack = [];
    const historyState = { route: next, sheetStack: [] };
    if (options.replace) history.replaceState(historyState, "", routeHash(next));
    else history.pushState(historyState, "", routeHash(next));
    renderRoute({ scene: next.scene, restoreScroll: false });
    els.content.focus({ preventScroll: true });
  }

  function openSheet(sheet) {
    state.sheetStack.push(sheet);
    history.pushState({ route: state.route, sheetStack: [...state.sheetStack] }, "", location.href);
    renderSheet();
  }

  function closeSheet() {
    if (state.sheetStack.length) history.back();
  }

  function closeOverlayNow() {
    els.overlay.innerHTML = "";
  }

  function renderSheet() {
    if (!state.sheetStack.length) {
      closeOverlayNow();
      return;
    }
    const sheet = state.sheetStack[state.sheetStack.length - 1];
    const content = sheet.kind === "person"
      ? personSheet(sheet.id)
      : sheet.kind === "event"
        ? eventSheet(sheet.id)
        : sheet.kind === "action"
          ? actionSheet()
          : sheet.kind === "route"
            ? routeSheet()
            : relationsSheet(sheet.id);
    els.overlay.innerHTML = `
      <div class="overlay" data-action="close-sheet" role="presentation">
        <section class="sheet" role="dialog" aria-modal="true" aria-label="${escapeHtml(sheet.kind)}">
          <div class="sheet-handle" aria-hidden="true"></div>
          ${content}
        </section>
      </div>
    `;
    requestAnimationFrame(() => els.overlay.querySelector(".sheet-close")?.focus({ preventScroll: true }));
  }

  function personSheet(id) {
    const person = personById(id);
    if (!person) return "";
    const episode = currentEpisode();
    const localEvents = (person.eventIds || []).filter((eventId) => episode.eventIds.includes(eventId));
    return `
      <header class="sheet-head">
        <div class="sheet-heading"><span>人物详传</span><h2>${escapeHtml(person.name)}</h2><p>${escapeHtml([person.role, person.years].filter(Boolean).join(" · "))}</p></div>
        <button class="icon-button sheet-close" type="button" data-action="close-sheet" aria-label="关闭">${ICONS.close}</button>
      </header>
      <div class="sheet-body">
        <div class="dossier-meta">
          <span>${escapeHtml(person.side || "史料人物")}</span>
          <span>${escapeHtml(person.contentTier === "core" ? "核心详传" : "标准档案")}</span>
          <span>${localEvents.length}个本集事件</span>
          <span>${person.eventIds?.length || 0}个全库事件</span>
        </div>
        <p class="dossier-lede">${escapeHtml(person.arc || "")}</p>
        <section class="dossier-section"><h3>生平详传</h3>${splitParagraphs(person.bio || "人物档案尚在载入。").map((paragraph) => `<p>${escapeHtml(paragraph)}</p>`).join("")}</section>
        ${localEvents.length ? `<section class="dossier-section"><h3>在本集</h3><div class="event-facts">${localEvents.map((eventId) => `<button class="event-fact event-fact-button" type="button" data-action="open-event" data-event="${eventId}">${escapeHtml(eventById(eventId).title || eventId)}</button>`).join("")}</div></section>` : ""}
        ${Array.isArray(person.stages) && person.stages.length ? `<section class="dossier-section"><h3>人生阶段</h3>${person.stages.map((stage) => `<article class="life-stage"><b>${escapeHtml(stage.title || "")}</b><span>${escapeHtml(stage.year || "")}</span><p>${escapeHtml(stage.text || "")}</p></article>`).join("")}</section>` : ""}
        ${Array.isArray(person.deeds) && person.deeds.length ? `<section class="dossier-section"><h3>重要节点</h3><ul class="deed-list">${person.deeds.map(([year, deed]) => `<li><b>${escapeHtml(year)}</b><span>${escapeHtml(deed)}</span></li>`).join("")}</ul></section>` : ""}
        ${person.memoir ? `<section class="dossier-section memoir"><h3>人物自述</h3>${splitParagraphs(person.memoir).map((paragraph) => `<p>${escapeHtml(paragraph)}</p>`).join("")}</section>` : ""}
        <div class="utility-grid"><button class="utility-button" type="button" data-action="open-relations" data-person="${person.id}">${ICONS.graph}<span>看直接关系</span></button><button class="utility-button" type="button" data-route="people">${ICONS.people}<span>回到本集人物</span></button></div>
        <div class="source-note">${escapeHtml(sourceLabel())}<br>生平与大事来自现有内容库；新增阶段为编辑稿，需补史源。</div>
      </div>
    `;
  }

  function eventSheet(id) {
    const event = eventById(id);
    const episode = currentEpisode();
    const scenes = episode.scenes.filter((scene) => scene.eventIds.includes(id));
    return `
      <header class="sheet-head">
        <div class="sheet-heading"><span>史实节点</span><h2>${escapeHtml(event.title || id)}</h2><p class="event-detail-date">${escapeHtml([event.era, event.date, event.place].filter(Boolean).join(" · "))}</p></div>
        <button class="icon-button sheet-close" type="button" data-action="close-sheet" aria-label="关闭">${ICONS.close}</button>
      </header>
      <div class="sheet-body event-detail">
        ${splitParagraphs(event.text || "史实正文尚在载入。").map((paragraph) => `<p>${escapeHtml(paragraph)}</p>`).join("")}
        ${event.cost ? `<div class="cost">代价：${escapeHtml(event.cost)}</div>` : ""}
        ${event.hook ? `<div class="cost">留下的问题：${escapeHtml(event.hook)}</div>` : ""}
        <section class="dossier-section"><h3>在本集的位置</h3><div class="event-facts">${scenes.map((scene) => `<span class="event-fact">第${scene.no}场 · ${escapeHtml(scene.title)}</span>`).join("")}</div></section>
        ${event.people?.length ? `<section class="dossier-section"><h3>相关人物</h3><div class="scene-cast">${event.people.slice(0, 10).map((personId) => { const person = personById(personId); return `<button class="person-pill" type="button" data-action="open-person" data-person="${personId}">${escapeHtml(person?.name || personId)}</button>`; }).join("")}</div></section>` : ""}
        <div class="source-note">${escapeHtml(sourceLabel())}</div>
      </div>
    `;
  }

  function actionSheet() {
    const episode = currentEpisode();
    const dominant = THREADS.map((thread) => ({ thread, value: Math.round((episode.metrics.threadLoads?.[thread] || 0) * 100) })).sort((a, b) => b.value - a.value)[0];
    return `
      <header class="sheet-head">
        <div class="sheet-heading"><span>本集行动数据</span><h2>${escapeHtml(episode.title)}</h2><p>${episode.metrics.sceneCount}场 · ${episode.metrics.beatCount}Beat · 主导线：${THREAD_SHORT[dominant.thread]} ${dominant.value}</p></div>
        <button class="icon-button sheet-close" type="button" data-action="close-sheet" aria-label="关闭">${ICONS.close}</button>
      </header>
      <div class="sheet-body">
        <div class="chart-scroll">${actionChartSvg(episode)}</div>
        <div class="thread-legend">${threadLegendMarkup(episode)}</div>
        <section class="dossier-section"><h3>场次数据</h3>${episode.scenes.map((scene) => `<div class="metric-row"><b>${scene.no}</b><span>${escapeHtml(scene.title)}</span><em>${scene.metrics.beatCount}B · ${scene.metrics.eventCount}E · ${scene.metrics.castCount}人</em></div>`).join("")}</section>
        ${routeStripMarkup(episode)}
        <div class="source-note">三线强度是事件标签计数，Beat密度是正文切段数，人物数为本场人物并集。</div>
      </div>
    `;
  }

  function routeSheet() {
    const episode = currentEpisode();
    return `
      <header class="sheet-head">
        <div class="sheet-heading"><span>空间动线</span><h2>${escapeHtml(episode.title)}</h2><p>按场次抽取事件地点，不把叙事顺序当作精确地理坐标。</p></div>
        <button class="icon-button sheet-close" type="button" data-action="close-sheet" aria-label="关闭">${ICONS.close}</button>
      </header>
      <div class="sheet-body">
        ${routeStripMarkup(episode)}
        <section class="dossier-section"><h3>场次路径</h3>${episode.scenes.map((scene) => `<div class="scene-route-row"><b>${scene.no}</b><span>${escapeHtml(scene.title)}</span><em>${escapeHtml(scene.placeNames.slice(0, 2).join("；") || "地点未载")}</em></div>`).join("")}</section>
        <div class="source-note">地点来自事件 place 与 placeRefs；区域级地点仍是原库口径，待后续补城、关、宫城层级。</div>
      </div>
    `;
  }

  function relationsSheet(centerId) {
    const person = personById(centerId);
    if (!person) return "";
    const relations = (person.relations || []).slice(0, 8);
    return `
      <header class="sheet-head">
        <div class="sheet-heading"><span>关系层</span><h2>${escapeHtml(person.name)} · 直接关系</h2><p>只显示人物对象中已有的关系，全部标为推断。</p></div>
        <button class="icon-button sheet-close" type="button" data-action="close-sheet" aria-label="关闭">${ICONS.close}</button>
      </header>
      <div class="sheet-body">
        <div class="relation-list">
          ${relations.map((relation) => {
            const otherId = relation.from === centerId ? relation.to : relation.from;
            const other = personById(otherId);
            return `<button class="relation-row" type="button" data-action="open-person" data-person="${otherId}"><b>${escapeHtml(other?.name || otherId)}</b><span>${escapeHtml((relation.types || []).join(" · ") || "关系")}</span><em>${relation.evidenceEventIds?.length || 0}个证据事件</em></button>`;
          }).join("")}
        </div>
        <div class="source-note">关系为共同事件共现或人工规则生成；当前不是已校订的亲属谱或职官表。</div>
      </div>
    `;
  }

  function showToast(message) {
    els.toast.textContent = message;
    els.toast.classList.add("show");
    window.clearTimeout(showToast.timer);
    showToast.timer = window.setTimeout(() => els.toast.classList.remove("show"), 2200);
  }

  function handleAction(action, target) {
    const episode = currentEpisode();
    if (action === "resume") navigate("reader", { episodeId: episode.id, scene: progressFor(episode.id).scene });
    else if (action === "start-episode") navigate("reader", { episodeId: episode.id, scene: 0 });
    else if (action === "open-episode") {
      const id = target.dataset.episode;
      setActiveEpisode(id);
      navigate("episode", { episodeId: id });
    } else if (action === "open-act") {
      navigate("catalog");
      requestAnimationFrame(() => document.getElementById(`act-${target.dataset.act}`)?.scrollIntoView({ block: "start" }));
    } else if (action === "open-scene") navigate("reader", { episodeId: episode.id, scene: Number(target.dataset.scene) || 0 });
    else if (action === "next-scene") {
      const next = Number(target.dataset.scene);
      if (Number.isFinite(next) && next < episode.scenes.length) scrollToScene(next);
    } else if (action === "prev-scene") scrollToScene(Math.max(0, state.activeScene - 1));
    else if (action === "finish-episode") navigate("episode", { episodeId: episode.id });
    else if (action === "next-episode") navigate("episode", { episodeId: target.dataset.episode });
    else if (action === "finish-series") navigate("atlas");
    else if (action === "back-from-reader") navigate("episode", { episodeId: episode.id });
    else if (action === "back-home") navigate("home");
    else if (action === "people-scope") {
      state.peopleScope = target.dataset.scope === "all" ? "all" : "episode";
      renderRoute({ restoreScroll: false });
    } else if (action === "open-person") openSheet({ kind: "person", id: target.dataset.person });
    else if (action === "open-event") openSheet({ kind: "event", id: target.dataset.event });
    else if (action === "open-action") openSheet({ kind: "action" });
    else if (action === "open-route") openSheet({ kind: "route" });
    else if (action === "open-relations") openSheet({ kind: "relations", id: target.dataset.person });
    else if (action === "close-sheet") closeSheet();
    else if (action === "toast") showToast(target.dataset.message || "演示功能");
  }

  els.app.addEventListener("click", (event) => {
    const routeButton = event.target.closest("[data-route]");
    if (routeButton) {
      const route = routeButton.dataset.route;
      if (route === "people") navigate("people", { episodeId: currentEpisodeId() });
      else if (route === "catalog" || route === "atlas" || route === "home") navigate(route);
      return;
    }
    const actionTarget = event.target.closest("[data-action]");
    if (!actionTarget || actionTarget.classList.contains("overlay")) return;
    handleAction(actionTarget.dataset.action, actionTarget);
  });

  els.overlay.addEventListener("click", (event) => {
    if (event.target.classList.contains("overlay")) closeSheet();
  });

  document.addEventListener("keydown", (event) => {
    if (event.key === "Escape" && state.sheetStack.length) closeSheet();
  });

  els.content.addEventListener("scroll", () => {
    if (state.scrollFrame) return;
    state.scrollFrame = requestAnimationFrame(() => {
      state.scrollFrame = 0;
      state.scrollPositions.set(routeKey(state.route), els.content.scrollTop);
      if (state.route.name === "reader") updateReadingPosition();
    });
  }, { passive: true });

  window.addEventListener("popstate", (event) => {
    const nextState = event.state;
    if (nextState?.route) {
      const sameRoute = routeKey(nextState.route) === routeKey(state.route);
      state.route = nextState.route;
      state.sheetStack = Array.isArray(nextState.sheetStack) ? nextState.sheetStack : [];
      if (sameRoute) {
        if (state.sheetStack.length) renderSheet();
        else closeOverlayNow();
      } else {
        renderRoute({ restoreScroll: true });
      }
      return;
    }
    state.route = parseRoute(location.hash);
    state.sheetStack = [];
    renderRoute({ restoreScroll: true });
  });

  async function loadJson(url) {
    const response = await fetch(url, { cache: "no-store" });
    if (!response.ok) throw new Error(`${response.status} ${url}`);
    return response.json();
  }

  async function loadData() {
    try {
      const [atlas, series, metrics, fallbacks] = await Promise.all([
        loadJson(new URL("../大明王朝iOS/content-bundle.json", location.href)),
        loadJson(new URL("narrative-data.json", location.href)),
        loadJson(new URL("action-metrics.json", location.href)),
        loadJson(new URL("fallbacks.json", location.href)).catch(() => state.fallbacks)
      ]);
      state.atlas = atlas;
      const normalized = normalizeNarrative(series, metrics, atlas);
      state.series = normalized.series;
      state.metrics = normalized.metrics;
      state.rawMetrics = metrics;
      state.fallbacks = fallbacks || state.fallbacks;
      if (!progressStore.episodes[progressStore.activeEpisodeId]) {
        progressStore.episodes[progressStore.activeEpisodeId] = makeProgress(progressStore.activeEpisodeId);
      }
      saveProgressStore();
    } catch (error) {
      console.error(error);
      state.error = "内容数据未载入。请通过本地 HTTP 服务打开此页面。";
    } finally {
      state.loading = false;
    }
  }

  function setClock() {
    const now = new Date();
    els.statusTime.textContent = `${now.getHours()}:${String(now.getMinutes()).padStart(2, "0")}`;
  }

  async function init() {
    setClock();
    state.route = parseRoute(location.hash);
    history.replaceState({ route: state.route, sheetStack: [] }, "", routeHash(state.route));
    renderRoute();
    await loadData();
    renderRoute({ restoreScroll: true });
  }

  init();
})();
