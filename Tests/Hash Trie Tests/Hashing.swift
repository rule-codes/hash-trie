enum Hashing: CaseIterable {
    case spread
    case constant
    case prefix
    case grouped
    case suffix
}

extension Hashing {
    func key(_ id: Int, comparisons: Comparisons? = nil) -> Key {
        Key(id: id, hashValue: hash(id), comparisons: comparisons)
    }

    private func hash(_ id: Int) -> Int {
        let mixed = Int(truncatingIfNeeded: UInt64(id + 1) &* 0x9E37_79B9_7F4A_7C15)
        return switch self {
        case .spread: mixed
        case .constant: -1
        case .prefix: id << 20 | 0b10101_00011
        case .grouped: Hashing.spread.hash(id / 3)
        case .suffix: id % 7 << (Int.bitWidth - 3)
        }
    }
}
