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
    /// 每半小时换一句
    static let slotMinutes = 30
    static let slotsPerDay = 24 * 60 / slotMinutes

    private static let epoch = DateComponents(calendar: .current, year: 2026, month: 1, day: 1).date ?? Date()

    /// 从起点算起，现在是第几个半小时
    static func slotIndex(now: Date = Date(), calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: epoch)
        let minutes = Int(now.timeIntervalSince(start) / 60)
        return max(0, minutes / slotMinutes)
    }

    /// 当前这一档的句子：按顺序轮转，文库用尽才会回到开头
    static func quote(now: Date = Date()) -> DailyQuote {
        guard !all.isEmpty else {
            return DailyQuote(text: "千里之行，始于足下。", source: "《道德经》", category: .cultivation)
        }
        let index = slotIndex(now: now) % all.count
        return all[index]
    }

    /// 下一次更换的时刻：整点或半点
    static func nextChange(now: Date = Date()) -> Date {
        let calendar = Calendar.current
        let seconds = Double(slotMinutes * 60)
        let start = calendar.startOfDay(for: epoch)
        let elapsed = now.timeIntervalSince(start)
        let next = (floor(elapsed / seconds) + 1) * seconds
        return start.addingTimeInterval(next)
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
        DailyQuote(text: "君子周而不比，小人比而不周。", source: "《论语·为政》", category: .cultivation),
        DailyQuote(text: "君子欲讷于言而敏于行。", source: "《论语·里仁》", category: .cultivation),
        DailyQuote(text: "巧言令色，鲜矣仁。", source: "《论语·学而》", category: .caution),
        DailyQuote(text: "不愤不启，不悱不发。", source: "《论语·述而》", category: .cultivation),
        DailyQuote(text: "君子耻其言而过其行。", source: "《论语·宪问》", category: .cultivation),
        DailyQuote(text: "躬自厚而薄责于人，则远怨矣。", source: "《论语·卫灵公》", category: .cultivation),
        DailyQuote(text: "居处恭，执事敬，与人忠。", source: "《论语·子路》", category: .cultivation),
        DailyQuote(text: "多闻阙疑，慎言其余，则寡尤。", source: "《论语·为政》", category: .cultivation),
        DailyQuote(text: "君子成人之美，不成人之恶。", source: "《论语·颜渊》", category: .cultivation),
        DailyQuote(text: "老者安之，朋友信之，少者怀之。", source: "《论语·公冶长》", category: .statecraft),
        DailyQuote(text: "质胜文则野，文胜质则史。文质彬彬，然后君子。", source: "《论语·雍也》", category: .cultivation),
        DailyQuote(text: "知者乐水，仁者乐山。", source: "《论语·雍也》", category: .cultivation),
        DailyQuote(text: "发愤忘食，乐以忘忧。", source: "《论语·述而》", category: .cultivation),
        DailyQuote(text: "君子不以言举人，不以人废言。", source: "《论语·卫灵公》", category: .statecraft),
        DailyQuote(text: "小不忍则乱大谋。", source: "《论语·卫灵公》", category: .caution),
        DailyQuote(text: "当仁，不让于师。", source: "《论语·卫灵公》", category: .cultivation),
        DailyQuote(text: "有教无类。", source: "《论语·卫灵公》", category: .cultivation),
        DailyQuote(text: "不迁怒，不贰过。", source: "《论语·雍也》", category: .cultivation),
        DailyQuote(text: "三军可夺帅也，匹夫不可夺志也。", source: "《论语·子罕》", category: .cultivation),
        DailyQuote(text: "君子固穷，小人穷斯滥矣。", source: "《论语·卫灵公》", category: .caution),
        DailyQuote(text: "道可道，非常道。", source: "《道德经·第一章》", category: .classics),
        DailyQuote(text: "祸莫大于不知足。", source: "《道德经·第四十六章》", category: .caution),
        DailyQuote(text: "少则得，多则惑。", source: "《道德经·第二十二章》", category: .caution),
        DailyQuote(text: "曲则全，枉则直。", source: "《道德经·第二十二章》", category: .cultivation),
        DailyQuote(text: "飘风不终朝，骤雨不终日。", source: "《道德经·第二十三章》", category: .caution),
        DailyQuote(text: "企者不立，跨者不行。", source: "《道德经·第二十四章》", category: .caution),
        DailyQuote(text: "自见者不明，自是者不彰。", source: "《道德经·第二十四章》", category: .caution),
        DailyQuote(text: "江海所以能为百谷王者，以其善下之。", source: "《道德经·第六十六章》", category: .statecraft),
        DailyQuote(text: "天下莫柔弱于水，而攻坚强者莫之能胜。", source: "《道德经·第七十八章》", category: .classics),
        DailyQuote(text: "为学日益，为道日损。", source: "《道德经·第四十八章》", category: .cultivation),
        DailyQuote(text: "大音希声，大象无形。", source: "《道德经·第四十一章》", category: .classics),
        DailyQuote(text: "万物负阴而抱阳，冲气以为和。", source: "《道德经·第四十二章》", category: .classics),
        DailyQuote(text: "如切如磋，如琢如磨。", source: "《诗经·卫风·淇奥》", category: .cultivation),
        DailyQuote(text: "蒹葭苍苍，白露为霜。", source: "《诗经·秦风·蒹葭》", category: .classics),
        DailyQuote(text: "桃之夭夭，灼灼其华。", source: "《诗经·周南·桃夭》", category: .classics),
        DailyQuote(text: "投我以木桃，报之以琼瑶。", source: "《诗经·卫风·木瓜》", category: .cultivation),
        DailyQuote(text: "知我者，谓我心忧；不知我者，谓我何求。", source: "《诗经·王风·黍离》", category: .classics),
        DailyQuote(text: "靡不有初，鲜克有终。", source: "《诗经·大雅·荡》", category: .caution),
        DailyQuote(text: "高山仰止，景行行止。", source: "《诗经·小雅·车舝》", category: .cultivation),
        DailyQuote(text: "一日不见，如三秋兮。", source: "《诗经·王风·采葛》", category: .classics),
        DailyQuote(text: "吾生也有涯，而知也无涯。", source: "《庄子·养生主》", category: .classics),
        DailyQuote(text: "相濡以沫，不如相忘于江湖。", source: "《庄子·大宗师》", category: .classics),
        DailyQuote(text: "井蛙不可语于海，夏虫不可语于冰。", source: "《庄子·秋水》", category: .caution),
        DailyQuote(text: "君子之交淡如水，小人之交甘若醴。", source: "《庄子·山木》", category: .cultivation),
        DailyQuote(text: "人生天地之间，若白驹过隙，忽然而已。", source: "《庄子·知北游》", category: .classics),
        DailyQuote(text: "至人无己，神人无功，圣人无名。", source: "《庄子·逍遥游》", category: .classics),
        DailyQuote(text: "用心若镜，不将不迎。", source: "《庄子·应帝王》", category: .cultivation),
        DailyQuote(text: "不积跬步，无以至千里。", source: "《荀子·劝学》", category: .cultivation),
        DailyQuote(text: "锲而舍之，朽木不折；锲而不舍，金石可镂。", source: "《荀子·劝学》", category: .cultivation),
        DailyQuote(text: "青，取之于蓝，而青于蓝。", source: "《荀子·劝学》", category: .cultivation),
        DailyQuote(text: "君子博学而日参省乎己，则知明而行无过矣。", source: "《荀子·劝学》", category: .cultivation),
        DailyQuote(text: "天行有常，不为尧存，不为桀亡。", source: "《荀子·天论》", category: .classics),
        DailyQuote(text: "赠人以言，重于金石珠玉。", source: "《荀子·非相》", category: .cultivation),
        DailyQuote(text: "人有不为也，而后可以有为。", source: "《孟子·离娄下》", category: .cultivation),
        DailyQuote(text: "爱人者，人恒爱之；敬人者，人恒敬之。", source: "《孟子·离娄下》", category: .cultivation),
        DailyQuote(text: "人皆可以为尧舜。", source: "《孟子·告子下》", category: .cultivation),
        DailyQuote(text: "得天下英才而教育之，三乐也。", source: "《孟子·尽心上》", category: .cultivation),
        DailyQuote(text: "大人者，不失其赤子之心者也。", source: "《孟子·离娄下》", category: .cultivation),
        DailyQuote(text: "以力服人者，非心服也；以德服人者，中心悦而诚服也。", source: "《孟子·公孙丑上》", category: .statecraft),
        DailyQuote(text: "乐民之乐者，民亦乐其乐；忧民之忧者，民亦忧其忧。", source: "《孟子·梁惠王下》", category: .statecraft),
        DailyQuote(text: "省刑罚，薄税敛。", source: "《孟子·梁惠王上》", category: .statecraft),
        DailyQuote(text: "知止而后有定，定而后能静。", source: "《大学》", category: .cultivation),
        DailyQuote(text: "物有本末，事有终始，知所先后，则近道矣。", source: "《大学》", category: .cultivation),
        DailyQuote(text: "富润屋，德润身。", source: "《大学》", category: .cultivation),
        DailyQuote(text: "君子必慎其独也。", source: "《大学》", category: .cultivation),
        DailyQuote(text: "君子之道，暗然而日章。", source: "《中庸》", category: .cultivation),
        DailyQuote(text: "人一能之，己百之；人十能之，己千之。", source: "《中庸》", category: .cultivation),
        DailyQuote(text: "诚者，天之道也；诚之者，人之道也。", source: "《中庸》", category: .cultivation),
        DailyQuote(text: "喜怒哀乐之未发，谓之中；发而皆中节，谓之和。", source: "《中庸》", category: .cultivation),
        DailyQuote(text: "燕雀安知鸿鹄之志哉。", source: "《史记·陈涉世家》", category: .statecraft),
        DailyQuote(text: "王侯将相宁有种乎。", source: "《史记·陈涉世家》", category: .statecraft),
        DailyQuote(text: "大风起兮云飞扬。", source: "刘邦《大风歌》", category: .classics),
        DailyQuote(text: "千人之诺诺，不如一士之谔谔。", source: "《史记·商君列传》", category: .statecraft),
        DailyQuote(text: "仓廪实而知礼节，衣食足而知荣辱。", source: "《史记·管晏列传》", category: .statecraft),
        DailyQuote(text: "良药苦口利于病，忠言逆耳利于行。", source: "《史记·留侯世家》", category: .caution),
        DailyQuote(text: "智者千虑，必有一失；愚者千虑，必有一得。", source: "《史记·淮阴侯列传》", category: .caution),
        DailyQuote(text: "当断不断，反受其乱。", source: "《史记·春申君列传》", category: .caution),
        DailyQuote(text: "临渊羡鱼，不如退而结网。", source: "《汉书·董仲舒传》", category: .cultivation),
        DailyQuote(text: "失之东隅，收之桑榆。", source: "《后汉书·冯异传》", category: .caution),
        DailyQuote(text: "有志者事竟成。", source: "《后汉书·耿弇传》", category: .cultivation),
        DailyQuote(text: "疾风知劲草。", source: "《后汉书·王霸传》", category: .caution),
        DailyQuote(text: "精诚所至，金石为开。", source: "《后汉书·广陵思王荆传》", category: .cultivation),
        DailyQuote(text: "长风破浪会有时，直挂云帆济沧海。", source: "李白《行路难》", category: .classics),
        DailyQuote(text: "天生我材必有用，千金散尽还复来。", source: "李白《将进酒》", category: .classics),
        DailyQuote(text: "安能摧眉折腰事权贵，使我不得开心颜。", source: "李白《梦游天姥吟留别》", category: .classics),
        DailyQuote(text: "举杯邀明月，对影成三人。", source: "李白《月下独酌》", category: .classics),
        DailyQuote(text: "会当凌绝顶，一览众山小。", source: "杜甫《望岳》", category: .classics),
        DailyQuote(text: "读书破万卷，下笔如有神。", source: "杜甫《奉赠韦左丞丈二十二韵》", category: .cultivation),
        DailyQuote(text: "随风潜入夜，润物细无声。", source: "杜甫《春夜喜雨》", category: .classics),
        DailyQuote(text: "无边落木萧萧下，不尽长江滚滚来。", source: "杜甫《登高》", category: .classics),
        DailyQuote(text: "露从今夜白，月是故乡明。", source: "杜甫《月夜忆舍弟》", category: .classics),
        DailyQuote(text: "出师未捷身先死，长使英雄泪满襟。", source: "杜甫《蜀相》", category: .classics),
        DailyQuote(text: "沉舟侧畔千帆过，病树前头万木春。", source: "刘禹锡《酬乐天扬州初逢席上见赠》", category: .classics),
        DailyQuote(text: "山不在高，有仙则名；水不在深，有龙则灵。", source: "刘禹锡《陋室铭》", category: .cultivation),
        DailyQuote(text: "千淘万漉虽辛苦，吹尽狂沙始到金。", source: "刘禹锡《浪淘沙》", category: .cultivation),
        DailyQuote(text: "莫道桑榆晚，为霞尚满天。", source: "刘禹锡《酬乐天咏老见示》", category: .classics),
        DailyQuote(text: "不畏浮云遮望眼，自缘身在最高层。", source: "王安石《登飞来峰》", category: .classics),
        DailyQuote(text: "纸上得来终觉浅，绝知此事要躬行。", source: "陆游《冬夜读书示子聿》", category: .cultivation),
        DailyQuote(text: "山重水复疑无路，柳暗花明又一村。", source: "陆游《游山西村》", category: .classics),
        DailyQuote(text: "王师北定中原日，家祭无忘告乃翁。", source: "陆游《示儿》", category: .statecraft),
        DailyQuote(text: "人生自古谁无死，留取丹心照汗青。", source: "文天祥《过零丁洋》", category: .statecraft),
        DailyQuote(text: "粉身碎骨浑不怕，要留清白在人间。", source: "于谦《石灰吟》", category: .cultivation),
        DailyQuote(text: "不要人夸颜色好，只留清气满乾坤。", source: "王冕《墨梅》", category: .cultivation),
        DailyQuote(text: "咬定青山不放松，立根原在破岩中。", source: "郑燮《竹石》", category: .cultivation),
        DailyQuote(text: "落红不是无情物，化作春泥更护花。", source: "龚自珍《己亥杂诗》", category: .classics),
        DailyQuote(text: "我劝天公重抖擞，不拘一格降人才。", source: "龚自珍《己亥杂诗》", category: .statecraft),
        DailyQuote(text: "苟利国家生死以，岂因祸福避趋之。", source: "林则徐《赴戍登程口占示家人》", category: .statecraft),
        DailyQuote(text: "海内存知己，天涯若比邻。", source: "王勃《送杜少府之任蜀州》", category: .classics),
        DailyQuote(text: "落霞与孤鹜齐飞，秋水共长天一色。", source: "王勃《滕王阁序》", category: .classics),
        DailyQuote(text: "欲穷千里目，更上一层楼。", source: "王之涣《登鹳雀楼》", category: .classics),
        DailyQuote(text: "大漠孤烟直，长河落日圆。", source: "王维《使至塞上》", category: .classics),
        DailyQuote(text: "行到水穷处，坐看云起时。", source: "王维《终南别业》", category: .classics),
        DailyQuote(text: "明月松间照，清泉石上流。", source: "王维《山居秋暝》", category: .classics),
        DailyQuote(text: "劝君更尽一杯酒，西出阳关无故人。", source: "王维《送元二使安西》", category: .classics),
        DailyQuote(text: "独在异乡为异客，每逢佳节倍思亲。", source: "王维《九月九日忆山东兄弟》", category: .classics),
        DailyQuote(text: "野火烧不尽，春风吹又生。", source: "白居易《赋得古原草送别》", category: .classics),
        DailyQuote(text: "同是天涯沦落人，相逢何必曾相识。", source: "白居易《琵琶行》", category: .classics),
        DailyQuote(text: "文章合为时而著，歌诗合为事而作。", source: "白居易《与元九书》", category: .classics),
        DailyQuote(text: "春蚕到死丝方尽，蜡炬成灰泪始干。", source: "李商隐《无题》", category: .classics),
        DailyQuote(text: "身无彩凤双飞翼，心有灵犀一点通。", source: "李商隐《无题》", category: .classics),
        DailyQuote(text: "停车坐爱枫林晚，霜叶红于二月花。", source: "杜牧《山行》", category: .classics),
        DailyQuote(text: "商女不知亡国恨，隔江犹唱后庭花。", source: "杜牧《泊秦淮》", category: .caution),
        DailyQuote(text: "但愿人长久，千里共婵娟。", source: "苏轼《水调歌头》", category: .classics),
        DailyQuote(text: "竹杖芒鞋轻胜马，谁怕？一蓑烟雨任平生。", source: "苏轼《定风波》", category: .classics),
        DailyQuote(text: "腹有诗书气自华。", source: "苏轼《和董传留别》", category: .cultivation),
        DailyQuote(text: "黄沙百战穿金甲，不破楼兰终不还。", source: "王昌龄《从军行》", category: .statecraft),
        DailyQuote(text: "洛阳亲友如相问，一片冰心在玉壶。", source: "王昌龄《芙蓉楼送辛渐》", category: .classics),
        DailyQuote(text: "醉卧沙场君莫笑，古来征战几人回。", source: "王翰《凉州词》", category: .classics),
        DailyQuote(text: "路漫漫其修远兮，吾将上下而求索。", source: "屈原《离骚》", category: .classics),
        DailyQuote(text: "亦余心之所善兮，虽九死其犹未悔。", source: "屈原《离骚》", category: .classics),
        DailyQuote(text: "举世皆浊我独清，众人皆醉我独醒。", source: "《楚辞·渔父》", category: .caution),
        DailyQuote(text: "尺有所短，寸有所长。", source: "《楚辞·卜居》", category: .caution),
        DailyQuote(text: "风声雨声读书声声声入耳，家事国事天下事事事关心。", source: "顾宪成", category: .statecraft),
        DailyQuote(text: "天下兴亡，匹夫有责。", source: "顾炎武《日知录》", category: .statecraft),
        DailyQuote(text: "为天地立心，为生民立命，为往圣继绝学，为万世开太平。", source: "张载", category: .statecraft),
        DailyQuote(text: "问渠那得清如许？为有源头活水来。", source: "朱熹《观书有感》", category: .cultivation),
        DailyQuote(text: "等闲识得东风面，万紫千红总是春。", source: "朱熹《春日》", category: .classics),
        DailyQuote(text: "少年易老学难成，一寸光阴不可轻。", source: "朱熹《偶成》", category: .caution),
        DailyQuote(text: "读书之法，在循序而渐进，熟读而精思。", source: "朱熹", category: .cultivation),
        DailyQuote(text: "小疑则小进，大疑则大进。", source: "陆九渊", category: .cultivation),
        DailyQuote(text: "采菊东篱下，悠然见南山。", source: "陶渊明《饮酒》", category: .classics),
        DailyQuote(text: "盛年不重来，一日难再晨。", source: "陶渊明《杂诗》", category: .caution),
        DailyQuote(text: "好读书，不求甚解。", source: "陶渊明《五柳先生传》", category: .cultivation),
        DailyQuote(text: "不戚戚于贫贱，不汲汲于富贵。", source: "陶渊明《五柳先生传》", category: .cultivation),
        DailyQuote(text: "咬得菜根，百事可做。", source: "《菜根谭》", category: .cultivation),
        DailyQuote(text: "交友须带三分侠气，做人要存一点素心。", source: "《菜根谭》", category: .cultivation),
        DailyQuote(text: "处世让一步为高，退步即进步的张本。", source: "《菜根谭》", category: .cultivation),
        DailyQuote(text: "施恩勿念，受恩勿忘。", source: "《菜根谭》", category: .cultivation),
        DailyQuote(text: "花看半开，酒饮微醺。", source: "《菜根谭》", category: .caution),
        DailyQuote(text: "闲时要有吃紧的心思，忙处要有悠闲的趣味。", source: "《菜根谭》", category: .cultivation),
        DailyQuote(text: "人是万物的尺度。", source: "普罗泰戈拉", category: .world),
        DailyQuote(text: "认识你自己。", source: "德尔斐神谕", category: .world),
        DailyQuote(text: "人不能两次踏进同一条河流。", source: "赫拉克利特", category: .world),
        DailyQuote(text: "美德即知识。", source: "苏格拉底", category: .world),
        DailyQuote(text: "幸福是灵魂合于德性的活动。", source: "亚里士多德《尼各马可伦理学》", category: .world),
        DailyQuote(text: "人天生是政治动物。", source: "亚里士多德《政治学》", category: .world),
        DailyQuote(text: "怀疑是智慧的开端。", source: "笛卡尔", category: .world),
        DailyQuote(text: "习惯是第二天性。", source: "西塞罗", category: .world),
        DailyQuote(text: "如果冬天来了，春天还会远吗？", source: "雪莱《西风颂》", category: .world),
        DailyQuote(text: "我们唯一需要恐惧的，是恐惧本身。", source: "罗斯福", category: .world),
        DailyQuote(text: "不要问国家能为你做什么，要问你能为国家做什么。", source: "肯尼迪", category: .world),
        DailyQuote(text: "我有一个梦想。", source: "马丁·路德·金", category: .world),
        DailyQuote(text: "如果你正在经历地狱，那就继续走。", source: "丘吉尔", category: .world),
        DailyQuote(text: "成功是屡败屡战而不失热情。", source: "丘吉尔", category: .world),
        DailyQuote(text: "天才就是百分之一的灵感加百分之九十九的汗水。", source: "爱迪生", category: .world),
        DailyQuote(text: "我们必须知道，我们必将知道。", source: "希尔伯特", category: .world),
        DailyQuote(text: "科学没有国界，科学家却有祖国。", source: "巴斯德", category: .world),
        DailyQuote(text: "逻辑会把你从 A 带到 B，想象力能带你去任何地方。", source: "爱因斯坦", category: .world),
        DailyQuote(text: "重要的不是停止提问。", source: "爱因斯坦", category: .world),
        DailyQuote(text: "一个人的价值，应当看他贡献什么，而不是取得什么。", source: "爱因斯坦", category: .world),

    ]
}