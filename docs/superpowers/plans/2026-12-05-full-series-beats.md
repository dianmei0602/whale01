# Full-Series Cinematic Reading Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Generate and render a complete 20-episode, scene-and-beat narrative of the Ming dynasty inside the existing HTML app.

**Architecture:** A deterministic build script converts the existing content bundle into `narrative-data.json` plus `action-metrics.json`. The app consumes those files, renders all episodes, preserves exact source prose in beats, and adds episode and series action-motion views.

**Tech Stack:** HTML, CSS, vanilla JavaScript, Node.js data pipeline, existing `content-bundle.json`.

**Spec:** `docs/superpowers/specs/2026-12-05-full-series-beats-design.md`

## Global Constraints

- Exactly 20 episodes.
- 6–10 scenes per episode.
- 2–5 beats per source event.
- Beat prose must be an exact source-event substring.
- No invented dialogue or inner monologue.
- All 238 events covered.
- iPhone 16 Pro layout at 402×874 and inspector width 390.
- Existing E09 interactions remain available.

---

### Task 1: Narrative Data Generator

**Files:**
- Create: `大明王朝电影版/scripts/build-narrative-data.mjs`
- Create: `大明王朝电影版/narrative-data.json`
- Create: `大明王朝电影版/action-metrics.json`
- Create: `大明王朝电影版/scripts/validate-narrative-data.mjs`

**Interfaces:**
- Consumes: `../大明王朝iOS/content-bundle.json`
- Produces: `series.episodes[]`, `episodes[].scenes[]`, `scenes[].beats[]`, `actionMetrics.series[]`

- [ ] Write validator tests for 20 episodes, scene count, beat count, event coverage, and exact event-text reconstruction.
- [ ] Run validator before implementation; expect missing data.
- [ ] Implement ordered balanced scene grouping and source-preserving sentence packing.
- [ ] Generate `narrative-data.json` and `action-metrics.json`.
- [ ] Run validator; expect all checks to pass.

### Task 2: Cross-Episode App State

**Files:**
- Modify: `大明王朝电影版/app.js`
- Modify: `大明王朝电影版/app.html`

**Interfaces:**
- Consumes: `series.episodes[]`
- Produces: routes `#home`, `#episodes`, `#episode/<episodeId>`, `#reader/<episodeId>/<sceneIndex>`, `#people/<episodeId>`, `#atlas`

- [ ] Add episode-aware route parsing and progress storage keyed by episode id.
- [ ] Replace E09 hard-coded scene access with the generated episode list.
- [ ] Render the 5-act/20-episode catalog.
- [ ] Keep drawer return, browser back, and resume behavior.
- [ ] Test navigation from every episode to its first scene.

### Task 3: Beat Reader

**Files:**
- Modify: `大明王朝电影版/app.js`
- Modify: `大明王朝电影版/app.css`

**Interfaces:**
- Consumes: `episode.scenes[]`, `scene.beats[]`, `eventById(id)`
- Produces: beat blocks with role label, exact source text, cast, place, thread tags, and event detail action

- [ ] Render every beat in reading order.
- [ ] Keep exact source prose unchanged.
- [ ] Add compact beat spacing and scene transitions that differ from the current event-card body.
- [ ] Open the event sheet without duplicating the beat text.
- [ ] Verify all beat text is visible at phone width.

### Task 4: Action-Motion Episode View

**Files:**
- Modify: `大明王朝电影版/app.js`
- Modify: `大明王朝电影版/app.css`

**Interfaces:**
- Consumes: `scene.metrics`, `episode.placeNames`
- Produces: three-thread scene chart, beat-density mark, and ordered place route

- [ ] Add an SVG line plot for 边患/财政/党争 loads across scenes.
- [ ] Add neutral beat and cast density marks.
- [ ] Add ordered place route and explicit narrative-order disclaimer.
- [ ] Add empty/zero states from real metrics.
- [ ] Verify labels do not collide on a 390px screen.

### Task 5: Full-Series Atlas

**Files:**
- Modify: `大明王朝电影版/app.js`
- Modify: `大明王朝电影版/app.css`
- Create: `大明王朝电影版/assets/full-series-overview.jpg`

- [ ] Render a 20-episode timeline grouped by 5 acts.
- [ ] Plot event and beat density.
- [ ] Plot three-thread load over the dynasty.
- [ ] Add a full-series summary card with exact computed totals.
- [ ] Capture a live overview screenshot for the presentation page.

### Task 6: Integration and Verification

**Files:**
- Modify: `大明王朝电影版/index.html`
- Modify: `大明王朝电影版/README.md`
- Modify: `大明王朝电影版/.taste-skill/verify-demo.mjs`

- [ ] Update presentation copy and screenshots to full-series metrics.
- [ ] Verify all 20 episode routes.
- [ ] Verify all 238 events are represented.
- [ ] Verify `0px` drawer-return error.
- [ ] Run lint and inspector with `0 FAIL`.
- [ ] Run a final browser smoke test and record console errors.
