import Foundation

let down: [UInt8] = [1,1,0,0,0,0,0,0,0]
let up: [UInt8] = [1,0,0,0,0,0,0,0,0]
let left: [UInt8] = [1,0,254,255,0,0,0,0,0]
let right: [UInt8] = [1,0,2,0,0,0,0,0,0]
precondition(Sample.decode([1,1],id:1) == nil)
precondition(Sample.decode(down,id:2) == nil)
precondition(Sample.decode(Array(left.dropFirst()),id:1) == Sample(down:false,delta:-2))
var encoder = Encoder()
func feed(_ bytes:[UInt8]) -> [Encoder.Event] {
    encoder.feed(Sample.decode(bytes,id:1)!,ticks:3)
}
precondition(feed(up) == [])
precondition(feed(down) == [.press])
precondition(feed(down) == [])
precondition(feed(up) == [.release])
precondition(feed(left) == [])
precondition(feed(left) == [.turn(-1)])
precondition(feed(right) == [])
precondition(feed(right) == [.turn(1)])
precondition(encoder.feed(Sample(down:false,delta:120),ticks:30) == [.turn(4)])
print("Dial decoding and event checks passed")

import Carbon.HIToolbox
precondition(TurnAction.scroll.output(1) == .scroll(-48,0))
precondition(TurnAction.scroll.output(-2) == .scroll(96,0))
precondition(TurnAction.horizontal.output(1) == .scroll(0,-48))
precondition(TurnAction.horizontal.output(-1) == .scroll(0,48))
precondition(TurnAction.cursor.output(2) == .key(kVK_RightArrow,[],2))
precondition(TurnAction.cursor.output(-1) == .key(kVK_LeftArrow,[],1))
precondition(TurnAction.tabs.output(1) == .key(kVK_Tab,.maskControl,1))
precondition(TurnAction.tabs.output(-1) == .key(kVK_Tab,[.maskControl,.maskShift],1))
precondition(TurnAction.arrows.output(1) == .key(kVK_DownArrow,[],1))
precondition(TurnAction.arrows.output(-1) == .key(kVK_UpArrow,[],1))
precondition(TurnAction.zoom.output(1) == .key(kVK_ANSI_Equal,.maskCommand,1))
precondition(TurnAction.zoom.output(-1) == .key(kVK_ANSI_Minus,.maskCommand,1))
print("Six rotation actions passed in both directions")

let browser = "com.apple.Safari"
var profiles = RotationProfiles()
precondition(profiles.action(for:gpt) == .sessions)
precondition(profiles.action(for:claude) == .sessions)
precondition(profiles.action(for:browser) == .scroll)
precondition(!Option.items(for:browser).contains(.rotation(.sessions)))
precondition(Option.items(for:claude).contains(.rotation(.sessions)))
precondition(TurnAction.sessions.output(1,app:gpt) == .key(kVK_RightArrow,[.maskCommand,.maskAlternate],1))
precondition(TurnAction.sessions.output(-1,app:gpt) == .key(kVK_LeftArrow,[.maskCommand,.maskAlternate],1))
precondition(TurnAction.sessions.output(1,app:claude) == .key(kVK_ANSI_RightBracket,[.maskCommand,.maskShift],1))
precondition(TurnAction.sessions.output(-1,app:claude) == .key(kVK_ANSI_LeftBracket,[.maskCommand,.maskShift],1))
profiles.choices[claude] = "cursor"
profiles.choices[browser] = "scroll"
let suite = "OrbitDialTest." + UUID().uuidString
let store = UserDefaults(suiteName:suite)!
store.set(profiles.choices,forKey:"appRotations")
let restored = RotationProfiles(choices:store.dictionary(forKey:"appRotations") as! [String:String],fallback:.tabs)
store.removePersistentDomain(forName:suite)
precondition(restored.action(for:claude) == .cursor)
precondition(restored.action(for:gpt) == .sessions)
precondition(restored.action(for:browser) == .scroll)
precondition(restored.action(for:"com.example.Other") == .tabs)
print("Per-app selection, saved overrides, fallback and session keys passed")
