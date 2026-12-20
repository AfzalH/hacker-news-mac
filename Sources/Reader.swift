import SwiftUI

let orange = Color(red:0.94, green:0.32, blue:0.075)
let ink = Color.primary
let muted = Color.secondary

func stored(_ key:String) -> [Story] {
    guard let data = UserDefaults.standard.data(forKey:key) else { return [] }
    return (try? JSONDecoder().decode([Story].self,from:data)) ?? []
}
func persist(_ stories:[Story], _ key:String) {
    UserDefaults.standard.set(try? JSONEncoder().encode(stories),forKey:key)
}
func copyURL(_ url:URL) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(url.absoluteString,forType:.string)
}

@main struct HackerNews: App {
    var body: some Scene {
        Window("Hacker News",id:"reader") { Reader().frame(minWidth:890,minHeight:580).tint(orange) }
            .windowStyle(.hiddenTitleBar).defaultSize(width:1170,height:800)
            .windowResizability(.contentMinSize)
    }
}

struct Reader: View {
    @Environment(\.colorScheme) var scheme
    @State var feed = Feed.top
    @State var query = ""
    @State var stories = stored("Top")
    @State var saved = stored("Saved")
    @State var selection: String?
    @State var refresh = 0
    @State var loading = false
    @State var failed = false
    @FocusState var searching: Bool
    var term:String { query.trimmingCharacters(in:.whitespacesAndNewlines) }
    var key:String { "\(feed.rawValue)-\(term)-\(refresh)" }
    var visible:[Story] {
        feed == .saved ? saved.filter { term.isEmpty || ($0.title+" "+$0.domain).localizedCaseInsensitiveContains(term) } : stories
    }
    var current:Story? { visible.first { $0.id == selection } ?? visible.first }
    func bookmarked(_ story:Story) -> Bool { saved.contains { $0.id == story.id } }
    func toggle(_ story:Story) {
        if bookmarked(story) { saved.removeAll { $0.id == story.id } }
        else { saved.insert(story,at:0) }
        persist(saved,"Saved")
    }
    func move(_ step:Int) {
        guard let index = visible.firstIndex(where: { $0.id == current?.id }),visible.indices.contains(index+step) else { return }
        selection = visible[index+step].id
    }
    func load() async {
        let category = feed, search = term
        failed = false
        loading = category != .saved
        guard loading else { return }
        do {
            if !search.isEmpty { try await Task.sleep(for:.milliseconds(250)) }
            let items = try await API.shared.stories(category,query:search)
            try Task.checkCancellation()
            let prior = current?.id
            stories = items
            selection = items.first { $0.id == prior }?.id
            if search.isEmpty { persist(items,category.rawValue) }
        } catch {
            if Task.isCancelled { return }
            failed = true
        }
        loading = false
    }
    var body: some View {
        GeometryReader { geo in
            HStack(spacing:0) {
                sidebar.frame(width:min(430,max(340,geo.size.width*0.355)))
                    .background(scheme == .dark ? Color(white:0.105) : Color(red:0.975,green:0.971,blue:0.958))
                Divider()
                if let story = current {
                    Discussion(story:story,saved:bookmarked(story),refresh:refresh) { toggle(story) }
                        .id(story.id)
                } else {
                    VStack(spacing:12) {
                        if loading { ProgressView().controlSize(.small) }
                        else {
                            Image(systemName:feed == .saved ? "bookmark" : "newspaper").font(.largeTitle)
                            Text(failed ? "Couldn’t load stories" : feed == .saved && term.isEmpty ? "Bookmark a story to read it here" : "No stories found")
                        }
                    }.foregroundStyle(muted).frame(maxWidth:.infinity,maxHeight:.infinity)
                }
            }
        }.background(scheme == .dark ? Color(white:0.135) : Color.white)
        .ignoresSafeArea(.container,edges:.top)
        .task(id:key) { await load() }
        .onChange(of:term) { _,_ in
            selection = nil
            stories = term.isEmpty ? stored(feed.rawValue) : []
        }
        .background {
            Group {
                Button("Search") { searching = true }.keyboardShortcut("f")
                Button("Next") { move(1) }.keyboardShortcut(.downArrow,modifiers:.command)
                Button("Previous") { move(-1) }.keyboardShortcut(.upArrow,modifiers:.command)
                Button("Open") { if let s = current { NSWorkspace.shared.open(s.link ?? s.discussion) } }.keyboardShortcut("o")
            }.opacity(0).allowsHitTesting(false)
        }
    }
    var sidebar:some View {
        VStack(spacing:0) {
            HStack(spacing:10) {
                Text("Y").font(.system(size:21,weight:.medium)).foregroundStyle(.white)
                    .frame(width:31,height:31).background(orange,in:RoundedRectangle(cornerRadius:8))
                Text("Hacker News").font(.system(size:23,weight:.bold)).tracking(-0.9)
                Spacer()
                if loading { ProgressView().controlSize(.small) }
                Button { refresh += 1 } label: { Image(systemName:"arrow.clockwise").frame(width:26,height:28) }
                    .keyboardShortcut("r").help("Refresh (⌘R)")
            }.padding(.top,40).padding(.bottom,19)
            HStack(spacing:8) {
                Image(systemName:"magnifyingglass")
                TextField(feed == .saved ? "Search saved stories" : "Search Hacker News",text:$query).textFieldStyle(.plain)
                    .focused($searching).foregroundStyle(ink).onExitCommand { query = ""; searching = false }
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName:"xmark.circle.fill") }
                } else { Text("⌘F").font(.caption) }
            }.foregroundStyle(muted).padding(.horizontal,11).frame(height:34)
                .background(ink.opacity(0.048),in:RoundedRectangle(cornerRadius:9))
            HStack(spacing:0) {
                ForEach(Feed.allCases,id:\.self) { item in
                    Button {
                        guard item != feed else { return }
                        feed = item
                        query = ""; selection = nil; searching = false
                        stories = stored(item.rawValue)
                    } label: {
                        Text(item.rawValue).font(.system(size:13,weight:.semibold))
                            .foregroundStyle(feed == item ? orange : muted)
                            .frame(maxWidth:.infinity).frame(height:44).contentShape(Rectangle())
                            .overlay(alignment:.bottom) { if item == feed { Capsule().fill(orange).frame(height:2.5) } }
                    }
                }
            }.padding(.top,5)
            Divider()
            if failed {
                HStack { Text("Refresh failed"); Spacer(); Button("Retry") { refresh += 1 }.foregroundStyle(orange) }.padding(10)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing:0) {
                        ForEach(Array(visible.enumerated()),id:\.element.id) { index,story in
                            StoryRow(index:index+1,story:story,selected:current?.id == story.id,saved:bookmarked(story))
                                .onTapGesture { searching = false; selection = story.id }
                                .contextMenu {
                                    Button(bookmarked(story) ? "Remove Bookmark" : "Save Story") { toggle(story) }
                                    Button("Open in Browser") { NSWorkspace.shared.open(story.link ?? story.discussion) }
                                    Button("Copy Discussion Link") { copyURL(story.discussion) }
                                }.id(story.id)
                        }
                    }
                }.onChange(of:current?.id) { _,id in if let id { proxy.scrollTo(id) } }
            }.padding(.horizontal,-20)
        }.padding(.horizontal,20).buttonStyle(.plain)
    }
}
struct StoryRow:View {
    let index:Int, story:Story, selected:Bool, saved:Bool
    @State var hover = false
    var body:some View {
        HStack(alignment:.top,spacing:12) {
            Text(String(format:"%02d",index)).font(.system(size:12,weight:.medium,design:.monospaced))
                .foregroundStyle(selected ? orange : muted).padding(.top,3)
            VStack(alignment:.leading,spacing:7) {
                Text(story.title).font(.system(size:16,weight:.semibold)).tracking(-0.25).lineSpacing(2).fixedSize(horizontal:false,vertical:true)
                HStack(spacing:5) {
                    Image(systemName:"arrowtriangle.up.fill").font(.system(size:9)).foregroundStyle(orange)
                    Text("\(story.points ?? 0)")
                    Image(systemName:"bubble.left").font(.system(size:11)).padding(.leading,4)
                    Text("\(story.num_comments ?? 0)")
                    Text("·  "+age(story.created_at_i)+"  ·  "+story.domain).lineLimit(1).truncationMode(.tail)
                    Spacer(minLength:0)
                    if saved { Image(systemName:"bookmark.fill").foregroundStyle(orange) }
                }.font(.system(size:12)).foregroundStyle(muted)
            }
        }.padding(.horizontal,20).padding(.vertical,16)
        .background(selected ? orange.opacity(0.105) : ink.opacity(hover ? 0.04 : 0))
        .overlay(alignment:.leading) { if selected { Rectangle().fill(orange).frame(width:3) } }
        .overlay(alignment:.bottom) { Divider().padding(.leading,47) }
        .contentShape(Rectangle()).onHover { hover = $0 }
    }
}
