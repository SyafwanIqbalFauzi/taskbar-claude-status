// Claude Gateway Menu Bar (macOS)
// Port dari taskbar-claude-status (Windows). Menampilkan ikon di menu bar:
// Huruf K = profil Kantor, P = profil Personal (mengikuti warna menu bar sistem).
// Mengubah key `env` di ~/.claude/settings.json sesuai profil di ~/.claude/env-profiles.json.
//
// Mode CLI (dipakai wrapper claude-switch-kantor / claude-switch-personal):
//   ClaudeGatewayTray switch kantor|personal
//   ClaudeGatewayTray status

import Cocoa
import ServiceManagement

// MARK: - Logika bersama

let validProfiles = ["kantor", "personal"]
let bundleID = "com.syafwan.claude-gateway-tray"

let homeURL = URL(fileURLWithPath: ProcessInfo.processInfo.environment["HOME"] ?? NSHomeDirectory())
let claudeDir = homeURL.appendingPathComponent(".claude")
let statusURL = claudeDir.appendingPathComponent("gateway-status.txt")
let profilesURL = claudeDir.appendingPathComponent("env-profiles.json")
let settingsURL = claudeDir.appendingPathComponent("settings.json")
let logURL = claudeDir.appendingPathComponent("gateway-switch.log")

struct SwitchError: LocalizedError {
    let message: String
    init(_ m: String) { message = m }
    var errorDescription: String? { message }
}

func writeLog(_ message: String) {
    // Jangan pernah menulis token ke log.
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd HH:mm:ss"
    guard let data = "\(f.string(from: Date()))  \(message)\n".data(using: .utf8) else { return }
    try? FileManager.default.createDirectory(at: claudeDir, withIntermediateDirectories: true)
    if let h = try? FileHandle(forWritingTo: logURL) {
        h.seekToEndOfFile()
        h.write(data)
        try? h.close()
    } else {
        try? data.write(to: logURL)
    }
}

func readJSONObject(_ url: URL, _ label: String, allowMissing: Bool) throws -> [String: Any] {
    guard FileManager.default.fileExists(atPath: url.path) else {
        if allowMissing { return [:] }
        throw SwitchError("\(label) tidak ditemukan: \(url.path)")
    }
    let data = try Data(contentsOf: url)
    if data.allSatisfy({ " \n\r\t".utf8.contains($0) }) {
        if allowMissing { return [:] }
        throw SwitchError("\(label) kosong: \(url.path)")
    }
    guard let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
        throw SwitchError("\(label) bukan JSON valid: \(url.path)")
    }
    return obj
}

/// Tulis ke file sementara lalu tukar, supaya file tujuan tidak pernah setengah tertulis.
/// File lama disimpan sebagai <nama>.bak. File baru dibuat dengan izin 0600 (berisi token).
func atomicWrite(_ url: URL, _ data: Data) throws {
    let fm = FileManager.default
    try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let tmp = URL(fileURLWithPath: url.path + ".tmp")
    try data.write(to: tmp)
    if fm.fileExists(atPath: url.path) {
        let bak = URL(fileURLWithPath: url.path + ".bak")
        try? fm.removeItem(at: bak)
        try? fm.copyItem(at: url, to: bak)
        if let perm = (try? fm.attributesOfItem(atPath: url.path))?[.posixPermissions] {
            try? fm.setAttributes([.posixPermissions: perm], ofItemAtPath: tmp.path)
        }
        _ = try fm.replaceItemAt(url, withItemAt: tmp)
    } else {
        try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: tmp.path)
        try fm.moveItem(at: tmp, to: url)
    }
}

func currentProfile() -> String {
    if let s = try? String(contentsOf: statusURL, encoding: .utf8) {
        let p = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if validProfiles.contains(p) { return p }
    }
    return "personal"
}

func looksLikePlaceholder(_ s: String) -> Bool {
    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    return t.isEmpty || t.contains("GANTI") || t.hasPrefix("API_KEY_")
}

