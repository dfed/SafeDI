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

/// Which of the two questions a mock root's scopes ask its world (`MockRootTreeChecks`) the root's world cannot answer
/// yes to, decided from facts of the declarations it reaches before its world is built: whether a `@Sendable` function
/// of the world reads, from outside it, a wrapper that is not `Sendable` (`DeclarationsAnsweringReads`), and whether the
/// world may hold a label no one parameter of a cycle's function can pass (`TypeFactsGraph.mayHoldUnpassableCycleLabel`).
/// A question it clears is answered no, and a root both of whose asked questions it clears builds no world for them
/// (`DependencyTreeGenerator.worldAnswers(of:boundProperties:instancesReadThroughWrapperParameters:fold:)`); the world
/// answers every question it leaves open, so the answers are the world's wherever the fold is sound.
///
/// Each declaration's summary is a fact of the graph beneath it, the same whichever root reaches it first, folded once
/// per declaration for the module, children before parents, over the declarations' own edges
/// (`TypeFactsDeclaration.edges`), the walk a world's graph takes, as strongly connected components (Tarjan's), whose
/// members' summaries are folded to a fixed point. Only the root's own level reads what the root is handed. So a root's
/// answer never depends on the order the roots are asked in.
///
/// Two steps are left for once the module's facts have IDs of their own (the facts core's split): the summaries' label
/// sets become label IDs with a row of bits per declaration for each set, and this file joins the folds whose models
/// `SourceRuleTests` holds to IDs (`typeFactsFoldModelName`); and the fold moves into the module's set of facts, which
/// folds every mock root's declarations once before any root is lowered, so that the memo is never filled on a root's
/// ask. Until then, the memo is filled in the driver's serial loop over the roots, as each root is promoted, which is
/// where its world's root is made; the answers do not depend on the order.
///
/// The summary keeps each capture the generator tree's check finds, never fewer, which the compile checks of every test's
/// generated mocks hold it to, and judges each read as the world's check does, so that it clears a root's question wherever the world answers no, and no world is built for it:
/// - the labels the declaration's subtree reads from above it, each with every receive of it (its property, and whether
///   it reads it only if available). A declaration that declares a label hides it from above, as a world's binding
///   does, whichever edge the read comes through; a loop's rebinding, which hides more, is not read, so more reads reach
///   above.
/// - of those, the labels a `@Sendable` function opened beneath the declaration reads from outside it, which the
///   nearest declaration of the label above the function answers. A receive captures a wrapper where that declaration's
///   scope makes no `Sendable` declaration of the label that provides its form and one that is not `Sendable` does, or
///   where none provides it and the receive is such a wrapper, which `mock()` is handed
///   (`DeclarationsAnsweringReads.readsNonSendableWrapper(receiving:among:)`). A receive only if available of the label
///   the declaration builds along the edge the read comes through is passed `nil` and captures nothing
///   (`DeclarationsAnsweringReads.isPassedNil`). A receive only if available that a required receive pins
///   (`MockReceivesPassedNil`) is not judged, as the world does not judge it: it only takes a capture away.
/// - every read a declaration answers so, carried to the root as well: a world answers none for a read only if available
///   on the mock channel, and for a read of a label its scope binds only after the edge the read comes through, and
///   the world's check judges a read nothing answers by what the mock root binds.
/// - whether the subtree holds what the fold does not read: a hole, a call of a seam, or a call place; and whether it holds anything `Sendable` (a declaration held in or receiving a
///   `Sendable` wrapper, a call with a `@Sendable` builder, a seam's parameter deferred `@Sendable`). The world answers
///   the capture question of a root whose subtree holds both; where it holds nothing `Sendable`, no function of the world
///   is `@Sendable`, and the question is cleared.
/// - whether the subtree holds a declaration on a cycle, or one that may be a twin (a property cycle validation sees as
///   another, one erased to its concrete existential, or an unavailable dependency, whose record each declaring scope
///   makes): the world answers whether such a root may hold an unpassable cycle label.
///
/// Linear in the declarations the roots reach, their edges and the labels each subtree reads from above. It holds a
/// summary per declaration for as long as its owner, the module's mock generation (`generateMockCode`), keeps it, which
/// drops it when it returns.
struct TypeFactsWorldAnswersFold {
	init() {}

