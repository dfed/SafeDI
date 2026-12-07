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

/// What the calls inside a call's fills refer to by name of the call's own fills and dispatchers, as the tree gathers it
/// beneath the call (`ScopeGenerator`'s `fillReferences(holeCallArguments:builderCallArguments:children:buildsInSendableFunction:)`):
/// a call inside a fill passes the enclosing call's fill of a place of the same site, passes the enclosing call's
/// dispatcher for a builder of the same enum, and has cases of its own dispatchers lead to the enclosing call's
/// dispatchers, each of which it refers to by name. What it refers to from a `@Sendable` function is `@Sendable`, and a
/// fill one of them names is never held in a dispatcher's case (`FillEmissionDecisions`).
struct FillReferences: Sendable {
	/// The keys of the call's fills and dispatchers each fill's tree refers to by name, by the fill's key.
	var referencesByFillKey = [String: Set<String>]()
	/// The keys of the call's fills and dispatchers a `@Sendable` function inside one of its fills refers to.
	var referencedFromSendableFunctions = Set<String>()
	/// The keys of the call's fills and dispatchers a call inside one of its fills names: an argument it passes, or the
	/// target of a case of one of its dispatchers.
	var namedKeys = Set<String>()

	/// What the calls inside the fills of `call` refer to of its fills and dispatchers: what the walk of the fills of the
	/// call that encloses it found for it, where that walk reached it with the same fills and dispatchers and nothing
	/// beneath it read a key of a call above it (`FillReferencesMemo`), and otherwise found by walking its fills, keeping what the walk finds for each call inside
	/// them for that call's own records. A chain of calls, each inside a fill of the one before, is so walked once from its
	/// outermost call, rather than once from each call down to its end.
	/// - Parameters:
	///   - call: The call whose fills and dispatchers these are.
	///   - fills: The call's fills that emit code, each with its node and the labels of its case's payload.
	///   - dispatchers: The call's dispatchers.
	///   - callingTreeHoldsHoles: Whether the tree that makes the call holds holes, whose levels a seam's call inside a fill
	///     would read to decide which of the enclosing call's dispatchers it reuses.
	///   - memo: What earlier walks found for the calls inside their fills, to which this walk adds its own.
	/// - Throws: Why node records leave a call inside a fill to the tree: it decides what it reuses from levels node records
	///   do not hand it (`NodeRecordRefusal.fillSeamCallReadsCallingTreesLevels`), or reads a value of the fill's case
	///   (`fillCallReadsCasePayload`).
	static func of(
		call: DeclarationID,
		fills: [(key: String, node: DeclarationID, payloadLabels: Set<String>)],
		dispatchers: [ScopeGenerator.FillDispatcher],
		in world: some NodeRecordSources & NodeRecordWholeWorldFacts,
		callingTreeHoldsHoles: Bool,
		memo: inout FillReferencesMemo,
	) throws(NodeRecordRefusal) -> FillReferences {
		let ownKeys = fills.map(\.key) + dispatchers.map(\.key)
		let memoKey = FillReferencesMemo.Key(call: call, ownKeys: Set(ownKeys), callingTreeHoldsHoles: callingTreeHoldsHoles)
		if let found = memo.referencesByCall[memoKey] {
			return found
		} else {
			var frames = Frames()
			_ = frames.add(ownKeys)
			var references = FillReferences()
			for fill in fills {
				let calls = try referencesOfCalls(inTreeOf: fill.node, payloadLabels: fill.payloadLabels, frames: &frames, in: world, callingTreeHoldsHoles: callingTreeHoldsHoles, memo: &memo)
				references.referencedFromSendableFunctions.formUnion(calls.referencedFromSendableFunctions)
				references.namedKeys.formUnion(calls.named)
				if !calls.referenced.isEmpty {
					references.referencesByFillKey[fill.key] = calls.referenced
				}
			}
			return references
		}
	}

