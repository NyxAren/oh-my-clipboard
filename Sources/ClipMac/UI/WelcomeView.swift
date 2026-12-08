import AppKit
import SwiftUI

/// 第一次啟動的歡迎視窗：怎麼叫出面板，以及輔助使用權限（在系統設定打開後即時打勾）。
struct WelcomeView: View {
    let icon: NSImage
    let hotKeyName: String
    let isTrusted: Bool
    let openAccessibilitySettings: () -> Void
    let done: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(nsImage: icon)
                .resizable()
                .frame(width: 96, height: 96)
            VStack(spacing: 8) {
                Text(localized("Welcome to oh-my-clipboard"))
                    .font(.title2.bold())
                Text(localized("Copy as usual. When you need something you copied earlier, press \(hotKeyName) to bring up your history."))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            permission
            Button(localized("Get Started"), action: done)
                .keyboardShortcut(.defaultAction)
                .controlSize(.large)
        }
        .padding(.horizontal, 32)
        .padding(.top, 28)
        .padding(.bottom, 24)
        .frame(width: 440)
    }

    private var permission: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: isTrusted ? "checkmark.circle.fill" : "hand.raised.circle.fill")
                .font(.system(size: 26))
                .foregroundStyle(isTrusted ? Color.green : Color.orange)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 4) {
                Text(localized("Accessibility permission"))
                    .font(.headline)
                Text(isTrusted ? localized("On") : localized("Lets oh-my-clipboard paste the card you pick into the app you were using."))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if !isTrusted {
                    Button(localized("Open System Settings"), action: openAccessibilitySettings)
                        .padding(.top, 6)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.fill.quaternary, in: .rect(cornerRadius: 12))
        .animation(.default, value: isTrusted)
    }
}
