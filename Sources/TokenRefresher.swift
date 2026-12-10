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

/// Lets Claude Code renew its own token. `claude auth status` only reports; Claude Code renews when
/// it is used. So PeakBar first asks whether Claude Code is signed in, then makes the smallest possible
/// Claude Code call (one short answer from the smallest model, no tools, nothing saved), and checks
/// that the stored token really is valid again. This app never uses or rotates the refresh token
/// itself, so Claude Code stays the only writer.
struct ClaudeCLIRefresher: TokenRefreshing {
    let candidatePaths: [String]
    let tokens: AccessTokenProviding
    let timeout: TimeInterval

    static let renewArguments = ["-p", "Reply with OK", "--model", "haiku", "--no-session-persistence",
                                 "--tools", "", "--strict-mcp-config", "--no-chrome"]

    init(candidatePaths: [String], tokens: AccessTokenProviding, timeout: TimeInterval = 60) {
        self.candidatePaths = candidatePaths
        self.tokens = tokens
        self.timeout = timeout
    }

    func refresh() async -> RefreshOutcome {
        guard let path = ClaudeCLI.executable(in: candidatePaths) else {
            Log.usage.info("claude CLI not found")
            return .failed
        }
        let timeout = self.timeout
        let tokens = self.tokens
        return await Task.detached(priority: .utility) {
            guard let status = Self.run(path, ["auth", "status"], timeout: 20) else { return .failed }
            if Self.outcome(of: status) == .signedOut { return .signedOut }
            guard Self.run(path, Self.renewArguments, timeout: timeout) != nil else { return .failed }
            guard let token = try? tokens.token(), !token.isExpired else {
                Log.usage.info("token still expired after Claude Code call")
                return .failed
            }
            return .renewed
        }.value
    }

    /// Runs the CLI in a scratch folder, so no project settings apply. Returns its output, or nil.
    private static func run(_ path: String, _ arguments: [String], timeout: TimeInterval) -> Data? {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        // Read while it runs, so a full pipe can never block the process.
        var data = Data()
        let reader = DispatchQueue(label: "cli-output")
        let done = DispatchSemaphore(value: 0)
        reader.async { data = output.fileHandleForReading.readDataToEndOfFile(); done.signal() }
        let deadline = Date().addingTimeInterval(timeout)
        while process.isRunning && Date() < deadline { usleep(100_000) }
        if process.isRunning { process.terminate(); return nil }
        done.wait()
        Log.usage.info("claude \(arguments.first ?? "", privacy: .public) exit \(process.terminationStatus, privacy: .public)")
        return process.terminationStatus == 0 ? data : nil
    }

    /// `claude auth status` prints JSON with a `loggedIn` field; only that field is read.
    static func outcome(of data: Data) -> RefreshOutcome {
        struct Status: Decodable { let loggedIn: Bool? }
        let status = try? JSONDecoder().decode(Status.self, from: data)
        return status?.loggedIn == false ? .signedOut : .renewed
    }
}

/// Keeps PeakBar out of the way of Claude Code's own renewals. The refresh token can be used only once:
/// two programs renewing at the same moment can cost the whole login. While Claude Code runs in a
/// terminal, it will renew the token itself as soon as it is used, so PeakBar waits 15 minutes first.
/// With no Claude Code running there is nobody to collide with, so PeakBar renews at once. After a
/// failed try it waits 15 minutes before the next.
actor CautiousRefresher: TokenRefreshing {
    private let inner: TokenRefreshing
    private let claudeIsRunning: @Sendable () -> Bool
    private let clock: @Sendable () -> Date
    private var expiredSince: Date?
    private var lastTry: Date?

    static let wait: TimeInterval = 15 * 60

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
        if let lastTry, now.timeIntervalSince(lastTry) < Self.wait { return .deferred }
        if claudeIsRunning() && now.timeIntervalSince(since) < Self.wait { return .deferred }
        lastTry = now
        let outcome = await inner.refresh()
        if outcome == .renewed { reset() }
        return outcome
    }

    func tokenWorked() async { reset() }

    private func reset() {
        expiredSince = nil
        lastTry = nil
    }
}

/// Whether Claude Code runs in a terminal. Copies bundled inside an app (such as the Claude desktop
/// app's own sessions) are left out: they keep their own login and do not renew this one.
enum ClaudeProcesses {
    static func anyRunning() -> Bool {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return false }
        var pids = [pid_t](repeating: 0, count: Int(count) * 2)
        let found = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        var name = [CChar](repeating: 0, count: 256)
        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        for pid in pids.prefix(Int(max(found, 0))) where pid > 0 {
            guard proc_name(pid, &name, UInt32(name.count)) > 0, String(cString: name) == "claude" else { continue }
            guard proc_pidpath(pid, &path, UInt32(path.count)) > 0 else { continue }
            if !String(cString: path).contains(".app/") { return true }
        }
        return false
    }
}
