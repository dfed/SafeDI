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

/// The growth debt of mocks: work that grows faster than an app does, held at exact counts for three sizes so that it gets
/// no worse. Each shape is one that a
/// step visits again for each mock, loop or value; none takes more time, memory or text than in 2.4.6.
struct SafeDIToolMockGrowthInHeldWorkTests: ~Copyable {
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

	/// 5, 10 and 20 of what each shape repeats. A mock writes the functions of the types it builds itself, so what a mock
	/// settles grows with the mocks times the types beneath each, as the text does.
	@Test(arguments: Shape.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsFasterThanTheAppOnlyInListedDebt_whenAppDoubles(shape: Shape) async throws {
		var workBySize = [[GenerationWork.Step: Int]]()
		for size in [5, 10, 20] {
			let workTotals = GenerationWorkTotals()
			var filesMade = [URL]()
			defer { filesToDelete += filesMade }
			try await GenerationWork.$observer.withValue(workTotals.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: shape.modules(size: size), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
			}
			workBySize.append(workTotals.recorded.reduce(into: [:]) { $0[$1.step, default: 0] += $1.elementCount })
		}
		var stepsThatGrowFaster = [GenerationWork.Step: [Int]]()
		for step in Self.stepsOfMocks {
			let counts = workBySize.map { $0[step, default: 0] }
			if counts[2] - counts[1] > 2 * (counts[1] - counts[0]) {
				stepsThatGrowFaster[step] = counts
			}
		}
		#expect(stepsThatGrowFaster == shape.growthDebt)
	}

	// MARK: Shapes

	enum Shape: CaseIterable {
		/// Mocked types that each build the next, the last of which calls a public mock whose place the module fills.
		case chainOfMocksAboveCall
		/// Mocked types that each hold a builder of the next, under a label that ends in `Builder`.
		case chainOfMocksWithBuilderLabels
		/// Mocked types that each build one shared type, which holds as many types that each call a public mock.
		case mocksOverTypesThatCallPublicMock
		/// Mocked types of one loop, every one of which declares a label whose value one of them opens as often.
		case loopThatDeclaresLabelOfManyValues
		/// Loops apart from one another, each entered by a mock of its own.
		case separateLoops
		/// Mocked types that each build a shared type and the next, the last of which leaves two values open.
		case chainOfMocksOverSharedType
		/// Public mocks that each build the next and receive a value of their own.
		case chainOfPublicMocksWithValues
		/// Public mocks that each build the next and receive a value the public mock at the end leaves to its callers.
		case chainOfPublicMocksReceivingOmittedValue
		/// Mocked types that each read one shared label as a type of their own, once required and once only if available.
		case mocksThatReadOneLabelAsTypesOfTheirOwn
		/// A loop of types that each call a public mock, which receives as many values only if available that no
		/// type of the loop declares.
		case loopThatCallsPublicMockOfUndeclaredValues
		/// The same loop, each type of which declares one of the values.
		case loopThatCallsPublicMockOfDeclaredValues
		/// Mocked types that each build one chain of as many shared types, each held in a builder whose label ends in `Builder`.
		case mocksOverChainWithBuilderLabels
		/// Public mocks that each build one shared type, beneath which as many types each receive a value of their own.
		case publicMocksOverTypesThatReceiveValues
		/// Mocked types that each build one chain of as many shared types, whose end builds a public mock and what the mock omits.
		case mocksOverChainThatProvidesOmittedValue
		/// One public mock of as many types that each leave a builder of a label of their own to its callers.
		case publicMockOfTypesThatLeaveBuilders
		/// One mocked type that calls as many public mocks, each with a place that a type of the module fills.
		case mockThatFillsManyPublicMocks

		/// The steps that grow by more than twice where the shape doubles, with their work at each size.
		@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
		var growthDebt: [GenerationWork.Step: [Int]] {
			switch self {
			case .chainOfMocksAboveCall:
				[.settlingReadsOfMock: [34, 89, 274]]
			case .chainOfMocksWithBuilderLabels:
				[:]
			case .mocksOverTypesThatCallPublicMock:
				[.settlingReadsOfMock: [46, 141, 481]]
			case .loopThatDeclaresLabelOfManyValues:
				// The parameters' steps count the values beneath each way out of the loop too.
				[.listingRowsOfMockParameters: [35, 120, 440], .settlingReadsOfMock: [765, 5_030, 36_060], .workingOutMockParameters: [525, 1_250, 3_300]]
			case .separateLoops:
				[:]
			case .chainOfMocksOverSharedType:
				[.settlingReadsOfMock: [148, 668, 2_833], .workingOutMockParameters: [342, 842, 2_292]]
			case .chainOfPublicMocksWithValues:
				// Each mock asks which modules receive the values it takes, once for each parameter its `mock()` spells.
				[.settlingReadsOfMock: [85, 670, 5_340], .workingOutMockParameters: [188, 458, 1_223]]
			case .chainOfPublicMocksReceivingOmittedValue:
				[.settlingReadsOfMock: [122, 387, 1_367]]
			case .mocksThatReadOneLabelAsTypesOfTheirOwn:
				[:]
			case .loopThatCallsPublicMockOfUndeclaredValues:
				[.findingReceivesHandedOnInLoops: [88, 268, 928], .settlingReadsOfMock: [233, 863, 3_323]]
			case .loopThatCallsPublicMockOfDeclaredValues:
				[.findingReceivesHandedOnInLoops: [140, 470, 1_730], .settlingReadsOfMock: [202, 852, 3_502]]
			case .mocksOverChainWithBuilderLabels:
				[:]
			case .publicMocksOverTypesThatReceiveValues:
				[:]
			case .mocksOverChainThatProvidesOmittedValue:
				[.settlingReadsOfMock: [41, 131, 461]]
			case .publicMockOfTypesThatLeaveBuilders:
				[:]
			case .mockThatFillsManyPublicMocks:
				[:]
			}
		}

		func modules(size: Int) -> [ModuleFixture] {
			let numbers = 0..<size
			switch self {
			case .chainOfMocksAboveCall:
				return Self.calling(numbers.map { Self.type("Link\($0)", .mock, [("@Instantiated", "next", "Link\($0 + 1)")]) } + [Self.type("Link\(size)", .mock, [("@Instantiated", "shelf", "Shelf")])])
			case .chainOfMocksWithBuilderLabels:
				return [Self.module("App", numbers.map { Self.type("Link\($0)", .mock, [("@Instantiated", "next\($0)Builder", "Instantiator<Link\($0 + 1)>")]) } + [Self.type("Link\(size)", .mock, [])])]
			case .mocksOverTypesThatCallPublicMock:
				return Self.calling(
					[Self.type("Shared", .plain, numbers.map { ("@Instantiated", "case\($0)", "Case\($0)") })]
						+ numbers.map { Self.type("Case\($0)", .plain, [("@Instantiated", "shelf", "Shelf")]) }
						+ numbers.map { Self.type("Page\($0)", .mock, [("@Instantiated", "shared", "Shared")]) },
				)
			case .loopThatDeclaresLabelOfManyValues:
				return [Self.module(
					"App",
					["public struct Other { public init() {} }"]
						+ numbers.flatMap { ["public struct Value\($0) { public init() {} }", Self.type("Leaf\($0)", .plain, [("@Instantiated", "value", "Value\($0)")])] }
						+ numbers.map { number in
							let isLast = number + 1 == size
							return Self.type("Link\(number)", .mock, [("@Received", "value", "Other"), isLast ? ("@Instantiated", "firstBuilder", "Instantiator<Link0>") : ("@Instantiated", "next", "Link\(number + 1)")] + (isLast ? numbers.map { ("@Instantiated", "leaf\($0)", "Leaf\($0)") } : []))
						},
				)]
			case .separateLoops:
				return [Self.module("App", numbers.flatMap { number in
					[
						"public struct Tag\(number) { public init() {} }",
						Self.type("Screen\(number)", .plain, [("@Instantiated", "tag\(number)", "LazilyInstantiated<Tag\(number)>"), ("@Instantiated", "editor\(number)Builder", "Instantiator<Editor\(number)>")]),
						Self.type("Editor\(number)", .plain, [("@Instantiated", "reader\(number)", "Reader\(number)"), ("@Instantiated", "other\(number)", "Other\(number)"), ("@Instantiated", "screen\(number)Builder", "Instantiator<Screen\(number)>")]),
						Self.type("Reader\(number)", .plain, [("@Received", "tag\(number)", "Tag\(number)")]),
						Self.type("Other\(number)", .plain, [("@Received(onlyIfAvailable: true)", "tag\(number)", "LazilyInstantiated<Tag\(number)>?")]),
						Self.type("Home\(number)", .mock, [("@Instantiated", "child\(number)Builder", "Instantiator<Editor\(number)>")]),
					]
				})]
			case .chainOfMocksOverSharedType:
				return [Self.module(
					"App",
					["public struct First {}\npublic struct Second {}\npublic struct Third {}", Self.type("Shared", .plain, [("@Instantiated", "first", "First")])]
						+ numbers.map { Self.type("Link\($0)", .mock, [("@Instantiated", "shared", "Shared"), ("@Instantiated", "next", "Link\($0 + 1)")]) }
						+ [Self.type("Link\(size)", .mock, [("@Instantiated", "second", "Second"), ("@Instantiated", "third", "Third")])],
				)]
			case .chainOfPublicMocksWithValues:
				return [Self.module(
					"App",
					numbers.map { "public struct Value\($0) { public init() {} }" }
						+ numbers.map { Self.type("Link\($0)", .publicMock, [("@Instantiated", "next", "Link\($0 + 1)"), ("@Received", "value\($0)", "Value\($0)")]) }
						+ [Self.type("Link\(size)", .publicMock, [])],
				)]
			case .chainOfPublicMocksReceivingOmittedValue:
				return [
					Self.module("Kit", ["""
					@Instantiable
					package struct Cache: Instantiable {
					    package init(filter: [3 of Int]?) { self.filter = filter }
					    @Received(onlyIfAvailable: true) let filter: [3 of Int]?
					}
					""", """
					@Instantiable(generateMock: .public)
					public struct Service: Instantiable {
					    package init(cache: Cache) { self.cache = cache }
					    @Instantiated let cache: Cache
					}
					"""]),
					Self.module("App", numbers.map { Self.type("Link\($0)", .publicMock, [("@Instantiated", "next", "Link\($0 + 1)"), ("@Received(onlyIfAvailable: true)", "filter", "[3 of Int]?")]) } + [Self.type("Link\(size)", .publicMock, [("@Instantiated", "service", "Service")])], importing: ["Kit"]),
				]
			case .mocksThatReadOneLabelAsTypesOfTheirOwn:
				return [Self.module("App", numbers.flatMap { number in
					[
						"public struct Value\(number) { public init() {} }",
						Self.type("Reader\(number)", .plain, [("@Received", "value", "Value\(number)")]),
						Self.type("Lazy\(number)", .plain, [("@Received(onlyIfAvailable: true)", "value", "LazilyInstantiated<Value\(number)>?")]),
						Self.type("Home\(number)", .mock, [("@Instantiated", "reader", "Reader\(number)"), ("@Instantiated", "lazy", "Lazy\(number)")]),
					]
				})]
			case .loopThatCallsPublicMockOfUndeclaredValues, .loopThatCallsPublicMockOfDeclaredValues:
				let values = numbers.map { ("@Received(onlyIfAvailable: true)", "value\($0)", "Value\($0)?") }
				let declaresValues = self == .loopThatCallsPublicMockOfDeclaredValues
				return [
					Self.module("Kit", numbers.map { declaresValues ? Self.type("Value\($0)", .plain, []) : "public struct Value\($0) { public init() {} }" } + [
						Self.type("Shelf", .publicMock, values).replacingOccurrences(of: "public init(", with: "init("),
					]),
					Self.module("App", numbers.map { number in
						let ownValue = declaresValues ? [("@Instantiated", "value\(number)", "Value\(number)")] : []
						return Self.type("Link\(number)", number == 0 ? .mock : .plain, ownValue + [("@Instantiated", "shelf", "Shelf"), number + 1 < size ? ("@Instantiated", "next", "Link\(number + 1)") : ("@Instantiated", "firstBuilder", "Instantiator<Link0>")])
					}, importing: ["Kit"]),
				]
			case .mocksOverChainWithBuilderLabels:
				return [Self.module(
					"App",
					numbers.map { Self.type("Link\($0)", .plain, [("@Instantiated", "next\($0)Builder", "Instantiator<Link\($0 + 1)>")]) }
						+ [Self.type("Link\(size)", .plain, [])]
						+ numbers.map { Self.type("Page\($0)", .mock, [("@Instantiated", "link", "Link0")]) },
				)]
			case .publicMocksOverTypesThatReceiveValues:
				return [Self.module(
					"App",
					numbers.map { Self.type("Value\($0)", .plain, []) }
						+ numbers.map { Self.type("Reader\($0)", .plain, [("@Received", "value\($0)", "Value\($0)")]) }
						+ [Self.type("Shelf", .plain, numbers.flatMap { [("@Instantiated", "value\($0)", "Value\($0)"), ("@Instantiated", "reader\($0)", "Reader\($0)")] })]
						+ numbers.map { Self.type("Page\($0)", .publicMock, [("@Instantiated", "shelf", "Shelf")]) },
				)]
			case .mocksOverChainThatProvidesOmittedValue:
				// `Filter` extends a type that a third module declares and `App` is no part of the package, so the public mock of
				// `Service` leaves `filter` out, while `App` can still name its type and build it.
				return [
					Self.module("Names", ["""
					@Instantiable
					public struct Names: Instantiable {
					    public init() {}
					}
					"""]),
					Self.module("Kit", ["""
					@Instantiable
					package struct Cache: Instantiable {
					    package init(filter: Names.Filter?) { self.filter = filter }
					    @Received(onlyIfAvailable: true) let filter: Names.Filter?
					}
					""", """
					extension Names {
					    @Instantiable
					    public struct Filter: Instantiable {
					        public init(service: Service?) { self.service = service }
					        @Received(onlyIfAvailable: true) let service: Service?
					    }
					}
					""", """
					@Instantiable(generateMock: .public)
					public struct Service: Instantiable {
					    package init(cache: Cache) { self.cache = cache }
					    @Instantiated let cache: Cache
					}
					"""], importing: ["Names"]),
					Self.module("App", inPackage: "Store", numbers.map { Self.type("Link\($0)", .plain, [("@Instantiated", "next", "Link\($0 + 1)")]) } + ["""
					@Instantiable
					public struct Link\(size): Instantiable {
					    public init(filter: Names.Filter, service: Service) { self.filter = filter; self.service = service }
					    @Instantiated let filter: Names.Filter
					    @Instantiated let service: Service
					}
					"""] + numbers.map { Self.type("Page\($0)", .mock, [("@Instantiated", "link", "Link0")]) }, importing: ["Kit", "Names"]),
				]
			case .publicMockOfTypesThatLeaveBuilders:
				return [Self.module(
					"App",
					["public protocol Lamp {}"]
						+ numbers.map { Self.type("Room\($0)", .plain, [("@Instantiated", "lamp\($0)Builder", "ErasedInstantiator<(), any Lamp>")]) }
						+ [Self.type("Home", .publicMock, numbers.map { ("@Instantiated", "room\($0)", "Room\($0)") })],
				)]
			case .mockThatFillsManyPublicMocks:
				return [
					Self.module("Kit", numbers.map { "public protocol Labeled\($0) {}\n\n" + Self.type("Shelf\($0)", .publicMock, [("@Instantiated", "label\($0)", "any Labeled\($0)")]).replacingOccurrences(of: "public init(", with: "init(") }),
					Self.module(
						"App",
						numbers.flatMap { number in
							[
								Self.type("Leaf\(number)", .plain, []),
								Self.type("Tag\(number)", .plain, [("@Instantiated", "leaf\(number)Builder", "Instantiator<Leaf\(number)>")])
									.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Labeled\(number).self])\n")
									.replacingOccurrences(of: ": Instantiable {", with: ": Instantiable, Labeled\(number) {"),
							]
						} + [Self.type("Home", .mock, numbers.map { ("@Instantiated", "shelf\($0)", "Shelf\($0)") })],
						importing: ["Kit"],
					),
				]
			}
		}

