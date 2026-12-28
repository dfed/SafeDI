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
import SafeDICore
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A mock whose call of another module's public mock is filled by a type that declares an erased instantiator of the wrong
/// forwarded properties, or whose place is such an erased instantiator, reports it as a production root does. Generated code
/// calls the built type with the elements of what the instantiator forwards, so without the error Swift refuses the code, or
/// takes it and drops an element the built type doesn't forward.
///
/// `Kit` declares `Lamp`, a public mock whose place is `any Oil`. Its `Wick` is `package`, so `App`, in another package, can
/// only call the mock. `Filler` fills the place, and `House` is the mocked type that builds `Lamp`.
struct SafeDIToolMockErasedInstantiatorInFillTests: ~Copyable {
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

	@Test(arguments: Mismatch.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatch_whenTypeThatFillsPlaceDeclaresErasedInstantiatorOfOtherForwardedProperties(_ mismatch: Mismatch) async {
		await expectMismatchInFiller(mismatch)
	}

	@Test(arguments: ["generateMock: true", "generateMock: .public"], ["ErasedInstantiator", "SendableErasedInstantiator"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatch_whenAnyKindOfMockCallsFilledMockOverEitherWrapper(house: String, wrapper: String) async {
		await expectMismatchInFiller(.elementNothingForwards, wrapper: wrapper, house: house)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatch_whenErasedInstantiatorStandsBeneathTypeThatFillsPlace() async {
		await expectMismatchInFiller(.elementNothingForwards, isBeneathFiller: true)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatch_whenFilledTypeIsAlsoGeneratedLibraryRoot() async {
		await expectMismatchInFiller(.elementNothingForwards, lamp: "generateDependencyTree: true, generateMock: .public")
	}

	@Test(arguments: Mismatch.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatchAtPlace_whenFilledPlaceIsErasedInstantiatorOfOtherForwardedProperties(_ mismatch: Mismatch) async {
		await expectMismatchAtPlace(mismatch)
	}

	@Test(arguments: ["generateMock: .public", "generateDependencyTree: true, generateMock: .public"], ["ErasedInstantiator", "SendableErasedInstantiator"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatchAtPlace_whenEitherWrapperIsPlaceOfPublicMockOrLibraryRoot(lamp: String, wrapper: String) async {
		await expectMismatchAtPlace(.elementNothingForwards, wrapper: wrapper, lamp: lamp)
	}

	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsMismatchMockBuildsFirst_whenFillAndSiblingOfCallEachHoldOne(callIsFirst: Bool) async {
		// `House` builds in declaration order, and a call's fill is built where the call is.
		let call = "@Instantiated let lamp: Lamp"
		let sibling = "@Instantiated let shed: Shed"
		let instantiator = Self.instantiator(of: Mismatch.otherType.declared, wrapper: "ErasedInstantiator")
		let app = Self.gear(forwarding: Mismatch.otherType.forwarded) + [
			Self.filler([instantiator]),
			Self.type("Shed", [instantiator]),
			Self.type("House", arguments: "generateMock: true", callIsFirst ? [call, sibling] : [sibling, call]),
		]
		let owner = callIsFirst ? "Filler" : "Shed"
		await expectError("App", "\(owner).swift", Self.message(of: .otherType, property: "gear", owner: owner, built: "Gear", existential: "any Cog", wrapper: "ErasedInstantiator"), modules: Self.modules(lamp: "generateMock: .public", place: Self.plainPlace, app: app))
	}

	// MARK: Mismatches

	/// What an erased instantiator forwards against what the type it builds takes.
	enum Mismatch: CaseIterable {
		/// Without the error, the code compiles and drops the element.
		case elementNothingForwards
		/// Without the error, the code does not compile.
		case otherType
		case optionalType
		case superclass
		case otherLabels
		case noLabels
		case tupleOfOneForwardedValue
		/// Without the error, the code compiles and hands the right value on, as the error's spelling does.
		case optionalForwardedType
		case erasedForwardedType
		case superclassForwardedType
		case typealiasOfForwardedType
		case swappedLabels

		/// The first generic argument as declared.
		var declared: String {
			switch self {
			case .elementNothingForwards: "(a: Int, b: Int, c: Int)"
			case .otherType, .optionalForwardedType, .erasedForwardedType: "Int"
			case .optionalType: "Int?"
			case .superclass: "Base"
			case .otherLabels: "(x: Int, y: Int)"
			case .noLabels: "(Int, Int)"
			case .tupleOfOneForwardedValue: "(name: Int, other: Int)"
			case .superclassForwardedType: "Sub"
			case .typealiasOfForwardedType: "Count"
			case .swappedLabels: "(b: Int, a: Int)"
			}
		}

		/// What the built type forwards.
		var forwarded: [(label: String, type: String)] {
			switch self {
			case .elementNothingForwards, .otherLabels, .noLabels, .swappedLabels: [("a", "Int"), ("b", "Int")]
			case .otherType: [("name", "String")]
			case .optionalType, .tupleOfOneForwardedValue, .typealiasOfForwardedType: [("name", "Int")]
			case .optionalForwardedType: [("name", "Int?")]
			case .erasedForwardedType: [("name", "Any")]
			case .superclass: [("name", "Sub")]
			case .superclassForwardedType: [("name", "Base")]
			}
		}

		/// The first generic argument the error names.
		var expected: String {
			let forwarded = forwarded
			return forwarded.count == 1 ? forwarded[0].type : "(\(forwarded.map { "\($0.label): \($0.type)" }.joined(separator: ", ")))"
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static let plainPlace = "@Instantiated public let oil: any Oil"

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectMismatchInFiller(
		_ mismatch: Mismatch,
		wrapper: String = "ErasedInstantiator",
		house: String = "generateMock: true",
		lamp: String = "generateMock: .public",
		isBeneathFiller: Bool = false,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async {
		let instantiator = Self.instantiator(of: mismatch.declared, wrapper: wrapper)
		let owner = isBeneathFiller ? "Pump" : "Filler"
		let app = Self.gear(forwarding: mismatch.forwarded) + [
			Self.filler([isBeneathFiller ? "@Instantiated let pump: Pump" : instantiator]),
			Self.type("House", arguments: house, ["@Instantiated let lamp: Lamp"]),
		] + (isBeneathFiller ? [Self.type("Pump", [instantiator])] : [])
		await expectError("App", "\(owner).swift", Self.message(of: mismatch, property: "gear", owner: owner, built: "Gear", existential: "any Cog", wrapper: wrapper), modules: Self.modules(lamp: lamp, place: Self.plainPlace, app: app), sourceLocation: sourceLocation)
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectMismatchAtPlace(_ mismatch: Mismatch, wrapper: String = "ErasedInstantiator", lamp: String = "generateMock: .public", sourceLocation: SourceLocation = #_sourceLocation) async {
		let place = #"@Instantiated(fulfilledByType: "Oil") public let oil: \#(wrapper)<\#(mismatch.declared), any Oil>"#
		let app = [
			Self.filler(mismatch.forwarded.map { "@Forwarded let \($0.label): \($0.type)" }),
			Self.type("House", arguments: "generateMock: true", ["@Instantiated let lamp: Lamp"]),
		]
		await expectError("Kit", "Lamp.swift", Self.message(of: mismatch, property: "oil", owner: "Lamp", built: "Filler", existential: "any Oil", wrapper: wrapper), modules: Self.modules(lamp: lamp, place: place, app: app), sourceLocation: sourceLocation)
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectError(_ module: String, _ file: String, _ message: String, modules: [ModuleFixture], sourceLocation: SourceLocation = #_sourceLocation) async {
		// The first property stands beneath the attribute, the type and its initializer, and in `App` beneath the import too.
		let line = module == "Kit" ? 4 : 6
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"\(fixtures[module]![file]):\(line):5: error: \(message)"
		}, sourceLocation: sourceLocation) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	private static func message(of mismatch: Mismatch, property: String, owner: String, built: String, existential: String, wrapper: String) -> String {
		"The first generic argument of `\(property): \(wrapper)<\(mismatch.declared), \(existential)>` on `\(owner)` must be the @Forwarded properties of `\(built)`, which it builds. Declare it as `\(wrapper)<\(mismatch.expected), \(existential)>`."
	}

	private static func modules(lamp: String, place: String, app: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: [
				"public protocol Oil {}",
				"public typealias Count = Int",
				"open class Base { public init() {} }",
				"public final class Sub: Base { override public init() { super.init() } }",
				type("Wick", access: "package"),
				type("Lamp", arguments: lamp, initializer: "package", [place, "@Instantiated package let wick: Wick"]),
			]),
			ModuleFixture(name: "App", packageName: "Store", swiftFileContent: app.map { "import Kit\n\n\($0)" }, dependencies: ["Kit"]),
		]
	}

	/// The type an erased instantiator of `any Cog` builds, which forwards `forwarded`.
	private static func gear(forwarding forwarded: [(label: String, type: String)]) -> [String] {
		[
			"public protocol Cog {}",
			type("Gear", arguments: "fulfillingAdditionalTypes: [Cog.self]", conformances: ", Cog", forwarded.map { "@Forwarded let \($0.label): \($0.type)" }),
		]
	}

	private static func instantiator(of forwarded: String, wrapper: String) -> String {
		#"@Instantiated(fulfilledByType: "Gear") let gear: \#(wrapper)<\#(forwarded), any Cog>"#
	}

	private static func filler(_ declarations: [String]) -> String {
		type("Filler", arguments: "fulfillingAdditionalTypes: [Oil.self]", conformances: ", Oil", declarations)
	}

	private static func type(_ name: String, arguments: String? = nil, access: String = "public", initializer: String? = nil, conformances: String = "", _ declarations: [String] = []) -> String {
		let properties = declarations.map { declaration in
			let property = declaration[declaration.range(of: " let ")!.upperBound...]
			return (label: String(property.prefix { $0 != ":" }), declaration: String(property))
		}
		return """
		@Instantiable\(arguments.map { "(\($0))" } ?? "")
		\(access) struct \(name): Instantiable\(conformances) {
		    \(initializer ?? access) init(\(properties.map(\.declaration).joined(separator: ", "))) { \(properties.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
		\(declarations.map { "    \($0)" }.joined(separator: "\n"))
		}
		"""
	}
}
