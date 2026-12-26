import AppKit
// ICNS stores each PNG behind a four-character type and big-endian chunk length.
func record(_ name:String,_ payload:Data) -> Data {
    var length = UInt32(8+payload.count).bigEndian
    return Data(name.utf8) + withUnsafeBytes(of:&length) { Data($0) } + payload
}
var images = Data()
for (n,normal,retina) in [(16,"icp4","ic11"),(32,"icp5","ic12"),(128,"ic07","ic13"),(256,"ic08","ic14"),(512,"ic09","ic10")] {
    for scale in [1,2] {
        let size = n*scale
        let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size,pixelsHigh:size,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        saved {
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:rep)
            let transform = NSAffineTransform()
            transform.scale(by:CGFloat(size)/1024)
            transform.concat()
            Artwork.icon()
        }
        let bytes = rep.representation(using:.png,properties:[:])!
        images.append(record(scale == 1 ? normal : retina,bytes))
    }
}
try record("icns",images).write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
