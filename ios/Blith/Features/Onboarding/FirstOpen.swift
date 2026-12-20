import BlithCore
import SwiftUI

// The steps of first open. Motion follows docs/DESIGN.md: one hero arrives first, the rest follows in
// short steps, insights resolve from blur, and Reduce Motion shows every final state at once.

// MARK: - Shared pieces

/// Fades and lifts a view into place after `delay`; with `blur`, it also sharpens, for sentences that
/// interpret. Reduce Motion shows it in place immediately.
private struct FirstOpenEntrance: ViewModifier {
    let shown: Bool
    let delay: Double
    let blur: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let visible = shown || reduceMotion
        content
            .opacity(visible ? 1 : 0)
            .offset(y: visible ? 0 : 14)
            .blur(radius: blur && !visible ? 10 : 0)
            .animation(reduceMotion ? nil : Motion.reveal.delay(delay), value: visible)
    }
}

extension View {
    fileprivate func firstOpenEntrance(_ shown: Bool, delay: Double = 0, blur: Bool = false) -> some View {
        modifier(FirstOpenEntrance(shown: shown, delay: delay, blur: blur))
    }
}

/// Scales down a little while pressed and settles back with a small bounce.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(Motion.press, value: configuration.isPressed)
    }
}

/// The one primary action at the bottom of each step.
struct FirstOpenPrimaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Typo.geist(17, .semibold, relativeTo: .headline))
                .frame(maxWidth: .infinity, minHeight: 30)
                .contentTransition(.opacity)
        }
        .glassButton(prominent: true)
        .controlSize(.large)
    }
}

/// Back, then a bar per setup step that fills as the person moves on.
struct SetupProgressBar: View {
    let current: Int
    let total: Int
    var backDisabled = false
    let back: () -> Void

    var body: some View {
        HStack(spacing: Space.m) {
            Button(action: back) {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Palette.ink)
            .disabled(backDisabled)
            .accessibilityLabel("Back")
            HStack(spacing: 6) {
                ForEach(1...max(total, 1), id: \.self) { i in
                    Capsule()
                        .fill(Palette.sunken)
                        .frame(height: 4)
                        .overlay(alignment: .leading) {
                            GeometryReader { g in
                                Capsule().fill(Palette.signal).frame(width: i <= current ? g.size.width : 0)
                            }
                        }
                        .clipShape(Capsule())
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Step \(current) of \(total)")
            Text("\(current) of \(total)")
                .font(Typo.eyebrow)
                .monospacedDigit()
                .foregroundStyle(Palette.tertiaryInk)
                .frame(width: 44, alignment: .trailing)
                .accessibilityHidden(true)
        }
        .padding(.trailing, Space.page)
    }
}

/// Title and subtitle at the top of a setup step.
struct FirstOpenHeader: View {
    let title: String
    let subtitle: String
    let shown: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text(title)
                .font(Typo.pageTitle)
                .foregroundStyle(Palette.ink)
                .firstOpenEntrance(shown)
            Text(subtitle)
                .font(Typo.body)
                .foregroundStyle(Palette.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
                .firstOpenEntrance(shown, delay: 0.05)
        }
        .padding(.top, Space.m)
    }
}

// MARK: - Welcome

/// The splash: the mark arrives in a soft glow with the wordmark, then moves into the corner as the
/// welcome builds around it. It plays once; coming back to this step shows the welcome directly.
struct WelcomeStep: View {
    @Binding var introDone: Bool
    let start: () -> Void
    @Namespace var mark
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var splashIn = false
    @State private var shown = false

    var body: some View {
        ZStack {
            if introDone { welcome } else { splash }
        }
        .task {
            if introDone || reduceMotion {
                introDone = true
                shown = true
                return
            }
            withAnimation(Motion.reveal) { splashIn = true }
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            withAnimation(Motion.reveal) { introDone = true }
            try? await Task.sleep(for: .milliseconds(120))
            shown = true
        }
    }

