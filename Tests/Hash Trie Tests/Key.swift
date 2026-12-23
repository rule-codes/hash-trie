struct Key {
    let id: Int
    let hashValue: Int
    let comparisons: Comparisons?
}

extension Key: Hashable {
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.comparisons?.count += 1
        return lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(hashValue)
    }
}
