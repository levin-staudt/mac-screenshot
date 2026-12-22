import AppKit
import Carbon.HIToolbox

struct Shortcut: Codable, Equatable {
    let code: UInt16
    let modifiers: UInt32
    let key: String

    static func standard(_ mode: Mode) -> Shortcut {
        let code = [kVK_ANSI_1,kVK_ANSI_2,kVK_ANSI_3][mode.rawValue - 1]
        return Shortcut(code: UInt16(code), modifiers: UInt32(controlKey | optionKey), key: String(mode.rawValue))
    }

    private static let flags: [(NSEvent.ModifierFlags, Int, String)] = [
        (.control, controlKey, "⌃"), (.option, optionKey, "⌥"), (.shift, shiftKey, "⇧"), (.command, cmdKey, "⌘")
    ]

    var label: String {
        Self.flags.compactMap { modifiers & UInt32($0.1) != 0 ? $0.2 : nil }.joined() + key
    }

    func matches(_ other: Shortcut) -> Bool {
        code == other.code && modifiers == other.modifiers
    }

    static func read(_ event: NSEvent) -> Shortcut? {
        let mask = flags.reduce(UInt32(0)) { result, flag in
            event.modifierFlags.contains(flag.0) ? result | UInt32(flag.1) : result
        }
        let special: [Int:String] = [
            kVK_Space:"␣", kVK_Return:"↩", kVK_Tab:"⇥", kVK_LeftArrow:"←", kVK_RightArrow:"→",
            kVK_UpArrow:"↑", kVK_DownArrow:"↓", kVK_Home:"↖", kVK_End:"↘", kVK_PageUp:"⇞", kVK_PageDown:"⇟"
        ]
        let functions = [kVK_F1,kVK_F2,kVK_F3,kVK_F4,kVK_F5,kVK_F6,kVK_F7,kVK_F8,kVK_F9,kVK_F10,
                         kVK_F11,kVK_F12,kVK_F13,kVK_F14,kVK_F15,kVK_F16,kVK_F17,kVK_F18,kVK_F19,kVK_F20]
        let code = Int(event.keyCode)
        let name: String
        if let index = functions.firstIndex(of: code) {
            name = "F\(index + 1)"
        } else {
            guard mask & UInt32(controlKey | cmdKey | optionKey) != 0 else { return nil }
            guard let label = special[code] ?? event.characters(byApplyingModifiers: [])?.uppercased(),
                  !label.isEmpty, label.rangeOfCharacter(from: .controlCharacters) == nil else { return nil }
            name = label
        }
        return Shortcut(code: event.keyCode, modifiers: mask, key: name)
    }
}
