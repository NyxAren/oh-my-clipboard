import Foundation
import Testing
@testable import ClipCore

struct ClipStoreMaintenanceTests {
    @Test func deletesItemsCopiedBeforeCutoff() async throws {
        let store = try makeStore()
        try await store.upsertAll([
            makeClip("ancient words", at: 10),
            makeClip("old words", at: 99),
            makeClip("cutoff words", at: 100),
            makeClip("fresh words", at: 200),
        ])

        let deleted = try await store.deleteItems(copiedBefore: Date(timeIntervalSince1970: 100))

        #expect(deleted == 2)
        #expect(try await store.search(SearchQuery()).map(\.title) == ["fresh words", "cutoff words"])
        #expect(try await store.search(SearchQuery.parse("ancient")).isEmpty)
        #expect(try await store.scalar("SELECT count(*) FROM representations") == 2)
    }

    @Test func retentionReclaimsSpaceIncrementally() async throws {
        try await withTemporaryDirectory { directory in
            let store = try ClipStore(path: directory.appendingPathComponent("clips.sqlite").path)
            #expect(try await store.scalar("PRAGMA auto_vacuum") == 2)

            let big = Data(repeating: 7, count: 512 * 1024)
            try await store.upsert(makeClip("big", at: 1, representations: [
                Representation(pbIndex: 0, uti: "public.png", data: big),
            ]))
            try await store.deleteItems(copiedBefore: Date(timeIntervalSince1970: 2))

            #expect(try await store.scalar("PRAGMA freelist_count") == 0)
        }
    }

    @Test func retentionShrinksWriteAheadLogBack() async throws {
        try await withTemporaryDirectory { directory in
            let path = directory.appendingPathComponent("clips.sqlite").path
            let store = try ClipStore(path: path)
            #expect(try await store.scalar("PRAGMA journal_size_limit") == Schema.journalSizeLimit)

            let blob = Data(repeating: 9, count: 1024 * 1024)
            try await store.upsertAll((0..<5).map { index in
                makeClip("blob \(index)", at: Double(index), representations: [
                    Representation(pbIndex: 0, uti: "public.png", data: blob),
                ])
            })
            try await store.deleteItems(copiedBefore: Date(timeIntervalSince1970: 4))

            let walSize = try FileManager.default.attributesOfItem(atPath: path + "-wal")[.size] as? Int
            #expect(walSize == 0)
        }
    }

    @Test func countsItemsCopiedBeforeACutoff() async throws {
        let store = try makeStore()
        try await store.upsertAll([makeClip("a", at: 10), makeClip("b", at: 99), makeClip("c", at: 100)])
        #expect(try await store.count(copiedBefore: Date(timeIntervalSince1970: 100)) == 2)
    }

    @Test func databaseSizeGrowsWithContent() async throws {
        let store = try makeStore()
        let empty = try await store.databaseSize()
        try await store.upsert(makeClip("big", representations: [
            Representation(pbIndex: 0, uti: "public.png", data: Data(repeating: 1, count: 256 * 1024)),
        ]))
        #expect(try await store.databaseSize() >= empty + 256 * 1024)
    }

    @Test func rebuildSearchIndexRestoresMissingEntries() async throws {
        let store = try makeStore()
        try await store.upsert(makeClip("needle in haystack"))
        try await store.executeRaw("INSERT INTO items_fts(items_fts) VALUES ('delete-all')")
        #expect(try await store.search(SearchQuery.parse("needle")).isEmpty)

        try await store.rebuildSearchIndex()

        #expect(try await store.search(SearchQuery.parse("needle")).map(\.title) == ["needle in haystack"])
    }

    @Test func freshFileDatabaseIsNotRecovered() async throws {
        try await withTemporaryDirectory { directory in
            let store = try ClipStore(path: directory.appendingPathComponent("clips.sqlite").path)
            #expect(store.recoveredFromCorruption == nil)
        }
    }

    @Test func reopeningKeepsData() async throws {
        try await withTemporaryDirectory { directory in
            let path = directory.appendingPathComponent("clips.sqlite").path
            try await ClipStore(path: path).upsert(makeClip("persisted"))

            let reopened = try ClipStore(path: path)
            #expect(reopened.recoveredFromCorruption == nil)
            #expect(try await reopened.search(SearchQuery()).map(\.title) == ["persisted"])
        }
    }

    @Test func garbageFileIsMovedAsideAndReplaced() async throws {
        try await withTemporaryDirectory { directory in
            let file = directory.appendingPathComponent("clips.sqlite")
            let garbage = Data(repeating: 0x42, count: 8192)
            try garbage.write(to: file)
            let now = makeLocalDate(2026, 10, 20, 9, 5, 7)

            let store = try ClipStore(path: file.path, now: now)

            let moved = try #require(store.recoveredFromCorruption)
            #expect(moved.lastPathComponent == "clips.sqlite.corrupt-20261020-090507")
            #expect(try Data(contentsOf: moved) == garbage)
            #expect(try await store.count() == 0)
            try await store.upsert(makeClip("works again"))
            #expect(try await store.count() == 1)
        }
    }

    @Test func walAndShmAreMovedWithCorruptFile() async throws {
        try await withTemporaryDirectory { directory in
            let file = directory.appendingPathComponent("clips.sqlite")
            try Data(repeating: 0x42, count: 8192).write(to: file)
            try Data(repeating: 0x43, count: 100).write(to: URL(fileURLWithPath: file.path + "-wal"))
            try Data(repeating: 0x44, count: 100).write(to: URL(fileURLWithPath: file.path + "-shm"))
            let now = makeLocalDate(2026, 1, 2, 3, 4, 5)

            let store = try ClipStore(path: file.path, now: now)

            #expect(store.recoveredFromCorruption != nil)
            let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
            #expect(names.contains("clips.sqlite-wal.corrupt-20260102-030405"))
            #expect(names.contains("clips.sqlite-shm.corrupt-20260102-030405"))
            #expect(try await store.count() == 0)
        }
    }

    @Test func newerSchemaIsRefusedAndLeftInPlace() async throws {
        try await withTemporaryDirectory { directory in
            let file = directory.appendingPathComponent("clips.sqlite")
            do {
                let store = try ClipStore(path: file.path)
                try await store.upsert(makeClip("from the future"))
                try await store.executeRaw("PRAGMA user_version = 99")
            }

            #expect(throws: SchemaError.newerThanSupported(found: 99, supported: Schema.migrations.count)) {
                try ClipStore(path: file.path)
            }
            let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
            #expect(!names.contains { $0.contains("corrupt") })
        }
    }

    @Test func damagedPagesAreDetectedByQuickCheck() async throws {
        try await withTemporaryDirectory { directory in
            let file = directory.appendingPathComponent("clips.sqlite")
            do {
                let store = try ClipStore(path: file.path)
                try await store.upsertAll((0..<300).map { makeClip("item number \($0) " + String(repeating: "x", count: 200), at: Double($0)) })
                try await store.executeRaw("PRAGMA wal_checkpoint(TRUNCATE)")
            }
            // 保留檔頭（第 1 頁），把後面的頁面蓋成亂碼。
            var bytes = try Data(contentsOf: file)
            #expect(bytes.count > 16_384)
            bytes.replaceSubrange(8192..<16_384, with: Data(repeating: 0xA5, count: 8192))
            try bytes.write(to: file)

            let store = try ClipStore(path: file.path)

            #expect(store.recoveredFromCorruption != nil)
            #expect(try await store.count() == 0)
        }
    }
}

private func makeLocalDate(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int, _ s: Int) -> Date {
    Calendar.current.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi, second: s))!
}
