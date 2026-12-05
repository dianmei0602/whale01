# GameMate Voice, AppShell, and View Split Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在不改变现有产品行为的前提下，依次统一语音会话、替换根视图的布尔路由、并拆分三个最大的页面 View。

**Architecture:** 先加薄适配层，再用旧实现替换适配层内部，最后才移动 UI 代码。三个子系统分别落在 `refactor/voice-session`、`refactor/app-shell`、`refactor/view-splits` 三条分支上，每条分支都必须能单独测试和回滚。

**Tech Stack:** Swift 5 language mode、SwiftUI、UIKit、Observation、XCTest、iOS 17.0、Xcode 16 file-system synchronized groups。

**Spec:** `开发日志.md` 记录现行行为基线；本计划对应的需求来自用户提供的 2026-12-05 架构审计截图，即前一轮第 4-6 步。

## Global Constraints

- Deployment Target 固定为 iOS 17.0；不得引入 iOS 18/26 才有的 API。
- 不新增第三方依赖。
- 不编辑 `GameMate.xcodeproj/project.pbxproj`；工程使用文件系统同步分组，新 Swift 文件由目录自动纳入。
- 当前 `main` 有约 100 个未提交改动和 9 个未跟踪文件。开始任何分支前必须先获得用户确认并建立 WIP 检查点；不得擅自提交、重置、清理或推送用户改动。
- 新 worktree 默认只包含 HEAD，不包含当前未提交改动。只有在 WIP 检查点提交后，或把补丁安全应用到新 worktree 后，才允许创建 worktree。
- 第 4、5 阶段不改页面视觉、不调动画参数、不重做布局。
- 第 6 阶段是“搬迁和组合”，不是顺手改业务逻辑。每个搬迁提交必须保持 accessibility label、点击区域、sheet 目标和导航结果不变。
- 推送只在用户明确下令后执行。
- Windows 只能做语法解析和静态检查；XCTest、Xcode build、VoiceOver、麦克风、音频路由必须在 macOS/Xcode 或真机验证。

---

## Baseline and Branch Strategy

### Task 0: Establish an Approved Checkpoint

**Files:**
- Modify: none
- Inspect: `.gitignore`, `GameMate.xcodeproj/project.pbxproj`, all currently modified files

**Interfaces:**
- Consumes: current dirty `main`
- Produces: one approved local checkpoint that contains the user's existing UI/P0 work

- [ ] **Step 1: Record the current baseline**

```powershell
git status --short
git diff --check
git diff --stat
git rev-parse HEAD
```

Expected: `main` is at `b157725` or a documented later HEAD, and every existing change is treated as user-owned.

- [ ] **Step 2: Ask for checkpoint consent**

Do not create a commit until the user approves. The proposed checkpoint is:

```text
branch: wip/pre-refactor-2026-12-05
commit message: chore: checkpoint current UI and P0 work
```

- [ ] **Step 3: Create the checkpoint without changing file contents**

```powershell
git switch -c wip/pre-refactor-2026-12-05
git add -A
git commit -m "chore: checkpoint current UI and P0 work"
```

Expected: `git status --short` is empty. If there are generated or unrelated files that should not enter the checkpoint, stop and separate them with the user instead of guessing.

- [ ] **Step 4: Create one branch at a time from the verified checkpoint**

```powershell
git switch -c refactor/voice-session wip/pre-refactor-2026-12-05
```

After the voice branch passes its gate, merge or fast-forward it to the integration branch before creating:

```powershell
git switch -c refactor/app-shell refactor/voice-session
```

After the AppShell gate passes:

```powershell
git switch -c refactor/view-splits refactor/app-shell
```

Expected: each branch contains exactly one architectural concern and builds on the previous accepted gate.

- [ ] **Step 5: Run the Windows syntax baseline**

```powershell
$files = Get-ChildItem GameMate,GameMateTests -Recurse -Filter *.swift
$failed = @()
foreach ($file in $files) {
    swiftc -frontend -parse $file.FullName *> $null
    if ($LASTEXITCODE -ne 0) { $failed += $file.FullName }
}
if ($failed.Count -gt 0) { $failed; exit 1 }
"$($files.Count) Swift files parsed"
```

Expected: all Swift files parse. This is not an Xcode build and does not verify types or linking.

---

## Phase 4: `refactor/voice-session`

### Task 1: Define Shared Voice State and Transport Events

**Files:**
- Create: `GameMate/Voice/VoiceSessionState.swift`
- Create: `GameMate/Voice/VoiceTransport.swift`
- Create: `GameMateTests/VoiceSessionStateTests.swift`

**Interfaces:**
- Consumes: existing `VolcanoRealtimeService.Phase`, `SpeechRecognizer`, and `SpeechSpeaker`
- Produces: `VoiceSessionState`, `VoiceFailure`, `VoiceEvent`, `VoiceTransport`

- [ ] **Step 1: Write the failing state tests**

