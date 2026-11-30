import Foundation

/// 第三层补上的「手」：查行情、写日记、改待办、放音乐、切页面。
/// 和原有的十个工具一样注册成 AssistantTool，由 AssistantToolbox.all 汇总。
@MainActor
enum AssistantActionTools {
    static let all: [AssistantTool] = [stockTool, positionTool, diaryTool, todoTool, musicTool, screenTool]

    // MARK: - 股票

    private static var stockTool: AssistantTool {
        AssistantTool(
            name: "get_stock",
            access: .read,
            spec: function(
                name: "get_stock",
                description: "查股票行情：大盘三大指数、某只股票的实时价格、用户的自选股、行业板块涨跌。用户问「大盘怎么样」「茅台多少」「我的自选」「哪个板块涨得好」时用它。股价、指数、涨跌幅一律用它，不要用 web_search。",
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
            let codes = StockStore.shared.codes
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
                // 走势拿不到就不画线，不影响报价本身
                let trend = (try? await StockService.trend(code: first.code)) ?? []
                addCard(title: first.name, quotes: [first], trend: trend)
            }
            return quoteJSON(quotes)

        default:
            return json(["error": "kind 只能是 indices / quote / watchlist / sectors"])
        }
    }

    private static func addCard(title: String, quotes: [StockQuote], trend: [Double]? = nil) {
        guard !quotes.isEmpty else { return }

        let store = StockStore.shared
        let rows = quotes.map { quote -> StockCardRow in
            var note: String?
            var noteChange = 0.0

            if let position = store.position(for: quote.code),
               position.shares > 0, position.cost > 0 {
                let profit = (quote.price - position.cost) * position.shares
                let percent = (quote.price / position.cost - 1) * 100

                note = "成本 \(String(format: "%.2f", position.cost)) · 盈亏 "
                    + String(format: "%+.2f", profit)
                    + "（" + String(format: "%+.1f", percent) + "%）"
                noteChange = percent
            }

            return StockCardRow(
                name: quote.name,
                price: quote.priceText,
                percent: quote.percentText,
                change: quote.change,
                note: note,
                noteChange: noteChange
            )
        }

        CardRegistry.add(.stock(StockCard(
            title: title,
            rows: rows,
            footnote: quotes.first?.time,
            trend: trend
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

    // MARK: - 持仓

    private static var positionTool: AssistantTool {
        AssistantTool(
            name: "manage_position",
            access: .write,
            spec: function(
                name: "manage_position",
                description: "记录或清除用户持有某只股票的成本价和股数。用户说「我 100 股茅台成本 1500」「把某只从持仓里删掉」时用它；记下来之后行情卡会显示盈亏。",
                properties: [
                    "action": ["type": "string", "enum": ["set", "clear"]] as [String: Any],
                    "symbol": ["type": "string", "description": "股票名或代码"] as [String: Any],
                    "shares": ["type": "number", "description": "股数，set 时必填"] as [String: Any],
                    "cost": ["type": "number", "description": "每股成本价，set 时必填"] as [String: Any]
                ],
                required: ["action", "symbol"]
            ),
            confirmation: { args in
                let symbol = ((args["symbol"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !symbol.isEmpty else { return nil }

                switch (args["action"] as? String) ?? "set" {
                case "clear":
                    return "把「\(symbol)」从持仓里删掉？"
                case "set":
                    guard let shares = number(args["shares"]), let cost = number(args["cost"]),
                          shares > 0, cost > 0 else { return nil }
                    return "记下持有「\(symbol)」\(Int(shares)) 股，成本 \(String(format: "%.2f", cost))？"
                default:
                    return nil
                }
            },
            run: { args, _ in try await managePosition(args) }
        )
    }

    private static func managePosition(_ args: [String: Any]) async throws -> String {
        let symbol = ((args["symbol"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !symbol.isEmpty else { return json(["error": "要告诉我哪只股票"]) }

        var code = StockService.normalize(symbol)
        if code == nil, let hit = try await StockService.search(symbol).first {
            code = hit.code
        }
        guard let code else { return json(["error": "没找到这只股票"]) }

        let store = StockStore.shared

        switch (args["action"] as? String) ?? "set" {
        case "clear":
            store.removePosition(for: code)
            return json(["cleared": symbol, "code": code])

        case "set":
            guard let shares = number(args["shares"]), let cost = number(args["cost"]),
                  shares > 0, cost > 0 else {
                return json(["error": "股数和成本价都要给，且要大于 0"])
            }
            store.setPosition(StockPosition(shares: shares, cost: cost), for: code)
            return json([
                "saved": true,
                "code": code,
                "shares": shares,
                "cost": cost
            ])

        default:
            return json(["error": "action 只能是 set / clear"])
        }
    }

    /// JSON 里的数字可能是 Int 也可能是 Double
    private static func number(_ value: Any?) -> Double? {
        if let double = value as? Double { return double }
        if let int = value as? Int { return Double(int) }
        if let text = value as? String { return Double(text) }
        return nil
    }

    // MARK: - 写日记

    private static var diaryTool: AssistantTool {
        AssistantTool(
            name: "write_diary",
            access: .write,
            spec: function(
                name: "write_diary",
                description: "把一段话写进今天的日记。用户说「帮我记一下今天…」「把这段/刚才的回答写进日记」时用它；用户没有给出具体内容时，text 可以留空，系统会取上一条助手回答。写之前会先让用户确认。",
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
        CardRegistry.add(.diary(DiaryCard(
            title: entry.title,
            detail: "已写进足迹",
            entryID: entry.id
        )))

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
                description: "改一条已有的待办：标记完成、改时间、删除。用户说「周报做完了」「把买牛奶改到明天下午」「删掉那条」时用它。先用 manage_todos 的 list 确认标题，query 给标题里的关键词；命中多条时工具会返回候选，这时要问用户是哪一条。",
                properties: [
                    "action": [
                        "type": "string",
                        "enum": ["complete", "reschedule", "delete"],
                        "description": "complete 完成，reschedule 改时间，delete 删除"
                    ] as [String: Any],
                    "query": ["type": "string", "description": "待办标题里的关键词，能唯一定位就行"] as [String: Any],
                    "due": ["type": "string", "description": "reschedule 时填新时间，自然语言也行：明天下午三点、周五、2026-11-29 20:00"] as [String: Any]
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

        let matches = TodoLookup.matches(query, in: todos.active)
        guard !matches.isEmpty else {
            return json(["error": "没找到包含「\(query)」的待办"])
        }
        // 命中多条时不要替用户挑：改错一条比多问一句贵得多
        guard matches.count == 1 else {
            let candidates: [[String: Any]] = matches.prefix(5).map { item in
                [
                    "title": item.title,
                    "due": item.dueDate.map { dayTime($0) } ?? ""
                ]
            }
            return json([
                "error": "有多条待办都含有「\(query)」，先问清楚是哪一条，不要猜",
                "candidates": candidates
            ])
        }

        let item = matches[0]

        switch action {
        case "complete":
            if !item.isDone { todos.toggle(item) }
            CardRegistry.add(.todo(TodoCard(title: item.title, detail: nil, state: .completed, todoID: item.id)))
            return json(["completed": item.title])

        case "reschedule":
            guard let raw = args["due"] as? String,
                  let date = NaturalDate.parse(raw) else {
                return json(["error": "没看懂这个时间，换个说法试试，比如「明天下午三点」"])
            }
            var updated = item
            updated.dueDate = date
            todos.update(updated)
            CardRegistry.add(.todo(TodoCard(
                title: item.title,
                detail: "改到 \(dayTime(date))",
                state: .rescheduled,
                todoID: item.id
            )))
            return json([
                "rescheduled": item.title,
                "due": dayTime(date)
            ])

        case "delete":
            todos.remove(id: item.id)
            CardRegistry.add(.todo(TodoCard(title: item.title, detail: nil, state: .deleted, todoID: nil)))
            return json(["deleted": item.title])

        default:
            return json(["error": "action 只能是 complete / reschedule / delete"])
        }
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
                description: "把用户带到 App 里的某个页面：首页、助手、实时对话、记事、发现、股市。用户说「打开股市」「去记事看看」时用它；只切页面，不代替用户操作。",
                properties: [
                    "screen": [
                        "type": "string",
                        "enum": ["home", "assistant", "call", "notes", "discover", "stock"],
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
        case "call": router.tab = .call
        case "notes": router.tab = .notes
        case "discover": router.tab = .discover
        case "stock":
            router.tab = .home
            router.pendingStockOpen = true
        default:
            return json(["error": "screen 只能是 home / assistant / call / notes / discover / stock"])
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

/// 按标题找待办。单独抽出来，是为了能单测「命中多条」这条规则
enum TodoLookup {
    static func matches(_ query: String, in items: [TodoItem]) -> [TodoItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        return items.filter { $0.title.localizedCaseInsensitiveContains(trimmed) }
    }
}