	/// The fills and dispatchers the calls enclosing a walk's position declare, by key, each with a placeholder name and
	/// the depth of the call that declares it: the walk's outermost call is at depth 0, and each call inside a fill one
	/// deeper than the call whose fill holds it. A call inside a fill adds its own while its fills are walked, and takes
	/// them out after, so a call reads the keys of every call above it and none is copied.
	private struct Frames {
		/// A placeholder name of each key, which the dispatchers of a call inside a fill read: their keys, families and
		/// cases' targets, never their names.
		private(set) var placeholders = [String: String]()
		private var depthByKey = [String: Int]()
		/// The depth of the calls whose keys are added next.
		private(set) var depth = 0

		/// Whether an enclosing call declares `key`, lowering `shallowest` to that call's depth where one does.
		func declares(_ key: String, shallowest: inout Int) -> Bool {
			if let depth = depthByKey[key] {
				shallowest = min(shallowest, depth)
				return true
			} else {
				return false
			}
		}

		/// Adds `keys`, a call's own, at the next depth, and returns those no enclosing call declared already.
		mutating func add(_ keys: some Sequence<String>) -> [String] {
			let added = keys.filter { placeholders.updateValue("enclosing \($0)", forKey: $0) == nil }
			for key in added {
				depthByKey[key] = depth
			}
			depth += 1
			return added
		}

		/// Takes out `keys`, which `add(_:)` returned, and returns to the depth before it.
		mutating func remove(_ keys: [String]) {
			for key in keys {
				placeholders[key] = nil
				depthByKey[key] = nil
			}
			depth -= 1
		}
	}

	/// What the calls in the tree of the fill whose node is `fillNode`, whose case's payload holds `payloadLabels`, refer to
	/// of the fills and dispatchers of `enclosing`: each call's, and, from a `@Sendable` function between the fill and the
	/// call, or the call's own, all the call refers to.
	/// - Parameter frames: The fills and dispatchers the calls enclosing the fill declare (`Frames`).
	/// - Returns: Also the depth of the shallowest enclosing call any call in the tree read a key of (`Int.max` for none).
	private static func referencesOfCalls(
		inTreeOf fillNode: DeclarationID,
		payloadLabels: Set<String>,
		frames: inout Frames,
		in world: some NodeRecordSources & NodeRecordWholeWorldFacts,
		callingTreeHoldsHoles: Bool,
		memo: inout FillReferencesMemo,
	) throws(NodeRecordRefusal) -> (referenced: Set<String>, referencedFromSendableFunctions: Set<String>, named: Set<String>, shallowestRead: Int) {
		var referenced = Set<String>()
		var referencedFromSendableFunctions = Set<String>()
		var named = Set<String>()
		var shallowestRead = Int.max
		// Each node of the fill's tree once inside a `@Sendable` function and once outside, as it is reached.
		var pending = [(node: fillNode, insideSendableFunction: NodeRecords.buildsInSendableFunction(fillNode, in: world))]
		var visitedInsideSendableFunction = Set<DeclarationID>()
		var visitedOutsideSendableFunction = Set<DeclarationID>()
		var visits = 0
		defer { GenerationWork.record(visits, by: .gatheringFillReferences) }
		while let (node, insideSendableFunction) = pending.popLast() {
			let isFirstVisit = insideSendableFunction ? visitedInsideSendableFunction.insert(node).inserted : visitedOutsideSendableFunction.insert(node).inserted
			visits += 1
			let scope = world.scope(of: node)
			if isFirstVisit, scope.seamCall != nil || scope.publicMockCall != nil {
				let call = try referencesOfCall(node, insideFillWithPayloadLabels: payloadLabels, frames: &frames, in: world, callingTreeHoldsHoles: callingTreeHoldsHoles, memo: &memo)
				shallowestRead = min(shallowestRead, call.shallowestRead)
				referenced.formUnion(call.referenced)
				referencedFromSendableFunctions.formUnion(insideSendableFunction ? call.referenced : call.referencedFromSendableFunctions)
				named.formUnion(call.named)
			} else if isFirstVisit {
				for child in world.edges(from: node) {
					pending.append((child, insideSendableFunction || NodeRecords.buildsInSendableFunction(child, in: world)))
				}
			}
		}
		return (referenced, referencedFromSendableFunctions, named, shallowestRead)
	}

