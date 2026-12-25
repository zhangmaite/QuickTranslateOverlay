import AppKit
import ApplicationServices
import Carbon.HIToolbox

enum Reader {
    // Only request a bounded range around the selection, never the entire document.
    private static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    private static func read(_ pid: pid_t, context: Bool) throws -> Selection? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.35)
        guard let focus = attribute(app, kAXFocusedUIElementAttribute),
              CFGetTypeID(focus) == AXUIElementGetTypeID() else { return nil }
        let element = focus as! AXUIElement
        AXUIElementSetMessagingTimeout(element, 0.35)
        if attribute(element, kAXSubroleAttribute) as? String == kAXSecureTextFieldSubrole {
            throw Problem("无法翻译密码输入框。")
        }
        guard let text = attribute(element, kAXSelectedTextAttribute) as? String, !text.isEmpty else { return nil }
        let basic = try Selection(text)
        guard context, let raw = attribute(element, kAXSelectedTextRangeAttribute),
              CFGetTypeID(raw) == AXValueGetTypeID(),
              let count = attribute(element, kAXNumberOfCharactersAttribute) as? Int else { return basic }
        var range = CFRange()
        guard AXValueGetValue(raw as! AXValue, .cfRange, &range),
              range.location >= 0, range.length > 0, range.length <= 1600,
              range.location <= count - range.length else { return basic }
        let radius = (1600 - range.length) / 2
        let start = max(0, range.location - radius)
        let end = min(count, range.location + range.length + radius)
        var nearby = CFRange(location: start, length: end - start)
        var result: CFTypeRef?
        guard let param = AXValueCreate(.cfRange, &nearby),
              AXUIElementCopyParameterizedAttributeValue(element, kAXStringForRangeParameterizedAttribute as CFString,
                                                        param, &result) == .success,
              let excerpt = result as? String, excerpt.contains(text) else { return basic }
        return try Selection(text, context: excerpt)
    }

    @MainActor static func capture(pid: pid_t, context: Bool) async throws -> Selection {
        guard AXIsProcessTrusted() else { throw Problem("请从菜单栏打开设置，允许“辅助功能”后再试。") }
        let reader = Task.detached(priority: .userInitiated) { try read(pid, context: context) }
        let direct = try await reader.value
        try Task.checkCancellation()
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { throw CancellationError() }
        if let direct { return direct }

        // Some browsers and PDF views only expose Copy. Never use stale pasteboard contents.
        let modifiers: CGEventFlags = [.maskControl, .maskAlternate, .maskCommand, .maskShift]
        for _ in 0..<100 {
            if CGEventSource.flagsState(.combinedSessionState).intersection(modifiers).isEmpty { break }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        try Task.checkCancellation()
        guard CGEventSource.flagsState(.combinedSessionState).intersection(modifiers).isEmpty,
              NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
              let down = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: false)
        else { throw Problem("请松开快捷键，再试一次。") }
        let board = NSPasteboard.general
        let before = board.changeCount
        down.flags = .maskCommand
        up.flags = .maskCommand
        down.postToPid(pid)
        up.postToPid(pid)
        for _ in 0..<30 {
            try await Task.sleep(nanoseconds: 30_000_000)
            guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { throw CancellationError() }
            if board.changeCount != before, let text = board.string(forType: .string) {
                return try Selection(text)
            }
        }
        throw Problem("没有读到选区。请先复制，再点菜单栏的“翻译剪贴板”。")
    }
}

final class Shortcut {
    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let action: () -> Void
    private var held = false

    init(_ action: @escaping () -> Void) { self.action = action }

    func register() -> Bool {
        var events = [UInt32(kEventHotKeyPressed), UInt32(kEventHotKeyReleased)].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: $0)
        }
        let target = GetApplicationEventTarget()
        let status = InstallEventHandler(target, { _, event, pointer in
            guard let pointer, let event else { return OSStatus(eventNotHandledErr) }
            let shortcut = Unmanaged<Shortcut>.fromOpaque(pointer).takeUnretainedValue()
            if GetEventKind(event) == UInt32(kEventHotKeyReleased) { shortcut.held = false }
            else if !shortcut.held {
                shortcut.held = true
                shortcut.action()
            }
            return noErr
        }, 2, &events, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard status == noErr else { return false }
        let id = EventHotKeyID(signature: 0x51544F56, id: 1)
        return RegisterEventHotKey(UInt32(kVK_ANSI_Q), UInt32(controlKey | optionKey), id, target, 0, &ref) == noErr
    }

    deinit {
        if let ref { UnregisterEventHotKey(ref) }
        if let handler { RemoveEventHandler(handler) }
    }
}
