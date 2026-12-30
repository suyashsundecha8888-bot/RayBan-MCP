import Foundation

/// Erreur du protocole (docs/bridge-protocol.md).
struct BridgeFailure: Error, Sendable {
  let status: Int
  let code: String
  let message: String

  static let unauthorized = BridgeFailure(status: 401, code: "unauthorized",
                                          message: "Access code missing or wrong.")
  static let notRegistered = BridgeFailure(
    status: 409, code: "not_registered",
    message: "App not linked with Meta AI: tap “Connect glasses” in the app.")
  static let noDevice = BridgeFailure(
    status: 409, code: "no_device",
    message: "No glasses connected (are they open? is Meta AI connected?).")
  static let noFrame = BridgeFailure(status: 409, code: "no_frame",
                                     message: "The camera stream is not running (POST /v1/stream/start).")
  static let busy = BridgeFailure(status: 409, code: "busy", message: "A capture is already in progress.")
  static let cameraPermission = BridgeFailure(
    status: 403, code: "permission_denied",
    message: "Camera not allowed: tap “Allow glasses camera” in the app.")
  static let background = BridgeFailure(
    status: 409, code: "app_in_background",
    message: "iOS is blocking the sound: open RayBan Bridge on the screen again (background "
      + "audio was stopped, for example by a call or another app).")
  /// Coupé par l'utilisateur : le PC ne doit pas insister ni pouvoir le rouvrir.
  static let micOff = BridgeFailure(
    status: 409, code: "mic_off",
    message: "Microphone turned off in RayBan Bridge: turn on “Allow microphone” to talk to Claude.")
  static let micClosed = BridgeFailure(
    status: 409, code: "app_in_background",
    message: "Microphone closed: open RayBan Bridge for a moment to start it (iOS does not allow this in the background).")
  static let micPermission = BridgeFailure(
    status: 403, code: "permission_denied",
    message: "Microphone or speech recognition not allowed: iPhone Settings > Apps > RayBan Bridge.")

  static func cameraUnavailable(_ detail: String) -> BridgeFailure {
    BridgeFailure(status: 409, code: "camera_unavailable",
                  message: "Camera not available: \(detail). With a free Apple ID, use "
                    + "RayBanBridge-gratuit.ipa (camera over Bluetooth, experimental).")
  }
  static func timeout(_ what: String) -> BridgeFailure {
    BridgeFailure(status: 504, code: "timeout", message: "Took too long: \(what).")
  }
  static func badRequest(_ what: String) -> BridgeFailure {
    BridgeFailure(status: 400, code: "bad_request", message: what)
  }
  static func internalError(_ error: Error) -> BridgeFailure {
    if let f = error as? BridgeFailure { return f }
    return BridgeFailure(status: 500, code: "internal", message: error.localizedDescription)
  }
}

/// Attend qu'une condition devienne vraie (sondage toutes les 100 ms).
@MainActor
func waitUntil(timeout: TimeInterval, _ what: String, _ condition: () -> Bool) async throws {
  let deadline = Date().addingTimeInterval(timeout)
  while !condition() {
    if Date() > deadline { throw BridgeFailure.timeout(what) }
    try await Task.sleep(nanoseconds: 100_000_000)
  }
}
