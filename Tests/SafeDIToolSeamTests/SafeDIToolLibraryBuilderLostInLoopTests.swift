// Distributed under the MIT License
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

import Foundation
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A loop leads through two library types: `House`, whose builder for an `Attic` opens a `Light`, and `Barn`, which opens a `Glow`.
/// `Shop`, a third library type, fills both, so the `Glow` that a later round of the loop builds stands beneath `House`’s builder.
/// The app’s `RealTint` stands there too. SafeDI took it for granted that `House` hands on all it holds.
struct SafeDIToolLibraryBuilderLostInLoopTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: HeldByHouse.allLost, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsDeclarationBoundOnPathToReenteringCall_whenHouseOfLoopCannotHandOnWhatItHolds(held: HeldByHouse, reversed: Bool) async {
		let modules = Self.app(held).modules(reversed: reversed)
		let (label, type) = held.read
		// The `@Sendable` function that builds the attic can’t take the cup, so the error names the loop that loses it.
		let lossAndAdvice = switch held {
		case .valueOutsideSendableBuilder:
			"`House` declares between where `Barn` instantiates `glow: any Glow` and where `Barn` instantiates it again. Inline, the `Glower` built again receives `House`’s `cup`, but SafeDI can hand the builder for `Glower`’s `tint: any Tint` (`tint` of `tintSendableBuilder`) the `cup` of an earlier level of that cycle. Move `RealTint` to module `Feature` or a module that `Feature` lists among its SafeDI dependencies."
		case .builder, .sendableBuilder, .builderOfAnotherType, .atticItself, .deskOfAttic:
			"`House` declares between the builder for `Barn`’s `glow: any Glow` (`glow` of `glowBuilder`) and the call by which `Lamp` instantiates `Barn` again (`barnBuilder`), but that call passes the builder on as module `Feature` fills it, which cannot hand it `House`’s values. Declare `@Received(onlyIfAvailable: true) let \(label): \(type)?` on `Barn`, so SafeDI hands it to the builder, or move the type that fulfills `Glow`, and the types it instantiates, to module `Kit` or a module that `Kit` lists among its SafeDI dependencies."
		}
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "@Received(onlyIfAvailable: true) public let \(label): \(type)?", in: "App", of: modules)):2: error: `RealTint` receives `\(label): \(type)?`, which \(lossAndAdvice)
			\(fixtures["Kit"]!.compilerPath(of: "Kit.swift")):\(Self.line(of: "@Instantiated public let \(label): \(type)", in: "Kit", of: modules)):2: note: `House` declares `\(label): \(type)` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What `House` hands on arrives in every round. What it is still building, or builds from its `Attic`, is `nil` in one module too.
	@Test(arguments: HeldByHouse.allRight, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsRealTintWhatOneModuleDoes_whenHouseOfLoopCanHandItOnOrIsStillBuildingIt(held: HeldByHouse, reversed: Bool) async throws {
		let app = Self.app(held)
		var files = [URL]()
		defer { filesToDelete += files }
		let first = "((Root().shop.barn.glow as! Glower).tint as! RealTint).\(held.read.label)"
		let attic = switch held {
		case .atticItself, .deskOfAttic: "attic"
		case .builder, .sendableBuilder, .valueOutsideSendableBuilder, .builderOfAnotherType: "atticBuilder.instantiate()"
		}
		let later = "(((((Root().shop.barn.glow as! Glower).houseBuilder.instantiate().\(attic).light as! Lamp).barnBuilder.instantiate().glow as! Glower).tint as! RealTint).\(held.read.label))"
		let probe = "[\(first) == nil, \(later) == nil]"
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: probe,
			splitProbe: probe,
			filesToDelete: &files,
		)
	}

	// MARK: Apps

	/// What `RealTint` reads of what `House` holds.
	enum HeldByHouse: String, CustomTestStringConvertible {
		/// The builder beneath which the later round stands.
		case builder
		case sendableBuilder
		/// A cup that the builder’s `@Sendable` function stands beside.
		case valueOutsideSendableBuilder
		case builderOfAnotherType
		/// The attic, which `House` holds without a builder.
		case atticItself
		/// A desk that receives the attic.
		case deskOfAttic

		static let allLost = [HeldByHouse.builder, .sendableBuilder, .valueOutsideSendableBuilder]
		static let allRight = [HeldByHouse.builderOfAnotherType, .atticItself, .deskOfAttic]

		var testDescription: String {
			rawValue
		}

		/// The label and the type of what `RealTint` reads.
		var read: (label: String, type: String) {
			switch self {
			case .builder: ("atticBuilder", "Instantiator<Attic>")
			case .sendableBuilder: ("atticBuilder", "SendableInstantiator<Attic>")
			case .valueOutsideSendableBuilder: ("cup", "Cup")
			case .builderOfAnotherType: ("cupBuilder", "Instantiator<Cup>")
			case .atticItself: ("attic", "Attic")
			case .deskOfAttic: ("desk", "Desk")
			}
		}

		fileprivate var propertiesOfHouse: [String] {
			let read = "@Instantiated public let \(read.label): \(read.type)"
			return switch self {
			case .builder, .sendableBuilder, .atticItself: [read]
			case .valueOutsideSendableBuilder: [read, "@Instantiated public let atticBuilder: SendableInstantiator<Attic>"]
			case .builderOfAnotherType: [read, "@Instantiated public let atticBuilder: Instantiator<Attic>"]
			case .deskOfAttic: ["@Instantiated public let attic: Attic", read]
			}
		}
	}

	private static func app(_ held: HeldByHouse) -> LibraryOwnTreeApp {
		let modules: [(name: String, declarations: [String])] = [
			("Kit", [
				"public protocol Light: AnyObject, Sendable {}\npublic protocol Glow: AnyObject, Sendable {}",
				type("Cup", holding: []),
				type("Attic", holding: ["@Instantiated public let light: any Light"]),
				held == .deskOfAttic ? type("Desk", holding: ["@Received public let attic: Attic"]) : "",
				type("House", "generateDependencyTree: true", holding: held.propertiesOfHouse),
				type("Barn", "generateDependencyTree: true", holding: ["@Instantiated public let glow: any Glow"]),
			]),
			("Feature", [
				"public protocol Tint: AnyObject, Sendable {}",
				type("Lamp", "fulfillingAdditionalTypes: [(any Light).self]", conformingTo: "Light", holding: ["@Instantiated public let barnBuilder: Instantiator<Barn>"]),
				type("Glower", "fulfillingAdditionalTypes: [(any Glow).self]", conformingTo: "Glow", holding: [
					"@Instantiated public let tint: any Tint",
					"@Instantiated public let houseBuilder: Instantiator<House>",
				]),
				type("Shop", "generateDependencyTree: true", holding: ["@Instantiated public let barn: Barn"]),
			]),
			("App", [
				type("RealTint", "fulfillingAdditionalTypes: [(any Tint).self]", conformingTo: "Tint", holding: ["@Received(onlyIfAvailable: true) public let \(held.read.label): \(held.read.type)?"]),
				type("Root", "isRoot: true", holding: ["@Instantiated public let shop: Shop"]),
			]),
		]
		let text = modules.enumerated().flatMap { index, module in
			["// module: \(module.name) package: Town"] + modules.prefix(index).map { "import \($0.name)" } + module.declarations
		}.joined(separator: "\n")
		return LibraryOwnTreeApp(name: "builder-lost-in-loop-\(held.rawValue)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func type(_ name: String, _ arguments: String = "", conformingTo protocols: String = "", holding declarations: [String]) -> String {
		let properties = declarations.map { $0.split(separator: " let ", maxSplits: 1)[1].split(separator: ": ", maxSplits: 1) }
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
		public final class \(name): Instantiable\(protocols.isEmpty ? "" : ", \(protocols)"), @unchecked Sendable {
			public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
		\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
		}
		"""
	}

	/// The number of the first line of `moduleName`’s file that holds `declaration`.
	private static func line(of declaration: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		return content.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains(declaration) }! + 1
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
