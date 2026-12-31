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
    let (icon, text): (String, String) =
      model.saveTrouble != nil ? ("exclamationmark.triangle.fill", "Not saved")
      : model.engine.ss.run != nil ? ("timer", Fmt.clock(model.sprintLeft))
      : model.sprintWaiting ? ("flag.checkered", "Sprint done")
      : off ? ("pause.circle", "Off")
      : idle ? ("pencil.slash", "Paused")
      : ("pencil.line", Fmt.clock(model.secsToTier))
    HStack(spacing: 3) {
      Image(systemName: icon)
      Text(text).monospacedDigit()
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
    if let run = model.engine.ss.run {
      Text("Sprint: \(Fmt.clock(model.sprintLeft)) left" + (model.engine.canCountTyping ? ", \(Fmt.num(run.words)) words" : "")
           + (run.target > 0 ? " of \(Fmt.num(run.target))" : ""))
      Menu("Stop the sprint") {
        Button("Yes, stop it early") { model.act { $0.stopSprint() } }
      }
    } else {
      Menu("Start a sprint") {
        ForEach(Rules.sprintLengths, id: \.self) { m in
          Button("\(m) minutes") { model.startSprint(m, 0, remember: false) }
        }
      }
      .disabled(st.settings.paused)
    }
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
