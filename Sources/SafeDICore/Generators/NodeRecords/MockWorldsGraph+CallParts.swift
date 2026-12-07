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

extension MockWorldsGraph {
	/// Makes, into `callParts`, the call part of each filled call of another module's public mock that two worlds or more
	/// make, once for the module: in the top graph of the first of them in the order of the worlds, at its first call of the
	/// key outside any fill, in the order of that world's declarations. A call whose fills read the caller's scope (a
	/// declaration of the caller's, which another world may declare in another form), or whose part is refused, is left to
	/// each world, as is a key one world alone makes, which no other world would read.
	/// Called once, in the driver's serial phase, before any root is named.
	///
	/// Beside each part made, whether the call's fills have no finding the tree's check of fills would report is answered
	/// once (`filledCallsFindingNothing`), for the module `callerModule` that makes the calls: in the first world's graph
	/// built whole, since a top graph ends a fill's tree at each frontier, which the judgement of the fill reads through.
	/// One world is built whole per world a part is first made in, never one per root that makes the call.
	/// Each world built whole reads and makes its records' facts in `recordFacts`, the driver's store.
	///
	/// The top graph of each world a part is first made in is made here where no reader made it, the batch at once
	/// (`MockWorldsSharedGraph.makeTopGraphs(ofWorlds:)`), and kept: the round that lays the world out takes it, while a
	/// world left out of the rows keeps it unread, one per world a part is first made in.
	mutating func makeCallParts(callerModule: ModuleIdentity, compilesGeneratedMocks: Bool, recordFacts: inout TypeFactsRecordFacts.ByRecord) async {
		// Each key, with the first world that makes a call of it and how many worlds do. A call of another module's public
		// mock is never shared, so every world holds its calls among its top declarations (`MockWorldsTable`).
		var keys = [(key: PublicMockCallKey, firstWorld: Int)]()
		var worldCountByKey = [PublicMockCallKey: Int]()
		for world in 0..<table.worldCount {
			var keysOfWorld = Set<PublicMockCallKey>()
			let callKeys = table.topDeclarations(ofWorld: world).compactMap { declaration in
				let declaration = table.declaration(ofID: declaration)
				// Worlds that make one call share its record, whose key is made once.
				if Self.isFilledCall(declaration), let key = callParts.key(ofCallOf: declaration.scope) {
					callParts.store(key: key, ofCallWithRecord: declaration.scope.identity)
					return key
				} else {
					return nil
				}
			}
			for key in callKeys where keysOfWorld.insert(key).inserted {
				if let count = worldCountByKey[key] {
					worldCountByKey[key] = count + 1
				} else {
					worldCountByKey[key] = 1
					keys.append((key: key, firstWorld: world))
				}
			}
		}
		// Each world a part is made in is read from its top graph, made here for every such world at once, with its first
		// call of each key outside any fill: a world holds its calls of another module's public mock and their fills among its
		// own declarations, and the frontier rows answer what they read of the shared graph, as for a clean world's records.
		let partKeys = keys.filter { worldCountByKey[$0.key, default: 0] >= 2 }
		await makeTopGraphs(ofWorlds: partKeys.map(\.firstWorld))
		var callsByWorld = [Int: (world: TypeFactsGraph, callByKey: [PublicMockCallKey: DeclarationID])]()
		var callsByWorldBuiltWhole = [Int: (world: TypeFactsGraph, callByKey: [PublicMockCallKey: DeclarationID])]()
		for (key, firstWorld) in partKeys {
			let made: (world: TypeFactsGraph, callByKey: [PublicMockCallKey: DeclarationID])
			if let madeBefore = callsByWorld[firstWorld] {
				made = madeBefore
			} else {
				made = Self.calls(in: shared.standInWorld(ofWorld: firstWorld).topGraph)
				callsByWorld[firstWorld] = made
			}
			guard let call = made.callByKey[key] else { continue }
			let world = made.world
			let variant = (0..<VariantID(world.variantCount)).first { world.declaration(of: $0) == call } ?? world.rootVariant
			let callerSources = FillCallerSources(world: world)
			var readsCallersScope = false
			let part = Result { () throws(NodeRecordRefusal) -> PublicMockCallFillRecords in
				var publicMockCalls = PublicMockFilledCallsMemo()
				return try PublicMockCallFillRecords.of(call: call, in: world, mockRootHoles: nil, enclosing: PublicMockEnclosingCalls.of(call: call, in: world, mockRootHoles: nil, memo: &publicMockCalls), fillReferences: &publicMockCalls.fillReferences) { facts in
					// A fill that reads a declaration of the caller's, through the root dispatcher or captured where the call declares
					// the fill, spells the read as that world's caller declares it, a value or a lazy wrapper's instance.
					readsCallersScope = readsCallersScope || !facts.callerReads.isEmpty || callerSources.readsCallersDeclaration(facts: facts, call: call)
					return callerSources.of(facts: facts, call: call, variant: variant)
				}
			}
			if case .success = part, !readsCallersScope {
				callParts.store(part, for: key)
				// The families the call fills and the builders `mock()` takes for them, made once for every root that makes it,
				// inside a `@Sendable` function or not.
				let callScope = world.scope(of: call)
				if let publicMockCall = callScope.publicMockCall {
					for isInsideSendableFunction in [false, true] {
						callParts.store(filledCallBuilders: SharedFilledCallBuilders(families: FilledFamily.families(ofCallsFillingEveryBuilder: [(publicMockCall, ObjectIdentifier(callScope.identity), isInsideSendableFunction)])), ofCallWithRecord: callScope.identity, isInsideSendableFunction: isInsideSendableFunction)
					}
				}
				mockedTypesSpellingCallParts.insert(worlds[firstWorld].mockedType)
				let whole: (world: TypeFactsGraph, callByKey: [PublicMockCallKey: DeclarationID])
				if let made = callsByWorldBuiltWhole[firstWorld] {
					whole = made
				} else {
					let built = UnbuiltMockRoot.worldBuiltWhole(of: worlds[firstWorld].root, recordFacts: &recordFacts)
					GenerationWork.record(built.declarationCount, by: .buildingMockRootWorld)
					whole = Self.calls(in: built)
					callsByWorldBuiltWhole[firstWorld] = whole
				}
				if let call = whole.callByKey[key] {
					if let findsNothing = whole.world.filledCallFindsNothing(call, callerModule: callerModule, compilesGeneratedMocks: compilesGeneratedMocks) {
						filledCallsFindingNothing[key] = findsNothing
					}
					var fillTreeVisits = MockTreeNamesFromWorld.FillTreeVisits(declarationCount: whole.world.declarationCount)
					var visits = 0
					if let names = MockTreeNamesFromWorld.fillTreeNames(of: call, in: whole.world, visits: &fillTreeVisits, declarationVisits: &visits) {
						fillTreeNamesByCall[key] = names
					}
					GenerationWork.record(visits, by: .answeringFilledCalls)
				}
			}
		}
	}

