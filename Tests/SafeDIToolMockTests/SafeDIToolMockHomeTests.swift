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

/// Whether a mock may call the one builder of each mocked type it builds (`MockHome`), on the compile cells of one
/// builder per mocked type: each cell is a shape whose home was compiled beside the inline text it would replace.
struct SafeDIToolMockHomeTests: ~Copyable {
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
	mutating func mockHome_callsHome_whenMockedTypeSubclassesMainActorClassAndSpellsNothing() async throws {
		// Cell 1: the mocked type is on the main actor through its superclass and spells nothing; so does its caller.
		let reports = try await homeReports(of: "Screen", in: [
			"""
			@MainActor
			open class MainActorBase {
			    public init() {}
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen: MainActorBase, Instantiable {
			    public init(detail: Detail) {
			        self.detail = detail
			        super.init()
			    }

			    @Instantiated let detail: Detail
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Detail: MainActorBase, Instantiable {
			    public override init() {
			        super.init()
			    }
			}
			""",
		])
		#expect(reports == [
			MockHomeReport(caller: "Screen", calledType: "Detail", isInsideSendableFunction: false, outcome: MockHomeReport.callsHome),
		])
	}

	@Test
	mutating func mockHome_callsHome_whenMockedTypeConformsToMainActorProtocolAndSpellsNothing() async throws {
		// Cell 2: the mocked type is on the main actor through a protocol it conforms to and spells nothing.
		let reports = try await homeReports(of: "Screen", in: [
			"""
			@MainActor
			public protocol MainActorScreen {}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Screen: MainActorScreen, Instantiable {
			    public init(detail: Detail) {
			        self.detail = detail
			    }

			    @Instantiated let detail: Detail
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Detail: MainActorScreen, Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(reports == [
			MockHomeReport(caller: "Screen", calledType: "Detail", isInsideSendableFunction: false, outcome: MockHomeReport.callsHome),
		])
	}

	@Test
	mutating func mockHome_buildsInline_whenMockedTypesInitializerIsSpelledNonisolated() async throws {
		// Cell 3: a main-actor type whose initializer is spelled `nonisolated` can be built inline by a nonisolated mock, but its home cannot be called from one.
		let reports = try await homeReports(of: "Screen", in: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(detail: Detail) {
			        self.detail = detail
			    }

			    @Instantiated let detail: Detail
			}
			""",
			"""
			@MainActor
			@Instantiable(generateMock: true)
			public final class Detail: Instantiable {
			    nonisolated public init() {}
			}
			""",
		])
		#expect(reports == [
			MockHomeReport(caller: "Screen", calledType: "Detail", isInsideSendableFunction: false, outcome: "constructionSpelledNonisolated"),
		])
	}

	@Test
	mutating func mockHome_callsHome_whenMockedTypeIsActor() async throws {
		// Cell 4: an actor, built by a nonisolated mock.
		let reports = try await homeReports(of: "Screen", in: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(store: Store) {
			        self.store = store
			    }

			    @Instantiated let store: Store
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public actor Store: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(reports == [
			MockHomeReport(caller: "Screen", calledType: "Store", isInsideSendableFunction: false, outcome: MockHomeReport.callsHome),
		])
	}

	@Test
	mutating func mockHome_callsHome_whenCallerAndMockedTypeSpellSameAttributes() async throws {
		// Cell 5a: both mocks spell `@MainActor`.
		let reports = try await homeReports(of: "Screen", in: [
			"""
			@Instantiable(mockAttributes: "@MainActor", generateMock: true)
			public final class Screen: Instantiable {
			    public init(detail: Detail) {
			        self.detail = detail
			    }

			    @Instantiated let detail: Detail
			}
			""",
			"""
			@Instantiable(mockAttributes: "@MainActor", generateMock: true)
			public final class Detail: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(reports == [
			MockHomeReport(caller: "Screen", calledType: "Detail", isInsideSendableFunction: false, outcome: MockHomeReport.callsHome),
		])
	}

	@Test
	mutating func mockHome_buildsInline_whenMockedTypeSpellsAttributesItsCallerDoesNot() async throws {
		// Cell 5b: the mocked type spells `@MainActor` and its caller spells nothing, so the call stays inline.
		let reports = try await homeReports(of: "Screen", in: [
			"""
			@MainActor
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(detail: Detail) {
			        self.detail = detail
			    }

			    @Instantiated let detail: Detail
			}
			""",
			"""
			@Instantiable(mockAttributes: "@MainActor", generateMock: true)
			public final class Detail: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(reports == [
			MockHomeReport(caller: "Screen", calledType: "Detail", isInsideSendableFunction: false, outcome: "attributesDiffer"),
		])
	}

	@Test
	mutating func mockHome_buildsInline_whenMockedTypeSpellsOtherGlobalActorThanItsCaller() async throws {
		// Cell 5c: the mocked type spells a custom global actor and its caller `@MainActor`.
		let reports = try await homeReports(of: "Screen", in: [
			"""
			@globalActor
			public actor BackgroundActor {
			    public static let shared = BackgroundActor()
			}
			""",
			"""
			@Instantiable(mockAttributes: "@MainActor", generateMock: true)
			public final class Screen: Instantiable {
			    public init(detail: Detail) {
			        self.detail = detail
			    }

			    @Instantiated let detail: Detail
			}
			""",
			"""
			@Instantiable(mockAttributes: "@BackgroundActor", generateMock: true)
			public final class Detail: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(reports == [
			MockHomeReport(caller: "Screen", calledType: "Detail", isInsideSendableFunction: false, outcome: "attributesDiffer"),
		])
	}

	@Test
	mutating func mockHome_callsHome_whenCallerAndMockedTypeSpellSameCustomGlobalActor() async throws {
		// Cell 5d: both mocks spell the same custom global actor.
		let reports = try await homeReports(of: "Screen", in: [
			"""
			@globalActor
			public actor BackgroundActor {
			    public static let shared = BackgroundActor()
			}
			""",
			"""
			@Instantiable(mockAttributes: "@BackgroundActor", generateMock: true)
			public final class Screen: Instantiable {
			    public init(detail: Detail) {
			        self.detail = detail
			    }

			    @Instantiated let detail: Detail
			}
			""",
			"""
			@Instantiable(mockAttributes: "@BackgroundActor", generateMock: true)
			public final class Detail: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(reports == [
			MockHomeReport(caller: "Screen", calledType: "Detail", isInsideSendableFunction: false, outcome: MockHomeReport.callsHome),
		])
	}

	@Test
	mutating func mockHome_callsSendableHome_whenMockedTypeIsBuiltInsideSendableFunction() async throws {
		// Cell 9: a mocked type built by a `SendableInstantiator`, inside its `@Sendable` builder, and the same type built by value outside it.
		let reports = try await homeReports(of: "Screen", in: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(detail: Detail, detailBuilder: SendableInstantiator<Detail>) {
			        self.detail = detail
			        self.detailBuilder = detailBuilder
			    }

			    @Instantiated let detail: Detail
			    @Instantiated let detailBuilder: SendableInstantiator<Detail>
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Detail: Instantiable, Sendable {
			    public init() {}
			}
			""",
		])
		#expect(reports == [
			MockHomeReport(caller: "Screen", calledType: "Detail", isInsideSendableFunction: false, outcome: MockHomeReport.callsHome),
			MockHomeReport(caller: "Screen", calledType: "Detail", isInsideSendableFunction: true, outcome: MockHomeReport.callsHome),
		])
	}

	@Test
	mutating func mockHome_buildsInline_whenMockedTypeBuiltInsideSendableFunctionSpellsMockAttributes() async throws {
		// Cell 9 with both types spelling `mockAttributes`: the `nonisolated` home of the `@Sendable` family would contradict an
		// attribute, so the type is built inline there.
		let reports = try await homeReports(of: "Screen", in: [
			"""
			@Instantiable(mockAttributes: "@available(macOS 13.0, iOS 16.0, *)", generateMock: true)
			public final class Screen: Instantiable {
			    public init(detail: Detail, detailBuilder: SendableInstantiator<Detail>) {
			        self.detail = detail
			        self.detailBuilder = detailBuilder
			    }

			    @Instantiated let detail: Detail
			    @Instantiated let detailBuilder: SendableInstantiator<Detail>
			}
			""",
			"""
			@Instantiable(mockAttributes: "@available(macOS 13.0, iOS 16.0, *)", generateMock: true)
			public final class Detail: Instantiable, Sendable {
			    public init() {}
			}
			""",
		])
		#expect(reports == [
			MockHomeReport(caller: "Screen", calledType: "Detail", isInsideSendableFunction: false, outcome: MockHomeReport.callsHome),
			MockHomeReport(caller: "Screen", calledType: "Detail", isInsideSendableFunction: true, outcome: "insideSendableFunction"),
		])
	}

	@Test
	mutating func mockHome_buildsInline_whenBuiltTypeIsNotMocked() async throws {
		// A type with no `mock()` of its own has no home: it stays inline in the mock that builds it.
		let reports = try await homeReports(of: "Screen", in: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(detail: Detail) {
			        self.detail = detail
			    }

			    @Instantiated let detail: Detail
			}
			""",
			"""
			@Instantiable
			public final class Detail: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(reports == [
			MockHomeReport(caller: "Screen", calledType: "Detail", isInsideSendableFunction: false, outcome: "notMockedByThisModule"),
		])
	}

	@Test
	mutating func mockHome_reportsNoCall_whenTreeRenamesProperty() async throws {
		// A rename builds nothing, so it calls nothing: only the types the tree builds are reported.
		let reports = try await homeReports(of: "Screen", in: [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(detail: Detail, child: Child) {
			        self.detail = detail
			        self.child = child
			    }

			    @Instantiated let detail: Detail
			    @Instantiated let child: Child
			}
			""",
			"""
			@Instantiable
			public final class Child: Instantiable {
			    public init(otherDetail: Detail) {
			        self.otherDetail = otherDetail
			    }

			    @Received(fulfilledByDependencyNamed: "detail", ofType: Detail.self) let otherDetail: Detail
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Detail: Instantiable {
			    public init() {}
			}
			""",
		])
		#expect(reports == [
			MockHomeReport(caller: "Screen", calledType: "Child", isInsideSendableFunction: false, outcome: "notMockedByThisModule"),
			MockHomeReport(caller: "Screen", calledType: "Detail", isInsideSendableFunction: false, outcome: MockHomeReport.callsHome),
		])
	}

	@Test
	mutating func mockHome_reportsNothingBeneathHome_whenUnisolatedMockedTypeSpellingMainActorBuildsMainActorType() async throws {
		// Cell 10: an unisolated mocked type that builds a main-actor type compiles only where it spells `@MainActor`, which
		// its home copies. Its caller spells the same, so it calls the home, and the main-actor type is built in the home,
		// as the mocked type's own mock builds it, which reports it.
		let fixture = [
			"""
			@Instantiable(mockAttributes: "@MainActor", generateMock: true)
			public final class Screen: Instantiable {
			    public init(detail: Detail) {
			        self.detail = detail
			    }

			    @Instantiated let detail: Detail
			}
			""",
			"""
			@Instantiable(mockAttributes: "@MainActor", generateMock: true)
			public final class Detail: Instantiable {
			    public init(badge: Badge) {
			        self.badge = badge
			    }

			    @Instantiated let badge: Badge
			}
			""",
			"""
			@MainActor
			@Instantiable
			public final class Badge: Instantiable {
			    public init() {}
			}
			""",
		]
		#expect(try await homeReports(of: "Screen", in: fixture) == [
			MockHomeReport(caller: "Screen", calledType: "Detail", isInsideSendableFunction: false, outcome: MockHomeReport.callsHome),
		])
		#expect(try await homeReports(of: "Detail", in: fixture) == [
			MockHomeReport(caller: "Detail", calledType: "Badge", isInsideSendableFunction: false, outcome: "notMockedByThisModule"),
		])
	}

	@Test
	mutating func mockHome_callsHome_whenCallerAndMockedTypeSpellSameAvailability() async throws {
		// Cell 5e: both mocks spell the same `@available`, both on the main actor through their superclass.
		let reports = try await homeReports(of: "Screen", in: [
			"""
			@MainActor
			open class MainActorBase {
			    public init() {}
			}
			""",
			"""
			@Instantiable(mockAttributes: "@available(macOS 13.0, iOS 16.0, *)", generateMock: true)
			public final class Screen: MainActorBase, Instantiable {
			    public init(detail: Detail) {
			        self.detail = detail
			        super.init()
			    }

			    @Instantiated let detail: Detail
			}
			""",
			"""
			@Instantiable(mockAttributes: "@available(macOS 13.0, iOS 16.0, *)", generateMock: true)
			public final class Detail: MainActorBase, Instantiable {
			    public override init() {
			        super.init()
			    }
			}
			""",
		])
		#expect(reports == [
			MockHomeReport(caller: "Screen", calledType: "Detail", isInsideSendableFunction: false, outcome: MockHomeReport.callsHome),
		])
	}

	@Test
	mutating func mockHome_buildsInline_whenMockedTypeIsAnotherModules() async throws {
		// Cell 7: the type's own module writes its `mock()`, so this module writes no home for it.
		let otherModuleOutput = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Detail: Instantiable {
				    public init() {}
				}
				""",
			],
			filesToDelete: &filesToDelete,
			moduleMembershipArguments: ["--module-name", "Details", "--package-name", "Example"],
		)
		let reports = try await observingReports { filesToDelete in
			_ = try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(detail: Detail) {
					        self.detail = detail
					    }

					    @Instantiated let detail: Detail
					}
					""",
				],
				dependentModuleInfoPaths: [otherModuleOutput.writtenModuleInfoOutputPath],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// The other module's types are not visible to the standalone compile verifier.
				skipCompileVerification: true,
			)
		}
		#expect(reports.filter { $0.caller == "Screen" } == [
			MockHomeReport(caller: "Screen", calledType: "Detail", isInsideSendableFunction: false, outcome: "notMockedByThisModule"),
		])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The reports of `caller`'s mock over `fixture`, in the order they arrive.
	private mutating func homeReports(of caller: String, in fixture: [String]) async throws -> [MockHomeReport] {
		try await observingReports { filesToDelete in
			_ = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}.filter { $0.caller == caller }
	}

	private mutating func observingReports(_ body: (inout [URL]) async throws -> Void) async throws -> [MockHomeReport] {
		let (stream, continuation) = AsyncStream.makeStream(of: MockHomeReport.self)
		try await MockHomeObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await body(&filesToDelete)
		}
		continuation.finish()
		var reports = [MockHomeReport]()
		for await report in stream {
			reports.append(report)
		}
		return reports
	}
}
