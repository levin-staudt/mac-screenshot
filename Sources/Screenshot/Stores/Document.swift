import AppKit
import Observation

@MainActor @Observable
final class Document {
    let image: CGImage
    let unit: CGFloat
    let date = Date()
    private(set) var composition: Composition
    private(set) var revision: UInt64 = 0
    @ObservationIgnored private(set) var cachedPNG: Data?
    private var past = [Composition]()
    private var future = [Composition]()
    var tool = Tool.arrow
    var ink = Ink.red
    var marker = Ink.yellow
    var thickness: CGFloat = 4
    var selected: Int?
    var zoom: CGFloat = 1
    var busy = false
    var feedback: String?
    @ObservationIgnored var finishTyping: (() -> Void)?

    init(image: CGImage, scale: CGFloat) {
        self.image = image
        unit = scale
        composition = Composition(crop: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }

    var dimensions: String { "\(Int(composition.crop.width)) × \(Int(composition.crop.height)) px" }
    var canUndo: Bool { !past.isEmpty }
    var canRedo: Bool { !future.isEmpty }
    var color: Ink {
        get { tool == .highlight ? marker : ink }
        set { if tool == .highlight { marker = newValue } else { ink = newValue } }
    }

    func choose(_ next: Tool) {
        finishTyping?()
        tool = next
        selected = nil
    }

    func undo() {
        finishTyping?()
        guard let previous = past.popLast() else { return }
        future.append(composition)
        apply(previous)
    }

    func redo() {
        guard let next = future.popLast() else { return }
        past.append(composition)
        apply(next)
    }

    func cachePNG(_ data: Data, revision: UInt64) {
        guard revision == self.revision, data.count <= 8 * 1024 * 1024 else { return }
        cachedPNG = data
    }

    private func apply(_ value: Composition) {
        cachedPNG = nil
        if composition.crop != value.crop { zoom = 1 }
        composition = value
        revision &+= 1
        selected = nil
    }

    func commit(_ mark: Annotation, replacing index: Int? = nil) {
        var next = composition
        if mark.tool == .crop {
            let crop = mark.bounds.integral.intersection(next.crop)
            guard crop.width >= 2, crop.height >= 2, crop != next.crop else { return }
            next.crop = crop
            tool = .select
        } else if let index {
            next.marks[index] = mark
        } else {
            next.marks.append(mark)
        }
        record(next)
        selected = index
    }

    func deleteSelection() {
        guard let selected else { return }
        var next = composition
        next.marks.remove(at: selected)
        record(next)
    }

    private func record(_ value: Composition) {
        past.append(composition)
        if past.count > 100 { past.removeFirst() }
        future.removeAll()
        apply(value)
    }

    func newMark(at point: CGPoint) -> Annotation {
        var mark = Annotation(tool: tool, ink: color, width: thickness * unit, start: point, end: point)
        if tool == .step {
            let highest = composition.marks.compactMap { $0.tool == .step ? Int($0.text) : nil }.max() ?? 0
            mark.text = String(highest + 1)
        }
        if tool == .pen { mark.points = [point] }
        return mark
    }
}
