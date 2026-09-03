import Foundation

struct MicaPadBackupManager {
    func export(state: MicaPadState, to url: URL) throws {
        let envelope = MicaPadBackupEnvelope(
            exportedAt: Date(),
            state: state
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(envelope)
        try data.write(to: url, options: [.atomic])
    }

    func importBackup(from url: URL) throws -> MicaPadState {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let envelope = try? decoder.decode(MicaPadBackupEnvelope.self, from: data) {
            guard envelope.format == MicaPadBackupEnvelope.formatIdentifier else {
                throw BackupError.unsupportedFormat
            }
            guard envelope.version <= MicaPadBackupEnvelope.currentVersion else {
                throw BackupError.unsupportedVersion
            }
            return envelope.state
        }

        return try decoder.decode(MicaPadState.self, from: data)
    }
}

private struct MicaPadBackupEnvelope: Codable {
    static let formatIdentifier = "local.bioguo.MicaPad.backup"
    static let currentVersion = 1

    var format = Self.formatIdentifier
    var version = Self.currentVersion
    var exportedAt: Date
    var state: MicaPadState
}

enum BackupError: LocalizedError {
    case unsupportedFormat
    case unsupportedVersion

    var errorDescription: String? {
        switch self {
        case .unsupportedFormat:
            return "The selected file is not a MicaPad backup."
        case .unsupportedVersion:
            return "The selected backup was created by a newer MicaPad version."
        }
    }
}
