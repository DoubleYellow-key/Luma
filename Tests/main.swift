import AppKit
import ImageIO

func check(_ condition: @autoclosure () -> Bool,_ title:String) {
    guard condition() else { print("FAIL",title); exit(1) }
    print("PASS",title)
}
func pump(_ condition:()->Bool,timeout:TimeInterval = 4) -> Bool {
    let until = Date().addingTimeInterval(timeout)
    while !condition() && until.timeIntervalSinceNow > 0 {
        RunLoop.main.run(until:Date().addingTimeInterval(0.02))
    }
    return condition()
}
var swipe = Swipe()
check(swipe.consume(dx:-65,dy:7,began:true,inverted:true) == 1 &&
      swipe.consume(dx:-68,dy:2,began:false,inverted:true) == 0 &&
      swipe.consume(dx:58,dy:2,began:true,inverted:true) == -1 &&
      swipe.consume(dx:8,dy:65,began:true,inverted:true) == 0,"one navigation per horizontal gesture")
let root = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true).standardizedFileURL
let folder = root.appendingPathComponent("临时 相册",isDirectory:true)
try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
func file(_ name:String) -> URL { folder.appendingPathComponent(name) }
func sample(_ name:String,_ i:Int,_ format:NSBitmapImageRep.FileType = .png) throws {
    let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:960+i,pixelsHigh:696,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    saved {
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:rep)
        Artwork.card(i,NSRect(x:-90,y:-63,width:1140,height:822))
    }
    try rep.representation(using:format,properties:[:])!.write(to:file(name))
}
try sample("IMG_1.jpg",1,.jpeg)
try sample("IMG_2.PNG",2)
try sample("IMG_10.png",3)
try sample(".hide.png",4)
try Data("text".utf8).write(to:file("readme.md"))
try Data("oops".utf8).write(to:file("z.png"))
try FileManager.default.createDirectory(at:file("fake.png"),withIntermediateDirectories:true)
var a = Album.read([file("IMG_2.PNG")])
check(a.files.map(\.lastPathComponent) == ["IMG_1.jpg","IMG_2.PNG","IMG_10.png","z.png"] && a.index == 1,"single image selects the correct position, natural order, hidden files and folders")
check(a.move(to:2) && a.current?.lastPathComponent == "IMG_10.png","next")
check(a.move(to:4) && a.index == 0 && a.move(to:-1) && a.index == 3,"wrap both ways")
check(Album.read([file("fake.png")]).notice != nil,"empty folder")
check(Album.read([file("IMG_10.png"),file("IMG_1.jpg")]).files.count == 2,"multiple selection")
check(Album.read([file(".hide.png")]).current?.lastPathComponent == ".hide.png","explicit hidden file")
check(Picture.read(file("IMG_1.jpg"),limit:160)?.pixels.width == 160,"bounded JPEG decoding")
check(Picture.read(file("z.png"),limit:160) == nil,"invalid image")
let source = CGImageSourceCreateWithURL(file("IMG_1.jpg") as CFURL,nil)!
let oriented = root.appendingPathComponent("portrait.jpg")
let target = CGImageDestinationCreateWithURL(oriented as CFURL,"public.jpeg" as CFString,1,nil)!
CGImageDestinationAddImageFromSource(target,source,0,[kCGImagePropertyOrientation:6] as CFDictionary)
check(CGImageDestinationFinalize(target) && Picture.read(oriented,limit:160)?.pixels.height == 160 && Picture.read(oriented,limit:160)?.size.height == 961,"EXIF portrait orientation")
try FileManager.default.removeItem(at:file("z.png"))
for n in 11...15 { try sample("IMG_\(n).png",n) }
let app = NSApplication.shared
let frame = CGRect(x:0,y:0,width:1024,height:680)
let win = NSWindow(contentRect:frame,styleMask:[.titled,.closable,.resizable,.fullSizeContentView],backing:.buffered,defer:false)
win.titlebarAppearsTransparent = true
win.titleVisibility = .hidden
win.appearance = NSAppearance(named:.darkAqua)
let viewer = Viewer(frame:frame)
let records = root.appendingPathComponent("reviews.sqlite3")
viewer.selection.store = MarkStore(location:records)
win.contentView = viewer
win.makeFirstResponder(viewer)
func capture(_ name:String) throws {
    viewer.layoutSubtreeIfNeeded()
    guard let output = ProcessInfo.processInfo.environment["LUMA_CAPTURE"] else { return }
    let rep = viewer.bitmapImageRepForCachingDisplay(in:viewer.bounds)!
    viewer.cacheDisplay(in:viewer.bounds,to:rep)
    try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:output).appendingPathComponent(name+".png"))
}
func key(_ code:UInt16) {
    let s = code == 123 ? "\u{f702}" : "\u{f703}"
    let e = NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:[],timestamp:0,windowNumber:win.windowNumber,context:nil,characters:s,charactersIgnoringModifiers:s,isARepeat:false,keyCode:code)!
    win.sendEvent(e)
}
try capture("Welcome")
viewer.open([file("IMG_2.PNG")])
check(pump({viewer.photo?.size.width == 962}),"async open")
viewer.layoutSubtreeIfNeeded()
key(124)
check(pump({viewer.photo?.size.width == 963}),"right arrow through NSWindow")
viewer.layoutSubtreeIfNeeded()
RunLoop.main.run(until:Date().addingTimeInterval(0.35))
try capture("Viewer")
key(123)
check(pump({viewer.photo?.size.width == 962}),"left arrow through NSWindow")
viewer.go(0)
viewer.layoutSubtreeIfNeeded()
let click = NSEvent.mouseEvent(with:.leftMouseDown,location:CGPoint(x:474,y:42),modifierFlags:[],timestamp:0,windowNumber:win.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:1)!
viewer.mouseDown(with:click)
check(pump({viewer.photo?.size.width == 971}),"thumbnail selection")
let nextControl = viewer.subviews.compactMap { $0 as? Tool }.first { $0.symbol == "chevron.right" }!
nextControl.performClick(nil)
check(pump({viewer.photo?.size.width == 972}),"next button")
viewer.rotate()
viewer.zoom(2)
viewer.resetSize(actual:true)
win.setContentSize(CGSize(width:660,height:460))
try capture("Small")
for _ in 0..<25 { viewer.step(1) }
viewer.go(0)
check(pump({viewer.photo?.size.width == 961}),"rapid navigation")
viewer.open([folder])
viewer.open([oriented])
check(pump({viewer.photo?.size.height == 961 && viewer.album.files.count == 1}),"new folder takes precedence")
viewer.step(1)
check(viewer.album.current?.lastPathComponent == oriented.lastPathComponent,"single file is stable")

