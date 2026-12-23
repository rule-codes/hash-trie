public import Hash

extension Hash.Trie {

    public struct Iterator {

        @usableFromInline
        var path: [IndexingIterator<[Slot]>]

        @usableFromInline
        var colliding: IndexingIterator<[Entry]>

        @inlinable
        init(_ root: Branch) {
            path = [root.slots.makeIterator()]
            colliding = [].makeIterator()
        }
    }
}

extension Hash.Trie.Iterator: Sendable where Key: Sendable, Value: Sendable {}

extension Hash.Trie.Iterator: IteratorProtocol {

    @inlinable
    public mutating func next() -> (key: Key, value: Value)? {
        if let entry = colliding.next() { return (entry.key.value, entry.value) }
        while !path.isEmpty {
            switch path[path.endIndex - 1].next() {
            case .entry(let entry):
                return (entry.key.value, entry.value)

            case .collision(let collision):
                colliding = collision.entries.makeIterator()
                return next()

            case .branch(let branch):
                path.append(branch.slots.makeIterator())

            case nil:
                path.removeLast()
            }
        }
        return nil
    }
}
