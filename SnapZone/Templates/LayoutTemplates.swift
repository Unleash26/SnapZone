import Foundation

enum LayoutTemplates {
    static var all: [Layout] { [half, threeColumns, fourGrid, ultrawideMain, ultrawideSidebar] }

    static var half: Layout {
        Layout(name: "Half", zones: [
            Zone(frame: CodableRect(x: 0.0, y: 0.0, width: 0.5, height: 1.0), colorIndex: 0),
            Zone(frame: CodableRect(x: 0.5, y: 0.0, width: 0.5, height: 1.0), colorIndex: 1),
        ], isTemplate: true)
    }

    static var threeColumns: Layout {
        let w = 1.0 / 3.0
        return Layout(name: "Three Columns", zones: [
            Zone(frame: CodableRect(x: 0.0,     y: 0.0, width: w, height: 1.0), colorIndex: 0),
            Zone(frame: CodableRect(x: w,        y: 0.0, width: w, height: 1.0), colorIndex: 1),
            Zone(frame: CodableRect(x: w * 2.0, y: 0.0, width: w, height: 1.0), colorIndex: 2),
        ], isTemplate: true)
    }

    static var fourGrid: Layout {
        Layout(name: "Four Grid", zones: [
            Zone(frame: CodableRect(x: 0.0, y: 0.0, width: 0.5, height: 0.5), colorIndex: 0),
            Zone(frame: CodableRect(x: 0.5, y: 0.0, width: 0.5, height: 0.5), colorIndex: 1),
            Zone(frame: CodableRect(x: 0.0, y: 0.5, width: 0.5, height: 0.5), colorIndex: 2),
            Zone(frame: CodableRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5), colorIndex: 3),
        ], isTemplate: true)
    }

    static var ultrawideMain: Layout {
        Layout(name: "Ultrawide 3:5:2", zones: [
            Zone(frame: CodableRect(x: 0.0, y: 0.0, width: 0.30, height: 1.0), colorIndex: 0),
            Zone(frame: CodableRect(x: 0.3, y: 0.0, width: 0.50, height: 1.0), colorIndex: 1),
            Zone(frame: CodableRect(x: 0.8, y: 0.0, width: 0.20, height: 1.0), colorIndex: 2),
        ], isTemplate: true)
    }

    static var ultrawideSidebar: Layout {
        Layout(name: "Ultrawide Sidebar", zones: [
            Zone(frame: CodableRect(x: 0.00, y: 0.0, width: 0.25, height: 1.0),  colorIndex: 0),
            Zone(frame: CodableRect(x: 0.25, y: 0.0, width: 0.55, height: 1.0),  colorIndex: 1),
            Zone(frame: CodableRect(x: 0.80, y: 0.0, width: 0.20, height: 0.5),  colorIndex: 2),
            Zone(frame: CodableRect(x: 0.80, y: 0.5, width: 0.20, height: 0.5),  colorIndex: 3),
        ], isTemplate: true)
    }
}
