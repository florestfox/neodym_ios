import AVFoundation
import Flutter
import PhotosUI
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let channelName = "com.neodym.neodym/audio_system"
  private var methodChannel: FlutterMethodChannel?
  private var initialDeepLink: String?

  private var pendingWallpaperResult: FlutterResult?
  private var pendingExportResult: FlutterResult?
  private var pendingExportTempURL: URL?
  private var pendingImportResult: FlutterResult?

  private var isSecureScreenEnabled = false
  private var privacyShieldView: UIVisualEffectView?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let url = launchOptions?[.url] as? URL {
      initialDeepLink = url.absoluteString
    }
    registerPrivacyObservers()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    methodChannel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handleMethodCall(call, result: result)
    }
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    handleIncomingURL(url)
    return super.application(app, open: url, options: options)
  }

  func handleIncomingURL(_ url: URL) {
    let link = url.absoluteString
    guard !link.isEmpty else { return }
    initialDeepLink = link
    methodChannel?.invokeMethod("onIncomingLink", arguments: link)
  }

  // MARK: - MethodChannel Dispatcher

  private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getVolume":
      let session = AVAudioSession.sharedInstance()
      try? session.setActive(true)
      result(Double(session.outputVolume))

    case "setVolume":
      // iOS restricts programmatic system volume overrides; in-app playback volume
      // is controlled directly via just_audio AVPlayer.
      result(true)

    case "openSystemEqualizer":
      result(false)

    case "openBatterySettings":
      result(false)

    case "bringToFront":
      result(false)

    case "setSecureScreen":
      let args = call.arguments as? [String: Any]
      let enabled = (args?["enabled"] as? Bool) ?? false
      DispatchQueue.main.async { [weak self] in
        self?.isSecureScreenEnabled = enabled
        self?.updatePrivacyShieldForCaptureState()
        result(true)
      }

    case "openSupportedLinksSettings":
      DispatchQueue.main.async {
        guard let url = URL(string: UIApplication.openSettingsURLString),
              UIApplication.shared.canOpenURL(url) else {
          result(false)
          return
        }
        UIApplication.shared.open(url, options: [:]) { opened in
          result(opened)
        }
      }

    case "consumeInitialLink":
      let link = initialDeepLink
      initialDeepLink = nil
      result(link)

    case "pickWallpaperImage":
      DispatchQueue.main.async { [weak self] in
        self?.presentWallpaperPicker(result: result)
      }

    case "exportBackupDocument":
      let args = call.arguments as? [String: Any]
      let fileName = (args?["fileName"] as? String) ?? "neodym_backup.zip"
      guard let typedData = args?["bytes"] as? FlutterStandardTypedData else {
        result(nil)
        return
      }
      DispatchQueue.main.async { [weak self] in
        self?.presentExportDocumentPicker(
          fileName: fileName,
          data: typedData.data,
          result: result
        )
      }

    case "importBackupDocument":
      DispatchQueue.main.async { [weak self] in
        self?.presentImportDocumentPicker(result: result)
      }

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Window & Presentation Helpers

  private func activeKeyWindow() -> UIWindow? {
    for scene in UIApplication.shared.connectedScenes {
      guard let windowScene = scene as? UIWindowScene else { continue }
      if let key = windowScene.windows.first(where: { $0.isKeyWindow }) {
        return key
      }
      if let first = windowScene.windows.first {
        return first
      }
    }
    return nil
  }

  private func topViewController() -> UIViewController? {
    var top = activeKeyWindow()?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }

  // MARK: - Screen Privacy Shield (App Switcher & Screen Recording Protection)

  private func registerPrivacyObservers() {
    let nc = NotificationCenter.default
    nc.addObserver(
      self,
      selector: #selector(handleWillResignActive),
      name: UIApplication.willResignActiveNotification,
      object: nil
    )
    nc.addObserver(
      self,
      selector: #selector(handleDidBecomeActive),
      name: UIApplication.didBecomeActiveNotification,
      object: nil
    )
    nc.addObserver(
      self,
      selector: #selector(handleScreenCaptureChanged),
      name: UIScreen.capturedDidChangeNotification,
      object: nil
    )
  }

  @objc private func handleWillResignActive() {
    guard isSecureScreenEnabled else { return }
    showPrivacyShield()
  }

  @objc private func handleDidBecomeActive() {
    updatePrivacyShieldForCaptureState()
  }

  @objc private func handleScreenCaptureChanged() {
    updatePrivacyShieldForCaptureState()
  }

  private func updatePrivacyShieldForCaptureState() {
    if isSecureScreenEnabled && UIScreen.main.isCaptured {
      showPrivacyShield()
    } else {
      hidePrivacyShield()
    }
  }

  private func showPrivacyShield() {
    guard privacyShieldView == nil, let window = activeKeyWindow() else { return }
    let blur = UIBlurEffect(style: .systemUltraThinMaterialDark)
    let shield = UIVisualEffectView(effect: blur)
    shield.frame = window.bounds
    shield.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    shield.backgroundColor = UIColor(red: 0.03, green: 0.04, blue: 0.08, alpha: 0.85)
    window.addSubview(shield)
    privacyShieldView = shield
  }

  private func hidePrivacyShield() {
    privacyShieldView?.removeFromSuperview()
    privacyShieldView = nil
  }

  // MARK: - Native Wallpaper Photo Picker (PHPickerViewController)

  private func presentWallpaperPicker(result: @escaping FlutterResult) {
    guard let presenter = topViewController() else {
      result(nil)
      return
    }
    pendingWallpaperResult = result

    var config = PHPickerConfiguration(photoLibrary: .shared())
    config.selectionLimit = 1
    config.filter = .images
    let picker = PHPickerViewController(configuration: config)
    picker.delegate = self
    presenter.present(picker, animated: true)
  }

  private func saveWallpaperImage(_ image: UIImage) -> String? {
    let resized = downscaleImageIfNeeded(image, maxDimension: 1920)
    guard let jpegData = resized.jpegData(compressionQuality: 0.90) else {
      return nil
    }
    guard let docsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
      return nil
    }

    // Remove older custom wallpapers to keep storage tidy
    if let items = try? FileManager.default.contentsOfDirectory(
      at: docsURL,
      includingPropertiesForKeys: nil
    ) {
      for item in items where item.lastPathComponent.hasPrefix("custom_wallpaper_") {
        try? FileManager.default.removeItem(at: item)
      }
    }

    let stamp = Int(Date().timeIntervalSince1970 * 1000)
    let outURL = docsURL.appendingPathComponent("custom_wallpaper_\(stamp).jpg")
    do {
      try jpegData.write(to: outURL, options: .atomic)
      return outURL.path
    } catch {
      return nil
    }
  }

  private func downscaleImageIfNeeded(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
    let size = image.size
    let maxSide = max(size.width, size.height)
    guard maxSide > maxDimension, maxSide > 0 else { return image }
    let ratio = maxDimension / maxSide
    let targetSize = CGSize(
      width: floor(size.width * ratio),
      height: floor(size.height * ratio)
    )
    let format = UIGraphicsImageRendererFormat.default()
    format.scale = 1.0
    let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
    return renderer.image { _ in
      image.draw(in: CGRect(origin: .zero, size: targetSize))
    }
  }

  // MARK: - Native Backup Export & Import (iOS Files App)

  private func presentExportDocumentPicker(
    fileName: String,
    data: Data,
    result: @escaping FlutterResult
  ) {
    guard let presenter = topViewController() else {
      result(nil)
      return
    }
    let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
    do {
      try data.write(to: tempURL, options: .atomic)
    } catch {
      result(nil)
      return
    }

    pendingExportResult = result
    pendingExportTempURL = tempURL

    let picker = UIDocumentPickerViewController(forExporting: [tempURL], asCopy: true)
    picker.delegate = self
    presenter.present(picker, animated: true)
  }

  private func presentImportDocumentPicker(result: @escaping FlutterResult) {
    guard let presenter = topViewController() else {
      result(nil)
      return
    }
    pendingImportResult = result

    var contentTypes: [UTType] = [.zip, .json, .plainText, .data]
    if let archiveType = UTType(filenameExtension: "zip") {
      contentTypes.append(archiveType)
    }
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: true)
    picker.allowsMultipleSelection = false
    picker.delegate = self
    presenter.present(picker, animated: true)
  }
}

