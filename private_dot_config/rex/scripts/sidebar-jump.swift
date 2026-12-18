// ~/.config/rex/scripts/sidebar-jump.swift
// On-demand macOS Accessibility sidebar hint jumper for Rex.

import Cocoa
import ApplicationServices
import Carbon.HIToolbox
import Darwin

private let rexBundleID = "com.superlogical.rex"
private let alphabet = Array("asdfghjklqwertyuiopzxcvbnm").map(String.init)
private let keyCodeToLetter = Dictionary(uniqueKeysWithValues: zip([
    kVK_ANSI_A, kVK_ANSI_S, kVK_ANSI_D, kVK_ANSI_F, kVK_ANSI_G, kVK_ANSI_H, kVK_ANSI_J, kVK_ANSI_K, kVK_ANSI_L,
    kVK_ANSI_Q, kVK_ANSI_W, kVK_ANSI_E, kVK_ANSI_R, kVK_ANSI_T, kVK_ANSI_Y, kVK_ANSI_U, kVK_ANSI_I, kVK_ANSI_O,
    kVK_ANSI_P, kVK_ANSI_Z, kVK_ANSI_X, kVK_ANSI_C, kVK_ANSI_V, kVK_ANSI_B, kVK_ANSI_N, kVK_ANSI_M,
].map(UInt16.init), alphabet))

func generateHints(count: Int) -> [String] {
    guard count > 0 else { return [] }
    let k = alphabet.count
    if count <= k { return Array(alphabet.prefix(count)) }
    precondition(count <= k * k, "exceeded max 2-char hint capacity (\(k * k))")
    let singles = k - min(k, max(1, Int(ceil(Double(count - k) / Double(k - 1)))))
    var hints = Array(alphabet.prefix(singles))
    hints.reserveCapacity(count)
    for p in alphabet[singles..<k] {
        for s in alphabet where hints.count < count { hints.append(p + s) }
    }
    return hints
}

private func axAttr<T>(_ el: AXUIElement, _ attr: String) -> T? {
    var val: CFTypeRef?
    return AXUIElementCopyAttributeValue(el, attr as CFString, &val) == .success ? (val as? T) : nil
}

private func axFrame(_ el: AXUIElement) -> CGRect? {
    guard let p: AXValue = axAttr(el, kAXPositionAttribute), let s: AXValue = axAttr(el, kAXSizeAttribute),
          CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
    var pt = CGPoint.zero, sz = CGSize.zero
    return AXValueGetValue(p, .cgPoint, &pt) && AXValueGetValue(s, .cgSize, &sz) ? CGRect(origin: pt, size: sz) : nil
}

private func findRexWindow(pid: pid_t) -> (AXUIElement, CGRect)? {
    let appEl = AXUIElementCreateApplication(pid)
    let valid: (AXUIElement) -> (AXUIElement, CGRect)? = { w in
        guard (axAttr(w, kAXMinimizedAttribute) as NSNumber?)?.boolValue != true,
              let f = axFrame(w), f.width > 50, f.height > 50 else { return nil }
        return (w, f)
    }
    if let w: AXUIElement = axAttr(appEl, kAXFocusedWindowAttribute), let ok = valid(w) { return ok }
    if let w: AXUIElement = axAttr(appEl, kAXMainWindowAttribute), let ok = valid(w) { return ok }
    for w in (axAttr(appEl, kAXWindowsAttribute) as [AXUIElement]?) ?? [] {
        if let ok = valid(w) { return ok }
    }
    return nil
}

