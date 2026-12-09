import Darwin
import Foundation

/// What asking the owner of the credentials to renew them gave.
enum RefreshOutcome: Equatable {
    case renewed
    /// Claude Code says it is not signed in: renewing is impossible, the user has to sign in again.
    case signedOut
    case failed
    /// Left to Claude Code for now; nothing was attempted.
    case deferred
}

protocol TokenRefreshing {
    /// Asks the owner of the credentials to renew them.
    func refresh() async -> RefreshOutcome
    /// The current token was accepted.
    func tokenWorked() async
}

extension TokenRefreshing {
    func tokenWorked() async {}
}

/// Lets Claude Code renew its own token by running `claude auth status`.
/// This app never uses or rotates the refresh token itself, so Claude Code stays the only writer.
struct ClaudeCLIRefresher: TokenRefreshing {
    let candidatePaths: [String]
    let timeout: TimeInterval

    init(candidatePaths: [String], timeout: TimeInterval = 20) {
        self.candidatePaths = candidatePaths
        self.timeout = timeout
    }

    func refresh() async -> RefreshOutcome {
        guard let path = ClaudeCLI.executable(in: candidatePaths) else {
            Log.usage.info("claude CLI not found")
            return .failed
        }
        let timeout = self.timeout
        return await Task.detached(priority: .utility) {
            let process = Process()
            let output = Pipe()
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = ["auth", "status"]
            process.standardOutput = output
            process.standardError = FileHandle.nullDevice
            do { try process.run() } catch { return .failed }
            let deadline = Date().addingTimeInterval(timeout)
            while process.isRunning && Date() < deadline { usleep(100_000) }
            if process.isRunning { process.terminate(); return .failed }
            Log.usage.info("claude auth status exit \(process.terminationStatus, privacy: .public)")
            guard process.terminationStatus == 0 else { return .failed }
            let data = output.fileHandleForReading.readDataToEndOfFile()
            return Self.outcome(of: data)
        }.value
    }

    /// `claude auth status` prints JSON with a `loggedIn` field; only that field is read.
    static func outcome(of data: Data) -> RefreshOutcome {
        struct Status: Decodable { let loggedIn: Bool? }
        let status = try? JSONDecoder().decode(Status.self, from: data)
        return status?.loggedIn == false ? .signedOut : .renewed
    }
}

/// Keeps PeakBar out of the way of Claude Code's own renewals. Claude Code renews its token when
/// it is used, and the refresh token can be used only once: two programs renewing at the same moment
/// can cost the whole login. So PeakBar waits for Claude Code to do it, and renews only when the token
/// stayed expired for 15 minutes while no Claude Code runs, or for an hour regardless.
actor CautiousRefresher: TokenRefreshing {
    private let inner: TokenRefreshing
    private let claudeIsRunning: @Sendable () -> Bool
    private let clock: @Sendable () -> Date
    private var expiredSince: Date?

    static let quietWait: TimeInterval = 15 * 60
    static let longestWait: TimeInterval = 60 * 60

    init(inner: TokenRefreshing, claudeIsRunning: @escaping @Sendable () -> Bool = { ClaudeProcesses.anyRunning() },
         clock: @escaping @Sendable () -> Date = { Date() }) {
        self.inner = inner
        self.claudeIsRunning = claudeIsRunning
        self.clock = clock
    }

    func refresh() async -> RefreshOutcome {
        let now = clock()
        let since = expiredSince ?? now
        expiredSince = since
        let waited = now.timeIntervalSince(since)
        guard waited >= Self.longestWait || (waited >= Self.quietWait && !claudeIsRunning()) else {
            return .deferred
        }
        let outcome = await inner.refresh()
        if outcome == .renewed { expiredSince = nil }
        return outcome
    }

    func tokenWorked() async { expiredSince = nil }
}

/// Whether any Claude Code process runs: the terminal tool or the Claude app's own sessions.
enum ClaudeProcesses {
    static func anyRunning() -> Bool {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return false }
        var pids = [pid_t](repeating: 0, count: Int(count) * 2)
        let found = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        var name = [CChar](repeating: 0, count: 256)
        for pid in pids.prefix(Int(max(found, 0))) where pid > 0 {
            if proc_name(pid, &name, UInt32(name.count)) > 0, String(cString: name) == "claude" { return true }
        }
        return false
    }
}
