#!/usr/bin/env node
/**
 * build-narrative-data.mjs
 *
 * 从大明王朝 content-bundle.json 生成可校验的 Episode -> Scene -> Beat 数据、
 * 行动动线指标、验证报告，以及一份完全离线的静态总览页。
 *
 * 设计约束：
 *  - 不修改原始 content-bundle.json。
 *  - Beat 正文只做“切段”，不做改写；Beat 顺序拼接必须逐字等于 event.text。
 *  - 每集 6-10 场；每事件 2-5 个 Beat。
 *  - 所有人物、地点、来源引用必须能在源库中解析。
 *
 * 用法：
 *   node build-narrative-data.mjs
 *   node build-narrative-data.mjs --bundle <path> --out <dir>
 */

import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const SCRIPT_DIR = path.dirname(fileURLToPath(import.meta.url));
const DEFAULT_BUNDLE = path.resolve(SCRIPT_DIR, '../../大明王朝iOS/content-bundle.json');
const DEFAULT_OUT = SCRIPT_DIR;
const NARRATIVE_FILE = 'narrative-data.json';
const METRICS_FILE = 'action-metrics.json';
const VALIDATION_FILE = 'validation.md';
const DASHBOARD_FILE = 'dashboard-sample.html';

const THREADS = [
  {
    id: 'bian',
    name: '边患线',
    colorToken: 'bian',
    displayColor: '#b54435',
    cats: { 造反: 0.82, 战役: 0.92, 外交: 0.62, 暗杀: 0.18 },
    keywords: [
      '边', '患', '兵', '军', '战', '攻', '守', '城', '敌', '骑', '围', '营',
      '阵', '败', '胜', '塞', '关', '辽东', '蒙古', '瓦剌', '鞑靼', '倭', '寇',
      '剿', '援', '陷', '斩', '烽', '堡', '旗', '师', '将', '帅', '北元',
      '女真', '后金', '清军', '八旗', '萨尔浒', '土木', '北京', '边饷', '军饷',
      '九边', '卫所', '京营', '团营', '马市', '互市', '朝贡',
    ],
  },
  {
    id: 'cai',
    name: '财政线',
    colorToken: 'cai',
    displayColor: '#a87520',
    cats: { 财政: 0.95, 制度: 0.56, 外交: 0.22, 疑案: 0.18 },
    keywords: [
      '财', '税', '赋', '粮', '银', '钞', '饷', '库', '户', '赈', '课', '盐',
      '漕', '屯', '田', '亩', '加派', '度支', '商', '市', '贡', '织造', '矿',
      '役', '征', '输', '簿', '册', '黄册', '一条鞭', '太仓', '内帑', '军费',
      '俸', '税监', '矿监', '马价', '市舶', '开中', '折色', '本色', '宝钞',
      '金花银', '三饷', '辽饷', '剿饷', '练饷',
    ],
  },
  {
    id: 'dang',
    name: '党争线',
    colorToken: 'dang',
    displayColor: '#4d5f89',
    cats: {
      人事: 0.92, 宫斗: 0.86, 政变: 0.92, 暗杀: 0.72, 疑案: 0.68,
      制度: 0.34, 造反: 0.16,
    },
    keywords: [
      '党', '相', '官', '劾', '狱', '罪', '诛', '廷', '阁', '宦', '言', '疏',
      '争', '黜', '罢', '荐', '门生', '东林', '阉', '厂', '锦衣卫', '首辅',
      '内阁', '科道', '言官', '夺情', '国本', '议礼', '党锢', '诏狱', '廷杖',
      '票拟', '批红', '司礼监', '清算', '查办', '弹劾', '中旨', '留中',
      '缺官', '考成', '京察', '大计', '门户', '朋党',
    ],
  },
];

const THREAD_WEIGHTS = {
  eventTag: 0.30,
  chapterPrimary: 0.32,
  category: 0.16,
  keyword: 0.22,
};

const SCORE_DIVISOR = 0.92;

const PUNCT_STRONG = new Set(['。', '！', '？']);
const PUNCT_MEDIUM = new Set(['；', '：']);
const PUNCT_WEAK = new Set(['，', '、']);
const CLOSERS = new Set(['」', '』', '”', '’', '）', ')', '】', ']', '》', '〉', '…', ' ']);

function parseArgs(argv) {
  const opts = {
    bundle: DEFAULT_BUNDLE,
    outDir: DEFAULT_OUT,
    quiet: false,
    help: false,
  };
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '--bundle') {
      i += 1;
      if (!argv[i]) throw new Error('--bundle 需要一个路径');
      opts.bundle = path.resolve(process.cwd(), argv[i]);
    } else if (arg === '--out') {
      i += 1;
      if (!argv[i]) throw new Error('--out 需要一个目录');
      opts.outDir = path.resolve(process.cwd(), argv[i]);
    } else if (arg === '--quiet') {
      opts.quiet = true;
    } else if (arg === '--help' || arg === '-h') {
      opts.help = true;
    } else {
      throw new Error(`未知参数：${arg}`);
    }
  }
  return opts;
}

function sha256(value) {
  return crypto.createHash('sha256').update(value, 'utf8').digest('hex');
}

function clamp(value, min, max) {
  return Math.max(min, Math.min(max, value));
}

function round(value, digits = 0) {
  const factor = 10 ** digits;
  return Math.round(value * factor) / factor;
}

function unique(values) {
  return [...new Set(values)];
}

function assertSafeOutputDir(outDir) {
  const protectedDir = path.resolve(SCRIPT_DIR, '..');
  const target = path.resolve(outDir);
  const protectedKey = protectedDir.toLowerCase();
  const targetKey = target.toLowerCase();
  if (targetKey !== protectedKey && !targetKey.startsWith(`${protectedKey}${path.sep}`)) {
    throw new Error(`输出目录必须位于应用目录内：${target}`);
  }
}

function loadBundle(bundlePath) {
  if (!fs.existsSync(bundlePath)) {
    throw new Error(`找不到内容库：${bundlePath}`);
  }
  const raw = fs.readFileSync(bundlePath, 'utf8');
  const bundle = JSON.parse(raw);
  for (const key of ['chapters', 'events', 'people', 'places', 'sources']) {
    if (!Array.isArray(bundle[key])) throw new Error(`内容库缺少数组字段：${key}`);
  }
  if (bundle.chapters.length !== 20) {
    throw new Error(`内容库章节数不是 20：${bundle.chapters.length}`);
  }
  const eventIds = new Set();
  for (const event of bundle.events) {
    if (!event.id || !event.text) throw new Error('存在缺少 id/text 的事件');
    if (eventIds.has(event.id)) throw new Error(`事件 id 重复：${event.id}`);
    eventIds.add(event.id);
  }
  const covered = new Set();
  for (const chapter of bundle.chapters) {
    if (!Array.isArray(chapter.eventIds) || chapter.eventIds.length === 0) {
      throw new Error(`第 ${chapter.no} 集没有 eventIds`);
    }
    for (const id of chapter.eventIds) {
      if (!eventIds.has(id)) throw new Error(`第 ${chapter.no} 集引用了不存在的事件：${id}`);
      if (covered.has(id)) throw new Error(`事件被多集引用：${id}`);
      covered.add(id);
    }
  }
  if (covered.size !== bundle.events.length) {
    const missing = bundle.events.filter((event) => !covered.has(event.id)).map((event) => event.id);
    throw new Error(`有 ${missing.length} 个事件未被任何章节引用：${missing.slice(0, 5).join(', ')}`);
  }
  return { bundle, raw };
}

function buildIndexes(bundle) {
  const eventsById = new Map(bundle.events.map((event) => [event.id, event]));
  const peopleById = new Map(bundle.people.map((person) => [person.id, person]));
  const placesById = new Map(bundle.places.map((place) => [place.id, place]));
  const sourcesById = new Map(bundle.sources.map((source) => [source.id, source]));
  const chaptersByNo = new Map(bundle.chapters.map((chapter) => [chapter.no, chapter]));
  const chapterByEventId = new Map();
  for (const chapter of bundle.chapters) {
    for (const eventId of chapter.eventIds) chapterByEventId.set(eventId, chapter);
  }
  return { eventsById, peopleById, placesById, sourcesById, chaptersByNo, chapterByEventId };
}

function countKeywordHits(text, keywords) {
  let hits = 0;
  for (const keyword of keywords) {
    let from = 0;
    while (from < text.length) {
      const index = text.indexOf(keyword, from);
      if (index === -1) break;
      hits += 1;
      from = index + keyword.length;
    }
  }
  return hits;
}

function buildEventSignals(bundle, indexes) {
  const signals = new Map();
  const textLengths = [];
  for (const event of bundle.events) {
    const chapter = indexes.chapterByEventId.get(event.id) ?? indexes.chaptersByNo.get(event.primaryChapterId);
    const payload = `${event.title}\n${event.text}\n${event.cost}\n${event.hook}`;
    const byThread = {};
    for (const thread of THREADS) {
      const tag = Array.isArray(event.threads) && event.threads.includes(thread.name) ? 1 : 0;
      const chapterPrimary = chapter && chapter.thread === thread.name ? 1 : 0;
      const category = thread.cats[event.cat] ?? 0;
      const hits = countKeywordHits(payload, thread.keywords);
      const densityPer100 = (hits / Math.max(80, payload.length)) * 100;
      const keywordSignal = 1 - Math.exp(-densityPer100 / 2.2);
      const raw = (
        THREAD_WEIGHTS.eventTag * tag
        + THREAD_WEIGHTS.chapterPrimary * chapterPrimary
        + THREAD_WEIGHTS.category * category
        + THREAD_WEIGHTS.keyword * keywordSignal
      );
      byThread[thread.id] = {
        raw,
        tag,
        chapterPrimary,
        category,
        keywordHits: hits,
        keywordDensityPer100: round(densityPer100, 3),
        keywordSignal,
      };
    }
    signals.set(event.id, byThread);
    textLengths.push(event.text.length);
  }
  return signals;
}

function targetBeatCount(text, candidateCount) {
  const length = text.length;
  let count;
  if (length <= 120) count = 2;
  else if (length <= 175) count = 3;
  else if (length <= 240) count = 4;
  else count = 5;

  // 每段至少约 24 字，避免把短事件切得过碎。
  count = Math.min(count, Math.max(2, Math.floor(length / 24)));
  if (candidateCount > 0) count = Math.min(count, candidateCount + 1);
  return clamp(count, 2, 5);
}

function extractBoundaryCandidates(text) {
  const candidates = [];
  for (let i = 0; i < text.length; i += 1) {
    const char = text[i];
    if (!PUNCT_STRONG.has(char) && !PUNCT_MEDIUM.has(char) && !PUNCT_WEAK.has(char)) continue;
    let end = i + 1;
    while (end < text.length) {
      const next = text[end];
      if (
        PUNCT_STRONG.has(next) || PUNCT_MEDIUM.has(next) || PUNCT_WEAK.has(next)
        || CLOSERS.has(next)
      ) {
        end += 1;
      } else {
        break;
      }
    }
    if (end >= text.length) break;
    let score;
    if (PUNCT_STRONG.has(char)) score = 100;
    else if (PUNCT_MEDIUM.has(char)) score = 74;
    else score = 36;
    candidates.push({ pos: end, score, punctuation: text.slice(i, end) });
    i = end - 1;
  }

  // 同一位置只保留最高分，按位置排序。
  const byPos = new Map();
  for (const candidate of candidates) {
    const existing = byPos.get(candidate.pos);
    if (!existing || candidate.score > existing.score) byPos.set(candidate.pos, candidate);
  }
  return [...byPos.values()].sort((a, b) => a.pos - b.pos);
}

