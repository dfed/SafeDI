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

/// The places of other modules' public mocks that a mock root's world builds inline, each with the builder `mock()` takes
/// for the places of its hole type and family that the root's calls fill, read from the world's declarations whatever label
/// the place has, so a place labeled apart from the called mock's place reads the builder as one that shares its label does.
extension MockLowering {
	/// What one walk of a world finds above each declaration: the nearest public mock of another module the world builds
	/// inline above it, and whether a `@Sendable` function above it builds it.
	private struct Above: Hashable {
		let publicMockType: TypeDescription?
		let isInsideSendableFunction: Bool
	}

	/// What two routes to a declaration differ in, each part of `Above`.
	private struct Difference: OptionSet {
		let rawValue: UInt8
		static let publicMockType = Difference(rawValue: 1 << 0)
		static let isInsideSendableFunction = Difference(rawValue: 1 << 1)
	}

	/// The builder each place of `world` reads, by declaration, from `filledCallBuilders`, the builders `mock()` takes for
	/// the places of each hole type and family its calls fill or pass up: a declaration whose nearest public mock of another module built inline above it, among
	/// `foreignPublicMocks`, is declared in a module that sees no instantiable of the type it instantiates, as
	/// `ScopeGenerator.holeBuildersByInlinePlace(in:buildersByFamily:foreignPublicMocks:)` finds such a place on a tree.
	/// A declaration reached on routes that differ only in whether a `@Sendable` function builds it reads, in each variant,
	/// the builder of that variant's family. A declaration of a hole type `mock()` takes a builder of, reached on two routes
	/// (or beneath one so reached) that differ in the public mock above it, reads in each variant the builder its read from
	/// above answers (`TypeFactsInlinePlaceBuilderReads`): a world built without that read hands back the reads to build it
	/// again with (`InlinePlaceBuilders.readsToBuildWorldWith`), and the caller asks the world built so again. One walk of the
	/// world's edges, each declaration visited once, then one pass over the declarations it reached and one over the
	/// variants of those read apart (`GenerationWork.Step.findingInlinePlaceBuildersOfMockRoot`).
	static func inlinePlaceBuilders(
		in world: some NodeRecordVariantFacts & NodeRecordVariantCount & TypeFactsWorld,
		builders filledCallBuilders: [MockFilledCallBuilder.Family: MockFilledCallBuilder],
		foreignPublicMocks: [TypeDescription: SeamResolution.ForeignPublicMock],
	) throws -> InlinePlaceBuilders {
		guard !filledCallBuilders.isEmpty, !foreignPublicMocks.isEmpty else { return InlinePlaceBuilders() }
		let root = world.rootDeclaration
		var aboveByDeclaration = [DeclarationID: Above]()
		var instantiatedTypeByDeclaration = [DeclarationID: TypeDescription]()
		aboveByDeclaration[root] = Above(publicMockType: nil, isInsideSendableFunction: false)
		var pending = [root]
		var answeredApart = [(DeclarationID, Difference)]()
		var visits = 0
		defer {
			GenerationWork.record(visits, by: .findingInlinePlaceBuildersOfMockRoot)
		}
		while let declaration = pending.popLast() {
			guard let above = aboveByDeclaration[declaration] else { continue }
			let scope = world.scope(of: declaration)
			let instantiable = scope.instantiable
			// A call's places are the call's, and its children are its fills, which the caller's module builds where the call
			// is: a fill is beneath the public mock above the call, not the called one.
			let isCall = scope.publicMockCall != nil
			let publicMockAboveChildren = declaration == root ? nil : (!isCall && foreignPublicMocks[instantiable.concreteInstantiable] != nil ? instantiable.concreteInstantiable : above.publicMockType)
			let childAbove = Above(
				publicMockType: publicMockAboveChildren,
				isInsideSendableFunction: above.isInsideSendableFunction || (declaration != root && NodeRecords.isBuiltInSendableFunction(declaration, in: world)),
			)
			for child in world.edges(from: declaration) {
				visits += 1
				guard let property = world.property(of: child) else { continue }
				if let known = aboveByDeclaration[child] {
					// Two routes answer apart: the world does not say which builder the place, or a place beneath it, reads,
					// which matters only where a builder of its hole type exists (checked once the walk is done).
					var difference = Difference()
					if known.publicMockType != childAbove.publicMockType {
						difference.insert(.publicMockType)
					}
					if known.isInsideSendableFunction != childAbove.isInsideSendableFunction {
						difference.insert(.isInsideSendableFunction)
					}
					if !difference.isEmpty {
						answeredApart.append((child, difference))
					}
				} else {
					// A declaration is a property of one type, so every route reads one instantiated type of it.
					instantiatedTypeByDeclaration[child] = instantiable.dependencies.first { $0.property == property }?.asInstantiatedType ?? property.typeDescription.asInstantiatedType
					aboveByDeclaration[child] = childAbove
					pending.append(child)
				}
			}
		}
		// A declaration reached on two routes that answer apart, and every declaration beneath it that the routes still answer
		// apart, has no one builder; it is refused only where `mock()` takes a builder of its hole type, of either family. A
		// public mock built inline is the public mock above its children on every route, and a declaration built in a
		// `@Sendable` function builds its children inside one on every route, so the routes answer its children alike in that
		// part: a cycle that closes on a public mock built inline reaches it beneath itself and outside it, and its places
		// read one builder. Each declaration is met again only where its difference grows, at most twice.
		var apart = [DeclarationID: Difference]()
		while let (declaration, difference) = answeredApart.popLast() {
			guard !(apart[declaration]?.isSuperset(of: difference) ?? false) else { continue }
			var beneath = apart[declaration, default: []].union(difference)
			apart[declaration] = beneath
			visits += 1
			let scope = world.scope(of: declaration)
			if declaration == root || (scope.publicMockCall == nil && foreignPublicMocks[scope.instantiable.concreteInstantiable] != nil) {
				beneath.remove(.publicMockType)
			}
			if declaration == root || NodeRecords.isBuiltInSendableFunction(declaration, in: world) {
				beneath.remove(.isInsideSendableFunction)
			}
			guard !beneath.isEmpty else { continue }
			answeredApart.append(contentsOf: world.edges(from: declaration).map { ($0, beneath) })
		}
		let holeTypesOfBuilders = Set(filledCallBuilders.keys.map(\.holeType))
		var sight = ScopeGenerator.DeclaringModulesSight()
		var builders = InlinePlaceBuilders()
		var declarationsApartInSendableFunctions = Set<DeclarationID>()
		// A place of a hole type `mock()` takes a builder of, reached on routes that differ in the public mock above it, reads
		// its builder from above (`TypeFactsInlinePlaceBuilderReads`), by the position of that read among its reads where the
		// world reads it.
		var builderReadPositionByDeclaration = [DeclarationID: Int]()
		var labelByReader = [DeclarationID: String]()
		var instantiatedTypeByLabel = [String: TypeDescription]()
		for (declaration, above) in aboveByDeclaration.sorted(by: { $0.key < $1.key }) {
			visits += 1
			guard let property = world.property(of: declaration), let instantiatedType = instantiatedTypeByDeclaration[declaration] else { continue }
			// Routes that differ only in whether a `@Sendable` function builds the place reach it in bodies of two families,
			// each a variant of its own whose function is `@Sendable` or not (`TypeFactsWorld.buildsInSendableFunction(_:)`), so
			// each body reads the builder of its own family, as 2.4.5's walk reads `mock()`'s plain builder outside the
			// `@Sendable` function only.
			if let difference = apart[declaration] {
				guard difference.contains(.publicMockType) else {
					declarationsApartInSendableFunctions.insert(declaration)
					continue
				}
				let holeType = Self.holeType(of: property, instantiating: instantiatedType)
				guard holeTypesOfBuilders.contains(holeType) else { continue }
				let label = TypeFactsInlinePlaceBuilderReads.label(of: holeType)
				labelByReader[declaration] = label
				instantiatedTypeByLabel[label] = instantiatedTypeByLabel[label] ?? instantiatedType
				if let position = world.reads(of: declaration).firstIndex(where: { world.read($0).channel == .inlinePlaceBuilder }) {
					builderReadPositionByDeclaration[declaration] = position - world.reads(of: declaration).startIndex
				}
				continue
			}
			guard let builder = try builder(of: declaration, property: property, instantiatedType: instantiatedType, publicMockType: above.publicMockType, isInsideSendableFunction: above.isInsideSendableFunction) else { continue }
			// A wrapper that forwards values hands them to the builder, which takes the forwarded values alone, so its function
			// calls the builder with its construction's arguments of those values, whatever else the construction receives
			// (`NodeRecords.readingInlinePlaceBuilder(_:of:variant:in:)`).
			builders.byDeclaration[declaration] = builder
		}
		// A world built without those reads is built again with them, once: each public mock of another module the world
		// builds inline binds every label read, to `mock()`'s builder where its module cannot see the type the label's hole
		// type instantiates.
		guard builderReadPositionByDeclaration.count == labelByReader.count else {
			var answersByBinder = [DeclarationID: [String: Bool]]()
			for declaration in aboveByDeclaration.keys.sorted() where declaration != root {
				let scope = world.scope(of: declaration)
				guard scope.publicMockCall == nil, let publicMock = foreignPublicMocks[scope.instantiable.concreteInstantiable] else { continue }
				var answers = [String: Bool]()
				for (label, instantiatedType) in instantiatedTypeByLabel.sorted(by: { $0.key < $1.key }) {
					visits += 1
					answers[label] = try !sight.sees(instantiatedType, declaredBesides: publicMock)
				}
				answersByBinder[declaration] = answers
			}
			builders.readsToBuildWorldWith = TypeFactsInlinePlaceBuilderReads(labelByReader: labelByReader, answersByBinder: answersByBinder)
			return builders
		}
		guard !declarationsApartInSendableFunctions.isEmpty || !builderReadPositionByDeclaration.isEmpty else { return builders }
		for variant in 0..<Int32(world.variantCount) {
			let declaration = world.declaration(of: variant)
			guard let property = world.property(of: declaration), let instantiatedType = instantiatedTypeByDeclaration[declaration] else { continue }
			if let position = builderReadPositionByDeclaration[declaration] {
				// The variant reads `mock()`'s builder where a public mock above it that cannot see the type answers its read,
				// and none where nothing does, or one that sees the type declares it.
				visits += 1
				let keys = world.keys(of: variant)
				guard keys[keys.startIndex + position] >= 0 else { continue }
				if let builder = builder(ofFamilyOf: declaration, property: property, instantiatedType: instantiatedType, isInsideSendableFunction: world.buildsInSendableFunction(variant)) {
					builders.byVariant[variant] = builder
				}
			} else if declarationsApartInSendableFunctions.contains(declaration), let above = aboveByDeclaration[declaration] {
				visits += 1
				if let builder = try builder(of: declaration, property: property, instantiatedType: instantiatedType, publicMockType: above.publicMockType, isInsideSendableFunction: world.buildsInSendableFunction(variant)) {
					builders.byVariant[variant] = builder
				}
			}
		}
		return builders

		/// The builder `declaration`'s place reads beneath `publicMockType`, inside a `@Sendable` function or not, `nil`
		/// where the module of that public mock sees the type the place instantiates, or `mock()` takes no builder of the
		/// place's family, or the place builds nothing.
		func builder(of declaration: DeclarationID, property: Property, instantiatedType: TypeDescription, publicMockType: TypeDescription?, isInsideSendableFunction: Bool) throws -> MockFilledCallBuilder? {
			guard let publicMockType,
			      let publicMock = foreignPublicMocks[publicMockType],
			      try !sight.sees(instantiatedType, declaredBesides: publicMock)
			else { return nil }
			return builder(ofFamilyOf: declaration, property: property, instantiatedType: instantiatedType, isInsideSendableFunction: isInsideSendableFunction)
		}

		/// The builder of the family `declaration`'s place reads beneath a public mock whose module does not see the type it
		/// instantiates, inside a `@Sendable` function or not, `nil` where `mock()` takes no builder of that family, or the
		/// place builds nothing.
		func builder(ofFamilyOf declaration: DeclarationID, property: Property, instantiatedType: TypeDescription, isInsideSendableFunction: Bool) -> MockFilledCallBuilder? {
			let family = MockFilledCallBuilder.Family(
				holeType: Self.holeType(of: property, instantiating: instantiatedType),
				isSendable: isInsideSendableFunction || NodeRecords.isBuiltInSendableFunction(declaration, in: world) || property.propertyType.isSendable,
			)
			guard let builder = filledCallBuilders[family], Self.buildsItsValue(world.kind(of: declaration)) else { return nil }
			return builder
		}
	}

