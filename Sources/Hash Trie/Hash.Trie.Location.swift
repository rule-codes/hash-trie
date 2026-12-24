public import Index
public import Ordinal
public import Tagged

extension Hash.Trie {

    public struct Location: Equatable, Sendable {

        public let descents: [Int]

        public let offset: Int

        public let isEnd: Bool

        @inlinable
        package init(descents: [Int], offset: Int, isEnd: Bool) {
            self.descents = descents
            self.offset = offset
            self.isEnd = isEnd
        }
    }

    @inlinable
    public func location(of position: Index<Key>) -> Location {
        var remaining = Int(bitPattern: position)
        precondition(remaining >= 0 && remaining <= root.count, "position out of bounds")
        guard remaining < root.count else {
            return Location(descents: [], offset: root.slots.count { !$0.isEntry }, isEnd: true)
        }
        if root.slots.count == 1, case .collision = root.slots[0] {
            return Location(descents: [], offset: remaining, isEnd: false)
        }
        var descents: [Int] = []
        var branch = root
        descending: while true {
            let own = branch.slots.count(where: \.isEntry)
            if remaining < own { break }
            remaining -= own
            var child = 0
            for slot in branch.slots where !slot.isEntry {
                guard remaining >= slot.count else {
                    descents.append(child)
                    guard case .branch(let below) = slot else { break descending }
                    branch = below
                    continue descending
                }
                remaining -= slot.count
                child += 1
            }
            preconditionFailure("position out of bounds")
        }
        return Location(descents: descents, offset: remaining, isEnd: false)
    }
}
