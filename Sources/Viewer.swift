import AppKit

final class Viewer:NSView {
    let loader = Loader()
    let selection = Selections()
    private let bar = ReviewBar(frame:.zero)
    private(set) var reviewing = false
    private(set) var pair:PhotoPair?
    private(set) var exportStatus:String?
    private var footer:CGFloat { reviewing ? 130 : 88 }
    var markTarget:URL? {
        if let pair, pair.leftSelected { return pair.pinnedURL }
        return album.current
    }
    var currentMark:Mark { markTarget.map(selection.mark) ?? Mark() }
    private lazy var reviewButton = Tool("star",tr("选片模式  B","Review Mode  B")) { [weak self] in self?.toggleReview() }
    let indexing = OperationQueue()
    private var request = 0
    private(set) var album = Album()
    private(set) var photo: Picture?
    private var thumbs:[URL:CGImage] = [:]
    private var slots:[(Int,CGRect)] = []
    private var waiting = false
    private var failure: String?
    private var dragActive = false
    private var rotation = 0
    private var manualScale: CGFloat?
    private var offset = CGPoint.zero
    private var lastDrag: CGPoint?
    private var requestedPixels = 0
    private var swipe = Swipe()

    var quickPreview = false
    let player = GIFPlayer()
    private let inspector = Inspector()
    private let panel = NSScrollView()
    private(set) var showsInfo = false
    private(set) var immersive = false
    private(set) var hiddenBars = false
    private var hideTimer:Timer?
    private var motion:NSTrackingArea?
    private(set) var sorting = Sorting.saved
    private(set) var sortingNow = false
    private var sideWidth:CGFloat { showsInfo && album.current != nil ? 256 : 0 }
    private var initialLimit:Int { min(2560,max(1600,Int(max(bounds.width,bounds.height)*backing))) }
    private var backing:CGFloat { window?.backingScaleFactor ?? 2 }
    private var canvas:CGRect {
        let full = immersive && !showsInfo
        return CGRect(x:0,y:full ? 0:footer,width:max(1,bounds.width-sideWidth),height:max(1,bounds.height-(full ? 0:footer+54)))
    }
    private var playbackRect:CGRect {
        CGRect(x:round(canvas.midX-104),y:footer+16,width:208,height:36)
    }
    private var scaledSize: CGSize {
        guard let photo else { return .zero }
        return rotation%2 == 0 ? photo.size : CGSize(width:photo.size.height,height:photo.size.width)
    }
    private var fit: CGFloat {
        let s = scaledSize
        return min((canvas.width-24)/max(s.width,1),(canvas.height-24)/max(s.height,1),1)
    }
    private var scale: CGFloat { manualScale ?? fit }
    private lazy var pick = Tool("folder",tr("打开…  ⌘O","Open…  ⌘O")) { [weak self] in self?.choose() }
    private lazy var start = Tool("folder",tr("打开图片或文件夹","Open Image or Folder")) { [weak self] in self?.choose() }
    private lazy var prev = Tool("chevron.left",tr("上一张  ←","Previous  ←")) { [weak self] in self?.step(-1) }
    private lazy var next = Tool("chevron.right",tr("下一张  →","Next  →")) { [weak self] in self?.step(1) }
    private lazy var smaller = Tool("minus.magnifyingglass",tr("缩小  −","Zoom Out  −")) { [weak self] in self?.zoom(0.8) }
    private lazy var larger = Tool("plus.magnifyingglass",tr("放大  +","Zoom In  +")) { [weak self] in self?.zoom(1.25) }
    private lazy var ratio = Tool(nil,tr("切换适应窗口和实际像素  0 / 1","Toggle Fit and Actual Pixels  0 / 1")) { [weak self] in self?.toggleSize() }
    private lazy var turn = Tool("rotate.right",tr("顺时针旋转  R","Rotate Right  R")) { [weak self] in self?.rotate() }
    private lazy var full = Tool("arrow.up.left.and.arrow.down.right",tr("切换全屏  F","Toggle Full Screen  F")) { [weak self] in self?.window?.toggleFullScreen(nil) }
    private lazy var info = Tool("info.circle",tr("图片信息  I","Image Info  I")) { [weak self] in self?.toggleInfo() }
    private lazy var hide = Tool("rectangle.inset.filled",tr("沉浸模式  H","Immersive Mode  H")) { [weak self] in self?.toggleImmersive() }
    private lazy var order = Tool("arrow.up.arrow.down",tr("排序  S","Sort  S")) { [weak self] in self?.showSorting() }
    private lazy var pause = Tool("pause.fill",tr("播放或暂停  K","Play or Pause  K")) { [weak self] in self?.player.toggle() }
    private lazy var priorFrame = Tool("backward.frame.fill",tr("上一帧  ,","Previous Frame  ,")) { [weak self] in self?.player.step(-1) }
    private lazy var followingFrame = Tool("forward.frame.fill",tr("下一帧  .","Next Frame  .")) { [weak self] in self?.player.step(1) }
    override var acceptsFirstResponder:Bool { true }
    override init(frame:NSRect) {
        super.init(frame:frame)
        indexing.maxConcurrentOperationCount = 1
        indexing.qualityOfService = .userInitiated
        start.accent = true
        start.caption = tr("打开图片或文件夹","Open Image or Folder")
        panel.drawsBackground = false
        panel.hasVerticalScroller = true
        panel.autohidesScrollers = true
        panel.scrollerStyle = .overlay
        panel.documentView = inspector
        addSubview(panel)
        bar.viewer = self
        addSubview(bar)
        addSubview(reviewButton)
        for v in [pick,start,prev,next,smaller,larger,ratio,turn,full,info,hide,order,pause,priorFrame,followingFrame] { addSubview(v) }
        player.changed = { [weak self] in
            guard let self else { return }
            self.pause.symbol = self.player.playing ? "pause.fill" : "play.fill"
            self.setNeedsDisplay(self.canvas)
        }
        registerForDraggedTypes([.fileURL])
        needsLayout = true
    }
    required init?(coder:NSCoder) { fatalError() }
    func toggleInfo() {
        guard album.current != nil else { return }
        if pair != nil { return }
        showsInfo.toggle()
        info.selectedTool = showsInfo
        revealTools()
        refresh()
    }
    func toggleImmersive() {
        guard album.current != nil else { return }
        setImmersive(!immersive)
    }
    func setImmersive(_ on:Bool) {
        immersive = on
        hide.selectedTool = on
        if on { showsInfo = false; info.selectedTool = false }
        hideTimer?.invalidate()
        setBarsHidden(on && album.current != nil)
        refresh()
    }
    private func setBarsHidden(_ hidden:Bool) {
        hiddenBars = hidden
        if window?.styleMask.contains(.fullScreen) != true {
            for kind in [NSWindow.ButtonType.closeButton,.miniaturizeButton,.zoomButton] {
                window?.standardWindowButton(kind)?.isHidden = hidden
            }
        }
        needsLayout = true
        needsDisplay = true
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let motion { removeTrackingArea(motion) }
        let area = NSTrackingArea(rect:.zero,options:[.activeInKeyWindow,.inVisibleRect,.mouseMoved],owner:self)
        motion = area
        addTrackingArea(area)
    }
    override func mouseMoved(with event:NSEvent) {
        guard immersive, !showsInfo else { return }
        revealTools()
    }
    func revealTools() {
        hideTimer?.invalidate()
        if hiddenBars { setBarsHidden(false) }
        if immersive && !showsInfo && album.current != nil {
            hideTimer = Timer.scheduledTimer(withTimeInterval:2.2,repeats:false) { [weak self] _ in
                self?.setBarsHidden(true)
            }
        }
    }
    func showSorting() {
        guard album.current != nil else { return }
        revealTools()
        let menu = NSMenu()
        for (i,key) in Order.allCases.enumerated() {
            let item = menu.addItem(withTitle:key.title,action:#selector(pickSort(_:)),keyEquivalent:"")
            item.target = self
            item.tag = i
            item.state = sorting.key == key ? .on:.off
        }
        menu.addItem(.separator())
        let item = menu.addItem(withTitle:tr("降序","Descending"),action:#selector(pickSort(_:)),keyEquivalent:"")
        item.tag = -1
        item.target = self
        item.state = sorting.reversed ? .on:.off
        menu.popUp(positioning:nil,at:CGPoint(x:order.frame.minX,y:order.frame.minY-3),in:self)
    }
    @objc private func pickSort(_ item:NSMenuItem) {
        var value = sorting
        if item.tag == -1 { value.reversed.toggle() }
        else { value.key = Order.allCases[item.tag] }
        value.save()
        resort(value)
    }
    func resort(_ value:Sorting) {
        guard album.current != nil else { return }
        sorting = value
        sortingNow = true
        request += 1
        let id = request, files = selection.files
        indexing.cancelAllOperations()
        needsDisplay = true
        let operation = BlockOperation()
        operation.addExecutionBlock { [weak self,weak operation] in
            let result = value.sorted(files) { operation?.isCancelled != false }
            OperationQueue.main.addOperation {
                guard let self, self.request == id, let url = self.album.current else { return }
                self.selection.files = result
                self.album.files = self.selection.matching(self.selection.filter)
                self.album.index = self.album.files.firstIndex(of:url) ?? 0
                self.sortingNow = false
                self.slots.removeAll()
                self.loader.prefetch(self.album,limit:self.initialLimit)
                self.refresh()
            }
        }
        indexing.addOperation(operation)
    }
    func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image,.folder]
        panel.directoryURL = album.current?.deletingLastPathComponent()
        guard let window else { return }
        panel.beginSheetModal(for:window) { [weak self] result in
            if result == .OK { self?.open(panel.urls) }
        }
    }
    func open(_ urls:[URL]) {
        swipe = Swipe()
        guard !urls.isEmpty else { return }
        request += 1
        let id = request
        loader.reset()
        pair = nil
        player.clear()
        sortingNow = false
        hideTimer?.invalidate()
        setBarsHidden(false)
        let ordering = sorting
        indexing.cancelAllOperations()
        waiting = true
        failure = nil
        album = Album()
        photo = nil
        window?.title = "Luma"
        window?.representedURL = nil
        refresh()
        let operation = BlockOperation()
        operation.addExecutionBlock { [weak self,weak operation] in
            let result = Album.read(urls,sorting:ordering) { operation?.isCancelled != false }
            OperationQueue.main.addOperation { [weak self] in
                guard let self, self.request == id else { return }
                self.album = result
                do { try self.selection.begin(result.files) }
                catch { self.album.notice = error.localizedDescription }
                self.waiting = false
                self.displayCurrent()
                self.revealTools()
            }
        }
        indexing.addOperation(operation)
    }
    private func displayCurrent() {
        player.clear()
        inspector.update(nil)
        photo = nil
        failure = nil
        rotation = 0
        offset = .zero
        manualScale = nil
        requestedPixels = 0
        guard let url = album.current else { refresh(); return }
        window?.title = url.lastPathComponent + (quickPreview ? tr(" — Luma 快速预览"," — Luma Preview") : " — Luma")
        window?.representedURL = url
        refresh()
        decode(url,limit:initialLimit)
    }
    private func decode(_ url:URL, limit:Int) {
        requestedPixels = limit
        loader.load(url,limit:limit) { [weak self] result in
            guard let self, self.album.current == url else { return }
            if let result {
                let initial = self.photo == nil
                self.photo = result
                if initial {
                    self.inspector.update(result.metadata)
                    self.inspector.scroll(.zero)
                    if result.frames > 1 && self.pair == nil {
                        self.pause.symbol = "pause.fill"
                        self.player.start(url,count:result.frames,limit:Int(min(3072,max(result.size.width,result.size.height))))
                    }
                    self.needsLayout = true
                }
                self.loader.prefetch(self.album,limit:self.initialLimit)
            }
            if self.photo == nil {
                self.failure = tr("无法解码此图片，可继续切换。","Unable to read this image. You can still browse.")
            }
            self.updateZoom()
        }
    }
    func step(_ delta:Int) {
        var index = album.index + delta
        if let pair, !album.files.isEmpty {
            let count = album.files.count
            if album.files[(index % count + count) % count] == pair.pinnedURL { index += delta }
        }
        go(index)
    }
    func go(_ index:Int) {
        if let pair, !album.files.isEmpty {
            let count = album.files.count
            let target = (index % count + count) % count
            if album.files[target] == pair.pinnedURL { selectSide(true); return }
            selectSide(false)
        }
        if album.move(to:index) { displayCurrent() }
    }
    func rotate() {
        guard photo != nil, pair == nil else { return }
        rotation = (rotation+1)%4
        resetSize()
    }
    func resetSize(actual:Bool = false) {
        if let pair, let photo {
            pair.reset(actual:actual,canvas:canvas,photo:photo,backing:backing)
            updateZoom()
            return
        }
        manualScale = actual ? 1/backing : nil
        offset = .zero
        updateZoom()
    }
    func toggleSize() { resetSize(actual:pair.map { $0.factor == 1 } ?? (manualScale == nil)) }
    func zoom(_ factor:CGFloat,at point:CGPoint? = nil) {
        guard let photo else { return }
        if let pair {
            pair.zoom(factor,at:point,canvas:canvas,photo:photo)
            updateZoom()
            return
        }
        let before = scale
        let target = min(32,max(min(fit,0.05),before*factor))
        let cursor = point ?? NSPoint(x:canvas.midX,y:canvas.midY)
        offset.x = (offset.x+canvas.midX-cursor.x)*target/before+cursor.x-canvas.midX
        offset.y = (offset.y+canvas.midY-cursor.y)*target/before+cursor.y-canvas.midY
        manualScale = target
        updateZoom()
    }
    private func updateZoom() {
        if let pair {
            pair.sharpen(canvas:canvas,backing:backing) { [weak self] in self?.needsDisplay = true }
            if let photo, let url = album.current {
                let need = pair.demand(photo,canvas:canvas,backing:backing)
                if need > requestedPixels+16 { decode(url,limit:min(4096,max(need,requestedPixels*2))) }
            }
        } else if let photo, photo.frames == 1, let url = album.current {
            let maxEdge = max(photo.size.width,photo.size.height)
            let pixels = Int(min(8192,maxEdge,maxEdge*scale*backing))
            if pixels > requestedPixels+16 {
                decode(url,limit:min(8192,max(pixels,requestedPixels*2)))
            }
        }
        constrain()
        ratio.caption = photo == nil ? "—" : "\(max(1,Int((scale*backing*100).rounded())))%"
        if let pair { ratio.caption = String(format:"%.2g×",pair.factor) }
        for v in [ratio,smaller,larger] { v.isEnabled = photo != nil }
        turn.isEnabled = photo != nil && pair == nil
        info.isEnabled = pair == nil
        needsDisplay = true
    }
    private func constrain() {
        let dx = max(0,(scaledSize.width*scale-canvas.width)/2)
        let dy = max(0,(scaledSize.height*scale-canvas.height)/2)
        offset = CGPoint(x:min(dx,max(-dx,offset.x)),y:min(dy,max(-dy,offset.y)))
    }
    private func refresh() {
        if album.current == nil {
            slots.removeAll()
            thumbs.removeAll()
        }
        needsLayout = true
        needsDisplay = true
        window?.makeFirstResponder(self)
    }
    override func viewDidChangeBackingProperties() { super.viewDidChangeBackingProperties(); updateZoom() }
    override func layout() {
        super.layout()
        let w = bounds.width, h = bounds.height
        let empty = album.current == nil
        start.isHidden = !empty || waiting
        let startWidth: CGFloat = chinese ? 212 : 250
        start.frame = CGRect(x:round((w-startWidth)/2),y:round(h/2-143),width:startWidth,height:44)
        reviewButton.isHidden = empty || hiddenBars
        reviewButton.selectedTool = reviewing
        reviewButton.symbol = reviewing ? "star.fill":"star"
        reviewButton.frame = CGRect(x:155,y:h-43,width:32,height:32)
        bar.frame = CGRect(x:0,y:88,width:w,height:42)
        bar.isHidden = empty || hiddenBars || !reviewing
        if !bar.isHidden { bar.sync() }
        panel.isHidden = empty || !showsInfo
        panel.frame = CGRect(x:w-256,y:footer,width:256,height:max(1,h-footer-54))
        for v in [pick,prev,next,smaller,larger,ratio,turn,full,info,hide,order] { v.isHidden = empty || hiddenBars }
        let playerBox = playbackRect
        for (i,v) in [priorFrame,pause,followingFrame].enumerated() {
            v.isHidden = empty || hiddenBars || player.count < 2
            v.frame = CGRect(x:playerBox.minX+6+CGFloat(i*34),y:playerBox.minY+3,width:32,height:30)
        }
        guard !empty else { return }
        order.frame = CGRect(x:121,y:h-43,width:32,height:32)
        pick.frame = CGRect(x:85,y:h-43,width:34,height:32)
        var x = w-14
        for v in [full,hide,info,turn,larger,ratio,smaller] {
            let width:CGFloat = v === ratio ? 57:33
            x -= width
            v.frame = CGRect(x:x,y:h-43,width:width,height:32)
            x -= v === turn ? 10:2
        }
        prev.frame = CGRect(x:16,y:24,width:38,height:40)
        next.frame = CGRect(x:w-54,y:24,width:38,height:40)
        prev.isEnabled = album.files.count>1
        next.isEnabled = prev.isEnabled
        let n = min(album.files.count,max(1,Int((w-144)/76)))
        let first = max(0,min(album.files.count-n,album.index-n/2))
        let indices = Array(first..<(first+n))
        let changed = slots.map({ $0.0 }) != indices
        slots = indices.enumerated().map { i,k in
            (k,CGRect(x:round(w/2-CGFloat(n)*38)+CGFloat(i)*76+5,y:19,width:66,height:50))
        }
        if changed {
            let urls = indices.map { album.files[$0] }
            thumbs = thumbs.filter { urls.contains($0.key) }
            loader.previews(urls) { [weak self] url,image in
                guard let self, self.slots.contains(where:{self.album.files[$0.0]==url}) else { return }
                self.thumbs[url] = image
                self.setNeedsDisplay(CGRect(x:0,y:0,width:self.bounds.width,height:88))
            }
        }
        updateZoom()
    }
    override func draw(_ dirtyRect:NSRect) {
        let w = bounds.width, h = bounds.height, mid = bounds.midY
        color(0x18191d).setFill()
        bounds.fill()
        if let url = album.current {
            color(0x0e0f11).setFill()
            canvas.fill()
            if let pair {
                pair.draw(canvas:canvas,url:url,photo:photo,marks:selection,failure:failure)
            } else if let picture = photo {
                saved {
                    NSBezierPath(rect:canvas).addClip()
                    let ctx = NSGraphicsContext.current!.cgContext
                    ctx.translateBy(x:canvas.midX+offset.x,y:canvas.midY+offset.y)
                    ctx.rotate(by:-CGFloat(rotation)*CGFloat.pi/2)
                    ctx.interpolationQuality = .high
                    let size = CGSize(width:picture.size.width*scale,height:picture.size.height*scale)
                    ctx.draw(player.image ?? picture.pixels,in:CGRect(x:-size.width/2,y:-size.height/2,width:size.width,height:size.height))
                }
            } else if failure == nil, let preview = thumbs[url] {
                let k = min((canvas.width-24)/CGFloat(preview.width),(canvas.height-24)/CGFloat(preview.height))
                let sw = k*CGFloat(preview.width), sh = k*CGFloat(preview.height)
                NSGraphicsContext.current!.cgContext.draw(preview,in:CGRect(x:canvas.midX-sw/2,y:canvas.midY-sh/2,width:sw,height:sh))
            } else {
                label(failure ?? tr("正在载入…","Loading…"),canvas,15,color(0xb3b4bb))
            }
            if !hiddenBars { drawTools(url,w,h) }
        } else if waiting {
            label(tr("正在读取文件夹…","Reading folder…"),bounds,15,color(0xb3b4bb))
        } else {
            NSGradient(starting:color(0x26272e),ending:color(0x15161a))!.draw(in:bounds,relativeCenterPosition:NSPoint(x:0,y:0.24))
            Artwork.stack(NSPoint(x:w/2,y:mid+94))
            label("Luma",CGRect(x:0,y:mid-32,width:w,height:50),37,.white,.bold)
            label(tr("拖入一张图片，用 ← → 浏览同一文件夹。","Drop an image, then use ← and → to browse its folder."),
                  CGRect(x:0,y:mid-73,width:w,height:34),15,color(0xc2c3cd))
            if let notice = album.notice {
                label(notice,CGRect(x:28,y:mid-196,width:w-56,height:42),13,amber)
            }
        }
        if dragActive {
            let border = box(bounds.insetBy(dx:6,dy:6),12)
            amber.withAlphaComponent(0.07).setFill()
            border.fill()
            amber.setStroke()
            border.lineWidth = 3
            border.stroke()
        }
    }
    private func drawTools(_ url:URL,_ w:CGFloat,_ h:CGFloat) {
        if immersive && !showsInfo {
            color(0x16171b,0.94).setFill()
            CGRect(x:0,y:0,width:w,height:88).fill()
            CGRect(x:0,y:h-54,width:w,height:54).fill()
        }
        if player.count > 1 {
            let rect = playbackRect
            color(0x111216,0.9).setFill()
            box(rect,12).fill()
            label("\(player.index+1) / \(player.count)",CGRect(x:rect.minX+108,y:rect.minY,width:90,height:36),11,amber,.medium,.center,mono:true)
        }
        let left:CGFloat = 193
        let end = smaller.frame.minX-10
        let leftActive = pair?.leftSelected == true
        let position = leftActive ? album.files.firstIndex(of:pair!.pinnedURL) ?? album.index : album.index
        let count = "\(position+1) / \(album.files.count)"
        let countWidth = min(CGFloat(count.count*8+20),max(70,end-left-105))
        label(count,CGRect(x:left,y:h-54,width:countWidth,height:54),12,amber,.medium,.left,mono:true)
        let startName = left+countWidth
        let titleBox = CGRect(x:startName,y:h-30,width:end-startName,height:23)
        label((markTarget ?? url).lastPathComponent,titleBox,13,.white,.semibold)
        var details = ""
        let displayed = leftActive ? pair?.pinned : photo
        if let photo = displayed {
            let format = titleBox.width < 185 ? "" : "   ·   " + (markTarget ?? url).pathExtension.uppercased()
            details = "\(Int(photo.size.width)) × \(Int(photo.size.height))" + format + "   ·   " +
                ByteCountFormatter.string(fromByteCount:photo.bytes,countStyle:.file)
        }
        if titleBox.width < 130, let photo = displayed { details = "\(Int(photo.size.width)) × \(Int(photo.size.height))" }
        if quickPreview && titleBox.width > 240 {
            details = tr("空格关闭","Space to close") + "   ·   " + details
        }
        label(sortingNow ? tr("正在排序…","Sorting…") : album.notice ?? details,titleBox.offsetBy(dx:0,dy:-18),11,color(0xa8aab2))
        for (index,frame) in slots {
            let pinned = album.files[index] == pair?.pinnedURL
            let selected = pair?.leftSelected == true ? pinned : index == album.index
            if selected || pinned || index == album.index {
                (selected ? amber:color(0x9496a0)).setStroke()
                let ring = box(frame.insetBy(dx:-3,dy:-3),9)
                ring.lineWidth = 2
                ring.stroke()
            }
            saved {
                let path = box(frame,6)
                color(0x2b2d34).setFill()
                path.fill()
                path.addClip()
                if let thumb = thumbs[album.files[index]] {
                    let k = max(frame.width/CGFloat(thumb.width),frame.height/CGFloat(thumb.height))
                    let size = CGSize(width:k*CGFloat(thumb.width),height:k*CGFloat(thumb.height))
                    let ctx = NSGraphicsContext.current!.cgContext
                    ctx.interpolationQuality = .high
                    ctx.draw(thumb,in:CGRect(x:frame.midX-size.width/2,y:frame.midY-size.height/2,width:size.width,height:size.height))
                    if !selected { color(0x000000,0.23).setFill(); path.fill() }
                } else {
                    label(String(index+1),frame,12,color(0xbabcc5))
                }
            }
            drawMark(selection.mark(album.files[index]),in:frame)
        }
    }
    override func mouseDown(with event:NSEvent) {
        let p = convert(event.locationInWindow,from:nil)
        if !hiddenBars, let hit = slots.first(where:{$0.1.contains(p)}) { go(hit.0); return }
        if album.current != nil && canvas.contains(p) {
            if pair != nil { selectSide(p.x < canvas.midX) }
            if event.clickCount == 2 { toggleSize() }
            else { lastDrag = p }
        } else if p.y>bounds.height-54 { window?.performDrag(with:event) }
    }
    override func mouseDragged(with event:NSEvent) {
        guard let lastDrag else { return }
        let p = convert(event.locationInWindow,from:nil)
        if let pair, let photo {
            pair.pan(p.x-lastDrag.x,p.y-lastDrag.y,canvas:canvas,photo:photo)
            self.lastDrag = p
            needsDisplay = true
            return
        }
        offset.x += p.x-lastDrag.x
        offset.y += p.y-lastDrag.y
        self.lastDrag = p
        constrain()
        needsDisplay = true
    }
    override func mouseUp(with event:NSEvent) { lastDrag = nil }
    override func magnify(with event:NSEvent) {
        zoom(max(0.4,1+event.magnification),at:convert(event.locationInWindow,from:nil))
    }
    override func scrollWheel(with event:NSEvent) {
        let point = convert(event.locationInWindow,from:nil)
        guard canvas.contains(point) else { return }
        if event.hasPreciseScrollingDeltas && !event.modifierFlags.contains(.command) {
            if manualScale == nil && (pair?.factor ?? 1) == 1 && event.phase != [] {
                let direction = swipe.consume(dx:event.scrollingDeltaX,dy:event.scrollingDeltaY,
                                              began:event.phase.contains(.began),inverted:event.isDirectionInvertedFromDevice)
                if direction != 0 { step(direction) }
                return
            }
            if let pair, let photo {
                pair.pan(event.scrollingDeltaX,-event.scrollingDeltaY,canvas:canvas,photo:photo)
                needsDisplay = true
                return
            }
            offset.x += event.scrollingDeltaX
            offset.y -= event.scrollingDeltaY
            constrain()
            needsDisplay = true
        } else {
            zoom(exp(min(0.4,max(-0.4,event.scrollingDeltaY*0.065))),at:point)
        }
    }
    override func keyDown(with event:NSEvent) {
        if event.modifierFlags.intersection([.command,.control,.option]).isEmpty {
            switch event.keyCode {
            case 123: step(-1)
            case 124: step(1)
            case 49:
                if quickPreview { window?.performClose(nil) }
                else { step(event.modifierFlags.contains(.shift) ? -1:1) }
            case 115: go(0)
            case 119: go(album.files.count-1)
            case 48 where pair != nil: selectSide(!(pair?.leftSelected ?? false))
            case 53:
                if pair != nil { compare() }
                else if quickPreview { window?.performClose(nil) }
                else if window?.styleMask.contains(.fullScreen) == true { window?.toggleFullScreen(nil) }
                else if immersive { setImmersive(false) }
                else if showsInfo { toggleInfo() }
                else { resetSize() }
            default:
                let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
                if reviewing, let n = Int(key), (0...5).contains(n) { rate(n); return }
                switch key {
                case "b": toggleReview()
                case "p": flag(.pick)
                case "x": flag(.reject)
                case "u": flag(.none)
                case "c": compare()
                case "+","=": zoom(1.25)
                case "-": zoom(0.8)
                case "0": resetSize()
                case "1": resetSize(actual:true)
                case "i": toggleInfo()
                case "h": toggleImmersive()
                case "s": showSorting()
                case "k": revealTools(); player.toggle()
                case ",": revealTools(); player.step(-1)
                case ".": revealTools(); player.step(1)
                case "r": rotate()
                case "f": window?.toggleFullScreen(nil)
                default: super.keyDown(with:event)
                }
            }
        } else { super.keyDown(with:event) }
    }
    override func draggingEntered(_ sender:NSDraggingInfo) -> NSDragOperation {
        dragActive = true
        needsDisplay = true
        return .copy
    }
    override func draggingExited(_ sender:NSDraggingInfo?) { dragActive = false; needsDisplay = true }
    override func performDragOperation(_ sender:NSDraggingInfo) -> Bool {
        draggingExited(sender)
        guard let urls = sender.draggingPasteboard.readObjects(forClasses:[NSURL.self],options:[.urlReadingFileURLsOnly:true]) as? [URL], !urls.isEmpty else { return false }
        open(urls)
        return true
    }
}

