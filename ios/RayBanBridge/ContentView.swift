import SwiftUI

struct ContentView: View {
  @Bindable var model: BridgeModel
  @State private var micStatus = "?"
  @State private var micTick = 0

  private var micState: String {
    guard micTick >= 0 else { return "" }
    if model.audio.wake.running {
      return "open (\(model.audio.wakeInput == "glasses" ? "glasses" : "iPhone"))"
    }
    return model.audio.micAllowed ? "closed" : "off"
  }

  var body: some View {
    NavigationStack {
      List {
        Section("Connect to your PC") {
          LabeledContent("Network", value: model.networkText)
          if let warning = model.networkWarning {
            Text(warning).font(.footnote).foregroundStyle(.red)
          }
          LabeledContent("Address", value: model.address)
            .textSelection(.enabled)
          LabeledContent("Tailscale", value: model.tailscaleAddress ?? "off")
            .textSelection(.enabled)
          LabeledContent("Access code", value: model.token)
            .font(.system(.body, design: .monospaced))
            .textSelection(.enabled)
          Button("Copy setup command") {
            UIPasteboard.general.string =
              "cli-anything-rayban config set --url \"\(model.allAddresses)\" --token \(model.token)"
          }
          Button("New access code", role: .destructive) { model.regenerateToken() }
          LabeledContent("Server", value: model.serverState)
          LabeledContent("Requests received", value: "\(model.requestCount)")
        }

        Section("Glasses") {
          LabeledContent("Meta AI", value: model.glasses.registrationText)
          LabeledContent("Glasses", value: model.glasses.deviceName ?? "not connected")
          LabeledContent("Session", value: model.glasses.sessionText)
          LabeledContent("Camera stream", value: model.glasses.streamText)
          if model.glasses.isRegistered {
            Button("Disconnect from Meta AI", role: .destructive) {
              Task { await model.glasses.disconnect() }
            }
          } else {
            Button("Connect glasses (opens Meta AI)") {
              Task { await model.glasses.connect() }
            }
          }
        }

        Section("Permissions (do this once)") {
          Button("Allow glasses camera (opens Meta AI)") {
            Task { await model.glasses.requestCameraPermission() }
          }
          .disabled(!model.glasses.isRegistered)
          Button("Allow microphone + speech recognition") {
            Task {
              let r = await model.audio.requestPermissions()
              micStatus = "microphone \(r.mic ? "✓" : "✗"), speech \(r.speech ? "✓" : "✗")"
            }
          }
          LabeledContent("Microphone / speech", value: micStatus)
        }

        Section("Microphone") {
          // `micTick` relit l'état chaque seconde : AudioService n'est pas observable.
          LabeledContent("Status", value: micState)
            .foregroundStyle(micTick >= 0 && model.audio.wake.running ? .orange : .primary)
          Toggle("Allow microphone", isOn: Binding(
            get: { micTick >= 0 && model.audio.micAllowed },
            set: { on in model.audio.setMicAllowed(on); micTick += 1 }))
          Picker("Microphone to use", selection: Binding(
            get: { micTick >= 0 ? model.audio.wakeMic : "glasses" },
            set: { mic in model.audio.setWakeMic(mic); micTick += 1 })) {
            Text("Glasses (like Meta)").tag("glasses")
            Text("iPhone (HD music)").tag("phone")
          }
          Button("Film with Meta (turn microphone off)") {
            model.glasses.releaseSession()
            model.audio.setMicAllowed(false)
            micTick += 1
          }
          Text("The microphone opens only while a conversation is running on the PC, and closes when it "
            + "ends (3 minutes later at most). When this switch is off, nothing can open it.")
            .font(.footnote).foregroundStyle(.secondary)
        }

        Section("Tests") {
          Button("Start camera stream") {
            Task { _ = await model.route(HTTPRequest(method: "POST", path: "/v1/stream/start",
                                                     headers: ["authorization": "Bearer \(model.token)"],
                                                     body: Data())) }
          }
          Button("Stop camera stream") { model.glasses.stopStream() }
          Button("Say “The bridge works” (iPhone voice)") {
            Task { _ = try? await model.audio.say(text: "The bridge works", lang: "en-US", rate: 0.5) }
          }
          if let img = model.glasses.previewImage {
            Image(uiImage: img).resizable().scaledToFit().frame(maxHeight: 320)
          }
          if let err = model.glasses.lastError {
            Text(err).font(.footnote).foregroundStyle(.red)
          }
        }

        Section("Log") {
          ForEach(Array(model.logLines.enumerated()), id: \.offset) { _, line in
            Text(line).font(.system(.caption, design: .monospaced))
          }
        }

        Section {
          Text("Version \(BridgeModel.appVersion). The app can still be reached in the background. Open it for a moment "
            + "when you start a conversation (iOS only opens the microphone while it is on the screen). "
            + "Do not swipe it away to close it. After a phone call, open it again if the PC cannot reach it.")
            .font(.footnote).foregroundStyle(.secondary)
        }
      }
      .navigationTitle("RayBan Bridge")
      .refreshable { model.refreshAddress() }
      .task {
        while !Task.isCancelled {
          try? await Task.sleep(nanoseconds: 1_000_000_000)
          micTick += 1
        }
      }
    }
  }
}
