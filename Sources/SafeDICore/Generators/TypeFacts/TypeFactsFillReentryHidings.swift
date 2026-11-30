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

/// What the calls inside one seam call's fills hide from each of those fills (`DependencyTreeGenerator.FillReentryHidings`),
/// answered from a world in place of the call's generator tree. Read today only where a test compares it with the tree's
/// (`FillFindingsObservation`); the fill findings of re-entering calls read it once their kinds are answered from the world.
extension TypeFactsGraph {
	/// A fill edge of a call: the key of the place it fills, the place, and the declaration it leads to, the fulfiller
	/// built as the place's property.
	struct ReentryFillEdge {
		let key: String
		let hole: SeamSignature.Hole
		let target: DeclarationID
	}

	/// The fill edges of `declaration`, in the order its scope passes them; none for a declaration that makes no call
	/// that passes fills.
	func reentryFillEdges(of declaration: DeclarationID) -> [ReentryFillEdge] {
		let edges = edges(from: declaration)
		let fillIndices = fillIndices(ofEdgesIn: edges.indices)
		guard !fillIndices.isEmpty else { return [] }
		// Read once: `ConstructionScope.holeArguments` makes each argument's scope every time it is read.
		let holeArguments = scope(of: declaration).holeArguments
		return fillIndices.compactMap { index in
			let fill = fill(index)
			// Neither subscript can trap: the world makes a fill of each `.fill` among the call's `holeArguments`, recording its
			// index there as `holeIndex`, and `fillIndices(ofEdgesIn:)` returns only fills whose edge is among `edges`.
			guard case let .fill(hole, _, _) = holeArguments[Int(fill.holeIndex)] else { return nil }
			return ReentryFillEdge(key: ScopeGenerator.fillKey(of: hole), hole: hole, target: edges[Int(fill.edge)])
		}
	}

	/// What each fill of `call` that `enclosingKeys` does not hold declares for the scopes beneath it, by the fill's key,
	/// as the tree's fill generator binds it (`declarationsBound(by:…)` in `SeamBuilderParameters`): the declarations its
	/// places' structs do not carry, each label once, then the fields it binds from its struct.
	func reentryFillDeclarations(ofFillsOf call: DeclarationID) -> [String: [SeamSignature.Hole.UncarriedDeclaration]] {
		let scope = scope(of: call)
		var log = ConstructionLog(recording: false)
		let callFills = ScopeGeneratorUnderConstruction.callFills(
			of: scope,
			holeArguments: scope.holeArguments,
			callPath: [],
			enclosingFills: [:],
			enclosingFillNames: .init([]),
			enclosingCarriedInnerScopes: [:],
			seamHoles: SeamHoles(),
			childNearestDeclarations: NearestDeclarations(),
			fillLabelsReadOnlyAsPlaceField: [:],
			fillSendableWrapperReads: [:],
			log: &log,
		)
		var declarationsByKey = [String: [SeamSignature.Hole.UncarriedDeclaration]]()
		for (fill, _, _) in callFills.fills {
			let (boundFill, boundFields) = ScopeGeneratorUnderConstruction.boundFill(fill, readsDeferredFieldsFromStruct: fill.hole.innerSeamType != nil && scope.publicMockCall == nil, deferredLabelsBoundFromStruct: [], deferredLabelsBoundByValue: [])
			var declarations = [SeamSignature.Hole.UncarriedDeclaration]()
			var seenLabels = Set<String>()
			for place in boundFill.caseHoles {
				for declaration in place.uncarriedDeclarations where seenLabels.insert(declaration.property.label).inserted {
					declarations.append(SeamSignature.Hole.UncarriedDeclaration(property: declaration.property, declaringType: declaration.declaringType, declarationLocation: declaration.declarationLocation, parameterTakingType: declaration.parameterTakingType, builtAfter: nil, reason: .other))
				}
			}
			for field in boundFields {
				declarations.append(SeamSignature.Hole.UncarriedDeclaration(property: field.property, declaringType: field.declaringType, declarationLocation: field.declarationLocation, parameterTakingType: field.parameterTakingType, builtAfter: nil, reason: .other))
			}
			declarationsByKey[fill.key] = declarations
		}
		return declarationsByKey
	}

