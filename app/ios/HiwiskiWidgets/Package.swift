// swift-tools-version: 5.9
import PackageDescription

// The widgets' logic that needs neither UIKit, WidgetKit nor Flutter -- the files in `Logic/` --
// tested on the Mac itself with `swift test` in this folder: no simulator, no build of the app.
// The extension compiles the same files from the Xcode project; nothing in the app links against
// this package.
let package = Package(
  name: "HiwiskiWidgetsLogic",
  platforms: [.macOS(.v13)],
  targets: [
    .target(name: "WidgetLogic", path: "Logic"),
    .testTarget(name: "WidgetLogicTests", dependencies: ["WidgetLogic"], path: "Tests"),
  ]
)
