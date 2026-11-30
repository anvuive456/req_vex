import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    let defaultContent = NSRect(origin: self.frame.origin, size: NSSize(width: 1280, height: 720))
    var windowFrame = self.frameRect(forContentRect: defaultContent)
    if let visibleFrame = (self.screen ?? NSScreen.main)?.visibleFrame {
      windowFrame.size.width = min(windowFrame.width, visibleFrame.width)
      windowFrame.size.height = min(windowFrame.height, visibleFrame.height)
      windowFrame.origin.x = (visibleFrame.midX - windowFrame.width / 2).rounded()
      windowFrame.origin.y = (visibleFrame.midY - windowFrame.height / 2).rounded()
    }
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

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
}
