import AppIntents
import Foundation

@MainActor enum ControlHost {
    static var presses=[CallDestination]()
    static func press(_ target:CallDestination) async throws { presses.append(target) }
    static var ready=false
    static func toggle() async throws -> Bool { ready }
    static var asked=[String]()
    static func ask(_ words:String) async throws -> Bool { asked.append(words); return ready }
}

/// Dispatch the same actions as WidgetKit without opening a call or
/// querying any real account, device, or shared Keychain state.
@main struct CallControlChecks {
    @MainActor static func main() async throws {
        let requests = CallRequest.shared
        let suite = "control-test-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(ControlVPN.maySwitch(in: defaults))
        precondition(defaults.object(forKey: ControlVPN.key) == nil)
        defaults.set(false,forKey: ControlVPN.key)
        precondition(!ControlVPN.maySwitch(in: UserDefaults(suiteName: suite)!))
        defaults.set(true,forKey: ControlVPN.key)
        precondition(ControlVPN.maySwitch(in: defaults))
        precondition(requests.take() == nil)
        precondition(DiveControlIntent.supportedModes == .background)
        precondition(DiveControlIntent.allowedExecutionTargets == .main)
        _ = try await DiveControlIntent(.start).perform()
        _ = try await DiveControlIntent(.stop).perform()
        _ = try await DiveControlIntent(.stop).perform()
        _ = try await DiveControlIntent(.refresh).perform()
        precondition(ControlHost.presses == [.start,.stop,.stop,.refresh] && requests.take() == nil)
        await checkControlSync()
        requests.ask(.start)
        precondition(requests.take() == .start && requests.take() == nil)
        _ = try await StartSkydive().perform()
        precondition(requests.take() == .toggle && requests.take() == nil)
        // Once setup is done, the call starts or ends without opening the app.
        ControlHost.ready=true
        _ = try await StartSkydive().perform()
        precondition(requests.take() == nil)
        try await checkAsking()
        var gate=ControlFrontGate()
        let own=ProcessInfo.processInfo.processIdentifier
        let one:Int32=own == 17 ? 21:17, two:Int32=own == 18 ? 22:18
        for invalid:Int32? in [nil,0,-1,own] {
            precondition(gate.sample(invalid,at:0) == nil && gate.sample(invalid,at:1) == nil)
        }
        precondition(gate.sample(one,at:2) == nil)
        precondition(gate.sample(two,at:2.4) == nil)
        precondition(gate.sample(nil,at:2.7) == nil)
        precondition(gate.sample(two,at:3) == nil)
        precondition(gate.sample(two,at:3.2) == nil)
        precondition(gate.sample(two,at:3.3) == two)
        precondition(gate.sample(two,at:3.4) == two)
        precondition(gate.sample(two,at:3.8) == nil) // Signaling stopped producing timely samples.
        precondition(gate.sample(one,at:4) == nil)
        precondition(gate.sample(one,at:4.1) == nil)
        precondition(gate.sample(one,at:4.2) == nil)
        precondition(gate.sample(one,at:4.3) == one)
        precondition(gate.sample(own,at:4.31) == nil)
        precondition(gate.sample(one,at:4.32) == nil)
        print("PASS background button, explicit stop, original shortcut and stable foreground")
    }