extension Viewer {
    func toggleReview() {
        guard album.current != nil else { return }
        if reviewing && pair != nil { compare() }
        reviewing.toggle()
        if !reviewing && selection.filter != .all { applyFilter(.all) }
        revealTools()
        refresh()
    }
    func filterMenu() {
        guard album.current != nil else { return }
        if !reviewing { toggleReview() }
        revealTools()
        layoutSubtreeIfNeeded()
        bar.presentMenu()
    }
    func applyFilter(_ filter:ReviewFilter,focus:URL? = nil) {
        guard let old = album.current else { return }
        var visible = selection.matching(filter)
        selection.filter = filter
        // Keep the last picture accessible when the last match was unflagged.
        if visible.isEmpty {
            selection.filter = .all
            visible = selection.files
        }
        guard !visible.isEmpty else { return }
        let hadPair = pair != nil
        if let pair, !visible.contains(pair.pinnedURL) || !visible.contains(old) || visible.count<2 {
            self.pair = nil
        }
        let index = visible.firstIndex(of:focus ?? old) ?? min(album.index,visible.count-1)
        slots.removeAll()
        album.files = visible
        album.index = index
        if album.current != old || (hadPair && pair == nil) { displayCurrent() }
        else { loader.prefetch(album,limit:initialLimit); refresh() }
    }
    private func changeMark(stars:Int? = nil,flag:Flag? = nil) {
        guard let url = markTarget else { return }
        if !reviewing { toggleReview() }
        revealTools()
        do {
            try selection.edit(url,stars:stars,flag:flag)
            if !selection.filter.matches(selection.mark(url)) {
                applyFilter(selection.filter)
            } else if flag != nil && flag != Flag.none && selection.autoAdvance && pair == nil && album.index+1 < album.files.count {
                step(1)
            }
            bar.sync()
            needsDisplay = true
        } catch { notify(error.localizedDescription) }
    }
    func flag(_ flag:Flag) { changeMark(flag:flag) }
    func rate(_ stars:Int) { changeMark(stars:stars) }
    func undoMark() {
        do {
            guard let url = try selection.undo() else { NSSound.beep(); return }
            if pair != nil { compare() }
            if !reviewing { toggleReview() }
            applyFilter(selection.filter.matches(selection.mark(url)) ? selection.filter:.all,focus:url)
        } catch { notify(error.localizedDescription) }
    }
    func reloadMarks() {
        guard album.current != nil else { return }
        do {
            try selection.reload()
            if selection.filter != .all { applyFilter(selection.filter) }
            bar.sync()
            needsDisplay = true
        } catch { notify(error.localizedDescription) }
    }