```swift
import XCTest
@testable import GameMate

final class VoiceSessionStateTests: XCTestCase {
    func testOnlyFailedAndEndedAreTerminal() {
        XCTAssertTrue(VoiceSessionState.ended.isTerminal)
        XCTAssertTrue(VoiceSessionState.failed(.microphoneDenied).isTerminal)
        XCTAssertFalse(VoiceSessionState.listening.isTerminal)
        XCTAssertFalse(VoiceSessionState.reconnecting.isTerminal)
    }

    func testUserFacingFailureUsesActionableMessage() {
        XCTAssertEqual(
            VoiceFailure.microphoneDenied.message,
            "没有麦克风权限，请到系统设置里开启"
        )
    }
}
```

- [ ] **Step 2: Run the test on macOS and verify it fails**

```bash
xcodebuild test \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:GameMateTests/VoiceSessionStateTests
```

Expected: FAIL because `VoiceSessionState` and `VoiceFailure` do not exist.

- [ ] **Step 3: Add the minimal state and event types**

```swift
enum VoiceFailure: Error, Equatable {
    case configurationMissing
    case microphoneDenied
    case audioUnavailable(String)
    case transport(String)

    var message: String {
        switch self {
        case .configurationMissing:
            return "还没有配置实时语音凭证"
        case .microphoneDenied:
            return "没有麦克风权限，请到系统设置里开启"
        case .audioUnavailable(let text), .transport(let text):
            return text
        }
    }
}

enum VoiceSessionState: Equatable {
    case idle
    case connecting
    case listening
    case thinking
    case speaking
    case reconnecting
    case ended
    case failed(VoiceFailure)

    var isTerminal: Bool {
        switch self {
        case .ended, .failed:
            return true
        default:
            return false
        }
    }
}

enum VoiceEvent: Equatable {
    case state(VoiceSessionState)
    case transcript(String)
    case reply(String)
    case level(Double)
    case pitch(Double)
    case retryAvailability(Bool)
}

enum AudioInterruption: Equatable {
    case began
    case ended(shouldResume: Bool)
}

enum AudioRouteChange: Equatable {
    case oldDeviceUnavailable
    case newDeviceAvailable
    case other
}
```

- [ ] **Step 4: Add the transport protocol**

```swift
@MainActor
protocol VoiceTransport: AnyObject {
    var events: AsyncStream<VoiceEvent> { get }
    func start() async
    func stop() async
    func setMuted(_ muted: Bool)
    func interrupt()
    func retryCommand()
    func handleInterruption(_ event: AudioInterruption)
    func handleRouteChange(_ event: AudioRouteChange)
}
```

- [ ] **Step 5: Run tests and the Windows parse check**

```bash
xcodebuild test \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:GameMateTests/VoiceSessionStateTests
```

Expected: PASS. Then run the Windows parse loop from Task 0.

- [ ] **Step 6: Commit**

```bash
git add GameMate/Voice/VoiceSessionState.swift \
        GameMate/Voice/VoiceTransport.swift \
        GameMateTests/VoiceSessionStateTests.swift
git commit -m "refactor: define shared voice session contract"
```

### Task 2: Add the Coordinator Behind a Fake Transport

**Files:**
- Create: `GameMate/Voice/VoiceSessionCoordinator.swift`
- Create: `GameMateTests/VoiceSessionCoordinatorTests.swift`

**Interfaces:**
- Consumes: `VoiceTransport`, `VoiceEvent`, `VoiceSessionState`
- Produces:

```swift
@MainActor
@Observable
final class VoiceSessionCoordinator {
    private(set) var state: VoiceSessionState
    private(set) var transcript: String
    private(set) var reply: String
    private(set) var level: Double
    private(set) var pitch: Double
    private(set) var isMuted: Bool
    private(set) var canRetryCommand: Bool

    func start(using transport: VoiceTransport) async
    func toggleMute()
    func interrupt()
    func retryCommand()
    func hangUp() async
}
```

- [ ] **Step 1: Write failing coordinator tests**

```swift
import XCTest
@testable import GameMate

@MainActor
final class VoiceSessionCoordinatorTests: XCTestCase {
    func testEventsUpdateStateWithoutViewKnowledge() async {
        let transport = FakeVoiceTransport()
        let coordinator = VoiceSessionCoordinator()
        await coordinator.start(using: transport)

        transport.emit(.state(.connecting))
        transport.emit(.state(.listening))
        transport.emit(.transcript("帮我记一条待办"))

        XCTAssertEqual(coordinator.state, .listening)
        XCTAssertEqual(coordinator.transcript, "帮我记一条待办")
    }

    func testHangUpStopsTransportExactlyOnce() async {
        let transport = FakeVoiceTransport()
        let coordinator = VoiceSessionCoordinator()
        await coordinator.start(using: transport)
        await coordinator.hangUp()
        await coordinator.hangUp()
        XCTAssertEqual(transport.stopCount, 1)
        XCTAssertEqual(coordinator.state, .ended)
    }
}
```

- [ ] **Step 2: Run the tests and verify failure**

```bash
xcodebuild test \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:GameMateTests/VoiceSessionCoordinatorTests
```

Expected: FAIL because the coordinator and fake transport do not exist.

- [ ] **Step 3: Implement the coordinator as a state reducer**

The coordinator must:

