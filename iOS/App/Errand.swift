import Foundation

/// What its owner told Siri to do, until a call is up to take it. It stays in
/// memory, goes to that one call and is never written down or logged.
struct Errand {
    /// A call takes no more than this in one message, in bytes.
    static let most = 4000
    private var words: String?
    private var at = 0.0, bound = false

    /// The request as it will be sent. Nothing if it is empty, or too long to
    /// send whole: half an instruction can mean something else.
    static func clean(_ text: String) -> String? {
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return words.isEmpty || words.utf8.count > most ? nil : words
    }

    /// The last request counts. One made during a call, or while a call is
    /// starting, belongs to that call. Otherwise it waits for one to start.
    mutating func take(_ words: String, at now: Double, inCall: Bool) {
        self.words = words
        at = now
        bound = inCall
    }

    /// A call is starting. It takes a request made in the ten seconds before,
    /// never an older one that its owner may have forgotten.
    mutating func bind(at now: Double) {
        guard !bound else { return }
        if words != nil, now - at < 10 { bound = true } else { drop() }
    }

    /// What to pass on now that the call is up, since `since`. After twenty
    /// seconds without a way to pass it on, it is too late to act on.
    mutating func due(at now: Double, live since: Double) -> String? {
        guard bound, let words else { return nil }
        guard now - max(at, since) < 20 else { drop(); return nil }
        return words
    }

    mutating func drop() { self = Errand() }
}
