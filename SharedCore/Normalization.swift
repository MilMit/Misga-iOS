import Foundation

enum Persian {
    static func text(_ input: String, compact: Bool = false, compatibility: Bool = false) -> String {
        let original = compatibility ? input : input.precomposedStringWithCompatibilityMapping
        var out = String.UnicodeScalarView()
        var space = false
        for scalar in original.unicodeScalars {
            let value = scalar.value
            switch value {
            case 0x64A, 0x649: out.append("ی")
            case 0x643: out.append("ک")
            case 0x6C0: out.append("ہ")
            case 0x640, 0x64B...0x65F, 0x670, 0x6D6...0x6ED: continue
            case 0x660...0x669 where !compatibility: out.append(UnicodeScalar(value - 0x660 + 48)!)
            case 0x6F0...0x6F9 where !compatibility: out.append(UnicodeScalar(value - 0x6F0 + 48)!)
            case 0x200B, 0x200D...0x200F, 0x2060, 0xFEFF:
                if compatibility { out.append(scalar) } else { continue }
            default:
                if value == 0x200C || (!compatibility && CharacterSet.whitespacesAndNewlines.contains(scalar)) {
                    if !compact && (!space || compatibility) { out.append(" ") }
                    space = true
                    continue
                }
                out.append(scalar)
            }
            space = false
        }
        return String(out).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func sender(_ address: String) -> String {
        let value = text(address).lowercased()
        let separators = CharacterSet(charactersIn: " -()")
        let clean = value.unicodeScalars.filter { !separators.contains($0) }.map(String.init).joined()
        let digits = clean.hasPrefix("+") ? String(clean.dropFirst()) : clean
        guard !digits.isEmpty, digits.allSatisfy({ ("0"..."9").contains($0) }) else { return value }
        var national = clean
        for prefix in ["0098", "+98", "98", "0"] where national.hasPrefix(prefix) {
            national = String(national.dropFirst(prefix.count))
            break
        }
        if national.count == 10 && national.first == "9" { return "+98" + national }
        return clean
    }
}
