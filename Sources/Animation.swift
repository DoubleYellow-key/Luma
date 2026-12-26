import AppKit
import ImageIO

// The image source is confined to one serial queue. Only the displayed and
// upcoming frames are retained, even for long GIFs.
final class GIFPlayer {
    private final class Reader {
        let url:URL
        let limit:Int
        private var source:CGImageSource?
        init(url:URL,limit:Int) { self.url = url; self.limit = limit }
        func frame(_ index:Int) -> (CGImage,TimeInterval)? {
            if source == nil { source = CGImageSourceCreateWithURL(url as CFURL,[kCGImageSourceShouldCache:false] as CFDictionary) }
            guard let source, index < CGImageSourceGetCount(source),
                  let img = Picture.decode(source,index:index,limit:limit) else { return nil }
            let meta = CGImageSourceCopyPropertiesAtIndex(source,index,nil) as? Properties
            let gif = meta?[kCGImagePropertyGIFDictionary] as? Properties
            let timing = gif?[kCGImagePropertyGIFUnclampedDelayTime] ?? gif?[kCGImagePropertyGIFDelayTime]
            let seconds = (timing as? NSNumber)?.doubleValue ?? 0.1
            return (img,seconds < 0.011 || !seconds.isFinite ? 0.1 : min(seconds,3600))
        }
    }
    private let decoder = OperationQueue()
    private var reader:Reader?
    private var token = 0
    private var pending:DispatchWorkItem?
    private var delay:TimeInterval = 0.1
    private var wanted = 0
    private(set) var image:CGImage?
    private(set) var index = 0
    private(set) var count = 0
    private(set) var playing = false
    var changed:(()->Void)?
    init() {
        decoder.maxConcurrentOperationCount = 1
        decoder.qualityOfService = .userInitiated
    }
    private func invalidate() {
        token += 1
        decoder.cancelAllOperations()
        pending?.cancel()
        pending = nil
    }
    func clear() {
        invalidate()
        playing = false
        index = 0
        wanted = 0
        count = 0
        image = nil
        reader = nil
    }
    func start(_ url:URL,count:Int,limit:Int) {
        clear()
        guard count > 1 else { return }
        self.count = count
        reader = Reader(url:url,limit:limit)
        playing = true
        load(0,after:0)
    }
    func toggle() {
        guard count > 1 else { return }
        invalidate()
        playing.toggle()
        wanted = index
        changed?()
        if playing { load((index+1)%count,after:delay) }
    }
    func step(_ n:Int) {
        guard count > 1 else { return }
        invalidate()
        if playing { wanted = index }
        playing = false
        wanted = (wanted+n+count)%count
        changed?()
        load(wanted,after:0)
    }
    private func load(_ frame:Int,after delay:TimeInterval) {
        guard let reader else { return }
        let deadline = DispatchTime.now()+delay
        let id = token
        decoder.addOperation { [weak self] in
            let result = autoreleasepool { reader.frame(frame) }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.token == id else { return }
                let work = DispatchWorkItem { [weak self] in
                    guard let self, self.token == id else { return }
                    guard let result else { self.playing = false; self.changed?(); return }
                    self.index = frame
                    self.image = result.0
                    self.delay = result.1
                    self.changed?()
                    if self.playing { self.load((frame+1)%self.count,after:self.delay) }
                }
                self.pending = work
                DispatchQueue.main.asyncAfter(deadline:deadline,execute:work)
            }
        }
    }
}
