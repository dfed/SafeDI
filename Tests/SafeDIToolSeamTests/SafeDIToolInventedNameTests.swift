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
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Every kind of name the code of a root invents (`InventedName.Kind`), spelled as a label an app gives a value of its own
/// where the code would invent it. The types match, so code that takes such a name twice hands on the wrong instance or
/// does not compile.
///
/// `app(_:reversed:)` has an app for each kind and no `default`, so a new kind doesn't compile without one.
struct SafeDIToolInventedNameTests: ~Copyable {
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

	@Test(arguments: InventedLabel.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEachTypeItsOwnValues_whenLabelIsSpelledLikeInventedName(_ label: InventedLabel, reversed: Bool) async throws {
		try await expectChecksHold(for: Self.app(label, reversed: reversed), named: label.testDescription)
	}

	/// The app of `fromAbove` has no mock: a mock refuses a lazy receive of a label that a type above it declares unwrapped.
	@Test(arguments: InventedLabel.all.filter { $0.kind != .fromAbove }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesEachTypeOfAMockItsOwnValues_whenLabelIsSpelledLikeInventedName(_ label: InventedLabel, reversed: Bool) async throws {
		try await expectChecksHold(for: Self.app(label, reversed: reversed).builtByMock, named: label.testDescription)
	}

	// MARK: Private

	/// Expects each of the checks of `app` to hold in the code generated for it.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectChecksHold(for app: App, named name: String) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		guard compileVerificationIsEnabled else { return }
		// What `checks()` lists holds for the tree a person would write by hand.
		let graph = try DifferentialValueGraph(
			name: name,
			path: DifferentialValuePath(output: output, modules: app.modules),
			probePairs: [DifferentialValueProbePair(name: "checks", featureExpression: "checks()", knownRightExpression: "[\(app.checks.map { _ in "true" }.joined(separator: ", "))]")],
		)
		let comparison = try #require(try await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete)?.first?.result.get())
		#expect(comparison.differences == [])
	}

	private var filesToDelete: [URL]

	/// A label spelled like a name of the kind `kind` that the code invents for the value labeled `inventedFor`.
	struct InventedLabel: CustomTestStringConvertible {
		let kind: InventedName.Kind
		let inventedFor: String
		let spelling: String

		var testDescription: String {
			"\(spelling), invented for \(inventedFor)"
		}

		/// For each kind, the name the code invents first and the one it takes where that is a label: for a label of letters,
		/// for a raw identifier and, where one can end up in the invented name, for a keyword.
		static let all = InventedName.Kind.allCases.flatMap { kind in
			labelsNamesAreInventedFor(kind).flatMap { inventedFor in
				let spellings = (0...1).map { InventedName(kind, of: inventedFor).spelling($0) }
				let labels = switch kind {
				case .function, .maker, .nearest:
					// The macro reserves the prefix, so the label of a value with such a function ends like the invented name.
					(spellings + ["\(spellings[1].spelledWithoutBackticks)_"]).map { String($0.spelledWithoutBackticks.dropFirst(ReservedName.builderFunctionNamePrefix.count)).spelledAsIdentifier }
				case .fromAbove, .handed:
					spellings
				case .values:
					spellings + spellings.flatMap { values in ["", "Instance", "1"].map { "\(values)\($0)_\(inventedFor)".spelledAsJoinedIdentifier } }
				}
				return labels.filter { $0 != inventedFor }.map { InventedLabel(kind: kind, inventedFor: inventedFor, spelling: $0) }
			}
		}
	}

	/// The labels the apps of `app(_:reversed:)` make the code invent a name of the kind `kind` for.
	private static func labelsNamesAreInventedFor(_ kind: InventedName.Kind) -> [String] {
		switch kind {
		case .function: ["leafBuilder", "`leaf builder`"]
		case .maker: ["firstBuilder", "`first builder`"]
		case .nearest: ["token", "`my token`", "`default`"]
		case .fromAbove: ["theme", "`my theme`", "`default`"]
		case .handed: ["session", "`my session`", "`default`"]
		case .values: ["token", "`my token`", "`default`"]
		}
	}

	private struct App {
		/// - Parameters:
		///   - setUp: The statements before `checks`, which begin with the root.
		///   - checks: What holds for each value the app reads.
		init(modules: [(name: String, types: [String])], setUp: [String], checks: [String]) {
			self.checks = checks
			let names = modules.map(\.name)
			self.modules = modules.enumerated().map { index, module in
				let imports = names.prefix(index).map { "import \($0)\n" }.joined()
				return ModuleFixture(
					name: module.name,
					packageName: "Shop",
					swiftFileContent: module.types.map { "\(imports)\n\($0)" },
					swiftFileContentByFilePath: index < modules.count - 1 ? [:] : ["Checks.swift": """
					\(imports)
					public func checks() -> [Bool] {
					    \(setUp.joined(separator: "\n    "))
					    return [\(checks.joined(separator: ", "))]
					}
					"""],
					dependencies: Array(names.prefix(index)),
				)
			}
		}

		let modules: [ModuleFixture]
		let checks: [String]

		/// The app with a mock of its root, which the checks are made on.
		var builtByMock: App {
			App(
				modules: modules.map { module in
					ModuleFixture(
						name: module.name,
						packageName: module.packageName,
						swiftFileContent: module.swiftFileContent.map { $0.replacingOccurrences(of: "(isRoot: true)", with: "(isRoot: true, generateMock: true)") },
						swiftFileContentByFilePath: module.swiftFileContentByFilePath.mapValues { $0.replacingOccurrences(of: "Root()", with: "Root.mock()") },
						dependencies: module.dependencies,
					)
				},
				checks: checks,
			)
		}

		private init(modules: [ModuleFixture], checks: [String]) {
			self.modules = modules
			self.checks = checks
		}
	}

	/// An app that gives a value the label `inventedLabel` where the code would invent a name spelled like it.
	private static func app(_ inventedLabel: InventedLabel, reversed: Bool) -> App {
		let (label, named) = (inventedLabel.spelling, inventedLabel.inventedFor)
		func type(_ name: String, isSeam: Bool = false, isRoot: Bool = false, fulfilling fulfilled: String? = nil, isSendable: Bool = false, _ declarations: String...) -> String {
			seamFixtureType(named: name, isSeam: isSeam, isRoot: isRoot, isFinalClass: true, declarations: reversed ? declarations.reversed() : declarations, conformances: "\(fulfilled.map { ", \($0)" } ?? "")\(isSendable ? ", @unchecked Sendable" : "")")
				.replacingOccurrences(of: "@Instantiable\n", with: fulfilled.map { "@Instantiable(fulfillingAdditionalTypes: [\($0).self])\n" } ?? "@Instantiable\n")
		}
		return switch inventedLabel.kind {
		case .function:
			// `Leaf` is built plainly by `Root` and in a `Sendable` builder by `Holder`, which takes two functions.
			App(
				modules: [("App", [
					type("User", isSendable: true),
					type("Leaf", isSendable: true, "@Received public let user: User"),
					type("Bud", "@Received public let user: User"),
					type("Holder", "@Instantiated public let user: User", "@Instantiated public let \(named): SendableInstantiator<Leaf>", "@Instantiated public let \(label): Instantiator<Bud>"),
					type("Root", isRoot: true, "@Instantiated public let user: User", "@Instantiated public let \(named): Instantiator<Leaf>", "@Instantiated public let \(label): Instantiator<Bud>", "@Instantiated public let holder: Holder"),
				])],
				setUp: ["let root = Root()"],
				checks: ["root", "root.holder"].flatMap { ["\($0).\(named).instantiate().user === \($0).user", "\($0).\(label).instantiate().user === \($0).user"] },
			)
		case .maker:
			// The builders of `First` and `Second` read each other, so a function makes each.
			App(
				modules: [("App", [
					type("User"),
					type("First", "@Received public let secondBuilder: Instantiator<Second>", "@Received public let user: User"),
					type("Second", "@Received public let \(named): Instantiator<First>", "@Received public let user: User"),
					type("Third", "@Received public let \(named): Instantiator<First>", "@Received public let user: User"),
					type("Holder", "@Instantiated public let user: User", "@Instantiated public let \(named): Instantiator<First>", "@Instantiated public let secondBuilder: Instantiator<Second>", "@Instantiated public let \(label): Instantiator<Third>"),
					type("Root", isRoot: true, "@Instantiated public let user: User", "@Instantiated public let \(named): Instantiator<First>", "@Instantiated public let secondBuilder: Instantiator<Second>", "@Instantiated public let \(label): Instantiator<Third>", "@Instantiated public let holder: Holder"),
				])],
				setUp: ["let root = Root()"],
				checks: ["root", "root.holder"].flatMap { ["\($0).\(label).instantiate().user === \($0).user", "\($0).\(label).instantiate().\(named).instantiate().secondBuilder.instantiate().user === \($0).user"] },
			)
		case .nearest:
			// `Vault` declares `named` only if available, and the mock binds one for `Reader` beside `Alarm`'s, which is another
			// type's. `label` is a builder of `Vault`'s, whose function would be named like what `Shelf` reads.
			App(
				modules: [("App", [
					type("Token"),
					type("Badge"),
					type("Reader", "@Received(onlyIfAvailable: true) public let \(named): Token?"),
					type("Alarm", "@Received(onlyIfAvailable: true) public let \(named): Badge?"),
					type("Bud", "@Received(onlyIfAvailable: true) public let \(named): Token?"),
					type("Shelf", "@Received(onlyIfAvailable: true) public let \(named): Token?"),
					type("Vault", "@Instantiated(onlyIfAvailable: true) public let \(named): Token?", "@Instantiated public let \(label): Instantiator<Bud>", "@Instantiated public let shelf: Shelf"),
					type("Root", isRoot: true, "@Instantiated public let reader: Reader", "@Instantiated public let alarm: Alarm", "@Instantiated public let vault: Vault"),
				])],
				setUp: ["let vault = Root().vault"],
				checks: ["vault.\(named) != nil", "vault.shelf.\(named) === vault.\(named)", "vault.\(label).instantiate().\(named) === vault.\(named)"],
			)
		case .fromAbove:
			// The function of `Leaf` takes `theme` as `Leaf` reads it and as `Sub` does, and `Leaf` declares `label` itself.
			App(
				modules: [("App", [
					type("Theme"),
					type("Sub", "@Received(onlyIfAvailable: true) public let \(named): LazilyInstantiated<Theme>?", "@Received public let \(label): Theme"),
					type("Leaf", "@Received(onlyIfAvailable: true) public let \(named): Theme?", "@Instantiated public let \(label): Theme", "@Instantiated public let sub: Sub"),
					type("First", "@Instantiated public let \(named): Theme", "@Instantiated public let leafBuilder: Instantiator<Leaf>"),
					type("Second", "@Instantiated public let \(named): LazilyInstantiated<Theme>", "@Instantiated public let leafBuilder: Instantiator<Leaf>"),
					type("Third", "@Instantiated public let leafBuilder: Instantiator<Leaf>"),
					type("Root", isRoot: true, "@Instantiated public let first: First", "@Instantiated public let second: Second", "@Instantiated public let third: Third"),
				])],
				setUp: ["let root = Root()", "let first = root.first.leafBuilder.instantiate()", "let second = root.second.leafBuilder.instantiate()", "let third = root.third.leafBuilder.instantiate()"],
				checks: ["first.\(named) === root.first.\(named)", "second.\(named) === root.second.\(named).instance", "second.sub.\(named)?.instance === root.second.\(named).instance", "third.\(named) == nil"] + ["first", "second", "third"].flatMap { ["\($0).sub.\(label) === \($0).\(label)", "\($0).\(label) !== \($0).\(named)"] },
			)
		case .handed:
			// The function that fills `Inner`'s places takes `session` from `Outer`, and the closure it hands the places
			// beneath `Screen` takes `Screen`'s.
			App(
				modules: [
					("Feature", [
						"public protocol Service: AnyObject {}",
						type("Session"),
						type("Screen", "@Instantiated public let \(named): Session", "@Instantiated public let \(label): Session", "@Instantiated public let service: any Service"),
						type("Inner", isSeam: true, "@Instantiated public let screenBuilder: Instantiator<Screen>", "@Instantiated public let service: any Service"),
					]),
					("Middle", [
						"public protocol Gadget: AnyObject {}",
						type("LiveService", fulfilling: "Service", "@Instantiated public let gadget: any Gadget"),
						type("Outer", isSeam: true, "@Instantiated public let \(named): Session", "@Instantiated public let \(label): Session", "@Instantiated public let inner: Inner"),
					]),
					("App", [
						type("LiveGadget", fulfilling: "Gadget", "@Received public let \(named): Session", "@Received public let \(label): Session"),
						type("Root", isRoot: true, "@Instantiated public let outer: Outer"),
					]),
				],
				setUp: ["let outer = Root().outer", "let screen = outer.inner.screenBuilder.instantiate()", "let outside = (outer.inner.service as! LiveService).gadget as! LiveGadget", "let inside = (screen.service as! LiveService).gadget as! LiveGadget"],
				checks: ["outside.\(named) === outer.\(named)", "outside.\(label) === outer.\(label)", "inside.\(named) === screen.\(named)", "inside.\(label) === screen.\(label)"],
			)
		case .values:
			// The closure of `Screen`'s place takes `Screen`'s `token`, and the fill reads `label` from the app around it.
			App(
				modules: [
					("Feature", [
						"public protocol Place: AnyObject {}",
						type("Token"),
						type("Screen", isSeam: true, "@Instantiated public let \(named): Token", "@Instantiated public let place: any Place"),
					]),
					("App", [
						type("Fill", fulfilling: "Place", "@Received public let \(named): Token", "@Received public let \(label): Token"),
						type("Page", "@Received public let \(named): Token", "@Instantiated public let \(label): Token", "@Instantiated public let screen: Screen"),
						type("Root", isRoot: true, "@Instantiated public let \(named): Token", "@Instantiated public let page: Page", "@Instantiated public let pageBuilder: Instantiator<Page>"),
					]),
				],
				setUp: ["let root = Root()", "let page = root.page", "let built = root.pageBuilder.instantiate()", "let pagesFill = page.screen.place as! Fill", "let builtsFill = built.screen.place as! Fill"],
				checks: ["page.\(named) === root.\(named)", "pagesFill.\(named) === page.screen.\(named)", "pagesFill.\(label) === page.\(label)", "builtsFill.\(named) === built.screen.\(named)", "builtsFill.\(label) === built.\(label)"],
			)
		}
	}
}
