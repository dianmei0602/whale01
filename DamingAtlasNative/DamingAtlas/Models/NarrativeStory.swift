import Foundation

enum StoryPhase: String, CaseIterable, Hashable {
    case opening = "起势"
    case pressure = "加压"
    case crossing = "交汇"
    case reversal = "反转"
    case cost = "代价"
    case aftermath = "余波"

    static func forScene(index: Int, count: Int) -> StoryPhase {
        if index == 0 { return .opening }
        if index == count - 1 { return .aftermath }
        if index == count - 2 { return .cost }
        if index == count - 3 { return .reversal }
        if index < Int(ceil(Double(count) / 2.0)) { return .pressure }
        return .crossing
    }
}

struct ReaderBeat: Identifiable, Hashable {
    let id: String
    let sceneID: String
    let sceneTitle: String
    let sceneNo: Int
    let phase: StoryPhase
    let event: NarrativeEvent
    let beat: NarrativeBeat
    let globalIndex: Int
    let total: Int
}

extension NarrativeEpisode {
    var allEvents: [NarrativeEvent] {
        scenes.flatMap(\.events)
    }

    var flattenedBeats: [ReaderBeat] {
        var result: [ReaderBeat] = []
        for (sceneIndex, scene) in scenes.enumerated() {
            let phase = StoryPhase.forScene(index: sceneIndex, count: scenes.count)
            for event in scene.events {
                for beat in event.beats {
                    result.append(
                        ReaderBeat(
                            id: beat.id,
                            sceneID: scene.id,
                            sceneTitle: scene.title,
                            sceneNo: scene.no,
                            phase: phase,
                            event: event,
                            beat: beat,
                            globalIndex: result.count,
                            total: stats.beats
                        )
                    )
                }
            }
        }
        return result
    }

    var question: String {
        EpisodeQuestions.all.indices.contains(no - 1)
            ? EpisodeQuestions.all[no - 1]
            : "这一刻，谁必须作出不能回头的选择？"
    }

    var estimatedMinutes: Int {
        max(1, Int((Double(allEvents.reduce(0) { $0 + $1.textLength }) / 420.0).rounded()))
    }
}

enum EpisodeQuestions {
    static let all: [String] = [
        "一支求生起事的队伍，怎样变成能收税、能派役的王朝？",
        "长江只能有一个主人，朱元璋为什么能赢下决战？",
        "新朝怎样把人、兵和钱重新写进账册？",
        "废掉丞相之后，谁来承接皇帝的权力？",
        "削藩为何反而把兵权推回藩王手里？",
        "皇帝亲自守边，能补上被拆掉的功臣与藩王吗？",
        "收缩海外工程省下的钱，去了哪里？",
        "一支久未整训的大军，为什么被一个内官推上绝路？",
        "皇帝被俘后，谁有权替一座城决定存亡？",
        "夺门后的朝廷，怎样把皇权交给身边人？",
        "没有强人的修补，能撑住不断扩大的账吗？",
        "皇帝绕过外朝，会把国家带向哪里？",
        "一场礼制之争，为什么变成几十年党争？",
        "海禁、私贸与倭患，刀从哪里来？",
        "一条鞭与开关，为什么成了唯一真正有效的应对？",
        "张居正死后，留下的银额为什么反而更容易被加派？",
        "一个边地政权怎样在明朝的账册外长大？",
        "厂卫与党争合流后，谁还能替国家担责？",
        "每一次救急的加派，为什么把王朝推得更近煤山？",
        "北京已失，南明还能靠什么维持一个朝廷？"
    ]
}

func actionLabel(for beat: NarrativeBeat, event: NarrativeEvent) -> String {
    if beat.beatIndex == beat.beatCount { return "危机移交" }
    if beat.text.range(of: #"粮|税|赋|银|钞|饷|漕|仓|户部|太仓"#, options: .regularExpression) != nil {
        return "钱粮承压"
    }
    if beat.text.range(of: #"战|攻|围|败|守|退|骑|军|兵"#, options: .regularExpression) != nil {
        return "军情逼近"
    }
    if beat.text.range(of: #"杀|斩|死|诛|狱|籍没|杖|罢|贬"#, options: .regularExpression) != nil {
        return "生死立判"
    }
    if beat.text.range(of: #"诏|命|谕|立|废|封|册|议礼"#, options: .regularExpression) != nil {
        return "名分落笔"
    }
    if beat.text.range(of: #"于是|此后|随即|然而|但|却|反"#, options: .regularExpression) != nil {
        return "局面转向"
    }
    let categoryLabels: [String: String] = [
        "外交": "贡市生变",
        "制度": "制度落笔",
        "财政": "财政收紧",
        "战役": "战局推进",
        "政变": "权力易手",
        "人事": "人事翻面",
        "宫斗": "宫闱加压",
        "疑案": "疑云加深",
        "暗杀": "生死立判",
        "造反": "乱局扩散"
    ]
    if beat.beatIndex == 1 { return categoryLabels[event.cat] ?? "局势铺开" }
    return beat.beatIndex <= beat.beatCount / 2 ? "压力累积" : "后果扩散"
}
