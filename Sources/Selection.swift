import Foundation
import SQLite3

enum Flag:Int { case none, pick, reject }

struct Mark:Equatable {
    var stars = 0
    var flag:Flag = .none
}

enum ReviewFilter:Equatable {
    case all, picks, rejected, undecided, stars(Int)
    static let options:[Self] = [.all,.picks,.rejected,.undecided,.stars(5),.stars(4),.stars(3),.stars(2),.stars(1)]
    var name:String {
        switch self {
        case .all: return tr("全部照片","All Photos")
        case .picks: return tr("保留","Picks")
        case .rejected: return tr("淘汰","Rejected")
        case .undecided: return tr("待定","Undecided")
        case .stars(let n): return n == 5 ? "★★★★★" : tr("\(n) 星及以上","\(n) stars & up")
        }
    }
    func matches(_ mark:Mark) -> Bool {
        switch self {
        case .all: return true
        case .picks: return mark.flag == .pick
        case .rejected: return mark.flag == .reject
        case .undecided: return mark.flag == .none
        case .stars(let n): return mark.stars >= n
        }
    }
}

struct ReviewError:LocalizedError {
    let text:String
    var errorDescription:String? { text }
}

// The main viewer and Cove previews run in separate processes. Write just
// the field being edited, never a cached snapshot of an entire album.
final class MarkStore {
    private let location:URL
    private var db:OpaquePointer?
    init(location:URL? = nil) {
        self.location = location ?? FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0]
            .appendingPathComponent("Luma/Selections.sqlite3")
    }
    deinit { sqlite3_close(db) }
    private func failure() -> ReviewError {
        ReviewError(text:tr("无法读写选片记录。","Unable to access ratings. ") + String(cString:sqlite3_errmsg(db)))
    }
    private func connect() throws {
        guard db == nil else { return }
        try FileManager.default.createDirectory(at:location.deletingLastPathComponent(),withIntermediateDirectories:true)
        guard sqlite3_open(location.path,&db) == SQLITE_OK else {
            let error = failure()
            sqlite3_close(db); db = nil
            throw error
        }
        sqlite3_busy_timeout(db,750)
        let sql = "CREATE TABLE IF NOT EXISTS marks(path TEXT PRIMARY KEY, stars INTEGER DEFAULT 0, flag INTEGER DEFAULT 0)"
        guard sqlite3_exec(db,sql,nil,nil,nil) == SQLITE_OK else {
            let error = failure()
            sqlite3_close(db); db = nil
            throw error
        }
    }
    private func statement(_ sql:String,path:String? = nil) throws -> OpaquePointer {
        try connect()
        var handle:OpaquePointer?
        guard sqlite3_prepare_v2(db,sql,-1,&handle,nil) == SQLITE_OK, let handle else { throw failure() }
        if let path, sqlite3_bind_text(handle,1,path,-1,unsafeBitCast(-1,to:sqlite3_destructor_type.self)) != SQLITE_OK {
            sqlite3_finalize(handle)
            throw failure()
        }
        return handle
    }
    func read() throws -> [String:Mark] {
        if db == nil && !FileManager.default.fileExists(atPath:location.path) { return [:] }
        let query = try statement("SELECT path,stars,flag FROM marks")
        defer { sqlite3_finalize(query) }
        var values = [String:Mark]()
        while true {
            switch sqlite3_step(query) {
            case SQLITE_ROW:
                guard let path = sqlite3_column_text(query,0) else { continue }
                let stars = min(5,max(0,Int(sqlite3_column_int(query,1))))
                values[String(cString:path)] = Mark(stars:stars,flag:Flag(rawValue:Int(sqlite3_column_int(query,2))) ?? .none)
            case SQLITE_DONE: return values
            default: throw failure()
            }
        }
    }
    func put(_ path:String,stars:Int? = nil,flag:Flag? = nil) throws -> Mark {
        let sql = """
        INSERT INTO marks(path,stars,flag) VALUES(?1,coalesce(?2,0),coalesce(?3,0))
        ON CONFLICT(path) DO UPDATE SET stars=coalesce(?2,stars), flag=coalesce(?3,flag)
        RETURNING stars,flag
        """
        let query = try statement(sql,path:path)
        defer { sqlite3_finalize(query) }
        if let stars { sqlite3_bind_int(query,2,Int32(min(5,max(0,stars)))) }
        if let flag { sqlite3_bind_int(query,3,Int32(flag.rawValue)) }
        guard sqlite3_step(query) == SQLITE_ROW else { throw failure() }
        let result = Mark(stars:Int(sqlite3_column_int(query,0)),flag:Flag(rawValue:Int(sqlite3_column_int(query,1))) ?? .none)
        guard sqlite3_step(query) == SQLITE_DONE else { throw failure() }
        if result == Mark() {
            let clear = try statement("DELETE FROM marks WHERE path=? AND stars=0 AND flag=0",path:path)
            defer { sqlite3_finalize(clear) }
            guard sqlite3_step(clear) == SQLITE_DONE else { throw failure() }
        }
        return result
    }
}