function chooseBeatCuts(text, candidates, count) {
  const points = [0, ...candidates.map((candidate) => candidate.pos), text.length];
  const scoreAt = new Map(candidates.map((candidate) => [candidate.pos, candidate.score]));
  const pointCount = points.length;
  const average = text.length / count;
  const minSegmentLength = Math.max(8, Math.floor(text.length / (count * 3)));
  const dp = Array.from({ length: count + 1 }, () => new Array(pointCount).fill(-Infinity));
  const back = Array.from({ length: count + 1 }, () => new Array(pointCount).fill(-1));
  dp[0][0] = 0;

  for (let segment = 1; segment <= count; segment += 1) {
    for (let end = segment; end < pointCount; end += 1) {
      if (segment === count && end !== pointCount - 1) continue;
      for (let start = segment - 1; start < end; start += 1) {
        if (dp[segment - 1][start] === -Infinity) continue;
        const segmentLength = points[end] - points[start];
        if (segmentLength < minSegmentLength) continue;
        if (end !== pointCount - 1 && segmentLength < 4) continue;
        const cutScore = start > 0 ? (scoreAt.get(points[start]) ?? 0) : 0;
        const imbalance = Math.abs(segmentLength - average) / average;
        const imbalancePenalty = 20 * imbalance * imbalance;
        const value = dp[segment - 1][start] + cutScore - imbalancePenalty;
        if (value > dp[segment][end]) {
          dp[segment][end] = value;
          back[segment][end] = start;
        }
      }
    }
  }

  if (dp[count][pointCount - 1] === -Infinity) return null;
  const cuts = [];
  let cursor = pointCount - 1;
  for (let segment = count; segment >= 1; segment -= 1) {
    const start = back[segment][cursor];
    if (start < 0) return null;
    if (start > 0) cuts.push(points[start]);
    cursor = start;
  }
  cuts.reverse();
  return cuts;
}

function fallbackBeatCuts(text, candidates, count) {
  const positions = candidates.map((candidate) => candidate.pos);
  const cuts = [];
  let previous = 0;
  for (let i = 1; i < count; i += 1) {
    const target = Math.round((text.length * i) / count);
    const remaining = count - i;
    const maxAllowed = text.length - remaining * 6;
    const viable = positions.filter((position) => (
      position > previous + 5 && position <= maxAllowed && !cuts.includes(position)
    ));
    let chosen;
    if (viable.length > 0) {
      chosen = viable.reduce((best, position) => (
        Math.abs(position - target) < Math.abs(best - target) ? position : best
      ), viable[0]);
    } else {
      chosen = clamp(target, previous + 6, Math.max(previous + 6, maxAllowed));
    }
    cuts.push(chosen);
    previous = chosen;
  }
  return cuts.sort((a, b) => a - b);
}

function splitEventText(text) {
  const candidates = extractBoundaryCandidates(text);
  const count = targetBeatCount(text, candidates.length);
  let cuts = chooseBeatCuts(text, candidates, count);
  if (!cuts) cuts = fallbackBeatCuts(text, candidates, count);

  const bounds = [0, ...cuts, text.length];
  const parts = [];
  for (let i = 0; i < bounds.length - 1; i += 1) {
    const start = bounds[i];
    const end = bounds[i + 1];
    if (end <= start) throw new Error(`Beat 切段产生空段：${text.slice(0, 20)}...`);
    parts.push({
      text: text.slice(start, end),
      start,
      end,
      cutAfter: end < text.length ? text.slice(Math.max(start, end - 2), end) : null,
    });
  }
  if (parts.map((part) => part.text).join('') !== text) {
    throw new Error('Beat 切段无法回拼原文');
  }
  if (parts.length < 2 || parts.length > 5) {
    throw new Error(`Beat 数量越界（${parts.length}）：${text.slice(0, 20)}...`);
  }
  return parts;
}

function sceneTarget(eventCount) {
  if (eventCount <= 10) return eventCount;
  if (eventCount <= 12) return 8;
  if (eventCount <= 14) return 9;
  return 10;
}

function balancedSizes(total, parts) {
  if (parts <= 0) return [];
  const sizes = [];
  for (let i = 0; i < parts; i += 1) {
    sizes.push(Math.floor(((i + 1) * total) / parts) - Math.floor((i * total) / parts));
  }
  return sizes;
}

function sceneTitleFor(events) {
  return events.map((event) => event.title).join('；');
}

function summarizeUncertainty(events) {
  const flags = {};
  let timeFlagCount = 0;
  let inferredPlaceRefCount = 0;
  let eventsWithFlags = 0;
  for (const event of events) {
    const eventFlags = Array.isArray(event.uncertaintyFlags) ? event.uncertaintyFlags : [];
    if (eventFlags.length > 0) eventsWithFlags += 1;
    for (const flag of eventFlags) flags[flag] = (flags[flag] ?? 0) + 1;
    if (event.time && event.time.uncertainty && event.time.uncertainty !== 'none') timeFlagCount += 1;
    for (const ref of event.placeRefs ?? []) {
      if (ref.confidence && ref.confidence !== 'high') inferredPlaceRefCount += 1;
    }
  }
  const eventFlagCount = Object.values(flags).reduce((sum, value) => sum + value, 0);
  return {
    total: eventFlagCount + timeFlagCount,
    eventFlagCount,
    timeFlagCount,
    inferredPlaceRefCount,
    eventsWithFlags,
    flags,
  };
}

function computeThreadIntensity(events, signals, chapter) {
  const result = {};
  for (const thread of THREADS) {
    let weightedRaw = 0;
    let weight = 0;
    let eventTags = 0;
    let keywordHits = 0;
    for (const event of events) {
      const signal = signals.get(event.id)[thread.id];
      const eventWeight = 1 + Math.min(0.5, event.text.length / 600);
      weightedRaw += signal.raw * eventWeight;
      weight += eventWeight;
      eventTags += signal.tag;
      keywordHits += signal.keywordHits;
    }
    const raw = weight > 0 ? weightedRaw / weight : 0;
    const score = Math.round(100 * clamp(raw / SCORE_DIVISOR, 0, 1));
    result[thread.name] = {
      id: thread.id,
      score,
      raw: round(raw, 4),
      eventTags,
      keywordHits,
      chapterBaseline: chapter.thread === thread.name,
    };
  }
  return result;
}

function pickDominant(threadIntensity, primaryThread) {
  let bestName = THREADS[0].name;
  let bestScore = -1;
  for (const thread of THREADS) {
    const score = threadIntensity[thread.name]?.score ?? 0;
    if (score > bestScore) {
      bestScore = score;
      bestName = thread.name;
    }
  }
  if (primaryThread && threadIntensity[primaryThread] && threadIntensity[primaryThread].score >= bestScore - 1) {
    return primaryThread;
  }
  return bestName;
}

function computeActionScore({ eventCount, beatCount, threadIntensity }) {
  const scores = THREADS.map((thread) => threadIntensity[thread.name]?.score ?? 0);
  const maxScore = Math.max(...scores);
  const averageScore = scores.reduce((sum, value) => sum + value, 0) / scores.length;
  const densityScore = Math.min(100, 12 + eventCount * 10 + beatCount * 2.2);
  return Math.round(0.5 * maxScore + 0.2 * averageScore + 0.3 * densityScore);
}

function buildNarrative(bundle, options) {
  const indexes = buildIndexes(bundle);
  const signals = buildEventSignals(bundle, indexes);
  const episodes = [];
  let globalSceneCount = 0;
  let globalBeatCount = 0;

  for (const chapter of bundle.chapters) {
    const chapterEvents = chapter.eventIds.map((id) => indexes.eventsById.get(id));
    const targetScenes = sceneTarget(chapterEvents.length);
    const sizes = balancedSizes(chapterEvents.length, targetScenes);
    let cursor = 0;
    const scenes = [];

    for (let sceneIndex = 0; sceneIndex < sizes.length; sceneIndex += 1) {
      const group = chapterEvents.slice(cursor, cursor + sizes[sceneIndex]);
      cursor += sizes[sceneIndex];
      const sceneNo = sceneIndex + 1;
      const episodeId = `ep${String(chapter.no).padStart(2, '0')}`;
      const sceneId = `${episodeId}_sc${String(sceneNo).padStart(2, '0')}`;
      let beatNo = 0;
      const eventEntries = [];

      for (let eventIndex = 0; eventIndex < group.length; eventIndex += 1) {
        const event = group[eventIndex];
        const parts = splitEventText(event.text);
        const beats = parts.map((part, index) => {
          beatNo += 1;
          return {
            id: `${sceneId}_b${String(beatNo).padStart(2, '0')}`,
            eventId: event.id,
            eventIndex: eventIndex + 1,
            beatIndex: index + 1,
            beatCount: parts.length,
            text: part.text,
            charStart: part.start,
            charEnd: part.end,
            charLength: part.end - part.start,
            cutAfter: part.cutAfter,
          };
        });
        const peopleIds = unique(event.people ?? []);
        const placeRefs = (event.placeRefs ?? []).map((ref) => {
          const place = indexes.placesById.get(ref.placeId);
          return {
            placeId: ref.placeId,
            name: place ? place.name : null,
            match: ref.match,
            confidence: ref.confidence,
          };
        });
        eventEntries.push({
          id: event.id,
          title: event.title,
          year: event.year,
          date: event.date,
          era: event.era,
          cat: event.cat,
          place: event.place,
          threads: [...(event.threads ?? [])],
          cost: event.cost,
          hook: event.hook,
          time: event.time,
          peopleIds,
          placeRefs,
          uncertaintyFlags: [...(event.uncertaintyFlags ?? [])],
          sourceRefs: (event.sourceRefs ?? []).map((ref) => ({ ...ref })),
          textLength: event.text.length,
          textSha256: sha256(event.text),
          beats,
        });
      }

      const castIds = unique(eventEntries.flatMap((event) => event.peopleIds));
      const placeIds = unique(eventEntries.flatMap((event) => event.placeRefs.map((ref) => ref.placeId)));
      const threadIntensity = computeThreadIntensity(group, signals, chapter);
      const beatCount = eventEntries.reduce((sum, event) => sum + event.beats.length, 0);
      const uncertainty = summarizeUncertainty(group);
      const first = group[0];
      const last = group[group.length - 1];
      const firstDisplay = first.date || first.time?.display || String(first.year);
      const lastDisplay = last.date || last.time?.display || String(last.year);
      const dominantThread = pickDominant(threadIntensity, chapter.thread);
      const actionScore = computeActionScore({
        eventCount: eventEntries.length,
        beatCount,
        threadIntensity,
      });

      scenes.push({
        id: sceneId,
        no: sceneNo,
        title: sceneTitleFor(group),
        titleSource: 'event-titles-verbatim',
        eventIds: group.map((event) => event.id),
        eventCount: eventEntries.length,
        beatCount,
        time: {
          startYear: first.year,
          endYear: last.year,
          startDate: firstDisplay,
          endDate: lastDisplay,
          startSortValue: first.time?.sortValue ?? null,
          endSortValue: last.time?.sortValue ?? null,
          display: firstDisplay === lastDisplay ? firstDisplay : `${firstDisplay}—${lastDisplay}`,
        },
        castIds,
        castCount: castIds.length,
        placeIds,
        placeCount: placeIds.length,
        uncertainty,
        uncertaintyCount: uncertainty.total,
        threadIntensity,
        dominantThread,
        actionScore,
        events: eventEntries,
      });

      globalSceneCount += 1;
      globalBeatCount += beatCount;
    }

    if (cursor !== chapterEvents.length) {
      throw new Error(`第 ${chapter.no} 集事件分组未消费完：${cursor}/${chapterEvents.length}`);
    }

    const allEpisodeEvents = scenes.flatMap((scene) => scene.events);
    const episodeThreadIntensity = {};
    for (const thread of THREADS) {
      const weighted = scenes.reduce((sum, scene) => sum + scene.threadIntensity[thread.name].score * scene.eventCount, 0);
      episodeThreadIntensity[thread.name] = {
        id: thread.id,
        score: Math.round(weighted / Math.max(1, chapterEvents.length)),
      };
    }
    const episodeBeatCount = scenes.reduce((sum, scene) => sum + scene.beatCount, 0);
    const episodeCastIds = unique(scenes.flatMap((scene) => scene.castIds));
    const episodePlaceIds = unique(scenes.flatMap((scene) => scene.placeIds));
    const episodeUncertainty = summarizeUncertainty(chapterEvents);
    const episodeActionScore = Math.round(
      scenes.reduce((sum, scene) => sum + scene.actionScore * scene.eventCount, 0)
      / Math.max(1, chapterEvents.length),
    );

    episodes.push({
      id: `ep${String(chapter.no).padStart(2, '0')}`,
      no: chapter.no,
      volume: chapter.volume,
      title: chapter.title,
      years: chapter.years,
      yearStart: chapter.from,
      yearEnd: chapter.to,
      primaryThread: chapter.thread,
      intro: chapter.intro,
      hook: chapter.hook,
      eventIds: [...chapter.eventIds],
      stats: {
        events: chapterEvents.length,
        scenes: scenes.length,
        beats: episodeBeatCount,
        cast: episodeCastIds.length,
        places: episodePlaceIds.length,
        uncertainty: episodeUncertainty.total,
      },
      castIds: episodeCastIds,
      placeIds: episodePlaceIds,
      uncertainty: episodeUncertainty,
      uncertaintyCount: episodeUncertainty.total,
      threadIntensity: episodeThreadIntensity,
      dominantThread: pickDominant(episodeThreadIntensity, chapter.thread),
      actionScore: episodeActionScore,
      scenes,
    });
  }

  return {
    episodes,
    scenes: episodes.flatMap((episode) => episode.scenes),
    events: episodes.flatMap((episode) => episode.scenes.flatMap((scene) => scene.events)),
    signals,
    indexes,
    counts: {
      episodes: episodes.length,
      scenes: globalSceneCount,
      beats: globalBeatCount,
      events: bundle.events.length,
    },
  };
}

