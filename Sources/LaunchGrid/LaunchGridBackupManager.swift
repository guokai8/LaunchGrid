import Foundation

struct LaunchGridBackupManager {
    func export(state: LaunchGridState, to url: URL) throws {
        let envelope = LaunchGridBackupEnvelope(
            exportedAt: Date(),
            state: state
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(envelope)
        try data.write(to: url, options: [.atomic])
    }

    func importBackup(from url: URL) throws -> LaunchGridState {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let envelope = try? decoder.decode(LaunchGridBackupEnvelope.self, from: data) {
            guard envelope.format == LaunchGridBackupEnvelope.formatIdentifier else {
                throw BackupError.unsupportedFormat
            }
            guard envelope.version <= LaunchGridBackupEnvelope.currentVersion else {
                throw BackupError.unsupportedVersion
            }
            return envelope.state
        }

        return try decoder.decode(LaunchGridState.self, from: data)
    }
}

private struct LaunchGridBackupEnvelope: Codable {
    static let formatIdentifier = "local.bioguo.LaunchGrid.backup"
    static let currentVersion = 1

    var format = Self.formatIdentifier
    var version = Self.currentVersion
    var exportedAt: Date
    var state: LaunchGridState
}

enum BackupError: LocalizedError {
    case unsupportedFormat
    case unsupportedVersion

    var errorDescription: String? {
        switch self {
        case .unsupportedFormat:
            return "The selected file is not a LaunchGrid backup."
        case .unsupportedVersion:
            return "The selected backup was created by a newer LaunchGrid version."
        }
    }
}
