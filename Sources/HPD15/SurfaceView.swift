import SwiftUI
import AppKit
import UniformTypeIdentifiers
import HPD15Core

/// Secteur d'anneau. Angles SwiftUI (0° = droite, sens horaire à l'écran), rayons en fraction du rayon total.
struct RingSector: Shape {
    var start: Double
    var end: Double
    var inner: CGFloat
    var outer: CGFloat

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        var p = Path()
        p.addArc(center: c, radius: r * outer, startAngle: .degrees(start), endAngle: .degrees(end), clockwise: false)
        if inner > 0 {
            p.addArc(center: c, radius: r * inner, startAngle: .degrees(end), endAngle: .degrees(start), clockwise: true)
        } else {
            p.addLine(to: c)
        }
        p.closeSubpath()
        return p
    }
}

/// Disque central (A3).
struct CenterDisc: Shape {
    var radius: CGFloat
    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2 * radius
        return Path(ellipseIn: CGRect(x: rect.midX - r, y: rect.midY - r, width: 2 * r, height: 2 * r))
    }
}

/// Géométrie de la surface du HPD-15 (manuel p. 15).
enum PadGeometry {
    static let ringInner: CGFloat = 0.80
    static let centerRadius: CGFloat = 0.22

    /// Forme de chaque pad, et position de son étiquette (angle, rayon relatif).
    static func shape(_ z: Zone) -> (shape: ErasedShape, labelAngle: Double, labelRadius: CGFloat) {
        switch z {
        case .a1: return (ErasedShape(RingSector(start: 90, end: 180, inner: 0, outer: 1)), 135, 0.55)
        case .a5: return (ErasedShape(RingSector(start: 0, end: 90, inner: 0, outer: 1)), 45, 0.55)
        case .a2: return (ErasedShape(RingSector(start: 180, end: 270, inner: 0, outer: ringInner)), 225, 0.52)
        case .a4: return (ErasedShape(RingSector(start: 270, end: 360, inner: 0, outer: ringInner)), 315, 0.52)
        case .a3: return (ErasedShape(CenterDisc(radius: centerRadius)), 0, 0)
        default:
            // Anneau supérieur : B1 (à gauche) … B5 (en haut), C1 (en haut) … C5 (à droite), 18° chacun.
            let order: [Zone] = [.b1, .b2, .b3, .b4, .b5, .c1, .c2, .c3, .c4, .c5]
            let i = order.firstIndex(of: z) ?? 0
            let s = 180 + Double(i) * 18
            return (ErasedShape(RingSector(start: s, end: s + 18, inner: ringInner, outer: 1)), s + 9, (1 + ringInner) / 2)
        }
    }

    /// Pad sous un point du dessin (coordonnées dans le carré de côté `d`), pour le glisser-déposer.
    static func zone(at p: CGPoint, diameter d: CGFloat) -> Zone? {
        let r = d / 2
        let dx = p.x - r, dy = p.y - r
        let dist = sqrt(dx * dx + dy * dy) / r
        guard dist <= 1 else { return nil }
        if dist <= centerRadius { return .a3 }
        var a = Double(atan2(dy, dx)) * 180 / .pi
        if a < 0 { a += 360 }
        if a < 90 { return .a5 }
        if a < 180 { return .a1 }
        if dist < ringInner { return a < 270 ? .a2 : .a4 }
        let order: [Zone] = [.b1, .b2, .b3, .b4, .b5, .c1, .c2, .c3, .c4, .c5]
        return order[min(9, max(0, Int((a - 180) / 18)))]
    }
}

/// Dépôt d'un son (glissé depuis la liste) sur un des 15 pads du dessin.
struct PadDropDelegate: DropDelegate {
    let diameter: CGFloat
    @Binding var hovered: Zone?
    let perform: (Zone, Int) -> Void

    func validateDrop(info: DropInfo) -> Bool { info.hasItemsConforming(to: [UTType.plainText]) }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        hovered = PadGeometry.zone(at: info.location, diameter: diameter)
        return DropProposal(operation: hovered == nil ? .forbidden : .copy)
    }

    func dropExited(info: DropInfo) { hovered = nil }

    func performDrop(info: DropInfo) -> Bool {
        let target = PadGeometry.zone(at: info.location, diameter: diameter)
        hovered = nil
        guard let z = target, let provider = info.itemProviders(for: [UTType.plainText]).first else { return false }
        return SoundDrop.load(provider) { v in perform(z, v) }
    }
}

