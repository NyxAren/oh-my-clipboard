import AppKit
import ClipCore
import Testing
@testable import ClipMac

private let notes = ClipSource(bundleID: "com.apple.Notes", appName: "備忘錄")
private let safari = ClipSource(bundleID: "com.apple.Safari", appName: "Safari")

private func captured(
    _ text: String, at seconds: TimeInterval, uti: String = "public.utf8-plain-text",
    source: ClipSource? = notes, sequence: Int = 0
) -> CapturedPasteboard {
    CapturedPasteboard(
        representations: [Representation(pbIndex: 0, uti: uti, data: Data(text.utf8))],
        source: source,
        copiedAt: Date(timeIntervalSince1970: seconds),
        sequence: sequence
    )
}

struct CapturePipelineTests {
    @Test func storesNewClips() async throws {
        let store = try ClipStore(path: ":memory:")
        let pipeline = CapturePipeline(store: store)

        let outcome = await pipeline.process(captured("hello", at: 100))

        guard case .stored(.inserted(let id)) = outcome else { Issue.record("\(outcome)"); return }
        let item = try #require(try await store.item(id: id))
        #expect(item.kind == .text)
        #expect(item.title == "hello")
        #expect(item.sourceAppName == "備忘錄")
        #expect(item.lastCopiedAt == Date(timeIntervalSince1970: 100))
    }

    @Test func copyingAgainBumps() async throws {
        let store = try ClipStore(path: ":memory:")
        let pipeline = CapturePipeline(store: store)
        _ = await pipeline.process(captured("same", at: 100))

        let outcome = await pipeline.process(captured("same", at: 200))

        guard case .stored(.bumped(let id)) = outcome else { Issue.record("\(outcome)"); return }
        #expect(try await store.item(id: id)?.copyCount == 2)
        #expect(try await store.count() == 1)
    }

    @Test func rejectedClipsAreNotStored() async throws {
        let store = try ClipStore(path: ":memory:")
        let pipeline = CapturePipeline(store: store, builder: ClipBuilder(maxTotalBytes: 4))

        #expect(await pipeline.process(captured("x", at: 1, uti: "com.example.private")) == .rejected(.unsupported))
        #expect(await pipeline.process(captured("too long", at: 2)) == .rejected(.tooLarge(byteSize: 8)))
        #expect(try await store.count() == 0)
    }

    @Test func enqueuedCapturesAreStoredInOrder() async throws {
        let store = try ClipStore(path: ":memory:")
        var outcomes: [CaptureOutcome] = []
        let pipeline = CapturePipeline(store: store) { outcomes.append($0) }

        // 第一筆是要做縮圖的大圖、第二筆是很快的文字；寫入順序不能因此對調。
        let image = CapturedPasteboard(
            representations: [Representation(pbIndex: 0, uti: "public.png", data: makePNG(width: 3000, height: 2000))],
            source: nil, copiedAt: Date(timeIntervalSince1970: 1)
        )
        pipeline.enqueue(image)
        pipeline.enqueue(captured("a", at: 2))
        pipeline.enqueue(captured("a", at: 3))
        await pipeline.drain()

        #expect(outcomes == [.stored(.inserted(1)), .stored(.inserted(2)), .stored(.bumped(2))])
        #expect(try await store.item(id: 2)?.lastCopiedAt == Date(timeIntervalSince1970: 3))
    }
}

/// 瀏覽器擴充功能（Bitwarden 等）複製的密碼沒有隱私標記；它清空剪貼簿時要回頭刪掉剛記下的那筆。
struct CapturePipelineClearBackTests {
    @Test(arguments: ["", "\u{0}"])
    func browserClearDeletesThePasswordJustStored(cleared: String) async throws {
        let store = try ClipStore(path: ":memory:")
        let pipeline = CapturePipeline(store: store)
        guard case .stored(.inserted(let id)) = await pipeline.process(captured("hunter2", at: 100, source: safari, sequence: 1))
        else { Issue.record("not stored"); return }
        #expect(await pipeline.process(captured(cleared, at: 110, source: nil, sequence: 2)) == .clearedBack(id))
        #expect(try await store.count() == 0)
    }

    @Test func emptyPasteboardCountsAsACleared() async throws {
        let store = try ClipStore(path: ":memory:")
        let pipeline = CapturePipeline(store: store)
        _ = await pipeline.process(captured("hunter2", at: 100, source: safari, sequence: 1))
        let empty = CapturedPasteboard(representations: [], source: nil, copiedAt: Date(timeIntervalSince1970: 110), sequence: 2)
        guard case .clearedBack = await pipeline.process(empty) else { Issue.record("not cleared back"); return }
        #expect(try await store.count() == 0)
    }

    @Test func clearAfterAGapKeepsTheClip() async throws {
        let store = try ClipStore(path: ":memory:")
        let pipeline = CapturePipeline(store: store)
        _ = await pipeline.process(captured("hunter2", at: 100, source: safari, sequence: 1))
        #expect(await pipeline.process(captured("", at: 110, sequence: 3)) == .rejected(.cleared))
        #expect(try await store.count() == 1)
    }

    @Test func recopiedClipsAreNeverClearedBack() async throws {
        // bump 代表這筆早就在歷史裡，不是剛複製的密碼。
        let store = try ClipStore(path: ":memory:")
        let pipeline = CapturePipeline(store: store)
        _ = await pipeline.process(captured("readme", at: 50, source: safari, sequence: 1))
        _ = await pipeline.process(captured("readme", at: 100, source: safari, sequence: 2))
        #expect(await pipeline.process(captured("", at: 110, sequence: 3)) == .rejected(.cleared))
        #expect(try await store.count() == 1)
    }

    /// 沒有 AUTOINCREMENT，id 會重用：使用者刪掉密碼後，⌘Z 放回（或新複製）的另一筆可能拿到同一個 id。
    @Test func clearBackSparesAClipThatReusedTheID() async throws {
        let store = try ClipStore(path: ":memory:")
        let pipeline = CapturePipeline(store: store)
        guard case .stored(.inserted(let id)) = await pipeline.process(captured("hunter2", at: 100, source: safari, sequence: 1))
        else { Issue.record("not stored"); return }
        _ = try await store.takeOut(id: id)
        guard case .inserted(let reused) = try await store.upsert(makeClip("restored note", at: 105)) else { Issue.record("not inserted"); return }
        try #require(reused == id)

        #expect(await pipeline.process(captured("", at: 110, sequence: 2)) == .rejected(.cleared))
        #expect(try await store.count() == 1)
    }

    @Test func nonBrowserClipsAreKept() async throws {
        let store = try ClipStore(path: ":memory:")
        let pipeline = CapturePipeline(store: store)
        _ = await pipeline.process(captured("note", at: 100, sequence: 1))
        #expect(await pipeline.process(captured("", at: 110, sequence: 2)) == .rejected(.cleared))
        #expect(try await store.count() == 1)
    }
}

private func makePNG(width: Int, height: Int) -> Data {
    NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
                     hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        .representation(using: .png, properties: [:])!
}
