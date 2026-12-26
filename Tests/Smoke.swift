import Foundation
import SQLite3

@main struct Smoke {
    static func main() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let db = directory.appendingPathComponent("fixture.db")
        var handle: OpaquePointer?
        precondition(sqlite3_open(db.path, &handle) == SQLITE_OK)
        let sql = """
        CREATE TABLE chat (style INTEGER);
        CREATE TABLE handle (id TEXT);
        CREATE TABLE chat_handle_join (chat_id INTEGER, handle_id INTEGER);
        CREATE TABLE chat_message_join (chat_id INTEGER, message_id INTEGER);
        CREATE TABLE message (guid TEXT, date INTEGER, is_from_me INTEGER, text TEXT, attributedBody BLOB, service TEXT, handle_id INTEGER);
        CREATE TABLE message_attachment_join (message_id INTEGER);
        INSERT INTO chat VALUES (45), (43);
        INSERT INTO handle VALUES ('alex@example.invalid'), ('sam@example.invalid');
        INSERT INTO chat_handle_join VALUES (1,1), (2,1), (2,2);
        INSERT INTO message VALUES ('fixture-1',700000000000000000,0,'Hello, "world" <tag>!',NULL,'iMessage',1),
        ('fixture-2',700000001000000000,1,'See you tomorrow!',NULL,'SMS',1),
        ('fixture-3',700000002000000000,0,NULL,X'000102','SMS',1),
        ('group-only',700000003000000000,0,'Group message',NULL,'SMS',2);
        INSERT INTO chat_message_join VALUES (1,1),(1,2),(1,3),(2,4);
        INSERT INTO message_attachment_join VALUES (2);
        """
        precondition(sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK)
        sqlite3_close(handle)

        let people = try MessageStore.conversations(contacts: [
            ContactEntry(id: "fixture", name: "Alex Example", addresses: ["alex@example.invalid"])
        ], dbURL: db)
        precondition(people.count == 1 && people[0].count == 3 && people[0].name == "Alex Example")
        for format in ArchiveFormat.allCases {
            let target = directory.appendingPathComponent("export.\(format.fileExtension)")
            let result = try MessageStore.export(people[0], options: ExportOptions(format: format), destination: target, dbURL: db, progress: { _, _ in })
            let output = try String(contentsOf: target, encoding: .utf8)
            precondition(result.count == 3 && result.unreadable == 1 && result.bytes > 0)
            precondition(output.contains("See you tomorrow!") && !output.contains("Group message"))
            if format == .html { precondition(output.contains("&lt;tag&gt;") && !output.contains("<tag>")) }
            if format == .csv { precondition(output.contains("\"\"world\"\"") && output.contains("attachment_count")) }
            print("PASS: \(format.rawValue)")
        }
        let marker = Data(Array("NSString".utf8) + [43, 5] + Array("Hello".utf8))
        precondition(MessageStore.decode(nil, marker).0 == "Hello")
        precondition(MessageStore.canonical("service123") == "service123")
        print("PASS: decoding, matching, group exclusion and synthetic fixture")
    }
}
