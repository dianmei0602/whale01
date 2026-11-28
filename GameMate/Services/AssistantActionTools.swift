import Foundation

/// 第三层补上的「手」：查行情、写日记、改待办、放音乐、切页面。
/// 和原有的十个工具一样注册成 AssistantTool，由 AssistantToolbox.all 汇总。
@MainActor
enum AssistantActionTools {
    static let all: [AssistantTool] = [stockTool, diaryTool, todoTool, musicTool, screenTool]

    // MARK: - 股票

    private static var stockTool: AssistantTool {
        AssistantTool(
            name: "get_stock",
            access: .read,
            spec: function(
                name: "get_stock",
                description: "查股票行情：大盘三大指数、某只股票的实时价格、用户的自选股、行业板块涨跌。用户问「大盘怎么样」「茅台多少」「我的自选」「哪个板块涨得好」时用它。",
                properties: [
                    "kind": [
                        "type": "string",
                        "enum": ["indices", "quote", "watchlist", "sectors"],
                        "description": "indices 大盘，quote 个股，watchlist 自选股，sectors 板块"
                    ] as [String: Any],
                    "symbol": ["type": "string", "description": "kind=quote 时填股票名或代码，例如 贵州茅台、600519"] as [String: Any]
                ],
                required: ["kind"]
            ),
            confirmation: nil,
            run: { args, _ in try await stock(args) }
        )
    }