- Start in `.idle`.
- Own one active transport at a time.
- Consume exactly one `events` stream per transport.
- Ignore late events from a transport that has already been replaced.
- Translate `start`, `stop`, `mute`, `interrupt`, and `retry` to transport methods.
- Set `.ended` after `hangUp()` even if the transport emits nothing.
- Never call `stop()` twice for the same transport.

- [ ] **Step 4: Add the fake transport in the test target**

```swift
@MainActor
final class FakeVoiceTransport: VoiceTransport {
    var events: AsyncStream<VoiceEvent> { stream }
    private(set) var stopCount = 0
    private let stream: AsyncStream<VoiceEvent>
    private let continuation: AsyncStream<VoiceEvent>.Continuation

    init() {
        (stream, continuation) = AsyncStream.makeStream()
    }

    func emit(_ event: VoiceEvent) { continuation.yield(event) }
    func start() async { emit(.state(.connecting)) }
    func stop() async { stopCount += 1; emit(.state(.ended)) }
    func setMuted(_ muted: Bool) {}
    func interrupt() {}
    func retryCommand() {}
    func handleInterruption(_ event: AudioInterruption) {}
    func handleRouteChange(_ event: AudioRouteChange) {}
}
```

- [ ] **Step 5: Run tests and commit**

```bash
xcodebuild test \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:GameMateTests/VoiceSessionCoordinatorTests

git add GameMate/Voice/VoiceSessionCoordinator.swift \
        GameMateTests/VoiceSessionCoordinatorTests.swift
git commit -m "refactor: add voice session coordinator"
```

### Task 3: Make Audio Session Ownership Explicit

**Files:**
- Create: `GameMate/Voice/AudioSessionCoordinator.swift`
- Modify: `GameMate/Services/SpeechRecognizer.swift`
- Modify: `GameMate/Services/VolcanoRealtimeService.swift`
- Modify: `GameMate/Services/AudioPlayerService.swift`
- Create: `GameMateTests/AudioSessionCoordinatorTests.swift`

**Interfaces:**
- Consumes: `AudioInterruption`, `AudioRouteChange`, and existing audio engines
- Produces:

```swift
@MainActor
final class AudioSessionCoordinator {
    var onInterruption: ((AudioInterruption) -> Void)?
    var onRouteChange: ((AudioRouteChange) -> Void)?

    func activateForVoice() throws
    func deactivateForVoice()
}
```

- [ ] **Step 1: Write failing category and observer tests**

Use an injectable `AudioSessionControlling` wrapper in the test so XCTest never activates the simulator microphone.

```swift
func testVoiceActivationUsesPlayAndRecordOnlyOnce() throws {
    let session = FakeAudioSession()
    let coordinator = AudioSessionCoordinator(session: session)
    try coordinator.activateForVoice()
    try coordinator.activateForVoice()
    XCTAssertEqual(session.categoryRequests, 1)
    XCTAssertEqual(session.activeRequests, 1)
}

func testDeactivateForVoiceDoesNotRunWhenInactive() {
    let session = FakeAudioSession()
    let coordinator = AudioSessionCoordinator(session: session)
    coordinator.deactivateForVoice()
    XCTAssertEqual(session.deactivationRequests, 0)
}
```

- [ ] **Step 2: Run the test and verify failure**

```bash
xcodebuild test \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:GameMateTests/AudioSessionCoordinatorTests
```

Expected: FAIL because the coordinator does not exist.

- [ ] **Step 3: Move category and activation calls**

Remove voice-time `setCategory` and `setActive(true)` ownership from:

- `SpeechRecognizer.start()`
- `VolcanoAudioIO.prepare()`
- `VolcanoAudioIO.startCapture()` retry path
- `VolcanoAudioIO.stop()`

The call starts with `activateForVoice()`, and the call ends with `deactivateForVoice()`. Music playback keeps its existing `.playback` category when no voice session is active; the voice coordinator is the highest-priority temporary owner.

- [ ] **Step 4: Move interruption and route observers**

Delete `startAudioObservers`, `stopAudioObservers`, `handleInterruption`, and `handleRouteChange` from `VolcanoRealtimeService`. Forward coordinator callbacks through `VoiceTransport.handleInterruption(_:)` and `VoiceTransport.handleRouteChange(_:)`.

- [ ] **Step 5: Run focused tests and commit**

```bash
xcodebuild test \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:GameMateTests/AudioSessionCoordinatorTests

git add GameMate/Voice/AudioSessionCoordinator.swift \
        GameMate/Services/SpeechRecognizer.swift \
        GameMate/Services/VolcanoRealtimeService.swift \
        GameMate/Services/AudioPlayerService.swift \
        GameMateTests/AudioSessionCoordinatorTests.swift
git commit -m "refactor: centralize voice audio session ownership"
```

### Task 4: Put Existing Legacy and Volcano Implementations Behind Adapters

**Files:**
- Create: `GameMate/Voice/LegacyVoiceTransport.swift`
- Create: `GameMate/Voice/VolcanoVoiceTransport.swift`
- Modify: `GameMate/Views/VoiceCallView.swift`
- Modify: `GameMate/Views/VolcanoCallView.swift`
- Create: `GameMateTests/VoiceTransportContractTests.swift`

