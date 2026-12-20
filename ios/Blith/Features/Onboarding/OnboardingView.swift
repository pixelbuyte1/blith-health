import BlithCore
import SwiftUI

/// First open: the brand mark settles into the welcome, then goals, optional details, the Health
/// connection, a live import and a reveal of the person's own usual, then Today.
struct OnboardingView: View {
    enum Step: Int {
        case welcome, goals, details, connect, importing, reveal

        /// Position in the setup bar (goals, details, connect); nil where the bar is hidden.
        var barIndex: Int? {
            switch self {
            case .goals: 1
            case .details: 2
            case .connect: 3
            default: nil
            }
        }
    }

    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step: Step = .welcome
    @State private var forward = true
    @State private var introDone = false
    @State private var goals: Set<UserGoal> = []
    @State private var categories: Set<HealthCategory> = [.movement, .sleep, .body, .heart]
    @State private var connecting = false

    var body: some View {
        ZStack {
            Color.clear.blithBackground(wash: Palette.signal.opacity(0.2))
            VStack(spacing: 0) {
                if let index = step.barIndex {
                    SetupProgressBar(current: index, total: 3, backDisabled: connecting) { go(back: true) }
                        .padding(.horizontal, Space.s)
                        .padding(.top, Space.xs)
                        .transition(.opacity)
                }
                Group {
                    switch step {
                    case .welcome:
                        WelcomeStep(introDone: $introDone) { go(to: .goals) }
                    case .goals:
                        GoalsStep(goals: $goals) {
                            app.profile.goals = goals
                            go(to: .details)
                        }
                    case .details:
                        ProfileSetupStep(goals: goals) { go(to: .connect) }
                    case .connect:
                        ConnectStep(categories: $categories, connecting: $connecting,
                                    connected: { go(to: .importing) },
                                    sample: {
                                        app.errorMessage = nil
                                        go(to: .importing)
                                        Task { await app.useDemo(.balanced) }
                                    })
                    case .importing:
                        ImportStep { go(to: .reveal) }
                    case .reveal:
                        RevealStep { app.finishOnboarding() }
                    }
                }
                .transition(.asymmetric(insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                                        removal: .opacity))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .animation(Motion.respecting(reduceMotion), value: step)
    }

    func go(to next: Step) {
        forward = true
        step = next
    }

    func go(back: Bool) {
        guard !connecting, let previous = Step(rawValue: step.rawValue - 1) else { return }
        forward = false
        step = previous
    }
}

/// Only what the product uses: a name for the greeting, units, optional goals.
struct ProfileSetupStep: View {
    let goals: Set<UserGoal>
    let done: () -> Void
    @Environment(AppModel.self) private var app
    @State private var name = ""
    @State private var hasStepGoal = false
    @State private var stepGoal = 8000
    @State private var goalWeight = ""

    var body: some View {
        @Bindable var app = app
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.s) {
                Text("A few optional details").font(Typo.pageTitle).foregroundStyle(Palette.ink)
                Text("All of this is optional and stays on your iPhone.").font(Typo.body).foregroundStyle(Palette.secondaryInk)
            }
            .padding(.top, Space.xl)
            Form {
                Section("What should we call you?") {
                    TextField("Name (optional)", text: $name)
                        .textContentType(.givenName)
                }
                Section("Units") {
                    Picker("Units", selection: $app.profile.units) {
                        Text("Metric (kg, km)").tag(UnitSystem.metric)
                        Text("Imperial (lb, mi)").tag(UnitSystem.imperial)
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    Toggle("Daily step goal", isOn: $hasStepGoal)
                    if hasStepGoal {
                        Stepper("\(Fmt.int(Double(stepGoal))) steps", value: $stepGoal, in: 2000...25000, step: 500)
                    }
                } footer: {
                    Text("Without a goal, Blith measures consistency against your own recent normal.")
                }
                if goals.contains(.weightManagement) {
                    Section("Goal weight (optional)") {
                        TextField(app.profile.units == .metric ? "kg" : "lb", text: $goalWeight)
                            .keyboardType(.decimalPad)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            Button {
                var p = app.profile
                p.name = name.trimmingCharacters(in: .whitespaces)
                p.dailyStepGoal = hasStepGoal ? stepGoal : nil
                if let v = Double(goalWeight.replacingOccurrences(of: ",", with: ".")), v > 20 {
                    p.goalWeightKg = p.units == .metric ? v : v / 2.204_622_6
                }
                app.profile = p
                app.profileChanged()
                done()
            } label: {
                Text("Continue").font(Typo.geist(17, .semibold, relativeTo: .headline)).frame(maxWidth: .infinity, minHeight: 30)
            }
            .glassButton(prominent: true)
            .controlSize(.large)
        }
        .padding(Space.xxl)
    }
}

/// Honest import progress, driven by the sync engine's real stages.
struct ImportProgressView: View {
    @Environment(AppModel.self) private var app

    var stages: [(SyncProgress.Stage, String)] {
        [(.connecting, "Connecting health data"), (.importingHistory, "Building your history"), (.analyzing, "Understanding your patterns")]
    }

    var body: some View {
        let current = app.importProgress
        VStack(alignment: .leading, spacing: Space.xl) {
            Spacer()
            ZStack {
                SignalPulse(size: 150, tint: Palette.signal)
                ScoreDial(fraction: current?.fraction ?? 0.02, valueText: "\(Int(((current?.fraction ?? 0) * 100).rounded()))", unit: "%",
                          label: "Importing", color: Palette.signal, size: 120)
            }
            Text("Building your health history…").font(Typo.display).foregroundStyle(Palette.ink)
            VStack(alignment: .leading, spacing: Space.l) {
                ForEach(Array(stages.enumerated()), id: \.offset) { index, item in
                    let state = stageState(item.0, current: current?.stage)
                    HStack(spacing: Space.m) {
                        ZStack {
                            Circle().fill(state == 2 ? Palette.accent : Palette.accentSoft).frame(width: 28, height: 28)
                            if state == 2 {
                                Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(.white)
                            } else if state == 1 {
                                ProgressView().controlSize(.small)
                            } else {
                                Text("\(index + 1)").font(.caption.weight(.bold)).foregroundStyle(Palette.accent)
                            }
                        }
                        Text(item.1).font(Typo.geist(17, .semibold, relativeTo: .headline)).foregroundStyle(state == 0 ? .secondary : .primary)
                    }
                }
            }
            if let current {
                ProgressView(value: current.fraction).tint(Palette.accent)
                Text(current.detail).font(Typo.caption).foregroundStyle(Palette.secondaryInk)
            }
            if let error = app.errorMessage {
                Text(error).font(Typo.caption).foregroundStyle(.red)
                Button("Continue anyway") { app.phase = .ready }
            }
            Spacer()
        }
        .padding(Space.xxl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.background.ignoresSafeArea())
    }

    /// 0 = pending, 1 = active, 2 = done
    func stageState(_ stage: SyncProgress.Stage, current: SyncProgress.Stage?) -> Int {
        guard let current else { return 0 }
        let order: [SyncProgress.Stage: Int] = [.connecting: 0, .importingRecent: 1, .importingHistory: 1, .analyzing: 2, .done: 3]
        let s = order[stage] ?? 0, c = order[current] ?? 0
        return c > s ? 2 : (c == s ? 1 : 0)
    }
}

/// The app mark drawn natively (matches the app icon).
struct BrandMark: View {
    /// The app icon ("Horizon"), shown in-app at any size.
    var body: some View {
        GeometryReader { geo in
            Image("BrandMark")
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: geo.size.width * 0.225, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: geo.size.width * 0.225, style: .continuous).strokeBorder(Palette.hairline, lineWidth: 1))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