private func findSidebarList(in el: AXUIElement, winFrame: CGRect, depth: Int = 0) -> (CGRect, AXUIElement)? {
    let role: String = axAttr(el, kAXRoleAttribute) ?? ""
    if role == kAXScrollAreaRole, let sf = axFrame(el),
       sf.width > 40, sf.height > 40, sf.minX <= winFrame.minX + 80, sf.width < winFrame.width * 0.75 {
        for child in (axAttr(el, kAXChildrenAttribute) as [AXUIElement]?) ?? [] {
            let cr: String = axAttr(child, kAXRoleAttribute) ?? ""
            if cr == "AXList" || cr == kAXOutlineRole || cr == kAXTableRole {
                let vp = sf.intersection(winFrame)
                if !vp.isNull, vp.width > 20, vp.height > 20 { return (vp, child) }
            }
        }
        return nil
    }
    guard depth < 5 else { return nil }
    if role == kAXButtonRole || role == kAXImageRole || role == kAXStaticTextRole || role == kAXTextAreaRole { return nil }
    if role == kAXSplitGroupRole, let f = axFrame(el), f.minX > winFrame.minX + 80 { return nil }
    for child in (axAttr(el, kAXChildrenAttribute) as [AXUIElement]?) ?? [] {
        if let found = findSidebarList(in: child, winFrame: winFrame, depth: depth + 1) { return found }
    }
    return nil
}

private func findRadioButton(in row: AXUIElement) -> AXUIElement? {
    var stack: [AXUIElement] = (axAttr(row, kAXChildrenAttribute) as [AXUIElement]?) ?? [], i = 0
    while i < stack.count {
        let el = stack[i]; i += 1
        if (axAttr(el, kAXRoleAttribute) as String?) == kAXRadioButtonRole {
            var arr: CFArray?
            if AXUIElementCopyActionNames(el, &arr) == .success, (arr as? [String])?.contains(kAXPressAction) == true { return el }
        }
        stack.append(contentsOf: (axAttr(el, kAXChildrenAttribute) as [AXUIElement]?) ?? [])
    }
    return nil
}

struct RowTarget { let actionElement: AXUIElement; let frame: CGRect; let hint: String }

private func findFrontmostRex() -> (app: NSRunningApplication?, reason: String) {
    if let front = NSWorkspace.shared.frontmostApplication, !front.isTerminated, front.bundleIdentifier == rexBundleID {
        return (front, "ok")
    }
    let running = NSRunningApplication.runningApplications(withBundleIdentifier: rexBundleID).contains { !$0.isTerminated }
    return (nil, running ? "rex_not_frontmost" : "rex_not_running")
}

private func captureSidebar(pid: pid_t) -> (viewport: CGRect, rows: [RowTarget], reason: String) {
    guard let (win, winFrame) = findRexWindow(pid: pid) else {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: false] as CFDictionary
        return (.zero, [], AXIsProcessTrustedWithOptions(opts) ? "no_focused_window" : "accessibility_not_trusted")
    }
    guard let (vp, list) = findSidebarList(in: win, winFrame: winFrame) else { return (.zero, [], "sidebar_not_visible") }

    var visible: [(frame: CGRect, radio: AXUIElement)] = []
    for el in (axAttr(list, kAXChildrenAttribute) as [AXUIElement]?) ?? [] {
        let role: String = axAttr(el, kAXRoleAttribute) ?? ""
        guard role == kAXRowRole || role == "AXOutlineRow", let r = axFrame(el), r.width > 1, r.height > 1 else { continue }
        let inter = r.intersection(vp)
        guard !inter.isNull, (vp.contains(CGPoint(x: r.midX, y: r.midY)) || inter.height >= r.height * 0.5) else { continue }
        if let radio = findRadioButton(in: el) { visible.append((r, radio)) }
    }
    guard !visible.isEmpty else { return (.zero, [], "no_visible_rows") }
    visible.sort { abs($0.frame.minY - $1.frame.minY) > 0.5 ? $0.frame.minY < $1.frame.minY : $0.frame.minX < $1.frame.minX }
    return (vp, zip(visible, generateHints(count: visible.count)).map { RowTarget(actionElement: $0.0.radio, frame: $0.0.frame, hint: $0.1) }, "ok")
}

private func captureSidebar(requireActive: Bool) -> (viewport: CGRect, rows: [RowTarget], reason: String) {
    let rex: NSRunningApplication
    if requireActive {
        let (front, reason) = findFrontmostRex()
        guard let front else { return (.zero, [], reason) }
        rex = front
    } else {
        guard let r = NSRunningApplication.runningApplications(withBundleIdentifier: rexBundleID).first(where: { !$0.isTerminated && $0.isActive })
            ?? NSRunningApplication.runningApplications(withBundleIdentifier: rexBundleID).first(where: { !$0.isTerminated }) else {
            return (.zero, [], "rex_not_running")
        }
        rex = r
    }
    return captureSidebar(pid: rex.processIdentifier)
}

