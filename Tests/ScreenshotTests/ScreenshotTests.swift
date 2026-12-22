import AppKit
import Testing
@testable import Screenshot

private func sampleImage(_ size: Int = 100) throws -> CGImage {
    let ctx = try #require(CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                                   bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    ctx.setFillColor(CGColor(gray: 1, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
    ctx.setFillColor(CGColor(gray: 0.5, alpha: 1))
    ctx.fill(CGRect(x: 0, y: size-30, width: size, height: 30))
    return try #require(ctx.makeImage())
}

private func pixel(_ image: CGImage, x: Int, y: Int) throws -> [UInt8] {
    let part = try #require(image.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)))
    let ctx = try #require(CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8,
                                   bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    ctx.draw(part, in: CGRect(x: 0,y: 0,width: 1,height: 1))
    let bytes = try #require(ctx.data).assumingMemoryBound(to: UInt8.self)
    return Array(UnsafeBufferPointer(start: bytes,count: 4))
}

@Test func croppedPNGUsesOriginalCoordinatesAndOpaqueRedaction() throws {
    let mark = Annotation(tool: .redact, ink: .red, width: 2, start: .init(x: 24,y: 17), end: .init(x: 37,y: 25))
    let content = Composition(crop: CGRect(x: 20,y: 10,width: 50,height: 70), marks: [mark])
    let data = try content.png(sampleImage())
    let source = try #require(CGImageSourceCreateWithData(data as CFData,nil))
    let output = try #require(CGImageSourceCreateImageAtIndex(source,0,nil))
    #expect(output.width == 50 && output.height == 70)
    #expect(try pixel(output,x: 8,y: 10) == [0,0,0,255])
    #expect(try pixel(output,x: 8,y: 59)[0] > 250)
    #expect(try pixel(output,x: 1,y: 1)[0] < 180)
}

@Test @MainActor func editingHistory() throws {
    let original = try sampleImage()
    let doc = Document(image: original,scale: 2)
    doc.tool = .step
    doc.commit(doc.newMark(at: .init(x: 30,y: 20)))
    #expect(doc.newMark(at: .zero).text == "2")
    doc.tool = .crop
    var crop = doc.newMark(at: .init(x: 80,y: 75))
    crop.extend(to: .init(x: 10,y: 10), constrained: false)
    doc.commit(crop)
    #expect(doc.dimensions == "70 × 65 px")
    doc.undo()
    #expect(doc.dimensions == "100 × 100 px")
    doc.redo()
    #expect(doc.composition.marks.count == 1)
    doc.selected = 0
    doc.deleteSelection()
    #expect(doc.composition.marks.isEmpty)
    doc.undo()
    doc.undo()
    doc.commit(doc.newMark(at: .zero))
    #expect(!doc.canRedo)
    #expect(doc.image === original)
}

@Test func annotationTools() throws {
    let original = try sampleImage()
    for tool in Tool.allCases where ![.select,.crop].contains(tool) {
        var mark = Annotation(tool: tool, ink: .blue, width: 3, start: .init(x: 25,y: 30), end: .init(x: 75,y: 75))
        mark.points = [mark.start, mark.end]
        mark.text = "1"
        let content = Composition(crop: .init(x: 0,y: 0,width: 100,height: 100), marks: [mark])
        let data = try content.png(original)
        #expect(!data.isEmpty)
    }
}

@Test func constraintsAndMovement() {
    var mark = Annotation(tool: .box, ink: .red, width: 3, start: .init(x: 22,y: 20), end: .zero)
    mark.extend(to: .init(x: 40,y: 7), constrained: true)
    #expect(mark.bounds.width == 13 && mark.bounds.height == 13)
    mark.move(dx: 4,dy: 1)
    #expect(mark.bounds.origin == CGPoint(x: 26, y: 8))
    #expect(mark.contains(.init(x: 30,y: 10),tolerance: 1))
}

