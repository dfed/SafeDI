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

/// Which override a type that a dependency loop builds again is built with, where the loop builds it through several
/// properties or beneath a place that has no override. Each test compiles a fixture and its generated mock with a program
/// that prints the name of each type at the paths it walks, and compares the print with published SafeDI 2.4.6’s, which it equals but
/// for the line that `mock_takesOwnOverrideOnEachWayRound_whenOneWayBuildsTypeThroughAnotherProperty` names. Both orders of
/// each type’s properties print the same. Under `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and every test passes
/// without judging.
struct SafeDIToolMockLoopRepeatedTypeReleasedValueTests: ~Copyable {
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

	/// `Atlas` builds `Gateway` as `any Proving` twice, by value and in an erased builder, and the loop builds `Atlas` both as
	/// itself and as a protocol. Each of the two properties keeps its own override in the next round.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsOwnOverrideOfEachProperty_whenLoopBuildsProtocolByValueAndInErasedBuilder(reversesProperties: Bool) async throws {
		try await expectPrint(
			of: Self.fixture(protocols: ["Proving"], types: Self.gatewayTypes(panelBuildsAtlasAsItself: true), reversesProperties: reversesProperties),
			running: Self.gatewayProgram(reversesProperties: reversesProperties),
			printed: #"""
			atlasBuilder.gateway.panelBuilder.proving.gateway = A
			atlasBuilder.gateway.panelBuilder.proving.gateway.panelBuilder.proving.gateway = A
			atlasBuilder.gateway.panelBuilder.proving.gateway.panelBuilder.proving.provingBuilder = B
			atlasBuilder.gateway.panelBuilder.proving.provingBuilder = B
			atlasBuilder.gateway.panelBuilder.proving.provingBuilder.panelBuilder.proving.gateway = A
			atlasBuilder.gateway.panelBuilder.proving.provingBuilder.panelBuilder.proving.provingBuilder = B
			atlasBuilder.provingBuilder.panelBuilder.proving.gateway = A
			atlasBuilder.provingBuilder.panelBuilder.proving.gateway.panelBuilder.proving.gateway = A
			atlasBuilder.provingBuilder.panelBuilder.proving.gateway.panelBuilder.proving.provingBuilder = B
			atlasBuilder.provingBuilder.panelBuilder.proving.provingBuilder = B
			atlasBuilder.provingBuilder.panelBuilder.proving.provingBuilder.panelBuilder.proving.gateway = A
			atlasBuilder.provingBuilder.panelBuilder.proving.provingBuilder.panelBuilder.proving.provingBuilder = B
			"""#,
		)
	}

	/// Where the loop builds `Atlas` as a protocol alone, both properties take the override of the one the round came through.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesNearestOverrideForBothProperties_whenLoopBuildsEachTypeAsOneType(reversesProperties: Bool) async throws {
		try await expectPrint(
			of: Self.fixture(protocols: ["Proving"], types: Self.gatewayTypes(panelBuildsAtlasAsItself: false), reversesProperties: reversesProperties),
			running: Self.gatewayProgram(reversesProperties: reversesProperties),
			printed: #"""
			atlasBuilder.gateway.panelBuilder.proving.gateway = A
			atlasBuilder.gateway.panelBuilder.proving.gateway.panelBuilder.proving.gateway = A
			atlasBuilder.gateway.panelBuilder.proving.gateway.panelBuilder.proving.provingBuilder = A
			atlasBuilder.gateway.panelBuilder.proving.provingBuilder = A
			atlasBuilder.gateway.panelBuilder.proving.provingBuilder.panelBuilder.proving.gateway = A
			atlasBuilder.gateway.panelBuilder.proving.provingBuilder.panelBuilder.proving.provingBuilder = A
			atlasBuilder.provingBuilder.panelBuilder.proving.gateway = B
			atlasBuilder.provingBuilder.panelBuilder.proving.gateway.panelBuilder.proving.gateway = B
			atlasBuilder.provingBuilder.panelBuilder.proving.gateway.panelBuilder.proving.provingBuilder = B
			atlasBuilder.provingBuilder.panelBuilder.proving.provingBuilder = B
			atlasBuilder.provingBuilder.panelBuilder.proving.provingBuilder.panelBuilder.proving.gateway = B
			atlasBuilder.provingBuilder.panelBuilder.proving.provingBuilder.panelBuilder.proving.provingBuilder = B
			"""#,
		)
	}

	/// `Zone` builds a `Visit` that has no override, and the `Cache` built through it builds a `Token`, whose override holds one
	/// for the `Visit` it builds. Where the loop builds `Visit` both as itself and as a protocol, that `Visit` repeats the one
	/// without an override, so neither it nor its `Leaf`, which has no default of its own, takes one.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesNoOverride_whenTypeBuiltAsTwoTypesRepeatsPlaceWithoutOverride(reversesProperties: Bool) async throws {
		try await expectPrint(
			of: Self.fixture(protocols: ["Visiting"], types: Self.visitTypes(tokenBuildsVisitAsProtocol: true), reversesProperties: reversesProperties),
			running: Self.visitProgram(tokenBuildsVisitAsProtocol: true, reversesProperties: reversesProperties),
			printed: #"""
			cacheBuilder.token = token X
			cacheBuilder.token.tokenVisit = T
			cacheBuilder.token.tokenVisit.leaf = T leaf
			cacheBuilder.token.anyVisit = A
			cacheBuilder.token.anyVisit.leaf = A leaf
			cacheBuilder.zone.visit = visit
			cacheBuilder.zone.visit.leaf = leaf
			cacheBuilder.zone.visit.againBuilder.token = token X
			cacheBuilder.zone.visit.againBuilder.token.tokenVisit = visit
			cacheBuilder.zone.visit.againBuilder.token.tokenVisit.leaf = leaf
			cacheBuilder.zone.visit.againBuilder.token.anyVisit = A
			cacheBuilder.zone.visit.againBuilder.token.anyVisit.leaf = A leaf
			"""#,
		)
	}

	/// The same loop where `Visit` is built as itself alone: the `Visit` that `Token` builds takes the override `Token`’s holds.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesOwnOverride_whenTypeBuiltAsOneTypeRepeatsPlaceWithoutOverride(reversesProperties: Bool) async throws {
		try await expectPrint(
			of: Self.fixture(protocols: [], types: Self.visitTypes(tokenBuildsVisitAsProtocol: false), reversesProperties: reversesProperties),
			running: Self.visitProgram(tokenBuildsVisitAsProtocol: false, reversesProperties: reversesProperties),
			printed: #"""
			cacheBuilder.token = token X
			cacheBuilder.token.tokenVisit = T
			cacheBuilder.token.tokenVisit.leaf = T leaf
			cacheBuilder.zone.visit = visit
			cacheBuilder.zone.visit.leaf = leaf
			cacheBuilder.zone.visit.againBuilder.token = token X
			cacheBuilder.zone.visit.againBuilder.token.tokenVisit = T
			cacheBuilder.zone.visit.againBuilder.token.tokenVisit.leaf = T leaf
			"""#,
		)
	}

	/// Both mocks build `Visit` in one loop, and only `Other` also builds `Pair`, in a loop beside it, as itself and as a
	/// protocol. Each mock gives a `Visit` built again the override it does where the module has no other mock: `Root` its
	/// property’s own, and `Other` none.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesOverridesItTakesAlone_whenAnotherMockOfModuleBuildsTypeAsTwoTypesBesideSameLoop(reversesProperties: Bool) async throws {
		let types = Self.visitTypes(tokenBuildsVisitAsProtocol: false) + Self.pairTypes + [
			FixtureType(name: "Other", isMocked: true, properties: [("cacheBuilder", "Instantiator<Cache>", nil), ("sideBuilder", "Instantiator<Side>", nil)]),
		]
		let program = Self.visitProgram(tokenBuildsVisitAsProtocol: false, reversesProperties: reversesProperties)
		try await expectPrint(
			of: Self.fixture(protocols: ["Pairing"], types: types, reversesProperties: reversesProperties),
			running: Self.program(running: program, forMocks: ["Root", "Other"]),
			printed: #"""
			root.cacheBuilder.zone.visit = visit
			root.cacheBuilder.zone.visit.leaf = leaf
			root.cacheBuilder.zone.visit.againBuilder.token.tokenVisit = T
			root.cacheBuilder.zone.visit.againBuilder.token.tokenVisit.leaf = T leaf
			other.cacheBuilder.zone.visit = visit
			other.cacheBuilder.zone.visit.leaf = leaf
			other.cacheBuilder.zone.visit.againBuilder.token.tokenVisit = visit
			other.cacheBuilder.zone.visit.againBuilder.token.tokenVisit.leaf = leaf
			"""#,
		)
	}

	/// `Root` builds each type of its loop as one type, so both properties take the override of the one the round came
	/// through, whatever the loop of the mock of `Side` builds.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesNearestOverrideForBothProperties_whenAnotherMockOfModuleBuildsTypeAsTwoTypes(reversesProperties: Bool) async throws {
		let types = Self.gatewayTypes(panelBuildsAtlasAsItself: false) + Self.pairTypes.map { type in
			var type = type
			type.isMocked = type.name == "Side"
			return type
		}
		try await expectPrint(
			of: Self.fixture(protocols: ["Proving", "Pairing"], types: types, reversesProperties: reversesProperties),
			running: Self.program(running: Self.gatewayProgram(reversesProperties: reversesProperties), forMocks: ["Root"]),
			printed: #"""
			root.atlasBuilder.gateway.panelBuilder.proving.gateway = A
			root.atlasBuilder.gateway.panelBuilder.proving.provingBuilder = A
			root.atlasBuilder.provingBuilder.panelBuilder.proving.gateway = B
			root.atlasBuilder.provingBuilder.panelBuilder.proving.provingBuilder = B
			"""#,
		)
	}

	/// `Depot` builds a `Parcel`, and so does its `Atrium`, in a builder, and both `Parcel`s lead round to another `Depot`. That
	/// `Depot`’s own `Parcel` takes the override of `Depot`’s property whichever way the round came. Published 2.4.6 gives the
	/// one the round reached through `otherParcelBuilder` no override, and the one it reached through `echoHaulerBuilder` its own.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesOwnOverrideOnEachWayRound_whenOneWayBuildsTypeThroughAnotherProperty(reversesProperties: Bool) async throws {
		try await expectPrint(
			of: Self.fixture(
				protocols: [],
				types: [
					FixtureType(name: "Root", isMocked: true, properties: [("depot", "Depot", nil)]),
					FixtureType(name: "Depot", properties: [("parcel", "Parcel", nil), ("atrium", "Atrium", nil)]),
					FixtureType(name: "Atrium", properties: [("otherParcelBuilder", "Instantiator<Parcel>", nil), ("echoHaulerBuilder", "Instantiator<Hauler>", nil)]),
					FixtureType(name: "Parcel", properties: [("haulerBuilder", "Instantiator<Hauler>", nil)]),
					FixtureType(name: "Hauler", properties: [("depotBuilder", "Instantiator<Depot>", nil)], receivedOnlyIfAvailable: [("otherParcelBuilder", "Instantiator<Parcel>?")]),
				],
				reversesProperties: reversesProperties,
			),
			running: #"let root = Root.mock(safeDIOverrides: .init(depot: .init(parcel: .init(name: "A"))))"#,
			printed: #"""
			depot.parcel = A
			depot.parcel.haulerBuilder.depotBuilder.parcel = A
			depot.parcel.haulerBuilder.depotBuilder.atrium.otherParcelBuilder = A
			depot.atrium.otherParcelBuilder = parcel
			depot.atrium.otherParcelBuilder.haulerBuilder.depotBuilder.parcel = A
			depot.atrium.otherParcelBuilder.haulerBuilder.depotBuilder.atrium.otherParcelBuilder = parcel
			depot.atrium.echoHaulerBuilder.depotBuilder.parcel = A
			depot.atrium.echoHaulerBuilder.depotBuilder.atrium.otherParcelBuilder = parcel
			"""#,
		)
	}

	/// `Screen`, which a `@Sendable` function builds, builds a `Panel` that no override reaches, and beneath that one `Row`
	/// builds a `Service`, which takes the override of the `Service` above it. That override’s own entry for `panelBuilder`
	/// isn’t for the `Panel`s beneath the one without an override. A plain function builds that `panelBuilder`’s `Panel` too.
	/// In a loop without a `@Sendable` function, and where only `@Sendable` functions build it, the entry is for them, as
	/// `mock_takesOwnOverride_whenTypeBuiltAsOneTypeRepeatsPlaceWithoutOverride` and the tests below show.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesNoOverrideBeneathPlaceWithoutOverride_whenSendableFunctionBuildsLoop(reversesProperties: Bool) async throws {
		try await expectPrint(
			of: Self.fixture(
				protocols: [],
				types: [
					FixtureType(name: "Home", isMocked: true, properties: [("serviceBuilder", "Instantiator<Service>", nil)]),
					FixtureType(name: "Service", properties: [("panelBuilder", "Instantiator<Panel>", nil), ("store", "Store", nil)]),
					FixtureType(name: "Store", properties: [("screenBuilder", "SendableInstantiator<Screen>", nil)]),
					FixtureType(name: "Screen", properties: [("panel", "Panel", nil)]),
					FixtureType(name: "Panel", properties: [("screenBuilder", "SendableInstantiator<Screen>", nil), ("row", "Row", nil)]),
					FixtureType(name: "Row", properties: [("service", "Service", nil)]),
				],
				reversesProperties: reversesProperties,
			),
			running: #"let root = Home.mock(safeDIOverrides: .init(serviceBuilder: .init(panelBuilder: .init(name: "S"), name: "A")))"#,
			printed: #"""
			serviceBuilder = A
			serviceBuilder.panelBuilder = S
			serviceBuilder.panelBuilder.screenBuilder.panel = S
			serviceBuilder.panelBuilder.row.service = A
			serviceBuilder.panelBuilder.row.service.panelBuilder = S
			serviceBuilder.store.screenBuilder.panel = panel
			serviceBuilder.store.screenBuilder.panel.row.service = A
			serviceBuilder.store.screenBuilder.panel.row.service.panelBuilder = panel
			serviceBuilder.store.screenBuilder.panel.row.service.panelBuilder.row.service.panelBuilder = panel
			serviceBuilder.store.screenBuilder.panel.screenBuilder.panel.row.service.panelBuilder = panel
			"""#,
		)
	}

	/// `Home` builds the loop through a `SendableInstantiator`, so only `@Sendable` functions build a `Panel`. The override’s
	/// entry for `panelBuilder` then reaches every `Panel` that builder makes, beneath the one without an override too.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesOwnOverrideBeneathPlaceWithoutOverride_whenOnlySendableFunctionsBuildLoop(reversesProperties: Bool) async throws {
		try await expectPrint(
			of: Self.fixture(
				protocols: [],
				types: [
					FixtureType(name: "Home", isMocked: true, properties: [("serviceBuilder", "SendableInstantiator<Service>", nil)]),
					FixtureType(name: "Service", properties: [("panelBuilder", "Instantiator<Panel>", nil), ("store", "Store", nil)]),
					FixtureType(name: "Store", properties: [("screenBuilder", "Instantiator<Screen>", nil)]),
					FixtureType(name: "Screen", properties: [("panel", "Panel", nil)]),
					FixtureType(name: "Panel", properties: [("screenBuilder", "Instantiator<Screen>", nil), ("row", "Row", nil)]),
					FixtureType(name: "Row", properties: [("service", "Service", nil)]),
				],
				reversesProperties: reversesProperties,
			),
			running: #"let root = Home.mock(safeDIOverrides: .init(serviceBuilder: .init(panelBuilder: .init(name: "S"), name: "A")))"#,
			printed: #"""
			serviceBuilder = A
			serviceBuilder.panelBuilder = S
			serviceBuilder.panelBuilder.screenBuilder.panel = S
			serviceBuilder.panelBuilder.row.service.panelBuilder = S
			serviceBuilder.store.screenBuilder.panel = panel
			serviceBuilder.store.screenBuilder.panel.row.service = A
			serviceBuilder.store.screenBuilder.panel.row.service.panelBuilder = S
			serviceBuilder.store.screenBuilder.panel.row.service.panelBuilder.row.service.panelBuilder = S
			serviceBuilder.store.screenBuilder.panel.screenBuilder.panel.row.service.panelBuilder = S
			"""#,
		)
	}

	/// Plain functions build a `Panel` here too, for `Screen` and `Row`, but only `@Sendable` ones build the `Panel` of
	/// `Service`’s builder, whose entry the test sets. So that builder’s own functions decide, not every function of its type.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesOwnOverrideBeneathPlaceWithoutOverride_whenOnlyOtherPropertiesBuildTypeInPlainFunctions(reversesProperties: Bool) async throws {
		try await expectPrint(
			of: Self.fixture(
				protocols: [],
				types: [
					FixtureType(name: "Home", isMocked: true, properties: [("serviceBuilder", "Instantiator<Service>", nil)]),
					FixtureType(name: "Service", properties: [("panelBuilder", "SendableInstantiator<Panel>", nil), ("screenBuilder", "Instantiator<Screen>", nil)]),
					FixtureType(name: "Screen", properties: [("innerBuilder", "Instantiator<Panel>", nil)]),
					FixtureType(name: "Panel", properties: [("screenBuilder", "Instantiator<Screen>", nil), ("rowBuilder", "SendableInstantiator<Row>", nil)]),
					FixtureType(name: "Row", properties: [("service", "Service", nil), ("innerBuilder", "Instantiator<Panel>", nil)]),
				],
				reversesProperties: reversesProperties,
			),
			running: #"let root = Home.mock(safeDIOverrides: .init(serviceBuilder: .init(panelBuilder: .init(name: "S"), name: "A")))"#,
			printed: #"""
			serviceBuilder.panelBuilder = S
			serviceBuilder.panelBuilder.screenBuilder.innerBuilder = S
			serviceBuilder.screenBuilder.innerBuilder = panel
			serviceBuilder.screenBuilder.innerBuilder.rowBuilder.innerBuilder = panel
			serviceBuilder.screenBuilder.innerBuilder.rowBuilder.service = A
			serviceBuilder.screenBuilder.innerBuilder.rowBuilder.service.panelBuilder = S
			serviceBuilder.screenBuilder.innerBuilder.rowBuilder.service.panelBuilder.rowBuilder.service.panelBuilder = S
			"""#,
		)
	}

	/// `Service` builds a `Panel` through two properties. A plain function builds the one of `panelBuilder`, and only `@Sendable`
	/// ones that of `sendablePanelBuilder`, and each entry reaches the `Panel`s beneath the one without an override by its own.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesEachOverrideByFunctionsOfItsProperty_whenTwoPropertiesBuildTypeInLoop(reversesProperties: Bool) async throws {
		try await expectPrint(
			of: Self.fixture(
				protocols: [],
				types: [
					FixtureType(name: "Home", isMocked: true, properties: [("serviceBuilder", "Instantiator<Service>", nil)]),
					FixtureType(name: "Service", properties: [("panelBuilder", "Instantiator<Panel>", nil), ("sendablePanelBuilder", "SendableInstantiator<Panel>", nil), ("screenBuilder", "Instantiator<Screen>", nil)]),
					FixtureType(name: "Screen", properties: [("innerBuilder", "Instantiator<Panel>", nil)]),
					FixtureType(name: "Panel", properties: [("screenBuilder", "SendableInstantiator<Screen>", nil), ("rowBuilder", "Instantiator<Row>", nil)]),
					FixtureType(name: "Row", properties: [("service", "Service", nil)]),
				],
				reversesProperties: reversesProperties,
			),
			running: #"let root = Home.mock(safeDIOverrides: .init(serviceBuilder: .init(\#(reversesProperties ? #"sendablePanelBuilder: .init(name: "S"), panelBuilder: .init(name: "P")"# : #"panelBuilder: .init(name: "P"), sendablePanelBuilder: .init(name: "S")"#), name: "A")))"#,
			printed: #"""
			serviceBuilder.panelBuilder = P
			serviceBuilder.sendablePanelBuilder = S
			serviceBuilder.screenBuilder.innerBuilder = panel
			serviceBuilder.screenBuilder.innerBuilder.screenBuilder.innerBuilder = panel
			serviceBuilder.screenBuilder.innerBuilder.screenBuilder.innerBuilder.rowBuilder.service = A
			serviceBuilder.screenBuilder.innerBuilder.screenBuilder.innerBuilder.rowBuilder.service.panelBuilder = panel
			serviceBuilder.screenBuilder.innerBuilder.screenBuilder.innerBuilder.rowBuilder.service.sendablePanelBuilder = S
			"""#,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A type of a fixture, with what it instantiates and what it receives only if available.
	private struct FixtureType {
		let name: String
		var conformsTo = "Node"
		var isDeclaredToFulfillIt = false
		var isMocked = false
		var takesName = true
		var properties = [(label: String, type: String, fulfilledByType: String?)]()
		var receivedOnlyIfAvailable = [(label: String, type: String)]()
	}

	private static func gatewayTypes(panelBuildsAtlasAsItself: Bool) -> [FixtureType] {
		[
			FixtureType(name: "Root", isMocked: true, properties: [("atlasBuilder", "Instantiator<Atlas>", nil)]),
			FixtureType(name: "Atlas", conformsTo: "Proving", isDeclaredToFulfillIt: true, properties: [("gateway", "any Proving", "Gateway"), ("provingBuilder", "ErasedInstantiator<(), any Proving>", "Gateway")]),
			FixtureType(name: "Gateway", conformsTo: "Proving", properties: [("panelBuilder", "Instantiator<Panel>", nil)]),
			FixtureType(name: "Panel", properties: [("proving", "any Proving", "Atlas")] + (panelBuildsAtlasAsItself ? [("atlasBuilder", "Instantiator<Atlas>", nil)] : [])),
		]
	}

	private static func visitTypes(tokenBuildsVisitAsProtocol: Bool) -> [FixtureType] {
		[
			FixtureType(name: "Root", isMocked: true, properties: [("cacheBuilder", "Instantiator<Cache>", nil)]),
			FixtureType(name: "Cache", properties: [("token", "Token", nil), ("zone", "Zone", nil)]),
			FixtureType(name: "Token", properties: [("tokenVisit", "Visit", nil)] + (tokenBuildsVisitAsProtocol ? [("anyVisit", "any Visiting", "Visit")] : [])),
			FixtureType(name: "Visit", conformsTo: tokenBuildsVisitAsProtocol ? "Visiting" : "Node", isDeclaredToFulfillIt: tokenBuildsVisitAsProtocol, properties: [("againBuilder", "Instantiator<Cache>", nil), ("zoneBuilder", "Instantiator<Zone>", nil), ("leaf", "Leaf", nil)]),
			FixtureType(name: "Zone", properties: [("visit", "Visit", nil)]),
			FixtureType(name: "Leaf", takesName: false),
		]
	}

	/// `Side` and `Pair`, a loop that builds `Pair` as itself and as a protocol.
	private static var pairTypes: [FixtureType] {
		[
			FixtureType(name: "Side", properties: [("pair", "Pair", nil), ("anyPair", "any Pairing", "Pair")]),
			FixtureType(name: "Pair", conformsTo: "Pairing", isDeclaredToFulfillIt: true, properties: [("sideBuilder", "Instantiator<Side>", nil)]),
		]
	}

	/// The source of `types`. Each type is a `Node`, which a program walks by the labels of what it builds.
	private static func fixture(protocols: [String], types: [FixtureType], reversesProperties: Bool) -> String {
		let protocols = ["public protocol Node { var name: String { get }; func built(_ label: String) -> any Node }"] + protocols.map { "public protocol \($0): Node {}" }
		let declarations = types.map { type in
			let properties = reversesProperties ? type.properties.reversed() : type.properties
			let name = "\(type.name.prefix(1).lowercased())\(type.name.dropFirst())"
			let received = reversesProperties ? type.receivedOnlyIfAvailable.reversed() : type.receivedOnlyIfAvailable
			let stored = properties.map { (label: $0.label, type: $0.type) }
			let labeledTypes = reversesProperties ? received + stored : stored + received
			let parameters = (labeledTypes.map { "\($0.label): \($0.type)" } + (type.takesName ? ["name: String = \"\(name)\""] : [])).joined(separator: ", ")
			return """
			@Instantiable\(type.isMocked ? "(generateMock: true)" : type.isDeclaredToFulfillIt ? "(fulfillingAdditionalTypes: [\(type.conformsTo).self])" : "")
			public final class \(type.name): Instantiable, \(type.conformsTo) {
			    public init(\(parameters)) {
			\(labeledTypes.map { "        self.\($0.label) = \($0.label)\n" }.joined())        \(type.takesName ? "self.name = name" : "name = \"\(name)\"")
			    }
			\(type.takesName ? "" : "    init(named name: String) {\n        self.name = name\n    }\n")\(properties.map { "    @Instantiated\($0.fulfilledByType.map { "(fulfilledByType: \"\($0)\")" } ?? "") let \($0.label): \($0.type)\n" }.joined())\(received.map { "    @Received(onlyIfAvailable: true) let \($0.label): \($0.type)\n" }.joined())    public let name: String
			    public func built(_ label: String) -> any Node {
			        switch label {
			\(properties.map { "        case \"\($0.label)\": \($0.label)\($0.type.contains("Instantiator<") ? ".instantiate()" : "")\n" }.joined())        default: fatalError(label)
			        }
			    }
			}
			"""
		}
		return (protocols + declarations).joined(separator: "\n\n")
	}

	private static func gatewayProgram(reversesProperties: Bool) -> String {
		let overrides = [#"gateway: gateway("A")"#, #"provingBuilder: gateway("B")"#]
		return """
		func gateway(_ name: String) -> Gateway.SafeDIMockConfiguration {
		    .init(panelBuilder: .init(name: name + " panel"), name: name)
		}
		let root = Root.mock(safeDIOverrides: .init(atlasBuilder: .init(\((reversesProperties ? overrides.reversed() : overrides).joined(separator: ", ")), name: "atlas X")))
		"""
	}

	private static func visitProgram(tokenBuildsVisitAsProtocol: Bool, reversesProperties: Bool) -> String {
		func joined(_ overrides: [String]) -> String {
			(reversesProperties ? overrides.reversed() : overrides).joined(separator: ", ")
		}
		let visits = [#"tokenVisit: visit("T")"#] + (tokenBuildsVisitAsProtocol ? [#"anyVisit: visit("A")"#] : [])
		return """
		func visit(_ name: String) -> Visit.SafeDIMockConfiguration {
		    .init(leaf: { Leaf(named: name + " leaf") }, name: name)
		}
		let root = Root.mock(safeDIOverrides: .init(cacheBuilder: .init(\(joined([#"token: .init(\#(joined(visits)), name: "token X")"#, #"zone: .init(name: "zone X")"#])), name: "cache X")))
		"""
	}

	/// `program`, which makes `root` from the mock of `Root`, once for each of `mockedTypes`, with a `root` that builds each
	/// type’s mock under its name in lowercase.
	private static func program(running program: String, forMocks mockedTypes: [String]) -> String {
		let functions = mockedTypes.map { mockedType in
			"func make\(mockedType)() -> any Node {\n\(program.replacingOccurrences(of: "Root.mock(", with: "\(mockedType).mock("))\nreturn root\n}"
		}
		return """
		\(functions.joined(separator: "\n"))
		struct Mocks: Node {
		    let name = "mocks"
		    func built(_ label: String) -> any Node {
		        switch label {
		\(mockedTypes.map { "        case \"\($0.lowercased())\": make\($0)()\n" }.joined())        default: fatalError(label)
		        }
		    }
		}
		let root = Mocks()
		"""
	}

	/// Generates `fixture`’s code, compiles it with `program`, the start of a `main.swift` that makes `root`, runs it, and
	/// expects the name of the type at the path of each line of `expected` to be the one `expected` gives.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectPrint(of fixture: String, running program: String, printed expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let fixtureFiles = ["Types.swift": fixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles, sourceLocation: sourceLocation)),
			running: """
			\(program)
			for path in \(expected.split(separator: "\n").compactMap { $0.components(separatedBy: " = ").first }) {
			    print(path, "=", path.split(separator: ".").reduce(root as any Node) { $0.built(String($1)) }.name)
			}
			""",
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == expected + "\n", sourceLocation: sourceLocation)
	}
}
