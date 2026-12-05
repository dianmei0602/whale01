# 鲸鱼（GameMate）

一个用 SwiftUI 写的 iOS 单机 App：待办、天气、游戏新闻、大模型资讯、英伟达新闻、GitHub 热榜、手游免费/畅销榜、Steam 畅销榜、微博与知乎热搜、语音 AI 助手，以及播放手机里的音乐。除 AI 助手需要自备 DeepSeek Key 外，其余数据都来自公开免费接口，不需要注册任何东西。

## 当前交接入口

- 长期远端：[dianmei0602/whale01](https://github.com/dianmei0602/whale01)
- 当前开发分支：[refactor/view-splits](https://github.com/dianmei0602/whale01/tree/refactor/view-splits)
- 完整交接记录：[docs/HANDOFF_2026-12-05.md](docs/HANDOFF_2026-12-05.md)
- 当前测试 IPA：[GitHub 预发布页](https://github.com/dianmei0602/whale01/releases/tag/gamemate-chat-scroll-2026-12-05)

旧地址 `winbot001/GameMate` 仍作为历史远端保留，但当前账号没有写权限；后续开发以 `whale01/refactor/view-splits` 为准。

## 功能一览

| 页签 | 内容 | 数据来源 |
| --- | --- | --- |
| 今天 | 今日天气、今日待办、新闻/游戏速览、迷你播放器（点开是完整播放页，含本地导入音频） | 汇总自下面各接口 + MediaPlayer / AVAudioPlayer |
| 足迹 | 待办（优先级、截止时间、完成、删除）与日记（按日期倒序），两者都支持语音输入 | 本地 JSON（Application Support）+ 系统 Speech 框架 |
| 发现 | 游戏资讯/畅销榜/Steam、AI 科技资讯、微博与知乎热搜、股市行情（大盘动向、快讯、个股资料；一条 chip 栏切换 5 个来源）；英文内容可一键翻译 | GameSpot / PC Gamer / RPS 的 RSS；量子位 RSS；iTunes RSS（genre 6014）；Steam `featuredcategories`；微博 `ajax/side/hotSearch`；知乎 `api.zhihu.com/topstory/hot-lists`；新浪财经滚动接口；东方财富 F10 个股资料；翻译走 DeepSeek |
| 鲸鱼 | 仿微信的语音/文字对话，能查天气、定位、资讯、榜单，也能记待办 | DeepSeek `chat/completions` + 本地工具调用（function calling） |

音乐没有单独页签：首页底部有迷你播放器，点一下打开完整播放页（资料库里已下载的歌曲，或从「文件」导入的 mp3/flac）。GitHub 也不在发现页单独列出——想看得问助手，它会调 `get_rankings`。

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

## 没有 Mac：Codemagic 出 IPA

GitHub Actions 的 macOS 分钟数用完后会卡在「账户有未付款项」——注意这卡的是 **Actions 的构建额度**，不是仓库本身。所以最省事的路线是：**代码继续留在 GitHub，只把编译这一步换给 Codemagic 的 Mac 机器**，一行 git 都不用敲。

`codemagic.yaml` 已经写好，分两个工作流：

| 工作流 | 干什么 | 触发 |
| --- | --- | --- |
| `ios-ipa` | 跑单元测试 → 编真机 Release 包 → 打成 `GameMate.ipa`（不签名） | push 到 `main` 或 `refactor/view-splits` |
| `preview` | 编模拟器包 → 逐页截图（四个页签 + 发现页各来源 + 播放器 + 日记） | 手动 |

不签名是故意的：装到真机上由 Sideloadly 用你自己的 Apple ID 重签。

### 路线 A（推荐）：直接用现有的 GitHub 仓库

1. 打开 https://codemagic.io，用 **GitHub** 账号登录并授权（只要求读仓库 + 注册 webhook 的权限）。
2. **Add application** → 选 GitHub → 选中 `dianmei0602/whale01` → 框架选 **Flutter/Other → iOS**。
3. Codemagic 会自动读取仓库根目录的 `codemagic.yaml`，工作流列表里出现 `ios-ipa` 和 `preview`。
4. 分支选择 `refactor/view-splits`，点 `ios-ipa` 的 **Start new build**，约 5 分钟出包，在构建页面的 **Artifacts** 里下载 `GameMate.ipa`。

### 路线 B：代码搬到 Bitbucket 私有仓库

GitLab.com 目前对部分地区限制注册，官方引导的极狐页面又是 404，那就换 Bitbucket——Codemagic 同样原生支持。

1. 打开 https://bitbucket.org 注册，新建 **Repository**，勾掉「Private repository」（即保持 **Private**），**不要**勾「Include a README?」。
2. 生成 App password：右上角头像 › **Personal settings** › **App passwords** › **Create app password**，权限至少勾 `Repositories: Read`、`Repositories: Write`。
3. 把本地代码推上去（用户名填 Bitbucket 用户名，密码填刚才那个 app password）：

```powershell
cd D:\ai_work\claude\GameMate
```
```powershell
git remote add bitbucket "https://bitbucket.org/你的用户名/你的仓库名.git"
```
```powershell
git push -u bitbucket main
```

4. Codemagic 登录时改用 **Bitbucket** 账号授权，后面和路线 A 第 2–4 步一样。

> 仓库名建议用全小写（Bitbucket 对大小写不敏感，`GameMate` 和 `gamemate` 可能撞车）。
>
> 如果不想让代码同时留在 GitHub，把它改成 private 或删掉即可；这一步我没有动，需要你自己操作。

免费额度大约是**每月 500 分钟**（macOS M2 机器，具体以 Codemagic 官网当时的价格页为准），一次完整构建约 5 分钟、截图工作流约 7 分钟，够用几十次。

### 补充：想顺带跑 AI 助手端到端测试

`ios-ipa` 里没有接 DeepSeek，因为 Key 不该跟着仓库走。如果要在 Codemagic 上验证助手，在 Codemagic **Environment variables** 里加一组名为 `secrets` 的变量（`DEEPSEEK_KEY`、`TAVILY_KEY`，勾上 secure），再在 `codemagic.yaml` 的 `ios-ipa` 工作流里加 `groups: [secrets]` 和一个 `simctl launch -askAssistant` 的步骤——日常出包不需要，跳过即可。

## 常见改动位置

| 想改什么 | 改哪里 |
| --- | --- |
| App 显示名、Bundle ID | `GameMate.xcodeproj` 的 target 设置，或 `project.yml` |
| 默认城市 | 首次启动不设默认城市，用户在设置里搜索选择；逻辑在 `SettingsStore` |
| 游戏新闻源的 RSS | `GameMate/Services/NewsService.swift` 的 `gameFeeds` |
| 大模型资讯关键词 | App 内「设置 › 大模型资讯」，或 `SettingsStore` 默认值 |
| App Store 榜单区域 | App 内「设置 › 榜单区域」 |
| 配色 | `GameMate/Core/Theme.swift` |
| 待办存储位置 | `GameMate/Services/TodoStore.swift` |

## AI 助手怎么用

1. 去 platform.deepseek.com 注册并创建一个 API Key
2. 想让它能联网搜索，再去 tavily.com 建一个 Key（每月 1000 次免费）
3. App 内「设置 › AI 助手」粘贴两个 Key → 保存 → 点「测试连接」确认 DeepSeek 那个可用
4. 回到「助手」页签，直接打字，或者点输入框左边的麦克风说话

助手可调用的工具：

| 工具 | 能干什么 |
| --- | --- |
| `web_search` | 联网搜索（Tavily）。新闻、价格、产品发布这类问题都走这里 |
| `fetch_url` | 读网页正文，搜索摘要不够细时用 |
| `get_weather` | 任意城市或默认城市的天气、体感、空气质量和三天预报 |
| `get_my_location` | 当前经纬度（需要定位权限） |
| `get_news` | 游戏新闻 / 大模型资讯 / 英伟达新闻 |
| `get_rankings` | GitHub、手游免费榜、手游畅销榜、Steam、微博、知乎 |
| `remember` | 记住用户偏好，下次对话自动带上 |
| `manage_todos` | 查看待办、新增待办 |

Key 存在 iOS Keychain（`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`），不写进代码、不进 git、不同步 iCloud。语音用系统 Speech 框架，识别和播报都在本机完成，不上传音频。

对话会存到 `Application Support/assistant_chat.json`（保留最近 100 条），重启 App 还在。助手说「记住…」时写进 `assistant_memory.json`，下次请求自动拼进 system prompt；设置页能看到它记住了什么，也能一键清除。注意只恢复对话文字，不恢复当时的工具结果——旧数据放久了会过时。

模型固定为 `deepseek-flash`（`/models` 里列出的显式 id；旧的 `deepseek-chat` 仍可用但会被路由到同一个模型）。可用性已经用真实 key 验证过：工具调用往返、`content: null` 的 assistant 消息、`tool` 结果回传都能正常拿到回答。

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

- 桌面小组件（WidgetKit）展示天气与今日待办
- 待办的提醒通知（UserNotifications）
- 收藏/关注某款游戏或某个仓库
- 把榜单缓存到本地，离线时也能看上一次的结果
