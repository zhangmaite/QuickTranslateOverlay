import SwiftUI
import ApplicationServices

struct Card: View {
    let text: String
    let busy: Bool
    let failure: Bool
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: failure ? "exclamationmark.circle" : "character.bubble.fill")
                    .foregroundColor(failure ? .orange : .accentColor)
                Text(failure ? "翻译提示" : "划词翻译").font(.headline)
                Spacer()
                if !busy && !failure {
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(text, forType: .string)
                    } label: { Image(systemName: "doc.on.doc") }.help("复制译文")
                }
                Button(action: close) { Image(systemName: "xmark") }.help("关闭")
            }.buttonStyle(.plain)
            Divider()
            if busy {
                HStack { ProgressView().controlSize(.small); Text(text).foregroundColor(.secondary) }
            } else {
                ViewThatFits(in: .vertical) {
                    content.fixedSize(horizontal: false, vertical: true)
                    ScrollView { content }
                }.frame(maxHeight: 300)
            }
        }
        .padding(18).frame(width: 390)
    }

    private var content: some View {
        Text(text).font(.system(size: 16)).lineSpacing(5).textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    private var status: NSStatusItem!
    private var settings: NSWindow?
    private var shortcut: Shortcut?
    private var hotkeyOK = false
    private var request: Task<Void, Never>?
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var screen: NSScreen?
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)

    func applicationDidFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.register(defaults: ["context": true])
        // An accessory app has no automatic Edit menu. Supply standard shortcuts
        // so Command-V works in the first-run secure field.
        let main = NSMenu()
        let appMenu = NSMenu()
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = appMenu
        appMenu.addItem(withTitle: "退出", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let edit = NSMenu(title: "编辑")
        main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = edit
        edit.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "拷贝", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        NSApp.mainMenu = main
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.image = NSImage(systemSymbolName: "character.bubble.fill", accessibilityDescription: "划词翻译")
        status.button?.toolTip = "QuickTranslateOverlay  ⌃⌥Q"
        let menu = NSMenu()
        for (name, action) in [("翻译剪贴板", #selector(clipboard)), ("设置…", #selector(configure)), ("退出", #selector(quit))] {
            let item = menu.addItem(withTitle: name, action: action, keyEquivalent: "")
            item.target = self
        }
        status.menu = menu
        panel.isReleasedWhenClosed = false
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        let shortcut = Shortcut { [weak self] in self?.begin(clipboard: false) }
        self.shortcut = shortcut
        hotkeyOK = shortcut.register()
        if CommandLine.arguments.contains("--smoke-test") {
            let form = NSHostingView(rootView: SettingsView(hotkeyOK: hotkeyOK))
            guard form.fittingSize.width >= 450, form.fittingSize.height > 170 else { exit(1) }
            show("花蜜", busy: false)
            guard panel.isVisible, status.button != nil, hotkeyOK else { exit(1) }
            dismiss()
            guard !panel.isVisible else { exit(1) }
            print("Settings, menu, global shortcut and panel smoke test passed")
            NSApp.terminate(nil)
            return
        }
        if !hotkeyOK || (try? Keychain.load()) == nil || !AXIsProcessTrusted() { configure() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        configure()
        return true
    }

    @objc private func configure() {
        dismiss()
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(hotkeyOK: hotkeyOK)))
        window.styleMask = [.titled, .closable]
        window.title = "QuickTranslateOverlay"
        window.isReleasedWhenClosed = false
        settings?.close()
        settings = window
        NSApp.activate(ignoringOtherApps: true)
        window.center()
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func clipboard() { begin(clipboard: true) }

    private func begin(clipboard: Bool) {
        dismiss()
        let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier
        screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) }
        show("正在翻译…", busy: true)
        request = Task {
            do {
                guard let key = try Keychain.load() else { configure(); return }
                let selection: Selection
                if clipboard {
                    selection = try Selection(NSPasteboard.general.string(forType: .string) ?? "")
                } else {
                    guard let pid, pid != ProcessInfo.processInfo.processIdentifier else {
                        throw Problem("请切换到其他应用，选中文字后再按快捷键。")
                    }
                    selection = try await Reader.capture(pid: pid, context: UserDefaults.standard.bool(forKey: "context"))
                }
                try Task.checkCancellation()
                let result = try await Translator.translate(selection, key: key)
                try Task.checkCancellation()
                show(result, busy: false)
            } catch {
                guard !Task.isCancelled else { return }
                if error is CancellationError { dismiss(); return }
                let message = (error as? Problem)?.message ?? "网络连接失败或请求超时，请检查网络后重试。"
                show(message, busy: false, failure: true)
            }
        }
    }

    private func show(_ text: String, busy: Bool, failure: Bool = false) {
        let view = NSHostingView(rootView: Card(text: text, busy: busy, failure: failure) { [weak self] in self?.dismiss() })
        view.wantsLayer = true
        view.layer?.cornerRadius = 14
        view.layer?.masksToBounds = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        let background = NSVisualEffectView()
        background.material = .popover
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 14
        background.layer?.masksToBounds = true
        let size = view.fittingSize
        background.frame = NSRect(origin: .zero, size: size)
        view.frame = background.bounds
        view.autoresizingMask = [.width, .height]
        background.addSubview(view)
        panel.contentView = background
        let area = (screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 900, height: 600)
        panel.setFrame(NSRect(x: area.maxX - size.width - 18, y: area.maxY - size.height - 18,
                              width: size.width, height: size.height), display: true)
        panel.orderFrontRegardless()
        guard globalMonitor == nil && localMonitor == nil else { return }
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in self?.dismiss() }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] event in
            if event.window !== self?.panel { self?.dismiss() }
            return event
        }
    }

    private func dismiss() {
        request?.cancel()
        request = nil
        panel.orderOut(nil)
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        globalMonitor = nil
        localMonitor = nil
    }
}

@main struct QuickTranslateOverlay {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
