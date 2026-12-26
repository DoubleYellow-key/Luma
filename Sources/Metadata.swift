import AppKit
import ImageIO

typealias Properties = [CFString:Any]

enum Order:String,CaseIterable {
    case name, taken, modified, size
    var title:String {
        switch self {
        case .name: return tr("文件名","File Name")
        case .taken: return tr("拍摄时间","Date Taken")
        case .modified: return tr("修改时间","Date Modified")
        case .size: return tr("文件大小","File Size")
        }
    }
}

struct Sorting:Equatable {
    var key:Order = .name
    var reversed = false
    static var saved:Sorting {
        Sorting(key:Order(rawValue:UserDefaults.standard.string(forKey:"Sort") ?? "") ?? .name,
                reversed:UserDefaults.standard.bool(forKey:"Reverse"))
    }
    func save() {
        UserDefaults.standard.set(key.rawValue,forKey:"Sort")
        UserDefaults.standard.set(reversed,forKey:"Reverse")
    }
    func sorted(_ files:[URL],cancelled:()->Bool = { false }) -> [URL] {
        var keys = [URL:Double]()
        if key != .name {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier:"en_US_POSIX")
            formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
            for url in files {
                if cancelled() { return [] }
                keys[url] = autoreleasepool {
                    let attrs = try? URL(fileURLWithPath:url.path).resourceValues(forKeys:[.contentModificationDateKey,.fileSizeKey])
                    if key == .size { return Double(attrs?.fileSize ?? 0) }
                    if key == .taken, let info = Metadata.read(url), let text = Metadata.capture(info),
                       let shot = formatter.date(from:text) { return shot.timeIntervalSince1970 }
                    return attrs?.contentModificationDate?.timeIntervalSince1970 ?? 0
                }
            }
        }
        return files.sorted { a,b in
            let (x,y) = reversed ? (b,a) : (a,b)
            if let k = keys[x], let l = keys[y], k != l { return k < l }
            let cmp = x.lastPathComponent.localizedStandardCompare(y.lastPathComponent)
            return cmp == .orderedSame ? x.path < y.path : cmp == .orderedAscending
        }
    }
}

struct Metadata {
    typealias Field = (String,String)
    var camera = [Field]()
    var file = [Field]()
    static func read(_ url:URL) -> Properties? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL,[kCGImageSourceShouldCache:false] as CFDictionary) else { return nil }
        return CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? Properties
    }
    static func capture(_ info:Properties) -> String? {
        let exif = info[kCGImagePropertyExifDictionary] as? Properties
        return exif?[kCGImagePropertyExifDateTimeOriginal] as? String ?? exif?[kCGImagePropertyExifDateTimeDigitized] as? String
    }
    init(_ info:Properties,url:URL,size:CGSize,bytes:Int64,count:Int) {
        let tiff = info[kCGImagePropertyTIFFDictionary] as? Properties ?? [:]
        let exif = info[kCGImagePropertyExifDictionary] as? Properties ?? [:]
        func number(_ key:CFString) -> Double? {
            guard let n = (exif[key] as? NSNumber)?.doubleValue, n.isFinite, n>0 else { return nil }
            return n
        }
        if let date = Self.capture(info) {
            camera.append((tr("拍摄时间","Captured"),String(date.prefix(10)).replacingOccurrences(of:":",with:"-")+String(date.dropFirst(10))))
        }
        let make = tiff[kCGImagePropertyTIFFMake] as? String ?? ""
        let model = tiff[kCGImagePropertyTIFFModel] as? String ?? ""
        let device = (model.lowercased().hasPrefix(make.lowercased()) ? model : make+" "+model).trimmingCharacters(in:.whitespaces)
        if !device.isEmpty { camera.append((tr("相机","Camera"),device)) }
        if let lens = exif[kCGImagePropertyExifLensModel] as? String { camera.append((tr("镜头","Lens"),lens)) }
        if let n = number(kCGImagePropertyExifFocalLength) { camera.append((tr("焦距","Focal length"),String(format:"%.4g mm",n))) }
        if let n = number(kCGImagePropertyExifFNumber) { camera.append((tr("光圈","Aperture"),String(format:"ƒ/%.3g",n))) }
        if let n = number(kCGImagePropertyExifExposureTime) {
            let value = n < 0.5 ? String(format:"1/%.0f s",1/n) : String(format:"%.3g s",n)
            camera.append((tr("快门","Shutter"),value))
        }
        if let iso = (exif[kCGImagePropertyExifISOSpeedRatings] as? [NSNumber])?.first { camera.append(("ISO",iso.stringValue)) }
        if let gps = info[kCGImagePropertyGPSDictionary] as? Properties,
           let lat = gps[kCGImagePropertyGPSLatitude] as? NSNumber, let lon = gps[kCGImagePropertyGPSLongitude] as? NSNumber {
            let x = gps[kCGImagePropertyGPSLatitudeRef] as? String ?? ""
            let y = gps[kCGImagePropertyGPSLongitudeRef] as? String ?? ""
            camera.append(("GPS",String(format:"%.5f°%@  %.5f°%@",lat.doubleValue,x,lon.doubleValue,y)))
        }
        file = [(tr("名称","Name"),url.lastPathComponent),
                (tr("尺寸","Dimensions"),"\(Int(size.width)) × \(Int(size.height))"),
                (tr("大小","Size"),ByteCountFormatter.string(fromByteCount:bytes,countStyle:.file))]
        if count>1 { file.append((tr("帧数","Frames"),String(count))) }
        if let profile = info[kCGImagePropertyProfileName] as? String { file.append((tr("色彩配置","Color profile"),profile)) }
        if let date = try? url.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate {
            file.append((tr("修改时间","Modified"),date.formatted(date:.numeric,time:.shortened)))
        }
    }
}

// Draw the available fields only. A scroll view preserves all rows on small screens.
final class Inspector:NSView {
    override var isFlipped:Bool { true }
    private var rows = [(String,String)]()
    func update(_ info:Metadata?) {
        rows.removeAll()
        if let info {
            rows.append(("EXIF",""))
            rows += info.camera.isEmpty ? [("",tr("没有拍摄信息","No camera metadata"))] : info.camera
            rows.append((tr("文件","FILE"),""))
            rows += info.file
        }
        setFrameSize(CGSize(width:256,height:CGFloat(rows.count*33+18)))
        needsDisplay = true
    }
    override func draw(_ dirtyRect:NSRect) {
        for (i,row) in rows.enumerated() {
            let y = 10+CGFloat(i*33)
            if row.1.isEmpty {
                label(row.0,CGRect(x:16,y:y,width:220,height:33),12,amber,.semibold,.left,mono:true)
            } else {
                color(0xffffff,0.065).setFill()
                CGRect(x:16,y:y,width:224,height:1).fill()
                label(row.0,CGRect(x:16,y:y,width:78,height:33),11,color(0xa6a8b3),.regular,.left)
                let x:CGFloat = row.0.isEmpty ? 16 : chinese ? 74 : 96
                label(row.1,CGRect(x:x,y:y,width:240-x,height:33),12,color(0xf2f2f3),.medium,row.0.isEmpty ? .left:.right)
            }
        }
    }
}
