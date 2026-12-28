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
@testable import SafeDIToolTestSupport

/// A `mockOnly` declaration is used only to generate mocks: beside a production declaration of a type both fulfill, the
/// code generated for an `isRoot` type and for a `generateDependencyTree` type builds the production one, whatever the
/// types are named.
struct SafeDIToolProductionMockOnlyFulfillerTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests – A production declaration beside a fake

	@Test(arguments: NameOrder.allCases, [PropertyForm.value, .valueOfProductionType, .fulfilledByProductionType])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsProductionType_whenFakeFulfillsSameProtocol(names: NameOrder, form: PropertyForm) async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				names.protocolDeclaration,
				names.productionDeclaration,
				names.fakeDeclaration(.fulfillsProtocol),
				names.owner("Screen", attribute: "generateDependencyTree: true", form: form),
				names.owner("Root", attribute: "isRoot: true", form: form),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let analytics\(form == .valueOfProductionType ? "" : ": any \(names.names.contract)") = \(names.names.production)()
			        self.init(analytics: analytics)
			    }
			}
			""",
			"Screen+SafeDI.swift": generatedFileHeader + """
			extension Screen {
			    /// Code you write and code SafeDI generates can both call this initializer.
			    public convenience init() {
			        let analytics\(form == .valueOfProductionType ? "" : ": any \(names.names.contract)") = \(names.names.production)()
			        self.init(analytics: analytics)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_CBF29CE484222325 {}
			}
			""",
		])
	}

	@Test(arguments: NameOrder.allCases, [PropertyForm.builder, .erasedBuilder])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsProductionTypeInBuilder_whenFakeFulfillsSameProtocol(names: NameOrder, form: PropertyForm) async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				names.protocolDeclaration,
				names.productionDeclaration,
				names.fakeDeclaration(.fulfillsProtocol),
				names.owner("Screen", attribute: "generateDependencyTree: true", form: form),
				names.owner("Root", attribute: "isRoot: true", form: form),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_analytics() -> \(names.names.production) {
			            \(names.names.production)()
			        }
			        let analytics = \(form == .builder ? "Instantiator<\(names.names.production)>" : "ErasedInstantiator<(), any \(names.names.contract)>")(__safeDI_analytics)
			        self.init(analytics: analytics)
			    }
			}
			""",
			"Screen+SafeDI.swift": generatedFileHeader + """
			extension Screen {
			    /// Code you write and code SafeDI generates can both call this initializer.
			    public convenience init() {
			        @inline(never) func __safeDI_analytics() -> \(names.names.production) {
			            \(names.names.production)()
			        }
			        let analytics = \(form == .builder ? "Instantiator<\(names.names.production)>" : "ErasedInstantiator<(), any \(names.names.contract)>")(__safeDI_analytics)
			        self.init(analytics: analytics)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_CBF29CE484222325 {}
			}
			""",
		])
	}

	@Test(arguments: NameOrder.allCases, [Fake.subclassesProductionType, .subclassesProductionTypeAndFulfillsProtocol])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsProductionType_whenFakeSubclassesIt(names: NameOrder, fake: Fake) async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				names.protocolDeclaration,
				names.productionDeclaration,
				names.fakeDeclaration(fake),
				names.owner("Screen", attribute: "generateDependencyTree: true", form: .value),
				names.owner("Root", attribute: "isRoot: true", form: .value),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let analytics: any \(names.names.contract) = \(names.names.production)()
			        self.init(analytics: analytics)
			    }
			}
			""",
			"Screen+SafeDI.swift": generatedFileHeader + """
			extension Screen {
			    /// Code you write and code SafeDI generates can both call this initializer.
			    public convenience init() {
			        let analytics: any \(names.names.contract) = \(names.names.production)()
			        self.init(analytics: analytics)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_CBF29CE484222325 {}
			}
			""",
		])
	}

	@Test(arguments: NameOrder.allCases, ["Banner", "Widget"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsProductionType_whenTypeInsideTreeDeclaresPropertyFakeFulfills(names: NameOrder, ownerName: String) async throws {
		// `Banner` comes before the three names alphabetically and `Widget` after them.
		func treeOwner(_ name: String, attribute: String) -> String {
			"""
			@Instantiable(\(attribute))
			public final class \(name): Instantiable {
				public init(content: \(ownerName)) { self.content = content }
				@Instantiated let content: \(ownerName)
			}
			"""
		}
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				names.protocolDeclaration,
				names.productionDeclaration,
				names.fakeDeclaration(.fulfillsProtocol),
				names.owner(ownerName, attribute: "", form: .value),
				treeOwner("Screen", attribute: "generateDependencyTree: true"),
				treeOwner("Root", attribute: "isRoot: true"),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_content() -> \(ownerName) {
			            let analytics: any \(names.names.contract) = \(names.names.production)()
			            return \(ownerName)(analytics: analytics)
			        }
			        let content: \(ownerName) = __safeDI_content()
			        self.init(content: content)
			    }
			}
			""",
			"Screen+SafeDI.swift": generatedFileHeader + """
			extension Screen {
			    /// Code you write and code SafeDI generates can both call this initializer.
			    public convenience init() {
			        @inline(never) func __safeDI_content() -> \(ownerName) {
			            let analytics: any \(names.names.contract) = \(names.names.production)()
			            return \(ownerName)(analytics: analytics)
			        }
			        let content: \(ownerName) = __safeDI_content()
			        self.init(content: content)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_CBF29CE484222325 {}
			}
			""",
		])
	}

	@Test(arguments: MultiModuleIntegration.allCases, NameOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsProductionType_whenFakeIsDeclaredInAnotherModule(integration: MultiModuleIntegration, names: NameOrder) async throws {
		func modules(withFake: Bool) -> [ModuleFixture] {
			[
				ModuleFixture(name: "Contracts", packageName: "Shop", swiftFileContentByFilePath: ["Contract.swift": names.protocolDeclaration]),
				ModuleFixture(name: "Live", packageName: "Shop", swiftFileContentByFilePath: ["Live.swift": "import Contracts\n\n" + names.productionDeclaration], dependencies: ["Contracts"]),
				ModuleFixture(name: "Fakes", packageName: "Shop", swiftFileContentByFilePath: ["Fake.swift": "import Contracts\n\n" + (withFake ? names.fakeDeclaration(.fulfillsProtocol) : "")], dependencies: ["Contracts"]),
				ModuleFixture(
					name: "App",
					packageName: "Shop",
					swiftFileContentByFilePath: [
						"Screen.swift": "import Contracts\nimport Fakes\nimport Live\n\n" + names.owner("Screen", attribute: "generateDependencyTree: true", form: .value),
						"Root.swift": "import Contracts\nimport Fakes\nimport Live\n\n" + names.owner("Root", attribute: "isRoot: true", form: .value),
					],
					dependencies: ["Contracts", "Fakes", "Live"],
				),
			]
		}
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules(withFake: true), integration: integration, filesToDelete: &filesToDelete)
		let outputWithoutFake = try await executeSafeDIToolMultiModuleTest(modules: modules(withFake: false), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)

		let generatedFiles = try #require(output.modules["App"]?.generatedFiles)
		#expect(!generatedFiles.isEmpty)
		#expect(generatedFiles == outputWithoutFake.modules["App"]?.generatedFiles)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsProductionTypeInTreeAndFakeInMock_whenOwnerGeneratesBoth() async throws {
		let names = NameOrder.protocolThenProductionThenFake
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				names.protocolDeclaration,
				names.productionDeclaration,
				names.fakeDeclaration(.fulfillsProtocol),
				names.owner("Screen", attribute: "generateDependencyTree: true", form: .value),
				names.owner("Preview", attribute: "generateMock: true", form: .value),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles == [
			"Screen+SafeDI.swift": generatedFileHeader + """
			extension Screen {
			    /// Code you write and code SafeDI generates can both call this initializer.
			    public convenience init() {
			        let analytics: any FirstAnalytics = SecondAnalytics()
			        self.init(analytics: analytics)
			    }
			}

			extension Screen {
			    public enum __safeDI_Screen_CBF29CE484222325 {}
			}
			""",
		])
		#expect(output.mockFiles["Preview+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Preview {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            analytics: (() -> any FirstAnalytics)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                analytics: analytics
		            )
		        }

		        var analytics: (() -> any FirstAnalytics)? { __safeDI_storage.analytics }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                analytics: (() -> any FirstAnalytics)?
		            ) {
		                self.analytics = analytics
		            }

		            let analytics: (() -> any FirstAnalytics)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Preview {
		        let analytics: any FirstAnalytics = if let safeDIBuilder = safeDIOverrides.analytics { safeDIBuilder() } else { ThirdAnalytics.mock() }
		        return Preview(analytics: analytics)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsProductionTypeWithoutBuilder_whenItsMockOnlyExtensionFulfillsTypeItDoesNot() async throws {
		// Only the `mockOnly` extension fulfills `FirstAnalytics`, so `reporter` takes a builder, and `analytics` does not.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"public protocol FirstAnalytics: Sendable {}",
				"""
				@Instantiable
				public final class SecondAnalytics: Instantiable, FirstAnalytics {
					public init() {}
				}
				""",
				"""
				@Instantiable(fulfillingAdditionalTypes: [FirstAnalytics.self], mockOnly: true)
				extension SecondAnalytics {
					public static func mock() -> SecondAnalytics { SecondAnalytics() }
				}
				""",
				"""
				@Instantiable(generateDependencyTree: true)
				public final class Screen: Instantiable {
					public init(analytics: SecondAnalytics, reporter: any FirstAnalytics) { self.analytics = analytics; self.reporter = reporter }
					@Instantiated let analytics: SecondAnalytics
					@Instantiated let reporter: any FirstAnalytics
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			moduleMembershipArguments: ["--module-name", "App"],
		)
		#expect(output.dependencyTreeFiles["Screen+SafeDI.swift"] == generatedFileHeader + """
		extension Screen {
		    public typealias __safeDI_FirstAnalyticsBuilt = any FirstAnalytics

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_FirstAnalyticsCarrier<__safeDI_Built> {
		        public let reporter: (SecondAnalytics) -> __safeDI_Built

		        public init(reporter: @escaping (SecondAnalytics) -> __safeDI_Built) {
		            self.reporter = reporter
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_firstAnalyticsBuilder: __safeDI_FirstAnalyticsCarrier<__safeDI_FirstAnalyticsBuilt>) {
		        let analytics = SecondAnalytics()
		        let reporter: any FirstAnalytics = __safeDI_firstAnalyticsBuilder.reporter(analytics)
		        self.init(analytics: analytics, reporter: reporter)
		    }
		}

		public typealias __safeDI_App_Screen = Screen

		extension Screen {
		    public enum __safeDI_Screen_EF476A3C9902B19C {}
		}
		""")
	}

	// MARK: Tests – A fake alone

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsTypeWithoutProductionDeclaration_whenRootCallsScreenAndOnlyFakeFulfillsProtocol() async {
		let names = NameOrder.protocolThenProductionThenFake
		await assertThrowsError(diagnostics: { fixtures in
			"""
			\(fixtures["Root.swift"]):4:2: error: No production @Instantiable declaration that module `App` can see fulfills `FirstAnalytics`, which @Instantiated property `analytics: any FirstAnalytics` instantiates in chain: Root -> Screen. `Screen` generates its dependency tree in module `App`, so the initializer SafeDI generated for it takes `firstAnalyticsBuilder`, whose member `analytics` builds `analytics`, and the root `Root` must fill it. A `mockOnly: true` declaration fulfills it, but is used only to generate mocks. Add a production @Instantiable declaration that fulfills `FirstAnalytics`.
			\(fixtures["Screen.swift"]):4:2: note: `Screen` instantiates `analytics: any FirstAnalytics` here.
			"""
		}) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					names.protocolDeclaration,
					names.fakeDeclaration(.fulfillsProtocol),
					names.owner("Screen", attribute: "generateDependencyTree: true", form: .value),
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
						public init(screen: Screen) { self.screen = screen }
						@Instantiated let screen: Screen
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				moduleMembershipArguments: ["--module-name", "App"],
			)
		}
	}

	@Test(arguments: [
		NameOrder.protocolThenProductionThenFake.fakeDeclaration(.fulfillsProtocol),
		"""
		@Instantiable(fulfillingAdditionalTypes: [FirstAnalytics.self], mockOnly: true)
		public final class ThirdAnalytics: FirstAnalytics {
			public init(channel: String) { self.channel = channel }
			public static func mock(channel: String) -> ThirdAnalytics { ThirdAnalytics(channel: channel) }
			@Forwarded let channel: String
		}
		""",
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_takesBuilderForProtocol_whenOnlyFakeFulfillsIt(fakeDeclaration: String) async throws {
		let names = NameOrder.protocolThenProductionThenFake
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				names.protocolDeclaration,
				fakeDeclaration,
				names.owner("Screen", attribute: "generateDependencyTree: true", form: .value),
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			moduleMembershipArguments: ["--module-name", "App"],
		)
		#expect(output.dependencyTreeFiles["Screen+SafeDI.swift"] == generatedFileHeader + """
		extension Screen {
		    public typealias __safeDI_FirstAnalyticsBuilt = any FirstAnalytics

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_FirstAnalyticsCarrier<__safeDI_Built> {
		        public let analytics: () -> __safeDI_Built

		        public init(analytics: @escaping () -> __safeDI_Built) {
		            self.analytics = analytics
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_firstAnalyticsBuilder: __safeDI_FirstAnalyticsCarrier<__safeDI_FirstAnalyticsBuilt>) {
		        let analytics: any FirstAnalytics = __safeDI_firstAnalyticsBuilder.analytics()
		        self.init(analytics: analytics)
		    }
		}

		public typealias __safeDI_App_Screen = Screen

		extension Screen {
		    public enum __safeDI_Screen_591C2818482B2629 {}
		}
		""")
	}

	// MARK: Internal

	/// Which of the three types’ names comes first, second and third alphabetically.
	enum NameOrder: CaseIterable {
		case protocolThenProductionThenFake
		case protocolThenFakeThenProduction
		case productionThenProtocolThenFake
		case productionThenFakeThenProtocol
		case fakeThenProtocolThenProduction
		case fakeThenProductionThenProtocol

		var names: (contract: String, production: String, fake: String) {
			switch self {
			case .protocolThenProductionThenFake:
				(contract: "FirstAnalytics", production: "SecondAnalytics", fake: "ThirdAnalytics")
			case .protocolThenFakeThenProduction:
				(contract: "FirstAnalytics", production: "ThirdAnalytics", fake: "SecondAnalytics")
			case .productionThenProtocolThenFake:
				(contract: "SecondAnalytics", production: "FirstAnalytics", fake: "ThirdAnalytics")
			case .productionThenFakeThenProtocol:
				(contract: "ThirdAnalytics", production: "FirstAnalytics", fake: "SecondAnalytics")
			case .fakeThenProtocolThenProduction:
				(contract: "SecondAnalytics", production: "ThirdAnalytics", fake: "FirstAnalytics")
			case .fakeThenProductionThenProtocol:
				(contract: "ThirdAnalytics", production: "SecondAnalytics", fake: "FirstAnalytics")
			}
		}

		var protocolDeclaration: String {
			"public protocol \(names.contract): Sendable {}"
		}

		var productionDeclaration: String {
			"""
			@Instantiable(fulfillingAdditionalTypes: [\(names.contract).self])
			open class \(names.production): Instantiable, \(names.contract), @unchecked Sendable {
				public init() {}
			}
			"""
		}

		func fakeDeclaration(_ fake: Fake) -> String {
			switch fake {
			case .fulfillsProtocol:
				"""
				@Instantiable(fulfillingAdditionalTypes: [\(names.contract).self], mockOnly: true)
				public final class \(names.fake): \(names.contract) {
					public init() {}
					public static func mock() -> \(names.fake) { \(names.fake)() }
				}
				"""
			case .subclassesProductionType, .subclassesProductionTypeAndFulfillsProtocol:
				"""
				@Instantiable(fulfillingAdditionalTypes: [\(names.production).self\(fake == .subclassesProductionType ? "" : ", \(names.contract).self")], mockOnly: true)
				public final class \(names.fake): \(names.production), @unchecked Sendable {
					public override init() { super.init() }
					public static func mock() -> \(names.fake) { \(names.fake)() }
				}
				"""
			}
		}

		func owner(_ name: String, attribute: String, form: PropertyForm) -> String {
			let (instantiated, type) = switch form {
			case .value: ("@Instantiated", "any \(names.contract)")
			case .valueOfProductionType: ("@Instantiated", names.production)
			case .builder: ("@Instantiated", "Instantiator<\(names.production)>")
			case .erasedBuilder: ("@Instantiated(fulfilledByType: \"\(names.contract)\")", "ErasedInstantiator<(), any \(names.contract)>")
			case .fulfilledByProductionType: ("@Instantiated(fulfilledByType: \"\(names.production)\")", "any \(names.contract)")
			}
			return """
			@Instantiable(\(attribute))
			public final class \(name): Instantiable {
				public init(analytics: \(type)) { self.analytics = analytics }
				\(instantiated) let analytics: \(type)
			}
			"""
		}
	}

	/// How an owner declares the property the production type fulfills.
	enum PropertyForm {
		case value
		case valueOfProductionType
		case builder
		case erasedBuilder
		case fulfilledByProductionType
	}

	/// What a `mockOnly` type of its own lists in `fulfillingAdditionalTypes`.
	enum Fake: CaseIterable {
		case fulfillsProtocol
		case subclassesProductionType
		case subclassesProductionTypeAndFulfillsProtocol
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