	/// The fields of the places of the calls the module's mock roots' worlds hold, which each root's capture fold reads
	/// (`WorldCaptureFold.CallPlaces`): found once for the module, not once per root.
	var callPlaces = WorldCaptureFold.CallPlaces()

	/// Which of a mock root's questions its world cannot answer yes to.
	struct Clearance: Equatable, Sendable {
		/// Whether no `@Sendable` function of the world can read, from outside it, a wrapper that is not `Sendable`.
		let clearsSendableCapture: Bool
		/// Whether the world holds no declaration on a cycle and no twin, so no unpassable cycle label.
		let clearsCycleLabel: Bool
	}

	/// The clearance of the mock root's world `root` roots, whose `mock()` binds what `mockRoot` holds above it.
	mutating func clearance(ofMockRootRootedAt root: ConstructionScope, handed mockRoot: DeclarationsAnsweringReads.MockRoot) -> Clearance {
		let rootDeclaration = TypeFactsDeclaration(scope: root, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false)
		let own = Own(of: rootDeclaration)
		var targets = [(opensSendableFunction: Bool, isFill: Bool, builtLabel: String?, summary: Summary)]()
		for edge in rootDeclaration.edges {
			targets.append((opensSendableFunction: Self.opensSendableFunction(edge), isFill: edge.filledHole != nil, builtLabel: Self.labelStillBeingBuilt(by: edge), summary: summary(of: edge.target)))
		}
		let summary = Self.summary(of: own, beside: targets)
		// What the root's level leaves unanswered is read where nothing in the world binds it, and what a declaration beneath
		// answers may be answered by none: both are judged by what the mock root binds.
		let wrapperParametersByLabel = Dictionary(grouping: mockRoot.wrapperParameters, by: \.property.label)
		let readsJudgedAtRoot = summary.readsInsideSendableFunction.merging(summary.readsAnsweredAtRootToo) { $0.union($1) }
		let mayCapture = summary.mayCapture || readsJudgedAtRoot.contains { label, receives in
			if let declarations = own.declarationsByLabel[label] {
				return receives.contains { Self.capturesWrapper(receiving: $0.property, among: declarations) }
			} else {
				let wrapperParameters = wrapperParametersByLabel[label] ?? []
				// A label nothing binds is passed `nil`.
				return (!wrapperParameters.isEmpty || mockRoot.boundLabels.contains(label))
					&& receives.contains { Self.capturesWrapper(receiving: $0.property, among: wrapperParameters) }
			}
		}
		return Clearance(
			// What the fold does not read is cleared only where nothing of the world is `Sendable`: no function of it is then
			// `@Sendable`, and none captures.
			clearsSendableCapture: !(summary.holdsWhatTheFoldDoesNotRead && summary.holdsSendableWrapper) && !mayCapture,
			// A label no one parameter can pass needs a cycle around its declaration, which the fold sees through every edge,
			// a fill's included, so what it does not read leaves this question to it.
			clearsCycleLabel: !summary.mayHoldCycleOrTwin,
		)
	}

