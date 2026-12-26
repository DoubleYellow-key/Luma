import AppKit

final class ReviewBar:NSView {
    weak var viewer:Viewer?
    private lazy var filter = Tool(nil,tr("筛选照片","Filter photos")) { [weak self] in self?.presentMenu() }
    private lazy var pick = Tool("checkmark.circle",tr("保留  P","Pick  P")) { [weak self] in self?.viewer?.flag(.pick) }
    private lazy var reject = Tool("xmark.circle",tr("淘汰  X","Reject  X")) { [weak self] in self?.viewer?.flag(.reject) }
    private lazy var clear = Tool("minus.circle",tr("取消标记  U","Unflag  U")) { [weak self] in self?.viewer?.flag(.none) }
    private lazy var compare = Tool("rectangle.split.2x1",tr("双图对比  C","Compare  C")) { [weak self] in self?.viewer?.compare() }
    private lazy var export = Tool(nil,tr("复制保留的原图  ⇧⌘E","Export picked originals  ⇧⌘E")) { [weak self] in self?.viewer?.exportPicks() }
    private lazy var stars:[Tool] = (1...5).map { n in
        Tool("star",tr("\(n) 星","\(n) stars")) { [weak self] in
            guard let viewer = self?.viewer else { return }
            viewer.rate(viewer.currentMark.stars == n ? 0 : n)
        }
    }
    override init(frame:NSRect) {
        super.init(frame:frame)
        for button in [filter,pick,reject,clear,compare,export]+stars { addSubview(button) }
    }
    required init?(coder:NSCoder) { fatalError() }
    override func draw(_ rect:NSRect) {
        color(0x1c1d22).setFill()
        bounds.fill()
        color(0xffffff,0.07).setFill()
        CGRect(x:0,y:0,width:bounds.width,height:1).fill()
        for x in [pick.frame.minX-8,compare.frame.minX-8] {
            CGRect(x:x,y:12,width:1,height:18).fill()
        }
    }
    override func layout() {
        super.layout()
        filter.frame = CGRect(x:14,y:6,width:140,height:30)
        export.frame = CGRect(x:bounds.width-156,y:6,width:140,height:30)
        var x = round(bounds.midX)-155
        for star in stars { star.frame = CGRect(x:x,y:6,width:28,height:30); x += 28 }
        x += 16
        for tool in [pick,reject,clear,compare] {
            if tool === compare { x += 16 }
            tool.frame = CGRect(x:x,y:6,width:34,height:30)
            x += 34
        }
    }
    func sync() {
        guard let viewer else { return }
        let state = viewer.currentMark
        for (i,star) in stars.enumerated() {
            star.selectedTool = i < state.stars
            star.symbol = star.selectedTool ? "star.fill" : "star"
        }
        pick.selectedTool = state.flag == .pick
        pick.symbol = pick.selectedTool ? "checkmark.circle.fill":"checkmark.circle"
        reject.selectedTool = state.flag == .reject
        reject.symbol = reject.selectedTool ? "xmark.circle.fill":"xmark.circle"
        reject.highlightColor = color(0xff837e)
        compare.selectedTool = viewer.pair != nil
        compare.isEnabled = viewer.album.files.count>1
        let selection = viewer.selection
        filter.caption = selection.filter.name + "  ·  \(viewer.album.files.count)  ⌄"
        filter.selectedTool = selection.filter != .all
        let n = selection.picks.count
        export.caption = viewer.exportStatus ?? (tr("导出保留","Export Picks")+"  ·  \(n)")
        export.isEnabled = n>0 && viewer.exportStatus == nil
        export.filled = export.isEnabled
        needsDisplay = true
    }
    func presentMenu() {
        guard let viewer else { return }
        let menu = NSMenu()
        for (i,option) in ReviewFilter.options.enumerated() {
            if i == 4 { menu.addItem(.separator()) }
            let count = viewer.selection.matching(option).count
            let item = menu.addItem(withTitle:option.name+"   (\(count))",action:#selector(choose(_:)),keyEquivalent:"")
            item.tag = i
            item.target = self
            item.state = option == viewer.selection.filter ? .on:.off
            item.isEnabled = count>0
        }
        menu.autoenablesItems = false
        menu.addItem(.separator())
        let advance = menu.addItem(withTitle:tr("标记后自动下一张","Advance after flagging"),action:#selector(choose(_:)),keyEquivalent:"")
        advance.target = self
        advance.tag = -1
        advance.state = viewer.selection.autoAdvance ? .on:.off
        menu.popUp(positioning:nil,at:CGPoint(x:filter.frame.minX,y:filter.frame.minY),in:self)
    }
    @objc private func choose(_ item:NSMenuItem) {
        if item.tag < 0 { viewer?.selection.autoAdvance.toggle() }
        else { viewer?.applyFilter(ReviewFilter.options[item.tag]) }
    }
}

func drawMark(_ mark:Mark,in tile:CGRect) {
    guard mark != Mark() else { return }
    let text = (mark.flag == .pick ? "✓" : mark.flag == .reject ? "×" : "") + (mark.stars>0 ? " \(mark.stars)★" : "")
    let badge = CGRect(x:tile.minX+2,y:tile.minY+2,width:mark.stars>0 ? 39:18,height:16)
    color(0x101014,0.9).setFill()
    box(badge,4).fill()
    label(text,badge,10,mark.flag == .reject ? color(0xff837e):amber,.bold)
}
