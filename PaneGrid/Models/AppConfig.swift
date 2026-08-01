import Foundation
import CoreGraphics

final class AppConfig: ObservableObject {
    static let shared = AppConfig()

    enum SnapModifier: Int, CaseIterable {
        case shift = 0, control = 1, option = 2
        var label: String {
            switch self {
            case .shift: return "Shift only"
            case .control: return "⌃ Control"
            case .option: return "⌥ Option"
            }
        }
        var cgFlag: CGEventFlags {
            switch self { case .shift: return .maskShift; case .control: return .maskControl; case .option: return .maskAlternate }
        }
    }

    enum AnimationSpeed: String, CaseIterable {
        case fast, standard, rich
        var label: String {
            switch self { case .fast: return "Fast"; case .standard: return "Standard"; case .rich: return "Rich" }
        }
        var fadeIn: Double  { switch self { case .fast: return 0.04; case .standard: return 0.08; case .rich: return 0.15 } }
        var fadeOut: Double { switch self { case .fast: return 0.03; case .standard: return 0.06; case .rich: return 0.10 } }
        var snap: Double    { switch self { case .fast: return 0.10; case .standard: return 0.20; case .rich: return 0.30 } }
    }

    @Published var snapModifier: SnapModifier {
        didSet { UserDefaults.standard.set(snapModifier.rawValue, forKey: "snapModifier") }
    }
    @Published var snapEnabled: Bool {
        didSet { UserDefaults.standard.set(snapEnabled, forKey: "snapEnabled") }
    }
    @Published var animationSpeed: AnimationSpeed {
        didSet { UserDefaults.standard.set(animationSpeed.rawValue, forKey: "animationSpeed") }
    }
    @Published var showZoneNumbers: Bool {
        didSet { UserDefaults.standard.set(showZoneNumbers, forKey: "showZoneNumbers") }
    }
    @Published var launchAtLogin: Bool {
        didSet { UserDefaults.standard.set(launchAtLogin, forKey: "launchAtLogin") }
    }
    @Published var zonePadding: Int {
        didSet { UserDefaults.standard.set(zonePadding, forKey: "zonePadding") }
    }

    private init() {
        let mod = UserDefaults.standard.integer(forKey: "snapModifier")
        snapModifier = SnapModifier(rawValue: mod) ?? .shift
        snapEnabled  = UserDefaults.standard.object(forKey: "snapEnabled") as? Bool ?? true
        let spd = UserDefaults.standard.string(forKey: "animationSpeed") ?? "standard"
        animationSpeed   = AnimationSpeed(rawValue: spd) ?? .standard
        showZoneNumbers  = UserDefaults.standard.object(forKey: "showZoneNumbers") as? Bool ?? true
        launchAtLogin    = UserDefaults.standard.object(forKey: "launchAtLogin")   as? Bool ?? false
        zonePadding      = UserDefaults.standard.object(forKey: "zonePadding")     as? Int  ?? 4
    }
}