	/// Whether `declaration` calls another module's public mock and fills a place of it.
	private static func isFilledCall(_ declaration: TypeFactsDeclaration) -> Bool {
		declaration.key.leaf == .none && !declaration.key.isFill && declaration.scope.publicMockCall != nil && fillsAPlace(declaration.scope)
	}

	/// `world`, with its first call of each key outside any fill, in the order of its declarations.
	private static func calls(in world: TypeFactsGraph) -> (world: TypeFactsGraph, callByKey: [PublicMockCallKey: DeclarationID]) {
		var callByKey = [PublicMockCallKey: DeclarationID]()
		for call in 0..<DeclarationID(world.declarationCount) {
			if let key = keyOfFilledCall(in: world, call), callByKey[key] == nil, !FillInnerScopes.isInsideFill(call, in: world) {
				callByKey[key] = call
			}
		}
		return (world: world, callByKey: callByKey)
	}

	/// The key of `call`, a declaration of `world`, where it calls another module's public mock and fills a place of it.
	private static func keyOfFilledCall(in world: TypeFactsGraph, _ call: DeclarationID) -> PublicMockCallKey? {
		let scope = world.scope(of: call)
		guard world.construction(of: call) != .fill, scope.publicMockCall != nil, fillsAPlace(scope) else { return nil }
		return PublicMockCallKey(callOf: scope)
	}

	/// Whether the call `scope` makes fills a place of the mock it calls.
	private static func fillsAPlace(_ scope: ConstructionScope) -> Bool {
		scope.holeArguments.contains { argument in
			switch argument {
			case .fill:
				true
			case .passUp:
				false
			}
		}
	}
}
