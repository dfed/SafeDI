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

/// The comparison of each mock world's answers joined from its top graph and the mock worlds' columns
/// (`MockWorldJoin`) with the answers of its world built whole, handed to `comparesWorldBuiltWhole`, which only a test
/// sets: a run that sets none builds no world for it and compares nothing. The report is made once per module, before
/// any root decides, where the module built the mock worlds' graph (`MockWorldsGraph`).
public enum MockWorldColumnsObservation {
	@TaskLocal public static var comparesWorldBuiltWhole: TaskLocalFunction<@Sendable (MockWorldColumnsReport) -> Void>?

	/// What a mock root's promotion decides that its decision reads, by mocked type.
	struct ComparedRoot: Sendable {
		let instantiable: Instantiable
		/// What the root binds of what its trees receive (`PromotedMockRoot.allReceived`), which spells its inputs.
		let received: Set<Property>
	}

	/// The report over the worlds of `graph`, each compared where `comparedRoots` holds its root's promotion, joined from
	/// the columns the module folded once. The worlds built whole are built here, and their work is no step of the run's
	/// (`GenerationWork`). Whether a world's calls that fill builders need no tree is compared wherever the join answers
	/// (`MockWorldJoin.filledCallsNeedNoTree(answeredByCall:callParts:capturesClearedByFold:)`), for every world, a root that never asks included; the
	/// world built whole answers for `callerModule`, the module that makes the calls.
	static func report(of graph: MockWorldsGraph, comparedRoots: [TypeDescription: ComparedRoot], callerModule: ModuleIdentity, compilesGeneratedMocks: Bool) -> MockWorldColumnsReport {
		var differences = [String]()
		var worldsCompared = 0
		for world in graph.worlds {
			guard let root = comparedRoots[world.mockedType], let join = graph.join(ofMockedType: world.mockedType) else { continue }
			worldsCompared += 1
			let name = world.mockedType.asSource
			GenerationWork.$observer.withValueInItsOwnFrame(nil) {
				var recordFacts = TypeFactsRecordFacts.ByRecord()
				let whole = UnbuiltMockRoot.worldBuiltWhole(of: world.root, recordFacts: &recordFacts)
				differences += difference(of: name, "inputs", joined: lines(of: MockTreeNamesFromWorld.rootInputs(ofWorld: join.topGraph, spelledAs: root.received)), builtWhole: lines(of: MockTreeNamesFromWorld.rootInputs(ofWorld: whole, spelledAs: root.received)))
				differences += difference(
					of: name,
					"erased instantiator forwarding other properties",
					joined: ["\(join.holdsErasedInstantiatorForwardingOtherProperties)"],
					builtWhole: ["\(MockWorldsSharedColumns.holdsErasedInstantiatorForwardingOtherProperties(inWorld: whole, declaredTypeNames: graph.columns.declaredTypeNames))"],
				)
				if let joinedAnswer = join.filledCallsNeedNoTree(answeredByCall: graph.filledCallsFindingNothing, callParts: graph.callParts, capturesClearedByFold: false) {
					differences += difference(
						of: name,
						"filled calls need no tree",
						joined: ["\(joinedAnswer)"],
						builtWhole: ["\(whole.filledCallsNeedNoTree(answeredByCall: graph.filledCallsFindingNothing, callParts: graph.callParts, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks))"],
					)
				}
				differences += difference(of: name, "root level nodes", joined: MockLowering.rootLevelNodes(ofWorld: join.topGraph).map { "\($0)" }, builtWhole: MockLowering.rootLevelNodes(ofWorld: whole).map { "\($0)" })
				differences += difference(
					of: name,
					"loop members bound nowhere",
					joined: UnbuiltMockRoot.loopMembersBoundNowhere(of: root.instantiable, inWorld: join.topGraph).map(\.asSource).sorted(),
					builtWhole: UnbuiltMockRoot.loopMembersBoundNowhere(of: root.instantiable, inWorld: whole).map(\.asSource).sorted(),
				)
			}
		}
		return MockWorldColumnsReport(worldsCompared: worldsCompared, differences: differences.sorted())
	}

	/// A root's inputs as lines of text, a field each, or `unspelled` where a received property has no spelling.
	private static func lines(of inputs: (inputs: MockRootParameterInputs, childrenInBuildOrder: [Property], loopsOfChildren: [Int32], inlinePositionsOfChildren: [Int32])) -> [String] {
		func sorted(_ properties: Set<Property>) -> String {
			properties.map(\.asSource).sorted().joined(separator: ", ")
		}
		let root = inputs.inputs
		return [
			"receivedProperties: \(sorted(root.receivedProperties))",
			"requiredReceivedProperties: \(sorted(root.requiredReceivedProperties))",
			"onlyIfAvailableUnwrappedReceivedProperties: \(sorted(root.onlyIfAvailableUnwrappedReceivedProperties))",
			"typesDeclaredEscaping: \(root.typesDeclaredEscaping.map(\.asSource).sorted().joined(separator: ", "))",
			"propertiesToDeclare: \(sorted(root.propertiesToDeclare))",
			"receivedOnlyByPublicMockCalls: \(sorted(root.receivedOnlyByPublicMockCalls))",
			"passedByPublicMockCalls: \(sorted(root.passedByPublicMockCalls))",
			"passedByPublicMockCallLabelsReadInsideSendableFunctions: \(root.passedByPublicMockCallLabelsReadInsideSendableFunctions.sorted().joined(separator: ", "))",
			"mockBuilders: \(root.mockBuilders == nil ? "none" : "some")",
			"childrenInBuildOrder: \(inputs.childrenInBuildOrder.map(\.asSource).joined(separator: ", "))",
			"loopsOfChildren: \(inputs.loopsOfChildren.map(String.init).joined(separator: ", "))",
			"inlinePositionsOfChildren: \(inputs.inlinePositionsOfChildren.map(String.init).joined(separator: ", "))",
		]
	}

	/// The one difference of `kind` for the root `name`, where the lines differ; otherwise none. The text is spelled only
	/// for a difference, which a passing run never has.
	private static func difference(of name: String, _ kind: String, joined: [String], builtWhole: [String]) -> [String] {
		joined == builtWhole ? [] : ["\(name): \(kind) joined \(joined) built whole \(builtWhole)"]
	}
}

/// One module's comparison (`MockWorldColumnsObservation`).
public struct MockWorldColumnsReport: Sendable {
	/// How many worlds were compared.
	public let worldsCompared: Int
	/// Every way a joined answer differs from the world built whole's, sorted.
	public let differences: [String]
}