	/// What `call`, a call inside a fill whose case's payload holds `payloadLabels` of the calls whose fills and dispatchers
	/// are `frames`, refers to of them. What its own fills refer to of its own fills and dispatchers is kept in `memo` for
	/// its own records, where nothing beneath it read a key of a call above it: its records' walk starts from its own
	/// fills and dispatchers alone, and so reads the same answers only then.
	private static func referencesOfCall(
		_ call: DeclarationID,
		insideFillWithPayloadLabels payloadLabels: Set<String>,
		frames: inout Frames,
		in world: some NodeRecordSources & NodeRecordWholeWorldFacts,
		callingTreeHoldsHoles: Bool,
		memo: inout FillReferencesMemo,
	) throws(NodeRecordRefusal) -> (referenced: Set<String>, referencedFromSendableFunctions: Set<String>, named: Set<String>, shallowestRead: Int) {
		let scope = world.scope(of: call)
		let isPublicMockCall = scope.publicMockCall != nil
		// A seam's call decides whether a dispatcher returns its builder struct from the levels of the tree that makes it. A
		// value of the fill's case a seam's call reads, which the fill then takes by itself, its facts do not hold yet; a public
		// mock's call's reads they hold (`FillFacts.labelsReadByPublicMockCalls(beneath:in:)`).
		let readsPayloadValue = world.reads(of: call).contains { payloadLabels.contains(world.text(ofLabel: world.read($0).label)) }
		guard !readsPayloadValue || isPublicMockCall else { throw .fillCallReadsCasePayload }
		var referenced = Set<String>()
		var referencedFromSendableFunctions = Set<String>()
		var named = Set<String>()
		var shallowestRead = Int.max
		// Only a builder whose enclosing dispatcher the call can reuse, in either form, reads the calling tree's levels: a call
		// none of whose builders has one declares its own dispatchers whatever those levels say.
		if !isPublicMockCall, callingTreeHoldsHoles {
			for builder in scope.calledBuilders?.builders ?? [] {
				let reusesPlainForm = frames.declares(ScopeGenerator.FillDispatcher.key(of: builder.enumKey), shallowest: &shallowestRead)
				let reusesStructForm = frames.declares(ScopeGenerator.FillDispatcher.key(of: builder.enumKey, returnsBuilderStruct: true), shallowest: &shallowestRead)
				guard !reusesPlainForm, !reusesStructForm else { throw .fillSeamCallReadsCallingTreesLevels }
			}
		}
		var ownFills = [String]()
		var ownFillNodes = [(key: String, node: DeclarationID, payloadLabels: Set<String>)]()
		var ownSendableKeys = Set<String>()
		var filledSites = Set<SeamSignature.Hole.Site>()
		// The fill nodes the call passes, one per fill argument, in their order: `TypeFactsGraph`'s graph adds a scope's fill
		// edges after its properties', in the order of its `holeArguments`.
		let fillNodes = world.edges(from: call).filter { world.construction(of: $0) == .fill }
		let filledHoles = scope.holeArguments.compactMap { argument -> SeamSignature.Hole? in
			switch argument {
			case let .fill(hole, _, _): hole
			case .passUp: nil
			}
		}
		for (hole, fillNode) in zip(filledHoles, fillNodes) {
			filledSites.insert(hole.site)
			let key = ScopeGenerator.fillKey(of: hole)
			// The call passes the enclosing call's fill of a place of the same site by name. Where the place is of a `@Sendable`
			// builder, that fill, of the same hole, is `@Sendable` already, which the tree's reference from a `@Sendable`
			// function adds nothing to.
			if frames.declares(key, shallowest: &shallowestRead) {
				referenced.insert(key)
			} else {
				ownFills.append(key)
				ownFillNodes.append((key, fillNode, Set(hole.enumPlace?.values.map(\.property.label) ?? [])))
				if hole.isSendable {
					ownSendableKeys.insert(key)
				}
			}
		}
		let calledBuilders = scope.calledBuilders
		// The call passes the enclosing call's dispatcher of a builder's enum by name. A seam's builder that takes a builder
		// struct is handed the struct its root level returns, unless the enclosing call declares a dispatcher of the hole
		// type over its enum, as `Scope` decides it where the tree that makes the call holds no hole.
		let holeTypesOfEnclosingDispatchers = Set((calledBuilders?.builders ?? []).filter { frames.declares(ScopeGenerator.FillDispatcher.key(of: $0.enumKey), shallowest: &shallowestRead) }.map(\.enumKey.holeType))
		let buildersReachingFilledSites: [SeamSignature.Builder] = calledBuilders.map { calledBuilders in
			let filledSiteNumbers = calledBuilders.siteNumbers(of: filledSites)
			return calledBuilders.builders.filter { calledBuilders.reaches(anyOf: filledSiteNumbers, from: $0.enumKey, onRoutesOf: isPublicMockCall ? $0.enumKey : nil) }
		} ?? []
		for builder in buildersReachingFilledSites {
			let returnsBuilderStruct = !isPublicMockCall && builder.takesBuilderStruct && !holeTypesOfEnclosingDispatchers.contains(builder.enumKey.holeType)
			let key = ScopeGenerator.FillDispatcher.key(of: builder.enumKey, returnsBuilderStruct: returnsBuilderStruct)
			if frames.declares(key, shallowest: &shallowestRead) {
				referenced.insert(key)
				named.insert(key)
				referencedFromSendableFunctions.formUnion(builder.enumKey.isSendable ? [key] : [])
			}
		}
		// Only the dispatchers' keys, families and cases' targets are read, never their names, which are placeholders.
		var names = GeneratedNameAllocator(reserving: [])
		// The dispatchers read the enclosing calls' keys of the enums' dispatchers, in either form, and of the holes' fills.
		for scopeEnum in calledBuilders?.scopeEnums ?? [] {
			for returnsBuilderStruct in [false, true] {
				_ = frames.declares(ScopeGenerator.FillDispatcher.key(of: scopeEnum.key, returnsBuilderStruct: returnsBuilderStruct), shallowest: &shallowestRead)
			}
		}
		for hole in calledBuilders?.holes ?? [] {
			_ = frames.declares(ScopeGenerator.fillKey(of: hole), shallowest: &shallowestRead)
		}
		let dispatchers = calledBuilders.map { calledBuilders in
			ScopeGenerator.FillDispatcher.dispatchers(
				of: calledBuilders,
				filledSites: filledSites,
				enclosingDispatchers: frames.placeholders,
				fillNames: [:],
				names: &names,
				decidesPerRoute: isPublicMockCall,
			)
		} ?? []
		let ownKeys = Set(ownFills + dispatchers.map(\.key))
		ownSendableKeys.formUnion(dispatchers.filter(\.isSendableFamily).map(\.key))
		// What each of the call's own fills and dispatchers refers to, of its own and of the enclosing call's.
		var referencesByOwnKey = [String: Set<String>]()
		for dispatcher in dispatchers {
			let targetKeys = dispatcher.cases.compactMap(\.target?.key)
			named.formUnion(targetKeys)
			referenced.formUnion(targetKeys.filter { !ownKeys.contains($0) })
			referencesByOwnKey[dispatcher.key, default: []].formUnion(targetKeys)
		}
		// A call inside one of the call's own fills refers to the enclosing call's fills and dispatchers as this call does, by
		// name, beneath this call's own, which hide those of the same key.
		// Its own answer, as its own records would find it: what each of its fills refers to of its own fills and dispatchers.
		var ownReferences = FillReferences()
		// The call's own keys are added to the enclosing calls' for the walk of its fills, and taken out after it: no own key
		// is an enclosing call's, which the call refers to instead.
		let ownDepth = frames.depth
		let addedKeys = frames.add(ownKeys)
		defer { frames.remove(addedKeys) }
		for ownFill in ownFillNodes {
			let nested = try referencesOfCalls(inTreeOf: ownFill.node, payloadLabels: ownFill.payloadLabels, frames: &frames, in: world, callingTreeHoldsHoles: callingTreeHoldsHoles, memo: &memo)
			shallowestRead = min(shallowestRead, nested.shallowestRead)
			let referencedOwnKeys = nested.referenced.intersection(ownKeys)
			referenced.formUnion(nested.referenced.subtracting(ownKeys))
			referencedFromSendableFunctions.formUnion(nested.referencedFromSendableFunctions.subtracting(ownKeys))
			let referencedOwnKeysFromSendableFunctions = nested.referencedFromSendableFunctions.intersection(ownKeys)
			ownSendableKeys.formUnion(referencedOwnKeysFromSendableFunctions)
			referencesByOwnKey[ownFill.key, default: []].formUnion(nested.referenced)
			named.formUnion(nested.named)
			ownReferences.referencedFromSendableFunctions.formUnion(referencedOwnKeysFromSendableFunctions)
			ownReferences.namedKeys.formUnion(nested.named.intersection(ownKeys))
			if !referencedOwnKeys.isEmpty {
				ownReferences.referencesByFillKey[ownFill.key] = referencedOwnKeys
			}
		}
		if shallowestRead >= ownDepth {
			memo.keep(ownReferences, of: FillReferencesMemo.Key(call: call, ownKeys: ownKeys, callingTreeHoldsHoles: callingTreeHoldsHoles))
		}
		// The call's own `@Sendable` functions, as the tree's `sendableFills(of:referencedFromSendableFunctions:)` finds them:
		// a fill of a `@Sendable` builder, a dispatcher of a `@Sendable` family, one a `@Sendable` function inside its fills
		// refers to, and each such a function refers to. What they refer to of the enclosing call is referred to from a
		// `@Sendable` function.
		var keysToVisit = Array(ownSendableKeys)
		while let key = keysToVisit.popLast() {
			for target in referencesByOwnKey[key] ?? [] {
				if ownKeys.contains(target) {
					if ownSendableKeys.insert(target).inserted {
						keysToVisit.append(target)
					}
				} else {
					referencedFromSendableFunctions.insert(target)
				}
			}
		}
		return (referenced, referencedFromSendableFunctions, named.subtracting(ownKeys), shallowestRead)
	}
}

/// What walks of filled calls' fills found for the calls inside them (`FillReferences.of(call:fills:dispatchers:in:callingTreeHoldsHoles:memo:)`),
/// each call's own answer, by the call, its own fills' and dispatchers' keys as the walk found them, and whether the tree
/// that makes it holds holes: a call's records read the answer the walk of the call around it found, where that walk
/// found the same fills and dispatchers, rather than walking its fills again.
struct FillReferencesMemo: Sendable {
	init() {}

	struct Key: Hashable, Sendable {
		let call: DeclarationID
		let ownKeys: Set<String>
		let callingTreeHoldsHoles: Bool
	}

	/// Each call's own answer, by its key.
	fileprivate(set) var referencesByCall = [Key: FillReferences]()

	/// Keeps `references`, a call's own answer, the first a walk found for its key.
	fileprivate mutating func keep(_ references: FillReferences, of key: Key) {
		if referencesByCall[key] == nil {
			referencesByCall[key] = references
		}
	}

	/// Adds what `other`, a memo of walks made apart, holds of keys this one does not.
	mutating func add(_ other: FillReferencesMemo) {
		referencesByCall.merge(other.referencesByCall, uniquingKeysWith: { kept, _ in kept })
	}
}