	/// What a declaration's subtree shows of the two questions, from above it.
	private struct Summary: Equatable {
		var holdsWhatTheFoldDoesNotRead: Bool
		/// Whether the subtree holds a declaration held in or receiving a `Sendable` wrapper, a call of another module's
		/// public mock with a `@Sendable` builder, or a call of a seam that defers a parameter `@Sendable`: where it holds
		/// none, no function of it is `@Sendable`.
		var holdsSendableWrapper: Bool
		var mayCapture: Bool
		var mayHoldCycleOrTwin: Bool
		/// Each label the subtree reads from above the declaration, with each receive of it.
		var readsFromAbove: [String: Set<Receive>]
		/// Of `readsFromAbove`, each a `@Sendable` function opened beneath the declaration reads from outside it.
		var readsInsideSendableFunction: [String: Set<Receive>]
		/// Each read inside a `@Sendable` function that a declaration of the subtree answers, which the world may answer by
		/// none instead, so the root judges it too.
		var readsAnsweredAtRootToo: [String: Set<Receive>]
	}

	/// A receive of a label from above: the property it reads, and whether it reads it only if available, which a
	/// declaration still being built around it passes `nil` (`DeclarationsAnsweringReads.isPassedNil`).
	private struct Receive: Hashable {
		let property: Property
		let isOnlyIfAvailable: Bool
	}

	/// Whether a receive of `receive` inside a `@Sendable` function reads a wrapper that is not `Sendable` among the
	/// `declarations` of its label the nearest scope declaring it makes, as the world's check resolves it
	/// (`DeclarationsAnsweringReads.readsNonSendableWrapper(receiving:among:)`): none where a `Sendable` declaration
	/// provides its form, a capture where another does, and otherwise the receive itself, which `mock()` is handed.
	private static func capturesWrapper(receiving receive: Property, among declarations: [DeclarationsAnsweringReads.Declaration]) -> Bool {
		let unwrappedReceive = receive.asUnwrappedProperty
		let providers = declarations.filter { $0.provides(unwrappedReceive) }
		guard !providers.isEmpty else { return DeclarationsAnsweringReads.isNonSendableWrapper(receive) }
		return providers.allSatisfy { DeclarationsAnsweringReads.isNonSendableWrapper($0.property) }
	}

	/// What a declaration shows of itself.
	private struct Own {
		init(of declaration: TypeFactsDeclaration) {
			let scope = declaration.scope
			var readsFromAbove = [String: Set<Receive>]()
			func read(_ property: Property, onlyIfAvailable: Bool) {
				readsFromAbove[property.label, default: []].insert(Receive(property: property, isOnlyIfAvailable: onlyIfAvailable))
			}
			var declarationsByLabel = [String: [DeclarationsAnsweringReads.Declaration]]()
			func declare(_ property: Property, instanceProperty: Property?) {
				declarationsByLabel[property.label, default: []].append(DeclarationsAnsweringReads.Declaration(property: property, instanceProperty: instanceProperty))
			}
			switch declaration.key.leaf {
			case .alias:
				// An alias reads its fulfilling label from above its scope's binding of its own.
				if let fulfillingProperty = declaration.aliasFulfillingProperty {
					read(fulfillingProperty, onlyIfAvailable: declaration.isOnlyIfAvailableAlias)
				}
				holdsWhatTheFoldDoesNotRead = false
				holdsSendableWrapper = declaration.property?.propertyType.isSendable == true
				mayHoldTwin = false
			case .hole:
				holdsWhatTheFoldDoesNotRead = true
				holdsSendableWrapper = declaration.property?.propertyType.isSendable == true
				mayHoldTwin = false
			case .none:
				let dependencies = scope.instantiable.dependencies
				let createdLabels = Set(dependencies.filter { $0.source == .forwarded || $0.source.isInstantiated }.map(\.property.label))
				for dependency in dependencies {
					switch dependency.source {
					case let .received(onlyIfAvailable):
						read(dependency.property, onlyIfAvailable: onlyIfAvailable)
					case let .aliased(fulfillingProperty, _, onlyIfAvailable):
						if !createdLabels.contains(fulfillingProperty.label) {
							read(fulfillingProperty, onlyIfAvailable: onlyIfAvailable)
						}
					case .forwarded:
						declare(dependency.property, instanceProperty: dependency.lazilyInstantiatedInstanceProperty)
					case .instantiated:
						break
					}
				}
				for dependency in scope.instantiatedDependenciesNotGenerated {
					declare(dependency.property, instanceProperty: dependency.lazilyInstantiatedInstanceProperty)
				}
				// A fill is built where the call is made, beside the call's own declarations, so it declares nothing for them.
				for edge in declaration.edges where edge.filledHole == nil {
					if let property = edge.target.property {
						declare(property, instanceProperty: edge.target.key.leaf == .alias ? property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding : property.asLazilyInstantiatedInstanceProperty)
					}
				}
				// A call of another module's public mock passes its places as the fills it reads along its edges.
				holdsWhatTheFoldDoesNotRead = scope.seamCall != nil || scope.isCallPlace || (scope.publicMockCall == nil && !scope.holeArguments.isEmpty)
				holdsSendableWrapper = declaration.property?.propertyType.isSendable == true
					|| dependencies.contains(where: \.property.propertyType.isSendable)
					|| scope.publicMockCall?.builders.contains(where: \.enumKey.isSendable) == true
					|| scope.seamCall?.parameters.contains(where: { $0.deferral == .deferred(isSendable: true) }) == true
				// Twins are two declarations of one cycle identity: a property cycle validation sees as another, a property
				// built both erased and not, or an unavailable dependency, which each scope that declares it builds from a
				// record of its own. A fill twinned with a child of its property and type needs no bit: the world counts it only
				// through the cycle the two make on one path (`TypeFactsGraph.mayHoldUnpassableCycleLabel`).
				mayHoldTwin = declaration.key.erasedToConcreteExistential
					|| scope.isUnavailableDependency
					|| declaration.propertyID.map { scope.interner.asValidatedForDependencyCycles($0) != $0 } ?? false
			}
			self.readsFromAbove = readsFromAbove
			self.declarationsByLabel = declarationsByLabel
		}

