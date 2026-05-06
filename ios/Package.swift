// swift-tools-version: 5.9
// This SPM manifest declares the third-party deps used by the iOS app.
// You'll still need an Xcode project (`WalkieTalkie.xcodeproj`) to build —
// see ios/README.md for the one-time Xcode setup. The two SPM packages
// listed here should be added under the project's Package Dependencies.
import PackageDescription

let package = Package(
    name: "WalkieTalkieDeps",
    platforms: [.iOS(.v16)],
    dependencies: [
        .package(url: "https://github.com/livekit/client-sdk-swift.git", from: "2.0.0"),
    ]
)