    /// A request through Siri reaches the call as its owner said it, opens the
    /// app only when it has to and never toggles. Nothing empty or cut short
    /// is passed on.
    @MainActor static func checkAsking() async throws {
        let requests = CallRequest.shared
        precondition(AskSkydive.authenticationPolicy == .requiresAuthentication)
        precondition(AskSkydive.allowedExecutionTargets == .main)
        precondition(DiveShortcuts.appShortcuts.count == 2)
        let ask = AskSkydive()
        ask.request = "  Open Maps and find coffee \n"
        _ = try await ask.perform()
        precondition(ControlHost.asked == ["Open Maps and find coffee"] && requests.take() == nil)
        ControlHost.ready=false
        _ = try await ask.perform()
        precondition(ControlHost.asked.count == 2 && requests.take() == .start && requests.take() == nil)
        ControlHost.ready=true
        for unusable in [" \n ", String(repeating:"é", count:Errand.most/2+1)] {
            ask.request = unusable
            var refused = false
            do { _ = try await ask.perform() } catch { refused = true }
            precondition(refused && ControlHost.asked.count == 2 && requests.take() == nil)
        }
        precondition(Errand.clean(String(repeating:"é", count:Errand.most/2)) != nil)

        // With no call, only one that starts within ten seconds takes it.
        var errand = Errand()
        precondition(errand.due(at:0, live:0) == nil)
        errand.take("one", at:100, inCall:false)
        precondition(errand.due(at:101, live:101) == nil) // No call has started for it.
        errand.bind(at:109.9)
        precondition(errand.due(at:130, live:112) == "one" && errand.due(at:131.9, live:112) == "one")
        // The same call, dialled again, still has it. Then it is too late.
        errand.bind(at:500)
        precondition(errand.due(at:131.9, live:112) == "one")
        precondition(errand.due(at:132, live:112) == nil && errand.due(at:113, live:112) == nil)
        errand.take("old", at:100, inCall:false)
        errand.bind(at:110)
        precondition(errand.due(at:111, live:111) == nil)
        errand.take("old", at:100, inCall:false)
        errand.bind(at:105)
        errand.drop() // The call ended before it was up.
        errand.bind(at:106)
        precondition(errand.due(at:107, live:107) == nil)
        // During a call the last request counts, from when it was made.
        errand.take("first", at:200, inCall:true)
        errand.take("second", at:210, inCall:true)
        precondition(errand.due(at:229, live:150) == "second" && errand.due(at:230, live:150) == nil)
        // A request made for the next call replaces one still waiting.
        errand.take("for this call", at:300, inCall:true)
        errand.take("for the next", at:301, inCall:false)
        precondition(errand.due(at:302, live:290) == nil)
        errand.bind(at:303)
        precondition(errand.due(at:304, live:304) == "for the next")
        print("PASS spoken request passed on unchanged, app opened only when needed, stale and unusable requests dropped")
    }

    @MainActor static func checkControlSync() async {
        var writes = [CallControl](), reloads = 0, writable = true
        var acknowledged = false, retries = 0, answerAfter = 1
        let control = CallControlSync(save: { writes.append($0); return writable },
                                      reload: { reloads += 1 },
                                      requestIdleRead: { retries = 0; acknowledged = answerAfter == 0; return true },
                                      idleWasRead: { acknowledged },
                                      retry: { retries += 1; acknowledged = retries >= answerAfter },
                                      delays: [.zero, .zero, .zero])
        for phase: SoloPhase in [.waking, .testing, .stopping, .idle] {
            control.update(phase, checking: true)
        }
        precondition(writes.isEmpty && control.state.action == .start)
        for phase: SoloPhase in [.waking, .sharing, .connecting] {
            control.update(phase, checking: false)
        }
        precondition(writes == [.starting] && control.state.action == .stop)
        control.update(.live, checking: false)
        control.publish(renewal: true)
        precondition(writes == [.starting, .live, .live] && reloads == 2)
        control.update(.stopping, checking: false)
        precondition(control.state.action == .refresh && writes.last == .stopping)
        control.update(.idle, checking: false)
        precondition(writes.last == .idle && reloads == 4)
        await control.pending?.value
        precondition(retries == 1 && control.state.action == .start)
        for expected in [0, 2, 10] {
            answerAfter = expected
            control.update(.live, checking: false)
            control.update(.stopping, checking: false)
            control.update(.idle, checking: false)
            await control.pending?.value
            precondition(retries == min(expected, 3))
        }

        // Cancel the picker, then immediately start again. An old idle
        // retry must never clear the new state or issue a stale reload.
        control.update(.sharing, checking: false)
        control.update(.stopping, checking: false)
        writable = false
        control.update(.idle, checking: false)
        let old = control.pending
        writable = true
        control.update(.waking, checking: false)
        let count = reloads
        await old?.value
        precondition(writes.last == .starting && reloads == count && retries == 0)

        // Retry a transient Keychain error. On unlock a fresh
        // publication can also repair a persistent failure.
        control.update(.stopping, checking: false)
        answerAfter = 1
        writable = false
        control.update(.idle, checking: false)
        writable = true
        await control.pending?.value
        precondition(writes.suffix(3) == [.stopping, .idle, .idle])
        control.publish()
        precondition(writes.last == .idle && control.pending == nil)

        let now = Date()
        for (phase, lifetime): (CallControl, Double) in [(.starting, 180), (.live, 90), (.stopping, 15)] {
            let sample = CallControl.Snapshot(phase: phase, time: now)
            precondition(sample.value(at: now.addingTimeInterval(-1)) == .idle)
            precondition(sample.value(at: now.addingTimeInterval(lifetime-1)) == phase)
            precondition(sample.value(at: now.addingTimeInterval(lifetime)) == .idle)
        }
        print("PASS control shutdown, idle confirmation, rapid restart, Keychain retry and expiry")
    }
}
