extension Hash.Trie {

    public struct Node: Equatable, Sendable {

        public let depth: Int

        public let elements: Int

        public let children: Int

        public let isCollision: Bool

        @inlinable
        package init(depth: Int, elements: Int, children: Int, isCollision: Bool) {
            self.depth = depth
            self.elements = elements
            self.children = children
            self.isCollision = isCollision
        }
    }

    @inlinable
    public func visit(nodes body: (Node) -> Void) {
        guard root.count > 0 else { return }
        if root.slots.count == 1, case .collision(let collision) = root.slots[0] {
            return body(
                Node(depth: 0, elements: collision.entries.count, children: 0, isCollision: true)
            )
        }
        root.visit(depth: 0, body)
    }
}

extension Hash.Trie.Node: Swift.Hashable where Key: Swift.Hashable, Value: Swift.Hashable {}
