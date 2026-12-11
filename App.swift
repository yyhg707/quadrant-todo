import SwiftUI
import AppKit
import UniformTypeIdentifiers

extension Quadrant {
    var tint: Color {
        switch self {
        case .plan: return Color(red: 0.27, green: 0.46, blue: 0.81)
        case .doNow: return Color(red: 0.83, green: 0.36, blue: 0.35)
        case .eliminate: return Color(red: 0.43, green: 0.49, blue: 0.54)
        case .delegate: return Color(red: 0.69, green: 0.49, blue: 0.22)
        }
    }
    var symbol: String {
        switch self {
        case .plan: return "calendar"
        case .doNow: return "bolt.fill"
        case .eliminate: return "leaf"
        case .delegate: return "clock"
        }
    }
}

struct BoardView: View {
    @ObservedObject var store: TaskStore
    @State private var hideCompleted = false
    @State private var editing: Todo?
    @State private var deleting: Todo?
    @State private var notice: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text("四象限待办").font(.system(size: 27, weight: .bold, design: .rounded))
                    Text("把精力留给真正重要的事").font(.system(size: 13)).foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(store.tasks.filter { !$0.completed }.count) 项待办")
                    .font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                Toggle("隐藏已完成", isOn: $hideCompleted).toggleStyle(.checkbox)
                Button("导出", action: exportTasks).help("把所有任务保存为备份文件")
                Button("导入", action: importTasks).help("从备份文件导入任务，与现有任务合并")
            }
            HStack(spacing: 12) {
                VStack(spacing: 8) {
                    Image(systemName: "arrow.up")
                    Text("重\n要\n程\n度").multilineTextAlignment(.center)
                    Spacer()
                }
                .font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary).frame(width: 22)
                VStack(spacing: 14) {
                    HStack(spacing: 14) {
                        panel(.plan)
                        panel(.doNow)
                    }
                    HStack(spacing: 14) {
                        panel(.eliminate)
                        panel(.delegate)
                    }
                }
            }
            HStack {
                Text("拖动任务可换象限 · 双击文字可编辑").font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
                Text("紧急程度").font(.system(size: 12, weight: .medium))
                Image(systemName: "arrow.right")
            }.foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(minWidth: 760, minHeight: 560)
        .background(Color(nsColor: .windowBackgroundColor))
        .sheet(item: $editing) { task in
            EditSheet(task: task, store: store)
        }
        .alert("删除这项待办？", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
            Button("取消", role: .cancel) { deleting = nil }
            Button("删除", role: .destructive) {
                if let task = deleting { store.delete(task.id) }
                deleting = nil
            }
        } message: { Text(deleting?.title ?? "") }
        .alert("数据提示", isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
            Button("知道了") { store.errorMessage = nil }
        } message: { Text(store.errorMessage ?? "") }
        .alert("提示", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
            Button("好") { notice = nil }
        } message: { Text(notice ?? "") }
    }
    private func exportTasks() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "四象限待办备份-\(Date().formatted(.iso8601.year().month().day())).json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if store.exportData(to: url) { notice = "已导出 \(store.tasks.count) 项任务：\n\(url.path)" }
    }
    private func importTasks() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url, let count = store.importData(from: url) else { return }
        notice = count == 0 ? "没有新任务需要导入（可能已经导入过了）。" : "已导入 \(count) 项任务。"
    }
    private func panel(_ q: Quadrant) -> some View {
        QuadrantPanel(quadrant: q, store: store, hideCompleted: hideCompleted,
                      onEdit: { editing = $0 }, onDelete: { deleting = $0 })
    }
}

