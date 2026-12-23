public import Hash

extension Hash.Trie {

    @usableFromInline
    package struct Entry {

        @usableFromInline
        package let key: Hash.Once<Key>

        @usableFromInline
        package let value: Value

        @inlinable
        package init(key: Hash.Once<Key>, value: Value) {
            self.key = key
            self.value = value
        }
    }
}

extension Hash.Trie.Entry: Sendable where Key: Sendable, Value: Sendable {}

extension Hash.Trie.Entry: Equatable where Value: Equatable {}
