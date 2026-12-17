import AppKit

final class LidAngleViewController: NSViewController {
    private let reader: LidAngleReader
    private let content = LidAngleView(frame: .zero)
    private var readout = LidAngleReadout.searching {
        didSet {
            content.angleLabel.stringValue = readout.angleText
            content.statusLabel.stringValue = readout.statusText
            updateMenuBarItem()
        }
    }
    private(set) var statusItem: NSStatusItem?
    private var creakSound: NSSound?
    private let pollingResources = SensorPollingResources(notifications: NSWorkspace.shared.notificationCenter)
    private var polling = SensorPollingLifecycle()
    private var observationGeneration = 0
    private var angleStabiliser = AngleStabiliser()
    var lastSensorAngle: Int? { angleStabiliser.value }
    private(set) var lastCreakAngle: Int?
    private var lastCreakTime: TimeInterval = 0

    init(reader: LidAngleReader = LidAngleReader()) {
        self.reader = reader
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("Lid Angle uses a programmatic interface.")
    }

    override func loadView() {
        view = content
        for button in [content.fullyOpenButton, content.closedButton] {
            button.target = self
            button.action = #selector(displayModeChanged)
        }
        content.menuBarCheckbox.target = self
        content.menuBarCheckbox.action = #selector(menuBarDisplayChanged)
        content.creakCheckbox.target = self
        content.creakCheckbox.action = #selector(creakSoundChanged)
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        content.updateResponsiveLayout()
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        start()
    }

    func start() {
        guard polling.start() else { return }
        reader.resetRecovery()
        observationGeneration += 1
        let observation = observationGeneration
        let notifications = pollingResources.notifications
        pollingResources.observers = [
            notifications.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.observationGeneration == observation else { return }
                    self.sleep()
                }
            },
            notifications.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.observationGeneration == observation else { return }
                    self.wake()
                }
            }
        ]
        schedulePolling()
    }

    private func schedulePolling() {
        pollingResources.timer?.invalidate()
        let generation = polling.generation
        update(generation: generation)
        pollingResources.timer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.update(generation: generation)
            }
        }
    }

    func stop() {
        polling.stop()
        observationGeneration += 1
        pollingResources.cancel()
        reader.close()
        resetReading()
        removeStatusItem()
    }

    func sleep() {
        guard polling.sleep() else { return }
        pollingResources.timer?.invalidate()
        pollingResources.timer = nil
        reader.close()
        resetReading()
        readout = .unavailable("Waiting for the Mac to wake.")
    }

    func wake() {
        guard polling.wake() else { return }
        reader.resetRecovery()
        schedulePolling()
    }

    private func resetReading() {
        angleStabiliser.reset()
        lastCreakAngle = nil
        lastCreakTime = 0
        creakSound?.stop()
    }

    var isMenuBarDisplayEnabled: Bool {
        content.menuBarCheckbox.state == .on
    }

    func setMenuBarDisplayEnabled(_ enabled: Bool) {
        content.menuBarCheckbox.state = enabled ? .on : .off
        menuBarDisplayChanged()
    }

    @objc private func displayModeChanged(_ sender: NSButton) {
        content.displayMode = AngleDisplayMode(rawValue: sender.tag) ?? .fromFlat
        updateDisplayedAngle()
    }

    @objc private func menuBarDisplayChanged() {
        if isMenuBarDisplayEnabled {
            updateMenuBarItem()
        } else {
            removeStatusItem()
        }
    }

    @objc private func creakSoundChanged() {
        lastCreakAngle = lastSensorAngle
        if content.creakCheckbox.state == .on {
            loadCreakSoundIfNeeded()
        } else {
            creakSound?.stop()
        }
    }

    func update(generation: Int) {
        guard polling.accepts(generation) else { return }
        displayReading(reader.readAngle())
    }

    func displayReading(_ reading: Result<Int, LidAngleReadError>) {
        switch reading {
        case .success(let angle):
            if angle == 1 {
                resetReading()
                content.visualiser.angle = 0
                readout = .docked
                return
            }

            let clamped = max(0, min(angle, 180))
            let stabilised = angleStabiliser.update(with: clamped)
            playCreakIfNeeded(for: stabilised)
            content.visualiser.angle = CGFloat(stabilised)
            updateDisplayedAngle()

        case .failure(let error):
            resetReading()
            content.visualiser.angle = 105
            readout = .unavailable(error.userMessage)
        }
    }

    private func updateDisplayedAngle() {
        guard let sensorAngle = lastSensorAngle else {
            return
        }

        readout = content.displayMode.readout(for: sensorAngle)
    }

    private func loadCreakSoundIfNeeded() {
        guard creakSound == nil else {
            return
        }

        guard let url = Bundle.main.url(forResource: "DoorCreak", withExtension: "wav") else {
            content.statusLabel.stringValue = "Sound file is missing from the app bundle."
            return
        }

        creakSound = NSSound(contentsOf: url, byReference: false)
        creakSound?.volume = 0.55
    }

    private func playCreakIfNeeded(for sensorAngle: Int) {
        guard content.creakCheckbox.state == .on else {
            lastCreakAngle = sensorAngle
            return
        }

        loadCreakSoundIfNeeded()

        guard let previousAngle = lastCreakAngle else {
            lastCreakAngle = sensorAngle
            return
        }

        let delta = abs(sensorAngle - previousAngle)
        let now = Date.timeIntervalSinceReferenceDate
        guard delta >= 2, now - lastCreakTime > 0.45 else {
            return
        }

        creakSound?.stop()
        creakSound?.currentTime = 0
        creakSound?.play()
        lastCreakAngle = sensorAngle
        lastCreakTime = now
    }

    private func createStatusItemIfNeeded() {
        guard statusItem == nil else {
            return
        }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Show Lid Angle", action: #selector(showWindowFromMenuBar), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Lid Angle", action: #selector(quitFromMenuBar), keyEquivalent: "q"))
        menu.items.forEach { $0.target = self }
        item.menu = menu

        statusItem = item
    }

    private func removeStatusItem() {
        guard let statusItem else {
            return
        }

        NSStatusBar.system.removeStatusItem(statusItem)
        self.statusItem = nil
    }

    private func updateMenuBarItem() {
        guard isMenuBarDisplayEnabled else {
            return
        }

        createStatusItemIfNeeded()
        statusItem?.button?.title = readout.menuTitle
        statusItem?.button?.toolTip = readout.menuTooltip
    }

    @objc private func showWindowFromMenuBar() {
        guard let window = view.window else {
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func quitFromMenuBar() {
        NSApp.terminate(nil)
    }
}

private final class SensorPollingResources {
    let notifications: NotificationCenter
    var timer: Timer?
    var observers: [NSObjectProtocol] = []

    init(notifications: NotificationCenter) { self.notifications = notifications }

    func cancel() {
        timer?.invalidate()
        timer = nil
        for observer in observers { notifications.removeObserver(observer) }
        observers.removeAll()
    }

    deinit { cancel() }
}
