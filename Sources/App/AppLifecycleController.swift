import AppKit
import Combine
import SwiftUI

enum LaunchVisibilityPolicy {
  static func shouldShowSettings(
    currentVersion: String,
    lastPresentedVersion: String?
  ) -> Bool {
    currentVersion != lastPresentedVersion
  }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  let model = AppModel()
  let updater = UpdaterController()

  private let defaults = UserDefaults.standard
  private var statusItemController: StatusItemController?
  private lazy var settingsWindowController = SettingsWindowController(
    model: model,
    updater: updater
  )

  func applicationDidFinishLaunching(_ notification: Notification) {
    NSApplication.shared.setActivationPolicy(.accessory)

    statusItemController = StatusItemController(
      model: model,
      updater: updater,
      showSettings: { [weak self] in
        self?.showSettings()
      }
    )
    model.start()

    let currentVersion = updater.currentVersion
    let lastPresentedVersion = defaults.string(forKey: Keys.lastPresentedVersion)
    if LaunchVisibilityPolicy.shouldShowSettings(
      currentVersion: currentVersion,
      lastPresentedVersion: lastPresentedVersion
    ) {
      defaults.set(currentVersion, forKey: Keys.lastPresentedVersion)
      DispatchQueue.main.async { [weak self] in
        self?.showSettings()
      }
    }
  }

  func applicationShouldHandleReopen(
    _ sender: NSApplication,
    hasVisibleWindows flag: Bool
  ) -> Bool {
    showSettings()
    return false
  }

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    false
  }

  private func showSettings() {
    settingsWindowController.showSettings()
  }

  private enum Keys {
    static let lastPresentedVersion = "lastPresentedVersion"
  }
}

@MainActor
final class StatusItemController: NSObject {
  let statusItem: NSStatusItem

  private let statusBar: NSStatusBar
  private let model: AppModel
  private let popover = NSPopover()
  private var modelCancellable: AnyCancellable?

  init(
    model: AppModel,
    updater: any UpdateChecking,
    showSettings: @escaping () -> Void,
    statusBar: NSStatusBar = .system
  ) {
    self.model = model
    self.statusBar = statusBar
    statusItem = statusBar.statusItem(withLength: NSStatusItem.squareLength)

    super.init()

    let content = MenuBarContentView(
      model: model,
      updater: updater,
      showSettings: showSettings
    )
    popover.behavior = .transient
    popover.animates = false
    popover.contentViewController = NSHostingController(rootView: content)

    statusItem.behavior = []
    statusItem.isVisible = true
    if let button = statusItem.button {
      button.imagePosition = .imageOnly
      button.target = self
      button.action = #selector(togglePopover)
    }
    updateStatusItem()

    modelCancellable = model.objectWillChange.sink { [weak self] in
      DispatchQueue.main.async {
        self?.updateStatusItem()
      }
    }
  }

  deinit {
    statusBar.removeStatusItem(statusItem)
  }

  @objc private func togglePopover() {
    guard let button = statusItem.button else { return }

    if popover.isShown {
      popover.performClose(nil)
    } else {
      popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
      NSApplication.shared.activate(ignoringOtherApps: true)
    }
  }

  private func updateStatusItem() {
    guard let button = statusItem.button else { return }

    button.image = StatusBarIcon.image
    button.imageScaling = .scaleProportionallyDown
    button.toolTip = statusDescription
  }

  private var statusDescription: String {
    if model.displayMode == .customImage {
      return "Codex 屏显 · 图片显示"
    }
    if let snapshot = model.snapshot {
      return "Codex 屏显 · 剩余 \(snapshot.remainingPercent)%"
    }
    return "Codex 屏显"
  }
}

private enum StatusBarIcon {
  static let image: NSImage = {
    let size = NSSize(width: 18, height: 18)
    let image = NSImage(size: size, flipped: false) { _ in
      NSColor.black.setStroke()
      NSColor.black.setFill()

      let knob = NSBezierPath(
        ovalIn: NSRect(x: 5.25, y: 9.75, width: 7.5, height: 7.5)
      )
      knob.lineWidth = 1.5
      knob.stroke()

      let screen = NSBezierPath(
        roundedRect: NSRect(x: 5.65, y: 1, width: 6.7, height: 7.5),
        xRadius: 1.4,
        yRadius: 1.4
      )
      screen.lineWidth = 1.5
      screen.stroke()

      NSBezierPath(
        ovalIn: NSRect(x: 10.65, y: 11.4, width: 1.3, height: 1.3)
      ).fill()
      return true
    }
    image.isTemplate = true
    image.accessibilityDescription = "Codex 屏显"
    return image
  }()
}

@MainActor
final class SettingsWindowController: NSWindowController {
  private static let frameAutosaveName = "CodexLinxDisplay.SettingsWindow"

  init(model: AppModel, updater: any UpdateChecking) {
    let contentViewController = NSHostingController(
      rootView: SettingsView(model: model, updater: updater)
    )
    let window = NSWindow(contentViewController: contentViewController)
    window.title = "Codex 屏显设置"
    window.styleMask = [.titled, .closable, .miniaturizable]
    window.tabbingMode = .disallowed
    window.isReleasedWhenClosed = false
    window.setFrameAutosaveName(Self.frameAutosaveName)

    super.init(window: window)

    if !window.setFrameUsingName(Self.frameAutosaveName) {
      window.center()
    }
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    nil
  }

  func showSettings() {
    showWindow(nil)
    window?.makeKeyAndOrderFront(nil)
    NSApplication.shared.activate(ignoringOtherApps: true)
  }
}
