import AVFoundation
import CoreMedia
import Foundation
import Network

enum SystemAudio {
    static let extensionIdentifier = "cn.cubk.b-music.broadcast"
    static let rate = 8_000.0
    static let ports: [UInt16] = [47_391, 47_392, 47_393, 47_394]
    static let hello = Data("B-MUSIC-SYSTEM-AUDIO/1\n".utf8)
    static let stop = UInt8(ascii: "S")
    static let keepSeconds = 15.0
    static let longestSeconds = 180.0
}

final class SystemAudioDecoder {
    private let output = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: SystemAudio.rate, channels: 1,
                                       interleaved: false)!
    private var converter: AVAudioConverter?
    private var input: AVAudioFormat?

    func decode(_ buffer: CMSampleBuffer) -> [Float] {
        guard let description = CMSampleBufferGetFormatDescription(buffer),
              let stream = CMAudioFormatDescriptionGetStreamBasicDescription(description)?.pointee,
              stream.mFormatID == kAudioFormatLinearPCM else {
            return []
        }
        let frames = CMSampleBufferGetNumSamples(buffer)
        guard frames > 0, let mono = mix(buffer, stream: stream, frames: frames) else {
            return []
        }
        return resample(mono, from: stream.mSampleRate)
    }

    func resample(_ mono: [Float], from rate: Double) -> [Float] {
        guard rate > 0, !mono.isEmpty else {
            return []
        }
        if rate == SystemAudio.rate {
            return mono
        }
        if converter == nil || input?.sampleRate != rate {
            guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: 1,
                                             interleaved: false) else {
                return []
            }
            input = format
            converter = AVAudioConverter(from: format, to: output)
            converter?.sampleRateConverterQuality = AVAudioQuality.high.rawValue
        }
        let capacity = AVAudioFrameCount(Double(mono.count) * SystemAudio.rate / rate) + 64
        guard let converter, let input,
              let source = AVAudioPCMBuffer(pcmFormat: input, frameCapacity: AVAudioFrameCount(mono.count)),
              let target = AVAudioPCMBuffer(pcmFormat: output, frameCapacity: capacity),
              let into = source.floatChannelData else {
            return []
        }
        source.frameLength = source.frameCapacity
        mono.withUnsafeBufferPointer { samples in
            into[0].update(from: samples.baseAddress!, count: samples.count)
        }
        var given = false
        var error: NSError?
        let status = converter.convert(to: target, error: &error) { _, state in
            if given {
                state.pointee = .noDataNow
                return nil
            }
            given = true
            state.pointee = .haveData
            return source
        }
        guard status != .error, let out = target.floatChannelData else {
            return []
        }
        return Array(UnsafeBufferPointer(start: out[0], count: Int(target.frameLength)))
    }

    private func mix(_ buffer: CMSampleBuffer, stream: AudioStreamBasicDescription, frames: Int) -> [Float]? {
        let flags = stream.mFormatFlags
        let float = flags & kAudioFormatFlagIsFloat != 0
        let big = flags & kAudioFormatFlagIsBigEndian != 0
        let bits = Int(stream.mBitsPerChannel)
        guard float ? bits == 32 : (bits == 16 || bits == 32) else {
            return nil
        }
        var size = 0
        guard CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(
            buffer, bufferListSizeNeededOut: &size, bufferListOut: nil, bufferListSize: 0, blockBufferAllocator: nil,
            blockBufferMemoryAllocator: nil, flags: 0, blockBufferOut: nil) == noErr, size > 0 else {
            return nil
        }
        let raw = UnsafeMutableRawPointer.allocate(byteCount: size, alignment: MemoryLayout<AudioBufferList>.alignment)
        defer {
            raw.deallocate()
        }
        let list = raw.bindMemory(to: AudioBufferList.self, capacity: 1)
        var block: CMBlockBuffer?
        guard CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(
            buffer, bufferListSizeNeededOut: nil, bufferListOut: list, bufferListSize: size,
            blockBufferAllocator: nil, blockBufferMemoryAllocator: nil,
            flags: kCMSampleBufferFlag_AudioBufferList_Assure16ByteAlignment, blockBufferOut: &block) == noErr else {
            return nil
        }
        var mono = [Float](repeating: 0, count: frames)
        var channels = 0
        for audio in UnsafeMutableAudioBufferListPointer(list) {
            guard let data = audio.mData else {
                continue
            }
            let width = max(1, Int(audio.mNumberChannels))
            let count = min(frames * width, Int(audio.mDataByteSize) / (bits / 8))
            for index in 0..<count {
                mono[index / width] += Self.sample(data, index, bits: bits, float: float, big: big)
            }
            channels += width
        }
        guard channels > 0 else {
            return nil
        }
        let scale = 1 / Float(channels)
        for index in mono.indices {
            mono[index] *= scale
        }
        return mono
    }

    private static func sample(_ data: UnsafeMutableRawPointer, _ index: Int, bits: Int, float: Bool,
                               big: Bool) -> Float {
        if bits == 16 {
            let raw = data.loadUnaligned(fromByteOffset: index * 2, as: UInt16.self)
            return Float(Int16(bitPattern: big ? UInt16(bigEndian: raw) : UInt16(littleEndian: raw))) / 32_768
        }
        let raw = data.loadUnaligned(fromByteOffset: index * 4, as: UInt32.self)
        let value = big ? UInt32(bigEndian: raw) : UInt32(littleEndian: raw)
        return float ? Float(bitPattern: value) : Float(Int32(bitPattern: value)) / 2_147_483_648
    }
}

