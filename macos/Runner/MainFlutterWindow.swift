import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    updateMinimumContentSize()
    let current = contentRect(forFrameRect: frame).size
    let available = availableContentSize
    let size = NSSize(
      width: min(max(current.width, contentMinSize.width), available?.width ?? .infinity),
      height: min(max(current.height, contentMinSize.height), available?.height ?? .infinity))
    if size != current {
      setContentSize(size)
      center()
    }
    NotificationCenter.default.addObserver(
      self, selector: #selector(screenChanged(_:)),
      name: NSWindow.didChangeScreenNotification, object: self)

    RegisterGeneratedPlugins(registry: flutterViewController)

    let icons = FlutterMethodChannel(
      name: "req_vex/traffic_icons",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    icons.setMethodCallHandler { call, result in
      guard call.method == "icon", let pid = call.arguments as? Int32 else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let icon = NSRunningApplication(processIdentifier: pid)?.icon else {
        result(nil)
        return
      }
      let thumbnail = NSImage(size: NSSize(width: 32, height: 32), flipped: false) { rect in
        icon.draw(in: rect)
        return true
      }
      guard let tiff = thumbnail.tiffRepresentation,
            let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else {
        result(nil)
        return
      }
      result(FlutterStandardTypedData(bytes: png))
    }

    let storage = FlutterMethodChannel(
      name: "req_vex/storage",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    storage.setMethodCallHandler { call, result in
      guard call.method == "applicationSupport" else {
        result(FlutterMethodNotImplemented)
        return
      }
      do {
        let directory = try FileManager.default.url(
          for: .applicationSupportDirectory, in: .userDomainMask,
          appropriateFor: nil, create: true)
        result(directory.path)
      } catch {
        result(FlutterError(code: "storage", message: error.localizedDescription, details: nil))
      }
    }

    super.awakeFromNib()
  }

  @objc private func screenChanged(_ notification: Notification) {
    updateMinimumContentSize()
  }

  private func updateMinimumContentSize() {
    let minimum = NSSize(width: 1280, height: 720)
    guard let available = availableContentSize else {
      contentMinSize = minimum
      return
    }
    contentMinSize = NSSize(
      width: min(minimum.width, available.width),
      height: min(minimum.height, available.height))
  }

  private var availableContentSize: NSSize? {
    guard let visibleFrame = (screen ?? NSScreen.main)?.visibleFrame else { return nil }
    return contentRect(forFrameRect: visibleFrame).size
  }
}
