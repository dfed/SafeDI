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

extension NodeRecords {
	/// The claim of `declaration`, a node of a mock root's world, as `mockUnavailableDependency` where it stands for a property
	/// instantiated only if available that no declaration fulfills (`ConstructionScope.isUnavailableDependency`): as
	/// production's kind does, it discharges stage 1's refusal of an unavailable dependency, and of a type with no
	/// initializer, since the node builds nothing. `nil` for any other node.
	static func mockUnavailableDependencyClaim(of declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> NodeRecordClaim? {
		guard world.scope(of: declaration).isUnavailableDependency else { return nil }
		return NodeRecordClaim(kind: .mockUnavailableDependency, discharges: [.unavailableOrInlineSeam, .noInitializer])
	}

	/// The record of `declaration`'s place, a node of kind `mockUnavailableDependency`: production's record of an
	/// unavailable dependency (`unavailableDependencyRecord(of:in:)`), bound to the override `mock()` takes of the
	/// property where production writes `nil`. `mock()` binds the override before its nodes, under the override's name
	/// (`MockLowering.lowerMockRootWithTree`'s binding lines), so the record reads that name as any value received from
	/// above is read, by capture, wherever the type that declares the property is built. Where the name is the
	/// property's label the record is no place (`isBoundBeforeMockNodes(_:in:)`). Where the override is named apart, the
	/// record binds the label to that name. Where `mock()` takes no override, as of a property declared only inside
	/// `@Sendable` functions, the property is bound to `nil`.
	static func mockUnavailableDependencyRecord(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) throws(NodeRecordRefusal) -> AliasPlaceRecord {
		let record = try unavailableDependencyRecord(of: declaration, in: world)
		guard let name = world.mockRootNames.unavailableDependencyOverrideName(of: record.property) else { return record }
		// The walk binds the property to `nil` where a `@Sendable` function builds the type that declares it, and the
		// override only outside one. A node some `@Sendable` function's tree reaches carries production's text, which binds
		// `nil`, for a place in a `@Sendable` function (`AliasPlaceRecord.textInsideSendableFunctions`), which the engine
		// writes in each body that builds the type inside one. Every world that makes records folds which nodes are reached so
		// once ahead of its walk (`NodeRecordParentFacts.reachedInsideSendableFunctionAnswers`): a whole world, and a row's
		// world, from the shared graph's parents (`MockWorldsRowWorld`). A world that folded none keeps the walk.
		let reachedInsideSendableFunction = world.reachedInsideSendableFunctionAnswers
		guard !reachedInsideSendableFunction.isEmpty else { throw traced(NodeRecordRefusal.sendable) }
		let textInsideSendableFunctions = world.isReachedInsideSendableFunction(declaration) ? record.text : nil
		guard name != record.property.label else {
			// Outside every `@Sendable` function the node reads `mock()`'s binding of the label, so its place there is empty.
			var alias = AliasPlaceRecord(property: record.property, fulfillingProperty: nil, text: "", reads: [])
			alias.textInsideSendableFunctions = textInsideSendableFunctions
			return alias
		}
		let override = Property(label: name, typeDescription: record.property.typeDescription)
		// The read is marked, so that the engine refuses a layout that would read the override inside a `@Sendable` function.
		var read = PlaceRead(argumentLabel: record.property.label, label: name, property: override, source: .binding(label: name))
		read.staysOutsideSendableFunctions = true
		var alias = AliasPlaceRecord(property: record.property, fulfillingProperty: nil, text: "let \(record.property.asSource) = \(name)", reads: [read])
		alias.textInsideSendableFunctions = textInsideSendableFunctions
		return alias
	}

	/// Whether some body that builds each declaration of `world`, a mock root's world, is built in a `@Sendable` function or
	/// beneath one (`sendableFunction`): a parent, or a parent's parent up to the root, other than the declaration itself, is
	/// a `Sendable` wrapper's node (`isBuiltInSendableFunction(_:in:)`); and whether one is built beneath an actor's
	/// argument or a cycle (`actorArgumentOrCycle`): a parent, or a parent's parent up to the root, is an actor the mock
	/// builds with its initializer (`isActorBuiltWithInitializer(_:in:)`), whose arguments are built to be sent to it, or a
	/// node on a cycle, whose functions are shared by every place the cycle is entered from. Both reach through every
	/// parent, those on a cycle too. Linear in its declarations and parent edges: each node built in a `@Sendable` function
	/// hands itself, as a source, down its child edges, and a declaration keeps at most two distinct sources, so it is
	/// handed on at most twice; each child of an actor or of a node on a cycle marks its tree once, a declaration marked
	/// handing on nothing again. A declaration is reached inside a `@Sendable` function when a source other than itself
	/// reaches it; a node that reaches itself only around a cycle is not, as the walk, which never asks a declaration of
	/// itself, answers.
	static func reachedInsideAnswers(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> (sendableFunction: [Bool], actorArgumentOrCycle: [Bool]) {
		let declarationCount = world.declarationCount
		// Each declaration read, each child edge appended, each source popped, and each declaration marked or met marked.
		var work = declarationCount
		defer { GenerationWork.record(work, by: .findingAncestorsBuiltInSendableFunction) }
		var children = [[DeclarationID]](repeating: [], count: declarationCount)
		for declaration in 0..<Int32(declarationCount) {
			for parent in world.parents(of: declaration) {
				work += 1
				children[Int(parent.parent)].append(declaration)
			}
		}
		// The first two distinct sources that reach each declaration.
		var sources = [[DeclarationID]](repeating: [], count: declarationCount)
		var pending = [(declaration: DeclarationID, source: DeclarationID)]()
		var actorArgumentOrCycle = [Bool](repeating: false, count: declarationCount)
		var pendingBeneathActorOrCycle = [DeclarationID]()
		for source in 0..<Int32(declarationCount) {
			if isBuiltInSendableFunction(source, in: world) {
				for child in children[Int(source)] {
					pending.append((child, source))
				}
			}
			if isActorBuiltWithInitializer(source, in: world) || world.isOnCycle(source) {
				pendingBeneathActorOrCycle += children[Int(source)]
			}
		}
		while let (declaration, source) = pending.popLast() {
			work += 1
			guard sources[Int(declaration)].count < 2, !sources[Int(declaration)].contains(source) else { continue }
			sources[Int(declaration)].append(source)
			for child in children[Int(declaration)] {
				pending.append((child, source))
			}
		}
		while let declaration = pendingBeneathActorOrCycle.popLast() {
			work += 1
			guard !actorArgumentOrCycle[Int(declaration)] else { continue }
			actorArgumentOrCycle[Int(declaration)] = true
			pendingBeneathActorOrCycle += children[Int(declaration)]
		}
		let sendableFunction = (0..<Int32(declarationCount)).map { declaration in
			sources[Int(declaration)].contains { $0 != declaration }
		}
		return (sendableFunction, actorArgumentOrCycle)
	}

	/// Whether `declaration`, a node of a mock root's world, is a property nothing fulfills whose override `mock()` binds
	/// before its nodes under the property's own label. That binding is the declaration every type that declares the
	/// property reads, the root among them, so the node is no place of any body: a line that bound the label again would
	/// declare it twice in `mock()`'s body. A node some `@Sendable` function's tree reaches is a place, whose text binds `nil`
	/// there (`mockUnavailableDependencyRecord(of:in:)`).
	static func isBoundBeforeMockNodes(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Bool {
		guard world.isMockWorld, world.scope(of: declaration).isUnavailableDependency, let property = world.property(of: declaration) else { return false }
		let reachedInsideSendableFunction = world.reachedInsideSendableFunctionAnswers
		guard reachedInsideSendableFunction.isEmpty || !world.isReachedInsideSendableFunction(declaration) else { return false }
		return world.mockRootNames.unavailableDependencyOverrideName(of: property) == property.label
	}
}