    var splash: some View {
        VStack(spacing: Space.xl) {
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [Palette.signal.opacity(0.35), Palette.signal.opacity(0)],
                                         center: .center, startRadius: 0, endRadius: 160))
                    .frame(width: 320, height: 320)
                    .scaleEffect(splashIn ? 1.1 : 0.4)
                    .opacity(splashIn ? 1 : 0)
                BrandMark()
                    .frame(width: 112, height: 112)
                    .matchedGeometryEffect(id: "mark", in: mark)
                    .scaleEffect(splashIn ? 1 : 0.82)
                    .opacity(splashIn ? 1 : 0)
            }
            .frame(height: 200)
            VStack(spacing: Space.s) {
                Text("Blith")
                    .font(Typo.geist(40, .semibold, relativeTo: .largeTitle))
                    .foregroundStyle(Palette.ink)
                Text("MEASURED AGAINST YOU")
                    .font(Typo.eyebrow)
                    .tracking(0.9)
                    .foregroundStyle(Palette.secondaryInk)
            }
            .opacity(splashIn ? 1 : 0)
            .offset(y: splashIn ? 0 : 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Blith")
    }

    var welcome: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) {
                    HStack(spacing: Space.m) {
                        BrandMark()
                            .frame(width: 56, height: 56)
                            .matchedGeometryEffect(id: "mark", in: mark)
                        Text("Blith")
                            .font(Typo.geist(22, .semibold, relativeTo: .title2))
                            .foregroundStyle(Palette.ink)
                            .firstOpenEntrance(shown)
                    }
                    UsualHero(play: shown)
                        .frame(height: 140)
                        .firstOpenEntrance(shown, delay: 0.05)
                    Text("Your body, measured against you.")
                        .font(Typo.display)
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .firstOpenEntrance(shown, delay: 0.35, blur: true)
                    Text("Blith turns your Apple Health history into daily readiness, sleep and load scores, overnight readings against your own usual and a 3D body map — every number explained with the evidence behind it.")
                        .font(Typo.body)
                        .foregroundStyle(Palette.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                        .firstOpenEntrance(shown, delay: 0.5)
                    VStack(alignment: .leading, spacing: Space.m) {
                        bullet("chart.line.uptrend.xyaxis", "Compared with you, not population averages", delay: 0.65)
                        bullet("info.circle", "Every insight shows its evidence", delay: 0.72)
                        bullet("lock.shield", "Your health history is stored on this iPhone", delay: 0.79)
                    }
                    .padding(.top, Space.xs)
                }
                .padding(.horizontal, Space.xxl)
                .padding(.top, Space.xl)
                .padding(.bottom, Space.l)
            }
            .scrollBounceBehavior(.basedOnSize)
            FirstOpenPrimaryButton(title: "Get started", action: start)
                .firstOpenEntrance(shown, delay: 0.9)
                .padding(.horizontal, Space.xxl)
                .padding(.bottom, Space.l)
        }
    }

    func bullet(_ symbol: String, _ text: String, delay: Double) -> some View {
        HStack(spacing: Space.m) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Palette.signal)
                .frame(width: 34, height: 34)
                .background(Palette.raised, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .accessibilityHidden(true)
            Text(text)
                .font(Typo.geist(15, .medium, relativeTo: .subheadline))
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .firstOpenEntrance(shown, delay: delay)
    }
}

/// The idea of Blith in one picture: a month of days falls into place, the usual range grows behind
/// them, and today lands inside it. An illustration with no numbers, hidden from VoiceOver.
struct UsualHero: View {
    let play: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Heights of 27 past days, as fractions of the drawing's height.
    private static let days: [CGFloat] = [0.40, 0.52, 0.47, 0.30, 0.55, 0.62, 0.71, 0.44, 0.50, 0.36,
                                          0.58, 0.49, 0.66, 0.74, 0.42, 0.53, 0.33, 0.57, 0.46, 0.63,
                                          0.69, 0.48, 0.39, 0.56, 0.51, 0.60, 0.45]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let on = play || reduceMotion
            let bandTop = h * 0.36, bandHeight = h * 0.30
            let plot = w - 18
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Palette.usualBand)
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Palette.signal.opacity(0.6), lineWidth: 1))
                    .frame(width: plot, height: bandHeight)
                    .scaleEffect(x: 1, y: on ? 1 : 0.02, anchor: .center)
                    .opacity(on ? 1 : 0)
                    .offset(y: bandTop)
                    .animation(anim(0.75), value: on)
                ForEach(Array(Self.days.enumerated()), id: \.offset) { i, v in
                    Circle()
                        .fill(Palette.signal)
                        .frame(width: 6, height: 6)
                        .position(x: 6 + CGFloat(i) * (plot - 18) / CGFloat(Self.days.count), y: h * (1 - v) - 6)
                        .opacity(on ? 0.85 : 0)
                        .offset(y: on ? 0 : -10)
                        .animation(anim(0.2 + Double(i) * 0.022), value: on)
                }
                Circle()
                    .fill(Palette.ink)
                    .frame(width: 13, height: 13)
                    .overlay(Circle().strokeBorder(Palette.canvas, lineWidth: 2.5))
                    .position(x: plot, y: bandTop + bandHeight / 2)
                    .offset(y: on ? 0 : -56)
                    .opacity(on ? 1 : 0)
                    .animation(reduceMotion ? nil : .spring(response: 0.55, dampingFraction: 0.55).delay(1.15), value: on)
                Text("YOUR USUAL")
                    .font(Typo.eyebrow)
                    .tracking(0.9)
                    .foregroundStyle(Palette.signal)
                    .offset(x: 8, y: bandTop - 18)
                    .opacity(on ? 1 : 0)
                    .animation(anim(1.0), value: on)
                Text("TODAY")
                    .font(Typo.eyebrow)
                    .tracking(0.9)
                    .foregroundStyle(Palette.ink)
                    .frame(width: plot + 9, alignment: .trailing)
                    .offset(y: h - 12)
                    .opacity(on ? 1 : 0)
                    .animation(anim(1.35), value: on)
            }
        }
        .accessibilityHidden(true)
    }

    func anim(_ delay: Double) -> Animation? {
        reduceMotion ? nil : Motion.snappy.delay(delay)
    }
}

