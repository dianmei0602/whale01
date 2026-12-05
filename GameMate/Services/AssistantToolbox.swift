import Foundation
import CoreLocation
import MapKit

@MainActor
enum AssistantToolbox {
    private static var specList: [[String: Any]] {
        [
            function(
                name: "get_weather",
                description: "查询某个城市的实时天气、温度和空气质量。不传城市时使用用户设置里的默认城市。",
                properties: [
                    "city": ["type": "string", "description": "城市名，例如 上海、Tokyo"] as [String: Any]
                ]
            ),
            function(
                name: "get_my_location",
                description: "获取用户当前所在的经纬度，需要用户授权定位。",
                properties: [:]
            ),
            function(
                name: "search_nearby",
                description: "按用户当前位置搜索附近的店或地点（咖啡、便利店、地铁站、医院等）。凡是问「附近」「周边」「最近的」就用它，不要用 web_search。返回名称、地址、距离（米）和地图链接。",
                properties: [
                    "query": ["type": "string", "description": "要找什么，比如：咖啡、便利店、洗手间"] as [String: Any],
                    "radius_m": ["type": "integer", "description": "搜索半径（米），默认 2000，最大 5000"] as [String: Any]
                ],
                required: ["query"]
            ),
            function(
                name: "get_news",
                description: "获取游戏新闻、大模型（LLM）资讯或 Nvidia 新闻的标题列表。",
                properties: [
                    "kind": [
                        "type": "string",
                        "enum": ["games", "llm", "nvidia"],
                        "description": "games 游戏新闻，llm 大模型动态，nvidia 英伟达新闻"
                    ] as [String: Any],
                    "limit": ["type": "integer", "description": "条数，默认 8"] as [String: Any]
                ],
                required: ["kind"]
            ),
            function(
                name: "get_rankings",
                description: "获取排行榜：GitHub 热门仓库、App Store 手游免费榜/畅销榜、Steam 畅销榜、微博热搜、知乎热榜。",
                properties: [
                    "kind": [
                        "type": "string",
                        "enum": ["github", "appFree", "appGrossing", "steam", "weibo", "zhihu"],
                        "description": "要查哪个榜"
                    ] as [String: Any],
                    "limit": ["type": "integer", "description": "条数，默认 10"] as [String: Any]
                ],
                required: ["kind"]
            ),
            function(
                name: "web_search",
                description: "联网搜索。新闻、价格、产品发布、赛程、人物近况这类问题都应该先用它查，而不是凭记忆回答。",
                properties: [
                    "query": ["type": "string", "description": "搜索关键词，尽量具体，可带时间"] as [String: Any]
                ],
                required: ["query"]
            ),
            function(
                name: "fetch_url",
                description: "读取一个网页的正文（纯文本）。搜索结果里某一条值得细看时用它，能拿到页面上的具体内容、价格、日期等。",
                properties: [
                    "url": ["type": "string", "description": "完整的 http/https 链接"] as [String: Any]
                ],
                required: ["url"]
            ),
            function(
                name: "remember",
                description: "记住一条关于用户的长期信息：常看的城市、喜欢的游戏、称呼、作息等。下次对话会自动带上。同一件事再提到时，用同一个 key 覆盖旧值。",
                properties: [
                    "fact": ["type": "string", "description": "一句话，例如：用户常驻上海"] as [String: Any],
                    "kind": ["type": "string", "enum": ["preference", "person", "event"], "description": "preference=长期偏好，person=用户身边的人或称呼，event=发生过的事"] as [String: Any],
                    "key": ["type": "string", "description": "可选。稳定标识，比如 home_city、call_me、work_schedule；同一个 key 再写会覆盖"] as [String: Any]
                ],
                required: ["fact"]
            ),
            function(
                name: "manage_todos",
                description: "查看用户的待办列表，或新增一条待办（可以带截止时间）。用户说「把这段/刚才的回答存成待办」时可以省略 title，系统会取上一条回答。",
                properties: [
                    "action": ["type": "string", "enum": ["list", "add"]] as [String: Any],
                    "title": ["type": "string", "description": "新增时必填，待办内容"] as [String: Any],
                    "due": ["type": "string", "description": "新增时的截止时间，自然语言也行：明天下午三点、周五、2026-11-29 20:00"] as [String: Any]
                ],
                required: ["action"]
            ),
            function(
                name: "read_diary",
                description: "读用户最近写的日记。用户让你回顾、总结、或者聊到最近过得怎么样时用它；只读，不要编造内容，也别把原文整段念出来。",
                properties: [
                    "days": ["type": "integer", "description": "读最近多少天，默认 7，最大 30"] as [String: Any]
                ],
                required: []
            )
        ]
    }

