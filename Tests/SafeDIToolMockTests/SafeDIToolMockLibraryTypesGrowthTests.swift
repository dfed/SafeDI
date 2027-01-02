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

/// How the mock code of 2.4.7 grows where mocks build library types (`generateDependencyTree: true`) or types of another
/// module inline. A chain of n library types, each with a mock, builds the next: a module's mock text grows with n where
/// they are linked by plain values, and no faster than published SafeDI 2.4.6's where thread-safe builders link them. A
/// type that many mocks of a module reach is bound once.
struct SafeDIToolMockLibraryTypesGrowthTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTextGrowingWithChain_whenMockedLibraryTypesOfOneModuleBuildEachOther() async throws {
		try await expectLinear(sizesOfChainsInOneModule(link: .plain))
	}

	/// Each mock holds the functions of the whole chain beneath it, as in 2.4.6, whose functions and characters for 8, 16 and
	/// 32 types are the limits here.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesNoMoreThanReleased_whenThreadSafeBuildersLinkMockedLibraryTypesOfOneModule() async throws {
		let sizes = try await sizesOfChainsInOneModule(link: .threadSafeBuilder)
		#expect(sizes.map(\.functionCount) == [35, 135, 527])
		for (size, releasedCharacterCount) in zip(sizes, [37_471, 127_771, 562_899]) {
			#expect(size.characterCount <= releasedCharacterCount, "\(sizes)")
		}
	}

	/// Each type stands in a module of its own, so a module's mock builds the types of all modules beneath it inline. The
	/// first module's text grows with their number.
	@Test(arguments: Link.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTextGrowingWithChainInEachModule_whenMockedLibraryTypesOfManyModulesBuildEachOther(link: Link) async throws {
		var sizes = [Size]()
		for length in [8, 16, 32] {
			let modules = (0..<length).reversed().map { number in
				let modulesBeneath = (number + 1..<length).map { "Module\(Self.padded($0))" }
				return ModuleFixture(
					name: "Module\(Self.padded(number))",
					packageName: "Shop",
					swiftFileContent: [modulesBeneath.map { "import \($0)\n" }.joined() + Self.libraryType(number: number, length: length, link: link)],
					dependencies: modulesBeneath,
				)
			}
			try await sizes.append(size(of: "Module\(Self.padded(0))", in: modules))
		}
		expectLinear(sizes)
	}

	/// 1, 10 and 100 mocks of a module each build the same eight library types of another module, four at plain places and
	/// four beneath a thread-safe builder. The library binds its own trees in the steps it takes where no mock builds its
	/// types, twelve of them to read the order its values are listed in. The eight types are bound once for the mocks' module, so each mock adds eight steps: three bind its own type,
	/// and five put it in the order of the module's types, one for it and two for each of its two children.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_bindsSharedTypesOnce_whenManyMocksBuildOtherModulesLibraryTypes() async throws {
		var bindings = [Int]()
		for mockCount in [0, 1, 10, 100] {
			let workTotals = GenerationWorkTotals()
			var filesMade = [URL]()
			defer { filesToDelete += filesMade }
			let modules = Self.mocksOverSharedChains(mockCount: mockCount)
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
			}
			bindings.append(workTotals.recorded.filter { $0.step == .bindingTypeBodies }.map(\.elementCount).reduce(0, +))
		}
		#expect(bindings == [54, 88, 160, 880])
	}

	/// 1, 10 and 100 mocks of a module each build the same four library types of another module beneath a thread-safe
	/// builder: each mock holds the four functions, as in 2.4.6.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesAsManyThreadSafeFunctionsAsReleased_whenManyMocksBuildOtherModulesLibraryTypes() async throws {
		var functionCounts = [Int]()
		for mockCount in [1, 10, 100] {
			let text = try await text(of: "Mid", in: Self.mocksOverSharedChains(mockCount: mockCount))
			functionCounts.append(text.components(separatedBy: "\n").count { $0.contains("nonisolated func ") })
		}
		#expect(functionCounts == [4, 40, 400])
	}

	/// A mock offers a value that is read only beneath a builder of its label, above a chain of 8, 16 and 32 types: finding
	/// it takes the same steps for each type of the chain.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsValueReadBeneathBuilderOfItsLabelInStepsGrowingWithTypes() async throws {
		var steps = [Int]()
		for length in [8, 16, 32] {
			let workTotals = GenerationWorkTotals()
			var filesMade = [URL]()
			defer { filesToDelete += filesMade }
			let links = (0..<length).map { Self.libraryType(number: $0, length: length, link: .plain, attributes: "") }
			let types = Self.typesOfferingValueBeneathBuilderOfItsLabel + "\n" + links.joined(separator: "\n")
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [types])], integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
			}
			steps.append(workTotals.recorded.filter { $0.step == .workingOutMockParameters }.map(\.elementCount).reduce(0, +))
		}
		#expect(steps == [281, 401, 641])
	}

	/// Mocks that each build the next stand above types without a mock, the last of which are `Orchard`, `Bough` and `Picker`.
	/// What each mock reads is worked out once for the module, so one more mock adds the same steps however many types stand
	/// beneath it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsValueReadBeneathBuilderOfItsLabelInStepsGrowingWithMocksPlusTypes_whenMocksBuildOneAnother() async throws {
		func link(_ name: String, builds next: String, isMocked: Bool) -> String {
			"""
			@Instantiable\(isMocked ? "(generateMock: true)" : "")
			public final class \(name): Instantiable {
			    public init(next: \(next)) { self.next = next }
			    @Instantiated let next: \(next)
			}
			"""
		}
		var steps = [Int]()
		for (mockCount, typeCount) in [(4, 8), (8, 8), (4, 16), (8, 16), (16, 8)] {
			let workTotals = GenerationWorkTotals()
			var filesMade = [URL]()
			defer { filesToDelete += filesMade }
			let mocks = (0..<mockCount).map { link("Mocked\($0)", builds: $0 + 1 < mockCount ? "Mocked\($0 + 1)" : "Plain0", isMocked: true) }
			let plain = (0..<typeCount).map { link("Plain\($0)", builds: $0 + 1 < typeCount ? "Plain\($0 + 1)" : "Orchard", isMocked: false) }
			let types = ([Self.typesOfferingValueBeneathBuilderOfItsLabel.replacingOccurrences(of: "(generateMock: true)", with: ""), Self.libraryType(number: 0, length: 1, link: .plain, attributes: "")] + mocks + plain).joined(separator: "\n")
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [types])], integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
			}
			steps.append(workTotals.recorded.filter { $0.step == .workingOutMockParameters }.map(\.elementCount).reduce(0, +))
		}
		// Doubling the mocks adds as many steps over 16 types as over 8.
		#expect(steps == [541, 793, 701, 953, 1_297])
	}

	/// Public mocks that each build a type of another module, beside one that builds a type of every module. All those types
	/// receive one `theme`. A mock looks only at the modules beneath it that receive its parameter’s label, so one more mock
	/// adds the same steps however many modules of the project receive the label.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsModulesThatReceiveParameterInStepsGrowingWithMocksPlusModules_whenModulesReceiveOneLabel() async throws {
		var steps = [Int]()
		for (mockCount, moduleCount) in [(8, 16), (16, 16), (8, 32), (16, 32)] {
			let workTotals = GenerationWorkTotals()
			var filesMade = [URL]()
			defer { filesToDelete += filesMade }
			let kit = ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["public final class Theme { public init() {} }"])
			let rows = (0..<moduleCount).map { index in
				ModuleFixture(
					name: "Rows\(index)",
					packageName: "Shop",
					swiftFileContent: ["""
					import Kit

					@Instantiable
					public final class Row\(index): Instantiable {
					    public init(theme: Theme) { self.theme = theme }
					    @Received let theme: Theme
					}
					"""],
					dependencies: ["Kit"],
				)
			}
			func screen(_ name: String, rows: Range<Int>) -> String {
				"""
				@Instantiable(generateMock: .public)
				public final class \(name): Instantiable {
				    public init(\(rows.map { "row\($0): Row\($0)" }.joined(separator: ", "))) { \(rows.map { "self.row\($0) = row\($0)" }.joined(separator: "; ")) }
				    \(rows.map { "@Instantiated let row\($0): Row\($0)" }.joined(separator: "\n    "))
				}
				"""
			}
			let screens = ModuleFixture(
				name: "Screens",
				packageName: "Shop",
				swiftFileContent: [
					(["import Kit"] + (0..<moduleCount).map { "import Rows\($0)" }).joined(separator: "\n") + "\n\n"
						+ ([screen("Gallery", rows: 0..<moduleCount)] + (0..<mockCount).map { screen("Screen\($0)", rows: $0..<$0 + 1) }).joined(separator: "\n\n"),
				],
				dependencies: ["Kit"] + rows.map(\.name),
			)
			let modules = [kit] + rows + [screens]
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
			}
			steps.append(workTotals.recorded.filter { $0.step == .workingOutMockParameters }.map(\.elementCount).reduce(0, +))
		}
		#expect(steps == [440, 584, 728, 872])
	}

	/// A mocked screen holds 8, 16 and 32 places that the test fills, and a room beneath it holds an optional place of each of
	/// their labels, whose override is bound apart from the label. All of them are named apart from the names of `mock()` at
	/// once, so each more label adds the same steps.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_namesOverridesApartInStepsGrowingWithLabels_whenMockedTypeHoldsPlacesOfTheirLabels() async throws {
		var steps = [Int]()
		for count in [8, 16, 32] {
			let workTotals = GenerationWorkTotals()
			var filesMade = [URL]()
			defer { filesToDelete += filesMade }
			func declaring(_ declaration: (Int) -> String, separator: String = "\n    ") -> String {
				(0..<count).map(declaration).joined(separator: separator)
			}
			let types = """
			\(declaring({ "public protocol Header\($0): AnyObject {}" }, separator: "\n"))
			@Instantiable
			public final class Room: Instantiable {
			    public init(\(declaring({ "header\($0): (any Header\($0))?" }, separator: ", "))) { \(declaring({ "self.header\($0) = header\($0)" }, separator: "; ")) }
			    \(declaring { "@Instantiated(onlyIfAvailable: true) public let header\($0): (any Header\($0))?" })
			}
			@Instantiable(generateDependencyTree: true, generateMock: true)
			public final class Screen: Instantiable {
			    public init(\(declaring({ "header\($0): any Header\($0)" }, separator: ", ")), roomBuilder: Instantiator<Room>) { \(declaring({ "self.header\($0) = header\($0)" }, separator: "; ")); self.roomBuilder = roomBuilder }
			    \(declaring { "@Instantiated public let header\($0): any Header\($0)" })
			    @Instantiated public let roomBuilder: Instantiator<Room>
			}
			"""
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [types])], integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
			}
			steps.append(workTotals.recorded.filter { $0.step == .workingOutMockParameters }.map(\.elementCount).reduce(0, +))
		}
		#expect(steps == [105, 185, 345])
	}

	// MARK: Private

	/// The mock of `Orchard` offers `leaf: Orchard`, which only `Bough` reads, beneath the builder `leaf` that `Picker`
	/// receives. `Orchard` builds the chain.
	private static let typesOfferingValueBeneathBuilderOfItsLabel = """
	@Instantiable(generateMock: true)
	public final class Orchard: Instantiable {
	    public init(boughBuilder: Instantiator<Bough>, pickerBuilder: Instantiator<Picker>, shelf: Shelf00) { self.boughBuilder = boughBuilder; self.pickerBuilder = pickerBuilder; self.shelf = shelf }
	    @Instantiated let boughBuilder: Instantiator<Bough>
	    @Instantiated let pickerBuilder: Instantiator<Picker>
	    @Instantiated let shelf: Shelf00
	}
	@Instantiable
	public final class Bough: Instantiable {
	    public init(orchard: Orchard, leaf: Orchard?) { self.orchard = orchard; self.leaf = leaf }
	    @Instantiated let orchard: Orchard
	    @Received(onlyIfAvailable: true) let leaf: Orchard?
	}
	@Instantiable
	public final class Picker: Instantiable {
	    public init(leaf: Instantiator<Orchard>) { self.leaf = leaf }
	    @Received let leaf: Instantiator<Orchard>
	}
	"""

	enum Link: CaseIterable, CustomTestStringConvertible {
		case plain
		case threadSafeBuilder

		var testDescription: String {
			switch self {
			case .plain: "plain"
			case .threadSafeBuilder: "thread-safe builder"
			}
		}

		func property(of type: String) -> (label: String, type: String) {
			switch self {
			case .plain: ("next", type)
			case .threadSafeBuilder: ("nextBuilder", "SendableInstantiator<\(type)>")
			}
		}
	}

	private struct Size {
		let functionCount: Int
		let characterCount: Int
	}

	private var filesToDelete: [URL]

	/// Expects each doubling of the chain to add twice what the doubling before it added: exactly, for the functions, and
	/// to a tenth, for the text, whose numbers get longer.
	private func expectLinear(_ sizes: [Size], sourceLocation: SourceLocation = #_sourceLocation) {
		#expect(sizes[0].functionCount < sizes[1].functionCount, "\(sizes)", sourceLocation: sourceLocation)
		#expect(sizes[2].functionCount - sizes[1].functionCount == 2 * (sizes[1].functionCount - sizes[0].functionCount), "\(sizes)", sourceLocation: sourceLocation)
		#expect(10 * (sizes[2].characterCount - sizes[1].characterCount) <= 22 * (sizes[1].characterCount - sizes[0].characterCount), "\(sizes)", sourceLocation: sourceLocation)
	}

	/// The sizes of a module of 8, 16 and 32 mocked library types that each build the next.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func sizesOfChainsInOneModule(link: Link) async throws -> [Size] {
		var sizes = [Size]()
		for length in [8, 16, 32] {
			let types = (0..<length).map { Self.libraryType(number: $0, length: length, link: link) }
			try await sizes.append(size(of: "Feature", in: [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: types)]))
		}
		return sizes
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func size(of moduleName: String, in modules: [ModuleFixture]) async throws -> Size {
		let text = try await text(of: moduleName, in: modules)
		return Size(functionCount: text.components(separatedBy: "\n").count { $0.contains("func __safeDI_") }, characterCount: text.count)
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func text(of moduleName: String, in modules: [ModuleFixture]) async throws -> String {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		return try #require(output.modules[moduleName]?.generatedFiles["\(moduleName).swift"])
	}

	private static func padded(_ number: Int) -> String {
		number < 10 ? "0\(number)" : "\(number)"
	}

	private static func libraryType(number: Int, length: Int, link: Link, attributes: String = "generateDependencyTree: true, generateMock: true") -> String {
		guard number + 1 < length else {
			return """
			@Instantiable\(attributes.isEmpty ? "" : "(\(attributes))")
			public final class Shelf\(padded(number)): Instantiable, Sendable {
			    public init(name: String = "shelf") { self.name = name }
			    let name: String
			}
			"""
		}
		let (label, type) = link.property(of: "Shelf\(padded(number + 1))")
		return """
		@Instantiable\(attributes.isEmpty ? "" : "(\(attributes))")
		public final class Shelf\(padded(number)): Instantiable, Sendable {
		    public init(\(label): \(type), name: String = "shelf") { self.\(label) = \(label); self.name = name }
		    @Instantiated let \(label): \(type)
		    let name: String
		}
		"""
	}

	/// `mockCount` mocks of `Mid`, each building the first four of eight library types of `Feature` at a plain place and the
	/// last four beneath a thread-safe builder.
	private static func mocksOverSharedChains(mockCount: Int) -> [ModuleFixture] {
		let attributes = "generateDependencyTree: true"
		return [
			ModuleFixture(
				name: "Feature",
				packageName: "Shop",
				swiftFileContent: (0..<4).map { libraryType(number: $0, length: 4, link: .plain, attributes: attributes) }
					+ (4..<8).map { libraryType(number: $0, length: 8, link: .plain, attributes: attributes) },
			),
			ModuleFixture(
				name: "Mid",
				packageName: "Shop",
				swiftFileContent: (0..<mockCount).map { number in
					"""
					import Feature

					@Instantiable(generateMock: true)
					public final class Page\(padded(number)): Instantiable {
					    public init(shelf: Shelf00, shelfBuilder: SendableInstantiator<Shelf04>) { self.shelf = shelf; self.shelfBuilder = shelfBuilder }
					    @Instantiated let shelf: Shelf00
					    @Instantiated let shelfBuilder: SendableInstantiator<Shelf04>
					}
					"""
				},
				dependencies: ["Feature"],
			),
		]
	}
}
