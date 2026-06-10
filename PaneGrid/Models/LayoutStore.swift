import Foundation
import Combine

final class LayoutStore: ObservableObject {
    static let shared = LayoutStore()

    @Published var layouts: [Layout] = []
    @Published var activeLayoutID: UUID?

    private let layoutsKey = "savedLayouts"
    private let activeLayoutKey = "activeLayoutID"

    private init() {
        load()
        if layouts.isEmpty {
            layouts = LayoutTemplates.all
            activeLayoutID = layouts.first?.id
            save()
        }
    }

    var activeLayout: Layout? {
        layouts.first { $0.id == activeLayoutID }
    }

    func activate(_ layout: Layout) {
        activeLayoutID = layout.id
        save()
    }

    func add(_ layout: Layout) {
        layouts.append(layout)
        save()
    }

    func update(_ layout: Layout) {
        guard let idx = layouts.firstIndex(where: { $0.id == layout.id }) else { return }
        layouts[idx] = layout
        save()
    }

    func delete(_ id: UUID) {
        layouts.removeAll { $0.id == id }
        if activeLayoutID == id { activeLayoutID = layouts.first?.id }
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(layouts) {
            UserDefaults.standard.set(data, forKey: layoutsKey)
        }
        if let id = activeLayoutID {
            UserDefaults.standard.set(id.uuidString, forKey: activeLayoutKey)
        }
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: layoutsKey),
           let decoded = try? JSONDecoder().decode([Layout].self, from: data) {
            layouts = decoded
        }
        if let str = UserDefaults.standard.string(forKey: activeLayoutKey),
           let id = UUID(uuidString: str) {
            activeLayoutID = id
        }
    }
}
