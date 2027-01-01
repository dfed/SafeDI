// swift-tools-version: 6.2

// An app that uses SafeDI and imports Foundation nowhere. `.github/scripts/check-links-without-foundation.sh` links it.

import PackageDescription

let package = Package(
	name: "LinkWithoutFoundation",
	platforms: [
		.macOS(.v13),
	],
	dependencies: [
		.package(name: "SafeDI", path: "../..", traits: ["sourceBuild"]),
	],
	targets: [
		.executableTarget(
			name: "App",
			dependencies: [
				.product(name: "SafeDI", package: "SafeDI"),
			],
			swiftSettings: [
				.swiftLanguageMode(.v6),
			],
		),
	],
)
