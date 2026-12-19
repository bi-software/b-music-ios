#if DEBUG
import AVFoundation
import CoreMedia
import Foundation

@MainActor
enum FakeBroadcast {
    static func run(_ query: String) async {
        var path: String?
        for song in await search(query).prefix(8) {
            guard let file = await download(song) else {
                continue
            }
            let seconds = (try? AVAudioFile(forReading: URL(fileURLWithPath: file))).map {
                Double($0.length) / $0.processingFormat.sampleRate
            } ?? 0
            NSLog("BMusicFakeBroadcast: \(song.name) \(song.id) \(Int(seconds)) s")
            if seconds >= 60 {
                path = file
                break
            }
        }
        guard let path else {
            NSLog("BMusicFakeBroadcast: no full song")
            return
        }
        let sender = SystemAudioSender()
        sender.start()
        await Task.detached {
            await stream(path, into: sender)
        }.value
        sender.cancel()
    }

    nonisolated static func replayKitBuffer(left: [Float], right: [Float], rate: Double = 44_100) -> CMSampleBuffer? {
        let frames = min(left.count, right.count)
        guard frames > 0 else {
            return nil
        }
        var bytes = [UInt16](repeating: 0, count: frames * 2)
        for frame in 0..<frames {
            for (channel, value) in [left[frame], right[frame]].enumerated() {
                let clamped = max(-1, min(1, value))
                bytes[frame * 2 + channel] = UInt16(bitPattern: Int16(clamped * 32_767)).bigEndian
            }
        }
        var stream = AudioStreamBasicDescription(
            mSampleRate: rate, mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsBigEndian | kAudioFormatFlagIsPacked,
            mBytesPerPacket: 4, mFramesPerPacket: 1, mBytesPerFrame: 4, mChannelsPerFrame: 2, mBitsPerChannel: 16,
            mReserved: 0)
        var format: CMAudioFormatDescription?
        guard CMAudioFormatDescriptionCreate(allocator: nil, asbd: &stream, layoutSize: 0, layout: nil,
                                             magicCookieSize: 0, magicCookie: nil, extensions: nil,
                                             formatDescriptionOut: &format) == noErr, let format else {
            return nil
        }
        let length = bytes.count * 2
        var block: CMBlockBuffer?
        guard CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: length,
                                                 blockAllocator: nil, customBlockSource: nil, offsetToData: 0,
                                                 dataLength: length, flags: kCMBlockBufferAssureMemoryNowFlag,
                                                 blockBufferOut: &block) == noErr, let block else {
            return nil
        }
        let copied = bytes.withUnsafeBytes { raw in
            CMBlockBufferReplaceDataBytes(with: raw.baseAddress!, blockBuffer: block, offsetIntoDestination: 0,
                                          dataLength: length)
        }
        guard copied == noErr else {
            return nil
        }
        var buffer: CMSampleBuffer?
        guard CMAudioSampleBufferCreateReadyWithPacketDescriptions(
            allocator: nil, dataBuffer: block, formatDescription: format, sampleCount: frames,
            presentationTimeStamp: .zero, packetDescriptions: nil, sampleBufferOut: &buffer) == noErr else {
            return nil
        }
        return buffer
    }

    private nonisolated static func stream(_ path: String, into sender: SystemAudioSender) async {
        guard let file = try? AVAudioFile(forReading: URL(fileURLWithPath: path)) else {
            NSLog("BMusicFakeBroadcast: cannot read \(path)")
            return
        }
        let rate = 44_100.0
        guard let stereo = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: 2,
                                         interleaved: false),
              let converter = AVAudioConverter(from: file.processingFormat, to: stereo) else {
            return
        }
        let seconds = Double(file.length) / file.processingFormat.sampleRate
        file.framePosition = AVAudioFramePosition(max(0, seconds / 2 - 10) * file.processingFormat.sampleRate)
        let chunk = AVAudioFrameCount(1_024)
        let clock = ContinuousClock()
        let began = clock.now
        var sent = 0.0
        while sent < 20 {
            guard let output = AVAudioPCMBuffer(pcmFormat: stereo, frameCapacity: chunk) else {
                return
            }
            var error: NSError?
            converter.convert(to: output, error: &error) { count, state in
                guard let input = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: count),
                      (try? file.read(into: input, frameCount: count)) != nil, input.frameLength > 0 else {
                    state.pointee = .endOfStream
                    return nil
                }
                state.pointee = .haveData
                return input
            }
            let frames = Int(output.frameLength)
            guard frames > 0, let channels = output.floatChannelData else {
                return
            }
            let left = Array(UnsafeBufferPointer(start: channels[0], count: frames))
            let right = Array(UnsafeBufferPointer(start: channels[1], count: frames))
            if let buffer = replayKitBuffer(left: left, right: right, rate: rate) {
                sender.append(buffer)
            }
            sent += Double(frames) / rate
            try? await clock.sleep(until: began + .milliseconds(Int(sent * 1000)))
        }
    }

    private static func search(_ query: String) async -> [Song] {
        BMKit.search(query)
        BMKit.loadSearch(.songs)
        let listing = Live<SearchListing> { BMKit.searchListing(.songs) }
        for _ in 0..<150 {
            try? await Task.sleep(for: .milliseconds(200))
            listing.refresh()
            if let value = listing.value, value.query == query, !value.songs.isEmpty {
                return value.songs.filter { !$0.vip } + value.songs.filter(\.vip)
            }
        }
        NSLog("BMusicFakeBroadcast: no results")
        return []
    }

    private static func download(_ song: Song) async -> String? {
        let link = await withCheckedContinuation { (done: CheckedContinuation<String, Never>) in
            BMKit.stream(ofSong: song.id) { url in
                done.resume(returning: url)
            }
        }
        let secure = link.hasPrefix("http://") ? "https://" + link.dropFirst("http://".count) : link
        guard let url = URL(string: secure), !link.isEmpty else {
            NSLog("BMusicFakeBroadcast: no stream")
            return nil
        }
        do {
            let (file, _) = try await URLSession.shared.download(from: url)
            let target = FileManager.default.temporaryDirectory.appendingPathComponent("broadcast-\(song.id)")
                .appendingPathExtension(url.pathExtension.isEmpty ? "mp3" : url.pathExtension)
            try? FileManager.default.removeItem(at: target)
            try FileManager.default.moveItem(at: file, to: target)
            return target.path
        } catch {
            NSLog("BMusicFakeBroadcast: \(error.localizedDescription)")
            return nil
        }
    }
}
#endif
