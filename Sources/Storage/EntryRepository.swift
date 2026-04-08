import GRDB
import Foundation

public struct EntryRepository: Sendable {
    private let dbPool: DatabasePool

    public init(dbPool: DatabasePool) {
        self.dbPool = dbPool
    }

    // MARK: - Write

    public func insert(_ entry: Entry) throws {
        try dbPool.write { db in
            try db.execute(
                sql: """
                    INSERT INTO entries (id, created_at, redacted_text, context, source, confidence, session_id)
                    VALUES (?, ?, ?, ?, ?, ?, ?)
                    """,
                arguments: [
                    entry.id, entry.createdAt, entry.redactedText,
                    entry.context, entry.source, entry.confidence, entry.sessionId,
                ]
            )
        }
    }

    // MARK: - Read

    public func fetchAll(limit: Int = 50) throws -> [Entry] {
        try dbPool.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: "SELECT * FROM entries ORDER BY created_at DESC LIMIT ?",
                arguments: [limit]
            )
            return rows.map(rowToEntry)
        }
    }

    public func fetchByDateRange(from: Date, to: Date) throws -> [Entry] {
        try dbPool.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: "SELECT * FROM entries WHERE created_at BETWEEN ? AND ? ORDER BY created_at DESC",
                arguments: [Int(from.timeIntervalSince1970), Int(to.timeIntervalSince1970)]
            )
            return rows.map(rowToEntry)
        }
    }

    public func fetchByTag(_ tag: String) throws -> [Entry] {
        try dbPool.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                    SELECT e.* FROM entries e
                    JOIN tags t ON t.entry_id = e.id
                    WHERE t.tag = ?
                    ORDER BY e.created_at DESC
                    """,
                arguments: [tag]
            )
            return rows.map(rowToEntry)
        }
    }

    public func fetchById(_ id: String) throws -> Entry? {
        try dbPool.read { db in
            let row = try Row.fetchOne(db, sql: "SELECT * FROM entries WHERE id = ?", arguments: [id])
            return row.map(rowToEntry)
        }
    }

    // MARK: - Full-text search

    public func search(_ query: String, limit: Int = 50) throws -> [Entry] {
        try dbPool.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                    SELECT e.* FROM entries e
                    JOIN entries_fts ON entries_fts.rowid = e.rowid
                    WHERE entries_fts MATCH ?
                    ORDER BY rank
                    LIMIT ?
                    """,
                arguments: [query, limit]
            )
            return rows.map(rowToEntry)
        }
    }

    // MARK: - Helpers

    private func rowToEntry(_ row: Row) -> Entry {
        Entry(
            id: row["id"],
            createdAt: row["created_at"],
            redactedText: row["redacted_text"],
            context: row["context"],
            source: row["source"],
            confidence: row["confidence"],
            sessionId: row["session_id"]
        )
    }
}