**Interfaces:**
- Consumes: existing `LegacyVoiceCallView` behavior and `VolcanoRealtimeService`
- Produces: two `VoiceTransport` implementations and one UI-neutral contract

- [ ] **Step 1: Move the legacy listen/send/speak loop out of the View**

`LegacyVoiceTransport` owns:

- `SpeechRecognizer`
- `SpeechSpeaker`
- `AssistantViewModel.send(_:settings:todos:diary:speakReply:speaker:voiceCall:autoConfirmWrites:voiceContext:)`
- silence restart loop
- hangup and retry behavior

`LegacyVoiceCallView` owns only rendering and sends user actions to the coordinator.

- [ ] **Step 2: Wrap `VolcanoRealtimeService` without rewriting its protocol**

`VolcanoVoiceTransport` maps:

```text
VolcanoRealtimeService.Phase.idle          -> VoiceSessionState.idle
VolcanoRealtimeService.Phase.connecting    -> VoiceSessionState.connecting
VolcanoRealtimeService.Phase.listening     -> VoiceSessionState.listening
VolcanoRealtimeService.Phase.thinking      -> VoiceSessionState.thinking
VolcanoRealtimeService.Phase.speaking      -> VoiceSessionState.speaking
VolcanoRealtimeService.Phase.ended         -> VoiceSessionState.ended
VolcanoRealtimeService.Phase.failed(text)  -> VoiceSessionState.failed(.transport(text))
```

Expose transcript, reply, level, pitch, and retry availability as `VoiceEvent` values.

- [ ] **Step 3: Replace direct phase rendering in the two call screens**

`RealtimeCallScreen` receives a `VoiceSessionCoordinator`, not `VolcanoRealtimeService`. It no longer reads `service.phase` directly.

`LegacyVoiceCallView` receives the same coordinator type. Its visual hierarchy, copy, controls, captions, and motion remain unchanged.

- [ ] **Step 4: Test both transports against the same contract**

```swift
func exerciseTransportContract(_ transport: VoiceTransport) async {
    await transport.start()
    transport.setMuted(true)
    transport.interrupt()
    await transport.stop()
}
```

Run this contract with `FakeVoiceTransport`, `LegacyVoiceTransport` using injected fakes, and `VolcanoVoiceTransport` using a fake realtime service. No network or microphone call is allowed in this test.

- [ ] **Step 5: Run tests, parse, and commit**

```bash
xcodebuild test \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:GameMateTests/VoiceSessionCoordinatorTests \
  -only-testing:GameMateTests/VoiceTransportContractTests
```

Expected: PASS. Then run the Windows parse loop.

```bash
git add GameMate/Voice \
        GameMate/Views/VoiceCallView.swift \
        GameMate/Views/VolcanoCallView.swift \
        GameMateTests/VoiceTransportContractTests.swift
git commit -m "refactor: adapt legacy and realtime voice transports"
```

### Task 5: Voice Branch Acceptance Gate

**Files:**
- Modify: none
- Test: `GameMateTests/VoiceSessionCoordinatorTests.swift`
- Test: `GameMateTests/VoiceTransportContractTests.swift`

**Interfaces:**
- Consumes: all Phase 4 outputs
- Produces: one mergeable voice branch

- [ ] **Step 1: Run the full macOS test suite**

```bash
xcodebuild test \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

Expected: all tests pass.

- [ ] **Step 2: Run the iPhone smoke matrix**

Verify both configured realtime mode and forced legacy fallback:

```text
start call -> permission allowed
start call -> permission denied
listen -> assistant answers -> listen again
assistant speaking -> interrupt
assistant thinking -> interrupt
mute -> unmute
hang up -> dismiss -> reopen
phone call interruption -> resume
Bluetooth disconnect -> speaker or new route recovers
command while assistant is busy -> retry appears only when valid
```

Expected: one audio session owner, no overlapping TTS, no duplicate call start, and no microphone left active after dismiss.

- [ ] **Step 3: Merge only after the gate passes**

```bash
git switch refactor/app-shell
git merge --ff-only refactor/voice-session
```

If fast-forward is impossible, stop and inspect branch ancestry instead of force-resolving.

---

## Phase 5: `refactor/app-shell`

### Task 6: Add Typed Routes and a Navigation Model

**Files:**
- Create: `GameMate/App/AppRoute.swift`
- Create: `GameMate/App/AppNavigationModel.swift`
- Modify: `GameMate/Services/AppRouter.swift`
- Create: `GameMateTests/AppNavigationModelTests.swift`

**Interfaces:**
- Consumes: current `AppTab`, `pendingStockOpen`, `pendingProactiveOpen`, `callRequest`, `tabReselect`
- Produces:

```swift
enum AppRoute: Equatable, Identifiable {
    case stock(code: String?)
    case proactive
    case settings
    case call(origin: AppTab)

    var id: String {
        switch self {
        case .stock(let code):
            return "stock:\(code ?? "")"
        case .proactive:
            return "proactive"
        case .settings:
            return "settings"
        case .call(let origin):
            return "call:\(origin.rawValue)"
        }
    }
}

enum AppNavigationIntent: Equatable {
    case selectTab(AppTab)
    case reselectTab
    case present(AppRoute)
}

