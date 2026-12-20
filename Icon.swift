import AppKit
let dir = CommandLine.arguments[1]
for base in [16,32,128,256,512] {
    for scale in [1,2] {
        let n = CGFloat(base*scale)
        let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:Int(n),pixelsHigh:Int(n),bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:bitmap)
        NSGraphicsContext.current!.cgContext.scaleBy(x:n/1024,y:n/1024)
        let tile = NSBezierPath(roundedRect:NSRect(x:100,y:100,width:824,height:824),xRadius:187,yRadius:187)
        NSGradient(starting:NSColor(srgbRed:1,green:0.51,blue:0.13,alpha:1),ending:NSColor(srgbRed:0.93,green:0.22,blue:0.02,alpha:1))!.draw(in:tile,angle:-90)
        let mark = NSBezierPath()
        mark.move(to:NSPoint(x:240,y:759))
        for (x,y) in [(380,759),(512,541),(644,759),(784,759),(574,425),(574,262),(450,262),(450,425)] {
            mark.line(to:NSPoint(x:x,y:y))
        }
        mark.close()
        NSColor.white.setFill()
        mark.fill()
        let suffix = scale == 2 ? "@2x" : ""
        try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"\(dir)/icon_\(base)x\(base)\(suffix).png"))
    }
}
