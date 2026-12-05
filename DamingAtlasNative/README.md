# DamingAtlas Native

SwiftUI 原生 App，目标 iOS 17+。

## 原生结构

- 根视图为 `AppShellView`，不再默认进入 WebView。
- `ContentRepository` 异步加载并解码 `content-bundle.json` 与 `narrative-data.json`。
- 原生五层结构：Episode → Scene → Event → Beat → Source。
- 20 集、170 场、1,087 个 Beat、238 个事件。
- 每集独立记录当前 Beat，重进后从上次阅读位置继续。
- 阅读页隐藏 Tab Bar，人物与事件通过原生 Sheet 打开。

## 页面

| Tab | 原生页面 |
| --- | --- |
| 放映 | `HomeView` |
| 20集 | `EpisodeCatalogView` |
| 人物 | `PeopleView` |
| 全图 | `ActionAtlasView` |
| 甲申 | `ChoiceView` |

`LibraryView` 从放映页进入，保留三线、制度、奏疏、文献与来源。

## 数据

原生资源：

- `DamingAtlas/Resources/content-bundle.json`
- `DamingAtlas/Resources/narrative-data.json`

同步：

```powershell
cd ..\大明王朝文案
node .\sync_native_resources.js
```

验证：

```powershell
cd ..\DamingAtlasNative
swiftc -O -o Tests\decode-smoke.exe `
  DamingAtlas\Models\ContentModels.swift `
  DamingAtlas\Models\NarrativeModels.swift `
  DamingAtlas\Models\NarrativeStory.swift `
  DamingAtlas\Navigation\AppRouter.swift `
  DamingAtlas\Services\ReadingProgressStore.swift `
  DamingAtlas\Data\ContentRepository.swift `
  Tests\ContentBundleDecodeSmoke.swift
Tests\decode-smoke.exe
```

Windows 本机可验证模型解码、20 集结构、原文回拼与阅读进度。SwiftUI 编译与模拟器验收由 macOS runner 执行。

验收清单：`ACCEPTANCE.md`。

## 生成工程

```bash
brew install xcodegen
cd DamingAtlasNative
xcodegen generate
open DamingAtlas.xcodeproj
```

## 自动构建

推送到 `daming-atlas-build` 会触发 GitHub Actions：

- 编译并运行 `Tests/ContentBundleDecodeSmoke.swift`
- 用 XcodeGen 生成工程
- 构建未签名 iPhone 应用
- 检查 `content-bundle.json`、`narrative-data.json`、App 二进制和应用图标
- 在 iPhone 16 Pro 模拟器截图验收首页、篇目、E09、E19、人物、核心详传、全图和甲申
- 发布 `DamingAtlas-0.4.0-unsigned.ipa`

当前版本：`0.4.0 (10)`。

## 发布前继续加固

- 精确阅读进度目前记录到 Beat；滚动像素位置不跨设备持久化。
- 地点层级仍为原库区域级推断。
- 史料来源仍为书目级，卷次、篇目、页码待补。
- iPhone 16 Pro 模拟器核心页面已经通过视觉验收。
- 仍需自动交互测试覆盖人物/事件 Sheet 开合，并完成极端动态字体、VoiceOver 和真机签名播放验收。