		let holdsWhatTheFoldDoesNotRead: Bool
		let holdsSendableWrapper: Bool
		let mayHoldTwin: Bool
		/// Each label the declaration's own type reads from above, with each receive of it.
		let readsFromAbove: [String: Set<Receive>]
		/// Each label the declaration's scope declares for its subtree, with its declarations of it, each with the instance
		/// it offers.
		let declarationsByLabel: [String: [DeclarationsAnsweringReads.Declaration]]
	}

	/// The summary of a declaration that shows `own`, given each of its edges' targets' summaries.
	private static func summary(of own: Own, beside targets: [(opensSendableFunction: Bool, isFill: Bool, builtLabel: String?, summary: Summary)]) -> Summary {
		var summary = Summary(
			holdsWhatTheFoldDoesNotRead: own.holdsWhatTheFoldDoesNotRead,
			holdsSendableWrapper: own.holdsSendableWrapper,
			mayCapture: false,
			mayHoldCycleOrTwin: own.mayHoldTwin,
			readsFromAbove: own.readsFromAbove,
			readsInsideSendableFunction: [:],
			readsAnsweredAtRootToo: [:],
		)
		for (opensSendableFunction, isFill, builtLabel, target) in targets {
			summary.holdsWhatTheFoldDoesNotRead = summary.holdsWhatTheFoldDoesNotRead || target.holdsWhatTheFoldDoesNotRead
			summary.holdsSendableWrapper = summary.holdsSendableWrapper || target.holdsSendableWrapper
			summary.mayCapture = summary.mayCapture || target.mayCapture
			summary.mayHoldCycleOrTwin = summary.mayHoldCycleOrTwin || target.mayHoldCycleOrTwin
			summary.readsAnsweredAtRootToo.merge(target.readsAnsweredAtRootToo) { $0.union($1) }
			// A fill's tree is built where the call is made, from what the caller's scope binds, beside the call's own
			// declarations, which answer none of its reads: they pass above the call.
			for (label, receives) in target.readsFromAbove where isFill || own.declarationsByLabel[label] == nil {
				summary.readsFromAbove[label, default: []].formUnion(receives)
			}
			// An edge that opens a `@Sendable` function builds its target inside it, so every read of the target's subtree
			// from above is made from inside the function.
			let readsInsideSendableFunction = opensSendableFunction ? target.readsFromAbove.merging(target.readsInsideSendableFunction) { $0.union($1) } : target.readsInsideSendableFunction
			for (label, receives) in readsInsideSendableFunction {
				if !isFill, let declarations = own.declarationsByLabel[label] {
					// A receive only if available of the value this declaration builds along the edge, which its target's
					// subtree is built inside, is passed `nil` and captures nothing (`labelStillBeingBuilt(by:)`).
					let judged = label == builtLabel ? receives.filter { !$0.isOnlyIfAvailable } : receives
					summary.mayCapture = summary.mayCapture || judged.contains { Self.capturesWrapper(receiving: $0.property, among: declarations) }
					if !judged.isEmpty {
						summary.readsAnsweredAtRootToo[label, default: []].formUnion(judged)
					}
				} else {
					summary.readsInsideSendableFunction[label, default: []].formUnion(receives)
				}
			}
		}
		return summary
	}

