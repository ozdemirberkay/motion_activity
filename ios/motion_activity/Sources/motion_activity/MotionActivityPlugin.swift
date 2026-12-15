import CoreMotion
import Flutter
import UIKit

/// Connects the Dart API to Core Motion activity updates.
public class MotionActivityPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  private let manager = CMMotionActivityManager()
  private var eventSink: FlutterEventSink?
  private var pendingPermissionResults: [FlutterResult] = []

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = MotionActivityPlugin()
    let methods = FlutterMethodChannel(
      name: "motion_activity/methods", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(instance, channel: methods)
    let events = FlutterEventChannel(
      name: "motion_activity/events", binaryMessenger: registrar.messenger())
    events.setStreamHandler(instance)
    // Needed for detachFromEngine(for:) to be called.
    registrar.publish(instance)
  }

  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    stopUpdates()
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isAvailable":
      result(CMMotionActivityManager.isActivityAvailable())
    case "checkPermission":
      result(Self.permissionStatus())
    case "requestPermission":
      requestPermission(result)
    case "openAppSettings":
      openAppSettings(result)
    case "setInterval":
      // Core Motion reports on change; the interval cannot be set on iOS.
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  public func onListen(
    withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    // Errors returned from here would not reach the Dart stream, so they go through the sink.
    if !Self.hasUsageDescription {
      Self.fail(events, Self.usageDescriptionMissingError())
    } else if !CMMotionActivityManager.isActivityAvailable() {
      Self.fail(
        events,
        FlutterError(
          code: "notAvailable", message: "Motion activity is not available on this device.",
          details: nil))
    } else if CMMotionActivityManager.authorizationStatus() != .authorized {
      Self.fail(
        events,
        FlutterError(
          code: "permissionDenied", message: "Motion & Fitness permission is not granted.",
          details: nil))
    } else {
      eventSink = events
      manager.startActivityUpdates(to: .main) { [weak self] activity in
        guard let activity, let sink = self?.eventSink else { return }
        sink(Self.toEvent(activity))
      }
    }
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    stopUpdates()
    return nil
  }

  private func stopUpdates() {
    guard eventSink != nil else { return }
    eventSink = nil
    manager.stopActivityUpdates()
  }

  private func requestPermission(_ result: @escaping FlutterResult) {
    // Touching Core Motion without the Info.plist key crashes the app.
    guard Self.hasUsageDescription else {
      result(Self.usageDescriptionMissingError())
      return
    }
    guard CMMotionActivityManager.authorizationStatus() == .notDetermined else {
      result(Self.permissionStatus())
      return
    }
    pendingPermissionResults.append(result)
    guard pendingPermissionResults.count == 1 else { return }

    // iOS has no request API; the first query shows the dialog and calls back after it.
    let now = Date()
    manager.queryActivityStarting(from: now, to: now, to: .main) { [weak self] _, _ in
      guard let self else { return }
      let status = Self.permissionStatus()
      let results = self.pendingPermissionResults
      self.pendingPermissionResults = []
      results.forEach { $0(status) }
    }
  }

  private func openAppSettings(_ result: @escaping FlutterResult) {
    guard let url = URL(string: UIApplication.openSettingsURLString) else {
      result(false)
      return
    }
    UIApplication.shared.open(url, options: [:]) { success in result(success) }
  }

  private static var hasUsageDescription: Bool {
    let value = Bundle.main.object(forInfoDictionaryKey: "NSMotionUsageDescription") as? String
    return !(value ?? "").isEmpty
  }

  private static func usageDescriptionMissingError() -> FlutterError {
    FlutterError(
      code: "usageDescriptionMissing",
      message: "Add NSMotionUsageDescription to the app's Info.plist.", details: nil)
  }

  private static func permissionStatus() -> String {
    switch CMMotionActivityManager.authorizationStatus() {
    case .authorized: return "granted"
    case .denied, .restricted: return "permanentlyDenied"
    case .notDetermined: return "denied"
    @unknown default: return "denied"
    }
  }

  private static func fail(_ sink: FlutterEventSink, _ error: FlutterError) {
    sink(error)
    sink(FlutterEndOfEventStream)
  }

  static func toEvent(_ activity: CMMotionActivity) -> [String: Any] {
    return [
      "type": typeName(activity),
      "confidence": confidenceName(activity.confidence),
      // Epoch milliseconds as an integer; Dart reads it as int.
      "timestamp": Int64((activity.startDate.timeIntervalSince1970 * 1000).rounded()),
    ]
  }

  /// Several flags can be true at once, e.g. automotive and stationary at a red light.
  /// The first true flag in this order wins.
  static func typeName(_ activity: CMMotionActivity) -> String {
    if activity.automotive { return "inVehicle" }
    if activity.cycling { return "onBicycle" }
    if activity.running { return "running" }
    if activity.walking { return "walking" }
    if activity.stationary { return "still" }
    return "unknown"
  }

  static func confidenceName(_ confidence: CMMotionActivityConfidence) -> String {
    switch confidence {
    case .high: return "high"
    case .medium: return "medium"
    case .low: return "low"
    @unknown default: return "low"
    }
  }
}
