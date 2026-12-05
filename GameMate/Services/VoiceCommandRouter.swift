import Foundation

/// 实时语音里判断一句话是不是「要让 App 做事」。
/// 火山实时对话接口没有工具调用，这类句子改走本地 DeepSeek + 工具链执行。
///
/// 规则宁可多命中：多走一次本地工具链只是慢一点；
/// 漏判则会让火山模型用聊天口吻「假装」完成了操作。
enum VoiceCommandRouter {
    private static let domainKeywords = [
        // 闹钟与提醒
        "闹钟", "提醒", "叫我", "喊我", "起床", "别忘",
        // 待办、日程与定时任务
        "待办", "日程", "安排", "计划", "清单", "复盘", "任务",
        "定时", "定期", "每天", "每周", "工作日", "每月",
        // 日记与备忘
        "日记", "记一下", "记下来", "记录一下", "备忘",
        // 天气
        "天气", "气温", "下雨", "带伞", "几度", "热不热", "冷吗", "冷不冷", "风力",
        // 行情与持仓
        "股票", "股价", "大盘", "行情", "自选", "持仓", "成本价", "基金",
        "多少钱", "涨停", "跌停", "赚了", "亏了",
        // 资讯
        "新闻", "资讯", "热搜", "榜单", "排行", "头条",
        // 音乐
        "播放", "暂停", "下一首", "上一首", "音量", "声音",
        "放歌", "换一首", "来首", "听首", "想听",
        // 页面
        "打开", "切换到", "回到底部",
        // 设置
        "设置"
    ]

    /// 单独的动词也足以说明是操作，例如「取消刚才那个」
    private static let strongVerbs = [
        "取消", "撤销", "删掉", "删除", "重来", "不要了", "停止播放", "关掉"
    ]

    /// 只有同时出现时间时，这些请求词才视为指令，避免「给我讲个笑话」误判
    private static let requestVerbs = [
        "帮我", "给我", "请", "麻烦", "设置", "设个", "设一个", "定个", "定一个",
        "添加", "加一个", "创建", "安排", "记下", "记录"
    ]

    private static let timePattern = #"\d{1,2}\s*[点:：]\s*\d{0,2}|\d+\s*(分钟|小时|天)后|明天|后天|大后天|今天|今晚|明早|明晚|每天|每周|工作日|每月|上午|下午|晚上|凌晨|睡前"#

    static func shouldRoute(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return false }

        if domainKeywords.contains(where: { trimmed.contains($0) }) { return true }
        if strongVerbs.contains(where: { trimmed.contains($0) }) { return true }
        if hasTime(trimmed), requestVerbs.contains(where: { trimmed.contains($0) }) { return true }
        return false
    }

    private static func hasTime(_ text: String) -> Bool {
        text.range(of: timePattern, options: .regularExpression) != nil
    }
}