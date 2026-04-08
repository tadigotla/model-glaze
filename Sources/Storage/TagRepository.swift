import GRDB
import Foundation

public struct TagRepository: Sendable {
    private let dbPool: DatabasePool

    public init(dbPool: DatabasePool) {
        self.dbPool = dbPool
    }

    public func insert(entryId: String, tags: [String]) throws {
        try dbPool.write { db in
            for tag in tags {
                try db.execute(
                    sql: "INSERT OR IGNORE INTO tags (entry_id, tag) VALUES (?, ?)",
                    arguments: [entryId, tag]
                )
            }
        }
    }

    public func fetchAllTags() throws -> [String] {
        try dbPool.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: "SELECT DISTINCT tag FROM tags ORDER BY tag"
            )
            return rows.map { $0["tag"] as String }
        }
    }

    public func fetchTags(forEntryId id: String) throws -> [String] {
        try dbPool.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: "SELECT tag FROM tags WHERE entry_id = ?",
                arguments: [id]
            )
            return rows.map { $0["tag"] as String }
        }
    }
}
