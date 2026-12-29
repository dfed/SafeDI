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

/// What the names of a module's mocked types, and so the order in which SafeDI meets them, change in its mocks: the names alone.
struct SafeDIToolMockTypeOrderTests: ~Copyable {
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

	/// Twenty-four orders of the six mocked types, given by renaming them, give the same mocks once the names are put back.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_generatesSameMocks_whenSixMockedTypesAreNamedInOtherOrders() async throws {
		let reference = try await executeSafeDIToolTest(swiftFileContent: Self.fixture(names: Self.roles), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete).mockFiles
		#expect(reference.keys.sorted() == Self.roles.map { "\($0)+SafeDIMock.swift" }.sorted())
		for order in Self.orders {
			let output = try await executeSafeDIToolTest(swiftFileContent: Self.fixture(names: order), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			let roleByName = Dictionary(uniqueKeysWithValues: zip(order, Self.roles))
			var renamed = [String: String]()
			for (file, content) in output.mockFiles {
				renamed[Self.renaming(file, by: roleByName)] = Self.renaming(content, by: roleByName)
			}
			#expect(renamed == reference, "Order \(order)")
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The roles of the six mocked types of `fixture(names:)`, in the order its names are given.
	private static let roles = ["RootOne", "RootTwo", "Alpha", "Beta", "Gamma", "Delta"]

	/// The six rotations of each of four orders of six names, which put each name in each role four times.
	private static let orders: [[String]] = [
		["Qa", "Qb", "Qc", "Qd", "Qe", "Qf"],
		["Qf", "Qe", "Qd", "Qc", "Qb", "Qa"],
		["Qa", "Qc", "Qe", "Qb", "Qd", "Qf"],
		["Qd", "Qa", "Qf", "Qc", "Qb", "Qe"],
	].flatMap { names in
		names.indices.map { Array(names[$0...] + names[..<$0]) }
	}

	/// Two roots, each building a `Hub` that builds `Alpha` and `Beta`; `Alpha` builds `Gamma`, and `Beta`, which receives
	/// the roots’ `Token`, builds `Delta`. The six mocked types are named `names`, in the order of `roles`.
	private static func fixture(names: [String]) -> [String] {
		let rootOne = names[0], rootTwo = names[1], alpha = names[2], beta = names[3], gamma = names[4], delta = names[5]
		var fixture = [rootOne, rootTwo].map { root in
			"""
			@Instantiable(generateMock: true)
			public struct \(root): Instantiable {
			    public init(token: Token, hub: Hub) {
			        self.token = token
			        self.hub = hub
			    }

			    @Instantiated let token: Token
			    @Instantiated let hub: Hub
			}
			"""
		}
		fixture += [
			"""
			@Instantiable
			public struct Hub: Instantiable {
			    public init(first: \(alpha), second: \(beta)) {
			        self.first = first
			        self.second = second
			    }

			    @Instantiated let first: \(alpha)
			    @Instantiated let second: \(beta)
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public struct \(alpha): Instantiable {
			    public init(third: \(gamma)) {
			        self.third = third
			    }

			    @Instantiated let third: \(gamma)
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public struct \(beta): Instantiable {
			    public init(token: Token, fourth: \(delta)) {
			        self.token = token
			        self.fourth = fourth
			    }

			    @Received let token: Token
			    @Instantiated let fourth: \(delta)
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public struct \(gamma): Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public struct \(delta): Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public struct Leaf: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable
			public struct Token: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
		return fixture
	}

	/// `text` with each whole word `roleByName` names replaced by its role.
	private static func renaming(_ text: String, by roleByName: [String: String]) -> String {
		var renamed = text
		for (name, role) in roleByName {
			renamed = renamed.replacingOccurrences(of: "\\b\(name)\\b", with: "§\(role)§", options: .regularExpression)
		}
		return renamed.replacingOccurrences(of: "§", with: "")
	}
}
