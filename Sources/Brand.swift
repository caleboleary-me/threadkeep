import SwiftUI
import AppKit

typealias LocalState<Value> = SwiftUI.State<Value>

extension Color {
    init(hex: UInt32) { self.init(red: Double((hex >> 16) & 255)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255) }
}
struct BrandPalette {
    var dark: Bool
    var window: Color { Color(hex: dark ? 0x201F22 : 0xFFFFFF) }
    var ink: Color { Color(hex: dark ? 0xF2EFF9 : 0x29272D) }
    var muted: Color { Color(hex: dark ? 0xB9B6C6 : 0x777581) }
    var accent: Color { Color(hex: dark ? 0xA89BE8 : 0x6B59B8) }
    var accentText: Color { Color(hex: dark ? 0xE6DFFB : 0x594B92) }
    var primaryText: Color { Color(hex: dark ? 0x251B4A : 0xFFFFFF) }
    var card: Color { Color(hex: dark ? 0x35323F : 0xF4F2F8) }
    var field: Color { Color(hex: dark ? 0x292731 : 0xF8F7FB) }
    var border: Color { Color(hex: dark ? 0x494552 : 0xE7E3EF) }
    var avatar: Color { Color(hex: dark ? 0x514A70 : 0xE3DFF6) }
    var selected: Color { Color(hex: dark ? 0x4B426F : 0xDDD6F4) }
    var hover: Color { Color(hex: dark ? 0x383344 : 0xEEEBF7) }
    var secondary: Color { Color(hex: dark ? 0x373347 : 0xEEEBF7) }
    var panel: Color { Color(hex: dark ? 0x332F48 : 0xDDDEF3) }
    var illustrationCard: Color { Color(hex: dark ? 0x34323E : 0xFFFFFF) }
    var wave: Color { Color(hex: 0xA89BE4) }
    var orange: Color { Color(hex: 0xF49964) }
}
struct BrandButton: ButtonStyle {
    var primary: Bool
    var minWidth: CGFloat = 76
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        BrandButtonBody(label: configuration.label, primary: primary, minWidth: minWidth, pressed: configuration.isPressed, enabled: enabled, dark: scheme == .dark)
    }
}
private struct BrandButtonBody<Label: View>: View {
    var label: Label
    var primary: Bool
    var minWidth: CGFloat
    var pressed: Bool
    var enabled: Bool
    var dark: Bool
    @LocalState private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var palette: BrandPalette { .init(dark: dark) }
    private var bg: Color {
        if !enabled { return Color(hex: dark ? 0x373442 : 0xE9E5F1) }
        if primary {
            return Color(hex: pressed ? (dark ? 0x9183D2 : 0x5847A0) : hovered ? (dark ? 0xB8ACF5 : 0x7867C8) : (dark ? 0xA89BE8 : 0x6B59B8))
        }
        return Color(hex: pressed ? (dark ? 0x2D293C : 0xD8D0EE) : hovered ? (dark ? 0x454057 : 0xE3DEF3) : (dark ? 0x373347 : 0xEEEBF7))
    }
    var body: some View {
        label.font(.system(size: 13,weight: .semibold)).lineLimit(1)
            .foregroundStyle(!enabled ? Color(hex: dark ? 0x827A95 : 0xA69DB8) : primary ? palette.primaryText : palette.accentText)
            .padding(.horizontal, 15).frame(minWidth: minWidth,minHeight: 32).background(bg,in: RoundedRectangle(cornerRadius: 9))
            .contentShape(RoundedRectangle(cornerRadius: 9))
            .onHover { hovered = $0 }.animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovered)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: pressed)
    }
}
struct BrandCheckbox: ToggleStyle {
    @Environment(\.colorScheme) private var scheme
    func makeBody(configuration: Configuration) -> some View {
        let palette=BrandPalette(dark: scheme == .dark)
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 7) {
                ZStack {
                    RoundedRectangle(cornerRadius: 4).fill(configuration.isOn ? palette.accent : palette.field)
                    RoundedRectangle(cornerRadius: 4).strokeBorder(configuration.isOn ? palette.accent : palette.border)
                    if configuration.isOn { Image(systemName: "checkmark").font(.system(size: 10,weight: .bold)).foregroundStyle(palette.primaryText) }
                }.frame(width: 16,height: 16)
                configuration.label.font(.system(size: 13))
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(configuration.isOn ? .isSelected : []).accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}
enum IllustrationKind: Equatable { case welcome, permissions, options, progress, complete }
struct EditorialIllustration: View {
    let kind: IllustrationKind
    var name: String
    var count: Int
    var format: ArchiveFormat
    var messagesAccess: Bool
    var contactsAccess: Bool
    var progress: Double?
    var filename: String?
    var compact: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @LocalState private var stage = 0
    private var animated: Bool { kind == .welcome || kind == .complete }
    private var visibleStage: Int { !animated || reduceMotion ? 4 : stage }
    private var palette: BrandPalette { .init(dark: scheme == .dark) }
    private var displayName: String { kind == .welcome ? "Jamie Park" : name }
    private var displayCount: String { kind == .welcome ? "12,480" : count.formatted() }
    var body: some View {
        GeometryReader { proxy in
            let w=proxy.size.width, h=proxy.size.height
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 18).fill(palette.panel)
                if kind == .welcome {
                    conversationCard(example: true).frame(width: 248).position(x: 148,y: h*0.30)
                    archiveCard(example: true).frame(width: 246).position(x: 185,y: h*0.68)
                        .offset(x: visibleStage >= 2 ? 0 : -27,y: visibleStage >= 2 ? 0 : -28).opacity(visibleStage >= 2 ? 1 : 0)
                    CursorShape().fill(Color(hex: 0x27232C)).overlay { CursorShape().stroke(.white,lineWidth: 1.5) }.frame(width: 17,height: 24)
                        .position(x: visibleStage >= 1 ? w-30 : 48,y: visibleStage >= 2 ? h*0.48 : h*0.28)
                } else if kind == .permissions {
                    previewCard("Messages", detail: messagesAccess ? "Access enabled" : "Read-only access", symbol: messagesAccess ? "checkmark.circle.fill" : nil).frame(width: w-30).position(x: w/2-3,y: h*0.29)
                    previewCard("Contacts", detail: contactsAccess ? "Name matching enabled" : "Name matching · Optional", symbol: contactsAccess ? "checkmark.circle.fill" : nil).frame(width: w-30).position(x: w/2+4,y: h*0.59)
                } else if kind == .options {
                    previewCard(displayName,detail: "\(displayCount) messages").frame(width: w-38).position(x: w/2-5,y: h*0.28)
                    archiveCard(example: false).frame(width: w-30).position(x: w/2+5,y: h*0.65)
                } else if kind == .progress {
                    conversationCard(example: false).frame(width: 228).position(x: 137,y: h*0.30)
                    archiveCard(example: false).frame(width: 228).position(x: 185,y: h*0.65)
                    CursorShape().fill(Color(hex: 0x27232C)).overlay{CursorShape().stroke(.white,lineWidth: 1.2)}.frame(width: 15,height: 22).position(x: w-39,y: h*0.42)
                } else {
                    previewCard(displayName,detail: "\(displayCount) messages").frame(width: 228).position(x: 137,y: h*0.30)
                    archiveCard(example: false).frame(width: 228).position(x: 185,y: h*0.63)
                        .offset(x: visibleStage >= 2 ? 0 : -20,y: visibleStage >= 2 ? 0 : 30).opacity(visibleStage >= 2 ? 1 : 0)
                    CursorShape().fill(Color(hex: 0x27232C)).overlay{CursorShape().stroke(.white,lineWidth: 1.3)}.frame(width: 17,height: 24)
                        .position(x: visibleStage >= 2 ? w-52 : 82,y: visibleStage >= 2 ? h*0.47 : h*0.27)
                }
                decorations(width: w,height: h)
            }.clipShape(RoundedRectangle(cornerRadius: 18))
        }.task(id: kind) {
            guard animated, !reduceMotion else { stage=4;return }
            stage=0
            do {
                try await Task.sleep(for: .milliseconds(230))
                withAnimation(.easeInOut(duration: 0.55)) { stage=1 }
                try await Task.sleep(for: .milliseconds(550))
                withAnimation(.spring(response: 0.55,dampingFraction: 0.79)) { stage=2 }
                try await Task.sleep(for: .milliseconds(300))
                withAnimation(.easeOut(duration: 0.35)) { stage=3 }
                try await Task.sleep(for: .milliseconds(280))
                withAnimation(.easeOut(duration: 0.4)) { stage=4 }
            } catch { }
        }
    }
    private func paper<V: View>(@ViewBuilder _ content: () -> V) -> some View {
        content().padding(14).frame(maxWidth:.infinity,alignment:.leading)
            .background(palette.illustrationCard,in: RoundedRectangle(cornerRadius: 13))
            .shadow(color: .black.opacity(scheme == .dark ? 0.16 : 0.09),radius: 11,x:0,y:7)
    }
    private func previewCard(_ title: String,detail: String,symbol: String? = nil) -> some View {
        paper { VStack(alignment:.leading,spacing: 7) {
            HStack { Text(title).font(.system(size:13,weight:.semibold)).lineLimit(1); if let symbol { Spacer(minLength: 2); Image(systemName:symbol).foregroundStyle(palette.accent) } }
            Text(detail).font(.system(size:11)).foregroundStyle(palette.muted).lineLimit(2)
        } }
    }
    private func conversationCard(example: Bool)->some View {
        paper { VStack(alignment:.leading,spacing: 12) {
            Text(displayName).font(.system(size:14,weight:.semibold)).lineLimit(1)
            HStack { bubble(example ? "Remember this trip?" : "\(displayCount) messages",sent:false); Spacer(minLength:0) }
            HStack { Spacer(minLength:0); bubble(example ? "Of course I do." : "Local conversation",sent:true) }
        } }.opacity(visibleStage >= 0 ? 1 : 0)
    }
    private func bubble(_ text: String,sent: Bool)->some View { Text(text).font(.system(size:11)).padding(.horizontal,10).padding(.vertical,8).background(sent ? palette.selected : palette.field,in:RoundedRectangle(cornerRadius:10)) }
    private func archiveCard(example: Bool) -> some View {
        paper { VStack(alignment:.leading,spacing: 8) {
            let label = example ? "Jamie Park.csv" : filename ?? "\(displayName).\(format.fileExtension)"
            HStack(alignment:.top,spacing:4) {
                Text(label).font(.system(size:13,weight:.semibold)).lineLimit(2)
                if kind == .complete && visibleStage >= 3 { Spacer(minLength:0); Image(systemName:"checkmark.circle.fill").foregroundStyle(palette.accent).transition(.scale.combined(with:.opacity)) }
            }
            Text("\(displayCount) messages · \(example ? "CSV" : format.rawValue)").font(.system(size:compact ? 9 : 11)).foregroundStyle(palette.muted).lineLimit(1)
            if kind == .complete { if visibleStage >= 3 { Text("Saved · Ready to open").font(.system(size:11)).foregroundStyle(palette.accentText).transition(.opacity) } }
            else if kind == .progress { ProgressView(value: progress ?? 0).tint(palette.accent); Text(progress.map{"\(Int(min(1,$0)*100))%"} ?? "Preparing archive…").font(.system(size:10)).foregroundStyle(palette.muted) }
            else if example || format == .csv {
                VStack(spacing: 0) {
                    csvRow(["Date","Sender","Message"],header:true)
                    if visibleStage >= 3 { csvRow(["12 Apr","Jamie",example ? "Remember this trip?" : "Message text"],header:false).transition(.opacity) }
                    if visibleStage >= 4 { csvRow(["12 Apr","Me",example ? "Of course I do." : "Message text"],header:false).transition(.opacity) }
                }.frame(minHeight: compact ? 47 : 65,alignment:.top).clipShape(RoundedRectangle(cornerRadius:5)).overlay { RoundedRectangle(cornerRadius:5).strokeBorder(palette.border) }
            } else {
                Text(format == .html ? "Readable web archive" : "Plain text transcript").font(.system(size:10)).foregroundStyle(palette.accentText)
            }
        } }
    }
    private func csvRow(_ labels: [String],header: Bool) -> some View {
        HStack(spacing: 4) {
            Text(labels[0]).frame(width:compact ? 25 : 44,alignment:.leading)
            Text(labels[1]).frame(width:compact ? 30 : 45,alignment:.leading)
            Text(labels[2]).frame(maxWidth:.infinity,alignment:.leading)
        }.font(.system(size:compact ? 7 : 9,weight:header ? .medium : .regular)).lineLimit(1).padding(.horizontal,5).frame(height:compact ? 15 : 22).background(header ? palette.selected : palette.field)
    }
    @ViewBuilder private func decorations(width w:CGFloat,height h:CGFloat) -> some View {
        let draw=visibleStage >= 4 ? 1.0 : 0.0
        if kind == .welcome {
            Squiggle(loop:true).trim(from:0,to:draw).stroke(palette.wave,style:.init(lineWidth:2.8,lineCap:.round)).frame(width:64,height:22).position(x:44,y:24)
            Spark().stroke(palette.orange,style:.init(lineWidth:2.5,lineCap:.round)).frame(width:25,height:25).position(x:w-29,y:27).scaleEffect(visibleStage >= 3 ? 1 : 0.01,anchor:.topTrailing)
            Squiggle(loop:false).trim(from:0,to:draw).stroke(palette.orange,style:.init(lineWidth:2.7,lineCap:.round)).frame(width:39,height:28).rotationEffect(.degrees(-40)).position(x:25,y:h*0.62)
            Squiggle(loop:false).trim(from:0,to:draw).stroke(palette.wave,style:.init(lineWidth:2.8,lineCap:.round)).frame(width:86,height:20).position(x:w-79,y:h-23)
        } else if kind == .permissions {
            Squiggle(loop:true).stroke(palette.wave,style:.init(lineWidth:2.5,lineCap:.round)).frame(width:47,height:18).position(x:34,y:23)
            Spark().stroke(palette.orange,style:.init(lineWidth:2.2,lineCap:.round)).frame(width:21,height:21).position(x:w-25,y:h-56)
            Squiggle(loop:false).stroke(palette.wave,style:.init(lineWidth:2.5,lineCap:.round)).frame(width:70,height:18).position(x:50,y:h-23)
        } else if kind == .options {
            Squiggle(loop:true).stroke(palette.wave,style:.init(lineWidth:2.5,lineCap:.round)).frame(width:48,height:18).rotationEffect(.degrees(-8)).position(x:w-45,y:23)
            Spark().stroke(palette.orange,style:.init(lineWidth:2,lineCap:.round)).frame(width:18,height:18).position(x:24,y:h-52)
        } else if kind == .progress {
            Squiggle(loop:false).stroke(palette.wave,style:.init(lineWidth:2.5,lineCap:.round)).frame(width:80,height:18).position(x:61,y:24)
            Spark().stroke(palette.orange,style:.init(lineWidth:2.4,lineCap:.round)).frame(width:24,height:24).rotationEffect(.degrees(22)).position(x:w-30,y:27)
        } else {
            Squiggle(loop:true).trim(from:0,to:draw).stroke(palette.wave,style:.init(lineWidth:2.8,lineCap:.round)).frame(width:64,height:22).rotationEffect(.degrees(-12)).position(x:43,y:25)
            Spark().stroke(palette.orange,style:.init(lineWidth:2.5,lineCap:.round)).frame(width:26,height:26).position(x:w-35,y:27).opacity(visibleStage >= 3 ? 1 : 0)
            Squiggle(loop:false).trim(from:0,to:draw).stroke(palette.wave,style:.init(lineWidth:2.8,lineCap:.round)).frame(width:80,height:20).rotationEffect(.degrees(8)).position(x:w-62,y:h-28)
        }
    }
}
struct Squiggle: Shape {
    var loop: Bool
    func path(in r: CGRect) -> Path {
        let w=r.width,h=r.height
        var p=Path(); p.move(to:CGPoint(x:0,y:h*0.65))
        if loop {
            p.addCurve(to:CGPoint(x:w*0.34,y:h*0.5), control1:CGPoint(x:w*0.13,y:0),control2:CGPoint(x:w*0.25,y:0))
            p.addCurve(to:CGPoint(x:w*0.21,y:h*0.6),control1:CGPoint(x:w*0.41,y:h*1.17),control2:CGPoint(x:w*0.13,y:h*1.05))
            p.addCurve(to:CGPoint(x:w*0.62,y:h*0.57),control1:CGPoint(x:w*0.32,y:-h*0.08),control2:CGPoint(x:w*0.47,y:h*0.05))
            p.addCurve(to:CGPoint(x:w,y:h*0.2),control1:CGPoint(x:w*0.77,y:h*1.12),control2:CGPoint(x:w*0.85,y:h*0.72))
        }else{
            p.addCurve(to:CGPoint(x:w*0.34,y:h*0.2),control1:CGPoint(x:w*0.13,y:h*0.8),control2:CGPoint(x:w*0.2,y:0))
            p.addCurve(to:CGPoint(x:w*0.65,y:h*0.83),control1:CGPoint(x:w*0.47,y:h*0.2),control2:CGPoint(x:w*0.48,y:h))
            p.addCurve(to:CGPoint(x:w,y:h*0.25),control1:CGPoint(x:w*0.75,y:h*0.8),control2:CGPoint(x:w*0.84,y:h*0.05))
        };return p
    }
}
struct Spark: Shape {
    func path(in r: CGRect) -> Path {
        var p=Path();let c=CGPoint(x:r.midX,y:r.midY), rad=min(r.width,r.height)/2
        for i in 0..<4 {let a=Double(i)*Double.pi/4;let dx=cos(a)*rad,dy=sin(a)*rad;p.move(to:CGPoint(x:c.x-dx,y:c.y-dy));p.addLine(to:CGPoint(x:c.x+dx,y:c.y+dy))}
        return p
    }
}
struct CursorShape: Shape {
    func path(in r:CGRect)->Path {
        let w=r.width,h=r.height
        var p=Path();p.move(to:CGPoint(x:w*0.13,y:h*0.04));p.addLine(to:CGPoint(x:w*0.9,y:h*0.65));p.addLine(to:CGPoint(x:w*0.55,y:h*0.66));p.addLine(to:CGPoint(x:w*0.72,y:h*0.94));p.addLine(to:CGPoint(x:w*0.52,y:h));p.addLine(to:CGPoint(x:w*0.34,y:h*0.72));p.addLine(to:CGPoint(x:w*0.13,y:h*0.89));p.closeSubpath();return p
    }
}
