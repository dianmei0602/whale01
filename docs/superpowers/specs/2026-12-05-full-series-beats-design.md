# Full-Series Cinematic Reading Design

## Goal

Turn the existing E09 HTML vertical slice into a complete 20-episode reading system covering the Ming dynasty from the 1351 uprising through the end of the Southern Ming in 1662. Each episode must expose a traceable narrative chain rather than a list of event summaries.

## Content Contract

```text
Series
  Episode = one existing chapter
    Scene = 6–10 ordered story units
      Beat = 2–5 ordered excerpts per source event
```

### Episode

- `id`, `no`, `act`, `title`, `years`, `question`, `castIds`, `placeNames`
- `metrics`: event count, beat count, cast count, place count, three-thread load
- `bridgeEventIds`: events borrowed from an adjacent chapter, with a stated narrative role

### Scene

- `id`, `no`, `phase`, `title`, `question`, `eventIds`, `castIds`, `placeNames`
- `cost`, `hook`
- `metrics`: beat count, event count, cast count, place count, thread load

Phase vocabulary is fixed:

- 起势
- 加压
- 交汇
- 反转
- 代价
- 余波

### Beat

- `id`, `sourceEventId`, `order`, `role`, `actionLabel`
- `text`: an exact substring of the source event text
- `castIds`, `place`, `threads`, `uncertaintyFlags`, `sourceRefs`

Only structural labels and scene questions are editorial. Beat prose is source text; no dialogue, inner monologue, or invented sensory detail is allowed.

## Scene Generation

1. Read each chapter's ordered `eventIds`.
2. Split the ordered events into balanced scene groups:
   - 1–7 events: 6 scenes;
   - 8–12 events: 7–8 scenes;
   - 13–19 events: 9 scenes;
   - 20 or more events: 10 scenes.
3. Preserve event order. A scene receives one or more consecutive events.
4. Scene phase follows its position in the episode:
   - first: 起势
   - middle: 加压 / 交汇 / 反转
   - last two: 代价 / 余波
5. Scene title uses the first event title unless a chapter-level narrative phrase is more specific.
6. Scene question is generated from the event chain and its cost/hook, not from invented dialogue.

## Beat Generation

1. Split event prose at Chinese sentence boundaries.
2. Pack sentences and clauses into 2–5 source-contiguous beats per event.
3. Assign a role from position and source content:
   - opening → `setup`
   - pressure terms → `pressure`
   - decision terms → `choice`
   - reversal terms → `turn`
   - cost/aftermath → `cost`
   - final transition → `hook`
4. `actionLabel` is a short structural action phrase; the beat body remains unchanged.
5. Concatenating all beat text for an event must exactly reconstruct the original event text.

## Action-Motion Views

### Episode action line

For every scene, plot:

- 边患线 load
- 财政线 load
- 党争线 load
- Beat density
- Cast density

The three thread lines share a scene x-axis. Beat and cast counts are drawn as neutral data marks, not separate decorative charts.

### Place route

The ordered scene list supplies a place sequence derived from event `place` and `placeRefs`. The route shows spatial movement; it is explicitly labeled as a narrative-order map, not surveyed historical geography.

### Series overview

The 20-episode atlas shows:

- event and beat density by episode
- three-thread load over the full dynasty
- leading cast overlap
- source confidence and uncertainty count

## UX

- Home: resume current episode, choose any of 20 episodes, open the series atlas.
- Catalog: five acts; 20 episodes; live metrics.
- Episode: question, scene sequence, action line, place route, cast.
- Reader: vertical scene reading, beat blocks, context drawers, progress stored per episode.
- Atlas: full-series data view; detailed event and person evidence remain secondary.

## Constraints

- No generated historical images or invented portraits.
- No autoplay narration.
- No dialogue.
- No silent loss of source fields.
- Inferred place links and relationships remain labeled inferred.
- The user review target is iPhone 16 Pro; phone width must have no horizontal overflow.

## Acceptance

- Exactly 20 episodes.
- Every episode has 6–10 scenes.
- Every source event has 2–5 beats; a scene's total beat count is the sum of its events.
- All 238 source events appear at least once.
- Event text can be reconstructed exactly from its beats.
- All cast, place, thread, and source references resolve.
- The UI exposes all 20 episodes and all scenes.
- Reader progress survives route changes and reload.
- No console errors or horizontal overflow at 402×874 and 390×844.