// MARK: - Goals

struct GoalsStep: View {
    @Binding var goals: Set<UserGoal>
    let next: () -> Void
    @State private var shown = false

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            FirstOpenHeader(title: "What matters to you?",
                            subtitle: "Pick as many as you like. This shapes which patterns we bring up first.",
                            shown: shown)
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: Space.m), GridItem(.flexible(), spacing: Space.m)], spacing: Space.m) {
                    ForEach(Array(UserGoal.allCases.enumerated()), id: \.element) { index, goal in
                        chip(goal)
                            .firstOpenEntrance(shown, delay: 0.1 + Double(index) * 0.045)
                    }
                }
                .padding(.vertical, Space.xs)
            }
            .scrollBounceBehavior(.basedOnSize)
            FirstOpenPrimaryButton(title: goals.isEmpty ? "Skip" : "Continue", action: next)
        }
        .padding(.horizontal, Space.xxl)
        .padding(.bottom, Space.l)
        .onAppear { shown = true }
    }

    func chip(_ goal: UserGoal) -> some View {
        let selected = goals.contains(goal)
        return Button {
            if selected { goals.remove(goal) } else { goals.insert(goal) }
        } label: {
            VStack(alignment: .leading, spacing: Space.m) {
                HStack {
                    SignalGlyph(symbol: goal.symbol, tint: selected ? Palette.signal : Palette.secondaryInk, size: 36)
                    Spacer()
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 22))
                        .foregroundStyle(selected ? Palette.signal : Palette.quiet)
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.bounce, value: selected)
                }
                Text(goal.title)
                    .font(Typo.geist(16, .semibold, relativeTo: .headline))
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(Palette.ink)
            }
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .padding(Space.l)
            .background(selected ? Palette.usualBand : Palette.surface,
                        in: RoundedRectangle(cornerRadius: Radius.inner + 4, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.inner + 4, style: .continuous)
                .strokeBorder(selected ? Palette.signal : Palette.hairline, lineWidth: selected ? 1.5 : 1))
            .contentShape(RoundedRectangle(cornerRadius: Radius.inner + 4, style: .continuous))
            .animation(Motion.snappy, value: selected)
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: selected)
    }
}

// MARK: - Connect