	/// The label of the value `edge` is still building while its target's subtree is built, which a receive of it only if
	/// available there is passed `nil` for: a constant's or a lazy wrapper's, whose value the subtree is building. An
	/// instantiator the edge declares exists before the function that builds its target runs, so a receive of it inside
	/// that subtree reads it, and captures it inside a `@Sendable` function, as production reports.
	private static func labelStillBeingBuilt(by edge: TypeFactsDeclaration.Edge) -> String? {
		guard let property = edge.target.property, !property.propertyType.isAnyInstantiator else { return nil }
		return property.label
	}

	/// Whether `edge` opens a `@Sendable` function, in which it builds its target: what the target's wrapper opens, or, for
	/// a fill whose place the called mock builds in a `@Sendable` function, that function, as a world's edge opens
	/// (`TypeFactsGraph.edgeColumns`).
	private static func opensSendableFunction(_ edge: TypeFactsDeclaration.Edge) -> Bool {
		guard edge.filledHole?.isSendable != true else { return true }
		return switch TypeFactsGraph.opens(edge.target) {
		case .sendableInstantiatorBuilder, .sendableLazyWrapper, .otherSendableFunction:
			true
		case .none, .instantiatorBuilder:
			false
		}
	}

	/// The summary of `start`. The declarations not yet folded are walked once, iteratively, as strongly connected
	/// components (Tarjan's), each finished after every component it reaches; a component on a cycle folds its members'
	/// summaries to a fixed point, along the edges inside it, and holds a declaration on a cycle.
	private mutating func summary(of start: TypeFactsDeclaration) -> Summary {
		if let known = summariesByKey[start.key] {
			return known
		}
		var visitIndexByKey = [TypeFactsDeclaration.Key: Int]()
		var declarations = [TypeFactsDeclaration]()
		var lowLinks = [Int]()
		var componentStack = [Int]()
		var frames = [(visit: Int, targets: [TypeFactsDeclaration], nextTarget: Int)]()
		func open(_ declaration: TypeFactsDeclaration) {
			let visit = declarations.count
			visitIndexByKey[declaration.key] = visit
			declarations.append(declaration)
			lowLinks.append(visit)
			componentStack.append(visit)
			frames.append((visit: visit, targets: declaration.edges.map(\.target), nextTarget: 0))
		}
		open(start)
		while let frame = frames.last {
			if frame.nextTarget < frame.targets.count {
				frames[frames.count - 1].nextTarget += 1
				let target = frame.targets[frame.nextTarget]
				if summariesByKey[target.key] == nil {
					if let visit = visitIndexByKey[target.key] {
						// Every declaration visited and not yet folded is on the stack: its component is still open.
						lowLinks[frame.visit] = min(lowLinks[frame.visit], visit)
					} else {
						open(target)
					}
				}
			} else {
				frames.removeLast()
				if let parent = frames.last {
					lowLinks[parent.visit] = min(lowLinks[parent.visit], lowLinks[frame.visit])
				}
				guard lowLinks[frame.visit] == frame.visit else { continue }
				var members = [TypeFactsDeclaration]()
				while let member = componentStack.popLast() {
					members.append(declarations[member])
					if member == frame.visit {
						break
					}
				}
				finish(members)
			}
		}
		return summariesByKey[start.key] ?? Summary(holdsWhatTheFoldDoesNotRead: true, holdsSendableWrapper: true, mayCapture: true, mayHoldCycleOrTwin: true, readsFromAbove: [:], readsInsideSendableFunction: [:], readsAnsweredAtRootToo: [:])
	}

