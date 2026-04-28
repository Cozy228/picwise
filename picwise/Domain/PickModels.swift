import Foundation

struct PickSession: Identifiable, Codable, Equatable {
    let id: UUID
    let createdAt: Date
    var status: PickSessionStatus
    var assetIDs: [UUID]
}

enum PickSessionStatus: String, Codable, Equatable {
    case selecting
    case analyzing
    case completed
    case cancelled
}

struct PickAsset: Identifiable, Codable, Equatable {
    let id: UUID
    let sourceIdentifier: String?
    let originalFilename: String?
    let width: Int
    let height: Int
    let creationDate: Date?
}

struct PhotoFeature: Codable, Equatable {
    let assetID: UUID
    let blurScore: Float
    let exposureScore: Float
    let contrastScore: Float
    let faceCount: Int
    let faceQuality: Float?
    let eyeOpenScore: Float?
    let featurePrintData: Data?
    let createdAt: Date
}

struct PhotoGroup: Identifiable, Codable, Equatable {
    let id: UUID
    var assetIDs: [UUID]
    var groupType: PhotoGroupType
}

enum PhotoGroupType: String, Codable, Equatable {
    case similar
    case single
}

enum PickDecision: String, Codable, Equatable {
    case keep
    case backup
    case ignore
    case single
}

struct RankedAsset: Codable, Equatable {
    let assetID: UUID
    let score: Float
    let decision: PickDecision
    let reasonCodes: [ReasonCode]
}

struct RankedGroup: Identifiable, Codable, Equatable {
    let id: UUID
    let group: PhotoGroup
    var assets: [RankedAsset]
}

enum ReasonCode: String, Codable, Equatable {
    case sharper
    case betterExposure
    case betterFaceQuality
    case eyesOpen
    case lessBlur
    case betterContrast
    case similarButLowerQuality
}
