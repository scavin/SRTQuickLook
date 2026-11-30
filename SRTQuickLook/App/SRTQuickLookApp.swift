import AppKit
import Darwin
import Foundation

@main
enum SRTQuickLookHost {
    static func main() {
        let bundleURL = Bundle.main.bundleURL
        let args = Array(CommandLine.arguments.dropFirst())

        if let command = args.first {
            switch command {
            case "register", "--register", "--register-all":
                let ok = ExtensionRegistrar.register(bundleURL: bundleURL)
                print(ok ? "Registered Quick Look extension: \(ExtensionRegistrar.extensionBundleIdentifier)" : "Failed to register Quick Look extension.")
                Darwin.exit(ok ? EXIT_SUCCESS : EXIT_FAILURE)

            case "ensure", "--ensure", "--ensure-registration":
                let ok = ExtensionRegistrar.ensure(bundleURL: bundleURL)
                Darwin.exit(ok ? EXIT_SUCCESS : EXIT_FAILURE)

            case "status", "--status":
                let report = ExtensionRegistrar.status(bundleURL: bundleURL)
                print("Extension ID:    \(ExtensionRegistrar.extensionBundleIdentifier)")
                print("Expected Path:   \(report.desiredAppexPath)")
                print("Registered:      \(report.registeredPaths.isEmpty ? "No" : report.registeredPaths.joined(separator: ", "))")
                print("Enabled:         \(report.isEnabled ? "Yes" : "No")")
                print("Healthy:         \(report.isHealthy ? "Yes" : "No")")
                Darwin.exit(report.isHealthy ? EXIT_SUCCESS : EXIT_FAILURE)

            case "unregister", "--unregister":
                let ok = ExtensionRegistrar.unregister(bundleURL: bundleURL)
                print("Unregistered Quick Look extension: \(ExtensionRegistrar.extensionBundleIdentifier)")
                Darwin.exit(ok ? EXIT_SUCCESS : EXIT_FAILURE)

            case "help", "--help", "-h":
                printUsage()
                Darwin.exit(EXIT_SUCCESS)

            default:
                // macOS may pass -psn_* arguments when launched from Finder
                if !command.hasPrefix("-psn_") && !command.hasPrefix("-NSDocumentRevisionsDebugMode") {
                    fputs("Unknown option: \(command)\n", stderr)
                    printUsage()
                    Darwin.exit(EXIT_FAILURE)
                }
            }
        }

        // Silent Finder launch: ensure Quick Look extension is registered & active, then exit cleanly without Dock icon or window.
        let application = NSApplication.shared
        application.setActivationPolicy(.prohibited)
        _ = ExtensionRegistrar.ensure(bundleURL: bundleURL)
        Darwin.exit(EXIT_SUCCESS)
    }

    private static func printUsage() {
        print(
            """
            SRTQuickLook — Silent macOS Quick Look Subtitle Preview Container

            Usage:
              SRTQuickLook [command]

            Commands:
              register      Register & enable the Quick Look preview extension and reset cache
              ensure        Check registration health and repair only if needed
              status        Print current registration and enablement status
              unregister    Unregister the Quick Look preview extension
              help          Show this help message
            """
        )
    }
}
