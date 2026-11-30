import Foundation

/// 实时语音里判断一句话是不是「要让 App 做事」。
/// 火山实时对话接口没有工具调用，这类句子改走本地 DeepSeek + 工具链执行。
enum VoiceCommandRouter {
    private static let directCommands = [
        // 闹钟
        "设个闹钟", "设置闹钟", "定个闹钟", "设一个闹钟", "定一个闹钟", "帮我设个闹钟",
        "提醒我", "提醒一下", "叫我起床", "取消闹钟", "关掉闹钟", "删掉闹钟",
        "取消所有闹钟", "有哪些闹钟",
        // 待办与日记
        "添加待办", "加个待办", "加一条待办", "记个待办", "存为待办", "待办里加",
        "记到日记", "记一段日记", "写日记", "写一段日记", "日记里记", "记录到日记",
        "记到今天的日记", "帮我记", "记一下", "记下来", "记录一下",
        // 定时任务
        "定时任务", "定期任务", "我的定时任务", "有哪些定时任务", "取消定时", "删除定时",
        "每天早上", "每天晚上", "每天早晨", "每天中午", "每天下午",
        "每周一", "每周二", "每周三", "每周四", "每周五", "每周六", "每周日", "每周天",
        "工作日提醒", "每天提醒", "每天早上复盘", "每天晚上复盘",
        "早晨推荐新闻", "每天推荐新闻",
        // 行情与持仓
        "股价", "大盘", "行情", "持仓", "成本价", "加仓", "减仓", "清仓", "查一下股票", "查股票",
        // 天气与新闻
        "查天气", "天气怎么样", "外面天气", "会下雨", "推荐新闻", "今天新闻", "新闻头条",
        // 音乐与页面
        "打开股市", "打开行情", "打开发现", "打开足迹", "打开今天", "打开对话",
        "播放音乐", "暂停音乐", "继续播放", "暂停一下", "下一首", "上一首",
        "放首歌", "来首歌", "换一首", "大点声", "小点声"
    ]

    private static let nounHints = ["闹钟", "待办", "日记", "定时任务", "定期任务", "日程", "提醒"]
    private static let actionHints = [
        "帮我", "给我", "设置", "设个", "设一个", "定个", "定一个", "添加", "加一个",
        "记下", "记录", "创建", "安排", "取消", "删掉", "删除", "提醒"
    ]

    static func shouldRoute(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return false }
        if directCommands.contains(where: { trimmed.contains($0) }) { return true }
        if nounHints.contains(where: { trimmed.contains($0) }),
           actionHints.contains(where: { trimmed.contains($0) }) {
            return true
        }
        return false
    }
}