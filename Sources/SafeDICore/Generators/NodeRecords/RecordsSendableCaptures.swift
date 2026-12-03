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

/// The captures a production root's world makes where a `@Sendable` function reads a wrapper that is not `Sendable`
/// from outside it (`DeclarationsAnsweringReads.sendableFunctionCapturesWrapper`), each as the tree's walk reports it
/// (`ScopeGenerator.nonSendableWrapperCaptures(ofTreeRootedAt:)`): once for each chain of types from the root to the
/// receiver, so that the error the module throws (`DependencyTreeGeneratorError.nonSendableWrapperCapturedBySendableBuilder`)
/// reads as it reads from the tree.
///
/// Made only where the module is rejected for it, so a root that captures nothing pays nothing: the walk follows every
/// path from the root, as the tree has a place for each, and stops where a call closes a cycle on a declaration of its
/// path, which builds nothing. A world whose paths take more calls than today's tree may hold places
/// (`DependencyTreeGenerator.scopeGeneratorLimitOfTodaysTree`) is left to the tree, which abandons itself for the root's
/// plan by type and reports the captures the plan's fold finds, once each, at work linear in the plan's bodies: the walk
/// stops there, so it never does more work than the tree it replaces.
///
/// A deliberate scope: a production root's world that is no seam's own, calls no seam and holds no loop of builders
/// (`NodeRecords.reportsSendableCaptures(of:seamTree:outerDeclarations:)`), and none of whose calls that close a cycle
/// passes its function a parameter (`CycleParameter`). Every other world that captures is still refused, and its tree
/// reports the error.
enum RecordsSendableCaptures {
	/// A body on the path the walk is on: the declaration, its variant, the declaration that answers each of its reads
	/// (`DeclarationsAnsweringReads`' answers, read along this path), and how many `@Sendable` functions enclose it.
	private struct Frame {
		let declaration: DeclarationID
		let variant: VariantID
		let answers: [DeclarationID]
		let sendableDepth: Int
		var nextEdgeIndex = 0
	}

	/// A `@Sendable` function on the path: the property whose builder it is, and the type that declares that property.
	private struct Builder {
		let property: Property
		let declaringType: TypeDescription
	}

	/// Whether each body on a path of the tree builds inside a `@Sendable` function because a call beneath it that closes a
	/// cycle on it is made inside one, as the tree decides it per place (`ScopeGenerator.cycleClosings`): the declarations
	/// the calls beneath a body close on, and those of them closed on from inside a `@Sendable` function, folded from the
	/// leaves up, by the body's variant and the declarations of its path.
	private struct CycleClosings<World: NodeRecordWholeWorld> {
		struct Key: Hashable {
			let variant: VariantID
			let path: [DeclarationID]
		}

		struct Closings {
			let closedOn: Set<DeclarationID>
			let closedOnFromSendableFunction: Set<DeclarationID>
			let builds: Bool
		}

		init(world: World, callLimit: Int) {
			self.world = world
			callsLeft = callLimit
		}

		private let world: World
		private var closingsByKey = [Key: Closings]()
		/// How many more calls the fold may visit before it gives the world up to the tree.
		private var callsLeft: Int

		/// Whether `variant`, the body at the end of `path`, builds inside a `@Sendable` function.
		/// `nil` where the fold visits more calls than its limit.
		mutating func builds(_ variant: VariantID, path: [DeclarationID]) -> Bool? {
			closings(of: variant, path: path)?.builds
		}

		private mutating func closings(of variant: VariantID, path: [DeclarationID]) -> Closings? {
			let key = Key(variant: variant, path: path)
			if let closings = closingsByKey[key] {
				return closings
			}
			let declaration = world.declaration(of: variant)
			var childClosedOn = Set<DeclarationID>()
			var closedOnFromSendableFunction = Set<DeclarationID>()
			for callee in world.calls(of: variant) {
				callsLeft -= 1
				guard callsLeft >= 0 else { return nil }
				let calleeDeclaration = world.declaration(of: callee)
				switch world.kind(of: calleeDeclaration) {
				case .alias, .hole:
					continue
				case .constant, .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator, .lazy, .sendableLazy:
					if path.contains(calleeDeclaration) {
						// A call that closes the cycle refers to the builder function of the body it closes on, and hands it to its
						// own `Sendable` wrapper where its property is one.
						childClosedOn.insert(calleeDeclaration)
						if world.property(of: calleeDeclaration)?.propertyType.isSendable == true {
							closedOnFromSendableFunction.insert(calleeDeclaration)
						}
					} else {
						guard let calleeClosings = closings(of: callee, path: path + [calleeDeclaration]) else { return nil }
						childClosedOn.formUnion(calleeClosings.closedOn)
						closedOnFromSendableFunction.formUnion(calleeClosings.closedOnFromSendableFunction)
					}
				}
			}
			let builds = world.property(of: declaration).map { $0.propertyType.isSendable || closedOnFromSendableFunction.contains(declaration) } ?? false
			if builds {
				closedOnFromSendableFunction.formUnion(childClosedOn)
			}
			closedOnFromSendableFunction.remove(declaration)
			let closings = Closings(closedOn: childClosedOn.subtracting([declaration]), closedOnFromSendableFunction: closedOnFromSendableFunction, builds: builds)
			closingsByKey[key] = closings
			return closings
		}
	}