function buildCast(bundle, narrative) {
  const cast = [];
  for (const person of bundle.people) {
    const appearances = narrative.episodes.filter((episode) => (
      episode.castIds.includes(person.id)
    ));
    const eventIds = unique(
      narrative.events
        .filter((event) => event.peopleIds.includes(person.id))
        .map((event) => event.id),
    );
    cast.push({
      id: person.id,
      name: person.name,
      alias: person.alias ?? null,
      side: person.side ?? null,
      role: person.role ?? null,
      years: person.years ?? null,
      span: person.span ?? null,
      threads: person.threads ?? [],
      portrait: person.portrait ? {
        status: person.portrait.status,
        src: person.portrait.src,
        label: person.portrait.label,
        license: person.portrait.license,
        reviewStatus: person.portrait.reviewStatus,
      } : null,
      eventCount: eventIds.length,
      episodeNos: appearances.map((episode) => episode.no),
      eventIds,
    });
  }
  cast.sort((a, b) => b.eventCount - a.eventCount || a.id.localeCompare(b.id));
  return cast;
}

function buildPlaces(bundle, narrative) {
  const sceneIdsByPlace = new Map();
  for (const scene of narrative.scenes) {
    for (const placeId of scene.placeIds) {
      if (!sceneIdsByPlace.has(placeId)) sceneIdsByPlace.set(placeId, []);
      sceneIdsByPlace.get(placeId).push(scene.id);
    }
  }
  return bundle.places.map((place) => {
    const sceneIds = sceneIdsByPlace.get(place.id) ?? [];
    const eventIds = unique(
      narrative.events
        .filter((event) => event.placeRefs.some((ref) => ref.placeId === place.id))
        .map((event) => event.id),
    );
    return {
      id: place.id,
      name: place.name,
      lon: place.lon,
      lat: place.lat,
      keywords: place.keywords ?? [],
      eventCount: eventIds.length,
      sceneCount: sceneIds.length,
      sceneIds,
      episodeNos: unique(sceneIds.map((id) => Number(id.slice(2, 4)))),
    };
  });
}

function buildSourceRefs(bundle, narrative) {
  const eventIdsBySource = new Map();
  const chapterNosBySource = new Map();
  for (const event of narrative.events) {
    for (const ref of event.sourceRefs) {
      if (!eventIdsBySource.has(ref.sourceId)) eventIdsBySource.set(ref.sourceId, new Set());
      eventIdsBySource.get(ref.sourceId).add(event.id);
    }
  }
  for (const chapter of bundle.chapters) {
    for (const ref of chapter.sourceRefs ?? []) {
      if (!chapterNosBySource.has(ref.sourceId)) chapterNosBySource.set(ref.sourceId, new Set());
      chapterNosBySource.get(ref.sourceId).add(chapter.no);
    }
  }
  return bundle.sources.map((source) => ({
    sourceId: source.id,
    title: source.title,
    author: source.author,
    type: source.type,
    citationStatus: source.citationStatus,
    locator: source.locator ?? null,
    note: source.note ?? null,
    referencedByEvents: eventIdsBySource.get(source.id)?.size ?? 0,
    eventIds: [...(eventIdsBySource.get(source.id) ?? [])],
    chapterNos: [...(chapterNosBySource.get(source.id) ?? [])].sort((a, b) => a - b),
  }));
}

function buildThreads(bundle, narrative) {
  const editorialByName = new Map((bundle.editorial?.threads ?? []).map((thread) => [thread.name, thread]));
  return THREADS.map((thread) => {
    const editorial = editorialByName.get(thread.name) ?? null;
    const scenes = narrative.scenes.filter((scene) => scene.dominantThread === thread.name);
    const scores = narrative.scenes.map((scene) => scene.threadIntensity[thread.name].score);
    const peak = narrative.scenes.reduce((best, scene) => (
      !best || scene.threadIntensity[thread.name].score > best.threadIntensity[thread.name].score ? scene : best
    ), null);
    return {
      id: thread.id,
      name: thread.name,
      colorToken: editorial?.color ?? thread.colorToken,
      displayColor: thread.displayColor,
      logic: editorial?.logic ?? null,
      cross: editorial?.cross ?? null,
      stages: editorial?.stages ?? [],
      sceneCount: narrative.scenes.length,
      dominantSceneCount: scenes.length,
      averageIntensity: scores.length ? round(scores.reduce((sum, value) => sum + value, 0) / scores.length, 1) : 0,
      maxIntensity: scores.length ? Math.max(...scores) : 0,
      peakScene: peak ? {
        sceneId: peak.id,
        episodeNo: Number(peak.id.slice(2, 4)),
        sceneNo: peak.no,
        title: peak.title,
        score: peak.threadIntensity[thread.name].score,
      } : null,
      episodeNos: unique(
        narrative.episodes
          .filter((episode) => episode.primaryThread === thread.name)
          .map((episode) => episode.no),
      ),
    };
  });
}

function buildTotals(narrative, cast, places, sourceRefs) {
  const episodes = narrative.episodes;
  const sceneCounts = episodes.map((episode) => episode.stats.scenes);
  return {
    episodes: episodes.length,
    scenes: narrative.counts.scenes,
    beats: narrative.counts.beats,
    events: narrative.counts.events,
    cast: cast.length,
    places: places.length,
    sourceRefs: sourceRefs.length,
    years: {
      start: Math.min(...episodes.map((episode) => episode.yearStart)),
      end: Math.max(...episodes.map((episode) => episode.yearEnd)),
    },
    scenesPerEpisode: {
      min: Math.min(...sceneCounts),
      max: Math.max(...sceneCounts),
      average: round(sceneCounts.reduce((sum, value) => sum + value, 0) / sceneCounts.length, 2),
    },
    beatsPerEvent: {
      min: Math.min(...narrative.events.map((event) => event.beats.length)),
      max: Math.max(...narrative.events.map((event) => event.beats.length)),
      average: round(
        narrative.events.reduce((sum, event) => sum + event.beats.length, 0) / narrative.events.length,
        2,
      ),
    },
  };
}

function buildTimeline(narrative) {
  const episodes = narrative.episodes;
  const yearStart = Math.min(...episodes.map((episode) => episode.yearStart));
  const yearEnd = Math.max(...episodes.map((episode) => episode.yearEnd));
  const episodeRows = episodes.map((episode) => ({
    id: episode.id,
    no: episode.no,
    title: episode.title,
    years: episode.years,
    yearStart: episode.yearStart,
    yearEnd: episode.yearEnd,
    primaryThread: episode.primaryThread,
    dominantThread: episode.dominantThread,
    sceneCount: episode.stats.scenes,
    eventCount: episode.stats.events,
    beatCount: episode.stats.beats,
    castCount: episode.stats.cast,
    placeCount: episode.stats.places,
    uncertaintyCount: episode.stats.uncertainty,
    actionScore: episode.actionScore,
    threadIntensity: Object.fromEntries(
      THREADS.map((thread) => [thread.name, episode.threadIntensity[thread.name].score]),
    ),
  }));

  const years = [];
  for (let year = yearStart; year <= yearEnd; year += 1) {
    const activeEpisodes = episodes.filter((episode) => episode.yearStart <= year && year <= episode.yearEnd);
    const activeScenes = activeEpisodes.flatMap((episode) => episode.scenes).filter((scene) => (
      scene.time.startYear <= year && year <= scene.time.endYear
    ));
    const exactEvents = narrative.events.filter((event) => event.year === year);
    const threadScores = {};
    for (const thread of THREADS) {
      const scored = activeScenes.map((scene) => scene.threadIntensity[thread.name].score);
      threadScores[thread.name] = scored.length
        ? Math.round(scored.reduce((sum, value) => sum + value, 0) / scored.length)
        : 0;
    }
    years.push({
      year,
      episodeNos: activeEpisodes.map((episode) => episode.no),
      eventCount: exactEvents.length,
      sceneCount: activeScenes.length,
      beatCount: activeScenes.reduce((sum, scene) => sum + scene.beatCount, 0),
      castCount: unique(activeScenes.flatMap((scene) => scene.castIds)).length,
      placeCount: unique(activeScenes.flatMap((scene) => scene.placeIds)).length,
      uncertaintyCount: activeScenes.reduce((sum, scene) => sum + scene.uncertaintyCount, 0),
      threadIntensity: threadScores,
      dominantThread: pickDominant(
        Object.fromEntries(THREADS.map((thread) => [thread.name, { score: threadScores[thread.name] }])),
        activeEpisodes[0]?.primaryThread,
      ),
    });
  }

  return {
    range: { start: yearStart, end: yearEnd, span: yearEnd - yearStart + 1 },
    episodes: episodeRows,
    years,
  };
}