// A real ImageIO round trip exercises the same tags the inspector reads.
let exif:Properties = [kCGImagePropertyExifDateTimeOriginal:"2001:12:05 10:30:00",
                       kCGImagePropertyExifLensModel:"Prime 35 mm",kCGImagePropertyExifFNumber:2.8,
                       kCGImagePropertyExifFocalLength:35,kCGImagePropertyExifISOSpeedRatings:[400],
                       kCGImagePropertyExifExposureTime:0.002]
let tag:Properties = [kCGImagePropertyExifDictionary:exif,kCGImagePropertyTIFFDictionary:
                        [kCGImagePropertyTIFFModel:"Luma Test Camera"]]
let tagged = root.appendingPathComponent("Sunset.jpg")
let jpeg = CGImageDestinationCreateWithURL(tagged as CFURL,"public.jpeg" as CFString,1,nil)!
CGImageDestinationAddImageFromSource(jpeg,source,0,tag as CFDictionary)
check(CGImageDestinationFinalize(jpeg),"EXIF fixture")
let values = Picture.read(tagged,limit:1000)?.metadata?.camera.map { $0.1 } ?? []
check(values.contains("1/500 s") && values.contains("400") && values.contains("ƒ/2.8"),"EXIF shutter, aperture and ISO")
let picks = [oriented,tagged,file("IMG_10.png")]
check(Sorting(key:.taken).sorted(picks).first == tagged,"capture date before fallback")
let sizes = Sorting(key:.size,reversed:true).sorted(picks).map { (try? $0.resourceValues(forKeys:[.fileSizeKey]).fileSize) ?? 0 }
check(sizes == sizes.sorted(by:>),"size descending")
try FileManager.default.setAttributes([.modificationDate:Date(timeIntervalSince1970:100)],ofItemAtPath:oriented.path)
check(Sorting(key:.modified).sorted(picks).first == oriented,"modified ascending")
try FileManager.default.setAttributes([.modificationDate:Date()],ofItemAtPath:oriented.path)
win.setContentSize(frame.size)
viewer.open(picks)
check(pump({ viewer.photo != nil && viewer.album.files.count == 3 }),"selected set loads")
viewer.go(viewer.album.files.firstIndex(of:tagged)!)
check(pump({ viewer.photo?.metadata?.camera.isEmpty == false }),"image metadata refreshed")
check(pump({ viewer.loader.cached(oriented) && viewer.loader.cached(picks[2]) }),"both neighbors preloaded")
viewer.resort(Sorting(key:.taken))
check(pump({ !viewer.sortingNow && viewer.album.current == tagged && viewer.album.index == 0 }),"sort preserves current image")
viewer.toggleInfo()
try capture("Inspector")
viewer.toggleImmersive()
check(viewer.hiddenBars && !viewer.showsInfo,"hide controls")
try capture("Immersive")
viewer.revealTools()
check(!viewer.hiddenBars,"restore controls on interaction")
viewer.toggleImmersive()
let gifURL = root.appendingPathComponent("Sequence.gif")
let gif = CGImageDestinationCreateWithURL(gifURL as CFURL,"com.compuserve.gif" as CFString,3,nil)!
let frameInfo:Properties = [kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.12]]
for url in [file("IMG_1.jpg"),file("IMG_2.PNG"),file("IMG_10.png")] {
    let image = Picture.read(url,limit:640)!.pixels
    CGImageDestinationAddImage(gif,image,frameInfo as CFDictionary)
}
check(CGImageDestinationFinalize(gif),"GIF fixture")
viewer.open([gifURL,tagged])
check(pump({ viewer.album.files.contains(gifURL) }),"open GIF")
viewer.go(viewer.album.files.firstIndex(of:gifURL)!)
check(pump({ viewer.player.playing && viewer.player.index == 1 }),"GIF autoplay")
viewer.player.toggle()
let held = viewer.player.index
RunLoop.main.run(until:Date().addingTimeInterval(0.32))
check(!viewer.player.playing && held == viewer.player.index,"pause persists")
viewer.player.step(1)
check(pump({viewer.player.index == 2}),"next frame")
viewer.player.step(1)
check(pump({viewer.player.index == 0}),"last frame wraps")
viewer.player.step(-1)
check(pump({viewer.player.index == 2}),"previous frame wraps")
try capture("GIF")
viewer.player.toggle()
viewer.step(1)
check(pump({viewer.photo?.frames == 1}),"navigate away")
RunLoop.main.run(until:Date().addingTimeInterval(0.25))
check(!viewer.player.playing && viewer.player.image == nil,"GIF playback stops and releases frame")
if let output = ProcessInfo.processInfo.environment["LUMA_CAPTURE"] {
    for asset in [gifURL,tagged] {
        try Data(contentsOf:asset).write(to:URL(fileURLWithPath:output).appendingPathComponent(asset.lastPathComponent))
    }
}

