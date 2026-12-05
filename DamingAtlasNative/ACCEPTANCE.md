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

These checks are mandatory before the candidate can be declared release-ready:

- [ ] XcodeGen creates the project.
- [ ] Xcode builds the Debug simulator target without warnings-as-errors.
- [ ] App launches on iPhone 16 Pro simulator.
- [ ] Home screen renders the current episode poster and metrics.
- [ ] All 20 catalog entries are reachable.
- [ ] E09 renders 10 scenes and 50 beats.
- [ ] E19 renders 10 scenes and 107 beats without horizontal page overflow.
- [ ] Person and event sheets open and dismiss without losing the reading position.
- [ ] Reader hides the Tab Bar and restores the saved beat after relaunch.
- [ ] Dynamic Type and VoiceOver labels remain usable.
- [ ] Device Release build produces `DamingAtlas-0.4.0-unsigned.ipa`.
- [ ] IPA contains `content-bundle.json`, `narrative-data.json`, the app binary and app icon.

## Verification Entry Point

Push the candidate to `daming-atlas-build`. The workflow will run:

1. Native model/data smoke test.
2. Unsigned device build and IPA packaging.
3. iPhone 16 Pro simulator build.
4. App launch and screenshot capture.

The simulator screenshot artifact is the visual gate before merge/announcement.
