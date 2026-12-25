import SwiftUI
import Security
import ServiceManagement
import ApplicationServices

enum Keychain {
    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "com.github.zhangmaite.QuickTranslateOverlay",
        kSecAttrAccount as String: "DeepSeek"
    ]

    static func load() throws -> String? {
        var request = query
        request[kSecReturnData as String] = true
        var value: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &value)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = value as? Data, let key = String(data: data, encoding: .utf8)
        else { throw Problem("无法读取钥匙串，请检查授权。") }
        return key
    }

    static func save(_ key: String) throws {
        let value = [kSecValueData as String: Data(key.utf8)]
        var status = SecItemUpdate(query as CFDictionary, value as CFDictionary)
        if status == errSecItemNotFound {
            var item = query
            item[kSecValueData as String] = Data(key.utf8)
            item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw Problem("保存失败，请检查钥匙串授权。") }
    }

    static func clear() throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Problem("无法删除钥匙串项目。") }
    }
}

struct SettingsView: View {
    let hotkeyOK: Bool
    @State private var api = ""
    @State private var stored = false
    @State private var trusted = AXIsProcessTrusted()
    @State private var login = SMAppService.mainApp.status
    @State private var notice = ""
    @AppStorage("context") private var context = true

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 12) {
                Image(systemName: "character.bubble.fill").font(.system(size: 34)).foregroundColor(.accentColor)
                VStack(alignment: .leading, spacing: 4) {
                    Text("划词翻译").font(.title2.bold())
                    Text("选中文字后按 ⌃ Control + ⌥ Option + Q").foregroundColor(.secondary)
                }
            }
            if !hotkeyOK { Text("快捷键注册失败。请检查按键冲突后重启应用。").foregroundColor(.orange) }
            Divider()
            HStack {
                Text("DeepSeek V4.1 Flash").bold()
                Spacer()
                Link("获取 API Key ↗", destination: URL(string: "https://platform.deepseek.com/api_keys")!)
            }
            HStack {
                SecureField(stored ? "已存入钥匙串，粘贴新密钥可替换" : "粘贴自己的 DeepSeek API Key", text: $api)
                    .textFieldStyle(.roundedBorder)
                Button("保存") {
                    let key = api.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard key.hasPrefix("sk-"), key.count > 10, key.utf8.allSatisfy({ (33...126).contains($0) })
                    else { notice = "请检查密钥格式。"; return }
                    do {
                        try Keychain.save(key)
                        api = ""
                        stored = true
                        notice = "已保存。关闭设置后即可划词翻译。"
                    } catch { notice = error.localizedDescription }
                }.keyboardShortcut(.defaultAction).disabled(api.isEmpty)
                if stored {
                    Button("移除") {
                        do {
                            try Keychain.clear()
                            api = ""
                            stored = false
                            notice = "已移除本机密钥。"
                        } catch { notice = error.localizedDescription }
                    }
                }
            }
            Toggle("结合附近上下文翻译", isOn: $context)
            Text("仅在触发翻译时向 DeepSeek 发送选区。开启上下文后，还会附上能读取的附近文字（最多 1600 个字符）。请勿选择敏感信息。")
                .font(.callout).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            Divider()
            HStack {
                Label(trusted ? "辅助功能已授权" : "划词需要辅助功能权限",
                      systemImage: trusted ? "checkmark.circle.fill" : "hand.raised")
                Spacer()
                Button("打开辅助功能设置") {
                    let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
                    _ = AXIsProcessTrustedWithOptions(opts as CFDictionary)
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                }
            }
            Toggle("登录 Mac 时启动", isOn: Binding(get: { login == .enabled || login == .requiresApproval }, set: { on in
                do {
                    if on { try SMAppService.mainApp.register() }
                    else { try SMAppService.mainApp.unregister() }
                    notice = ""
                } catch { notice = "请将应用移到“应用程序”，再到系统设置检查登录项。" }
                login = SMAppService.mainApp.status
            }))
            if login == .requiresApproval {
                Button("在系统设置中允许登录项") { SMAppService.openSystemSettingsLoginItems() }
            }
            if !notice.isEmpty { Text(notice).font(.callout).foregroundColor(.secondary) }
        }
        .padding(24).frame(width: 460)
        .onAppear {
            do { stored = try Keychain.load() != nil } catch { notice = error.localizedDescription }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            trusted = AXIsProcessTrusted()
            login = SMAppService.mainApp.status
        }
    }
}