	/// Folds the summaries of a finished component's `members`, every declaration they reach outside it folded already.
	private mutating func finish(_ members: [TypeFactsDeclaration]) {
		let memberKeys = Set(members.map(\.key))
		let owns = members.map(Own.init(of:))
		let edgesByMember = members.map(\.edges)
		let isOnCycle = members.count > 1 || edgesByMember[0].contains { memberKeys.contains($0.target.key) }
		var summaries = owns.map { Self.summary(of: $0, beside: []) }
		var summaryIndexByKey = [TypeFactsDeclaration.Key: Int]()
		for (index, member) in members.enumerated() {
			summaryIndexByKey[member.key] = index
		}
		// The members that build each member, inside the component.
		var buildersByMember = [[Int]](repeating: [], count: members.count)
		for (index, edges) in edgesByMember.enumerated() {
			for target in Set(edges.compactMap { summaryIndexByKey[$0.target.key] }).sorted() {
				buildersByMember[target].append(index)
			}
		}
		// A member's summary only grows as its targets' do, so the fold reaches its fixed point. A member is folded again
		// only once a member it builds grew, so each is folded at most once per growth of what it builds.
		var membersToFold = Array(members.indices.reversed())
		var isWaiting = [Bool](repeating: true, count: members.count)
		var folds = 0
		defer {
			GenerationWork.record(folds, by: .foldingMockRootWorldAnswers)
		}
		// This ends only while `summary(of:beside:)` is monotone in its targets: a field that can shrink as a target grows
		// would fold the cycle forever.
		while let index = membersToFold.popLast() {
			isWaiting[index] = false
			folds += 1
			var summary = Self.summary(of: owns[index], beside: edgesByMember[index].map { edge in
				// A target outside the component was folded before it.
				let target = summaryIndexByKey[edge.target.key].map { summaries[$0] } ?? summariesByKey[edge.target.key] ?? Summary(holdsWhatTheFoldDoesNotRead: true, holdsSendableWrapper: true, mayCapture: true, mayHoldCycleOrTwin: true, readsFromAbove: [:], readsInsideSendableFunction: [:], readsAnsweredAtRootToo: [:])
				return (opensSendableFunction: Self.opensSendableFunction(edge), isFill: edge.filledHole != nil, builtLabel: Self.labelStillBeingBuilt(by: edge), summary: target)
			})
			summary.mayHoldCycleOrTwin = summary.mayHoldCycleOrTwin || isOnCycle
			guard summary != summaries[index] else { continue }
			summaries[index] = summary
			for builder in buildersByMember[index] where !isWaiting[builder] {
				isWaiting[builder] = true
				membersToFold.append(builder)
			}
		}
		for (member, summary) in zip(members, summaries) {
			summariesByKey[member.key] = summary
		}
	}

	/// Each declaration folded, by its key.
	private var summariesByKey = [TypeFactsDeclaration.Key: Summary]()
}
