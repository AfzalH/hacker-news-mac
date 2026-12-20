import Foundation
@main struct Smoke {
    static func main() async throws {
        for feed in [Feed.top,.new,.ask,.show] {
            let start = Date()
            let stories = try await API.shared.stories(feed,query:"")
            print(feed,stories.count,Date().timeIntervalSince(start))
            assert(!stories.isEmpty)
            if feed == .top {
                let rows = try await API.shared.replies(stories[0].id)
                print("Replies",rows.count)
                for (i,row) in rows.enumerated() {
                    assert(row.count == rows.dropFirst(i+1).prefix { $0.depth > row.depth }.count)
                }
            }
        }
        let search = try await API.shared.stories(.top,query:"Swift")
        print("Search",search.count)
        assert(!search.isEmpty)
    }
}