struct ConnectStep: View {
    @Binding var categories: Set<HealthCategory>
    @Binding var connecting: Bool
    let connected: () -> Void
    let sample: () -> Void
    @Environment(AppModel.self) private var app
    @State private var shown = false

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            FirstOpenHeader(title: "Connect your health",
                            subtitle: "Your data lets Blith understand your patterns instead of giving generic advice. Choose what to share; you can change this any time in Settings.",
                            shown: shown)
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    VStack(spacing: 0) {
                        ForEach(Array(HealthCategory.allCases.enumerated()), id: \.element) { index, category in
                            if index > 0 { Divider().overlay(Palette.hairline) }
                            row(category)
                        }
                    }
                    .background(Palette.surface, in: RoundedRectangle(cornerRadius: Radius.card - 2, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Radius.card - 2, style: .continuous).strokeBorder(Palette.hairline, lineWidth: 1))
                    .firstOpenEntrance(shown, delay: 0.1)
                    HStack(alignment: .top, spacing: Space.s) {
                        Image(systemName: "lock.fill")
                            .font(.footnote)
                            .foregroundStyle(Palette.signal)
                            .accessibilityHidden(true)
                        Text("Blith only reads data. It never writes to Apple Health and never uses health data for advertising.")
                            .font(Typo.caption)
                            .foregroundStyle(Palette.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, Space.xs)
                    .firstOpenEntrance(shown, delay: 0.2)
                }
                .padding(.vertical, Space.xs)
            }
            .scrollBounceBehavior(.basedOnSize)
            if let error = app.errorMessage {
                Text(error).font(Typo.caption).foregroundStyle(Palette.heart)
            }
            VStack(spacing: Space.s) {
                if app.healthKitAvailable {
                    FirstOpenPrimaryButton(title: connecting ? "Connecting…" : (categories.isEmpty ? "Choose at least one" : "Connect Apple Health")) {
                        connecting = true
                        Task {
                            await app.connectAppleHealth(categories: categories)
                            connecting = false
                            if app.errorMessage == nil { connected() }
                        }
                    }
                    .disabled(categories.isEmpty || connecting)
                } else {
                    Text("Apple Health isn't available on this device.").font(Typo.caption).foregroundStyle(Palette.secondaryInk)
                }
                Button(action: sample) {
                    Text("Explore with sample data").frame(maxWidth: .infinity)
                }
                .glassButton()
                .controlSize(.large)
                .disabled(connecting)
            }
        }
        .padding(.horizontal, Space.xxl)
        .padding(.bottom, Space.l)
        .onAppear { shown = true }
        .sensoryFeedback(.selection, trigger: categories)
        .sensoryFeedback(.error, trigger: app.errorMessage) { _, new in new != nil }
    }

    func row(_ category: HealthCategory) -> some View {
        Toggle(isOn: Binding(get: { categories.contains(category) },
                             set: { on in if on { categories.insert(category) } else { categories.remove(category) } })) {
            HStack(spacing: Space.m) {
                Image(systemName: symbol(category))
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(tint(category))
                    .frame(width: 38, height: 38)
                    .background(Palette.raised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: Space.s) {
                        Text(category.title).font(Typo.geist(16, .semibold, relativeTo: .headline)).foregroundStyle(Palette.ink)
                        Text(category.isRecommended ? "RECOMMENDED" : "OPTIONAL")
                            .font(Typo.eyebrow)
                            .tracking(0.6)
                            .foregroundStyle(category.isRecommended ? Palette.signal : Palette.tertiaryInk)
                    }
                    Text(category.detail)
                        .font(Typo.caption)
                        .foregroundStyle(Palette.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .tint(Palette.signal)
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.m)
    }

    func symbol(_ category: HealthCategory) -> String {
        switch category {
        case .movement: "figure.walk"
        case .sleep: "moon.zzz"
        case .body: "figure.stand"
        case .heart: "heart"
        }
    }

    func tint(_ category: HealthCategory) -> Color {
        switch category {
        case .movement: Palette.cyan
        case .sleep: Palette.sleep
        case .body: Palette.secondaryInk
        case .heart: Palette.heart
        }
    }
}

// MARK: - Import

/// The real import, step by step: the sync engine's stages tick off, then the counts of what was
/// read appear. A breathing signal instead of a spinner.
struct ImportStep: View {
    let next: () -> Void
    @Environment(AppModel.self) private var app
    @State private var shown = false

    private let stages: [(SyncProgress.Stage, String)] = [
        (.connecting, "Connecting health data"),
        (.importingHistory, "Building your history"),
        (.analyzing, "Understanding your patterns"),
    ]

    var body: some View {
        let progress = app.importProgress
        let done = progress?.stage == .done
        let percent = Int(((progress?.fraction ?? 0) * 100).rounded())
        VStack(alignment: .leading, spacing: Space.l) {
            ZStack {
                SignalPulse(size: 240, tint: Palette.signal)
                    .accessibilityHidden(true)
                VStack(spacing: Space.xxs) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text("\(percent)")
                            .font(Typo.score(48))
                            .contentTransition(.numericText(value: Double(percent)))
                        Text("%").font(Typo.geist(20, relativeTo: .title3)).foregroundStyle(Palette.secondaryInk)
                    }
                    .foregroundStyle(Palette.ink)
                    Text(done ? "READ" : "READING")
                        .font(Typo.eyebrow)
                        .tracking(0.9)
                        .foregroundStyle(Palette.tertiaryInk)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Import \(percent) percent")
            }
            .frame(maxWidth: .infinity)
            .frame(height: 260)
            .padding(.top, Space.xl)
            .animation(Motion.snappy, value: percent)

            ZStack(alignment: .leading) {
                Text("Building your health history…").opacity(done ? 0 : 1)
                Text("Your history is in.").opacity(done ? 1 : 0)
            }
            .font(Typo.display)
            .foregroundStyle(Palette.ink)
            .animation(Motion.standard, value: done)

            VStack(alignment: .leading, spacing: Space.m) {
                ForEach(Array(stages.enumerated()), id: \.offset) { index, item in
                    stageRow(index: index, title: item.1, state: Self.stageState(item.0, current: progress?.stage))
                }
            }
            .accessibilityElement(children: .combine)

            if done { counts.transition(.opacity.combined(with: .move(edge: .bottom))) }

            if let error = app.errorMessage {
                Text(error).font(Typo.caption).foregroundStyle(Palette.heart)
                Button("Continue anyway") { app.finishOnboarding() }
                    .font(Typo.geist(15, .semibold, relativeTo: .subheadline))
            }
            Spacer(minLength: 0)
            if done {
                FirstOpenPrimaryButton(title: "See what we found", action: next)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .padding(.horizontal, Space.xxl)
        .padding(.bottom, Space.l)
        .animation(Motion.reveal, value: done)
        .sensoryFeedback(.success, trigger: done) { _, new in new }
        .sensoryFeedback(.error, trigger: app.errorMessage) { _, new in new != nil }
    }

    func stageRow(index: Int, title: String, state: Int) -> some View {
        HStack(spacing: Space.m) {
            ZStack {
                Circle()
                    .strokeBorder(state == 0 ? Palette.quiet : Palette.signal, lineWidth: 1.5)
                    .background(Circle().fill(state == 2 ? Palette.signal : (state == 1 ? Palette.usualBand : Color.clear)))
                if state == 2 {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Palette.canvas)
                        .transition(.scale.combined(with: .opacity))
                } else if state == 1 {
                    Circle().fill(Palette.signal).frame(width: 8, height: 8)
                } else {
                    Text("\(index + 1)").font(Typo.geist(13, .semibold, relativeTo: .footnote)).foregroundStyle(Palette.tertiaryInk)
                }
            }
            .frame(width: 30, height: 30)
            Text(title)
                .font(Typo.geist(16, .medium, relativeTo: .body))
                .foregroundStyle(state == 0 ? Palette.tertiaryInk : Palette.ink)
        }
        .animation(Motion.snappy, value: state)
    }

    @ViewBuilder
    var counts: some View {
        let h = app.history
        let steps = h?.daily[.steps]?.count ?? 0
        let nights = h?.sleepNights.count ?? 0
        let heart = max(h?.daily[.hrv]?.count ?? 0, h?.daily[.restingHeartRate]?.count ?? 0)
        HStack(spacing: Space.s) {
            countChip(steps > 0 ? "\(Fmt.int(Double(steps))) days of steps" : "No steps yet")
            countChip(nights > 0 ? "\(Fmt.int(Double(nights))) nights of sleep" : "No sleep yet")
            countChip(heart > 0 ? "\(Fmt.int(Double(heart))) nights of heart data" : "Heart data: none yet", dashed: heart == 0)
        }
        .accessibilityElement(children: .combine)
    }

    func countChip(_ text: String, dashed: Bool = false) -> some View {
        Text(text)
            .font(Typo.geist(13, .medium, relativeTo: .footnote))
            .foregroundStyle(Palette.secondaryInk)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, Space.s + 2)
            .padding(.vertical, Space.xs + 2)
            .background(Capsule().fill(dashed ? Color.clear : Palette.raised))
            .overlay(Capsule().strokeBorder(Palette.quiet, style: StrokeStyle(lineWidth: 1, dash: dashed ? [3, 3] : [])))
    }

    /// 0 = pending, 1 = active, 2 = done.
    static func stageState(_ stage: SyncProgress.Stage, current: SyncProgress.Stage?) -> Int {
        guard let current else { return stage == .connecting ? 1 : 0 }
        let order: [SyncProgress.Stage: Int] = [.connecting: 0, .importingRecent: 1, .importingHistory: 1, .analyzing: 2, .done: 3]
        let s = order[stage] ?? 0, c = order[current] ?? 0
        return c > s ? 2 : (c == s ? 1 : 0)
    }
}

