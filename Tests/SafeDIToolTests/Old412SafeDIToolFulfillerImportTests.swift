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

/// A `fulfilledByType:` string lets a module build a type of a module that none of its files imports. The generated
/// code names that type, so the file that names it imports the module that declares it.
struct Old412SafeDIToolFulfillerImportTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests – The file that names the fulfiller imports its module

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_visitsEachGeneratorOnceCollectingFulfillers_whenEveryScreenBuildsEveryScreenOfNextLayer() async throws {
		// Three screens a layer, each building every screen of the next layer through an `Instantiator`: the places of a
		// screen share one generator, and the paths to the last layer triple with each layer. The walk that collects the
		// types a root's tree builds entered a generator again at every place, so it visited 121 generators at four layers
		// and 9,841 at eight, and 16 layers of four screens took 35 seconds; it visits the root and each screen once.
		// Only the roots of a module that holds a library type are walked this way.
		var generatorsVisited = [Int]()
		for layerCount in [4, 8] {
			var fixture = [seamFixtureType(named: "Root", isRoot: true, declarations: (0..<3).map { "@Instantiated let screen0x\($0)Builder: Instantiator<Screen0x\($0)>" }), unrelatedLibraryType]
			for layer in 0..<layerCount {
				for screen in 0..<3 {
					fixture.append(seamFixtureType(named: "Screen\(layer)x\(screen)", isFinalClass: true, declarations: layer + 1 < layerCount
							? (0..<3).map { "@Instantiated let screen\(layer + 1)x\($0)Builder: Instantiator<Screen\(layer + 1)x\($0)>" }
							: []))
				}
			}
			let workTotals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(workTotals.observer) { [fixture] in
				try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			var visited = 0
			for work in workTotals.recorded where work.step == .collectingTypesOfATree {
				visited += work.elementCount
			}
			generatorsVisited.append(visited)
		}
		#expect(generatorsVisited == [13, 25])
	}

	// MARK: Tests – Nothing changes for a build that compiles

	// MARK: Tests – What makes the fulfiller visible

	// MARK: Tests – Which module declares the name

	// MARK: Tests – A type of the same name that the file does not build

	// MARK: Tests – A type another type’s declaration fulfills

	// MARK: Tests – A module named with a keyword

	// MARK: Tests – An added import agrees with the module's files SafeDI does not read

	// MARK: Tests – A mock imports the module of each type it names

	// MARK: Tests – A listed mock imports the module of the type it extends

	// MARK: Private

	private var filesToDelete: [URL]

	/// Re-exports the module that declares the fulfiller, so a file that imports it reaches the fulfiller.
	private static let reexport = ModuleFixture(name: "Reexport", packageName: "App", swiftFileContent: ["@_exported import Impl\n"], dependencies: ["Impl"])

	/// Declares a hand-written mock of the fulfiller `impl` declares, in a module of its own.
	private static let fakesExtendingDefaultThing = ModuleFixture(name: "Fakes", packageName: "App", swiftFileContent: ["""
	import Impl

	@Instantiable(mockOnly: true, customMockName: "fake")
	extension DefaultThing: Instantiable {
	    public static func fake() -> DefaultThing {
	        DefaultThing()
	    }
	}
	"""], dependencies: ["Impl"])

	private static func mockedRoot(importing moduleName: String, declaration: String, propertyType: String) -> String {
		"""
		import \(moduleName)

		@Instantiable(isRoot: true, generateMock: true)
		public struct Root: Instantiable {
		    public init(thing: \(propertyType)) {
		        self.thing = thing
		    }

		    \(declaration)
		}
		"""
	}

	private static let publicMockedFeature = """
	import Contracts

	@Instantiable(generateMock: .public)
	public struct Feature: Instantiable {
	    public init(thing: AnyThing) {
	        self.thing = thing
	    }

	    \(erasedThing)
	}
	"""

	private static let contractsSource = """
	public protocol Thing {}

	public struct AnyThing: Thing {
	    public init(_ thing: some Thing) {
	        self.thing = thing
	    }

	    let thing: any Thing
	}
	"""

	private static let contracts = ModuleFixture(name: "Contracts", packageName: "App", swiftFileContent: [contractsSource])

	private static let defaultThing = """
	import Contracts

	@Instantiable
	public struct DefaultThing: Instantiable, Thing {
	    public init() {}
	}
	"""

	/// A plain type with the name of the fulfiller `impl` declares.
	private static let otherDeclaringPlainDefaultThing = ModuleFixture(name: "Other", packageName: "App", swiftFileContent: ["public struct DefaultThing {\n    public init() {}\n}\n"])

	/// A module whose string names the fulfiller `impl` declares, in a type no tree of a module that reads it reaches.
	private static let sideReadingStringItDoesNotBuild = ModuleFixture(name: "Side", packageName: "App", swiftFileContent: ["import Contracts\n\n" + seamFixtureType(named: "Unbuilt", declarations: [erasedThing])], dependencies: ["Contracts", "Impl"])

	/// The fulfiller fulfills `Thing` by its own declaration, so no property’s declaration names it.
	private static let implFulfillingThing = ModuleFixture(name: "Impl", packageName: "App", swiftFileContent: ["""
	import Contracts

	@Instantiable(fulfillingAdditionalTypes: [(any Thing).self])
	public struct DefaultThing: Instantiable, Thing {
	    public init() {}
	}
	"""], dependencies: ["Contracts"])

	/// Declares a type that a module of test support generates the mock of.
	private static let sideKit = ModuleFixture(name: "SideKit", packageName: "App", swiftFileContent: [
		seamFixtureType(named: "SideFeature", declarations: ["@Instantiated let clock: Clock"]),
		clock,
	])

	/// A module of test support: its only file lists the type another module declares, so none of its files imports that module.
	private static let testSupport = ModuleFixture(
		name: "TestSupport",
		packageName: "App",
		swiftFileContentByFilePath: ["SafeDIConfiguration.swift": #"#SafeDIConfiguration(additionalMocksToGenerate: ["SideFeature"])"#],
		dependencies: ["SideKit"],
	)

	private static let clock = seamFixtureType(named: "Clock", declarations: [])

	private static let impl = ModuleFixture(name: "Impl", packageName: "App", swiftFileContent: [defaultThing], dependencies: ["Contracts"])

	/// The fulfiller has a dependency of its own, so a mock's configuration file names it.
	private static let implWithChild = ModuleFixture(name: "Impl", packageName: "App", swiftFileContent: ["""
	import Contracts

	@Instantiable
	public struct DefaultThing: Instantiable, Thing {
	    public init(clock: Clock) {
	        self.clock = clock
	    }

	    @Instantiated let clock: Clock
	}
	""", clock], dependencies: ["Contracts"])

	private static let erasedThing = #"@Instantiated(fulfilledByType: "DefaultThing", erasedToConcreteExistential: true) let thing: AnyThing"#

	private static let root = "import Contracts\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: [erasedThing])

	private static let mockedFeature = """
	import Contracts

	@Instantiable(generateMock: true)
	public struct Feature: Instantiable {
	    public init(thing: AnyThing) {
	        self.thing = thing
	    }

	    \(erasedThing)
	}
	"""
}

/// An import of the module that declares a fulfiller in a file SafeDI does not read, with how the generated file must
/// import that module for the two to compile side by side.
enum Old412UnreadFileImport: CaseIterable {
	case internalLevel
	case packageLevel
	case publicLevel
	case noLevel
	case internalImportOfOneType
	case implementationOnly
	case implementationOnlyAtInternalLevel

	var source: String {
		switch self {
		case .internalLevel:
			"internal import Impl"
		case .packageLevel:
			"package import Impl"
		case .publicLevel:
			"public import Impl"
		case .noLevel:
			"import Impl"
		case .internalImportOfOneType:
			"internal import struct Impl.DefaultThing"
		case .implementationOnly:
			"@_implementationOnly import Impl"
		case .implementationOnlyAtInternalLevel:
			"@_implementationOnly internal import Impl"
		}
	}

	var expectedGeneratedImport: String {
		switch self {
		case .internalLevel, .packageLevel, .internalImportOfOneType:
			"internal import Impl"
		case .publicLevel, .noLevel:
			"import Impl"
		case .implementationOnly:
			"@_implementationOnly import Impl"
		case .implementationOnlyAtInternalLevel:
			"@_implementationOnly internal import Impl"
		}
	}
}

/// A type the module declares with the name of a fulfiller of another module that is not what the name finds in a
/// generated file.
enum Old412OwnTypeThatShadowsNothing: CaseIterable {
	case fileprivateType
	case nestedType
	case nestedInExtension

	var source: String {
		switch self {
		case .fileprivateType:
			"fileprivate struct DefaultThing {}\n"
		case .nestedType:
			"enum Space {\n    struct DefaultThing {}\n}\n"
		case .nestedInExtension:
			"struct Space {}\n\nextension Space {\n    struct DefaultThing {}\n}\n"
		}
	}
}

/// A property a `fulfilledByType:` string fulfills, with what the root that declares it generates.
enum Old412FulfilledProperty: CaseIterable {
	case erasedInstantiator
	case castToExistential

	var declaration: String {
		switch self {
		case .erasedInstantiator:
			#"@Instantiated(fulfilledByType: "DefaultThing", erasedToConcreteExistential: true) let thingBuilder: ErasedInstantiator<(), AnyThing>"#
		case .castToExistential:
			#"@Instantiated(fulfilledByType: "DefaultThing") let thing: any Thing"#
		}
	}

	var expectedImports: [String] {
		switch self {
		case .erasedInstantiator, .castToExistential:
			["Contracts", "Impl"]
		}
	}

	var expectedBody: String {
		switch self {
		case .erasedInstantiator:
			"""
			extension Root {
			    public init() {
			        func __safeDI_thingBuilder() -> DefaultThing {
			            DefaultThing()
			        }
			        let thingBuilder = ErasedInstantiator<(), AnyThing> {
			            AnyThing(__safeDI_thingBuilder())
			        }
			        self.init(thingBuilder: thingBuilder)
			    }
			}
			"""
		case .castToExistential:
			"""
			extension Root {
			    public init() {
			        let thing: any Thing = DefaultThing()
			        self.init(thing: thing)
			    }
			}
			"""
		}
	}
}
