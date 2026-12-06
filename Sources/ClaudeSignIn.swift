import AppKit

/// Finds the `claude` command line tool among the configured paths.
enum ClaudeCLI {
    static func executable(in candidatePaths: [String]) -> String? {
        candidatePaths
            .map { NSString(string: $0).expandingTildeInPath }
            .first { FileManager.default.isExecutableFile(atPath: $0) }
    }
}

protocol SigningIn {
    /// Lets the user sign in to Claude Code again. Returns true once that succeeded.
    func signIn() async -> Bool
}

/// Runs `claude auth login`, which opens the browser and stores the new login in the Keychain.
/// Claude Code stays the only writer of its credentials. When the login does not finish in time
/// (for instance because it asks for a pasted code), Terminal opens with the same command.
struct ClaudeCLISignIn: SigningIn {
    let candidatePaths: [String]
    let appName: String
    let timeout: TimeInterval

    init(candidatePaths: [String], appName: String, timeout: TimeInterval = 180) {
        self.candidatePaths = candidatePaths
        self.appName = appName
        self.timeout = timeout
    }

    func signIn() async -> Bool {
        guard let path = ClaudeCLI.executable(in: candidatePaths) else {
            Log.usage.info("claude CLI not found for sign-in")
            return false
        }
        let timeout = self.timeout
        let ok = await Task.detached(priority: .userInitiated) { () -> Bool in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = ["auth", "login"]
            // Kept open but never written to: a prompt for a pasted code just waits, then times out.
            let input = Pipe()
            process.standardInput = input
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            do { try process.run() } catch { return false }
            let deadline = Date().addingTimeInterval(timeout)
            while process.isRunning && Date() < deadline { usleep(200_000) }
            if process.isRunning { process.terminate(); return false }
            Log.usage.info("claude auth login exit \(process.terminationStatus, privacy: .public)")
            return process.terminationStatus == 0
        }.value
        if !ok { await openInTerminal(path) }
        return ok
    }

    /// Opens Terminal with the sign-in command, through a small .command file. Needs no extra permission.
    @MainActor
    private func openInTerminal(_ path: String) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(appName)-sign-in.command")
        let quoted = "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'"
        let script = "#!/bin/zsh\n\(quoted) auth login\n"
        do {
            try script.write(to: url, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
            NSWorkspace.shared.open(url)
        } catch {
            Log.usage.info("could not open Terminal for sign-in")
        }
    }
}