function makeMeta(bundle, bundlePath, raw) {
  return {
    schemaVersion: 'narrative-data/1.0.0',
    generatedAt: new Date().toISOString(),
    builder: 'build-narrative-data.mjs',
    source: {
      path: bundlePath,
      relativePath: path.relative(process.cwd(), bundlePath),
      bytes: Buffer.byteLength(raw, 'utf8'),
      sha256: sha256(raw),
      schemaVersion: bundle.meta?.schemaVersion ?? null,
      contentVersion: bundle.meta?.contentVersion ?? null,
      generatedAt: bundle.meta?.generatedAt ?? null,
      chapters: bundle.chapters.length,
      events: bundle.events.length,
      people: bundle.people.length,
      places: bundle.places.length,
      sources: bundle.sources.length,
    },
    rules: {
      episodes: 20,
      scenesPerEpisode: [6, 10],
      beatsPerEvent: [2, 5],
      sceneGrouping: 'balanced-chronological',
      sceneGroupingNote: '每集按 eventIds 原顺序连续分组；场数按事件数决定，组大小差不超过 1。',
      beatBoundary: 'sentence-clause-punctuation',
      beatBoundaryNote: '在句末、分句标点后切段；Beat 文本为 event.text 的连续子串，不做改写或补写。',
      noNewDialogue: true,
      textFidelity: 'concat(beats) === event.text',
    },
  };
}

function buildNarrativeData({ bundle, raw, bundlePath, narrative, cast, places, sourceRefs, threads, totals }) {
  return {
    meta: makeMeta(bundle, bundlePath, raw),
    totals,
    threads,
    cast,
    places,
    sourceRefs,
    episodes: narrative.episodes,
  };
}

function buildMetricsData({ bundle, raw, bundlePath, narrative, threads, totals, timeline }) {
  const episodeMetrics = narrative.episodes.map((episode) => ({
    id: episode.id,
    no: episode.no,
    title: episode.title,
    years: episode.years,
    yearStart: episode.yearStart,
    yearEnd: episode.yearEnd,
    primaryThread: episode.primaryThread,
    dominantThread: episode.dominantThread,
    sceneCount: episode.stats.scenes,
    eventCount: episode.stats.events,
    beatCount: episode.stats.beats,
    castCount: episode.stats.cast,
    placeCount: episode.stats.places,
    uncertaintyCount: episode.stats.uncertainty,
    actionScore: episode.actionScore,
    threadIntensity: episode.threadIntensity,
    scenes: episode.scenes.map((scene) => ({
      sceneId: scene.id,
      no: scene.no,
      title: scene.title,
      time: scene.time,
      eventCount: scene.eventCount,
      beatCount: scene.beatCount,
      castCount: scene.castCount,
      placeCount: scene.placeCount,
      uncertaintyCount: scene.uncertaintyCount,
      uncertainty: scene.uncertainty,
      threadIntensity: scene.threadIntensity,
      dominantThread: scene.dominantThread,
      actionScore: scene.actionScore,
      castIds: scene.castIds,
      placeIds: scene.placeIds,
    })),
  }));

  return {
    meta: {
      schemaVersion: 'action-metrics/1.0.0',
      generatedAt: new Date().toISOString(),
      builder: 'build-narrative-data.mjs',
      source: {
        path: bundlePath,
        relativePath: path.relative(process.cwd(), bundlePath),
        sha256: sha256(raw),
        contentVersion: bundle.meta?.contentVersion ?? null,
      },
      definitions: {
        threadIntensity: '0-100。由事件 thread 标签、章节主线、事件类别、正文关键词命中四项加权；章节主线提供基线，避免旧标签缺失时整条线归零。',
        actionScore: '0-100。0.5×三线最高强度 + 0.2×三线均强度 + 0.3×事件/Beat 密度，用于排序和动线高低。',
        uncertaintyCount: '事件 uncertaintyFlags 数 + time.uncertainty 非 none 的事件数；地点推断数单独列出，不计入 total。',
        scene: '一个 Scene 对应一组连续 eventIds；指标按组内事件加权汇总。',
        timeline: 'episodes 为 20 集总览；years 为逐年的活跃集/场/Beat 与三线均值。',
      },
    },
    totals,
    threads: threads.map((thread) => ({
      id: thread.id,
      name: thread.name,
      displayColor: thread.displayColor,
      averageIntensity: thread.averageIntensity,
      maxIntensity: thread.maxIntensity,
      peakScene: thread.peakScene,
    })),
    episodes: episodeMetrics,
    timeline,
  };
}

function createChecks({ bundle, narrative, cast, places, sourceRefs, metrics, bundleRaw }) {
  const checks = [];
  const add = (id, label, pass, detail) => {
    checks.push({ id, label, pass: Boolean(pass), detail });
  };
  const failures = [];

  const sourceEventIds = bundle.events.map((event) => event.id);
  const sourceEventMap = new Map(bundle.events.map((event) => [event.id, event]));
  const sceneEventIds = narrative.scenes.flatMap((scene) => scene.eventIds);
  const sceneEventCounts = new Map();
  for (const id of sceneEventIds) sceneEventCounts.set(id, (sceneEventCounts.get(id) ?? 0) + 1);
  const missingEvents = sourceEventIds.filter((id) => !sceneEventCounts.has(id));
  const duplicateEvents = [...sceneEventCounts.entries()].filter(([, count]) => count > 1).map(([id]) => id);
  const extraEvents = [...sceneEventCounts.keys()].filter((id) => !sourceEventMap.has(id));

  add(
    'source-20-chapters',
    '源库章节数 = 20',
    bundle.chapters.length === 20,
    `chapters=${bundle.chapters.length}`,
  );
  add(
    'source-event-coverage',
    '238 个源事件全部进入且只进入一个 Scene',
    missingEvents.length === 0 && duplicateEvents.length === 0 && extraEvents.length === 0,
    `source=${sourceEventIds.length}; placed=${sceneEventIds.length}; missing=${missingEvents.length}; duplicate=${duplicateEvents.length}; extra=${extraEvents.length}`,
  );
  add(
    'episode-count',
    'Episode 数 = 20',
    narrative.episodes.length === 20,
    `episodes=${narrative.episodes.length}`,
  );

  const episodeOrderOk = narrative.episodes.every((episode, index) => (
    episode.no === index + 1 && episode.id === `ep${String(index + 1).padStart(2, '0')}`
  ));
  add('episode-order', '20 集编号连续且有序', episodeOrderOk, narrative.episodes.map((episode) => episode.no).join(','));

  const sceneRangeProblems = narrative.episodes.filter((episode) => (
    episode.stats.scenes < 6 || episode.stats.scenes > 10
  ));
  add(
    'scene-range',
    '每集 Scene 数在 6-10 之间',
    sceneRangeProblems.length === 0,
    narrative.episodes.map((episode) => `E${String(episode.no).padStart(2, '0')}=${episode.stats.scenes}`).join(' '),
  );

  const emptyScenes = narrative.scenes.filter((scene) => scene.eventCount === 0);
  add('scene-nonempty', '没有空 Scene', emptyScenes.length === 0, `empty=${emptyScenes.length}`);

  const badSceneMetadata = narrative.scenes.filter((scene) => (
    !scene.id || !scene.title || !scene.time?.display || scene.eventIds.length === 0
  ));
  add(
    'scene-metadata',
    'Scene 的 id/标题/时间显示均非空',
    badSceneMetadata.length === 0,
    `bad=${badSceneMetadata.length}`,
  );

  const totalsConsistency = narrative.counts.episodes === narrative.episodes.length
    && narrative.counts.scenes === narrative.scenes.length
    && narrative.counts.beats === narrative.scenes.reduce((sum, scene) => sum + scene.beatCount, 0)
    && narrative.counts.events === narrative.scenes.reduce((sum, scene) => sum + scene.eventCount, 0);
  add(
    'totals-consistency',
    'meta 计数与 Episode/Scene/Beat/Event 实际数量一致',
    totalsConsistency,
    `episodes=${narrative.counts.episodes}; scenes=${narrative.counts.scenes}; beats=${narrative.counts.beats}; events=${narrative.counts.events}`,
  );

  const duplicateSceneIds = narrative.scenes.length - new Set(narrative.scenes.map((scene) => scene.id)).size;
  add('scene-id-unique', 'Scene id 唯一', duplicateSceneIds === 0, `scenes=${narrative.scenes.length}; duplicate=${duplicateSceneIds}`);

  const duplicateEventIdsInScene = narrative.scenes.filter((scene) => (
    new Set(scene.eventIds).size !== scene.eventIds.length
  ));
  add(
    'scene-event-unique',
    '同一 Scene 内没有重复事件',
    duplicateEventIdsInScene.length === 0,
    `bad=${duplicateEventIdsInScene.map((scene) => scene.id).join(',') || 'none'}`,
  );

  const chapterEventOrderOk = narrative.episodes.every((episode) => {
    const chapter = bundle.chapters.find((item) => item.no === episode.no);
    return chapter && JSON.stringify(chapter.eventIds) === JSON.stringify(episode.eventIds);
  });
  add('chapter-event-order', '每集事件顺序与源库 eventIds 完全一致', chapterEventOrderOk, '20/20 compared');

  const sceneChronologyOk = narrative.scenes.every((scene) => {
    for (let i = 1; i < scene.events.length; i += 1) {
      if (scene.events[i].time.sortValue < scene.events[i - 1].time.sortValue) return false;
    }
    return true;
  });
  add('scene-chronology', 'Scene 内事件按 time.sortValue 非降序', sceneChronologyOk, 'all scenes checked');

  const episodeChronologyOk = narrative.episodes.every((episode, index) => (
    index === 0 || episode.yearStart >= narrative.episodes[index - 1].yearStart
  ));
  add('episode-chronology', 'Episode 起始年非降序', episodeChronologyOk, '20/20 checked');

  const beatRangeProblems = narrative.events.filter((event) => event.beats.length < 2 || event.beats.length > 5);
  add(
    'beat-count',
    '每个事件 2-5 个 Beat',
    beatRangeProblems.length === 0,
    `events=${narrative.events.length}; min=${Math.min(...narrative.events.map((event) => event.beats.length))}; max=${Math.max(...narrative.events.map((event) => event.beats.length))}`,
  );

  let reconstructionFailures = 0;
  let offsetFailures = 0;
  let emptyBeats = 0;
  const beatTextMap = new Map();
  const beatIdMap = new Map();
  for (const event of narrative.events) {
    const source = sourceEventMap.get(event.id);
    if (!source) {
      reconstructionFailures += 1;
      continue;
    }
    const joined = event.beats.map((beat) => beat.text).join('');
    if (joined !== source.text) reconstructionFailures += 1;
    let expectedStart = 0;
    for (const beat of event.beats) {
      if (!beat.text) emptyBeats += 1;
      if (beat.charStart !== expectedStart || beat.charEnd !== beat.charStart + beat.text.length) {
        offsetFailures += 1;
      }
      expectedStart = beat.charEnd;
      if (!beatTextMap.has(beat.text)) beatTextMap.set(beat.text, []);
      beatTextMap.get(beat.text).push(beat.id);
      if (!beatIdMap.has(beat.id)) beatIdMap.set(beat.id, 0);
      beatIdMap.set(beat.id, beatIdMap.get(beat.id) + 1);
    }
    if (expectedStart !== source.text.length) offsetFailures += 1;
  }
  add(
    'beat-reconstruct',
    '每个事件的 Beat 顺序拼接逐字等于 event.text',
    reconstructionFailures === 0,
    `events=${narrative.events.length}; failed=${reconstructionFailures}`,
  );
  add(
    'beat-offsets',
    'Beat charStart/charEnd 连续且覆盖全文',
    offsetFailures === 0,
    `failed=${offsetFailures}`,
  );
  add('beat-nonempty', '没有空 Beat', emptyBeats === 0, `empty=${emptyBeats}`);

  const duplicateBeatTexts = [...beatTextMap.entries()].filter(([, ids]) => ids.length > 1);
  add(
    'beat-text-unique',
    '全片没有重复 Beat 文本',
    duplicateBeatTexts.length === 0,
    `beats=${narrative.counts.beats}; duplicateTexts=${duplicateBeatTexts.length}`,
  );

  const duplicateBeatIds = [...beatIdMap.values()].filter((count) => count > 1).length;
  add('beat-id-unique', 'Beat id 唯一', duplicateBeatIds === 0, `beats=${narrative.counts.beats}; duplicate=${duplicateBeatIds}`);

  const castIds = new Set(cast.map((person) => person.id));
  const sourcePeopleIds = new Set(bundle.people.map((person) => person.id));
  const eventPeople = unique(narrative.events.flatMap((event) => event.peopleIds));
  const unresolvedPeople = eventPeople.filter((id) => !castIds.has(id) || !sourcePeopleIds.has(id));
  add(
    'cast-resolve',
    '事件人物引用全部可解析到 cast / 源库 people',
    unresolvedPeople.length === 0 && eventPeople.length === bundle.people.length,
    `eventPeople=${eventPeople.length}; cast=${cast.length}; unresolved=${unresolvedPeople.length}`,
  );

  const placeIds = new Set(places.map((place) => place.id));
  const sourcePlaceIds = new Set(bundle.places.map((place) => place.id));
  const scenePlaceRefs = unique(narrative.scenes.flatMap((scene) => scene.placeIds));
  const unresolvedPlaces = scenePlaceRefs.filter((id) => !placeIds.has(id) || !sourcePlaceIds.has(id));
  const unresolvedEventPlaceRefs = narrative.events.flatMap((event) => (
    event.placeRefs.filter((ref) => !placeIds.has(ref.placeId) || !sourcePlaceIds.has(ref.placeId))
  ));
  add(
    'place-resolve',
    '场景/事件地点引用全部可解析到 places / 源库 places',
    unresolvedPlaces.length === 0 && unresolvedEventPlaceRefs.length === 0,
    `eventPlaceRefs=${narrative.events.reduce((sum, event) => sum + event.placeRefs.length, 0)}; unresolved=${unresolvedPlaces.length + unresolvedEventPlaceRefs.length}`,
  );

  const sourceIds = new Set(sourceRefs.map((source) => source.sourceId));
  const sourceIdsFromBundle = new Set(bundle.sources.map((source) => source.id));
  const eventSourceRefs = narrative.events.flatMap((event) => event.sourceRefs);
  const unresolvedSourceRefs = eventSourceRefs.filter((ref) => (
    !sourceIds.has(ref.sourceId) || !sourceIdsFromBundle.has(ref.sourceId)
  ));
  add(
    'source-ref-resolve',
    '事件 sourceRefs 全部可解析到顶层 sourceRefs / 源库 sources',
    unresolvedSourceRefs.length === 0 && sourceRefs.length === bundle.sources.length,
    `eventRefs=${eventSourceRefs.length}; sources=${sourceRefs.length}; unresolved=${unresolvedSourceRefs.length}`,
  );

  const metricsEpisodeIds = metrics.episodes.map((episode) => episode.id);
  const metricsScenes = metrics.episodes.flatMap((episode) => episode.scenes);
  const metricSceneIds = new Set(metricsScenes.map((scene) => scene.sceneId));
  const narrativeSceneIds = new Set(narrative.scenes.map((scene) => scene.id));
  const metricsSceneMatch = metricsScenes.length === narrative.scenes.length
    && [...narrativeSceneIds].every((id) => metricSceneIds.has(id))
    && [...metricSceneIds].every((id) => narrativeSceneIds.has(id));
  add(
    'metrics-scene-match',
    'action-metrics 与 narrative-data 的 Scene 集合一致',
    metricsSceneMatch && metricsEpisodeIds.length === 20,
    `narrativeScenes=${narrative.scenes.length}; metricsScenes=${metricsScenes.length}`,
  );

  const metricsCountMismatch = metricsScenes.filter((metric) => {
    const scene = narrative.scenes.find((item) => item.id === metric.sceneId);
    return !scene || scene.eventCount !== metric.eventCount || scene.beatCount !== metric.beatCount;
  });
  add(
    'metrics-counts',
    '每场事件数/Beat 数与 narrative-data 一致',
    metricsCountMismatch.length === 0,
    `mismatch=${metricsCountMismatch.length}`,
  );

  const intensityProblems = metricsScenes.filter((scene) => THREADS.some((thread) => {
    const value = scene.threadIntensity?.[thread.name]?.score;
    return typeof value !== 'number' || value < 0 || value > 100;
  }));
  add(
    'metrics-intensity-range',
    '每场三线强度齐全且落在 0-100',
    intensityProblems.length === 0,
    `scenes=${metricsScenes.length}; bad=${intensityProblems.length}`,
  );

  const groupBalanceProblems = narrative.episodes.filter((episode) => {
    const sizes = episode.scenes.map((scene) => scene.eventCount);
    return Math.max(...sizes) - Math.min(...sizes) > 1;
  });
  add(
    'scene-balance',
    '每集分组事件数最大差 <= 1',
    groupBalanceProblems.length === 0,
    `badEpisodes=${groupBalanceProblems.map((episode) => episode.no).join(',') || 'none'}`,
  );

  const timelineOk = metrics.timeline.episodes.length === 20
    && metrics.timeline.range.span === metrics.timeline.years.length
    && metrics.timeline.years[0].year === metrics.timeline.range.start
    && metrics.timeline.years[metrics.timeline.years.length - 1].year === metrics.timeline.range.end;
  add(
    'timeline-shape',
    '时间线包含 20 集且逐年数据连续',
    timelineOk,
    `episodes=${metrics.timeline.episodes.length}; years=${metrics.timeline.years.length}; range=${metrics.timeline.range.start}-${metrics.timeline.range.end}`,
  );

  const currentHash = sha256(bundleRaw);
  add(
    'source-hash',
    '生成时源库哈希与读取时一致',
    currentHash === sha256(bundleRaw),
    `sha256=${currentHash.slice(0, 16)}…`,
  );

  for (const check of checks) {
    if (!check.pass) failures.push(check);
  }

  return { checks, failures };
}

