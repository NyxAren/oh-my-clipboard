import AppKit
import ClipCore
import os
import SwiftUI

/// 叫出、收起面板，把按鍵轉成動作，貼上或複製選中的那筆。
public final class ShelfController: NSObject {
    private let store: ClipStore
    private let paster: Paster
    let model: ShelfModel
    private let cards = CardCache(appearance: AppAppearance())
    private let panel = ShelfPanel()
    private let searchField = ShelfSearchField()
    private let toast = Toast()
    private let preview = PreviewWindow()
    /// 預覽讀取資料時選取可能又變了；只顯示最後一次要的那筆。
    private var previewRequest = 0
    private let log = Logger(subsystem: "com.ohmyclipboard.OhMyClipboard", category: "shelf")
    /// 叫出面板時的前景 app，貼上的目標。
    private var target: PasteTarget?
    /// 正在叫出（資料載入中）或已經顯示。
    private var isPresenting = false
    /// 齒輪選單的「設定…」與 ⌘,；由 app 打開設定視窗。
    public var onOpenSettings: (() -> Void)?
    /// 貼上、⌘C 複製後要響的音效；自己寫入剪貼簿時 watcher 不會響，由這裡補。
    public var onSound: ((SoundEffect) -> Void)?

    public init(store: ClipStore, paster: Paster) {
        self.store = store
        self.paster = paster
        model = ShelfModel(store: store)
        super.init()
        panel.delegate = self
        panel.keyHandler = { [weak self] event in self?.handle(event) ?? false }
        searchField.delegate = self
        let root = ShelfRootView(
            model: model, cards: cards, searchField: searchField,
            onSelect: { [weak self] index in self?.selectCard(at: index) },
            onActivate: { [weak self] index in self?.paste(plainText: false, index: index) },
            onSelectionChange: { [weak self] in self?.refreshPreview() },
            onOpenSettings: { [weak self] in self?.openSettings() }
        )
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []  // 視窗大小由控制器決定，不要被 SwiftUI 撐開
        panel.contentView = host
    }

    public var isVisible: Bool { isPresenting }

    public func toggle() {
        isPresenting ? hide() : show()
    }

    public func show() {
        guard !isPresenting else { return }
        isPresenting = true
        target = NSWorkspace.shared.frontmostApplication.flatMap { app in
            app.processIdentifier == ProcessInfo.processInfo.processIdentifier
                ? nil : PasteTarget(pid: app.processIdentifier, name: app.localizedName ?? "")
        }
        searchField.stringValue = ""
        cards.removeAll()
        Task {
            // 先載好再顯示，才不會閃一下上次的內容；查詢只要幾毫秒。
            await model.reload()
            guard isPresenting else { return }
            present()
        }
    }

    public func hide() {
        hide(animated: true)
    }