final class Selections {
    var store = MarkStore()
    var files = [URL]()
    var filter:ReviewFilter = .all
    var autoAdvance = false
    private var marks = [String:Mark]()
    private(set) var picks = [URL]()
    private var history = [(url:URL,stars:Int?,flag:Flag?)]()
    private var paths = [URL:String]()
    func mark(_ url:URL) -> Mark { marks[paths[url] ?? url.standardizedFileURL.path] ?? Mark() }
    func matching(_ f:ReviewFilter) -> [URL] {
        f == .all ? files : files.filter { f.matches(mark($0)) }
    }
    func reload() throws {
        marks = try store.read()
        picks = matching(.picks)
    }
    func begin(_ urls:[URL]) throws {
        files = urls
        paths.removeAll(keepingCapacity:true)
        for url in urls { paths[url] = url.standardizedFileURL.path }
        filter = .all
        marks = [:]
        picks = []
        history.removeAll()
        try reload()
    }
    func edit(_ url:URL,stars:Int? = nil,flag:Flag? = nil,record:Bool = true) throws {
        let previous = mark(url)
        let key = url.standardizedFileURL.path
        let updated = try store.put(key,stars:stars,flag:flag)
        marks[key] = updated
        if previous.flag != updated.flag {
            if updated.flag == .pick { picks.append(url) }
            else { picks.removeAll { $0 == url } }
        }
        if record && updated != previous {
            history.append((url,stars == nil ? nil:previous.stars,flag == nil ? nil:previous.flag))
        }
    }
    func undo() throws -> URL? {
        guard let item = history.last else { return nil }
        try edit(item.url,stars:item.stars,flag:item.flag,record:false)
        history.removeLast()
        return item.url
    }
}

struct ExportResult {
    let directory:URL
    var copied = 0
    var errors = [String]()
}

enum PickExport {
    static func copy(_ sources:[URL],into parent:URL,base:String = tr("精选照片","Luma Picks"),
                     progress: (Int)->Void = { _ in }) throws -> ExportResult {
        let fm = FileManager.default
        guard !sources.isEmpty else { throw ReviewError(text:tr("还没有标记保留的照片。","No picks yet.")) }
        // Reserve a fresh folder in one filesystem operation, even for concurrent exports.
        var suffix = 1
        var folder = parent.appendingPathComponent(base,isDirectory:true)
        while true {
            do { try fm.createDirectory(at:folder,withIntermediateDirectories:false); break }
            catch CocoaError.fileWriteFileExists {
                suffix += 1
                folder = parent.appendingPathComponent("\(base) (\(suffix))",isDirectory:true)
            }
        }
        var result = ExportResult(directory:folder)
        for (index,source) in sources.enumerated() {
            do {
                let attrs = try fm.attributesOfItem(atPath:source.path)
                guard attrs[.type] as? FileAttributeType == .typeRegular else { throw CocoaError(.fileReadUnsupportedScheme) }
                var destination = folder.appendingPathComponent(source.lastPathComponent)
                var n = 1
                while fm.fileExists(atPath:destination.path) {
                    n += 1
                    let name = source.deletingPathExtension().lastPathComponent
                    destination = folder.appendingPathComponent("\(name) (\(n))").appendingPathExtension(source.pathExtension)
                }
                try fm.copyItem(at:source,to:destination)
                result.copied += 1
            } catch { result.errors.append(source.lastPathComponent+" · "+error.localizedDescription) }
            progress(index+1)
        }
        return result
    }
}