    /// 工具注册表：加一个工具只在这里加一条，描述、权限、执行体放在一起
    static let all: [AssistantTool] = [
        AssistantTool(
            name: "get_weather",
            access: .read,
            spec: spec(named: "get_weather"),
            confirmation: nil,
            run: { args, context in
                await weather(
                    args,
                    settings: context.settings,
                    output: context.output,
                    suppressUI: context.suppressUI
                )
            }
        ),
        AssistantTool(
            name: "get_my_location",
            access: .read,
            spec: spec(named: "get_my_location"),
            confirmation: nil,
            run: { _, context in await location(output: context.output) }
        ),
        AssistantTool(
            name: "search_nearby",
            access: .read,
            spec: spec(named: "search_nearby"),
            confirmation: nil,
            run: { args, context in await nearby(args, output: context.output) }
        ),
        AssistantTool(
            name: "get_news",
            access: .read,
            spec: spec(named: "get_news"),
            confirmation: nil,
            run: { args, context in await news(args, settings: context.settings) }
        ),
        AssistantTool(
            name: "get_rankings",
            access: .read,
            spec: spec(named: "get_rankings"),
            confirmation: nil,
            run: { args, context in await rankings(args, settings: context.settings) }
        ),
        AssistantTool(
            name: "web_search",
            access: .read,
            spec: spec(named: "web_search"),
            confirmation: nil,
            run: { args, context in await webSearch(args, output: context.output) }
        ),
        AssistantTool(
            name: "fetch_url",
            access: .read,
            spec: spec(named: "fetch_url"),
            confirmation: nil,
            run: { args, context in await fetchURL(args, output: context.output) }
        ),
        AssistantTool(
            name: "remember",
            access: .read,
            spec: spec(named: "remember"),
            confirmation: nil,
            run: { args, _ in remember(args) }
        ),
        AssistantTool(
            name: "manage_todos",
            access: .write,
            spec: spec(named: "manage_todos"),
            confirmation: { args in
                guard (args["action"] as? String) == "add" else { return nil }
                let title = (args["title"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !title.isEmpty else { return nil }

                if let raw = args["due"] as? String, let date = NaturalDate.parse(raw) {
                    return "要加一条待办「\(title)」（\(Format.relative(date))）吗？"
                }
                return "要加一条待办「\(title)」吗？"
            },
            run: { args, context in
                manageTodos(args, todos: context.todos, output: context.output)
            }
        ),
        AssistantTool(
            name: "read_diary",
            access: .read,
            spec: spec(named: "read_diary"),
            confirmation: nil,
            run: { args, context in readDiary(args, diary: context.diary) }
        )
    ] + AssistantActionTools.all

    /// 发给模型的工具描述：注册表里有什么就发什么，
    /// 否则新加的工具虽然能执行，模型却根本不知道它存在
    static var specs: [[String: Any]] { all.map(\.spec) }

    /// 通话模式不带联网搜索：日常聊天直接答，避免每句话都先搜一遍
    static var callSpecs: [[String: Any]] {
        specs.filter { spec in
            guard let function = spec["function"] as? [String: Any],
                  let name = function["name"] as? String else {
                return false
            }
            return name != "web_search" && name != "fetch_url"
        }
    }

    static func tool(named name: String) -> AssistantTool? {
        all.first { $0.name == name }
    }

    /// 工具描述还是从上面那张表里取，避免两处维护
    private static func spec(named name: String) -> [String: Any] {
        specList.first { spec in
            (spec["function"] as? [String: Any])?["name"] as? String == name
        } ?? [:]
    }

    // MARK: - 工具实现

    private static func weather(
        _ args: [String: Any],
        settings: SettingsStore,
        output: TurnOutput,
        suppressUI: Bool = false
    ) async -> String {
        var place = settings.place
        if let city = (args["city"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !city.isEmpty {
            if let results = try? await WeatherService.geocode(query: city), let first = results.first {
                place = first.place
            } else {
                return json(["error": "没有找到城市 \(city)"])
            }
        }

        guard place.isSet else {
            return json(["error": "还没有设置城市，请先让用户在设置里选择常驻城市"])
        }

        do {
            let snapshot = try await WeatherService.fetchMain(latitude: place.latitude, longitude: place.longitude)

            let forecast: [[String: Any]] = snapshot.daily.prefix(3).map { day -> [String: Any] in
                [
                    "date": day.day,
                    "condition": WeatherCode.describe(day.code),
                    "high_c": Int(day.high.rounded()),
                    "low_c": Int(day.low.rounded())
                ]
            }

            var payload: [String: Any] = [
                "city": place.name,
                "temperature_c": Int(snapshot.current.temperature.rounded()),
                "feels_like_c": Int(snapshot.current.apparent.rounded()),
                "condition": WeatherCode.describe(snapshot.current.code),
                "humidity_percent": Int(snapshot.current.humidity.rounded()),
                "wind_kmh": Int(snapshot.current.wind.rounded()),
                "forecast": forecast
            ]

            if let direction = snapshot.current.windDirection {
                payload["wind"] = "\(WindScale.direction(direction)) \(WindScale.force(snapshot.current.wind))级"
            }

            let air = await WeatherService.fetchAirQuality(
                latitude: place.latitude,
                longitude: place.longitude
            )
            if let air {
                payload["aqi"] = air.aqi
                payload["aqi_level"] = air.level
            }

            if !suppressUI {
                output.addCard(.weather(WeatherCard(
                city: place.name,
                temperature: Int(snapshot.current.temperature.rounded()),
                condition: WeatherCode.describe(snapshot.current.code),
                high: Int((snapshot.daily.first?.high ?? snapshot.current.temperature).rounded()),
                low: Int((snapshot.daily.first?.low ?? snapshot.current.temperature).rounded()),
                aqi: air?.aqi,
                aqiLevel: air?.level,
                windDirection: snapshot.current.windDirection.map(WindScale.direction),
                windForce: WindScale.force(snapshot.current.wind)
                )))
            }

            return json(payload)
        } catch {
            return json(["error": "天气查询失败：\(FriendlyError.text(error))"])
        }
    }

    private static func location(output: TurnOutput) async -> String {
        guard let current = await OneShotLocation().request() else {
            return json(["error": "拿不到定位，可能是没有授权"])
        }
        var payload: [String: Any] = [
            "latitude": current.coordinate.latitude,
            "longitude": current.coordinate.longitude
        ]
        if let address = await reverseGeocode(current) {
            payload["address"] = address
        }

        output.addPlace(.make(
            name: "我的位置",
            address: payload["address"] as? String,
            coordinate: current.coordinate,
            distanceMeters: 0
        ))

        return json(payload)
    }

    /// 把坐标换成「上海市黄浦区南京东路」这种能直接说给人听的地址
    private static func reverseGeocode(_ location: CLLocation) async -> String? {
        await withCheckedContinuation { continuation in
            CLGeocoder().reverseGeocodeLocation(location) { placemarks, _ in
                guard let placemark = placemarks?.first else {
                    continuation.resume(returning: nil)
                    return
                }
                let parts = [
                    placemark.locality,
                    placemark.subLocality,
                    placemark.thoroughfare,
                    placemark.name
                ].compactMap { $0 }
                continuation.resume(returning: parts.isEmpty ? nil : parts.joined(separator: " "))
            }
        }
    }

    /// 系统地图的本地搜索：不需要任何 Key，直接用当前位置找附近的店
    private static func nearby(_ args: [String: Any], output: TurnOutput) async -> String {
        let query = ((args["query"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            return json(["error": "缺少要找的东西，比如「咖啡」"])
        }
        guard let current = await OneShotLocation().request() else {
            return json(["error": "拿不到当前位置，可以让用户说一个地名再查"])
        }

        let center = current.coordinate
        let span = Double(min(max((args["radius_m"] as? Int) ?? 2000, 500), 5000))

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.region = MKCoordinateRegion(
            center: center,
            latitudinalMeters: span,
            longitudinalMeters: span
        )

        let response = await withCheckedContinuation { (continuation: CheckedContinuation<MKLocalSearch.Response?, Never>) in
            MKLocalSearch(request: request).start { result, _ in
                continuation.resume(returning: result)
            }
        }

        guard let response, !response.mapItems.isEmpty else {
            return json(["error": "附近没有搜到「\(query)」，可以换个说法或者扩大范围"])
        }

        let userLocation = CLLocation(latitude: center.latitude, longitude: center.longitude)
        let ordered = response.mapItems.sorted { lhs, rhs in
            let left = lhs.placemark.location.map { userLocation.distance(from: $0) } ?? .greatestFiniteMagnitude
            let right = rhs.placemark.location.map { userLocation.distance(from: $0) } ?? .greatestFiniteMagnitude
            return left < right
        }

        let items: [[String: Any]] = ordered.prefix(6).map { item in
            var entry: [String: Any] = ["name": item.name ?? ""]
            entry["address"] = item.placemark.title ?? ""
            if let spot = item.placemark.location {
                entry["distance_m"] = Int(userLocation.distance(from: spot))
                let coordinate = spot.coordinate
                entry["map_url"] = "https://maps.apple.com/?ll=\(coordinate.latitude),\(coordinate.longitude)&q=\(item.name ?? query)"
            }
            if let phone = item.phoneNumber, !phone.isEmpty {
                entry["phone"] = phone
            }
            return entry
        }

        for item in ordered.prefix(6) {
            guard let spot = item.placemark.location else { continue }
            output.addPlace(.make(
                name: item.name ?? query,
                address: item.placemark.title,
                coordinate: spot.coordinate,
                distanceMeters: Int(userLocation.distance(from: spot))
            ))
        }

        return json([
            "query": query,
            "lat": center.latitude,
            "lon": center.longitude,
            "results": items
        ])
    }

    private static func news(_ args: [String: Any], settings: SettingsStore) async -> String {
        let kind = (args["kind"] as? String) ?? "games"
        let limit = max(1, min((args["limit"] as? Int) ?? 8, 20))

        var items: [NewsItem] = []
        switch kind {
        case "llm":
            items = (try? await NewsService.fetchLLMNews(query: settings.aiKeywords)) ?? []
        case "nvidia":
            items = (try? await NewsService.fetchNvidiaNews()) ?? []
        default:
            items = await NewsService.fetchGameNews()
        }
        if items.isEmpty { return json(["error": "暂时没有拿到资讯"]) }

        let payload: [[String: Any]] = items.prefix(limit).map { item -> [String: Any] in
            [
                "title": item.title,
                "source": item.source,
                "summary": String(item.summary.prefix(80))
            ]
        }
        return json(["kind": kind, "items": payload])
    }

    private static func rankings(_ args: [String: Any], settings: SettingsStore) async -> String {
        let kind = (args["kind"] as? String) ?? "github"
        let limit = max(1, min((args["limit"] as? Int) ?? 10, 20))

        do {
            switch kind {
            case "github":
                let repos = try await GitHubService.fetchTrending(since: settings.githubSince)
                let items: [[String: Any]] = repos.prefix(limit).map { repo -> [String: Any] in
                    [
                        "name": repo.fullName,
                        "description": repo.description,
                        "stars": repo.stars,
                        "language": repo.language ?? ""
                    ]
                }
                return json(["kind": "GitHub Trending", "items": items])

            case "appFree", "appGrossing":
                let chart: AppChart = (kind == "appFree") ? .free : .grossing
                let charts = try await AppStoreRankingService.fetch(chart: chart, region: settings.appStoreRegion)
                let items: [[String: Any]] = charts.prefix(limit).map { item -> [String: Any] in
                    ["rank": item.rank, "name": item.name, "developer": item.developer]
                }
                return json(["kind": kind, "items": items])

            case "steam":
                let sections = try await SteamService.fetchAll(region: settings.steamRegion)
                let top = sections[.topSellers] ?? []
                let items: [[String: Any]] = top.prefix(limit).map { item -> [String: Any] in
                    [
                        "rank": item.rank,
                        "name": item.name,
                        "price": Format.price(item.finalPrice, currency: item.currency)
                    ]
                }
                return json(["kind": "Steam 畅销榜", "items": items])

            case "weibo", "zhihu":
                let source: HotSource = (kind == "weibo") ? .weibo : .zhihu
                let topics = try await HotSearchService.fetch(source)
                let items: [[String: Any]] = topics.prefix(limit).map { topic -> [String: Any] in
                    ["rank": topic.rank, "title": topic.title, "detail": topic.detail]
                }
                return json(["kind": source.rawValue, "items": items])

            default:
                return json(["error": "未知榜单 \(kind)"])
            }
        } catch {
            return json(["error": "榜单获取失败：\(FriendlyError.text(error))"])
        }
    }

    private static func webSearch(_ args: [String: Any], output: TurnOutput) async -> String {
        let query = ((args["query"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            return json(["error": "缺少搜索关键词"])
        }
        guard let apiKey = AssistantViewModel.currentTavilyKey else {
            return json(["error": "没有配置 Tavily Key，无法联网搜索"])
        }
        guard let url = URL(string: "https://api.tavily.com/search") else {
            return json(["error": "搜索地址无效"])
        }

        let body: [String: Any] = [
            "query": query,
            "max_results": 5,
            "search_depth": "basic"
        ]

        do {
            let data = try await HTTP.postJSON(
                url,
                body: body,
                headers: ["Authorization": "Bearer \(apiKey)"],
                timeout: 30
            )
            guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let results = root["results"] as? [[String: Any]] else {
                return json(["error": "搜索没有返回结果"])
            }

            let items: [[String: Any]] = results.prefix(5).map { item -> [String: Any] in
                [
                    "title": item["title"] as? String ?? "",
                    "url": item["url"] as? String ?? "",
                    "snippet": String((item["content"] as? String ?? "").prefix(400))
                ]
            }
            if items.isEmpty {
                return json(["error": "没有搜到结果，换个关键词试试"])
            }

            // 顺手把这轮用到的网页记下来，界面上会列成「来源」
            for item in items {
                guard let link = (item["url"] as? String).flatMap(URL.init(string:)) else { continue }
                output.addSource(title: item["title"] as? String ?? "", url: link)
            }

            return json(["query": query, "results": items])
        } catch {
            return json(["error": "搜索失败：\(FriendlyError.text(error))"])
        }
    }

    private static let browserUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"

    private static let safeSession: URLSession = {
        URLSession(configuration: .default, delegate: SafeRedirectDelegate(), delegateQueue: nil)
    }()

    /// 只放行公网地址：防止模型被网页内容引导去读本机、内网或云元数据地址
    nonisolated static func isBlockedHost(_ host: String) -> Bool {
        let lowered = host.lowercased()
        if lowered.isEmpty { return true }
        if lowered == "localhost" || lowered.hasSuffix(".local") { return true }

        let parts = lowered.split(separator: ".").compactMap { Int($0) }
        if parts.count == 4 {
            let first = parts[0]
            let second = parts[1]
            if first == 0 || first == 10 || first == 127 { return true }
            if first == 192 && second == 168 { return true }
            if first == 172 && (16...31).contains(second) { return true }
            if first == 169 && second == 254 { return true }
        }

        if lowered.contains(":") {
            if lowered == "::1" || lowered.hasPrefix("fe80") || lowered.hasPrefix("fc") || lowered.hasPrefix("fd") {
                return true
            }
        }
        return false
    }

    private static func fetchURL(_ args: [String: Any], output: TurnOutput) async -> String {
        let raw = ((args["url"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return json(["error": "缺少 url"]) }
        guard let url = URL(string: raw),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return json(["error": "只支持 http/https 链接"])
        }

        if let host = url.host, isBlockedHost(host) {
            return json(["error": "不支持读取本机或内网地址"])
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 25
        request.setValue(browserUserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")

        do {
            // 下载到临时文件再判断大小：直接 data(for:) 会先把整个响应读进内存，
            // gzip 解压后几百 MB 的页面会直接把 App 撑爆
            let (fileURL, response) = try await safeSession.download(for: request)
            defer { try? FileManager.default.removeItem(at: fileURL) }

            if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
                return json(["error": "页面返回 \(http.statusCode)"])
            }

            let attributes = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
            let size = (attributes?[.size] as? NSNumber)?.intValue ?? 0
            guard size > 0 else { return json(["error": "页面是空的"]) }
            guard size <= 3_000_000 else {
                return json(["error": "页面太大（\(size / 1024) KB），没有读取"])
            }

            guard let data = try? Data(contentsOf: fileURL) else {
                return json(["error": "无法读取页面内容"])
            }
            guard let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                return json(["error": "无法解码页面内容"])
            }

            let title = firstMatch(html, pattern: "<title[^>]*>([\\s\\S]*?)</title>")
                .map { HTMLText.plain($0) } ?? (url.host ?? url.absoluteString)
            output.addSource(title: title, url: url)

            // 先去掉导航、页眉页脚这类结构性噪声，否则前几千字全是菜单
            var cleaned = html
            for tag in ["nav", "header", "footer", "aside", "noscript", "svg", "form"] {
                cleaned = cleaned.replacingOccurrences(
                    of: "<\(tag)[\\s\\S]*?</\(tag)>",
                    with: " ",
                    options: [.regularExpression, .caseInsensitive]
                )
            }

            let text = HTMLText.plain(cleaned)
            guard text.count > 40 else {
                return json(["error": "页面没有可读文本，可能是纯 JS 渲染的"])
            }

            return json([
                "url": url.absoluteString,
                "title": title,
                "text": String(text.prefix(4000))
            ])
        } catch {
            return json(["error": "读取失败：\(FriendlyError.text(error))"])
        }
    }

    private static func firstMatch(_ text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range),
              match.numberOfRanges > 1,
              let sub = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[sub])
    }

    private static func remember(_ args: [String: Any]) -> String {
        let fact = ((args["fact"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !fact.isEmpty else { return json(["error": "没有可记住的内容"]) }
        let kind = AssistantMemoryFact.Kind(rawValue: (args["kind"] as? String) ?? "event") ?? .event
        let key = ((args["key"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let stored = AssistantMemory.add(fact, kind: kind, key: key.isEmpty ? nil : key)
        return stored
            ? json(["remembered": fact, "key": key])
            : json(["error": "记忆写入失败"])
    }

    private static func readDiary(_ args: [String: Any], diary: DiaryStore) -> String {
        let days = min(max((args["days"] as? Int) ?? 7, 1), 30)
        guard let since = Calendar.current.date(byAdding: .day, value: -days, to: Date()) else {
            return json(["error": "时间计算失败"])
        }

        let entries = diary.entries
            .filter { $0.date >= since }
            .sorted { $0.date > $1.date }

        guard !entries.isEmpty else {
            return json(["result": "最近 \(days) 天没有写日记"])
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"

        let payload: [[String: Any]] = entries.prefix(12).map { entry in
            [
                "date": formatter.string(from: entry.date),
                "text": String(entry.text.prefix(600))
            ]
        }
        return json(["days": days, "count": entries.count, "entries": payload])
    }

    private static func manageTodos(
        _ args: [String: Any],
        todos: TodoStore,
        output: TurnOutput
    ) -> String {
        let action = (args["action"] as? String) ?? "list"

        if action == "add" {
            let title = ((args["title"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { return json(["error": "缺少待办内容"]) }

            var item = TodoItem()
            item.title = title

            var warning: String?
            if let raw = (args["due"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
                if let date = NaturalDate.parse(raw) {
                    item.dueDate = date
                } else {
                    warning = "没看懂时间「\(raw)」，先按不限时间记下了"
                }
            }

            todos.add(item)
            VoiceUndo.shared.record(.removeTodo(item.id), label: "加待办「\(title)」")
            output.addCard(.todo(TodoCard(
                title: title,
                detail: item.dueDate.map { Format.relative($0) },
                state: .added,
                todoID: item.id
            )))

            var payload: [String: Any] = [
                "added": title,
                "todo_id": item.id.uuidString,
                "active_count": todos.active.count
            ]
            if let warning {
                payload["warning"] = warning
            }
            return json(payload)
        }

        let items: [[String: Any]] = todos.active.prefix(10).map { item -> [String: Any] in
            [
                "title": item.title,
                "priority": item.priority.label,
                "due": item.dueDate.map { Format.relative($0) } ?? ""
            ]
        }
        return json(["active_count": todos.active.count, "items": items])
    }

    // MARK: - 工具描述与编码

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

    private static func json(_ object: [String: Any]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: object),
              let text = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return text
    }
}

@MainActor
final class OneShotLocation: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation?, Never>?

    func request() async -> CLLocation? {
        await withCheckedContinuation { continuation in
            self.continuation = continuation
            manager.delegate = self
            manager.desiredAccuracy = kCLLocationAccuracyKilometer

            switch manager.authorizationStatus {
            case .authorizedWhenInUse, .authorizedAlways:
                requestLocationWithTimeout()
            case .notDetermined:
                // 授权弹窗要等用户，给一个宽松上限；
                // 但绝不能没有上限，否则 continuation 永不返回会把助手永久卡在「思考中」
                manager.requestWhenInUseAuthorization()
                DispatchQueue.main.asyncAfter(deadline: .now() + 60) { [weak self] in
                    self?.finish(nil)
                }
            default:
                finish(nil)
            }
        }
    }

    private func requestLocationWithTimeout() {
        manager.requestLocation()
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
            self?.finish(nil)
        }
    }

    private func finish(_ location: CLLocation?) {
        guard let continuation else { return }
        self.continuation = nil
        continuation.resume(returning: location)
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        finish(locations.last)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finish(nil)
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard continuation != nil else { return }
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            requestLocationWithTimeout()
        case .denied, .restricted:
            finish(nil)
        default:
            break
        }
    }
}

/// 拒绝指向内网/本机的重定向，否则一个公网 URL 可以 302 到 127.0.0.1
private final class SafeRedirectDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        if let host = request.url?.host, AssistantToolbox.isBlockedHost(host) {
            completionHandler(nil)
        } else {
            completionHandler(request)
        }
    }
}
