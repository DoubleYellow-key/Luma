import AppKit

func color(_ rgb:Int,_ alpha:CGFloat = 1) -> NSColor {
    NSColor(srgbRed:CGFloat(rgb >> 16)/255,green:CGFloat(rgb >> 8 & 255)/255,blue:CGFloat(rgb & 255)/255,alpha:alpha)
}
let amber = color(0xffcf57)
func box(_ rect:CGRect,_ r:CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect:rect,xRadius:r,yRadius:r)
}
func saved(_ draw:() -> Void) {
    NSGraphicsContext.saveGraphicsState()
    draw()
    NSGraphicsContext.restoreGraphicsState()
}
func gradient(_ path:NSBezierPath,_ lower:Int,_ upper:Int) {
    NSGradient(starting:color(lower),ending:color(upper))!.draw(in:path, angle:90)
}
func shadow(_ radius:CGFloat,_ y:CGFloat,_ opacity:CGFloat) {
    let s = NSShadow()
    s.shadowColor = NSColor.black.withAlphaComponent(opacity)
    s.shadowBlurRadius = radius
    s.shadowOffset = CGSize(width:0,height:y)
    s.set()
}

enum Artwork {
    // Landscape cards use a 160 × 116 point coordinate system.
    static func card(_ style:Int,_ rect:CGRect,_ degrees:CGFloat = 0) {
        saved {
            let t = NSAffineTransform()
            t.translateX(by:rect.midX,yBy:rect.midY)
            t.rotate(byDegrees:degrees)
            t.scaleX(by:rect.width/160,yBy:rect.height/116)
            t.translateX(by:-80,yBy:-58)
            t.concat()
            let path = box(CGRect(x:0,y:0,width:160,height:116),13)
            saved {
                shadow(rect.width*0.08,-rect.width*0.032,0.55)
                NSColor.black.setFill()
                path.fill()
            }
            path.addClip()
            let palettes = [[0xffad26,0xffdf78,0xfff8d4,0xf39723,0xcd601a,0x642d22,0x2c2025],
                            [0x4878b6,0xa3d5ee,0xe6f6ff,0x7196c0,0x335588,0x202f54,0x121a32],
                            [0xea9065,0xb993c1,0xffdee3,0xbc7791,0x7d526f,0x473457,0x262039]]
            let p = palettes[style % 3]
            gradient(path,p[0],p[1])
            color(p[2]).setFill()
            NSBezierPath(ovalIn:CGRect(x:style==1 ? 18:95,y:50,width:45,height:45)).fill()
            func ridge(_ points:[(CGFloat,CGFloat)],_ shade:Int) {
                let m = NSBezierPath()
                m.move(to:NSPoint(x:0,y:0))
                for (x,y) in points { m.line(to:NSPoint(x:x,y:y)) }
                m.line(to:NSPoint(x:160,y:0))
                m.close()
                color(shade).setFill()
                m.fill()
            }
            ridge([(0,62),(14,59),(38,73),(55,61),(82,74),(91,73),(114,63),(144,82),(160,77)],p[3])
            ridge([(0,53),(18,48),(45,62),(53,59),(77,66),(123,43),(160,67)],p[4])
            ridge([(0,75),(30,63),(39,54),(67,44),(87,27),(134,47),(160,43)],p[5])
            ridge([(0,20),(30,34),(65,26),(83,32),(101,37),(117,49),(137,52),(160,66)],p[6])
            color(0xffffff,0.44).setStroke()
            path.lineWidth = 3
            path.stroke()
        }
    }
    static func stack(_ center:CGPoint,scale:CGFloat = 1) {
        let w = 154*scale, h = 112*scale
        let r = CGRect(x:center.x-w/2,y:center.y-h/2,width:w,height:h)
        card(1,r.offsetBy(dx:-53*scale,dy:1*scale),15)
        card(2,r.offsetBy(dx:53*scale,dy:3*scale),-14)
        card(0,r.offsetBy(dx:0,dy:5*scale))
    }
    static func icon() {
        let plate = box(CGRect(x:92,y:92,width:840,height:840),194)
        saved {
            shadow(22,-13,0.28)
            NSColor.black.setFill()
            plate.fill()
        }
        gradient(plate,0x141418,0x393a40)
        color(0xffffff,0.2).setStroke()
        plate.lineWidth = 3
        plate.stroke()
        card(1,CGRect(x:209,y:312,width:600,height:435),12)
        card(0,CGRect(x:215,y:279,width:618,height:448),-6)
    }
}
