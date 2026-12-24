/// Results that are worth keeping while they're in use, and for a while after in case they're wanted again.
struct RecentResults<Key: Hashable, Value> {
    /// How many are kept of those that aren't in use.
    private let limit: Int
    private var results: [Key: (value: Value, lastUse: Int)] = [:]
    /// Counts the calls of `forgetUnused`, to tell when something was last asked for.
    private var now = 0

    init(limit: Int) { self.limit = limit }

    mutating func value(for key: Key, orElse make: () -> Value) -> Value {
        if let index = results.index(forKey: key) {
            results.values[index].lastUse = now
            return results.values[index].value
        }
        let value = make()
        results[key] = (value, now)
        return value
    }

    /// Keeps everything that has been asked for since this was last called, however much it is. Of the rest, it keeps what was
    /// asked for last.
    mutating func forgetUnused() {
        let unused = results.map { (key: $0.key, lastUse: $0.value.lastUse) }.filter { $0.lastUse < now }
        for (key, _) in unused.sorted(by: { $0.lastUse > $1.lastUse }).dropFirst(limit) { results[key] = nil }
        now += 1
    }
}
