import AppKit
import ImageIO
import UniformTypeIdentifiers

let chinese = Locale.preferredLanguages.first { $0.hasPrefix("en") || $0.hasPrefix("zh") }?.hasPrefix("zh") == true
func tr(_ zh:String,_ en:String) -> String { chinese ? zh : en }

// One change per gesture. Ignore vertical scrolling and inertial events.
struct Swipe {
    private var x:CGFloat = 0
    private var y:CGFloat = 0
    private var finished = false
    mutating func consume(dx:CGFloat,dy:CGFloat,began:Bool,inverted:Bool) -> Int {
        if began { self = Swipe() }
        guard !finished else { return 0 }
        x += inverted ? dx : -dx
        y += dy
        if abs(y) > 36 && abs(y) > abs(x) { finished = true; return 0 }
        guard abs(x) >= 52, abs(x) > 1.5*abs(y) else { return 0 }
        finished = true
        return x < 0 ? 1 : -1
    }
}

struct Album {
    var files: [URL] = []
    var index = 0
    var notice: String?
    var current: URL? { files.indices.contains(index) ? files[index] : nil }
    static let extensions = Set(["jpg","jpeg","jpe","jfif","png","apng","heic","heif","webp","gif","bmp","tif","tiff","avif","ico","icns","dng","cr2","cr3","nef","arw","orf","raf","rw2","jp2","psd"])
    static func accepts(_ url:URL) -> Bool {
        extensions.contains(url.pathExtension.lowercased()) &&
            (try? url.resourceValues(forKeys:[.isRegularFileKey]).isRegularFile) == true
    }
    static func read(_ urls:[URL],sorting:Sorting = Sorting(),cancelled:()->Bool = { false }) -> Album {
        guard let first = urls.first?.standardizedFileURL else { return Album() }
        let empty = tr("这里没有可查看的图片。","No supported images here.")
        if urls.count > 1 {
            let picks = sorting.sorted(urls.filter(accepts),cancelled:cancelled)
            return Album(files:picks,notice:picks.isEmpty ? empty : nil)
        }
        let directory = (try? first.resourceValues(forKeys:[.isDirectoryKey]).isDirectory) == true
        if !directory && !accepts(first) {
            return Album(notice:tr("无法访问此文件，或不支持该格式。","This file is unavailable or unsupported."))
        }
        let folder = directory ? first : first.deletingLastPathComponent()
        do {
            let items = try FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:[.isRegularFileKey],options:[.skipsHiddenFiles])
            var images = items.filter(accepts)
            var chosen = first
            if !directory && !images.contains(first) {
                // Finder may pass a different capitalization or an alias of the folder.
                if let match = images.first(where:{ $0.lastPathComponent.caseInsensitiveCompare(first.lastPathComponent) == .orderedSame }) {
                    chosen = match
                } else { images.append(first) }
            }
            images = sorting.sorted(images,cancelled:cancelled)
            return Album(files:images,index:directory ? 0 : images.firstIndex(of:chosen) ?? 0,notice:images.isEmpty ? empty : nil)
        } catch {
            return directory ? Album(notice:error.localizedDescription) :
                Album(files:[first],notice:tr("请用 ⌘O 打开文件夹以浏览其他图片。","Use ⌘O to open the folder and view other images."))
        }
    }
    mutating func move(to position:Int) -> Bool {
        guard !files.isEmpty else { return false }
        let next = (position % files.count + files.count) % files.count
        guard next != index else { return false }
        index = next
        return true
    }
}

struct Picture {
    let pixels: CGImage
    let size: CGSize
    let bytes: Int64
    let metadata:Metadata?
    let frames:Int
    static func read(_ url:URL, limit:Int) -> Picture? {
        let options: [CFString:Any] = [kCGImageSourceShouldCache:false]
        guard let src = CGImageSourceCreateWithURL(url as CFURL, options as CFDictionary),
              let meta = CGImageSourceCopyPropertiesAtIndex(src,0,nil) as? [CFString:Any],
              let w = meta[kCGImagePropertyPixelWidth] as? Int,
              let h = meta[kCGImagePropertyPixelHeight] as? Int, w>0, h>0 else { return nil }
        let orientation = meta[kCGImagePropertyOrientation] as? Int ?? 1
        let size = (5...8).contains(orientation) ? CGSize(width:h,height:w) : CGSize(width:w,height:h)
        let frames = meta[kCGImagePropertyGIFDictionary] == nil ? 1 : CGImageSourceGetCount(src)
        let edge = min(limit,max(w,h),frames > 1 ? 3072 : 8192)
        guard let image = decode(src,index:0,limit:edge) else { return nil }
        let bytes = (try? url.resourceValues(forKeys:[.fileSizeKey]).fileSize) ?? 0
        let info = limit <= 172 ? nil : Metadata(meta,url:url,size:size,bytes:Int64(bytes),count:frames)
        return Picture(pixels:image,size:size,bytes:Int64(bytes),metadata:info,frames:frames)
    }
    static func decode(_ src:CGImageSource,index:Int,limit:Int) -> CGImage? {
        let params:[CFString:Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceCreateThumbnailWithTransform:true,
            kCGImageSourceShouldCacheImmediately:true,
            kCGImageSourceThumbnailMaxPixelSize:limit
        ]
        return CGImageSourceCreateThumbnailAtIndex(src,index,params as CFDictionary)
    }
}