@MainActor
@Observable
final class AppNavigationModel {
    private(set) var selectedTab: AppTab
    private(set) var route: AppRoute?
    private(set) var reselectCount: Int

    init(initialTab: AppTab)

    func send(_ intent: AppNavigationIntent)
    func consume(_ routeID: String) -> AppRoute?
    func dismissCurrentRoute()
}
```

- [ ] **Step 1: Write failing navigation tests**

```swift
@MainActor
func testRepeatedCallIntentKeepsOnePendingCall() {
    let model = AppNavigationModel(initialTab: .home)
    model.send(.present(.call(origin: .home)))
    model.send(.present(.call(origin: .home)))
    XCTAssertEqual(model.route, .call(origin: .home))
}

func testStockRouteCanOnlyBeConsumedOnce() {
    let model = AppNavigationModel(initialTab: .home)
    model.send(.present(.stock(code: "600519")))
    XCTAssertEqual(model.consume("stock:600519"), .stock(code: "600519"))
    XCTAssertNil(model.consume("stock:600519"))
}

func testTabReselectionDoesNotChangeSelection() {
    let model = AppNavigationModel(initialTab: .notes)
    model.send(.reselectTab)
    XCTAssertEqual(model.selectedTab, .notes)
    XCTAssertEqual(model.reselectCount, 1)
}
```

- [ ] **Step 2: Run tests and verify failure**

```bash
xcodebuild test \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:GameMateTests/AppNavigationModelTests
```

Expected: FAIL because the typed model does not exist.

- [ ] **Step 3: Implement the model**

Keep `AppTab` raw values unchanged so `-startTab` and `app.lastTab` continue to work.

Use a deterministic route identifier:

```text
stock:<url-escaped-code-or-empty>
proactive
settings
call:<origin-raw-value>
```

Deduplicate presentation intents when the same route is already pending. Do not use a monotonically increasing `callRequest` counter.

- [ ] **Step 4: Replace `AppRouter` incrementally**

Migrate `RootView`, page reselect handlers, `AssistantActionTools`, `ScheduledTaskStore`, and `NotificationPresenter` directly to `AppNavigationModel`. Delete the old boolean/counter fields and the `AppRouter` singleton before this task is accepted. Do not leave both routing systems in the branch.

- [ ] **Step 5: Run tests and commit**

```bash
xcodebuild test \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:GameMateTests/AppNavigationModelTests

git add GameMate/App/AppRoute.swift \
        GameMate/App/AppNavigationModel.swift \
        GameMate/Services/AppRouter.swift \
        GameMateTests/AppNavigationModelTests.swift
git commit -m "refactor: introduce typed app navigation"
```

### Task 7: Make `AppShellView` a Composition Root

**Files:**
- Create: `GameMate/App/AppShellView.swift`
- Create: `GameMate/App/PresentationHost.swift`
- Modify: `GameMate/App/RootView.swift`
- Modify: `GameMate/Views/DashboardView.swift`
- Modify: `GameMate/Views/AssistantCards.swift`
- Modify: `GameMate/Views/AssistantView.swift`
- Modify: `GameMate/Views/DiscoverView.swift`
- Modify: `GameMate/Views/NotesView.swift`
- Modify: `GameMate/Services/AssistantActionTools.swift`
- Modify: `GameMate/Services/ScheduledTaskStore.swift`

**Interfaces:**
- Consumes: `AppNavigationModel`
- Produces: a root view that only wires dependencies and presentation

`AppShellView` owns:

- `TabView`
- tab labels and badges
- tab reselect observer
- tab persistence
- presentation host

`PresentationHost` owns:

- `StockView`
- `ProactiveCenterView`
- `SettingsView`
- `VoiceCallView`

`DashboardView` no longer reads `pendingStockOpen` or `pendingProactiveOpen`.

- [ ] **Step 1: Move stock and proactive presentation out of Dashboard**

Delete Dashboard's two `onChange` handlers and its initial route consumption. Present these screens from `PresentationHost` using `sheet(item:)`.

- [ ] **Step 2: Make call presentation idempotent**

`PresentationHost` presents a call only when `navigation.route` is `.call`. Dismissing the call restores `origin`, then clears the route exactly once.

- [ ] **Step 3: Migrate tool and notification routes**

Change:

```swift
router.tab = .home
router.pendingStockOpen = true
```

to:

```swift
navigation.send(.present(.stock(code: nil)))
```

Change task notification routing to:

```swift
navigation.send(.selectTab(.home))
navigation.send(.present(.proactive))
```

- [ ] **Step 4: Add shell tests**

```swift
@MainActor
func testCallDismissRestoresOriginTab() {
    let model = AppNavigationModel(initialTab: .assistant)
    model.send(.present(.call(origin: .assistant)))
    model.dismissCurrentRoute()
    XCTAssertEqual(model.selectedTab, .assistant)
}

