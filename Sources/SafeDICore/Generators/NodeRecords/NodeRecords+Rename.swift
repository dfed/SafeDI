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
	/// Each refusal `refusalsOfBuiltByInitializer(_:in:)` can find of a rename, all of its declaring scope's, which that
	/// scope's own node holds. A refusal added there later is not discharged for a rename until it is named here.
	private static let renameDischarges: Set<NodeRecordRefusal> = [
		.construction,
		.erased,
		.sendable,
		.lazy,
		.renameOrHole,
		.cycle,
		.unavailableOrInlineSeam,
		.fill,
		.uncoveredDependency,
		.onlyIfAvailable,
		.noInitializer,
	]

	/// The claim of `declaration` where it is a rename (`@Received(fulfilledByDependencyNamed:ofType:)`): of kind `rename`,
	/// discharging each refusal `refusalsOfBuiltByInitializer(_:in:)` finds of it. A rename is a leaf whose scope is the
	/// scope that declares it, so each such refusal is of that scope, which its own node holds; `nil` for any other node.
	static func renameClaim(of declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> NodeRecordClaim? {
		guard world.kind(of: declaration) == .alias else { return nil }
		// A rename is bound from its fulfilling property, as a rename of a value is, also where a loop of builders holds it:
		// each member whose tree receives it rebinds it at its top as a wrapper made again of the member it renames
		// (`loopRebindings(of:functionName:cycleParameters:in:mockLoopLevels:ownFunctionArguments:enteredSlots:)`).
		return NodeRecordClaim(kind: .rename, discharges: renameDischarges, refusals: [])
	}

	/// The rename `declaration` is, as its scope declares it, under its property (`TypeFactsGraph`).
	static func rename(
		of declaration: DeclarationID,
		in world: some NodeRecordVariantFacts,
	) -> (property: Property, fulfillingProperty: Property, erasedToConcreteExistential: Bool, onlyIfAvailable: Bool, declarationReference: String)? {
		world.scope(of: declaration).propertiesToGenerate.lazy.compactMap { propertyToGenerate in
			if case let .aliased(property, fulfillingProperty, erasedToConcreteExistential, onlyIfAvailable, declarationReference) = propertyToGenerate, property == world.property(of: declaration) {
				(property, fulfillingProperty, erasedToConcreteExistential, onlyIfAvailable, declarationReference)
			} else {
				nil
			}
		}.first
	}

	/// The record of `declaration`'s place in `variant`, a rename: its declaration, bound from its fulfilling property, the
	/// instance of the wrapper of its label where the variant's key says a lazy wrapper answers its read, or, only if
	/// available, to `nil` where `answers` finds no declaration it reads available, as the tree writes it. In a mock root's
	/// world, an erased rename only if available maps over its fulfilling value wherever it is bound, as the mock's walk
	/// binds it (`MockLowering.AliasBinding`), rather than only where the declaration it reads is optional, as a production
	/// tree binds it: a fact of the world, which no production world answers. A rename reads no override, so a mock root's
	/// world decorates its record with nothing.
	/// - Parameter autoclosureCall: Where the rename is a seam's own that keeps a deferred parameter's label, the call of
	///   the parameter's autoclosure it is bound from (`ScopeGenerator.SeamRoot.autoclosureCallByLabel(of:)`), which reads
	///   no declaration.
	static func renameRecord(
		of declaration: DeclarationID,
		variant: VariantID,
		in world: some NodeRecordVariantFacts & NodeRecordParentFacts,
		answers: OnlyIfAvailableAnswers,
		rootWrapperInstances: Set<Property>,
		autoclosureCall: String? = nil,
		nameReadApart: String? = nil,
		wrapperReadApart: String? = nil,
		fillBinding: Property? = nil,
	) throws(NodeRecordRefusal) -> AliasPlaceRecord {
		// A rename inside a fill that binds its fulfilling label reads what the fill binds: a value, or a deferred field's
		// memo, a wrapper that is never optional, whose instance it reads whatever declaration outside the fill answers it.
		let fulfillingValueIsBoundByFill = fillBinding.map { $0.typeDescription.unwrapped.lazilyInstantiatedInstanceType == nil } ?? false
		let fulfillingWrapperIsBoundByFill = fillBinding.map { !$0.typeDescription.isOptional && $0.typeDescription.lazilyInstantiatedInstanceType != nil } ?? false
		guard let (declaredProperty, renamedProperty, erasedToConcreteExistential, _, declarationReference) = rename(of: declaration, in: world) else { throw traced(NodeRecordRefusal.renameOrHole) }
		// A rename of a mock root's level whose label another value of the level binds is bound under the name the root gives
		// it apart, which the root's construction reads and each receive of it beneath binds again under its label
		// (`mockNamesReadApart(in:)`), as the walk binds it (`MockLowering.rootLevelBindingNames(of:besideNamesTaken:)`).
		// A rename beneath the root's level declares its label for what its scope builds, as the walk binds it, whatever the
		// root names apart.
		let isOnRootsLevel = world.edges(from: world.rootDeclaration).contains(declaration)
		let property = (isOnRootsLevel ? world.rootLevelNames.nameApart(of: declaredProperty) : nil).map { Property(label: $0, typeDescription: declaredProperty.typeDescription) } ?? declaredProperty
		// A rename of a wrapper a mock binds around an instance it takes, or of a value a mock root names apart, reads it by
		// that name, as the walk reads it (`mockNamesReadApart(in:)`).
		// A rename of the root's level reads a fulfilling label the root names apart by its name apart, as the walk reads it
		// (`MockLowering.rootLevelBindingNames(of:besideNamesTaken:)`), except a child of the level the root's place binds
		// under its label, since another parent builds it in line (`rootPlaceBindsLabelBesideNameApart(_:in:)`): the rename
		// reads that binding by the label.
		let fulfillingIsBoundUnderLabel = isOnRootsLevel && world.edges(from: world.rootDeclaration).contains { world.property(of: $0) == renamedProperty && rootPlaceBindsLabelBesideNameApart($0, in: world) }
		let fulfillingNameApart = isOnRootsLevel && !fulfillingIsBoundUnderLabel ? world.rootLevelNames.nameApart(of: renamedProperty) : nil
		// A rename of the wrapper itself is bound from the wrapper; only one of its value reads the instance. A rename that
		// keeps its label reads the label past its own declaration, so its key names what it renames, as any rename's does.
		guard let fulfillingKeyIsLazyWrapper = fulfillingKeyIsLazyWrapper(declaration, variant: variant, in: world) else { throw traced(NodeRecordRefusal.lazy) }
		// A rename of a public mock's wrapper parameter's instance, which the root answers (`rootWrapperInstances`), reads the
		// instance, which the rename's key, keyed as the value `mock()` stands it for, does not say
		// (`MockLowering.RootSignature.instancesReadThroughWrapperParameters`), by the name `mock()` binds the wrapper under.
		let readsPublicMocksWrapperParameter = world.mockRootNames.publicMock != nil && rootWrapperInstances.contains(renamedProperty)
		let publicMocksWrapperName = readsPublicMocksWrapperParameter ? world.mockRootNames.wrapperBindingNames[renamedProperty.label]?.first { type, _ in
			Property(label: renamedProperty.label, typeDescription: type.unwrapped).asLazilyInstantiatedInstanceProperty == renamedProperty
		}?.value : nil
		// A rename of the instance of a lazy wrapper the root names apart reads it through the wrapper's name apart
		// (`MockNamesReadApart.wrapperNamesReadByRenames`), as the walk reads it, whatever its key says: where the rename is
		// declared before its type's receive of the label, its read keys by the label's other binding on the root's level,
		// a value the root names apart too (base corpus seed 224's `ApartLogger`).
		let readsWrappersInstance = renamedProperty.asUnwrappedProperty.propertyType.isConstant
			&& (fulfillingKeyIsLazyWrapper && !fulfillingValueIsBoundByFill || wrapperReadApart != nil || readsPublicMocksWrapperParameter)
		// A rename pinned at only some calls reads the name apart its pinning variants bind to `nil`, an optional, which
		// the one function serving every call takes as a parameter (`OnlyIfAvailableAnswers.variantsPinningRename(of:)`).
		let readsNameApartBoundToNil = nameReadApart != nil && !answers.variantsPinningRename(of: variant).isEmpty
		let fulfillingProperty = (nameReadApart ?? fulfillingNameApart ?? (readsWrappersInstance ? wrapperReadApart ?? publicMocksWrapperName : nil)).map { Property(label: $0, typeDescription: readsNameApartBoundToNil ? .optional(renamedProperty.typeDescription.unwrapped) : renamedProperty.typeDescription) } ?? renamedProperty
		switch answers.renameBinding(of: variant) {
		case .boundToNil:
			// A rename only if available is still declared, so that the type declaring it reads it, `nil` included.
			let text = ScopeGenerator.referencingDeclaration(of: "let \(property.asSource) = nil", by: declarationReference)
			return AliasPlaceRecord(property: property, fulfillingProperty: nil, text: text, reads: [])
		case let .bound(fulfillingBindingIsOptional, fulfillingBindingIsLazyWrapper, readsRootWrappersInstance, readsWrapperFromOptionalParameter, readsOptionalWrapper, readsOptionalCycleParameter):
			// A seam's root is handed a deferred parameter as a `LazilyInstantiated` of its declared form, optional or not,
			// whose instance is read (`DependencyTreeGenerator.seamRootWrappers(of:seamRoot:)`); rule 1 keys that
			// read as it keys `nil`, so the answers say which declaration binds it.
			// Any other wrapper's instance is read from a non-optional wrapper, which the tree binds the rename from as itself.
			// A read rule 1 keys as `nil` takes a wrapper's key from the receives beneath (`TypeFactsGraph`'s `nilKey`), where a
			// mock root's own value of the label, which it takes as a parameter, answers it: the walk reads that value, which
			// has no instance, and the records keep the walk. A fill handed an optional wrapper, `nil` where its caller holds
			// none, reads it through the optional (`readsOptionalWrapper`), as 2.4.6 reads it.
			guard readsRootWrappersInstance || readsWrapperFromOptionalParameter || fulfillingWrapperIsBoundByFill || readsOptionalWrapper || !(readsWrappersInstance && (fulfillingBindingIsOptional || !fulfillingBindingIsLazyWrapper)) else { throw traced(NodeRecordRefusal.lazy) }
			var record = renameRecord(of: property, fulfilledBy: fulfillingProperty, readsWrappersInstance: readsWrappersInstance || readsRootWrappersInstance, readsWrapperFromOptionalParameter: readsWrapperFromOptionalParameter, readsOptionalWrapper: readsOptionalWrapper && !readsRootWrappersInstance, autoclosureCall: autoclosureCall, erasedToConcreteExistential: erasedToConcreteExistential, fulfillingBindingIsOptional: fulfillingBindingIsOptional || world.isMockWorld, declarationReference: declarationReference)
			// A rename only if available that reads a cycle member's optional cycle parameter requires nothing of the function
			// it is in: the type key then takes that label optionally, as the path key's function does
			// (`TypeKeyLayout.requiredReadsOfBody(_:)`).
			record.readsOnlyIfAvailable = readsOptionalCycleParameter
			// A place whose call sees no declaration of the fulfilling label, or only one of no form the rename reads, where
			// another call of the variant's one function sees one that gives it a value, binds `nil`
			// (`TypeKeyLayout.spelledStatement(_:inClass:at:)`), as 2.4.6 writes it there, in a production root's world as in a
			// mock's. The type key checks each such place against what the tree reads there.
			if autoclosureCall == nil {
				record.textBoundToNil = ScopeGenerator.referencingDeclaration(of: "let \(property.asSource) = nil", by: declarationReference)
				// A class whose look-up finds the wrapper itself, rather than its function's optional parameter, reads its
				// instance directly (`TypeKeyLayout.spelledStatement(_:inClass:at:)`).
				if readsWrapperFromOptionalParameter {
					record.textReadingDeclaredWrapper = renameRecord(of: property, fulfilledBy: fulfillingProperty, readsWrappersInstance: true, autoclosureCall: nil, erasedToConcreteExistential: erasedToConcreteExistential, fulfillingBindingIsOptional: fulfillingBindingIsOptional || world.isMockWorld, declarationReference: declarationReference).text
				}
			}
			// A function's `@Sendable` copy that only calls handing the wrapper reach takes it non-optional.
			if readsWrapperFromOptionalParameter, !readsRootWrappersInstance {
				record.textReadingNonOptionalWrapper = renameRecord(of: property, fulfilledBy: fulfillingProperty, readsWrappersInstance: true, autoclosureCall: autoclosureCall, erasedToConcreteExistential: erasedToConcreteExistential, fulfillingBindingIsOptional: false, declarationReference: declarationReference).text
			}
			return record
		case nil:
			// A required rename is bound from its fulfilling property, which its scope requires.
			return renameRecord(of: property, fulfilledBy: fulfillingProperty, readsWrappersInstance: readsWrappersInstance, autoclosureCall: autoclosureCall, erasedToConcreteExistential: erasedToConcreteExistential, fulfillingBindingIsOptional: false, declarationReference: declarationReference)
		}
	}

	/// Whether the read of its fulfilling label that the rename `declaration` makes, in `variant`, is answered by a lazy
	/// wrapper, as its variant's key says: the read (`alias` for a required rename, `optionalValue` for one only if
	/// available) keys as the kind of the declaration that answers it, a value or one of the two lazy wrappers, which every
	/// call of the variant shares. `nil` where the variant keys no such read.
	/// The channels a rename reads its fulfilling label on: `alias` for a required rename, `optionalValue` for one only if
	/// available (`TypeFactsGraph.ownReads(of:forMockGeneration:labels:formsReadOnlyIfAvailable:)`).
	private static let channelsOfFulfillingRead: Set<ReadChannel> = [.alias, .optionalValue]

	private static func fulfillingKeyIsLazyWrapper(_ declaration: DeclarationID, variant: VariantID, in world: some NodeRecordVariantFacts) -> Bool? {
		zip(world.reads(of: declaration), world.keys(of: variant)).first { readID, _ in
			Self.channelsOfFulfillingRead.contains(world.read(readID).channel)
		}.map { isLazyWrapperOfAValueRead($0.1) }
	}

	private static func renameRecord(
		of property: Property,
		fulfilledBy fulfillingProperty: Property,
		readsWrappersInstance: Bool,
		readsWrapperFromOptionalParameter: Bool = false,
		readsOptionalWrapper: Bool = false,
		autoclosureCall: String?,
		erasedToConcreteExistential: Bool,
		fulfillingBindingIsOptional: Bool,
		declarationReference: String,
	) -> AliasPlaceRecord {
		let text = ScopeGenerator.referencingDeclaration(
			of: ScopeGenerator.aliasDeclaration(
				of: property,
				fulfilledBy: autoclosureCall ?? (readsWrappersInstance
					// A wrapper the function takes from its calls, `nil` where a call sees none, is read through its optional.
					? readsWrapperFromOptionalParameter ? "\(fulfillingProperty.label)?.\(Dependency.lazilyInstantiatedInstancePropertyName) ?? nil"
					// An optional wrapper a fill is handed is read through its optional, its instance the rename's optional value.
					: readsOptionalWrapper ? "\(fulfillingProperty.label)?.\(Dependency.lazilyInstantiatedInstancePropertyName)"
					: "\(fulfillingProperty.label).\(Dependency.lazilyInstantiatedInstancePropertyName)"
					: fulfillingProperty.label),
				ofType: fulfillingProperty.typeDescription,
				erasedToConcreteExistential: erasedToConcreteExistential,
				fulfillingValueMayBeOptional: fulfillingBindingIsOptional,
			),
			by: declarationReference,
		)
		// The autoclosure is the initializer's parameter, which no declaration answers.
		guard autoclosureCall == nil else {
			return AliasPlaceRecord(property: property, fulfillingProperty: nil, text: text, reads: [])
		}
		var record = AliasPlaceRecord(property: property, fulfillingProperty: fulfillingProperty, text: text)
		func spelled(reading fulfillingValue: String, fulfillingValueMayBeOptional: Bool) -> String {
			ScopeGenerator.referencingDeclaration(
				of: ScopeGenerator.aliasDeclaration(
					of: property,
					fulfilledBy: fulfillingValue,
					ofType: fulfillingProperty.typeDescription,
					erasedToConcreteExistential: erasedToConcreteExistential,
					fulfillingValueMayBeOptional: fulfillingValueMayBeOptional,
				),
				by: declarationReference,
			)
		}
		if readsWrappersInstance {
			// A function that takes the label as a value, or the wrapper optionally, where its calls hold the label in two
			// forms, reads the label as it takes it (`TypeKeyLayout.spelledStatement(_:inClass:at:)`).
			record.textReadingValue = spelled(reading: fulfillingProperty.label, fulfillingValueMayBeOptional: fulfillingBindingIsOptional)
			let textReadingOptionalValue = spelled(reading: fulfillingProperty.label, fulfillingValueMayBeOptional: true)
			if textReadingOptionalValue != record.textReadingValue {
				record.textReadingOptionalValue = textReadingOptionalValue
			}
			if !readsWrapperFromOptionalParameter, !readsOptionalWrapper {
				record.textReadingOptionalWrapper = spelled(reading: "\(fulfillingProperty.label)?.\(Dependency.lazilyInstantiatedInstancePropertyName)", fulfillingValueMayBeOptional: true)
			}
		} else if fulfillingProperty.typeDescription.unwrapped.lazilyInstantiatedInstanceType == nil {
			// A rename whose variant's key reads a value, in a function shared by calls of which some hold the label lazily: a
			// seam's hole fill that every route calls, which takes the label as each route's form combines it
			// (`parameterType(combining:)`), or reads the mock root's wrapper. Where the look-up finds the label declared as
			// a lazy wrapper, optional or not, the rename reads its instance, as 2.4.5 reads it on each route. A rename of the
			// wrapper itself (`ofType: LazilyInstantiated<X>.self`) reads the wrapper on every route.
			record.textReadingDeclaredWrapper = spelled(reading: "\(fulfillingProperty.label).\(Dependency.lazilyInstantiatedInstancePropertyName)", fulfillingValueMayBeOptional: fulfillingBindingIsOptional)
			record.textReadingOptionalWrapper = spelled(reading: "\(fulfillingProperty.label)?.\(Dependency.lazilyInstantiatedInstancePropertyName)", fulfillingValueMayBeOptional: true)
		}
		return record
	}
}
