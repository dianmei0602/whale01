import Foundation

struct DailyQuote: Identifiable, Hashable {
    enum Category: String, CaseIterable, Identifiable {
        case classics = "经典"
        case caution = "警世"
        case statecraft = "治国"
        case cultivation = "修身"
        case world = "海外"

        var id: String { rawValue }
    }

    let text: String
    let source: String
    let category: Category

    var id: String { source + text.prefix(12) }
}

/// 每日一语的文库。全部本地，不联网；早/午/晚三个时段各换一句，连续一个月不重复。
enum DailyQuotes {
    enum Slot: Int, CaseIterable, Identifiable {
        case morning = 0
        case noon = 1
        case evening = 2

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .morning: return "早"
            case .noon: return "午"
            case .evening: return "晚"
            }
        }

        /// 这个时段的更换时间
        var hour: Int {
            switch self {
            case .morning: return 6
            case .noon: return 12
            case .evening: return 20
            }
        }
    }

    private static let epoch = DateComponents(calendar: .current, year: 2026, month: 1, day: 1).date ?? Date()

    static var slotsPerDay: Int { Slot.allCases.count }

    /// 现在处在哪个时段：6 点前算前一天的「晚」
    static func currentSlot(now: Date = Date()) -> Slot {
        let hour = Calendar.current.component(.hour, from: now)
        if hour >= Slot.evening.hour { return .evening }
        if hour >= Slot.noon.hour { return .noon }
        if hour >= Slot.morning.hour { return .morning }
        return .evening
    }

    /// 某个时段对应的那句：按「天 × 3 + 时段」顺推，30 天（90 句）之内不重复
    static func quote(slot: Slot, now: Date = Date()) -> DailyQuote {
        guard !all.isEmpty else {
            return DailyQuote(text: "千里之行，始于足下。", source: "《道德经》", category: .cultivation)
        }

        let calendar = Calendar.current
        var day = calendar.startOfDay(for: now)
        // 凌晨还没到 6 点，算前一天的晚上那一档
        if slot == .evening, calendar.component(.hour, from: now) < Slot.morning.hour {
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }

        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: epoch), to: day).day ?? 0
        let index = days * slotsPerDay + slot.rawValue
        return all[((index % all.count) + all.count) % all.count]
    }

    /// 今天三档分别是什么
    static func todayQuotes(now: Date = Date()) -> [(slot: Slot, quote: DailyQuote)] {
        Slot.allCases.map { ($0, quote(slot: $0, now: now)) }
    }

    /// 下一次更换的时刻，用来在界面上提示
    static func nextChange(now: Date = Date()) -> Date {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: now)

        for slot in Slot.allCases {
            if let date = calendar.date(byAdding: .hour, value: slot.hour, to: day), date > now {
                return date
            }
        }
        // 都过了，就是明天早上 6 点
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: day) ?? day
        return calendar.date(byAdding: .hour, value: Slot.morning.hour, to: tomorrow) ?? tomorrow
    }

    static func quotes(in category: DailyQuote.Category) -> [DailyQuote] {
        all.filter { $0.category == category }
    }

    static let all: [DailyQuote] = [
        // 论语 · 修身
        DailyQuote(text: "学而时习之，不亦说乎？", source: "《论语·学而》", category: .cultivation),
        DailyQuote(text: "吾日三省吾身：为人谋而不忠乎？与朋友交而不信乎？传不习乎？", source: "《论语·学而》", category: .cultivation),
        DailyQuote(text: "温故而知新，可以为师矣。", source: "《论语·为政》", category: .cultivation),
        DailyQuote(text: "学而不思则罔，思而不学则殆。", source: "《论语·为政》", category: .cultivation),
        DailyQuote(text: "知之为知之，不知为不知，是知也。", source: "《论语·为政》", category: .cultivation),
        DailyQuote(text: "见贤思齐焉，见不贤而内自省也。", source: "《论语·里仁》", category: .cultivation),
        DailyQuote(text: "君子喻于义，小人喻于利。", source: "《论语·里仁》", category: .cultivation),
        DailyQuote(text: "不患人之不己知，患不知人也。", source: "《论语·学而》", category: .cultivation),
        DailyQuote(text: "敏而好学，不耻下问。", source: "《论语·公冶长》", category: .cultivation),
        DailyQuote(text: "三人行，必有我师焉。择其善者而从之，其不善者而改之。", source: "《论语·述而》", category: .cultivation),
        DailyQuote(text: "士不可以不弘毅，任重而道远。", source: "《论语·泰伯》", category: .cultivation),
        DailyQuote(text: "己所不欲，勿施于人。", source: "《论语·卫灵公》", category: .cultivation),
        DailyQuote(text: "君子求诸己，小人求诸人。", source: "《论语·卫灵公》", category: .cultivation),
        DailyQuote(text: "工欲善其事，必先利其器。", source: "《论语·卫灵公》", category: .cultivation),
        DailyQuote(text: "人无远虑，必有近忧。", source: "《论语·卫灵公》", category: .cultivation),
        DailyQuote(text: "君子和而不同，小人同而不和。", source: "《论语·子路》", category: .cultivation),
        DailyQuote(text: "欲速则不达，见小利则大事不成。", source: "《论语·子路》", category: .cultivation),
        DailyQuote(text: "岁寒，然后知松柏之后凋也。", source: "《论语·子罕》", category: .cultivation),
        DailyQuote(text: "逝者如斯夫，不舍昼夜。", source: "《论语·子罕》", category: .cultivation),
        DailyQuote(text: "知者不惑，仁者不忧，勇者不惧。", source: "《论语·子罕》", category: .cultivation),
        DailyQuote(text: "君子坦荡荡，小人长戚戚。", source: "《论语·述而》", category: .cultivation),
        DailyQuote(text: "德不孤，必有邻。", source: "《论语·里仁》", category: .cultivation),
        DailyQuote(text: "学而不厌，诲人不倦。", source: "《论语·述而》", category: .cultivation),
        DailyQuote(text: "朝闻道，夕死可矣。", source: "《论语·里仁》", category: .cultivation),

        // 大学 · 中庸
        DailyQuote(text: "大学之道，在明明德，在亲民，在止于至善。", source: "《大学》", category: .cultivation),
        DailyQuote(text: "身修而后家齐，家齐而后国治，国治而后天下平。", source: "《大学》", category: .cultivation),
        DailyQuote(text: "苟日新，日日新，又日新。", source: "《大学》", category: .cultivation),
        DailyQuote(text: "博学之，审问之，慎思之，明辨之，笃行之。", source: "《中庸》", category: .cultivation),
        DailyQuote(text: "君子素其位而行，不愿乎其外。", source: "《中庸》", category: .cultivation),
        DailyQuote(text: "凡事豫则立，不豫则废。", source: "《中庸》", category: .cultivation),

        // 道德经
        DailyQuote(text: "上善若水，水善利万物而不争。", source: "《道德经·第八章》", category: .cultivation),
        DailyQuote(text: "知人者智，自知者明。", source: "《道德经·第三十三章》", category: .cultivation),
        DailyQuote(text: "胜人者有力，自胜者强。", source: "《道德经·第三十三章》", category: .cultivation),
        DailyQuote(text: "千里之行，始于足下。", source: "《道德经·第六十四章》", category: .cultivation),
        DailyQuote(text: "天下难事，必作于易；天下大事，必作于细。", source: "《道德经·第六十三章》", category: .cultivation),
        DailyQuote(text: "祸兮福之所倚，福兮祸之所伏。", source: "《道德经·第五十八章》", category: .caution),
        DailyQuote(text: "知足不辱，知止不殆。", source: "《道德经·第四十四章》", category: .caution),
        DailyQuote(text: "大巧若拙，大辩若讷。", source: "《道德经·第四十五章》", category: .cultivation),
        DailyQuote(text: "夫唯不争，故天下莫能与之争。", source: "《道德经·第二十二章》", category: .cultivation),
        DailyQuote(text: "知者不言，言者不知。", source: "《道德经·第五十六章》", category: .caution),
        DailyQuote(text: "轻诺必寡信，多易必多难。", source: "《道德经·第六十三章》", category: .caution),

        // 孟子 · 治国
        DailyQuote(text: "天将降大任于是人也，必先苦其心志，劳其筋骨。", source: "《孟子·告子下》", category: .cultivation),
        DailyQuote(text: "富贵不能淫，贫贱不能移，威武不能屈。", source: "《孟子·滕文公下》", category: .cultivation),
        DailyQuote(text: "生于忧患，死于安乐。", source: "《孟子·告子下》", category: .caution),
        DailyQuote(text: "得道者多助，失道者寡助。", source: "《孟子·公孙丑下》", category: .statecraft),
        DailyQuote(text: "民为贵，社稷次之，君为轻。", source: "《孟子·尽心下》", category: .statecraft),
        DailyQuote(text: "老吾老，以及人之老；幼吾幼，以及人之幼。", source: "《孟子·梁惠王上》", category: .statecraft),
        DailyQuote(text: "穷则独善其身，达则兼善天下。", source: "《孟子·尽心上》", category: .cultivation),
        DailyQuote(text: "尽信书，则不如无书。", source: "《孟子·尽心下》", category: .caution),
        DailyQuote(text: "天时不如地利，地利不如人和。", source: "《孟子·公孙丑下》", category: .statecraft),

        // 史记 · 资治通鉴 · 治国
        DailyQuote(text: "天下熙熙，皆为利来；天下攘攘，皆为利往。", source: "《史记·货殖列传》", category: .caution),
        DailyQuote(text: "不鸣则已，一鸣惊人。", source: "《史记·滑稽列传》", category: .classics),
        DailyQuote(text: "桃李不言，下自成蹊。", source: "《史记·李将军列传》", category: .cultivation),
        DailyQuote(text: "运筹帷幄之中，决胜千里之外。", source: "《史记·高祖本纪》", category: .statecraft),
        DailyQuote(text: "人固有一死，或重于泰山，或轻于鸿毛。", source: "司马迁《报任安书》", category: .cultivation),
        DailyQuote(text: "前事不忘，后事之师。", source: "《战国策·赵策一》", category: .caution),
        DailyQuote(text: "兼听则明，偏信则暗。", source: "《资治通鉴·唐纪》", category: .statecraft),
        DailyQuote(text: "以铜为镜，可以正衣冠；以古为镜，可以知兴替；以人为镜，可以明得失。", source: "《旧唐书·魏徵传》", category: .statecraft),

        // 孙子兵法
        DailyQuote(text: "知己知彼，百战不殆。", source: "《孙子兵法·谋攻》", category: .statecraft),
        DailyQuote(text: "不战而屈人之兵，善之善者也。", source: "《孙子兵法·谋攻》", category: .statecraft),
        DailyQuote(text: "上兵伐谋，其次伐交，其次伐兵，其下攻城。", source: "《孙子兵法·谋攻》", category: .statecraft),
        DailyQuote(text: "故善战者，求之于势，不责于人。", source: "《孙子兵法·势》", category: .statecraft),

        // 菜根谭 · 警世
        DailyQuote(text: "宠辱不惊，闲看庭前花开花落；去留无意，漫随天外云卷云舒。", source: "《菜根谭》", category: .cultivation),
        DailyQuote(text: "路径窄处，留一步与人行；滋味浓的，减三分让人尝。", source: "《菜根谭》", category: .cultivation),
        DailyQuote(text: "待人以宽，处己以严；责人之心责己，恕己之心恕人。", source: "《菜根谭》", category: .cultivation),
        DailyQuote(text: "居逆境中，周身皆针砭药石，砥节砺行而不觉。", source: "《菜根谭》", category: .caution),

        // 曾国藩
        DailyQuote(text: "物来顺应，未来不迎，当时不杂，既过不恋。", source: "《曾国藩家书》", category: .cultivation),
        DailyQuote(text: "家俭则兴，人勤则健；能勤能俭，永不贫贱。", source: "《曾国藩家书》", category: .cultivation),
        DailyQuote(text: "不为圣贤，便为禽兽。", source: "曾国藩", category: .caution),
        DailyQuote(text: "读书之法，看、读、写、作，四者每日不可缺一。", source: "《曾国藩家书》", category: .cultivation),

        // 王阳明
        DailyQuote(text: "知是行之始，行是知之成。", source: "王阳明《传习录》", category: .cultivation),
        DailyQuote(text: "破山中贼易，破心中贼难。", source: "王阳明", category: .cultivation),
        DailyQuote(text: "心即理也，心外无理。", source: "王阳明《传习录》", category: .cultivation),

        // 周易 · 尚书 · 礼记 · 警世
        DailyQuote(text: "天行健，君子以自强不息。", source: "《周易·乾卦》", category: .cultivation),
        DailyQuote(text: "地势坤，君子以厚德载物。", source: "《周易·坤卦》", category: .cultivation),
        DailyQuote(text: "满招损，谦受益。", source: "《尚书·大禹谟》", category: .caution),
        DailyQuote(text: "玉不琢，不成器；人不学，不知道。", source: "《礼记·学记》", category: .cultivation),
        DailyQuote(text: "独学而无友，则孤陋而寡闻。", source: "《礼记·学记》", category: .cultivation),
        DailyQuote(text: "水至清则无鱼，人至察则无徒。", source: "《大戴礼记》", category: .caution),
        DailyQuote(text: "塞翁失马，焉知非福。", source: "《淮南子·人间训》", category: .caution),

        // 诫子书 · 其他修身
        DailyQuote(text: "淡泊以明志，宁静以致远。", source: "诸葛亮《诫子书》", category: .cultivation),
        DailyQuote(text: "非学无以广才，非志无以成学。", source: "诸葛亮《诫子书》", category: .cultivation),
        DailyQuote(text: "勿以恶小而为之，勿以善小而不为。", source: "刘备《遗诏敕后主》", category: .cultivation),
        DailyQuote(text: "老骥伏枥，志在千里；烈士暮年，壮心不已。", source: "曹操《龟虽寿》", category: .cultivation),
        DailyQuote(text: "位卑未敢忘忧国。", source: "陆游《病起书怀》", category: .cultivation),
        DailyQuote(text: "先天下之忧而忧，后天下之乐而乐。", source: "范仲淹《岳阳楼记》", category: .statecraft),
        DailyQuote(text: "业精于勤，荒于嬉；行成于思，毁于随。", source: "韩愈《进学解》", category: .caution),

        // 增广贤文 · 警世
        DailyQuote(text: "学如逆水行舟，不进则退。", source: "《增广贤文》", category: .caution),
        DailyQuote(text: "责人之心责己，恕己之心恕人。", source: "《增广贤文》", category: .cultivation),
        DailyQuote(text: "良言一句三冬暖，恶语伤人六月寒。", source: "《增广贤文》", category: .caution),
        DailyQuote(text: "有钱道真语，无钱语不真。", source: "《增广贤文》", category: .caution),

        // 其他经典
        DailyQuote(text: "己欲立而立人，己欲达而达人。", source: "《论语·雍也》", category: .cultivation),
        DailyQuote(text: "不义而富且贵，于我如浮云。", source: "《论语·述而》", category: .cultivation),
        DailyQuote(text: "君子食无求饱，居无求安，敏于事而慎于言。", source: "《论语·学而》", category: .cultivation),
        DailyQuote(text: "毋意，毋必，毋固，毋我。", source: "《论语·子罕》", category: .cultivation),
        DailyQuote(text: "过而不改，是谓过矣。", source: "《论语·卫灵公》", category: .caution),
        DailyQuote(text: "可与言而不与之言，失人；不可与言而与之言，失言。", source: "《论语·卫灵公》", category: .caution),
        DailyQuote(text: "名不正则言不顺，言不顺则事不成。", source: "《论语·子路》", category: .statecraft),
        DailyQuote(text: "其身正，不令而行；其身不正，虽令不从。", source: "《论语·子路》", category: .statecraft),
        DailyQuote(text: "不患寡而患不均，不患贫而患不安。", source: "《论语·季氏》", category: .statecraft),
        DailyQuote(text: "治大国若烹小鲜。", source: "《道德经·第六十章》", category: .statecraft),
        DailyQuote(text: "民之难治，以其上之有为。", source: "《道德经·第七十五章》", category: .statecraft),
        DailyQuote(text: "与时迁移，应物变化。", source: "《史记·太史公自序》", category: .statecraft),

        // 海外 · 经典与哲思
        DailyQuote(text: "未经省察的人生不值得过。", source: "苏格拉底《申辩篇》", category: .world),
        DailyQuote(text: "我唯一知道的，就是我一无所知。", source: "苏格拉底", category: .world),
        DailyQuote(text: "良好的开端是成功的一半。", source: "柏拉图", category: .world),
        DailyQuote(text: "求知是所有人的本性。", source: "亚里士多德《形而上学》", category: .world),
        DailyQuote(text: "吾爱吾师，吾更爱真理。", source: "亚里士多德", category: .world),
        DailyQuote(text: "不要浪费你的余生去猜想别人怎么想。", source: "马可·奥勒留《沉思录》", category: .world),
        DailyQuote(text: "人生并不短促，是我们把它弄短了。", source: "塞内加《论生命之短暂》", category: .world),
        DailyQuote(text: "让我们困扰的不是事情本身，而是我们对事情的看法。", source: "爱比克泰德《手册》", category: .world),
        DailyQuote(text: "知识就是力量。", source: "培根", category: .world),
        DailyQuote(text: "读书使人充实，讨论使人机敏，笔记使人准确。", source: "培根《论读书》", category: .world),
        DailyQuote(text: "我知道什么呢？", source: "蒙田《随笔集》", category: .world),
        DailyQuote(text: "我思故我在。", source: "笛卡尔《第一哲学沉思集》", category: .world),
        DailyQuote(text: "人是一根会思想的芦苇。", source: "帕斯卡《思想录》", category: .world),
        DailyQuote(text: "有两样东西越思考越觉神奇：头顶的星空与心中的道德律。", source: "康德《实践理性批判》", category: .world),
        DailyQuote(text: "人生而自由，却无往不在枷锁之中。", source: "卢梭《社会契约论》", category: .world),
        DailyQuote(text: "不笑，不哭，也不诅咒，而是要理解。", source: "斯宾诺莎《政治论》", category: .world),
        DailyQuote(text: "凡不可说的，必须保持沉默。", source: "维特根斯坦《逻辑哲学论》", category: .world),
        DailyQuote(text: "人只要努力，就难免迷误。", source: "歌德《浮士德》", category: .world),
        DailyQuote(text: "读一本好书，就像和一个高尚的人谈话。", source: "歌德", category: .world),
        DailyQuote(text: "凡是过往，皆为序章。", source: "莎士比亚《暴风雨》", category: .world),
        DailyQuote(text: "简洁是智慧的灵魂，冗长是肤浅的藻饰。", source: "莎士比亚《哈姆雷特》", category: .world),
        DailyQuote(text: "世界上最宽阔的是海洋，比海洋更宽阔的是天空，比天空更宽阔的是人的心灵。", source: "雨果《悲惨世界》", category: .world),
        DailyQuote(text: "人类的全部智慧就包含在这两个词里：等待和希望。", source: "大仲马《基督山伯爵》", category: .world),
        DailyQuote(text: "幸福的家庭都是相似的，不幸的家庭各有各的不幸。", source: "托尔斯泰《安娜·卡列尼娜》", category: .world),
        DailyQuote(text: "美将拯救世界。", source: "陀思妥耶夫斯基《白痴》", category: .world),
        DailyQuote(text: "那些杀不死我的，使我更强大。", source: "尼采《偶像的黄昏》", category: .world),
        DailyQuote(text: "一个人知道自己为什么而活，就可以忍受任何一种生活。", source: "尼采《偶像的黄昏》", category: .world),
        DailyQuote(text: "世上只有一种英雄主义，就是认清生活的真相后依然热爱生活。", source: "罗曼·罗兰《米开朗基罗传》", category: .world),
        DailyQuote(text: "在冬天的正中心，我终于发现，我身上有一个不可战胜的夏天。", source: "加缪《夏天》", category: .world),
        DailyQuote(text: "一本书必须是劈开我们内心冰封大海的斧头。", source: "卡夫卡", category: .world),
        DailyQuote(text: "一个人可以被毁灭，但不能被打败。", source: "海明威《老人与海》", category: .world),
        DailyQuote(text: "真正重要的东西，用眼睛是看不见的。", source: "圣埃克苏佩里《小王子》", category: .world),
        DailyQuote(text: "大多数人过着平静的绝望生活。", source: "梭罗《瓦尔登湖》", category: .world),
        DailyQuote(text: "自信是成功的第一秘诀。", source: "爱默生", category: .world),
        DailyQuote(text: "时间就是金钱。", source: "富兰克林", category: .world),
        DailyQuote(text: "想象力比知识更重要。", source: "爱因斯坦", category: .world),
        DailyQuote(text: "成功不是终点，失败并非末日，重要的是继续前行。", source: "丘吉尔", category: .world),
        DailyQuote(text: "生如夏花之绚烂，死如秋叶之静美。", source: "泰戈尔《飞鸟集》", category: .world),
        DailyQuote(text: "天空没有留下鸟的痕迹，但我已飞过。", source: "泰戈尔《飞鸟集》", category: .world),
        DailyQuote(text: "你的孩子不是你的孩子，他们是生命对于自身渴望的儿女。", source: "纪伯伦《先知》", category: .world),
        DailyQuote(text: "教育是改变世界最强大的武器。", source: "曼德拉", category: .world),
        DailyQuote(text: "以眼还眼，世界只会更盲目。", source: "甘地", category: .world),
        DailyQuote(text: "如果一个人不知道他出生之前的历史，他就永远是个孩子。", source: "西塞罗", category: .world),
        DailyQuote(text: "战争是政治的延续。", source: "克劳塞维茨《战争论》", category: .statecraft),
        DailyQuote(text: "我们的晚餐并非来自屠夫、酿酒师和面包师的恩惠，而是来自他们对自身利益的关切。", source: "亚当·斯密《国富论》", category: .statecraft),
        DailyQuote(text: "骄傲在败坏以先，狂心在跌倒之前。", source: "《箴言》", category: .caution)
    ]
}