import AppKit

enum AngleDisplayMode: Int {
    case fromFlat = 0
    case hinge = 1
}

final class LidAngleView: NSView {
    private let titleLabel = NSTextField(labelWithString: "MacBook Lid Angle")
    private let referenceLabel = NSTextField(labelWithString: "0° Reference")
    private let controlRow = NSStackView()
    private let optionsRow = NSStackView()
    private let modeSelector = NSStackView()
    let fullyOpenButton = NSButton(title: "Fully Open", target: nil, action: nil)
    let closedButton = NSButton(title: "Closed", target: nil, action: nil)
    let menuBarCheckbox = NSButton(checkboxWithTitle: "Menu Bar", target: nil, action: nil)
    let creakCheckbox = NSButton(checkboxWithTitle: "Sound", target: nil, action: nil)
    let angleLabel = NSTextField(labelWithString: "--")
    let statusLabel = NSTextField(labelWithString: "Looking for the lid angle sensor...")
    let visualiser = LidVisualiserView()

    private var titleTopConstraint: NSLayoutConstraint!
    private var visualiserTopConstraint: NSLayoutConstraint!
    private var visualiserWidthConstraint: NSLayoutConstraint!
    private var visualiserHeightConstraint: NSLayoutConstraint!
    private var angleTopConstraint: NSLayoutConstraint!
    private var statusTopConstraint: NSLayoutConstraint!
    private var modeTopConstraint: NSLayoutConstraint!

    var displayMode: AngleDisplayMode = .fromFlat {
        didSet { updateModeButtonAppearance() }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)

        configureControls()
        installLayout()
    }

    required init?(coder: NSCoder) {
        fatalError("Lid Angle uses a programmatic interface.")
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        dirtyRect.fill()
    }

    func updateResponsiveLayout() {
        let width = max(bounds.width, 1)
        let scale = min(max(width / 420, 0.86), 1.35)

        titleLabel.font = .systemFont(ofSize: 20 * scale, weight: .semibold)
        angleLabel.font = .monospacedDigitSystemFont(ofSize: 72 * scale, weight: .bold)
        statusLabel.font = .systemFont(ofSize: 13 * scale, weight: .regular)
        referenceLabel.font = .systemFont(ofSize: 11 * scale, weight: .medium)
        fullyOpenButton.font = .systemFont(ofSize: 12 * scale, weight: .medium)
        closedButton.font = .systemFont(ofSize: 12 * scale, weight: .medium)
        updateModeButtonAppearance()
        menuBarCheckbox.font = .systemFont(ofSize: 12 * scale, weight: .medium)
        creakCheckbox.font = .systemFont(ofSize: 12 * scale, weight: .medium)

        titleTopConstraint.constant = 10 * scale
        modeTopConstraint.constant = 8 * scale
        visualiserTopConstraint.constant = -14 * scale
        angleTopConstraint.constant = 8 * scale
        statusTopConstraint.constant = 16 * scale
        visualiserWidthConstraint.constant = min(max(width * 0.72, 235), 560)
        visualiserHeightConstraint.constant = min(max(width * 0.38, 168), 225)
        visualiser.strokeScale = scale
    }

    private func configureControls() {
        titleLabel.font = .systemFont(ofSize: 20, weight: .semibold)
        titleLabel.alignment = .center
        titleLabel.textColor = .labelColor

        referenceLabel.font = .systemFont(ofSize: 11, weight: .medium)
        referenceLabel.alignment = .center
        referenceLabel.textColor = .secondaryLabelColor

        configureModeButton(
            fullyOpenButton,
            mode: .fromFlat,
            image: ModeIcon.flat,
            tooltip: "Show 0 degrees when the lid is fully open"
        )
        configureModeButton(
            closedButton,
            mode: .hinge,
            image: ModeIcon.closed,
            tooltip: "Show 0 degrees when the lid is closed"
        )
        modeSelector.orientation = .horizontal
        modeSelector.alignment = .centerY
        modeSelector.spacing = 4
        modeSelector.distribution = .gravityAreas
        modeSelector.addArrangedSubview(fullyOpenButton)
        modeSelector.addArrangedSubview(closedButton)
        updateModeButtonAppearance()

        menuBarCheckbox.toolTip = "Show or hide the live angle in the menu bar"
        menuBarCheckbox.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        creakCheckbox.toolTip = "Play a short sound when the lid angle changes"
        creakCheckbox.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        optionsRow.orientation = .horizontal
        optionsRow.alignment = .centerY
        optionsRow.spacing = 12
        optionsRow.distribution = .gravityAreas
        optionsRow.addArrangedSubview(menuBarCheckbox)
        optionsRow.addArrangedSubview(creakCheckbox)

        controlRow.orientation = .vertical
        controlRow.alignment = .centerX
        controlRow.spacing = 6
        controlRow.distribution = .gravityAreas
        controlRow.addArrangedSubview(referenceLabel)
        controlRow.addArrangedSubview(modeSelector)
        controlRow.addArrangedSubview(optionsRow)

        angleLabel.font = .monospacedDigitSystemFont(ofSize: 72, weight: .bold)
        angleLabel.alignment = .center
        angleLabel.textColor = .labelColor
        angleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        statusLabel.font = .systemFont(ofSize: 13, weight: .regular)
        statusLabel.alignment = .center
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.lineBreakMode = .byWordWrapping
        statusLabel.maximumNumberOfLines = 2
        statusLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    }

    private func installLayout() {
        for subview in [titleLabel, controlRow, visualiser, angleLabel, statusLabel] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            addSubview(subview)
        }

        titleTopConstraint = titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 14)
        modeTopConstraint = controlRow.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 8)
        visualiserTopConstraint = visualiser.topAnchor.constraint(equalTo: controlRow.bottomAnchor, constant: 20)
        visualiserWidthConstraint = visualiser.widthAnchor.constraint(equalToConstant: 260)
        visualiserHeightConstraint = visualiser.heightAnchor.constraint(equalToConstant: 122)
        angleTopConstraint = angleLabel.topAnchor.constraint(equalTo: visualiser.bottomAnchor, constant: 16)
        statusTopConstraint = statusLabel.topAnchor.constraint(equalTo: angleLabel.bottomAnchor, constant: 14)

        NSLayoutConstraint.activate([
            titleTopConstraint,
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 24),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -24),

            modeTopConstraint,
            controlRow.centerXAnchor.constraint(equalTo: centerXAnchor),
            modeSelector.widthAnchor.constraint(equalToConstant: 250),
            fullyOpenButton.widthAnchor.constraint(equalToConstant: 138),
            closedButton.widthAnchor.constraint(equalToConstant: 112),
            fullyOpenButton.heightAnchor.constraint(equalToConstant: 28),
            closedButton.heightAnchor.constraint(equalToConstant: 28),

            visualiserTopConstraint,
            visualiser.centerXAnchor.constraint(equalTo: centerXAnchor, constant: -18),
            visualiser.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, constant: -48),
            visualiserWidthConstraint,
            visualiserHeightConstraint,

            angleTopConstraint,
            angleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 24),
            angleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -24),

            statusTopConstraint,
            statusLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 32),
            statusLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -32),
            statusLabel.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -20)
        ])
    }

    private func configureModeButton(_ button: NSButton, mode: AngleDisplayMode, image: NSImage, tooltip: String) {
        button.tag = mode.rawValue
        button.isBordered = false
        button.setButtonType(.momentaryPushIn)
        button.wantsLayer = true
        button.image = image
        button.imagePosition = .imageLeft
        button.imageScaling = .scaleProportionallyDown
        button.alignment = .center
        button.imageHugsTitle = true
        button.toolTip = tooltip
        button.font = .systemFont(ofSize: 12, weight: .medium)
    }

    private func updateModeButtonAppearance() {
        styleModeButton(fullyOpenButton, isSelected: displayMode == .fromFlat)
        styleModeButton(closedButton, isSelected: displayMode == .hinge)
    }

    private func styleModeButton(_ button: NSButton, isSelected: Bool) {
        let isDarkMode = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let colour: NSColor = isSelected ? .white : .labelColor
        let backgroundColour: NSColor
        let borderColour: NSColor

        if isSelected {
            backgroundColour = .systemBlue
            borderColour = .clear
        } else if isDarkMode {
            backgroundColour = NSColor(calibratedRed: 80.0 / 255.0, green: 80.0 / 255.0, blue: 84.0 / 255.0, alpha: 1)
            borderColour = NSColor(calibratedRed: 99.0 / 255.0, green: 99.0 / 255.0, blue: 102.0 / 255.0, alpha: 1)
        } else {
            backgroundColour = NSColor(calibratedWhite: 0.86, alpha: 1)
            borderColour = .clear
        }

        button.layer?.backgroundColor = backgroundColour.cgColor
        button.layer?.borderColor = borderColour.cgColor
        button.layer?.borderWidth = isSelected || !isDarkMode ? 0 : 1
        button.layer?.cornerRadius = 6
        button.layer?.masksToBounds = true
        button.contentTintColor = colour
        button.attributedTitle = NSAttributedString(
            string: button.title,
            attributes: [
                .font: button.font ?? .systemFont(ofSize: 12, weight: .medium),
                .foregroundColor: colour
            ]
        )
    }
}

