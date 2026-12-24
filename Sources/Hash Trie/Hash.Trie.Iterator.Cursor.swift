public import Hash

extension Hash.Trie.Iterator {

    @usableFromInline
    struct Cursor {

        @usableFromInline
        let slots: [Hash.Trie<Key, Value>.Slot]

        @usableFromInline
        var index: Int

        @usableFromInline
        var descends: Bool

        @inlinable
        init(slots: [Hash.Trie<Key, Value>.Slot]) {
            self.slots = slots
            index = 0
            descends = false
        }
    }
}

extension Hash.Trie.Iterator.Cursor: Sendable where Key: Sendable, Value: Sendable {}
