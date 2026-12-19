import SwiftUI

struct CommentsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    let target: CommentTarget
    @State private var thread: Live<CommentThread>
    @State private var draft = ""
    @State private var replying: Comment?
    @FocusState private var composing: Bool

    init(target: CommentTarget) {
        self.target = target
        let kind = target.kind
        let id = target.id
        _thread = State(initialValue: Live { BMKit.comments(kind, target: id) })
    }

    var body: some View {
        let state = thread.value
        VStack(spacing: 0) {
        List {
            Group {
                if let state, !state.items.isEmpty {
                    ForEach(state.items) { comment in
                        CommentRow(comment: comment, target: target) { liked in
                            guard app.requireSignIn() else {
                                return
                            }
                            BMKit.likeComment(liked.id, kind: target.kind, target: target.id, on: !liked.liked)
                        } reply: { chosen in
                            guard app.requireSignIn() else {
                                return
                            }
                            replying = chosen
                            composing = true
                        }
                    }
                    MoreFooter(loading: state.loading, more: state.more, problem: state.problem) {
                        BMKit.moreComments(target.kind, target: target.id)
                    }
                } else {
                    LoadState(loading: state?.loading ?? true, problem: state?.problem ?? "", empty: "还没有评论，来抢沙发吧") {
                        BMKit.moreComments(target.kind, target: target.id)
                    }
                    .listRowSeparator(.hidden)
                }
            }
            .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        composer(posting: state?.posting ?? false)
        }
        .pageBackground()
        .navigationTitle(state.map { $0.total > 0 ? "评论 (\(Format.count(Int64($0.total))))" : "评论" } ?? "评论")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await thread.follow()
        }
    }

    private func composer(posting: Bool) -> some View {
        HStack(spacing: 10) {
            TextField(replying.map { "回复 \($0.nickname)" } ?? "说点什么…", text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .focused($composing)
                .accessibilityIdentifier("comments.composer")
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(theme.surfaceSunken, in: RoundedRectangle(cornerRadius: 18))
                .onTapGesture {
                    app.requireSignIn()
                }
            Button {
                let content = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !content.isEmpty, app.requireSignIn() else {
                    return
                }
                BMKit.postComment(content, kind: target.kind, target: target.id, replyTo: replying?.id ?? 0)
                draft = ""
                replying = nil
                composing = false
            } label: {
                if posting {
                    ProgressView()
                } else {
                    Icon(.send, size: 20)
                }
            }
            .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty || posting)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(theme.panel)
        .overlay(alignment: .top) {
            Rectangle().fill(theme.divider).frame(height: 1)
        }
    }
}

private struct CommentRow: View {
    @Environment(\.theme) private var theme
    let comment: Comment
    let target: CommentTarget
    var nested = false
    var direct = false
    var slot: TreeSlot?
    let like: (Comment) -> Void
    let reply: (Comment) -> Void
    @State private var open = false

    var body: some View {
        HStack(alignment: .top, spacing: nested ? 10 : 12) {
            CoverImage(url: comment.avatar, size: 100, corner: nested ? 14 : 18, placeholder: .user)
                .frame(width: nested ? CommentTree.replyAvatar : 36, height: nested ? CommentTree.replyAvatar : 36)
                .anchorPreference(key: TreeAnchors.self, value: .bounds) { bounds in
                    [TreeAnchor(slot: slot ?? TreeSlot(key: -1, parent: -2), bounds: bounds)]
                }
            VStack(alignment: .leading, spacing: 6) {
                Text(comment.nickname)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(theme.textSecondary)
                Group {
                    if comment.replyTo.isEmpty || !nested || direct {
                        Text(comment.content)
                    } else {
                        Text("回复 \(comment.replyTo)：").foregroundColor(theme.textMuted) + Text(comment.content)
                    }
                }
                .font(.callout)
                .foregroundStyle(theme.textPrimary)
                .textSelection(.enabled)
                if !comment.replyTo.isEmpty && !nested {
                    Text(comment.replyTo)
                        .font(.footnote)
                        .foregroundStyle(theme.textMuted)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(theme.surfaceSunken, in: RoundedRectangle(cornerRadius: 8))
                }
                meta
                if open && !nested {
                    FloorPanel(comment: comment, target: target, like: like, reply: reply) {
                        toggle()
                    }
                    .transition(.opacity)
                }
            }
        }
        .padding(.vertical, nested ? 0 : 4)
        .backgroundPreferenceValue(TreeAnchors.self) { anchors in
            if !nested && open {
                GeometryReader { proxy in
                    CommentTree(anchors: anchors.map { ($0.slot, proxy[$0.bounds]) })
                        .stroke(theme.textFaint.opacity(0.6),
                                style: StrokeStyle(lineWidth: 1, dash: [CommentTree.dash, CommentTree.dash]))
                }
            }
        }
        .contentShape(Rectangle())
        .swipeActions(edge: .trailing) {
            Button("回复") { reply(comment) }
                .tint(theme.accent)
        }
        .onAppear {
            if !nested && comment.replies > 0 {
                open = floorOpen
            }
        }
    }

