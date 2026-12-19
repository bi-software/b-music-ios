import XCTest
@testable import BMusic

@MainActor
final class SystemAudioTests: XCTestCase {
    func testDecodesReplayKitAudio() throws {
        let decoder = SystemAudioDecoder()
        let rate = 44_100.0
        var out: [Float] = []
        var frame = 0
        for _ in 0..<44 {
            let count = 1_024
            let tone = (0..<count).map { Float(0.5 * sin(2 * Double.pi * 1_000 * Double(frame + $0) / rate)) }
            frame += count
            let buffer = try XCTUnwrap(FakeBroadcast.replayKitBuffer(left: tone, right: tone, rate: rate))
            out += decoder.decode(buffer)
        }
        let seconds = Double(frame) / rate
        XCTAssertEqual(Double(out.count), seconds * SystemAudio.rate, accuracy: SystemAudio.rate * 0.02)
        let steady = Array(out.dropFirst(800))
        let crossings = zip(steady, steady.dropFirst()).filter { $0 < 0 && $1 >= 0 }.count
        let pitch = Double(crossings) / (Double(steady.count) / SystemAudio.rate)
        XCTAssertEqual(pitch, 1_000, accuracy: 15)
        let rms = sqrt(steady.reduce(0) { $0 + Double($1 * $1) } / Double(steady.count))
        XCTAssertEqual(rms, 0.5 / sqrt(2), accuracy: 0.03)
    }

    func testMixesChannels() throws {
        let decoder = SystemAudioDecoder()
        let left = [Float](repeating: 0.5, count: 4_410)
        let right = [Float](repeating: 0, count: 4_410)
        let buffer = try XCTUnwrap(FakeBroadcast.replayKitBuffer(left: left, right: right))
        let out = decoder.decode(buffer).dropFirst(200)
        XCTAssertFalse(out.isEmpty)
        let mean = out.reduce(0, +) / Float(out.count)
        XCTAssertEqual(mean, 0.25, accuracy: 0.02)
    }

    func testSamplesCrossTheLoopbackLink() async throws {
        let receiver = SystemAudioReceiver()
        var received: [Float] = []
        receiver.onSamples = { data in
            received += data.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
        }
        let sender = SystemAudioSender()
        let stopped = expectation(description: "the sender heard stop")
        sender.onStop = {
            stopped.fulfill()
        }
        sender.start()
        let early = (0..<4_000).map { Float($0) }
        sender.append(early)
        receiver.open()
        XCTAssertEqual(receiver.stage, .waiting)
        let late = (4_000..<12_000).map { Float($0) }
        for start in stride(from: 0, to: late.count, by: 1_000) {
            try await Task.sleep(for: .milliseconds(20))
            sender.append(Array(late[start..<(start + 1_000)]))
        }
        for _ in 0..<100 where received.count < 12_000 {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertEqual(receiver.stage, .receiving)
        XCTAssertEqual(received.count, 12_000)
        XCTAssertEqual(received, (0..<12_000).map { Float($0) })
        receiver.finish()
        await fulfillment(of: [stopped], timeout: 5)
        XCTAssertEqual(receiver.stage, .idle)
    }
}