viewer.open([folder])
check(pump({ viewer.album.files.count == 8 && viewer.photo != nil }),"review album")
viewer.toggleReview()
let first = viewer.album.files[0], second = viewer.album.files[1]
let original = try Data(contentsOf:first)
func shortcut(_ s:String,code:UInt16 = 0) {
    let event = NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:[],timestamp:0,windowNumber:win.windowNumber,context:nil,characters:s,charactersIgnoringModifiers:s,isARepeat:false,keyCode:code)!
    win.sendEvent(event)
}
shortcut("5")
shortcut("p")
check(viewer.currentMark == Mark(stars:5,flag:.pick),"P and 5 stars are independent")
viewer.step(1)
shortcut("3")
shortcut("x")
check(viewer.currentMark == Mark(stars:3,flag:.reject),"reject without deleting")
shortcut("u")
check(viewer.currentMark == Mark(stars:3,flag:.none),"unflag keeps stars")
viewer.undoMark()
check(viewer.currentMark.flag == .reject,"undo latest flag")
let another = Selections()
another.store = MarkStore(location:records)
try another.begin(viewer.album.files)
check(another.mark(first).stars == 5 && another.picks == [first] && another.mark(second).flag == .reject,"marks survive reopening")
try another.edit(second,stars:4)
viewer.flag(.pick)
check(viewer.currentMark == Mark(stars:4,flag:.pick),"two connections preserve unrelated fields")
viewer.step(1)
shortcut("x")
viewer.step(1)
shortcut("4")
viewer.applyFilter(.stars(4))
check(viewer.album.files.count == 3 && viewer.album.index == 2,"at least four stars")
viewer.applyFilter(.rejected)
check(viewer.album.files.count == 1,"show rejected")
viewer.flag(.none)
check(viewer.album.files.count == 8 && viewer.selection.filter == .all,"last match removed returns to all")
viewer.flag(.reject)
viewer.applyFilter(.picks)
check(viewer.album.files == [first,second],"pick filter")
viewer.applyFilter(.all,focus:first)
check(pump({ viewer.photo?.size.width == 961 }),"restore and focus")
viewer.layoutSubtreeIfNeeded()
RunLoop.main.run(until:Date().addingTimeInterval(0.3))
try capture("Review")
shortcut("c")
check(pump({ viewer.pair?.pinnedURL == first && viewer.photo?.size.width == 962 }),"pin reference and show next")
viewer.zoom(2)
check(viewer.pair?.factor == 2,"linked magnification")
let pair = viewer.pair!
pair.pan(28,16,canvas:viewer.bounds,photo:viewer.photo!)
check(pair.focal.x < 0.5 && pair.focal.y < 0.5,"drag updates common focal point")
viewer.step(1)
check(pump({ viewer.pair?.pinnedURL == first && viewer.photo?.size.width == 963 && viewer.pair?.factor == 2 }),"navigation preserves reference and zoom")
shortcut("\t",code:48)
check(viewer.pair?.leftSelected == true && viewer.currentMark.stars == 5,"Tab targets pinned photo")
viewer.rate(4)
check(viewer.selection.mark(first).stars == 4 && viewer.selection.mark(viewer.album.current!).stars == 0,"left changes do not touch right")
viewer.resetSize()
try capture("Compare")
win.setContentSize(CGSize(width:660,height:460))
try capture("CompareSmall")
win.setContentSize(frame.size)
shortcut("c")
check(pump({viewer.pair == nil && viewer.album.current == first && viewer.photo?.size.width == 961}),"return to active side")
viewer.selection.autoAdvance = true
viewer.flag(.pick)
check(viewer.album.current == second,"auto advance")
viewer.selection.autoAdvance = false
viewer.toggleReview()
check(!viewer.reviewing,"return to normal shortcuts")
let peer = root.appendingPathComponent("elsewhere",isDirectory:true)
try FileManager.default.createDirectory(at:peer,withIntermediateDirectories:true)
let conflict = peer.appendingPathComponent(first.lastPathComponent)
try Data("other copy".utf8).write(to:conflict)
let missing = peer.appendingPathComponent("gone.jpg")
let result = try PickExport.copy([first,conflict,second,missing],into:root,base:"精选照片")
let files = try FileManager.default.contentsOfDirectory(at:result.directory,includingPropertiesForKeys:nil)
check(result.copied == 3 && files.count == 3 && result.errors.count == 1,"same names and missing source reported")
let again = try PickExport.copy([first],into:root,base:"精选照片")
check(again.copied == 1 && again.directory != result.directory,"fresh directory on repeated export")
let existing = try Data(contentsOf:first)
let copy = try Data(contentsOf:result.directory.appendingPathComponent(first.lastPathComponent))
check(existing == original && copy == original,"source and exported bytes unchanged")
do {
    _ = try PickExport.copy([],into:root)
    check(false,"empty selection must fail")
} catch { print("PASS no empty export") }
