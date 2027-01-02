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
@testable import SafeDIToolTestSupport

/// The base corpus's value oracle: the mirror model, its cross-check against a generated mock, and the oracle's
/// verdict on a generated mock edited to build a wrong value. See "Graph fuzzer" in CLAUDE.md.
struct SafeDIToolGraphFuzzerValueOracleTests {
	// MARK: Mirrors

	@Test
	func mirror_declaresPromotedDependencyOnce_whenTwoTypesOfTheMockedTypesTreeReceiveIt() throws {
		#expect(try Self.mirrorSource(of: "S1_Screen", in: Self.sharedStoreFixture) == """
		@Instantiable(isRoot: true)
		public final class S1_ZMirror0: Instantiable {
			public init(detail: S1_Detail, store: S1_Store) {
				self.detail = detail
				self.store = store
				differentialMirrorValue = S1_Screen(detail: detail)
			}

			@Instantiated let detail: S1_Detail
			@Instantiated let store: S1_Store
			let differentialMirrorValue: S1_Screen
		}

		""")
	}

	@Test
	func mirror_declaresRequiredDependencyBesideItsOnlyIfAvailableAlias_whenOneTypeRequiresItAndAnotherAliasesIt() throws {
		#expect(try Self.mirrorSource(of: "S1_Screen", in: Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let editor: S1_Editor", "@Instantiated let preview: S1_Preview"]),
			Self.type("S1_Editor", properties: ["@Received let session: S1_Session"]),
			Self.type("S1_Preview", properties: ["@Received(fulfilledByDependencyNamed: \"session\", ofType: S1_Session.self, onlyIfAvailable: true) let sessionAlias: S1_Session?"]),
			Self.type("S1_Session", properties: []),
		])) == """
		@Instantiable(isRoot: true)
		public final class S1_ZMirror0: Instantiable {
			public init(editor: S1_Editor, preview: S1_Preview, session: S1_Session) {
				self.editor = editor
				self.preview = preview
				self.session = session
				differentialMirrorValue = S1_Screen(editor: editor, preview: preview)
			}

			@Instantiated let editor: S1_Editor
			@Instantiated let preview: S1_Preview
			@Instantiated let session: S1_Session
			let differentialMirrorValue: S1_Screen
		}

		""")
	}

	@Test
	func mirror_declaresOneWrapper_whenMockedTypesTreeReceivesDependencyLazilyAndByValue() throws {
		#expect(try Self.mirrorSource(of: "S1_Screen", in: Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let list: S1_List", "@Instantiated let badge: S1_Badge"]),
			Self.type("S1_List", properties: ["@Received let cache: LazilyInstantiated<S1_Cache>"]),
			Self.type("S1_Badge", properties: ["@Received let cache: S1_Cache"]),
			Self.type("S1_Cache", properties: []),
		])) == """
		@Instantiable(isRoot: true)
		public final class S1_ZMirror0: Instantiable {
			public init(list: S1_List, badge: S1_Badge, cache: LazilyInstantiated<S1_Cache>) {
				self.list = list
				self.badge = badge
				self.cache = cache
				differentialMirrorValue = S1_Screen(list: list, badge: badge)
			}

			@Instantiated let list: S1_List
			@Instantiated let badge: S1_Badge
			@Instantiated let cache: LazilyInstantiated<S1_Cache>
			let differentialMirrorValue: S1_Screen
		}

		""")
	}

	@Test
	func mirror_declaresMockedTypesOwnPropertyAsWrapperAndPassesItsInstance_whenPromotedDependencyReceivesItLazily() throws {
		#expect(try Self.mirrorSource(of: "S1_Screen", in: Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let cache: S1_Cache", "@Received let list: S1_List"]),
			Self.type("S1_List", properties: ["@Received let cache: LazilyInstantiated<S1_Cache>"]),
			Self.type("S1_Cache", properties: []),
		])) == """
		@Instantiable(isRoot: true)
		public final class S1_ZMirror0: Instantiable {
			public init(cache: LazilyInstantiated<S1_Cache>, list: S1_List) {
				self.cache = cache
				self.list = list
				differentialMirrorValue = S1_Screen(cache: cache.instance, list: list)
			}

			@Instantiated let cache: LazilyInstantiated<S1_Cache>
			@Instantiated let list: S1_List
			let differentialMirrorValue: S1_Screen
		}

		""")
	}

	@Test
	func mirror_declaresPromotedSiblingsInTheOrderTheTreeFirstReceivesThem_whenTheyReceiveEachOtherOnlyIfAvailable() throws {
		// The mocked type receives `t9` before `t8`, so the mock builds `t9`'s sibling first, whose own receive of `t8`
		// sorts after it by label: the order is where the tree first receives each, not label order.
		#expect(try Self.mirrorSource(of: "S1_T7", in: Self.fixture([
			Self.type("S1_T7", arguments: "generateMock: true", properties: ["@Received let t9: S1_T9", "@Received let t8: S1_T8"]),
			Self.type("S1_T8", properties: ["@Received(onlyIfAvailable: true) let t9: S1_T9?"]),
			Self.type("S1_T9", properties: ["@Received(onlyIfAvailable: true) let t8: S1_T8?"]),
		])) == """
		@Instantiable(isRoot: true)
		public final class S1_ZMirror0: Instantiable {
			public init(t9: S1_T9, t8: S1_T8) {
				self.t9 = t9
				self.t8 = t8
				differentialMirrorValue = S1_T7(t9: t9, t8: t8)
			}

			@Instantiated let t9: S1_T9
			@Instantiated let t8: S1_T8
			let differentialMirrorValue: S1_T7
		}

		""")
	}

	@Test
	func mirror_passesNilForOnlyIfAvailableAlias_whenNothingInTheTreeRequiresItsFulfillingProperty() throws {
		#expect(try Self.mirrorSource(of: "S1_Screen", in: Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: [
				"@Instantiated let detail: S1_Detail",
				"@Received(fulfilledByDependencyNamed: \"session\", ofType: S1_Session.self, onlyIfAvailable: true) let sessionAlias: S1_Session?",
			]),
			Self.type("S1_Detail", properties: []),
			Self.type("S1_Session", properties: []),
		])) == """
		@Instantiable(isRoot: true)
		public final class S1_ZMirror0: Instantiable {
			public init(detail: S1_Detail) {
				self.detail = detail
				differentialMirrorValue = S1_Screen(detail: detail, sessionAlias: nil)
			}

			@Instantiated let detail: S1_Detail
			let differentialMirrorValue: S1_Screen
		}

		""")
	}

	@Test
	func mirror_callsInstantiateWithoutDefaultValuedParameters_whenMockedTypeIsAnExtension() throws {
		#expect(try Self.mirrorSource(of: "S1_Clock", in: Self.fixture([
			"""
			@Instantiable(generateMock: true)
			extension S1_Clock: Instantiable {
				public static func instantiate(store: S1_Store, title: String = "default") -> S1_Clock {
					S1_Clock()
				}
			}

			public final class S1_Clock {
				public init() {}
			}

			""",
			Self.type("S1_Store", properties: []),
		])) == """
		@Instantiable(isRoot: true)
		public final class S1_ZMirror0: Instantiable {
			public init(store: S1_Store) {
				self.store = store
				differentialMirrorValue = S1_Clock.instantiate(store: store)
			}

			@Instantiated let store: S1_Store
			let differentialMirrorValue: S1_Clock
		}

		""")
	}

	@Test
	func mirror_callsHandWrittenMockCustomMockNameNames_whenMockedTypeDeclaresOneUnderMockCondition() throws {
		#expect(try Self.mirrorSource(of: "S1_Clock", in: Self.fixture([
			"""
			@Instantiable(generateMock: true, customMockName: "customMock")
			public final class S1_Clock: Instantiable {
				public init(store: S1_Store, title: String = "default") {
					self.store = store
				}

				@Instantiated let store: S1_Store

				#if DEBUG
				public static func customMock(store: S1_Store, title: String = "default") -> S1_Clock {
					S1_Clock(store: store, title: title)
				}
				#endif
			}

			""",
			Self.type("S1_Store", properties: []),
		])) == """
		@Instantiable(isRoot: true)
		public final class S1_ZMirror0: Instantiable {
			public init(store: S1_Store) {
				self.store = store
				differentialMirrorValue = S1_Clock.customMock(store: store)
			}

			@Instantiated let store: S1_Store
			let differentialMirrorValue: S1_Clock
		}

		""")
	}

	@Test
	func mirror_callsMockOnlyExtensionsMock_whenExtensionPrecedesTheMockedTypesProductionDeclaration() throws {
		#expect(try Self.mirrorSource(of: "S1_Service", in: Self.fixture([
			Self.mockOnlyPreviewExtensionOfService + "\n" + Self.mockedServiceDeclaration,
			Self.type("S1_Store", properties: []),
		])) == Self.serviceMirrorSource)
	}

	@Test
	func mirror_callsMockOnlyExtensionsMock_whenExtensionFollowsTheMockedTypesProductionDeclaration() throws {
		#expect(try Self.mirrorSource(of: "S1_Service", in: Self.fixture([
			Self.mockedServiceDeclaration + "\n" + Self.mockOnlyPreviewExtensionOfService,
			Self.type("S1_Store", properties: []),
		])) == Self.serviceMirrorSource)
	}

	@Test
	func mirror_writesAliasOfOptionalFormWithNonOptionalType_whenMockPromotesTheOptionalFormAndBuildsItNonOptional() throws {
		// The mock promotes the received `value: S1_Value?` its alias requires and builds it non-optional, which the
		// alias reads. The mirror declares that property itself, and production reads a rename of its own property as a
		// rename of exactly that property, so the alias names `S1_Value`.
		#expect(try Self.mirrorSource(of: "S1_Screen", in: Self.retypedAliasFixture) == """
		@Instantiable(isRoot: true)
		public final class S1_ZMirror0: Instantiable {
			public init(valueAlias: S1_Value?, value: S1_Value) {
				self.valueAlias = valueAlias
				self.value = value
				differentialMirrorValue = S1_Screen(valueAlias: valueAlias)
			}

			@Received(fulfilledByDependencyNamed: "value", ofType: S1_Value.self) let valueAlias: S1_Value?
			@Instantiated let value: S1_Value
			let differentialMirrorValue: S1_Screen
		}

		""")
	}

	@Test
	func mirror_forwardsMocksRequiredParametersAndIsBuiltByARootOfItsOwn_whenMockTakesRequiredParameters() throws {
		// The mock takes the forwarded `session`, which the mirror forwards in turn, so that a root holding an
		// instantiator of the mirror builds it with the sample the mock is handed.
		#expect(try Self.mirrorSource(of: "S1_Screen", in: Self.forwardingFixture, forwarding: [GraphFuzzerMirrorProperty(label: "session", type: "S1_Session")]) == """
		@Instantiable
		public final class S1_ZMirror0: Instantiable {
			public init(session: S1_Session, editor: S1_Editor) {
				self.session = session
				self.editor = editor
				differentialMirrorValue = S1_Screen(session: session, editor: editor)
			}

			@Forwarded let session: S1_Session
			@Instantiated let editor: S1_Editor
			let differentialMirrorValue: S1_Screen
		}

		@Instantiable(isRoot: true)
		public final class S1_ZMirror0Host: Instantiable {
			public init(mirrorBuilder: Instantiator<S1_ZMirror0>) {
				self.mirrorBuilder = mirrorBuilder
			}

			@Instantiated let mirrorBuilder: Instantiator<S1_ZMirror0>
		}

		""")
	}

	@Test
	func mirror_declaresAliasOfForwardedProperty_whenMockedTypeAliasesItsOwnForwardedPropertyOnlyIfAvailable() throws {
		// The mock and production bind `sessionAlias` to the forwarded `session`, so the mirror declares the alias beside
		// the value it forwards rather than passing it `nil`.
		let fixture = Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: [
				"@Forwarded let session: S1_Session",
				"@Received(fulfilledByDependencyNamed: \"session\", ofType: S1_Session.self, onlyIfAvailable: true) let sessionAlias: S1_Session?",
			]),
			Self.type("S1_Session", properties: []),
		])

		#expect(try Self.mirrorSource(of: "S1_Screen", in: fixture, forwarding: [GraphFuzzerMirrorProperty(label: "session", type: "S1_Session")]) == """
		@Instantiable
		public final class S1_ZMirror0: Instantiable {
			public init(session: S1_Session, sessionAlias: S1_Session?) {
				self.session = session
				self.sessionAlias = sessionAlias
				differentialMirrorValue = S1_Screen(session: session, sessionAlias: sessionAlias)
			}

			@Forwarded let session: S1_Session
			@Received(fulfilledByDependencyNamed: "session", ofType: S1_Session.self, onlyIfAvailable: true) let sessionAlias: S1_Session?
			let differentialMirrorValue: S1_Screen
		}

		@Instantiable(isRoot: true)
		public final class S1_ZMirror0Host: Instantiable {
			public init(mirrorBuilder: Instantiator<S1_ZMirror0>) {
				self.mirrorBuilder = mirrorBuilder
			}

			@Instantiated let mirrorBuilder: Instantiator<S1_ZMirror0>
		}

		""")
	}

	@Test
	func mirror_forwardsWrapperAndPassesItsInstance_whenMockTakesValueItsTreeReceivesLazily() throws {
		// The mock takes `session` by value and wraps it for the mocked type's lazy receive, handing `S1_Editor` the same
		// instance, so the mirror forwards the wrapper, whose declaration provides its instance too.
		let fixture = Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: [
				"@Received let session: LazilyInstantiated<S1_Session>",
				"@Instantiated let editor: S1_Editor",
			]),
			Self.type("S1_Editor", properties: ["@Received let session: S1_Session"]),
			"public final class S1_Session {}\n",
		])

		#expect(try Self.mirrorSource(of: "S1_Screen", in: fixture, forwarding: [GraphFuzzerMirrorProperty(label: "session", type: "S1_Session")]) == """
		@Instantiable
		public final class S1_ZMirror0: Instantiable {
			public init(session: LazilyInstantiated<S1_Session>, editor: S1_Editor) {
				self.session = session
				self.editor = editor
				differentialMirrorValue = S1_Screen(session: session, editor: editor)
			}

			@Forwarded let session: LazilyInstantiated<S1_Session>
			@Instantiated let editor: S1_Editor
			let differentialMirrorValue: S1_Screen
		}

		@Instantiable(isRoot: true)
		public final class S1_ZMirror0Host: Instantiable {
			public init(mirrorBuilder: Instantiator<S1_ZMirror0>) {
				self.mirrorBuilder = mirrorBuilder
			}

			@Instantiated let mirrorBuilder: Instantiator<S1_ZMirror0>
		}

		""")
	}

	@Test
	func mirror_skipsMockOfTreeOnlyAnAppAboveCanHold_whenTheMockedTypeInstantiatesATypeNoDeclarationBuilds() {
		// The mock takes the unbuildable `token` its mocked type instantiates, which no forwarded declaration stands for.
		let fixture = Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let token: S1_Token"]),
			"public final class S1_Token {}\n",
		])

		#expect(Self.mirrorResult(of: "S1_Screen", in: fixture, forwarding: [GraphFuzzerMirrorProperty(label: "token", type: "S1_Token")]) == .failure(.skipped(.typeOnlyAnAppCanBuild)))
	}

	@Test
	func mirror_skipsMockOfTreeOnlyAnAppAboveCanHold_whenATypeBeneathInstantiatesWhatTheMockedTypeReceivesAndNoDeclarationBuilds() {
		// A mirror could forward the `token` that `S1_Screen` receives, but `S1_Editor` instantiates one of its own.
		let fixture = Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Received let token: LazilyInstantiated<S1_Token>", "@Instantiated let editor: S1_Editor"]),
			Self.type("S1_Editor", properties: ["@Instantiated let token: S1_Token"]),
			"public final class S1_Token {}\n",
		])

		#expect(Self.mirrorResult(of: "S1_Screen", in: fixture, forwarding: [GraphFuzzerMirrorProperty(label: "token", type: "S1_Token")]) == .failure(.skipped(.typeOnlyAnAppCanBuild)))
	}

	@Test
	func mirror_skipsMockOfTreeNoAppCanHold_whenItsTreeAlsoInstantiatesATypeNoDeclarationBuilds() {
		// An app above could build `S1_Token`, but the first `S1_Page` takes another.
		let fixture = Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Received let page: S1_Page", "@Instantiated let token: S1_Token"]),
			Self.type("S1_Page", properties: ["@Forwarded let page: S1_Page"]),
			"public final class S1_Token {}\n",
		])

		#expect(Self.mirrorResult(of: "S1_Screen", in: fixture, forwarding: [GraphFuzzerMirrorProperty(label: "page", type: "S1_Page"), GraphFuzzerMirrorProperty(label: "token", type: "S1_Token")]) == .failure(.skipped(.treeNoAppCanHold)))
	}

	@Test
	func mirrorSkips_countOnlyTreesNoAppCanHoldAsImpossible_whenAnAppAboveTheModuleCanHoldTheOthers() {
		#expect(GraphFuzzerMirrorSkip.allCases.filter(\.isOfTreeProductionCannotBuild) == [.treeNoAppCanHold, .requiredOptionalReceiveOfNonOptionalDeclaration, .requiredReceiveOfUncreatedAlias])
	}

	@Test
	func mirror_forwardsWrapper_whenMockTakesValueItsTreeReceivesOnlyLazily() throws {
		let fixture = Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Received let session: LazilyInstantiated<S1_Session>"]),
			"public final class S1_Session {}\n",
		])

		#expect(try Self.mirror(of: "S1_Screen", in: fixture, forwarding: [GraphFuzzerMirrorProperty(label: "session", type: "S1_Session")]).declarations.map { "\($0.attribute) \($0.property)" } == ["@Forwarded session: LazilyInstantiated<S1_Session>"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func plan_skipsMockOfTreeNoAppCanHold_whenMakingTheFirstMockedInstanceTakesAnother() async throws {
		// A `S1_Screen` needs a `S1_Page` that needs a `S1_Screen`, both by value.
		let fixture = Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Forwarded let page: S1_Page"]),
			Self.type("S1_Page", properties: ["@Received let screen: S1_Screen"]),
		])
		let generatedFiles = try await Self.generatedFiles(of: GraphFuzzerOracle.toolOutcome(of: fixture))
		let plan = GraphFuzzerValueOraclePlan(fixture: fixture, generatedFiles: generatedFiles, storingFixture: fixture)

		#expect(plan.modelFailures == [])
		#expect(plan.skips.map { "\($0.typeName): \($0.skip)" } == ["S1_Screen: treeNoAppCanHold"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func plan_skipsMockOfTreeNoAppCanHold_whenMakingTheFirstInstanceTheMockTakesTakesAnother() async throws {
		// The mock of `S1_Screen` takes the `S1_Page` its `S1_Editor` receives, and a `S1_Page` forwards a `S1_Page`.
		let fixture = Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let editor: S1_Editor"]),
			Self.type("S1_Editor", properties: ["@Received let page: S1_Page"]),
			Self.type("S1_Page", properties: ["@Forwarded let page: S1_Page"]),
		])
		let generatedFiles = try await Self.generatedFiles(of: GraphFuzzerOracle.toolOutcome(of: fixture))
		let plan = GraphFuzzerValueOraclePlan(fixture: fixture, generatedFiles: generatedFiles, storingFixture: fixture)

		#expect(plan.modelFailures == [])
		#expect(plan.skips.map { "\($0.typeName): \($0.skip)" } == ["S1_Screen: treeNoAppCanHold"])
	}

	@Test
	func model_saysNoAppCanCallABuilder_whenMakingTheFirstValueItTakesTakesAnother() {
		let model = GraphFuzzerMockMirrorModel(fixture: Self.fixture([
			Self.type("S1_Page", properties: ["@Forwarded let page: S1_Page"]),
			Self.type("S1_Detail", properties: ["@Forwarded let previous: S1_Detail?"]),
		]))

		#expect(["Instantiator<S1_Page>", "ErasedInstantiator<S1_Page, S1_AnyPage>", "ErasedInstantiator<(count: Int, page: S1_Page), S1_AnyPage>", "Instantiator<S1_Detail>"].map(model.canAnAppCall(builderOfType:)) == [false, false, false, true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func plan_comparesMockOnTheMainActor_whenOnlyTheMainActorBuildsItsTree() async throws {
		let fixture = Self.fixture([
			"""
			@MainActor
			@Instantiable(mockAttributes: "@MainActor")
			public final class S1_MainLoader: Instantiable {
				public init() {}
			}

			""",
			"""
			@MainActor
			@Instantiable(mockAttributes: "@MainActor", generateMock: true)
			public final class S1_MainShelf: Instantiable {
				public init(mainLoader: S1_MainLoader) {
					self.mainLoader = mainLoader
				}

				@Instantiated let mainLoader: S1_MainLoader
			}

			""",
		])
		let generatedFiles = try await Self.generatedFiles(of: GraphFuzzerOracle.toolOutcome(of: fixture))
		let plan = GraphFuzzerValueOraclePlan(fixture: fixture, generatedFiles: generatedFiles, storingFixture: fixture)

		#expect(plan.modelFailures == [])
		#expect(plan.mirrors.map { [$0.featureExpression, $0.knownRightExpression, $0.source(conformance: "")] } == [[
			"MainActor.assumeIsolated { S1_MainShelf.mock() }",
			"MainActor.assumeIsolated { S1_ZMirror0().differentialMirrorValue }",
			"""
			@MainActor
			@Instantiable(isRoot: true)
			public final class S1_ZMirror0: Instantiable {
				public init(mainLoader: S1_MainLoader) {
					self.mainLoader = mainLoader
					differentialMirrorValue = S1_MainShelf(mainLoader: mainLoader)
				}

				@Instantiated let mainLoader: S1_MainLoader
				let differentialMirrorValue: S1_MainShelf
			}

			""",
		]])
	}

	@Test
	func mirror_skipsRequiredOptionalReceive_whenMockedTypesTreeBuildsMockedTypeAgainBeneathNonOptionalDeclaration() {
		// The mock promotes the optional `value: S1_Value?` its type receives and builds it non-optional; the mirror, which
		// is not `S1_Screen`, builds the `S1_Screen` its editor's builder makes again, whose required receive of the
		// optional form production does not fulfill with the mirror's non-optional declaration.
		let fixture = Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Received let value: S1_Value?", "@Instantiated let editor: S1_Editor"]),
			Self.type("S1_Editor", properties: ["@Instantiated let screenBuilder: Instantiator<S1_Screen>"]),
			Self.type("S1_Value", properties: []),
		])

		#expect(Self.mirrorResult(of: "S1_Screen", in: fixture) == .failure(.skipped(.requiredOptionalReceiveOfNonOptionalDeclaration)))
	}

	@Test
	func mirror_skipsRequiredOptionalReceive_whenRequiredAliasInPromotedTreeNamesOptionalFormOfNonOptionalDeclaration() {
		// The mock binds `value: S1_Value`, which a required receive promotes, and hands it to the alias of the optional
		// form; production fulfills a required alias of `value: S1_Value?` with no non-optional declaration.
		let fixture = Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Received let value: S1_Value", "@Received let editor: S1_Editor"]),
			Self.type("S1_Editor", properties: ["@Received(fulfilledByDependencyNamed: \"value\", ofType: S1_Value?.self) let valueAlias: S1_Value?"]),
			Self.type("S1_Value", properties: []),
		])

		#expect(Self.mirrorResult(of: "S1_Screen", in: fixture) == .failure(.skipped(.requiredOptionalReceiveOfNonOptionalDeclaration)))
	}

	@Test
	func mirror_declaresNothingForOnlyIfAvailableReceive_whenPromotedTreeReceivesLabelTheMirrorDeclaresWithAnotherType() throws {
		// `S1_Editor`, which the mock promotes, receives `store: S1_Cache?` only if available beneath the mocked type's own
		// `store: S1_Store`: production passes it `nil`, as the mock's override of its own type does, so the pair is compared.
		#expect(try Self.mirrorSource(of: "S1_Screen", in: Self.labelOfAnotherTypeFixture) == """
		@Instantiable(isRoot: true)
		public final class S1_ZMirror0: Instantiable {
			public init(store: S1_Store, editor: S1_Editor) {
				self.store = store
				self.editor = editor
				differentialMirrorValue = S1_Screen(store: store, editor: editor)
			}

			@Instantiated let store: S1_Store
			@Instantiated let editor: S1_Editor
			let differentialMirrorValue: S1_Screen
		}

		""")
	}

	// MARK: Shapes

	@Test
	func shapes_omitOnlyIfAvailableReceiveLeftUnbuilt_whenMockedTypesOwnChildProvidesTheReceive() throws {
		// `S1_B` is handed the mocked type's own `a: S1_A`, which the mock builds: nothing is left to an override.
		#expect(try Self.mirror(of: "S1_T", in: Self.fixture([
			Self.type("S1_T", arguments: "generateMock: true", properties: ["@Instantiated let a: S1_A", "@Instantiated let b: S1_B"]),
			Self.type("S1_A", properties: []),
			Self.type("S1_B", properties: ["@Received(onlyIfAvailable: true) let a: S1_A?"]),
		])).shapes == [])
	}

	@Test
	func shapes_includeOnlyIfAvailableReceiveLeftUnbuilt_whenNothingInTreeProvidesTheReceive() throws {
		// Nothing in the mock's tree declares `c`, so the mock binds it to an override and `S1_B` gets `nil`.
		#expect(try Self.mirror(of: "S1_T", in: Self.fixture([
			Self.type("S1_T", arguments: "generateMock: true", properties: ["@Instantiated let b: S1_B"]),
			Self.type("S1_B", properties: ["@Received(onlyIfAvailable: true) let c: S1_C?"]),
			Self.type("S1_C", properties: []),
		])).shapes == [.onlyIfAvailableReceiveInMockedTypesTreeLeftUnbuilt])
	}

	@Test
	func shapes_omitOnlyIfAvailableReceiveLeftUnbuilt_whenScopeBetweenMockedTypeAndReceiverProvidesTheReceive() throws {
		// `S1_D` is handed the `c: S1_C` that `S1_B`, between it and the mocked type, builds.
		#expect(try Self.mirror(of: "S1_T", in: Self.fixture([
			Self.type("S1_T", arguments: "generateMock: true", properties: ["@Instantiated let b: S1_B"]),
			Self.type("S1_B", properties: ["@Instantiated let c: S1_C", "@Instantiated let d: S1_D"]),
			Self.type("S1_C", properties: []),
			Self.type("S1_D", properties: ["@Received(onlyIfAvailable: true) let c: S1_C?"]),
		])).shapes == [])
	}

	// MARK: Cross-check

	@Test
	func disagreement_isNil_whenMockBuildsWhatTheModelBuilds() {
		let expectation = Self.expectation(of: "S1_Screen", in: Self.sharedStoreFixture)
		#expect(GraphFuzzerMockOverrides.disagreement(between: expectation, andMockFile: Self.sharedStoreMockFile(overrideFields: Self.sharedStoreOverrideFields), typeNamePrefix: "S1_") == nil)
	}

	@Test
	func builtTypeNames_nameTheLeaf_whenBuilderClosureReturnsTheActorClassLeafErased() {
		// Seeds 600 and 768: the actor and the class build the same `ErasedInstantiator` of `ActorClassLeaf`, whose override
		// returns `AnyActorClassLeaf`, and the model names the leaf.
		#expect(GraphFuzzerMockOverrides.builtTypeNames(of: [(label: "actorClassLeafBuilder", type: "(@Sendable () -> S1_AnyActorClassLeaf)?")], typeNamePrefix: "S1_") == ["S1_ActorClassLeaf"])
	}

	@Test
	func disagreement_reportsBothMultisets_whenMockBuildsADependencyTwice() {
		let expectation = Self.expectation(of: "S1_Screen", in: Self.sharedStoreFixture)
		let mockFile = Self.sharedStoreMockFile(overrideFields: Self.sharedStoreOverrideFields + [
			"store_S1_Store: (() -> S1_Store)? = nil",
		])
		#expect(GraphFuzzerMockOverrides.disagreement(between: expectation, andMockFile: mockFile, typeNamePrefix: "S1_") == """
		`S1_Screen.mock()` builds ["S1_Detail", "S1_Store", "S1_Store"] beside `S1_Screen` and takes 0 onlyIfAvailable overrides; the mirror model builds ["S1_Detail", "S1_Store"] and expects 0.
		""")
	}

	@Test
	func disagreement_reportsOverrideCounts_whenMockTakesAnOverrideForADependencyItBuilds() {
		let expectation = Self.expectation(of: "S1_Screen", in: Self.sharedStoreFixture)
		let mockFile = Self.sharedStoreMockFile(overrideFields: Self.sharedStoreOverrideFields + ["store_S1_Store: S1_Store? = nil"])
		#expect(GraphFuzzerMockOverrides.disagreement(between: expectation, andMockFile: mockFile, typeNamePrefix: "S1_") == """
		`S1_Screen.mock()` builds ["S1_Detail", "S1_Store"] beside `S1_Screen` and takes 1 onlyIfAvailable overrides; the mirror model builds ["S1_Detail", "S1_Store"] and expects 0.
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func plan_mirrorsMockTakingRequiredParameter_whenTheHarnessHasASampleOfIt() async throws {
		// The forwarded `session` fulfills the promoted editor's `onlyIfAvailable` receive of it, so the mock takes no
		// override for it, and the model agrees; the mock and its mirror are each handed a sample session.
		let generatedFiles = try await Self.generatedFiles(of: GraphFuzzerOracle.toolOutcome(of: Self.forwardingFixture))
		let plan = GraphFuzzerValueOraclePlan(fixture: Self.forwardingFixture, generatedFiles: generatedFiles, storingFixture: Self.forwardingFixture)

		#expect(plan.modelFailures == [])
		#expect(plan.skips.isEmpty)
		#expect(plan.probePairs == [DifferentialValueProbePair(
			name: "S1_Screen.mock()",
			featureExpression: "S1_Screen.mock(session: differentialValueSample(S1_Session()))",
			knownRightExpression: "S1_ZMirror0Host().mirrorBuilder.instantiate(differentialValueSample(S1_Session())).differentialMirrorValue",
		)])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func plan_handsMockAValueItsMirrorForwards_whenTheTreeReceivesItOnlyIfAvailable() async throws {
		let generatedFiles = try await Self.generatedFiles(of: GraphFuzzerOracle.toolOutcome(of: Self.onlyIfAvailableSessionFixture))
		let plan = GraphFuzzerValueOraclePlan(fixture: Self.onlyIfAvailableSessionFixture, generatedFiles: generatedFiles, storingFixture: Self.onlyIfAvailableSessionFixture)

		#expect(plan.modelFailures == [])
		#expect(plan.probePairs == [
			DifferentialValueProbePair(name: "S1_Screen.mock()", featureExpression: "S1_Screen.mock()", knownRightExpression: "S1_ZMirror0().differentialMirrorValue"),
			DifferentialValueProbePair(
				name: "S1_Screen.mock(safeDIOverrides: every value received only if available)",
				featureExpression: "S1_Screen.mock(safeDIOverrides: .init(session: differentialValueSample(S1_Session())))",
				knownRightExpression: "S1_ZMirror0HandingOptionalValuesHost().mirrorBuilder.instantiate(differentialValueSample(S1_Session())).differentialMirrorValue",
			),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func plan_handsMockNoOptionalValue_whenTheTreeReceivesItsLabelWithTwoTypes() async throws {
		// Production hands each receiver the nearest declaration of a label, so no one value above the screen is what a
		// test's two overrides are.
		let fixture = Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let detail: S1_Detail", "@Received(onlyIfAvailable: true) let session: S1_Session?"]),
			Self.type("S1_Detail", properties: ["@Received(onlyIfAvailable: true) let session: S1_Account?"]),
			Self.type("S1_Session", properties: []),
			Self.type("S1_Account", properties: []),
		])
		let generatedFiles = try await Self.generatedFiles(of: GraphFuzzerOracle.toolOutcome(of: fixture))
		let plan = GraphFuzzerValueOraclePlan(fixture: fixture, generatedFiles: generatedFiles, storingFixture: fixture)

		#expect(plan.mirrors.map(\.mockedTypeName) == ["S1_Screen"])
		#expect(plan.mirrorsHandingOptionalValues == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func plan_leavesOutOnlyTheLazyInstanceACycleOfBuildersReceives_whenAnotherLazyInstanceIsReceivedOutsideTheCycle() {
		// `S1_T3` and `S1_T2` build each other through instantiators, and `S1_T2` receives the root's lazy `S1_T5`; the
		// leaf, in no cycle, receives the root's lazy `S1_Other`.
		let fixture = Self.fixture([
			Self.type("S1_Root", arguments: "isRoot: true", properties: [
				"@Instantiated let lazyT5: LazilyInstantiated<S1_T5>",
				"@Instantiated let t3Builder: Instantiator<S1_T3>",
				"@Instantiated let lazyOther: LazilyInstantiated<S1_Other>",
				"@Instantiated let leaf: S1_Leaf",
			]),
			Self.type("S1_T3", properties: ["@Instantiated let t2Builder: Instantiator<S1_T2>"]),
			Self.type("S1_T2", properties: ["@Instantiated let t3Builder: Instantiator<S1_T3>", "@Received let lazyT5: S1_T5"]),
			Self.type("S1_T5", properties: []),
			Self.type("S1_Other", properties: []),
			Self.type("S1_Leaf", properties: ["@Received let lazyOther: S1_Other"]),
		])
		let plan = GraphFuzzerValueOraclePlan(fixture: fixture, generatedFiles: [:], storingFixture: fixture)

		#expect(plan.lazyInstanceTypeNamesReadInBuilderCycles == ["S1_T5"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func plan_handsMockAClassOfItsOwn_whenNothingConformsToAForwardedProtocolWithoutRequirements() async throws {
		let fixture = Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Forwarded let session: any S1_SessionProtocol"]),
			"public protocol S1_SessionProtocol {}\n",
		])
		let generatedFiles = try await Self.generatedFiles(of: GraphFuzzerOracle.toolOutcome(of: fixture))
		let plan = GraphFuzzerValueOraclePlan(fixture: fixture, generatedFiles: generatedFiles, storingFixture: fixture)

		#expect(plan.modelFailures == [])
		#expect(plan.mirrors.map(\.mockArguments) == [["session: differentialValueSample({ () -> any S1_SessionProtocol in final class ConformingSample: S1_SessionProtocol {}; return ConformingSample() }())"]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func plan_mirrorsMock_whenItSpellsAReceivedTuplesLabelInBackticksAndTheTreeDoesNot() async throws {
		let builderType = "ErasedInstantiator<(default: Int, count: Int), S1_AnyPage>"
		let fixture = Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Received let pageBuilder: \(builderType)"]),
			"public final class S1_AnyPage {}\n",
		])
		let generatedFiles = try await Self.generatedFiles(of: GraphFuzzerOracle.toolOutcome(of: fixture))
		let plan = GraphFuzzerValueOraclePlan(fixture: fixture, generatedFiles: generatedFiles, storingFixture: fixture)

		#expect(try #require(generatedFiles["S1_Screen+SafeDIMock.swift"]).contains("`default`: Int"))
		#expect(plan.modelFailures == [])
		#expect(plan.mirrors.map { $0.declarations.map(\.property) } == [[GraphFuzzerMirrorProperty(label: "pageBuilder", type: builderType)]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func plan_skipsMockTakingRequiredParameter_whenTheHarnessHasNoSampleOfIt() async throws {
		// No type of the graph fulfills the forwarded existential, and the harness writes no conformance to what it asks for.
		let fixture = Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Forwarded let session: any S1_SessionProtocol"]),
			"public protocol S1_SessionProtocol {\n\tvar token: String { get }\n}\n",
		])
		let generatedFiles = try await Self.generatedFiles(of: GraphFuzzerOracle.toolOutcome(of: fixture))
		let plan = GraphFuzzerValueOraclePlan(fixture: fixture, generatedFiles: generatedFiles, storingFixture: fixture)

		#expect(plan.modelFailures == [])
		#expect(plan.skips.map { "\($0.typeName): \($0.skip)" } == ["S1_Screen: requiredParameter"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func plan_registersSampleOfForwardedProperties_whenAnInstantiatedTypeForwardsValuesTheHarnessCanBuild() async throws {
		let generatedFiles = try await Self.generatedFiles(of: GraphFuzzerOracle.toolOutcome(of: Self.rootOfForwardingScreenFixture))
		let plan = GraphFuzzerValueOraclePlan(fixture: Self.rootOfForwardingScreenFixture, generatedFiles: generatedFiles, storingFixture: Self.rootOfForwardingScreenFixture)

		#expect(plan.forwardedPropertiesSamples == [DifferentialValueSample(type: "S1_Screen.ForwardedProperties", expression: "differentialValueSample(S1_Session())")])
	}

	// MARK: Sample values

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_buildGraphTypeThroughItsInitializerWithUnmarkedSampleOfEachProperty_whenEveryPropertyHasOne() {
		let fixture = Self.fixture([
			Self.type("S1_Session", properties: [
				"@Instantiated let store: S1_Store",
				"@Received(onlyIfAvailable: true) let cache: S1_Cache?",
				"@Instantiated let editorBuilder: Instantiator<S1_Editor>",
				"@Instantiated let lazyStore: LazilyInstantiated<S1_Store>",
				"@Forwarded let count: Int",
			]),
			Self.type("S1_Store", properties: []),
			Self.type("S1_Cache", properties: []),
			Self.type("S1_Editor", properties: []),
		])

		// The optional a sample holds is `nil`, which nothing shows; one generated code is handed is a value.
		#expect(Self.samples(of: fixture).expression(ofType: "S1_Session") == "differentialValueSample(S1_Session(store: S1_Store(), cache: nil, editorBuilder: Instantiator { differentialValueUnreachableSample() }, lazyStore: LazilyInstantiated { differentialValueUnreachableSample() }, count: 0))")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_holdATupleOfMarkedValuesInLabelOrder_whenATypeForwardsSeveralValues() {
		let fixture = Self.fixture([
			Self.type("S1_Screen", properties: ["@Forwarded let session: S1_Session", "@Forwarded let count: Int", "@Forwarded let format: @Sendable (Int) -> String"]),
			Self.type("S1_Session", properties: []),
		])

		#expect(Self.samples(of: fixture).forwardedPropertiesSamples == [
			DifferentialValueSample(type: "S1_Screen.ForwardedProperties", expression: "(count: differentialValueNumberedSample { (number: Int) -> Int in Int(1_000_000 + number) }, format: { _ in \"\" }, session: differentialValueSample(S1_Session()))"),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_buildForwardedLazilyInstantiatedWhoseInstanceIsAMarkedSample_whenGeneratedCodeCanReadIt() {
		let fixture = Self.fixture([Self.type("S1_Store", properties: [])])

		#expect(Self.samples(of: fixture).expression(ofType: "SendableLazilyInstantiated<S1_Store>") == "differentialValueSample(SendableLazilyInstantiated { differentialValueSample(S1_Store()) })")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_buildTheFulfillingType_whenAGraphTypeFulfillsTheSampledProtocol() {
		let fixture = Self.fixture([Self.type("S1_Store", arguments: "fulfillingAdditionalTypes: [S1_StoreProtocol.self]", properties: [])])

		#expect(Self.samples(of: fixture).expression(ofType: "S1_StoreProtocol") == "differentialValueSample(S1_Store())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_eraseASampleOfTheErasedType_whenTheTypeIsAnErasingType() {
		let fixture = Self.fixture([
			Self.type("S1_Store", properties: []),
			"public final class S1_AnyStore {\n\tpublic init(_ value: S1_Store) {\n\t\tself.value = value\n\t}\n\n\tpublic let value: S1_Store\n}\n",
		])

		#expect(Self.samples(of: fixture).expression(ofType: "S1_AnyStore") == "differentialValueSample(S1_AnyStore(S1_Store()))")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_markTheErasedInstance_whenTheErasingTypeIsAStructure() {
		// The describer finds no identity on the structure itself, and would call the builder of an unmarked store.
		#expect(Self.samples(of: Self.erasedStoreFixture).expression(ofType: "S1_AnyStore", named: "store") == "differentialValueSample(S1_AnyStore(differentialValueSample(S1_Store(editorBuilder: Instantiator { differentialValueUnreachableSample() }), named: \"store\")), named: \"store\")")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func compare_isEqual_whenASampleStructureErasesAnInstanceWithABuilderNobodyMayCall() async throws {
		#expect(try await Self.differences(ofMockOfErasedStore: "S1_Screen(store: store)").isEmpty)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func compare_throws_whenTheGeneratedCodeCallsTheBuilderOfTheInstanceThatASampleStructureErases() async throws {
		let error = try await #require(throws: DifferentialValueOracleError.self) {
			try await Self.differences(ofMockOfErasedStore: "{ _ = store.value.editorBuilder.instantiate(); return S1_Screen(store: store) }()")
		}

		#expect(error.path == .feature)
		#expect(error.stage == .runningProbes)
		#expect(error.description.contains("Fatal error: A sample value's builder was called."))
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares values, which are compiled only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func compare_differs_whenTheGeneratedCodeHandsOnAnotherInstanceThanTheOneThatASampleStructureErases() async throws {
		let differences = try await Self.differences(ofMockOfErasedStore: "S1_Screen(store: S1_AnyStore(S1_Store(editorBuilder: Instantiator { S1_Editor() })))")
		#expect(differences.first?.path == ["<1> S1_Screen", "store", "value"], "\(differences)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_holdNothing_whenATypeTakesItselfByValueThroughItsProperties() {
		let fixture = Self.fixture([
			Self.type("S1_Session", properties: ["@Received let store: S1_Store"]),
			Self.type("S1_Store", properties: ["@Received let session: S1_Session"]),
		])

		#expect(Self.samples(of: fixture).expression(ofType: "S1_Session") == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_holdNothing_whenATypeTakesItselfThroughAnExtensionsInstantiate() {
		let fixture = Self.fixture([
			Self.type("S1_Session", properties: ["@Instantiated let ext: S1_Ext"]),
			"@Instantiable\nextension S1_Ext: Instantiable {\n\tpublic static func instantiate(session: S1_Session) -> S1_Ext {\n\t\tS1_Ext()\n\t}\n}\n",
			"public final class S1_Ext: Sendable {\n\tpublic init() {}\n}\n",
		])

		#expect(Self.samples(of: fixture).expression(ofType: "S1_Session") == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_holdNothing_whenTheTypesInitializerIsPackage() {
		let fixture = Self.fixture([Self.type("S1_Store", properties: []).replacingOccurrences(of: "public init()", with: "package init()")])

		#expect(Self.samples(of: fixture).expression(ofType: "S1_Store") == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_callThePublicMockWithASampleOfEachRequiredValue_whenTheTypesInitializerIsPackage() {
		let fixture = Self.fixture([
			Self.type("S1_Store", properties: ["@Forwarded let count: Int"]).replacingOccurrences(of: "public init(", with: "package init("),
		])
		let samples = GraphFuzzerSampleValues(fixture: fixture, model: GraphFuzzerMockMirrorModel(fixture: fixture), publicMockParametersByTypeName: ["S1_Store": [GraphFuzzerMirrorProperty(label: "count", type: "Int")]])

		#expect(samples.expression(ofType: "S1_Store") == "differentialValueSample(S1_Store.mock(count: 0))")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_spellTheWayToTheType_whenItIsNestedThroughAnExtension() {
		let fixture = Self.fixture([
			"extension S1_Dock {\n\t@Instantiable\n\tpublic final class S1_Pin: Instantiable {\n\t\tpublic init() {}\n\t}\n}\n",
		])

		#expect(Self.samples(of: fixture).expression(ofType: "S1_Pin") == "differentialValueSample(S1_Dock.S1_Pin())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_holdNothing_whenTheTypeIsNestedThroughAPackageExtension() {
		let fixture = Self.fixture([
			"package extension S1_Dock {\n\t@Instantiable\n\tfinal class S1_Pin: Instantiable {\n\t\tinit() {}\n\t}\n}\n",
		])

		#expect(Self.samples(of: fixture).expression(ofType: "S1_Dock.S1_Pin") == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_spellTheWayToTheType_whenItIsPublicInAPackageExtension() {
		let fixture = Self.fixture([
			"package extension S1_Dock {\n\t@Instantiable\n\tpublic final class S1_Pin: Instantiable {\n\t\tpublic init() {}\n\t}\n}\n",
		])

		#expect(Self.samples(of: fixture).expression(ofType: "S1_Dock.S1_Pin") == "differentialValueSample(S1_Dock.S1_Pin())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_callTheTypesOwnInitializer_whenTwoModulesInstantiateItInAnExtension() {
		let instantiation = "@Instantiable(conformsElsewhere: true)\nextension S1_Session {\n\tpublic static func instantiate() -> S1_Session {\n\t\tS1_Session()\n\t}\n}\n"
		let fixture = Self.fixture([
			"public final class S1_Session: Instantiable {\n\tpublic init() {}\n}\n",
			instantiation,
			instantiation,
		])

		#expect(Self.samples(of: fixture).expression(ofType: "S1_Session") == "differentialValueSample(S1_Session())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_buildThePlainClassThatConforms_whenNoGraphTypeFulfillsTheSampledProtocol() {
		let fixture = Self.fixture([
			"public protocol S1_Api: Sendable {}\n\npublic final class S1_LiveApi: S1_Api, Sendable {\n\tpublic init() {}\n}\n",
		])

		#expect(Self.samples(of: fixture).expression(ofType: "any S1_Api") == "differentialValueSample(S1_LiveApi())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_buildThePlainClassThatConforms_whenItStoresWhenItWasCreated() {
		let fixture = Self.fixture([
			"public protocol S1_Api: Sendable {}\n\npublic final class S1_LiveApi: S1_Api, Sendable {\n\tlet differentialValueCreationStamp = S1_CreationStamp.next()\n\n\tpublic init() {}\n}\n",
		])

		#expect(Self.samples(of: fixture).expression(ofType: "any S1_Api") == "differentialValueSample(S1_LiveApi())")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_holdTheSampleOfAResultsSuccess_whenTheTypeIsAResult() {
		let fixture = Self.fixture([Self.type("S1_Store", properties: [])])

		#expect(Self.samples(of: fixture).expression(ofType: "Result<S1_Store, any Error>") == "Result<S1_Store, any Error>.success(differentialValueSample(S1_Store()))")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_buildWhatTheAliasStandsFor_whenTheTypeIsATypeAlias() {
		let fixture = Self.fixture(["public typealias S1_Identifier = String\n"])

		#expect(Self.samples(of: fixture).expression(ofType: "S1_Identifier", named: "identifier") == "\"identifier\"")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func sampleValues_holdAValueOfEveryForwardedTupleElement_whenTheGraphDeclaresItsHelperTypes() {
		let fixture = Self.fixture(GraphFuzzerForwardedTupleElement.allCases.compactMap { $0.helperDeclaration(prefix: "S1_", areSendable: true).map { $0 + "\n" } })
		let samples = Self.samples(of: fixture)

		let expressions = GraphFuzzerForwardedTupleElement.allCases.flatMap { element in
			[false, true].map { isSendable in samples.expression(ofType: element.spelledType(prefix: "S1_", isSendable: isSendable)) ?? "none" }
		}

		#expect(expressions == [
			"nil", "nil",
			"S1_ForwardedTupleSpace.Configuration()", "S1_ForwardedTupleSpace.Configuration()",
			"[]", "[]",
			"S1_ForwardedTupleBox<Int>()", "S1_ForwardedTupleBox<Int>()",
			"[]", "[]",
			"[:]", "[:]",
			"{ }", "{ }",
			"{ _ in \"\" }", "{ _ in \"\" }",
			"nil", "nil",
			"differentialValueSample({ () -> any S1_ForwardedTupleProtocol in final class ConformingSample: S1_ForwardedTupleProtocol {}; return ConformingSample() }())",
			"differentialValueSample({ () -> any S1_ForwardedTupleProtocol in final class ConformingSample: S1_ForwardedTupleProtocol {}; return ConformingSample() }())",
			"nil", "nil",
			"(x: nil, y: \"\")", "(x: nil, y: \"\")",
			"{ }", "{ }",
			"{ _ in }", "{ _ in }",
			"{ }", "{ }",
			"{ }", "{ }",
			"{ }", "{ }",
			"{ }", "{ }",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func plan_reportsDisagreementBeforeSkipping_whenMockTakingRequiredParameterBuildsWhatTheModelDoesNot() async throws {
		var generatedFiles = try await Self.generatedFiles(of: GraphFuzzerOracle.toolOutcome(of: Self.forwardingFixture))
		let mockFile = try #require(generatedFiles["S1_Screen+SafeDIMock.swift"])
		let fieldsStart = "    struct SafeDIOverrides {\n        init(\n"
		try #require(mockFile.contains(fieldsStart), "\(mockFile)")
		generatedFiles["S1_Screen+SafeDIMock.swift"] = mockFile.replacingOccurrences(of: fieldsStart, with: fieldsStart + "            session_S1_Session: (() -> S1_Session)? = nil,\n")
		let plan = GraphFuzzerValueOraclePlan(fixture: Self.forwardingFixture, generatedFiles: generatedFiles, storingFixture: Self.forwardingFixture)

		#expect(plan.modelFailures == [
			"`S1_Screen.mock()` builds [\"S1_Editor\", \"S1_Session\"] beside `S1_Screen` and takes 0 onlyIfAvailable overrides; the mirror model builds [\"S1_Editor\"] and expects 0.",
		])
		#expect(plan.skips.isEmpty)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func plan_mirrorsType_whenConfigurationListsItInAdditionalMocksToGenerate() async throws {
		let fixture = Self.fixture([
			Self.type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let clock: S1_Clock"]) + "\n#SafeDIConfiguration(additionalMocksToGenerate: [\"S1_Clock\"])\n",
			Self.type("S1_Clock", properties: ["@Instantiated let store: S1_Store"]),
			Self.type("S1_Store", properties: []),
		])
		let generatedFiles = try await Self.generatedFiles(of: GraphFuzzerOracle.toolOutcome(of: fixture))
		let plan = GraphFuzzerValueOraclePlan(fixture: fixture, generatedFiles: generatedFiles, storingFixture: fixture)

		#expect(plan.modelFailures == [])
		#expect(plan.mirrors.map(\.mockedTypeName) == ["S1_Clock"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func plan_skipsMockedTypeThatForwardsAValue_whenItsTypesHandWrittenMockDefaultsTheMocksParameter() async throws {
		// `S1_Screen.mock(clock:)` defaults `clock` to `S1_Clock.customMock()`, so it takes no required parameter, yet no
		// production declaration builds the value for a mirror (base corpus seed 1093 of the mock vocabulary draw).
		let fixture = Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Forwarded let clock: S1_Clock"]),
			"""
			@Instantiable(generateMock: true, customMockName: "customMock")
			public final class S1_Clock: Instantiable {
				public init() {}

				#if DEBUG
				public static func customMock() -> S1_Clock {
					S1_Clock()
				}
				#endif
			}

			""",
		])
		let generatedFiles = try await Self.generatedFiles(of: GraphFuzzerOracle.toolOutcome(of: fixture))
		let plan = GraphFuzzerValueOraclePlan(fixture: fixture, generatedFiles: generatedFiles, storingFixture: fixture)

		#expect(try #require(generatedFiles["S1_Screen+SafeDIMock.swift"]).contains("clock: S1_Clock = S1_Clock.customMock()"))
		#expect(plan.modelFailures == [])
		#expect(plan.skips.map { "\($0.typeName): \($0.skip)" } == ["S1_Screen: requiredParameter"])
		#expect(plan.mirrors.map(\.mockedTypeName) == ["S1_Clock"])
	}

	// MARK: Hand-written mocks

	/// A root whose mock builds `S1_Feature`, which declares a hand-written `mock` in its body, `S1_Clock`, whose
	/// `customMockName` names its hand-written mock beside its generated one, and `S1_Service`, a `struct` with a
	/// `mockOnly` extension.
	private static let handWrittenMocksFixture = fixture([
		type("S1_Root", arguments: "generateMock: true", properties: ["@Instantiated let feature: S1_Feature", "@Instantiated let clock: S1_Clock", "@Instantiated let service: S1_Service"]),
		"""
		@Instantiable
		public final class S1_Feature: Instantiable {
			public init(store: S1_Store) {
				self.store = store
			}

			@Instantiated let store: S1_Store

			#if DEBUG
			public static func mock(store: S1_Store) -> S1_Feature {
				S1_Feature(store: store)
			}
			#endif
		}

		""",
		"""
		@Instantiable(generateMock: true, customMockName: "customMock")
		public final class S1_Clock: Instantiable {
			public init() {}

			#if DEBUG
			public static func customMock() -> S1_Clock {
				S1_Clock()
			}
			#endif
		}

		""",
		type("S1_Store", properties: []),
		"""
		#if DEBUG
		@Instantiable(mockOnly: true)
		extension S1_Service {
			public static func mock() -> S1_Service {
				S1_Service()
			}
		}
		#endif

		@Instantiable
		public struct S1_Service: Instantiable {
			public init() {}
		}

		""",
	])

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func handWrittenMockBypassFailure_isNil_whenGeneratedMocksCallEachHandWrittenMock() async throws {
		let outcome = try await GraphFuzzerOracle.toolOutcome(of: Self.handWrittenMocksFixture)
		let runs = GraphFuzzerToolRuns(fixture: Self.handWrittenMocksFixture, firstOutcome: outcome, secondOutcome: outcome)
		let rootMock = try #require(try Self.generatedFiles(of: outcome)["S1_Root+SafeDIMock.swift"])

		#expect(rootMock.contains("S1_Feature.mock(store: store)"))
		#expect(rootMock.contains("S1_Clock.customMock()"))
		#expect(rootMock.contains("S1_Service.mock()"))
		#expect(runs.handWrittenMockBypassFailure == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func handWrittenMockBypassFailure_reportsEachConstruction_whenGeneratedMockCallsInitializersOfTypesWithHandWrittenMocks() async throws {
		var generatedFiles = try await Self.generatedFiles(of: GraphFuzzerOracle.toolOutcome(of: Self.handWrittenMocksFixture))
		let rootMock = try #require(generatedFiles["S1_Root+SafeDIMock.swift"])
		generatedFiles["S1_Root+SafeDIMock.swift"] = rootMock
			.replacingOccurrences(of: "S1_Feature.mock(store: store)", with: "S1_Feature(store: store)")
			.replacingOccurrences(of: "S1_Service.mock()", with: "S1_Service.init()")
		let outcome = GraphFuzzerToolOutcome.accepted(generatedFiles: generatedFiles, warnings: [])
		let failure = GraphFuzzerToolRuns(fixture: Self.handWrittenMocksFixture, firstOutcome: outcome, secondOutcome: outcome).handWrittenMockBypassFailure

		#expect(failure?.kind == .generatedMockBypassesHandWrittenMock)
		#expect(failure?.details.split(separator: "\n").filter { $0.hasPrefix("`S1_Root+SafeDIMock.swift` builds") }.map { $0.prefix { $0 != ":" } } == [
			"`S1_Root+SafeDIMock.swift` builds `S1_Feature` with its initializer, not its hand-written mock",
			"`S1_Root+SafeDIMock.swift` builds `S1_Service` with its initializer, not its hand-written mock",
		])
	}

	// MARK: Known issues

	@Test
	func isolatedValueOracleSeeds_listSeedsOfShapesWhoseValueOracleFixtureDoesNotCompile() {
		let doesNotCompile = GraphFuzzerKnownIssue(reason: "A root mock reproduces a mock shape", signatures: [.valueOracleFixtureDoesNotCompile(containing: "cannot convert value of type")], seeds: [3, 8])
		let rejected = GraphFuzzerKnownIssue(reason: "A fixture the tool rejects", signatures: [.valueOracleFixtureRejected(containing: "is hidden in chain")], seeds: [5])
		let renamed = GraphFuzzerKnownIssue(reason: "An order", signatures: [.renamedGraphDiffers(.mockCode)], seeds: [7])

		#expect(SafeDIToolGraphFuzzerTests.isolatedValueOracleSeeds(of: [doesNotCompile, rejected, renamed]) == [3, 8])
	}

	@Test
	func seamKnownIssues_inheritNoBaseCorpusValueOracleShape() {
		// A shape only the base corpus's value oracle shows is not inherited; one that also documents another failure is,
		// and the seam corpus inherits none of its seeds below its size (`seamCorpusSeedsOfOtherShapes`).
		let doesNotCompile = GraphFuzzerKnownIssue(reason: "A root mock reproduces a mock shape", signatures: [.valueOracleFixtureDoesNotCompile(containing: "cannot convert value of type")], seeds: [3, 8])
		let rejected = GraphFuzzerKnownIssue(reason: "A fixture the tool rejects", signatures: [.valueOracleFixtureRejected(containing: "is hidden in chain")], seeds: [5])
		let rejectedAndRenamed = GraphFuzzerKnownIssue(reason: "A fixture the tool rejects, in a graph whose order changes", signatures: [.valueOracleFixtureRejected(containing: "is hidden in chain"), .renamedGraphDiffers(.mockCode)], seeds: [6])
		let renamed = GraphFuzzerKnownIssue(reason: "An order", signatures: [.renamedGraphDiffers(.mockCode)], seeds: [7])
		// The remedy oracle runs in the seam corpus too, so its shapes are inherited.
		let remedy = GraphFuzzerKnownIssue(reason: "A remedy that leaves its error", signatures: [.remedyLeavesErrorAtSite(.instantiateOnRoot, containing: "is not @Instantiated or @Forwarded")], seeds: [9])

		#expect([doesNotCompile, rejected, rejectedAndRenamed, renamed, remedy].map(\.isBaseCorpusValueOracleShape) == [true, true, false, false, false])
		#expect(SafeDIToolGraphFuzzerTests.seamKnownIssues.allSatisfy { knownIssue in
			knownIssue.signatures.allSatisfy { signature in
				switch signature {
				case .mockBuildsOtherValuesThanProduction, .valueOracleFixtureDoesNotCompile, .valueOracleFixtureRejected, .valueOracleFixtureChangesDrawnMocks:
					false
				case .remedyLeavesErrorAtSite, .compilerError, .compilerWarning, .compilerCrashInGeneratedMock, .renamedGraphDiffers, .renamedGraphDiffersExactly, .integrationsDiffer, .macroRejectsFixture, .seamRejectsGraphInlineAccepts, .seamAcceptsGraphInlineRejects, .holeAcceptedWhereVisibleBuildRejects, .integrationsDisagree, .seamPassesNilWhereInlinePassesValue, .querySuppliersDifferFromGeneratedCode, .seamBuildsOtherValuesThanInline, .holeBuildsOtherValuesThanVisibleBuild, .valueComparatorCouldNotDescribeGraph, .publicMockRejectsGraphKnownRightAccepts, .publicMockBuildsOtherValuesThanKnownRight, .seamRetainsWhatInlineFrees, .publicMockRetainsWhatKnownRightFrees, .holeNamesChangeWithSecondPlace, .callingMockAcceptedWhereTwinReportsShapeError, .callingMockPassesUpUnclassifiedPlace, .callingMockDoesNotCompile:
					true
				case .builderSurface:
					true
				}
			}
		})
	}

	@Test
	func finding_isFailure_whenKnownValueDifferenceIsBesideOneNoValueSignatureMatches() {
		let knownIssue = GraphFuzzerKnownIssue(reason: "A root's mock passes nil for an alias", signatures: [.mockBuildsOtherValuesThanProduction(containing: "feature:     t0BuilderAlias: nil")], seeds: [4])
		let documented = "probe `S4_Root0.mock()` at <1> S4_Root0 > t1 > t0BuilderAlias:\n  feature:     t0BuilderAlias: nil\n  known right: t0BuilderAlias: <4> Instantiator<S4_T0>"
		let undocumented = "probe `S4_T2.mock()` at <1> S4_T2 > t3:\n  feature:     t3: nil\n  known right: t3: <2> S4_T3"
		func failure(_ differences: [String]) -> GraphFuzzerFailure {
			GraphFuzzerFailure(seed: 4, kind: .mockBuildsOtherValuesThanProduction, details: differences.joined(separator: "\n"), valueDifferences: differences)
		}

		#expect(GraphFuzzerFinding(failure: failure([documented]), knownIssue: knownIssue) == .knownIssue(knownIssue, failure([documented])))
		#expect(GraphFuzzerFinding(failure: failure([documented, undocumented]), knownIssue: knownIssue) == .failure(failure([documented, undocumented])))
	}

	// MARK: The value-oracle fixture

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_isNil_whenRootsMockAddsConfigurationToMockedTypesFile() async throws {
		// The root's mock builds `S1_Screen`, whose file then also declares the configuration no drawn mock needed.
		let runs = try await Self.valueOracleToolRuns(of: Self.rootOfMockedScreenFixture)
		let drawnMock = try Self.generatedFile("S1_Screen+SafeDIMock.swift", of: runs.firstOutcome)
		let valueOracleMock = try Self.generatedFile("S1_Screen+SafeDIMock.swift", of: #require(runs.valueOracle?.outcome))

		#expect(valueOracleMock != drawnMock)
		#expect(GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(valueOracleMock) == GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(drawnMock))
		#expect(runs.valueOracleFixtureFailure == nil)
		// The file R6's allowance passes is counted, as the corpus pins it.
		let valueOracle = try #require(runs.valueOracle)
		#expect(valueOracle.drawnMockFileNamesMatchingOnlyAfterNormalization == ["S1_Screen+SafeDIMock.swift"])
		var counts = GraphFuzzerValueOracleCounts()
		counts.add(valueOracle, isCompared: true)
		#expect(counts.drawnMocksMatchingOnlyAfterNormalizationCount == 1)
	}

	@Test
	func matchOnceHomesMerge_matches_whenOneFileBuildsATypeThroughTwoIdenticalHomes() {
		#expect(GraphFuzzerMockOverrides.matchOnceHomesMerge(Self.mockWithOneHome(calledAs: "__safeDI_aBuilder"), Self.mockWithTwoIdenticalHomes))
	}

	@Test
	func matchOnceHomesMerge_doesNotMatch_whenBothFilesHaveAsManyHomes() {
		#expect(!GraphFuzzerMockOverrides.matchOnceHomesMerge(Self.mockWithTwoIdenticalHomes.replacingOccurrences(of: "__safeDI_bBuilder", with: "__safeDI_cBuilder"), Self.mockWithTwoIdenticalHomes))
	}

	@Test
	func matchOnceHomesMerge_doesNotMatch_whenTheSecondHomeBuildsOtherwise() {
		let secondHomeBuildingOtherwise = Self.mockWithTwoIdenticalHomes.replacingOccurrences(
			of: "func __safeDI_bBuilder(parent: S1_Root) -> S1_Leaf {\n            S1_Leaf(parent: parent)",
			with: "func __safeDI_bBuilder(parent: S1_Root) -> S1_Leaf {\n            S1_Leaf(parent: S1_Root())",
		)
		#expect(secondHomeBuildingOtherwise != Self.mockWithTwoIdenticalHomes)
		#expect(!GraphFuzzerMockOverrides.matchOnceHomesMerge(Self.mockWithOneHome(calledAs: "__safeDI_aBuilder"), secondHomeBuildingOtherwise))
	}

	@Test
	func matchOnceHomesMerge_doesNotMatch_whenTheMergedHomeIsCalledWithAnotherArgument() {
		let secondCallHandingAnotherValue = Self.mockWithTwoIdenticalHomes.replacingOccurrences(of: "__safeDI_bBuilder(parent: $0)", with: "__safeDI_bBuilder(parent: S1_Root())")
		#expect(secondCallHandingAnotherValue != Self.mockWithTwoIdenticalHomes)
		#expect(!GraphFuzzerMockOverrides.matchOnceHomesMerge(Self.mockWithOneHome(calledAs: "__safeDI_aBuilder"), secondCallHandingAnotherValue))
	}

	@Test
	func matchOnceHomesMerge_matches_whenCorpusSeed1544sValueOracleRunBuildsATypeThroughOneHomeOfTwo() {
		// Base corpus seed 1544 with node records laying out mocks and writing homes: the `mock()` of `S1544_T0` as each run
		// generates it, with its homes restored, read as `comparableWithAnotherRunsMocks` reads it.
		#expect(Self.seed1544ValueOracleMock != Self.seed1544DrawnMock)
		#expect(GraphFuzzerMockOverrides.matchOnceHomesMerge(Self.seed1544ValueOracleMock, Self.seed1544DrawnMock))
	}

	@Test
	func matchOnceHomesMerge_matches_whenADeeperFunctionDeclaresAHomeOfTheMergedName() {
		// The deeper `__safeDI_bBuilder` is another function, and keeps its name and its calls in both texts.
		let deeperHome = "        func __safeDI_inner() -> S1_Leaf {\n            func __safeDI_bBuilder(parent: S1_Root) -> S1_Leaf {\n                S1_Leaf(parent: S1_Root())\n            }\n            return __safeDI_bBuilder(parent: S1_Root())\n        }\n        let b = "
		let oneHome = Self.mockWithOneHome(calledAs: "__safeDI_aBuilder").replacingOccurrences(of: "        let b = ", with: deeperHome)
		let twoHomes = Self.mockWithTwoIdenticalHomes.replacingOccurrences(of: "        let b = ", with: deeperHome)
		#expect(oneHome.contains("__safeDI_inner") && twoHomes.contains("__safeDI_inner"))
		#expect(GraphFuzzerMockOverrides.matchOnceHomesMerge(oneHome, twoHomes))
	}

	@Test
	func matchOnceBuilderFunctionsAreShapedAlike_matches_whenCorpusSeed1544sValueOracleRunSharesOneBuilderFunctionBetweenTwoPlaces() {
		// Base corpus seed 1544: the value-oracle run's `mock()` of `S1544_T0`, homes restored, builds `S1544_T3` at both
		// places through one function handed each place's override, where the corpus run's declares one function per place
		// that reads its override in place, after a statement.
		#expect(Self.seed1544SharingValueOracleMock != Self.seed1544PerPlaceDrawnMock)
		#expect(!GraphFuzzerMockOverrides.matchOnceHomesMerge(Self.seed1544SharingValueOracleMock, Self.seed1544PerPlaceDrawnMock))
		#expect(GraphFuzzerMockOverrides.matchOnceBuilderFunctionsAreShapedAlike(Self.seed1544SharingValueOracleMock, Self.seed1544PerPlaceDrawnMock))
	}

	@Test
	func matchOnceBuilderFunctionsAreShapedAlike_doesNotMatch_whenTheSharedFunctionIsHandedOnePlacesOverrideAtBoth() {
		let secondPlaceReadingFirstPlacesOverride = Self.seed1544SharingValueOracleMock.replacingOccurrences(of: "safeDIOverrides: safeDIOverrides.t2.t2Builder)", with: "safeDIOverrides: safeDIOverrides.t2.t5Builder.t3Builder)")
		#expect(secondPlaceReadingFirstPlacesOverride != Self.seed1544SharingValueOracleMock)
		#expect(!GraphFuzzerMockOverrides.matchOnceBuilderFunctionsAreShapedAlike(secondPlaceReadingFirstPlacesOverride, Self.seed1544PerPlaceDrawnMock))
	}

	@Test
	func matchOnceBuilderFunctionsAreShapedAlike_doesNotMatch_whenOnePlacesFunctionBuildsOtherwise() {
		let secondPlaceBuildingOtherwise = Self.seed1544PerPlaceDrawnMock.replacingOccurrences(
			of: "safeDIOverrides.t2.t2Builder { safeDIBuilder(t0, service) } else { S1544_T3(t0: t0, service: service) }",
			with: "safeDIOverrides.t2.t2Builder { safeDIBuilder(t0, service) } else { S1544_T3(t0: t0, service: S1544_Service.mock()) }",
		)
		#expect(secondPlaceBuildingOtherwise != Self.seed1544PerPlaceDrawnMock)
		#expect(!GraphFuzzerMockOverrides.matchOnceBuilderFunctionsAreShapedAlike(Self.seed1544SharingValueOracleMock, secondPlaceBuildingOtherwise))
	}

	@Test
	func matchOnceBuilderFunctionsAreShapedAlike_matches_whenCorpusSeed1633sValueOracleRunHandsItsOverrideThroughALocal() {
		// Base corpus seed 1633: the value-oracle run's `mock()` of `S1633_T1` is its own home inlined, whose `@Sendable`
		// function takes the override the corpus run's reads through the local it binds.
		#expect(Self.seed1633HandingValueOracleMock != Self.seed1633ReadingDrawnMock)
		#expect(!GraphFuzzerMockOverrides.matchOnceHomesMerge(Self.seed1633HandingValueOracleMock, Self.seed1633ReadingDrawnMock))
		#expect(GraphFuzzerMockOverrides.matchOnceBuilderFunctionsAreShapedAlike(Self.seed1633HandingValueOracleMock, Self.seed1633ReadingDrawnMock))
	}

	@Test
	func matchOnceBuilderFunctionsAreShapedAlike_doesNotMatch_whenTheFunctionHandedItsOverrideBuildsOtherwise() {
		let buildingWithoutService = Self.seed1633HandingValueOracleMock.replacingOccurrences(of: "S1633_AnyT2(S1633_T2(service: service))", with: "S1633_AnyT2(S1633_T2(service: nil))")
		#expect(buildingWithoutService != Self.seed1633HandingValueOracleMock)
		#expect(!GraphFuzzerMockOverrides.matchOnceBuilderFunctionsAreShapedAlike(buildingWithoutService, Self.seed1633ReadingDrawnMock))
	}

	@Test
	func matchOnceBuilderFunctionsAreShapedAlike_matches_whenCorpusSeed3559sValueOracleRunHandsTheSharedFunctionTheMocksOwnValue() {
		// Base corpus seed 3559: the value-oracle run's `mock()` of `S3559_ActorClassHost` hands `actorClassToken` to the
		// function that builds the leaf at two places of one label, where the corpus run's function reads it from around it.
		#expect(Self.seed3559HandingValueOracleMock != Self.seed3559ReadingDrawnMock)
		#expect(!GraphFuzzerMockOverrides.matchOnceHomesMerge(Self.seed3559HandingValueOracleMock, Self.seed3559ReadingDrawnMock))
		#expect(GraphFuzzerMockOverrides.matchOnceBuilderFunctionsAreShapedAlike(Self.seed3559HandingValueOracleMock, Self.seed3559ReadingDrawnMock))
	}

	@Test
	func matchOnceBuilderFunctionsAreShapedAlike_doesNotMatch_whenTheSharedFunctionIsHandedAnotherValueAtOnePlace() {
		let handed = "__safeDI_S3559_ActorClassLeaf(actorClassToken: actorClassToken, safeDIOverrides: safeDIOverrides.actorClassShelf."
		let anotherTokenOnTheShelf = Self.seed3559HandingValueOracleMock.replacingOccurrences(of: handed, with: handed.replacingOccurrences(of: ": actorClassToken,", with: ": S3559_ActorClassToken(),"))
		#expect(anotherTokenOnTheShelf != Self.seed3559HandingValueOracleMock)
		#expect(!GraphFuzzerMockOverrides.matchOnceBuilderFunctionsAreShapedAlike(anotherTokenOnTheShelf, Self.seed3559ReadingDrawnMock))
	}

	private static let seed3559HandingValueOracleMock = """
	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S3559_ActorClassHost {
	        func __safeDI_S3559_ActorClassLeaf(actorClassToken: S3559_ActorClassToken, safeDIOverrides: S3559_ActorClassLeaf.SafeDIMockConfiguration) -> S3559_ActorClassLeaf {
	            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(actorClassToken, safeDIOverrides.name) } else { S3559_ActorClassLeaf(actorClassToken: actorClassToken, name: safeDIOverrides.name) }
	        }
	        let actorClassToken = if let safeDIBuilder = safeDIOverrides.actorClassToken { safeDIBuilder() } else { S3559_ActorClassToken() }
	        func __safeDI_actorClassStore() -> S3559_ActorClassStore {
	            let actorClassLeafBuilder = Instantiator<S3559_ActorClassLeaf> {
	                __safeDI_S3559_ActorClassLeaf(actorClassToken: actorClassToken, safeDIOverrides: safeDIOverrides.actorClassStore.actorClassLeafBuilder)
	            }
	            return if let safeDIBuilder = safeDIOverrides.actorClassStore.safeDIBuilder { safeDIBuilder(actorClassLeafBuilder) } else { S3559_ActorClassStore(actorClassLeafBuilder: actorClassLeafBuilder) }
	        }
	        let actorClassStore: S3559_ActorClassStore = __safeDI_actorClassStore()
	        func __safeDI_actorClassShelf() -> S3559_ActorClassShelf {
	            let actorClassLeafBuilder = Instantiator<S3559_ActorClassLeaf> {
	                __safeDI_S3559_ActorClassLeaf(actorClassToken: actorClassToken, safeDIOverrides: safeDIOverrides.actorClassShelf.actorClassLeafBuilder)
	            }
	            return if let safeDIBuilder = safeDIOverrides.actorClassShelf.safeDIBuilder { safeDIBuilder(actorClassLeafBuilder) } else { S3559_ActorClassShelf(actorClassLeafBuilder: actorClassLeafBuilder) }
	        }
	        let actorClassShelf: S3559_ActorClassShelf = __safeDI_actorClassShelf()
	        return S3559_ActorClassHost(actorClassToken: actorClassToken, actorClassStore: actorClassStore, actorClassShelf: actorClassShelf)
	    }
	"""

	private static let seed3559ReadingDrawnMock = """
	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S3559_ActorClassHost {
	        let actorClassToken = if let safeDIBuilder = safeDIOverrides.actorClassToken { safeDIBuilder() } else { S3559_ActorClassToken() }
	        func __safeDI_actorClassLeafBuilder(safeDIOverrides: S3559_ActorClassLeaf.SafeDIMockConfiguration) -> S3559_ActorClassLeaf {
	            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(actorClassToken, safeDIOverrides.name) } else { S3559_ActorClassLeaf(actorClassToken: actorClassToken, name: safeDIOverrides.name) }
	        }
	        func __safeDI_actorClassStore() -> S3559_ActorClassStore {
	            let actorClassLeafBuilder = Instantiator<S3559_ActorClassLeaf> {
	                __safeDI_actorClassLeafBuilder(safeDIOverrides: safeDIOverrides.actorClassStore.actorClassLeafBuilder)
	            }
	            return if let safeDIBuilder = safeDIOverrides.actorClassStore.safeDIBuilder { safeDIBuilder(actorClassLeafBuilder) } else { S3559_ActorClassStore(actorClassLeafBuilder: actorClassLeafBuilder) }
	        }
	        let actorClassStore: S3559_ActorClassStore = __safeDI_actorClassStore()
	        func __safeDI_actorClassShelf() -> S3559_ActorClassShelf {
	            let actorClassLeafBuilder = Instantiator<S3559_ActorClassLeaf> {
	                __safeDI_actorClassLeafBuilder(safeDIOverrides: safeDIOverrides.actorClassShelf.actorClassLeafBuilder)
	            }
	            return if let safeDIBuilder = safeDIOverrides.actorClassShelf.safeDIBuilder { safeDIBuilder(actorClassLeafBuilder) } else { S3559_ActorClassShelf(actorClassLeafBuilder: actorClassLeafBuilder) }
	        }
	        let actorClassShelf: S3559_ActorClassShelf = __safeDI_actorClassShelf()
	        return S3559_ActorClassHost(actorClassToken: actorClassToken, actorClassStore: actorClassStore, actorClassShelf: actorClassShelf)
	    }
	"""

	private static let seed1544PerPlaceDrawnMock = """
	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S1544_T0 {
	        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { S1544_Service.mock() }
	        func __safeDI_t5Builder() -> S1544_T5 {
	            let t3Builder = Instantiator<S1544_T3> {
	                __safeDI_t3Builder(t0: $0)
	            }
	            return if let safeDIBuilder = safeDIOverrides.t2.t5Builder.safeDIBuilder { safeDIBuilder(t3Builder) } else { S1544_T5(t3Builder: t3Builder) }
	        }
	        func __safeDI_t3Builder(t0: S1544_T0) -> S1544_T3 {
	            if let safeDIBuilder = safeDIOverrides.t2.t5Builder.t3Builder { safeDIBuilder(t0, service) } else { S1544_T3(t0: t0, service: service) }
	        }
	        func __safeDI_t2() -> S1544_T2 {
	            let t5Builder = Instantiator<S1544_T5>(__safeDI_t5Builder)
	            let t2Builder = Instantiator<S1544_T3> {
	                __safeDI_t2Builder(t0: $0)
	            }
	            return if let safeDIBuilder = safeDIOverrides.t2.safeDIBuilder { safeDIBuilder(t5Builder, t2Builder) } else { S1544_T2(t5Builder: t5Builder, t2Builder: t2Builder) }
	        }
	        let t2: S1544_T2 = __safeDI_t2()
	        let t2Protocol: S1544_T2Protocol = t2 // Declared as S1544_T0.t2Protocol
	        func __safeDI_t2Builder(t0: S1544_T0) -> S1544_T3 {
	            if let safeDIBuilder = safeDIOverrides.t2.t2Builder { safeDIBuilder(t0, service) } else { S1544_T3(t0: t0, service: service) }
	        }
	        return S1544_T0(t2Protocol: t2Protocol)
	    }
	"""

	private static let seed1544SharingValueOracleMock = """
	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S1544_T0 {
	        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { S1544_Service.mock() }
	        func __safeDI_t5Builder() -> S1544_T5 {
	            let t3Builder = Instantiator<S1544_T3> {
	                __safeDI_t3Builder(t0: $0, safeDIOverrides: safeDIOverrides.t2.t5Builder.t3Builder)
	            }
	            return if let safeDIBuilder = safeDIOverrides.t2.t5Builder.safeDIBuilder { safeDIBuilder(t3Builder) } else { S1544_T5(t3Builder: t3Builder) }
	        }
	        func __safeDI_t3Builder(t0: S1544_T0, safeDIOverrides: ((S1544_T0, S1544_Service) -> S1544_T3)?) -> S1544_T3 {
	            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t0, service) } else { S1544_T3(t0: t0, service: service) }
	        }
	        func __safeDI_t2() -> S1544_T2 {
	            let t5Builder = Instantiator<S1544_T5>(__safeDI_t5Builder)
	            let t2Builder = Instantiator<S1544_T3> {
	                __safeDI_t3Builder(t0: $0, safeDIOverrides: safeDIOverrides.t2.t2Builder)
	            }
	            return if let safeDIBuilder = safeDIOverrides.t2.safeDIBuilder { safeDIBuilder(t5Builder, t2Builder) } else { S1544_T2(t5Builder: t5Builder, t2Builder: t2Builder) }
	        }
	        let t2: S1544_T2 = __safeDI_t2()
	        let t2Protocol: S1544_T2Protocol = t2 // Declared as S1544_T0.t2Protocol
	        return S1544_T0(t2Protocol: t2Protocol)
	    }
	"""

	private static let seed1633ReadingDrawnMock = """
	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S1633_T1 {
	        let service: S1633_Service? = safeDIOverrides.service
	        let __safeDI_anyT2Builder__safeDIBuilder = safeDIOverrides.anyT2Builder
	        @Sendable nonisolated func __safeDI_anyT2Builder() -> S1633_AnyT2 {
	            if let safeDIBuilder = __safeDI_anyT2Builder__safeDIBuilder { safeDIBuilder(service) } else { S1633_AnyT2(S1633_T2(service: service)) }
	        }
	        let anyT2Builder = SendableErasedInstantiator<(), S1633_AnyT2>(__safeDI_anyT2Builder)
	        return S1633_T1(anyT2Builder: anyT2Builder)
	    }
	"""

	private static let seed1633HandingValueOracleMock = """
	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S1633_T1 {
	        let service: S1633_Service? = safeDIOverrides.service
	        @Sendable nonisolated func __safeDI_anyT2Builder(safeDIOverrides: (@Sendable (S1633_Service?) -> S1633_AnyT2)?) -> S1633_AnyT2 {
	            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(service) } else { S1633_AnyT2(S1633_T2(service: service)) }
	        }
	        let __safeDI_anyT2Builder__safeDIBuilder = safeDIOverrides.anyT2Builder
	        let anyT2Builder = SendableErasedInstantiator<(), S1633_AnyT2> {
	            __safeDI_anyT2Builder(safeDIOverrides: __safeDI_anyT2Builder__safeDIBuilder)
	        }
	        return S1633_T1(anyT2Builder: anyT2Builder)
	    }
	"""

	private static let seed1544DrawnMock = """
	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S1544_T0 {
	        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { S1544_Service.mock() }
	        func __safeDI_t5Builder() -> S1544_T5 {
	            let t3Builder = Instantiator<S1544_T3> {
	                __safeDI_t3Builder(t0: $0, safeDIOverrides: safeDIOverrides.t2.t5Builder.t3Builder)
	            }
	            return if let safeDIBuilder = safeDIOverrides.t2.t5Builder.safeDIBuilder { safeDIBuilder(t3Builder) } else { S1544_T5(t3Builder: t3Builder) }
	        }
	        func __safeDI_t3Builder(t0: S1544_T0, safeDIOverrides: ((S1544_T0, S1544_Service) -> S1544_T3)?) -> S1544_T3 {
	            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t0, service) } else { S1544_T3(t0: t0, service: service) }
	        }
	        func __safeDI_t2() -> S1544_T2 {
	            let t5Builder = Instantiator<S1544_T5>(__safeDI_t5Builder)
	            let t2Builder = Instantiator<S1544_T3> {
	                __safeDI_t2Builder(t0: $0, safeDIOverrides: safeDIOverrides.t2.t2Builder)
	            }
	            return if let safeDIBuilder = safeDIOverrides.t2.safeDIBuilder { safeDIBuilder(t5Builder, t2Builder) } else { S1544_T2(t5Builder: t5Builder, t2Builder: t2Builder) }
	        }
	        let t2: S1544_T2 = __safeDI_t2()
	        let t2Protocol: S1544_T2Protocol = t2 // Declared as S1544_T0.t2Protocol
	        func __safeDI_t2Builder(t0: S1544_T0, safeDIOverrides: ((S1544_T0, S1544_Service) -> S1544_T3)?) -> S1544_T3 {
	            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t0, service) } else { S1544_T3(t0: t0, service: service) }
	        }
	        return S1544_T0(t2Protocol: t2Protocol)
	    }
	"""

	private static let seed1544ValueOracleMock = """
	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> S1544_T0 {
	        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { S1544_Service.mock() }
	        func __safeDI_t5Builder() -> S1544_T5 {
	            let t3Builder = Instantiator<S1544_T3> {
	                __safeDI_t3Builder(t0: $0, safeDIOverrides: safeDIOverrides.t2.t5Builder.t3Builder)
	            }
	            return if let safeDIBuilder = safeDIOverrides.t2.t5Builder.safeDIBuilder { safeDIBuilder(t3Builder) } else { S1544_T5(t3Builder: t3Builder) }
	        }
	        func __safeDI_t3Builder(t0: S1544_T0, safeDIOverrides: ((S1544_T0, S1544_Service) -> S1544_T3)?) -> S1544_T3 {
	            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t0, service) } else { S1544_T3(t0: t0, service: service) }
	        }
	        func __safeDI_t2() -> S1544_T2 {
	            let t5Builder = Instantiator<S1544_T5>(__safeDI_t5Builder)
	            let t2Builder = Instantiator<S1544_T3> {
	                __safeDI_t3Builder(t0: $0, safeDIOverrides: safeDIOverrides.t2.t2Builder)
	            }
	            return if let safeDIBuilder = safeDIOverrides.t2.safeDIBuilder { safeDIBuilder(t5Builder, t2Builder) } else { S1544_T2(t5Builder: t5Builder, t2Builder: t2Builder) }
	        }
	        let t2: S1544_T2 = __safeDI_t2()
	        let t2Protocol: S1544_T2Protocol = t2 // Declared as S1544_T0.t2Protocol
	        return S1544_T0(t2Protocol: t2Protocol)
	    }
	"""

	private static func mockWithOneHome(calledAs name: String) -> String {
		"""
		extension S1_Root {
		    static func mock() -> S1_Root {
		        let a = Instantiator<S1_Leaf> {
		            \(name)(parent: $0)
		        }
		        func __safeDI_aBuilder(parent: S1_Root) -> S1_Leaf {
		            S1_Leaf(parent: parent)
		        }
		        let b = Instantiator<S1_Leaf> {
		            \(name)(parent: $0)
		        }
		        return S1_Root(a: a, b: b)
		    }
		}
		"""
	}

	private static let mockWithTwoIdenticalHomes = """
	extension S1_Root {
	    static func mock() -> S1_Root {
	        let a = Instantiator<S1_Leaf> {
	            __safeDI_aBuilder(parent: $0)
	        }
	        func __safeDI_aBuilder(parent: S1_Root) -> S1_Leaf {
	            S1_Leaf(parent: parent)
	        }
	        let b = Instantiator<S1_Leaf> {
	            __safeDI_bBuilder(parent: $0)
	        }
	        return S1_Root(a: a, b: b)
	        func __safeDI_bBuilder(parent: S1_Root) -> S1_Leaf {
	            S1_Leaf(parent: parent)
	        }
	    }
	}
	"""

	@Test
	func comparableWithAnotherRunsMocks_dropsHome_whenCorpusRunDeclaresNeitherItNorItsConfiguration() {
		// Base corpus seed 0 with mock worlds shared and homes written: a root's mock builds `S0_Ext`, so the value-oracle
		// run declares `S0_Ext`'s configuration and the home that takes it, neither of which the corpus run needs.
		#expect(GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(Self.mockFileWithConfigurationAndHome, againstCorpusRuns: Self.mockFileWithMockAlone) == GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(Self.mockFileWithMockAlone))
	}

	@Test
	func comparableWithAnotherRunsMocks_keepsHome_whenCorpusRunDeclaresItsConfiguration() {
		// The allowance goes with the configuration's: a home the value-oracle run adds beside a configuration the corpus
		// run already declares is a change of the drawn mock.
		#expect(GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(Self.mockFileWithConfigurationAndHome, againstCorpusRuns: Self.mockFileWithConfiguration) != GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(Self.mockFileWithConfiguration))
	}

	private static let mockFileWithMockAlone = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if DEBUG
	extension S0_Ext {
	    static func mock(
	        title: String = "default"
	    ) -> S0_Ext {
	        return S0_Ext.instantiate(title: title)
	    }
	}
	#endif
	"""

	private static let configurationBlock = """
	#if DEBUG
	extension S0_Ext {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            title: String = "default",
	            _ safeDIBuilder: ((String) -> S0_Ext)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                title: title,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var title: String { __safeDI_storage.title }
	        var safeDIBuilder: ((String) -> S0_Ext)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                title: String,
	                safeDIBuilder: ((String) -> S0_Ext)?
	            ) {
	                self.title = title
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let title: String
	            let safeDIBuilder: ((String) -> S0_Ext)?
	        }
	    }
	}
	#endif
	"""

	private static let mockFileWithConfiguration = mockFileWithMockAlone + "\n" + configurationBlock + "\n"

	private static let mockFileWithConfigurationAndHome = mockFileWithConfiguration + """

	#if DEBUG
	extension S0_Ext {
	    static func __safeDI_mockBuilder(safeDIOverrides: S0_Ext.SafeDIMockConfiguration) -> S0_Ext {
	        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { S0_Ext.instantiate(title: safeDIOverrides.title) }
	    }
	}
	#endif

	"""

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_isNil_whenRootsMockMakesStorageOfDrawnMocksOverridesSendable() async throws {
		// The root's mock builds `S1_Screen` in a `Sendable` builder, which makes `S1_Detail`'s configuration `@Sendable`-typed,
		// so the storage of `S1_Screen`'s overrides, which holds it, is `Sendable` in the value-oracle run alone.
		let runs = try await Self.valueOracleToolRuns(of: Self.sendableRootOfMockedScreenFixture)
		let drawnMock = try Self.generatedFile("S1_Screen+SafeDIMock.swift", of: runs.firstOutcome)
		let valueOracleMock = try Self.generatedFile("S1_Screen+SafeDIMock.swift", of: #require(runs.valueOracle?.outcome))

		#expect(!drawnMock.contains("private final class __safeDI_Storage: Sendable {"))
		#expect(valueOracleMock.contains("private final class __safeDI_Storage: Sendable {"))
		#expect(GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(valueOracleMock) == GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(drawnMock))
		#expect(runs.valueOracleFixtureFailure == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_isNil_whenRootsMockMakesDefaultReadAsValueCall() async throws {
		// `S1_Screen`'s mock builds `S1_Ext` from its configuration. The root's mock builds `S1_Screen` in a `Sendable` builder,
		// which makes `S1_Ext`'s configuration `@Sendable`-typed, so the value-oracle run calls `retryCount`, which the corpus
		// run reads as a value (base corpus seed 1029).
		let runs = try await Self.valueOracleToolRuns(of: Self.sendableRootOfMockedScreenWithAutoclosureDefaultFixture)
		let drawnMock = try Self.generatedFile("S1_Screen+SafeDIMock.swift", of: runs.firstOutcome)
		let valueOracleMock = try Self.generatedFile("S1_Screen+SafeDIMock.swift", of: #require(runs.valueOracle?.outcome))

		#expect(drawnMock.contains("S1_Ext.instantiate(retryCount: safeDIOverrides.retryCount, "))
		#expect(valueOracleMock.contains("S1_Ext.instantiate(retryCount: safeDIOverrides.retryCount(), "))
		#expect(GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(valueOracleMock) == GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(drawnMock))
		#expect(runs.valueOracleFixtureFailure == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_isNil_whenRootsMockMakesDefaultsReadInBuilderFunctionSendableClosures() async throws {
		// `S1_Screen`'s mock builds `S1_Detail` through an instantiator, whose builder function builds `S1_Ext` from its
		// configuration. The root's mock builds `S1_Detail` in a `Sendable` builder, which makes `S1_Ext`'s configuration
		// `@Sendable`-typed, so in the value-oracle run that function calls closures where the corpus run's reads values
		// (base corpus seed 3043).
		let runs = try await Self.valueOracleToolRuns(of: Self.sendableRootOfDetailBehindMockedScreensInstantiatorFixture)
		let drawnMock = try Self.generatedFile("S1_Screen+SafeDIMock.swift", of: runs.firstOutcome)
		let valueOracleMock = try Self.generatedFile("S1_Screen+SafeDIMock.swift", of: #require(runs.valueOracle?.outcome))
		#expect(drawnMock.contains("S1_Ext.instantiate(title: safeDIOverrides.title, "))
		#expect(valueOracleMock.contains("S1_Ext.instantiate(title: safeDIOverrides.title(), "))

		#expect(GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(valueOracleMock) == GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(drawnMock))
		#expect(runs.valueOracleFixtureFailure == nil)
	}

	/// A `Sendable` builder's closure captures a configuration whole where the configuration is `@Sendable`-typed, which the
	/// roots' mocks the value oracle adds can make it, and elsewhere a local that holds the one override it reads.
	@Test(arguments: [154, 172, 496] as [UInt64])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_isNil_whenRootsMockLetsSendableBuildersReadTheConfigurationInPlace(seed: UInt64) async throws {
		let runs = try await Self.valueOracleToolRuns(of: GraphFuzzerGenerator.fixture(forSeed: seed))

		guard case let .accepted(drawnFiles, _) = runs.firstOutcome else { throw ValueOracleTestError.graphRejected("\(runs.firstOutcome)") }
		#expect(drawnFiles.values.contains { $0.contains("__overrides = safeDIOverrides.") })
		#expect(runs.valueOracleFixtureFailure == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_reportsChangedDrawnMock_whenSendableBuildersClosureDropsTheOverrideItReadsInPlace() async throws {
		let runs = try await Self.valueOracleToolRuns(
			of: GraphFuzzerGenerator.fixture(forSeed: 154),
			editingValueOracleFile: "S154_T0+SafeDIMock.swift",
			replacing: "__safeDI_lazyT6(safeDIBuilder: safeDIOverrides.lazyT6)",
			with: "__safeDI_lazyT6(safeDIBuilder: nil)",
		)

		#expect(runs.valueOracle?.drawnMockFileNamesChanged == ["S154_T0+SafeDIMock.swift"])
	}

	/// A loop's further round reads a mocked type's overrides where a root's mock configures that type, and has none to read
	/// where no drawn mock does. 1791's root's mock also adds a home, and 3826's makes the overrides' storage `Sendable`.
	@Test(arguments: [241, 1_764, 1_791, 3_502, 3_826] as [UInt64])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_isNil_whenRootsMockConfiguresATypeThatALoopOfDrawnMockBuildsAgain(seed: UInt64) async throws {
		let runs = try await Self.valueOracleToolRuns(of: GraphFuzzerGenerator.fixture(forSeed: seed))

		#expect(runs.valueOracle?.drawnMockFileNamesMatchingOnlyAfterLeavingOutOverridesOfFurtherRounds.isEmpty == false)
		#expect(runs.valueOracleFixtureFailure == nil)
	}

	/// What else changes in a mock that `matchOnceFurtherRoundsReadNoOverrides` reads is still reported: a parameter more,
	/// another call in place of an override's, and another call beside it.
	@Test(arguments: [
		(original: "    static func mock(\n", replacement: "    static func mock(\n        extra: Int = 0,\n"),
		(original: "} else { S1764_T1(t0: t0, anyT0Builder: anyT0Builder) }", replacement: "} else { S1764_T1.other(t0: t0, anyT0Builder: anyT0Builder) }"),
		(original: "S1764_T1.SafeDIMockConfiguration()", replacement: "__safeDI_entered.configuration.t1Builder"),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_reportsChangedDrawnMock_whenMoreThanTheOverridesOfALoopsFurtherRoundsChanges(change: (original: String, replacement: String)) async throws {
		let runs = try await Self.valueOracleToolRuns(
			of: GraphFuzzerGenerator.fixture(forSeed: 1_764),
			editingValueOracleFile: "S1764_T1+SafeDIMock.swift",
			replacing: change.original,
			with: change.replacement,
		)

		#expect(runs.valueOracle?.drawnMockFileNamesChanged == ["S1764_T1+SafeDIMock.swift"])
		#expect(runs.valueOracleFixtureFailure?.kind == .valueOracleFixtureChangesDrawnMocks)
	}

	/// An override that a loop's further round reads keeps its arguments, its field and what is built without it, both where
	/// the corpus run reads it too (`S14_T6`'s) and where the value-oracle run alone does (`S14_T2`'s).
	@Test(arguments: [
		(original: "safeDIBuilder(t0Builder, t0_S14_T5, t0_S14_T3, t5Builder)", replacement: "safeDIBuilder(t0Builder, t0_S14_T3, t0_S14_T5, t5Builder)"),
		(original: "safeDIBuilder(t0Builder, t0_S14_T5, t0_S14_T3, t5Builder)", replacement: "safeDIBuilder(t0Builder, nil, t0_S14_T3, t5Builder)"),
		(original: "__safeDI_entered.configuration.t0_S14_T5 {", replacement: "__safeDI_entered.configuration.t0_S14_T3 {"),
		(original: "safeDIBuilder(t3, t5Builder, t0_S14_T3_, service)", replacement: "safeDIBuilder(t3, t5Builder, nil, service)"),
		(original: "__safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3, t5Builder, t0_S14_T3_, service) }", replacement: "__safeDI_entered.configuration.t3 { safeDIBuilder(t3, t5Builder, t0_S14_T3_, service) }"),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_reportsChangedDrawnMock_whenAnOverrideOfALoopsFurtherRoundChanges(change: (original: String, replacement: String)) async throws {
		let runs = try await Self.valueOracleToolRuns(
			of: GraphFuzzerGenerator.fixture(forSeed: 14),
			editingValueOracleFile: "S14_T2+SafeDIMock.swift",
			replacing: change.original,
			with: change.replacement,
		)

		#expect(runs.valueOracle?.drawnMockFileNamesChanged == ["S14_T2+SafeDIMock.swift"])
		#expect(runs.valueOracleFixtureFailure?.kind == .valueOracleFixtureChangesDrawnMocks)
	}

	@Test
	func matchOnceFurtherRoundsReadNoOverrides_isFalse_whenTheOverrideIsReadInAnotherFunction() {
		func text(readingIn reader: String, buildingIn builder: String) -> String {
			let functions = [
				reader: "func \(reader)() { if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder() } else { S1_Leaf() } }",
				builder: "func \(builder)() { S1_Leaf() }",
			]
			return functions.sorted { $0.key < $1.key }.map(\.value).joined(separator: "\n")
		}

		#expect(!GraphFuzzerMockOverrides.matchOnceFurtherRoundsReadNoOverrides(text(readingIn: "left", buildingIn: "right"), text(readingIn: "right", buildingIn: "left")))
	}

	@Test(arguments: ["if let safeDIBuilder", "if !__safeDI_entered.isLeftOut, let safeDIBuilder"])
	func matchOnceFurtherRoundsReadNoOverrides_isFalse_whenOnlyTheCorpusRunReadsTheOverride(condition: String) {
		let reading = "return \(condition) = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder() } else { S1_Leaf() }"
		let building = "return S1_Leaf()"

		#expect(GraphFuzzerMockOverrides.matchOnceFurtherRoundsReadNoOverrides(reading, building))
		#expect(!GraphFuzzerMockOverrides.matchOnceFurtherRoundsReadNoOverrides(building, reading))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func init_writesNoSample_whenWhatAForwardedValuesTypeStoresLeadsBackToTheTypeAskedFor() {
		let fixture = GraphFuzzerGenerator.fixture(forSeed: 4_023)

		// The drawn graph's `S4023_Ext` takes nothing. The storing graph's, which the comparator compiles, takes what its
		// extension's `instantiate(…)` takes, and that value leads back to the type asked for, so neither graph has a sample.
		#expect(GraphFuzzerSampleValues(fixture: fixture, model: GraphFuzzerMockMirrorModel(fixture: fixture)).forwardedPropertiesSamples.isEmpty)
		#expect(GraphFuzzerValueOraclePlan(fixture: fixture, generatedFiles: [:]).forwardedPropertiesSamples.isEmpty)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func init_writesNoSampleThatCallsAnInitializerOnlyTheDrawnFixtureHas_whenAForwardedValuesTypeStoresAParameterItReceives() {
		let screen = Self.type("S1_Screen", properties: ["@Forwarded let token: S1_Token"])
		let drawnFixture = Self.fixture([screen, "public final class S1_Token {\n\tpublic init() {}\n}\n"])
		let storingFixture = Self.fixture([screen, "public final class S1_Token {\n\tpublic init(count: Int) {\n\t\tself.count = count\n\t}\n\n\tpublic let count: Int\n}\n"])

		#expect(GraphFuzzerValueOraclePlan(fixture: drawnFixture, generatedFiles: [:], storingFixture: drawnFixture).forwardedPropertiesSamples == [
			DifferentialValueSample(type: "S1_Screen.ForwardedProperties", expression: "differentialValueSample(S1_Token())"),
		])
		#expect(GraphFuzzerValueOraclePlan(fixture: drawnFixture, generatedFiles: [:], storingFixture: storingFixture).forwardedPropertiesSamples.isEmpty)
	}

	/// Each graph's mock hands a builder a function that takes nothing in one run, and calls it in the builder's closure in
	/// the other (252, 749, 2413, 2969, 4164), or shares two functions of one name (4077).
	@Test(arguments: [252, 749, 2_413, 2_969, 4_077, 4_164] as [UInt64])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_isNil_whenRootsMockSharesAFunctionTheDrawnMockHoldsOrHandsOnByName(seed: UInt64) async throws {
		let runs = try await Self.valueOracleToolRuns(of: GraphFuzzerGenerator.fixture(forSeed: seed))

		#expect(runs.valueOracle?.drawnMockFileNamesChanged.isEmpty == true)
		#expect(runs.valueOracleFixtureFailure == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_isNil_whenRootsMockMakesDefaultsASharedFunctionReadsSendableClosures() async throws {
		// A function written from `S1_Ext`'s body takes its configuration, and calls a `@Sendable` autoclosure of it through a
		// local where the configuration isn't `@Sendable`-typed, and in place where the root's mock makes it so.
		let runs = try await Self.valueOracleToolRuns(of: Self.sendableRootOfMockedScreenWithAutoclosureDefaultFixture)
		let drawnMock = try Self.generatedFile("S1_Screen+SafeDIMock.swift", of: runs.firstOutcome)
		let valueOracleMock = try Self.generatedFile("S1_Screen+SafeDIMock.swift", of: #require(runs.valueOracle?.outcome))

		#expect(drawnMock.contains("S1_Ext.instantiate(retryCount: safeDIOverrides.retryCount, pollInterval: __safeDI_pollInterval__default())"))
		#expect(valueOracleMock.contains("S1_Ext.instantiate(retryCount: safeDIOverrides.retryCount(), pollInterval: safeDIOverrides.pollInterval())"))
		#expect(GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(valueOracleMock) == GraphFuzzerMockOverrides.comparableWithAnotherRunsMocks(drawnMock))
		#expect(runs.valueOracleFixtureFailure == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_isNil_whenMirrorWritesAliasOfOptionalFormWithNonOptionalType() async throws {
		// Production accepts the retyped alias, and the model agrees with the mock about what it builds.
		let runs = try await Self.valueOracleToolRuns(of: Self.retypedAliasFixture)

		#expect(runs.valueOracle?.plan.mirrors.map(\.mockedTypeName) == ["S1_Screen"])
		#expect(runs.valueOracleFixtureFailure == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_isNil_whenPromotedTreeReceivesOnlyIfAvailableLabelTheMirrorDeclaresWithAnotherType() async throws {
		// Production accepts the mirror, passing the receive `nil`, so the mock is compared rather than skipped.
		let runs = try await Self.valueOracleToolRuns(of: Self.labelOfAnotherTypeFixture)

		#expect(runs.valueOracle?.plan.mirrors.map(\.mockedTypeName) == ["S1_Screen"])
		#expect(runs.valueOracle?.plan.skips.isEmpty == true)
		#expect(runs.valueOracleFixtureFailure == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_reportsChangedDrawnMock_whenValueOracleRunGeneratesAnotherMockBody() async throws {
		let runs = try await Self.valueOracleToolRuns(
			of: Self.rootOfMockedScreenFixture,
			editingValueOracleFile: "S1_Screen+SafeDIMock.swift",
			replacing: "return S1_Screen(detail: detail)",
			with: "return S1_Screen(detail: S1_Detail())",
		)

		let failure = try #require(runs.valueOracleFixtureFailure)
		#expect(failure.kind == .valueOracleFixtureChangesDrawnMocks)
		#expect(failure.details.prefix { $0 != "\n" } == "S1_Screen+SafeDIMock.swift as the corpus run generates it:")
		#expect(runs.valueOracle?.drawnMockFileNamesChanged == ["S1_Screen+SafeDIMock.swift"])
		#expect(runs.valueOracle?.drawnMockFileNamesMatchingOnlyAfterNormalization == [])
	}

	/// A seed is excused by these texts alone, so each names its function, its parameter and its run.
	@Test
	func parametersOnlyOneRunTakes_namesEachDifference_whenFunctionsTakeOtherParametersOrStandInOneRun() {
		let corpusRun = """
		    static func mock() -> Home {
		        func __safeDI_shelf(lamp: Lamp, build: ((Lamp, Desk) -> Shelf)?) -> Shelf {
		        @Sendable nonisolated func __safeDI_desk(overrides: Desk.Configuration) -> Desk {
		"""
		let valueOracleRun = """
		    static func mock() -> Home {
		        func __safeDI_shelf(build: ((Lamp, Desk) -> Shelf)?, entered: Entered<Shelf>) -> Shelf {
		        func __safeDI_lamp(name: String) -> Lamp {
		        @Sendable nonisolated func __safeDI_desk(overrides: Desk.Configuration) -> Desk {
		"""

		#expect(GraphFuzzerOracle.parametersOnlyOneRunTakes(corpusRun: corpusRun, valueOracleRun: valueOracleRun) == [
			"__safeDI_lamp(name: String) in the value-oracle run",
			"__safeDI_shelf(lamp: Lamp) in the corpus run",
			"__safeDI_shelf(entered: Entered<Shelf>) in the value-oracle run",
		])
		#expect(GraphFuzzerOracle.parametersOnlyOneRunTakes(corpusRun: corpusRun, valueOracleRun: corpusRun) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_reportsRootMockTakesParameter_whenRootsMockTakesParameterBesideItsOverrides() async throws {
		let runs = try await Self.valueOracleToolRuns(
			of: Self.rootOfMockedScreenFixture,
			editingValueOracleFile: "S1_Root+SafeDIMock.swift",
			replacing: "        safeDIOverrides: SafeDIOverrides = .init()\n    ) -> S1_Root {",
			with: "        detail: S1_Detail,\n        safeDIOverrides: SafeDIOverrides = .init()\n    ) -> S1_Root {",
		)

		let failure = try #require(runs.valueOracleFixtureFailure)
		#expect(failure.kind == .rootMockTakesParameter)
		#expect(failure.details.prefix { $0 != "\n" } == "`S1_Root.mock` takes detail: S1_Detail,")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_reportsNoChangedDrawnMock_whenValueOracleRunWritesHomeTheCorpusRunDoesNot() async throws {
		// The value-oracle run mocks `S1_Root`, whose mock shares `S1_Screen`'s world, so `S1_Screen` gets a home its own mock
		// calls, which the corpus run, mocking `S1_Screen` alone, does not write: with the homes put back inline, the two
		// mocks are one.
		let (runs, drawnMockFiles, valueOracleFiles) = try await Self.valueOracleToolRunsSharingFunctions(of: Self.rootOfMockedScreenWithReceivingPanelFixture)

		let fileName = "S1_Screen+SafeDIMock.swift"
		#expect(valueOracleFiles.values.contains { $0.contains("static func __safeDI_mockBuilder") })
		let valueOracleFile = try #require(valueOracleFiles[fileName])
		#expect(valueOracleFile != drawnMockFiles[fileName])
		#expect(try #require(runs.valueOracle).drawnMockFileNamesChanged == [])
		#expect(runs.valueOracleFixtureFailure == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_reportsChangedDrawnMock_whenLocalFunctionOfValueOracleRunsMockIgnoresOverrideItIsHanded() async throws {
		// The leaf's builder function in the screen's own `mock()` ignores the override it is handed.
		let (runs, _, _) = try await Self.valueOracleToolRunsSharingFunctions(
			of: Self.rootOfTwoParentsOfMockedScreenWithLeafBuilderFixture,
			editingValueOracleFilesReplacing: "if let safeDIBuilder { safeDIBuilder() } else { S1_Leaf() }",
			with: "S1_Leaf()",
		)

		#expect(try #require(runs.valueOracle).drawnMockFileNamesChanged == ["S1_Screen+SafeDIMock.swift"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_reportsChangedDrawnMock_whenValueOracleRunsOwnHomeBuildsAnotherValue() async throws {
		// The feature's home, which the screen's mock calls, builds its mark anew.
		let (runs, _, _) = try await Self.valueOracleToolRunsSharingFunctions(
			of: Self.rootOfTwoParentsOfMockedScreenFixture,
			editingValueOracleFilesReplacing: "S1_Feature(mark: mark)",
			with: "S1_Feature(mark: S1_Mark())",
		)

		#expect(try #require(runs.valueOracle).drawnMockFileNamesChanged == ["S1_Feature+SafeDIMock.swift", "S1_Screen+SafeDIMock.swift"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_reportsChangedDrawnMock_whenValueOracleRunsHomeReadsAnotherValueThanItIsHanded() async throws {
		// The panel's home builds a token anew and not with the one the screen's mock hands it.
		let (runs, _, _) = try await Self.valueOracleToolRunsSharingFunctions(
			of: Self.rootOfMockedScreenWithReceivingPanelFixture,
			editingValueOracleFilesReplacing: "S1_Panel(token: token, leaf: leaf)",
			with: "S1_Panel(token: S1_Token(), leaf: leaf)",
		)

		let failure = try #require(runs.valueOracleFixtureFailure)
		#expect(failure.kind == .valueOracleFixtureChangesDrawnMocks)
		#expect(runs.valueOracle?.drawnMockFileNamesChanged == ["S1_Screen+SafeDIMock.swift"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_reportsNoChangedDrawnMock_whenValueOracleRunsMockCallsHomeTheCorpusRunDeclaresInIt() async throws {
		// The value-oracle run mocks `S1_Root`, so the screen's and the feature's functions are shared: the screen's mock,
		// written from its types' bodies, calls the feature's home, where the corpus run's declares
		// the function itself.
		let (runs, drawnMockFiles, valueOracleFiles) = try await Self.valueOracleToolRunsSharingFunctions(of: Self.rootOfTwoParentsOfMockedScreenFixture)

		let fileName = "S1_Screen+SafeDIMock.swift"
		#expect(try #require(valueOracleFiles[fileName]).contains("let feature: S1_Feature = S1_Feature.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.feature)"))
		#expect(try #require(drawnMockFiles[fileName]).contains("let feature: S1_Feature = __safeDI_feature(safeDIOverrides: safeDIOverrides.feature)"))
		#expect(try #require(runs.valueOracle).drawnMockFileNamesChanged == [])
		#expect(runs.valueOracleFixtureFailure == nil)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_reportsChangedDrawnMock_whenHomeBuildsAnotherValueOnlyWhereNothingOverridesIt() async throws {
		let (runs, _, _) = try await Self.valueOracleToolRunsSharingFunctions(
			of: Self.rootOfTwoParentsOfMockedScreenFixture,
			editingValueOracleFilesReplacing: "else { S1_Feature(mark: mark) }",
			with: "else { S1_Feature(mark: S1_Mark()) }",
		)

		#expect(try #require(runs.valueOracle).drawnMockFileNamesChanged == ["S1_Screen+SafeDIMock.swift"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_reportsTypeNameSortingAfterMirror_whenGraphDeclaresOne() async throws {
		// `S1_Zebra` sorts after `S1_ZMirror0`, so the mirror could change the order of the tool's alphabetical walks.
		let runs = try await Self.valueOracleToolRuns(of: Self.fixture(Self.rootOfMockedScreenFixture.swiftFileContent + [
			Self.type("S1_Zebra", arguments: "isRoot: true", properties: []),
		]))

		#expect(runs.valueOracle?.plan.mirrorNamesSortingBeforeTypeNames == ["S1_Zebra"])
		#expect(runs.valueOracleFixtureFailure?.kind == .valueOracleFixtureChangesDrawnMocks)
	}

	// MARK: Overrides

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func overrideProbes_passSentinelThroughConfigurationOfRootsChildAndBuilderOfMockedTypesChild_whenEachMockHasOneField() async throws {
		let runs = try await Self.valueOracleToolRuns(of: Self.rootOfMockedScreenFixture)

		#expect(try #require(runs.valueOracle).overrideProbes == [
			GraphFuzzerOverrideProbe(
				mockedTypeName: "S1_Root",
				label: "screen",
				builtTypeName: "S1_Screen",
				fieldKind: .configuration,
				pair: DifferentialValueProbePair(
					name: "S1_Root.mock(safeDIOverrides: .init(screen: sentinel))",
					featureExpression: "{ S1_ZOverrideSentinel.value = nil; let value = S1_Root.mock(safeDIOverrides: .init(screen: .init(S1_ZOverrideSentinel.recording(S1_Screen.init)))); return (value, S1_ZOverrideSentinel.value) }()",
					knownRightExpression: "{ let known = S1_Root(); return (known, known.screen as Any?) }()",
				),
			),
			GraphFuzzerOverrideProbe(
				mockedTypeName: "S1_Screen",
				label: "detail",
				builtTypeName: "S1_Detail",
				fieldKind: .builder,
				pair: DifferentialValueProbePair(
					name: "S1_Screen.mock(safeDIOverrides: .init(detail: sentinel))",
					featureExpression: "{ S1_ZOverrideSentinel.value = nil; let value = S1_Screen.mock(safeDIOverrides: .init(detail: S1_ZOverrideSentinel.recording(S1_Detail.init))); return (value, S1_ZOverrideSentinel.value) }()",
					knownRightExpression: "{ let known = S1_ZMirror0(); return (known.differentialMirrorValue, known.detail as Any?) }()",
				),
			),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func overrideProbes_passSentinelToBuilderOfPromotedDependencyOnly_whenMockedTypesOwnChildIsAnInstantiator() async throws {
		// The instantiator's field builds `S1_Detail` once per `instantiate()`, so no one instance takes the sentinel's place.
		let runs = try await Self.valueOracleToolRuns(of: Self.overriddenStoreFixture)

		#expect(try #require(runs.valueOracle).overrideProbes.map(\.pair) == [
			DifferentialValueProbePair(
				name: "S1_Screen.mock(safeDIOverrides: .init(store: sentinel))",
				featureExpression: "{ S1_ZOverrideSentinel.value = nil; let value = S1_Screen.mock(safeDIOverrides: .init(store: S1_ZOverrideSentinel.recording(S1_Store.init))); return (value, S1_ZOverrideSentinel.value) }()",
				knownRightExpression: "{ let known = S1_ZMirror0(); return (known.differentialMirrorValue, known.store as Any?) }()",
			),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func overrideProbes_passMocksSamplesAndBuildMirrorThroughItsRoot_whenMockTakesRequiredParameters() async throws {
		// The mock takes the forwarded `session`, so the override's call hands it the sample its own pair hands it, and
		// the known-right side builds the forwarding mirror through its root with the same sample.
		let runs = try await Self.valueOracleToolRuns(of: Self.forwardingFixture)

		#expect(try #require(runs.valueOracle).overrideProbes.map(\.pair) == [
			DifferentialValueProbePair(
				name: "S1_Screen.mock(safeDIOverrides: .init(editor: sentinel))",
				featureExpression: "{ S1_ZOverrideSentinel.value = nil; let value = S1_Screen.mock(session: differentialValueSample(S1_Session()), safeDIOverrides: .init(editor: S1_ZOverrideSentinel.recording(S1_Editor.init))); return (value, S1_ZOverrideSentinel.value) }()",
				knownRightExpression: "{ let known = S1_ZMirror0Host().mirrorBuilder.instantiate(differentialValueSample(S1_Session())); return (known.differentialMirrorValue, known.editor as Any?) }()",
			),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func overrideProbes_passInstantiateEveryParameterButUnlabeledDefaultValuedOne_whenOverriddenTypeIsAnExtension() async throws {
		// The configuration's builder takes each labeled default-valued parameter, and no unlabeled one.
		let runs = try await Self.valueOracleToolRuns(of: Self.fixture([
			// Seed 1 takes the root's second field.
			Self.type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let store: S1_Store", "@Instantiated let clock: S1_Clock"]),
			"""
			@Instantiable
			extension S1_Clock: Instantiable {
				public static func instantiate(store: S1_Store, title: String = "default", _ note: String = "") -> S1_Clock {
					S1_Clock()
				}
			}

			public final class S1_Clock {
				public init() {}
			}

			""",
			Self.type("S1_Store", properties: []),
		]))

		let probes = try #require(runs.valueOracle).overrideProbes
		#expect(probes.map(\.fieldKind) == [.configuration])
		#expect(probes.map(\.pair.featureExpression) == [
			"{ S1_ZOverrideSentinel.value = nil; let value = S1_Root.mock(safeDIOverrides: .init(clock: .init({ S1_ZOverrideSentinel.recorded(S1_Clock.instantiate(store: $0, title: $1)) }))); return (value, S1_ZOverrideSentinel.value) }()",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func overrideProbes_passSentinelThroughHandWrittenMock_whenConfigurationBuildsPropertyWithMockReturningAdditionalType() async throws {
		// `screen` is of the type `S1_Screen`'s hand-written mock returns, so the tool builds it with that mock, and the
		// configuration's builder takes the mock's one parameter rather than the initializer's two.
		let runs = try await Self.valueOracleToolRuns(of: Self.fixture([
			Self.type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let screen: S1_ScreenProtocol"]),
			"""
			public protocol S1_ScreenProtocol {}

			@Instantiable(fulfillingAdditionalTypes: [S1_ScreenProtocol.self])
			public final class S1_Screen: S1_ScreenProtocol, Instantiable {
				public init(detail: S1_Detail, badge: S1_Badge) {
					self.detail = detail
					self.badge = badge
				}

				@Instantiated let detail: S1_Detail
				@Instantiated let badge: S1_Badge
			}

			@Instantiable(fulfillingAdditionalTypes: [S1_ScreenProtocol.self], mockOnly: true)
			extension S1_Screen {
				public static func mock(detail: S1_Detail = S1_Detail()) -> S1_ScreenProtocol {
					S1_Screen(detail: detail, badge: S1_Badge())
				}
			}

			""",
			Self.type("S1_Detail", properties: []),
			Self.type("S1_Badge", properties: []),
		]))

		let probes = try #require(runs.valueOracle).overrideProbes
		#expect(probes.map(\.fieldKind) == [.configuration])
		#expect(probes.map(\.pair.featureExpression) == [
			"{ S1_ZOverrideSentinel.value = nil; let value = S1_Root.mock(safeDIOverrides: .init(screen: .init({ S1_ZOverrideSentinel.recorded(S1_Screen.mock(detail: $0) as! S1_Screen) }))); return (value, S1_ZOverrideSentinel.value) }()",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func overrideProbes_passSentinelThroughRepeatScreensHandWrittenMock_whenCorpusSeedDrawsRepeatedAncestorShapeWhoseMockOmitsBadge() async throws {
		// Base corpus seed 355 draws issue #720's shape, whose `RepeatScreen` mock takes `repeatFlow` and not `repeatBadge`.
		let runs = try await Self.valueOracleToolRuns(of: GraphFuzzerGenerator.fixture(forSeed: 355))

		let probes = try #require(runs.valueOracle).overrideProbes.filter { $0.mockedTypeName == "S355_RepeatRoot" }
		#expect(probes.map(\.pair.featureExpression) == [
			"{ S355_ZOverrideSentinel.value = nil; let value = S355_RepeatRoot.mock(safeDIOverrides: .init(repeatScreen: .init({ S355_ZOverrideSentinel.recorded(S355_RepeatScreen.mock(repeatFlow: $0) as! S355_RepeatScreen) }))); return (value, S355_ZOverrideSentinel.value) }()",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func overrideProbes_omitField_whenItBuildsAProtocolOrAWrapper() async throws {
		// A fulfilled-by-type protocol's field returns the protocol, which the built type's initializer does not, and an
		// instantiator's builds an instance per call.
		let runs = try await Self.valueOracleToolRuns(of: Self.fixture([
			Self.type("S1_Root", arguments: "isRoot: true", properties: [
				"@Instantiated(fulfilledByType: \"S1_Service\") let service: S1_ServiceProtocol",
				"@Instantiated let storeBuilder: Instantiator<S1_Store>",
			]),
			"""
			@Instantiable(fulfillingAdditionalTypes: [S1_ServiceProtocol.self])
			public final class S1_Service: Instantiable, S1_ServiceProtocol {
				public init() {}
			}

			public protocol S1_ServiceProtocol: AnyObject {}

			""",
			Self.type("S1_Store", properties: []),
		]))

		#expect(try #require(runs.valueOracle).overrideProbes == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func overrideProbes_chooseOneFieldByTheSeedAndThePairsPosition_whenMocksHaveSeveralFields() async throws {
		// Seed 1: the first root's pair takes its second field, the second root's its third.
		let runs = try await Self.valueOracleToolRuns(of: Self.fixture([
			Self.type("S1_Root0", arguments: "isRoot: true", properties: ["@Instantiated let a: S1_A", "@Instantiated let b: S1_B", "@Instantiated let c: S1_C"]),
			Self.type("S1_Root1", arguments: "isRoot: true", properties: ["@Instantiated let a: S1_A", "@Instantiated let b: S1_B", "@Instantiated let c: S1_C"]),
			Self.type("S1_A", properties: []),
			Self.type("S1_B", properties: []),
			Self.type("S1_C", properties: []),
		]))

		let probes = try #require(runs.valueOracle).overrideProbes
		#expect(probes.map { "\($0.mockedTypeName).\($0.label)" } == ["S1_Root0.b", "S1_Root1.c"])
		var counts = GraphFuzzerValueOracleCounts()
		counts.add(try #require(runs.valueOracle), isCompared: true)
		#expect(counts.overridePairCount == 2)
		#expect(counts.overrideFieldKindCounts == [.builder: 2])
	}

	// MARK: Overrides at every depth

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func everyDepthOverrideProbes_passSentinelToEveryFieldOfEveryNestedConfiguration_whenTwoParentsBuildOneConfiguredType() async throws {
		let runs = try await Self.valueOracleToolRuns(of: Self.twoParentsOfConfiguredDetailFixture)

		#expect(try #require(runs.valueOracle).everyDepthOverrideProbes == [
			GraphFuzzerEveryDepthOverrideProbe(
				mockedTypeName: "S1_Root",
				paths: [
					"panel", "panel.detail", "panel.detail.pair", "panel.detail.pair.first", "panel.detail.pair.second",
					"screen", "screen.detail", "screen.detail.pair", "screen.detail.pair.first", "screen.detail.pair.second",
				],
				pair: DifferentialValueProbePair(
					name: "S1_Root.mock(safeDIOverrides: every field at every depth)",
					featureExpression: "{ S1_ZOverrideSentinel.records = []; let value = S1_Root.mock(safeDIOverrides: .init(screen: .init(detail: .init(pair: .init(first: S1_ZOverrideSentinel.recording(at: \"screen.detail.pair.first\", S1_Part.init), second: S1_ZOverrideSentinel.recording(at: \"screen.detail.pair.second\", S1_Part.init), S1_ZOverrideSentinel.recording(at: \"screen.detail.pair\", S1_Pair.init)), S1_ZOverrideSentinel.recording(at: \"screen.detail\", S1_Detail.init)), S1_ZOverrideSentinel.recording(at: \"screen\", S1_Screen.init)), panel: .init(detail: .init(pair: .init(first: S1_ZOverrideSentinel.recording(at: \"panel.detail.pair.first\", S1_Part.init), second: S1_ZOverrideSentinel.recording(at: \"panel.detail.pair.second\", S1_Part.init), S1_ZOverrideSentinel.recording(at: \"panel.detail.pair\", S1_Pair.init)), S1_ZOverrideSentinel.recording(at: \"panel.detail\", S1_Detail.init)), S1_ZOverrideSentinel.recording(at: \"panel\", S1_Panel.init)))); return (value, [(\"panel\", S1_ZOverrideSentinel.built(at: \"panel\")), (\"panel.detail\", S1_ZOverrideSentinel.built(at: \"panel.detail\")), (\"panel.detail.pair\", S1_ZOverrideSentinel.built(at: \"panel.detail.pair\")), (\"panel.detail.pair.first\", S1_ZOverrideSentinel.built(at: \"panel.detail.pair.first\")), (\"panel.detail.pair.second\", S1_ZOverrideSentinel.built(at: \"panel.detail.pair.second\")), (\"screen\", S1_ZOverrideSentinel.built(at: \"screen\")), (\"screen.detail\", S1_ZOverrideSentinel.built(at: \"screen.detail\")), (\"screen.detail.pair\", S1_ZOverrideSentinel.built(at: \"screen.detail.pair\")), (\"screen.detail.pair.first\", S1_ZOverrideSentinel.built(at: \"screen.detail.pair.first\")), (\"screen.detail.pair.second\", S1_ZOverrideSentinel.built(at: \"screen.detail.pair.second\"))] as [(String, Any?)]) }()",
					knownRightExpression: "{ let known = S1_Root(); return (known, [(\"panel\", known.panel as Any?), (\"panel.detail\", known.panel.detail as Any?), (\"panel.detail.pair\", known.panel.detail.pair as Any?), (\"panel.detail.pair.first\", known.panel.detail.pair.first as Any?), (\"panel.detail.pair.second\", known.panel.detail.pair.second as Any?), (\"screen\", known.screen as Any?), (\"screen.detail\", known.screen.detail as Any?), (\"screen.detail.pair\", known.screen.detail.pair as Any?), (\"screen.detail.pair.first\", known.screen.detail.pair.first as Any?), (\"screen.detail.pair.second\", known.screen.detail.pair.second as Any?)] as [(String, Any?)]) }()",
				),
			),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func everyDepthOverrideProbes_omitProbe_whenMockTakesOneFieldTheOracleCanPassASentinel() async throws {
		// The root's mock takes `screen` and, in its configuration, `detail`; the mocked screen's takes `detail` alone,
		// which the override oracle's one field already judges.
		let runs = try await Self.valueOracleToolRuns(of: Self.rootOfMockedScreenFixture)

		let probes = try #require(runs.valueOracle).everyDepthOverrideProbes
		#expect(probes.map(\.mockedTypeName) == ["S1_Root"])
		#expect(probes.map(\.paths) == [["screen", "screen.detail"]])
		#expect(probes.map(\.nestedPaths) == [["screen.detail"]])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportNoFailure_whenGeneratedMockReadsEveryFieldAtEveryDepth() async throws {
		let runs = try await Self.valueOracleToolRuns(of: Self.twoParentsOfConfiguredDetailFixture)

		#expect(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1] == nil)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenNestedFieldIsReadFromAnotherParentsConfiguration() async throws {
		// The `first` beneath `panel` reads the field of `screen`'s configuration: its own field's builder is never called,
		// and the other's is called twice. No single override of the root's own fields shows it.
		let runs = try await Self.valueOracleToolRuns(
			of: Self.twoParentsOfConfiguredDetailFixture,
			editingValueOracleFile: "S1_Root+SafeDIMock.swift",
			replacing: "let panel: S1_Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)",
			with: try Self.mutatingInlineBuild(Self.twoParentsPanelBuiltInline, replacing: "let first = if let safeDIBuilder = safeDIOverrides.panel.detail.pair.first {", with: "let first = if let safeDIBuilder = safeDIOverrides.screen.detail.pair.first {"),
		)

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 3 > .1:
			  feature:     .1: nil
			  known right: .1: <10> S1_Part (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > panel > detail > pair > first)
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 8 > .1:
			  feature:     .1: Array<Optional<Any>>
			  known right: .1: <5> S1_Part (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > screen > detail > pair > first)
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every leaf field, each configuration left its builder)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 0 > .1:
			  feature:     .1: nil
			  known right: .1: <10> S1_Part (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > panel > detail > pair > first)
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every leaf field, each configuration left its builder)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 2 > .1:
			  feature:     .1: Array<Optional<Any>>
			  known right: .1: <5> S1_Part (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > screen > detail > pair > first)
			""",
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenNestedFieldIsDropped() async throws {
		let runs = try await Self.valueOracleToolRuns(
			of: Self.twoParentsOfConfiguredDetailFixture,
			editingValueOracleFile: "S1_Root+SafeDIMock.swift",
			replacing: "let panel: S1_Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)",
			with: try Self.mutatingInlineBuild(Self.twoParentsPanelBuiltInline, replacing: "let second = if let safeDIBuilder = safeDIOverrides.panel.detail.pair.second { safeDIBuilder() } else { S1_Part() }", with: "let second = S1_Part()"),
		)

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 4 > .1:
			  feature:     .1: nil
			  known right: .1: <11> S1_Part (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > panel > detail > pair > second)
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every leaf field, each configuration left its builder)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 1 > .1:
			  feature:     .1: nil
			  known right: .1: <11> S1_Part (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > panel > detail > pair > second)
			""",
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenArgumentsOfOneTypeAreSwapped() async throws {
		// Called without overrides, the mock so edited builds what production builds: two parts, each held once.
		let runs = try await Self.valueOracleToolRuns(
			of: Self.twoParentsOfConfiguredDetailFixture,
			editingValueOracleFile: "S1_Root+SafeDIMock.swift",
			replacing: "let panel: S1_Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)",
			with: try Self.mutatingInlineBuild(Self.twoParentsPanelBuiltInline, replacing: "safeDIOverrides.panel.detail.pair.safeDIBuilder { safeDIBuilder(first, second) } else { S1_Pair(first: first, second: second) }", with: "safeDIOverrides.panel.detail.pair.safeDIBuilder { safeDIBuilder(second, first) } else { S1_Pair(first: second, second: first) }"),
		)

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 3 > .1:
			  feature:     .1: <11> S1_Part (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > panel > detail > pair > second)
			  known right: .1: <10> S1_Part (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > panel > detail > pair > first)
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 4 > .1:
			  feature:     .1: <10> S1_Part (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > panel > detail > pair > first)
			  known right: .1: <11> S1_Part (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > panel > detail > pair > second)
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every leaf field, each configuration left its builder)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 0 > .1:
			  feature:     .1: <11> S1_Part (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > panel > detail > pair > second)
			  known right: .1: <10> S1_Part (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > panel > detail > pair > first)
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every leaf field, each configuration left its builder)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 1 > .1:
			  feature:     .1: <10> S1_Part (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > panel > detail > pair > first)
			  known right: .1: <11> S1_Part (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > panel > detail > pair > second)
			""",
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenConfiguredSubtreeIsBuiltASecondTime() async throws {
		// `panel`'s builder is handed a second `detail`, so every builder beneath it is called twice.
		let runs = try await Self.valueOracleToolRuns(
			of: Self.twoParentsOfConfiguredDetailFixture,
			editingValueOracleFile: "S1_Root+SafeDIMock.swift",
			replacing: "return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail) } else { S1_Panel(detail: detail) }",
			with: "return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(__safeDI_detail(safeDIOverrides: safeDIOverrides.detail)) } else { S1_Panel(detail: detail) }",
		)

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 1 > .1:
			  feature:     .1: Array<Optional<Any>>
			  known right: .1: <8> S1_Detail (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > panel > detail)
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 2 > .1:
			  feature:     .1: Array<Optional<Any>>
			  known right: .1: <9> S1_Pair (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > panel > detail > pair)
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 3 > .1:
			  feature:     .1: Array<Optional<Any>>
			  known right: .1: <10> S1_Part (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > panel > detail > pair > first)
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 4 > .1:
			  feature:     .1: Array<Optional<Any>>
			  known right: .1: <11> S1_Part (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > panel > detail > pair > second)
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func everyDepthOverrideProbes_callEachInstantiatorOnceAndPassSentinelToEveryFieldBeneath_whenInstantiatorsBuildConfiguredTypes() async throws {
		let runs = try await Self.valueOracleToolRuns(of: Self.configuredDetailBehindInstantiatorsFixture)

		let paths = ["screenBuilder", "screenBuilder.detail", "screenBuilder.detail.part", "screenBuilder.panelBuilder", "screenBuilder.panelBuilder.detail", "screenBuilder.panelBuilder.detail.part"]
		#expect(try #require(runs.valueOracle).everyDepthOverrideProbes == [
			GraphFuzzerEveryDepthOverrideProbe(
				mockedTypeName: "S1_Root",
				paths: paths,
				instantiatedPaths: paths,
				pair: DifferentialValueProbePair(
					name: "S1_Root.mock(safeDIOverrides: every field at every depth)",
					featureExpression: "{ S1_ZOverrideSentinel.records = []; let value = S1_Root.mock(safeDIOverrides: .init(screenBuilder: .init(detail: .init(part: S1_ZOverrideSentinel.recording(at: \"screenBuilder.detail.part\", S1_Part.init), S1_ZOverrideSentinel.recording(at: \"screenBuilder.detail\", S1_Detail.init)), panelBuilder: .init(detail: .init(part: S1_ZOverrideSentinel.recording(at: \"screenBuilder.panelBuilder.detail.part\", S1_Part.init), S1_ZOverrideSentinel.recording(at: \"screenBuilder.panelBuilder.detail\", S1_Detail.init)), S1_ZOverrideSentinel.recording(at: \"screenBuilder.panelBuilder\", S1_Panel.init)), S1_ZOverrideSentinel.recording(at: \"screenBuilder\", S1_Screen.init)))); let instantiated0 = value.screenBuilder.instantiate(); let instantiated1 = instantiated0.panelBuilder.instantiate(); return (value, [(\"screenBuilder\", S1_ZOverrideSentinel.placement(at: \"screenBuilder\", holding: instantiated0 as Any?, builtOnEveryLap: false) as Any?), (\"screenBuilder.detail\", S1_ZOverrideSentinel.placement(at: \"screenBuilder.detail\", holding: instantiated0.detail as Any?, builtOnEveryLap: false) as Any?), (\"screenBuilder.detail.part\", S1_ZOverrideSentinel.placement(at: \"screenBuilder.detail.part\", holding: instantiated0.detail.part as Any?, builtOnEveryLap: false) as Any?), (\"screenBuilder.panelBuilder\", S1_ZOverrideSentinel.placement(at: \"screenBuilder.panelBuilder\", holding: instantiated1 as Any?, builtOnEveryLap: false) as Any?), (\"screenBuilder.panelBuilder.detail\", S1_ZOverrideSentinel.placement(at: \"screenBuilder.panelBuilder.detail\", holding: instantiated1.detail as Any?, builtOnEveryLap: false) as Any?), (\"screenBuilder.panelBuilder.detail.part\", S1_ZOverrideSentinel.placement(at: \"screenBuilder.panelBuilder.detail.part\", holding: instantiated1.detail.part as Any?, builtOnEveryLap: false) as Any?)] as [(String, Any?)]) }()",
					knownRightExpression: "{ let known = S1_Root(); let instantiated0 = known.screenBuilder.instantiate(); _ = instantiated0; let instantiated1 = instantiated0.panelBuilder.instantiate(); _ = instantiated1; return (known, [(\"screenBuilder\", \"held\" as Any?), (\"screenBuilder.detail\", \"held\" as Any?), (\"screenBuilder.detail.part\", \"held\" as Any?), (\"screenBuilder.panelBuilder\", \"held\" as Any?), (\"screenBuilder.panelBuilder.detail\", \"held\" as Any?), (\"screenBuilder.panelBuilder.detail.part\", \"held\" as Any?)] as [(String, Any?)]) }()",
				),
			),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportNoFailure_whenGeneratedMockReadsEveryFieldBeneathItsInstantiators() async throws {
		let runs = try await Self.valueOracleToolRuns(of: Self.configuredDetailBehindInstantiatorsFixture)

		#expect(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures.isEmpty)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenConfigurationBehindInstantiatorIsReadFromAnotherPlace() async throws {
		// Inside the panel's instantiator, the detail is built with the builder of the screen's own detail.
		let runs = try await Self.valueOracleToolRuns(
			of: Self.configuredDetailBehindInstantiatorsFixture,
			editingValueOracleFile: "S1_Root+SafeDIMock.swift",
			replacing: "__safeDI_screenBuilder(safeDIOverrides: safeDIOverrides.screenBuilder)",
			with: try Self.mutatingInlineBuild(Self.screenBuiltInlineAboveInstantiatedPanel, replacing: "safeDIOverrides.screenBuilder.panelBuilder.detail.safeDIBuilder { safeDIBuilder(part) }", with: "safeDIOverrides.screenBuilder.detail.safeDIBuilder { safeDIBuilder(part) }"),
		)

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 1 > .1:
			  feature:     .1: String "built 2 times"
			  known right: .1: String "held"
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 4 > .1:
			  feature:     .1: String "never built"
			  known right: .1: String "held"
			""",
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenFieldBeneathInstantiatorIsDropped() async throws {
		// Called without overrides, or with one field of the root's, the mock so edited builds what production builds.
		let runs = try await Self.valueOracleToolRuns(
			of: Self.configuredDetailBehindInstantiatorsFixture,
			editingValueOracleFile: "S1_Root+SafeDIMock.swift",
			replacing: "__safeDI_screenBuilder(safeDIOverrides: safeDIOverrides.screenBuilder)",
			with: try Self.mutatingInlineBuild(Self.screenBuiltInlineAboveInstantiatedPanel, replacing: "let part = if let safeDIBuilder = safeDIOverrides.screenBuilder.panelBuilder.detail.part { safeDIBuilder() } else { S1_Part() }", with: "let part = S1_Part()"),
		)

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 5 > .1:
			  feature:     .1: String "never built"
			  known right: .1: String "held"
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every leaf field, each configuration left its builder)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 1 > .1:
			  feature:     .1: String "never built"
			  known right: .1: String "held"
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func leafOverrideProbes_passSentinelToEveryLeafFieldAndNoConfigurationsBuilder_whenTwoParentsBuildOneConfiguredType() async throws {
		let runs = try await Self.valueOracleToolRuns(of: Self.twoParentsOfConfiguredDetailFixture)

		#expect(try #require(runs.valueOracle).leafOverrideProbes == [
			GraphFuzzerEveryDepthOverrideProbe(
				mockedTypeName: "S1_Root",
				paths: ["panel.detail.pair.first", "panel.detail.pair.second", "screen.detail.pair.first", "screen.detail.pair.second"],
				pair: DifferentialValueProbePair(
					name: "S1_Root.mock(safeDIOverrides: every leaf field, each configuration left its builder)",
					featureExpression: "{ S1_ZOverrideSentinel.records = []; let value = S1_Root.mock(safeDIOverrides: .init(screen: .init(detail: .init(pair: .init(first: S1_ZOverrideSentinel.recording(at: \"screen.detail.pair.first\", S1_Part.init), second: S1_ZOverrideSentinel.recording(at: \"screen.detail.pair.second\", S1_Part.init)))), panel: .init(detail: .init(pair: .init(first: S1_ZOverrideSentinel.recording(at: \"panel.detail.pair.first\", S1_Part.init), second: S1_ZOverrideSentinel.recording(at: \"panel.detail.pair.second\", S1_Part.init)))))); return (value, [(\"panel.detail.pair.first\", S1_ZOverrideSentinel.built(at: \"panel.detail.pair.first\")), (\"panel.detail.pair.second\", S1_ZOverrideSentinel.built(at: \"panel.detail.pair.second\")), (\"screen.detail.pair.first\", S1_ZOverrideSentinel.built(at: \"screen.detail.pair.first\")), (\"screen.detail.pair.second\", S1_ZOverrideSentinel.built(at: \"screen.detail.pair.second\"))] as [(String, Any?)]) }()",
					knownRightExpression: "{ let known = S1_Root(); return (known, [(\"panel.detail.pair.first\", known.panel.detail.pair.first as Any?), (\"panel.detail.pair.second\", known.panel.detail.pair.second as Any?), (\"screen.detail.pair.first\", known.screen.detail.pair.first as Any?), (\"screen.detail.pair.second\", known.screen.detail.pair.second as Any?)] as [(String, Any?)]) }()",
				),
			),
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func everyDepthOverrideProbes_readInstanceMockHoldsAtPathOfTypeBuiltOnEachLap_whenLazyCycleBuildsConfiguredTypes() async throws {
		let runs = try await Self.valueOracleToolRuns(of: Self.configuredTypesOnLazyCycleFixture)

		#expect(try #require(runs.valueOracle).everyDepthOverrideProbes == [
			GraphFuzzerEveryDepthOverrideProbe(
				mockedTypeName: "S1_Root",
				paths: ["first", "first.model", "first.model.secondBuilder", "first.model.secondBuilder.screen", "first.model.secondBuilder.screen.panel", "first.screen", "first.screen.panel"],
				instantiatedPaths: ["first.model.secondBuilder", "first.model.secondBuilder.screen", "first.model.secondBuilder.screen.panel"],
				everyLapPaths: ["first.model", "first.model.secondBuilder", "first.model.secondBuilder.screen", "first.model.secondBuilder.screen.panel"],
				pair: DifferentialValueProbePair(
					name: "S1_Root.mock(safeDIOverrides: every field at every depth)",
					featureExpression: "{ S1_ZOverrideSentinel.records = []; let value = S1_Root.mock(safeDIOverrides: .init(first: .init(model: .init(secondBuilder: .init(screen: .init(panel: S1_ZOverrideSentinel.recording(at: \"first.model.secondBuilder.screen.panel\", S1_Panel.init), S1_ZOverrideSentinel.recording(at: \"first.model.secondBuilder.screen\", S1_Screen.init)), S1_ZOverrideSentinel.recording(at: \"first.model.secondBuilder\", S1_Second.init)), S1_ZOverrideSentinel.recording(at: \"first.model\", S1_Model.init)), screen: .init(panel: S1_ZOverrideSentinel.recording(at: \"first.screen.panel\", S1_Panel.init), S1_ZOverrideSentinel.recording(at: \"first.screen\", S1_Screen.init)), S1_ZOverrideSentinel.recording(at: \"first\", S1_First.init)))); let instantiated0 = value.first.model.secondBuilder.instantiate(); return (value, [(\"first\", S1_ZOverrideSentinel.built(at: \"first\")), (\"first.model\", S1_ZOverrideSentinel.built(at: \"first.model\", holding: value.first.model as Any?)), (\"first.model.secondBuilder\", S1_ZOverrideSentinel.placement(at: \"first.model.secondBuilder\", holding: instantiated0 as Any?, builtOnEveryLap: true) as Any?), (\"first.model.secondBuilder.screen\", S1_ZOverrideSentinel.placement(at: \"first.model.secondBuilder.screen\", holding: instantiated0.screen as Any?, builtOnEveryLap: true) as Any?), (\"first.model.secondBuilder.screen.panel\", S1_ZOverrideSentinel.placement(at: \"first.model.secondBuilder.screen.panel\", holding: instantiated0.screen.panel as Any?, builtOnEveryLap: true) as Any?), (\"first.screen\", S1_ZOverrideSentinel.built(at: \"first.screen\")), (\"first.screen.panel\", S1_ZOverrideSentinel.built(at: \"first.screen.panel\"))] as [(String, Any?)]) }()",
					knownRightExpression: "{ let known = S1_Root(); let instantiated0 = known.first.model.secondBuilder.instantiate(); _ = instantiated0; return (known, [(\"first\", known.first as Any?), (\"first.model\", known.first.model as Any?), (\"first.model.secondBuilder\", \"held\" as Any?), (\"first.model.secondBuilder.screen\", \"held\" as Any?), (\"first.model.secondBuilder.screen.panel\", \"held\" as Any?), (\"first.screen\", known.first.screen as Any?), (\"first.screen.panel\", known.first.screen.panel as Any?)] as [(String, Any?)]) }()",
				),
			),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportNoFailure_whenLazyCycleBuildsConfiguredTypeOnEachLap() async throws {
		let runs = try await Self.valueOracleToolRuns(of: Self.configuredTypesOnLazyCycleFixture)

		#expect(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures.isEmpty)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenTypeLazyCycleBuildsOnEachLapIgnoresItsOverride() async throws {
		// The model, which the cycle builds once per lap, is built with its initializer whatever its configuration's builder is.
		let runs = try await Self.valueOracleToolRuns(
			of: Self.configuredTypesOnLazyCycleFixture,
			editingValueOracleFile: "S1_Root+SafeDIMock.swift",
			replacing: "if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(secondBuilder) } else { S1_Model(secondBuilder: secondBuilder) }",
			with: "S1_Model(secondBuilder: secondBuilder)",
		)

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 1 > .1:
			  feature:     .1: nil
			  known right: .1: <3> S1_Model (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > first > model)
			""",
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenFieldBeneathLazyCyclesInstantiatorIsReadFromAnotherPlace() async throws {
		// Inside the cycle's instantiator, the screen's panel is built with the builder of the first screen's panel.
		let runs = try await Self.valueOracleToolRuns(
			of: Self.configuredTypesOnLazyCycleFixture,
			editingValueOracleFile: "S1_Root+SafeDIMock.swift",
			replacing: "let screen: S1_Screen = __safeDI_screen(model: { model }, safeDIOverrides: __safeDI_entered.configuration.screen)",
			with: """
			let panel = if let safeDIBuilder = safeDIOverrides.first.screen.panel { safeDIBuilder() } else { S1_Panel() }
			let screen = if let safeDIBuilder = __safeDI_entered.configuration.screen.safeDIBuilder { safeDIBuilder(panel, model.instance) } else { S1_Screen(panel: panel, model: model.instance) }
			""",
		)

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 4 > .1:
			  feature:     .1: String "never built"
			  known right: .1: String "held"
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 6 > .1:
			  feature:     .1: Array<Optional<Any>>
			  known right: .1: <30> S1_Panel (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > first > screen > panel)
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every leaf field, each configuration left its builder)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 0 > .1:
			  feature:     .1: String "never built"
			  known right: .1: String "held"
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every leaf field, each configuration left its builder)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 1 > .1:
			  feature:     .1: Array<Optional<Any>>
			  known right: .1: <30> S1_Panel (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > first > screen > panel)
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func everyDepthOverrideProbes_enterInstantiatorDeclarationAtTwoPaths_whenThreePathsReachIt() async throws {
		// `right.shared.rowBuilder` is the declaration `left.shared.rowBuilder` and `middle.shared.rowBuilder` are, and
		// the third path to it, so nothing at or beneath it is set.
		let runs = try await Self.valueOracleToolRuns(of: Self.instantiatorOnThreePathsFixture)

		#expect(try #require(runs.valueOracle).everyDepthOverrideProbes == [
			GraphFuzzerEveryDepthOverrideProbe(
				mockedTypeName: "S1_Root",
				paths: ["left", "left.shared", "left.shared.rowBuilder", "left.shared.rowBuilder.part", "middle", "middle.shared", "middle.shared.rowBuilder", "middle.shared.rowBuilder.part", "right", "right.shared"],
				instantiatedPaths: ["left.shared.rowBuilder", "left.shared.rowBuilder.part", "middle.shared.rowBuilder", "middle.shared.rowBuilder.part"],
				pair: DifferentialValueProbePair(
					name: "S1_Root.mock(safeDIOverrides: every field at every depth)",
					featureExpression: "{ S1_ZOverrideSentinel.records = []; let value = S1_Root.mock(safeDIOverrides: .init(left: .init(shared: .init(rowBuilder: .init(part: S1_ZOverrideSentinel.recording(at: \"left.shared.rowBuilder.part\", S1_Part.init), S1_ZOverrideSentinel.recording(at: \"left.shared.rowBuilder\", S1_Row.init)), S1_ZOverrideSentinel.recording(at: \"left.shared\", S1_Shared.init)), S1_ZOverrideSentinel.recording(at: \"left\", S1_Left.init)), middle: .init(shared: .init(rowBuilder: .init(part: S1_ZOverrideSentinel.recording(at: \"middle.shared.rowBuilder.part\", S1_Part.init), S1_ZOverrideSentinel.recording(at: \"middle.shared.rowBuilder\", S1_Row.init)), S1_ZOverrideSentinel.recording(at: \"middle.shared\", S1_Shared.init)), S1_ZOverrideSentinel.recording(at: \"middle\", S1_Middle.init)), right: .init(shared: .init(S1_ZOverrideSentinel.recording(at: \"right.shared\", S1_Shared.init)), S1_ZOverrideSentinel.recording(at: \"right\", S1_Right.init)))); let instantiated0 = value.left.shared.rowBuilder.instantiate(); let instantiated1 = value.middle.shared.rowBuilder.instantiate(); return (value, [(\"left\", S1_ZOverrideSentinel.built(at: \"left\")), (\"left.shared\", S1_ZOverrideSentinel.built(at: \"left.shared\")), (\"left.shared.rowBuilder\", S1_ZOverrideSentinel.placement(at: \"left.shared.rowBuilder\", holding: instantiated0 as Any?, builtOnEveryLap: false) as Any?), (\"left.shared.rowBuilder.part\", S1_ZOverrideSentinel.placement(at: \"left.shared.rowBuilder.part\", holding: instantiated0.part as Any?, builtOnEveryLap: false) as Any?), (\"middle\", S1_ZOverrideSentinel.built(at: \"middle\")), (\"middle.shared\", S1_ZOverrideSentinel.built(at: \"middle.shared\")), (\"middle.shared.rowBuilder\", S1_ZOverrideSentinel.placement(at: \"middle.shared.rowBuilder\", holding: instantiated1 as Any?, builtOnEveryLap: false) as Any?), (\"middle.shared.rowBuilder.part\", S1_ZOverrideSentinel.placement(at: \"middle.shared.rowBuilder.part\", holding: instantiated1.part as Any?, builtOnEveryLap: false) as Any?), (\"right\", S1_ZOverrideSentinel.built(at: \"right\")), (\"right.shared\", S1_ZOverrideSentinel.built(at: \"right.shared\"))] as [(String, Any?)]) }()",
					knownRightExpression: "{ let known = S1_Root(); let instantiated0 = known.left.shared.rowBuilder.instantiate(); _ = instantiated0; let instantiated1 = known.middle.shared.rowBuilder.instantiate(); _ = instantiated1; return (known, [(\"left\", known.left as Any?), (\"left.shared\", known.left.shared as Any?), (\"left.shared.rowBuilder\", \"held\" as Any?), (\"left.shared.rowBuilder.part\", \"held\" as Any?), (\"middle\", known.middle as Any?), (\"middle.shared\", known.middle.shared as Any?), (\"middle.shared.rowBuilder\", \"held\" as Any?), (\"middle.shared.rowBuilder.part\", \"held\" as Any?), (\"right\", known.right as Any?), (\"right.shared\", known.right.shared as Any?)] as [(String, Any?)]) }()",
				),
			),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportNoFailure_whenThreePathsReachOneInstantiatorDeclaration() async throws {
		let runs = try await Self.valueOracleToolRuns(of: Self.instantiatorOnThreePathsFixture)

		#expect(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures.isEmpty)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenInstantiatorAtSecondPathReadsFirstPathsConfiguration() async throws {
		// The middle holder's instantiator builds its row's part with the builder of the left holder's.
		let runs = try await Self.valueOracleToolRuns(
			of: Self.instantiatorOnThreePathsFixture,
			editingValueOracleFile: "S1_Root+SafeDIMock.swift",
			replacing: "let middle: S1_Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)",
			with: try Self.mutatingInlineBuild(Self.middleBuiltInlineBesideTwoPaths, replacing: "safeDIOverrides.middle.shared.rowBuilder.part { safeDIBuilder() }", with: "safeDIOverrides.left.shared.rowBuilder.part { safeDIBuilder() }"),
		)

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 3 > .1:
			  feature:     .1: String "built 2 times"
			  known right: .1: String "held"
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 7 > .1:
			  feature:     .1: String "never built"
			  known right: .1: String "held"
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every leaf field, each configuration left its builder)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 0 > .1:
			  feature:     .1: String "built 2 times"
			  known right: .1: String "held"
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every leaf field, each configuration left its builder)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 1 > .1:
			  feature:     .1: String "never built"
			  known right: .1: String "held"
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func everyDepthOverrideProbes_callNoInstantiator_whenMockedTypeIsAnActor() async throws {
		// Reading `value.rowBuilder` from outside the actor does not compile, so the field is left unset.
		let runs = try await Self.valueOracleToolRuns(of: Self.actorScreenWithInstantiatorFixture)

		#expect(try #require(runs.valueOracle).everyDepthOverrideProbes == [
			GraphFuzzerEveryDepthOverrideProbe(
				mockedTypeName: "S1_Screen",
				paths: ["shelf", "store"],
				instantiatedPaths: [],
				pair: DifferentialValueProbePair(
					name: "S1_Screen.mock(safeDIOverrides: every field at every depth)",
					featureExpression: "{ S1_ZOverrideSentinel.records = []; let value = S1_Screen.mock(safeDIOverrides: .init(store: S1_ZOverrideSentinel.recording(at: \"store\", S1_Store.init), shelf: S1_ZOverrideSentinel.recording(at: \"shelf\", S1_Shelf.init))); return (value, [(\"shelf\", S1_ZOverrideSentinel.built(at: \"shelf\")), (\"store\", S1_ZOverrideSentinel.built(at: \"store\"))] as [(String, Any?)]) }()",
					knownRightExpression: "{ let known = S1_ZMirror0(); return (known.differentialMirrorValue, [(\"shelf\", known.shelf as Any?), (\"store\", known.store as Any?)] as [(String, Any?)]) }()",
				),
			),
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportNoFailure_whenMockedActorBuildsInstantiator() async throws {
		let runs = try await Self.valueOracleToolRuns(of: Self.actorScreenWithInstantiatorFixture)

		#expect(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures.isEmpty)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenConstructionWithoutItsBuilderDropsAnOverriddenChild() async throws {
		// The pair's own construction, which runs only where its configuration has no builder, builds a second part in
		// place of the overridden one. The every-depth pair sets every builder, so it never runs that construction, and
		// called without overrides the mock so edited builds what production builds.
		let runs = try await Self.valueOracleToolRuns(
			of: Self.twoParentsOfConfiguredDetailFixture,
			editingValueOracleFile: "S1_Root+SafeDIMock.swift",
			replacing: "let panel: S1_Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)",
			with: try Self.mutatingInlineBuild(Self.twoParentsPanelBuiltInline, replacing: "safeDIOverrides.panel.detail.pair.safeDIBuilder { safeDIBuilder(first, second) } else { S1_Pair(first: first, second: second) }", with: "safeDIOverrides.panel.detail.pair.safeDIBuilder { safeDIBuilder(first, second) } else { S1_Pair(first: first, second: S1_Part()) }"),
		)

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Root.mock(safeDIOverrides: every leaf field, each configuration left its builder)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 1 > .1:
			  feature:     .1: <12> S1_Part
			  known right: .1: <11> S1_Part (seen, first at (S1_Root, Array<(String, Optional<Any>)>) > .0 > panel > detail > pair > second)
			""",
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportNoFailure_whenGeneratedMockReadsEveryFieldBeneathInstantiatorThatForwardsValue() async throws {
		let runs = try await Self.valueOracleToolRuns(of: Self.configuredDetailBehindForwardingInstantiatorFixture)

		let probes = try #require(runs.valueOracle).everyDepthOverrideProbes
		#expect(probes.map(\.instantiatedPaths) == [["screenBuilder", "screenBuilder.detail", "screenBuilder.detail.part"]])
		#expect(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures.isEmpty)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenFieldBeneathInstantiatorThatForwardsValueIsDropped() async throws {
		// Both expressions call the instantiator with a sample of the value the screen forwards.
		let runs = try await Self.valueOracleToolRuns(
			of: Self.configuredDetailBehindForwardingInstantiatorFixture,
			editingValueOracleFile: "S1_Root+SafeDIMock.swift",
			replacing: "let part = if let safeDIBuilder = safeDIOverrides.part { safeDIBuilder() } else { S1_Part() }",
			with: "let part = S1_Part()",
		)

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Root.mock(safeDIOverrides: every field at every depth)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 2 > .1:
			  feature:     .1: String "never built"
			  known right: .1: String "held"
			""",
			"""
			probe `S1_Root.mock(safeDIOverrides: every leaf field, each configuration left its builder)` at (S1_Root, Array<(String, Optional<Any>)>) > .1 > 0 > .1:
			  feature:     .1: String "never built"
			  known right: .1: String "held"
			""",
		])
	}

	// MARK: Values

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenGeneratedMockIgnoresOverride() async throws {
		let runs = try await Self.valueOracleRuns(
			of: Self.overriddenStoreFixture,
			editingMockOf: "S1_Screen",
			replacing: "if let safeDIBuilder = safeDIOverrides.store { safeDIBuilder() } else { S1_Store() }",
			with: "S1_Store()",
		)

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Screen.mock(safeDIOverrides: .init(store: sentinel))` at (S1_Screen, Optional<Any>) > .1:
			  feature:     .1: nil
			  known right: .1: <3> S1_Store (seen, first at (S1_Screen, Optional<Any>) > .0 > detailBuilder > instantiate() > store)
			""",
			"""
			probe `S1_Screen.mock(safeDIOverrides: every field at every depth)` at (S1_Screen, Array<(String, Optional<Any>)>) > .1 > 1 > .1:
			  feature:     .1: nil
			  known right: .1: <3> S1_Store (seen, first at (S1_Screen, Array<(String, Optional<Any>)>) > .0 > detailBuilder > instantiate() > store)
			""",
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenOverrideReachesOneOfTwoReceivers() async throws {
		// The mock called without the override still builds what production builds, so only the override's pair differs.
		let runs = try await Self.valueOracleRuns(
			of: Self.overriddenStoreFixture,
			editingMockOf: "S1_Screen",
			replacing: "S1_Detail(store: store)",
			with: "S1_Detail(store: safeDIOverrides.store == nil ? store : S1_Store())",
		)

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Screen.mock(safeDIOverrides: .init(store: sentinel))` at (S1_Screen, Optional<Any>) > .0 > detailBuilder > instantiate() again > store:
			  feature:     store: <5> S1_Store
			  known right: store: <3> S1_Store (seen, first at (S1_Screen, Optional<Any>) > .0 > detailBuilder > instantiate() > store)
			""",
			"""
			probe `S1_Screen.mock(safeDIOverrides: .init(store: sentinel))` at (S1_Screen, Optional<Any>) > .0 > store:
			  feature:     store: <6> S1_Store
			  known right: store: <3> S1_Store (seen, first at (S1_Screen, Optional<Any>) > .0 > detailBuilder > instantiate() > store)
			""",
			"""
			probe `S1_Screen.mock(safeDIOverrides: .init(store: sentinel))` at (S1_Screen, Optional<Any>) > .1:
			  feature:     .1: <6> S1_Store (seen, first at (S1_Screen, Optional<Any>) > .0 > store)
			  known right: .1: <3> S1_Store (seen, first at (S1_Screen, Optional<Any>) > .0 > detailBuilder > instantiate() > store)
			""",
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenGeneratedMockBuildsSecondInstanceOfPromotedDependency() async throws {
		let runs = try await Self.valueOracleRuns(of: Self.sharedStoreFixture, editingMockOf: "S1_Screen", replacing: "S1_Row(store: store)", with: "S1_Row(store: S1_Store())")

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Screen.mock()` at <1> S1_Screen > detail > store:
			  feature:     store: <5> S1_Store
			  known right: store: <4> S1_Store (seen, first at <1> S1_Screen > detail > row > store)
			""",
			// The override oracle's pair, which passes the mock the dependency's sentinel, shows the second instance too.
			"""
			probe `S1_Screen.mock(safeDIOverrides: .init(store: sentinel))` at (S1_Screen, Optional<Any>) > .0 > detail > store:
			  feature:     store: <5> S1_Store
			  known right: store: <4> S1_Store (seen, first at (S1_Screen, Optional<Any>) > .0 > detail > row > store)
			""",
			"""
			probe `S1_Screen.mock(safeDIOverrides: .init(store: sentinel))` at (S1_Screen, Optional<Any>) > .1:
			  feature:     .1: <5> S1_Store (seen, first at (S1_Screen, Optional<Any>) > .0 > detail > store)
			  known right: .1: <4> S1_Store (seen, first at (S1_Screen, Optional<Any>) > .0 > detail > row > store)
			""",
		])
	}

	@Test
	func mirror_handsActorsInitializerEachArgumentThroughLocal_whenMockedTypeIsActor() throws {
		#expect(try Self.mirrorSource(of: "S1_Screen", in: Self.actorScreenFixture) == """
		@Instantiable(isRoot: true)
		public final class S1_ZMirror0: Instantiable {
			public init(worker: S1_Worker, row: S1_Row) {
				self.worker = worker
				self.row = row
				// Swift 6 does not let the mirror send the actor values in its initializer’s region, so each argument is a local.
				do {
					nonisolated(unsafe) let mirrorArgument0: S1_Worker = worker
					nonisolated(unsafe) let mirrorArgument1: S1_Row = row
					differentialMirrorValue = S1_Screen(worker: mirrorArgument0, row: mirrorArgument1)
				}
			}

			@Instantiated let worker: S1_Worker
			@Instantiated let row: S1_Row
			let differentialMirrorValue: S1_Screen
		}

		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenGeneratedMockOfActorBuildsSecondInstanceOfItsArgumentsDependency() async throws {
		let runs = try await Self.valueOracleRuns(of: Self.actorScreenFixture, editingMockOf: "S1_Screen", replacing: "S1_Row(worker: worker)", with: "S1_Row(worker: S1_Worker())")

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Screen.mock()` at <1> S1_Screen > row > worker:
			  feature:     worker: <4> S1_Worker
			  known right: worker: <2> S1_Worker (seen, first at <1> S1_Screen > worker)
			""",
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenGeneratedMockPassesNilWhereItsMirrorPassesValue() async throws {
		let fixture = Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let detail: S1_Detail", "@Received(onlyIfAvailable: true) let store: S1_Store?"]),
			Self.type("S1_Detail", properties: ["@Received let store: S1_Store"]),
			Self.type("S1_Store", properties: []),
		])
		let runs = try await Self.valueOracleRuns(of: fixture, editingMockOf: "S1_Screen", replacing: "S1_Screen(detail: detail, store: store)", with: "S1_Screen(detail: detail, store: nil)")

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Screen.mock()` at <1> S1_Screen > store:
			  feature:     store: nil
			  known right: store: <3> S1_Store (seen, first at <1> S1_Screen > detail > store)
			""",
			// The override oracle's pair, which passes the mock the dependency's sentinel, shows the `nil` too.
			"""
			probe `S1_Screen.mock(safeDIOverrides: .init(store: sentinel))` at (S1_Screen, Optional<Any>) > .0 > store:
			  feature:     store: nil
			  known right: store: <3> S1_Store (seen, first at (S1_Screen, Optional<Any>) > .0 > detail > store)
			""",
			// So does the every-depth override oracle's pair, which passes `detail` and `store` a sentinel each.
			"""
			probe `S1_Screen.mock(safeDIOverrides: every field at every depth)` at (S1_Screen, Array<(String, Optional<Any>)>) > .0 > store:
			  feature:     store: nil
			  known right: store: <3> S1_Store (seen, first at (S1_Screen, Array<(String, Optional<Any>)>) > .0 > detail > store)
			""",
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportNoFailure_whenMockHandsAnOptionalOverrideToEveryReceiver() async throws {
		let runs = try await Self.valueOracleToolRuns(of: Self.onlyIfAvailableSessionFixture)

		#expect(runs.valueOracle?.plan.mirrorsHandingOptionalValues.map(\.mockedTypeName) == ["S1_Screen"])
		#expect(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures.isEmpty)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenGeneratedMockLosesAnOptionalOverride() async throws {
		let runs = try await Self.valueOracleRuns(of: Self.onlyIfAvailableSessionFixture, editingMockOf: "S1_Screen", replacing: "S1_Detail(session: session)", with: "S1_Detail(session: nil)")

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		// The pair that hands the mock no value sees nothing: both sides hold `nil`.
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Screen.mock(safeDIOverrides: every value received only if available)` at <1> S1_Screen > detail > session:
			  feature:     session: nil
			  known right: session: <3> S1_Session (sample)
			""",
			"""
			probe `S1_Screen.mock(safeDIOverrides: every value received only if available)` at <1> S1_Screen > session:
			  feature:     session: <3> S1_Session (sample)
			  known right: session: <3> S1_Session (seen, first at <1> S1_Screen > detail > session)
			""",
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportNoFailure_whenRootAndMockTakingForwardedValueBuildWhatProductionBuilds() async throws {
		// The root's instantiator of the forwarding screen is called with a sample, and the screen's mock, which takes the
		// forwarded value, is compared with its forwarding mirror.
		let fixture = Self.fixture([
			Self.type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let screenBuilder: Instantiator<S1_Screen>"]),
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Forwarded let session: S1_Session", "@Instantiated let detail: S1_Detail"]),
			Self.type("S1_Detail", properties: ["@Received let session: S1_Session"]),
			Self.type("S1_Session", properties: []),
		])
		let runs = try await Self.valueOracleToolRuns(of: fixture)

		#expect(runs.valueOracle?.plan.mirrors.map(\.mockedTypeName) == ["S1_Screen"])
		#expect(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures.isEmpty)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenGeneratedMockHandsChildAnotherInstanceThanTheForwardedValue() async throws {
		let fixture = Self.fixture([
			Self.type("S1_Screen", arguments: "generateMock: true", properties: ["@Forwarded let session: S1_Session", "@Instantiated let detail: S1_Detail"]),
			Self.type("S1_Detail", properties: ["@Received let session: S1_Session"]),
			Self.type("S1_Session", properties: []),
		])
		let runs = try await Self.valueOracleRuns(of: fixture, editingMockOf: "S1_Screen", replacing: "S1_Detail(session: session)", with: "S1_Detail(session: S1_Session())")

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Screen.mock()` at <1> S1_Screen > detail > session:
			  feature:     session: <4> S1_Session
			  known right: session: <2> S1_Session (seen, first at <1> S1_Screen > session)
			""",
		])
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "The value oracle compiles generated code only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueComparisons_reportOtherValues_whenRootsMockHandsChildBeneathForwardingInstantiatorAnotherInstanceThanTheForwardedValue() async throws {
		let runs = try await Self.valueOracleToolRuns(of: Self.rootOfForwardingScreenFixture, editingValueOracleFile: "S1_Root+SafeDIMock.swift", replacing: "S1_Detail(session: session)", with: "S1_Detail(session: S1_Session())")

		let failure = try #require(try await GraphFuzzerOracle.valueComparisons(of: [runs]).failures[1]?.first)

		#expect(failure.kind == .mockBuildsOtherValuesThanProduction)
		#expect(failure.valueDifferences == [
			"""
			probe `S1_Root.mock()` at <1> S1_Root > screenBuilder > instantiate(sample) > detail > session:
			  feature:     session: <5> S1_Session
			  known right: session: <3> S1_Session (seen, first at <1> S1_Root > screenBuilder > instantiate(sample) > session)
			""",
			"""
			probe `S1_Root.mock()` at <1> S1_Root > screenBuilder > instantiate(sample) again > detail > session:
			  feature:     session: <9> S1_Session
			  known right: session: <6> S1_Session (seen, first at <1> S1_Root > screenBuilder > instantiate(sample) again > session)
			""",
		])
	}

	// MARK: Private

	/// A root holding an instantiator of a type that forwards a session, which the type's child receives.
	private static let rootOfForwardingScreenFixture = fixture([
		type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let screenBuilder: Instantiator<S1_Screen>"]),
		type("S1_Screen", properties: ["@Forwarded let session: S1_Session", "@Instantiated let detail: S1_Detail"]),
		type("S1_Detail", properties: ["@Received let session: S1_Session"]),
		type("S1_Session", properties: []),
	])

	/// A mocked type whose child and grandchild both receive a dependency the mock builds beside it.
	private static let sharedStoreFixture = fixture([
		type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let detail: S1_Detail"]),
		type("S1_Detail", properties: ["@Instantiated let row: S1_Row", "@Received let store: S1_Store"]),
		type("S1_Row", properties: ["@Received let store: S1_Store"]),
		type("S1_Store", properties: []),
	])

	/// A root that builds a mocked type with a child, so that the root's mock needs the mocked type's configuration.
	/// A root that builds a mocked type in a `Sendable` builder, whose tree configures a child that has a child of its own.
	private static let sendableRootOfMockedScreenFixture = fixture([
		type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let screenBuilder: SendableInstantiator<S1_Screen>"]),
		type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let detail: S1_Detail"]),
		type("S1_Detail", properties: ["@Instantiated let leaf: S1_Leaf"]),
		type("S1_Leaf", properties: []),
	])

	/// A root that builds a mocked type in a `Sendable` builder, whose extension-based child takes a `@Sendable`
	/// autoclosure with a default beside a plain default.
	private static let sendableRootOfMockedScreenWithAutoclosureDefaultFixture = fixture([
		type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let screenBuilder: SendableInstantiator<S1_Screen>"]),
		type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let ext: S1_Ext"]),
		"""
		@Instantiable
		extension S1_Ext: Instantiable {
			public static func instantiate(retryCount: Int = 3, pollInterval: @autoclosure @escaping @Sendable () -> Int = 3) -> S1_Ext {
				S1_Ext()
			}
		}

		public final class S1_Ext: Sendable {
			public init() {}
		}
		""",
	])

	/// A root that builds a detail in a `Sendable` builder and a mocked screen that builds the detail through an
	/// instantiator; the detail's extension-based child takes a plain default and a `@Sendable` autoclosure with a default.
	private static let sendableRootOfDetailBehindMockedScreensInstantiatorFixture = fixture([
		type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let detailBuilder: SendableInstantiator<S1_Detail>", "@Instantiated let screen: S1_Screen"]),
		type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let detailBuilder: Instantiator<S1_Detail>"]),
		type("S1_Detail", properties: ["@Instantiated let ext: S1_Ext"]),
		"""
		@Instantiable
		extension S1_Ext: Instantiable {
			public static func instantiate(title: String = "default", pollInterval: @autoclosure @escaping @Sendable () -> Int = 3) -> S1_Ext {
				S1_Ext()
			}
		}

		public final class S1_Ext: Sendable {
			public init() {}
		}
		""",
	])

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func valueOracleFixtureFailure_reportsNoChangedDrawnMock_whenScreenGainsConfigurationAndItsFunctionsShareOneLabel() async throws {
		// The screen's builder and the feature's have one label, so the feature's shared function stays behind the screen's
		// mock. The value-oracle run mocks `S1_Root` too, which adds the screen's configuration between the two.
		let (runs, drawnMockFiles, valueOracleFiles) = try await Self.valueOracleToolRunsSharingFunctions(of: Self.rootOfMockedScreenAndPanelOfOneMockedFeatureFixture)

		let fileName = "S1_Screen+SafeDIMock.swift"
		let configuration = "struct SafeDIMockConfiguration {"
		let homeCall = "S1_Feature.__safeDI_mockBuilder("
		let drawnFile = try #require(drawnMockFiles[fileName])
		let valueOracleFile = try #require(valueOracleFiles[fileName])
		#expect([drawnFile.contains(homeCall), valueOracleFile.contains(homeCall)] == [true, true])
		#expect([drawnFile.contains(configuration), valueOracleFile.contains(configuration)] == [false, true])
		#expect(try #require(runs.valueOracle).drawnMockFileNamesChanged == [])
		#expect(runs.valueOracleFixtureFailure == nil)
	}

	/// A root of a mocked screen and a mocked panel, whose mocks share the function that builds a mocked feature: the screen
	/// through a builder of the label under which the feature builds its leaf, the panel beneath its wing.
	private static let rootOfMockedScreenAndPanelOfOneMockedFeatureFixture = fixture([
		type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let screen: S1_Screen", "@Instantiated let panel: S1_Panel"]),
		type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let childBuilder: Instantiator<S1_Feature>"]),
		type("S1_Panel", arguments: "generateMock: true", properties: ["@Instantiated let wing: S1_Wing"]),
		type("S1_Wing", properties: ["@Instantiated let feature: S1_Feature"]),
		type("S1_Feature", arguments: "generateMock: true", properties: ["@Instantiated let childBuilder: Instantiator<S1_Leaf>"]),
		type("S1_Leaf", properties: []),
	])

	/// A root whose two children each build a mocked screen, which builds its leaf through an instantiator: the
	/// value-oracle run mocks the root too, whose world calls the screen's home.
	private static let rootOfTwoParentsOfMockedScreenWithLeafBuilderFixture = fixture([
		type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let first: S1_First", "@Instantiated let second: S1_Second"]),
		type("S1_First", properties: ["@Instantiated let screen: S1_Screen"]),
		type("S1_Second", properties: ["@Instantiated let screen: S1_Screen"]),
		type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let leafBuilder: Instantiator<S1_Leaf>"]),
		type("S1_Leaf", properties: []),
	])

	/// A root whose two children each build a mocked screen, which builds a mocked feature and a mark: the value-oracle
	/// run mocks the root too, whose world calls the screen's and the feature's homes.
	private static let rootOfTwoParentsOfMockedScreenFixture = fixture([
		type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let first: S1_First", "@Instantiated let second: S1_Second"]),
		type("S1_First", properties: ["@Instantiated let screen: S1_Screen"]),
		type("S1_Second", properties: ["@Instantiated let screen: S1_Screen"]),
		type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let feature: S1_Feature", "@Instantiated let mark: S1_Mark"]),
		type("S1_Feature", arguments: "generateMock: true", properties: ["@Instantiated let mark: S1_Mark"]),
		type("S1_Mark", properties: []),
	])

	/// A root that builds a token and a mocked screen, whose panel receives the token and builds a leaf: the value-oracle
	/// run mocks the root too, whose world shares the screen's, so the panel gets a home.
	private static let rootOfMockedScreenWithReceivingPanelFixture = fixture([
		type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let token: S1_Token", "@Instantiated let screen: S1_Screen"]),
		type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let panel: S1_Panel"]),
		type("S1_Panel", properties: ["@Received let token: S1_Token", "@Instantiated let leaf: S1_Leaf"]),
		type("S1_Leaf", properties: []),
		type("S1_Token", properties: []),
	])

	private static let rootOfMockedScreenFixture = fixture([
		type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let screen: S1_Screen"]),
		type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let detail: S1_Detail"]),
		type("S1_Detail", properties: []),
	])

	/// A root whose `screen` and `panel` each build a `detail`, which builds `pair`, whose `first` and `second` are of one
	/// type: one configuration type under two parents, three levels of configuration, and two fields a swap would
	/// confuse.
	private static let twoParentsOfConfiguredDetailFixture = fixture([
		type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let screen: S1_Screen", "@Instantiated let panel: S1_Panel"]),
		type("S1_Screen", properties: ["@Instantiated let detail: S1_Detail"]),
		type("S1_Panel", properties: ["@Instantiated let detail: S1_Detail"]),
		type("S1_Detail", properties: ["@Instantiated let pair: S1_Pair"]),
		type("S1_Pair", properties: ["@Instantiated let first: S1_Part", "@Instantiated let second: S1_Part"]),
		type("S1_Part", properties: []),
	])

	/// A root that builds a screen through an instantiator; the screen builds a configured detail by value and a panel
	/// through an instantiator of its own, which builds the same configured type: two configurations of one type, each
	/// handed to a builder inside another instantiator's closure.
	private static let configuredDetailBehindInstantiatorsFixture = fixture([
		type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let screenBuilder: Instantiator<S1_Screen>"]),
		type("S1_Screen", properties: ["@Instantiated let detail: S1_Detail", "@Instantiated let panelBuilder: Instantiator<S1_Panel>"]),
		type("S1_Panel", properties: ["@Instantiated let detail: S1_Detail"]),
		type("S1_Detail", properties: ["@Instantiated let part: S1_Part"]),
		type("S1_Part", properties: []),
	])

	/// A root that builds a screen through an instantiator that forwards a value; the screen builds a configured detail.
	private static let configuredDetailBehindForwardingInstantiatorFixture = fixture([
		type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let screenBuilder: Instantiator<S1_Screen>"]),
		type("S1_Screen", properties: ["@Forwarded let name: String", "@Instantiated let detail: S1_Detail"]),
		type("S1_Detail", properties: ["@Instantiated let part: S1_Part"]),
		type("S1_Part", properties: []),
	])

	/// A lazy cycle of screens: the model builds the second screen through an instantiator, and the second screen builds
	/// the model again lazily, which the screen beside it reads by value, so the function the cycle closes on builds the
	/// model, and everything configured beneath it, once per lap.
	private static let configuredTypesOnLazyCycleFixture = fixture([
		type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let first: S1_First"]),
		type("S1_First", properties: ["@Instantiated let model: S1_Model", "@Instantiated let screen: S1_Screen"]),
		type("S1_Second", properties: ["@Instantiated let screen: S1_Screen", "@Instantiated let model: LazilyInstantiated<S1_Model>"]),
		type("S1_Model", properties: ["@Instantiated let secondBuilder: Instantiator<S1_Second>"]),
		type("S1_Screen", properties: ["@Instantiated let panel: S1_Panel", "@Received let model: S1_Model"]),
		type("S1_Panel", properties: []),
	])

	/// Three holders that each build one shared type, whose instantiator builds a configured row: one instantiator
	/// declaration on three paths from the root.
	private static let instantiatorOnThreePathsFixture = fixture([
		type("S1_Root", arguments: "isRoot: true", properties: ["@Instantiated let left: S1_Left", "@Instantiated let middle: S1_Middle", "@Instantiated let right: S1_Right"]),
		type("S1_Left", properties: ["@Instantiated let shared: S1_Shared"]),
		type("S1_Middle", properties: ["@Instantiated let shared: S1_Shared"]),
		type("S1_Right", properties: ["@Instantiated let shared: S1_Shared"]),
		type("S1_Shared", properties: ["@Instantiated let rowBuilder: Instantiator<S1_Row>"]),
		type("S1_Row", properties: ["@Instantiated let part: S1_Part"]),
		type("S1_Part", properties: []),
	])

	/// A mocked actor that builds two leaves by value and a row through an instantiator, which only code isolated to
	/// the actor can read.
	private static let actorScreenWithInstantiatorFixture = fixture([
		type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let store: S1_Store", "@Instantiated let shelf: S1_Shelf", "@Instantiated let rowBuilder: Instantiator<S1_Row>"])
			.replacingOccurrences(of: "public final class S1_Screen", with: "public actor S1_Screen"),
		type("S1_Store", properties: []),
		type("S1_Shelf", properties: []),
		type("S1_Row", properties: []),
	])

	/// A mocked type that receives a dependency its mock builds beside it, which the type its instantiator builds receives
	/// too: the override oracle's one field of the mock.
	private static let overriddenStoreFixture = fixture([
		type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let detailBuilder: Instantiator<S1_Detail>", "@Received let store: S1_Store"]),
		type("S1_Detail", properties: ["@Received let store: S1_Store"]),
		type("S1_Store", properties: []),
	])

	/// A mocked type with a required alias of the optional form of a property it receives, which the mock promotes from
	/// that optional form and builds non-optional.
	private static let retypedAliasFixture = fixture([
		type("S1_Screen", arguments: "generateMock: true", properties: ["@Received(fulfilledByDependencyNamed: \"value\", ofType: S1_Value?.self) let valueAlias: S1_Value?"]),
		type("S1_Value", properties: []),
	])

	/// A mocked type that instantiates `store: S1_Store` and receives a type that receives `store: S1_Cache?` only if
	/// available, which nothing provides.
	private static let labelOfAnotherTypeFixture = fixture([
		type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let store: S1_Store", "@Received let editor: S1_Editor"]),
		type("S1_Editor", properties: ["@Received(onlyIfAvailable: true) let store: S1_Cache?"]),
		type("S1_Store", properties: []),
		type("S1_Cache", properties: []),
	])

	/// A mocked type that receives `session` only if available, as the type it builds does, which nothing provides.
	private static let onlyIfAvailableSessionFixture = fixture([
		type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let detail: S1_Detail", "@Received(onlyIfAvailable: true) let session: S1_Session?"]),
		type("S1_Detail", properties: ["@Received(onlyIfAvailable: true) let session: S1_Session?"]),
		type("S1_Session", properties: []),
	])

	/// A mocked type that forwards `session`, which a type it receives receives only if available.
	private static let forwardingFixture = fixture([
		type("S1_Screen", arguments: "generateMock: true", properties: ["@Forwarded let session: S1_Session", "@Received let editor: S1_Editor"]),
		type("S1_Editor", properties: ["@Received(onlyIfAvailable: true) let session: S1_Session?"]),
		type("S1_Session", properties: []),
	])

	/// The `SafeDIOverrides` fields of `S1_Screen.mock()` in `sharedStoreFixture`.
	private static let sharedStoreOverrideFields = [
		"detail: S1_Detail.SafeDIMockConfiguration = .init(),",
		"store: (() -> S1_Store)? = nil",
	]

	/// A mock file whose `SafeDIOverrides` initializer takes `overrideFields`.
	private static func sharedStoreMockFile(overrideFields: [String]) -> String {
		let fields = overrideFields.enumerated().map { index, field in
			let trimmed = field.hasSuffix(",") ? String(field.dropLast()) : field
			return "            " + trimmed + (index < overrideFields.count - 1 ? "," : "")
		}
		return """
		#if DEBUG
		extension S1_Screen {
		    struct SafeDIOverrides {
		        init(
		\(fields.joined(separator: "\n"))
		        ) {}
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> S1_Screen {
		        fatalError()
		    }
		}
		#endif
		"""
	}

	/// `S1_Service`, whose `mock()` is generated and calls through to the `mockOnly` extension's `preview(store:)`.
	private static let mockedServiceDeclaration = SafeDIToolGraphFuzzerValueOracleTests.type("S1_Service", arguments: "generateMock: true", properties: ["@Instantiated let store: S1_Store"])

	private static let mockOnlyPreviewExtensionOfService = """
	#if DEBUG
	@Instantiable(mockOnly: true, customMockName: "preview")
	extension S1_Service {
		public static func preview(store: S1_Store = S1_Store()) -> S1_Service {
			S1_Service(store: store)
		}
	}
	#endif

	"""

	private static let serviceMirrorSource = """
	@Instantiable(isRoot: true)
	public final class S1_ZMirror0: Instantiable {
		public init(store: S1_Store) {
			self.store = store
			differentialMirrorValue = S1_Service.preview(store: store)
		}

		@Instantiated let store: S1_Store
		let differentialMirrorValue: S1_Service
	}

	"""

	/// The source of a fuzzer-shaped `@Instantiable` class named `name` that stores each of `properties`.
	private static func type(_ name: String, arguments: String? = nil, properties: [String]) -> String {
		let parsed = properties.map { property -> (label: String, type: String) in
			let declaration = property[property.range(of: " let ")!.upperBound...]
			let colon = declaration.firstIndex(of: ":")!
			return (String(declaration[..<colon]), declaration[declaration.index(after: colon)...].trimmingCharacters(in: .whitespaces))
		}
		var lines = [arguments.map { "@Instantiable(\($0))" } ?? "@Instantiable", "public final class \(name): Instantiable {"]
		if parsed.isEmpty {
			lines.append("\tpublic init() {}")
		} else {
			lines.append("\tpublic init(\(parsed.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {")
			lines += parsed.map { "\t\tself.\($0.label) = \($0.label)" }
			lines += ["\t}", ""]
			lines += properties.map { "\t\($0)" }
		}
		lines.append("}")
		return lines.joined(separator: "\n") + "\n"
	}

	/// `S1_Screen`, a mocked actor, builds `S1_Worker` and `S1_Row`, which receives it.
	private static let actorScreenFixture = fixture([
		type("S1_Screen", arguments: "generateMock: true", properties: ["@Instantiated let worker: S1_Worker", "@Instantiated let row: S1_Row"])
			.replacingOccurrences(of: "public final class S1_Screen", with: "public actor S1_Screen"),
		type("S1_Worker", properties: []),
		type("S1_Row", properties: ["@Received let worker: S1_Worker"]),
	])

	private static func fixture(_ files: [String]) -> GraphFuzzerFixture {
		GraphFuzzerFixture(seed: 1, swiftFileContent: files)
	}

	/// A store with a builder, and a structure that erases it.
	private static let erasedStoreFixture = fixture([
		"import SafeDI\n\n" + type("S1_Store", properties: ["@Instantiated let editorBuilder: Instantiator<S1_Editor>"])
			+ "\npublic struct S1_AnyStore {\n\tpublic init(_ value: S1_Store) {\n\t\tself.value = value\n\t}\n\n\tpublic let value: S1_Store\n}\n",
		"import SafeDI\n\n" + type("S1_Editor", properties: []),
		"import SafeDI\n\n" + type("S1_Screen", properties: ["@Received let store: S1_AnyStore"]),
	])

	/// How a mock of `S1_Screen` that builds `screen` differs from the one that hands on its caller’s `store`, a sample.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func differences(ofMockOfErasedStore screen: String) async throws -> [DifferentialValueDifference] {
		func path(building screen: String) -> DifferentialValuePath {
			DifferentialValuePath(fixture: erasedStoreFixture, generatedFiles: ["S1_Screen+SafeDIMock.swift": """
			import SafeDI

			extension S1_Screen {
				static func mock(store: S1_AnyStore) -> S1_Screen {
					\(screen)
				}
			}
			"""])
		}
		let store = try #require(samples(of: erasedStoreFixture).expression(ofType: "S1_AnyStore", named: "store"))
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let comparison = try await DifferentialValueOracle.compare(
			feature: path(building: screen),
			knownRight: path(building: "S1_Screen(store: store)"),
			probes: [DifferentialValueProbe("S1_Screen.mock(store: \(store))")],
			filesToDelete: &filesToDelete,
		)
		return try #require(comparison).differences
	}

	private static func mirror(of typeName: String, in fixture: GraphFuzzerFixture, forwarding requiredParameters: [GraphFuzzerMirrorProperty] = []) throws -> GraphFuzzerMockMirror {
		let model = GraphFuzzerMockMirrorModel(fixture: fixture)
		var cache = GraphFuzzerMockMirrorModel.ReceivedPropertiesCache()
		return try model.mirror(ofMockedTypeNamed: typeName, named: "\(fixture.typeNamePrefix)ZMirror0", forwarding: requiredParameters, cache: &cache).get()
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func samples(of fixture: GraphFuzzerFixture) -> GraphFuzzerSampleValues {
		GraphFuzzerSampleValues(fixture: fixture, model: GraphFuzzerMockMirrorModel(fixture: fixture))
	}

	private static func expectation(of typeName: String, in fixture: GraphFuzzerFixture) -> GraphFuzzerMockRootExpectation {
		let model = GraphFuzzerMockMirrorModel(fixture: fixture)
		var cache = GraphFuzzerMockMirrorModel.ReceivedPropertiesCache()
		return model.expectation(of: model.mockRoot(ofTypeNamed: typeName, cache: &cache), mockedTypeName: typeName)
	}

	private static func mirrorResult(of typeName: String, in fixture: GraphFuzzerFixture, forwarding requiredParameters: [GraphFuzzerMirrorProperty] = []) -> Result<GraphFuzzerMockMirror, GraphFuzzerMirrorFailure> {
		let model = GraphFuzzerMockMirrorModel(fixture: fixture)
		var cache = GraphFuzzerMockMirrorModel.ReceivedPropertiesCache()
		return model.mirror(ofMockedTypeNamed: typeName, named: "\(fixture.typeNamePrefix)ZMirror0", forwarding: requiredParameters, cache: &cache)
	}

	private static func mirrorSource(of typeName: String, in fixture: GraphFuzzerFixture, forwarding requiredParameters: [GraphFuzzerMirrorProperty] = []) throws -> String {
		try mirror(of: typeName, in: fixture, forwarding: requiredParameters).source(conformance: "")
	}

	/// The runs of `fixture` with its value-oracle run, in both of which the generated mock of `mockedTypeName` is edited
	/// to replace `original` with `replacement`, as a generator defect would generate it.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func valueOracleRuns(of fixture: GraphFuzzerFixture, editingMockOf mockedTypeName: String, replacing original: String, with replacement: String) async throws -> GraphFuzzerToolRuns {
		let mockFileName = "\(mockedTypeName)+SafeDIMock.swift"
		func edited(_ outcome: GraphFuzzerToolOutcome) throws -> GraphFuzzerToolOutcome {
			guard case let .accepted(generatedFiles, warnings) = outcome else { throw ValueOracleTestError.graphRejected("\(outcome)") }
			let mockFile = try #require(generatedFiles[mockFileName])
			try #require(mockFile.contains(original), "\(mockFile)")
			var editedFiles = generatedFiles
			editedFiles[mockFileName] = mockFile.replacingOccurrences(of: original, with: replacement)
			return .accepted(generatedFiles: editedFiles, warnings: warnings)
		}
		let editedOutcome = try await edited(GraphFuzzerOracle.toolOutcome(of: fixture))
		let plan = try GraphFuzzerValueOraclePlan(fixture: fixture, generatedFiles: generatedFiles(of: editedOutcome), storingFixture: fixture)
		#expect(plan.modelFailures == [])
		#expect(plan.mirrors.map(\.mockedTypeName) == [mockedTypeName])
		return try await GraphFuzzerToolRuns(
			fixture: fixture,
			firstOutcome: editedOutcome,
			secondOutcome: editedOutcome,
			valueOracle: GraphFuzzerValueOracleRun(plan: plan, outcome: edited(GraphFuzzerOracle.toolOutcome(of: plan.valueOracleFixture(storingEveryParameter: false)))),
		)
	}

	/// `panel` of `twoParentsOfConfiguredDetailFixture`, built inline where the mock calls `panel`'s function, reading
	/// each field at its path from the root as the tree's mock read it. The laid-out mock builds `detail` and `pair` with
	/// one function shared by both parents, so a defect on `panel`'s path alone is planted in this copy of the path.
	private static let twoParentsPanelBuiltInline = """
	let panel: S1_Panel = {
	    let first = if let safeDIBuilder = safeDIOverrides.panel.detail.pair.first { safeDIBuilder() } else { S1_Part() }
	    let second = if let safeDIBuilder = safeDIOverrides.panel.detail.pair.second { safeDIBuilder() } else { S1_Part() }
	    let pair = if let safeDIBuilder = safeDIOverrides.panel.detail.pair.safeDIBuilder { safeDIBuilder(first, second) } else { S1_Pair(first: first, second: second) }
	    let detail = if let safeDIBuilder = safeDIOverrides.panel.detail.safeDIBuilder { safeDIBuilder(pair) } else { S1_Detail(pair: pair) }
	    return if let safeDIBuilder = safeDIOverrides.panel.safeDIBuilder { safeDIBuilder(detail) } else { S1_Panel(detail: detail) }
	}()
	"""

	/// `screen` of `configuredDetailBehindInstantiatorsFixture`, built inline inside its instantiator, reading each field at
	/// its path from the root, so that a defect reaches the `detail` beneath `panel`'s instantiator and not `screen`'s own,
	/// which the laid-out mock builds with one function.
	private static let screenBuiltInlineAboveInstantiatedPanel = """
	let part = if let safeDIBuilder = safeDIOverrides.screenBuilder.detail.part { safeDIBuilder() } else { S1_Part() }
	let detail = if let safeDIBuilder = safeDIOverrides.screenBuilder.detail.safeDIBuilder { safeDIBuilder(part) } else { S1_Detail(part: part) }
	let panelBuilder = Instantiator<S1_Panel> {
	    let part = if let safeDIBuilder = safeDIOverrides.screenBuilder.panelBuilder.detail.part { safeDIBuilder() } else { S1_Part() }
	    let detail = if let safeDIBuilder = safeDIOverrides.screenBuilder.panelBuilder.detail.safeDIBuilder { safeDIBuilder(part) } else { S1_Detail(part: part) }
	    return if let safeDIBuilder = safeDIOverrides.screenBuilder.panelBuilder.safeDIBuilder { safeDIBuilder(detail) } else { S1_Panel(detail: detail) }
	}
	return if let safeDIBuilder = safeDIOverrides.screenBuilder.safeDIBuilder { safeDIBuilder(detail, panelBuilder) } else { S1_Screen(detail: detail, panelBuilder: panelBuilder) }
	"""

	/// `middle` of `instantiatorOnThreePathsFixture`, built inline where the mock calls `middle`'s function, reading each
	/// field at its path from the root. The laid-out mock builds `shared` and its row with functions all three paths share.
	private static let middleBuiltInlineBesideTwoPaths = """
	let middle: S1_Middle = {
	    let rowBuilder = Instantiator<S1_Row> {
	        let part = if let safeDIBuilder = safeDIOverrides.middle.shared.rowBuilder.part { safeDIBuilder() } else { S1_Part() }
	        return if let safeDIBuilder = safeDIOverrides.middle.shared.rowBuilder.safeDIBuilder { safeDIBuilder(part) } else { S1_Row(part: part) }
	    }
	    let shared = if let safeDIBuilder = safeDIOverrides.middle.shared.safeDIBuilder { safeDIBuilder(rowBuilder) } else { S1_Shared(rowBuilder: rowBuilder) }
	    return if let safeDIBuilder = safeDIOverrides.middle.safeDIBuilder { safeDIBuilder(shared) } else { S1_Middle(shared: shared) }
	}()
	"""

	/// `inlineBuild` with its one `original` replaced by `replacement`: a generator defect planted in a path built inline.
	private static func mutatingInlineBuild(_ inlineBuild: String, replacing original: String, with replacement: String) throws -> String {
		try #require(inlineBuild.components(separatedBy: original).count == 2, "\(inlineBuild)")
		return inlineBuild.replacingOccurrences(of: original, with: replacement)
	}

	/// The runs of `fixture` with its value-oracle run, in which the value-oracle run's generated file `fileName`, when
	/// given, is edited to replace `original` with `replacement`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func valueOracleToolRuns(of fixture: GraphFuzzerFixture, editingValueOracleFile fileName: String? = nil, replacing original: String = "", with replacement: String = "") async throws -> GraphFuzzerToolRuns {
		let outcome = try await GraphFuzzerOracle.toolOutcome(of: fixture)
		guard case let .accepted(generatedFiles, _) = outcome else { throw ValueOracleTestError.graphRejected("\(outcome)") }
		let plan = GraphFuzzerValueOraclePlan(fixture: fixture, generatedFiles: generatedFiles, storingFixture: fixture)
		#expect(plan.modelFailures == [])
		var valueOracleOutcome = try await GraphFuzzerOracle.toolOutcome(of: plan.valueOracleFixture(storingEveryParameter: false))
		if let fileName {
			guard case let .accepted(valueOracleFiles, warnings) = valueOracleOutcome else { throw ValueOracleTestError.graphRejected("\(valueOracleOutcome)") }
			let file = try #require(valueOracleFiles[fileName])
			try #require(file.contains(original), "\(file)")
			var editedFiles = valueOracleFiles
			editedFiles[fileName] = file.replacingOccurrences(of: original, with: replacement)
			valueOracleOutcome = .accepted(generatedFiles: editedFiles, warnings: warnings)
		}
		return GraphFuzzerToolRuns(
			fixture: fixture,
			firstOutcome: outcome,
			secondOutcome: outcome,
			valueOracle: GraphFuzzerValueOracleRun(plan: plan, outcome: valueOracleOutcome),
		)
	}

	/// The runs of `fixture` with its value-oracle run, with the corpus run's mock files and the value-oracle run's files as
	/// generated. Where `original` is given, the value-oracle run's files hold `replacement` in its place, as a generator
	/// defect inside a function its mocks share would generate it.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func valueOracleToolRunsSharingFunctions(of fixture: GraphFuzzerFixture, editingValueOracleFilesReplacing original: String? = nil, with replacement: String = "") async throws -> (runs: GraphFuzzerToolRuns, drawnMockFiles: [String: String], valueOracleFiles: [String: String]) {
		let outcome = try await GraphFuzzerOracle.toolOutcome(of: fixture)
		let plan = try GraphFuzzerValueOraclePlan(fixture: fixture, generatedFiles: generatedFiles(of: outcome), storingFixture: fixture)
		#expect(plan.modelFailures == [])
		var valueOracleOutcome = try await GraphFuzzerOracle.toolOutcome(of: plan.valueOracleFixture(storingEveryParameter: false))
		guard case .accepted(var valueOracleFiles, let warnings) = valueOracleOutcome else { throw ValueOracleTestError.graphRejected("\(valueOracleOutcome)") }
		if let original {
			try #require(valueOracleFiles.values.contains { $0.contains(original) }, "\(valueOracleFiles)")
			valueOracleFiles = valueOracleFiles.mapValues { $0.replacingOccurrences(of: original, with: replacement) }
			valueOracleOutcome = .accepted(generatedFiles: valueOracleFiles, warnings: warnings)
		}
		let runs = GraphFuzzerToolRuns(
			fixture: fixture,
			firstOutcome: outcome,
			secondOutcome: outcome,
			valueOracle: GraphFuzzerValueOracleRun(plan: plan, outcome: valueOracleOutcome),
		)
		return (runs, plan.drawnMockFiles, valueOracleFiles)
	}

	/// The generated file `fileName` of `outcome`, which the tool accepted.
	private static func generatedFile(_ fileName: String, of outcome: GraphFuzzerToolOutcome) throws -> String {
		try #require(generatedFiles(of: outcome)[fileName])
	}

	/// The generated files of `outcome`, which the tool accepted.
	private static func generatedFiles(of outcome: GraphFuzzerToolOutcome) throws -> [String: String] {
		guard case let .accepted(generatedFiles, _) = outcome else { throw ValueOracleTestError.graphRejected("\(outcome)") }
		return generatedFiles
	}

	private enum ValueOracleTestError: Error {
		case graphRejected(String)
	}
}
