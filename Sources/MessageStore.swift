import Foundation
import SQLite3
import Contacts
import Darwin

struct ExportFailure: LocalizedError {
    let message: String
    var errorDescription: String? { message }
    init(_ message: String) { self.message = message }
}
struct Conversation: Identifiable, Sendable {
    let id: String
    var name: String
    var addresses: [String]
    var chatIDs: [Int64]
    var count: Int
    var first: Date?
    var last: Date?
    var knownContact: Bool
    var subtitle: String { knownContact ? addresses.first ?? "" : "Unsaved contact" }
    var initials: String { knownContact ? name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased() : "?" }
}
struct ContactEntry: Sendable { let id: String; let name: String; let addresses: [String] }
enum ArchiveFormat: String, CaseIterable, Identifiable, Sendable {
    case csv = "CSV", txt = "TXT", html = "HTML"
    var id: String { rawValue }
    var fileExtension: String { rawValue.lowercased() }
}
enum DateRange: String, CaseIterable, Identifiable, Sendable {
    case all = "All messages", month = "Last 30 days", year = "Last year", custom = "Custom range"
    var id: String { rawValue }
}
struct ExportOptions: Sendable {
    var format: ArchiveFormat = .csv
    var range: DateRange = .all
    var start = Date()
    var end = Date()
    var attachments = true
    var bounds: (Date?, Date?) {
        let calendar = Calendar.current
        switch range {
        case .all: return (nil,nil)
        case .month: return (calendar.date(byAdding: .day, value: -30, to: Date()),nil)
        case .year: return (calendar.date(byAdding: .year, value: -1, to: Date()),nil)
        case .custom: return (calendar.startOfDay(for: start), calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: end)))
        }
    }
    var valid: Bool { range != .custom || Calendar.current.startOfDay(for: start) <= Calendar.current.startOfDay(for: end) }
}
struct ExportResult: Sendable { let url: URL; let count: Int; let unreadable: Int; let bytes: Int64; let format: ArchiveFormat }

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
final class Database {
    let db: OpaquePointer
    init(url: URL) throws {
        var pointer: OpaquePointer?
        let rc = sqlite3_open_v2(url.path, &pointer, SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX, nil)
        guard rc == SQLITE_OK, let handle = pointer else {
            if let pointer { sqlite3_close(pointer) }
            throw ExportFailure("Messages could not be opened. Enable Full Disk Access in System Settings and reopen the app.")
        }
        db = handle
        sqlite3_busy_timeout(db, 5000)
    }
    deinit { sqlite3_close(db) }
    func query(_ sql: String, bind: [Int64] = [], row: (OpaquePointer) throws -> Void) throws {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let s = statement else { throw ExportFailure("Unable to read the Messages database: \(String(cString: sqlite3_errmsg(db)))") }
        defer { sqlite3_finalize(s) }
        for (i,v) in bind.enumerated() { guard sqlite3_bind_int64(s, Int32(i+1), v) == SQLITE_OK else { throw ExportFailure("Unable to prepare query.") } }
        while true {
            let code = sqlite3_step(s)
            if code == SQLITE_ROW { try row(s) }
            else if code == SQLITE_DONE { return }
            else { throw ExportFailure("Database read failed: \(String(cString: sqlite3_errmsg(db)))") }
        }
    }
    static func string(_ s: OpaquePointer, _ i: Int32) -> String? {
        guard sqlite3_column_type(s,i) != SQLITE_NULL, let p = sqlite3_column_text(s,i) else { return nil }
        return String(decoding: UnsafeBufferPointer(start:p,count:Int(sqlite3_column_bytes(s,i))),as:UTF8.self)
    }
    static func blob(_ s: OpaquePointer, _ i: Int32) -> Data? {
        guard sqlite3_column_type(s,i) != SQLITE_NULL, let p = sqlite3_column_blob(s,i) else { return nil }
        return Data(bytes:p,count:Int(sqlite3_column_bytes(s,i)))
    }
    static func date(_ s: OpaquePointer, _ i: Int32) -> Date? {
        guard sqlite3_column_type(s,i) != SQLITE_NULL else { return nil }
        let v = sqlite3_column_double(s,i)
        return Date(timeIntervalSinceReferenceDate: abs(v)>1e12 ? v/1e9 : v)
    }
}

