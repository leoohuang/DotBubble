import AppKit
import Foundation
let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for (logical,scale) in [(16,1),(16,2),(32,1),(32,2),(128,1),(128,2),(256,1),(256,2),(512,1),(512,2)] {
    let n=logical*scale
    let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    let ctx=NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current=ctx
    let size=CGFloat(n)
    let bg=NSBezierPath(roundedRect:NSRect(x:size*0.07,y:size*0.07,width:size*0.86,height:size*0.86),xRadius:size*0.20,yRadius:size*0.20)
    NSGradient(starting:NSColor(srgbRed:0.19,green:0.38,blue:0.31,alpha:1),ending:NSColor(srgbRed:0.04,green:0.09,blue:0.08,alpha:1))!.draw(in:bg,angle: -55)
    let star=NSBezierPath()
    let pts:[(CGFloat,CGFloat)]=[(0.50,0.82),(0.59,0.59),(0.82,0.50),(0.59,0.41),(0.50,0.18),(0.41,0.41),(0.18,0.50),(0.41,0.59)]
    star.move(to:NSPoint(x:pts[0].0*size,y:pts[0].1*size))
    for p in pts.dropFirst(){star.line(to:NSPoint(x:p.0*size,y:p.1*size))}
    star.close(); NSColor(srgbRed:0.60,green:0.97,blue:0.78,alpha:1).setFill(); star.fill()
    NSGraphicsContext.restoreGraphicsState()
    let name="icon_\(logical)x\(logical)"+(scale == 2 ? "@2x" : "")+".png"
    try bitmap.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(name))
}
