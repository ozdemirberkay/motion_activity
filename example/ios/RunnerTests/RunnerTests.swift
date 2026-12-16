import CoreMotion
import Flutter
import UIKit
import XCTest

// If your plugin has been explicitly set to "type: .dynamic" in the Package.swift,
// you will need to add your plugin as a dependency of RunnerTests within Xcode.

@testable import motion_activity

/// A Core Motion activity with chosen flags; real ones need a device in motion.
private final class FakeActivity: CMMotionActivity {
  private let flags: Set<String>
  private let start: Date

  init(_ flags: Set<String> = [], start: Date = Date(timeIntervalSince1970: 0)) {
    self.flags = flags
    self.start = start
    super.init()
  }

  required init?(coder: NSCoder) { nil }

  override var automotive: Bool { flags.contains("automotive") }
  override var cycling: Bool { flags.contains("cycling") }
  override var running: Bool { flags.contains("running") }
  override var walking: Bool { flags.contains("walking") }
  override var stationary: Bool { flags.contains("stationary") }
  override var unknown: Bool { flags.isEmpty }
  override var startDate: Date { start }
  override var confidence: CMMotionActivityConfidence { .medium }
}

class RunnerTests: XCTestCase {

  private func call(_ method: String, _ arguments: Any? = nil) -> Any? {
    let plugin = MotionActivityPlugin()
    var answer: Any?
    let answered = expectation(description: "result block must be called.")
    plugin.handle(FlutterMethodCall(methodName: method, arguments: arguments)) { result in
      answer = result
      answered.fulfill()
    }
    waitForExpectations(timeout: 1)
    return answer
  }

  func testUnknownMethodIsNotImplemented() {
    XCTAssertTrue((call("unknownMethod") as AnyObject) === FlutterMethodNotImplemented)
  }

  func testSetIntervalIsAcceptedAndIgnored() {
    XCTAssertNil(call("setInterval", ["intervalMs": 5000]))
  }

  func testEveryFlagMapsToItsDartName() {
    let expected = [
      "automotive": "inVehicle",
      "cycling": "onBicycle",
      "running": "running",
      "walking": "walking",
      "stationary": "still",
    ]
    for (flag, name) in expected {
      XCTAssertEqual(MotionActivityPlugin.typeName(FakeActivity([flag])), name, flag)
    }
    XCTAssertEqual(MotionActivityPlugin.typeName(FakeActivity()), "unknown")
  }

  func testTheFirstTrueFlagInPriorityOrderWins() {
    // Stopped at a red light, Core Motion reports automotive and stationary at once.
    XCTAssertEqual(
      MotionActivityPlugin.typeName(FakeActivity(["automotive", "stationary"])), "inVehicle")
    XCTAssertEqual(
      MotionActivityPlugin.typeName(FakeActivity(["cycling", "walking"])), "onBicycle")
    XCTAssertEqual(
      MotionActivityPlugin.typeName(FakeActivity(["running", "walking"])), "running")
    XCTAssertEqual(
      MotionActivityPlugin.typeName(FakeActivity(["walking", "stationary"])), "walking")
  }

  func testConfidenceNames() {
    XCTAssertEqual(MotionActivityPlugin.confidenceName(.low), "low")
    XCTAssertEqual(MotionActivityPlugin.confidenceName(.medium), "medium")
    XCTAssertEqual(MotionActivityPlugin.confidenceName(.high), "high")
  }

  func testEventSendsTheStartDateAsIntegerEpochMilliseconds() {
    let start = Date(timeIntervalSince1970: 1_700_000_000.1234)
    let event = MotionActivityPlugin.toEvent(FakeActivity(["walking"], start: start))

    XCTAssertEqual(event["type"] as? String, "walking")
    XCTAssertEqual(event["confidence"] as? String, "medium")
    XCTAssertEqual(event["timestamp"] as? Int64, 1_700_000_000_123)
  }
}