	/// What the scope of `declaration` declares for the scopes beneath it: its children and aliases, and its forwarded
	/// properties, as the tree's walk counts them (`declarationsBound(by:…)` in `SeamBuilderParameters`).
	func reentryScopeDeclarations(of declaration: DeclarationID) -> [SeamSignature.Hole.UncarriedDeclaration] {
		let instantiable = scope(of: declaration).instantiable
		return instantiable.dependencies.compactMap { dependency in
			switch dependency.source {
			case .instantiated, .aliased, .forwarded:
				SeamSignature.Hole.UncarriedDeclaration(property: dependency.property, declaringType: instantiable.concreteInstantiable, declarationLocation: dependency.declarationLocation, builtAfter: nil, reason: .other)
			case .received:
				nil
			}
		}
	}

	/// What the calls inside the fills of `call` hide from each of its own fills, those whose keys `enclosingKeys`, the
	/// fills of the calls enclosing it, does not hold, by the fill's key: the walk `hiddenByReenteringCalls(ofFills:)` makes
	/// of the call's generator tree, over the world. Each own fill's tree is walked from its fulfiller, depth first in edge
	/// order, the fills of each call in the order their places are declared; a call there that passes one of the call's own
	/// fills on (a fill edge whose key the fills enclosing it hold) re-enters it, and the walk goes no further along that
	/// edge. A declaration that closes a cycle on one inside the same fill is not walked.
	func fillReentryHidings(ofFillsOf call: DeclarationID, enclosingKeys: Set<String>) -> [String: DependencyTreeGenerator.FillReentryHidings] {
		let callFills = reentryFillEdges(of: call)
		let ownFills = callFills.filter { !enclosingKeys.contains($0.key) }
		let ownKeys = Set(ownFills.map(\.key))
		let keysInsideCall = enclosingKeys.union(callFills.map(\.key))
		var hiddenByFillKey = [String: DependencyTreeGenerator.FillReentryHidings]()
		var fillDeclarationsByCall = [DeclarationID: [String: [SeamSignature.Hole.UncarriedDeclaration]]]()
		struct Frame {
			let declaration: DeclarationID
			let callingType: TypeDescription?
			let pathDeclarations: [SeamSignature.Hole.UncarriedDeclaration]
			/// The declarations from the innermost fill's fulfiller down to this one, which a declaration closing a cycle repeats.
			let fillPath: [DeclarationID]
			/// The keys of the fills of every call this declaration is inside, the call's own included.
			let enclosingKeys: Set<String>
		}
		for position in SeamSignature.Hole.inDeclarationOrder(ownFills.map(\.hole)) {
			let pathHole = ownFills[position].hole
			var frames = [Frame(declaration: ownFills[position].target, callingType: nil, pathDeclarations: [], fillPath: [ownFills[position].target], enclosingKeys: keysInsideCall)]
			while let frame = frames.popLast() {
				let declaration = frame.declaration
				let fillEdges = reentryFillEdges(of: declaration)
				let property = property(of: declaration)
				let calledType = scope(of: declaration).instantiable.concreteInstantiable
				for fillEdge in fillEdges where frame.enclosingKeys.contains(fillEdge.key) && ownKeys.contains(fillEdge.key) {
					var hidden = hiddenByFillKey.removeValue(forKey: fillEdge.key) ?? DependencyTreeGenerator.FillReentryHidings()
					for declaration in fillEdge.hole.uncarriedDeclarations {
						hidden.calledCopyDeclarations[declaration.property.label, default: []].append(declaration)
					}
					if let property {
						if let callingType = frame.callingType {
							var labelsOfThisPath = Set<String>()
							for declaration in frame.pathDeclarations where labelsOfThisPath.insert(declaration.property.label).inserted {
								hidden.pathDeclarations[declaration.property.label, default: []].append(DependencyTreeGenerator.DeclarationOnPathToReenteringCall(declaration: declaration, pathHole: pathHole, callingType: callingType, callProperty: property, calledSeam: calledType))
							}
						}
						for field in pathHole.fields where !field.isSeamParameter {
							hidden.fieldsOfReenteringPlaces[field.property.label, default: []].append(SeamSignature.Hole.FieldOfReenteringPlace(field: field, reenteringPlace: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace(pathHole), callProperty: property, calledSeam: calledType))
						}
					}
					hiddenByFillKey[fillEdge.key] = hidden
				}
				let childPathDeclarations = frame.pathDeclarations + reentryScopeDeclarations(of: declaration)
				var children = [Frame]()
				let fillEdgeCount = fillEdges.count
				let edges = edges(from: declaration)
				for child in edges.dropLast(fillEdgeCount) {
					guard graph.nodes[Int(child)].key.leaf == .none, !frame.fillPath.contains(where: { closesCycle(child, on: $0) }) else { continue }
					children.append(Frame(declaration: child, callingType: calledType, pathDeclarations: childPathDeclarations, fillPath: frame.fillPath + [child], enclosingKeys: frame.enclosingKeys))
				}
				let nestedFills = fillEdges.filter { !frame.enclosingKeys.contains($0.key) }
				if !nestedFills.isEmpty {
					let fillDeclarations = fillDeclarationsByCall[declaration] ?? reentryFillDeclarations(ofFillsOf: declaration)
					fillDeclarationsByCall[declaration] = fillDeclarations
					let keysInsideNestedCall = frame.enclosingKeys.union(fillEdges.map(\.key))
					for nestedPosition in SeamSignature.Hole.inDeclarationOrder(nestedFills.map(\.hole)) {
						let nestedFill = nestedFills[nestedPosition]
						children.append(Frame(declaration: nestedFill.target, callingType: calledType, pathDeclarations: childPathDeclarations + (fillDeclarations[nestedFill.key] ?? []), fillPath: [nestedFill.target], enclosingKeys: keysInsideNestedCall))
					}
				}
				frames.append(contentsOf: children.reversed())
			}
		}
		return hiddenByFillKey
	}

