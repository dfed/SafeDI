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

/// A type whose tree instantiates a value nothing in the module fulfills, opened by several mocked parents: each mock
/// root takes the value as a parameter of `mock()`, and the row the parents' worlds share reads it from above. A home of
/// that row could hand the construction no value for it, so the row keeps no home and each mock builds it, passing the
/// value its `mock()` was handed.
struct SafeDIToolMockHomeUnfilledValueTests: ~Copyable {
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
	mutating func homes_keepRowLocal_whenRowBuildsPropertyNothingInModuleFulfills() async throws {
		let rows = try await Self.homesReport {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.fixture(Shape(parentCount: 2)), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(rows == [
			"0 repository: Repository: local, no function",
			"1 opened: Instantiator<Child>: local, builds a property nothing fulfills",
		])
	}

	@Test(arguments: [
		Shape(parentCount: 2),
		Shape(parentCount: 3),
		Shape(parentCount: 2, levels: 2),
		Shape(parentCount: 3, levels: 2),
		Shape(parentCount: 2, wrapper: .sendableInstantiator),
		Shape(parentCount: 2, wrapper: .lazilyInstantiated),
		Shape(parentCount: 2, receivesOnlyIfAvailable: true),
		Shape(parentCount: 3, levels: 2, wrapper: .sendableInstantiator, receivesOnlyIfAvailable: true),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesValueEachMockRootTakes_whenParentsShareTypeWhoseTreeNeedsValueNothingFulfills(shape: Shape) async throws {
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(
			fixtureFiles: Self.fixture(shape),
			probes: Self.probes(shape),
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Fixtures

	struct Shape: CustomTestStringConvertible, Sendable {
		enum Wrapper: String, Sendable {
			case instantiator = "Instantiator"
			case sendableInstantiator = "SendableInstantiator"
			case lazilyInstantiated = "LazilyInstantiated"
		}

		var parentCount: Int
		var levels = 1
		var wrapper = Wrapper.instantiator
		var receivesOnlyIfAvailable = false

		var testDescription: String {
			"\(parentCount) parents, \(levels) levels, \(wrapper.rawValue)\(receivesOnlyIfAvailable ? ", only if available" : "")"
		}

		/// The parents' names, in declaration order.
		var parents: [String] {
			(0..<parentCount).map { "Parent\($0)" }
		}

		/// The types between each parent and `Child`, outermost first.
		var middles: [String] {
			(1..<levels).map { "Middle\($0)" }
		}

		/// The type each parent opens through the wrapper.
		var opened: String {
			middles.first ?? "Child"
		}

		/// What a parent's property reads of the opened type's instance.
		func instance(of property: String) -> String {
			switch wrapper {
			case .instantiator, .sendableInstantiator:
				"\(property).instantiate()"
			case .lazilyInstantiated:
				"\(property).instance"
			}
		}
	}

	private static func fixture(_ shape: Shape) -> [String: String] {
		let sendable = shape.wrapper == .sendableInstantiator ? ", Sendable" : ""
		var files = [String: String]()
		files["Api.swift"] = """
		public protocol Api: AnyObject\(sendable) {}

		public final class CountedApi: Api\(sendable) {
		    public init(count: Int) {
		        self.count = count
		    }

		    public let count: Int
		}
		"""
		let logger = shape.receivesOnlyIfAvailable ? """

		    @Instantiated public let logger: Logger
		""" : ""
		files["Repository.swift"] = """
		@Instantiable
		public final class Repository: Instantiable\(sendable) {
		    public init(api: any Api\(shape.receivesOnlyIfAvailable ? ", logger: Logger" : "")) {
		        self.api = api\(shape.receivesOnlyIfAvailable ? "\n        self.logger = logger" : "")
		    }

		    @Instantiated public let api: any Api\(logger)
		}
		"""
		if shape.receivesOnlyIfAvailable {
			files["Logger.swift"] = """
			@Instantiable
			public final class Logger: Instantiable\(sendable) {
			    public init(api: (any Api)?) {
			        self.api = api
			    }

			    @Received(onlyIfAvailable: true) public let api: (any Api)?
			}
			"""
		}
		files["Child.swift"] = Self.type("Child", sendable: sendable, property: "repository", type: "Repository")
		let chain = shape.middles + ["Child"]
		for (index, middle) in shape.middles.enumerated() {
			files["\(middle).swift"] = Self.type(middle, sendable: sendable, property: "next", type: chain[index + 1])
		}
		let wrapped = "\(shape.wrapper.rawValue)<\(shape.opened)>"
		for parent in shape.parents {
			files["\(parent).swift"] = Self.type(parent, sendable: sendable, property: "opened", type: wrapped)
		}
		let topProperties = shape.parents.map { (label: $0.prefix(1).lowercased() + $0.dropFirst(), type: $0) }
		files["Top.swift"] = """
		@Instantiable(generateMock: true)
		public final class Top: Instantiable\(sendable) {
		    public init(\(topProperties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(topProperties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(topProperties.map { "    @Instantiated public let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}
		"""
		return files
	}

	/// A mocked type that instantiates one property.
	private static func type(_ name: String, sendable: String, property: String, type: String) -> String {
		"""
		@Instantiable(generateMock: true)
		public final class \(name): Instantiable\(sendable) {
		    public init(\(property): \(type)) {
		        self.\(property) = \(property)
		    }

		    @Instantiated public let \(property): \(type)
		}
		"""
	}

	/// From every mock root, the count of the `api` each `Repository` it builds holds, which must be the value the
	/// root's `mock()` was handed.
	private static func probes(_ shape: Shape) -> [DifferentialValueProbe] {
		func repository(from child: String) -> String {
			"\(child).repository"
		}
		func child(from opened: String) -> String {
			shape.middles.reduce(opened) { expression, _ in "\(expression).next" }
		}
		func checks(_ repository: String) -> [String] {
			["(\(repository).api as! CountedApi).count"] + (shape.receivesOnlyIfAvailable ? ["(\(repository).logger.api as? CountedApi)?.count ?? -1"] : [])
		}
		var probes = [DifferentialValueProbe]()
		for (index, parent) in shape.parents.enumerated() {
			let top = "Top.mock(api: CountedApi(count: \(index + 7)))"
			let label = parent.prefix(1).lowercased() + parent.dropFirst()
			probes += checks(repository(from: child(from: shape.instance(of: "\(top).\(label).opened")))).map(DifferentialValueProbe.init)
			let root = "\(parent).mock(api: CountedApi(count: \(index + 11)))"
			probes += checks(repository(from: child(from: shape.instance(of: "\(root).opened")))).map(DifferentialValueProbe.init)
		}
		probes += checks(repository(from: "Child.mock(api: CountedApi(count: 3))")).map(DifferentialValueProbe.init)
		return probes
	}

	private static func homesReport(_ body: () async throws -> some Any) async throws -> [String] {
		let (stream, continuation) = AsyncStream.makeStream(of: MockBuilderHomesReport.self)
		_ = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$sharesMockWorlds.withValue(true) {
				try await MockBuilderHomesObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await body()
				}
			}
		}
		continuation.finish()
		var reports = [MockBuilderHomesReport]()
		for await report in stream {
			reports.append(report)
		}
		#expect(reports.count == 1, "The module’s mock generation handed the homes observer \(reports.count) reports")
		return try #require(reports.first).rows
	}

	private var filesToDelete: [URL]
}
