import Cardinal
import Hash_Trie
import Tagged

struct Pair {
    var trie = Hash.Trie<Key, Int>()
    var model: [Key: Int] = [:]
}

extension Pair {
    init(_ hashing: Hashing, steps: Int, _ generator: inout some RandomNumberGenerator) {
        for _ in 0..<steps { _ = step(hashing, &generator) }
    }

    var holds: Bool {
        trie.count == Tagged(Cardinal(UInt(model.count)))
            && trie.isEmpty == model.isEmpty
            && Dictionary(trie.map { ($0.key, $0.value) }) { _, _ in -1 } == model
            && model.allSatisfy { trie[$0.key] == $0.value }
    }

    mutating func step(_ hashing: Hashing, _ generator: inout some RandomNumberGenerator) -> Bool {
        let key = hashing.key(Int.random(in: 0..<96, using: &generator))
        guard Int.random(in: 0..<5, using: &generator) < 3 else {
            return trie.remove(key: key) == model.removeValue(forKey: key)
        }
        let value = Int.random(in: 0..<4, using: &generator)
        return trie.insert(key: key, value: value) == model.updateValue(value, forKey: key)
    }
}