// MARK: - PHPickerViewControllerDelegate

extension AppDelegate: PHPickerViewControllerDelegate {
  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    let callback = pendingWallpaperResult
    pendingWallpaperResult = nil

    guard let provider = results.first?.itemProvider,
          provider.canLoadObject(ofClass: UIImage.self) else {
      callback?(nil)
      return
    }

    provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
      guard let self = self, let image = object as? UIImage else {
        DispatchQueue.main.async { callback?(nil) }
        return
      }
      let savedPath = self.saveWallpaperImage(image)
      DispatchQueue.main.async {
        callback?(savedPath)
      }
    }
  }
}

// MARK: - UIDocumentPickerDelegate

extension AppDelegate: UIDocumentPickerDelegate {
  func documentPicker(
    _ controller: UIDocumentPickerViewController,
    didPickDocumentsAt urls: [URL]
  ) {
    if let exportCb = pendingExportResult {
      pendingExportResult = nil
      if let tmp = pendingExportTempURL {
        try? FileManager.default.removeItem(at: tmp)
        pendingExportTempURL = nil
      }
      exportCb(urls.first?.path)
      return
    }

    if let importCb = pendingImportResult {
      pendingImportResult = nil
      guard let url = urls.first else {
        importCb(nil)
        return
      }
      let scoped = url.startAccessingSecurityScopedResource()
      defer {
        if scoped { url.stopAccessingSecurityScopedResource() }
      }
      if let data = try? Data(contentsOf: url) {
        importCb(FlutterStandardTypedData(bytes: data))
      } else {
        importCb(nil)
      }
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    if let exportCb = pendingExportResult {
      pendingExportResult = nil
      if let tmp = pendingExportTempURL {
        try? FileManager.default.removeItem(at: tmp)
        pendingExportTempURL = nil
      }
      exportCb(nil)
    }
    if let importCb = pendingImportResult {
      pendingImportResult = nil
      importCb(nil)
    }
  }
}
