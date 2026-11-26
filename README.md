# GameMate（游戏助手）

一个用 SwiftUI 写的 iOS 单机 App：待办、天气、游戏新闻、AI Agent 资讯、GitHub 热榜、手游免费/畅销榜、Steam 畅销榜、微博与知乎热搜，以及播放手机里的音乐。全部数据来自公开免费接口，不需要注册任何 API Key。

## 功能一览

| 页签 | 内容 | 数据来源 |
| --- | --- | --- |
| 首页 | 今日天气 + 未来 8 小时 / 5 天、今日待办、新闻/仓库/游戏速览、正在播放 | 汇总自下面各接口 |
| 待办 | 新增、编辑、优先级、截止时间、完成/删除、本地持久化 | 本地 JSON（Application Support） |
| 资讯 | 游戏新闻；AI Agent 资讯（关键词可改） | GameSpot / PC Gamer / RPS 的 RSS；Hacker News 搜索 API + Hugging Face 博客 |
| 榜单 | GitHub Trending（今日/本周/本月）、App Store 手游免费榜/畅销榜、Steam 畅销/新品/特惠、微博热搜、知乎热榜 | github.com/trending 页面、iTunes RSS（genre 6014）、Steam `featuredcategories`、微博 `ajax/side/hotSearch`、知乎 `api.zhihu.com/topstory/hot-lists` |
| 音乐 | 播放音乐资料库里已下载的歌曲；从「文件」导入 mp3/flac 等音频后播放，带进度条与上一首/下一首 | MediaPlayer 框架 + AVAudioPlayer |

天气用 Open-Meteo，支持按城市名搜索（中文亦可），也可点天气卡上的定位按钮用当前坐标。

## 环境要求

- **macOS + Xcode 16 或更新版本**（工程使用 Xcode 16 的 file-system synchronized group 格式）
- iOS 17.0 及以上的 iPhone / iPad
- 不需要 CocoaPods / SPM 依赖，全部是系统框架

> iOS App 只能在这台 Mac 上编译和签名，Windows 上无法构建。这个目录里已经是完整可直接打开的工程。

## 在你自己的 Mac 上跑起来（约 5 分钟）

1. 把整个 `GameMate` 文件夹拷到 Mac 上。
2. 双击 `GameMate.xcodeproj` 打开。
3. 左侧选中 **GameMate** target → **Signing & Capabilities**：
   - 勾选 **Automatically manage signing**
   - **Team** 选择你的 Apple ID（没有就点 Add Account 用免费账号登录）
   - 如果提示 Bundle Identifier 已被占用，把 `com.example.gamemate` 改成 `com.你的名字.gamemate`
4. 顶部设备选一台模拟器（如 iPhone 16）或插上 iPhone，按 **⌘R**。
5. 首次真机运行后，在 iPhone 的「设置 › 通用 › VPN 与设备管理」里信任你的开发者证书。

免费 Apple ID 签名的 App 7 天后需要重新运行一次；付费开发者账号（$99/年）没有这个限制。

### 如果 Xcode 打不开工程

用到的工程格式需要 Xcode 16+。如果你的 Xcode 是 15 或更早：

```bash
brew install xcodegen
cd GameMate
xcodegen generate
open GameMate.xcodeproj
```

仓库里已经带了等价的 `project.yml`。

## 常见改动位置

| 想改什么 | 改哪里 |
| --- | --- |
| App 显示名、Bundle ID | `GameMate.xcodeproj` 的 target 设置，或 `project.yml` |
| 默认城市 | `GameMate/Services/SettingsStore.swift` 里的 `Place.shanghai` |
| 游戏新闻源的 RSS | `GameMate/Services/NewsService.swift` 的 `gameFeeds` |
| AI 资讯关键词 | App 内「设置 › AI Agent 资讯」，或 `SettingsStore` 默认值 |
| App Store 榜单区域 | App 内「设置 › 榜单区域」 |
| 配色 | `GameMate/Core/Theme.swift` |
| 待办存储位置 | `GameMate/Services/TodoStore.swift` |

## 数据接口说明与失效风险

这些接口都是公开的、无需 Key 的，优点是零配置，缺点是对方随时可能调整：

- **天气**：Open-Meteo 的 `v1/forecast` 和 `air-quality-api`（US AQI），两者都无需 Key；空气质量拿不到时卡片显示 `--`，不影响其他数据。注意 GitHub Actions 的 runner 连不上 `api.open-meteo.com`（实测 `http=000`、40 秒超时），所以 CI 截图里首页用 `-mockWeather` 的固定数据，只验证排版不验证接口。
- **GitHub Trending**：官方没有 API，这里是解析 `github.com/trending` 的 HTML；如果页面结构变了会自动退化到 GitHub Search API（近 7 天新建的高星仓库）。未登录的 Search API 限速 10 次/分钟。
- **App Store 榜单**：用的是 `itunes.apple.com/.../rss/.../genre=6014` 这个老接口，部分区域可能已停用；免费榜会退回 Apple Marketing Tools 的 RSS 并按「游戏」分类过滤，畅销榜没有公开替代品，失效时页面会提示错误。
- **Steam**：`store.steampowered.com/api/featuredcategories`，非官方但长期稳定。
- **微博 / 知乎热搜**：都是非公开接口，需要浏览器 UA 和 Referer。知乎要注意域名——`www.zhihu.com/api/v3/...` 会返回 401，只有移动端的 `api.zhihu.com/topstory/hot-lists` 不需要登录。
- **Hacker News**：Algolia 搜索 API，公开无限量（有软限速）。
- **音乐资料库**：只能播放用户**已下载**到本机的歌曲（Apple Music 在线串流不在权限范围内），需要用户同意媒体库权限。

## 目录结构

```
GameMate/
├── GameMate.xcodeproj/           # Xcode 16 工程
├── project.yml                   # 备用：XcodeGen 配置
├── GameMate/
│   ├── App/                      # 入口与 TabView
│   ├── Core/                     # 主题、通用组件、格式化、HTML 文本工具
│   ├── Models/                   # 待办 / 新闻 / 榜单 / 天气 的模型
│   ├── Services/                 # 各接口的请求与解析、本地存储、播放器
│   ├── Views/                    # 5 个页签 + 待办编辑 + 设置
│   └── Assets.xcassets/
└── README.md
```

## 可以继续加的东西

- App 图标（放一张 1024×1024 PNG 到 `Assets.xcassets/AppIcon.appiconset`）
- 待办的提醒通知（UserNotifications）
- 收藏/关注某款游戏或某个仓库
- 桌面小组件（WidgetKit）展示天气与今日待办
- 把榜单缓存到本地，离线时也能看上一次的结果