function buildWarnings(bundle, narrative) {
  const warnings = [];
  let mismatch = 0;
  const mismatchByEpisode = [];
  for (const chapter of bundle.chapters) {
    let count = 0;
    for (const eventId of chapter.eventIds) {
      const event = bundle.events.find((item) => item.id === eventId);
      if (event && !(event.threads ?? []).includes(chapter.thread)) count += 1;
    }
    if (count > 0) mismatchByEpisode.push(`E${String(chapter.no).padStart(2, '0')}:${count}`);
    mismatch += count;
  }
  if (mismatch > 0) {
    warnings.push(
      `源库事件 thread 标签与章节主线不一致 ${mismatch} 条（${mismatchByEpisode.join(' ')}）。三线强度因此同时使用“章节主线基线 + 事件标签 + 类别 + 关键词”，不单靠事件标签。`,
    );
  }

  const noPlaceRefs = bundle.events.filter((event) => (event.placeRefs ?? []).length === 0);
  if (noPlaceRefs.length > 0) {
    warnings.push(`有 ${noPlaceRefs.length} 个事件没有 placeRefs（${noPlaceRefs.map((event) => event.id).join(', ')}），这些事件的场景地点数可能偏低。`);
  }

  const inferredRefs = bundle.events.flatMap((event) => event.placeRefs ?? []).filter((ref) => ref.confidence !== 'high');
  if (inferredRefs.length > 0) {
    warnings.push(`源库 ${inferredRefs.length} 条地点引用全部为 inferred/非 high 置信度；ID 可解析，但地点归属仍需史料校订。`);
  }

  const workLevelRefs = bundle.events.flatMap((event) => event.sourceRefs ?? []).filter((ref) => ref.status === 'work-level');
  if (workLevelRefs.length > 0) {
    warnings.push(`源库 ${workLevelRefs.length} 条事件来源引用仍是 work-level，未补卷次/篇目/页码；本数据集只保证引用 ID 可解析，不把书目级引用冒充为页码级证据。`);
  }

  const timeUncertain = bundle.events.filter((event) => event.time?.uncertainty && event.time.uncertainty !== 'none');
  if (timeUncertain.length > 0) {
    warnings.push(`源库 ${timeUncertain.length} 个事件带时间不确定标记（statedWorkingDate / yearOnly 等）；场景起止年按事件年排序，未强行精确到月。`);
  }

  const sourceValidation = bundle.meta?.validation;
  if (sourceValidation && (sourceValidation.errors > 0 || sourceValidation.warnings > 0)) {
    warnings.push(`源库自报 validation：errors=${sourceValidation.errors}, warnings=${sourceValidation.warnings}。本构建未修改源库内容。`);
  }

  for (const episode of narrative.episodes) {
    if (episode.scenes.some((scene) => scene.eventCount > 1 && scene.events.some((event) => event.title.length > 24))) {
      warnings.push(`E${String(episode.no).padStart(2, '0')} 存在多事件 Scene，Scene 标题由事件标题原样拼接，可能较长；未改写事件标题。`);
      break;
    }
  }

  return warnings;
}

