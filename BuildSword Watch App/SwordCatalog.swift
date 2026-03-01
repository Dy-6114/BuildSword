import Foundation

enum SwordSpriteID: String {
    case s1
    case s2
    case s3
    case s4
    case s5
    case s6
}

enum SwordCatalog {
    static func spriteID(for rank: SwordRank) -> SwordSpriteID {
        switch rank {
        case .iron:
            return .s2
        case .steel:
            return .s3
        case .silver:
            return .s4
        case .gold:
            return .s5
        case .legendary:
            return .s6
        }
    }



    static func spriteID(forRankName rankName: String) -> SwordSpriteID {
        switch rankName {
        case SwordRank.iron.rawValue:
            return .s2
        case SwordRank.steel.rawValue:
            return .s3
        case SwordRank.silver.rawValue:
            return .s4
        case SwordRank.gold.rawValue:
            return .s5
        case SwordRank.legendary.rawValue:
            return .s6
        default:
            return .s2
        }
    }

    static var forgeDefaultSword: SwordSpriteID {
        .s1
    }
}
