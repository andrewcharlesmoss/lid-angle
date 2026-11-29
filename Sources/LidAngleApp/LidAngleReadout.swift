struct LidAngleReadout {
    let angleText: String
    let statusText: String
    let menuTitle: String
    let menuTooltip: String

    static let searching = Self(angleText: "--", statusText: "Looking for the lid angle sensor...")
    static let docked = Self(
        angleText: "Docked",
        statusText: "The sensor reports docked mode.",
        menuTooltip: "The lid angle sensor reports docked mode."
    )

    static func unavailable(_ message: String) -> Self {
        Self(angleText: "--", statusText: message, menuTitle: "--°")
    }

    fileprivate init(angleText: String, statusText: String, menuTitle: String? = nil, menuTooltip: String? = nil) {
        self.angleText = angleText
        self.statusText = statusText
        self.menuTitle = menuTitle ?? angleText
        self.menuTooltip = menuTooltip ?? statusText
    }
}

enum AngleDisplayMode: Int {
    case fromFlat = 0
    case hinge = 1

    func readout(for sensorAngle: Int) -> LidAngleReadout {
        switch self {
        case .fromFlat:
            let text = "\(max(0, 180 - sensorAngle))°"
            return LidAngleReadout(
                angleText: text,
                statusText: "0° is fully open.\nLarger numbers mean the lid is closing.",
                menuTitle: "Open \(text)",
                menuTooltip: "0 degrees is fully open."
            )
        case .hinge:
            let text = "\(sensorAngle)°"
            return LidAngleReadout(
                angleText: text,
                statusText: "0° is closed.\nLarger numbers mean the lid is more open.",
                menuTitle: "Closed \(text)",
                menuTooltip: "0 degrees is closed."
            )
        }
    }
}
