public import Cardinal
public import Hash
public import Tagged

extension Hash {

    public struct Trie<Key: Swift::Hashable, Value> {

        @usableFromInline
        package var root: Branch

        @inlinable
        public init() {
            root = Branch()
        }

        @inlinable
        package init(root: Branch) {
            self.root = root
        }
    }
}

extension Hash.Trie: Sendable where Key: Sendable, Value: Sendable {}

extension Hash.Trie {

    @inlinable
    public var count: Tagged<Key, Cardinal> { Tagged(Cardinal(UInt(root.count))) }

    @inlinable
    public var isEmpty: Bool { root.count == 0 }

    @inlinable
    public func contains(key: Key) -> Bool {
        root.entry(for: Hash.Once(key), at: 0) != nil
    }

    @inlinable
    public subscript(key: Key) -> Value? {
        root.entry(for: Hash.Once(key), at: 0)?.value
    }

    @inlinable
    public func entry(key: Key) -> (key: Key, value: Value)? {
        root.entry(for: Hash.Once(key), at: 0).map { ($0.key.value, $0.value) }
    }
}

extension Hash.Trie {

    @inlinable
    @discardableResult
    public mutating func insert(key: Key, value: Value) -> Value? {
        root.insert(Entry(key: Hash.Once(key), value: value), at: 0)
    }

    @inlinable
    @discardableResult
    public mutating func remove(key: Key) -> Value? {
        let key = Hash.Once(key)
        guard let entry = root.entry(for: key, at: 0) else { return nil }
        root.remove(key, at: 0)
        return entry.value
    }

    @inlinable
    public mutating func modify<R>(key: Key, _ body: (inout Value) -> R) -> R? {
        let key = Hash.Once(key)
        guard root.entry(for: key, at: 0) != nil else { return nil }
        return root.modify(key, at: 0, body)
    }
}

extension Hash.Trie: Equatable where Value: Equatable {

    @inlinable
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.root == rhs.root
    }
}

extension Hash.Trie: Hashable where Value: Swift::Hashable {

    @inlinable
    public func hash(into hasher: inout Hasher) {
        var combined = 0
        for (key, value) in self {
            var element = Hasher()
            element.combine(key)
            element.combine(value)
            combined ^= element.finalize()
        }
        hasher.combine(root.count)
        hasher.combine(combined)
    }
}

extension Hash.Trie: Swift::Sequence {

    @inlinable
    public var underestimatedCount: Int { root.count }

    @inlinable
    public func makeIterator() -> Iterator {
        Iterator(root)
    }
}
