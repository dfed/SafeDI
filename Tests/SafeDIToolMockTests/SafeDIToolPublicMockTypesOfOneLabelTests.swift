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

/// Which type each builder of a loop makes in a generated public `mock()`, where two builders of the loop share a label and
/// a protocol and name different types in `fulfilledByType`, and a type of the loop holds a place nothing in the module
/// fills. Each app is compiled with its generated code and a program that opens every builder and prints the type it made,
/// and the print is what published SafeDI 2.4.6 builds. Both types stand behind one protocol, so only the type tells a
/// wrong one from a right one. Under `SAFEDI_SKIP_COMPILE_CHECK` only the generation runs.
struct SafeDIToolPublicMockTypesOfOneLabelTests: ~Copyable {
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

	/// `Hall`'s `next` builds a `Studio` and `Studio`'s `next` a `Hall`. Told apart by label and protocol alone, `Hall`'s
	/// built another `Hall`. A library type with a tree of its own holds the same loop as one with only a public mock.
	@Test(arguments: ["generateMock: .public", "generateDependencyTree: true, generateMock: .public"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTypeEachBuilderNames_whenBuildersOfOneLabelAndProtocolInLoopNameDifferentTypes(houseArguments: String, isReversed: Bool) async throws {
		try await expectTypesOfDeclaredBuilders(in: [
			"House.swift": Self.house(arguments: houseArguments, isReversed: isReversed),
			"Rooms.swift": """
			@Instantiable
			public final class Hall: Instantiable, Room {
			    public init(also: ErasedInstantiator<(), any Room>, next: ErasedInstantiator<(), any Room>) {
			        self.also = also
			        self.next = next
			    }

			\(Self.arranged([
				#"@Instantiated(fulfilledByType: "Hall") public let also: ErasedInstantiator<(), any Room>"#,
				#"@Instantiated(fulfilledByType: "Studio") public let next: ErasedInstantiator<(), any Room>"#,
			], isReversed: isReversed))
			}

			@Instantiable
			public final class Studio: Instantiable, Room {
			    public init(next: ErasedInstantiator<(), any Room>, window: (any Window)?) {
			        self.next = next
			        self.window = window
			    }

			\(Self.arranged([
				#"@Instantiated(fulfilledByType: "Hall") public let next: ErasedInstantiator<(), any Room>"#,
				"@Instantiated(onlyIfAvailable: true) public let window: (any Window)?",
			], isReversed: isReversed))
			}
			""",
		])
	}

	/// `Studio` also requires a value that only `Hall` makes. With `Hall`'s builder taken for `Studio`'s, the mock handed
	/// `nil` for the value and did not compile.
	@Test(arguments: ["generateMock: .public", "generateDependencyTree: true, generateMock: .public"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTypeEachBuilderNames_whenOnlyOneOfTheTypesOfOneLabelRequiresValueOfTheOther(houseArguments: String, isReversed: Bool) async throws {
		try await expectTypesOfDeclaredBuilders(in: [
			"House.swift": Self.house(arguments: houseArguments, isReversed: isReversed),
			"Rooms.swift": """
			@Instantiable
			public final class Lamp: Instantiable {
			    public init() {}
			}

			@Instantiable
			public final class Hall: Instantiable, Room {
			    public init(also: ErasedInstantiator<(), any Room>, lamp: Lamp, next: ErasedInstantiator<(), any Room>) {
			        self.also = also
			        self.lamp = lamp
			        self.next = next
			    }

			\(Self.arranged([
				#"@Instantiated(fulfilledByType: "Hall") public let also: ErasedInstantiator<(), any Room>"#,
				"@Instantiated public let lamp: Lamp",
				#"@Instantiated(fulfilledByType: "Studio") public let next: ErasedInstantiator<(), any Room>"#,
			], isReversed: isReversed))
			}

			@Instantiable
			public final class Studio: Instantiable, Room {
			    public init(next: ErasedInstantiator<(), any Room>, light: Lamp, window: (any Window)?) {
			        self.next = next
			        self.light = light
			        self.window = window
			    }

			\(Self.arranged([
				#"@Instantiated(fulfilledByType: "Hall") public let next: ErasedInstantiator<(), any Room>"#,
				#"@Received(fulfilledByDependencyNamed: "lamp", ofType: Lamp.self) public let light: Lamp"#,
				"@Instantiated(onlyIfAvailable: true) public let window: (any Window)?",
			], isReversed: isReversed))
			}
			""",
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Opens every builder of `House.mock()` four deep and compares the types it made with those the properties name.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectTypesOfDeclaredBuilders(in fixtureFiles: [String: String]) async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			running: #"""
			func describe(_ builder: ErasedInstantiator<(), any Room>, named label: String, depth: Int) {
			    let room = builder.instantiate()
			    print("\(String(repeating: "  ", count: depth))\(label): \(type(of: room))")
			    guard depth < 4 else { return }
			    if let hall = room as? Hall {
			        describe(hall.also, named: "also", depth: depth + 1)
			        describe(hall.next, named: "next", depth: depth + 1)
			    } else if let studio = room as? Studio {
			        describe(studio.next, named: "next", depth: depth + 1)
			    }
			}
			let house = House.mock()
			describe(house.also, named: "also", depth: 0)
			describe(house.next, named: "next", depth: 0)
			"""#,
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == """
		also: Hall
		  also: Hall
		    also: Hall
		      also: Hall
		        also: Hall
		        next: Studio
		      next: Studio
		        next: Hall
		    next: Studio
		      next: Hall
		        also: Hall
		        next: Studio
		  next: Studio
		    next: Hall
		      also: Hall
		        also: Hall
		        next: Studio
		      next: Studio
		        next: Hall
		next: Hall
		  also: Hall
		    also: Hall
		      also: Hall
		        also: Hall
		        next: Studio
		      next: Studio
		        next: Hall
		    next: Studio
		      next: Hall
		        also: Hall
		        next: Studio
		  next: Studio
		    next: Hall
		      also: Hall
		        also: Hall
		        next: Studio
		      next: Studio
		        next: Hall

		""")
	}

	/// The mocked type, whose two builders enter the loop at `Hall`, and the protocols.
	private static func house(arguments: String, isReversed: Bool) -> String {
		"""
		public protocol Room: AnyObject {}

		public protocol Window: AnyObject {}

		@Instantiable(\(arguments))
		public final class House: Instantiable {
		    public init(also: ErasedInstantiator<(), any Room>, next: ErasedInstantiator<(), any Room>) {
		        self.also = also
		        self.next = next
		    }

		\(arranged([
			#"@Instantiated(fulfilledByType: "Hall") public let also: ErasedInstantiator<(), any Room>"#,
			#"@Instantiated(fulfilledByType: "Hall") public let next: ErasedInstantiator<(), any Room>"#,
		], isReversed: isReversed))
		}
		"""
	}

	private static func arranged(_ properties: [String], isReversed: Bool) -> String {
		(isReversed ? properties.reversed() : properties).map { "    \($0)" }.joined(separator: "\n")
	}
}
