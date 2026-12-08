import AppKit
import ClipCore
import SwiftUI

extension RetentionPeriod {
    var title: String {
        switch self {
        case .day: localized("1 Day")
        case .week: localized("1 Week")
        case .month: localized("1 Month")
        case .year: localized("1 Year")
        case .forever: localized("Forever")
        }
    }
}

/// 設定視窗：一般（登入啟動、熱鍵）、歷史（保留期限、大小、維護）、隱私（排除的 app）。
struct SettingsView: View {
    let model: SettingsModel
    let chooseApp: () -> URL?

    var body: some View {
        Form {
            general
            history
            privacy
            about
        }
        .formStyle(.grouped)
        // 內容比小筆電的螢幕還高；超過就在視窗裡捲動。
        .frame(width: 480)
        .frame(maxHeight: 720)
        .alert(localized("Some items are older than the new retention period"), isPresented: pendingBinding, presenting: model.pendingRetention) { pending in
            Button(localized("Delete and Apply"), role: .destructive) { Task { await model.confirmRetention(pending) } }
            Button(localized("Cancel"), role: .cancel) { model.cancelPendingRetention() }
        } message: { pending in
            Text(localized("Delete \(pending.count) items older than “\(pending.period.title)” and apply the new retention period?"))
        }
        .alert(localized("Something went wrong"), isPresented: errorBinding, presenting: model.errorMessage) { _ in
            Button(localized("OK")) { model.dismissError() }
        } message: { message in
            Text(message)
        }
    }

    private var general: some View {
        Section(localized("General")) {
            if let trusted = model.isAccessibilityTrusted { accessibilityRow(trusted) }
            Toggle(isOn: Binding(get: { model.loginStatus != .disabled }, set: { model.setLoginItemEnabled($0) })) {
                Text(localized("Open at login"))
                if model.loginStatus == .requiresApproval {
                    Text(localized("Allow it in System Settings › General › Login Items"))
                }
            }
            hotKeyRow
            if model.language != nil { languageRow }
            Toggle(isOn: Binding(get: { model.settings.soundEffectsEnabled }, set: { model.setSoundEffectsEnabled($0) })) {
                Text(localized("Sound effects"))
            }
        }
    }

    private func accessibilityRow(_ trusted: Bool) -> some View {
        LabeledContent {
            if trusted {
                Label(localized("On"), systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.secondary)
            } else {
                Button(localized("Open System Settings")) { model.onOpenAccessibilitySettings?() }
            }
        } label: {
            Text(localized("Accessibility permission"))
        }
    }

    private var hotKeyRow: some View {
        LabeledContent {
            HStack(spacing: 8) {
                if model.settings.hotKey != .defaultShelf, !model.isRecordingHotKey {
                    Button(localized("Restore Default")) { model.resetHotKey() }
                        .buttonStyle(.borderless)
                }
                Button {
                    model.isRecordingHotKey ? model.stopRecordingHotKey() : model.startRecordingHotKey()
                } label: {
                    Text(model.isRecordingHotKey ? localized("Press a shortcut…") : model.settings.hotKey.displayName)
                        .monospacedDigit()
                        .frame(minWidth: 96)
                }
            }
        } label: {
            Text(localized("Clipboard history shortcut"))
            if let problem = model.hotKeyHint ?? model.hotKeyProblem {
                Text(problem).foregroundStyle(.orange)
            } else if model.isRecordingHotKey {
                Text(localized("Press Esc to cancel"))
            }
        }
        .onDisappear { model.stopRecordingHotKey() }
    }

    private var languageRow: some View {
        Group {
            Picker(localized("Language"), selection: Binding(get: { model.selectedLanguage }, set: { model.setLanguage($0) })) {
                Text(localized("System Default")).tag(String?.none)
                Divider()
                ForEach(L10n.languages, id: \.self) { language in
                    Text(InterfaceLanguage.name(of: language)).tag(Optional(language))
                }
            }
            if model.needsRelaunch {
                HStack {
                    Text(localized("Restart oh-my-clipboard to use the new language"))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(localized("Restart Now")) { model.relaunch() }
                }
            }
        }
    }

