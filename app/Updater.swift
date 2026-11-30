import Combine
import Sparkle
import SwiftUI

/// In-app updates with Sparkle. Release builds carry the feed (SUFeedURL, added by build.sh when VERSION is a
/// release version) and the public key every update must be signed with (SUPublicEDKey in Info.plist).
/// Local and CI dev builds have no feed: the updater doesn't start and its menu item and setting are hidden.
@MainActor
final class Updater: ObservableObject {
  static let shared = Updater()

  private let controller: SPUStandardUpdaterController?
  @Published private(set) var canCheckForUpdates = false

  var isAvailable: Bool { controller != nil }

  /// Sparkle asks the first time; this is the same setting, shown in SimView's settings.
  var automaticallyChecksForUpdates: Bool {
    get { controller?.updater.automaticallyChecksForUpdates ?? false }
    set {
      objectWillChange.send()
      controller?.updater.automaticallyChecksForUpdates = newValue
    }
  }

  private init() {
    guard Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil else {
      controller = nil
      return
    }
    let controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    self.controller = controller
    controller.updater.publisher(for: \.canCheckForUpdates).assign(to: &$canCheckForUpdates)
  }

  func checkForUpdates() { controller?.checkForUpdates(nil) }
}

/// "Check for Updates…" in the SimView menu.
struct CheckForUpdatesButton: View {
  @ObservedObject var updater: Updater

  var body: some View {
    Button("Check for Updates…", action: updater.checkForUpdates)
      .disabled(!updater.canCheckForUpdates)
  }
}