	/// Every call of the world that passes fills with the keys of the fills of the calls enclosing it, each pair once, in
	/// the order a walk from the root first meets it: the calls whose fills the tree's check judges.
	func reentryCalls() -> [(call: DeclarationID, enclosingKeys: Set<String>)] {
		struct Visit: Hashable {
			let declaration: DeclarationID
			let enclosingKeys: Set<String>
		}
		var calls = [(call: DeclarationID, enclosingKeys: Set<String>)]()
		var visited = Set<Visit>()
		var visits = [Visit(declaration: rootDeclaration, enclosingKeys: [])]
		while let visit = visits.popLast() {
			guard visit.declaration >= 0, visited.insert(visit).inserted else { continue }
			let fillEdges = reentryFillEdges(of: visit.declaration)
			if fillEdges.contains(where: { !visit.enclosingKeys.contains($0.key) }) {
				calls.append((visit.declaration, visit.enclosingKeys))
			}
			var children = [Visit]()
			for child in edges(from: visit.declaration).dropLast(fillEdges.count) where graph.nodes[Int(child)].key.leaf == .none {
				children.append(Visit(declaration: child, enclosingKeys: visit.enclosingKeys))
			}
			let keysInsideCall = visit.enclosingKeys.union(fillEdges.map(\.key))
			for fillEdge in fillEdges where !visit.enclosingKeys.contains(fillEdge.key) {
				children.append(Visit(declaration: fillEdge.target, enclosingKeys: keysInsideCall))
			}
			visits.append(contentsOf: children.reversed())
		}
		return calls
	}