@MainActor
private enum ModeIcon {
    static let closed = makeIcon(kind: .closed)
    static let flat = makeIcon(kind: .flat)

    private enum Kind {
        case closed
        case flat
    }

    private static func makeIcon(kind: Kind) -> NSImage {
        let size = NSSize(width: 28, height: 18)
        let image = NSImage(size: size)
        image.lockFocus()
        defer { image.unlockFocus() }

        NSColor.black.setStroke()
        NSColor.black.setFill()

        switch kind {
        case .closed:
            let base = NSBezierPath()
            base.lineWidth = 2.2
            base.lineCapStyle = .round
            base.move(to: NSPoint(x: 5, y: 6))
            base.line(to: NSPoint(x: 23, y: 6))
            base.stroke()

            let lid = NSBezierPath()
            lid.lineWidth = 2.2
            lid.lineCapStyle = .round
            lid.move(to: NSPoint(x: 6, y: 9))
            lid.line(to: NSPoint(x: 22, y: 9))
            lid.stroke()

        case .flat:
            let base = NSBezierPath()
            base.lineWidth = 2.2
            base.lineCapStyle = .round
            base.move(to: NSPoint(x: 14, y: 7))
            base.line(to: NSPoint(x: 24, y: 7))
            base.stroke()

            let lid = NSBezierPath()
            lid.lineWidth = 2.2
            lid.lineCapStyle = .round
            lid.move(to: NSPoint(x: 4, y: 7))
            lid.line(to: NSPoint(x: 14, y: 7))
            lid.stroke()

            let hinge = NSBezierPath(ovalIn: NSRect(x: 12.2, y: 5.2, width: 3.6, height: 3.6))
            hinge.fill()
        }

        image.isTemplate = true
        return image
    }
}