enum SoundDrop {
    /// Lit la valeur du son transportée par le glisser, puis appelle `then` sur le fil principal.
    static func load(_ provider: NSItemProvider, then: @escaping (Int) -> Void) -> Bool {
        _ = provider.loadObject(ofClass: NSString.self) { obj, _ in
            guard let text = obj as? NSString, let v = SoundDrag.value(text as String) else { return }
            DispatchQueue.main.async { then(v) }
        }
        return true
    }
}

/// Forme « effacée » (AnyShape n'existe qu'à partir de macOS 13).
struct ErasedShape: Shape {
    private let make: (CGRect) -> Path
    init<S: Shape>(_ s: S) { make = { s.path(in: $0) } }
    func path(in rect: CGRect) -> Path { make(rect) }
}

/// Éclair blanc d'une zone frappée. Seule cette vue suit les frappes : le reste du dessin n'est pas recalculé.
struct FlashFill<S: Shape>: View {
    @ObservedObject var live: LiveStore
    let zone: Zone
    let shape: S
    var body: some View {
        shape.fill(Color.white.opacity(live.flashZone == zone ? 0.95 : 0)).allowsHitTesting(false)
    }
}

/// Représentation interactive du HPD-15 : clic = sélection, clic sur la zone déjà sélectionnée = écoute.
struct SurfaceView: View {
    @EnvironmentObject var m: AppModel
    @ObservedObject private var palette = Palette.shared
    /// Écran MIDI : la note de chaque zone remplace le nom du son.
    private let notes: Bool
    @AppStorage(Prefs.middleC) private var middleC = 4

    init(notes: Bool = false) { self.notes = notes }

    /// Fond opaque de chaque zone : les traits des zones voisines ne transparaissent plus (A3).
    private let base = Color(white: 0.13)
    /// Zone survolée pendant un glisser-déposer de son.
    @State private var dropZone: Zone?