	/// The printed projection of what every call of the world hides from its own fills, each call's once, sorted: what a
	/// test compares with the tree's (`DependencyTreeGenerator.projectedFillReentryHidings(inTreeRootedAt:)`).
	var projectedFillReentryHidings: [String] {
		var blocks = Set<String>()
		for (call, enclosingKeys) in reentryCalls() {
			let ownKeys = reentryFillEdges(of: call).map(\.key).filter { !enclosingKeys.contains($0) }
			let header = "call \(property(of: call)?.asSource ?? "root") of \(scope(of: call).instantiable.concreteInstantiable.asSource)"
			if let block = DependencyTreeGenerator.projection(of: fillReentryHidings(ofFillsOf: call, enclosingKeys: enclosingKeys), ownKeys: ownKeys, header: header) {
				blocks.insert(block)
			}
		}
		return blocks.sorted()
	}
}

extension DependencyTreeGenerator {
	/// The printed projection of what the calls in the tree rooted at `root` hide from their own fills, each call's once,
	/// sorted: every call of a seam or of another module's public mock, as `validateFills` reads them.
	static func projectedFillReentryHidings(inTreeRootedAt root: ScopeGenerator) -> [String] {
		var blocks = Set<String>()
		var generators = [root]
		while let generator = generators.popLast() {
			generators.append(contentsOf: generator.children)
			guard generator.seamCall != nil || generator.publicMockCall != nil else { continue }
			let ownKeys = generator.children.compactMap(\.fillKey) + generator.fillsStoodFor.map(\.key)
			let header = "call \(generator.property?.asSource ?? "root") of \(generator.builtInstantiable?.concreteInstantiable.asSource ?? "nothing")"
			if let block = projection(of: hiddenByReenteringCalls(ofFills: generator.children), ownKeys: ownKeys, header: header) {
				blocks.insert(block)
			}
		}
		return blocks.sorted()
	}

	/// One call's hidings of its own fills, `ownKeys`, as lines under `header`, or `nil` where they hide nothing.
	static func projection(of hidings: [String: FillReentryHidings], ownKeys: [String], header: String) -> String? {
		func describe(_ declaration: SeamSignature.Hole.UncarriedDeclaration) -> String {
			"\(declaration.property.asSource) of \(declaration.declaringType.asSource) at \(declaration.declarationLocation.map { "\($0)" } ?? "nowhere") taking \(declaration.parameterTakingType?.asSource ?? "nothing") reason \(declaration.reason) built after \(declaration.builtAfter?.asSource ?? "nothing")"
		}
		func describe(_ place: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace) -> String {
			"\(place.seamType.asSource).\(place.ownerType.asSource).\(place.property.asSource)"
		}
		var lines = [String]()
		for key in Set(ownKeys).sorted() {
			guard let hidden = hidings[key] else { continue }
			for label in hidden.pathDeclarations.keys.sorted() {
				for entry in hidden.pathDeclarations[label] ?? [] {
					lines.append("\(key) path \(label): \(describe(entry.declaration)) on \(ScopeGenerator.fillKey(of: entry.pathHole)) calling \(entry.callingType.asSource) by \(entry.callProperty.asSource) of \(entry.calledSeam.asSource)")
				}
			}
			for label in hidden.calledCopyDeclarations.keys.sorted() {
				for declaration in hidden.calledCopyDeclarations[label] ?? [] {
					lines.append("\(key) copy \(label): \(describe(declaration))")
				}
			}
			for label in hidden.fieldsOfReenteringPlaces.keys.sorted() {
				for field in hidden.fieldsOfReenteringPlaces[label] ?? [] {
					lines.append("\(key) field \(label): \(field.field.property.asSource) of \(field.field.declaringType.asSource) on \(describe(field.reenteringPlace)) by \(field.callProperty.asSource) of \(field.calledSeam.asSource)")
				}
			}
		}
		guard !lines.isEmpty else { return nil }
		return ([header] + lines).joined(separator: "\n  ")
	}
}
