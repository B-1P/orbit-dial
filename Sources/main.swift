import AppKit
import Carbon.HIToolbox

let prefs = UserDefaults.standard

final class Orbit: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let dial = Dial()
    let overlay = Overlay()
    let item = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
    var encoder = Encoder()
    var hotkey: EventHotKeyRef?
    var timer: Timer?
    var hold: Timer?
    var pendingTap: Timer?
    var secondTap = false
    var tapPID: pid_t?
    var testKeys: [Int]?
    var consumed = false
    var heldVoice = false
    var voiceStart = 0.0
    var pendingStop: Timer?
    var testToggles: Int?
    var defaultAction: Action {
        Action(rawValue:prefs.integer(forKey:"defaultAction")) ?? .voice
    }
    func toggleHandy() -> Bool {
        if let count = testToggles { testToggles = count + 1; return true }
        let process = Process()
        process.executableURL = URL(fileURLWithPath:"/Applications/Handy.app/Contents/MacOS/handy")
        process.arguments = ["--toggle-transcription"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do { try process.run(); return true }
        catch { toast("Cannot start Handy","Check /Applications/Handy.app"); return false }
    }
    func holdBegan(_ action:Action) {
        cancelTap()
        consumed = true
        guard mode == .idle else { hide(); return }
        guard action == .voice else { run(action); return }
        if pendingStop != nil {
            pendingStop?.invalidate()
            pendingStop = nil
            heldVoice = true
        } else {
            heldVoice = toggleHandy()
            voiceStart = ProcessInfo.processInfo.systemUptime
        }
    }
    func finishVoice() {
        guard heldVoice || pendingStop != nil else { return }
        pendingStop?.invalidate()
        pendingStop = nil
        heldVoice = false
        _ = toggleHandy()
    }
    func releaseVoice() {
        heldVoice = false
        let delay = 0.35 - (ProcessInfo.processInfo.systemUptime - voiceStart)
        if delay > 0 {
            pendingStop = Timer.scheduledTimer(withTimeInterval:delay,repeats:false) { [weak self] _ in self?.finishVoice() }
        } else {
            heldVoice = true
            finishVoice()
        }
    }
    func applicationWillTerminate(_ notification:Notification) { finishVoice() }
    var lastAI = prefs.string(forKey:"assistant") ?? gpt
    var target: pid_t = 0
    enum Mode { case idle, menu, settings, options, sessions }
    var profiles = RotationProfiles(choices:prefs.dictionary(forKey:"appRotations") as? [String:String] ?? [:],
                                    fallback:TurnAction(rawValue:prefs.string(forKey:"globalTurn") ?? "") ?? .scroll)
    var simulatedApp: String?
    var appID:String { simulatedApp ?? front?.bundleIdentifier ?? front?.bundleURL?.path ?? "" }
    var appName:String {
        switch appID {
        case gpt: return "ChatGPT"
        case claude: return "Claude"
        default: return front?.localizedName ?? "Current app"
        }
    }
    var settingsID = ""
    var rotation:TurnAction { profiles.action(for:appID) }
    var simulatedOutput: TurnAction.Output?
    var mode = Mode.idle
    var front: NSRunningApplication? { NSWorkspace.shared.frontmostApplication }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--preview") {
            testToggles = 0
            testKeys = []
            let down = Sample(down:true,delta:0), up = Sample(down:false,delta:0)
            input(down)
            hold?.invalidate()
            holdBegan(.voice)
            precondition(heldVoice && testToggles == 1)
            voiceStart -= 1
            input(up)
            precondition(!heldVoice && testToggles == 2 && mode == .idle)
            input(down)
            input(up)
            precondition(mode == .idle && pendingTap != nil)
            input(down)
            input(up)
            precondition(mode == .idle && testKeys == [kVK_Return] && pendingTap == nil)
            input(down)
            input(up)
            pendingTap?.fire()
            precondition(mode == .menu && testToggles == 2)
            input(down)
            hold?.invalidate()
            holdBegan(.voice)
            input(up)
            precondition(mode == .idle && testToggles == 2)
            input(down)
            holdBegan(.voice)
            clear()
            precondition(testToggles == 4)
            profiles = RotationProfiles()
            simulatedApp = "com.apple.Safari"
            input(Sample(down:false,delta:max(1,prefs.integer(forKey:"ticks"))))
            precondition(mode == .idle && simulatedOutput != nil && !overlay.panel.isVisible)
            input(down)
            input(up)
            rotate(Action.options.rawValue)
            precondition(mode == .menu && pendingTap == nil)
            press()
            precondition(mode == .settings && overlay.view.selected == 0)
            rotate(-1)
            press()
            precondition(mode == .menu && overlay.view.selected == Action.options.rawValue)
            press()
            rotate(2)
            press()
            precondition(mode == .idle && rotation == .tabs)
            rotate(-1)
            precondition(simulatedOutput == .key(kVK_Tab,[.maskControl,.maskShift],1))
            run(.options)
            precondition(overlay.view.selected == 2)
            holdBegan(.voice)
            precondition(mode == .idle && rotation == .tabs && testToggles == 4)
            simulatedApp = claude
            rotate(1)
            precondition(simulatedOutput == .key(kVK_ANSI_RightBracket,[.maskCommand,.maskShift],1))
            run(.options)
            choose(0)
            precondition(rotation == .scroll)
            simulatedApp = gpt
            rotate(-1)
            precondition(simulatedOutput == .key(kVK_LeftArrow,[.maskCommand,.maskAlternate],1))
            simulatedApp = "com.apple.Safari"
            precondition(rotation == .tabs)
            simulatedApp = "com.google.Chrome"
            precondition(rotation == .scroll)
            profiles = RotationProfiles()
            showMenu()
            rotate(-1)
            precondition(overlay.view.selected == Action.clearText.rawValue)
            input(down)
            input(up)
            precondition(testKeys == [kVK_Return,kVK_ANSI_A,kVK_Delete] && mode == .idle)
            showMenu(Action.count-1)
            rotate(2)
            precondition(overlay.view.selected == 1)
            clear()
            precondition(mode == .idle && !overlay.panel.isVisible)
            showMenu()
            if CommandLine.arguments.contains("--options") {
                simulatedApp = claude
                run(.options)
            }
            let v = overlay.view
            let bitmap = v.bitmapImageRepForCachingDisplay(in:v.bounds)!
            v.cacheDisplay(in:v.bounds,to:bitmap)
            try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:CommandLine.arguments.last!))
            NSApp.terminate(nil)
            return
        }
        item.button?.image = NSImage(systemSymbolName:"dial.medium",accessibilityDescription:"Orbit Dial")
        let trusted = AXIsProcessTrusted()
        NSLog("Orbit Dial startup Accessibility check %@", trusted ? "granted" : "pending")
        item.button?.toolTip = "Orbit Dial"
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        overlay.view.choose = { [weak self] index in self?.choose(index) }
        overlay.view.cancel = { [weak self] in self?.hide() }
        overlay.view.turn = { [weak self] in self?.rotate($0) }
        dial.receive = { [weak self] in self?.input($0) }
        dial.reset = { [weak self] in self?.clear() }
        dial.start()
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _,_,_ in
            orbit.toggle()
            return noErr
        }, 1, &spec, nil, nil)
        RegisterEventHotKey(UInt32(kVK_ANSI_D),UInt32(controlKey | optionKey),EventHotKeyID(signature:0x4f524254,id:1),GetApplicationEventTarget(),0,&hotkey)
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(switched),name:NSWorkspace.didActivateApplicationNotification,object:nil)
        remember()
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(sleeping),name:NSWorkspace.willSleepNotification,object:nil)
    }
    @objc func sleeping() { clear() }
    func remember() {
        if let id = front?.bundleIdentifier, [gpt,claude].contains(id) {
            lastAI = id
            prefs.set(id,forKey:"assistant")
        }
    }
    @objc func switched() {
        cancelTap()
        encoder.remainder = 0
        remember()
        if mode != .idle && front?.processIdentifier != target { clear() }
    }
    func clear() {
        finishVoice()
        hold?.invalidate()
        hold = nil
        encoder = Encoder()
        hide()
    }
    func cancelTap() {
        pendingTap?.invalidate()
        pendingTap = nil
        secondTap = false
        tapPID = nil
    }
    func hide() {
        cancelTap()
        timer?.invalidate()
        if encoder.pressed { consumed = true }
        mode = .idle
        overlay.panel.orderOut(nil)
    }
    func expire(_ seconds: Double) {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval:seconds,repeats:false) { [weak self] _ in self?.hide() }
    }
    func toast(_ title:String,_ hint:String) {
        hide()
        overlay.show((title,hint))
        expire(2)
    }
    func showMenu(_ position:Int = 0, settings:Bool = false) {
        cancelTap()
        remember()
        target = front?.processIdentifier ?? 0
        mode = settings ? .settings : .menu
        if settings {
            settingsID = appID
            overlay.view.options = Option.items(for:settingsID)
            overlay.view.appName = appName
        }
        overlay.view.rotation = settings ? profiles.action(for:settingsID) : nil
        overlay.view.selected = position
        overlay.show()
        expire(12)
    }
    @objc func toggle() {
        if mode == .idle { showMenu() } else { hide() }
    }
    func input(_ sample: Sample) {
        let ticks = prefs.integer(forKey:"ticks")
        let wasPressed = encoder.pressed
        for event in encoder.feed(sample,ticks:ticks > 0 ? ticks : dial.automaticTicks) {
            switch event {
            case .press:
                secondTap = mode == .idle && pendingTap != nil
                pendingTap?.invalidate()
                pendingTap = nil
                consumed = false
                timer?.invalidate()
                hold = Timer.scheduledTimer(withTimeInterval:0.32,repeats:false) { [weak self] _ in
                    guard let self else { return }
                    self.holdBegan(self.defaultAction)
                    self.hold = nil
                }
            case .turn(let steps):
                if encoder.pressed || wasPressed || heldVoice { continue }
                rotate(prefs.bool(forKey:"reverse") ? -steps : steps)
            case .release:
                hold?.invalidate()
                hold = nil
                if heldVoice { releaseVoice() }
                else if !consumed { press() }
            }
        }
    }
    func choose(_ index:Int) {
        if mode == .menu { run(Action.allCases[index]); return }
        guard mode == .settings else { return }
        guard settingsID == appID, !settingsID.isEmpty, front?.processIdentifier == target else { hide(); return }
        switch overlay.view.options[index] {
        case .rotation(let action):
            profiles.choices[settingsID] = action.rawValue
            if testKeys == nil { prefs.set(profiles.choices,forKey:"appRotations") }
            encoder.remainder = 0
            toast(overlay.view.appName + " · " + action.title,action.hint)
        case .list:
            hide()
            navigate(.options)
        case .back: showMenu(Action.options.rawValue)
        }
    }
    func performTurn(_ steps:Int, forced:TurnAction? = nil) {
        let pid = front?.processIdentifier
        let id = appID
        let output = (forced ?? profiles.action(for:id)).output(steps,app:id)
        if testKeys != nil { simulatedOutput = output; return }
        guard access() else { return }
        switch output {
        case .scroll(let vertical,let horizontal):
            let event = CGEvent(scrollWheelEvent2Source:nil, units:.pixel, wheelCount:2,
                                wheel1:vertical, wheel2:horizontal, wheel3:0)
            event?.post(tap:.cghidEventTap)
        case .key(let key,let flags,let repeats):
            for _ in 0..<repeats {
                guard front?.processIdentifier == pid, send(key,flags) else { break }
            }
        }
    }
    func rotate(_ steps:Int) {
        guard steps != 0 else { return }
        // A turn immediately after tapping belongs to the opening wheel.
        if mode == .idle && pendingTap != nil { showMenu() }
        switch mode {
        case .idle: performTurn(steps)
        case .menu,.settings:
            let count = overlay.view.count
            overlay.view.selected = (overlay.view.selected + steps % count + count) % count
            expire(12)
        case .options,.sessions:
            guard front?.processIdentifier == target else { hide(); return }
            performTurn(max(-4,min(4,steps)),forced:mode == .options ? .arrows : .sessions)
            expire(15)
        }
    }
    func press() {
        switch mode {
        case .idle:
            if secondTap {
                let sameApp = tapPID == front?.processIdentifier
                cancelTap()
                if sameApp { editDraft(clear:false) }
            } else {
                tapPID = front?.processIdentifier
                pendingTap = Timer.scheduledTimer(withTimeInterval:0.32,repeats:false) { [weak self] _ in
                    guard let self else { return }
                    if self.mode == .idle && self.tapPID == self.front?.processIdentifier { self.showMenu() }
                    else { self.cancelTap() }
                }
            }
        case .menu,.settings: choose(overlay.view.selected)
        case .sessions: hide()
        case .options:
            hide()
            if front?.processIdentifier == target { send(kVK_Return) }
        }
    }
    func navigate(_ state:Mode, palette:Bool = false) {
        guard access() else { return }
        target = front?.processIdentifier ?? 0
        mode = state
        if state == .sessions {
            overlay.show((appName + " sessions","Turn to switch  ·  Press to finish"))
        } else {
            overlay.show((palette ? "Command palette" : "Options","Turn ↑ ↓  ·  Press Return  ·  Hold to exit"))
        }
        expire(15)
    }
    func run(_ action:Action) {
        hide()
        switch action {
        case .voice:
            if heldVoice || pendingStop != nil { finishVoice() }
            else { _ = toggleHandy() }
        case .clearText: editDraft(clear:true)
        case .gpt,.claude: activate(action == .gpt ? gpt : claude) {}
        case .options:
            showMenu(Option.items(for:appID).firstIndex(of:.rotation(rotation)) ?? 0,settings:true)
        case .commands,.newChat,.sessions,.claudePalette:
            remember()
            let id = action == .claudePalette ? claude : lastAI
            activate(id) { [weak self] in
                guard let self else { return }
                if action == .newChat { self.send(kVK_ANSI_N,[.maskCommand]) }
                else if action == .sessions { self.navigate(.sessions) }
                else if self.send(kVK_ANSI_K,[.maskCommand]) { self.navigate(.options,palette:true) }
            }
        }
    }
    func activate(_ id:String,_ ready:@escaping ()->Void) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier:id) else {
            toast("App unavailable",id); return
        }
        if front?.bundleIdentifier == id { ready(); return }
        NSWorkspace.shared.openApplication(at:url,configuration:.init()) { app,error in
            DispatchQueue.main.asyncAfter(deadline:.now()+0.35) {
                guard error == nil, let app, self.front?.processIdentifier == app.processIdentifier else {
                    self.toast("Bring the app to the front","Then select the action again"); return
                }
                ready()
            }
        }
    }
    // Only issue Select All + Delete in a verified text input. Never inspect its contents.
    func focusedField(_ pid:pid_t) -> AXUIElement? {
        let app = AXUIElementCreateApplication(pid)
        if let id = front?.bundleIdentifier, [gpt,claude].contains(id) {
            AXUIElementSetAttributeValue(app,"AXManualAccessibility" as CFString,kCFBooleanTrue)
        }
        var element: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app,kAXFocusedUIElementAttribute as CFString,&element) == .success,
              let element, CFGetTypeID(element) == AXUIElementGetTypeID() else { return nil }
        let field = element as! AXUIElement
        func attribute(_ name:String) -> String? {
            var value: CFTypeRef?
            AXUIElementCopyAttributeValue(field,name as CFString,&value)
            return value as? String
        }
        guard let role = attribute(kAXRoleAttribute),
              ["AXTextArea","AXTextField","AXComboBox","AXSearchField"].contains(role),
              attribute(kAXSubroleAttribute) != "AXSecureTextField" else { return nil }
        return field
    }
    func editDraft(clear:Bool) {
        if testKeys != nil {
            testKeys?.append(contentsOf:clear ? [kVK_ANSI_A,kVK_Delete] : [kVK_Return])
            return
        }
        guard access(), let current = front else { return }
        let pid = current.processIdentifier
        if !clear && [gpt,claude].contains(current.bundleIdentifier ?? "") {
            send(kVK_Return)
            return
        }
        guard let field = focusedField(pid), front?.processIdentifier == pid else {
            toast("Focus a text field first","Click inside the draft and try again")
            return
        }
        guard clear else { send(kVK_Return); return }
        guard send(kVK_ANSI_A,[.maskCommand]) else { return }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.06) {
            guard self.front?.processIdentifier == pid, let now = self.focusedField(pid),
                  CFEqual(field,now), self.front?.processIdentifier == pid else { return }
            self.send(kVK_Delete)
        }
    }
    func access() -> Bool {
        if AXIsProcessTrusted() { return true }
        toast("Accessibility required","Enable Orbit Dial in System Settings")
        CGRequestPostEventAccess()
        return false
    }
    @discardableResult func send(_ key:Int,_ flags:CGEventFlags = []) -> Bool {
        guard access(), let pid = front?.processIdentifier else { return false }
        for down in [true,false] {
            guard let e = CGEvent(keyboardEventSource:nil,virtualKey:CGKeyCode(key),keyDown:down) else { return false }
            e.flags = flags
            e.postToPid(pid)
        }
        return true
    }
    func menuNeedsUpdate(_ menu:NSMenu) {
        menu.removeAllItems()
        @discardableResult func add(_ name:String,_ selector:Selector? = nil) -> NSMenuItem {
            let m = menu.addItem(withTitle:name,action:selector,keyEquivalent:"")
            m.target = self
            return m
        }
        add(dial.status)
        add("\(dial.count) reports  ·  Last turn \(dial.lastDelta)")
        add("Tap to open  ·  Press to choose  ·  Hold to exit")
        menu.addItem(.separator())
        add("Show wheel" + (hotkey == nil ? "" : "     ⌃⌥D"),#selector(openWheel))
        add("Toggle Handy",#selector(dictate))
        add("Double tap to send with Return")
        add("Options · " + appName + " · " + rotation.title, #selector(openOptions))
        if profiles.choices[appID] != nil {
            let reset = add("Reset rotation for " + appName, #selector(resetRotation(_:)))
            reset.representedObject = appID
        }
        let fallback = NSMenu()
        add("Default for other apps").submenu = fallback
        for action in TurnAction.allCases where action != .sessions {
            let entry = fallback.addItem(withTitle:action.title,action:#selector(setFallback(_:)),keyEquivalent:"")
            entry.target = self
            entry.representedObject = action.rawValue
            entry.state = profiles.fallback == action ? .on : .off
        }
        let defaults = NSMenu()
        add("Default hold action").submenu = defaults
        for action in Action.allCases {
            let entry = defaults.addItem(withTitle:action == .voice ? "Hold to dictate" : action.title,action:#selector(selectDefault(_:)),keyEquivalent:"")
            entry.target = self
            entry.tag = action.rawValue
            entry.state = action == defaultAction ? .on : .off
        }
        add("Open Bluetooth settings…",#selector(bluetooth))
        menu.addItem(.separator())
        add("Accessibility" + (AXIsProcessTrusted() ? " ✓" : "…"),#selector(accessibility))
        add("Input Monitoring" + (CGPreflightListenEventAccess() ? " ✓" : "…"),#selector(monitor))
        let sub = NSMenu()
        add("Ticks per step").submenu = sub
        for n in [0,1,2,3,5,10,15,30,60,100,150,200] {
            let option = sub.addItem(withTitle:n == 0 ? "Automatic (\(dial.automaticTicks))" : String(n),action:#selector(sensitivity(_:)),keyEquivalent:"")
            option.target = self
            option.tag = n
            option.state = prefs.integer(forKey:"ticks") == n ? .on : .off
        }
        add("Reverse rotation",#selector(reverse)).state = prefs.bool(forKey:"reverse") ? .on : .off
        menu.addItem(.separator())
        add("Quick guide",#selector(guide))
        add("Quit Orbit Dial",#selector(quit))
    }
    @objc func resetRotation(_ sender:NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        profiles.choices.removeValue(forKey:id)
        prefs.set(profiles.choices,forKey:"appRotations")
    }
    @objc func setFallback(_ sender:NSMenuItem) {
        guard let raw = sender.representedObject as? String, let action = TurnAction(rawValue:raw) else { return }
        profiles.fallback = action
        prefs.set(raw,forKey:"globalTurn")
    }
    @objc func selectDefault(_ sender:NSMenuItem) { prefs.set(sender.tag,forKey:"defaultAction") }
    @objc func sensitivity(_ sender:NSMenuItem) { prefs.set(sender.tag,forKey:"ticks"); encoder.remainder = 0 }
    @objc func reverse() { prefs.set(!prefs.bool(forKey:"reverse"),forKey:"reverse") }
    @objc func openOptions() { DispatchQueue.main.async { self.run(.options) } }
    @objc func openWheel() { DispatchQueue.main.async { self.showMenu() } }
    @objc func dictate() { run(.voice) }
    @objc func bluetooth() { settings("com.apple.BluetoothSettings") }
    @objc func accessibility() { CGRequestPostEventAccess(); settings("com.apple.preference.security?Privacy_Accessibility") }
    @objc func monitor() { CGRequestListenEventAccess(); settings("com.apple.preference.security?Privacy_ListenEvent") }
    func settings(_ name:String) { NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:"+name)!) }
    @objc func guide() { if let url = Bundle.main.url(forResource:"Guide",withExtension:"txt") { NSWorkspace.shared.open(url) } }
    @objc func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let orbit = Orbit()
app.delegate = orbit
app.setActivationPolicy(.accessory)
app.run()
