import GRDB

enum InitialSchema {
    static func migrate(_ db: Database) throws {
        try db.create(table: "entries") { t in
            t.primaryKey("id", .text).notNull()
            t.column("created_at", .integer).notNull()
            t.column("redacted_text", .text).notNull()
            t.column("context", .text)
            t.column("source", .text)
            t.column("confidence", .text)
            t.column("session_id", .text)
        }

        try db.create(table: "tags") { t in
            t.column("entry_id", .text).notNull().references("entries", onDelete: .cascade)
            t.column("tag", .text).notNull()
            t.primaryKey(["entry_id", "tag"])
        }

        try db.create(table: "themes") { t in
            t.primaryKey("id", .text).notNull()
            t.column("name", .text).notNull()
            t.column("description", .text)
            t.column("last_computed", .integer)
        }

        try db.create(table: "entry_themes") { t in
            t.column("entry_id", .text).notNull().references("entries", onDelete: .cascade)
            t.column("theme_id", .text).notNull().references("themes", onDelete: .cascade)
            t.primaryKey(["entry_id", "theme_id"])
        }

        try db.execute(sql: """
            CREATE VIRTUAL TABLE entries_fts USING fts5(
                redacted_text,
                context,
                tags,
                content='entries',
                content_rowid='rowid'
            )
            """)

        // Triggers to keep FTS index in sync
        try db.execute(sql: """
            CREATE TRIGGER entries_ai AFTER INSERT ON entries BEGIN
                INSERT INTO entries_fts(rowid, redacted_text, context)
                VALUES (new.rowid, new.redacted_text, new.context);
            END
            """)
        try db.execute(sql: """
            CREATE TRIGGER entries_ad AFTER DELETE ON entries BEGIN
                INSERT INTO entries_fts(entries_fts, rowid, redacted_text, context)
                VALUES ('delete', old.rowid, old.redacted_text, old.context);
            END
            """)
        try db.execute(sql: """
            CREATE TRIGGER entries_au AFTER UPDATE ON entries BEGIN
                INSERT INTO entries_fts(entries_fts, rowid, redacted_text, context)
                VALUES ('delete', old.rowid, old.redacted_text, old.context);
                INSERT INTO entries_fts(rowid, redacted_text, context)
                VALUES (new.rowid, new.redacted_text, new.context);
            END
            """)
    }
}
