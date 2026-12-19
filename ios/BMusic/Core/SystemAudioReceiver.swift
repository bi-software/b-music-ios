import Foundation
import Network
import ReplayKit
import UIKit

@MainActor
@Observable
final class SystemAudioReceiver {
    enum Stage: Equatable {
        case idle
        case waiting
        case receiving
        case failed
    }

    private(set) var stage = Stage.idle
    @ObservationIgnored var onSamples: ((Data) -> Void)?

    @ObservationIgnored private var listener: NWListener?
    @ObservationIgnored private var connection: NWConnection?
    @ObservationIgnored private var remainder = Data()
    @ObservationIgnored private let queue = DispatchQueue(label: "cn.cubk.b-music.system-audio.receive")

    func open() {
        close()
        stage = .waiting
        listen(at: 0)
    }

    func finish() {
        if let connection {
            connection.send(content: Data([SystemAudio.stop]), completion: .contentProcessed { _ in
                connection.cancel()
            })
            self.connection = nil
        }
        close()
    }

    func close() {
        listener?.cancel()
        listener = nil
        connection?.cancel()
        connection = nil
        remainder.removeAll()
        stage = .idle
    }

    private func listen(at index: Int) {
        guard index < SystemAudio.ports.count, let port = NWEndpoint.Port(rawValue: SystemAudio.ports[index]) else {
            stage = .failed
            return
        }
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: port)
        parameters.allowLocalEndpointReuse = true
        guard let next = try? NWListener(using: parameters) else {
            listen(at: index + 1)
            return
        }
        listener = next
        next.stateUpdateHandler = { [weak self] state in
            guard case .failed = state else {
                return
            }
            Task { @MainActor in
                guard let self, self.listener === next else {
                    return
                }
                next.cancel()
                self.listener = nil
                self.listen(at: index + 1)
            }
        }
        next.newConnectionHandler = { [weak self] link in
            Task { @MainActor in
                self?.accept(link)
            }
        }
        next.start(queue: queue)
    }

    private func accept(_ link: NWConnection) {
        guard listener != nil else {
            link.cancel()
            return
        }
        connection?.cancel()
        connection = link
        remainder.removeAll()
        link.start(queue: queue)
        link.send(content: SystemAudio.hello, completion: .contentProcessed { _ in })
        receive(link)
    }

    private func receive(_ link: NWConnection) {
        link.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, complete, error in
            Task { @MainActor in
                guard let self, link === self.connection else {
                    return
                }
                if let data, !data.isEmpty {
                    self.take(data)
                }
                if complete || error != nil {
                    link.cancel()
                    self.connection = nil
                    return
                }
                self.receive(link)
            }
        }
    }

    private func take(_ data: Data) {
        remainder.append(data)
        let whole = remainder.count / MemoryLayout<Float>.size * MemoryLayout<Float>.size
        guard whole > 0 else {
            return
        }
        let samples = remainder.prefix(whole)
        remainder.removeFirst(whole)
        stage = .receiving
        onSamples?(Data(samples))
    }
}

@MainActor
final class BroadcastPicker {
    private let view: RPSystemBroadcastPickerView = {
        let view = RPSystemBroadcastPickerView(frame: CGRect(x: 0, y: 0, width: 44, height: 44))
        view.preferredExtension = SystemAudio.extensionIdentifier
        view.showsMicrophoneButton = false
        return view
    }()

    var host: UIView { view }

    func show() {
        for case let button as UIButton in view.subviews {
            button.sendActions(for: .allTouchEvents)
            return
        }
    }
}
