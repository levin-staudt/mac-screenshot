import AppKit
import ImageIO
import UniformTypeIdentifiers

extension Annotation {
    // Both the editor and export use top-left-origin image pixels.
    func draw(in ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setLineWidth(width)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.setStrokeColor(ink.color)
        ctx.setFillColor(ink.color)
        switch tool {
        case .select, .crop: break
        case .box: ctx.stroke(bounds)
        case .oval: ctx.strokeEllipse(in: bounds)
        case .highlight:
            ctx.setAlpha(0.39)
            ctx.fill(bounds)
        case .redact:
            ctx.setShouldAntialias(false)
            ctx.setFillColor(CGColor(gray: 0, alpha: 1))
            ctx.fill(bounds.integral)
        case .pen:
            ctx.move(to: start)
            ctx.addLines(between: points)
            ctx.strokePath()
        case .arrow:
            let delta = CGPoint(x: end.x - start.x, y: end.y - start.y)
            let length = hypot(delta.x,delta.y)
            let head = min(width * 5, length * 0.6)
            ctx.translateBy(x: start.x, y: start.y)
            ctx.rotate(by: atan2(delta.y,delta.x))
            ctx.move(to: .zero)
            ctx.addLine(to: CGPoint(x: length-head*0.65, y: 0))
            ctx.strokePath()
            ctx.addLines(between: [CGPoint(x: length, y: 0), CGPoint(x: length-head, y: -head*0.48),
                                   CGPoint(x: length-head, y: head*0.48)])
            ctx.fillPath()
        case .step, .text:
            if tool == .step {
                ctx.fillEllipse(in: bounds)
                ctx.setStrokeColor(CGColor(gray: 1, alpha: 1))
                ctx.setLineWidth(width * 0.45)
                ctx.strokeEllipse(in: bounds)
            }
            let glyphs = line
            var ascent: CGFloat = 0, descent: CGFloat = 0
            let size = CTLineGetTypographicBounds(glyphs,&ascent,&descent,nil)
            let x = tool == .step ? start.x - size/2 : start.x
            let midY = tool == .step ? start.y : start.y + fontSize * 0.625
            ctx.translateBy(x: x, y: midY + (ascent-descent)/2)
            ctx.scaleBy(x: 1, y: -1)
            ctx.textMatrix = .identity
            ctx.textPosition = .zero
            CTLineDraw(glyphs,ctx)
        }
    }
}

struct Composition: Sendable {
    var crop: CGRect
    var marks: [Annotation] = []

    func render(_ original: CGImage) throws -> CGImage {
        guard let base = original.cropping(to: crop) else { throw RenderError.failed }
        guard !marks.isEmpty else { return base }
        guard let ctx = CGContext(data: nil, width: base.width, height: base.height,
                                  bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.displayP3)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw RenderError.failed }
        ctx.draw(base, in: CGRect(origin: .zero, size: crop.size))
        ctx.translateBy(x: -crop.minX, y: crop.maxY)
        ctx.scaleBy(x: 1, y: -1)
        for mark in marks { mark.draw(in: ctx) }
        guard let result = ctx.makeImage() else { throw RenderError.failed }
        return result
    }

    func png(_ original: CGImage) throws -> Data {
        let image = try render(original)
        let data = NSMutableData()
        guard let target = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { throw RenderError.failed }
        CGImageDestinationAddImage(target,image,nil)
        guard CGImageDestinationFinalize(target) else { throw RenderError.failed }
        return data as Data
    }
}

enum RenderError: LocalizedError {
    case failed
    var errorDescription: String? { "Das Bild konnte nicht erstellt werden." }
}
