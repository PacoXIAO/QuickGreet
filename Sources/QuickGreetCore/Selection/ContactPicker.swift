import Foundation

public struct SeededRandomNumberGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        self.state = seed == 0 ? 0xdeadbeef : seed
    }

    public mutating func next() -> UInt64 {
        state = 2862933555777941757 &* state &+ 3037000493
        return state
    }
}

public struct ContactPicker: Sendable {
    private var random: SeededRandomNumberGenerator
    private let recentCopyCooldown: TimeInterval

    public init(
        random: SeededRandomNumberGenerator = SeededRandomNumberGenerator(seed: UInt64(Date().timeIntervalSince1970)),
        recentCopyCooldown: TimeInterval = 60 * 60 * 24 * 3
    ) {
        self.random = random
        self.recentCopyCooldown = recentCopyCooldown
    }

    public func pickContacts(
        from contacts: [Contact],
        logs: [InteractionLog],
        now: Date,
        countRange: ClosedRange<Int> = 2...5
    ) -> [Contact] {
        var mutableRandom = random
        let enabled = contacts.filter(\.isEnabled)
        guard !enabled.isEmpty else { return [] }

        let targetCount = min(
            enabled.count,
            Int.random(in: countRange, using: &mutableRandom)
        )

        let copiedThisMonth = Set(logs.filter { log in
            log.action.countsAsOutreach && Calendar.current.isDate(log.timestamp, equalTo: now, toGranularity: .month)
        }.map(\.contactID))

        let recentCopied = Set(logs.filter { log in
            log.action.countsAsOutreach && now.timeIntervalSince(log.timestamp) < recentCopyCooldown
        }.map(\.contactID))

        var selected: [Contact] = []
        var remaining = enabled

        let coveragePool = remaining.filter { !copiedThisMonth.contains($0.id) }
        for contact in weightedSample(
            from: coveragePool,
            count: min(targetCount, coveragePool.count),
            recentCopied: recentCopied,
            random: &mutableRandom
        ) {
            selected.append(contact)
            remaining.removeAll { $0.id == contact.id }
        }

        if selected.count < targetCount {
            let more = weightedSample(
                from: remaining,
                count: targetCount - selected.count,
                recentCopied: recentCopied,
                random: &mutableRandom
            )
            selected.append(contentsOf: more)
        }

        return selected
    }

    private func weightedSample(
        from contacts: [Contact],
        count: Int,
        recentCopied: Set<UUID>,
        random: inout SeededRandomNumberGenerator
    ) -> [Contact] {
        var pool = contacts
        var result: [Contact] = []

        while !pool.isEmpty && result.count < count {
            let weighted = pool.map { contact in
                let cooldownPenalty = recentCopied.contains(contact.id) ? 0 : contact.weight
                return (contact, max(cooldownPenalty, pool.count == 1 ? 1 : 0))
            }
            let total = weighted.reduce(0) { $0 + $1.1 }
            guard total > 0 else { break }

            var ticket = Int.random(in: 0..<total, using: &random)
            var picked = weighted[0].0
            for item in weighted {
                ticket -= item.1
                if ticket < 0 {
                    picked = item.0
                    break
                }
            }

            result.append(picked)
            pool.removeAll { $0.id == picked.id }
        }

        return result
    }
}
