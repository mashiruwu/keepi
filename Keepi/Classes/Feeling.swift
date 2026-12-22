import SwiftUI

/// The canonical 5-point feeling scale stored in `TransactionModel.feeling`.
///
/// The stored integers follow the faces the add-entry flow has always saved:
/// 0 = sad (red face) … 4 = great (big smile). Earlier versions of some
/// screens read these numbers differently (e.g. treating 3 as "regret");
/// every screen now goes through this type.
enum FeelingKind: Int, CaseIterable, Identifiable {
    case sad = 0
    case uneasy = 1
    case okay = 2
    case good = 3
    case great = 4

    var id: Int { rawValue }

    init(index: Int) {
        self = FeelingKind(rawValue: min(max(index, 0), 4)) ?? .okay
    }

    var title: LocalizedStringKey {
        switch self {
        case .sad: return "Sad"
        case .uneasy: return "Uneasy"
        case .okay: return "Okay"
        case .good: return "Good"
        case .great: return "Great"
        }
    }

    /// Plain string for use inside sentences and accessibility labels.
    var name: String {
        switch self {
        case .sad: return String(localized: "sad")
        case .uneasy: return String(localized: "uneasy")
        case .okay: return String(localized: "okay")
        case .good: return String(localized: "good")
        case .great: return String(localized: "great")
        }
    }

    /// Fill colour of the drawn face. Feeling colours only describe feelings.
    var color: Color {
        switch self {
        case .sad: return Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: 0xE06A6A) : UIColor(hex: 0xF47B7B) })
        case .uneasy: return Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: 0xE2B357) : UIColor(hex: 0xF3C66B) })
        case .okay: return Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: 0x6397DA) : UIColor(hex: 0x74A9EC) })
        case .good: return Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: 0x3FB88A) : UIColor(hex: 0x4FCB9C) })
        case .great: return Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: 0x79B84F) : UIColor(hex: 0x8BCB5E) })
        }
    }

    /// A low feeling counts as a negative signal when the explicit
    /// "worth it?" answer is missing.
    var isNegative: Bool { self == .sad || self == .uneasy }
}

extension TransactionModel {
    var feelingKind: FeelingKind { FeelingKind(index: feeling) }

    /// True when the person said the purchase was not worth it.
    /// Falls back to a low feeling when they never answered "worth it?".
    var isRegretted: Bool {
        if let worthIt { return !worthIt }
        return reflectionCompleted && feelingKind.isNegative
    }
}

/// Envelope icons: legacy asset names (img1…img8) map onto SF Symbols so every
/// envelope uses the same vector style. New envelopes store the symbol name.
enum EnvelopeIcon {
    static let legacy: [String: String] = [
        "img1": "star.fill",
        "img2": "fork.knife",
        "img3": "bubble.left.and.bubble.right.fill",
        "img4": "sparkles",
        "img5": "car.fill",
        "img6": "cross.case.fill",
        "img7": "tshirt.fill",
        "img8": "pawprint.fill"
    ]

    static let choices: [String] = [
        "cart.fill", "fork.knife", "cup.and.saucer.fill", "house.fill",
        "car.fill", "bus.fill", "bolt.fill", "heart.fill",
        "cross.case.fill", "tshirt.fill", "gift.fill", "airplane",
        "gamecontroller.fill", "book.fill", "pawprint.fill", "sparkles",
        "film.fill", "dumbbell.fill", "creditcard.fill", "star.fill"
    ]

    /// What VoiceOver reads for an icon choice.
    static func spokenName(_ symbol: String) -> String {
        switch symbol {
        case "cart.fill": return String(localized: "Shopping")
        case "fork.knife": return String(localized: "Food")
        case "cup.and.saucer.fill": return String(localized: "Coffee")
        case "house.fill": return String(localized: "Home")
        case "car.fill": return String(localized: "Car")
        case "bus.fill": return String(localized: "Bus")
        case "bolt.fill": return String(localized: "Utilities")
        case "heart.fill": return String(localized: "Wellbeing")
        case "cross.case.fill": return String(localized: "Health")
        case "tshirt.fill": return String(localized: "Clothes")
        case "gift.fill": return String(localized: "Gifts")
        case "airplane": return String(localized: "Travel")
        case "gamecontroller.fill": return String(localized: "Games")
        case "book.fill": return String(localized: "Books")
        case "pawprint.fill": return String(localized: "Pets")
        case "sparkles": return String(localized: "Treats")
        case "film.fill": return String(localized: "Movies")
        case "dumbbell.fill": return String(localized: "Fitness")
        case "creditcard.fill": return String(localized: "Bills")
        case "star.fill": return String(localized: "Favorites")
        default: return String(localized: "Icon")
        }
    }

    static func symbol(for icon: String) -> String {
        if let mapped = legacy[icon] { return mapped }
        if !icon.isEmpty, UIImage(systemName: icon) != nil { return icon }
        return "tray.fill"
    }
}

/// Legacy value kept so drafts saved by older versions still decode.
struct Feeling: Hashable, Codable {
    var name: String
    var icon: String
    var index: Int
}
