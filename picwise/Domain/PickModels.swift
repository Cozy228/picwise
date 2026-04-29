import Foundation

nonisolated struct PickSession: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let createdAt: Date
    var status: PickSessionStatus
    var assetIDs: [UUID]
}

nonisolated enum PickSessionStatus: String, Codable, Equatable, Sendable {
    case selecting
    case analyzing
    case completed
    case cancelled
}

nonisolated struct PickAsset: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let sourceIdentifier: String?
    let originalFilename: String?
    let width: Int
    let height: Int
    let creationDate: Date?
}

nonisolated struct PhotoFeature: Codable, Equatable, Sendable {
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

nonisolated struct PhotoGroup: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    var assetIDs: [UUID]
    var groupType: PhotoGroupType
}

nonisolated enum PhotoGroupType: String, Codable, Equatable, Sendable {
    case similar
    case single
}

nonisolated enum PickDecision: String, Codable, Equatable, Sendable {
    case keep
    case backup
    case ignore
    case single
}

nonisolated struct RankedAsset: Codable, Equatable, Sendable {
    let assetID: UUID
    let score: Float
    let decision: PickDecision
    let reasonCodes: [ReasonCode]
}

nonisolated struct RankedGroup: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let group: PhotoGroup
    var assets: [RankedAsset]
}

nonisolated enum ReasonCode: String, Codable, Equatable, Sendable {
    case sharper
    case betterExposure
    case betterFaceQuality
    case eyesOpen
    case lessBlur
    case betterContrast
    case similarButLowerQuality
}
