import Foundation
import Combine

enum Quadrant: String, Codable, CaseIterable, Identifiable {
    case plan, doNow, eliminate, delegate
    var id: String { rawValue }
    var title: String {
        switch self {
        case .plan: return "安排计划"
        case .doNow: return "立即行动"
        case .eliminate: return "少做一点"
        case .delegate: return "尽快处理"
        }
    }
    var subtitle: String {
        switch self {
        case .plan: return "重要 · 不紧急"
        case .doNow: return "重要 · 紧急"
        case .eliminate: return "不重要 · 不紧急"
        case .delegate: return "不重要 · 紧急"
        }
    }
}

struct Todo: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var quadrant: Quadrant
    var completed = false
}

@MainActor
final class TaskStore: ObservableObject {
    @Published private(set) var tasks: [Todo] = []
    @Published var errorMessage: String?
    private let file: URL
    private var loadFailed = false

    init(file: URL? = nil) {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.file = file ?? base.appendingPathComponent("QuadrantTodo/tasks.json")
        do {
            if FileManager.default.fileExists(atPath: self.file.path) {
                tasks = try JSONDecoder().decode([Todo].self, from: Data(contentsOf: self.file))
            }
        } catch {
            loadFailed = true
            errorMessage = "无法读取待办数据，原文件已保留。请检查：\(self.file.path)\n\(error.localizedDescription)"
        }
    }

    @discardableResult
    private func commit(_ next: [Todo]) -> Bool {
        guard !loadFailed else {
            errorMessage = "原数据未能读取，为避免覆盖，暂时不能保存。请检查数据文件后重新打开。"
            return false
        }
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try encoded(next).write(to: file, options: .atomic)
            tasks = next
            return true
        } catch {
            errorMessage = "保存失败，本次操作未生效：\(error.localizedDescription)"
            return false
        }
    }

    private func encoded(_ list: [Todo]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(list)
    }

    @discardableResult
    func add(_ title: String, to quadrant: Quadrant) -> Bool {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return false }
        return commit(tasks + [Todo(title: clean, quadrant: quadrant)])
    }
    @discardableResult
    func edit(_ id: UUID, title: String) -> Bool {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, let index = tasks.firstIndex(where: { $0.id == id }) else { return false }
        var next = tasks
        next[index].title = clean
        return commit(next)
    }
    @discardableResult
    func toggle(_ id: UUID) -> Bool {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return false }
        var next = tasks
        next[index].completed.toggle()
        return commit(next)
    }
    @discardableResult
    func move(_ id: UUID, to quadrant: Quadrant) -> Bool {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return false }
        var next = tasks
        next[index].quadrant = quadrant
        return commit(next)
    }
    @discardableResult
    func delete(_ id: UUID) -> Bool {
        guard tasks.contains(where: { $0.id == id }) else { return false }
        return commit(tasks.filter { $0.id != id })
    }

    @discardableResult
    func exportData(to url: URL) -> Bool {
        do {
            let data = loadFailed ? try Data(contentsOf: file) : try encoded(tasks)
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            errorMessage = "导出失败：\(error.localizedDescription)"
            return false
        }
    }

    /// Merges tasks from a backup; returns how many were new, or nil when nothing was imported because of an error.
    func importData(from url: URL) -> Int? {
        let incoming: [Todo]
        do {
            incoming = try JSONDecoder().decode([Todo].self, from: Data(contentsOf: url))
        } catch {
            errorMessage = "导入失败，现有任务没有改动：这个文件不是四象限待办的备份。"
            return nil
        }
        var known = Set(tasks.map(\.id))
        var fresh: [Todo] = []
        for var task in incoming {
            task.title = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !task.title.isEmpty else {
                errorMessage = "导入失败，现有任务没有改动：文件里有内容为空的任务。"
                return nil
            }
            if known.insert(task.id).inserted { fresh.append(task) }
        }
        guard !fresh.isEmpty else { return 0 }
        return commit(tasks + fresh) ? fresh.count : nil
    }
}
