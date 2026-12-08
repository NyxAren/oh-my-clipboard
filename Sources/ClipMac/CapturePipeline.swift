import ClipCore
import Foundation

public enum CaptureOutcome: Equatable, Sendable {
    case stored(UpsertResult)
    case rejected(ClipBuildError)
    /// 瀏覽器清空了剪貼簿，剛記下的這一筆已經刪掉（見 `ClearBackTracker`）。
    case clearedBack(Int64)
    /// 寫入資料庫失敗；內容是錯誤描述，給 log 用（記 log，不讓 app 崩潰）。
    case failed(String)
}

/// 擷取到的內容 → 分類、縮圖 → 寫入資料庫。
/// 分類與縮圖在背景執行，免得大圖卡住主執行緒；寫入則一筆接一筆，順序跟複製的順序一致。
public final class CapturePipeline {
    private let store: ClipStore
    private let builder: ClipBuilder
    private let onOutcome: (CaptureOutcome) -> Void
    private var tail: Task<Void, Never>?
    /// 只在寫入佇列裡讀寫，順序跟複製的順序一致。
    private var clearBack = ClearBackTracker()

    public init(store: ClipStore, builder: ClipBuilder = ClipBuilder(), onOutcome: @escaping (CaptureOutcome) -> Void = { _ in }) {
        self.store = store
        self.builder = builder
        self.onOutcome = onOutcome
    }

    public func enqueue(_ captured: CapturedPasteboard) {
        let previous = tail
        tail = Task {
            await previous?.value
            onOutcome(await process(captured))
        }
    }

    /// 等目前排隊中的都處理完。
    public func drain() async {
        await tail?.value
    }

    func process(_ captured: CapturedPasteboard) async -> CaptureOutcome {
        let builder = builder
        let built = await Task.detached(priority: .utility) { () -> Result<NewClip, ClipBuildError> in
            do throws(ClipBuildError) {
                return .success(try builder.build(captured.representations, source: captured.source, copiedAt: captured.copiedAt))
            } catch {
                return .failure(error)
            }
        }.value

        switch built {
        case .failure(let error) where error == .empty || error == .cleared:
            guard let target = clearBack.clearing(sequence: captured.sequence, at: captured.copiedAt) else { return .rejected(error) }
            do {
                // 使用者已經自己刪掉、或 id 被別筆重用時不刪。
                guard try await store.delete(id: target.id, checksum: target.checksum) else { return .rejected(error) }
                return .clearedBack(target.id)
            } catch {
                return .failed(String(describing: error))
            }
        case .failure(let error):
            clearBack.reset()
            return .rejected(error)
        case .success(let clip):
            do {
                let result = try await store.upsert(clip)
                // 再次複製（bump）的早就在歷史裡，不會是剛複製的密碼，清空時不刪。
                if case .inserted(let id) = result {
                    clearBack.recordStored(id: id, checksum: clip.checksum, sourceBundleID: clip.sourceBundleID, sequence: captured.sequence, copiedAt: captured.copiedAt)
                } else {
                    clearBack.reset()
                }
                return .stored(result)
            } catch {
                clearBack.reset()
                return .failed(String(describing: error))
            }
        }
    }
}
