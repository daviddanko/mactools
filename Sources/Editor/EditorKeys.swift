import MacToolsCore

public enum EditorCommand: Equatable, Sendable {
    case copy
    case close
    case undo
    case redo
    case escape
    case selectTool(Character)
    case share
    case save
    case ignore
}

public enum EditorKeys {
    static let escapeKeyCode: UInt16 = 53
    static let tabKeyCode: UInt16 = 48
    static let copyKeyCode: UInt16 = 8

    public static func command(characters: String, keyCode: UInt16, command: Bool, shift: Bool, option: Bool, control: Bool) -> EditorCommand? {
        if keyCode == escapeKeyCode, !command, !option, !control {
            return .escape
        }
        if keyCode == tabKeyCode, !command, !option, !control {
            return .ignore
        }
        let key = characters.lowercased()
        if command, option, !shift, !control, keyCode == copyKeyCode || key == "c" {
            return .copy
        }
        if command, !option, !control {
            switch key {
            case "c": return shift ? nil : .copy
            case "w": return shift ? nil : .close
            case "s": return shift ? nil : .save
            case "z": return shift ? .redo : .undo
            default: return nil
            }
        }
        if !command, !option, !control, key.count == 1, let letter = key.first, letter.isLetter {
            return .selectTool(letter)
        }
        return nil
    }
}