func testProactiveRouteIsConsumedOnce() {
    let model = AppNavigationModel(initialTab: .home)
    model.send(.present(.proactive))
    XCTAssertNotNil(model.consume("proactive"))
    XCTAssertNil(model.consume("proactive"))
}
```

- [ ] **Step 5: Run tests, parse, and commit**

```bash
xcodebuild test \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:GameMateTests/AppNavigationModelTests
```

Expected: PASS. Run the Windows parse loop.

```bash
git add GameMate/App GameMate/Views/DashboardView.swift \
        GameMate/Views/AssistantCards.swift GameMate/Views/AssistantView.swift \
        GameMate/Views/DiscoverView.swift GameMate/Views/NotesView.swift \
        GameMate/Services/AssistantActionTools.swift \
        GameMate/Services/ScheduledTaskStore.swift \
        GameMateTests/AppNavigationModelTests.swift
git commit -m "refactor: move presentation into app shell"
```

### Task 8: Extract App Lifecycle and Command Routing from `RootView`

**Files:**
- Create: `GameMate/App/AppLifecycleCoordinator.swift`
- Create: `GameMate/App/AppCommandRouter.swift`
- Modify: `GameMate/App/RootView.swift`
- Modify: `GameMate/App/AppIntents.swift`
- Create: `GameMateTests/AppCommandRouterTests.swift`
- Create: `GameMateTests/AppLifecycleCoordinatorTests.swift`

**Interfaces:**
- Consumes: `DailyBriefs`, `ScheduledTaskStore`, `ScheduledTaskRunner`, `AssistantViewModel`, `CommandBridge`
- Produces:

```swift
@MainActor
@Observable
final class AppLifecycleCoordinator {
    func start()
    func sceneBecameActive()
    func runDueTasks()
}

@MainActor
final class AppCommandRouter {
    func route(
        _ command: PendingCommand,
        navigation: AppNavigationModel,
        diary: DiaryStore,
        todos: TodoStore
    ) -> PendingCommand?
}
```

- [ ] **Step 1: Write failing command tests**

```swift
@MainActor
func testAskSelectsAssistantAndKeepsQuestionForUI() {
    let model = AppNavigationModel(initialTab: .home)
    let router = AppCommandRouter()
    let remaining = router.route(.ask("今天几号"), navigation: model,
                                 diary: DiaryStore(fileURL: tempURL),
                                 todos: TodoStore(fileURL: tempURL))
    XCTAssertEqual(model.selectedTab, .assistant)
    XCTAssertEqual(remaining, .ask("今天几号"))
}

func testEmptyDiaryCommandIsConsumedWithoutWriting() {
    let remaining = router.route(.addDiary("   "), navigation: model,
                                 diary: diary, todos: todos)
    XCTAssertNil(remaining)
    XCTAssertTrue(diary.entries.isEmpty)
}

func testStartCallUsesTypedCallRoute() {
    router.route(.startCall, navigation: model, diary: diary, todos: todos)
    XCTAssertEqual(model.route, .call(origin: .assistant))
}
```

- [ ] **Step 2: Run tests and verify failure**

```bash
xcodebuild test \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:GameMateTests/AppCommandRouterTests \
  -only-testing:GameMateTests/AppLifecycleCoordinatorTests
```

Expected: FAIL because both coordinators do not exist.

- [ ] **Step 3: Move lifecycle work out of RootView**

Move exactly these behaviors:

- `DailyBriefs.sync`
- notification rescheduling
- proactive brief delivery
- due scheduled tasks
- 60-second active-scene loop
- scene activation refresh

Use an injected clock/runner in tests so the loop can be advanced without sleeping.

- [ ] **Step 4: Keep command consumption single-shot**

`RootView` must not switch on `PendingCommand`. `AppCommandRouter.route` returns the command that remains for the currently visible UI, or `nil` when it has been fully consumed.

`ask` and `focusInput` remain pending for `AssistantView` to consume. `startCall` becomes an `AppRoute`. `addTodo` and `addDiary` write once and return `nil`.

- [ ] **Step 5: Run tests and commit**

```bash
xcodebuild test \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:GameMateTests/AppCommandRouterTests \
  -only-testing:GameMateTests/AppLifecycleCoordinatorTests

git add GameMate/App GameMateTests/AppCommandRouterTests.swift \
        GameMateTests/AppLifecycleCoordinatorTests.swift
git commit -m "refactor: extract app lifecycle and command routing"
```

### Task 9: AppShell Branch Acceptance Gate

**Files:**
- Modify: none
- Test: `GameMateTests/AppNavigationModelTests.swift`
- Test: `GameMateTests/AppCommandRouterTests.swift`
- Test: `GameMateTests/AppLifecycleCoordinatorTests.swift`

**Interfaces:**
- Consumes: all Phase 5 outputs
- Produces: one mergeable AppShell branch

- [ ] **Step 1: Run the full test suite**

```bash
xcodebuild test \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

Expected: all tests pass.

- [ ] **Step 2: Run the route smoke matrix**

```text
launch with saved tab -> same tab restored
launch with -startTab -> requested tab wins
tap a different tab -> selection changes
tap current tab twice -> page reselect handler runs
tool open_screen home/assistant/call/notes/discover/stock
ask intent -> assistant selected and question consumed once
focus input intent -> assistant selected and keyboard focus requested
start call intent -> one call, origin restored after dismiss
add todo intent -> one write, notes selected
add diary intent -> one write, whitespace rejected
task notification -> home selected and proactive center opened once
foreground -> brief/notification/task resync does not duplicate entries
```

