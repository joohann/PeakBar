import AppKit
import Combine

/// Combines the peak schedule, live service status, usage and settings for the UI.
@MainActor
final class StatusModel: ObservableObject {
    enum Indicator { case offPeak, peak }

    @Published private(set) var now: Date
    @Published private(set) var service: ServiceStatus?
    @Published private(set) var serviceFailed = false
    @Published private(set) var usage: Usage?
    @Published private(set) var usageError: UsageError?
    @Published private(set) var isRefreshing = false
    @Published private(set) var isSigningIn = false
    @Published private(set) var launchAtLogin: Bool
    @Published private(set) var settings: AppSettings
    @Published private(set) var notificationsDenied = false
    /// Version found by a background update check, shown on the card until the user acts on it.
    @Published private(set) var availableUpdate: String?

    let config: AppConfig
    private let schedule: PeakScheduling
    private let provider: ServiceStatusProviding
    private let usageProvider: UsageProviding
    private let loginItem: LoginItemManaging
    private let preferences: PreferencesStoring
    private let notifier: NotificationPosting
    private let planner: NotificationPlanner
    private let updater: UpdateManaging
    private let signer: SigningIn?
    private var signInNotified = false
    private let clock: () -> Date
    private var scheduledPlan: [PlannedNotification]?
    private var scheduledSessionPlan: [PlannedNotification]?
    private var ticker: AnyCancellable?
    private var wake: AnyCancellable?
    private var tasks: [Task<Void, Never>] = []

    init(config: AppConfig, schedule: PeakScheduling, provider: ServiceStatusProviding,
         usageProvider: UsageProviding, loginItem: LoginItemManaging, preferences: PreferencesStoring,
         notifier: NotificationPosting, planner: NotificationPlanner, updater: UpdateManaging? = nil,
         signer: SigningIn? = nil, clock: @escaping () -> Date = Date.init) {
        self.clock = clock
        self.now = clock()
        self.config = config
        self.schedule = schedule
        self.provider = provider
        self.usageProvider = usageProvider
        self.loginItem = loginItem
        self.preferences = preferences
        self.notifier = notifier
        self.planner = planner
        self.updater = updater ?? NoUpdates()
        self.signer = signer
        self.launchAtLogin = loginItem.isEnabled
        self.settings = preferences.load()
        start()
    }

    var peak: PeakState { schedule.state(at: now) }
    var window: LocalWindow? { schedule.localWindow(near: now) }
    var weekPace: WeekPace? { WeekPace(window: usage?.week, now: now) }

    enum UsageFreshness { case live, stale, signedOut }

    /// Usage older than this counts as not up to date.
    static let staleAfter: TimeInterval = 15 * 60

    /// Whether the usage figures are live. Signed out shows at once; anything else only after
    /// 15 minutes without a fresh reading, so one missed update does not flicker.
    var usageFreshness: UsageFreshness {
        if usageError == .notSignedIn || usageError == .expired { return .signedOut }
        guard let usage else { return usageError == nil ? .live : .stale }
        return now.timeIntervalSince(usage.fetchedAt) > Self.staleAfter ? .stale : .live
    }

    var indicator: Indicator { peak.isPeak ? .peak : .offPeak }

    /// status.claude.com reports a disruption and the user wants to see it: a caution triangle before the dot.
    var showsIncidentInMenuBar: Bool { settings.showIncidentInMenuBar && service?.level == .degraded }

    /// The weekly limit is used up: the menu bar shows a red cross and counts down to this reset.
    var weekFullUntil: Date? {
        guard settings.warnWeekInMenuBar, let pace = weekPace, pace.used >= 1, pace.resetsAt > now else { return nil }
        return pace.resetsAt
    }

    /// The weekly limit will run out before the session: the menu bar shows the weekly percentage.
    var weekComesFirst: Bool {
        guard settings.warnWeekInMenuBar, weekFullUntil == nil, let week = usage?.week else { return false }
        return preferences.weekCost.weekComesFirst(week: week.percent, session: usage?.session?.percent)
    }

    /// Weekly percentage points one full session takes, once learned.
    var weekPerSession: Double? { preferences.weekCost.perSession }

    /// Weekly usage from 75% up, as a share of the limit: drawn as an arc around the dot
    /// (orange, red from 90%). Not shown once the week is full; the red cross takes over then.
    var weekArc: Double? {
        guard settings.warnWeekInMenuBar, usageFreshness == .live, weekFullUntil == nil,
              let used = weekPace?.used, used >= 0.75 else { return nil }
        return min(used, 1)
    }

    func refresh() {
        guard !isRefreshing else { return }
        isRefreshing = true
        Task {
            await fetchStatus()
            _ = await fetchUsage()
            isRefreshing = false
        }
    }

    /// Fetches again when the figures are not live, e.g. when the panel opens.
    func refreshIfStale() {
        if usageFreshness != .live { refresh() }
    }

    /// Signs in to Claude Code again through its own command, then fetches usage.
    func signIn() {
        guard let signer, !isSigningIn else { return }
        isSigningIn = true
        Task {
            let ok = await signer.signIn()
            isSigningIn = false
            if ok { refresh() }
        }
    }

    func toggleLaunchAtLogin() {
        try? loginItem.setEnabled(!loginItem.isEnabled)
        launchAtLogin = loginItem.isEnabled
    }

