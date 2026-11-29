struct AngleStabiliser {
    private let consistentReadingCount: Int
    private let immediateChangeThreshold: Int
    private(set) var value: Int?
    private var candidate: Int?
    private var candidateCount = 0

    init(consistentReadingCount: Int = 3, immediateChangeThreshold: Int = 2) {
        precondition(consistentReadingCount > 0)
        precondition(immediateChangeThreshold > 0)
        self.consistentReadingCount = consistentReadingCount
        self.immediateChangeThreshold = immediateChangeThreshold
    }

    mutating func update(with reading: Int) -> Int {
        guard let value else {
            self.value = reading
            clearCandidate()
            return reading
        }

        guard reading != value else {
            clearCandidate()
            return value
        }

        if abs(reading - value) >= immediateChangeThreshold {
            self.value = reading
            clearCandidate()
            return reading
        }

        if candidate == reading {
            candidateCount += 1
        } else {
            candidate = reading
            candidateCount = 1
        }

        if candidateCount >= consistentReadingCount {
            self.value = reading
            clearCandidate()
        }

        return self.value ?? reading
    }

    mutating func reset() {
        value = nil
        clearCandidate()
    }

    private mutating func clearCandidate() {
        candidate = nil
        candidateCount = 0
    }
}
