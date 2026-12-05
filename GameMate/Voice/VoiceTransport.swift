import Foundation

@MainActor
protocol VoiceTransport: AnyObject {
    var events: AsyncStream<VoiceEvent> { get }

    func start() async
    func stop() async
    func setMuted(_ muted: Bool)
    func interrupt()
    func finishListening()
    func retryCommand()
    func say(_ text: String)
    func handleInterruption(_ event: AudioInterruption)
    func handleRouteChange(_ event: AudioRouteChange)
}