final class HintOverlayView: NSView {
    let viewportOrigin: CGPoint
    let rows: [RowTarget]
    var typedPrefix = "" { didSet { needsDisplay = true } }
    var onCancel: (() -> Void)?
    override var isFlipped: Bool { true }

    init(frame: NSRect, viewportOrigin: CGPoint, rows: [RowTarget]) {
        self.viewportOrigin = viewportOrigin; self.rows = rows; super.init(frame: frame)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
    override func mouseDown(with event: NSEvent) { onCancel?() }
    override func rightMouseDown(with event: NSEvent) { onCancel?() }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill(); dirtyRect.fill()
        let font = NSFont.monospacedSystemFont(ofSize: 11.5, weight: .bold)
        let bg = NSColor(srgbRed: 0x82/255, green: 0xAA/255, blue: 1.0, alpha: 0.96)
        let matchBg = NSColor(srgbRed: 1.0, green: 0xCB/255, blue: 0x6B/255, alpha: 0.98)
        let border = NSColor(srgbRed: 0x21/255, green: 0x21/255, blue: 0x21/255, alpha: 0.95)
        for row in rows {
            let matches = typedPrefix.isEmpty || row.hint.hasPrefix(typedPrefix)
            let alpha: CGFloat = matches ? 1.0 : 0.18
            let text = row.hint.uppercased() as NSString
            let sz = text.size(withAttributes: [.font: font])
            let rect = NSRect(x: row.frame.minX - viewportOrigin.x + 9, y: floor(row.frame.midY - viewportOrigin.y - 9),
                              width: max(20, ceil(sz.width) + 12), height: 18)
            let pill = NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4)
            ((!typedPrefix.isEmpty && matches) ? matchBg : bg).withAlphaComponent(alpha).setFill(); pill.fill()
            border.withAlphaComponent(alpha).setStroke(); pill.lineWidth = 1; pill.stroke()
            text.draw(at: NSPoint(x: rect.minX + (rect.width - sz.width) / 2, y: rect.minY + (rect.height - sz.height) / 2 - 0.5),
                      withAttributes: [.font: font, .foregroundColor: NSColor.black.withAlphaComponent(alpha)])
        }
    }
}

final class HintPanel: NSPanel {
    var onKey: ((NSEvent) -> Void)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func keyDown(with event: NSEvent) { onKey?(event) }
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection([.command, .option]).isEmpty else { return false }
        onKey?(event); return true
    }
}

