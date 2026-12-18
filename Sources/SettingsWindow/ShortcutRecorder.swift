import MacToolsCore

public enum RecorderOutcome: Equatable {
    case cancel
    case ignore
    case rejected
    case candidate(Shortcut)
}

public enum ShortcutRecorder {
    static let escapeKeyCode: UInt16 = 53

    public static func outcome(keyCode: UInt16, modifiers: ShortcutModifiers, isModifierKey: Bool) -> RecorderOutcome {
        if keyCode == escapeKeyCode, modifiers.isEmpty {
            return .cancel
        }
        if isModifierKey {
            return .ignore
        }
        let shortcut = Shortcut(keyCode: keyCode, modifiers: modifiers)
        guard shortcut.isValid else { return .rejected }
        return .candidate(shortcut)
    }
}
