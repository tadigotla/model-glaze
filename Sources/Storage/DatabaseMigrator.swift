import GRDB
import Foundation

/// Runs all registered migrations against the database.
public enum DatabaseMigrator {
    public static func migrate(_ dbPool: DatabasePool) throws {
        var migrator = GRDB.DatabaseMigrator()
        migrator.registerMigration("v1_initial_schema", migrate: InitialSchema.migrate)
        try migrator.migrate(dbPool)
    }

    /// Returns (or creates) the shared DatabasePool at the XDG data path.
    public static func openDatabase() throws -> DatabasePool {
        let dir = dataDirectory()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let dbURL = dir.appendingPathComponent("entries.db")
        let pool = try DatabasePool(path: dbURL.path)
        try migrate(pool)
        return pool
    }

    public static func dataDirectory() -> URL {
        let base = FileManager.default.homeDirectoryForCurrentUser
        return base.appendingPathComponent(".local/share/journal")
    }
}
