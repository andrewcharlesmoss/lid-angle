import AppKit

private func printOneShotReading() {
    let reader = LidAngleReader()
    switch reader.readAngle() {
    case .success(let angle):
        if angle == 1 {
            print("Docked")
        } else {
            print("Lid angle: \(angle) degrees")
        }
    case .failure(let error):
        print("Lid angle unavailable: \(error.userMessage)")
    }
}

@main
struct LidAngleApplication {
    static func main() {
        if CommandLine.arguments.contains("--release-metadata") {
            let data = try! JSONEncoder().encode(AppVersion.current)
            print(String(decoding: data, as: UTF8.self))
            return
        }
        if CommandLine.arguments.contains("--once") {
            printOneShotReading()
            return
        }

        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
