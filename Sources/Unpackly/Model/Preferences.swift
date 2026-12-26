import Foundation
import RarKit

/// UserDefaults keys and their defaults. Views read them with `@AppStorage`.
enum Prefs {
    static let finderAction = "finderAction"            // FinderAction
    static let destinationMode = "destinationMode"      // DestinationMode
    static let customDestination = "customDestinationPath"
    static let subfolderPolicy = "subfolderPolicy"      // SubfolderPolicy
    static let revealInFinder = "revealInFinder"
    static let trashArchive = "trashArchiveAfterExtraction"
    static let playSound = "playSoundWhenDone"
    static let quitWhenDone = "quitWhenDoneFromFinder"
    static let skipInstallAdvice = "skipInstallAdvice"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            finderAction: FinderAction.extract.rawValue,
            destinationMode: DestinationMode.nextToArchive.rawValue,
            customDestination: FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first?.path ?? NSHomeDirectory(),
            subfolderPolicy: SubfolderPolicy.smart.rawValue,
            revealInFinder: true,
            trashArchive: false,
            playSound: true,
            quitWhenDone: false,
        ])
    }

    static var defaults: UserDefaults { .standard }

    static var finderActionValue: FinderAction {
        FinderAction(rawValue: defaults.string(forKey: finderAction) ?? "") ?? .extract
    }
    static var destinationModeValue: DestinationMode {
        DestinationMode(rawValue: defaults.string(forKey: destinationMode) ?? "") ?? .nextToArchive
    }
    static var customDestinationURL: URL {
        URL(fileURLWithPath: defaults.string(forKey: customDestination) ?? NSHomeDirectory(), isDirectory: true)
    }
    static var subfolderPolicyValue: SubfolderPolicy {
        SubfolderPolicy(rawValue: defaults.string(forKey: subfolderPolicy) ?? "") ?? .smart
    }
}

enum FinderAction: String, CaseIterable, Identifiable {
    case extract, show
    var id: String { rawValue }
}

enum DestinationMode: String, CaseIterable, Identifiable {
    case nextToArchive, ask, custom
    var id: String { rawValue }
}