// MARK: - Reveal

/// The end of first open is about the person: what Blith already knows from their history, and
/// what it is still learning. Every value comes from the snapshot; what's missing says so.
struct RevealStep: View {
    let finish: () -> Void
    @Environment(AppModel.self) private var app
    @State private var shown = false
    @State private var counted: Double = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    HStack {
                        Eyebrow(text: fromLine, color: Palette.signal)
                        Spacer(minLength: Space.s)
                        if app.isDemo {
                            Text("SAMPLE DATA")
                                .font(Typo.eyebrow)
                                .tracking(0.9)
                                .foregroundStyle(Palette.secondaryInk)
                                .padding(.horizontal, Space.s + 2)
                                .padding(.vertical, Space.xs + 2)
                                .overlay(Capsule().strokeBorder(Palette.quiet, style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                        }
                    }
                    .firstOpenEntrance(shown)
                    Text("Here's your usual.")
                        .font(Typo.display)
                        .foregroundStyle(Palette.ink)
                        .firstOpenEntrance(shown, delay: 0.08, blur: true)
                        .padding(.bottom, Space.xs)
                    if let s = app.snapshot {
                        movement(s).firstOpenEntrance(shown, delay: 0.25, blur: true)
                        sleep(s).firstOpenEntrance(shown, delay: 0.42, blur: true)
                        readiness(s).firstOpenEntrance(shown, delay: 0.59, blur: true)
                    } else {
                        Text("Blith couldn't read enough yet. Today will fill in as Apple Health data arrives.")
                            .font(Typo.body)
                            .foregroundStyle(Palette.secondaryInk)
                            .firstOpenEntrance(shown, delay: 0.25)
                    }
                }
                .padding(.horizontal, Space.xxl)
                .padding(.top, Space.xl)
                .padding(.bottom, Space.l)
            }
            .scrollBounceBehavior(.basedOnSize)
            FirstOpenPrimaryButton(title: "Open Today", action: finish)
                .firstOpenEntrance(shown, delay: 0.85)
                .padding(.horizontal, Space.xxl)
                .padding(.bottom, Space.l)
        }
        .onAppear {
            shown = true
            if let value = busiestMedian {
                withAnimation(Motion.reveal.delay(0.5)) { counted = value }
            }
        }
    }

    var fromLine: String {
        if app.isDemo { return "From sample history" }
        let days = app.history?.daily[.steps]?.count ?? 0
        return days > 0 ? "From \(Fmt.int(Double(days))) days of your history" : "From your Apple Health"
    }

    var busiestMedian: Double? {
        guard let p = app.snapshot?.weekdayPattern, let b = p.busiest, p.medians.indices.contains(b - 1) else { return nil }
        return p.medians[b - 1]
    }

    // MARK: Cards

    func cardHead(_ title: String, color: Color = Palette.secondaryInk, ready: Bool, pending: String) -> some View {
        HStack {
            Eyebrow(text: title, color: color)
            Spacer(minLength: Space.s)
            if ready {
                StatusLabel(symbol: "checkmark.circle", text: "Ready today", color: Palette.signal)
            } else {
                StatusLabel(symbol: Palette.bandSymbol(nil), text: pending, color: Palette.secondaryInk)
            }
        }
    }

    @ViewBuilder
    func movement(_ s: HealthSnapshot) -> some View {
        let p = s.weekdayPattern
        let symbols = Calendar.current.shortWeekdaySymbols
        let plural = Calendar.current.weekdaySymbols.map { $0 + "s" }
        VStack(alignment: .leading, spacing: Space.m) {
            cardHead("Movement", ready: busiestMedian != nil, pending: "Learning your week")
            if let busiest = p.busiest, busiestMedian != nil {
                HStack(alignment: .bottom, spacing: Space.l) {
                    VStack(alignment: .leading, spacing: Space.xxs) {
                        Text(Fmt.int(counted))
                            .font(Typo.score(40))
                            .foregroundStyle(Palette.ink)
                            .contentTransition(.numericText(value: counted))
                        Text("steps on a usual \(symbols[busiest - 1])")
                            .font(Typo.caption)
                            .foregroundStyle(Palette.secondaryInk)
                    }
                    .layoutPriority(1)
                    WeekBars(medians: p.medians, highlight: busiest - 1, play: shown)
                        .frame(height: 78)
                }
                if let quietest = p.quietest, quietest != busiest {
                    Text("Most on \(plural[busiest - 1]), least on \(plural[quietest - 1]).")
                        .font(Typo.storySmall)
                        .foregroundStyle(Palette.ink)
                }
            } else {
                Text("Blith needs at least three of each weekday to know your usual week. Today already compares you with your recent days.")
                    .font(Typo.geist(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card(padding: Space.l)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    func sleep(_ s: HealthSnapshot) -> some View {
        let points = SleepAnalytics.timing(s.ctx, nights: 28)
        let bed = points.count >= 5 ? Stats.median(points.map(\.bedMinutes)) : nil
        let wake = points.count >= 5 ? Stats.median(points.map(\.wakeMinutes)) : nil
        VStack(alignment: .leading, spacing: Space.s) {
            cardHead("Sleep", color: Palette.sleep, ready: bed != nil && wake != nil, pending: "Needs a few nights")
            if let bed, let wake {
                Text("Usually asleep around \(SleepAnalytics.clock(bed)) and up around \(SleepAnalytics.clock(wake)).")
                    .font(Typo.story)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(points.isEmpty ? "No sleep in Apple Health yet. Sleep with your Watch, or turn on Sleep Schedule, and Blith learns your nights."
                                    : "Blith needs five nights of sleep to know your usual bedtime.")
                    .font(Typo.geist(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card(padding: Space.l)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    func readiness(_ s: HealthSnapshot) -> some View {
        let r = s.readiness
        let total = ScoreEngine.calibrationDays
        let nights = min(max(r.calibrationDays, 0), total)
        VStack(alignment: .leading, spacing: Space.m) {
            if let score = r.score {
                cardHead("Readiness", ready: true, pending: "")
                HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                    Text("\(score)").font(Typo.score(40)).foregroundStyle(Palette.ink)
                    Text("out of 100").font(Typo.caption).foregroundStyle(Palette.secondaryInk)
                }
            } else {
                cardHead("Readiness", ready: false, pending: nights > 0 ? "Learning your usual" : "Starts with your Watch")
                SegmentedProgress(total: total, done: nights, color: Palette.signal)
                Text(nights > 0
                     ? "Night \(nights) of \(total). Keep wearing your Watch to bed; your first score arrives the morning after night \(total)."
                     : "Wear your Apple Watch to bed. After \(total) nights of heart data, your first score arrives in the morning.")
                    .font(Typo.geist(15, relativeTo: .subheadline))
                    .foregroundStyle(Palette.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card(padding: Space.l)
        .accessibilityElement(children: .combine)
    }
}

/// Usual steps by weekday, from zero, in the calendar's week order. A weekday without enough days
/// shows as an outline stub, never as zero.
struct WeekBars: View {
    /// Medians by weekday, index 0 = Sunday.
    let medians: [Double?]
    let highlight: Int
    let play: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let order = (0..<7).map { (Calendar.current.firstWeekday - 1 + $0) % 7 }
        let top = max(medians.compactMap { $0 }.max() ?? 1, 1)
        let symbols = Calendar.current.veryShortWeekdaySymbols
        let on = play || reduceMotion
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(order.enumerated()), id: \.offset) { position, day in
                let value = medians.indices.contains(day) ? medians[day] : nil
                VStack(spacing: Space.xs) {
                    GeometryReader { g in
                        VStack {
                            Spacer(minLength: 0)
                            if let value {
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(day == highlight ? Palette.ink : Palette.cyan)
                                    .frame(height: on ? max(3, g.size.height * CGFloat(value / top)) : 0)
                            } else {
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .strokeBorder(Palette.quiet, style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                                    .frame(height: 6)
                            }
                        }
                    }
                    Text(symbols[day])
                        .font(Typo.eyebrow)
                        .foregroundStyle(day == highlight ? Palette.ink : Palette.tertiaryInk)
                }
                .animation(reduceMotion ? nil : Motion.reveal.delay(0.5 + Double(position) * 0.055), value: on)
            }
        }
        .accessibilityHidden(true)
    }
}
