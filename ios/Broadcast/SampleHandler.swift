import CoreMedia
import Foundation
import ReplayKit

final class SampleHandler: RPBroadcastSampleHandler {
    private let sender = SystemAudioSender()

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        sender.onStop = { [weak self] in
            let reason = NSError(domain: SystemAudio.extensionIdentifier, code: 0,
                                 userInfo: [NSLocalizedDescriptionKey: "B Music 听歌识曲已结束"])
            self?.finishBroadcastWithError(reason)
        }
        sender.start()
    }

    override func broadcastFinished() {
        sender.cancel()
    }

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        if sampleBufferType == .audioApp {
            sender.append(sampleBuffer)
        }
    }
}