final class SystemAudioSender: @unchecked Sendable {
    var onStop: (() -> Void)?

    private let queue = DispatchQueue(label: "cn.cubk.b-music.system-audio.send")
    private let decoder = SystemAudioDecoder()
    private let keep = Int(SystemAudio.rate * SystemAudio.keepSeconds)
    private var pending: [Float] = []
    private var connection: NWConnection?
    private var ready = false
    private var running = false
    private var port = 0

    func start() {
        queue.async {
            self.running = true
            self.connect()
            self.queue.asyncAfter(deadline: .now() + SystemAudio.longestSeconds) {
                self.end()
            }
        }
    }

    func cancel() {
        queue.async {
            self.running = false
            self.connection?.cancel()
            self.connection = nil
            self.ready = false
        }
    }

    func append(_ buffer: CMSampleBuffer) {
        append(decoder.decode(buffer))
    }

    func append(_ samples: [Float]) {
        guard !samples.isEmpty else {
            return
        }
        queue.async {
            guard self.running else {
                return
            }
            if self.ready {
                self.send(samples)
            } else {
                self.pending.append(contentsOf: samples)
                if self.pending.count > self.keep {
                    self.pending.removeFirst(self.pending.count - self.keep)
                }
            }
        }
    }

    private func connect() {
        guard running, connection == nil, let port = NWEndpoint.Port(rawValue: SystemAudio.ports[port]) else {
            return
        }
        let link = NWConnection(host: .ipv4(.loopback), port: port, using: .tcp)
        connection = link
        link.stateUpdateHandler = { [weak self] state in
            guard let self else {
                return
            }
            switch state {
            case .ready:
                self.greet(link)
            case .failed, .waiting:
                self.drop(link, next: true)
            default:
                break
            }
        }
        link.start(queue: queue)
    }

    private func greet(_ link: NWConnection) {
        queue.asyncAfter(deadline: .now() + 2) { [weak self] in
            if let self, link === self.connection, !self.ready {
                self.drop(link, next: true)
            }
        }
        let size = SystemAudio.hello.count
        link.receive(minimumIncompleteLength: size, maximumLength: size) { [weak self] data, _, _, error in
            guard let self, link === self.connection else {
                return
            }
            guard error == nil, data == SystemAudio.hello else {
                self.drop(link, next: true)
                return
            }
            self.ready = true
            self.listen(link)
            if !self.pending.isEmpty {
                self.send(self.pending)
                self.pending.removeAll()
            }
        }
    }

    private func listen(_ link: NWConnection) {
        link.receive(minimumIncompleteLength: 1, maximumLength: 16) { [weak self] data, _, complete, error in
            guard let self, link === self.connection else {
                return
            }
            if let data, data.contains(SystemAudio.stop) {
                self.end()
                return
            }
            if complete || error != nil {
                self.drop(link, next: false)
                return
            }
            self.listen(link)
        }
    }

    private func send(_ samples: [Float]) {
        guard let link = connection else {
            return
        }
        let data = samples.withUnsafeBufferPointer { Data(buffer: $0) }
        link.send(content: data, completion: .contentProcessed { [weak self] error in
            if error != nil {
                self?.drop(link, next: false)
            }
        })
    }

    private func drop(_ link: NWConnection, next: Bool) {
        guard link === connection else {
            return
        }
        link.cancel()
        connection = nil
        ready = false
        if next {
            port = (port + 1) % SystemAudio.ports.count
        }
        queue.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.connect()
        }
    }

    private func end() {
        guard running else {
            return
        }
        running = false
        connection?.cancel()
        connection = nil
        ready = false
        onStop?()
    }
}
