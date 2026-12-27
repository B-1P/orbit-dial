import AppKit

enum Action: Int, CaseIterable {
    case voice, gpt, sessions, options, claudePalette, newChat, commands, claude, clearText
    static let count = allCases.count
    var title: String { ["Dictate","ChatGPT","Sessions","Options","Claude ⌘K","New chat","Commands","Claude","Clear text"][rawValue] }
    var symbol: String { ["waveform","bubble.left.and.text.bubble.right","rectangle.stack","slider.horizontal.3","magnifyingglass","square.and.pencil","command","asterisk","delete.left"][rawValue] }
    var hint: String { ["Toggle Handy","Open app","Browse chats","Turn settings","Find in Claude","Start fresh","Open palette","Open app","Entire field"][rawValue] }
}

final class Wheel: NSView {
    var options = Option.items(for:"")
    var appName = ""
    var rotation: TurnAction? { didSet { needsDisplay = true } }
    var count: Int { rotation == nil ? Action.count : options.count }
    var selected = 0 { didSet { needsDisplay = true } }
    var notice: (String,String)? { didSet { needsDisplay = true } }
    var choose: (Int) -> Void = { _ in }
    var turn: (Int) -> Void = { _ in }
    var cancel: () -> Void = {}
    private var scroll: CGFloat = 0
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let x = p.x-bounds.midX, y = p.y-bounds.midY
        let radius = hypot(x,y)
        if notice != nil || radius < 72 { cancel() }
        else if radius < 182 { choose((Int(round(atan2(x,y)*CGFloat(count) / (2 * .pi)))+count)%count) }
    }
    override func rightMouseDown(with event: NSEvent) { cancel() }
    override func scrollWheel(with event: NSEvent) {
        guard event.momentumPhase.isEmpty else { return }
        scroll -= event.scrollingDeltaY
        let unit: CGFloat = event.hasPreciseScrollingDeltas ? 24 : 1
        if abs(scroll) >= unit { turn(scroll > 0 ? 1 : -1); scroll = 0 }
    }
    let mint = NSColor(srgbRed: 0.43, green: 0.96, blue: 0.81, alpha: 1)
    let ink = NSColor(srgbRed: 0.055, green: 0.075, blue: 0.105, alpha: 0.98)
    func label(_ text: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: NSColor, _ weight: NSFont.Weight = .medium) {
        let a: [NSAttributedString.Key:Any] = [.font:NSFont.systemFont(ofSize:size, weight:weight),.foregroundColor:color]
        let s = text.size(withAttributes:a)
        text.draw(at: NSPoint(x:round(x-s.width/2),y:round(y-s.height/2)),withAttributes:a)
    }
    override func draw(_ dirtyRect: NSRect) {
        let c = NSPoint(x:bounds.midX,y:bounds.midY)
        if let (title,detail) = notice {
            let box = NSBezierPath(roundedRect:bounds.insetBy(dx:3,dy:3),xRadius:19,yRadius:19)
            ink.setFill(); box.fill()
            label(title,c.x,c.y+10,15,mint,.semibold)
            label(detail,c.x,c.y-11,12,.white)
            return
        }
        let disk = NSBezierPath(ovalIn:bounds.insetBy(dx:4,dy:4))
        ink.setFill(); disk.fill()
        NSColor.white.withAlphaComponent(0.22).setStroke(); disk.stroke()
        for index in 0..<count {
            let active = index == selected
            let option = rotation == nil ? nil : options[index]
            let title = option?.title ?? Action.allCases[index].title
            let symbol = option?.symbol ?? Action.allCases[index].symbol
            let angle = 360 / CGFloat(count)
            let a = 90 - CGFloat(index)*angle
            let half = angle/2 - 0.7
            let path = NSBezierPath()
            path.appendArc(withCenter:c,radius:176,startAngle:a-half,endAngle:a+half)
            path.appendArc(withCenter:c,radius:75,startAngle:a+half,endAngle:a-half,clockwise:true)
            path.close()
            (active ? mint : NSColor.white.withAlphaComponent(0.075)).setFill()
            path.fill()
            let x = c.x+129*cos(a * .pi/180), y = c.y+129*sin(a * .pi/180)
            let fg = active ? ink : NSColor.white
            if let icon = NSImage(systemSymbolName:symbol,accessibilityDescription:title)?.withSymbolConfiguration(.init(pointSize:21,weight:.medium).applying(.init(paletteColors:[fg]))) {
                icon.draw(at:NSPoint(x:round(x-icon.size.width/2),y:round(y+10-icon.size.height/2)),from:.zero,operation:.sourceOver,fraction:1)
            }
            label(title,x,y-17,13,fg,.semibold)
            if let rotation, option == .rotation(rotation) {
                label("✓",x+24,y+12,15,active ? ink : mint,.bold)
            }
        }
        if rotation != nil {
            let option = options[selected]
            label(appName.count > 15 ? String(appName.prefix(14)) + "…" : appName,c.x,c.y+41,10,.lightGray,.semibold)
            label(option.title,c.x,c.y+19,18,mint,.bold)
            label(option.hint,c.x,c.y-15,12,.white)
        } else {
            let item = Action.allCases[selected]
            label(item.title,c.x,c.y+19,18,mint,.bold)
            label(item.hint,c.x,c.y-15,12,.white)
        }
        label("HOLD TO CLOSE",c.x,c.y-36,10,.lightGray,.semibold)
    }
}

final class Overlay {
    let view = Wheel()
    let panel = NSPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    init() {
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        panel.contentView = view
    }
    func show(_ notice: (String,String)? = nil) {
        let mouse = NSEvent.mouseLocation
        let frame = NSScreen.screens.first { $0.frame.contains(mouse) }?.visibleFrame ?? NSScreen.main!.visibleFrame
        let size = notice == nil ? NSSize(width:372,height:372) : NSSize(width:310,height:72)
        var p = NSPoint(x:mouse.x-size.width/2,y:mouse.y-size.height/2)
        if notice != nil { p.y = mouse.y-90; if p.y < frame.minY { p.y = mouse.y+18 } }
        p.x = max(frame.minX,min(frame.maxX-size.width,p.x))
        p.y = max(frame.minY,min(frame.maxY-size.height,p.y))
        view.notice = notice
        panel.ignoresMouseEvents = notice != nil
        panel.setFrame(NSRect(origin:p,size:size),display:true)
        panel.orderFrontRegardless()
    }
}
