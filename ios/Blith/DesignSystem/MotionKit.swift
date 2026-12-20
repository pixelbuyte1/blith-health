import BlithCore
import SwiftUI

// Motion and feel, from the "Motion, haptics and the human side" board (Blith Redesign 2): press
// feedback on every tappable card, big numerals that count up, a screen's cards rising in one after
// another with the hero first, interpreting sentences that resolve from blur, and charts that build
// left to right. Big entrances happen once: the first visit of the day to a screen plays its
// entrance; after that the screen simply appears. Reduce Motion turns every one of these into an
// instant state change, and scripted CI launches skip them so a screenshot never catches a
// half-faded card.

/// Whether a screen's entrance plays: the first visit of the day to that screen on this iPhone,
/// never in a scripted CI launch. Asking claims it; screens ask through an `EntranceToken`.
@MainActor
enum Entrance {
    static func claim(_ screen: String) -> Bool {
        guard !LaunchOptions.isScripted else { return false }
        let day = LocalDate(AppClock.now(), calendar: .current).description
        let key = "blith.entrance.\(screen)"
        let defaults = UserDefaults.standard
        guard defaults.string(forKey: key) != day else { return false }
        defaults.set(day, forKey: key)
        return true
    }
}

/// A screen's entrance, claimed the first time its body reads `play`, not when the view struct is
/// made (SwiftUI makes those more often than it shows the screen). Keep it in `@State`.
@MainActor
final class EntranceToken {
    private let screen: String
    private var claimed: Bool?

    init(_ screen: String) { self.screen = screen }

    var play: Bool {
        if let claimed { return claimed }
        let value = Entrance.claim(screen)
        claimed = value
        return value
    }
}

/// Press feedback for a tappable card or row: down to 0.97 and back with a small bounce
/// (`Motion.press`). With Reduce Motion it dims a touch instead of moving. A tap is already
/// feedback, so there is no haptic here.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PressBody(label: configuration.label, isPressed: configuration.isPressed)
    }

    private struct PressBody: View {
        let label: ButtonStyleConfiguration.Label
        let isPressed: Bool
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            label
                .scaleEffect(isPressed && !reduceMotion ? 0.97 : 1)
                .opacity(isPressed && reduceMotion ? 0.82 : 1)
                .animation(reduceMotion ? nil : Motion.press, value: isPressed)
        }
    }
}

extension ButtonStyle where Self == PressStyle {
    /// Press feedback for a tappable card or row.
    static var press: PressStyle { PressStyle() }
}

/// A big whole number that counts up from zero the first time it appears, its digits rolling
/// (`Motion.count`). Later changes roll from the old value. Reduce Motion shows the final value.
/// Font and colour come from the caller.
struct CountUpText: View {
    let value: Int
    /// Whether this appearance counts up (`Entrance`); otherwise the number simply shows.
    let play: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Int?

    var body: some View {
        let current = shown ?? (play && !reduceMotion ? 0 : value)
        Text("\(current)")
            .contentTransition(.numericText(value: Double(current)))
            .onAppear {
                guard shown == nil else { return }
                if play && !reduceMotion {
                    withAnimation(Motion.count.delay(Motion.step * 2)) { shown = value }
                } else {
                    shown = value
                }
            }
            .onChange(of: value) { _, new in
                withAnimation(Motion.respecting(reduceMotion)) { shown = new }
            }
    }
}

/// One step of a screen's entrance: it rises 14 pt and fades in, `index` steps after the hero.
private struct Rise: ViewModifier {
    let index: Int
    let play: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        let hidden = play && !reduceMotion && !shown
        content
            .opacity(hidden ? 0 : 1)
            .offset(y: hidden ? 14 : 0)
            .onAppear {
                guard !shown else { return }
                if play && !reduceMotion {
                    withAnimation(Motion.reveal.delay(Motion.step * Double(index))) { shown = true }
                } else {
                    shown = true
                }
            }
    }
}

/// A sentence that interprets the data sharpens into place, like understanding arriving.
private struct Resolve: ViewModifier {
    let index: Int
    let play: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        let hidden = play && !reduceMotion && !shown
        content
            .blur(radius: hidden ? 10 : 0)
            .opacity(hidden ? 0 : 1)
            .onAppear {
                guard !shown else { return }
                if play && !reduceMotion {
                    withAnimation(Motion.reveal.delay(Motion.step * Double(index) + 0.2)) { shown = true }
                } else {
                    shown = true
                }
            }
    }
}

/// A chart builds the way time reads: a mask grows from its first day to today.
private struct BuildIn: ViewModifier {
    let play: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: CGFloat = 0
    @State private var started = false

    func body(content: Content) -> some View {
        let animate = play && !reduceMotion
        content
            .mask(alignment: .leading) {
                GeometryReader { g in
                    Rectangle().frame(width: animate ? g.size.width * progress : g.size.width)
                }
            }
            .onAppear {
                guard animate, !started else { return }
                started = true
                withAnimation(Motion.reveal.delay(Motion.step * 3)) { progress = 1 }
            }
    }
}

extension View {
    /// One step of a screen's entrance, `index` steps after its hero (0). Plays when `play`.
    func riseIn(_ index: Int, play: Bool) -> some View {
        modifier(Rise(index: index, play: play))
    }

    /// An interpreting sentence that resolves from blur, `index` steps into the entrance.
    func resolveIn(_ index: Int = 0, play: Bool) -> some View {
        modifier(Resolve(index: index, play: play))
    }

    /// A chart that builds left to right when it first appears.
    func buildIn(play: Bool) -> some View {
        modifier(BuildIn(play: play))
    }
}

/// A tick that draws itself in when `drawn` turns on (`Motion.snappy`), and undraws when it turns
/// off. The colour comes from the caller's foreground style. Reduce Motion shows it at once.
struct DrawnCheck: View {
    let drawn: Bool
    var lineWidth: CGFloat = 2.2
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        CheckShape()
            .trim(from: 0, to: drawn ? 1 : 0)
            .stroke(style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            .animation(reduceMotion ? nil : Motion.snappy, value: drawn)
            .accessibilityHidden(true)
    }
}

private struct CheckShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + rect.width * 0.16, y: rect.minY + rect.height * 0.54))
        p.addLine(to: CGPoint(x: rect.minX + rect.width * 0.41, y: rect.minY + rect.height * 0.78))
        p.addLine(to: CGPoint(x: rect.minX + rect.width * 0.86, y: rect.minY + rect.height * 0.26))
        return p
    }
}
