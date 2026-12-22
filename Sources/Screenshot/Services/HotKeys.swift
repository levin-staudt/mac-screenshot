import AppKit
import Carbon.HIToolbox
import Observation

enum PreviewAction: UInt32, CaseIterable {
    case copy = 100, downloads

    var shortcut: Shortcut {
        switch self {
        case .copy: Shortcut(code: UInt16(kVK_ANSI_C), modifiers: UInt32(cmdKey), key: "C")
        case .downloads: Shortcut(code: UInt16(kVK_ANSI_S), modifiers: UInt32(cmdKey), key: "S")
        }
    }
}

@MainActor @Observable
final class HotKeys {
    typealias Release = () -> Void
    typealias Register = (Mode, Shortcut) -> Release?
    typealias PreviewRegister = (PreviewAction, Shortcut) -> Release?
    @ObservationIgnored private var previewReleases = [PreviewAction:Release]()
    @ObservationIgnored private var previewAction: ((PreviewAction) -> Void)?
    private let defaults: UserDefaults
    private let register: Register
    private let perform: (Mode) -> Void
    private var releases: [Mode:Release] = [:]
    private(set) var shortcuts: [Mode:Shortcut] = [:]
    private(set) var recording: Mode?
    private(set) var message: String?
    @ObservationIgnored private var handler: EventHandlerRef?
    @ObservationIgnored private var monitor: Any?
    var registered: Set<Mode> { Set(releases.keys) }

    func menuLabel(_ mode: Mode) -> String {
        guard let shortcut = shortcuts[mode] else { return "" }
        return releases[mode] == nil ? "Belegt" : shortcut.label
    }

    init(defaults: UserDefaults = .standard, registration: Register? = nil, perform: @escaping (Mode) -> Void) {
        self.defaults = defaults
        self.perform = perform
        self.register = registration ?? Self.registerKey
        if registration == nil && !installHandler() { return }
        for mode in Mode.allCases {
            let key = storageKey(mode)
            let saved = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) }
            if defaults.string(forKey: key) == "off" { continue }
            let shortcut = saved ?? .standard(mode)
            shortcuts[mode] = shortcut
            releases[mode] = register(mode, shortcut)
        }
    }

    private func storageKey(_ mode: Mode) -> String { "captureShortcut.\(mode.rawValue)" }

    private func installHandler() -> Bool {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var key = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                           EventParamType(typeEventHotKeyID), nil,
                                           MemoryLayout<EventHotKeyID>.size, nil, &key)
            guard status == noErr, key.signature == 0x53484F54 else { return OSStatus(eventNotHandledErr) }
            MainActor.assumeIsolated {
                Unmanaged<HotKeys>.fromOpaque(context).takeUnretainedValue().pressed(id: key.id)
            }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
        return status == noErr
    }

    private static func registerKey(_ mode: Mode, _ shortcut: Shortcut) -> Release? {
        registerKey(id: UInt32(mode.rawValue), shortcut)
    }

    private static func registerKey(id number: UInt32, _ shortcut: Shortcut) -> Release? {
        var key: EventHotKeyRef?
        let id = EventHotKeyID(signature: 0x53484F54, id: number)
        let status = RegisterEventHotKey(UInt32(shortcut.code), shortcut.modifiers, id,
                                         GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &key)
        guard status == noErr, let key else { return nil }
        return { UnregisterEventHotKey(key) }
    }

    // Scope these global bindings to the non-activating thumbnail. No key monitor
    // or accessibility permission is needed when another application has focus.
    func beginPreview(registration: PreviewRegister? = nil, perform: @escaping (PreviewAction) -> Void) {
        endPreview()
        previewAction = perform
        let bind = registration ?? { Self.registerKey(id: $0.rawValue, $1) }
        for action in PreviewAction.allCases {
            previewReleases[action] = bind(action, action.shortcut)
        }
    }

    func endPreview() {
        previewAction = nil
        for release in previewReleases.values { release() }
        previewReleases.removeAll()
    }

    func pressed(id: UInt32) {
        if let action = PreviewAction(rawValue: id) {
            if previewReleases[action] != nil { previewAction?(action) }
            return
        }
        guard let mode = Mode(rawValue: Int(id)) else { return }
        if let previewAction, let shortcut = shortcuts[mode],
           let action = PreviewAction.allCases.first(where: { $0.shortcut.matches(shortcut) }) {
            // A custom capture shortcut may already own this key.
            previewAction(action)
        } else if let recording {
            assign(shortcuts[mode], to: recording)
        } else {
            perform(mode)
        }
    }

    func listen(_ mode: Mode) {
        let wasRecording = recording == mode
        cancel()
        guard !wasRecording else { return }
        recording = mode
        NSApp.activate()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let mode = self.recording else { return event }
            guard !event.isARepeat else { return nil }
            switch Int(event.keyCode) {
            case kVK_Escape: self.cancel()
            case kVK_Delete, kVK_ForwardDelete: self.assign(nil, to: mode)
            default:
                if let shortcut = Shortcut.read(event) {
                    self.assign(shortcut, to: mode)
                } else {
                    self.message = "Mit ⌃, ⌥ oder ⌘ kombinieren oder eine F-Taste wählen."
                }
            }
            return nil
        }
    }

    func cancel() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = nil
        message = nil
    }

    func assign(_ value: Shortcut?, to mode: Mode) {
        cancel()
        let key = storageKey(mode)
        guard let value else {
            releases.removeValue(forKey: mode)?()
            shortcuts[mode] = nil
            defaults.set("off", forKey: key)
            return
        }
        if let other = shortcuts.first(where: { $0.key != mode && $0.value.matches(value) }) {
            message = "\(value.label) ist bereits für „\(other.key.title)“ vergeben."
            return
        }
        if shortcuts[mode]?.matches(value) == true && releases[mode] != nil { return }
        // Keep the previous binding live until the replacement succeeds.
        guard let release = register(mode, value) else {
            message = "\(value.label) ist nicht verfügbar. Wähle ein anderes Kürzel."
            return
        }
        releases.updateValue(release, forKey: mode)?()
        shortcuts[mode] = value
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }

    func stop() {
        endPreview()
        cancel()
        for release in releases.values { release() }
        releases.removeAll()
        if let handler { RemoveEventHandler(handler) }
        handler = nil
    }
}
