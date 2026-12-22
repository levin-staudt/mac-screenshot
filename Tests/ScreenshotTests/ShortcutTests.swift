import AppKit
import Carbon.HIToolbox
import Testing
@testable import Screenshot

@MainActor
struct ShortcutTests {
    private let suite = "dev.levin.screenshot.tests.\(UUID().uuidString)"
    private let custom = Shortcut(code: UInt16(kVK_ANSI_S), modifiers: UInt32(shiftKey | cmdKey), key: "S")

    @Test func settingsSurviveRelaunch() throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let register: HotKeys.Register = { _, _ in {} }
        let keys = HotKeys(defaults: defaults, registration: register) { _ in }
        #expect(keys.shortcuts[.display]?.label == "⌃⌥3")
        keys.assign(custom, to: .area)
        keys.assign(nil, to: .display)
        keys.stop()
        let other = HotKeys(defaults: defaults, registration: register) { _ in }
        #expect(other.shortcuts[.area]?.label == "⇧⌘S")
        #expect(other.shortcuts[.window]?.label == "⌃⌥2")
        #expect(other.registered == [.area,.window])
        other.assign(.standard(.area), to: .area)
        #expect(other.shortcuts[.area]?.label == "⌃⌥1")
        other.stop()
    }

    @Test func conflictsPreservePreviousRegistration() throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var released = [Mode]()
        let keys = HotKeys(defaults: defaults, registration: { mode, shortcut in
            if shortcut == custom { return nil }
            return { released.append(mode) }
        }) { _ in }
        keys.assign(.standard(.window), to: .area)
        #expect(keys.message != nil)
        #expect(keys.shortcuts[.area] == .standard(.area))
        keys.assign(custom, to: .area)
        #expect(keys.message != nil)
        #expect(keys.shortcuts[.area] == .standard(.area))
        #expect(released.isEmpty)
        keys.assign(nil, to: .window)
        keys.assign(.standard(.window), to: .area)
        #expect(keys.message == nil)
        #expect(released == [.window,.area])
        keys.stop()
    }

    @Test func keyNamesAndModifierValidation() throws {
        func input(_ flags: NSEvent.ModifierFlags, code: Int = kVK_ANSI_S) throws -> NSEvent {
            try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
                timestamp: 0, windowNumber: 0, context: nil, characters: "s",
                charactersIgnoringModifiers: "s", isARepeat: false, keyCode: UInt16(code)))
        }
        #expect(try Shortcut.read(input([])) == nil)
        #expect(try Shortcut.read(input([.shift])) == nil)
        #expect(try Shortcut.read(input([.capsLock,.command,.shift])) == custom)
        #expect(try Shortcut.read(input([],code: kVK_F12))?.label == "F12")
        #expect(try Shortcut.read(input([.option,.control],code: kVK_Space))?.label == "⌃⌥␣")
    }
}

@MainActor
@Test func previewBindingsAreTemporary() {
    var performed: [PreviewAction] = []
    var released: [PreviewAction] = []
    let keys = HotKeys(registration: { _, _ in {} }) { _ in Issue.record("Unexpected capture") }
    let register: HotKeys.PreviewRegister = { action, shortcut in
        #expect(shortcut.modifiers == UInt32(cmdKey))
        #expect(shortcut.code == UInt16(action == .copy ? kVK_ANSI_C : kVK_ANSI_S))
        return { released.append(action) }
    }
    keys.pressed(id: PreviewAction.copy.rawValue)
    keys.beginPreview(registration: register) { performed.append($0) }
    keys.pressed(id: PreviewAction.copy.rawValue)
    keys.beginPreview(registration: register) { performed.append($0) }
    #expect(Set(released) == [.copy, .downloads])
    keys.pressed(id: PreviewAction.downloads.rawValue)
    keys.endPreview()
    keys.pressed(id: PreviewAction.downloads.rawValue)
    keys.stop()
    #expect(released.count == 4)
    #expect(performed == [.copy, .downloads])
}

@MainActor
@Test func customCaptureBindingYieldsOnlyWhilePreviewing() throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    var events: [String] = []
    let keys = HotKeys(defaults: defaults, registration: { _, _ in {} }) { _ in events.append("capture") }
    keys.assign(PreviewAction.copy.shortcut, to: .area)
    keys.beginPreview(registration: { _, _ in nil }) { events.append($0.shortcut.label) }
    keys.pressed(id: UInt32(Mode.area.rawValue))
    keys.endPreview()
    keys.pressed(id: UInt32(Mode.area.rawValue))
    keys.stop()
    #expect(events == ["⌘C", "capture"])
}
