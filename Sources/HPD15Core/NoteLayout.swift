import Foundation

/// Modes et gammes de l'écran « MIDI » (intervalles en demi-tons depuis la tonique).
/// Mêmes gammes que TVRiffSeq (`Source/engine/Scales.h`), où majeur = ionien et mineur naturel = éolien.
public enum ScaleMode: String, CaseIterable, Codable, Identifiable {
    case major, dorian, phrygian, lydian, mixolydian, minor, locrian
    case harmonicMinor, melodicMinor, harmonicMajor, phrygianDominant, lydianDominant, superLocrian, bebopDominant
    case majorPentatonic, minorPentatonic, blues, majorBlues
    case arabian, doubleHarmonic, hungarianMinor, hirajoshi, inSen, enigmatic
    case diminished, diminishedHW, wholeTone, chromatic

    public var id: String { rawValue }

    /// Groupes du menu : modes, dérivées, pentatoniques et blues, couleurs du monde, symétriques.
    public static let groups: [[ScaleMode]] = [
        [.major, .dorian, .phrygian, .lydian, .mixolydian, .minor, .locrian],
        [.harmonicMinor, .melodicMinor, .harmonicMajor, .phrygianDominant, .lydianDominant, .superLocrian, .bebopDominant],
        [.majorPentatonic, .minorPentatonic, .blues, .majorBlues],
        [.arabian, .doubleHarmonic, .hungarianMinor, .hirajoshi, .inSen, .enigmatic],
        [.diminished, .diminishedHW, .wholeTone, .chromatic],
    ]

    public var intervals: [Int] {
        switch self {
        case .major: return [0, 2, 4, 5, 7, 9, 11]
        case .dorian: return [0, 2, 3, 5, 7, 9, 10]
        case .phrygian: return [0, 1, 3, 5, 7, 8, 10]
        case .lydian: return [0, 2, 4, 6, 7, 9, 11]
        case .mixolydian: return [0, 2, 4, 5, 7, 9, 10]
        case .minor: return [0, 2, 3, 5, 7, 8, 10]
        case .locrian: return [0, 1, 3, 5, 6, 8, 10]
        case .harmonicMinor: return [0, 2, 3, 5, 7, 8, 11]
        case .melodicMinor: return [0, 2, 3, 5, 7, 9, 11]
        case .harmonicMajor: return [0, 2, 4, 5, 7, 8, 11]
        case .phrygianDominant: return [0, 1, 4, 5, 7, 8, 10]
        case .lydianDominant: return [0, 2, 4, 6, 7, 9, 10]
        case .superLocrian: return [0, 1, 3, 4, 6, 8, 10]
        case .bebopDominant: return [0, 2, 4, 5, 7, 9, 10, 11]
        case .majorPentatonic: return [0, 2, 4, 7, 9]
        case .minorPentatonic: return [0, 3, 5, 7, 10]
        case .blues: return [0, 3, 5, 6, 7, 10]
        case .majorBlues: return [0, 2, 3, 4, 7, 9]
        case .arabian: return [0, 3, 4, 7, 8, 11]
        case .doubleHarmonic: return [0, 1, 4, 5, 7, 8, 11]
        case .hungarianMinor: return [0, 2, 3, 6, 7, 8, 11]
        case .hirajoshi: return [0, 2, 3, 7, 8]
        case .inSen: return [0, 1, 5, 7, 10]
        case .enigmatic: return [0, 1, 4, 6, 8, 10, 11]
        case .diminished: return [0, 2, 3, 5, 6, 8, 9, 11]
        case .diminishedHW: return [0, 1, 3, 4, 6, 7, 9, 10]
        case .wholeTone: return [0, 2, 4, 6, 8, 10]
        case .chromatic: return [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]
        }
    }

    /// Nom français (clé de traduction de l'interface).
    public var label: String {
        switch self {
        case .major: return "Majeur (ionien)"
        case .dorian: return "Dorien"
        case .phrygian: return "Phrygien"
        case .lydian: return "Lydien"
        case .mixolydian: return "Mixolydien"
        case .minor: return "Mineur naturel (éolien)"
        case .locrian: return "Locrien"
        case .harmonicMinor: return "Mineur harmonique"
        case .melodicMinor: return "Mineur mélodique"
        case .harmonicMajor: return "Majeur harmonique"
        case .phrygianDominant: return "Phrygien dominant (hijaz)"
        case .lydianDominant: return "Lydien dominant"
        case .superLocrian: return "Super-locrien"
        case .bebopDominant: return "Bebop dominant"
        case .majorPentatonic: return "Pentatonique majeure"
        case .minorPentatonic: return "Pentatonique mineure"
        case .blues: return "Blues"
        case .majorBlues: return "Blues majeur"
        case .arabian: return "Arabe"
        case .doubleHarmonic: return "Double harmonique"
        case .hungarianMinor: return "Mineur hongrois"
        case .hirajoshi: return "Hirajoshi"
        case .inSen: return "In Sen"
        case .enigmatic: return "Énigmatique"
        case .diminished: return "Diminuée (ton, demi-ton)"
        case .diminishedHW: return "Diminuée (demi-ton, ton)"
        case .wholeTone: return "Par tons"
        case .chromatic: return "Chromatique"
        }
    }
}

/// Affectation automatique d'une gamme aux zones d'un set.
public enum NoteLayout {
    /// Ordre de montée de la gamme : A1…A5, B1…B5, C1…C5.
    public static let pads: [Zone] = Zone.allCases.filter { $0.isPad }
    /// Rubans et D Beam, servis après les pads.
    public static let beams: [Zone] = [.ribbonL, .ribbonR, .dBeam]

    /// Notes de la gamme sur les 15 pads à partir de `root` (note MIDI de la tonique sur A1),
    /// puis, si demandé, sur les deux rubans et le D Beam.
    ///
    /// Un ruban ou le D Beam émet sa note et « sa note − 3 » : on cherche, au-dessus des pads, une paire libre dont
    /// les deux notes sont dans la gamme ; à défaut (pentatonique majeure en bout de clavier, par tons…),
    /// une paire libre dont seule la note principale y est.
    /// `reserved` : notes des zones qui ne changent pas ; rubans et D Beam les évitent.
    /// Nil si la gamme sort de l'étendue MIDI (0-127).
    public static func assign(mode: ScaleMode, root: Int, includeBeams: Bool, reserved: Set<Int> = []) -> [Zone: Int]? {
        guard root >= 0 else { return nil }
        let steps = mode.intervals
        var out: [Zone: Int] = [:]
        for (i, z) in pads.enumerated() {
            let n = root + 12 * (i / steps.count) + steps[i % steps.count]
            guard n <= 127 else { return nil }
            out[z] = n
        }
        guard includeBeams else { return out }

        var used = Set(out.values).union(reserved)
        let top = out.values.max() ?? root
        func inScale(_ n: Int) -> Bool { steps.contains((((n - root) % 12) + 12) % 12) }
        let above = top < 127 ? Array((top + 1)...127) : []
        for z in beams {
            let free = above.filter { inScale($0) && !used.contains($0) }
            let pairs = free.filter { !used.contains($0 - 3) }
            guard let n = pairs.first(where: { inScale($0 - 3) }) ?? pairs.first else { return nil }
            out[z] = n
            used.formUnion([n, n - 3])
        }
        return out
    }
}

/// Nom d'une note avec l'octave choisie pour le do central : `middleC` = 4 (60 = C4) ou 3 (60 = C3).
public func noteName(_ n: Int, middleC: Int) -> String {
    let names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
    return "\(names[((n % 12) + 12) % 12])\(n / 12 - 5 + middleC)"
}
