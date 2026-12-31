import AppKit

/// A shortcut, in the text form that the settings of Openstyle use: "Control+Alt+Space", "Fn", "RightCommand", "MouseButton4".
public struct OSHotkey: Hashable, Sendable {
    public enum Modifier: String, CaseIterable, Sendable {
        case control = "Control", command = "Command", option = "Alt", shift = "Shift", function = "Fn"

        var cap: String {
            switch self {
            case .control: "⌃"
            case .command: "⌘"
            case .option: "⌥"
            case .shift: "⇧"
            case .function: "fn"
            }
        }
    }

    /// In the order of `Modifier.allCases`.
    public let modifiers: [Modifier]
    /// A key, a side mouse button, or the one modifier at the right side. Nil when the shortcut is only modifiers.
    public let key: String?

    /// Nil when the shortcut would block normal typing: a plain key needs a modifier.
    public init?(modifiers: Set<Modifier>, key: String?) {
        guard !modifiers.isEmpty || key.map(Self.worksAlone) == true else { return nil }
        self.modifiers = Modifier.allCases.filter(modifiers.contains)
        self.key = key
    }

    public init?(accelerator: String) {
        let aliases = ["CommandOrControl": Modifier.command, "CmdOrCtrl": .command, "Option": .option]
        var parts = accelerator.split(separator: "+").map { $0.trimmingCharacters(in: .whitespaces) }
        let modifier = { (part: String) in Modifier(rawValue: part) ?? aliases[part] }
        guard let last = parts.last else { return nil }
        let key = modifier(last) == nil ? parts.popLast() : nil
        let modifiers = parts.compactMap(modifier)
        guard modifiers.count == parts.count else { return nil }
        self.init(modifiers: Set(modifiers), key: key)
    }

    public var accelerator: String { (modifiers.map(\.rawValue) + [key].compactMap(\.self)).joined(separator: "+") }

    /// One text for each cap, for OSKeys.
    public var caps: [String] { modifiers.map(\.cap) + [key].compactMap(\.self).map(Self.cap) }

    static func worksAlone(_ key: String) -> Bool { key.hasPrefix("MouseButton") || key.hasPrefix("Right") && key != "Right" }

    static func cap(_ key: String) -> String {
        let caps = [
            "Space": "Space", "Return": "↩", "Backspace": "⌫", "Delete": "⌦", "Tab": "⇥", "Up": "↑", "Down": "↓", "Left": "←", "Right": "→",
            "MouseButton4": "Mouse 4", "MouseButton5": "Mouse 5",
            "RightCommand": "Right ⌘", "RightOption": "Right ⌥", "RightAlt": "Right ⌥", "RightControl": "Right ⌃", "RightShift": "Right ⇧",
        ]
        return caps[key] ?? key
    }
}

/// The keys that are down while the user records. The first release ends it.
struct HotkeyDraft: Equatable {
    enum Result: Equatable { case nothing, saved(OSHotkey), needsModifier }

    private(set) var modifiers: Set<OSHotkey.Modifier> = []
    private(set) var key: String?
    /// The one modifier that is down, when it is the right one: "RightCommand" is another shortcut than "Command".
    private var side: String?

    var isEmpty: Bool { modifiers.isEmpty && key == nil }
    var hotkey: OSHotkey? { side.map { OSHotkey(modifiers: [], key: $0) } ?? OSHotkey(modifiers: modifiers, key: key) }
    var caps: [String] { hotkey?.caps ?? [key].compactMap(\.self).map(OSHotkey.cap) }

    mutating func press(_ modifier: OSHotkey.Modifier, right: String?) {
        side = isEmpty ? right : nil
        modifiers.insert(modifier)
    }

    mutating func press(key: String, with held: Set<OSHotkey.Modifier>) {
        side = nil
        modifiers.formUnion(held)
        self.key = key
    }

    mutating func release() -> Result {
        guard !isEmpty else { return .nothing }
        defer { self = HotkeyDraft() }
        return hotkey.map(Result.saved) ?? .needsModifier
    }
}

/// Physical keys, by the key code of macOS. The names are those of the settings, for the US layout.
enum KeyNames {
    static let escape: UInt16 = 53

    static let modifiers: [UInt16: (modifier: OSHotkey.Modifier, flag: NSEvent.ModifierFlags, right: String?)] = [
        59: (.control, .control, nil), 62: (.control, .control, "RightControl"),
        55: (.command, .command, nil), 54: (.command, .command, "RightCommand"),
        58: (.option, .option, nil), 61: (.option, .option, "RightOption"),
        56: (.shift, .shift, nil), 60: (.shift, .shift, "RightShift"),
        63: (.function, .function, nil),
    ]

    static let keys: [UInt16: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T",
        31: "O", 32: "U", 34: "I", 35: "P", 37: "L", 38: "J", 40: "K", 45: "N", 46: "M",
        18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7", 28: "8", 25: "9", 29: "0",
        49: "Space", 36: "Return", 48: "Tab", 51: "Backspace", 117: "Delete", 126: "Up", 125: "Down", 123: "Left", 124: "Right",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
        105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20",
    ]

    /// Fn is not here: macOS also sets its flag for the arrows and the F keys.
    static func held(_ flags: NSEvent.ModifierFlags) -> Set<OSHotkey.Modifier> {
        let all: [(NSEvent.ModifierFlags, OSHotkey.Modifier)] = [(.control, .control), (.command, .command), (.option, .option), (.shift, .shift)]
        return Set(all.filter { flags.contains($0.0) }.map(\.1))
    }
}