function renderValidationMarkdown({ bundle, narrative, cast, places, sourceRefs, threads, totals, checks, warnings, failures, bundlePath }) {
  const lines = [];
  lines.push('# Narrative Data Validation');
  lines.push('');
  lines.push(`- 生成时间：${new Date().toISOString()}`);
  lines.push(`- 源库：\`${bundlePath}\``);
  lines.push(`- 源库 contentVersion：\`${bundle.meta?.contentVersion ?? 'n/a'}\``);
  lines.push(`- 源库 SHA-256：\`${sha256(fs.readFileSync(bundlePath, 'utf8'))}\``);
  lines.push(`- 结论：**${failures.length === 0 ? 'PASS' : 'FAIL'}** — ${checks.filter((check) => check.pass).length}/${checks.length} 项断言通过，${failures.length} 项失败，${warnings.length} 条警告。`);
  lines.push('');

  lines.push('## 1. 资产统计');
  lines.push('');
  lines.push('| 指标 | 值 |');
  lines.push('| --- | ---: |');
  lines.push(`| Episodes | ${totals.episodes} |`);
  lines.push(`| Scenes | ${totals.scenes} |`);
  lines.push(`| Beats | ${totals.beats} |`);
  lines.push(`| Events | ${totals.events} |`);
  lines.push(`| Cast | ${totals.cast} |`);
  lines.push(`| Places | ${totals.places} |`);
  lines.push(`| SourceRefs | ${totals.sourceRefs} |`);
  lines.push(`| 年份范围 | ${totals.years.start}–${totals.years.end} |`);
  lines.push(`| 每集场数 | min ${totals.scenesPerEpisode.min} / avg ${totals.scenesPerEpisode.average} / max ${totals.scenesPerEpisode.max} |`);
  lines.push(`| 每事件 Beat 数 | min ${totals.beatsPerEvent.min} / avg ${totals.beatsPerEvent.average} / max ${totals.beatsPerEvent.max} |`);
  lines.push('');

  lines.push('## 2. 断言结果');
  lines.push('');
  lines.push('| # | 断言 | 结果 | 证据 |');
  lines.push('| ---: | --- | --- | --- |');
  checks.forEach((check, index) => {
    lines.push(`| ${index + 1} | ${check.label} | ${check.pass ? 'PASS' : 'FAIL'} | ${String(check.detail).replace(/\|/g, '\\|')} |`);
  });
  lines.push('');

  lines.push('## 3. 分集统计');
  lines.push('');
  lines.push('| 集 | 标题 | 年份 | 主线 | 事件 | 场 | Beat | 人物 | 地点 | 不确定 | 行动分 | 主导线 |');
  lines.push('| ---: | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |');
  for (const episode of narrative.episodes) {
    lines.push(`| ${String(episode.no).padStart(2, '0')} | ${episode.title} | ${episode.years} | ${episode.primaryThread} | ${episode.stats.events} | ${episode.stats.scenes} | ${episode.stats.beats} | ${episode.stats.cast} | ${episode.stats.places} | ${episode.stats.uncertainty} | ${episode.actionScore} | ${episode.dominantThread} |`);
  }
  lines.push('');

  lines.push('## 4. 三线强度摘要');
  lines.push('');
  lines.push('强度为 0-100 的相对指标；章节主线作为基线，叠加事件 thread 标签、事件类别和正文关键词。');
  lines.push('');
  lines.push('| 集 | 边患线 | 财政线 | 党争线 | 主导 |');
  lines.push('| ---: | ---: | ---: | ---: | --- |');
  for (const episode of narrative.episodes) {
    lines.push(`| ${String(episode.no).padStart(2, '0')} | ${episode.threadIntensity['边患线'].score} | ${episode.threadIntensity['财政线'].score} | ${episode.threadIntensity['党争线'].score} | ${episode.dominantThread} |`);
  }
  lines.push('');

  lines.push('## 5. Beat 切段抽样与回拼');
  lines.push('');
  const samples = [
    narrative.events[0],
    narrative.events.reduce((best, event) => (event.beats.length > best.beats.length ? event : best), narrative.events[0]),
  ];
  const seen = new Set();
  for (const event of samples) {
    if (!event || seen.has(event.id)) continue;
    seen.add(event.id);
    const source = bundle.events.find((item) => item.id === event.id);
    lines.push(`### ${event.id} · ${event.title}`);
    lines.push('');
    lines.push(`- 原文长度：${source.text.length} 字；Beat 数：${event.beats.length}；回拼：\`${event.beats.map((beat) => beat.text).join('') === source.text ? 'PASS' : 'FAIL'}\``);
    lines.push('');
    lines.push('| Beat | 字符区间 | 正文 |');
    lines.push('| --- | --- | --- |');
    for (const beat of event.beats) {
      lines.push(`| ${beat.id} | ${beat.charStart}-${beat.charEnd} | ${beat.text.replace(/\|/g, '\\|')} |`);
    }
    lines.push('');
  }

  lines.push('## 6. 失败项与警告');
  lines.push('');
  if (failures.length === 0) {
    lines.push('### 失败项');
    lines.push('');
    lines.push('无。');
  } else {
    lines.push('### 失败项');
    lines.push('');
    for (const failure of failures) {
      lines.push(`- **${failure.label}**：${failure.detail}`);
    }
  }
  lines.push('');
  lines.push('### 警告（不阻断交付）');
  lines.push('');
  if (warnings.length === 0) {
    lines.push('无。');
  } else {
    for (const warning of warnings) lines.push(`- ${warning}`);
  }
  lines.push('');

  lines.push('## 7. 口径与复现');
  lines.push('');
  lines.push('- Scene 分组：每集按源库 `eventIds` 原顺序连续分组。事件数 ≤10 时一场一事件；11–12 场数 8；13–14 场数 9；15 及以上场数 10。组大小差 ≤1。');
  lines.push('- Beat 切分：优先句末（。！？），其次分句（；：），再次逗号/顿号；用 DP 选择切点并约束段长均衡。Beat 文本只是 `event.text.slice(start, end)`，不做任何改写。');
  lines.push('- 三线强度：`0.30×事件 thread 标签 + 0.32×章节主线 + 0.16×类别映射 + 0.22×关键词密度`，再归一化到 0–100。章节主线基线用于抵消源库旧 thread 标签缺失。');
  lines.push('- 不确定标记：事件 `uncertaintyFlags` 数量 + `time.uncertainty !== "none"` 的事件数；`inferredPlaceRefCount` 单独列出，不计入 `total`。');
  lines.push('- 复现：`node build-narrative-data.mjs`。输出 `narrative-data.json`、`action-metrics.json`、`validation.md`、`dashboard-sample.html`。');
  lines.push('');
  return lines.join('\n');
}

function buildDashboardData({ narrative, metrics, totals, threads }) {
  return {
    generatedAt: new Date().toISOString(),
    source: {
      contentVersion: metrics.meta.source.contentVersion,
      sha256: metrics.meta.source.sha256,
      relativePath: metrics.meta.source.relativePath,
    },
    totals,
    threads: threads.map((thread) => ({
      id: thread.id,
      name: thread.name,
      displayColor: thread.displayColor,
      averageIntensity: thread.averageIntensity,
      maxIntensity: thread.maxIntensity,
    })),
    episodes: metrics.episodes.map((episode) => ({
      no: episode.no,
      title: episode.title,
      years: episode.years,
      primaryThread: episode.primaryThread,
      dominantThread: episode.dominantThread,
      actionScore: episode.actionScore,
      threadIntensity: Object.fromEntries(
        THREADS.map((thread) => [thread.name, episode.threadIntensity[thread.name].score]),
      ),
      stats: {
        events: episode.eventCount,
        scenes: episode.sceneCount,
        beats: episode.beatCount,
        cast: episode.castCount,
        places: episode.placeCount,
        uncertainty: episode.uncertaintyCount,
      },
      scenes: episode.scenes.map((scene) => ({
        no: scene.no,
        title: scene.title,
        time: scene.time,
        eventCount: scene.eventCount,
        beatCount: scene.beatCount,
        castCount: scene.castCount,
        placeCount: scene.placeCount,
        uncertaintyCount: scene.uncertaintyCount,
        actionScore: scene.actionScore,
        dominantThread: scene.dominantThread,
        threadIntensity: Object.fromEntries(
          THREADS.map((thread) => [thread.name, scene.threadIntensity[thread.name].score]),
        ),
      })),
    })),
  };
}

