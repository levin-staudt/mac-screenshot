import AppKit
import CoreText

enum Tool: String, CaseIterable, Sendable {
    case select = "v", pen = "p", highlight = "h", arrow = "a", box = "r", oval = "o"
    case text = "t", step = "n", redact = "b", crop = "c"

    var info: (name: String, icon: String, hint: String) {
        switch self {
        case .select: ("Auswählen", "cursorarrow", "Objekt verschieben oder mit ⌫ löschen")
        case .pen: ("Stift", "pencil.tip", "Freihändig zeichnen")
        case .highlight: ("Textmarker", "highlighter", "Bereich farbig hervorheben")
        case .arrow: ("Pfeil", "arrow.up.right", "Ziehen für Pfeil · ⇧ für 45°")
        case .box: ("Rechteck", "rectangle", "Ziehen für Rechteck · ⇧ für Quadrat")
        case .oval: ("Ellipse", "circle", "Ziehen für Ellipse · ⇧ für Kreis")
        case .text: ("Text", "textformat", "Klicken und schreiben · ↩ zum Bestätigen")
        case .step: ("Nummer", "number.circle", "Klicken für fortlaufende Nummern")
        case .redact: ("Schwärzen", "rectangle.fill", "Bereich zum Schwärzen aufziehen")
        case .crop: ("Zuschneiden", "crop", "Rahmen ziehen und zum Zuschneiden loslassen")
        }
    }

    var usesColor: Bool { ![.select, .crop, .redact].contains(self) }
    var usesWidth: Bool { usesColor && self != .highlight }
}

enum Ink: Int, CaseIterable, Sendable {
    case red = 0xff394d, orange = 0xff8a18, yellow = 0xffda23, green = 0x17c977
    case blue = 0x2377ff, violet = 0x9652ff, black = 0x141519, white = 0xffffff

    var color: CGColor {
        CGColor(srgbRed: CGFloat(rawValue >> 16)/255, green: CGFloat(rawValue >> 8 & 255)/255,
                blue: CGFloat(rawValue & 255)/255, alpha: 1)
    }
}

extension CGRect {
    init(between a: CGPoint, and b: CGPoint) {
        self.init(x: min(a.x,b.x), y: min(a.y,b.y), width: abs(a.x-b.x), height: abs(a.y-b.y))
    }
    func clamp(_ point: CGPoint) -> CGPoint {
        CGPoint(x: min(maxX,max(minX,point.x)), y: min(maxY,max(minY,point.y)))
    }
}

struct Annotation: Sendable {
    var tool: Tool
    var ink: Ink
    var width: CGFloat
    var start: CGPoint
    var end: CGPoint
    var points = [CGPoint]()
    var text = ""

    var fontSize: CGFloat { width * (tool == .step ? 4.5 : 6.5) }
    var radius: CGFloat { max(5, width * (text.count > 2 ? 5 : 4)) }

    var line: CTLine {
        let dark = [.yellow, .white, .green, .orange].contains(ink)
        let color = tool == .step ? (dark ? Ink.black : Ink.white) : ink
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: fontSize, weight: .bold),
            .foregroundColor: NSColor(cgColor: color.color)!
        ]
        return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    }

    var bounds: CGRect {
        switch tool {
        case .text:
            return CGRect(origin: start, size: .init(width: ceil(CTLineGetTypographicBounds(line,nil,nil,nil)), height: fontSize * 1.25))
        case .step:
            return CGRect(origin: start, size: .zero).insetBy(dx: -radius, dy: -radius)
        case .pen:
            return points.reduce(CGRect(origin: start, size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }
        default: return CGRect(between: start, and: end)
        }
    }

    // Include arrowheads, the round pen cap and possible overhanging glyphs.
    var paintedBounds: CGRect {
        let inset = tool == .text || tool == .step ? fontSize : tool == .arrow ? width * 3 : width
        return bounds.insetBy(dx: -inset, dy: -inset)
    }

    func isVisibleStroke(at scale: CGFloat) -> Bool {
        if tool == .pen {
            return points.contains { hypot($0.x - start.x, $0.y - start.y) * scale > 1 }
        }
        return hypot(end.x - start.x, end.y - start.y) * scale > 1
    }

    func contains(_ point: CGPoint, tolerance: CGFloat) -> Bool {
        guard bounds.insetBy(dx: -tolerance, dy: -tolerance).contains(point) else { return false }
        if tool == .arrow || tool == .pen {
            let path = CGMutablePath()
            path.move(to: start)
            if tool == .pen { path.addLines(between: points) } else { path.addLine(to: end) }
            return path.copy(strokingWithWidth: width + 2*tolerance, lineCap: .round, lineJoin: .round, miterLimit: 1).contains(point)
        }
        return true
    }

    mutating func move(dx: CGFloat, dy: CGFloat) {
        start.x += dx; start.y += dy
        end.x += dx; end.y += dy
        points = points.map { CGPoint(x: $0.x + dx, y: $0.y + dy) }
    }

    mutating func extend(to point: CGPoint, constrained: Bool) {
        end = point
        if tool == .pen && points.last != point { points.append(point) }
        guard constrained else { return }
        let dx = point.x - start.x, dy = point.y - start.y
        if tool == .arrow {
            let step = CGFloat.pi/4
            let angle = (atan2(dy,dx)/step).rounded() * step
            end = .init(x: start.x + hypot(dx,dy)*cos(angle), y: start.y + hypot(dx,dy)*sin(angle))
        } else if [.box,.oval,.crop].contains(tool) {
            let size = min(abs(dx),abs(dy))
            end = CGPoint(x: start.x + copysign(size,dx), y: start.y + copysign(size,dy))
        }
    }
}
