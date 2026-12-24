public import Hash

extension Hash.Trie {

    public struct Iterator {

        @usableFromInline
        var path: [Cursor]

        @usableFromInline
        var colliding: IndexingIterator<[Entry]>

        @inlinable
        init(_ root: Branch) {
            path = [Cursor(slots: root.slots)]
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
            let top = path.endIndex - 1
            guard path[top].index < path[top].slots.count else {
                if path[top].descends {
                    path.removeLast()
                } else {
                    path[top].descends = true
                    path[top].index = 0
                }
                continue
            }
            let slot = path[top].slots[path[top].index]
            path[top].index += 1
            switch slot {
            case .entry(let entry):
                if !path[top].descends { return (entry.key.value, entry.value) }

            case .collision(let collision):
                guard path[top].descends else { continue }
                colliding = collision.entries.makeIterator()
                return next()

            case .branch(let branch):
                if path[top].descends { path.append(Cursor(slots: branch.slots)) }
            }
        }
        return nil
    }
}
