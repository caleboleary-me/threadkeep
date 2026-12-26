import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let size=1024
let colorSpace=CGColorSpace(name:CGColorSpace.sRGB)!
let ctx=CGContext(data:nil,width:size,height:size,bitsPerComponent:8,bytesPerRow:size*4,space:colorSpace,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.translateBy(x:0,y:1024);ctx.scaleBy(x:1,y:-1)
func c(_ hex:UInt32,_ a:CGFloat=1)->CGColor { CGColor(red:CGFloat((hex>>16)&255)/255,green:CGFloat((hex>>8)&255)/255,blue:CGFloat(hex&255)/255,alpha:a) }
func rounded(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat)->CGPath { CGPath(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerWidth:r,cornerHeight:r,transform:nil) }
func fill(_ p:CGPath,_ color:CGColor) {ctx.addPath(p);ctx.setFillColor(color);ctx.fillPath()}
func stroke(_ p:CGPath,_ color:CGColor,_ width:CGFloat){ctx.addPath(p);ctx.setStrokeColor(color);ctx.setLineWidth(width);ctx.setLineCap(.round);ctx.setLineJoin(.round);ctx.strokePath()}
func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat,_ hex:UInt32) {fill(rounded(x,y,w,h,r),c(hex))}
func shadowCard(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat,_ hex:UInt32) {
    ctx.saveGState();ctx.setShadow(offset:CGSize(width:0,height:16),blur:26,color:c(0x3C2E67,0.20));rect(x,y,w,h,r,hex);ctx.restoreGState()
}
let base=rounded(104,104,816,816,186)
ctx.saveGState();ctx.setShadow(offset:CGSize(width:0,height:15),blur:35,color:c(0x2C2547,0.2));fill(base,c(0xB8AFE9));ctx.restoreGState()
ctx.saveGState();ctx.addPath(base);ctx.clip()
let grad=CGGradient(colorsSpace:colorSpace,colors:[c(0xE6E1F9),c(0xB9AEEB),c(0xA89BE1)] as CFArray,locations:[0,0.65,1])!
ctx.drawLinearGradient(grad,start:CGPoint(x:130,y:105),end:CGPoint(x:910,y:920),options:[])
ctx.restoreGState()
stroke(base,c(0xFFFFFF,0.55),3)
// A conversation card and editable-looking archive overlap, matching the onboarding illustration.
shadowCard(200,238,537,338,65,0xFFFFFF)
rect(251,294,212,34,17,0xB0A5DF)
rect(251,359,302,64,24,0xEFEDF5)
rect(373,445,313,67,26,0xDAD4F3)
shadowCard(336,471,470,315,58,0xFEFDFF)
rect(380,518,204,32,16,0x6B59B8)
rect(380,583,382,46,12,0xE3DFF4)
rect(380,637,382,43,10,0xF1EFF8)
rect(380,688,382,43,10,0xF1EFF8)
for x in [CGFloat(484),CGFloat(592)] { let p=CGMutablePath();p.move(to:CGPoint(x:x,y:586));p.addLine(to:CGPoint(x:x,y:730));stroke(p,c(0xFFFFFF),4) }
for y in [CGFloat(651),CGFloat(702)] {rect(398,y,62,13,6,0xABA2CA);rect(501,y,66,13,6,0xABA2CA);rect(609,y,120,13,6,0xC5BDDC)}
// Hand-drawn accents.
let wave=CGMutablePath();wave.move(to:CGPoint(x:182,y:203));wave.addCurve(to:CGPoint(x:257,y:200),control1:CGPoint(x:206,y:159),control2:CGPoint(x:230,y:170));wave.addCurve(to:CGPoint(x:234,y:206),control1:CGPoint(x:277,y:239),control2:CGPoint(x:216,y:236));wave.addCurve(to:CGPoint(x:345,y:192),control1:CGPoint(x:258,y:160),control2:CGPoint(x:297,y:223));stroke(wave,c(0x7867C8),15)
let spark=CGMutablePath();for i in 0..<4 {let a=Double(i)*Double.pi/4;let dx=cos(a)*35,dy=sin(a)*35;spark.move(to:CGPoint(x:800-dx,y:221-dy));spark.addLine(to:CGPoint(x:800+dx,y:221+dy))};stroke(spark,c(0xF49B66),13)
// Crisp oversized dark cursor, outlined in white so it reads at Dock size.
let cursor=CGMutablePath();cursor.move(to:CGPoint(x:667,y:610));cursor.addLine(to:CGPoint(x:846,y:750));cursor.addLine(to:CGPoint(x:773,y:758));cursor.addLine(to:CGPoint(x:814,y:831));cursor.addLine(to:CGPoint(x:771,y:855));cursor.addLine(to:CGPoint(x:730,y:781));cursor.addLine(to:CGPoint(x:681,y:835));cursor.closeSubpath()
ctx.saveGState();ctx.setShadow(offset:CGSize(width:0,height:8),blur:12,color:c(0x312644,0.35));stroke(cursor,c(0xFFFFFF),20);ctx.restoreGState();fill(cursor,c(0x29243E));stroke(cursor,c(0xFFFFFF),9)
let out=URL(fileURLWithPath:CommandLine.arguments[1]);let dest=CGImageDestinationCreateWithURL(out as CFURL,UTType.png.identifier as CFString,1,nil)!;CGImageDestinationAddImage(dest,ctx.makeImage()!,nil);CGImageDestinationFinalize(dest)
