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
	/// A receive a node of a mock root's world binds again under its label at the top of its builder function, from the
	/// name the mock root binds the value apart under (`MockRootNames.namesBoundAgain`): a child of the root's level, a
	/// parameter of `mock()` or an override of what the tree receives only if available, each named apart from another form
	/// of its label, or a builder a call of another module's public mock passes up, which `mock()` binds under its internal
	/// name.
	struct MockReceiveBoundAgain: Equatable {
		/// The receive, as the node's type declares it.
		let property: Property
		/// The declaration the mock root binds apart, which the binding reads; `nil` for a binding to `nil` of the name
		/// itself, which a node whose required receive pins that declaration makes for everything it builds
		/// (`MockNamesReadApart.bindNamesToNil(beneathPinsFoundBy:)`).
		let nameApart: Property?

		/// The place of the binding, the first statement of the node's builder function, as the mock's walk writes it
		/// (as 2.4.6's tree walk did), read as a rename of the name is, so the function is
		/// handed the name as it is any value it reads.
		var place: GeneratedCode {
			// A builder a call passes up is received `@escaping`, which no binding spells.
			let type = property.typeDescription.strippingEscaping
			let record = if let nameApart {
				AliasPlaceRecord(
					property: Property(label: property.label, typeDescription: type),
					fulfillingProperty: Property(label: nameApart.label, typeDescription: type),
					text: "let \(property.label): \(type.asSource) = \(nameApart.label)",
				)
			} else {
				AliasPlaceRecord(property: property, fulfillingProperty: nil, text: "let \(property.label): \(type.asSource) = nil", reads: [], bindsNil: true)
			}
			let text = record.text
			return .indented(
				.place(PlacePlan(code: .text(text), record: .alias(record))),
				by: ScopeGenerator.standardIndent,
			)
		}
	}

	/// What each variant of a mock root's world reads under a name the mock root binds apart, by variant.
	struct MockNamesReadApart {
		/// The receives each variant binds again under their labels at the top of its builder function.
		var receivesBoundAgain: [[MockReceiveBoundAgain]]
		/// The name each variant's construction passes a receive of a lazy wrapper `mock()` makes of an instance it takes
		/// (`MockRootNames.wrapperBindingName(of:)`), by the receive's property, as the walk passes it by name, never bound
		/// again under its label, which would hide the instance from the receives by value beside it.
		var wrapperArgumentNames: [[Property: String]]
		/// The lazy wrapper `mock()` names apart whose instance each variant's construction passes a receive by value, by the
		/// receive's property, where the mock root binds the label itself to another value, a default-valued parameter of
		/// `mock()`: the walk passes the wrapper's `instance` there.
		var instanceArgumentNames: [VariantID: [Property: String]] = [:]
		/// The receives only if available of each variant that calls another module's public mock which its construction passes
		/// a lazy wrapper `mock()` names apart (`wrapperArgumentNames`), where the mock root's own parameter of the label holds
		/// another type: the walk looks the root's names apart up by type, so the call is passed the wrapper's instance even
		/// where the answers find the root's parameter and pass `nil` (`removeReceivesBoundAgain(passedNilBy:)`).
		var wrapperArgumentsReadPastRootParameters: [VariantID: Set<Property>] = [:]
		/// The name each variant that is a rename of such a wrapper, or of a value the root names apart, reads, as the walk
		/// reads it by name.
		var namesReadByRenames: [VariantID: String]
		/// The name of the lazy wrapper whose instance each variant that is a rename of a value reads, where the mock root
		/// names the wrapper apart and no value of the renamed label, as the walk reads it by name.
		var wrapperNamesReadByRenames: [VariantID: String] = [:]
		/// The receives only if available each variant is passed `nil` for wherever its type is built beneath the mock
		/// root's bindings of their labels (`MockRootNames.passesNilWhereverBuilt(toReceiveOf:on:)`), unless a sibling
		/// built before it declares what the receive reads (`OnlyIfAvailableAnswers`).
		var receivesPassedNil: [Set<Property>]
		/// The names apart the mock root's call of each variant passes `nil`, which its function takes as parameters: the
		/// call is beneath a required receive of the mock root's own type that pins them, and another call of the variant
		/// is not (`OnlyIfAvailableAnswers.rootCallsPinningReceives(of:)`).
		var namesPassedNilByRootCall: [VariantID: Set<String>] = [:]
		/// The labels each variant reads that two of its calls see under different names apart, where no parent can bind
		/// the name again (`mockNamesReadApart(in:)`): the variant's one function takes each as a cycle parameter, which
		/// each call passes the name its body sees (`namesApartSeenInBodies`). Empty where every call sees the same names.
		var labelsReadSeenApart: [VariantID: Set<String>] = [:]
		/// The names apart each variant's builder function sees, by label and type, for the variants a call of a variant of
		/// `labelsReadSeenApart` is made in: what a call made in that body passes for such a label.
		var namesApartSeenInBodies: [VariantID: [String: [TypeDescription: String]]] = [:]
		/// The labels two calls of one variant see under different names apart unless a node that declares the label binds
		/// its names apart again (`mockNamesReadApart(in:)`): a variant on a cycle that binds a receive of such a label again
		/// takes the name apart as its cycle parameter, which each call passes the binding nearest it.
		var labelsSeenApartByCalls: Set<String> = []

		/// Leaves each variant's construction no label it reads seen apart (`labelsReadSeenApart`) under the name the mock root
		/// binds its wrapper apart (`wrapperArgumentNames`), which every call of the variant's one function would read: in a
		/// world with no cycle the function takes the label as a parameter, which each call passes the name its body sees,
		/// the root's call that wrapper's name, so a call beneath a declaration of the label is handed that declaration, as
		/// 2.4.5 hands it (families seed 748).
		mutating func passLabelsReadSeenApartAsParameters() {
			for (variant, labels) in labelsReadSeenApart {
				wrapperArgumentNames[Int(variant)] = wrapperArgumentNames[Int(variant)].filter { !labels.contains($0.key.label) }
			}
		}

		/// Leaves each variant only the receives it binds again or reads by a wrapper's name that it is not passed `nil` for:
		/// a receive only if available whose name apart is not built where the variant is, as `answers` find it, binds and
		/// reads nothing, as the walk binds nothing for a receive it passes `nil` (`ScopeGenerator.bodyUnavailableProperties(_:)`).
		mutating func removeReceivesBoundAgain(passedNilBy answers: OnlyIfAvailableAnswers) {
			for variant in receivesBoundAgain.indices {
				let unavailableProperties = answers.unavailableProperties(of: VariantID(variant))
				guard !unavailableProperties.isEmpty else { continue }
				// A receive by value of a lazy wrapper's instance binds the wrapper under its label, which it reads only where it
				// is not passed `nil`.
				receivesBoundAgain[variant].removeAll { receive in
					unavailableProperties.contains(receive.property) || receive.property.asLazilyInstantiatedInstanceProperty.map { instance in unavailableProperties.contains { $0.asUnwrappedProperty == instance } } == true
				}
				// Nor does it read the wrapper `mock()` binds apart under its label, which the construction would pass in place of
				// `nil` (graph fuzzer base corpus, seed 265: a receive of the label as another type hides the mock root's).
				for property in unavailableProperties where wrapperArgumentsReadPastRootParameters[VariantID(variant)]?.contains(property) != true {
					wrapperArgumentNames[variant][property] = nil
				}
			}
		}

		/// The name apart of the mock root's binding that `variant`'s construction reads for `property`, a receive only if
		/// available that a required receive pins at only some calls: a receive bound again under its label from the name
		/// apart is passed the name instead (`wrapperArgumentNames`), so its one function takes the name as a parameter. A
		/// receive passed the name already, since a read beneath it reads the label's own binding
		/// (`mockNamesReadApart(in:bindingAgainNamesForwarded:)`), or since another pin of it moved it there, reads that name.
		/// - Throws: `onlyIfAvailableAnsweredApart` where the receive reads no name of its own form, such as a lazy wrapper's,
		///   or its variant is a call of another module's public mock, whose record passes no name.
		private mutating func nameApartRead(byPinnedReceive property: Property, of variant: Int, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources & NodeRecordRootBody) throws(NodeRecordRefusal) -> String {
			guard world.scope(of: world.declaration(of: VariantID(variant))).publicMockCall == nil else { throw .onlyIfAvailableAnsweredApart }
			if let index = receivesBoundAgain[variant].firstIndex(where: { $0.property == property }) {
				guard let nameApart = receivesBoundAgain[variant][index].nameApart, nameApart.typeDescription.unwrapped == property.asUnwrappedProperty.typeDescription else { throw .onlyIfAvailableAnsweredApart }
				receivesBoundAgain[variant].remove(at: index)
				wrapperArgumentNames[variant][property] = nameApart.label
				return nameApart.label
			} else {
				guard let name = wrapperArgumentNames[variant][property],
				      let namesApart = world.mockRootNames.namesBoundAgain[property.label],
				      namesApart[property.typeDescription] == name || namesApart[property.typeDescription.unwrapped] == name
				else { throw .onlyIfAvailableAnsweredApart }
				return name
			}
		}

		/// Passes `variant`, whose receive only if available `property` reads the mock root's binding under the label itself
		/// (no name apart, as of an override of what the tree receives only if available that no other form of the label
		/// shares), the label as a parameter, which each pinning variant binds to `nil` for everything it builds, as a name
		/// apart is (`bindNamesToNil(beneathPinsFoundBy:in:)`). A pinning variant's own receive of the label, which it binds
		/// again under the label from the name the mock root binds it apart, is passed that name instead, so its body holds
		/// the label only as the `nil` its calls hand on.
		/// - Throws: `onlyIfAvailableAnsweredApart` where the variant calls another module's public mock, whose record passes
		///   no name, or a pinning variant declares the label or reads it otherwise than from a name apart.
		private mutating func passLabelBoundUnderItself(_ property: Property, to variant: Int, boundToNilBy pinningVariants: Set<VariantID>, into namesBoundToNil: inout [Int: Set<Property>], in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources & NodeRecordRootBody) throws(NodeRecordRefusal) {
			guard world.scope(of: world.declaration(of: VariantID(variant))).publicMockCall == nil, !Self.namesApart(property, in: world) else { throw .onlyIfAvailableAnsweredApart }
			try bindLabelToNil(Property(label: property.label, typeDescription: .optional(property.typeDescription.unwrapped)), in: pinningVariants, into: &namesBoundToNil, in: world)
			wrapperArgumentNames[variant][property] = property.label
		}

		/// Whether the mock root names `property`'s form, or its unwrapped form, apart from the label, so that a read of the
		/// label itself, with no name apart, finds a binding made below the root rather than the root's own.
		private static func namesApart(_ property: Property, in world: some NodeRecordVariantFacts) -> Bool {
			guard let namesApart = world.mockRootNames.namesBoundAgain[property.label] else { return false }
			return namesApart[property.typeDescription] != nil || namesApart[property.typeDescription.unwrapped] != nil
		}

		/// Binds `property`, an optional of the label the mock root binds under itself, to `nil` first in the builder function
		/// of each of `pinningVariants`. A pinning variant's own receive of the label, which it binds again under the label from
		/// the name the mock root binds it apart, is passed that name instead, so its body holds the label only as the `nil` its
		/// calls hand on.
		/// A pinning variant's own receive of the label only if available, in the form bound to `nil`, is beneath the pin too
		/// and reads that `nil`, as 2.4.5 passes it (release acceptance seed 2005).
		/// - Throws: `onlyIfAvailableAnsweredApart` where a pinning variant declares the label or reads it otherwise than from a
		///   name apart or as that receive.
		private mutating func bindLabelToNil(_ property: Property, in pinningVariants: Set<VariantID>, into namesBoundToNil: inout [Int: Set<Property>], in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources & NodeRecordRootBody) throws(NodeRecordRefusal) {
			let label = property.label
			for pinningVariant in pinningVariants.sorted() where pinningVariant != world.rootVariant {
				let scope = world.scope(of: world.declaration(of: pinningVariant))
				guard !scope.declaredLabels.contains(label) else { throw .onlyIfAvailableAnsweredApart }
				if let index = receivesBoundAgain[Int(pinningVariant)].firstIndex(where: { $0.property.label == label && $0.nameApart != nil }), let nameApart = receivesBoundAgain[Int(pinningVariant)][index].nameApart {
					wrapperArgumentNames[Int(pinningVariant)][receivesBoundAgain[Int(pinningVariant)][index].property] = nameApart.label
					receivesBoundAgain[Int(pinningVariant)].remove(at: index)
				}
				guard !receivesBoundAgain[Int(pinningVariant)].contains(where: { $0.property.label == label }),
				      scope.instantiable.dependencies.allSatisfy({ $0.property.label != label || wrapperArgumentNames[Int(pinningVariant)][$0.property] != nil || ($0.source == .received(onlyIfAvailable: true) && $0.property == property) })
				else { throw .onlyIfAvailableAnsweredApart }
				namesBoundToNil[Int(pinningVariant), default: []].insert(property)
			}
		}

		/// Binds, first in the builder function of each variant whose required receive pins a name apart for only some
		/// calls of a variant beneath it, as `answers` find them, that name to `nil`, and passes the variant beneath the
		/// name itself in place of a binding of it under the receive's label: its one function, which serves every call,
		/// then takes the name as a parameter, which a call beneath the pin passes `nil` and every other call the mock
		/// root's binding, where the walk writes two functions, one of which passes `nil`. A parameter in place of a
		/// rebinding, for mocks only, since production rejects the receive that makes the pin.
		/// The mock root binds nothing to `nil`: it has no builder function. A call beneath its own pin made before it binds
		/// the name passes `nil` for a name not declared yet, and the function of one made after binds it
		/// (`OnlyIfAvailableAnswers`).
		/// - Throws: `onlyIfAvailableAnsweredApart` where the receive reads no name of its own unwrapped form or its
		///   optional, such as a lazy wrapper's, or its variant is a call of another module's public mock, whose record
		///   passes no name.
		mutating func bindNamesToNil(beneathPinsFoundBy answers: OnlyIfAvailableAnswers, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources & NodeRecordRootBody) throws(NodeRecordRefusal) {
			var namesBoundToNil = [Int: Set<Property>]()
			for variant in receivesBoundAgain.indices {
				for (property, pinningVariants) in answers.variantsPinningReceives(of: VariantID(variant)).sorted(by: { $0.key < $1.key }) {
					guard receivesBoundAgain[variant].contains(where: { $0.property == property }) || wrapperArgumentNames[variant][property] != nil else {
						try passLabelBoundUnderItself(property, to: variant, boundToNilBy: pinningVariants, into: &namesBoundToNil, in: world)
						continue
					}
					let name = try nameApartRead(byPinnedReceive: property, of: variant, in: world)
					for pinningVariant in pinningVariants where pinningVariant != world.rootVariant {
						namesBoundToNil[Int(pinningVariant), default: []].insert(Property(label: name, typeDescription: .optional(property.typeDescription.unwrapped)))
					}
				}
			}
			for variant in receivesBoundAgain.indices {
				for (property, calledVariants) in answers.rootCallsPinningReceives(of: VariantID(variant)) {
					let name = try nameApartRead(byPinnedReceive: property, of: variant, in: world)
					for calledVariant in calledVariants {
						namesPassedNilByRootCall[calledVariant, default: []].insert(name)
					}
				}
			}
			for variant in receivesBoundAgain.indices {
				let pinningVariants = answers.variantsPinningRename(of: VariantID(variant))
				guard !pinningVariants.isEmpty else { continue }
				// A rename pinned at only some calls reads the mock root's name apart of its fulfilling label, which each
				// pinning variant binds to `nil` (`OnlyIfAvailableAnswers.variantsPinningRename(of:)`).
				guard let fulfillingProperty = renamedProperty(of: world.declaration(of: VariantID(variant)), in: world) else { throw .onlyIfAvailableAnsweredApart }
				guard let name = namesReadByRenames[VariantID(variant)] else {
					// A rename of the label the mock root binds under itself reads that label, which each pinning variant binds
					// to `nil` in its place.
					let boundToNil = Property(label: fulfillingProperty.label, typeDescription: .optional(fulfillingProperty.typeDescription.unwrapped))
					guard !Self.namesApart(boundToNil, in: world) else { throw .onlyIfAvailableAnsweredApart }
					try bindLabelToNil(boundToNil, in: pinningVariants, into: &namesBoundToNil, in: world)
					namesReadByRenames[VariantID(variant)] = fulfillingProperty.label
					continue
				}
				for pinningVariant in pinningVariants {
					namesBoundToNil[Int(pinningVariant), default: []].insert(Property(label: name, typeDescription: .optional(fulfillingProperty.typeDescription.unwrapped)))
				}
			}
			for (variant, names) in namesBoundToNil {
				receivesBoundAgain[variant].insert(contentsOf: names.sorted().map { MockReceiveBoundAgain(property: $0, nameApart: nil) }, at: 0)
			}
		}
	}

	/// What each variant of a mock root's world reads under a name the mock root binds apart, read from the names the mock
	/// root binds apart (`MockRootNames.namesBoundAgain`) and the lazy wrappers `mock()` makes of the instances it takes
	/// (`MockRootNames.wrapperBindingNames`). A node reads a name apart where no node above it, below the root, declares its
	/// label, as the walk prunes them (`MockLowering.removingRenames(hiddenBy:from:)`): each node's own children and, for a
	/// wrapper, its forwarded properties hide the label from the scopes beneath. A receive named apart is bound again under
	/// its label at the top of the node's builder function, in the order its type declares the receives, as the walk binds
	/// it; it reads the name of its own form, else of its unwrapped form, which a non-optional node or parameter provides. A
	/// receive of a wrapper `mock()` makes is passed the wrapper's name instead, as the walk passes it.
	///
	/// The walk hands a node the name instead where a receive beneath it reads the label by name
	/// (`ScopeGenerator.receivedBindingNamesPassedByName`): a receive of another form of the label beneath a required one is
	/// hidden, which validation rejects, unless it is received only if available.
	///
	/// A variant's calls are taken to see the names its first call sees, which holds where they see the same names. Two
	/// calls of one variant can see different names of one label and still reach one variant: a parent that forwards the
	/// label hides the name apart from one call, and a receive only if available is keyed alike whether the forwarded value
	/// or the root's binding answers it. One function, which serves both calls, cannot read both, so a world where such
	/// a variant, or a variant it calls, receives or renames that label is refused (`onlyIfAvailableAnsweredApart`).
	///
	/// The mocked type's own dependency the mock cannot build is seen beneath the root under the name of the parameter
	/// `mock()` takes for it. A variant on a cycle then reads one name apart at every call, and takes it as its cycle parameter, which each call passes the binding nearest it, as the
	/// walk's function takes the label (`MockNamesReadApart.labelsSeenApartByCalls`).
	///
	/// Where the parent that hides the name apart from one call does so by forwarding the label in the one form the root
	/// names apart, that parent binds the name apart again to what it is forwarded, first in its builder function, so that
	/// every call sees the same names and the variant's one function takes the name as a parameter, which each call passes
	/// what it sees. A parent that shows one call a name apart of its own, for a dependency it declares that the mock cannot
	/// build, binds the parameter `mock()` takes for it under its label instead, so that what it builds reads the label as
	/// the other calls do. Both are done only for the labels read apart otherwise, so that no other mock's text moves.
	/// - Throws: `onlyIfAvailableAnsweredApart` where two calls of one variant see different names apart of a label that
	///   the variant, or a variant beneath it, receives or renames, and no parent can bind the name again.
	static func mockNamesReadApart(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordVariantCount & NodeRecordCallSources & NodeRecordRootBody & NodeRecordParentFacts) throws(NodeRecordRefusal) -> MockNamesReadApart {
		let (namesRead, labelsReadApart) = try mockNamesReadApart(in: world, bindingAgainNamesForwarded: [])
		guard !labelsReadApart.isEmpty else { return namesRead }
		var (namesReadBindingForwardedNames, labelsStillReadApart) = try mockNamesReadApart(in: world, bindingAgainNamesForwarded: Set(labelsReadApart.values.joined()))
		// A label still read apart after the second pass is a cycle parameter under its own name (`labelsReadSeenApart`), which
		// no node binds again from a name apart.
		namesReadBindingForwardedNames.labelsSeenApartByCalls = Set(labelsReadApart.values.joined()).subtracting(labelsStillReadApart.values.joined())
		guard !labelsStillReadApart.isEmpty else { return namesReadBindingForwardedNames }
		// Where no parent can bind the name again, a variant whose calls still see a label under different names takes it
		// as a cycle parameter, which each call passes the name its body sees, as the walk passes it: the variant binds no
		// receive of the label again, which would read one call's name in every call. Whether the label is a cycle
		// parameter of the variant's function is the records' to tell, which refuse the world where it is not.
		namesReadBindingForwardedNames.labelsReadSeenApart = labelsStillReadApart
		for (variant, labels) in labelsStillReadApart {
			namesReadBindingForwardedNames.receivesBoundAgain[Int(variant)].removeAll { labels.contains($0.property.label) }
		}
		return namesReadBindingForwardedNames
	}

	/// `mockNamesReadApart(in:)`, where each parent forwarding a label of `labelsBoundAgain` in the one form the root names
	/// apart binds the name apart again to what it is forwarded, and each parent declaring such a label the mock cannot
	/// build binds its parameter under the label, with the labels whose names apart some variant still reads apart
	/// (`labelsReadApart(_:hiddenBy:in:)`).
	private static func mockNamesReadApart(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordVariantCount & NodeRecordCallSources & NodeRecordRootBody & NodeRecordParentFacts, bindingAgainNamesForwarded labelsBoundAgain: Set<String>) throws(NodeRecordRefusal) -> (MockNamesReadApart, [VariantID: Set<String>]) {
		var namesRead = MockNamesReadApart(
			receivesBoundAgain: [[MockReceiveBoundAgain]](repeating: [], count: world.variantCount),
			wrapperArgumentNames: [[Property: String]](repeating: [:], count: world.variantCount),
			namesReadByRenames: [:],
			receivesPassedNil: [Set<Property>](repeating: [], count: world.variantCount),
		)
		var namesBoundAgain = world.mockRootNames.namesBoundAgain
		// A child of the root's level named apart that another parent builds too is bound under its label where the root's
		// scope leaves the label free (`rootPlaceBindsLabelBesideNameApart(_:in:)`), so no call made beneath the root reads it
		// under its name apart.
		for property in world.edges(from: world.rootDeclaration).filter({ rootPlaceBindsLabelBesideNameApart($0, in: world) }).compactMap(world.property(of:)) {
			let remaining = (namesBoundAgain[property.label] ?? [:]).filter { $0.key != property.typeDescription }
			namesBoundAgain[property.label] = remaining.isEmpty ? nil : remaining
		}
		let wrapperBindingNames = world.mockRootNames.wrapperBindingNames
		guard !namesBoundAgain.isEmpty || !wrapperBindingNames.isEmpty || world.rootLevelNames.namesUncoveredParameterApart else { return (namesRead, [:]) }
		// The names apart and the wrappers' names each variant's node sees where it is built, by variant.
		var visibleNames = [(namesApart: [String: [TypeDescription: String]], wrapperNames: [String: [TypeDescription: String]])?](repeating: nil, count: world.variantCount)
		// The labels whose names apart two calls of each variant see apart, and the labels each variant's own
		// declarations hide from the variants it calls.
		var labelsSeenApartByVariant = [Set<String>](repeating: [], count: world.variantCount)
		var labelsHiddenByVariant = [Set<String>](repeating: [], count: world.variantCount)
		visibleNames[Int(world.rootVariant)] = (namesBoundAgain, wrapperBindingNames)
		// Whether each variant's node is built inside a `@Sendable` function, where a read of a lazy wrapper's instance takes
		// the `SendableLazilyInstantiated` the mock binds of its label first, as the walk reads it.
		var isInsideSendableFunction = [Bool](repeating: false, count: world.variantCount)
		// What the mocked type forwards, which `mock()` binds under its label: a receive by value of such a property reads
		// it, never the instance of a lazy wrapper of its label the mock names apart beside it, as the walk reads it
		// (`lazilyInstantiatedPropertyByInstanceBesideForwardedProperty`).
		let rootForwardedProperties = Set(world.scope(of: world.rootDeclaration).instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property))
		// The labels of the children the root promotes, under which the root binds a value of the child's type rather than
		// the instance a wrapper of that label holds.
		let rootChildrenHoldingLabelApart = Set(world.edges(from: world.rootDeclaration).compactMap { world.property(of: $0)?.label })
		// Which variants have beneath them a read of a label by name, by label and its names apart: one pass over the
		// world per label and names a receive meets, made where first asked (`variantsReadingLabelByNameBeneath`).
		var readsByNameBeneath = [LabelNamesApart: [Bool]]()
		// Each variant's callers, made where a label's pass first needs them.
		var callersByVariant: [[VariantID]]?
		// The root's calls come first and every variant is reached from the root, so a variant's names are set before its calls.
		var variantsToVisit = [world.rootVariant]
		while let variant = variantsToVisit.popLast() {
			let declaration = world.declaration(of: variant)
			let calls = world.calls(of: variant)
			// The names a node's builder function sees: those above it, less those its own declarations hide.
			let functionNames: (namesApart: [String: [TypeDescription: String]], wrapperNames: [String: [TypeDescription: String]])
			// Whether the node's builder function is, or is inside, a `@Sendable` function.
			let requiresSendable = variant != world.rootVariant && (isInsideSendableFunction[Int(variant)] || Self.buildsInSendableFunction(declaration, in: world))
			if variant == world.rootVariant {
				// A label read apart otherwise that the mocked type itself declares as a dependency the mock cannot build is
				// seen beneath the root under the parameter `mock()` takes for it, as beneath any other node that declares it,
				// so that a call of a variant from the root sees the names a call from inside a cycle back to the mocked type
				// sees: the variant's one function then reads the label under one name apart, which each call binds.
				var namesApart = namesBoundAgain
				for property in world.scope(of: declaration).instantiatedDependenciesNotGenerated.map(\.property) where labelsBoundAgain.contains(property.label) && namesApart[property.label] == nil {
					guard let name = world.mockRootNames.uncoveredParameterName(of: property) ?? world.mockRootNames.uncoveredAutoclosureBinding(of: property)?.property.label, name != property.label else { continue }
					namesApart[property.label, default: [:]][property.typeDescription] = name
				}
				functionNames = (namesApart, wrapperBindingNames)
			} else if world.kind(of: declaration) == .alias {
				// A rename is a leaf, which reads its fulfilling property where its scope binds it.
				functionNames = ([:], [:])
				let visible = visibleNames[Int(variant)] ?? ([:], [:])
				// It reads a wrapper `mock()` makes by the wrapper's name, and a value the root names apart by its name apart.
				if let fulfillingProperty = renamedProperty(of: declaration, in: world) {
					if let name = Self.name(of: fulfillingProperty, among: visible.wrapperNames) ?? Self.name(of: fulfillingProperty, among: visible.namesApart) {
						namesRead.namesReadByRenames[variant] = name
					} else if let wrapper = visible.namesApart[fulfillingProperty.label].flatMap({ Self.lazyWrapperNamedApart(providingInstanceReadBy: fulfillingProperty, among: $0, insideSendableFunction: requiresSendable) }) {
						// A rename of a lazy wrapper's instance the root names apart reads the instance through the wrapper's name
						// apart, as the walk reads it (`MockLowering.AliasBinding`): a receive of the label on the rename's type
						// binds its name again under the label, in the receive's own form, which may be optional.
						namesRead.wrapperNamesReadByRenames[variant] = wrapper.label
					}
				}
			} else {
				let instantiable = world.scope(of: declaration).instantiable
				let isWrapper = switch world.kind(of: declaration) {
				case .instantiator, .erasedInstantiator, .lazy, .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy:
					true
				case .constant, .alias, .hole:
					false
				}
				var declarations = calls.compactMap { world.property(of: world.declaration(of: $0)) }
				var visible = visibleNames[Int(variant)] ?? ([:], [:])
				if world.construction(of: declaration) == .fill {
					// A fill is laid out alone, around what the caller declares of each label its tree reads
					// (`FillCallerSources.visibleDeclarations`), which for a builder a call passes up is the parameter `mock()`
					// takes under its label: no function between binds the label to anything else. So the fill's tree reads the
					// builder by its label, as 2.4.5 did, never by the name `mock()` binds it apart by for the functions of its
					// level that bind the label again, which the fill does not see. Not where the root holds a child of the
					// label, which the fill would read instead.
					for (label, builderNames) in world.rootLevelNames.passedUpBuilderNamesApart where !rootChildrenHoldingLabelApart.contains(label) {
						let remaining = (visible.namesApart[label] ?? [:]).filter { type, name in builderNames[type] != name }
						visible.namesApart[label] = remaining.isEmpty ? nil : remaining
					}
				}
				if isWrapper {
					for forwardedProperty in instantiable.dependencies.filter({ $0.source == .forwarded }).map(\.property) {
						// A label read apart otherwise, forwarded in a form the root names apart and in no form of a wrapper
						// the root names, keeps its names apart visible: the wrapper binds the name of the forwarded form again
						// to what it is forwarded, and the name of each other form to `nil`, which the forwarded label hides
						// from what it builds, as a pin does (`bindNamesToNil(beneathPinsFoundBy:in:)`).
						if labelsBoundAgain.contains(forwardedProperty.label),
						   let names = visible.namesApart[forwardedProperty.label],
						   let (nameType, name) = [forwardedProperty.typeDescription, .optional(forwardedProperty.typeDescription)].lazy.compactMap({ type in names[type].map { (type, $0) } }).first,
						   visible.wrapperNames[forwardedProperty.label]?.isEmpty ?? true
						{
							// Only a form a receive or rename beneath reads is bound to `nil`; a binding nothing reads would be unused.
							let typesRead = Self.typesRead(ofLabel: forwardedProperty.label, beneath: variant, in: world)
							let namesOfOtherForms = names.filter { type, _ in
								type != nameType && typesRead.contains { typeRead in
									type.unwrapped == typeRead.unwrapped || Property(label: forwardedProperty.label, typeDescription: type).asLazilyInstantiatedInstanceProperty?.typeDescription.unwrapped == typeRead.unwrapped
								}
							}.map { Property(label: $0.value, typeDescription: .optional($0.key.unwrapped)) }.sorted()
							namesRead.receivesBoundAgain[Int(variant)].insert(contentsOf: [MockReceiveBoundAgain(property: Property(label: name, typeDescription: nameType), nameApart: forwardedProperty)] + namesOfOtherForms.map { MockReceiveBoundAgain(property: $0, nameApart: nil) }, at: 0)
						} else {
							declarations.append(forwardedProperty)
						}
					}
				}
				// A dependency the node's type instantiates that the mock cannot build is declared by the node too, and the
				// receives beneath read the parameter `mock()` takes for it, or the local the node binds of a `@Sendable`
				// autoclosure parameter (`mockBindingsAtTopOfFunction(of:in:)`), under its name apart, as the walk routes them
				// (`MockLowering.routeReceives(of:toParametersNamed:in:)`).
				let uncoveredProperties = world.scope(of: declaration).instantiatedDependenciesNotGenerated.map(\.property)
				declarations += uncoveredProperties
				labelsHiddenByVariant[Int(variant)] = Set(declarations.map(\.label))
				var namesApart = Self.removingLazyWrappers(ofInstancesDeclaredBy: declarations, from: MockLowering.removingRenames(hiddenBy: declarations, from: visible.namesApart))
				// A non-optional lazy wrapper the node declares is the nearest declaration of its instance too, which a receive
				// beneath reads as the wrapper's `instance`, so it hides a name apart of the instance as well (the walk reads that
				// instance through the wrapper and consults no name apart there).
				for declaration in declarations where namesApart[declaration.label] != nil {
					guard let instance = declaration.asLazilyInstantiatedInstancePropertyOfDeclaredBinding else { continue }
					namesApart[declaration.label]?[instance.typeDescription] = nil
					namesApart[declaration.label]?[.optional(instance.typeDescription)] = nil
					if namesApart[declaration.label]?.isEmpty == true {
						namesApart[declaration.label] = nil
					}
				}
				for property in uncoveredProperties {
					guard let name = world.mockRootNames.uncoveredParameterName(of: property) ?? world.mockRootNames.uncoveredAutoclosureBinding(of: property)?.property.label, name != property.label else { continue }
					if labelsBoundAgain.contains(property.label), visible.namesApart[property.label]?[property.typeDescription] != name {
						// A label read apart otherwise, which the node declares as a dependency the mock cannot build, is bound
						// under its label to the parameter `mock()` takes for it, or to the local the node binds of it, first in
						// the node's builder function, so that what the node builds reads the label as every other call of it
						// does, unless the node already sees it under the same name apart. Where nothing beneath reads it, the
						// binding would be unused, so it is left out.
						if Self.typesRead(ofLabel: property.label, beneath: variant, in: world).contains(where: { $0.unwrapped == property.typeDescription.unwrapped }) {
							namesRead.receivesBoundAgain[Int(variant)].insert(MockReceiveBoundAgain(property: property, nameApart: Property(label: name, typeDescription: property.typeDescription)), at: 0)
						}
					} else {
						namesApart[property.label, default: [:]][property.typeDescription] = name
					}
				}
				var wrapperNames = Self.removingLazyWrappers(ofInstancesDeclaredBy: declarations, from: MockLowering.removingRenames(hiddenBy: declarations, from: visible.wrapperNames))
				for property in uncoveredProperties where labelsBoundAgain.contains(property.label) && namesApart[property.label] != nil && namesApart[property.label] == visible.namesApart[property.label] {
					// Where the node's names apart of such a label are those every other call sees, so are the wrappers `mock()`
					// makes of the label, which no receive or rename beneath reads: the node's own declaration answers what does.
					guard let visibleWrappers = visible.wrapperNames[property.label] else { continue }
					let typesRead = Self.typesRead(ofLabel: property.label, beneath: variant, in: world)
					guard !visibleWrappers.keys.contains(where: { wrapper in typesRead.contains { $0 == wrapper || $0 == wrapper.unwrapped || .optional($0) == wrapper } }) else { continue }
					wrapperNames[property.label] = visibleWrappers
				}
				functionNames = (namesApart, wrapperNames)
				// A rename only if available whose fulfilling label a required receive pins the same way is bound to `nil`
				// (`Scope`'s `aliasBindings`, which asks `passesNil(to:receivedBy:on:in:log:)` of the fulfilling property).
				for dependency in instantiable.dependencies {
					guard case let .aliased(fulfillingProperty, _, onlyIfAvailable: true) = dependency.source,
					      !((namesApart[fulfillingProperty.label]?.isEmpty ?? true) && (wrapperNames[fulfillingProperty.label]?.isEmpty ?? true)),
					      world.rootLevelNames.passesNilWhereverBuilt(toReceiveOf: fulfillingProperty, on: instantiable.concreteInstantiable)
					else { continue }
					namesRead.receivesPassedNil[Int(variant)].insert(fulfillingProperty)
				}
				// The labels the node's renames only if available read, those it binds to `nil` aside.
				let labelsRenamed = Set(instantiable.dependencies.compactMap { dependency -> String? in
					guard case let .aliased(fulfillingProperty, _, onlyIfAvailable: true) = dependency.source,
					      !namesRead.receivesPassedNil[Int(variant)].contains(fulfillingProperty)
					else { return nil }
					return fulfillingProperty.label
				})
				for dependency in instantiable.dependencies where dependency.source.isReceived {
					// A receive only if available that a required receive on its type, or beneath it, pins is passed `nil`
					// where the label's nearest declaration is the mock root's, unless a sibling built before the node declares
					// what it reads, which the answers find per call; it binds its name again only there
					// (`removeReceivesBoundAgain(passedNilBy:)`).
					if dependency.source == .received(onlyIfAvailable: true),
					   !((namesApart[dependency.property.label]?.isEmpty ?? true) && (wrapperNames[dependency.property.label]?.isEmpty ?? true)),
					   world.rootLevelNames.passesNilWhereverBuilt(toReceiveOf: dependency.property, on: instantiable.concreteInstantiable)
					{
						namesRead.receivesPassedNil[Int(variant)].insert(dependency.property)
					}
					if let name = Self.name(of: dependency.property, among: wrapperNames) {
						// A receive of a wrapper `mock()` makes of an instance it takes is passed the wrapper by name.
						namesRead.wrapperArgumentNames[Int(variant)][dependency.property] = name
						continue
					}
					guard let names = namesApart[dependency.property.label] else {
						// A receive by value of the instance of a wrapper `mock()` takes apart from its label, because a child the
						// root promotes of another type holds the label, which no name apart holds by value (a public mock takes the
						// wrapper its tree receives), binds the wrapper again under its label, whose instance its construction reads,
						// as the walk reads it. Where no such child holds the label, the label is the instance `mock()` takes, which
						// the receive reads by name.
						if !rootForwardedProperties.contains(dependency.property), !rootForwardedProperties.contains(dependency.property.asUnwrappedProperty), rootChildrenHoldingLabelApart.contains(dependency.property.label), let wrapper = wrapperNames[dependency.property.label].flatMap({ Self.lazyWrapperNamedApart(providingInstanceReadBy: dependency.property, among: $0, insideSendableFunction: requiresSendable) ?? Self.lazyWrapperNamedApartOptionally(providingInstanceRequiredBy: dependency, among: $0, insideSendableFunction: requiresSendable) }), wrapper.label != dependency.property.label {
							namesRead.receivesBoundAgain[Int(variant)].append(MockReceiveBoundAgain(property: Property(label: dependency.property.label, typeDescription: wrapper.typeDescription), nameApart: wrapper))
						} else if dependency.source == .received(onlyIfAvailable: false), !rootForwardedProperties.contains(dependency.property), !rootForwardedProperties.contains(dependency.property.asUnwrappedProperty),
						          world.rootLevelNames.outerDeclarations.contains(where: { $0.label == dependency.property.label && $0.typeDescription.unwrapped != dependency.property.typeDescription.unwrapped }),
						          !world.rootLevelNames.outerDeclarations.contains(where: { $0.label == dependency.property.label && $0.typeDescription.unwrapped == dependency.property.typeDescription.unwrapped }),
						          let wrapper = wrapperNames[dependency.property.label].flatMap({ Self.lazyWrapperNamedApart(providingInstanceReadBy: dependency.property, among: $0, insideSendableFunction: requiresSendable) }), wrapper.label != dependency.property.label
						{
							// Where the label is a value of another type `mock()` binds, a default-valued parameter it keeps the
							// label of, the receive reads the instance of the wrapper `mock()` names apart, as the walk passes it.
							// Where `mock()` also binds the label to the receive's own type, such as the value of the `@Sendable`
							// autoclosure it takes for a dependency it cannot build, the receive reads that value by its label, as
							// the walk does in each `@Sendable` function that binds it again (graph fuzzer seed 1659).
							namesRead.instanceArgumentNames[variant, default: [:]][dependency.property] = wrapper.label
						} else if dependency.source == .received(onlyIfAvailable: true), world.scope(of: declaration).publicMockCall == nil, !rootForwardedProperties.contains(dependency.property), !rootForwardedProperties.contains(dependency.property.asUnwrappedProperty),
						          world.rootLevelNames.outerDeclarations.contains(where: { $0.label == dependency.property.label && $0.typeDescription.unwrapped != dependency.property.typeDescription.unwrapped }),
						          let wrapper = wrapperNames[dependency.property.label].flatMap({ Self.lazyWrapperNamedApart(providingInstanceOptionallyReadBy: dependency.property, among: $0, insideSendableFunction: requiresSendable) }), wrapper.label != dependency.property.label,
						          world.rootLevelNames.outerDeclarations.contains(Property(label: wrapper.label, typeDescription: wrapper.typeDescription))
						{
							// So does a receive only if available of the instance, where the wrapper `mock()` binds under that name is
							// not optional, such as the wrapper a public mock takes in place of the instance (graph fuzzer seed 9107753).
							namesRead.instanceArgumentNames[variant, default: [:]][dependency.property] = wrapper.label
						} else if dependency.source == .received(onlyIfAvailable: true), world.scope(of: declaration).publicMockCall != nil, !rootForwardedProperties.contains(dependency.property), !rootForwardedProperties.contains(dependency.property.asUnwrappedProperty),
						          world.rootLevelNames.outerDeclarations.contains(where: { $0.label == dependency.property.label && $0.typeDescription.unwrapped != dependency.property.typeDescription.unwrapped }),
						          let wrapper = wrapperNames[dependency.property.label].flatMap({ Self.lazyWrapperNamedApart(providingInstanceOptionallyReadBy: dependency.property, among: $0, insideSendableFunction: requiresSendable) }), wrapper.label != dependency.property.label
						{
							// So does a call of another module's public mock's receive only if available, which is passed the wrapper by
							// name, whose instance its record reads, as the walk passes it (public seed 4211), where a read of the label
							// would find the value of another type and pass `nil`.
							namesRead.wrapperArgumentNames[Int(variant)][dependency.property] = wrapper.label
							namesRead.wrapperArgumentsReadPastRootParameters[variant, default: []].insert(dependency.property)
						}
						continue
					}
					// The receive's own form, or the non-optional form the root binds for its optional one.
					if let nameApart: Property = [dependency.property.typeDescription, dependency.property.asUnwrappedProperty.typeDescription].lazy.compactMap({ type in names[type].map { Property(label: $0, typeDescription: type) } }).first {
						let readsLabelByNameBeneath = {
							let key = LabelNamesApart(label: dependency.property.label, namesApart: names)
							if let readsBeneath = readsByNameBeneath[key] {
								return readsBeneath[Int(variant)]
							}
							let callers = callersByVariant ?? Self.callers(in: world)
							callersByVariant = callers
							let readsBeneath = Self.variantsReadingLabelByNameBeneath(key, callers: callers, in: world)
							readsByNameBeneath[key] = readsBeneath
							return readsBeneath[Int(variant)]
						}
						if labelsRenamed.contains(dependency.property.label) || !namesRead.receivesPassedNil[Int(variant)].contains(dependency.property) && readsLabelByNameBeneath() {
							// A rename on the node, or a receive or rename beneath it, reads the label's own binding, which a
							// binding again under the label would hide, so the construction is passed the name apart, as the
							// walk passes it (`MockLowering.receiveReadsLabelByName`); a receive passed `nil` reads nothing, so it
							// is passed no name. A public mock's hole values that the node's body binds read the same name
							// (`HoleSitePlaces.valuesBindingPlaces(of:readingInstancesOf:namesReadApart:)`).
							namesRead.wrapperArgumentNames[Int(variant)][dependency.property] = nameApart.label
						} else {
							namesRead.receivesBoundAgain[Int(variant)].append(MockReceiveBoundAgain(property: dependency.property, nameApart: nameApart))
						}
					} else if !rootForwardedProperties.contains(dependency.property), !rootForwardedProperties.contains(dependency.property.asUnwrappedProperty), let wrapper = Self.lazyWrapperNamedApart(providingInstanceReadBy: dependency.property, among: names, insideSendableFunction: requiresSendable) {
						// A receive by value of a lazy wrapper's instance binds the wrapper named apart again under its label,
						// whose instance its construction reads, as the walk binds it.
						namesRead.receivesBoundAgain[Int(variant)].append(MockReceiveBoundAgain(property: Property(label: dependency.property.label, typeDescription: wrapper.typeDescription), nameApart: wrapper))
					}
				}
			}
			// The first call's names stand for every call's. A declaration that hides a name apart from one call mostly
			// answers the read otherwise, which makes another variant with a record of its own; where it does not, the
			// labels the calls see apart are kept, and a world whose variants read them is refused (`labelsReadApart(_:hiddenBy:in:)`, `mockNamesReadApart(in:)`).
			// A wrapper `mock()` makes is a name apart its body sees too, which a call passes for a label read as a wrapper.
			if !calls.isEmpty, !functionNames.namesApart.isEmpty || !functionNames.wrapperNames.isEmpty {
				namesRead.namesApartSeenInBodies[variant] = functionNames.namesApart.merging(functionNames.wrapperNames) { namesApart, wrapperNames in namesApart.merging(wrapperNames) { nameApart, _ in nameApart } }
			}
			for callee in calls {
				if let calleeNames = visibleNames[Int(callee)] {
					labelsSeenApartByVariant[Int(callee)].formUnion(Self.labelsNamedApart(differentlyIn: calleeNames.namesApart, and: functionNames.namesApart))
					// A wrapper `mock()` makes is read by a receive or rename of the wrapper, optional or not (a call of another
					// module's public mock beneath is a leaf that receives the wrapper it passes), or as the instance a receive by
					// value reads where the root holds the label apart; a declaration by value of the label hides the wrappers of
					// its instance from every other read beneath it (`removingLazyWrappers(ofInstancesDeclaredBy:from:)`), so two
					// calls that see those wrappers apart, beneath which nothing reads them, read the label alike. A value read a
					// wrapper declaration answers, which a function on a cycle takes as the wrapper, is keyed by that
					// declaration, so calls that answer it apart are variants apart already.
					for label in Self.labelsNamedApart(differentlyIn: calleeNames.wrapperNames, and: functionNames.wrapperNames) {
						let wrappersSeenApart = Self.typesNamedApart(ofLabel: label, differentlyIn: calleeNames.wrapperNames, and: functionNames.wrapperNames)
						// A label `mock()` binds to the read's own type as well, such as the value of the `@Sendable` autoclosure it
						// takes for a dependency it cannot build, is read by its label in every body (graph fuzzer seed 1659).
						let readsWrapperSeenApart = Self.typesRead(ofLabel: label, beneath: callee, includingIt: true, in: world).contains { typeRead in
							wrappersSeenApart.contains { $0.unwrapped == typeRead.unwrapped }
								|| rootChildrenHoldingLabelApart.contains(label)
								|| world.rootLevelNames.outerDeclarations.contains { $0.label == label && $0.typeDescription.unwrapped != typeRead.unwrapped }
								&& !world.rootLevelNames.outerDeclarations.contains { $0.label == label && $0.typeDescription.unwrapped == typeRead.unwrapped }
						}
						if readsWrapperSeenApart {
							labelsSeenApartByVariant[Int(callee)].insert(label)
						}
					}
				} else {
					visibleNames[Int(callee)] = functionNames
					isInsideSendableFunction[Int(callee)] = requiresSendable
					variantsToVisit.append(callee)
				}
			}
		}
		return (namesRead, labelsReadApart(labelsSeenApartByVariant, hiddenBy: labelsHiddenByVariant, in: world))
	}

	/// A label and the names a mock root binds its forms apart by, as a node sees them.
	struct LabelNamesApart: Hashable {
		let label: String
		let namesApart: [TypeDescription: String]
	}

	/// The variants that call each variant, by variant.
	private static func callers(in world: some NodeRecordWorldCounts & NodeRecordVariantCount & NodeRecordCallSources) -> [[VariantID]] {
		var callers = [[VariantID]](repeating: [], count: world.variantCount)
		for variant in 0..<world.variantCount {
			for callee in world.calls(of: VariantID(variant)) {
				callers[Int(callee)].append(VariantID(variant))
			}
		}
		return callers
	}

	/// A read of a label: a receive, or a rename's read of its fulfilling property, of `property`, and whether it reads it
	/// only if available.
	private struct LabelRead: Hashable {
		let property: Property
		let isRename: Bool
		let isOnlyIfAvailable: Bool

		/// Whether a required receive of the label in the form `pin` passes the read `nil`, a form it cannot read.
		func isPassedNil(beneath pins: [Property]) -> Bool {
			guard isOnlyIfAvailable else { return false }
			let forms = isRename ? property.formsReadByOnlyIfAvailableReceive : [property, property.asUnwrappedProperty]
			return pins.contains { pin in CycleParameter.forms(providedBy: pin).isDisjoint(with: forms) }
		}
	}

	/// Whether each variant has beneath it, up to a node that instantiates, forwards or renames the label, a receive or a
	/// rename that reads the label in a form its names apart do not name apart, which reads the label by name: the walk
	/// then passes the node the name apart rather than binding it again under the label, which would hide the binding that
	/// read finds (`MockLowering.receiveReadsLabelByName`). A rename or receive only if available that a required receive
	/// of the label on its route pins to a form it cannot read is passed `nil` and reads nothing, as the walk binds it
	/// (`ScopeGenerator.aliasIsBoundToNil(onlyIfAvailable:fulfillingProperty:unavailableProperties:)`).
	///
	/// One pass carries each read up from the variant that makes it to the variants that call it, and on from each that
	/// neither pins it nor declares the label, so each variant takes each read once: its work grows with the world's calls
	/// times the forms of the label read beneath, never with the routes to a read, where a walk from each receive grew
	/// with the variants beneath each.
	private static func variantsReadingLabelByNameBeneath(_ key: LabelNamesApart, callers: [[VariantID]], in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordVariantCount & NodeRecordCallSources) -> [Bool] {
		let label = key.label
		var pinsByVariant = [[Property]](repeating: [], count: world.variantCount)
		var declaresLabel = [Bool](repeating: false, count: world.variantCount)
		var readsToCarry = [(read: LabelRead, from: VariantID)]()
		for index in 0..<world.variantCount {
			let variant = VariantID(index)
			let declaration = world.declaration(of: variant)
			if world.kind(of: declaration) == .alias {
				// A rename is a leaf, which reads its fulfilling property; the variant that declares it pins it.
				if let (fulfillingProperty, onlyIfAvailable) = renaming(of: declaration, in: world), fulfillingProperty.label == label, key.namesApart[fulfillingProperty.typeDescription] == nil {
					readsToCarry.append((LabelRead(property: fulfillingProperty, isRename: true, isOnlyIfAvailable: onlyIfAvailable), variant))
				}
				declaresLabel[index] = true
				continue
			}
			let dependencies = world.scope(of: declaration).instantiable.dependencies
			pinsByVariant[index] = dependencies.compactMap { $0.source == .received(onlyIfAvailable: false) && $0.property.label == label ? $0.property : nil }
			declaresLabel[index] = dependencies.contains { !$0.source.isReceived && $0.property.label == label }
			for dependency in dependencies where dependency.source.isReceived && dependency.property.label == label && key.namesApart[dependency.property.typeDescription] == nil && key.namesApart[dependency.property.asUnwrappedProperty.typeDescription] == nil {
				let read = LabelRead(property: dependency.property, isRename: false, isOnlyIfAvailable: dependency.source == .received(onlyIfAvailable: true))
				guard !read.isPassedNil(beneath: pinsByVariant[index]) else { continue }
				readsToCarry.append((read, variant))
			}
		}
		var readsBeneath = [Set<LabelRead>](repeating: [], count: world.variantCount)
		var carried = 0
		while let (read, variant) = readsToCarry.popLast() {
			carried += callers[Int(variant)].count
			for caller in callers[Int(variant)] {
				guard !read.isPassedNil(beneath: pinsByVariant[Int(caller)]), readsBeneath[Int(caller)].insert(read).inserted, !declaresLabel[Int(caller)] else { continue }
				readsToCarry.append((read, caller))
			}
		}
		GenerationWork.record(world.variantCount + carried, by: .carryingLabelReadsByNameUp)
		return readsBeneath.map { !$0.isEmpty }
	}

	/// The property `declaration`, a rename, is fulfilled by, and whether it renames it only if available.
	private static func renaming(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources) -> (fulfillingProperty: Property, onlyIfAvailable: Bool)? {
		world.scope(of: declaration).propertiesToGenerate.lazy.compactMap { propertyToGenerate -> (fulfillingProperty: Property, onlyIfAvailable: Bool)? in
			if case let .aliased(property, fulfillingProperty, _, onlyIfAvailable, _) = propertyToGenerate, property == world.property(of: declaration) {
				(fulfillingProperty, onlyIfAvailable)
			} else {
				nil
			}
		}.first
	}

	/// What a mock root binds before its nodes, which a receive only if available of a label reads where no nearer
	/// declaration answers it (`OnlyIfAvailableAnswers`): `outerDeclarations`, what its body is declared inside, then the
	/// wrappers it binds and the parameters and overrides it names apart. Empty for any other root.
	static func mockRootBindings(outerDeclarations: [Property], in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources) -> [Property] {
		outerDeclarations + mockWrapperDeclarations(boundAmong: outerDeclarations, in: world) + mockNamesApartDeclarations(in: world)
	}

	/// The wrappers a mock root binds around the instances it takes, each under the label of the receives that read it, in
	/// label and then type order: a receive only if available of that label finds the wrapper available from the root, as
	/// the walk finds it, beside any value the root binds under the label. Each is declared with the type of its binding
	/// among `outerDeclarations` where one has its name: a receive of the optional wrapper is passed a binding that is not
	/// optional, such as the wrapper a public mock takes as a parameter, whose instance a receive only if available of the
	/// instance then reads (graph fuzzer seed 9107753).
	static func mockWrapperDeclarations(boundAmong outerDeclarations: [Property], in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources) -> [Property] {
		let wrapperBindingNames = world.mockRootNames.wrapperBindingNames
		guard !wrapperBindingNames.isEmpty else { return [] }
		var boundTypeByName = [String: TypeDescription]()
		for declaration in outerDeclarations {
			boundTypeByName[declaration.label] = declaration.typeDescription
		}
		return Set(wrapperBindingNames.flatMap { label, names in
			names.map { type, name in
				Property(label: label, typeDescription: boundTypeByName[name].flatMap { $0 == type.unwrapped ? $0 : nil } ?? type)
			}
		}).sorted()
	}

	/// The parameters and overrides a mock root names apart, each under the label of the receives that read it, in label
	/// and then type order: a receive only if available of that label finds the form it reads available from the root, as
	/// the walk finds it, and binds its name again (`mockNamesReadApart(in:)`). A child of the root named apart is none: a
	/// read finds it where it is built, as it finds any child.
	static func mockNamesApartDeclarations(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources) -> [Property] {
		let rootChildren = Set(world.edges(from: world.rootDeclaration).compactMap { world.property(of: $0) })
		return world.rootLevelNames.namesApart
			.flatMap { label, names in names.keys.map { Property(label: label, typeDescription: $0) } }
			.filter { !rootChildren.contains($0) }
			.sorted()
	}

	/// The name among `names`, by label and then type, of `property` or of its unwrapped form, which a non-optional wrapper
	/// gives an optional receive of it; `nil` where neither is named.
	private static func name(of property: Property, among names: [String: [TypeDescription: String]]) -> String? {
		names[property.label].flatMap { $0[property.typeDescription] ?? $0[property.asUnwrappedProperty.typeDescription] }
	}

	/// The labels `first` and `second` name apart differently: named in one only, or by other names.
	private static func labelsNamedApart(differentlyIn first: [String: [TypeDescription: String]], and second: [String: [TypeDescription: String]]) -> Set<String> {
		var labels = Set<String>()
		for (label, names) in first where second[label] != names {
			labels.insert(label)
		}
		for label in second.keys where first[label] == nil {
			labels.insert(label)
		}
		return labels
	}

	/// The types whose names apart of `label` differ between `first` and `second`, a name one of them lacks included.
	private static func typesNamedApart(ofLabel label: String, differentlyIn first: [String: [TypeDescription: String]], and second: [String: [TypeDescription: String]]) -> Set<TypeDescription> {
		let firstNames = first[label] ?? [:]
		let secondNames = second[label] ?? [:]
		return Set(firstNames.keys.filter { secondNames[$0] != firstNames[$0] }).union(secondNames.keys.filter { firstNames[$0] == nil })
	}

	/// The labels a variant receives or renames whose names apart two calls of it, or of a variant above it, see apart
	/// (`labelsSeenApartByVariant`): the variant's one function reads one of them for every call. A
	/// variant whose own declarations hide a label (`labelsHiddenByVariant`) hands it to none of the variants it calls, as
	/// the walk stops a name apart there. A rename variant reads the label of its fulfilling property: two variants of one
	/// declaration, each called once, can call one rename variant.
	private static func labelsReadApart(_ labelsSeenApartByVariant: [Set<String>], hiddenBy labelsHiddenByVariant: [Set<String>], in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources) -> [VariantID: Set<String>] {
		var labelsSeenApartByVariant = labelsSeenApartByVariant
		var labelsReadApart = [VariantID: Set<String>]()
		// Each callee's one function serves each call of its caller, so it sees what its caller's calls see apart, less
		// what its caller's own declarations hide.
		var variantsToVisit = labelsSeenApartByVariant.indices.filter { !labelsSeenApartByVariant[$0].isEmpty }.map(VariantID.init)
		while let variant = variantsToVisit.popLast() {
			let labelsHandedOn = labelsSeenApartByVariant[Int(variant)].subtracting(labelsHiddenByVariant[Int(variant)])
			for callee in world.calls(of: variant) where !labelsSeenApartByVariant[Int(callee)].isSuperset(of: labelsHandedOn) {
				labelsSeenApartByVariant[Int(callee)].formUnion(labelsHandedOn)
				variantsToVisit.append(callee)
			}
		}
		for (variant, labels) in labelsSeenApartByVariant.enumerated() where !labels.isEmpty {
			let declaration = world.declaration(of: VariantID(variant))
			let labelsRead: [String] = switch world.kind(of: declaration) {
			case .alias:
				renamedProperty(of: declaration, in: world).map { [$0.label] } ?? []
			case .constant, .instantiator, .erasedInstantiator, .lazy, .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy, .hole:
				world.scope(of: declaration).instantiable.dependencies.compactMap { dependency in
					switch dependency.source {
					case .received:
						dependency.property.label
					case let .aliased(fulfillingProperty, _, _):
						fulfillingProperty.label
					case .instantiated, .forwarded:
						nil
					}
				}
			}
			let labelsReadByVariant = labels.intersection(labelsRead)
			if !labelsReadByVariant.isEmpty {
				labelsReadApart[VariantID(variant)] = labelsReadByVariant
			}
		}
		return labelsReadApart
	}

	/// The types in which the receives and renames beneath `variant`, and `variant`'s own where `includingIt` is set, read
	/// `label`, up to a variant that declares it: those a binding again first in `variant`'s builder function reaches. Asked
	/// only where a world's calls see a name apart of the label apart (`mockNamesReadApart(in:bindingAgainNamesForwarded:)`).
	private static func typesRead(ofLabel label: String, beneath variant: VariantID, includingIt: Bool = false, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources) -> Set<TypeDescription> {
		var typesRead = Set<TypeDescription>()
		var visited: Set<VariantID> = includingIt ? [] : [variant]
		var variantsToVisit = includingIt ? [variant] : Array(world.calls(of: variant))
		while let callee = variantsToVisit.popLast() {
			guard visited.insert(callee).inserted else { continue }
			let declaration = world.declaration(of: callee)
			if world.kind(of: declaration) == .alias {
				if let (fulfillingProperty, _) = renaming(of: declaration, in: world), fulfillingProperty.label == label {
					typesRead.insert(fulfillingProperty.typeDescription)
				}
				continue
			}
			let dependencies = world.scope(of: declaration).instantiable.dependencies
			for dependency in dependencies where dependency.source.isReceived && dependency.property.label == label {
				typesRead.insert(dependency.property.typeDescription)
			}
			guard !dependencies.contains(where: { !$0.source.isReceived && $0.property.label == label }) else { continue }
			variantsToVisit.append(contentsOf: world.calls(of: callee))
		}
		return typesRead
	}

	/// The property the rename `declaration` reads, as its scope declares it.
	static func renamedProperty(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources) -> Property? {
		renaming(of: declaration, in: world)?.fulfillingProperty
	}

	/// The lazy wrapper among `names`, the names apart of one label by type, whose instance a receive of `property` by value
	/// reads, in the order the walk looks it up (`MockLowering.lazyWrapperTypeNames(insideSendableFunction:)`), and `nil`
	/// where none is named apart.
	/// The lazy wrapper among `names` whose instance a receive only if available of `property` reads, in the order the walk
	/// looks it up: one named apart by its own type, or, where the tree reads it only in its optional form, as the
	/// non-optional wrapper its name binds (`lazyWrapperNamedApartOptionally(providingInstanceRequiredBy:among:insideSendableFunction:)`).
	private static func lazyWrapperNamedApart(providingInstanceOptionallyReadBy property: Property, among names: [TypeDescription: String], insideSendableFunction: Bool) -> Property? {
		let instanceType = property.typeDescription.unwrapped
		return MockLowering.lazyWrapperTypeNames(insideSendableFunction: insideSendableFunction)
			.lazy
			.map { TypeDescription.simple(name: $0, generics: [instanceType]) }
			.compactMap { wrapper in (names[wrapper] ?? names[.optional(wrapper)]).map { Property(label: $0, typeDescription: wrapper) } }
			.first
	}

	/// The wrapper `mock()` takes apart from `dependency`’s label where the tree reads it only in its optional form, as the
	/// non-optional wrapper its name binds: `dependency` requires the wrapper’s instance by value, which only a wrapper bound
	/// non-optional provides, as the walk reads it (`<name>.instance`); `nil` where `dependency` reads it otherwise.
	private static func lazyWrapperNamedApartOptionally(providingInstanceRequiredBy dependency: Dependency, among names: [TypeDescription: String], insideSendableFunction: Bool) -> Property? {
		guard dependency.source == .received(onlyIfAvailable: false), !dependency.property.typeDescription.isOptional else { return nil }
		let instanceType = dependency.property.typeDescription
		return MockLowering.lazyWrapperTypeNames(insideSendableFunction: insideSendableFunction)
			.lazy
			.map { TypeDescription.simple(name: $0, generics: [instanceType]) }
			.compactMap { wrapper in names[.optional(wrapper)].map { Property(label: $0, typeDescription: wrapper) } }
			.first
	}

	/// `names` without the lazy wrappers named apart whose instance a declaration by value in `declarations` declares: that
	/// declaration is the nearest of its label for a receive of the value beneath, which reads it, never the instance of a
	/// wrapper named apart above, as Swift's lookup and the walk read it. A receive of the wrapper itself beneath such a
	/// declaration is hidden, which validation rejects.
	private static func removingLazyWrappers(ofInstancesDeclaredBy declarations: [Property], from names: [String: [TypeDescription: String]]) -> [String: [TypeDescription: String]] {
		var names = names
		for declaration in declarations where names[declaration.label] != nil && declaration.propertyType.isConstant {
			for wrapperName in [Dependency.lazilyInstantiatedType, Dependency.sendableLazilyInstantiatedType] {
				names[declaration.label]?[.simple(name: wrapperName, generics: [declaration.typeDescription.unwrapped])] = nil
			}
			if names[declaration.label]?.isEmpty == true {
				names[declaration.label] = nil
			}
		}
		return names
	}

	private static func lazyWrapperNamedApart(providingInstanceReadBy property: Property, among names: [TypeDescription: String], insideSendableFunction: Bool) -> Property? {
		let instanceType = property.typeDescription.unwrapped
		return MockLowering.lazyWrapperTypeNames(insideSendableFunction: insideSendableFunction)
			.lazy
			.map { TypeDescription.simple(name: $0, generics: [instanceType]) }
			.compactMap { wrapper in names[wrapper].map { Property(label: $0, typeDescription: wrapper) } }
			.first
	}
}