- [ ] **Step 3: Merge only after the gate passes**

```bash
git switch refactor/view-splits
git merge --ff-only refactor/app-shell
```

---

## Phase 6: `refactor/view-splits`

### Task 10: Split `StockView.swift` First

**Files:**
- Modify: `GameMate/Views/StockView.swift`
- Create: `GameMate/Views/Stock/StockMarketSections.swift`
- Create: `GameMate/Views/Stock/StockWatchlistView.swift`
- Create: `GameMate/Views/Stock/StockSearchAddView.swift`
- Create: `GameMate/Views/Stock/StockNewsView.swift`
- Create: `GameMate/Views/Stock/StockDetailView.swift`
- Create: `GameMate/Views/Stock/StockDetailSections.swift`
- Modify: `GameMateTests/InteractionSemanticsTests.swift`

**Interfaces:**
- Consumes: existing `StockView` state and service results
- Produces: one small `StockView` composition root plus focused section views

- [ ] **Step 1: Record stable accessibility targets**

Before moving code, capture the current labels:

```text
语音搜索股票
移出自选 / 加入自选
```

Add assertions or preview checks that these labels remain on the same actions after the move.

- [ ] **Step 2: Move `StockDetailView` without changing code**

Create `StockDetailView.swift` containing the existing struct and its private helpers. Then move only these responsibility groups:

```text
StockMarketSections.swift
  marketSection
  flashSection
  sectorSection
  Sparkline

StockWatchlistView.swift
  watchSection
  watchRow

StockSearchAddView.swift
  addSection
  performLookup
  add
  finishAdd

StockNewsView.swift
  newsContent
  newsGroups
  newsCard

StockDetailSections.swift
  header
  stat/flow cards
  detail cards
  company/business/segment cards
  performance/shareholder/industry cards
  formatting helpers
```

- [ ] **Step 3: Keep data ownership in the original owner**

`StockView` keeps quote loading and lookup orchestration. Section views receive value data and closures:

```swift
struct StockWatchlistView: View {
    let quotes: [StockQuote]
    let trends: [String: [Double]]
    let onSelect: (String) -> Void
    let onDelete: (String) -> Void
}
```

Do not introduce a page-wide view model in this pass.

- [ ] **Step 4: Verify behavior and commit**

```bash
git diff --word-diff=plain -- GameMate/Views/StockView.swift
```

Expected: moved code is unchanged except access modifiers, explicit dependencies, and composition wiring.

```bash
xcodebuild build \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16'

git add GameMate/Views/StockView.swift GameMate/Views/Stock \
        GameMateTests/InteractionSemanticsTests.swift
git commit -m "refactor: split stock page by responsibility"
```

### Task 11: Split `SettingsView.swift`

**Files:**
- Modify: `GameMate/Views/SettingsView.swift`
- Create: `GameMate/Views/Settings/SettingsAppearanceSection.swift`
- Create: `GameMate/Views/Settings/SettingsAssistantSection.swift`
- Create: `GameMate/Views/Settings/SettingsVoiceSection.swift`
- Create: `GameMate/Views/Settings/SettingsLocationSection.swift`
- Create: `GameMate/Views/Settings/SettingsDataSection.swift`
- Create: `GameMate/Views/Settings/SettingsActions.swift`

**Interfaces:**
- Consumes: existing `SettingsStore`, stores, Keychain, notification and calendar actions
- Produces: a `SettingsView` that is mostly ordered section composition

- [ ] **Step 1: Keep section order and labels unchanged**

The root order must remain:

```text
appearance
edit lock
proactive
assistant
voice
notification
place
data/privacy/actions
```

- [ ] **Step 2: Move local state with its section**

Each credential field and its save/clear/test method moves into the section that displays it. Cross-page dependencies stay injected through `@Environment`.

`SettingsActions.swift` contains pure helpers that do not render UI:

```swift
enum SettingsActions {
    static func saveAssistantKey(_ draft: String) -> Bool
    static func clearAssistantKey()
    static func syncTodosToCalendar(
        todos: TodoStore,
        settings: SettingsStore
    ) async -> Int
}
```

- [ ] **Step 3: Preserve sensitive-field behavior**

Verify:

- secure fields still use `SecureField`
- save/clear still writes Keychain once
- test connection still reports loading and result
- deleting a memory still asks for confirmation
- location mode still switches between current location and manual place

- [ ] **Step 4: Build, preview, and commit**

```bash
xcodebuild build \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16'

git add GameMate/Views/SettingsView.swift GameMate/Views/Settings
git commit -m "refactor: split settings page by section"
```

### Task 12: Split `AssistantView.swift` Last

**Files:**
- Modify: `GameMate/Views/AssistantView.swift`
- Create: `GameMate/Views/Assistant/AssistantChatHeader.swift`
- Create: `GameMate/Views/Assistant/AssistantEmptyState.swift`
- Create: `GameMate/Views/Assistant/AssistantMessageList.swift`
- Create: `GameMate/Views/Assistant/AssistantMessageRow.swift`
- Create: `GameMate/Views/Assistant/AssistantComposer.swift`
- Create: `GameMate/Views/Assistant/AssistantPendingCard.swift`

