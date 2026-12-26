import AppKit

func label(_ text:String,_ rect:CGRect,_ size:CGFloat,_ ink:NSColor,_ weight:NSFont.Weight = .regular,
           _ alignment:NSTextAlignment = .center,mono:Bool = false) {
    let font = mono ? NSFont.monospacedSystemFont(ofSize:size,weight:weight) : NSFont.systemFont(ofSize:size,weight:weight)
    let style = NSMutableParagraphStyle()
    style.alignment = alignment
    style.lineBreakMode = .byTruncatingMiddle
    let string = NSAttributedString(string:text,attributes:[.font:font,.foregroundColor:ink,.paragraphStyle:style])
    let h = ceil(string.size().height)
    string.draw(in:CGRect(x:rect.minX,y:round(rect.midY-h/2),width:max(0,rect.width),height:h))
}

final class Tool: NSButton {
    var run: () -> Void = {}
    var accent = false
    var filled = false { didSet { needsDisplay = true } }
    var highlightColor = amber
    var hot = false
    var selectedTool = false { didSet { needsDisplay = true } }
    var symbol: String? { didSet { needsDisplay = true } }
    var caption = "" { didSet { needsDisplay = true } }
    private var tracking: NSTrackingArea?
    init(_ name:String?,_ hint:String,_ action:@escaping () -> Void) {
        super.init(frame:.zero)
        symbol = name
        toolTip = hint
        setAccessibilityLabel(hint)
        title = ""
        isBordered = false
        focusRingType = .none
        target = self
        self.action = #selector(press)
        run = action
    }
    required init?(coder:NSCoder) { fatalError() }
    @objc private func press() { run() }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let t = NSTrackingArea(rect:.zero,options:[.activeInKeyWindow,.mouseEnteredAndExited,.inVisibleRect],owner:self)
        tracking = t
        addTrackingArea(t)
    }
    override func mouseEntered(with event:NSEvent) { hot = true; needsDisplay = true }
    override func mouseExited(with event:NSEvent) { hot = false; needsDisplay = true }
    override func draw(_ dirtyRect:NSRect) {
        if accent || filled || hot || isHighlighted {
            (accent || filled ? color(isHighlighted ? 0xe5af34 : hot ? 0xffdb7c : 0xffcf57) :
                color(0xffffff,isHighlighted ? 0.17 : 0.10)).setFill()
            box(bounds,accent ? 10 : 7).fill()
        }
        let ink = accent || filled ? color(0x252115) : selectedTool ? highlightColor : color(0xf4f4f7,isEnabled ? 0.96 : 0.28)
        let layered = symbol == "checkmark.circle.fill" || symbol == "xmark.circle.fill"
        let palette = layered ? [color(0x1c1d22),ink] : [ink]
        if let symbol, let image = NSImage(systemSymbolName:symbol,accessibilityDescription:nil)?
            .withSymbolConfiguration(.init(pointSize:accent ? 15:14,weight:.medium))?
            .withSymbolConfiguration(.init(paletteColors:palette)) {
            let center = accent ? CGFloat(23) : bounds.midX
            let pos = NSPoint(x:round(center-image.size.width/2),y:round(bounds.midY-image.size.height/2))
            image.draw(in:NSRect(origin:pos,size:image.size),from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
        }
        if accent {
            label(caption,NSRect(x:40,y:0,width:bounds.width-92,height:bounds.height),14,ink,.semibold,.left)
            label("⌘O",NSRect(x:bounds.width-49,y:0,width:36,height:bounds.height),13,ink.withAlphaComponent(0.65),.medium,.right)
        } else if !caption.isEmpty {
            label(caption,bounds,12,ink,.medium)
        }
    }
}
