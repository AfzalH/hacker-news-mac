import SwiftUI

@MainActor final class Threads {
    static let shared = Threads()
    var items = [String:[Reply]]()
    var order = [String]()
    func put(_ id:String,_ replies:[Reply]) {
        order.removeAll { $0 == id }
        order.append(id)
        items[id] = replies
        if order.count > 15 { items.removeValue(forKey:order.removeFirst()) }
    }
}

struct Discussion:View {
    let story:Story, saved:Bool, refresh:Int, toggle:()->Void
    @State var replies:[Reply]?
    @State var hidden = Set<Int>()
    @State var failed = false
    @State var retry = 0
    @State var copied = false
    @AppStorage("typeSize") var size = 16.0
    var rows:[Reply] {
        var skip = 0
        return (replies ?? []).filter { row in
            if skip > 0 { skip -= 1; return false }
            if hidden.contains(row.id) { skip = row.count }
            return true
        }
    }
    var body:some View {
        VStack(spacing:0) {
            HStack(spacing:18) {
                Text("Discussion").font(.system(size:14,weight:.semibold)).foregroundStyle(muted)
                Spacer()
                Menu {
                    Button("Larger Text") { size += 1 }.disabled(size >= 23).keyboardShortcut("+")
                    Button("Smaller Text") { size -= 1 }.disabled(size <= 13).keyboardShortcut("-")
                    Button("Default Size") { size = 16 }.keyboardShortcut("0")
                } label: { Image(systemName:"textformat.size") }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                Button(action:toggle) { Image(systemName:saved ? "bookmark.fill" : "bookmark").foregroundStyle(saved ? orange : ink) }
                    .keyboardShortcut("d").help("Bookmark (⌘D)")
                Button { copyURL(story.discussion); copied = true } label: { Image(systemName:copied ? "checkmark" : "link") }
                    .help("Copy discussion link").task(id:copied) {
                        if copied { try? await Task.sleep(for:.seconds(1.4)); copied = false }
                    }
                Button { NSWorkspace.shared.open(story.discussion) } label: { Image(systemName:"safari") }.help("View on Hacker News")
            }.font(.system(size:16)).buttonStyle(.plain).padding(.horizontal,28).frame(height:57)
            Divider()
            ScrollView {
                LazyVStack(alignment:.leading,spacing:0) {
                    header
                    if failed {
                        HStack { Text("Couldn’t update comments."); Button("Retry") { retry += 1 } }.padding(.vertical)
                    }
                    if replies == nil && !failed { ProgressView().controlSize(.small).padding(.vertical,24) }
                    if replies?.isEmpty == true { Text("No comments yet").foregroundStyle(muted).padding(.vertical,24) }
                    ForEach(rows) { row in
                        Comment(row:row,collapsed:hidden.contains(row.id),op:row.author == story.author,size:size) {
                            if !hidden.insert(row.id).inserted { hidden.remove(row.id) }
                        }
                    }
                }.frame(maxWidth:740,alignment:.leading).padding(.horizontal,40).padding(.bottom,50).frame(maxWidth:.infinity)
            }
        }.task(id:[refresh,retry]) {
            failed = false
            replies = Threads.shared.items[story.id]
            do {
                let fresh = try await API.shared.replies(story.id)
                try Task.checkCancellation()
                Threads.shared.put(story.id,fresh)
                replies = fresh
            } catch { if !Task.isCancelled { failed = true } }
        }
    }
    var header:some View {
        VStack(alignment:.leading,spacing:15) {
            Link(destination:story.link ?? story.discussion) {
                HStack(spacing:5) {
                    Text(story.domain)
                    Image(systemName:"arrow.up.right").font(.system(size:11,weight:.bold))
                }.font(.system(size:14,weight:.semibold)).foregroundStyle(orange)
            }.buttonStyle(.plain)
            Text(story.title).font(.system(size:size+18,weight:.bold,design:.serif)).tracking(-0.7)
                .fixedSize(horizontal:false,vertical:true).textSelection(.enabled)
            HStack(spacing:7) {
                Image(systemName:"arrowtriangle.up.fill").font(.caption).foregroundStyle(orange)
                Text("\(story.points ?? 0) points")
                Text("·  by")
                Text(story.author).fontWeight(.semibold).foregroundStyle(ink)
                Text("·  "+age(story.created_at_i))
            }.font(.system(size:13)).foregroundStyle(muted)
            if let body = story.story_text,!body.isEmpty {
                BodyText(content:clean(body),size:size).padding(.top,5)
            }
            HStack(spacing:8) {
                Text("Comments").font(.system(size:19,weight:.bold)).tracking(-0.45)
                Text("\(story.num_comments ?? 0)").foregroundStyle(muted).font(.system(size:14,weight:.medium))
                Spacer()
                if let replies,!replies.isEmpty {
                    Button(hidden.isEmpty ? "Collapse all" : "Expand all") {
                        hidden = hidden.isEmpty ? Set(replies.filter { $0.depth == 0 }.map(\.id)) : []
                    }.buttonStyle(.plain).foregroundStyle(muted).font(.system(size:12,weight:.medium))
                }
            }.padding(.top,20)
        }.padding(.top,33)
    }
}
struct BodyText:View {
    let content:String, size:Double
    static let detector = try? NSDataDetector(types:NSTextCheckingResult.CheckingType.link.rawValue)
    var linked:AttributedString {
        var result = AttributedString(content)
        Self.detector?.enumerateMatches(in:content,range:NSRange(content.startIndex...,in:content)) { match,_,_ in
            if let match,let url = match.url,["http","https"].contains(url.scheme),
               let range = Range(match.range,in:content),let target = Range(range,in:result) {
                result[target].link = url
            }
        }
        return result
    }
    var body:some View {
        Text(linked).font(.system(size:size)).lineSpacing(4).textSelection(.enabled)
            .fixedSize(horizontal:false,vertical:true).foregroundStyle(ink.opacity(0.88))
    }
}
struct Comment:View {
    let row:Reply, collapsed:Bool, op:Bool, size:Double, toggle:()->Void
    var color:Color {
        let colors:[Color] = [.teal,.indigo,orange,.purple,.blue,.green,.pink]
        return colors[row.author.utf8.reduce(0) { $0+Int($1) } % colors.count]
    }
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            Button(action:toggle) {
                HStack(spacing:8) {
                    Text(String(row.author.prefix(1)).uppercased()).font(.system(size:13,weight:.bold,design:.rounded))
                        .foregroundStyle(color).frame(width:25,height:25).background(color.opacity(0.14),in:Circle())
                    Text(row.author).font(.system(size:14,weight:.semibold))
                    if op { Text("OP").font(.caption.bold()).foregroundStyle(orange) }
                    Text(age(row.time)).foregroundStyle(muted)
                    if collapsed && row.count > 0 { Text("+\(row.count)").foregroundStyle(orange) }
                    Spacer()
                    Image(systemName:collapsed ? "chevron.right" : "chevron.down").font(.caption).foregroundStyle(muted)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            if !collapsed { BodyText(content:row.body,size:size) }
        }.padding(.vertical,row.depth == 0 ? 20 : 12)
        .padding(.leading,row.depth == 0 ? 0 : 17)
        .overlay(alignment:.leading) { if row.depth > 0 { Rectangle().fill(color.opacity(0.33)).frame(width:2) } }
        .padding(.leading,CGFloat(min(6,max(0,row.depth-1)))*20+CGFloat(row.depth > 0 ? 12 : 0))
        .overlay(alignment:.top) { if row.depth == 0 { Divider() } }
        .padding(.top,row.depth == 0 ? 10 : 0)
    }
}