    /// Opens the update dialog: from the card, the settings or a clicked notification.
    func checkForUpdates() {
        updater.checkNow()
    }

    func update(_ change: (inout AppSettings) -> Void) {
        var next = settings
        change(&next)
        guard next != settings else { return }
        let turnedOn = next.wantsNotifications && !settings.wantsNotifications
        settings = next
        preferences.save(next)
        updater.automaticallyChecks = next.checkForUpdates
        if !next.checkForUpdates { availableUpdate = nil }
        schedulePeakNotifications(force: true)
        scheduleSessionReset(force: true)
        if turnedOn { Task { await authorizeNotifications() } }
    }

    private func start() {
        updater.automaticallyChecks = settings.checkForUpdates
        updater.onUpdateFound = { [weak self] version in self?.updateFound(version) }
        updater.onUpdateHandled = { [weak self] in self?.availableUpdate = nil }
        notifier.onOpen = { [weak self] id in
            if id == NotificationPlanner.updateId { self?.checkForUpdates() }
            if id == NotificationPlanner.signInId { self?.signIn() }
        }
        ticker = Timer.publish(every: 15, tolerance: 5, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self else { return }
                self.now = self.clock()
                self.schedulePeakNotifications()
            }
        wake = NSWorkspace.shared.notificationCenter
            .publisher(for: NSWorkspace.didWakeNotification)
            .sink { [weak self] _ in
                self?.now = self?.clock() ?? Date()
                self?.schedulePeakNotifications(force: true)
                self?.refresh()
            }
        if settings.wantsNotifications {
            tasks.append(Task { await authorizeNotifications() })
        }
        schedulePeakNotifications(force: true)

        let statusInterval = max(60, config.status.pollSeconds)
        tasks.append(Task { [weak self] in
            while !Task.isCancelled {
                await self?.fetchStatus()
                try? await Task.sleep(nanoseconds: UInt64(statusInterval * 1e9))
            }
        })
        // The usage endpoint is rate limited: at most every 5 minutes, backing off up to 30 minutes.
        let usageInterval = max(300, config.usage.pollSeconds)
        tasks.append(Task { [weak self] in
            var delay = usageInterval
            while !Task.isCancelled {
                guard let ok = await self?.fetchUsage() else { return }
                delay = ok ? usageInterval : min(delay * 2, 1800)
                try? await Task.sleep(nanoseconds: UInt64(delay * 1e9))
            }
        })
    }

    private func updateFound(_ version: String) {
        Log.update.info("update found: \(version, privacy: .public)")
        availableUpdate = version
        if let note = planner.updateNote(version: version, settings: settings,
                                         notified: preferences.notifiedUpdateVersion) {
            preferences.notifiedUpdateVersion = version
            notifier.post(note)
        }
    }

    private func authorizeNotifications() async {
        _ = await notifier.requestAuthorization()
        notificationsDenied = await notifier.isDenied()
    }

    /// Reschedules only when the plan changed, e.g. after a peak window ended or settings changed.
    private func schedulePeakNotifications(force: Bool = false) {
        let plan = planner.peakPlan(now: now, settings: settings)
        guard force || plan != scheduledPlan else { return }
        scheduledPlan = plan
        notifier.replaceScheduled(plan, ids: NotificationPlanner.peakIds)
    }

    private func scheduleSessionReset(force: Bool = false) {
        let plan = planner.sessionResetPlan(session: usage?.session, now: now, settings: settings)
        guard force || plan != scheduledSessionPlan else { return }
        scheduledSessionPlan = plan
        notifier.replaceScheduled(plan, ids: NotificationPlanner.sessionResetIds)
    }

    private func checkSessionWarning() {
        let (note, marks) = planner.sessionWarning(session: usage?.session, settings: settings,
                                                   sent: preferences.sentSessionWarnings)
        preferences.sentSessionWarnings = marks
        if let note { notifier.post(note) }
    }

    private func checkWeekWarning() {
        let (note, marks) = planner.weekWarning(pace: weekPace, settings: settings,
                                                sent: preferences.sentWeekWarnings)
        preferences.sentWeekWarnings = marks
        if let note { notifier.post(note) }
    }

    private func fetchStatus() async {
        do {
            let next = try await provider.fetch()
            if let note = planner.incidentNote(previous: service?.level, current: next, settings: settings) {
                notifier.post(note)
            }
            service = next
            serviceFailed = false
        } catch {
            serviceFailed = true
        }
        now = clock()
    }

    /// Returns false when the next attempt should back off.
    private func fetchUsage() async -> Bool {
        do {
            let fresh = try await usageProvider.fetch()
            if let old = usage {
                var cost = preferences.weekCost
                cost.learn(from: old, to: fresh)
                if cost != preferences.weekCost { preferences.weekCost = cost }
            }
            usage = fresh
            usageError = nil
            signInNotified = false
            now = clock()
            checkWeekWarning()
            checkSessionWarning()
            scheduleSessionReset()
            return true
        } catch let error as UsageError {
            Log.usage.info("usage fetch failed: \(String(describing: error), privacy: .public)")
            usageError = error
            if usageFreshness == .signedOut, !signInNotified {
                signInNotified = true
                notifier.post(planner.signInNote())
            }
        } catch {
            Log.usage.info("usage fetch failed: network")
            usageError = .unavailable
        }
        return false
    }
}
