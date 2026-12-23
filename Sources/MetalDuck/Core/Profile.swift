import Foundation

struct Profile: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String
    var settings: RenderSettings
    var capture: CaptureConfiguration
    var isBuiltIn: Bool
    /// SF Symbol shown next to the profile. Optional so older saved profiles still decode.
    var symbol: String?

    init(
        id: UUID = UUID(),
        name: String,
        symbol: String? = nil,
        settings: RenderSettings,
        capture: CaptureConfiguration,
        isBuiltIn: Bool = false
    ) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.settings = settings
        self.capture = capture
        self.isBuiltIn = isBuiltIn
    }

    /// Localized display name for built-in presets; custom profiles keep their saved name verbatim.
    var displayName: String {
        guard isBuiltIn else { return name }
        switch id.uuidString {
        case "6D3A4C1E-0001-4B6E-9C1D-4D7E7A11D001": return L10n.string("profile.games")
        case "6D3A4C1E-0002-4B6E-9C1D-4D7E7A11D002": return L10n.string("profile.anime")
        case "6D3A4C1E-0003-4B6E-9C1D-4D7E7A11D003": return L10n.string("profile.video")
        default: return name
        }
    }
}