@Test @MainActor func clipboardRoundTrip() async throws {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    let doc = Document(image: try sampleImage(), scale: 2)
    doc.tool = .redact
    var mark = doc.newMark(at: CGPoint(x: 12, y: 12))
    mark.extend(to: CGPoint(x: 50,y: 60), constrained: false)
    doc.commit(mark)
    let copied = await withCheckedContinuation { result in
        Export.run(doc, to: .clipboard, pasteboard: board) { result.resume(returning: $0) }
    }
    #expect(copied)
    let data = try #require(board.data(forType: .png))
    let source = try #require(CGImageSourceCreateWithData(data as CFData,nil))
    let image = try #require(CGImageSourceCreateImageAtIndex(source,0,nil))
    #expect(try pixel(image,x: 40,y: 40) == [0,0,0,255])
}

@Test func closedFreehandStrokeSurvives() {
    var pen = Annotation(tool: .pen, ink: .red, width: 3, start: .zero, end: .zero, points: [.zero])
    #expect(!pen.isVisibleStroke(at: 1))
    pen.extend(to: .init(x: 10, y: 12), constrained: false)
    pen.extend(to: .init(x: 20, y: 4), constrained: false)
    pen.extend(to: .zero, constrained: false)
    pen.extend(to: .zero, constrained: false)
    #expect(pen.isVisibleStroke(at: 1))
    #expect(pen.points.count == 4)
    #expect(pen.paintedBounds.contains(CGPoint(x: 20,y: 4)))
}

@Test func detachedCapturePreservesRetinaPixelsAndAlpha() throws {
    let space = try #require(CGColorSpace(name: CGColorSpace.displayP3))
    let ctx = try #require(CGContext(data: nil, width: 1024, height: 768, bitsPerComponent: 8,
        bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue))
    ctx.setFillColor(red: 0.3, green: 0.5, blue: 0.8, alpha: 0.5)
    ctx.fill(CGRect(x: 0, y: 680, width: 1024, height: 88))
    let image = try #require(ctx.makeImage())
    let crop = CGRect(x: 25,y: 60,width: 160,height: 100)
    let result = try #require(Capture.area(from: image, rect: crop))
    #expect(result.width == 160 && result.height == 100)
    #expect(result.colorSpace?.name == image.colorSpace?.name)
    #expect(result.bitmapInfo == image.bitmapInfo)
    #expect(result.bytesPerRow < image.bytesPerRow)
    #expect(try pixel(result,x: 5,y: 5) == pixel(image,x: 30,y: 65))
    #expect(try pixel(result,x: 5,y: 80) == [0,0,0,0])
}

@Test @MainActor func cacheTracksEditsAndLateExports() throws {
    let doc = Document(image: try sampleImage(), scale: 1)
    let first = doc.revision
    let png = try doc.composition.png(doc.image)
    doc.cachePNG(png, revision: first)
    doc.adjustZoom(2)
    #expect(doc.cachedPNG == png)
    doc.commit(doc.newMark(at: .zero))
    #expect(doc.cachedPNG == nil)
    doc.cachePNG(png, revision: first)
    #expect(doc.cachedPNG == nil)
    doc.cachePNG(png, revision: doc.revision)
    doc.undo()
    #expect(doc.cachedPNG == nil)
    doc.cachePNG(png, revision: doc.revision)
    doc.redo()
    #expect(doc.cachedPNG == nil)
    doc.cachePNG(Data(count: 9 * 1024 * 1024), revision: doc.revision)
    #expect(doc.cachedPNG == nil)
}