**Interfaces:**
- Consumes: existing `AssistantViewModel`, `TodoStore`, `DiaryStore`, router and scroll state
- Produces: a small `AssistantView` composition root plus isolated rendering units

- [ ] **Step 1: Move header and empty state**

`AssistantChatHeader` receives:

```swift
let title: String
let isStreaming: Bool
let onNewConversation: () -> Void
let onOpenHistory: () -> Void
let onStartCall: () -> Void
let onOpenSettings: () -> Void
```

`AssistantEmptyState` receives suggestion strings and an `onSelectSuggestion` closure.

- [ ] **Step 2: Move message rendering**

`AssistantMessageRow` receives one `ChatMessage` and callbacks:

```swift
let message: ChatMessage
let onRead: (String) -> Void
let onSaveToDiary: (ChatMessage) -> Void
let onSaveAsTodo: (ChatMessage) -> Void
let onDelete: (ChatMessage) -> Void
```

Move bubble body, menu, source chips, trace rows, tool notes, thinking rows, and timestamps with this row. Do not move mutation logic.

- [ ] **Step 3: Move the composer**

`AssistantComposer` receives a `Binding<String>`, send state, focus binding, voice actions, and send/stop closures. It must preserve:

```text
语音输入，长按实时对话
发送
```

- [ ] **Step 4: Keep lifecycle and mutation in `AssistantView`**

`AssistantView` remains the owner of:

- `consumePendingQuestion`
- `submitInput`
- `send`
- `stopGenerating`
- delete/save/read mutations
- scroll position and undo banner

This prevents a visual split from changing conversation semantics.

- [ ] **Step 5: Verify accessibility and scrolling**

On iPhone SE-sized simulator and a regular iPhone:

```text
send a long message
scroll upward while streaming
streaming finishes below viewport
jump-to-latest appears and works
keyboard opens and composer stays above it
delete message -> undo banner restores it
source chips -> citation sheet opens
pending confirmation card still confirms/cancels
```

- [ ] **Step 6: Build, test, and commit**

```bash
xcodebuild test \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16'

git add GameMate/Views/AssistantView.swift GameMate/Views/Assistant
git commit -m "refactor: split assistant page by responsibility"
```

### Task 13: Final Refactor Gate

**Files:**
- Modify: none
- Test: full suite and Xcode previews

**Interfaces:**
- Consumes: all Phase 6 outputs
- Produces: mergeable view-split branch

- [ ] **Step 1: Check target file sizes**

```powershell
Get-ChildItem GameMate/Views -Recurse -Filter *.swift |
    ForEach-Object {
        [pscustomobject]@{
            Lines = (Get-Content $_.FullName).Count
            File = $_.FullName.Replace((Get-Location).Path + '\', '')
        }
    } |
    Sort-Object Lines -Descending |
    Select-Object -First 20
```

Expected: the three original composition roots are materially smaller; no new single file recreates the original monolith under a new name.

- [ ] **Step 2: Run all automated checks**

```bash
xcodebuild test \
  -project GameMate.xcodeproj \
  -scheme GameMate \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

On Windows:

```powershell
git diff --check
rg -n "glassEffect|ContentUnavailableView|onChange\(of:.*initial:" GameMate
```

Expected: no whitespace errors and no accidental iOS 18/26-only APIs.

- [ ] **Step 3: Run visual regression review**

Capture light/dark screenshots for:

```text
Home
Assistant with messages
Stock market tab
Stock news tab
Stock detail
Settings top
Settings voice credentials
Voice call legacy
Voice call realtime
```

Compare spacing, typography, scroll position, sheet target, controls, and motion with the pre-refactor checkpoint. Any visual diff is a regression unless explicitly approved.

### Task 14: Document and Stop Before Push

**Files:**
- Modify: `开发日志.md`
- Modify: `README.md` only if the file tree documentation changed

**Interfaces:**
- Consumes: final verified branch
- Produces: a concise local change record

- [ ] **Step 1: Record the architecture changes**

Add one dated section describing:

- `VoiceSessionCoordinator` and transport boundary
- single `AudioSessionCoordinator`
- typed `AppRoute` and `AppNavigationModel`
- `AppShellView` and `AppLifecycleCoordinator`
- the three view split boundaries
- what remains device-unverified on Windows

- [ ] **Step 2: Commit documentation**

```bash
git add 开发日志.md README.md
git commit -m "docs: record voice and app shell refactor"
```

- [ ] **Step 3: Stop**

Do not push. Report branch names, commits, automated results, and the remaining macOS/device test matrix.

---

## Test and Rollback Summary

| Gate | Must pass before next branch | Rollback point |
|---|---|---|
| Voice session | Unit tests, full suite, permission/interruption/route smoke | `wip/pre-refactor-2026-12-05` |
| AppShell | Route/command/lifecycle tests, intent and notification smoke | Accepted `refactor/voice-session` |
| View splits | Build, full suite, light/dark screenshot comparison | Accepted `refactor/app-shell` |

If a gate fails, fix within that branch. Do not carry a partially completed subsystem into the next phase, and do not mix cleanup from another phase into the recovery commit.
