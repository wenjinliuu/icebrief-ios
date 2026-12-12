import Foundation
import SwiftData

/// CloudKit 兼容的 SwiftData 自选记录（所有字段提供默认值，不使用 @Attribute(.unique)）
@Model
public final class WatchlistRecord {
    public var symbol: String = ""
    public var addedAt: Date = Date()

    public init(symbol: String = "", addedAt: Date = Date()) {
        self.symbol = symbol
        self.addedAt = addedAt
    }
}

/// CloudKit 兼容的 SwiftData 冰析收藏记录
@Model
public final class DigestBookmarkRecord {
    public var slug: String = ""
    public var savedAt: Date = Date()

    public init(slug: String = "", savedAt: Date = Date()) {
        self.slug = slug
        self.savedAt = savedAt
    }
}

public enum IceBriefPersistence {
    public static var schema: Schema {
        Schema([WatchlistRecord.self, DigestBookmarkRecord.self])
    }

    public static var isRunningUnitTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    /// 模拟器（含无签名 CI 构建）未携带 `com.apple.developer.icloud-services` 签名权限，
    /// 直接初始化 `cloudKitDatabase: .private(...)` 会触发 `CKContainer.m:760` 异步 `SIGTRAP`；
    /// 仅在已签名真机上启用私有 iCloud CloudKit 同步，模拟器与单测自动使用本地/内存持久化。
    public static var canEnableCloudKit: Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        return !isRunningUnitTests
        #endif
    }

    /// 真机优先启用私有 iCloud CloudKit 容器，在模拟器、单测或受限环境自动降级为本地/内存持久化
    public static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        if inMemory || isRunningUnitTests {
            let memConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            if let c = try? ModelContainer(for: schema, configurations: [memConfig]) {
                return c
            }
        } else {
            if canEnableCloudKit {
                let cloudConfig = ModelConfiguration(
                    schema: schema,
                    isStoredInMemoryOnly: false,
                    cloudKitDatabase: .private(AppConfig.iCloudContainerIdentifier)
                )
                if let c = try? ModelContainer(for: schema, configurations: [cloudConfig]) {
                    return c
                }
            }
            let localConfig = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: false,
                cloudKitDatabase: .none
            )
            if let c = try? ModelContainer(for: schema, configurations: [localConfig]) {
                return c
            }
        }
        // 极端兜底：纯内存容器，确保永不因磁盘权限崩溃
        let fallback = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        return try! ModelContainer(for: schema, configurations: [fallback])
    }

    @MainActor
    public static func fetchWatchlist(from context: ModelContext) -> [String] {
        let descriptor = FetchDescriptor<WatchlistRecord>(sortBy: [SortDescriptor(\.addedAt, order: .reverse)])
        let rows = (try? context.fetch(descriptor)) ?? []
        var seen = Set<String>()
        var out: [String] = []
        for row in rows {
            let sym = row.symbol.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            if !sym.isEmpty, seen.insert(sym).inserted {
                out.append(sym)
            }
        }
        return out
    }

    @MainActor
    public static func saveWatchlist(_ symbols: [String], in context: ModelContext) {
        let existing = (try? context.fetch(FetchDescriptor<WatchlistRecord>())) ?? []
        for row in existing {
            context.delete(row)
        }
        var seen = Set<String>()
        let now = Date()
        for (idx, raw) in symbols.enumerated() {
            let sym = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            guard !sym.isEmpty, seen.insert(sym).inserted else { continue }
            // 保持原序（越靠前 addedAt 越新）
            context.insert(WatchlistRecord(symbol: sym, addedAt: now.addingTimeInterval(Double(-idx))))
        }
        try? context.save()
    }

    @MainActor
    public static func fetchBookmarks(from context: ModelContext) -> [String] {
        let descriptor = FetchDescriptor<DigestBookmarkRecord>(sortBy: [SortDescriptor(\.savedAt, order: .reverse)])
        let rows = (try? context.fetch(descriptor)) ?? []
        var seen = Set<String>()
        var out: [String] = []
        for row in rows {
            let slug = row.slug.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if !slug.isEmpty, seen.insert(slug).inserted {
                out.append(slug)
            }
        }
        return out
    }

    @MainActor
    public static func saveBookmarks(_ slugs: [String], in context: ModelContext) {
        let existing = (try? context.fetch(FetchDescriptor<DigestBookmarkRecord>())) ?? []
        for row in existing {
            context.delete(row)
        }
        var seen = Set<String>()
        let now = Date()
        for (idx, raw) in slugs.enumerated() {
            let slug = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !slug.isEmpty, seen.insert(slug).inserted else { continue }
            context.insert(DigestBookmarkRecord(slug: slug, savedAt: now.addingTimeInterval(Double(-idx))))
        }
        try? context.save()
    }
}
