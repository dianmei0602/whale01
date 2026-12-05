# Native Acceptance Checklist

## Local Windows Checks

- [x] `content-bundle.json` decodes: 208 people, 238 events, 20 chapters.
- [x] `narrative-data.json` decodes: 20 episodes, 170 scenes, 1,087 beats.
- [x] 238 / 238 events occur exactly once.
- [x] Every event has 2–5 beats.
- [x] Every event can be reconstructed exactly from its beat text.
- [x] Every episode has 6–10 scenes.
- [x] Every episode has a question ending in `？`.
- [x] First scene resolves to `起势`; final scene resolves to `余波`.
- [x] Per-episode reading position persists and restores its beat ID.
- [x] All Swift source files pass parser validation.
- [x] Foundation models, repository, router and progress store pass Swift 6 type checking.
- [x] `Info.plist` parses and reports version `0.4.0 (10)`.
- [x] GitHub Actions YAML parses with device and simulator jobs.

## macOS / iPhone 16 Pro Acceptance

Passed in GitHub Actions run
[47506745347](https://github.com/dianmei0602/whale01/actions/runs/47506745347):

- [x] XcodeGen creates the project.
- [x] Xcode builds the Debug simulator target successfully.
- [x] App launches on the explicitly created iPhone 16 Pro simulator.
- [x] Home screen renders the current episode poster and metrics.
- [x] The catalog renders all 20 loaded episode entries; E09 and E19 were opened directly.
- [x] E09 renders 10 scenes and 50 beats; the reader keeps its opening visible.
- [x] E19 renders 10 scenes and 107 beats without horizontal page overflow.
- [x] The 208-person archive and a 31-person core dossier render on iPhone 16 Pro.
- [x] Reader hides the Tab Bar; the bottom reading dock and Back navigation remain usable.
- [x] Reading position is persisted per episode by beat ID and resolved by the reader resume route.
- [x] All 208 people have biography, arc, linked events and source references.
- [x] All 31 core dossiers have at least five life stages, a first-person reconstruction and six deeds.
- [x] Device Release build produced `DamingAtlas-0.4.0-unsigned.ipa`.
- [x] The IPA contains `content-bundle.json`, `narrative-data.json`, the app binary, `Assets.car`,
  app-icon files and the bundled reading prototype.

### Screenshot evidence

The simulator artifact contains:

- `iphone16pro-home.png`
- `iphone16pro-catalog.png`
- `iphone16pro-reader.png`
- `iphone16pro-reader-e19.png`
- `iphone16pro-people.png`
- `iphone16pro-person-dossier.png`
- `iphone16pro-atlas.png`
- `iphone16pro-choice.png`

## Release Hardening

The requested iPhone 16 Pro visual and navigation scope is covered by the automated gate above.
These additional audits remain useful before App Store distribution:

- [ ] Automated person/event sheet open-dismiss interaction test.
- [ ] VoiceOver traversal and extreme Dynamic Type screenshot audit.
- [ ] Physical-device signing, installation and audio playback verification.

## Verification Entry Point

Push the candidate to `daming-atlas-build`. The workflow will run:

1. Native model/data smoke test.
2. Unsigned device build and IPA packaging.
3. iPhone 16 Pro simulator build.
4. App launch and screenshot capture.

The simulator screenshot artifact is the visual gate before merge/announcement.