private final class CachedPicture {
    let picture:Picture
    let modified:Date?
    let limit:Int
    init(_ picture:Picture,modified:Date?,limit:Int) {
        self.picture = picture
        self.modified = modified
        self.limit = limit
    }
}

final class Loader {
    private let neighbors = OperationQueue()
    private let pictures = NSCache<NSURL,CachedPicture>()
    private let queue = OperationQueue()
    private let thumbs = OperationQueue()
    private let cache = NSCache<NSURL,CGImage>()
    private var ticket = 0
    private var generation = 0
    init() {
        neighbors.maxConcurrentOperationCount = 1
        neighbors.qualityOfService = .utility
        pictures.totalCostLimit = 88*1024*1024
        pictures.countLimit = 4
        queue.maxConcurrentOperationCount = 2
        queue.qualityOfService = .userInitiated
        thumbs.maxConcurrentOperationCount = 3
        thumbs.qualityOfService = .utility
        cache.totalCostLimit = 20 * 1024 * 1024
    }
    func reset() {
        neighbors.cancelAllOperations()
        pictures.removeAllObjects()
        generation += 1
        ticket += 1
        queue.cancelAllOperations()
        thumbs.cancelAllOperations()
        cache.removeAllObjects()
    }
    // The cache is shared by the foreground and speculative decode queues.
    private func read(_ url:URL,limit:Int) -> Picture? {
        let stamp = try? URL(fileURLWithPath:url.path).resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate
        if let old = pictures.object(forKey:url as NSURL), old.modified == stamp,
           old.limit >= limit || max(old.picture.size.width,old.picture.size.height) <= CGFloat(old.limit) {
            return old.picture
        }
        guard let photo = Picture.read(url,limit:limit) else { return nil }
        let cost = photo.pixels.bytesPerRow*photo.pixels.height
        if cost <= 36*1024*1024 {
            pictures.setObject(CachedPicture(photo,modified:stamp,limit:limit),forKey:url as NSURL,cost:cost)
        }
        return photo
    }
    func cached(_ url:URL) -> Bool { pictures.object(forKey:url as NSURL) != nil }
    func prefetch(_ album:Album,limit:Int) {
        neighbors.cancelAllOperations()
        guard album.files.count > 1 else { return }
        for delta in album.files.count == 2 ? [1] : [1,-1] {
            let url = album.files[(album.index+delta+album.files.count)%album.files.count]
            neighbors.addOperation { [weak self] in
                autoreleasepool { _ = self?.read(url,limit:min(2560,limit)) }
            }
        }
    }
    func load(_ url:URL,limit:Int,done:@escaping (Picture?) -> Void) {
        ticket += 1
        neighbors.cancelAllOperations()
        let id = ticket
        queue.cancelAllOperations()
        queue.addOperation { [weak self] in
            let value = autoreleasepool { self?.read(url,limit:limit) }
            OperationQueue.main.addOperation {
                if self?.ticket == id { done(value) }
            }
        }
    }
    func previews(_ urls:[URL],done:@escaping (URL,CGImage) -> Void) {
        thumbs.cancelAllOperations()
        let version = generation
        for url in urls {
            if let value = cache.object(forKey:url as NSURL) { done(url,value); continue }
            thumbs.addOperation { [weak self] in
                guard let img = autoreleasepool(invoking:{ Picture.read(url,limit:172)?.pixels }) else { return }
                OperationQueue.main.addOperation {
                    guard let self, self.generation == version else { return }
                    self.cache.setObject(img,forKey:url as NSURL,cost:img.bytesPerRow*img.height)
                    done(url,img)
                }
            }
        }
    }
}