final class OverlayController: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let fetchCapture: () -> (viewport: CGRect, rows: [RowTarget], reason: String)
    var rows: [RowTarget] = []
    var panel: HintPanel?, overlayView: HintOverlayView?
    var typedPrefix = "", hasBecameKey = false, isFinishing = false

    init(fetchCapture: @escaping () -> (viewport: CGRect, rows: [RowTarget], reason: String)) {
        self.fetchCapture = fetchCapture
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let (viewport, capturedRows, reason) = fetchCapture()
        guard reason == "ok" else {
            if reason == "accessibility_not_trusted" {
                fputs("rex-sidebar-jump: Accessibility permission required\n", stderr)
                exit(2)
            }
            NSApp.terminate(nil)
            return
        }
        guard findFrontmostRex().app != nil else { NSApp.terminate(nil); return }
        rows = capturedRows

        let screenH = NSScreen.screens.first(where: { $0.frame.origin == .zero })?.frame.height
            ?? NSScreen.screens.first?.frame.height ?? CGDisplayBounds(CGMainDisplayID()).height
        let frame = NSRect(x: viewport.origin.x, y: screenH - (viewport.origin.y + viewport.size.height),
                           width: viewport.size.width, height: viewport.size.height)
        let p = HintPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .popUpMenu; p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false
        p.hidesOnDeactivate = false; p.alphaValue = 0; p.delegate = self
        p.collectionBehavior = [.transient, .ignoresCycle, .moveToActiveSpace, .fullScreenAuxiliary]
        let view = HintOverlayView(frame: NSRect(origin: .zero, size: frame.size), viewportOrigin: viewport.origin, rows: capturedRows)
        view.onCancel = { [weak self] in self?.finish() }
        p.contentView = view; p.onKey = { [weak self] in self?.handleKey($0) }
        panel = p; overlayView = view

        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            if app?.bundleIdentifier != rexBundleID { self?.finish() }
        }
        p.makeKeyAndOrderFront(nil)
        if p.isKeyWindow { markKeyReady() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            if let self, !self.hasBecameKey { self.finish() }
        }
    }

    private func markKeyReady() {
        guard !hasBecameKey, !isFinishing else { return }
        hasBecameKey = true; panel?.alphaValue = 1
    }
    func windowDidBecomeKey(_ notification: Notification) { markKeyReady() }
    func windowDidResignKey(_ notification: Notification) { if hasBecameKey { finish() } }

    private func handleKey(_ event: NSEvent) {
        guard !isFinishing, panel?.isKeyWindow == true, !event.isARepeat else { return }
        let code = event.keyCode
        let mods = event.modifierFlags.intersection([.command, .control, .option, .shift])
        let cancelCtrl = mods.contains(.control) && [kVK_ANSI_LeftBracket, kVK_ANSI_C, kVK_ANSI_G].map(UInt16.init).contains(code)
        if code == UInt16(kVK_Escape) || cancelCtrl { finish(); return }
        guard mods.intersection([.command, .option, .control]).isEmpty else { return }
        if code == UInt16(kVK_Delete) {
            if !typedPrefix.isEmpty { typedPrefix.removeLast(); overlayView?.typedPrefix = typedPrefix } else { finish() }
            return
        }
        guard let ch = keyCodeToLetter[code] else { return }
        let candidate = typedPrefix + ch
        let matches = rows.filter { $0.hint.hasPrefix(candidate) }
        guard !matches.isEmpty else { finish(); return }
        if matches.count == 1 && matches[0].hint == candidate { finish(press: matches[0].actionElement) }
        else { typedPrefix = candidate; overlayView?.typedPrefix = candidate }
    }

    private func finish(press target: AXUIElement? = nil) {
        guard !isFinishing else { return }
        isFinishing = true; panel?.orderOut(nil)
        if let target { _ = AXUIElementPerformAction(target, kAXPressAction as CFString) }
        NSApp.terminate(nil)
    }
}

let args = CommandLine.arguments
if args.contains("--dry-run") {
    let (vp, rows, reason) = captureSidebar(requireActive: !args.contains("--allow-inactive"))
    guard reason == "ok" else { print("DRY_RUN ok=false reason=\(reason)"); exit(reason == "accessibility_not_trusted" ? 2 : 0) }
    print(String(format: "DRY_RUN ok=true viewport=(%.0f,%.0f,%.0fx%.0f) rows=%d", vp.origin.x, vp.origin.y, vp.width, vp.height, rows.count))
    for (i, r) in rows.enumerated() {
        print(String(format: "  ROW[%d] hint=%@ frame=(%.0f,%.0f,%.0fx%.0f)", i, r.hint, r.frame.origin.x, r.frame.origin.y, r.frame.width, r.frame.height))
    }
    exit(0)
}

guard let frontRex = findFrontmostRex().app else { exit(0) }
let lockFD = open("/tmp/rex-sidebar-jump-\(getuid()).lock", O_CREAT | O_RDWR, 0o600)
guard lockFD >= 0, flock(lockFD, LOCK_EX | LOCK_NB) == 0 else { exit(0) }

let axGroup = DispatchGroup()
var axResult: (viewport: CGRect, rows: [RowTarget], reason: String) = (.zero, [], "no_focused_window")
axGroup.enter()
DispatchQueue.global(qos: .userInteractive).async { [pid = frontRex.processIdentifier] in
    axResult = captureSidebar(pid: pid)
    axGroup.leave()
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let controller = OverlayController {
    axGroup.wait()
    return axResult
}
app.delegate = controller
app.run()