struct QuadrantPanel: View {
    let quadrant: Quadrant
    @ObservedObject var store: TaskStore
    let hideCompleted: Bool
    let onEdit: (Todo) -> Void
    let onDelete: (Todo) -> Void
    @State private var draft = ""
    @State private var targeted = false
    private var tasks: [Todo] {
        store.tasks.filter { $0.quadrant == quadrant && (!hideCompleted || !$0.completed) }
            .sorted { !$0.completed && $1.completed }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: quadrant.symbol).font(.system(size: 16, weight: .semibold))
                VStack(alignment: .leading, spacing: 3) {
                    Text(quadrant.title).font(.system(size: 17, weight: .semibold))
                    Text(quadrant.subtitle).font(.system(size: 11)).opacity(0.8)
                }
                Spacer()
                Text("\(store.tasks.filter { $0.quadrant == quadrant && !$0.completed }.count)")
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 9).padding(.vertical, 5)
                    .background(quadrant.tint.opacity(0.10), in: Capsule())
            }.foregroundStyle(quadrant.tint)
            ScrollView {
                LazyVStack(spacing: 7) {
                    if tasks.isEmpty {
                        Text("留一点空间，给接下来的事")
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 60)
                    }
                    ForEach(tasks) { task in
                        HStack(alignment: .top, spacing: 9) {
                            Button { store.toggle(task.id) } label: {
                                Image(systemName: task.completed ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 18))
                                    .foregroundStyle(task.completed ? quadrant.tint : Color.secondary.opacity(0.6))
                            }.buttonStyle(.plain)
                                .accessibilityLabel(task.completed ? "取消完成：\(task.title)" : "完成：\(task.title)")
                            Text(task.title).font(.system(size: 13))
                                .strikethrough(task.completed)
                                .foregroundStyle(task.completed ? .secondary : .primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                                .onTapGesture(count: 2) { onEdit(task) }
                            Menu {
                                Button("编辑") { onEdit(task) }
                                Menu("移到象限") {
                                    ForEach(Quadrant.allCases) { q in
                                        Button(q.subtitle) { store.move(task.id, to: q) }
                                    }
                                }
                                Button("删除", role: .destructive) { onDelete(task) }
                            } label: {
                                Image(systemName: "ellipsis").foregroundStyle(.secondary)
                            }.menuStyle(.borderlessButton).fixedSize().frame(width: 20)
                                .accessibilityLabel("任务操作：\(task.title)")
                        }
                        .padding(10)
                        .background(Color(nsColor: .controlBackgroundColor).opacity(0.9), in: RoundedRectangle(cornerRadius: 9))
                        .draggable("quadrant-todo:\(task.id.uuidString)")
                    }
                }.padding(.bottom, 2)
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack(spacing: 8) {
                TextField("添加待办…", text: $draft).textFieldStyle(.plain)
                    .accessibilityLabel("添加待办：\(quadrant.subtitle)")
                    .onSubmit(add)
                Button(action: add) {
                    Image(systemName: "plus.circle.fill").font(.system(size: 21)).foregroundStyle(quadrant.tint)
                }.buttonStyle(.plain).disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityLabel("新增：\(quadrant.subtitle)")
            }.padding(10)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 9))
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(quadrant.tint.opacity(targeted ? 0.16 : 0.055), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(quadrant.tint.opacity(targeted ? 0.7 : 0.16), lineWidth: targeted ? 2 : 1))
        .dropDestination(for: String.self) { items, _ in
            var moved = false
            for item in items where item.hasPrefix("quadrant-todo:") {
                if let id = UUID(uuidString: String(item.dropFirst("quadrant-todo:".count))) {
                    moved = store.move(id, to: quadrant) || moved
                }
            }
            return moved
        } isTargeted: { targeted = $0 }
    }
    private func add() {
        if store.add(draft, to: quadrant) { draft = "" }
    }
}

struct EditSheet: View {
    let task: Todo
    @ObservedObject var store: TaskStore
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @FocusState private var focused: Bool
    init(task: Todo, store: TaskStore) {
        self.task = task
        self.store = store
        _title = State(initialValue: task.title)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("编辑待办").font(.title3.bold())
            TextField("待办内容", text: $title).textFieldStyle(.roundedBorder).focused($focused)
                .onSubmit(save)
            HStack {
                Spacer()
                Button("取消") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("保存", action: save).keyboardShortcut(.defaultAction)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }.padding(24).frame(width: 400).onAppear { focused = true }
    }
    private func save() {
        if store.edit(task.id, title: title) { dismiss() }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { sender.windows.first?.makeKeyAndOrderFront(nil) }
        return true
    }
}

@main
struct QuadrantTodoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var store = TaskStore()
    var body: some Scene {
        Window("四象限待办", id: "board") {
            BoardView(store: store)
        }.defaultSize(width: 1000, height: 740)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .appInfo) {
                Button("打开数据文件夹") {
                    let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                        .appendingPathComponent("QuadrantTodo")
                    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }
}