/// Melempar SwitchError dengan pesan jelas jika gagal. Tidak mengubah apa pun
/// sebelum profil terbukti valid.
func setActiveProfile(_ profile: String) throws {
    guard validProfiles.contains(profile) else { throw SwitchError("Profil tidak dikenal: \(profile)") }
    let profiles = try readJSONObject(profilesURL, "env-profiles.json", allowMissing: false)
    guard let active = profiles[profile] as? [String: Any] else {
        throw SwitchError("Profil '\(profile)' tidak ada di env-profiles.json")
    }

    // Jangan pernah menulis token/URL placeholder ke settings.json.
    if !active.isEmpty {
        let token = (active["ANTHROPIC_AUTH_TOKEN"] as? String) ?? ""
        let base = (active["ANTHROPIC_BASE_URL"] as? String) ?? ""
        if looksLikePlaceholder(token) || looksLikePlaceholder(base) {
            throw SwitchError("Profil '\(profile)' masih berisi placeholder. Isi ANTHROPIC_BASE_URL dan ANTHROPIC_AUTH_TOKEN di \(profilesURL.path).")
        }
    }

    // Hanya menyentuh key env yang dikelola profil (gabungan semua profil).
    // Key env lain di settings.json milik Anda dibiarkan.
    var managed = Set<String>()
    for n in validProfiles {
        if let p = profiles[n] as? [String: Any] { managed.formUnion(p.keys) }
    }

    var settings = try readJSONObject(settingsURL, "settings.json", allowMissing: true)
    var newEnv = [String: Any]()
    if let e = settings["env"] as? [String: Any] {
        for (k, v) in e where !managed.contains(k) { newEnv[k] = v }
    }
    for (k, v) in active { newEnv[k] = (v as? String) ?? "\(v)" }
    if newEnv.isEmpty { settings.removeValue(forKey: "env") } else { settings["env"] = newEnv }

    let out = try JSONSerialization.data(
        withJSONObject: settings,
        options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    try atomicWrite(settingsURL, out + Data("\n".utf8))
    try Data(profile.utf8).write(to: statusURL, options: .atomic)
    writeLog("Claude Code dialihkan ke profil '\(profile)'")
}

// MARK: - Claude Desktop

// Mode aplikasi desktop disimpan di key `deploymentMode` ("3p" = gateway, "1p" = akun Claude).
// Cara ini tidak didokumentasikan untuk file lokal, jadi bisa berubah saat Claude Desktop update.
// Gateway-nya harus sudah dipasang sekali lewat Developer > Configure Third-Party Inference.
let desktopBundleID = "com.anthropic.claudefordesktop"
let desktopDir = homeURL.appendingPathComponent("Library/Application Support/Claude-3p")
let desktopConfigURL = desktopDir.appendingPathComponent("claude_desktop_config.json")
let desktopMetaURL = desktopDir.appendingPathComponent("configLibrary/_meta.json")

func desktopIsSetUp() -> Bool {
    let meta = try? readJSONObject(desktopMetaURL, "_meta.json", allowMissing: false)
    return meta?["appliedId"] is String && FileManager.default.fileExists(atPath: desktopConfigURL.path)
}

func desktopMode() -> String? {
    let config = try? readJSONObject(desktopConfigURL, "claude_desktop_config.json", allowMissing: false)
    return config?["deploymentMode"] as? String
}

/// Hanya mengganti nilai deploymentMode; isi file lainnya tidak disentuh.
/// Panggil hanya saat Claude Desktop tertutup, supaya tidak ditimpa aplikasi.
func setDesktopMode(_ profile: String) throws {
    let mode = profile == "kantor" ? "3p" : "1p"
    let text = try String(contentsOf: desktopConfigURL, encoding: .utf8)
    let regex = try NSRegularExpression(pattern: "(\"deploymentMode\"\\s*:\\s*\")(1p|3p)(\")")
    let all = NSRange(text.startIndex..., in: text)
    guard regex.numberOfMatches(in: text, range: all) == 1 else {
        throw SwitchError("deploymentMode tidak dikenali di \(desktopConfigURL.path). File tidak diubah.")
    }
    let out = regex.stringByReplacingMatches(in: text, range: all, withTemplate: "$1\(mode)$3")
    try atomicWrite(desktopConfigURL, Data(out.utf8))
    writeLog("Claude Desktop dialihkan ke mode \(mode)")
}

// MARK: - Menu bar

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var statusItem: NSStatusItem!
    var lastProfile: String?
    let headerItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    let kantorItem = NSMenuItem(title: "Kantor", action: #selector(pickKantor), keyEquivalent: "")
    let personalItem = NSMenuItem(title: "Personal (akun Pro)", action: #selector(pickPersonal), keyEquivalent: "")
    let loginItem = NSMenuItem(title: "Buka saat login", action: #selector(toggleLogin), keyEquivalent: "")

    func applicationDidFinishLaunching(_ n: Notification) {
        // Hanya satu instance.
        let me = ProcessInfo.processInfo.processIdentifier
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .filter { $0.processIdentifier != me }
        if !others.isEmpty { NSApp.terminate(nil); return }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        let menu = NSMenu()
        menu.delegate = self
        headerItem.isEnabled = false
        menu.addItem(headerItem)
        menu.addItem(.separator())
        for i in [kantorItem, personalItem] { i.target = self; menu.addItem(i) }
        menu.addItem(.separator())
        let openProfiles = NSMenuItem(title: "Buka env-profiles.json", action: #selector(openProfilesFile), keyEquivalent: "")
        openProfiles.target = self
        let openLog = NSMenuItem(title: "Buka log", action: #selector(openLogFile), keyEquivalent: "")
        openLog.target = self
        loginItem.target = self
        menu.addItem(openProfiles)
        menu.addItem(openLog)
        menu.addItem(loginItem)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Keluar", action: #selector(quitApp), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        statusItem.menu = menu

        refresh()
        // Poll file status supaya switch dari terminal ikut memperbarui ikon.
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            if currentProfile() != self.lastProfile { self.refresh() }
        }
    }

    func refresh() {
        let p = currentProfile()
        let isKantor = p == "kantor"
        // Huruf saja, tanpa latar: warnanya otomatis mengikuti menu bar sistem (Liquid Glass).
        statusItem.button?.image = nil
        statusItem.button?.attributedTitle = NSAttributedString(
            string: isKantor ? "K" : "P",
            attributes: [.font: NSFont.systemFont(ofSize: 14, weight: .bold)])
        statusItem.button?.toolTip = isKantor ? "Claude Gateway: KANTOR" : "Claude Gateway: PERSONAL (akun Pro)"
        headerItem.title = isKantor ? "Aktif: Kantor" : "Aktif: Personal"
        kantorItem.state = isKantor ? .on : .off
        personalItem.state = isKantor ? .off : .on
        lastProfile = p
    }

    func menuWillOpen(_ menu: NSMenu) {
        loginItem.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
    }

    var switching = false

    func showError(_ profile: String, _ message: String) {
        writeLog("GAGAL switch ke '\(profile)': \(message)")
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Gagal pindah profil"
        alert.informativeText = message
        alert.runModal()
    }

    func switchTo(_ profile: String) {
        if switching { return }
        let target = profile == "kantor" ? "3p" : "1p"
        let changeDesktop = desktopIsSetUp() && desktopMode() != target
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: desktopBundleID)

        if changeDesktop && !running.isEmpty {
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.messageText = "Restart Claude Desktop?"
            alert.informativeText = "Claude Desktop akan ditutup lalu dibuka lagi. Sesi yang sedang berjalan akan terhenti."
            alert.addButton(withTitle: "Restart")
            alert.addButton(withTitle: "Batal")
            if alert.runModal() != .alertFirstButtonReturn { return }
        }

        do {
            try setActiveProfile(profile)
        } catch {
            showError(profile, error.localizedDescription)
            return
        }
        refresh()
        guard changeDesktop else { return }

        switching = true
        running.forEach { $0.terminate() }
        finishDesktopSwitch(profile, running, deadline: Date().addingTimeInterval(30))
    }

    /// Menunggu Claude Desktop benar-benar tertutup tanpa membekukan menu bar.
    func finishDesktopSwitch(_ profile: String, _ apps: [NSRunningApplication], deadline: Date) {
        if apps.contains(where: { !$0.isTerminated }) {
            if Date() > deadline {
                switching = false
                showError(profile, "Claude Desktop belum tertutup, jadi modenya tidak diubah. Profil Terminal sudah pindah.")
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.finishDesktopSwitch(profile, apps, deadline: deadline)
            }
            return
        }
        var failure: String?
        do { try setDesktopMode(profile) } catch { failure = error.localizedDescription }
        if !apps.isEmpty, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: desktopBundleID) {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
        switching = false
        if let failure = failure { showError(profile, failure) }
    }

    @objc func pickKantor() { switchTo("kantor") }
    @objc func pickPersonal() { switchTo("personal") }
    @objc func openProfilesFile() { NSWorkspace.shared.open(profilesURL) }
    @objc func openLogFile() { NSWorkspace.shared.open(logURL) }
    @objc func quitApp() { NSApp.terminate(nil) }

    @objc func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.messageText = "Tidak bisa mengubah 'Buka saat login'"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }
}

// MARK: - Entry point

let args = CommandLine.arguments
if args.count >= 2 {
    switch args[1] {
    case "switch" where args.count >= 3:
        do {
            try setActiveProfile(args[2])
            print("Claude Code -> \(args[2].uppercased())")
        } catch {
            writeLog("GAGAL switch ke '\(args[2])': \(error.localizedDescription)")
            FileHandle.standardError.write(Data("Gagal: \(error.localizedDescription)\n".utf8))
            exit(1)
        }
    case "status":
        print(currentProfile())
    default:
        FileHandle.standardError.write(Data("Pemakaian: ClaudeGatewayTray [switch kantor|personal | status]\n".utf8))
        exit(2)
    }
} else {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
