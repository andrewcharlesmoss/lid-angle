// A queued tick belongs to one active generation; stop and sleep revoke it.
struct SensorPollingLifecycle {
    private(set) var generation = 0
    private(set) var isRunning = false
    private(set) var isSleeping = false

    mutating func start() -> Bool {
        guard !isRunning else { return false }
        isRunning = true
        isSleeping = false
        generation += 1
        return true
    }

    mutating func stop() {
        isRunning = false
        isSleeping = false
        generation += 1
    }

    mutating func sleep() -> Bool {
        guard isRunning, !isSleeping else { return false }
        isSleeping = true
        generation += 1
        return true
    }

    mutating func wake() -> Bool {
        guard isRunning, isSleeping else { return false }
        isSleeping = false
        generation += 1
        return true
    }

    func accepts(_ generation: Int) -> Bool {
        isRunning && !isSleeping && self.generation == generation
    }
}
