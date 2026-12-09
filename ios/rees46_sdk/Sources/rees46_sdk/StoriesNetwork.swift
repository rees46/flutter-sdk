import CoreTelephony
import Foundation
import Network

/// Whether the network is known to be slow for stories video: the viewer then shows video slides
/// by their posters and loads no video. Only Low Data Mode and 2G count, 3G does not: video
/// usually plays on it.
///
/// - Low Data Mode: `NWPath.isConstrained` of the current path.
/// - 2G: the radio of the cellular data service (`serviceCurrentRadioAccessTechnology`: GPRS,
///   EDGE, CDMA1x) — only while the path goes over cellular, not Wi-Fi.
///
/// The path monitor starts on the first question and keeps running; until its first path
/// comes (a fraction of a second) the answer waits for it, at most `firstPathWait`. Nothing
/// known is "not slow": a false alarm would turn video off for every visitor.
final class StoriesNetwork {
  static let shared = StoriesNetwork()

  /// Radio technologies of 2G.
  static let slowRadios: Set<String> = [
    CTRadioAccessTechnologyGPRS,
    CTRadioAccessTechnologyEdge,
    CTRadioAccessTechnologyCDMA1x,
  ]

  /// The rule itself.
  static func isSlow(constrained: Bool, cellular: Bool, radios: [String]) -> Bool {
    constrained || (cellular && !radios.isEmpty && radios.allSatisfy { slowRadios.contains($0) })
  }

  private let queue = DispatchQueue(label: "rees46.stories.network")
  private var monitor: NWPathMonitor?
  private var path: NWPath?
  private var waiting: [(Bool) -> Void] = []
  private let telephony = CTTelephonyNetworkInfo()
  private let firstPathWait: TimeInterval = 0.5

  /// Answers `completion` on the main queue.
  func isSlow(completion: @escaping (Bool) -> Void) {
    queue.async {
      if let path = self.path {
        let answer = self.answer(path)
        DispatchQueue.main.async { completion(answer) }
        return
      }
      self.waiting.append(completion)
      self.start()
      self.queue.asyncAfter(deadline: .now() + self.firstPathWait) { self.flush() }
    }
  }

  private func start() {
    guard monitor == nil else { return }
    let monitor = NWPathMonitor()
    monitor.pathUpdateHandler = { [weak self] path in
      guard let self = self else { return }
      self.path = path
      self.flush()
    }
    self.monitor = monitor
    monitor.start(queue: queue)
  }

  /// On the queue: answers the questions that wait.
  private func flush() {
    guard !waiting.isEmpty else { return }
    let answer = path.map(self.answer) ?? false
    let pending = waiting
    waiting = []
    DispatchQueue.main.async { pending.forEach { $0(answer) } }
  }

  private func answer(_ path: NWPath) -> Bool {
    let cellular = path.usesInterfaceType(.cellular) && !path.usesInterfaceType(.wifi)
    // The radio of the SIM that carries data; unknown — all of them must be 2G.
    let all = telephony.serviceCurrentRadioAccessTechnology ?? [:]
    let radios: [String]
    if let id = telephony.dataServiceIdentifier, let radio = all[id] {
      radios = [radio]
    } else {
      radios = Array(all.values)
    }
    return Self.isSlow(constrained: path.isConstrained, cellular: cellular, radios: radios)
  }
}
