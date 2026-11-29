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

/// The module's pass of one builder per mocked type: which rows a mocked type's extension builds once (its home), with the
/// parameters the home takes, and which rows every world keeps as a local function, and why.
struct SafeDIToolMockBuilderHomesTests: ~Copyable {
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
	mutating func homes_takeCapturedReadsBeforeConfiguration_whenMockedTypeReceivesValueMockRootBuilds() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, featureDeclaration: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(token: Token, leaf: Leaf) {
		        self.token = token
		        self.leaf = leaf
		    }

		    @Received let token: Token
		    @Instantiated let leaf: Leaf
		}
		""")
		#expect(rows == [
			"0 feature: Feature: Feature home(captured token: Token | own safeDIOverrides: Feature.SafeDIMockConfiguration)",
			"1 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_keepRowLocal_whenMockedTypesInitializerIsNonisolated() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, featureDeclaration: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    nonisolated public init(token: Token, leaf: Leaf) {
		        self.token = token
		        self.leaf = leaf
		    }

		    @Received let token: Token
		    @Instantiated let leaf: Leaf
		}
		""")
		#expect(rows == [
			"0 feature: Feature: local, nonisolated initializer",
			"1 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_takeReadAsOwnParameter_whenFunctionAboveRowForwardsIt() async throws {
		let rows = try await Self.homesReport { try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct AlphaRoot: Instantiable {
				    public init(screenBuilder: Instantiator<Screen>) {
				        self.screenBuilder = screenBuilder
				    }

				    @Instantiated let screenBuilder: Instantiator<Screen>
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public struct BetaRoot: Instantiable {
				    public init(screenBuilder: Instantiator<Screen>) {
				        self.screenBuilder = screenBuilder
				    }

				    @Instantiated let screenBuilder: Instantiator<Screen>
				}
				""",
				"""
				@Instantiable
				public struct Screen: Instantiable {
				    public init(token: Token, feature: Feature) {
				        self.token = token
				        self.feature = feature
				    }

				    @Forwarded let token: Token
				    @Instantiated let feature: Feature
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public struct Feature: Instantiable {
				    public init(token: Token, leaf: Leaf) {
				        self.token = token
				        self.leaf = leaf
				    }

				    @Received let token: Token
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
				public struct Token {}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		) }
		#expect(rows == [
			"0 feature: Feature: Feature home(captured  | own token: Token, safeDIOverrides: Feature.SafeDIMockConfiguration)",
			"1 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_keepRowLocal_whenRowsFunctionIsHandedNoConfiguration() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, screenProperty: "featureBuilder: Instantiator<Feature>", featureDeclaration: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init() {}
		}
		""")
		#expect(rows == [
			"0 featureBuilder: Instantiator<Feature>: local, not handed its configuration",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_keepRowLocal_whenTypeHasNoGeneratedMock() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, featureDeclaration: """
		@Instantiable
		public struct Feature: Instantiable {
		    public init(token: Token, leaf: Leaf) {
		        self.token = token
		        self.leaf = leaf
		    }

		    @Received let token: Token
		    @Instantiated let leaf: Leaf
		}
		""")
		#expect(rows == [
			"0 feature: Feature: local, no generated internal mock",
			"1 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_takeCapturedReadsBeforeForwardedValue_whenInstantiatorBuildsMockedType() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, screenProperty: "featureBuilder: Instantiator<Feature>", featureDeclaration: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable {
		    public init(name: String, token: Token, leaf: Leaf) {
		        self.name = name
		        self.token = token
		        self.leaf = leaf
		    }

		    @Forwarded let name: String
		    @Received let token: Token
		    @Instantiated let leaf: Leaf
		}
		""")
		#expect(rows == [
			"0 featureBuilder: Instantiator<Feature>: Feature home(captured token: Token | own name: String, safeDIOverrides: Feature.SafeDIMockConfiguration)",
			"1 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_keepRowLocal_whenMockedTypeIsBuiltInSendableFamily() async throws {
		let rows = try await Self.homes(filesToDelete: &filesToDelete, screenProperty: "featureBuilder: SendableInstantiator<Feature>", featureDeclaration: """
		@Instantiable(generateMock: true)
		public struct Feature: Instantiable, Sendable {
		    public init(token: Token, leaf: Leaf) {
		        self.token = token
		        self.leaf = leaf
		    }

		    @Received let token: Token
		    @Instantiated let leaf: Leaf
		}
		""")
		#expect(rows == [
			"0 featureBuilder: SendableInstantiator<Feature>: local, built in the Sendable family",
			"1 leaf: Leaf: local, no function",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func homes_keepRowLocal_whenAnotherModuleWritesMockedTypesMock() async throws {
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Feature.swift": """
			import SafeDI

			@Instantiable(generateMock: true)
			public struct Feature: Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}

			@Instantiable
			public struct Leaf: Instantiable {
			    public init() {}
			}
			"""]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Roots.swift": """
			import Feed
			import SafeDI

			@Instantiable(generateMock: true)
			public struct AlphaRoot: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}

			@Instantiable(generateMock: true)
			public struct BetaRoot: Instantiable {
			    public init(screen: Screen) {
			        self.screen = screen
			    }

			    @Instantiated let screen: Screen
			}

			@Instantiable
			public struct Screen: Instantiable {
			    public init(feature: Feature) {
			        self.feature = feature
			    }

			    @Instantiated let feature: Feature
			}
			"""], dependencies: ["Feed"]),
		]
		let rows = try await Self.homesReport { try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete) }
		#expect(rows == [
			"0 feature: Feature: local, mock written by another module",
			"1 leaf: Leaf: local, no function",
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The homes report of a module whose two mock roots, `AlphaRoot` and `BetaRoot`, each build a `token` and a `Screen`,
	/// which builds a `feature` declared by `featureDeclaration`, which builds a `Leaf`, laid out from records with sharing
	/// on. A world keeps what its mock root builds itself in its own graph (`MockWorldsTable`), so the rows start beneath
	/// the screen.
	private static func homes(filesToDelete: inout [URL], screenProperty: String = "feature: Feature", featureDeclaration: String) async throws -> [String] {
		let screenLabel = screenProperty.prefix { $0 != ":" }
		return try await homesReport {
					try await executeSafeDIToolTest(
						swiftFileContent: [
							"""
							@Instantiable(generateMock: true)
							public struct AlphaRoot: Instantiable {
							    public init(token: Token, screen: Screen) {
							        self.token = token
							        self.screen = screen
							    }

							    @Instantiated let token: Token
							    @Instantiated let screen: Screen
							}
							""",
							"""
							@Instantiable(generateMock: true)
							public struct BetaRoot: Instantiable {
							    public init(token: Token, screen: Screen) {
							        self.token = token
							        self.screen = screen
							    }

							    @Instantiated let token: Token
							    @Instantiated let screen: Screen
							}
							""",
							"""
							@Instantiable
							public struct Screen: Instantiable {
							    public init(\(screenProperty)) {
							        self.\(screenLabel) = \(screenLabel)
							    }

							    @Instantiated let \(screenProperty)
							}
							""",
							featureDeclaration,
							"""
							@Instantiable
							public struct Leaf: Instantiable, Sendable {
							    public init() {}
							}
							""",
							"""
							@Instantiable
							public struct Token: Instantiable, Sendable {
							    public init() {}
							}
							""",
						],
						buildSwiftOutputDirectory: true,
						filesToDelete: &filesToDelete,
					)
		}
	}

	/// The rows of the one homes report the module's mock generation hands the observer while `body` runs, with mock roots
	/// laid out from records and sharing on.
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
}
