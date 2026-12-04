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

extension TypeFactsGraph {
	/// Whether no check of the tree of this world's root needs it for the calls of other modules' public mocks that fill
	/// builders (`MockRootTreeChecks.asksWorldForFills`): the world answers its fills' findings and finds none
	/// (`FillFindingsFromFacts.answer(in:beneath:callerModule:compilesGeneratedMocks:)`); where a declaration of it is on a
	/// cycle, it holds no label a cycle's function could not pass (`mayHoldUnpassableCycleLabel`, which reads a fill's
	/// subtree along the fill's edge), so the tree's check of cycle labels, which the root's records leave out where no
	/// scope outside a fill declares a label its scopes receive in two forms (`MockRootTreeChecks`), finds nothing a fill's
	/// receives add; where a declaration of it, a fill's tree's included, is held in or receives a `Sendable` wrapper, no
	/// `@Sendable` function captures a wrapper that is not `Sendable` (`DeclarationsAnsweringReads`, which reads a fill's
	/// tree along the fill's edge and resolves a read nothing in the world declares by what `mock()` binds, `boundLabels`),
	/// so the tree's capture check finds nothing, a call that takes a `@Sendable` builder included, whose fill's edge opens a
	/// `@Sendable` function; and every fill built in a `@Sendable` function is one whose edge opens it. A world that declines
	/// its findings, or holds any of these, keeps its tree.
	///
	/// `answeredByCall` holds what the module answered once of a call's fills, by the call's key
	/// (`filledCallFindsNothing(_:callerModule:compilesGeneratedMocks:)`, `MockWorldsGraph.filledCallsFindingNothing`).
	/// Where it answers every call of this world that passes fills and is in no fill, and each call that passes fills is
	/// reached on one route, those answers stand for the world's, which then judges no fill again: the work is the world's
	/// declarations, never its fills' trees. Any other world answers for itself.
	func filledCallsNeedNoTree(answeredByCall: [PublicMockCallKey: Bool], callParts: MockWorldsCallParts, boundLabels: Set<String>, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool) -> Bool {
		var callsPassingFills = [DeclarationID]()
		var holdsCycle = false
		var holdsSendableWrapper = false
		for declaration in 0..<Int32(declarationCount) {
			if MockWorldsSharedColumns.holdsSendableWrapper(declaration, in: self) {
				holdsSendableWrapper = true
			}
			if graph.isOnCycle(Int(declaration)) {
				holdsCycle = true
			}
			if edges(from: declaration).contains(where: { construction(of: $0) == .fill }) {
				callsPassingFills.append(declaration)
			}
		}
		GenerationWork.record(declarationCount, by: .answeringFilledCalls)
		// A world on a cycle keeps its tree only where a label its cycles' functions receive may be unpassable, which the
		// tree's check then reports. A world on no cycle is not asked, so a fill's receive on a cycle the tree closes only
		// through twins, which the world sees as no cycle, is left to the records, as the joined answer leaves it
		// (`MockWorldJoin.filledCallsNeedNoTree(answeredByCall:)`), which reads no twin beneath a frontier: a known gap.
		guard !holdsCycle || !mayHoldUnpassableCycleLabel else { return false }
		// A fill the world's capture check does not read as a `@Sendable` function, since its edge opens none, keeps its
		// tree, whose capture walk judges it: one made `@Sendable` only where a `@Sendable` function that does not enclose
		// it refers to it (`TypeFactsFillSendability`).
		guard !fills.contains(where: { $0.buildsInSendableFunction && !edgeFacts[Int($0.edge)].opens.isSendable }) else { return false }
		// A world with a `Sendable` wrapper, or a call taking a `@Sendable` builder, whose fills its edges open in a
		// `@Sendable` function, keeps its tree only where a `@Sendable` function captures a wrapper that is not `Sendable`,
		// which the tree's check then reports.
		guard !holdsSendableWrapper || !DeclarationsAnsweringReads(world: self, mockRoot: DeclarationsAnsweringReads.MockRoot(boundLabels: boundLabels, wrapperParameters: []), countingWorkAs: .answeringFilledCalls).sendableFunctionCapturesWrapper else { return false }
		if !answeredByCall.isEmpty {
			let routeCounts = FillFacts.routeCounts(in: self)
			var everyCallIsAnswered = true
			for call in callsPassingFills {
				guard routeCounts[Int(call)] <= 1 else { return false }
				guard !FillInnerScopes.isInsideFill(call, in: self) else { continue }
				guard let key = callParts.key(ofCallOf: scope(of: call)), let findsNothing = answeredByCall[key] else {
					everyCallIsAnswered = false
					break
				}
				guard findsNothing else { return false }
			}
			guard !everyCallIsAnswered else { return true }
		}
		// A world that declines its findings keeps its tree.
		guard case let .findings(findings, work) = FillFindingsFromFacts.answer(in: self, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks) else { return false }
		GenerationWork.record(work, by: .answeringFilledCalls)
		return findings.isEmpty
	}

	/// Whether the fills of `call`, a call of this world in no fill, and of every call in their trees have no finding the
	/// tree's check of fills would report, read of nothing above the call, so that the answer stands for every world that
	/// makes a call of the same key (`PublicMockCallKey`); `nil` where a fill binds a declaration from an argument of the
	/// call's caller, whose answer is each caller's own.
	func filledCallFindsNothing(_ call: DeclarationID, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool) -> Bool? {
		var calls = [call]
		var visited = Set(calls)
		var pending = edges(from: call).filter { construction(of: $0) == .fill }
		while let declaration = pending.popLast() {
			guard visited.insert(declaration).inserted else { continue }
			let targets = edges(from: declaration)
			if targets.contains(where: { construction(of: $0) == .fill }) {
				calls.append(declaration)
			}
			pending.append(contentsOf: targets)
		}
		for judged in calls {
			for case let .fill(hole, _, _) in scope(of: judged).holeArguments where hole.uncarriedDeclarations.contains(where: \.isBoundFromCallersArgument) {
				return nil
			}
		}
		// A call the world declines to judge keeps the tree of every root that makes it.
		guard case let .findings(findings, work) = FillFindingsFromFacts.answer(in: self, beneath: call, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks) else { return false }
		GenerationWork.record(visited.count + work, by: .answeringFilledCalls)
		return findings.isEmpty
	}
}
