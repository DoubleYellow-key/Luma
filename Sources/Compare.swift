import AppKit

// A stays pinned. B follows the filmstrip. Both sides share one relative
// magnification and focal point, even when the originals differ in size.
final class PhotoPair {
    let pinnedURL:URL
    var pinned:Picture
    var leftSelected = false
    private(set) var factor:CGFloat = 1
    private(set) var focal = CGPoint(x:0.5,y:0.5)
    private let loader = Loader()
    private var requested = 0
    init(_ url:URL,_ picture:Picture) { pinnedURL = url; pinned = picture }
    func half(_ canvas:CGRect,left:Bool) -> CGRect {
        let width = floor((canvas.width-2)/2)
        return CGRect(x:left ? canvas.minX:canvas.maxX-width,y:canvas.minY,width:width,height:canvas.height)
    }
    private func fit(_ p:Picture,_ area:CGRect) -> CGFloat {
        min(max(1,area.width-20)/p.size.width,max(1,area.height-20)/p.size.height,1)
    }
    private func imageArea(_ rect:CGRect) -> CGRect {
        CGRect(x:rect.minX,y:rect.minY,width:rect.width,height:max(rect.height-34,1))
    }
    private func frame(_ photo:Picture,_ area:CGRect) -> CGRect {
        let s = fit(photo,area)*factor
        let w = photo.size.width*s, h = photo.size.height*s
        func center(_ length:CGFloat,_ available:CGFloat,_ focus:CGFloat) -> CGFloat {
            let limit = max(0,(length-available)/2)
            return min(limit,max(-limit,(0.5-focus)*length))
        }
        return CGRect(x:area.midX+center(w,area.width,focal.x)-w/2,
                      y:area.midY+center(h,area.height,focal.y)-h/2,width:w,height:h)
    }
    func reset(actual:Bool,canvas:CGRect,photo:Picture,backing:CGFloat) {
        let area = imageArea(half(canvas,left:leftSelected))
        factor = actual ? max(1,1/(backing*fit(leftSelected ? pinned:photo,area))) : 1
        focal = CGPoint(x:0.5,y:0.5)
    }
    func zoom(_ amount:CGFloat,at point:CGPoint?,canvas:CGRect,photo:Picture) {
        let left = point.map { $0.x < canvas.midX } ?? leftSelected
        let area = imageArea(half(canvas,left:left))
        let point = point ?? CGPoint(x:area.midX,y:area.midY)
        let image = left ? pinned:photo
        let old = frame(image,area)
        factor = min(64,max(1,amount*factor))
        let next = frame(image,area)
        focal = CGPoint(x:(point.x-old.minX)/old.width-(point.x-area.midX)/next.width,
                        y:(point.y-old.minY)/old.height-(point.y-area.midY)/next.height)
        clamp()
    }
    func pan(_ dx:CGFloat,_ dy:CGFloat,canvas:CGRect,photo:Picture) {
        let area = imageArea(half(canvas,left:leftSelected))
        let rect = frame(leftSelected ? pinned:photo,area)
        focal.x -= dx/rect.width
        focal.y -= dy/rect.height
        clamp()
    }
    private func clamp() {
        focal.x = min(1,max(0,focal.x))
        focal.y = min(1,max(0,focal.y))
        if factor == 1 { focal = CGPoint(x:0.5,y:0.5) }
    }
    func demand(_ p:Picture,canvas:CGRect,backing:CGFloat) -> Int {
        let area = imageArea(half(canvas,left:true))
        let edge = max(p.size.width,p.size.height)
        return Int(min(4096,edge,edge*fit(p,area)*factor*backing))
    }
    func sharpen(canvas:CGRect,backing:CGFloat,done:@escaping ()->Void) {
        let needed = demand(pinned,canvas:canvas,backing:backing)
        guard needed > max(requested,pinned.pixels.width,pinned.pixels.height)+16 else { return }
        requested = min(4096,max(needed,requested*2))
        loader.load(pinnedURL,limit:requested) { [weak self] img in
            if let img { self?.pinned = img; done() }
        }
    }
    func draw(canvas:CGRect,url:URL,photo:Picture?,marks:Selections,failure:String?) {
        for left in [true,false] {
            let rect = half(canvas,left:left)
            let area = imageArea(rect)
            let active = left == leftSelected
            let source = left ? pinnedURL : url
            let mark = marks.mark(source)
            saved {
                NSBezierPath(rect:area).addClip()
                if let image = left ? pinned:photo {
                    let ctx = NSGraphicsContext.current!.cgContext
                    ctx.interpolationQuality = .high
                    ctx.draw(image.pixels,in:frame(image,area))
                } else {
                    label(failure ?? tr("正在载入…","Loading…"),area,13,.lightGray)
                }
            }
            let row = CGRect(x:rect.minX,y:rect.maxY-34,width:rect.width,height:34)
            color(active ? 0x292720 : 0x202126).setFill()
            row.fill()
            let ink = active ? amber:color(0xacafb7)
            label(left ? "A" : "B",CGRect(x:row.minX+8,y:row.minY,width:22,height:34),13,ink,.bold,.center,mono:true)
            let suffix = (mark.flag == .pick ? "✓  ":mark.flag == .reject ? "×  ":"") + String(repeating:"★",count:mark.stars)
            let tail:CGFloat = suffix.isEmpty ? 0:92
            label(source.lastPathComponent,CGRect(x:row.minX+36,y:row.minY,width:row.width-52-tail,height:34),12,.white,.medium,.left)
            label(suffix,CGRect(x:row.maxX-104,y:row.minY,width:90,height:34),13,mark.flag == .reject ? color(0xff837e):amber,.semibold,.right)
            if active {
                amber.setFill()
                CGRect(x:rect.minX,y:rect.minY,width:rect.width,height:2).fill()
            }
        }
    }
}