	/// The captures of `world`, a production root's world that is no seam's own and calls no seam, in no order: the module
	/// sorts them into source order with every other root's. `nil` where a call that closes a cycle passes its function a
	/// parameter, whose captures only the tree finds, and where the walk would visit more than `callLimit` calls, a tree
	/// the tree's own limit abandons for the root's plan.
	static func captures(in world: some NodeRecordWholeWorld, callLimit: Int) -> [NonSendableWrapperCapture]? {
		var captures = Set<NonSendableWrapperCapture>()
		// Every call the walk visits, including those that close a cycle, bind an alias or leave a hole, so the walk counts
		// at least as many as the tree has places.
		var callsLeft = callLimit
		let root = world.rootDeclaration
		var frames = [Frame(declaration: root, variant: world.rootVariant, answers: world.reads(of: root).map { _ in -1 }, sendableDepth: 0)]
		var chain = [world.scope(of: root).instantiable.concreteInstantiable]
		var builders = [Builder]()
		// Where a cycle closes, a builder function that is no `Sendable` wrapper's is `@Sendable` where a call that closes
		// the cycle on it is made inside a `@Sendable` function beneath it, on that path of the tree.
		var cycleClosings = (0..<Int32(world.declarationCount)).contains(where: world.isOnCycle) ? CycleClosings(world: world, callLimit: callLimit) : nil

		/// The position of `label`'s read through one of `channels` among `declaration`'s reads, the first channel found.
		func readPosition(of label: String, through channels: [ReadChannel], in declaration: DeclarationID) -> Int? {
			let reads = world.reads(of: declaration)
			for channel in channels {
				for (position, readID) in reads.enumerated() {
					let read = world.read(readID)
					guard read.channel == channel, read.label >= 0, world.text(ofLabel: read.label) == label else { continue }
					return position
				}
			}
			return nil
		}

		/// The index of the frame whose body is `declaration`, the nearest one.
		func frameIndex(of declaration: DeclarationID) -> Int? {
			frames.lastIndex { $0.declaration == declaration }
		}

		/// The capture a read of `receivedProperty` makes inside the body at `readingDepth`, by the receiver at the end of
		/// `chain`, where `answeringDeclaration` declares its label: none where the declaration is no wrapper that is not
		/// `Sendable`, or is declared inside the same `@Sendable` functions.
		func capture(of receivedProperty: Property, declaredAt declarationLocation: Dependency.DeclarationLocation?, answeredBy answeringDeclaration: DeclarationID, readingDepth: Int) -> NonSendableWrapperCapture? {
			guard answeringDeclaration >= 0, let declaringIndex = frameIndex(of: answeringDeclaration) else { return nil }
			let declaringDepth = frames[declaringIndex].sendableDepth
			guard declaringDepth < readingDepth else { return nil }
			let unwrappedReceivedProperty = receivedProperty.asUnwrappedProperty
			guard let declaration = DeclarationsAnsweringReads.declarationsByLabel(madeBy: answeringDeclaration, in: world)[receivedProperty.label]?.first(where: { $0.provides(unwrappedReceivedProperty) }),
			      DeclarationsAnsweringReads.isNonSendableWrapper(declaration.property)
			else { return nil }
			let declaringInstantiable = world.scope(of: answeringDeclaration).instantiable
			let wrapperDependency = declaringInstantiable.dependencies.first { !$0.source.isReceived && $0.property == declaration.property }
			let builder = builders[declaringDepth]
			return NonSendableWrapperCapture(
				receivedProperty: receivedProperty,
				declarationLocation: declarationLocation,
				chain: chain,
				sendableBuilder: builder.property,
				sendableBuilderDeclaringType: builder.declaringType,
				capturingSeamType: nil,
				capturingFillSeamType: nil,
				capturingFillIsPassedOn: false,
				wrapperProperty: declaration.property,
				wrapperDeclaringType: wrapperDependency.map { _ in declaringInstantiable.concreteInstantiable },
				wrapperDeclarationLocation: wrapperDependency?.declarationLocation,
			)
		}

		/// Whether a read only if available of `label`, which `answeringDeclaration` declares, is passed `nil` on this path:
		/// the declaration of the label is the one still being built around the reader, the body on the path just beneath
		/// the declaring one (`DeclarationsAnsweringReads.isPassedNil`).
		func isPassedNil(_ label: String, answeredBy answeringDeclaration: DeclarationID, below frameCount: Int) -> Bool {
			guard let declaringIndex = frameIndex(of: answeringDeclaration), declaringIndex + 1 < frameCount else { return false }
			return world.property(of: frames[declaringIndex + 1].declaration)?.label == label
		}

		/// The captures of the receives the type of the body on top of the path makes.
		func judgeReceives() {
			guard let frame = frames.last, frame.sendableDepth > 0 else { return }
			for dependency in world.scope(of: frame.declaration).instantiable.dependencies {
				guard case let .received(onlyIfAvailable) = dependency.source else { continue }
				let label = dependency.property.label
				guard let position = readPosition(of: label, through: onlyIfAvailable ? [.optionalValue] : [.value], in: frame.declaration) else { continue }
				let answeringDeclaration = frame.answers[position]
				guard !onlyIfAvailable || !isPassedNil(label, answeredBy: answeringDeclaration, below: frames.count) else { continue }
				if let capture = capture(of: dependency.property, declaredAt: dependency.declarationLocation, answeredBy: answeringDeclaration, readingDepth: frame.sendableDepth) {
					captures.insert(capture)
				}
			}
		}

		judgeReceives()
		while let frame = frames.last {
			let calls = world.calls(of: frame.variant)
			guard frame.nextEdgeIndex < calls.count else {
				frames.removeLast()
				chain.removeLast()
				if let parent = frames.last {
					builders.removeLast(builders.count - parent.sendableDepth)
				}
				continue
			}
			callsLeft -= 1
			guard callsLeft >= 0 else { return nil }
			let edgeIndex = frame.nextEdgeIndex
			frames[frames.count - 1].nextEdgeIndex += 1
			let callee = calls[calls.startIndex + edgeIndex]
			let calleeDeclaration = world.declaration(of: callee)
			let calleeAnswers = world.sources(ofCall: edgeIndex, of: frame.variant).prefix(world.reads(of: calleeDeclaration).count).map { source -> DeclarationID in
				switch source.kind {
				case .none:
					-1
				case .bound:
					source.payload
				case .passedThrough:
					frame.answers[Int(source.payload)]
				}
			}
			// A call that closes a cycle on a declaration of the path builds nothing. Where a read of the function's body is
			// answered otherwise at the call than where the function is declared, the function takes it as a parameter
			// (`CycleParameter`), whose argument the tree judges: the walk leaves such a world to the tree.
			if let closedOnIndex = frameIndex(of: calleeDeclaration) {
				let ownLabel = world.property(of: calleeDeclaration)?.label
				let reads = world.reads(of: calleeDeclaration)
				for (position, readID) in reads.enumerated() where calleeAnswers[position] != frames[closedOnIndex].answers[position] {
					let read = world.read(readID)
					guard read.label < 0 || world.text(ofLabel: read.label) != ownLabel else { continue }
					return nil
				}
				continue
			}
			switch world.kind(of: calleeDeclaration) {
			case .alias:
				// An alias is bound in its parent's body, where it reads its fulfilling property.
				guard frame.sendableDepth > 0,
				      let aliasProperty = world.property(of: calleeDeclaration),
				      let aliasDependency = world.scope(of: frame.declaration).instantiable.dependencies.first(where: { $0.property == aliasProperty }),
				      case let .aliased(fulfillingProperty, _, onlyIfAvailable) = aliasDependency.source,
				      let position = readPosition(of: fulfillingProperty.label, through: onlyIfAvailable ? [.optionalValue] : [.alias, .value], in: calleeDeclaration)
				else { continue }
				let answeringDeclaration = calleeAnswers[position]
				guard !onlyIfAvailable || !isPassedNil(fulfillingProperty.label, answeredBy: answeringDeclaration, below: frames.count) else { continue }
				if let capture = capture(of: fulfillingProperty, declaredAt: aliasDependency.declarationLocation, answeredBy: answeringDeclaration, readingDepth: frame.sendableDepth) {
					captures.insert(capture)
				}
			case .hole:
				continue
			case .constant, .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator, .lazy, .sendableLazy:
				if let property = world.property(of: calleeDeclaration) {
					var buildsInSendableFunction = property.propertyType.isSendable
					if !buildsInSendableFunction, cycleClosings != nil {
						guard let builds = cycleClosings?.builds(callee, path: frames.map(\.declaration) + [calleeDeclaration]) else { return nil }
						buildsInSendableFunction = builds
					}
					if buildsInSendableFunction {
						builders.append(Builder(property: property, declaringType: world.scope(of: frame.declaration).instantiable.concreteInstantiable))
					}
				}
				frames.append(Frame(declaration: calleeDeclaration, variant: callee, answers: calleeAnswers, sendableDepth: builders.count))
				chain.append(world.scope(of: calleeDeclaration).instantiable.concreteInstantiable)
				judgeReceives()
			}
		}
		return Array(captures)
	}
}
