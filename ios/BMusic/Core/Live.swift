import Foundation
import Observation

@MainActor
@Observable
final class Live<Value: Decodable> {
    private(set) var value: Value?
    private(set) var failure: String?

    @ObservationIgnored private var last = Data()
    @ObservationIgnored private let read: @MainActor () -> Data

    init(_ read: @escaping @MainActor () -> Data) {
        self.read = read
    }

    func refresh() {
        let data = read()
        guard data != last else {
            return
        }
        last = data
        do {
            value = try JSONDecoder().decode(Value.self, from: data)
            failure = nil
        } catch {
            failure = String(describing: error)
        }
    }

    func follow(every interval: Duration = .milliseconds(150)) async {
        while !Task.isCancelled {
            refresh()
            try? await Task.sleep(for: interval)
        }
    }

    func wait(timeout: Duration = .seconds(15), until done: (Value) -> Bool) async {
        let deadline = ContinuousClock.now + timeout
        try? await Task.sleep(for: .milliseconds(200))
        while !Task.isCancelled && ContinuousClock.now < deadline {
            refresh()
            if let value, done(value) {
                return
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
    }
}
