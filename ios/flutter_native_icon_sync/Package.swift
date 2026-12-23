// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "flutter_native_icon_sync",
    platforms: [.iOS("13.0")],
    products: [.library(name: "flutter-native-icon-sync", targets: ["flutter_native_icon_sync"])],
    targets: [.target(name: "flutter_native_icon_sync")]
)
