import Foundation

enum Feed: String, CaseIterable {
    case top = "Top", new = "New", ask = "Ask", show = "Show", saved = "Saved"
}
struct Story: Codable, Identifiable {
    let objectID, title, author: String
    let url, story_text: String?
    let points, num_comments: Int?
    let created_at_i: Int
    var id: String { objectID }
    var discussion: URL { URL(string: "https://news.ycombinator.com/item?id=\(id)")! }
    var link: URL? {
        guard let url, let u = URL(string: url), ["http","https"].contains(u.scheme?.lowercased()), u.host != nil else { return nil }
        return u
    }
    var domain: String {
        let name = link?.host ?? "news.ycombinator.com"
        return name.hasPrefix("www.") ? String(name.dropFirst(4)) : name
    }
}
func age(_ time: Int) -> String {
    let seconds = max(0,Int(Date().timeIntervalSince1970) - time)
    for (unit,label) in [(31536000,"y"),(86400,"d"),(3600,"h"),(60,"m")] where seconds >= unit {
        return "\(seconds/unit)\(label)"
    }
    return "now"
}

func clean(_ html: String?) -> String {
    var s = (html ?? "").replacingOccurrences(of:"<p>",with:"\n\n")
        .replacingOccurrences(of:"<br>",with:"\n")
        .replacingOccurrences(of:"<pre>",with:"\n")
        .replacingOccurrences(of:"<[^>]*>",with:"",options:.regularExpression)
    for (entity,value) in [("&lt;","<"),("&gt;",">"),("&quot;","\""),("&#x27;","'"),("&#39;","'"),("&#x2F;","/"),("&amp;","&")] {
        s = s.replacingOccurrences(of:entity,with:value)
    }
    return s.trimmingCharacters(in:.whitespacesAndNewlines)
}
struct Node: Decodable {
    let id, created_at_i: Int
    let author, text: String?
    let children: [Node]
}
struct Reply: Identifiable {
    let id, time, depth, count: Int
    let author, body: String
}
func flatten(_ node: Node) -> [Reply] {
    var rows = [Reply]()
    func walk(_ item: Node, _ level: Int) {
        let index = rows.count
        rows.append(Reply(id:item.id,time:item.created_at_i,depth:level,count:0,author:item.author ?? "deleted",body:clean(item.text ?? "[deleted]")))
        for child in item.children { walk(child,level+1) }
        let row = rows[index]
        rows[index] = Reply(id:row.id,time:row.time,depth:level,count:rows.count-index-1,author:row.author,body:row.body)
    }
    for child in node.children { walk(child,0) }
    return rows
}
actor API {
    static let shared = API()
    struct Results: Decodable { let hits: [Story] }
    private func get<T:Decodable>(_ url: URL) async throws -> T {
        let (data,response) = try await URLSession.shared.data(for: URLRequest(url:url,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:url.host == "hacker-news.firebaseio.com" ? 1.5 : 12))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(T.self,from:data)
    }
    func rank() async -> [Int] {
        (try? await get(URL(string:"https://hacker-news.firebaseio.com/v0/topstories.json")!)) ?? []
    }
    func stories(_ feed: Feed, query: String) async throws -> [Story] {
        let front = query.isEmpty && feed == .top
        async let ids = front ? rank() : []
        let tag = front ? "front_page" : feed == .ask ? "ask_hn" : feed == .show ? "show_hn" : "story"
        let endpoint = query.isEmpty && !front ? "search_by_date" : "search"
        var parts = URLComponents(string:"https://hn.algolia.com/api/v1/"+endpoint)!
        parts.queryItems = [URLQueryItem(name:"tags",value:tag),URLQueryItem(name:"hitsPerPage",value:"60"),URLQueryItem(name:"query",value:query)]
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of:"+",with:"%2B")
        let result: Results = try await get(parts.url!)
        let order = await ids.map(String.init)
        return front ? result.hits.sorted { (order.firstIndex(of:$0.id) ?? 999) < (order.firstIndex(of:$1.id) ?? 999) } : result.hits
    }
    func replies(_ id: String) async throws -> [Reply] {
        let root: Node = try await get(URL(string:"https://hn.algolia.com/api/v1/items/"+id)!)
        return flatten(root)
    }
}
