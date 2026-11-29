import AppKit

final class LidAngleViewController: NSViewController {
    private let reader = LidAngleReader()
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
    private var timer: Timer?
    private var angleStabiliser = AngleStabiliser()
    private var lastSensorAngle: Int? { angleStabiliser.value }
    private var lastCreakAngle: Int?
    private var lastCreakTime: TimeInterval = 0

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
        update()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.update()
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        reader.close()
        removeStatusItem()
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

    private func update() {
        displayReading(reader.readAngle())
    }

    func displayReading(_ reading: Result<Int, LidAngleReadError>) {
        switch reading {
        case .success(let angle):
            if angle == 1 {
                angleStabiliser.reset()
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
            angleStabiliser.reset()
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