    private var floorOpen: Bool {
        (try? JSONDecoder().decode(CommentFloor.self, from: BMKit.floor(target.kind, target: target.id,
                                                                        parent: comment.id)))?.open ?? false
    }

    private var meta: some View {
        HStack(spacing: 10) {
            Text([comment.when, comment.location.isEmpty ? "" : "IP属地：\(comment.location)"]
                .filter { !$0.isEmpty }.joined(separator: "  "))
                .font(.caption)
                .foregroundStyle(theme.textFaint)
                .lineLimit(1)
            if !nested && comment.replies > 0 {
                Button(action: toggle) {
                    Text(open ? "收起回复" : "\(comment.replies)条回复")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(theme.accentText)
                        .frame(minHeight: 36)
                        .padding(.horizontal, 6)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("comment.replies.\(comment.id)")
            }
            Spacer(minLength: 0)
            Button {
                reply(comment)
            } label: {
                Icon(.reply, size: 16)
                    .foregroundStyle(theme.textMuted)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("回复")
            Button {
                like(comment)
            } label: {
                HStack(spacing: 4) {
                    if comment.likes > 0 {
                        Text(Format.count(comment.likes))
                            .font(.caption.monospacedDigit())
                    }
                    Icon(.thumbsUp, size: 16)
                }
                .foregroundStyle(comment.liked ? theme.accent : theme.textMuted)
                .frame(minWidth: 36, minHeight: 36)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(comment.liked ? "取消点赞" : "点赞")
        }
    }

    private func toggle() {
        BMKit.toggleFloor(target.kind, target: target.id, parent: comment.id)
        withAnimation(.easeOut(duration: 0.22)) {
            open.toggle()
        }
    }
}

private struct FloorPanel: View {
    @Environment(\.theme) private var theme
    let comment: Comment
    let target: CommentTarget
    let like: (Comment) -> Void
    let reply: (Comment) -> Void
    let fold: () -> Void
    @State private var floor: Live<CommentFloor>

    init(comment: Comment, target: CommentTarget, like: @escaping (Comment) -> Void,
         reply: @escaping (Comment) -> Void, fold: @escaping () -> Void) {
        self.comment = comment
        self.target = target
        self.like = like
        self.reply = reply
        self.fold = fold
        let kind = target.kind
        let id = target.id
        let parent = comment.id
        _floor = State(initialValue: Live { BMKit.floor(kind, target: id, parent: parent) })
    }

    var body: some View {
        let state = floor.value
        let items = state?.items ?? []
        let nodes = CommentTree.arrange(items)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(nodes.enumerated()), id: \.element.id) { k, node in
                CommentRow(comment: items[node.index], target: target, nested: true, direct: node.direct,
                           slot: TreeSlot(key: k, parent: node.parent), like: like, reply: reply)
                    .padding(.leading, CGFloat(node.depth) * CommentTree.indent)
                    .padding(.top, 10)
                    .padding(.bottom, 8)
            }
            HStack(spacing: 20) {
                if let state, state.loading {
                    ProgressView()
                        .controlSize(.small)
                        .frame(height: 32)
                } else if let state, !state.problem.isEmpty {
                    Text(state.problem)
                        .font(.caption)
                        .foregroundStyle(theme.danger)
                        .lineLimit(1)
                    link("重试") {
                        BMKit.moreFloor(target.kind, target: target.id, parent: comment.id)
                    }
                } else if let state, state.more {
                    link("加载更多回复") {
                        BMKit.moreFloor(target.kind, target: target.id, parent: comment.id)
                    }
                } else if let state, state.items.isEmpty {
                    Text("还没有回复")
                        .font(.caption)
                        .foregroundStyle(theme.textFaint)
                        .frame(height: 32)
                }
                link("收起回复", action: fold)
            }
            .padding(.leading, items.isEmpty ? 0 : CommentTree.indent)
        }
        .animation(.easeOut(duration: 0.22), value: items.map(\.id))
        .animation(.easeOut(duration: 0.22), value: state?.loading)
        .task {
            await floor.follow()
        }
    }

    private func link(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(theme.accentText)
                .frame(minHeight: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
    }
}

struct TreeSlot: Equatable {
    let key: Int
    let parent: Int
}

private struct TreeAnchor {
    let slot: TreeSlot
    let bounds: Anchor<CGRect>
}

private struct TreeAnchors: PreferenceKey {
    static let defaultValue: [TreeAnchor] = []

    static func reduce(value: inout [TreeAnchor], nextValue: () -> [TreeAnchor]) {
        value.append(contentsOf: nextValue())
    }
}

struct CommentTree: Shape {
    static let replyAvatar: CGFloat = 28
    static let indent: CGFloat = 38
    static let stemGap: CGFloat = 6
    static let elbow: CGFloat = 10
    static let dash: CGFloat = 3
    static let maxDepth = 3

    let anchors: [(TreeSlot, CGRect)]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        var avatars: [Int: CGRect] = [:]
        var children: [Int: [Int]] = [:]
        for (slot, bounds) in anchors {
            avatars[slot.key] = bounds
            if slot.key >= 0 {
                children[slot.parent, default: []].append(slot.key)
            }
        }
        for (parent, group) in children {
            guard let from = avatars[parent] else {
                continue
            }
            let kids = group.sorted().compactMap { avatars[$0] }
            guard let lastKid = kids.last else {
                continue
            }
            let fromX = from.midX
            let fromY = from.maxY + Self.stemGap
            let endX = lastKid.minX - Self.stemGap
            let last = lastKid.midY
            let bend = max(2, min(Self.elbow, endX - fromX))
            if last - bend > fromY {
                path.move(to: CGPoint(x: fromX, y: fromY))
                path.addLine(to: CGPoint(x: fromX, y: last - bend))
            }
            for kid in kids {
                let joint = kid.midY
                path.move(to: CGPoint(x: fromX, y: joint - bend))
                path.addQuadCurve(to: CGPoint(x: fromX + bend, y: joint), control: CGPoint(x: fromX, y: joint))
                path.addLine(to: CGPoint(x: endX, y: joint))
            }
        }
        return path
    }

    struct Node {
        let index: Int
        let depth: Int
        let parent: Int
        let direct: Bool
        var id: Int { index }
    }

    static func arrange(_ items: [Comment]) -> [Node] {
        var at: [Int64: Int] = [:]
        for (i, item) in items.enumerated() where at[item.id] == nil {
            at[item.id] = i
        }
        var kids = Array(repeating: [Int](), count: items.count)
        var nested = Array(repeating: false, count: items.count)
        for (i, item) in items.enumerated() {
            guard let target = item.target, target > 0, let found = at[target], found != i else {
                continue
            }
            kids[found].append(i)
            nested[i] = true
        }
        var out: [Node] = []
        var seen = Array(repeating: false, count: items.count)
        func visit(_ index: Int, _ depth: Int, _ parent: Int, _ direct: Bool) {
            guard !seen[index] else {
                return
            }
            seen[index] = true
            out.append(Node(index: index, depth: depth, parent: parent, direct: direct))
            let me = out.count - 1
            for child in kids[index] {
                if depth + 1 < maxDepth {
                    visit(child, depth + 1, me, true)
                } else {
                    visit(child, depth, parent, false)
                }
            }
        }
        for i in items.indices where !nested[i] {
            visit(i, 0, -1, false)
        }
        for i in items.indices {
            visit(i, 0, -1, false)
        }
        return out
    }
}
