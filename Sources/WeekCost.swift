import Foundation

/// Learns how much of the weekly limit one session takes, from consecutive usage readings.
/// Both percentages grow with the same use, so their ratio is the week's share of a session.
/// Older readings fade out, so the value follows a change of plan.
struct WeekCost: Equatable {
    /// Decayed sums of the growth seen, in percentage points.
    private(set) var week: Double
    private(set) var session: Double

    /// Session percentage points needed before the ratio is trusted: half a session.
    static let minimumSession: Double = 50
    /// Readings lose half their weight after this many session points (five sessions).
    static let halfLife: Double = 500
    /// Without a learned ratio, the week is shown from this percentage.
    static let fallbackPercent: Double = 90

    init(week: Double = 0, session: Double = 0) {
        self.week = max(week, 0)
        self.session = max(session, 0)
    }

    /// Weekly percentage points that one full session (0 to 100%) uses, once enough is seen.
    var perSession: Double? {
        session >= Self.minimumSession ? week / session * 100 : nil
    }

    /// Adds the growth between two readings, if neither window reset in between.
    mutating func learn(from old: Usage, to new: Usage) {
        guard let os = old.session, let ns = new.session, let ow = old.week, let nw = new.week,
              os.resetsAt == ns.resetsAt, ow.resetsAt == nw.resetsAt else { return }
        let ds = ns.percent - os.percent
        let dw = nw.percent - ow.percent
        guard ds > 0, dw >= 0 else { return }
        let fade = pow(0.5, ds / Self.halfLife)
        week = week * fade + dw
        session = session * fade + ds
    }

    /// The weekly limit runs out before the session does: what is left of the week is less than
    /// what the rest of this session would take. Before a ratio is learned: from 90% weekly usage.
    func weekComesFirst(week w: Double, session s: Double?) -> Bool {
        guard w < 100 else { return false }
        guard let perSession, let s else { return w >= Self.fallbackPercent }
        return 100 - w < (100 - s) / 100 * perSession
    }
}
