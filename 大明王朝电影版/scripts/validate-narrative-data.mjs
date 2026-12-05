import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

const root = resolve(import.meta.dirname, '..');
const bundle = JSON.parse(readFileSync(resolve(root, '../大明王朝iOS/content-bundle.json'), 'utf8'));
const data = JSON.parse(readFileSync(resolve(root, 'narrative-data.json'), 'utf8'));
const metrics = JSON.parse(readFileSync(resolve(root, 'action-metrics.json'), 'utf8'));

const sourceEvents = new Map(bundle.events.map((event) => [event.id, event]));
const people = new Set(bundle.people.map((person) => person.id));
const places = new Set(bundle.places.map((place) => place.id));
const errors = [];
const covered = new Map();
const beatIds = new Set();
const sceneIds = new Set();

function check(condition, message) {
  if (!condition) errors.push(message);
}

check(data.episodes.length === 20, `episode count ${data.episodes.length}`);
check(metrics.episodes.length === data.episodes.length, 'metric episode count mismatch');

for (const episode of data.episodes) {
  check(episode.scenes.length >= 6 && episode.scenes.length <= 10, `${episode.id}: scene count ${episode.scenes.length}`);
  for (const scene of episode.scenes) {
    check(!sceneIds.has(scene.id), `duplicate scene ${scene.id}`);
    sceneIds.add(scene.id);
    for (const personId of scene.castIds) check(people.has(personId), `${scene.id}: unknown person ${personId}`);
    for (const placeId of scene.placeIds) check(places.has(placeId), `${scene.id}: unknown place ${placeId}`);
    for (const event of scene.events) {
      const source = sourceEvents.get(event.id);
      check(Boolean(source), `${scene.id}: unknown event ${event.id}`);
      if (!source) continue;
      check(event.beats.length >= 2 && event.beats.length <= 5, `${event.id}: ${event.beats.length} beats`);
      const rebuilt = event.beats.map((beat) => beat.text).join('');
      check(rebuilt === source.text, `${event.id}: beat text does not reconstruct source`);
      for (const beat of event.beats) {
        check(!beatIds.has(beat.id), `duplicate beat ${beat.id}`);
        beatIds.add(beat.id);
        check(source.text.includes(beat.text), `${beat.id}: not an exact substring`);
      }
      if (!covered.has(event.id)) covered.set(event.id, scene.id);
      else errors.push(`event covered twice: ${event.id}`);
    }
  }
}

check(covered.size === sourceEvents.size, `covered ${covered.size}/${sourceEvents.size}`);

const summary = {
  episodes: data.episodes.length,
  scenes: sceneIds.size,
  beats: beatIds.size,
  coveredEvents: covered.size,
  totalEvents: sourceEvents.size,
  totalMetricScenes: metrics.totals.scenes,
  errors: errors.length
};
console.log(JSON.stringify(summary, null, 2));
if (errors.length) {
  for (const error of errors.slice(0, 30)) console.error(`ERROR ${error}`);
  process.exit(1);
}