	/// The builder `mock()` takes that each place of another module's public mock a world builds inline reads
	/// (`inlinePlaceBuilders(in:builders:foreignPublicMocks:)`): by declaration where every route to it reads one, and by
	/// variant where routes differ only in whether a `@Sendable` function builds it.
	struct InlinePlaceBuilders: Sendable {
		var byDeclaration = [DeclarationID: MockFilledCallBuilder]()
		var byVariant = [VariantID: MockFilledCallBuilder]()
		/// The reads a world that does not say which builder a place reads is built again with, so that it says
		/// (`TypeFactsInlinePlaceBuilderReads`); `nil` where it says.
		var readsToBuildWorldWith: TypeFactsInlinePlaceBuilderReads?
	}

	/// The hole type of a place, `property`, that instantiates `instantiatedType`, as `mock()`'s builders are keyed.
	private static func holeType(of property: Property, instantiating instantiatedType: TypeDescription) -> SeamSignature.HoleType {
		SeamSignature.HoleType(instantiatedType: instantiatedType.spelledCanonically, builtType: property.typeDescription.builtTypeOfWrapper.spelledCanonically)
	}

	/// Whether a place of `kind` builds its value, and so reads the builder in its own function's construction
	/// (`NodeRecords.readingInlinePlaceBuilder(_:of:variant:in:)`): a constant, and a wrapper, whose function its wrapper calls
	/// each time it builds the value, so the wrapper built around that function hands out what the builder returns, as
	/// the wrapper made of the builder itself would; a `Sendable` wrapper's function is `@Sendable`, and so is the builder
	/// it reads, of the `@Sendable` family. An alias or a hole builds nothing: it reads the value of the place it names,
	/// which reads the builder.
	private static func buildsItsValue(_ kind: TypeFactsKind) -> Bool {
		switch kind {
		case .constant,
		     .instantiator,
		     .erasedInstantiator,
		     .lazy,
		     .sendableInstantiator,
		     .sendableErasedInstantiator,
		     .sendableLazy:
			true
		case .alias,
		     .hole:
			false
		}
	}
}
