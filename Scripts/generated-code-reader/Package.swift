// swift-tools-version: 6.0
import PackageDescription

let package = Package(
	name: "GeneratedCodeReader",
	platforms: [.macOS(.v15)],
	dependencies: [
		.package(url: "https://github.com/swiftlang/swift-syntax.git", exact: "604.0.0"),
	],
	targets: [
		.target(
			name: "GeneratedCodeReader",
			dependencies: [
				.product(name: "SwiftSyntax", package: "swift-syntax"),
				.product(name: "SwiftParser", package: "swift-syntax"),
				.product(name: "SwiftOperators", package: "swift-syntax"),
			],
			swiftSettings: [.swiftLanguageMode(.v5)],
		),
		.executableTarget(name: "read-generated-code", dependencies: ["GeneratedCodeReader"], swiftSettings: [.swiftLanguageMode(.v5)]),
	],
)
