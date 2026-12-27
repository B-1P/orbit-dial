import AppKit
import Carbon.HIToolbox

let gpt = "com.openai.codex", claude = "com.anthropic.claudefordesktop"

struct RotationProfiles {
    var choices: [String:String] = [:]
    var fallback: TurnAction = .scroll

    func action(for id:String) -> TurnAction {
        if let raw = choices[id], let selected = TurnAction(rawValue:raw),
           selected != .sessions || Self.supportsSessions(id) { return selected }
        return Self.supportsSessions(id) ? .sessions : fallback
    }

    static func supportsSessions(_ id:String) -> Bool { id == gpt || id == claude }
}

enum TurnAction: String, CaseIterable {
    case scroll, horizontal, tabs, cursor, arrows, zoom, sessions

    var title: String {
        switch self {
        case .sessions: return "Sessions"
        case .scroll: return "Scroll"
        case .horizontal: return "Pan"
        case .tabs: return "Tabs"
        case .cursor: return "Cursor"
        case .arrows: return "Up / down"
        case .zoom: return "Zoom"
        }
    }
    var hint: String {
        switch self {
        case .sessions: return "Previous / next"
        case .scroll: return "Vertical scroll"
        case .horizontal: return "Horizontal scroll"
        case .tabs: return "Previous / next"
        case .cursor: return "Left / right"
        case .arrows: return "Arrow keys"
        case .zoom: return "Zoom out / in"
        }
    }
    var symbol: String {
        switch self {
        case .sessions: return "rectangle.stack"
        case .scroll: return "arrow.up.arrow.down"
        case .horizontal: return "arrow.left.arrow.right"
        case .tabs: return "rectangle.on.rectangle"
        case .cursor: return "text.cursor"
        case .arrows: return "chevron.up.chevron.down"
        case .zoom: return "plus.magnifyingglass"
        }
    }
    enum Output: Equatable {
        case scroll(Int32,Int32)
        case key(Int,CGEventFlags,Int)
    }
    func output(_ steps:Int, app:String = "") -> Output {
        let forward = steps > 0
        let pixels = Int32(max(-12,min(12,steps)) * -48)
        let repeats = min(8,abs(steps))
        switch self {
        case .sessions:
            if app == claude {
                return .key(forward ? kVK_ANSI_RightBracket : kVK_ANSI_LeftBracket,[.maskCommand,.maskShift],min(4,repeats))
            }
            if app == gpt {
                return .key(forward ? kVK_RightArrow : kVK_LeftArrow,[.maskCommand,.maskAlternate],min(4,repeats))
            }
            return .scroll(pixels,0)
        case .scroll: return .scroll(pixels,0)
        case .horizontal: return .scroll(0,pixels)
        case .tabs: return .key(kVK_Tab,forward ? .maskControl : [.maskControl,.maskShift],repeats)
        case .cursor: return .key(forward ? kVK_RightArrow : kVK_LeftArrow,[],repeats)
        case .arrows: return .key(forward ? kVK_DownArrow : kVK_UpArrow,[],repeats)
        case .zoom: return .key(forward ? kVK_ANSI_Equal : kVK_ANSI_Minus,.maskCommand,repeats)
        }
    }
}

enum Option: Equatable {
    case rotation(TurnAction), list, back
    static func items(for id:String) -> [Option] {
        TurnAction.allCases.filter { $0 != .sessions || RotationProfiles.supportsSessions(id) }
            .map(Option.rotation) + [.list,.back]
    }
    var title:String {
        switch self {
        case .rotation(let action): return action.title
        case .list: return "Navigate"
        case .back: return "Back"
        }
    }
    var symbol:String {
        switch self {
        case .rotation(let action): return action.symbol
        case .list: return "list.bullet"
        case .back: return "arrow.uturn.backward"
        }
    }
    var hint:String {
        switch self {
        case .rotation(let action): return action.hint
        case .list: return "One-time list"
        case .back: return "Main wheel"
        }
    }
}