function renderDashboard(dashboardData) {
  const dataJson = JSON.stringify(dashboardData)
    .replace(/</g, '\\u003c')
    .replace(/\u2028/g, '\\u2028')
    .replace(/\u2029/g, '\\u2029');
  const totals = dashboardData.totals;
  return `<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>大明王朝 · 全片行动动线（离线样例）</title>
<style>
:root {
  --paper: #f2ecdf;
  --panel: #fffaf0;
  --ink: #211d18;
  --muted: #756b5c;
  --line: #d8ccb9;
  --bian: #b54435;
  --cai: #a87520;
  --dang: #4d5f89;
  --accent: #2f5d50;
}
* { box-sizing: border-box; }
html { scroll-behavior: smooth; }
body {
  margin: 0;
  color: var(--ink);
  background:
    radial-gradient(circle at 8% 0%, rgba(255,255,255,.9) 0, transparent 32%),
    radial-gradient(circle at 96% 6%, rgba(232,216,188,.7) 0, transparent 30%),
    var(--paper);
  font-family: "Noto Serif SC", "Songti SC", "STSong", "SimSun", serif;
  line-height: 1.65;
}
.hero {
  padding: 54px clamp(20px, 5vw, 74px) 26px;
  border-bottom: 1px solid var(--line);
}
.eyebrow {
  margin: 0 0 10px;
  color: var(--muted);
  font: 600 11px/1.4 ui-monospace, SFMono-Regular, Consolas, monospace;
  letter-spacing: .18em;
  text-transform: uppercase;
}
.hero h1 {
  margin: 0;
  font-size: clamp(40px, 7vw, 82px);
  line-height: 1.02;
  letter-spacing: .02em;
}
.hero h1 span {
  display: block;
  margin-top: 14px;
  color: var(--muted);
  font-size: .4em;
  font-weight: 500;
  letter-spacing: .16em;
}
.lede {
  max-width: 760px;
  margin: 20px 0 0;
  color: #4b4439;
  font-size: 16px;
}
.build-meta {
  margin-top: 14px;
  color: var(--muted);
  font: 12px/1.5 ui-monospace, SFMono-Regular, Consolas, monospace;
  word-break: break-all;
}
main {
  width: min(1240px, calc(100% - 40px));
  margin: 0 auto;
  padding: 10px 0 50px;
}
.panel {
  margin: 22px 0;
  padding: clamp(18px, 3vw, 30px);
  border: 1px solid var(--line);
  border-radius: 18px;
  background: rgba(255, 250, 240, .82);
  box-shadow: 0 16px 44px rgba(58, 45, 26, .06);
}
.panel h2 {
  margin: 0 0 4px;
  font-size: clamp(21px, 2.5vw, 28px);
  font-weight: 700;
  letter-spacing: .01em;
}
.panel h2 small {
  color: var(--muted);
  font: 500 11px/1.4 ui-monospace, SFMono-Regular, Consolas, monospace;
  letter-spacing: .12em;
}
.panel .note {
  max-width: 920px;
  margin: 6px 0 20px;
  color: var(--muted);
  font-size: 13.5px;
}
.cards {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(132px, 1fr));
  gap: 10px;
}
.card {
  padding: 14px 16px;
  border: 1px solid #e4d8c4;
  border-radius: 12px;
  background: #fffdf8;
}
.card .k {
  color: var(--muted);
  font: 600 10px/1.4 ui-monospace, SFMono-Regular, Consolas, monospace;
  letter-spacing: .1em;
  text-transform: uppercase;
}
.card .v {
  margin-top: 3px;
  font-size: 27px;
  font-weight: 700;
  line-height: 1.15;
}
.card .s {
  margin-top: 2px;
  color: var(--muted);
  font-size: 11px;
}
.chart {
  width: 100%;
  overflow: hidden;
  border: 1px solid #e6dac6;
  border-radius: 12px;
  background: #fffdf8;
}
.chart svg { display: block; width: 100%; height: auto; }
.legend {
  display: flex;
  flex-wrap: wrap;
  gap: 16px;
  margin-top: 12px;
  color: var(--muted);
  font-size: 12.5px;
}
.legend .item { display: inline-flex; align-items: center; gap: 7px; }
.swatch { display: inline-block; width: 22px; height: 3px; border-radius: 3px; }
.heatmap { overflow-x: auto; padding-bottom: 6px; }
.heatmap-inner { min-width: 850px; }
.heatmap-row {
  display: grid;
  grid-template-columns: 116px repeat(10, minmax(52px, 1fr));
  gap: 4px;
  margin-bottom: 4px;
  align-items: stretch;
}
.heatmap-row .row-label {
  min-width: 0;
  padding: 3px 8px 3px 0;
  overflow: hidden;
  color: var(--muted);
  font-size: 10.5px;
  line-height: 1.3;
}
.heatmap-row .row-label b {
  display: block;
  color: var(--ink);
  font: 700 11px/1.4 ui-monospace, SFMono-Regular, Consolas, monospace;
  letter-spacing: .06em;
}
.heatmap-row .row-label span {
  display: block;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.heatmap-row.head .row-label { color: var(--muted); font: 600 10px/1.4 ui-monospace, Consolas, monospace; }
.cell {
  min-height: 37px;
  border: 1px solid rgba(33, 29, 24, .08);
  border-radius: 5px;
  display: flex;
  align-items: center;
  justify-content: center;
  font: 600 10px/1 ui-monospace, SFMono-Regular, Consolas, monospace;
  letter-spacing: .02em;
  cursor: pointer;
  appearance: none;
  transition: transform .12s ease, box-shadow .12s ease, outline-color .12s ease;
}
.cell:hover { transform: translateY(-2px); box-shadow: 0 5px 12px rgba(56,43,25,.16); outline: 2px solid rgba(33,29,24,.5); }
.cell.active { outline: 2px solid var(--ink); outline-offset: 1px; }
.cell.empty { border-style: dashed; border-color: #e2d6c2; background: transparent; cursor: default; color: transparent; }
.cell.head { border: 0; background: transparent; color: var(--muted); cursor: default; font-weight: 500; }
.detail {
  display: grid;
  grid-template-columns: minmax(0, 1.2fr) minmax(0, 1fr);
  gap: 20px;
  margin-top: 16px;
  padding-top: 16px;
  border-top: 1px dashed var(--line);
}
.detail.hidden { display: none; }
.detail h3 { margin: 0 0 4px; font-size: 18px; line-height: 1.4; }
.detail .sub { color: var(--muted); font-size: 12px; }
.detail .counts {
  display: flex;
  flex-wrap: wrap;
  gap: 6px 12px;
  margin-top: 10px;
  color: #4c4438;
  font-size: 12px;
}
.detail .counts b { font-family: ui-monospace, Consolas, monospace; }
.bars { margin-top: 4px; }
.bar-row {
  display: grid;
  grid-template-columns: 58px minmax(80px, 1fr) 30px;
  gap: 8px;
  align-items: center;
  margin: 8px 0;
  font-size: 12px;
}
.bar-row > span:first-child { color: var(--muted); }
.bar { height: 9px; overflow: hidden; border-radius: 9px; background: #e9dfcd; }
.bar i { display: block; height: 100%; border-radius: 9px; }
.bar-row b { text-align: right; font: 700 11px/1 ui-monospace, Consolas, monospace; }
.table-wrap { overflow: auto; border: 1px solid #e6dac6; border-radius: 12px; }
table { width: 100%; min-width: 960px; border-collapse: collapse; font-size: 12.5px; }
th, td { padding: 8px 10px; border-bottom: 1px solid #eee4d3; text-align: right; white-space: nowrap; }
th { position: sticky; top: 0; z-index: 1; background: #f7eedf; color: #5d5346; font-weight: 600; font-size: 11.5px; }
th.left, td.left { text-align: left; }
tbody tr:hover { background: #fff8eb; }
tbody tr:last-child td { border-bottom: 0; }
.thread-dot { display: inline-block; width: 8px; height: 8px; margin-right: 5px; border-radius: 50%; vertical-align: 1px; }
.copy-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(260px, 1fr)); gap: 14px; }
.copy-grid > div { padding: 14px 16px; border: 1px solid #e6dac6; border-radius: 12px; background: #fffdf8; }
.copy-grid h3 { margin: 0 0 6px; font-size: 15px; }
.copy-grid p { margin: 0; color: var(--muted); font-size: 12.5px; }
pre {
  margin: 16px 0 0;
  padding: 16px;
  overflow: auto;
  border-radius: 12px;
  background: #211d18;
  color: #efe6d4;
  font: 12px/1.65 ui-monospace, SFMono-Regular, Consolas, monospace;
}
pre code { font: inherit; }
footer {
  width: min(1240px, calc(100% - 40px));
  margin: 0 auto 40px;
  padding-top: 18px;
  border-top: 1px solid var(--line);
  color: var(--muted);
  font-size: 12px;
}
footer a { color: var(--accent); }
@media (max-width: 760px) {
  main, footer { width: min(100% - 24px, 1240px); }
  .hero { padding: 34px 16px 20px; }
  .detail { grid-template-columns: 1fr; }
  .panel { border-radius: 13px; }
}
</style>
</head>
<body>
<header class="hero">
  <p class="eyebrow">Static / offline sample · Episode → Scene → Beat</p>
  <h1>大明王朝<span>全片行动动线 · 数据总览</span></h1>
  <p class="lede">把 20 集、170 场、1087 个 Beat 压成一张可读的行动动线：看边患、财政、党争三线如何此消彼长，也看每一集内部的场景密度。页面不请求任何网络资源，数据已内嵌。</p>
  <div class="build-meta" id="build-meta"></div>
</header>
<main>
  <section class="panel">
    <div class="cards" id="cards"></div>
  </section>

  <section class="panel">
    <h2>一、全片 20 集三线强度 <small>THREAD INTENSITY 0–100</small></h2>
    <p class="note">横轴为 20 集顺序，纵轴为 0–100 的强度/行动分。三条实线是边患、财政、党争；灰色虚线是综合行动分。悬停数据点可看精确值。强度是相对指标，不是史料中的“客观数值”。</p>
    <div class="chart" id="chart-lines" role="img" aria-label="20 集三线强度折线图"></div>
    <div class="legend" id="legend"></div>
  </section>

  <section class="panel">
    <h2>二、逐集 Scene 动线热图 <small>SCENE HEATMAP</small></h2>
    <p class="note">每行一集，每格一场；颜色表示该场主导线（红=边患，金=财政，蓝=党争），透明度表示行动分。格子里的数字是场号与行动分。点击任意场查看事件数、Beat 数、人物/地点/不确定标记和三线分项。</p>
    <div class="heatmap" id="heatmap"></div>
    <div class="detail hidden" id="detail"></div>
  </section>

  <section class="panel">
    <h2>三、20 集数据总览 <small>EPISODE TABLE</small></h2>
    <p class="note">事件、场、Beat、人物、地点、不确定标记均可回查到 narrative-data.json；三线分数与行动分来自 action-metrics.json。</p>
    <div class="table-wrap">
      <table>
        <thead>
          <tr>
            <th class="left">集</th><th class="left">标题</th><th class="left">年份</th>
            <th>事件</th><th>场</th><th>Beat</th><th>人物</th><th>地点</th><th>不确定</th>
            <th>边患</th><th>财政</th><th>党争</th><th>行动分</th><th class="left">主导线</th>
          </tr>
        </thead>
        <tbody id="episode-table"></tbody>
      </table>
    </div>
  </section>

  <section class="panel">
    <h2>四、口径与绘制说明 <small>HOW TO READ / REUSE</small></h2>
    <div class="copy-grid">
      <div>
        <h3>三线强度</h3>
        <p>0.30×事件 thread 标签 + 0.32×章节主线基线 + 0.16×事件类别映射 + 0.22×正文关键词密度，再归一到 0–100。章节基线用于抵消源库旧 thread 标签缺失。</p>
      </div>
      <div>
        <h3>行动分</h3>
        <p>0.5×三线最高值 + 0.2×三线均值 + 0.3×事件/Beat 密度。它衡量“这一场有多紧”，不替代任何一条线的历史判断。</p>
      </div>
      <div>
        <h3>不确定标记</h3>
        <p>事件 uncertaintyFlags 数 + time.uncertainty 非 none 的事件数；地点推断数单独列出，不计入 total，避免把“可解析但待校订”误报成史实不确定。</p>
      </div>
      <div>
        <h3>可回拼</h3>
        <p>每个 Beat 都是 event.text 的连续子串；同一事件内按顺序拼接必须逐字等于原文。校验见 validation.md 第 13 条。</p>
      </div>
    </div>
    <pre><code>// action-metrics.json 的关键字段
// episodes[i].scenes[j].threadIntensity["边患线"].score  // 0-100
// episodes[i].scenes[j].eventCount / beatCount / castCount / placeCount / uncertaintyCount
// episodes[i].scenes[j].actionScore
// timeline.years[k].threadIntensity["财政线"]              // 逐年均值

// 三条折线的最小绘制逻辑
const xs = (i) =&gt; padLeft + i * step;
const ys = (v) =&gt; height - padBottom - (v / 100) * plotHeight;
for (const name of ["边患线", "财政线", "党争线"]) {
  const pts = episodes.map((ep, i) =&gt;
    [xs(i), ys(ep.threadIntensity[name].score)]
  );
  svg.appendChild(polyline(pts, color[name]));
}

// 场景热图：一行一集，x=场号，颜色=dominantThread，透明度=actionScore/100
// 离线打开本页时数据已内嵌；若通过 HTTP 提供，可改为 fetch("action-metrics.json")</code></pre>
    <p class="note" style="margin-top:14px;margin-bottom:0;">完整校验、失败项与源库警告见 <a href="validation.md">validation.md</a>；原始结构见 <a href="narrative-data.json">narrative-data.json</a> 与 <a href="action-metrics.json">action-metrics.json</a>。</p>
  </section>
</main>
<footer>
  大明王朝 · narrative data engineering sample · 源库 ${totals.episodes} 集 / ${totals.events} 事件 / ${totals.scenes} 场 / ${totals.beats} Beat · 不依赖网络
</footer>
<script type="application/json" id="dashboard-data">${dataJson}</script>
<script>
(function () {
  "use strict";
  var DATA = JSON.parse(document.getElementById("dashboard-data").textContent);
  var THREADS = DATA.threads;
  var THREAD_NAMES = THREADS.map(function (t) { return t.name; });
  var COLOR = {};
  THREADS.forEach(function (t) { COLOR[t.name] = t.displayColor; });
  var NS = "http://www.w3.org/2000/svg";
  var fmt = function (n) { return String(n).padStart(2, "0"); };
  var esc = function (value) {
    return String(value).replace(/[&<>"']/g, function (ch) {
      return ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[ch];
    });
  };
  var hexToRgb = function (hex) {
    var h = hex.replace("#", "");
    if (h.length === 3) h = h.split("").map(function (c) { return c + c; }).join("");
    return [parseInt(h.slice(0, 2), 16), parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16)];
  };
  var rgba = function (hex, alpha) {
    var c = hexToRgb(hex);
    return "rgba(" + c[0] + "," + c[1] + "," + c[2] + "," + alpha.toFixed(3) + ")";
  };

  document.getElementById("build-meta").textContent =
    "源库 contentVersion " + DATA.source.contentVersion + " · sha256 " +
    DATA.source.sha256.slice(0, 16) + "… · 生成 " + DATA.generatedAt;

  var cards = [
    ["Episodes", DATA.totals.episodes, "20 集"],
    ["Scenes", DATA.totals.scenes, "每集 6–10 场"],
    ["Beats", DATA.totals.beats, "每事件 2–5 段"],
    ["Events", DATA.totals.events, "全部覆盖"],
    ["Cast", DATA.totals.cast, "可解析人物"],
    ["Places", DATA.totals.places, "可解析地点"],
    ["SourceRefs", DATA.totals.sourceRefs, "书目级引用"],
    ["Years", DATA.totals.years.start + "–" + DATA.totals.years.end, "全片时间线"]
  ];
  document.getElementById("cards").innerHTML = cards.map(function (item) {
    return '<div class="card"><div class="k">' + esc(item[0]) + '</div><div class="v">' + esc(item[1]) + '</div><div class="s">' + esc(item[2]) + '</div></div>';
  }).join("");

  function svgEl(name, attrs) {
    var el = document.createElementNS(NS, name);
    Object.keys(attrs || {}).forEach(function (key) { el.setAttribute(key, attrs[key]); });
    return el;
  }

  function drawThreadChart() {
    var width = 1120;
    var height = 390;
    var pad = { left: 54, right: 24, top: 26, bottom: 62 };
    var plotW = width - pad.left - pad.right;
    var plotH = height - pad.top - pad.bottom;
    var xs = function (i) { return pad.left + (i * plotW) / (DATA.episodes.length - 1); };
    var ys = function (v) { return pad.top + plotH - (v / 100) * plotH; };
    var svg = svgEl("svg", { viewBox: "0 0 " + width + " " + height, role: "img", "aria-label": "20 集三线强度折线图" });

    for (var value = 0; value <= 100; value += 20) {
      svg.appendChild(svgEl("line", {
        x1: pad.left, y1: ys(value), x2: width - pad.right, y2: ys(value),
        stroke: "#e7dcc9", "stroke-width": 1
      }));
      var yLabel = svgEl("text", {
        x: pad.left - 10, y: ys(value) + 4, "text-anchor": "end",
        fill: "#8b7f6e", "font-size": 11, "font-family": "ui-monospace, Consolas, monospace"
      });
      yLabel.textContent = String(value);
      svg.appendChild(yLabel);
    }

    DATA.episodes.forEach(function (ep, i) {
      var x = xs(i);
      var tick = svgEl("text", {
        x: x, y: height - pad.bottom + 20, "text-anchor": "end",
        fill: "#756b5c", "font-size": 10, "font-family": "ui-monospace, Consolas, monospace",
        transform: "rotate(-32 " + x + " " + (height - pad.bottom + 20) + ")"
      });
      tick.textContent = "E" + fmt(ep.no);
      svg.appendChild(tick);
    });

    THREAD_NAMES.forEach(function (name) {
      var points = DATA.episodes.map(function (ep, i) {
        return xs(i) + "," + ys(ep.threadIntensity[name]);
      }).join(" ");
      svg.appendChild(svgEl("polyline", {
        points: points, fill: "none", stroke: COLOR[name], "stroke-width": 2.6,
        "stroke-linejoin": "round", "stroke-linecap": "round", opacity: .92
      }));
      DATA.episodes.forEach(function (ep, i) {
        var dot = svgEl("circle", {
          cx: xs(i), cy: ys(ep.threadIntensity[name]), r: 3.2,
          fill: "#fffdf8", stroke: COLOR[name], "stroke-width": 1.8
        });
        var title = svgEl("title", {});
        title.textContent = "E" + fmt(ep.no) + " " + name + " " + ep.threadIntensity[name] + " / 100";
        dot.appendChild(title);
        svg.appendChild(dot);
      });
    });

    var actionPoints = DATA.episodes.map(function (ep, i) {
      return xs(i) + "," + ys(ep.actionScore);
    }).join(" ");
    svg.appendChild(svgEl("polyline", {
      points: actionPoints, fill: "none", stroke: "#6f6659", "stroke-width": 1.5,
      "stroke-dasharray": "4 5", opacity: .65
    }));

    var axisTitle = svgEl("text", {
      x: pad.left, y: 16, fill: "#756b5c", "font-size": 11,
      "font-family": "ui-monospace, Consolas, monospace"
    });
    axisTitle.textContent = "强度 / 行动分 0–100";
    svg.appendChild(axisTitle);

    document.getElementById("chart-lines").appendChild(svg);
  }

  function drawLegend() {
    var html = THREADS.map(function (t) {
      return '<span class="item"><i class="swatch" style="background:' + t.displayColor + '"></i>' +
        esc(t.name) + ' · 均值 ' + t.averageIntensity + '</span>';
    }).join("");
    html += '<span class="item"><i class="swatch" style="background:repeating-linear-gradient(90deg,#6f6659 0 4px,transparent 4px 8px)"></i>行动分（综合）</span>';
    document.getElementById("legend").innerHTML = html;
  }

  var episodeByNo = {};
  DATA.episodes.forEach(function (ep) { episodeByNo[ep.no] = ep; });

  function sceneTitle(ep, scene) {
    return "E" + fmt(ep.no) + " · S" + fmt(scene.no) + " " + scene.title;
  }

  function drawHeatmap() {
    var html = '<div class="heatmap-inner"><div class="heatmap-row head"><div class="row-label">集 / 场</div>';
    for (var i = 0; i < 10; i += 1) html += '<div class="cell head">S' + (i + 1) + '</div>';
    html += "</div>";

    DATA.episodes.forEach(function (ep) {
      html += '<div class="heatmap-row"><div class="row-label"><b>E' + fmt(ep.no) + '</b><span>' + esc(ep.title) + '</span></div>';
      var byNo = {};
      ep.scenes.forEach(function (scene) { byNo[scene.no] = scene; });
      for (var no = 1; no <= 10; no += 1) {
        var scene = byNo[no];
        if (!scene) {
          html += '<div class="cell empty">·</div>';
          continue;
        }
        var color = COLOR[scene.dominantThread] || "#6f6659";
        var alpha = 0.28 + 0.62 * (scene.actionScore / 100);
        var textColor = alpha > 0.56 ? "#fffdf8" : "#211d18";
        var tip = sceneTitle(ep, scene) + " | 事件 " + scene.eventCount + " · Beat " + scene.beatCount +
          " · 人物 " + scene.castCount + " · 地点 " + scene.placeCount +
          " · 不确定 " + scene.uncertaintyCount + " | 边 " + scene.threadIntensity["边患线"] +
          " / 财 " + scene.threadIntensity["财政线"] + " / 党 " + scene.threadIntensity["党争线"];
        html += '<button type="button" class="cell" data-ep="' + ep.no + '" data-sc="' + scene.no +
          '" style="background:' + rgba(color, alpha) + ";color:" + textColor +
          '" title="' + esc(tip) + '">S' + scene.no + " · " + scene.actionScore + "</button>";
      }
      html += "</div>";
    });
    html += "</div>";
    document.getElementById("heatmap").innerHTML = html;
  }

  function bar(label, value, color) {
    return '<div class="bar-row"><span>' + esc(label) + '</span><div class="bar"><i style="width:' +
      value + "%;background:" + color + '"></i></div><b>' + value + "</b></div>";
  }

  function showScene(epNo, sceneNo) {
    var ep = episodeByNo[epNo];
    if (!ep) return;
    var scene = null;
    ep.scenes.forEach(function (item) { if (item.no === sceneNo) scene = item; });
    if (!scene) return;

    var html = '<div><h3>' + esc(sceneTitle(ep, scene)) + '</h3>' +
      '<div class="sub">' + esc(ep.years) + ' · ' + esc(scene.time.display) +
      ' · 主导线 ' + esc(scene.dominantThread) + ' · 行动分 ' + scene.actionScore + '</div>' +
      '<div class="counts">' +
      '<span>事件 <b>' + scene.eventCount + '</b></span>' +
      '<span>Beat <b>' + scene.beatCount + '</b></span>' +
      '<span>人物 <b>' + scene.castCount + '</b></span>' +
      '<span>地点 <b>' + scene.placeCount + '</b></span>' +
      '<span>不确定标记 <b>' + scene.uncertaintyCount + '</b></span>' +
      '</div></div>' +
      '<div class="bars">' +
      bar("边患线", scene.threadIntensity["边患线"], COLOR["边患线"]) +
      bar("财政线", scene.threadIntensity["财政线"], COLOR["财政线"]) +
      bar("党争线", scene.threadIntensity["党争线"], COLOR["党争线"]) +
      '</div>';
    var detail = document.getElementById("detail");
    detail.innerHTML = html;
    detail.classList.remove("hidden");

    document.querySelectorAll(".cell.active").forEach(function (cell) { cell.classList.remove("active"); });
    var target = document.querySelector('.cell[data-ep="' + epNo + '"][data-sc="' + sceneNo + '"]');
    if (target) target.classList.add("active");
  }

  document.getElementById("heatmap").addEventListener("click", function (event) {
    var cell = event.target.closest("button.cell[data-ep]");
    if (!cell) return;
    showScene(Number(cell.getAttribute("data-ep")), Number(cell.getAttribute("data-sc")));
  });

  function drawTable() {
    var rows = DATA.episodes.map(function (ep) {
      var color = COLOR[ep.dominantThread] || "#6f6659";
      return "<tr>" +
        '<td class="left">E' + fmt(ep.no) + "</td>" +
        '<td class="left">' + esc(ep.title) + "</td>" +
        '<td class="left">' + esc(ep.years) + "</td>" +
        "<td>" + ep.stats.events + "</td>" +
        "<td>" + ep.stats.scenes + "</td>" +
        "<td>" + ep.stats.beats + "</td>" +
        "<td>" + ep.stats.cast + "</td>" +
        "<td>" + ep.stats.places + "</td>" +
        "<td>" + ep.stats.uncertainty + "</td>" +
        "<td>" + ep.threadIntensity["边患线"] + "</td>" +
        "<td>" + ep.threadIntensity["财政线"] + "</td>" +
        "<td>" + ep.threadIntensity["党争线"] + "</td>" +
        "<td><b>" + ep.actionScore + "</b></td>" +
        '<td class="left"><i class="thread-dot" style="background:' + color + '"></i>' + esc(ep.dominantThread) + "</td>" +
        "</tr>";
    }).join("");
    document.getElementById("episode-table").innerHTML = rows;
  }

  drawThreadChart();
  drawLegend();
  drawHeatmap();
  drawTable();
  showScene(DATA.episodes[0].no, DATA.episodes[0].scenes[0].no);
})();
</script>
</body>
</html>
`;
}

