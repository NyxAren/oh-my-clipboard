import Foundation
import Testing
@testable import ClipMac

nonisolated private func version(_ string: String) throws -> AppVersion {
    try #require(AppVersion(string))
}

struct AppVersionTests {
    @Test func parsesTagsWithOrWithoutV() {
        #expect(AppVersion("v0.2.0") == AppVersion("0.2.0"))
        #expect(AppVersion("1.0") == AppVersion("1.0.0"), "少寫的段落當成 0")
        #expect(AppVersion("") == nil)
        #expect(AppVersion("nightly") == nil)
        #expect(AppVersion("1.x") == nil)
    }

    @Test func comparesNumerically() throws {
        #expect(try version("0.10.0") > version("0.9.1"), "逐段比數字，不是比字串")
        #expect(try version("1.0.1") > version("1.0"))
        #expect(try version("v0.1.0") < version("0.2.0"))
    }

    @Test func parsesPrereleaseTags() throws {
        let beta = try version("v0.2.0-beta.1")
        #expect(beta.isPrerelease)
        #expect(beta.description == "0.2.0-beta.1")
        #expect(try !version("0.2.0").isPrerelease)
        #expect(try version("1.0.0+build.7") == version("1.0.0"), "+ 後面的建置資訊不影響版本")
        #expect(try version("1.0-rc.1") == version("1.0.0-rc.1"))
        for bad in ["1.0-", "1.0-beta..1", "-beta", "1.0-beta_1"] {
            #expect(AppVersion(bad) == nil, "\(bad) 不是合法的版本號")
        }
    }

    /// semver 的順序：同一版的預先發行版比正式版小；識別字逐段比，數字段比數字。
    @Test func ordersPrereleasesLikeSemver() throws {
        let ordered = ["0.1.9", "0.2.0-alpha", "0.2.0-alpha.1", "0.2.0-beta", "0.2.0-beta.2",
                       "0.2.0-beta.11", "0.2.0-rc.1", "0.2.0", "0.2.1-beta.1"]
        for (lower, higher) in zip(ordered, ordered.dropFirst()) {
            #expect(try version(lower) < version(higher), "\(lower) 應該比 \(higher) 小")
        }
    }

    private func expectAscending(_ ordered: [String]) throws {
        for (lower, higher) in zip(ordered, ordered.dropFirst()) {
            #expect(try version(lower) < version(higher), "\(lower) 應該比 \(higher) 小")
            #expect(try version(higher) > version(lower), "\(higher) 應該比 \(lower) 大")
        }
    }

    /// bundle.sh 的開發版號：最近的 tag 是正式版 0.1.0 時是 0.1.1-0.dev.N。
    /// 數字識別字排在文字識別字前面，所以它比 0.1.0 新，又比 0.1.1 的 alpha、beta、rc 和正式版都舊。
    @Test func devVersionAfterStableTagSortsBetweenReleases() throws {
        try expectAscending([
            "0.1.0", "0.1.1-0.dev.5", "0.1.1-0.dev.12",
            "0.1.1-alpha", "0.1.1-beta.1", "0.1.1-rc.1", "0.1.1", "0.1.2-0.dev.1",
        ])
    }

    /// 最近的 tag 是預先發行版 0.2.0-beta.1 時是 0.2.0-beta.1.dev.N：在 beta.1 之後、beta.2 和正式版之前。
    @Test func devVersionAfterPrereleaseTagSortsBetweenReleases() throws {
        try expectAscending([
            "0.2.0-beta.1", "0.2.0-beta.1.dev.3", "0.2.0-beta.1.dev.10",
            "0.2.0-beta.2", "0.2.0-rc.1", "0.2.0",
        ])
    }

    /// 沒有任何 tag：0.0.0-0.dev.N，比所有發行版都舊。
    @Test func devVersionWithoutTagsSortsFirst() throws {
        try expectAscending(["0.0.0-0.dev.1", "0.0.0-0.dev.7", "0.0.1-alpha", "0.1.0"])
    }
}