    private func hide(animated: Bool) {
        guard isPresenting else { return }
        isPresenting = false
        closePreview()
        model.discardUndo()
        guard panel.isVisible else { return }
        guard animated, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            panel.orderOut(nil)
            return
        }
        Task {
            await NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.15
                panel.animator().alphaValue = 0
            }
            // 動畫期間又被叫出來的話不要收掉。
            if !isPresenting { panel.orderOut(nil) }
        }
    }

    /// 0.2 秒從下方滑上來加淡入；系統設定「減少動態效果」時只淡入。
    private func present() {
        let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
        guard let screen else { return }
        let frame = ShelfPanel.frame(in: screen.visibleFrame)
        let slides = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        panel.setFrame(slides ? frame.offsetBy(dx: 0, dy: -24) : frame, display: false)
        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        focusCards()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
            if slides { panel.animator().setFrame(frame, display: true) }
        }
    }

    // MARK: 按鍵

    private var isComposing: Bool {
        (panel.firstResponder as? NSTextView)?.hasMarkedText() ?? false
    }

    private func handle(_ event: NSEvent) -> Bool {
        model.focus = ShelfFocus.current(in: panel, searchField: searchField)
        let action = ShelfKeyMap.action(for: KeyPress(event), focus: model.focus, isComposing: isComposing, previewOpen: preview.isVisible)
        switch action {
        case .move(let delta): model.move(by: delta)
        case .first: model.selectFirst()
        case .last: model.selectLast()
        case .paste(let plainText): paste(plainText: plainText)
        case .pasteIndex(let index, let plainText): paste(plainText: plainText, index: index)
        case .copy: copySelected()
        case .delete: Task { await model.deleteSelected() }
        case .undo: Task { await model.undoDelete() }
        case .openSettings: openSettings()
        case .togglePreview: preview.isVisible ? closePreview() : openPreview()
        case .focusSearch: focusSearch()
        case .startTyping:
            // 換成搜尋框後回傳 false：同一個按鍵照常送進 field editor，輸入法也收得到第一個鍵。
            focusSearch()
            return false
        case .focusCards: focusCards()
        case .close: hide()
        case .editCommand(let selector): NSApp.sendAction(selector, to: nil, from: panel)
        case .passThrough: return false
        case .ignore: break
        }
        return true
    }

    private func focusSearch() {
        model.focus = .search
        panel.makeFirstResponder(searchField)
        // makeFirstResponder 會全選既有文字；打字搜尋時要接在後面，不是取代。
        searchField.currentEditor()?.selectedRange = NSRange(location: searchField.stringValue.utf16.count, length: 0)
    }

    private func focusCards() {
        model.focus = .cards
        panel.makeFirstResponder(nil)
    }

    private func openSettings() {
        hide(animated: false)
        onOpenSettings?()
    }

    private func selectCard(at index: Int) {
        model.select(index: index)
        focusCards()
    }

    // MARK: 預覽

    private func openPreview() {
        guard let item = model.selectedItem else { return }
        previewRequest += 1
        let request = previewRequest
        Task {
            guard let representations = await representations(of: item),
                  request == previewRequest, isPresenting, model.selectedItem?.id == item.id
            else { return }
            preview.show(PreviewContent.make(kind: item.kind, representations: representations), above: panel)
        }
    }

    private func closePreview() {
        previewRequest += 1
        preview.dismiss()
    }

    /// 預覽開著時，選取改變就換成新選的那筆；選取變成空的就關掉。
    private func refreshPreview() {
        guard preview.isVisible else { return }
        model.selectedItem == nil ? closePreview() : openPreview()
    }

    // MARK: 貼上與複製

    /// 貼上選中的那筆；給了 `index` 就先選那一張（⌘1–⌘9、雙擊）。
    @discardableResult
    func paste(plainText: Bool, index: Int? = nil) -> Task<Void, Never> {
        let target = self.target
        return Task {
            // 搜尋框剛打的字可能還沒查；先查完，⌘N 的 N 和 Enter 才會對到畫面上該有的結果。
            await model.settle()
            if let index {
                guard model.items.indices.contains(index) else { return }
                model.select(index: index)
            }
            guard let item = model.selectedItem, let representations = await representations(of: item),
                  isPresenting  // 讀取期間面板被關掉、或上一次 Enter 已經在貼：不要再貼
            else { return }
            // 立刻收起、交出鍵盤焦點，目標 app 才收得到 ⌘V。
            hide(animated: false)
            let outcome: PasteOutcome
            if let target {
                outcome = await paster.paste(representations, plainTextOnly: plainText, into: target)
            } else {
                paster.copy(representations, plainTextOnly: plainText)
                outcome = .copiedOnly(.targetGone)
            }
            onSound?(SoundEffect.forPaste(outcome))
            await bump(item)
            log.notice("pasted clip \(item.id): \(String(describing: outcome), privacy: .public)")
            if case .copiedOnly(let reason) = outcome {
                showToast(localized("Copied. Press ⌘V to paste."))
                if reason == .notTrusted { _ = AccessibilityPermission.isTrusted(prompt: true) }
            }
        }
    }

    /// ⌘C：只放進剪貼簿，提示後關閉。
    @discardableResult
    func copySelected() -> Task<Void, Never> {
        Task {
            await model.settle()
            guard let item = model.selectedItem, let representations = await representations(of: item),
                  isPresenting
            else { return }
            paster.copy(representations)
            onSound?(.copy)
            await bump(item)
            log.notice("copied clip \(item.id)")
            showToast(localized("Copied"))
            hide()
        }
    }

    private func representations(of item: ClipItem) async -> [Representation]? {
        do {
            return try await store.representations(of: item.id)
        } catch {
            log.error("cannot read clip \(item.id): \(error, privacy: .public)")
            return nil
        }
    }

    private func bump(_ item: ClipItem) async {
        do {
            try await store.bump(id: item.id, at: .now)
        } catch {
            log.error("cannot bump clip \(item.id): \(error, privacy: .public)")
        }
    }

    private func showToast(_ message: String) {
        toast.show(message, near: panel.frame)
    }
}

extension ShelfController: NSWindowDelegate {
    /// 按到面板外面（或切到別的 app）就關閉。
    public func windowDidResignKey(_: Notification) {
        hide()
    }
}

extension ShelfController: NSSearchFieldDelegate {
    public func controlTextDidChange(_: Notification) {
        model.updateQuery(searchField.stringValue)
    }
}