    private static func stock(_ args: [String: Any]) async throws -> String {
        switch (args["kind"] as? String) ?? "indices" {
        case "indices":
            let quotes = try await StockService.quotes(for: StockService.indexCodes)
            addCard(title: "大盘", quotes: quotes)
            return quoteJSON(quotes)

        case "watchlist":
            let codes = StockStore().codes
            guard !codes.isEmpty else { return json(["note": "自选里还没有股票"]) }
            let quotes = try await StockService.quotes(for: codes)
            addCard(title: "自选股", quotes: quotes)
            return quoteJSON(quotes)

        case "sectors":
            let sectors = try await StockService.sectors()
            let rows: [[String: Any]] = sectors.prefix(8).map { sector in
                [
                    "name": sector.name,
                    "change_percent": (sector.changePercent * 100).rounded() / 100,
                    "leader": sector.leaderName
                ]
            }
            return json(["sectors": rows])

        case "quote":
            let symbol = ((args["symbol"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !symbol.isEmpty else { return json(["error": "要告诉我股票名或代码"]) }

            var code = StockService.normalize(symbol)
            if code == nil, let hit = try await StockService.search(symbol).first {
                code = hit.code
            }
            guard let code else { return json(["error": "没找到这只股票"]) }

            let quotes = try await StockService.quotes(for: [code])
            if let first = quotes.first {
                addCard(title: first.name, quotes: [first])
            }
            return quoteJSON(quotes)

        default:
            return json(["error": "kind 只能是 indices / quote / watchlist / sectors"])
        }
    }

    private static func addCard(title: String, quotes: [StockQuote]) {
        guard !quotes.isEmpty else { return }
        CardRegistry.add(.stock(StockCard(
            title: title,
            rows: quotes.map {
                StockCardRow(name: $0.name, price: $0.priceText, percent: $0.percentText, change: $0.change)
            },
            footnote: quotes.first?.time
        )))
    }

    private static func quoteJSON(_ quotes: [StockQuote]) -> String {
        let rows: [[String: Any]] = quotes.map { quote in
            [
                "name": quote.name,
                "code": quote.code,
                "price": quote.priceText,
                "change": quote.changeText,
                "percent": quote.percentText,
                "time": quote.time
            ]
        }
        return json(["quotes": rows])
    }

    // MARK: - 写日记

    private static var diaryTool: AssistantTool {
        AssistantTool(
            name: "write_diary",
            access: .write,
            spec: function(
                name: "write_diary",
                description: "把一段话写进今天的日记。用户说「帮我记一下今天…」「把这段写进日记」时用它。写之前会先让用户确认。",
                properties: [
                    "text": ["type": "string", "description": "日记正文；第一行会当作标题，可以写成「标题\\n正文」"] as [String: Any]
                ],
                required: ["text"]
            ),
            confirmation: { args in
                let text = ((args["text"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { return nil }
                let firstLine = text.components(separatedBy: .newlines).first ?? text
                let preview = firstLine.count > 18 ? String(firstLine.prefix(18)) + "…" : firstLine
                return "写进今天的日记：「\(preview)」？"
            },
            run: { args, context in writeDiary(args, diary: context.diary) }
        )
    }

    private static func writeDiary(_ args: [String: Any], diary: DiaryStore) -> String {
        let text = ((args["text"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return json(["error": "内容为空"]) }

        // 今天已经写过就接在后面，别在同一天留两条
        let calendar = Calendar.current
        if var today = diary.sorted.first(where: { calendar.isDateInToday($0.date) }) {
            today.text = today.text + "\n\n" + text
            diary.update(today)
            return json([
                "written": true,
                "appended": true,
                "title": today.title
            ])
        }

        var entry = DiaryEntry()
        entry.text = text
        diary.add(entry)

        return json([
            "written": true,
            "appended": false,
            "title": entry.title,
            "total_entries": diary.entries.count
        ])
    }

    // MARK: - 改待办

    private static var todoTool: AssistantTool {
        AssistantTool(
            name: "update_todo",
            access: .write,
            spec: function(
                name: "update_todo",
                description: "改一条已有的待办：标记完成、改时间、删除。用户说「周报做完了」「把买牛奶改到明天下午」「删掉那条」时用它。先用 manage_todos 的 list 确认标题，query 给标题里的关键词。",
                properties: [
                    "action": [
                        "type": "string",
                        "enum": ["complete", "reschedule", "delete"],
                        "description": "complete 完成，reschedule 改时间，delete 删除"
                    ] as [String: Any],
                    "query": ["type": "string", "description": "待办标题里的关键词，能唯一定位就行"] as [String: Any],
                    "due": ["type": "string", "description": "reschedule 时填新时间，格式 2026-11-29 20:00"] as [String: Any]
                ],
                required: ["action", "query"]
            ),
            confirmation: { args in
                let query = ((args["query"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !query.isEmpty else { return nil }
                switch (args["action"] as? String) ?? "" {
                case "complete": return "把「\(query)」标记为完成？"
                case "delete": return "要删除待办「\(query)」吗？"
                case "reschedule":
                    let due = (args["due"] as? String) ?? ""
                    return due.isEmpty ? nil : "把「\(query)」改到 \(due)？"
                default: return nil
                }
            },
            run: { args, context in updateTodo(args, todos: context.todos) }
        )
    }

    private static func updateTodo(_ args: [String: Any], todos: TodoStore) -> String {
        let action = (args["action"] as? String) ?? ""
        let query = ((args["query"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return json(["error": "要告诉我哪一条待办"]) }

        guard let item = todos.active.first(where: {
            $0.title.localizedCaseInsensitiveContains(query)
        }) else {
            return json(["error": "没找到包含「\(query)」的待办"])
        }

        switch action {
        case "complete":
            if !item.isDone { todos.toggle(item) }
            CardRegistry.add(.todo(TodoCard(title: item.title, detail: nil, state: .completed)))
            return json(["completed": item.title])

        case "reschedule":
            guard let raw = args["due"] as? String, let date = parseDue(raw) else {
                return json(["error": "时间要写成 2026-11-29 20:00 这样"])
            }
            var updated = item
            updated.dueDate = date
            todos.update(updated)
            CardRegistry.add(.todo(TodoCard(
                title: item.title,
                detail: "改到 \(dayTime(date))",
                state: .rescheduled
            )))
            return json([
                "rescheduled": item.title,
                "due": dayTime(date)
            ])

        case "delete":
            todos.remove(id: item.id)
            CardRegistry.add(.todo(TodoCard(title: item.title, detail: nil, state: .deleted)))
            return json(["deleted": item.title])

        default:
            return json(["error": "action 只能是 complete / reschedule / delete"])
        }
    }

    private static func parseDue(_ raw: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = .current
        for template in ["yyyy-MM-dd HH:mm", "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd"] {
            formatter.dateFormat = template
            if let date = formatter.date(from: raw.trimmingCharacters(in: .whitespaces)) {
                return date
            }
        }
        return nil
    }

    private static func dayTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 HH:mm"
        return formatter.string(from: date)
    }

    // MARK: - 音乐

    private static var musicTool: AssistantTool {
        AssistantTool(
            name: "control_music",
            access: .read,
            spec: function(
                name: "control_music",
                description: "控制正在播放的音乐：暂停/继续、下一首、上一首、停止。用户说「暂停」「换一首」「现在放的是什么」时用它。没有载入音乐时如实说，让用户先去音乐页选一首。",
                properties: [
                    "action": [
                        "type": "string",
                        "enum": ["playPause", "next", "previous", "stop", "status"]
                    ] as [String: Any]
                ],
                required: ["action"]
            ),
            confirmation: nil,
            run: { args, _ in controlMusic(args) }
        )
    }

    private static func controlMusic(_ args: [String: Any]) -> String {
        let player = AudioPlayerService.shared
        let action = (args["action"] as? String) ?? "status"

        guard player.source != .none else {
            return json(["error": "还没有载入音乐，先去音乐页选一首"])
        }

        switch action {
        case "playPause": player.togglePlayPause()
        case "next": player.next()
        case "previous": player.previous()
        case "stop": player.stop()
        case "status": break
        default: return json(["error": "action 只能是 playPause / next / previous / stop / status"])
        }

        return json([
            "title": player.title,
            "subtitle": player.subtitle,
            "is_playing": player.isPlaying
        ])
    }

    // MARK: - 切页面

    private static var screenTool: AssistantTool {
        AssistantTool(
            name: "open_screen",
            access: .read,
            spec: function(
                name: "open_screen",
                description: "把用户带到 App 里的某个页面：首页、助手、记事、发现、股市。用户说「打开股市」「去记事看看」时用它；只切页面，不代替用户操作。",
                properties: [
                    "screen": [
                        "type": "string",
                        "enum": ["home", "assistant", "notes", "discover", "stock"],
                        "description": "要去哪个页面"
                    ] as [String: Any]
                ],
                required: ["screen"]
            ),
            confirmation: nil,
            run: { args, _ in openScreen(args) }
        )
    }

    private static func openScreen(_ args: [String: Any]) -> String {
        let router = AppRouter.shared

        switch ((args["screen"] as? String) ?? "").lowercased() {
        case "home": router.tab = .home
        case "assistant": router.tab = .assistant
        case "notes": router.tab = .notes
        case "discover": router.tab = .discover
        case "stock":
            router.tab = .discover
            router.pendingDiscoverSource = .stock
        default:
            return json(["error": "screen 只能是 home / assistant / notes / discover / stock"])
        }

        return json(["opened": router.tab.rawValue])
    }

    // MARK: - 描述与编码

    private static func function(
        name: String,
        description: String,
        properties: [String: [String: Any]],
        required: [String] = []
    ) -> [String: Any] {
        let parameters: [String: Any] = [
            "type": "object",
            "properties": properties,
            "required": required
        ]
        let body: [String: Any] = [
            "name": name,
            "description": description,
            "parameters": parameters
        ]
        return [
            "type": "function",
            "function": body
        ]
    }

    private static func json(_ object: Any) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: object),
              let text = String(data: data, encoding: .utf8) else {
            return "{\"error\":\"结果编码失败\"}"
        }
        return text
    }
}