    private let pads: [Zone] = [.a1, .a5, .a2, .a4, .b1, .b2, .b3, .b4, .b5, .c1, .c2, .c3, .c4, .c5, .a3]

    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width * 0.70, geo.size.height * 0.72)
            let cx = geo.size.width / 2
            let cy = geo.size.height * 0.495   // D Beam en haut et pédale en bas tiennent dans le cadre
            ZStack {
                // Corps de l'appareil
                Circle()
                    .fill(RadialGradient(colors: [Color(white: 0.20), Color(white: 0.07)], center: .center, startRadius: 0, endRadius: d * 0.62))
                    .frame(width: d * 1.10, height: d * 1.10)
                    .shadow(color: .black.opacity(0.7), radius: 12, y: 6)
                    .position(x: cx, y: cy)

                ZStack {
                    ForEach(pads, id: \.self) { z in padView(z, diameter: d) }
                }
                .frame(width: d, height: d)
                .onDrop(of: [UTType.plainText], delegate: PadDropDelegate(diameter: d, hovered: $dropZone) { z, v in drop(v, on: z) })
                .position(x: cx, y: cy)

                // Rubans
                stripView(.ribbonL, label: L("RUBAN G"), width: d * 0.075, height: d * 0.62)
                    .position(x: cx - d * 0.66, y: cy)
                stripView(.ribbonR, label: L("RUBAN D"), width: d * 0.075, height: d * 0.62)
                    .position(x: cx + d * 0.66, y: cy)
                // D Beam
                stripView(.dBeam, label: "D BEAM", width: d * 0.34, height: d * 0.075)
                    .position(x: cx, y: cy - d * 0.64)
                // Pédale et déclencheurs externes
                HStack(spacing: d * 0.04) {
                    stripView(.pedal, label: L("PÉDALE"), width: d * 0.22, height: d * 0.07)
                    stripView(.trig1, label: "TRIG 1", width: d * 0.22, height: d * 0.07)
                    stripView(.trig2, label: "TRIG 2", width: d * 0.22, height: d * 0.07)
                }
                .position(x: cx, y: cy + d * 0.66)
            }
        }
    }

    private func noteText(_ z: Zone) -> String {
        guard let n = m.zoneState(z)?.midiNoteRaw else { return "" }
        return n > 127 ? "OFF" : noteName(n, middleC: middleC)
    }

    private func zoneColor(_ z: Zone) -> Color {
        guard m.zoneState(z) != nil else { return Color.white.opacity(0.06) }
        if notes { return z.seriesColor.opacity(m.selectedZone == z ? 1.0 : 0.62) }
        let cat = m.zoneState(z).flatMap { m.instrument($0.inst)?.category }
        return palette.color(cat).opacity(m.selectedZone == z ? 1.0 : 0.62)
    }

    /// Son déposé sur une zone : il remplace le son, la zone est sélectionnée (et écoutée si l'option est active).
    private func drop(_ value: Int, on z: Zone) {
        m.setInstrument(value, for: z)
        m.selectedZone = z
        m.flash(z)
        if Prefs.bool(Prefs.auditionOnPick) {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 250_000_000)
                m.audition(z)
            }
        }
    }

    /// Clic : sélection, et écoute si l'option est active (sinon : second clic = écoute).
    private func tap(_ z: Zone) {
        if Prefs.bool(Prefs.auditionOnClick) || m.selectedZone == z { m.audition(z) }
        m.selectedZone = z
        m.flash(z)
    }

    @ViewBuilder
    private func padView(_ z: Zone, diameter d: CGFloat) -> some View {
        let g = PadGeometry.shape(z)
        let selected = m.selectedZone == z
        let a = g.labelAngle * .pi / 180
        let lx = d / 2 + CGFloat(cos(a)) * d / 2 * g.labelRadius
        let ly = d / 2 + CGFloat(sin(a)) * d / 2 * g.labelRadius
        let inst = m.zoneState(z).flatMap { m.instrument($0.inst) }
        ZStack {
            g.shape.fill(base)
            g.shape.fill(zoneColor(z))
            FlashFill(live: m.live, zone: z, shape: g.shape)
            g.shape.stroke(Theme.bg, lineWidth: 2.5)
            if selected { g.shape.stroke(Color.white, lineWidth: 3) }
            if dropZone == z { g.shape.stroke(Theme.accent, style: StrokeStyle(lineWidth: 3, dash: [6, 4])) }
            VStack(spacing: 1) {
                HStack(spacing: 2) {
                    Text(z.rawValue).font(.system(size: z.isRingPad ? 10 : 13, weight: .heavy, design: .rounded))
                    if m.lockedZones.contains(z) { Image(systemName: "lock.fill").font(.system(size: z.isRingPad ? 7 : 9)) }
                }
                if notes {
                    Text(noteText(z)).font(.system(size: z.isRingPad ? 10 : 15, weight: .bold, design: .rounded)).lineLimit(1)
                } else if !z.isRingPad, let i = inst {
                    Text(i.name).font(.system(size: 10, weight: .medium)).lineLimit(1)
                }
            }
            .foregroundColor(.white)
            .shadow(color: .black.opacity(0.8), radius: 1.5)
            .frame(width: z.isRingPad ? d * 0.12 : d * 0.30)
            .position(x: lx, y: ly)
            .allowsHitTesting(false)
        }
        .contentShape(g.shape)
        .onTapGesture { tap(z) }
        .help(inst.map { "\(z.rawValue) · \($0.code) \($0.name)" } ?? z.rawValue)
    }

    private func stripView(_ z: Zone, label: String, width: CGFloat, height: CGFloat) -> some View {
        let selected = m.selectedZone == z
        let inst = m.zoneState(z).flatMap { m.instrument($0.inst) }
        let vertical = height > width
        return ZStack {
            RoundedRectangle(cornerRadius: min(width, height) / 2).fill(base)
            RoundedRectangle(cornerRadius: min(width, height) / 2).fill(zoneColor(z))
            FlashFill(live: m.live, zone: z, shape: RoundedRectangle(cornerRadius: min(width, height) / 2))
            RoundedRectangle(cornerRadius: min(width, height) / 2)
                .stroke(selected ? Color.white : Color.white.opacity(0.12), lineWidth: selected ? 3 : 1)
            if dropZone == z {
                RoundedRectangle(cornerRadius: min(width, height) / 2)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 3, dash: [6, 4]))
            }
            Text(label + (notes ? "  " + noteText(z) : "") + (m.lockedZones.contains(z) ? " 🔒" : ""))
                .font(.system(size: 9, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.8), radius: 1.5)
                .fixedSize()
                .rotationEffect(.degrees(vertical ? -90 : 0))
                .allowsHitTesting(false)
        }
        .frame(width: width, height: height)
        .contentShape(RoundedRectangle(cornerRadius: min(width, height) / 2))
        .onTapGesture { tap(z) }
        .onDrop(of: [UTType.plainText], isTargeted: Binding(get: { dropZone == z },
                                                           set: { on in if on { dropZone = z } else if dropZone == z { dropZone = nil } })) { providers in
            guard let p = providers.first else { return false }
            return SoundDrop.load(p) { v in drop(v, on: z) }
        }
        .help(inst.map { "\(label) · \($0.code) \($0.name)" } ?? label)
    }
}

extension Zone {
    /// Pads de l'anneau supérieur (petits secteurs).
    var isRingPad: Bool { rawValue.hasPrefix("B") || rawValue.hasPrefix("C") }
}
