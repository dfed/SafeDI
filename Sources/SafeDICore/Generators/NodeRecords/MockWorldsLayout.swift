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

extension MockWorldsSharing {
	/// Which worlds take rows (`MockWorldsRows`), by world: every world in `start`, every world that is no candidate, and
	/// each candidate left without its own home. A candidate is a world whose root is one call of its own type's home
	/// wherever the module gives that type one it may call (`MockLowering.mayBeOneCallOfOwnHome(_:of:names:sendableConfigurationTypeNames:)`),
	/// so its world needs no rows of its own. `adding` walks the worlds it is handed, once each, into `state`, and
	/// `ownHomes` says, of the candidates still left out, which have their own home under the worlds walked so far. Each
	/// round adds every candidate left without one, all together in world order, until a round adds none.
	///
	/// The loop computes S(n+1) = S(n) plus the candidates with no own home under S(n), and ends at the least set that
	/// holds `start` and every candidate without a home, whatever the order of the roots. A type that has a row can only
	/// lose its home as worlds are added (a world takes an existing row or adds one, and a type has a home only with one
	/// row); a type's first row can give one, but a candidate that is left out always has a row, else it was added, so a
	/// first row never lands on a candidate left out. So a candidate with no home under S(n) has none under any set
	/// that holds S(n), and every such set that is final holds every S(n).
	static func worldsLaidOut<State>(startingFrom start: [Bool], isCandidate: [Bool], state: inout State, adding: (inout State, [Int]) async -> Void, ownHomes: (inout State, [Int]) -> [Bool]) async -> [Bool] {
		var isLaidOut = zip(start, isCandidate).map { $0 || !$1 }
		var added = isLaidOut.indices.filter { isLaidOut[$0] }
		repeat {
			await adding(&state, added)
			let leftOut = isLaidOut.indices.filter { !isLaidOut[$0] }
			added = zip(leftOut, leftOut.isEmpty ? [] : ownHomes(&state, leftOut)).filter { !$0.1 }.map(\.0)
			for world in added {
				isLaidOut[world] = true
			}
		} while !added.isEmpty
		return isLaidOut
	}

	/// Of `leftOut`, worlds of `worlds`, whether each has its own home under `rows`: its mocked type has exactly one row the
	/// module's homes decide a home for (`homeDecisions(rows:shared:indexByMockedType:isDeclaredInModule:)`, the count
	/// `MockHomes` keeps a home by), its root may call that home (`MockLowering.mayCallOwnHome(capturing:takesOnlyItsConfiguration:homeAttributes:of:)`),
	/// and the home's row gives the root's surface (`MockWorldsConfigurationRecords.ownHomeSurface(ofRow:)`). Whether the
	/// pass of rows spells the home's text is not asked here: `MockHomes` decides it over the final rows, and a root whose
	/// home it does not spell is lowered from its world built whole (`cleanWorld(ofMockedType:homes:)`).
	static func ownHomes(of leftOut: [Int], rows: MockWorldsRows, worlds: [World], shared: MockWorldsSharedGraph, indexByMockedType: [TypeDescription: Int], isDeclaredInModule: (Instantiable) -> Bool) -> [Bool] {
		let decisions = homeDecisions(rows: rows, shared: shared, indexByMockedType: indexByMockedType, isDeclaredInModule: isDeclaredInModule)
		var homeRowsByType = [TypeDescription: [Int32]]()
		for (row, decision) in decisions.enumerated() {
			if case let .home(home) = decision {
				homeRowsByType[home.type, default: []].append(Int32(row))
			}
		}
		let configurations = MockWorldsConfigurationRecords(rows: rows)
		return leftOut.map { world in
			guard let instantiable = worlds[world].level?.instantiable, let homeRows = homeRowsByType[instantiable.concreteInstantiable], homeRows.count == 1, let homeRow = homeRows.first, case let .home(home) = decisions[Int(homeRow)] else { return false }
			return MockLowering.mayCallOwnHome(capturing: home.capturedParameters.count, takesOnlyItsConfiguration: home.ownParameters.map(\.label) == [ReservedName.mockOverridesParameterName], homeAttributes: home.mockAttributes, of: instantiable) && configurations.ownHomeSurface(ofRow: homeRow) != nil
		}
	}

