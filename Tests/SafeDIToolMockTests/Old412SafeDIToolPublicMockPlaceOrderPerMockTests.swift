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

/// Public mocks of one module that reach one type by different routes, so that a child of the type leads to an open place
/// in one mock and closes a cycle in another. A child that holds a place starts after its siblings, so each mock builds the
/// type's children in an order of its own, whichever mock the module reads first.
struct Old412SafeDIToolPublicMockPlaceOrderPerMockTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	/// The names of the module's three public mocks, by the route each reaches `Writer` by, and the fingerprint of the
	/// mock named `reader`.
	struct MockNames {
		/// Reaches `Writer` through `Badge`, so `Writer`'s `vendingBuilder` closes the cycle there and is handed to the place.
		let reader: String
		/// Reaches `Writer` first, so `Writer`'s `vendingBuilder` leads to a place there.
		let other: String
		/// Reaches `Writer` through `Badge` under another label.
		let third: String
		let fingerprint: String
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_spellsKeyOfTheTypesItsOwnPlacesReorder_whenManyMocksReachThem() async throws {
		// Each mock spells the order of the writers its own places reorder, so twice the mocks or twice the writers beneath
		// each mock take twice the work.
		var elementCounts = [Int]()
		for (mockCount, writerCount) in [(50, 2), (100, 2), (200, 2), (50, 4)] {
			let keyCount = GenerationWorkCount(of: [.keyingRowsReorderedByPlaces])
			_ = try await GenerationWork.$observer.withValue(keyCount.observer) {
				try await heldWriterRowCount(mockCount: mockCount, writerCount: writerCount)
			}
			elementCounts.append(keyCount.elementCount)
		}
		#expect(elementCounts == [300, 600, 1_200, 600])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// How many rows of the writers' edges the module takes (`TypeFactsModuleEdges`) when `mockCount` public mocks reach
	/// `writerCount` writers, each of which holds a place.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func heldWriterRowCount(mockCount: Int, writerCount: Int) async throws -> Int {
		let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsModuleEdgesObservation.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		try await TypeFactsModuleEdgesObservation.$heldObserver.withValue(TaskLocalFunction { continuation.yield($0) }) {
			_ = try await executeSafeDIToolTest(
				swiftFileContent: Self.writers(count: writerCount) + (0..<mockCount).map { index in
					let hub = index.isMultiple(of: 2) ? "BadgeHub" : "WriterHub"
					return """
					@Instantiable(generateMock: .public)
					public final class Mock\(index): Instantiable {
					    init(hub: \(hub)) {
					        self.hub = hub
					    }

					    @Instantiated let hub: \(hub)
					}
					"""
				},
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesMade,
				skipCompileVerification: true,
			)
		}
		continuation.finish()
		var rowCount = 0
		for await observation in stream where observation.declaration.hasPrefix("Writer") && !observation.declaration.hasPrefix("WriterHub") {
			rowCount += 1
		}
		return rowCount
	}

	/// `count` pairs of a `Writer` that holds a place and the `Badge` it builds and is built by; `BadgeHub`, which builds
	/// every badge, and `WriterHub`, which builds every writer.
	private static func writers(count: Int) -> [String] {
		func hub(named name: String, declarations: [(label: String, type: String, attribute: String)]) -> String {
			"""
			@Instantiable
			final class \(name): Instantiable {
			    init(\(declarations.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(declarations.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(declarations.map { "    \($0.attribute) let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}
			"""
		}
		return ["public protocol PlaceProviding {}\n\npublic protocol Vending {}"]
			+ (0..<count).flatMap { index in
				[
					hub(named: "Writer\(index)", declarations: [
						("place\(index)Builder", "ErasedInstantiator<(), any PlaceProviding>", "@Instantiated(fulfilledByType: \"PlaceType\(index)\")"),
						("vending\(index)Builder", "ErasedInstantiator<(), any Vending>", "@Instantiated(fulfilledByType: \"Badge\(index)\")"),
					]),
					hub(named: "Badge\(index)", declarations: [
						("innerWriter\(index)Builder", "Instantiator<Writer\(index)>", "@Instantiated"),
					]).replacingOccurrences(of: ": Instantiable {", with: ": Vending, Instantiable {"),
				]
			}
			+ [
				hub(named: "BadgeHub", declarations: (0..<count).map { ("vending\($0)Builder", "ErasedInstantiator<(), any Vending>", "@Instantiated(fulfilledByType: \"Badge\($0)\")") }),
				hub(named: "WriterHub", declarations: (0..<count).map { ("outerWriter\($0)Builder", "Instantiator<Writer\($0)>", "@Instantiated") }),
			]
	}

	/// `Writer` and `Badge` build each other through builders, and `Writer` holds the open place `placeBuilder`. Neither is
	/// public, so another module builds them only through a public mock.
	private static func library(reader: String, other: String, third: String) -> [String] {
		[
			"""
			public protocol PlaceProviding {}

			public protocol Vending {}
			""",
			"""
			@Instantiable
			final class Writer: Instantiable {
			    init(placeBuilder: ErasedInstantiator<(), any PlaceProviding>, vendingBuilder: ErasedInstantiator<(), any Vending>) {
			        self.placeBuilder = placeBuilder
			        self.vendingBuilder = vendingBuilder
			    }

			    @Instantiated(fulfilledByType: "PlaceType") let placeBuilder: ErasedInstantiator<(), any PlaceProviding>
			    @Instantiated(fulfilledByType: "Badge") let vendingBuilder: ErasedInstantiator<(), any Vending>
			}
			""",
			"""
			@Instantiable
			final class Badge: Vending, Instantiable {
			    init(innerWriterBuilder: Instantiator<Writer>) {
			        self.innerWriterBuilder = innerWriterBuilder
			    }

			    @Instantiated let innerWriterBuilder: Instantiator<Writer>
			}
			""",
			"""
			@Instantiable(generateMock: .public)
			public final class \(reader): Instantiable {
			    init(vendingBuilder: ErasedInstantiator<(), any Vending>) {
			        self.vendingBuilder = vendingBuilder
			    }

			    @Instantiated(fulfilledByType: "Badge") let vendingBuilder: ErasedInstantiator<(), any Vending>
			}
			""",
			"""
			@Instantiable(generateMock: .public)
			public final class \(other): Instantiable {
			    init(outerWriterBuilder: Instantiator<Writer>) {
			        self.outerWriterBuilder = outerWriterBuilder
			    }

			    @Instantiated let outerWriterBuilder: Instantiator<Writer>
			}
			""",
			"""
			@Instantiable(generateMock: .public)
			public final class \(third): Instantiable {
			    init(badgeBuilder: Instantiator<Badge>) {
			        self.badgeBuilder = badgeBuilder
			    }

			    @Instantiated let badgeBuilder: Instantiator<Badge>
			}
			""",
		]
	}

	/// The type that fulfills the place, which receives what `Writer` builds before it, and a type whose mock calls the public
	/// mock of `reader`.
	private static func app(reader: String) -> [String] {
		[
			"""
			import Library

			@Instantiable
			public final class PlaceType: PlaceProviding, Instantiable {
			    public init(vendingBuilder: ErasedInstantiator<(), any Vending>) {
			        self.vendingBuilder = vendingBuilder
			    }

			    @Received let vendingBuilder: ErasedInstantiator<(), any Vending>
			}
			""",
			"""
			import Library

			@Instantiable(generateMock: true)
			public final class Shop: Instantiable {
			    public init(screenBuilder: Instantiator<\(reader)>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let screenBuilder: Instantiator<\(reader)>
			}
			""",
		]
	}
}
