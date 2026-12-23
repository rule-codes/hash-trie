import Hash_Trie

struct Nodes {
    let fresh: Int
    let depth: Int
}

extension Nodes {
    init(of new: Hash.Trie<Key, Int>, notIn old: Hash.Trie<Key, Int>) {
        self.init(of: .branch(new.root), notIn: .branch(old.root))
    }

    private init(of new: Hash.Trie<Key, Int>.Slot, notIn old: Hash.Trie<Key, Int>.Slot?) {
        switch new {
        case .entry:
            self.init(fresh: 0, depth: 0)

        case .collision(let collision):
            var isShared = false
            if case .collision(let previous) = old {
                isShared = collision.entries.isTriviallyIdentical(to: previous.entries)
            }
            self.init(fresh: isShared ? 0 : 1, depth: 1)

        case .branch(let branch):
            var previous = Hash.Trie<Key, Int>.Branch()
            if case .branch(let branch) = old { previous = branch }
            var occupied = branch.occupied
            var fresh = branch.slots.isTriviallyIdentical(to: previous.slots) ? 0 : 1
            var depth = 0
            while let bit = occupied.pop() {
                guard let slot = branch[bit] else { continue }
                let below = Self(of: slot, notIn: previous[bit])
                fresh += below.fresh
                depth = max(depth, below.depth)
            }
            self.init(fresh: fresh, depth: depth + 1)
        }
    }
}