    private var history: some View {
        Section(localized("History")) {
            Picker(localized("Keep history for"), selection: Binding(
                get: { model.settings.retention },
                set: { period in Task { await model.requestRetention(period) } }
            )) {
                ForEach(RetentionPeriod.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            LabeledContent(localized("Storage")) {
                Text(localized("\(model.itemCount) items, \(Int64(model.databaseSize).formatted(.byteCount(style: .file).locale(L10n.locale)))"))
            }
            HStack {
                Button(localized("Rebuild Search Index")) { Task { await model.rebuildIndex() } }
                Spacer()
                Button(localized("Clear All History…"), role: .destructive) { model.isConfirmingErase = true }
            }
            .confirmationDialog(localized("Clear all history?"), isPresented: Binding(get: { model.isConfirmingErase }, set: { model.isConfirmingErase = $0 })) {
                Button(localized("Clear \(model.itemCount) Items"), role: .destructive) { Task { await model.eraseHistory() } }
                Button(localized("Cancel"), role: .cancel) {}
            } message: {
                Text(localized("This can’t be undone."))
            }
        }
    }

    private var privacy: some View {
        Section {
            Text(localized("Don’t record what these apps copy"))
                .foregroundStyle(.secondary)
            ForEach(model.settings.excludedApps, id: \.bundleID) { app in
                HStack {
                    Image(nsImage: Self.icon(for: app.bundleID))
                        .resizable()
                        .frame(width: 20, height: 20)
                    Text(app.name)
                    Spacer()
                    Button {
                        model.removeExcludedApp(bundleID: app.bundleID)
                    } label: {
                        Image(systemName: "minus.circle.fill")
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .help(localized("Remove"))
                }
            }
            Button(localized("Add App…")) {
                if let url = chooseApp() { model.addExcludedApp(at: url) }
            }
        } header: {
            Text(localized("Privacy"))
        } footer: {
            Text(localized("Password managers (1Password, Bitwarden, LastPass…) and content marked as concealed are never recorded. Passwords copied by browser extensions may not be detected; when an extension clears the clipboard, the item just recorded is deleted too."))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var about: some View {
        Section(localized("About")) {
            LabeledContent(localized("Version"), value: model.updates?.currentVersion ?? localized("Development build"))
            if let updates = model.updates, updates.isAvailable {
                Toggle(isOn: Binding(get: { updates.automaticallyChecks }, set: { updates.setAutomaticallyChecks($0) })) {
                    Text(localized("Check for updates automatically"))
                }
                Toggle(isOn: Binding(get: { model.settings.receivesPrereleases }, set: { model.setReceivesPrereleases($0) })) {
                    Text(localized("Include pre-releases"))
                    Text(localized("Try beta versions early; they may be less stable"))
                }
                HStack {
                    if let version = updates.pendingVersion {
                        Label(localized("Version \(version) available"), systemImage: "arrow.down.circle.fill")
                            .foregroundStyle(.tint)
                    }
                    Spacer()
                    Button(updates.pendingVersion == nil ? localized("Check for Updates") : localized("Update…")) { updates.checkForUpdates() }
                }
            }
            HStack {
                Link(destination: ProjectLinks.home) {
                    Label(localized("Star on GitHub"), systemImage: "star")
                }
                Spacer()
                Link(localized("Report an Issue"), destination: ProjectLinks.issues)
            }
        }
    }

    private var pendingBinding: Binding<Bool> {
        Binding(get: { model.pendingRetention != nil }, set: { if !$0 { model.cancelPendingRetention() } })
    }

    private var errorBinding: Binding<Bool> {
        Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.dismissError() } })
    }

    private static func icon(for bundleID: String) -> NSImage {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            return NSWorkspace.shared.icon(for: .application)
        }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}
