import AppIntents
import Observation

/// One press of the Action button, or a word to Siri. A second one ends the call.
/// It starts whichever AI its owner picked. Saved shortcuts keep the type's name.
struct StartSkydive: AppIntent {
    static let title: LocalizedStringResource = "Start a Call"
    static let description = IntentDescription("Starts a call from the app you’re in. During a call, it ends the call.")
    /// Only unfinished setup brings the app to the front.
    static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }
    static var allowedExecutionTargets: IntentExecutionTargets { .main }
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor func perform() async throws -> some IntentResult {
        guard try await !ControlHost.toggle() else { return .result() }
        if systemContext.currentMode.canContinueInForeground { try await continueInForeground(alwaysConfirm: false) }
        CallRequest.shared.ask()
        return .result()
    }
}

/// The whole request in one sentence to Siri: “Ask Mobile Dive to find the
/// restaurant Sam texted me.” As a tool, Siri AI fills in the request from that
/// sentence. As a shortcut, Siri asks for it. It never ends a call.
struct AskSkydive: AppIntent {
    static let title: LocalizedStringResource = "Ask for Something"
    static let description = IntentDescription("Starts a call from the app you’re in and passes on what you asked for, once you have approved sharing. During a call, it passes it on right away.")
    static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }
    static var allowedExecutionTargets: IntentExecutionTargets { .main }
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Request",
               description: "What to do on this iPhone, in the owner’s own words and unchanged. For example: Find the restaurant Sam texted me and get directions.",
               inputOptions: String.IntentInputOptions(multiline: true),
               requestValueDialog: "What should it do?")
    var request: String

    @MainActor func perform() async throws -> some IntentResult {
        guard let words = Errand.clean(request) else {
            throw $request.needsValueError("What should it do, in a sentence or two?")
        }
        guard try await !ControlHost.ask(words) else { return .result() }
        if systemContext.currentMode.canContinueInForeground { try await continueInForeground(alwaysConfirm: false) }
        CallRequest.shared.ask(.start)
        return .result()
    }
}

// From iOS 27.3, Siri AI calls both as tools. Both, because it stops using an
// app's App Shortcuts once the app has any tool. The conformance is all that
// `@AppIntent(.tool)` adds, and that macro can't be used while the app still
// runs on iOS 27.0.
@available(iOS 27.3, macOS 27.3, *)
extension StartSkydive: ToolIntent {}
@available(iOS 27.3, macOS 27.3, *)
extension AskSkydive: ToolIntent {}

#if os(iOS)
// The same start as the button in Control Center.
extension StartSkydive: AudioRecordingIntent, AudioPlaybackIntent, LiveActivityIntent {}
extension AskSkydive: AudioRecordingIntent, AudioPlaybackIntent, LiveActivityIntent {}
#endif

struct DiveShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartSkydive(),
            phrases: ["Start \(.applicationName)", "Start a call with \(.applicationName)", "Talk to \(.applicationName)"],
            shortTitle: "Start a Call",
            systemImageName: "mic.fill")
        AppShortcut(
            intent: AskSkydive(),
            phrases: ["Ask \(.applicationName)", "Ask \(.applicationName) to do something", "Tell \(.applicationName) what to do"],
            shortTitle: "Ask for Something",
            systemImageName: "text.bubble.fill")
    }
    static let shortcutTileColor: ShortcutTileColor = .navy
}

/// Carries a press to the home screen, which may still be opening.
@MainActor @Observable final class CallRequest {
    enum Action { case toggle, start }
    static let shared = CallRequest()
    private(set) var asked: ContinuousClock.Instant?
    private var action: Action = .toggle
    func ask(_ action: Action = .toggle) {
        self.action = action
        asked = .now
    }
    /// Consume each request once, ignoring stale presses.
    func take() -> Action? {
        defer { asked = nil }
        guard let asked, .now - asked < .seconds(10) else { return nil }
        return action
    }
}
