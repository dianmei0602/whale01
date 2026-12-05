import { readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import vm from 'node:vm';

const root = resolve(import.meta.dirname, '..');
const source = readFileSync(resolve(root, 'app.js'), 'utf8');
const start = source.indexOf('const PERSON_FALLBACK');
const end = source.indexOf('const ICONS');
if (start < 0 || end < 0) throw new Error('Fallback block not found');
const code = `${source.slice(start, end)}
globalThis.out = { PERSON_FALLBACK, PERSON_STAGE_DOSSIERS, EVENT_FALLBACK };`;
const sandbox = {};
vm.runInNewContext(code, sandbox, { timeout: 1000 });
writeFileSync(resolve(root, 'fallbacks.json'), `${JSON.stringify(sandbox.out, null, 2)}\n`);
console.log(JSON.stringify({
  peopleFallback: Object.keys(sandbox.out.PERSON_FALLBACK).length,
  stagedPeople: Object.keys(sandbox.out.PERSON_STAGE_DOSSIERS).length,
  eventFallback: Object.keys(sandbox.out.EVENT_FALLBACK).length
}, null, 2));
