# Agent Division

## Claude Code — 叙事导演

负责：

- 判断 Scene/Beat 是否真有镜头推进，而不是把事件卡换个标题。
- 检查场次标题、场景问题、phase、Beat role 与 actionLabel。
- 检查长文截断、事件归属、跨集因果和人物戏份。
- 评审 E09 与全片节奏。

本轮交付：

- 指出 `交接` 不属于六值 phase。
- 指出集级问题多为陈述句。
- 指出场次标题容易只取首事件。
- 指出 Beat 标签模板化、多事件压缩和跨集桥接风险。
- 给出首批执行建议。

执行结果：

- 20 集问题改为独立问句。
- 场次 phase 归并为起势、加压、交汇、反转、代价、余波。
- Beat actionLabel 改为按文本和事件类别生成的动词短语。
- 原文不再在 UI 中截断；每个事件拆成 2–5 个连续 Beat。

## DeepSeek Harness — 内容数据工程

负责：

- 从 `content-bundle.json` 生成 Episode → Scene → Beat。
- 保证 Beat 是事件原文的连续子串。
- 计算边患、财政、党争三线强度和行动指标。
- 生成逐年时间线、验证报告和离线总览页。

本轮交付：

- `build-narrative-data.mjs`
- `narrative-data.json`
- `action-metrics.json`
- `validation.md`
- `dashboard-sample.html`

结果：

- 20 集
- 170 场
- 1,087 Beat
- 238 / 238 事件覆盖
- 28 / 28 结构断言通过

## Codex — 集成与界面

负责：

- 合并两路结果到现有 HTML 演示。
- 建立全 20 集路由、集级进度、人物全集和行动动线页面。
- 实现逐 Beat 阅读视图与返回原位。
- 完成 iPhone 16 Pro 尺寸、长集渲染、页面设计与无横向溢出检查。

## 尚未自动解决

- 跨集 bridge 目前按章节归属处理，没有自动重复播放相邻集高潮。
- 个别场景标题仍直接采用事件标题；后续可由导演层继续细修。
- 地点层级仍是区域级推断，不能当作精确历史地图。
- 书目级来源尚未升级到卷次、篇目与页码。
