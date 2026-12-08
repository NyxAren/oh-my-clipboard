import AppKit
import ClipCore

let options: LaunchOptions
do {
    options = try LaunchOptions.parse(Array(CommandLine.arguments.dropFirst()))
} catch {
    FileHandle.standardError.write(Data("oh-my-clipboard: invalid arguments: \(error)\n".utf8))
    exit(64)  // EX_USAGE
}

let databaseURL = options.databasePath.map { URL(fileURLWithPath: $0) }
    ?? LaunchOptions.defaultDatabaseURL(applicationSupport: URL.applicationSupportDirectory)

switch options.mode {
case .dump(let query, let limit):
    Task {
        exit(await DumpCommand.run(databaseURL: databaseURL, query: query, limit: limit))
    }
    dispatchMain()
case .app:
    let delegate = AppDelegate(databaseURL: databaseURL, pasteboardName: options.pasteboardName)
    NSApplication.shared.delegate = delegate
    NSApplication.shared.setActivationPolicy(.accessory)
    NSApplication.shared.run()
}