@Test @MainActor func partialRedrawMatchesFullCanvas() throws {
    let image = try sampleImage(640)
    let doc = Document(image: image,scale: 1)
    for (i, tool) in [Tool.text,.step,.pen,.arrow,.highlight,.box,.redact,.oval].enumerated() {
        doc.tool = tool
        var mark = doc.newMark(at: CGPoint(x: 22 + i*55,y: 50 + i*48))
        if tool == .text { mark.text = "Text" }
        mark.extend(to: CGPoint(x: 220 + i*49,y: 150 + i*47), constrained: false)
        doc.commit(mark)
    }
    doc.tool = .crop
    var crop = doc.newMark(at: .init(x: 20,y: 40))
    crop.extend(to: .init(x: 620,y: 600), constrained: false)
    doc.commit(crop)
    let box = CGRect(x: 0,y: 0,width: 300,height: 280)
    let view = DrawingView(frame: box)
    view.document = doc
    view.refresh(scale: 0.5,revision: doc.revision,tool: doc.tool,selected: nil)
    // Keep Quartz clipping identical for both runs. Rasterizing an unclipped
    // curve can round antialiased edge pixels differently.
    func draw(culling: Bool) throws -> Data {
        let tileSize = 50
        let ctx = try #require(CGContext(data:nil,width:300,height:280,bitsPerComponent:8,bytesPerRow:1200,
                                      space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue))
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext:ctx,flipped:true)
        for y in stride(from:0,to:280,by:tileSize) {
            for x in stride(from:0,to:300,by:tileSize) {
                let rect = CGRect(x:x,y:y,width:tileSize,height:tileSize)
                ctx.saveGState()
                ctx.clip(to:rect)
                view.draw(culling ? rect : box)
                ctx.restoreGState()
            }
        }
        let bytes = try #require(ctx.data)
        return Data(bytes:bytes,count:ctx.bytesPerRow*ctx.height)
    }
    let complete = try draw(culling: false)
    let tiled = try draw(culling: true)
    #expect(complete == tiled)
}

@Test @MainActor func previewPreservesFullResolutionAndNeverOverwrites() async throws {
    let folder = FileManager.default.temporaryDirectory.appending(component: UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    let document = Document(image: try sampleImage(768), scale: 2)
    func export(_ target: Export.Destination) async -> Bool {
        await withCheckedContinuation { result in
            Export.run(document, to: target, pasteboard: board) { result.resume(returning: $0) }
        }
    }
    #expect(await export(.clipboard))
    let data = try #require(board.data(forType: .png))
    let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
    let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    #expect(image.width == 768 && image.height == 768)
    let original = Data("existing".utf8)
    let first = try Export.writeDownload(original, in: folder, date: document.date)
    let change = board.changeCount
    #expect(await export(.downloads(folder)))
    #expect(board.changeCount == change)
    let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
    #expect(files.count == 2)
    #expect(try Data(contentsOf: first) == original)
    let second = try #require(files.first { $0.lastPathComponent.hasSuffix(" (2).png") })
    #expect(try Data(contentsOf: second) == data)
}

@Test @MainActor func selectionStartsWithoutDimmingTheDisplay() throws {
    _ = NSApplication.shared
    let image = try sampleImage(400)
    let frame = CGRect(x: 0, y: 0, width: 400, height: 400)
    let panel = OverlayPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
    for mode in [Mode.area, .window] {
        let view = SelectionView(frame: frame, mode: mode, image: image, targets: [frame])
        panel.contentView = view
        func pointer(_ x: CGFloat, _ y: CGFloat) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(with: .mouseMoved, location: CGPoint(x: x, y: y),
                                           modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber,
                                           context: nil, eventNumber: 0, clickCount: 0, pressure: 0))
        }
        view.updatePointer(try pointer(40, 50))
        let layers = try #require(view.layer?.sublayers)
        #expect(!layers.contains { !$0.isHidden && $0.backgroundColor != nil && $0.frame.contains(CGPoint(x: 320, y: 320)) })
        if mode == .area {
            view.mouseDown(with: try pointer(40, 50))
            view.mouseDragged(with: try pointer(140, 180))
            #expect(layers.contains { $0.backgroundColor != nil && $0.frame.contains(CGPoint(x: 320, y: 320)) })
            #expect(!layers.contains { $0.backgroundColor != nil && $0.frame.contains(CGPoint(x: 80, y: 80)) })
        } else {
            #expect(layers.contains { $0.frame == frame && $0.borderWidth > 0 })
        }
    }
}