    func compare() {
        if let pair {
            let target = pair.leftSelected ? pair.pinnedURL : album.current
            self.pair = nil
            if let target, let index = album.files.firstIndex(of:target) { album.index = index }
            displayCurrent()
            return
        }
        guard album.files.count>1, let url = album.current, let photo else { NSSound.beep(); return }
        if !reviewing { toggleReview() }
        if showsInfo { toggleInfo() }
        if immersive { setImmersive(false) }
        pair = PhotoPair(url,photo)
        step(1)
    }
    private func selectSide(_ left:Bool) {
        pair?.leftSelected = left
        if let url = markTarget {
            window?.representedURL = url
            window?.title = url.lastPathComponent + (quickPreview ? tr(" — Luma 快速预览"," — Luma Preview") : " — Luma")
        }
        bar.sync()
        needsDisplay = true
    }
    private func notify(_ message:String,detail:String = "",directory:URL? = nil) {
        guard let window else { return }
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = detail
        alert.addButton(withTitle:tr("完成","Done"))
        if directory != nil { alert.addButton(withTitle:tr("打开文件夹","Open Folder")) }
        alert.beginSheetModal(for:window) { response in
            if response == .alertSecondButtonReturn, let directory { NSWorkspace.shared.open(directory) }
        }
    }
    func exportPicks(chooseLocation:Bool = false) {
        guard exportStatus == nil, let window else { return }
        do { try selection.reload() } catch { notify(error.localizedDescription); return }
        let picks = selection.matching(.picks)
        guard let first = picks.first else {
            notify(tr("还没有保留的照片","No picks yet"),detail:tr("先按 P 标记想导出的照片。","Press P to mark photos for export."))
            return
        }
        let folder = first.deletingLastPathComponent()
        if !chooseLocation && picks.allSatisfy({ $0.deletingLastPathComponent().path == folder.path }) &&
            FileManager.default.isWritableFile(atPath:folder.path) {
            copyPicks(picks,to:folder)
        } else {
            let panel = NSOpenPanel()
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.canCreateDirectories = true
            panel.prompt = tr("导出保留","Export Picks")
            panel.message = tr("将在所选位置新建「精选照片」文件夹，复制 \(picks.count) 张原图。",
                               "Copy \(picks.count) originals into a new Luma Picks folder here.")
            panel.beginSheetModal(for:window) { [weak self] response in
                if response == .OK,let url = panel.url { self?.copyPicks(picks,to:url) }
            }
        }
    }
    private func copyPicks(_ picks:[URL],to parent:URL) {
        if !reviewing { toggleReview() }
        exportStatus = "0 / \(picks.count)"
        bar.sync()
        DispatchQueue.global(qos:.userInitiated).async { [weak self] in
            let result = Result {
                try PickExport.copy(picks,into:parent) { n in
                    if n % max(1,picks.count/100) == 0 {
                        DispatchQueue.main.async { [weak self] in
                            self?.exportStatus = "\(n) / \(picks.count)"
                            self?.bar.sync()
                        }
                    }
                }
            }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.exportStatus = nil
                self.bar.sync()
                switch result {
                case .failure(let error): self.notify(error.localizedDescription)
                case .success(let report):
                    let title = tr("已导出 \(report.copied) / \(picks.count) 张原图","Exported \(report.copied) of \(picks.count) originals")
                    let message = ([report.directory.path]+report.errors.prefix(4)).joined(separator:"\n")
                    self.notify(title,detail:message,directory:report.directory)
                }
            }
        }
    }
}