	/// What a test reads of which worlds took rows, where it observes them (`MockWorldsLayoutObservation`), with the
	/// oracle's differences: the rows the loop made against the rows of one pass over the worlds it laid out, and each world
	/// left out against its own home under that pass and against `homes`, the homes the module's pass of rows spells.
	func layoutReport(isDeclaredInModule: (Instantiable) -> Bool, homes: MockHomes?) -> MockWorldsLayoutReport {
		var builder = MockWorldsRows.Builder(shared: shared, namesByWorld: worlds.map { $0.names?.names }, rootBindingsByWorld: rootBindingsByWorld)
		let laidOut = isLaidOut.indices.filter { isLaidOut[$0] }
		let leftOut = isLaidOut.indices.filter { !isLaidOut[$0] }
		builder.addWorlds(laidOut)
		let onePass = builder.finished()
		var differences = Self.rowsDescription(of: onePass) == Self.rowsDescription(of: rows) ? [] : ["the loop’s rows differ from one pass’s over the worlds it laid out"]
		let ownHomes = Self.ownHomes(of: leftOut, rows: onePass, worlds: worlds, shared: shared, indexByMockedType: indexByMockedType, isDeclaredInModule: isDeclaredInModule)
		differences += zip(leftOut, ownHomes).filter { !$0.1 }.map { "\(worlds[$0.0].mockedType.asSource) is left out with no home of its own under one pass" }
		differences += leftOut.filter { homes?.homeByType[worlds[$0].mockedType] == nil }.map { "\(worlds[$0].mockedType.asSource) is left out with no home the pass of rows spells" }
		// The facts' candidacy against the names': a candidate the names make no one call of its own home fails, and so does a
		// root the facts lay out that the names make one, but for a promotion that binds a value, laid out by ruling.
		// A root whose top graph refused it for calling a declaration its world builds whole (`.callsBuiltWhole`), a reason
		// a root left out of the rows does not have, is listed, not failed: the rows graph's candidacy does not ask it.
		let fromTopGraphs = candidacyOracle?.fromTopGraphs ?? []
		let callsBuiltWhole = fromTopGraphs.indices.filter { fromTopGraphs[$0] == .laidOut(.callsBuiltWhole) && candidacyOracle?.fromFacts[$0] == .candidate }
		let candidacies = candidacyOracle.map { Array(zip($0.fromFacts, $0.fromNames).enumerated()) } ?? []
		// Asked of every root once, before the filters below, which each ask it of only some roots.
		let refusedForWantOfFact = (candidacyOracle?.fromFacts ?? []).map { $0?.isWantOfFact == true }
		differences += candidacies.filter { $0.element.0 == .candidate && !$0.element.1 && !callsBuiltWhole.contains($0.offset) }.map { "\(worlds[$0.offset].mockedType.asSource) is a candidate from facts that its names make no one call of its own home" }
		differences += candidacies.filter { $0.element.1 && $0.element.0 != .candidate && $0.element.0 != .laidOut(.promotedCapture) && !refusedForWantOfFact[$0.offset] }.map { "\(worlds[$0.offset].mockedType.asSource) is laid out from facts (\($0.element.0.map { "\($0)" } ?? "none")) that its names make one call of its own home" }
		// The rows graph's candidacy against the top graph's: a candidate the top graph refused fails but where it is listed,
		// and a root the rows graph lays out that the top graph made a candidate fails but for a refusal for want of a fact.
		let againstTopGraphs = candidacyOracle.map { Array(zip($0.fromFacts, $0.fromTopGraphs).enumerated()) } ?? []
		differences += againstTopGraphs.filter { $0.element.0 == .candidate && $0.element.1 != .candidate && !callsBuiltWhole.contains($0.offset) }.map { "\(worlds[$0.offset].mockedType.asSource) is a candidate from the rows graph that its top graph lays out (\($0.element.1.map { "\($0)" } ?? "none"))" }
		differences += againstTopGraphs.filter { $0.element.1 == .candidate && $0.element.0 != .candidate && !refusedForWantOfFact[$0.offset] }.map { "\(worlds[$0.offset].mockedType.asSource) is laid out from the rows graph (\($0.element.0.map { "\($0)" } ?? "none")) that its top graph makes a candidate" }
		return MockWorldsLayoutReport(
			worldsLeftOut: leftOut.map { worlds[$0].mockedType.asSource },
			rounds: layoutRounds.map { $0.map { worlds[$0].mockedType.asSource } },
			differences: differences,
			candidatesCallingBuiltWhole: callsBuiltWhole.map { worlds[$0].mockedType.asSource },
		)
	}

