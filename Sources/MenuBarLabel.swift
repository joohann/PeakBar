import SwiftUI

/// What sits in the menu bar itself: the coloured dot plus optional short text,
/// e.g. "42% · Peak 2h 15m". The percentage is always the session; from 75% weekly usage an arc
/// around the dot shows the week, and during a Claude disruption a yellow caution triangle stands
/// before the dot. Once the weekly limit is used up, a red cross replaces the dot and the text
/// becomes a countdown to the weekly reset, e.g. "2d 14h".
struct MenuBarLabel: View {
    @ObservedObject var model: StatusModel
    let l: Localizing

    var body: some View {
        HStack(spacing: 4) {
            Image(nsImage: MenuBarIcon.image(for: model.indicator, week: model.weekArc,
                                             caution: model.showsIncidentInMenuBar,
                                             full: model.weekFullUntil != nil))
            if !text.isEmpty {
                Text(text).monospacedDigit()
            }
        }
    }

    private var text: String {
        let s = model.settings
        if let reset = model.weekFullUntil {
            guard s.showMenuBarUsage || s.showMenuBarText else { return "" }
            return Formatters.duration(from: model.now, to: reset)
        }
        var parts: [String] = []
        if s.showMenuBarUsage, let session = model.usage?.session {
            parts.append(Formatters.percent(session.percent))
        }
        if s.showMenuBarText, model.peak.isPeak || !s.peakTextOnlyDuringPeak {
            parts.append(model.peak.isPeak
                ? l.t("bar.peak", Formatters.duration(from: model.now, to: model.peak.nextChange))
                : l.t("bar.offpeak"))
        }
        return parts.joined(separator: " · ")
    }
}
