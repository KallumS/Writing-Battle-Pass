import SwiftUI
import AppKit
import PassCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  func applicationDidFinishLaunching(_ notification: Notification) {
    Model.shared.start()
  }
  /// Closing the window doesn't stop the clock: the app lives on in the
  /// menu bar and keeps counting. Quit stops it.
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
  func applicationWillTerminate(_ notification: Notification) {
    Model.shared.save()
  }
}

struct WritingBattlePassApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
  @ObservedObject var model = Model.shared

  var body: some Scene {
    Window("Writing Battle Pass", id: "main") {
      ContentView(model: model)
        .frame(minWidth: 880, minHeight: 640)
    }
    .defaultSize(width: 1020, height: 760)
    .windowResizability(.contentMinSize)

    MenuBarExtra {
      MenuContent(model: model)
    } label: {
      MenuLabel(model: model)
    }
  }
}

struct MenuLabel: View {
  @ObservedObject var model: Model
  var body: some View {
    let idle = model.engine.ss.idle
    let off = model.st.settings.paused
    HStack(spacing: 3) {
      Image(systemName: model.saveTrouble != nil ? "exclamationmark.triangle.fill" : (off ? "pause.circle" : (idle ? "pencil.slash" : "pencil.line")))
      Text(model.saveTrouble != nil ? "Not saved" : off ? "Off" : idle ? "Paused" : Fmt.clock(model.secsToTier))
        .monospacedDigit()
    }
  }
}

struct MenuContent: View {
  @ObservedObject var model: Model
  @Environment(\.openWindow) private var openWindow
  var body: some View {
    let st = model.st
    Text("Level \(st.level)  ·  Tier \(st.pass.tier)  ·  \(Fmt.num(st.coins)) coins")
    Text(model.statusLine)
    if let why = model.saveTrouble { Text("Progress not saved: \(why)") }
    Text("Today: \(Fmt.dur(st.days[Dates.dayKey(Model.epoch())] ?? 0)), \(Fmt.num(st.dayWords[Dates.dayKey(Model.epoch())] ?? 0)) words typed")
    if !model.stage.isEmpty {
      Text("\(model.stage.count) reward\(model.stage.count == 1 ? "" : "s") waiting")
    }
    Divider()
    Button(st.settings.paused ? "Resume counting" : "Pause counting") { model.setPaused(!st.settings.paused) }
    Button("Open Writing Battle Pass") {
      openWindow(id: "main")
      NSApp.activate(ignoringOtherApps: true)
    }
    .keyboardShortcut("o")
    Divider()
    Button("Quit") {
      model.save()
      NSApp.terminate(nil)
    }
    .keyboardShortcut("q")
  }
}