	/// The rows of `rows` as the oracle compares them: each row's variant, callees and record's presence, and the rows each
	/// world takes, in the order its walk gave them (each row names its variant), never a dictionary's printed order.
	private static func rowsDescription(of rows: MockWorldsRows) -> [String] {
		var description = rows.rows.enumerated().map { id, row in
			let content = switch row.content {
			case .success: "record"
			case let .failure(error): error.reason.description
			}
			return "\(id) \(row.sharedVariant) \(row.callees) \(content) \(row.namesLog.map(\.answer))"
		}
		description += rows.rowOfVariantByWorld.map { "\($0.rows)" }
		return description
	}
}

/// Which mock worlds took rows (`MockWorldsSharing.worldsLaidOut(startingFrom:isCandidate:state:adding:ownHomes:)`).
public struct MockWorldsLayoutReport: Equatable, Sendable {
	/// The mocked types whose worlds took no rows, in the order of the worlds.
	public let worldsLeftOut: [String]
	/// The mocked types each round walked, the first round's those that must be laid out.
	public let rounds: [[String]]
	/// How the loop's result differs from one pass over its final set, or where a world left out has no home under it.
	public let differences: [String]
	/// The mocked types the rows graph makes candidates that their top graphs laid out for calling a declaration their
	/// worlds build whole (`MockWorldsCandidacy.laidOut(.callsBuiltWhole)`), in the order of the worlds: listed, since a
	/// root left out of the rows has no such reason, and held to the comparison with its world built whole.
	public let candidatesCallingBuiltWhole: [String]

	public init(worldsLeftOut: [String], rounds: [[String]], differences: [String], candidatesCallingBuiltWhole: [String] = []) {
		self.worldsLeftOut = worldsLeftOut
		self.rounds = rounds
		self.differences = differences
		self.candidatesCallingBuiltWhole = candidatesCallingBuiltWhole
	}
}

/// Only a test sets it.
public enum MockWorldsLayoutObservation {
	/// Handed the module's layout of mock worlds after the mock worlds' pre-pass, where it runs.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (MockWorldsLayoutReport) -> Void>?
	/// Whether every world takes rows, as before any world was left out, so that a test can compare a module's mocks with
	/// and without worlds left out. Off unless a test turns it on.
	@TaskLocal public static var laysOutEveryWorld = false
}

extension MockWorldsSharing {
	/// Where `sharing` leaves some world out of the rows, the pre-pass made with every world laid out and its pass of rows,
	/// from which the clean lowering's oracle lays out a root left out without homes, as the module did before any world
	/// was left out: no work of generation's.
	static func everyWorldLaidOut(of sharing: MockWorldsSharing?, graphs: MockWorldsGraph?, actorScan: TypeFactsActorFold?) async -> (sharing: MockWorldsSharing, prelaidRows: PrelaidRows?)? {
		guard let sharing, sharing.isLaidOut.contains(false), let graphs, let actorScan else { return nil }
		return await GenerationWork.$observer.withValue(nil) {
			let everyWorld = await MockWorldsSharing(graphs: graphs, worlds: sharing.worlds, actorScan: actorScan, namingLater: sharing.namingLater)
			return (sharing: everyWorld, prelaidRows: TypeKeyBody.modulePassOfRows(everyWorld.prelaidRowInputs()))
		}
	}
}