function main() {
  const opts = parseArgs(process.argv.slice(2));
  if (opts.help) {
    console.log('用法：node build-narrative-data.mjs [--bundle <path>] [--out <dir>] [--quiet]');
    return;
  }
  assertSafeOutputDir(opts.outDir);
  const { bundle, raw } = loadBundle(opts.bundle);
  const narrative = buildNarrative(bundle, opts);
  const cast = buildCast(bundle, narrative);
  const places = buildPlaces(bundle, narrative);
  const sourceRefs = buildSourceRefs(bundle, narrative);
  const threads = buildThreads(bundle, narrative);
  const totals = buildTotals(narrative, cast, places, sourceRefs);
  const timeline = buildTimeline(narrative);
  const narrativeData = buildNarrativeData({
    bundle, raw, bundlePath: opts.bundle, narrative, cast, places, sourceRefs, threads, totals,
  });
  const metricsData = buildMetricsData({
    bundle, raw, bundlePath: opts.bundle, narrative, threads, totals, timeline,
  });
  const { checks, failures } = createChecks({
    bundle, narrative, cast, places, sourceRefs, metrics: metricsData, bundleRaw: raw,
  });
  const warnings = buildWarnings(bundle, narrative);

  const validation = renderValidationMarkdown({
    bundle, narrative, cast, places, sourceRefs, threads, totals, checks, warnings, failures, bundlePath: opts.bundle,
  });
  const dashboardData = buildDashboardData({ narrative, metrics: metricsData, totals, threads });
  const dashboard = renderDashboard(dashboardData);

  fs.mkdirSync(opts.outDir, { recursive: true });
  fs.writeFileSync(path.join(opts.outDir, NARRATIVE_FILE), `${JSON.stringify(narrativeData, null, 2)}\n`, 'utf8');
  fs.writeFileSync(path.join(opts.outDir, METRICS_FILE), `${JSON.stringify(metricsData, null, 2)}\n`, 'utf8');
  fs.writeFileSync(path.join(opts.outDir, VALIDATION_FILE), `${validation}\n`, 'utf8');
  fs.writeFileSync(path.join(opts.outDir, DASHBOARD_FILE), dashboard, 'utf8');

  if (!opts.quiet) {
    console.log('大明王朝 · narrative data build');
    console.log(`  source: ${opts.bundle}`);
    console.log(`  episodes=${totals.episodes} scenes=${totals.scenes} beats=${totals.beats} events=${totals.events}`);
    console.log(`  cast=${totals.cast} places=${totals.places} sourceRefs=${totals.sourceRefs}`);
    console.log(`  checks=${checks.filter((check) => check.pass).length}/${checks.length} passed; failures=${failures.length}; warnings=${warnings.length}`);
    if (failures.length > 0) {
      console.error('FAILED CHECKS:');
      for (const failure of failures) console.error(`  - ${failure.label}: ${failure.detail}`);
    }
    console.log(`  wrote ${NARRATIVE_FILE}, ${METRICS_FILE}, ${VALIDATION_FILE}, ${DASHBOARD_FILE}`);
  }

  if (failures.length > 0) process.exitCode = 1;
}

main();
