import Darwin
import Foundation

enum ExtensionRegistrar {
    static let extensionBundleIdentifier = "com.scavin.SRTQuickLook.PreviewExtension"
    static let extensionBundleName = "SRTQuickLookPreview.appex"

    private static let lsregisterPath =
        "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
    private static let pluginkitPath = "/usr/bin/pluginkit"
    private static let qlmanagePath = "/usr/bin/qlmanage"

    struct StatusReport {
        let desiredAppexPath: String
        let registeredPaths: [String]
        let isEnabled: Bool

        var isHealthy: Bool {
            registeredPaths == [desiredAppexPath] && isEnabled
        }
    }

    static func pluginURL(for appBundleURL: URL) -> URL {
        appBundleURL
            .appendingPathComponent("Contents/PlugIns", isDirectory: true)
            .appendingPathComponent(extensionBundleName, isDirectory: true)
    }

    static func status(bundleURL: URL) -> StatusReport {
        let desired = pluginURL(for: bundleURL).standardizedFileURL.path
        let query = runProcess(
            pluginkitPath,
            ["-m", "-A", "-D", "-v", "-i", extensionBundleIdentifier],
            captureOutput: true
        )

        var paths: [String] = []
        var enabled = false

        if query.exitCode == EXIT_SUCCESS {
            for rawLine in query.output.split(separator: "\n") {
                let line = String(rawLine)
                guard line.contains(extensionBundleIdentifier) else { continue }
                let trimmedLeading = line.trimmingCharacters(in: .whitespaces)
                // pluginkit prefixes "-" when explicitly disabled, "+" or space when active
                if !trimmedLeading.hasPrefix("-") {
                    enabled = true
                }
                if let pathPart = line.split(separator: "\t").last, pathPart.hasSuffix(".appex") {
                    let normalized = URL(fileURLWithPath: String(pathPart)).standardizedFileURL.path
                    paths.append(normalized)
                }
            }
        }

        return StatusReport(
            desiredAppexPath: desired,
            registeredPaths: paths,
            isEnabled: enabled
        )
    }

    @discardableResult
    static func ensure(bundleURL: URL) -> Bool {
        let current = status(bundleURL: bundleURL)
        if current.isHealthy {
            return true
        }
        return register(bundleURL: bundleURL)
    }

    @discardableResult
    static func register(bundleURL: URL) -> Bool {
        let appexURL = pluginURL(for: bundleURL)
        let desiredPath = appexURL.standardizedFileURL.path

        guard FileManager.default.fileExists(atPath: desiredPath) else {
            fputs("Error: Embedded Quick Look extension not found at \(desiredPath)\n", stderr)
            return false
        }

        let existing = status(bundleURL: bundleURL).registeredPaths
        removeStaleRegistrations(existing.filter { $0 != desiredPath })

        for attempt in 1...3 {
            _ = runProcess(lsregisterPath, ["-f", bundleURL.path])
            _ = runProcess(pluginkitPath, ["-a", appexURL.path])
            _ = runProcess(pluginkitPath, ["-e", "use", "-i", extensionBundleIdentifier])

            let updated = status(bundleURL: bundleURL)
            if updated.registeredPaths.contains(desiredPath) {
                _ = runProcess(qlmanagePath, ["-r"])
                _ = runProcess(qlmanagePath, ["-r", "cache"])
                return true
            }

            if attempt < 3 {
                Thread.sleep(forTimeInterval: 0.6 * Double(attempt))
            }
        }

        return false
    }

    @discardableResult
    static func unregister(bundleURL: URL) -> Bool {
        let current = status(bundleURL: bundleURL)
        var targets = current.registeredPaths
        let localPath = pluginURL(for: bundleURL).standardizedFileURL.path
        if !targets.contains(localPath) {
            targets.append(localPath)
        }
        removeStaleRegistrations(targets)
        _ = runProcess(lsregisterPath, ["-u", bundleURL.path])
        _ = runProcess(qlmanagePath, ["-r"])
        return true
    }

    private static func removeStaleRegistrations(_ appexPaths: [String]) {
        for path in appexPaths {
            _ = runProcess(pluginkitPath, ["-r", path])
            if let range = path.range(of: ".app/Contents/PlugIns/") {
                let staleAppPath = String(path[..<range.lowerBound]) + ".app"
                _ = runProcess(lsregisterPath, ["-u", staleAppPath])
            }
        }
    }

    private struct ProcessOutput {
        let exitCode: Int32
        let output: String
    }

    @discardableResult
    private static func runProcess(
        _ executablePath: String,
        _ arguments: [String],
        captureOutput: Bool = false
    ) -> ProcessOutput {
        guard FileManager.default.isExecutableFile(atPath: executablePath) else {
            return ProcessOutput(exitCode: -1, output: "")
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: executablePath)
        process.arguments = arguments

        let pipe = Pipe()
        if captureOutput {
            process.standardOutput = pipe
            process.standardError = pipe
        } else {
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
        }

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return ProcessOutput(exitCode: -1, output: "")
        }

        let outputString: String
        if captureOutput {
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            outputString = String(data: data, encoding: .utf8) ?? ""
        } else {
            outputString = ""
        }

        return ProcessOutput(exitCode: process.terminationStatus, output: outputString)
    }
}
