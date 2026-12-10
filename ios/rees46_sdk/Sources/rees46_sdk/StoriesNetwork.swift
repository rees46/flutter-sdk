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
/// The video previews of the feed (`avatar_video`) are stricter: 3G (WCDMA, HSDPA, HSUPA, EV-DO,
/// eHRPD) is slow for them too, as `effectiveType: 3g` of the web (`isSlow(preview: true)`).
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

  /// Radio technologies of 2G and 3G: slow for the video previews of the feed.
  static let previewSlowRadios: Set<String> = slowRadios.union([
    CTRadioAccessTechnologyWCDMA,
    CTRadioAccessTechnologyHSDPA,
    CTRadioAccessTechnologyHSUPA,
    CTRadioAccessTechnologyCDMAEVDORev0,
    CTRadioAccessTechnologyCDMAEVDORevA,
    CTRadioAccessTechnologyCDMAEVDORevB,
    CTRadioAccessTechnologyeHRPD,
  ])

  /// The rule itself; `preview` — the question is for the video previews of the feed (3G is slow).
  static func isSlow(constrained: Bool, cellular: Bool, radios: [String], preview: Bool = false) -> Bool {
    let slow = preview ? previewSlowRadios : slowRadios
    return constrained || (cellular && !radios.isEmpty && radios.allSatisfy { slow.contains($0) })
  }

  private let queue = DispatchQueue(label: "rees46.stories.network")
  private var monitor: NWPathMonitor?
  private var path: NWPath?
  private var waiting: [(preview: Bool, completion: (Bool) -> Void)] = []
  private let telephony = CTTelephonyNetworkInfo()
  private let firstPathWait: TimeInterval = 0.5

  /// Answers `completion` on the main queue; `preview` — for the video previews of the feed.
  func isSlow(preview: Bool = false, completion: @escaping (Bool) -> Void) {
    queue.async {
      if let path = self.path {
        let answer = self.answer(path, preview: preview)
        DispatchQueue.main.async { completion(answer) }
        return
      }
      self.waiting.append((preview, completion))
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
    let answers = waiting.map { item in (item.completion, path.map { self.answer($0, preview: item.preview) } ?? false) }
    waiting = []
    DispatchQueue.main.async { answers.forEach { $0.0($0.1) } }
  }

  private func answer(_ path: NWPath, preview: Bool) -> Bool {
    let cellular = path.usesInterfaceType(.cellular) && !path.usesInterfaceType(.wifi)
    // The radio of the SIM that carries data; unknown — all of them must be 2G.
    let all = telephony.serviceCurrentRadioAccessTechnology ?? [:]
    let radios: [String]
    if let id = telephony.dataServiceIdentifier, let radio = all[id] {
      radios = [radio]
    } else {
      radios = Array(all.values)
    }
    return Self.isSlow(constrained: path.isConstrained, cellular: cellular, radios: radios, preview: preview)
  }
}