enum MessageStore {
    static var url: URL { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Messages/chat.db") }
    static func checkAccess() -> Bool {
        do { let db = try Database(url:url); try db.query("SELECT 1 FROM message LIMIT 1") { _ in }; return true }
        catch { return false }
    }
    static func contacts() throws -> [ContactEntry] {
        let store = CNContactStore()
        let keys: [CNKeyDescriptor] = [CNContactIdentifierKey as CNKeyDescriptor, CNContactGivenNameKey as CNKeyDescriptor, CNContactFamilyNameKey as CNKeyDescriptor, CNContactOrganizationNameKey as CNKeyDescriptor, CNContactPhoneNumbersKey as CNKeyDescriptor, CNContactEmailAddressesKey as CNKeyDescriptor]
        let request = CNContactFetchRequest(keysToFetch:keys)
        request.unifyResults = true
        var entries = [ContactEntry]()
        try store.enumerateContacts(with:request) { contact,_ in
            let full = [contact.givenName,contact.familyName].filter{ !$0.isEmpty }.joined(separator:" ")
            let name = full.isEmpty ? contact.organizationName : full
            let addresses = contact.phoneNumbers.map{$0.value.stringValue} + contact.emailAddresses.map{ $0.value as String }
            if !name.isEmpty && !addresses.isEmpty { entries.append(ContactEntry(id:contact.identifier,name:name,addresses:addresses)) }
        }
        return entries
    }
    static func canonical(_ raw: String) -> String {
        let value = raw.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()
        if value.contains("@") || !value.allSatisfy({ $0.isASCII && ($0.isNumber || "+ -().".contains($0)) }) { return value }
        var digits = String(value.filter{ $0.isNumber })
        guard !digits.isEmpty else { return value }
        if digits.hasPrefix("00") { digits.removeFirst(2) }
        // Convert Australian domestic numbers only when the region is Australia.
        if Locale.current.region?.identifier == "AU", digits.count == 10, digits.hasPrefix("0") { digits = "61" + digits.dropFirst() }
        if Locale.current.region?.identifier == "US" || Locale.current.region?.identifier == "CA", digits.count == 10 { digits = "1"+digits }
        return digits
    }
    static func conversations(contacts: [ContactEntry], dbURL: URL = url) throws -> [Conversation] {
        let db=try Database(url:dbURL)
        var addressMap=[String:Set<String>]()
        let names=Dictionary(contacts.map{($0.id,$0.name)}, uniquingKeysWith:{a,_ in a})
        for c in contacts { for a in c.addresses { addressMap[canonical(a),default:[]].insert(c.id) } }
        var grouped=[String:Conversation]()
        let query="""
        SELECT c.ROWID,h.id, COUNT(DISTINCT m.ROWID), MIN(CASE WHEN abs(m.date)>1000000000000 THEN m.date/1000000000.0 ELSE m.date END), MAX(CASE WHEN abs(m.date)>1000000000000 THEN m.date/1000000000.0 ELSE m.date END)
        FROM chat c JOIN chat_handle_join ch ON ch.chat_id=c.ROWID JOIN handle h ON h.ROWID=ch.handle_id
        JOIN chat_message_join cm ON cm.chat_id=c.ROWID JOIN message m ON m.ROWID=cm.message_id
        WHERE c.style=45 AND c.ROWID IN (SELECT chat_id FROM chat_handle_join GROUP BY chat_id HAVING COUNT(DISTINCT handle_id)=1)
        GROUP BY c.ROWID,h.id
        """
        try db.query(query) { s in
            guard let address=Database.string(s,1), !address.isEmpty else { return }
            let k=canonical(address); let exact=addressMap[k] ?? []
            // Merge only unambiguous exact canonical identifiers. Never infer from a name or arbitrary telephone suffix.
            let cid=exact.count == 1 ? exact.first : nil
            let id=cid.map{"contact:"+$0} ?? "address:"+k
            let chat=sqlite3_column_int64(s,0), count=Int(sqlite3_column_int64(s,2))
            let first=Database.date(s,3), last=Database.date(s,4)
            var person=grouped[id] ?? Conversation(id:id,name:cid.flatMap{names[$0]} ?? address,addresses:[],chatIDs:[],count:0,first:nil,last:nil,knownContact:cid != nil)
            if !person.addresses.contains(address) { person.addresses.append(address) }
            if !person.chatIDs.contains(chat) { person.chatIDs.append(chat); person.count += count }
            if let first { person.first = min(person.first ?? first,first) }
            if let last { person.last = max(person.last ?? last,last) }
            grouped[id]=person
        }
        var result=Array(grouped.values)
        for i in result.indices {
            result[i].addresses.sort()
            if result[i].chatIDs.count > 1 { result[i].count = try count(db:db,ids:result[i].chatIDs,options:ExportOptions()) }
        }
        return result.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    private static func filter(ids: [Int64], options: ExportOptions) -> (String,[Int64]) {
        let marks=Array(repeating:"?",count:ids.count).joined(separator:",")
        var clause="cm.chat_id IN (\(marks))"; var bind=ids
        // Current macOS stores nanoseconds; older data can use whole seconds.
        let date="(CASE WHEN abs(m.date)>1000000000000 THEN m.date ELSE m.date*1000000000 END)"
        let (start,end)=options.bounds
        if let start { clause += " AND \(date)>=?"; bind.append(Int64(start.timeIntervalSinceReferenceDate*1e9)) }
        if let end { clause += " AND \(date)<?"; bind.append(Int64(end.timeIntervalSinceReferenceDate*1e9)) }
        return (clause,bind)
    }
    private static func count(db:Database,ids:[Int64],options:ExportOptions) throws -> Int {
        let (clause,bind)=filter(ids:ids,options:options);var count=0
        try db.query("SELECT COUNT(DISTINCT m.ROWID) FROM message m JOIN chat_message_join cm ON cm.message_id=m.ROWID WHERE \(clause)",bind:bind){count=Int(sqlite3_column_int64($0,0))}
        return count
    }
    static func decode(_ text: String?, _ blob: Data?) -> (String,String) {
        if let text { return (text,"text") }
        guard let blob, !blob.isEmpty else {return ("","no text")}
        let b=[UInt8](blob), marker=Array("NSString".utf8)
        guard let i=b.indices.first(where:{offset in offset+marker.count<=b.count && b[offset..<offset+marker.count].elementsEqual(marker)}) else{return ("","unparsed encoded content")}
        let start=i+8, end=min(i+32,b.count)
        guard start<end,let j=b[start..<end].firstIndex(of:43),j+1<b.count else{return ("","unparsed encoded content")}
        var k=j+2, length=Int64(b[j+1]);let tag=length
        if tag==129 || tag==130 || tag==131 {
            let size=tag==129 ? 2 : tag==130 ? 4 : 8
            guard k+size<=b.count else{return ("","unparsed encoded content")}
            var n: UInt64=0
            for offset in 0..<size {n |= UInt64(b[k+offset]) << (8*offset)}
            length=Int64(bitPattern:n);k += size
        }
        guard length>=0, length<=Int64(b.count-k),let value=String(bytes:b[k..<(k+Int(length))],encoding:.utf8) else {return ("","unparsed encoded content")}
        return (value,"decoded")
    }
    static func csv(_ value:String) -> String { "\""+value.replacingOccurrences(of:"\"",with:"\"\"")+"\"" }
    static func html(_ value:String) -> String { value.replacingOccurrences(of:"&",with:"&amp;").replacingOccurrences(of:"<",with:"&lt;").replacingOccurrences(of:">",with:"&gt;").replacingOccurrences(of:"\"",with:"&quot;") }
    static func fileName(_ person:Conversation,format:ArchiveFormat) -> String {
        let banned=CharacterSet(charactersIn:"/\\:").union(.controlCharacters)
        let safe=person.name.components(separatedBy:banned).joined(separator:"_").trimmingCharacters(in:.whitespacesAndNewlines)
        let df=DateFormatter();df.dateFormat="yyyy-MM-dd"
        return "\(String((safe.isEmpty ? "Contact":safe).prefix(120))) Messages \(df.string(from:Date())).\(format.fileExtension)"
    }
    static func export(_ person:Conversation,options:ExportOptions,destination:URL,dbURL: URL=url,progress:@Sendable (Int,Int)->Void) throws -> ExportResult {
        guard options.valid,!person.chatIDs.isEmpty else { throw ExportFailure("Choose a valid conversation and date range.") }
        let db=try Database(url:dbURL)
        try db.query("BEGIN") { _ in }
        defer { try? db.query("ROLLBACK") { _ in } }
        let total=try count(db:db,ids:person.chatIDs,options:options)
        if total==0 {throw ExportFailure("No messages were found in this date range.")}
        progress(0,total)
        let (clause,bind)=filter(ids:person.chatIDs,options:options)
        let attachmentExpr=options.attachments ? "(SELECT COUNT(*) FROM message_attachment_join a WHERE a.message_id=m.ROWID)" : "0"
        let sql="""
        SELECT DISTINCT m.ROWID,m.guid,m.date,m.is_from_me,m.text,m.attributedBody,m.service,COALESCE(h.id,''),\(attachmentExpr)
        FROM message m JOIN chat_message_join cm ON cm.message_id=m.ROWID LEFT JOIN handle h ON h.ROWID=m.handle_id WHERE \(clause) ORDER BY CASE WHEN abs(m.date)>1000000000000 THEN m.date ELSE m.date*1000000000 END,m.ROWID
        """
        let folder=destination.deletingLastPathComponent()
        let temp=folder.appendingPathComponent(".message-export-\(UUID().uuidString).tmp")
        guard FileManager.default.createFile(atPath:temp.path,contents:nil,attributes:[.posixPermissions:0o600]) else {throw ExportFailure("Couldn’t create the export file in the chosen folder.")}
        defer {try? FileManager.default.removeItem(at:temp)}
        let handle=try FileHandle(forWritingTo:temp);defer {try? handle.close()}
        func write(_ s:String) throws {try handle.write(contentsOf:Data(s.utf8))}
        var headers=["timestamp","sender","message","service","sender_address"]
        if options.attachments {headers.append("attachment_count")};headers += ["message_id","text_status"]
        if options.format == .csv {try write("\u{FEFF}"+headers.map(csv).joined(separator:",")+"\r\n")}
        else if options.format == .html {try write("<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width\"><title>\(html(person.name)) messages</title><style>body{font:15px system-ui;margin:24px auto;max-width:760px;padding:0 16px;color:CanvasText;background:Canvas;color-scheme:light dark}article{padding:12px 16px;margin:12px 0;border:1px solid #8885;border-radius:12px}article.me{margin-left:12%;background:#0084ff18}article.other{margin-right:12%}small{opacity:.7}p{white-space:pre-wrap;overflow-wrap:anywhere}</style></head><body><h1>\(html(person.name))</h1><p>\(total) messages</p>")}
        else {try write("Messages with \(person.name)\n\(total) messages\n\n")}
        let df=ISO8601DateFormatter();df.formatOptions=[.withInternetDateTime];df.timeZone = .current
        var n=0, bad=0
        try db.query(sql,bind:bind) { s in
            try Task.checkCancellation()
            let timestamp=Database.date(s,2).map{df.string(from:$0)} ?? "";let me=sqlite3_column_int(s,3) != 0
            let sender=me ? "Me":person.name
            let (body,status)=decode(Database.string(s,4),Database.blob(s,5));if status=="unparsed encoded content" {bad+=1}
            let service=Database.string(s,6) ?? "", address=me ? "" : Database.string(s,7) ?? "", attachment=sqlite3_column_int64(s,8),guid=Database.string(s,1) ?? ""
            switch options.format {
            case .csv:
                var fields=[timestamp,sender,body,service,address];if options.attachments {fields.append(String(attachment))};fields += [guid,status];try write(fields.map(csv).joined(separator:",")+"\r\n")
            case .txt:
                let details=(options.attachments && attachment>0 ? " [\(attachment) attachment(s)]" : "")+(status=="unparsed encoded content" ? " [Encoded text unreadable]" : "")
                try write("[\(timestamp)] \(sender): \(body)\(details)\n\n")
            case .html:
                let details=(options.attachments && attachment>0 ? " · \(attachment) attachment(s)" : "")+(status=="unparsed encoded content" ? " · Encoded text unreadable" : "")
                try write("<article class=\"\(me ? "me":"other")\"><strong>\(html(sender))</strong> <small>\(html(timestamp+details))</small><p>\(html(body))</p></article>")
            }
            n+=1;if n % 100 == 0 || n==total {progress(n,total)}
        }
        if options.format == .html {try write("</body></html>")}
        try handle.synchronize();try handle.close();try Task.checkCancellation()
        // Atomic rename: the pre-existing destination is untouched if decoding fails or export is cancelled.
        guard Darwin.rename(temp.path,destination.path)==0 else {throw ExportFailure("Couldn’t save the export: \(String(cString:strerror(errno)))")}
        let bytes=(try? destination.resourceValues(forKeys:[.fileSizeKey]).fileSize).map(Int64.init) ?? 0
        return ExportResult(url:destination,count:n,unreadable:bad,bytes:bytes,format:options.format)
    }
}