extension MockLowering {
	/// Whether the mock of `instantiable`, whose tree `root` leaves unbuilt and which is named `names`, is one call of its
	/// own type's home wherever the module's rows give that type a home it may call (`mayCallOwnHome(capturing:takesOnlyItsConfiguration:homeAttributes:of:)`) and its
	/// world's actor fold reads no field of a configuration of the `Sendable` form beneath an actor: its `mock()` takes and
	/// binds nothing beside its overrides (`NodeRecords`' own-home statements). What the root's lowering reads to call its
	/// home and what the mock worlds' pre-pass reads to leave the root's world out of the rows
	/// (`MockWorldsSharing.worldsLaidOut(startingFrom:isCandidate:adding:)`), so the two never disagree; read from the
	/// root's signature and names alone, with no world.
	static func mayBeOneCallOfOwnHome(_ root: UnbuiltMockRoot, of instantiable: Instantiable, names: UnbuiltMockRootNames, sendableConfigurationTypeNames: Set<String>) -> Bool {
		let signature = root.signature
		// A type with no dependencies and no default-valued parameter is one call of its construction, never of a home.
		guard !(instantiable.dependencies.isEmpty && (instantiable.mockInitializer ?? instantiable.initializer)?.arguments.contains(where: \.hasDefaultValue) == false),
		      signature.parameters.isEmpty, signature.onlyIfAvailableOverrides.isEmpty, signature.lazilyInstantiatedBindings.isEmpty, signature.placeOnlyBuilderDeclarations.isEmpty, signature.filledCallBuilderDeclarations.isEmpty,
		      !sendableConfigurationTypeNames.contains(instantiable.concreteInstantiable.asSource)
		else { return false }
		let nodeProperties = MockLowering.nodeProperties(of: root.rootLevelNodes)
		guard MockLowering.rootUnavailableProperties(of: instantiable, signature: signature, nodeProperties: nodeProperties, receivesPassedNil: root.worldRoot.receivesPassedNil).isEmpty else { return false }
		let bindings = MockLowering.rootBindings(of: names.levelNames, instantiable: instantiable, signature: signature, nodeProperties: nodeProperties, bodyIndent: "\(ScopeGenerator.standardIndent)\(ScopeGenerator.standardIndent)")
		return MockLowering.bindsOnlyNodes(besideNames: MockLowering.bindsOnlyNodesBesideNames(of: instantiable, signature: signature, inlinePlacesReadNoBuilder: true, bindsSendableFilledCallBuilderApart: false), bindings: bindings) && bindings.receiverBindingLines.isEmpty
	}

	/// Whether the mock of `instantiable` may call its own type's home, which captures `capturedCount` labels and spells
	/// `homeAttributes`: the home takes nothing it captures, its row's function takes its configuration and nothing else of
	/// its own (`takesOnlyItsConfiguration`; a row laid out where a type above passes it values takes those too, which the
	/// call would hand nothing for), and the two spell attributes a call between them allows
	/// (`MockHomes.may(callFromAttributes:homeAttributes:)`).
	static func mayCallOwnHome(capturing capturedCount: Int, takesOnlyItsConfiguration: Bool, homeAttributes: String, of instantiable: Instantiable) -> Bool {
		capturedCount == 0 && takesOnlyItsConfiguration && MockHomes.may(callFromAttributes: instantiable.mockAttributes, homeAttributes: homeAttributes)
	}
}