		private enum Mock {
			case mock
			case plain
			case publicMock
		}

		/// `types` in a module above `Kit`, whose `Shelf` has a public mock with a place that `Tag` fills.
		private static func calling(_ types: [String]) -> [ModuleFixture] {
			[
				module("Kit", ["""
				public protocol Labeled {}

				@Instantiable(generateMock: .public)
				public final class Shelf: Instantiable {
				    init(label: any Labeled) { self.label = label }
				    @Instantiated let label: any Labeled
				}
				"""]),
				module("App", ["""
				@Instantiable(fulfillingAdditionalTypes: [Labeled.self])
				public final class Tag: Instantiable, Labeled {
				    public init() {}
				}
				"""] + types, importing: ["Kit"]),
			]
		}

		private static func type(_ name: String, _ mock: Mock, _ dependencies: [(macro: String, label: String, type: String)]) -> String {
			let attribute = switch mock {
			case .mock: "@Instantiable(generateMock: true)"
			case .plain: "@Instantiable"
			case .publicMock: "@Instantiable(generateMock: .public)"
			}
			return """
			\(attribute)
			public final class \(name): Instantiable {
			    public init(\(dependencies.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) { \(dependencies.map { "self.\($0.label) = \($0.label)" }.joined(separator: "; ")) }
			    \(dependencies.map { "\($0.macro) let \($0.label): \($0.type)" }.joined(separator: "\n    "))
			}
			"""
		}

		private static func module(_ name: String, inPackage packageName: String = "Shop", _ sources: [String], importing dependencies: [String] = []) -> ModuleFixture {
			let imports = dependencies.map { "import \($0)\n\n" }.joined()
			return ModuleFixture(name: name, packageName: packageName, swiftFileContent: sources.map { imports + $0 }, dependencies: dependencies)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The steps that only mocks take.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static var stepsOfMocks: [GenerationWork.Step] {
		[.workingOutMockParameters, .listingRowsOfMockParameters, .findingReceivesHandedOnInLoops, .passingOptionalReads, .findingInlinePlacesOfMockTypes, .settlingReadsOfMock, .judgingPublicMockTierOmissionsFromPlaces]
	}
}
