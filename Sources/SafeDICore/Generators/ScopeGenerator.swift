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

import Foundation
import SwiftParser
import SwiftSyntax

/// A model capable of generating code for a scope’s dependency tree.
actor ScopeGenerator: CustomStringConvertible, Sendable {
	// MARK: Initialization helpers

	// Each part of what the initializer works out from a scope's children is a function of its own, kept out of the
	// initializer: as one function, the initializer took most of the time an optimized build of this module takes.

	/// The names a scope of `instantiable` declares `@escaping` itself, without its children's: those its initializers'
	/// parameters declare so, those its aliases name in place of one, and those of the seam or public mock it calls. A call
	/// place of the per-type plan declares the union of these over every scope its tree reaches (`CallPlaceShadow`).
	nonisolated static func typesDeclaredEscaping(
		ownedBy instantiable: Instantiable,
		publicMockCall: PublicMockCall?,
		seamCall: SeamCall?,
	) -> Set<TypeDescription> {
		var typesDeclaredEscaping = instantiable.typesDeclaredEscapingByItsDeclaration
		typesDeclaredEscaping.formUnion(publicMockCall?.typesDeclaredEscaping ?? [])
		typesDeclaredEscaping.formUnion(seamCall?.typesDeclaredEscaping ?? [])
		return typesDeclaredEscaping
	}

	/// What a scope's place in the cycles closed beneath it makes of it.
	private struct CycleClosings {
		let childrenTakePartInCycle: Bool
		let cycleClosedOnDeclarations: Set<BuiltDeclaration>
		let isReferencedByCycleClosingScope: Bool
		let buildsInSendableFunction: Bool
		let cycleClosedOnDeclarationsReferencedFromSendableFunction: Set<BuiltDeclaration>
	}

	/// How the fills and dispatchers of a scope's calls are referred to, and which are `@Sendable` or inlined.
	private struct FillReferences {
		let sendableFillKeys: Set<String>
		let namedFillKeys: Set<String>
		let inlinableFillKeys: Set<String>
		let referencedFillNamesByKey: [String: String]
		let fillKeysReferencedFromSendableFunction: Set<String>
		let publicMockLevelReentries: [String: PublicMockLevelFunctions.Reentry]
	}

	@inline(never)
	nonisolated private static func onlyIfAvailableDependencies(
		of dependencies: [Dependency],
		cycleParameters: [CycleParameter],
	) -> [OnlyIfAvailableDependency] {
		dependencies.compactMap { dependency in
			switch dependency.source {
			case let .received(onlyIfAvailable):
				onlyIfAvailable
					? OnlyIfAvailableDependency(
						unwrappedFulfillingProperty: dependency.property.asUnwrappedProperty,
						unavailableProperties: [dependency.property],
					)
					: nil
			case let .aliased(fulfillingProperty, _, onlyIfAvailable):
				// The alias is declared either way – bound to `nil` where its fulfilling property is unavailable – and the
				// type declaring it is passed the alias.
				onlyIfAvailable
					? OnlyIfAvailableDependency(unwrappedFulfillingProperty: fulfillingProperty.asUnwrappedProperty, unavailableProperties: [fulfillingProperty])
					: nil
			case .instantiated, .forwarded:
				nil
			}
		} + cycleParameters.compactMap { parameter in
			// A parameter of the builder function a lazy cycle closes on that no receiver requires is passed `nil` where
			// the scope that would pass it generates its nearest declaration after this scope.
			parameter.isRequired
				? nil
				: OnlyIfAvailableDependency(unwrappedFulfillingProperty: parameter.property.asUnwrappedProperty, unavailableProperties: [parameter.property])
		}
	}

	/// Whether a property a child requires be passed in must be received by a scope too: the scope does not provide it.
	nonisolated private static func isReceivedFromAncestors(
		_ property: Property,
		propertiesToDeclare: Set<Property>,
		forwardedProperties: Set<Property>,
	) -> Bool {
		!provides(property, declaredProperties: propertiesToDeclare, forwardedProperties: forwardedProperties)
	}

	/// Whether a scope declares or forwards a form of `property` that a receive of it only if available reads (see
	/// `Property.formsReadByOnlyIfAvailableReceive`): the receive reads that nearest declaration, and receives nothing
	/// from the scope's ancestors.
	nonisolated private static func providesAFormReadByOnlyIfAvailableReceive(
		of property: Property,
		propertiesToDeclare: Set<Property>,
		forwardedProperties: Set<Property>,
	) -> Bool {
		property.formsReadByOnlyIfAvailableReceive.contains { propertiesToDeclare.contains($0) || forwardedProperties.contains($0) }
	}

	/// The properties the builder function of a member of a loop of builders rebinds (see `reboundProperties`).
	@inline(never)
	nonisolated private static func reboundProperties(
		_ reboundProperties: Set<Property>,
		builtProperty property: Property,
		builtDeclaration declaration: BuiltDeclaration,
		instantiable: Instantiable,
		children: [ScopeGenerator],
		forwardedProperties: Set<Property>,
		cycleParameters: [CycleParameter],
	) -> [Property] {
		// The function rebinds what its tree receives inside its loop, in the order its body first receives each, except a
		// label its own parameters name: the body reads the parameter.
		var parameterLabels = Set(forwardedProperties.map(\.label))
		for parameter in cycleParameters {
			parameterLabels.insert(parameter.property.label)
		}
		// The forms of each label, in property order.
		var reboundFormsByLabel = [String: [Property]]()
		for reboundProperty in reboundProperties.sorted() where !parameterLabels.contains(reboundProperty.label) {
			reboundFormsByLabel[reboundProperty.label, default: []].append(reboundProperty)
		}
		let firstReceives = inOrderTheBodyFirstReceives(
			ofLabels: reboundFormsByLabel,
			builtProperty: property,
			builtDeclaration: declaration,
			builtType: instantiable.concreteInstantiable,
			ownDependencies: instantiable.dependencies,
			children: children,
		)
		// Every label rebound is received in the body, so the walk meets each.
		return firstReceives.flatMap(\.value)
	}

	/// What one fill binds for every place of `places`, the places of one case nested by type in builder order. A label the
	/// case's payload carries is its payload's field. Any other label is read from the nearest level that holds it on each
	/// route, which a field bound from a deferred parameter is not, since inline reads the caller's declaration there: the
	/// field is that level's, made optional where one route holds it only optionally, so every route can hand it. A
	/// label no level holds on any route keeps its deferred parameter's field, which the fill reads from the caller's
	/// scope directly. Forms of one label that differ in more than optionality are left to `validateFills`
	/// (`FillFinding.Kind.fieldFormsDifferBetweenPlaces`), which `irreconcilableFields(of:)` finds.
	static func caseFields(of places: [SeamSignature.Hole]) -> CaseFields {
		var caseFields = CaseFields()
		guard let firstPlace = places.first else { return caseFields }
		let payloadLabels = Set((firstPlace.enumPlace?.values ?? []).map(\.property.label))
		let fieldsByLabelByPlace = places.map { place in
			Dictionary(place.fields.map { ($0.property.label, $0) }, uniquingKeysWith: { first, _ in first })
		}
		var labels = [String]()
		var seenLabels = Set<String>()
		for place in places {
			for field in place.fields where seenLabels.insert(field.property.label).inserted {
				labels.append(field.property.label)
			}
		}
		for label in labels {
			let held = fieldsByLabelByPlace.compactMap { $0[label] }
			guard !payloadLabels.contains(label) else {
				caseFields.fields += held.prefix(1)
				continue
			}
			let heldByLevels = held.filter { !$0.isDeferredParameter }
			guard let firstHeld = heldByLevels.first else {
				caseFields.fields += held.prefix(1)
				continue
			}
			caseFields.fields.append(heldByLevels.first { $0.property.typeDescription.isOptional && $0.property.asUnwrappedProperty == firstHeld.property.asUnwrappedProperty } ?? firstHeld)
			if heldByLevels.count < places.count {
				caseFields.callerReadLabels.insert(label)
			}
		}
		return caseFields
	}

	/// What one fill binds for every place of `cases`, the cases of one case nested by type (a case of a graph per owner
	/// level and family, each answered by its own graph's query: a case of the called seam's own places in the called seam's
	/// graph, and a place the call passes up in the graph of the seam whose tree holds it, `Query.holdingCase(of:)`), whose
	/// emitting place is `hole`, by the rule `caseFields(of:)` states, read over every route to those cases instead of over
	/// their places: a label's fields are the distinct field answers of its routes (`SeamSignature.Places.Query.answers(ofLabel:at:)`),
	/// each case's representative route's first, and a label some route answers with no level's field is read from the
	/// caller's scope there. A seam that passes a place up binds nothing the place's fill can read (what it binds on its
	/// paths to the call is `boundByPassingUpSeam`, which `validateFills` reports), so the holding seam's answers are all a
	/// passed-up place's fill reads. The labels are in the order `hole` carries them, then in the order the graphs first
	/// reach the others, as `caseFields(of:)` takes the first place's first.
	static func caseFields(ofResolvedCases cases: [SeamSignature.Places.Query.ResolvedCase], hole: SeamSignature.Hole) -> CaseFields {
		var caseFields = CaseFields()
		let payloadLabels = Set((hole.enumPlace?.values ?? []).map(\.property.label))
		var labels = hole.fields.map(\.property.label)
		var seenLabels = Set(labels)
		for resolved in cases {
			for label in resolved.query.labels(reaching: resolved.caseIndex) where seenLabels.insert(label).inserted {
				labels.append(label)
			}
		}
		// An answer's indices are its own graph's, so two graphs' answers are told apart by the graph that answers them; the
		// graph's identity orders nothing.
		struct GraphAnswer: Hashable {
			let graph: ObjectIdentifier
			let answer: SeamSignature.Places.Answer
		}
		for label in labels {
			var held = [SeamSignature.Hole.Field]()
			var answerCount = 0
			var seenAnswers = Set<GraphAnswer>()
			for resolved in cases {
				for answer in resolved.query.answers(ofLabel: label, at: resolved.caseIndex) where seenAnswers.insert(GraphAnswer(graph: ObjectIdentifier(resolved.query), answer: answer)).inserted {
					answerCount += 1
					guard case let .field(level, declaration) = answer else { continue }
					held.append(resolved.query.places.declaration(level: level, declaration: declaration).field)
				}
			}
			guard let firstField = held.first else { continue }
			guard !payloadLabels.contains(label) else {
				caseFields.fields.append(firstField)
				continue
			}
			let heldByLevels = held.filter { !$0.isDeferredParameter }
			guard let firstHeld = heldByLevels.first else {
				caseFields.fields.append(firstField)
				continue
			}
			caseFields.fields.append(heldByLevels.first { $0.property.typeDescription.isOptional && $0.property.asUnwrappedProperty == firstHeld.property.asUnwrappedProperty } ?? firstHeld)
			if heldByLevels.count < answerCount || cases.contains(where: { innerRoutesLack(label, atCasesAt: [$0.caseIndex], in: $0.query) }) {
				caseFields.callerReadLabels.insert(label)
			}
		}
		return caseFields
	}

	/// Whether a route to one of the cases at `caseIndices` reads `label` past a fill on it, in the called seam's tree, where
	/// some route of the filled case holds it and another does not: on that other route inline reads the declaration
	/// enclosing the call. A route reads past the fill where its nearest declaration is the fill's own level, which holds
	/// what the called seam hands the fill, or where no level of its own holds the label.
	private static func innerRoutesLack(_ label: String, atCasesAt caseIndices: [Int], in query: SeamSignature.Places.Query) -> Bool {
		caseIndices.contains { caseIndex in
			let ownAnswers = query.answers(ofLabel: label, at: caseIndex)
			let readsPastEveryFill = ownAnswers.contains { !isHeldByLevel($0, in: query) }
			return query.filledCases(onRoutesTo: caseIndex).contains { fillLevel, filledCase in
				guard readsPastEveryFill || ownAnswers.contains(where: { answer in
					guard case let .field(level, _) = answer else { return false }
					return level == fillLevel
				}) else { return false }
				let innerAnswers = filledCase.query.answers(ofLabel: label, at: filledCase.caseIndex)
				return innerAnswers.contains { isHeldByLevel($0, in: filledCase.query) } && innerAnswers.contains { !isHeldByLevel($0, in: filledCase.query) }
			}
		}
	}

	/// Whether `answer` is a field of a level of `query`'s graph not bound from a deferred parameter.
	private static func isHeldByLevel(_ answer: SeamSignature.Places.Answer, in query: SeamSignature.Places.Query) -> Bool {
		guard case let .field(level, declaration) = answer else { return false }
		return !query.places.declaration(level: level, declaration: declaration).field.isDeferredParameter
	}

	/// The fields of `places`, the places of one case nested by type, whose label some of them carry in forms that differ in
	/// more than optionality, from levels: one fill cannot take them as one parameter. Each label's forms in the order of
	/// their declarations' locations, so the one a diagnostic is reported at never depends on a type's name.
	static func irreconcilableFields(of places: [SeamSignature.Hole]) -> [String: [SeamSignature.Hole.Field]] {
		guard let firstPlace = places.first else { return [:] }
		return irreconcilableFields(among: places.flatMap(\.fields), payloadOf: firstPlace)
	}

	/// `irreconcilableFields(of:)` read over every route to `cases`, the cases of one case nested by type whose emitting place
	/// is `hole`, each in the graph of the seam whose tree holds it (`CalledBuilders.holdingCase(ofSite:in:)`): the field
	/// answers of each label's routes (`SeamSignature.Places.Query.answers(ofLabel:at:)`) in place of the fields of its places.
	static func irreconcilableFields(ofResolvedCases cases: [SeamSignature.Places.Query.ResolvedCase], hole: SeamSignature.Hole) -> [String: [SeamSignature.Hole.Field]] {
		var fields = [SeamSignature.Hole.Field]()
		for resolved in cases {
			for label in resolved.query.labels(reaching: resolved.caseIndex) {
				for answer in resolved.query.answers(ofLabel: label, at: resolved.caseIndex) {
					guard case let .field(level, declaration) = answer else { continue }
					fields.append(resolved.query.places.declaration(level: level, declaration: declaration).field)
				}
			}
		}
		return irreconcilableFields(among: fields, payloadOf: hole)
	}

	/// The fields among `fields` whose label they carry in forms that differ in more than optionality, from levels, beside the
	/// payload of `place`'s enum case (`irreconcilableFields(of:)`).
	private static func irreconcilableFields(among fields: [SeamSignature.Hole.Field], payloadOf place: SeamSignature.Hole) -> [String: [SeamSignature.Hole.Field]] {
		// The first field of each form of each label, in the order the fields come. A case's places carry each label in one
		// form or few, so a field is compared with its label's forms found so far, and its label is hashed once; a label
		// carried in many forms looks its forms up instead, so no label costs more than a lookup per field.
		var formsByLabel = [String: LabelForms]()
		for field in fields where !field.isDeferredParameter {
			formsByLabel[field.property.label, default: LabelForms()].insert(field)
		}
		for value in place.enumPlace?.values ?? [] {
			formsByLabel[value.property.label] = nil
		}
		return formsByLabel.compactMapValues { forms in
			guard forms.fields.count > 1, Set(forms.fields.map(\.property.asUnwrappedProperty)).count > 1 else { return nil }
			// Each field a place carries is a declaration's, at its own location (`SeamBuilderParameters.fields(of:)`), so the
			// locations order the forms. The forms are put in property order first, which the stable sort keeps among any
			// two at one location, so the order never depends on the order the fields came in.
			return forms.fields
				.sorted { $0.property < $1.property }
				.sorted { Dependency.DeclarationLocation.precedesInSourceOrder($0.declarationLocation, $1.declarationLocation) }
		}
	}

	/// The first field of each form one label is carried in, in the order the fields come (`irreconcilableFields(among:payloadOf:)`).
	private struct LabelForms {
		/// The first field of each form.
		private(set) var fields = [SeamSignature.Hole.Field]()
		/// The forms of `fields`, held only once there are more than a few of them, which a field is then looked up in.
		private var properties = Set<Property>()

		mutating func insert(_ field: SeamSignature.Hole.Field) {
			if fields.count < Self.formsComparedInTurn {
				guard !fields.contains(where: { $0.property == field.property }) else { return }
				fields.append(field)
				if fields.count == Self.formsComparedInTurn {
					properties = Set(fields.map(\.property))
				}
			} else if properties.insert(field.property).inserted {
				fields.append(field)
			}
		}

		/// How many forms a field is compared with in turn before they are looked up: a label is nearly always carried in one
		/// form, or two where its places disagree.
		private static let formsComparedInTurn = 2
	}

	/// The property a fill of `hole` builds, with its instance, where it is no instantiator: the type that owns the place
	/// declares it, so a receive of it in the fill's tree is not received from the scopes enclosing the call. The fill's
	/// tree finds it still being built and passes a receive only if available `nil`, as the same types built inline do,
	/// and a required one is the cycle validation reports; a tree that received it from the caller's scope would hand a
	/// seam a parameter, and a mock an override, that nothing reads. An instantiator is left out: a receive of one is
	/// `receivesInstantiatorBuildingSite`.
	static func propertiesBeingBuilt(byFillOf hole: SeamSignature.Hole) -> Set<Property> {
		guard !isBuilder(hole.property) else { return [] }
		var properties: Set<Property> = [hole.property]
		if let instanceProperty = hole.property.asLazilyInstantiatedInstanceProperty {
			properties.insert(instanceProperty)
		}
		return properties
	}

	/// What a fill of `hole` binds from the site's scope struct (`FillStructBindings`). A public mock takes no deferred
	/// parameter, so its fill binds every field. A seam's fill reads a field bound from a deferred parameter of the
	/// caller's scope, but for a place a seam passes up from a seam it calls, whose deferred fields hold the memo of what
	/// that call passed, which the fill binds from the struct (`fillUnderConstruction`). So does a fill some route hands
	/// such a memo through the levels on a carried route, by each label of `handedMemoByLabel`
	/// (`FillDispatcher.memosHanded(toFills:ofPublicMockCall:labelsReadOnlyAsPlaceField:readingSendableWrapper:among:)`):
	/// its field is then that memo's, whose forms it binds in place of the place's field of the label, so a read of the
	/// place's field that the memo does not provide is the caller's, as the tree's fill reads it. `callerReadLabels` are
	/// the labels the one fill of the place's case reads of the caller's scope on some route (`CaseFields.callerReadLabels`),
	/// which hide nothing from the caller, and so are `labelsSomeInnerRouteLacks`, those of the place's fields it reads of
	/// the caller's scope on some route of an inner seam's enum (`InnerScopeReaders.labelsSomeInnerRouteLacks(of:)`).
	static func structBindings(
		ofFillOf hole: SeamSignature.Hole,
		passedByPublicMockCall: Bool,
		labelsSomeInnerRouteLacks: Set<String>,
		handedMemoByLabel: [String: FillDispatcher.HandedMemo] = [:],
		callerReadLabels: Set<String> = [],
	) -> FillStructBindings {
		structBindingLabels(ofFillOf: hole, passedByPublicMockCall: passedByPublicMockCall, labelsSomeInnerRouteLacks: labelsSomeInnerRouteLacks, handedMemoByLabel: handedMemoByLabel, callerReadLabels: callerReadLabels).bindings
	}

	/// The fields and labels `structBindings(ofFillOf:passedByPublicMockCall:labelsSomeInnerRouteLacks:handedMemoByLabel:callerReadLabels:)`
	/// makes its forms of, for a caller that numbers each form as it reads it rather than gathering the forms by value.
	static func structBindingLabels(
		ofFillOf hole: SeamSignature.Hole,
		passedByPublicMockCall: Bool,
		labelsSomeInnerRouteLacks: Set<String>,
		handedMemoByLabel: [String: FillDispatcher.HandedMemo] = [:],
		callerReadLabels: Set<String> = [],
	) -> FillStructBindingLabels {
		let readsDeferredFieldsFromStruct = passedByPublicMockCall || hole.innerSeamType != nil
		let fields = handedMemoByLabel.isEmpty ? hole.fields : hole.fields.map { field in
			handedMemoByLabel[field.property.label].map { field.handedAsMemo($0) } ?? field
		}
		var boundLabels = Set<String>()
		for field in fields where readsDeferredFieldsFromStruct || !field.isDeferredParameter || handedMemoByLabel[field.property.label] != nil {
			boundLabels.insert(field.property.label)
		}
		// Most fills read no bound label of the caller's scope, so what hides the fill's reads is what it binds.
		let hiddenLabels = boundLabels.subtracting(labelsSomeInnerRouteLacks).subtracting(callerReadLabels)
		return FillStructBindingLabels(fields: fields, boundLabels: boundLabels, hiddenLabels: hiddenLabels.count == boundLabels.count ? nil : hiddenLabels, beingBuilt: propertiesBeingBuilt(byFillOf: hole))
	}

	/// The fields a fill binds from the site's scope struct by label, of which `structBindings(ofFillOf:…)` makes the forms
	/// (`FillStructBindings`).
	struct FillStructBindingLabels {
		/// The fields of the fill's place, each handed as the memo some route hands the fill of its label.
		let fields: [SeamSignature.Hole.Field]
		/// The labels of the fields the fill binds from the struct.
		let boundLabels: Set<String>
		/// The labels of `boundLabels` whose forms hide the fill's reads from the caller, where some bound label does not;
		/// `nil` where each does.
		let hiddenLabels: Set<String>?
		/// The property the fill builds (`propertiesBeingBuilt(byFillOf:)`).
		let beingBuilt: Set<Property>

		/// Each form of the fields labeled in `labels` the fill binds (`fieldForms(of:boundLabels:)`), and those it builds,
		/// in field order, a form twice where two fields hold it.
		func forEachForm(labeledIn labels: Set<String>, _ body: (Property) -> Void) {
			for field in fields where labels.contains(field.property.label) {
				body(field.property)
				if let instanceProperty = field.property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding {
					body(instanceProperty)
				}
			}
			beingBuilt.forEach(body)
		}

		var bindings: FillStructBindings {
			let bound = ScopeGenerator.fieldForms(of: fields, boundLabels: boundLabels).union(beingBuilt)
			return FillStructBindings(
				bound: bound,
				hiddenFromCaller: hiddenLabels.map { ScopeGenerator.fieldForms(of: fields, boundLabels: $0).union(beingBuilt) } ?? bound,
			)
		}
	}

	/// The properties a fill declares that binds those of `fields` labeled in `boundLabels`: the property of each field of
	/// the site's scope struct it binds and, for a lazily instantiated field, the instance a receive reads by value.
	static func fieldForms(of fields: [SeamSignature.Hole.Field], boundLabels: Set<String>) -> Set<Property> {
		var fieldForms = Set<Property>()
		for field in fields where boundLabels.contains(field.property.label) {
			fieldForms.insert(field.property)
			if let instanceProperty = field.property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding {
				fieldForms.insert(instanceProperty)
			}
		}
		return fieldForms
	}

	/// The name of the function a caller generates to fill `hole`'s builder, unless a name of the scope it is declared in
	/// has that name (see `ScopeGeneratorUnderConstruction`).
	static func fillFunctionName(of hole: SeamSignature.Hole) -> String {
		// A fill's hole is a place of a seam whose builders are shaped, so it has its case nested by type (`enumPlace`),
		// whose enum `scopeTypeName` names. Joined unspelled, then spelled once: a seam's stem can be a raw identifier's
		// text. A case nested in the root is named after its enum too.
		let enumName = hole.enumPlace?.rootEnumTypeName == nil ? "" : "\(hole.scopeTypeName)_"
		let caseName = hole.enumPlace?.caseName ?? ""
		return functionName(toBuildPropertyNamed: "\(hole.builderLabel.spelledWithoutBackticks)_\(DependencyTreeGenerator.seamStem(of: hole.scopeSeamType))_\(enumName)\(caseName.spelledWithoutBackticks)".spelledAsIdentifier)
	}

	/// The fields a site reads where it is built: its scope struct's. A site inside a fill whose case is nested by type
	/// reads its own payload's and those of the cases on its route inside the innermost fill; the cases further out carry
	/// what the seam's tree bound before the call, and the scope value the inner seam handed the fill, which the fill takes
	/// as a parameter, never a field of its struct.
	private static func fieldsCarried(by site: SeamSignature.Hole) -> [SeamSignature.Hole.Field] {
		guard let enumPlace = site.enumPlace, let lastFillStep = enumPlace.route.lastIndex(where: \.leadsIntoFill) else { return site.fields }
		return enumPlace.route[(lastFillStep + 1)...].flatMap { $0.values?.fields ?? [] } + enumPlace.values
	}

	/// What identifies a fill: the site it fills, by the seam whose tree holds the site and the name of the site's scope
	/// struct, never by the seam whose call the fill is declared for, so a call inside the fill of the seam that holds
	/// the site, or of a seam that passes the site's builder up, passes the fill.
	static func fillKey(of hole: SeamSignature.Hole) -> String {
		// A fill's hole is a place of a seam whose builders are shaped, so it has its case nested by type (`enumPlace`),
		// which every place of its type's property shares: the site's path tells the places apart.
		// The hole spells it once (`SeamSignature.Hole.fillKey`).
		hole.fillKey
	}

	/// What identifies the case a fill fills: one fill of a call generates the code of every place of a case nested by type.
	static func fillCaseKey(of hole: SeamSignature.Hole) -> String {
		// The hole spells it once (`SeamSignature.Hole.fillCaseKey`).
		hole.fillCaseKey
	}

	/// Whether a scope that declares `declaredProperties` and forwards `forwardedProperties` provides
	/// `property` to the scopes beneath it, which then do not receive it from the scope's ancestors:
	/// the scope declares or forwards the property itself or, for an optional property, its unwrapped
	/// form (a declared form handles a non-optional version promoted to satisfy both required and
	/// onlyIfAvailable receivers; a forwarded `x: X` fulfills an `x: X?` beneath it). A scope declares a
	/// lazily instantiated property together with the property that receives its instance by value,
	/// and forwards it together with that property too. A mock's promotion asks it of the mocked type's
	/// own aliases, which the mock binds at its root, beside the dependencies it promotes.
	nonisolated static func provides(
		_ property: Property,
		declaredProperties: Set<Property>,
		forwardedProperties: Set<Property>,
	) -> Bool {
		// Every scope of every tree asks this of each property its children receive, and most scopes forward nothing.
		(!declaredProperties.isEmpty && declaredProperties.contains(property))
			|| (!forwardedProperties.isEmpty && forwardedProperties.contains(property))
			|| (property.typeDescription.isOptional
				&& ((!declaredProperties.isEmpty && declaredProperties.contains(property.asUnwrappedProperty))
					|| (!forwardedProperties.isEmpty && forwardedProperties.contains(property.asUnwrappedProperty))))
	}

	/// Whether a scope that declares `declaredProperties` and forwards `forwardedProperties` declares the
	/// property an alias of `fulfillingProperty` it declares binds against, which then is not received from
	/// the scope's ancestors: the exact property for a required alias, and any form an `onlyIfAvailable`
	/// alias reads (see `Property.formsReadByOnlyIfAvailableReceive`).
	private static func declaresFulfillingProperty(
		of fulfillingProperty: Property,
		onlyIfAvailable: Bool,
		declaredProperties: Set<Property>,
		forwardedProperties: Set<Property>,
	) -> Bool {
		(onlyIfAvailable ? fulfillingProperty.formsReadByOnlyIfAvailableReceive : [fulfillingProperty]).contains {
			declaredProperties.contains($0) || forwardedProperties.contains($0)
		}
	}

	/// The receives a type's own `dependencies` make from above its builder function, in declaration order, each with the
	/// dependency that makes it: a received property, and the property an alias binds against where the type does not
	/// declare it. An alias of a property its own type declares reads that declaration, also where a cycle-closing scope
	/// calls the type's builder function, which binds its own: it receives nothing.
	nonisolated static func receivesFromAbove(ofOwnDependencies dependencies: [Dependency]) -> [(property: Property, dependency: Dependency)] {
		var receives = [(property: Property, dependency: Dependency)]()
		// Read only for a type with an alias, which few are.
		var ownDeclaredProperties: Set<Property>?
		for dependency in dependencies {
			switch dependency.source {
			case .received:
				receives.append((dependency.property, dependency))
			case let .aliased(fulfillingProperty, _, onlyIfAvailable):
				let declaredProperties = ownDeclaredProperties ?? propertiesDeclared(byOwnDependencies: dependencies)
				ownDeclaredProperties = declaredProperties
				guard !declaresFulfillingProperty(
					of: fulfillingProperty,
					onlyIfAvailable: onlyIfAvailable,
					declaredProperties: declaredProperties,
					forwardedProperties: [],
				) else { continue }
				receives.append((fulfillingProperty, dependency))
			case .instantiated, .forwarded:
				continue
			}
		}
		return receives
	}

	/// The properties `dependencies`, a type's own, declare for the scopes the type builds: those it instantiates and
	/// those it forwards, each lazily instantiated one followed by the property that receives its instance by value. An
	/// alias of one of them is bound inside the type's builder function, and receives nothing from above it.
	private static func propertiesDeclared(byOwnDependencies dependencies: [Dependency]) -> Set<Property> {
		var declaredProperties = Set<Property>()
		for dependency in dependencies {
			switch dependency.source {
			case .instantiated, .forwarded:
				declaredProperties.formUnion(dependency.receivableProperties)
			case .received, .aliased:
				continue
			}
		}
		return declaredProperties
	}

	/// The extension a root of the dependency tree declares around `statements`, the body the type key laid out; nothing
	/// for a root without dependencies.
	@inline(never)
	static func rootCode(of instantiable: Instantiable, writing statements: [GeneratedCode]) throws -> GeneratedCode {
		try rootInitializer(of: instantiable)?.spelled(writing: BuilderFunctionGraph(body: statements.map(Statement.verbatim))) ?? .empty
	}

	/// What one place draws of its own in the DOT graph: an edge to each node it draws, in order, then to each property
	/// it forwards, sorted, and the generator that draws each drawn node's own edges, if any.
	struct DOTDrawing {
		/// The place's own node.
		let node: String
		let drawn: [(node: String, generator: ScopeGenerator?)]
		/// The nodes of the properties the place forwards, sorted.
		let forwarded: [String]

		var lines: [String] {
			var lines = [String]()
			for drawnNode in drawn {
				lines.append("    \(node) -- \(drawnNode.node)")
			}
			for forwardedNode in forwarded {
				lines.append("    \(node) -- \(forwardedNode)")
			}
			return lines
		}
	}

	/// A place of this scope's seam call with no fill of its own among the call's children, as the drawing of the tree
	/// lists it (`generateDOT()`).
	private struct PlaceDrawnWithAnotherFill {
		/// The place's property, which its edge names.
		let property: Property
		/// The key of the fill among the call's children whose tree is drawn for it.
		let fillKey: String
		/// How many fills the call built before the place, in the order of the call's arguments.
		let builtFillCountBefore: Int
	}

	/// What a receive is handed in one place, as `receivedValueSupplies` records it.
	private enum SupplyOutcome {
		/// A declaration's value, an absent one's included.
		case handedValue
		/// `nil`, which generation passes it.
		case passedNil
		/// Nothing: `generate` reports that nothing provides it.
		case unfulfilled
	}

	/// The same for the mock of `instantiable`, whose parameters with the defaults it is handed `parameters` classifies.
	static func fulfillersOfMockOutsideTree(
		of instantiable: Instantiable,
		mockDefaults: [TypeDescription: FlatParameterMockDefault],
		parameters classifiedParameters: ([TypeDescription: FlatParameterMockDefault]) -> MockRootParameters,
	) -> Set<FulfillerImports.Fulfiller> {
		var fulfillers = Set<FulfillerImports.Fulfiller>()
		if let fulfiller = FulfillerImports.Fulfiller(instantiable: instantiable) {
			fulfillers.insert(fulfiller)
		}
		// The parameters are worked out again here only for a default that can need an import, which few mocks have.
		let mockDefaults = mockDefaults.filter { !$0.value.fulfillers.isEmpty }
		guard !mockDefaults.isEmpty else { return fulfillers }
		let parameters = classifiedParameters(mockDefaults)
		for forwardedParameterDefault in parameters.forwardedParameterDefaults.values {
			if case let .handWrittenMock(mockDefault) = forwardedParameterDefault {
				fulfillers.formUnion(mockDefault.fulfillers)
			}
		}
		for mockDefault in parameters.flatReceivedParameterMockDefaults.values {
			fulfillers.formUnion(mockDefault.fulfillers)
		}
		return fulfillers
	}

	// MARK: Private

	/// A property that generated code declares, as `nonSendableWrapperCaptures` sees it.
	private struct VisibleDeclaration {
		let property: Property
		/// The by-value property with which receivers read the instance of `property`, when it is lazily instantiated.
		let instanceProperty: Property?
		/// The type that declares the property, or `nil` for a property a mock root is handed or promotes because
		/// its tree receives it from outside the tree, and for a parameter of a seam's generated initializer, which
		/// the seam's tree receives from outside it too. For a parameter of a builder function a lazy cycle closes on,
		/// the declaration the scope that declares the function passes, if any.
		let declaringType: TypeDescription?
		let declarationLocation: Dependency.DeclarationLocation?
		/// How many `@Sendable` builder functions enclose the declaration.
		let sendableBuilderDepth: Int
		/// For a parameter of a builder function a lazy cycle closes on, as a walk of omissions enters it in the function's
		/// body (see `OmissionFindings`): the function. `nil` for every other declaration.
		var cycleFunction: Int?
		/// Whether the declaration is a field of the struct a public mock hands a fill of its place, which the fill binds:
		/// `declaringType`'s mock hands it the value, which its tree built or its own `mock()` was handed.
		var isHandedToFill = false
		/// Whether the declaration is absent: it stands, in a walk of the value each receive is handed, for the declaration
		/// that will provide a receive of `declaringType` nothing provides yet (see `receivedValueSupplies`).
		var isAbsent = false
		/// Whether the declaration stands, in the capture walk of a body of a root's per-type plan, for what answers a label
		/// the body reads from above (see `planCaptureSummary(asBodyOf:answeredBy:callPaths:parameterLabelsOfSendableCalls:)`): a read of it is the fold's
		/// to judge, with the declaration a call hands the body.
		var answersLabelFromAbove = false

		/// This declaration as the fold over a plan's calls sees it.
		var asFoldedDeclaration: PlanCaptureFold.Declaration {
			PlanCaptureFold.Declaration(property: property, instanceProperty: instanceProperty, declaringType: declaringType, declarationLocation: declarationLocation)
		}

		/// Whether a receive of `unwrappedProperty`, or of its optional form, resolves to this declaration.
		func provides(_ unwrappedProperty: Property) -> Bool {
			property.asUnwrappedProperty == unwrappedProperty || instanceProperty?.asUnwrappedProperty == unwrappedProperty
		}

		/// Whether this declaration makes exactly `property` receivable, as validation judges a required receive of it.
		func declares(_ property: Property) -> Bool {
			self.property == property || instanceProperty == property
		}
	}

	/// What a walk finds of the value each receive is handed (`receivedValueSupplies`).
	/// A builder function a lazy cycle closes on reads its parameters
	/// (see `CycleParameter`), which the scope that declares it passes as each scope that closes the cycle on it does, so
	/// a call in its body that omits one is judged at the calls of the function, by the declarations they pass, never by
	/// the declarations above the function, as `nonSendableWrapperCaptures` judges a capture of one.
	private struct OmissionFindings<Omission: Sendable>: Sendable {
		/// A call, in the body of a builder function a lazy cycle closes on, that omits a value of one of the function's
		/// parameters: an omission at each declaration a call of the function passes that provides `unwrappedProperty`.
		struct ParameterRead: Sendable {
			let function: Int
			let label: String
			/// The property the call's leaf receives, unwrapped.
			let unwrappedProperty: Property
			/// The omission, given the declaration that provides the value.
			let omission: @Sendable (VisibleDeclaration) -> Omission
		}

		/// A call of a builder function a lazy cycle closes on that passes its parameter of `label` a value: the
		/// declarations of the label where the call is made.
		struct Call: Sendable {
			let function: Int
			let label: String
			let declarations: [VisibleDeclaration]
		}

		/// The number the walk gives the next scope it visits, which tells apart the builder functions the walk enters.
		private(set) var nextVisitNumber: Int
		private(set) var omissions = [Omission]()
		private(set) var parameterReads = [ParameterRead]()
		private(set) var calls = [Call]()

		/// The findings of a visit, whose first visit beneath it is numbered `nextVisitNumber`.
		init(nextVisitNumber: Int) {
			self.nextVisitNumber = nextVisitNumber
		}

		/// Records the omission of a value of `unwrappedProperty` that `provider`, the declaration the omitting call's leaf
		/// would read, provides.
		mutating func append(reading unwrappedProperty: Property, from provider: VisibleDeclaration, omission: @escaping @Sendable (VisibleDeclaration) -> Omission) {
			if let function = provider.cycleFunction {
				parameterReads.append(ParameterRead(function: function, label: provider.property.label, unwrappedProperty: unwrappedProperty, omission: omission))
			} else {
				omissions.append(omission(provider))
			}
		}

		/// Records the call `child` makes of `function`, which it declares or closes a cycle on, with the declarations of
		/// each parameter's label among `declarationsByLabel`, where the call is made, but for those it passes `nil`.
		/// `function` is `nil` for a function that takes no parameters.
		mutating func recordCalls(by child: OrderedChild, of function: Int?, among declarationsByLabel: [String: [VisibleDeclaration]]) {
			guard let function else { return }
			for parameter in child.generator.cycleParameters where !child.unavailableProperties.contains(parameter.property) {
				calls.append(Call(function: function, label: parameter.property.label, declarations: declarationsByLabel[parameter.property.label, default: []]))
			}
		}

		/// Adds the findings of a visit this visit made, which numbered the visits beneath it from this visit's
		/// `nextVisitNumber`.
		mutating func append(contentsOf findings: Self) {
			nextVisitNumber = findings.nextVisitNumber
			omissions.append(contentsOf: findings.omissions)
			parameterReads.append(contentsOf: findings.parameterReads)
			calls.append(contentsOf: findings.calls)
		}

		/// The omissions, with each parameter read judged at every call of its function: an omission at each declaration a
		/// call passes that provides what the read receives, or, where a call passes a parameter of an enclosing function,
		/// at the calls of that function in turn.
		func judged() -> [Omission] {
			guard !parameterReads.isEmpty else { return omissions }
			var callsByFunction = [Int: [Call]]()
			for call in calls {
				callsByFunction[call.function, default: []].append(call)
			}
			var omissions = omissions
			for read in parameterReads {
				var judgedFunctions: Set = [read.function]
				var functionsToJudge = [read.function]
				while let function = functionsToJudge.popLast() {
					for call in callsByFunction[function, default: []] where call.label == read.label {
						guard let provider = call.declarations.first(where: { $0.provides(read.unwrappedProperty) }) else { continue }
						if let enclosingFunction = provider.cycleFunction {
							// A call that passes a function's parameter passes what that function's calls pass.
							if judgedFunctions.insert(enclosingFunction).inserted {
								functionsToJudge.append(enclosingFunction)
							}
						} else {
							omissions.append(read.omission(provider))
						}
					}
				}
			}
			return omissions
		}
	}

	/// What `receivedValueSupplies` finds: `OmissionFindings` for the value each receive is handed, which also records
	/// what a call that passes a parameter `nil` finds, and the loop members a `__safeDI_<label>_received` function passes.
	/// A type of its own rather than more of `OmissionFindings`: Apple Swift 6.4.2 (Xcode 27.2) crashed with "Found
	/// ownership error" in CopyPropagation compiling the seam tier walk, since removed, in a release build once
	/// `OmissionFindings` carried an optional of its generic `Omission` and these members, so the tier walk keeps the
	/// collector it compiled with before.
	private struct ReceivedValueSupplyFindings: Sendable {
		typealias Omission = ReceivedValueSupply

		/// A call, in the body of a builder function a lazy cycle closes on, that omits a value of one of the function's
		/// parameters: an omission at each declaration a call of the function passes that provides `unwrappedProperty`.
		struct ParameterRead: Sendable {
			let function: Int
			let label: String
			/// The property the call's leaf receives, unwrapped.
			let unwrappedProperty: Property
			/// The omission, given the declaration that provides the value.
			let omission: @Sendable (VisibleDeclaration) -> Omission
			/// What a call that passes the parameter `nil`, or a value of no form the read reads, finds: nothing for an
			/// omission, which needs a value to omit.
			let passedNothing: Omission?
		}

		/// A call of a builder function a lazy cycle closes on that passes its parameter of `label` the declarations of
		/// the label where the call is made, or none where it passes `nil`.
		struct Call: Sendable {
			let function: Int
			let label: String
			let declarations: [VisibleDeclaration]
			/// Whether the call passes `nil` whatever `declarations` provide: generation finds the parameter unavailable
			/// where it is called.
			let passesNil: Bool
		}

		/// The number the walk gives the next scope it visits, which tells apart the builder functions the walk enters.
		private(set) var nextVisitNumber: Int
		private(set) var omissions = [Omission]()
		private(set) var parameterReads = [ParameterRead]()
		private(set) var calls = [Call]()
		/// The concrete type of each scope the walk constructs, in the order it meets them.
		private(set) var constructedTypes: [TypeDescription]
		/// Whether the walk judged every receive it met. It judges none of a tree in which a receive nothing provides, or
		/// the absent declaration beneath one, meets a parameter of a builder function a lazy cycle closes on: the receive
		/// or a receive beneath it reads the parameter, or a call of the function is made beneath it.
		private(set) var isJudged = true

		/// The findings of a visit of a scope that constructs `constructedType`, whose first visit beneath it is numbered
		/// `nextVisitNumber`.
		init(nextVisitNumber: Int, constructedType: TypeDescription) {
			self.nextVisitNumber = nextVisitNumber
			constructedTypes = [constructedType]
		}

		/// Records the omission of a value of `unwrappedProperty` that `provider`, the declaration the omitting call's leaf
		/// would read, provides.
		/// - Parameter passedNothing: What a call of the function `provider` is a parameter of finds where it passes the
		///   parameter `nil`, or `nil` to find nothing there.
		mutating func append(
			reading unwrappedProperty: Property,
			from provider: VisibleDeclaration,
			passedNothing: Omission? = nil,
			omission: @escaping @Sendable (VisibleDeclaration) -> Omission,
		) {
			if let function = provider.cycleFunction {
				parameterReads.append(ParameterRead(function: function, label: provider.property.label, unwrappedProperty: unwrappedProperty, omission: omission, passedNothing: passedNothing))
			} else {
				omissions.append(omission(provider))
			}
		}

		/// Records a finding no declaration provides.
		mutating func append(_ omission: Omission) {
			omissions.append(omission)
		}

		/// Records that the walk met a receive it does not judge.
		mutating func leaveUnjudged() {
			isJudged = false
		}

		/// Records the call `child` makes of `function`, which it declares or closes a cycle on, with the declarations of
		/// each parameter's label among `declarationsByLabel`, where the call is made, and none for those it passes `nil`.
		/// `function` is `nil` for a function that takes no parameters.
		/// - Parameter loopMembers: The members of the loop of builders `child` is a member of, where the scope hands its
		///   wrappers a `__safeDI_<label>_received` function: that function passes a parameter that one of them provides the
		///   member's wrapper made again, whatever `child`'s `unavailableProperties` say (see `ReceivedBuilderLoops`).
		mutating func recordCalls(by child: OrderedChild, of function: Int?, among declarationsByLabel: [String: [VisibleDeclaration]], loopMembers: Set<Property> = []) {
			guard let function else { return }
			for parameter in child.generator.cycleParameters {
				let unwrappedProperty = parameter.property.asUnwrappedProperty
				let isPassedLoopMember = loopMembers.contains(unwrappedProperty) || loopMembers.contains(unwrappedProperty.asOptionalProperty)
				let declarations = declarationsByLabel[parameter.property.label, default: []]
				// A call made beneath a receive nothing provides would pass what its absent declaration stands for, which
				// no call generation makes knows of.
				isJudged = isJudged && !declarations.contains(where: \.isAbsent)
				calls.append(Call(
					function: function,
					label: parameter.property.label,
					declarations: declarations,
					passesNil: !isPassedLoopMember && child.unavailableProperties.contains(parameter.property),
				))
			}
		}

		/// Adds the findings of a visit this visit made, which numbered the visits beneath it from this visit's
		/// `nextVisitNumber`.
		mutating func append(contentsOf findings: Self) {
			nextVisitNumber = findings.nextVisitNumber
			omissions.append(contentsOf: findings.omissions)
			parameterReads.append(contentsOf: findings.parameterReads)
			calls.append(contentsOf: findings.calls)
			constructedTypes.append(contentsOf: findings.constructedTypes)
			isJudged = isJudged && findings.isJudged
		}

		/// The omissions, with each parameter read judged at every call of its function: an omission at each declaration a
		/// call passes that provides what the read receives, or, where a call passes a parameter of an enclosing function,
		/// at the calls of that function in turn.
		func judged() -> [Omission] {
			guard !parameterReads.isEmpty else { return omissions }
			var callsByFunction = [Int: [Call]]()
			for call in calls {
				callsByFunction[call.function, default: []].append(call)
			}
			var omissions = omissions
			for read in parameterReads {
				var judgedFunctions: Set = [read.function]
				var functionsToJudge = [read.function]
				while let function = functionsToJudge.popLast() {
					for call in callsByFunction[function, default: []] where call.label == read.label {
						let provider = call.declarations.first(where: { $0.provides(read.unwrappedProperty) })
						guard !call.passesNil, let provider else {
							// A call passes `nil` where no declaration provides the value, or where one does that is not built yet.
							if let passedNothing = read.passedNothing {
								omissions.append(provider == nil ? passedNothing : passedNothing.passingNil(because: .providerNotYetBuilt))
							}
							continue
						}
						if let enclosingFunction = provider.cycleFunction {
							// A call that passes a function's parameter passes what that function's calls pass.
							if judgedFunctions.insert(enclosingFunction).inserted {
								functionsToJudge.append(enclosingFunction)
							}
						} else {
							omissions.append(read.omission(provider))
						}
					}
				}
			}
			return omissions
		}
	}

	/// A `@Sendable` builder function: the property it builds, and the type that declares that property. For a
	/// seam's `@Sendable` deferred parameter, which a call of the seam's generated initializer hands what it passes,
	/// the property the call builds and the seam (`seamType`).
	private struct SendableBuilder {
		let property: Property
		let declaringType: TypeDescription
		var seamType: TypeDescription?
		/// For a `@Sendable` fill, the seam whose builder for `property` it fills.
		var fillSeamType: TypeDescription?
		/// For such a fill, whether it is `@Sendable` only for where it is passed on.
		var fillIsPassedOn = false

		/// This function as the fold over a plan's calls sees it. No body of a plan holds a fill.
		var asFoldedBuilder: PlanCaptureFold.Builder {
			PlanCaptureFold.Builder(property: property, declaringType: declaringType, seamType: seamType)
		}
	}

	/// What the `@Sendable` capture walk finds in a tree: its captures, and, in a body of a root's per-type plan, what the
	/// fold over the plan's calls reads (`PlanCaptureFold.BodySummary`).
	private struct CaptureWalk {
		/// The path of the scope whose walk this is, among `propertiesToGenerate` from the body's root down, in a body's
		/// walk; `[]` in every other walk.
		let path: [Int]
		var summary = PlanCaptureFold.BodySummary()

		var captures: [NonSendableWrapperCapture] {
			summary.captures.map(\.capture)
		}

		mutating func append(_ capture: NonSendableWrapperCapture) {
			summary.captures.append((capture, path))
		}

		mutating func append(contentsOf captures: [NonSendableWrapperCapture]) {
			for capture in captures {
				append(capture)
			}
		}

		mutating func append(contentsOf walk: CaptureWalk) {
			summary.captures.append(contentsOf: walk.summary.captures)
			summary.readsFromAbove.append(contentsOf: walk.summary.readsFromAbove)
			summary.calls.append(contentsOf: walk.summary.calls)
		}
	}

	/// The fields only a seam's tree, a fill, or a call of another module's public mock sets: every other scope, nearly
	/// all of a tree, holds them at their defaults. A tree has a generator per path, so they are kept behind one
	/// reference (`seamAndFillFieldsStorage`), `nil` where every field is at its default, rather than inline in every
	/// generator; each is read through the accessor of its name.
	struct SeamAndFillFields: Sendable {
		var publicMockCall: PublicMockCall?
		var mockBuilders: DependencyTreeGenerator.ShapedBuilders?
		/// `nil` outside a fill, whose generator reads an empty one.
		var fillCallerReads: FillCallerReads?
		var publicMockLevelFunctions: PublicMockLevelFunctions?
		var fillKey: String?
		var fillFields: [SeamSignature.Hole.Field] = []
		var fillCaseHoles: [SeamSignature.Hole] = []
		var holeCallArguments: [HoleCallArgument] = []
		var builderCallArguments: [BuilderCallArgument] = []
		var fillDispatchers: [FillDispatcher] = []
		var passedUpHoles: [SeamSignature.Hole] = []
		var referencedFillNamesByKey: [String: String] = [:]
		var publicMockLevelReentries: [String: PublicMockLevelFunctions.Reentry] = [:]
		var fillStructBoundLabels: Set<String> = []
		/// A fill's fields it binds from its hole's struct, in field order, which `ScopeGenerator.fillBoundFields` reads:
		/// found once when the fill is made, since every site of the fill reads them. One array per fill generator, held as
		/// long as the generator.
		var fillBoundFields: [SeamSignature.Hole.Field] = []
		var fillDeferredLabelsHiddenByReenteringCalls: [String: Set<String>] = [:]
		var fillDeferredLabelsReadInsideSendableFunction: [String: Set<String>] = [:]
		var fillSendableWrapperReads: [String: [String: Property]] = [:]
		var fillLabelsReadOnlyAsPlaceField: [String: Set<String>] = [:]
		var fillLabelsHandedAsMemo: Set<String> = []
		var fillPlainMemoRoutesOfSendableWrapperReads: [String: [FillDispatcher.PlainMemoRoute]] = [:]
		var fillMemoOriginsByLabel: [String: [SeamSignature.Hole.Field.SeamParameterOrigin]] = [:]
		var fillKeysReferencedFromSendableFunction: Set<String> = []
		var sendableFillKeys: Set<String> = []
		var inlinableFillKeys: Set<String> = []
		var namedFillKeys: Set<String> = []
		var valuesBindings: [SeamHoles.ValuesBinding] = []
		var memberCallsInsideFunction: [SeamHoles.ValuesBinding] = []
		var innerScopesCalledWithForwardedValue: [String] = []
		var namesBoundBySeam: Set<String> = []
		/// At a seam's root, the names its generated initializer binds for its builders (`SeamHoles.namesBoundForBuilders`),
		/// sorted, which every call in its tree reserves; empty at every other scope.
		var namesBoundForBuilders: [String] = []
		var boxedLoops: [Int: String] = [:]
		var loopLevelsTypesInTree: [String: String] = [:]
		var builtInlineSeamComment: String?
		var isUnavailableDependency = false
		var publicMockOverrideBuilders: [String: PublicMockOverrideBuilder]?
		var fillFieldSelection: FillFieldSelection?
		var siteCarrierUse: SeamCarrierValues.Use?
		var siteRouteMembers: [SeamSignature.Hole.RouteStep.Member?] = []
		var fillCarrierUse: SeamCarrierValues.Use?
		var fillJudgementTree: ScopeGenerator?
		var fillsStoodFor: [FillStoodFor] = []
		var buildsFillOfEveryPlace = false

		/// Whether any field differs from its default.
		var holdsAnything: Bool {
			publicMockCall != nil
				|| !fillsStoodFor.isEmpty
				|| buildsFillOfEveryPlace
				|| mockBuilders != nil
				|| fillCallerReads != nil
				|| publicMockLevelFunctions != nil
				|| fillKey != nil
				|| !fillFields.isEmpty
				|| !fillCaseHoles.isEmpty
				|| !holeCallArguments.isEmpty
				|| !builderCallArguments.isEmpty
				|| !fillDispatchers.isEmpty
				|| !passedUpHoles.isEmpty
				|| !referencedFillNamesByKey.isEmpty
				|| !publicMockLevelReentries.isEmpty
				|| !fillStructBoundLabels.isEmpty
				|| !fillDeferredLabelsHiddenByReenteringCalls.isEmpty
				|| !fillDeferredLabelsReadInsideSendableFunction.isEmpty
				|| !fillSendableWrapperReads.isEmpty
				|| !fillLabelsReadOnlyAsPlaceField.isEmpty
				|| !fillLabelsHandedAsMemo.isEmpty
				|| !fillPlainMemoRoutesOfSendableWrapperReads.isEmpty
				|| !fillMemoOriginsByLabel.isEmpty
				|| !fillKeysReferencedFromSendableFunction.isEmpty
				|| !sendableFillKeys.isEmpty
				|| !inlinableFillKeys.isEmpty
				|| !namedFillKeys.isEmpty
				|| !valuesBindings.isEmpty
				|| !memberCallsInsideFunction.isEmpty
				|| !innerScopesCalledWithForwardedValue.isEmpty
				|| !namesBoundBySeam.isEmpty
				|| !namesBoundForBuilders.isEmpty
				|| !boxedLoops.isEmpty
				|| !loopLevelsTypesInTree.isEmpty
				|| builtInlineSeamComment != nil
				|| isUnavailableDependency
				|| publicMockOverrideBuilders != nil
				|| fillFieldSelection != nil
				|| siteCarrierUse != nil
				|| !siteRouteMembers.isEmpty
				|| fillCarrierUse != nil
				|| fillJudgementTree != nil
		}
	}

	/// A dependency received only if available, which is passed `nil` when an enclosing scope generates
	/// the property that fulfills it after this scope.
	private struct OnlyIfAvailableDependency {
		/// The unwrapped form of the property that fulfills the dependency.
		let unwrappedFulfillingProperty: Property
		/// The properties that are unavailable when the fulfilling property is: the fulfilling property
		/// and, for an aliased dependency of a type, the alias, matching how `Scope.createScopeGenerator`
		/// marks a dependency no ancestor provides.
		let unavailableProperties: [Property]
	}

	/// Every argument of `generatePropertyCode` but `codeGeneration`, which is `.dependencyTree` wherever the key is made,
	/// is in this key: a construction memo can share one generator between several
	/// places, each emitting it with its own arguments, and the memo oracle compares construction only, so an emission
	/// argument left out of the key would hand one place the code another place's arguments made.
	private struct UnavailablePropertiesCacheKey: Hashable {
		let unavailableProperties: Set<Property>
		let propertiesGeneratedLater: Set<Property>
		let builderFunctionNames: BuilderFunctionNames
		let fillPlaceBindings: FillPlaceBindings
	}

	/// Whether `property` is an instantiator of any kind.
	nonisolated static func isBuilder(_ property: Property) -> Bool {
		switch property.propertyType {
		case .instantiator, .erasedInstantiator, .sendableInstantiator, .sendableErasedInstantiator:
			true
		case .constant, .lazilyInstantiated, .sendableLazilyInstantiated:
			false
		}
	}

	/// How generated code spells the attributes of a local function it declares: `@inline(never)` in a seam’s tree
	/// (`LocalFunctionInlining`), then `@Sendable nonisolated` where the function is `@Sendable`. A `Sendable` wrapper calls
	/// its function synchronously from any isolation, so the function must be nonisolated, which is what Swift infers for a
	/// `@Sendable` local function in a module whose declarations default to no isolation. A module whose declarations default to the main actor
	/// (`-default-isolation MainActor`) infers the function to be on the main actor instead, and rejects it as `@Sendable`,
	/// so the spelling says `nonisolated` (`SafeDIToolDefaultMainActorIsolationTests`).
	static func localFunctionPrefix(isSendable: Bool) -> String {
		LocalFunctionInlining.attribute + (isSendable ? "@Sendable nonisolated " : "")
	}

	/// The labels two of `properties` share with other types or forms, read from a list of a scope's children's
	/// properties, so that a mock root's world answers it with no generator. Only a mock root's children have any: it
	/// promotes every form its tree receives of a label (`user: User` and `user: Draft`), and names each apart
	/// (`user_User`, `user_Draft`), so no declaration of the label is in scope there.
	nonisolated static func labelsShared(among properties: [Property]) -> Set<String> {
		var propertyByLabel = [String: Property]()
		var sharedLabels = Set<String>()
		for property in properties {
			if let other = propertyByLabel.updateValue(property, forKey: property.label), other != property {
				sharedLabels.insert(property.label)
			}
		}
		return sharedLabels
	}

	/// The strongly connected component of each node of the graph `arrows` describes, each node's arrows by index, named by
	/// the order Tarjan's algorithm finishes them, visiting nodes and arrows in index order. The search keeps its own stack,
	/// since a scope can have as many children receiving one another in turn as the module has types.
	nonisolated static func stronglyConnectedComponents(of arrows: [Set<Int>]) -> [Int] {
		var indexByNode = [Int?](repeating: nil, count: arrows.count)
		var lowLinkByNode = [Int](repeating: 0, count: arrows.count)
		var isOnStack = [Bool](repeating: false, count: arrows.count)
		var componentByNode = [Int](repeating: 0, count: arrows.count)
		var stack = [Int]()
		var nextIndex = 0
		var componentCount = 0
		let sortedArrows = arrows.map { $0.sorted() }
		for startNode in arrows.indices where indexByNode[startNode] == nil {
			var path = [(node: startNode, nextArrowPosition: 0)]
			indexByNode[startNode] = nextIndex
			lowLinkByNode[startNode] = nextIndex
			nextIndex += 1
			stack.append(startNode)
			isOnStack[startNode] = true
			while let (node, arrowPosition) = path.last {
				if arrowPosition < sortedArrows[node].count {
					path[path.count - 1].nextArrowPosition += 1
					let target = sortedArrows[node][arrowPosition]
					if let targetIndex = indexByNode[target] {
						if isOnStack[target] {
							lowLinkByNode[node] = min(lowLinkByNode[node], targetIndex)
						}
					} else {
						indexByNode[target] = nextIndex
						lowLinkByNode[target] = nextIndex
						nextIndex += 1
						stack.append(target)
						isOnStack[target] = true
						path.append((node: target, nextArrowPosition: 0))
					}
				} else {
					path.removeLast()
					if let parent = path.last?.node {
						lowLinkByNode[parent] = min(lowLinkByNode[parent], lowLinkByNode[node])
					}
					if lowLinkByNode[node] == indexByNode[node] {
						var poppedNode: Int?
						repeat {
							poppedNode = stack.popLast()
							if let poppedNode {
								isOnStack[poppedNode] = false
								componentByNode[poppedNode] = componentCount
							}
						} while poppedNode != nil && poppedNode != node
						componentCount += 1
					}
				}
			}
		}
		return componentByNode
	}

	/// Whether a declaration of `declaredProperty` provides a form an `onlyIfAvailable` alias of `fulfillingProperty`
	/// reads (see `Property.formsReadByOnlyIfAvailableReceive`), so the alias is bound from it.
	nonisolated static func provides(_ declaredProperty: Property, aFormReadBy fulfillingProperty: Property) -> Bool {
		let providedForms = CycleParameter.forms(providedBy: declaredProperty)
		return fulfillingProperty.formsReadByOnlyIfAvailableReceive.contains(where: providedForms.contains)
	}

	/// A child in `orderedPropertiesToGenerate`, with what it is generated with.
	struct OrderedChild {
		let generator: ScopeGenerator
		/// The child's index in `propertiesToGenerate`, which tells it apart from its siblings: two children of one scope can
		/// hold one generator (a construction memo can hand a place a generator a sibling holds).
		let index: Int
		/// The child's `unavailableProperties`, given the properties this scope generates before it.
		let unavailableProperties: Set<Property>
		/// The `propertiesGeneratedLater` to generate the child with (see `generateCode`).
		let propertiesGeneratedLater: Set<Property>
	}

	/// Whether an alias – `onlyIfAvailable` or not, bound from `fulfillingProperty` – is bound to `nil`: an
	/// `onlyIfAvailable` alias is when its fulfilling property is among `unavailableProperties`. Asked of an alias's
	/// scope data alone, which each caller has matched.
	static func aliasIsBoundToNil(onlyIfAvailable: Bool, fulfillingProperty: Property, unavailableProperties: Set<Property>) -> Bool {
		onlyIfAvailable && unavailableProperties.contains(fulfillingProperty)
	}

	/// What a body asks of one child's code: the child's generator, which is an actor of its own, and the context the body
	/// decided for it before awaiting any child's code. A child's context never depends on another child's code.
	private struct ChildCodeRequest: Sendable {
		/// The child's position among the body's ordered children.
		let index: Int
		let generator: ScopeGenerator
		let unavailableProperties: Set<Property>
		let propertiesGeneratedLater: Set<Property>
		let builderFunctionNames: BuilderFunctionNames
	}

	/// The code of one of a body's children, under the child's position among the body's ordered children. Each child's
	/// task returns its code with its own position, so the body writes each code at the child it is for, whatever order
	/// the tasks finish in. A struct, never a tuple (`taskGroupTupleElement` in `.claude/rules/source-rules.md`).
	private struct ChildCode: Sendable {
		/// The child's position among the body's ordered children (`ChildCodeRequest.index`).
		let index: Int
		let code: GeneratedCode
	}

	/// What a body decides of its children before it awaits their code, and what it has written of them since: the
	/// statements of the children it does not inline, and the bodies of the fills it does.
	private struct BodyChildren {
		/// The children in the order the body generates them.
		let orderedChildren: [OrderedChild]
		/// The builder function names of each child, in that order, where they are not the children's own; `nil` where
		/// every child keeps its own.
		let childBuilderFunctionNames: [BuilderFunctionNames?]?
		/// Per loop of builders: the rebinding of each member the body declares, wrapping the function this body names.
		let loopMemberDeclarationsByLoop: [Int: [Property: LoopRebinding]]
		/// The `_received` function of each member, by its index among `orderedChildren`, that takes cycle parameters.
		let receivedFunctionNameByIndex: [Int: String]
		/// Per loop: the places binding its members' payloads (a boxed loop's run structs, then its box), which the body writes
		/// before the member at the index that follows, and the name of a boxed loop's box.
		let valuesBindingPlacesByLoop: [Int: [GeneratedCode]]
		let valuesBindingMemberIndexByLoop: [Int: Int]
		let loopLevelsNameByLoop: [Int: String]
		/// The fills an override closure of the call is handed a function over.
		let overrideFillKeys: Set<String>
		/// The fills a level function's member hands each field of its payload they read, rather than the payload.
		let fillsTakingPayloadFields: Set<String>
		/// What each fill nested by type takes beside its case's payload.
		let fillParametersByKey: [String: [SeamSignature.Hole.Field]]
		/// What each fill and each dispatcher takes.
		let parametersByKey: [String: [SeamSignature.Hole.Field]]
		/// What the root dispatcher passes of each value it reads from this scope, by the parameter a target takes for it,
		/// and of each memo.
		let callerArgumentByParameter: [Property: ArgumentSource]
		let callerMemoArgumentByMemo: [Property: ArgumentSource]
		/// The dispatchers of a seam's caller; empty for a public mock's caller, which declares level functions instead.
		let callDispatchers: [FillDispatcher]
		/// Which fills a dispatcher may hold in its case.
		let fillInlining: FillInlining
		/// The children's statements so far, in order, but for the fills a dispatcher holds.
		var generatedProperties = [GeneratedCode]()
		/// The bodies of the fills a dispatcher holds, by fill.
		var inlinedFills = [String: FillDispatcher.InlinedFill]()
		/// The keys of `inlinedFills` whose tree reads a value neither its case's payload nor its parameters hand it: a
		/// declaration around the call, which the dispatcher holding the fill captures.
		var inlinedFillKeysReadingCallersDeclarations = Set<String>()
		/// The keys of the fills that are root functions (`fillRootFunction(of:code:in:leadingMemberWhitespace:)`).
		var rootFunctionFillKeys = Set<String>()
		/// What the call's fills and dispatchers write that its record names.
		var seamCallBody = SeamCallBody()
	}

	/// The keys of `dispatchers`, a seam call's, whose text captures nothing of the code around the call, so the root may
	/// declare them once for every call: each that hands no target the caller's declaration (`FillCallerReads`; those are
	/// `capturingKeys`), and whose every case is handed to a fill `inlinedFills` holds, a fill that is a root function
	/// itself (`rootFunctionFillKeys`), such a dispatcher of the call, or a function of an enclosing call, which it calls by
	/// name (and which the root declares beside it or keeps it in place), with no struct of an enclosing call's level to
	/// hand on. `ownFillKeys` are the keys of the call's fills.
	///
	/// `inlinedFills` counts only where `inlinedFillKeysReadingCallersDeclarations` does not hold the key, and `ownFillKeys`
	/// is asked only where some dispatcher may still capture nothing.
	nonisolated private static func rootFunctionDispatcherKeys(of dispatchers: [FillDispatcher], inlinedFills: [String: FillDispatcher.InlinedFill], inlinedFillKeysReadingCallersDeclarations: Set<String>, rootFunctionFillKeys: Set<String>, ownFillKeys: () -> Set<String>, capturingCallerDeclarations capturingKeys: Set<String>) -> Set<String> {
		var keys = Set(dispatchers.filter { !$0.takesPassUp && $0.carriedInnerScopes.isEmpty && !capturingKeys.contains($0.key) }.map(\.key))
		guard !keys.isEmpty else { return keys }
		let ownKeys = ownFillKeys().union(dispatchers.map(\.key))
		var changed = true
		while changed {
			changed = false
			for dispatcher in dispatchers where keys.contains(dispatcher.key) {
				let capturesNothing = dispatcher.cases.allSatisfy { dispatcherCase in
					guard let target = dispatcherCase.target else { return false }
					let isInlinedFillReadingNoCallersDeclaration = inlinedFills[target.key] != nil && !inlinedFillKeysReadingCallersDeclarations.contains(target.key)
					return target.reusedCarriedInnerScopes.isEmpty && (isInlinedFillReadingNoCallersDeclaration || rootFunctionFillKeys.contains(target.key) || keys.contains(target.key) || !ownKeys.contains(target.key))
				}
				if !capturesNothing {
					keys.remove(dispatcher.key)
					changed = true
				}
			}
		}
		return keys
	}

	/// `code` with each line indented once more.
	private static func indented(_ code: String) -> String {
		GeneratedCodeText.indentingLines(of: code, by: standardIndent)
	}

	/// The arguments a builder function of a type whose `@Forwarded` properties are `forwardedProperties`, in their order,
	/// is passed from `forwardedValue`: the value itself for one property, and its elements by label for several.
	private static func forwardedArguments(of forwardedProperties: [Property], spreading forwardedValue: String) -> [String] {
		let isOnly = forwardedProperties.count == 1
		return forwardedProperties.map {
			CallArgument(label: $0.label, source: .forwardedSpread(label: $0.label, isOnly: isOnly, spreadName: forwardedValue)).spelled
		}
	}

	/// The declaration of the instantiator `property`, which hands its wrapper the function named `functionName`, called
	/// with `forwardedArguments`, of a type declared through an extension where `isExtension` is set, erased where
	/// `isErased` is set, and read through `inlinePlaceBuilder` where it is set
	/// (`instantiatorDeclaration(handing:forwardedArguments:inlinePlaceBuilder:)`). Where `rename` is set, the declaration is
	/// of that rename of `property`, a member of a loop of builders, with its type annotated: the rename's rebinding, bound to
	/// the wrapper made again of the member's function (`LoopRebinding`).
	static func instantiatorDeclaration(of property: Property, isExtension: Bool, isErased: Bool, handing functionName: String, forwardedArguments: String, onOneLine: Bool = false, declaringRename rename: Property? = nil, inlinePlaceBuilder: FillPlaceBindings.HoleBuilder? = nil, triedFirst: String? = nil) -> String {
		// A type constructed by annotation spells its generic arguments only in the declaration.
		let unwrappedTypeDescription = property
			.typeDescription
			.unwrapped
			.spelledForConstruction
		let expression = instantiatorExpression(of: property, spelledForConstruction: unwrappedTypeDescription, isErased: isErased, handing: functionName, forwardedArguments: forwardedArguments, onOneLine: onOneLine)
		guard let rename else {
			let propertyDeclaration = BindingDeclaration(
				property: property,
				rule: .instantiator(isExtension: isExtension, constructionSpellsPropertyType: property.typeDescription.asSource == unwrappedTypeDescription),
			)
			guard let inlinePlaceBuilder else { return "\(propertyDeclaration.spelled) = \(triedFirst.map { "if let \($0) { \($0) } else { \(expression) }" } ?? expression)" }
			return "\(propertyDeclaration.spelled) = \(inlinePlaceBuilder.inlinePlaceValue(construction: expression, overrideExpression: nil, wrappingBuilderIn: unwrappedTypeDescription))"
		}
		return "let \(rename.asSource) = \(expression)"
	}

	/// The wrapper `instantiatorDeclaration(of:isExtension:isErased:handing:forwardedArguments:onOneLine:declaringRename:inlinePlaceBuilder:)`
	/// declares: around the function itself where it is handed nothing and erases nothing, and otherwise around a closure
	/// that calls it, on one line where `onOneLine` holds.
	///
	/// `unwrappedTypeDescription` is the property's unwrapped type as a construction spells it (`spelledForConstruction`),
	/// which the caller spells already.
	private static func instantiatorExpression(of property: Property, spelledForConstruction unwrappedTypeDescription: String, isErased erasedToConcreteExistential: Bool, handing functionName: String, forwardedArguments: String, onOneLine: Bool) -> String {
		guard !forwardedArguments.isEmpty || erasedToConcreteExistential else { return "\(unwrappedTypeDescription)(\(functionName))" }
		let call: Expression = .call(function: functionName, arguments: forwardedArguments)
		let closureBody = erasedToConcreteExistential ? Expression.erasure(call, as: property.typeDescription.unwrapped.asInstantiatedType).spelled : call.spelled
		return wrapperClosure(of: unwrappedTypeDescription, calling: closureBody, onOneLine: onOneLine)
	}

	/// `wrapperType` built around a closure whose one statement is `body`: on one line where `onOneLine` holds, else with
	/// `body` on a line of its own.
	static func wrapperClosure(of wrapperType: String, calling body: String, onOneLine: Bool) -> String {
		if onOneLine {
			"\(wrapperType) { \(body) }"
		} else {
			"""
			\(wrapperType) {
			\(standardIndent)\(body)
			}
			"""
		}
	}

	private static func functionName(toBuild property: Property) -> String {
		functionName(toBuildPropertyNamed: property.label)
	}

	/// The name of the builder function for a property bound as `name`, which in a mock is the
	/// property's sibling-disambiguated label.
	static func functionName(toBuildPropertyNamed name: String) -> String {
		"\(ReservedName.builderFunctionNamePrefix)\(name)".spelledAsJoinedIdentifier
	}

	/// The names generated code refers to builder functions by, where they differ from `functionName(toBuild:)`.
	private struct BuilderFunctionNames: Hashable {
		/// The name of the scope's own builder function, or `nil` when it has the name it would have
		/// without renaming: `functionName(toBuild:)`, or in a mock its sibling-disambiguated name.
		var functionName: String?
		/// The names of the builder functions of enclosing scopes that a cycle-closing scope in the
		/// scope's subtree refers to, keyed by the declaration each builds, for those not named `functionName(toBuild:)`.
		var enclosingFunctionNames = [BuiltDeclaration: String]()
		/// For a fill, whether its function is `@Sendable` (see `buildsInSendableFunction(ofFill:)`).
		var fillIsSendable = false
		/// For a fill an override closure of its call is handed a function over (`publicMockOverrideBuilders`), whether its
		/// function takes each field of its case's payload it reads by itself, never the payload, which no other module can make.
		var fillTakesPayloadFields = false
		/// For a fill of a seam call that keeps its function and reads nothing of the code around the call but what it is handed
		/// (`ScopeGenerator.sharesFillBody(handedParameterFields:)`), whether its function calls a function of what it binds,
		/// named after that function's text, which the root declares once for every fill that writes the same text.
		var fillSharesBody = false
		/// For a member of a loop of builders, the declarations with which the members of its loop are wrapped again, by
		/// their property: its builder function rebinds those its tree receives, and its `__safeDI_<label>_received`
		/// function those it passes as parameters a lazy cycle needs (see `ReceivedBuilderLoops`).
		var loopMemberDeclarations = [Property: LoopRebinding]()
		/// For a member of a loop of builders whose function takes parameters a lazy cycle needs, the name of the function
		/// of no such parameters its wrappers hand, which passes them; `nil` for every other scope.
		var receivedFunctionName: String?
		/// Whether the scope is a member of a loop of builders, whose payloads its parent binds with every other member's
		/// before the loop's first member, each a place of its own (`BodyChildren.valuesBindingPlacesByLoop`): a member's
		/// function can call any other member's, which reads that member's payload. Every other scope binds its own
		/// payloads before its builder function.
		var loopBindsPayloads = false
		/// For a member of a loop its parent boxes (`boxedLoops`), the name of the box, from which its builder function
		/// first unboxes its own payloads and levels under their names; `nil` for every other scope.
		var loopLevelsName: String?
	}

	/// A child scope that one generated body holds, as builder function naming sees it.
	private struct BuilderFunctionCandidate {
		/// The property the child scope builds.
		let property: Property
		/// The declaration the child scope builds (see `ScopeGenerator.declaration`).
		let declaration: BuiltDeclaration
		/// The name of the child's builder function, unless it must be renamed, or `nil` when it is
		/// `functionName(toBuild:)`.
		let name: String?
		/// Whether the child may declare a builder function in the body: it is a property's scope
		/// that is not a cycle-closing scope. Renaming a child that declares none, such as a
		/// constant with nothing to build first, changes nothing it generates.
		let declaresFunction: Bool
		/// The child's `cycleClosedOnDeclarations`.
		let cycleClosedOnDeclarations: Set<BuiltDeclaration>
		/// The child's `isReferencedByCycleClosingScope`.
		let isReferencedByCycleClosingScope: Bool
		/// The names of the fills of enclosing calls that calls in the child's subtree refer to.
		let referencedFillNames: Set<String>
	}

	/// The builder function names to generate each of `children`, the child scopes one generated
	/// body holds, with.
	///
	/// A cycle-closing scope declares no builder function: it refers by name to the builder function
	/// of the enclosing scope with its property. Swift resolves that name to the innermost function of
	/// that name in scope, and a local function is in scope throughout the body that declares it, so a
	/// builder function declared in any body between the two must not share the name. A child that
	/// declares a function whose name a cycle-closing scope in this body refers to (from
	/// `enclosingFunctionNames`, or else `functionName(toBuild:)`) is therefore renamed
	/// `<name>_<type identifier>`, with the type it builds as sibling disambiguation names it (see
	/// `identifierSafeNames`), and underscores appended until neither another child nor a referenced
	/// function has that name. Every other child keeps its name, so a body with no such clash is
	/// generated as it was before. The names depend only on this body and the functions enclosing it.
	/// Callers skip a body that holds no scope of a cycle (see `childrenTakePartInCycle`), whose children
	/// all keep their names. A fill is named apart from the fills and builder parameters enclosing it when
	/// it is constructed (see `ScopeGeneratorUnderConstruction`), so a property's builder function is the
	/// only thing this renames.
	///
	/// - Parameter enclosingFunctionNames: The `BuilderFunctionNames.enclosingFunctionNames` of the
	///   scope whose body holds `children`.
	private static func builderFunctionNames(
		for children: [BuilderFunctionCandidate],
		enclosingFunctionNames: [BuiltDeclaration: String],
	) -> [BuilderFunctionNames] {
		let referencedFunctionNames = functionNamesReferenced(beneath: children, enclosingFunctionNames: enclosingFunctionNames)
		let childNames = children.map { $0.name ?? functionName(toBuild: $0.property) }
		let renamedIndices = children.indices.filter {
			children[$0].declaresFunction && referencedFunctionNames.contains(childNames[$0])
		}
		let renamedNames = identifierSafeNames(
			for: renamedIndices.map { index in
				let typeDescription = children[index].property.typeDescription
				return (
					label: childNames[index],
					suffixTypes: [typeDescription.asInstantiatedType.simplified, typeDescription.asInstantiatedType, typeDescription],
				)
			},
			reservedNames: referencedFunctionNames.union(childNames),
		)
		// safedi-source-rule: allow uniqueKeysWithValues — the keys are distinct indices of `children`.
		let renamedNameByIndex = Dictionary(uniqueKeysWithValues: zip(renamedIndices, renamedNames))
		return children.indices.map { index in
			let child = children[index]
			let renamedName = renamedNameByIndex[index]
			// A cycle-closing scope beneath the child refers to the functions enclosing it, and
			// to the child's own function when it is the one the cycle closes on.
			var childEnclosingFunctionNames = child.cycleClosedOnDeclarations.isEmpty ? [:] : enclosingFunctionNames
			let childFunctionName = renamedName ?? childNames[index]
			if child.isReferencedByCycleClosingScope, childFunctionName != functionName(toBuild: child.property) {
				childEnclosingFunctionNames[child.declaration] = childFunctionName
			}
			return BuilderFunctionNames(
				functionName: renamedName,
				enclosingFunctionNames: childEnclosingFunctionNames,
			)
		}
	}

	/// The names of the functions enclosing the body that holds `children` that a scope in a child's subtree refers to by
	/// name, so that no function the body declares may share them: the function each cycle-closing scope closes on, and
	/// each fill of an enclosing seam call that a call inside it passes on.
	/// - Parameter enclosingFunctionNames: The `BuilderFunctionNames.enclosingFunctionNames` of the scope whose body
	///   holds `children`.
	private static func functionNamesReferenced(
		beneath children: [BuilderFunctionCandidate],
		enclosingFunctionNames: [BuiltDeclaration: String],
	) -> Set<String> {
		var referencedDeclarations = Set<BuiltDeclaration>()
		for child in children where !child.cycleClosedOnDeclarations.isEmpty {
			referencedDeclarations.formUnion(child.cycleClosedOnDeclarations)
		}
		// A call inside a fill of its seam's call refers to the fill by name, as a cycle-closing scope refers to the
		// function it closes on, so no builder function between the two may share that name either.
		return Set(referencedDeclarations.map {
			enclosingFunctionNames[$0, default: functionName(toBuild: $0.property)]
		}).union(children.flatMap(\.referencedFillNames))
	}

	static let standardIndent = "    "

	/// The empty enum a seam's or a public mock's module generates beside the code it generates for `typeName`, named for
	/// the signature that code was generated from, which every call of that code names on the line before it
	/// (`SeamCall.guardLine(for:)`, `PublicMockCall.guardLine(for:)`), so that a call generated from another signature
	/// fails to compile there.
	static func guardEnumDeclaration(extending typeName: String, named guardTypeName: String) -> String {
		"""
		extension \(typeName) {
		\(standardIndent)public enum \(guardTypeName) {}
		}
		"""
	}

	// The `@inline(never)` functions below build a place's record, a struct of many fields, in a frame of their own:
	// inlined into `generatePropertyCode`, whose async frame every task planning a scope holds, the record's temporaries
	// grew that frame by about 5.6 KB, and the peak memory of a module of 1,200 seams by about 15 MB.

	/// The place of a scope that closes a cycle, written as `closingCode`.
	/// The place of a fill, `code`, which is hosted as its text until fills are planned (`.claude/rules/emission-decisions.md`).
	/// Never inlined, as the functions below are not, so that the place's plan takes no slot in `generatePropertyCode`'s frame.
	@inline(never)
	private static func fillPlace(_ code: GeneratedCode) -> GeneratedCode {
		.place(PlacePlan(code: code))
	}

	/// The initializer generated for `instantiable`, a root of the dependency tree, or `nil` for a root without
	/// dependencies, for which nothing is generated (`RootInitializer.init(of:argumentList:)`).
	@inline(never)
	static func rootInitializer(of instantiable: Instantiable) throws -> RootInitializer? {
		try RootInitializer(of: instantiable, argumentList: instantiable.generateArgumentList())
	}

	/// The extension `rootInitializer` declares, writing `childCode`, the code of the root's children.
	@inline(never)
	private static func rootCode(of rootInitializer: RootInitializer, writing childCode: consuming [GeneratedCode]) -> GeneratedCode {
		// The type key lays the body out again from the path key's plan, or keeps the path key's body where it cannot.
		// A root the type key leaves on the path layout still declares its root functions once, at its top.
		let hoisting = RootFunctionHoisting.hoisting(childCode, indentation: TypeKeyBody.rootStatementIndentation)
		guard let statements = TypeKeyBody.statements(ofRootBody: childCode, hoisting: hoisting) else {
			return rootInitializer.spelled(writing: BuilderFunctionGraph(body: hoisting.hoistedStatements.map(Statement.verbatim)))
		}
		return rootInitializer.spelled(writing: BuilderFunctionGraph(body: statements.map(Statement.verbatim)))
	}

	/// The wrapper a lazily instantiated `property` is declared as, which calls the builder function named `functionName`
	/// with `cycleArguments` the first time its instance is requested. The wrapper is always spelled with its generic
	/// argument, so the declaration needs no type annotation: an optional property receives the wrapper through optional
	/// promotion.
	/// `lazilyInstantiatedInstantiation(of:callingFunctionNamed:cycleArguments:erasedToConcreteExistential:)`, or, where the
	/// scope is a place of a public mock built inline inside a fill, the wrapper of the builder `mock()` takes for its hole
	/// type and family where it is passed or required (`ScopeGenerator.holeBuildersByInlinePlaceInFills`).
	@inline(never)
	private static func lazilyInstantiatedValue(
		of property: Property,
		callingFunctionNamed functionName: String,
		cycleArguments: String,
		erasedToConcreteExistential: Bool,
		inlinePlaceBuilder: FillPlaceBindings.HoleBuilder?,
	) -> String {
		let instantiation = lazilyInstantiatedInstantiation(of: property, callingFunctionNamed: functionName, cycleArguments: cycleArguments, erasedToConcreteExistential: erasedToConcreteExistential)
		guard let inlinePlaceBuilder else { return instantiation }
		return inlinePlaceBuilder.inlinePlaceValue(construction: instantiation, overrideExpression: nil, wrappingBuilderIn: property.typeDescription.unwrapped.asSource)
	}

	static func lazilyInstantiatedInstantiation(
		of property: Property,
		callingFunctionNamed functionName: String,
		cycleArguments: String,
		erasedToConcreteExistential: Bool,
		onOneLine: Bool = false,
	) -> String {
		let unwrappedTypeDescription = property
			.typeDescription
			.unwrapped
			.asSource
		guard !cycleArguments.isEmpty || erasedToConcreteExistential else { return "\(unwrappedTypeDescription)(\(functionName))" }
		let call: Expression = .call(function: functionName, arguments: cycleArguments)
		let closureBody = erasedToConcreteExistential ? Expression.erasure(call, as: property.typeDescription.asInstantiatedType).spelled : call.spelled
		return wrapperClosure(of: unwrappedTypeDescription, calling: closureBody, onOneLine: onOneLine)
	}

	private static func structDeclaration(named name: String, fields: [SeamSignature.Hole.Field], indent: String, typesDeclaredEscaping: Set<TypeDescription>, isNonisolated: Bool = false) -> String {
		let declarationPrefix = isNonisolated ? "\(indent)nonisolated public struct" : "\(indent)public struct"
		guard !fields.isEmpty else { return "\(declarationPrefix) \(name) {}" }
		let memberIndent = "\(indent)\(standardIndent)"
		let fieldDeclarations = fields.map { field in
			if field.isDeferredParameter {
				"\(memberIndent)\(field.access.spelledOnGeneratedDeclaration) var \(field.property.label.spelledAsMemberDeclarationName): \(field.property.typeDescription.asSource) { \(field.memoName).\(Dependency.lazilyInstantiatedInstancePropertyName) }"
			} else {
				"\(memberIndent)\(field.access.spelledOnGeneratedDeclaration) let \(field.property.label.spelledAsMemberDeclarationName): \(field.property.typeDescription.asSource)"
			}
		}
		let memoFields = fields.filter(\.isDeferredParameter)
		guard !memoFields.isEmpty else {
			return (["\(declarationPrefix) \(name) {"] + fieldDeclarations + ["\(indent)}"]).joined(separator: "\n")
		}
		let memoDeclarations = memoFields.compactMap { field in
			// The memo is as visible as its field, so a fill in another module binds it and reads its instance where its tree
			// reads the value.
			field.memoType.map { "\(memberIndent)\(field.access.spelledOnGeneratedDeclaration) let \(field.memoName): \($0.asSource)" }
		}
		let initializerParameters = fields.map { field in
			"\(field.property.label.spelledAsArgumentLabel): \((field.memoType ?? field.property.typeDescription.asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping)).asSource)"
		}
		let initializerAssignments = fields.map { field in
			if field.isDeferredParameter {
				"\(memberIndent)\(standardIndent)\(field.memoName) = \(field.property.label)"
			} else {
				"\(memberIndent)\(standardIndent)self.\(field.property.label.spelledAsMemberReference) = \(field.property.label)"
			}
		}
		// Appended part by part, for Swift 6.2: it cannot type-check one `+` chain of these arrays in reasonable time.
		var lines = ["\(declarationPrefix) \(name) {"]
		lines += fieldDeclarations
		lines += memoDeclarations
		lines.append("")
		lines.append("\(memberIndent)init(\(initializerParameters.joined(separator: ", "))) {")
		lines += initializerAssignments
		lines.append("\(memberIndent)}")
		lines.append("\(indent)}")
		return lines.joined(separator: "\n")
	}

	/// The declarations of the scope types a seam's or a public mock's own `builders` are handed, in builder order: each own
	/// root enum, with the enums nested in it, the plain root of a hole type declared before its `@Sendable` root even where
	/// it takes no builder of its own. Each `public` declaration that names a type SafeDI reads no declaration of is marked
	/// for the file's comment (`unreadTypeComment`), by its `public` fields and, where `namesForwardedTypes`, the forwarded
	/// values its cases carry.
	static func ownScopeTypeDeclarations(
		builders: [SeamSignature.Builder],
		scopeEnums: [SeamSignature.ScopeEnum],
		holes: [SeamSignature.Hole],
		typesDeclaredEscaping: Set<TypeDescription>,
		unreadTypeComment: UnreadTypeComment?,
		namesForwardedTypes: Bool,
		declaresLevelsWithoutScope: Bool,
	) -> [String] {
		guard let ownType = builders.first?.enumKey.seamType else { return [] }
		let holesBySite = Dictionary(holes.map { ($0.site, $0) }, uniquingKeysWith: { first, _ in first })
		let calledRootsTakingValue = declaresLevelsWithoutScope ? LevelsWithoutScope.calledRootsTakingValue(amongEnumsOf: scopeEnums, filledBy: scopeEnums.filter { $0.key.seamType == ownType }) : []
		// Each level's form is computed once per hole type: the builder structs ask for the form of a level once for every case
		// that holds it.
		var levelFormsByHoleType = [SeamSignature.HoleType: LevelBuilderForms]()
		let ownEnums = scopeEnums.filter { $0.key.seamType == ownType }
		let carrierValues = SeamCarrierValues(scopeEnums: ownEnums, ofSeam: nil)
		let valuesStructs = carrierValues.declarations(fieldsByLevel: SeamCarrierValues.fieldsByLevel(of: ownEnums), typesDeclaredEscaping: typesDeclaredEscaping, indent: standardIndent)
		return valuesStructs + scopeEnums.filter { $0.rootTypeName == nil && $0.key.seamType == ownType }.map { scopeEnum in
			let key = scopeEnum.key
			// A root enum declares the enums of its family's types other than the seam's own, nested inside it; a case spells the
			// enum it holds as its kind gives it, a root or a nested enum of either family.
			let nestedEnums = scopeEnums.filter { $0.key.describedType != nil && $0.key.seamType == key.seamType && $0.key.holeType == key.holeType && $0.key.isSendable == key.isSendable }
			var namedTypes = [TypeDescription]()
			for enumCase in ([scopeEnum] + nestedEnums).flatMap(\.cases) {
				namedTypes += enumCase.values?.fields.filter { $0.access == .public }.map(\.property.typeDescription) ?? []
				switch enumCase.kind {
				case let .place(sites):
					if namesForwardedTypes, let forwardedType = sites.first.flatMap({ holesBySite[$0] })?.forwardedType {
						namedTypes.append(forwardedType)
					}
				case .nested, .inner, .fill:
					break
				}
			}
			var levelForms = levelFormsByHoleType[key.holeType] ?? LevelBuilderForms(enumsOfHoleType: scopeEnums.filter { $0.key.holeType == key.holeType })
			let declaration = scopeEnumDeclaration(of: scopeEnum, nestedEnums: nestedEnums, typesDeclaredEscaping: typesDeclaredEscaping, levelForms: &levelForms, declaresLevelsWithoutScope: declaresLevelsWithoutScope, calledRootsTakingValue: calledRootsTakingValue, carrierValues: carrierValues)
			levelFormsByHoleType[key.holeType] = levelForms
			guard let marker = unreadTypeComment?.markerLine(namedBy: namedTypes, indent: standardIndent) else { return declaration }
			return "\(marker)\n\(declaration)"
		}
	}

	/// The declaration of `scopeEnum`, nested in the seam or the public mock, a namespace no generated code builds or switches
	/// over a case of: each case's payload struct, in the order the generated code first reaches the cases, then, for a root
	/// enum nested by type, each of `nestedEnums`, then its builder struct. `public`, so its access is the seam's.
	/// - Parameters:
	///   - levelForms: The forms of the levels of every enum of the hole type of `scopeEnum`, both families', which decide
	///     the type each level's builder struct takes from the builder a person writes.
	///   - declaresLevelsWithoutScope: Whether each builder struct declares `init(__safeDI_noScope:)`, as a public mock's do:
	///     a seam's levels declare none, and the code that needs a seam's level built from one builder builds it with
	///     functions of its own (`LevelsWithoutScope`).
	///   - calledRootsTakingValue: The called mocks' root enums whose struct takes a builder that takes a value from its
	///     no-scope initializer (`LevelsWithoutScope.calledRootsTakingValue(amongEnumsOf:filledBy:)`).
	static func scopeEnumDeclaration(of scopeEnum: SeamSignature.ScopeEnum, nestedEnums: [SeamSignature.ScopeEnum] = [], typesDeclaredEscaping: Set<TypeDescription>, levelForms: inout LevelBuilderForms, declaresLevelsWithoutScope: Bool, calledRootsTakingValue: Set<SeamSignature.ScopeEnum.Key> = [], carrierValues: SeamCarrierValues = SeamCarrierValues(), indent: String = standardIndent) -> String {
		if ReservedName.seamCarrier(ofEnum: scopeEnum.type) != nil {
			// A seam's levels are carriers, declared side by side in the seam's extension: no namespace and no payload struct.
			var carriers = [String]()
			for level in [scopeEnum] + (scopeEnum.rootTypeName == nil ? nestedEnums : []) where !level.cases.isEmpty {
				carriers.append(builderStructDeclaration(of: level, levelForms: &levelForms, declaresLevelsWithoutScope: declaresLevelsWithoutScope, calledRootsTakingValue: calledRootsTakingValue, typesDeclaredEscaping: typesDeclaredEscaping, carrierValues: carrierValues, indent: indent))
			}
			return carriers.joined(separator: "\n\n")
		}
		let caseIndent = indent + standardIndent
		var payloadStructs = [String]()
		for enumCase in scopeEnum.cases {
			if let values = enumCase.values {
				payloadStructs.append(structDeclaration(named: values.typeName, fields: values.fields, indent: caseIndent, typesDeclaredEscaping: typesDeclaredEscaping, isNonisolated: true))
			} else if let memberValuesTypeName = enumCase.memberValuesTypeName {
				// A case that carries no values – every case of a `@Sendable` enum, and a call's case, which holds the called enum
				// alone – has a member that takes an empty `Sendable` struct.
				payloadStructs.append("\(caseIndent)nonisolated public struct \(memberValuesTypeName): Sendable {}")
			}
		}
		var body = payloadStructs.joined(separator: "\n\n")
		// Only the root declares the enums nested in it; a nested enum's cases spell them from the root.
		if scopeEnum.rootTypeName == nil {
			for nestedEnum in nestedEnums {
				body += (body.isEmpty ? "" : "\n\n") + scopeEnumDeclaration(of: nestedEnum, typesDeclaredEscaping: typesDeclaredEscaping, levelForms: &levelForms, declaresLevelsWithoutScope: declaresLevelsWithoutScope, calledRootsTakingValue: calledRootsTakingValue, indent: caseIndent)
			}
		}
		// A root of the plain family with no case of its own, a namespace for the enums its `@Sendable` root's cases hold,
		// declares no struct: no builder is handed one.
		if !scopeEnum.cases.isEmpty {
			body += (body.isEmpty ? "" : "\n\n") + builderStructDeclaration(of: scopeEnum, levelForms: &levelForms, declaresLevelsWithoutScope: declaresLevelsWithoutScope, calledRootsTakingValue: calledRootsTakingValue, typesDeclaredEscaping: typesDeclaredEscaping, carrierValues: carrierValues, indent: caseIndent)
		}
		return """
		\(indent)nonisolated public enum \(scopeEnum.typeName) {
		\(body)
		\(indent)}
		"""
	}

	/// The builder struct of `scopeEnum`, `__safeDI_Builder<Built>`, or a seam's carrier, indented by `indent`: one stored
	/// function per case, its member, named as the case, which takes the struct the case's member takes
	/// (`ScopeEnum.Case.memberValuesTypeName`) and returns what the place builds – for a place held in an instantiator, the
	/// erased wrapper's `Builder` over what the place forwards, `()` for nothing, since the constrained wrappers cannot be
	/// spelled over `Built` – or the builder struct of the enum the case holds; and the memberwise initializer. A public
	/// mock's struct also declares `init(__safeDI_noScope:)` (`declaresLevelsWithoutScope`), which makes every member call one
	/// builder (`LevelsWithoutScope`). A `@Sendable` enum's struct is `Sendable`, with `@Sendable` members.
	private static func builderStructDeclaration(
		of scopeEnum: SeamSignature.ScopeEnum,
		levelForms: inout LevelBuilderForms,
		declaresLevelsWithoutScope: Bool,
		calledRootsTakingValue: Set<SeamSignature.ScopeEnum.Key>,
		typesDeclaredEscaping: Set<TypeDescription>,
		carrierValues: SeamCarrierValues,
		indent: String,
	) -> String {
		let carrierName = ReservedName.seamCarrier(ofEnum: scopeEnum.type)?.name
		let isSendable = scopeEnum.key.isSendable
		let memberIndent = indent + standardIndent
		let bodyIndent = memberIndent + standardIndent
		let sendableAttribute = isSendable ? "@Sendable " : ""
		let builtTypeName = ReservedName.builderStructGenericParameterName
		let builtType = TypeDescription.simple(name: builtTypeName, generics: [])
		var members = [(name: String, type: String, isLetChild: Bool)]()
		for enumCase in scopeEnum.cases {
			let returnType = LevelsWithoutScope.memberReturnType(of: enumCase, inSendableEnum: isSendable, built: builtType).asSource
			if carrierName != nil {
				// A carrier's member takes the values its level binds before the case's property, in field order: a deferred
				// parameter's as its memo, which a fill reads the instance of where its tree reads the value.
				let fields = enumCase.values?.fields ?? []
				let use = SeamCarrierValues.level(ofEnum: scopeEnum.type).map { carrierValues.use(ofLevel: $0, count: fields.count) }
				var parameters = use?.structType(qualifiedBy: nil).map { [$0.asSource] } ?? []
				parameters += fields[(use?.extras ?? 0..<fields.count)].map { field in
					(field.memoType ?? field.property.typeDescription.asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping)).asSource
				}
				if enumCase.isLetChildOfCarrier(inSendableEnum: isSendable) {
					// A level the member hands no value, outside every loop of levels: the carrier holds the child carrier itself,
					// formed where this carrier is formed.
					members.append((enumCase.name, returnType, true))
				} else {
					members.append((enumCase.name, "\(sendableAttribute)(\(parameters.joined(separator: ", "))) -> \(returnType)", false))
				}
			} else {
				members.append((enumCase.name, "\(sendableAttribute)(\(enumCase.memberValuesTypeName ?? "")) -> \(returnType)", false))
			}
		}
		var lines = [
			"\(indent)/// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.",
			carrierName.map { "\(indent)nonisolated public final class \($0)<\(builtTypeName)>\(isSendable ? ": Sendable" : "") {" }
				?? "\(indent)nonisolated public struct \(ReservedName.builderStructTypeName)<\(builtTypeName)>\(isSendable ? ": Sendable" : "") {",
		]
		// A member is named as its case, which is a label, so it is declared as a member's name is spelled: `Type` and
		// `Protocol` in backticks. No case is named `self`, which the memberwise initializer's parameter would hide the
		// instance behind: the macro requires an initializer parameter named as each dependency, and no initializer can
		// assign a property from a parameter named `self`.
		for member in members {
			lines.append("\(memberIndent)public let \(member.name.spelledAsMemberDeclarationName): \(member.type)")
		}
		lines.append("")
		lines.append("\(memberIndent)public init(\(members.map { "\($0.name): \($0.isLetChild ? "" : "@escaping ")\($0.type)" }.joined(separator: ", "))) {")
		for member in members {
			lines.append("\(bodyIndent)self.\(member.name) = \(member.name)")
		}
		lines.append("\(memberIndent)}")
		if declaresLevelsWithoutScope {
			// Only a call of a public mock calls this initializer, in this module or in one that calls the mock, which this
			// module cannot see.
			let builderParameter = ReservedName.noScopeParameterName
			let arguments = LevelsWithoutScope.memberArgumentsWithoutScope(
				of: scopeEnum,
				levelForms: &levelForms,
				calledRootsTakingValue: calledRootsTakingValue,
				carrierValues: carrierValues,
				builder: builderParameter,
				building: { _, builder in ".init(\(ReservedName.noScopeArgumentLabel): \(builder))" },
				buildingCalledRoot: { _, takesValue, fillLevel in ".init(\(ReservedName.noScopeArgumentLabel): { \(takesValue ? "_ in " : "")\(fillLevel) })" },
			)
			lines.append("")
			lines.append("\(memberIndent)public \(carrierName == nil ? "" : "convenience ")init(\(ReservedName.noScopeArgumentLabel) \(builderParameter): @escaping \(LevelsWithoutScope.builderType(ofLevel: scopeEnum.key, levelForms: &levelForms).asSource)) {")
			lines.append("\(bodyIndent)self.init(\(arguments.joined(separator: ", ")))")
			lines.append("\(memberIndent)}")
		}
		lines.append("\(indent)}")
		return lines.joined(separator: "\n")
	}

	/// `sharedFillBodyFunction(named:parameters:bodyParameters:arguments:argumentLabels:returnType:body:inPlaceBody:isSendable:)`
	/// for a fill declared by `declaration`, its first line, whose body calls `calls` by name: the one rule the tree and node
	/// records both spell a fill's shared body by (`FilledCallRecords.Fill.rootFunctionRecord`), so the two name it alike.
	static func sharedFillBodyFunction(
		declaredBy declaration: String,
		bodyParameters: [String],
		arguments: [String],
		argumentLabels: [String]?,
		returnType: String,
		body: FillBodyLayout,
		inPlaceBody: [GeneratedCode],
		isSendable: Bool,
		calls: [String],
	) -> GeneratedCode {
		let indent = Self.standardIndent
		let prefix = Self.localFunctionPrefix(isSendable: isSendable)
		let signatureAfterName = "(\(bodyParameters.joined(separator: ", "))) -> \(returnType) {"
		// Named after the text of its tree in the path key's layout, which the type key's layout is a function of.
		let statements = GeneratedCode.lines(body.pathStatements)
		let heldNames = RootFunctionHoisting.outermostNames(in: [statements])
		let statementsText = GeneratedCode.omittingRootFunctions(statements, named: heldNames).spelled()
		var hash = SeamSignatureHash()
		hash.combine(prefix + signatureAfterName)
		// The name reads nothing an integration or a checkout spells its own way: a seam call's guard comment, a file's
		// path. The key keeps the whole text, so two bodies that differ only there are two keys of one name, each kept
		// where its call declares it.
		hash.combine(GeneratedCodeText.withoutIntegrationSpellings(statementsText))
		let bodyName = ReservedName.fillBodyFunctionName(hash: hash.hexadecimal)
		let labels = argumentLabels ?? arguments
		let argumentList = zip(labels, arguments).map { "\($0.spelledAsArgumentLabel): \($1)" }.joined(separator: ", ")
		let bodyRecord = RootFunctionRecord(
			key: RootFunctionKey(
				calledSeam: nil,
				level: bodyName,
				isSendable: isSendable,
				inlinedFillKeys: [],
				fillsTakingPayloadFields: [],
				typesDeclaredEscaping: [],
				labelsHiddenByReenteringCalls: [],
				indentation: "",
				text: prefix + signatureAfterName + "\n" + statementsText,
			),
			name: bodyName,
			declaration: .fillBody(
				FillBodyFunction(
					declaration: "\(prefix)func \(bodyName)\(signatureAfterName)",
					body: body,
					isSendable: isSendable,
					call: .text("\(indent)return \(bodyName)(\(argumentList))"),
					inPlace: .lines(inPlaceBody),
				),
				inPlaceIndentation: indent,
			),
			isSendable: isSendable,
			calls: calls,
		)
		return Self.fillFunction(declaredBy: declaration, body: [.rootFunction(bodyRecord)], isSendable: isSendable)
	}

	/// A fill's function, declared by `declaration` around `body`. A `@Sendable` fill's body is marked as a `@Sendable`
	/// function's (`GeneratedCode.sendableFunction(_:)`), so a root function its tree holds that the root declares at its top
	/// is declared `@Sendable` too, which the fill can then call (`RootFunctionHoisting`).
	static func fillFunction(declaredBy declaration: String, body: [GeneratedCode], isSendable: Bool) -> GeneratedCode {
		let statements = GeneratedCode.lines(body)
		return .lines([.text(declaration), isSendable ? .sendableFunction(statements) : statements, .text("}")])
	}

	/// A fill or dispatcher of one seam call, as the walk of which are `@Sendable` sees it.
	private struct SendableFillNode {
		let key: String
		/// The keys of the fills and dispatchers it refers to.
		let references: Set<String>
		let startsSendable: Bool
	}

	/// The fills and dispatchers among `fills`, those of one seam call, whose first function is `@Sendable`, by key, and every
	/// fill or dispatcher of an enclosing call that those functions refer to. One is `@Sendable` when a `@Sendable`-family
	/// argument of the call reaches it (`startsSendable`), a `@Sendable` function that does not enclose it refers to it or
	/// passes it to a seam that takes it `@Sendable` (`referencedFromSendableFunctions`, found beneath this call), or such a
	/// function, fill or dispatcher refers to it: one made `@Sendable` is a `@Sendable` function that refers to what it
	/// refers to. The set only grows, so it is found with a worklist; it reads this call's subtree and the settled signatures
	/// of the seams the subtree calls, and so no seam's own signature can depend on itself through it.
	private static func sendableFills(
		of fills: [SendableFillNode],
		referencedFromSendableFunctions: Set<String>,
	) -> (keys: Set<String>, referencedFillKeys: Set<String>) {
		var fillsToVisit = fills.filter { $0.startsSendable || referencedFromSendableFunctions.contains($0.key) }
		var keys = Set(fillsToVisit.map(\.key))
		var referencedFillKeys = Set<String>()
		while let fill = fillsToVisit.popLast() {
			referencedFillKeys.formUnion(fill.references)
			for referencedFill in fills where fill.references.contains(referencedFill.key) && keys.insert(referencedFill.key).inserted {
				fillsToVisit.append(referencedFill)
			}
		}
		return (keys, referencedFillKeys)
	}

	/// What a seam's narrowest tier declares before its tree's body, which the type key reads as the declarations before a
	/// root's body: each parameter, a deferred one as the memo bound under its label, then each builder under its internal
	/// name; and the names bound around the body, which no function the body declares takes: a deferred parameter's
	/// autoclosure and each builder under its internal name. A parameter taken by value binds only its label, which its
	/// outer declaration names: the label it is passed under is no name of the body's.
	static func seamRootBodyDeclarations(of instantiable: Instantiable, seamRoot: SeamRoot) -> (outerDeclarations: [Property], namesInScope: Set<String>) {
		let signature = seamRoot.signature
		let autoclosureCallByLabel = seamRoot.autoclosureCallByLabel(of: instantiable)
		// A deferred parameter is read through its memo, bound under its label.
		var outerDeclarations = signature.parameters.map { parameter in
			guard case let .deferred(isSendable) = parameter.deferral, autoclosureCallByLabel[parameter.property.label] == nil else { return parameter.property }
			return Property(label: parameter.property.label, typeDescription: .simple(name: isSendable ? Dependency.sendableLazilyInstantiatedType : Dependency.lazilyInstantiatedType, generics: [parameter.property.typeDescription]))
		}
		outerDeclarations.append(contentsOf: signature.builders.map { Property(label: $0.internalName, typeDescription: $0.parameterType) })
		return (outerDeclarations, Set(signature.parameters.filter(\.isDeferred).map(\.internalName) + signature.builders.map(\.internalName)))
	}

	/// The code `generateSeamRootCode` writes for the seam `instantiable`, whose narrowest tier writes
	/// `narrowestTierStatements`, its tree's body laid out, and calls the seam's own initializer, passing `nil` for each of
	/// `unavailableProperties`. `typesDeclaredEscaping` and `loopLevelsTypesInTree` are those of the seam's tree.
	static func seamRootCode(
		of instantiable: Instantiable,
		seamRoot: SeamRoot,
		narrowestTierStatements: [GeneratedCode],
		unavailableProperties: Set<Property>,
		typesDeclaredEscaping: Set<TypeDescription>,
		loopLevelsTypesInTree: [String: String],
	) throws -> String {
		let signature = seamRoot.signature
		let typeName = instantiable.concreteInstantiable.asSource
		let initializerKeyword = "\(instantiable.declarationType == .classType ? "convenience " : "")init"
		let bodyIndent = "\(Self.standardIndent)\(Self.standardIndent)"
		// Every initializer carries the attributes a root's generated `init()` carries: a caller can reach any of them,
		// and each calls another.
		let attributesPrefix = instantiable.generatedInitializerAttributes.isEmpty ? "" : "\(instantiable.generatedInitializerAttributes) "
		// Every tier takes every builder, after its parameters: a hole is required. Each tier takes a builder under its own
		// label (`SeamSignature.Builder.narrowerTierLabels`). An initializer people call declares no underscored name, which
		// would keep it out of the module's symbol graph.
		func plainBuilderParameters(inTierAt tier: AccessLevel) -> [String] {
			signature.builders.map { "\($0.label(inTierAt: tier).spelledAsArgumentLabel): \($0.readableParameterType.asSource)" }
		}
		func generatedOnlyBuilderParameters(inTierAt tier: AccessLevel) -> [String] {
			signature.builders.map { builder in
				let label = builder.generatedOnlyArgumentLabel(inTierAt: tier)
				return "\(builder.internalName == label ? builder.internalName : "\(label) \(builder.internalName)"): \(builder.parameterType.asSource)"
			}
		}
		// No parameter has a default: every call writes every argument, so a hand-written call fails to compile when the
		// tree comes to take another parameter, rather than passing `nil` for it.
		func plainParameterList(of parameters: [SeamSignature.Parameter], inTierAt tier: AccessLevel) -> String {
			(parameters.map { $0.plainSpelling(amongTypesDeclaredEscaping: typesDeclaredEscaping) } + plainBuilderParameters(inTierAt: tier)).joined(separator: ", ")
		}
		func generatedOnlyParameterList(of parameters: [SeamSignature.Parameter], inTierAt tier: AccessLevel) -> String {
			(parameters.map { $0.generatedOnlySpelling(amongTypesDeclaredEscaping: typesDeclaredEscaping) } + generatedOnlyBuilderParameters(inTierAt: tier)).joined(separator: ", ")
		}
		// The narrowest tier holds each deferred parameter in a `LazilyInstantiated` under its label, which the tree reads
		// wherever it reads the label, in parameter order – except a parameter the seam's own alias of its label reads.
		let autoclosureCallByLabel = seamRoot.autoclosureCallByLabel(of: instantiable)
		let memoLines = signature.parameters.compactMap { parameter -> String? in
			guard case let .deferred(isSendable) = parameter.deferral, autoclosureCallByLabel[parameter.property.label] == nil else { return nil }
			let wrapperType = TypeDescription.simple(
				name: isSendable ? Dependency.sendableLazilyInstantiatedType : Dependency.lazilyInstantiatedType,
				generics: [parameter.property.typeDescription],
			)
			return "\(bodyIndent)let \(parameter.property.label) = \(wrapperType.asSource)(\(parameter.internalName))"
		}
		let tierParameters = signature.tiers.map(signature.parameters(ofTierAt:))
		var initializers = [String]()
		for (index, tier) in signature.tiers.enumerated() {
			let parameters = tierParameters[index]
			let body: String
			if index == signature.tiers.count - 1 {
				let argumentList = try instantiable.generateArgumentList(
					unavailableProperties: unavailableProperties,
				)
				var bodyLines = memoLines
				if !narrowestTierStatements.isEmpty {
					bodyLines.append(GeneratedCode.lines(narrowestTierStatements).spelled())
				}
				bodyLines.append("\(bodyIndent)self.init(\(argumentList))")
				body = bodyLines.joined(separator: "\n")
			} else {
				// A wider tier passes `nil` for each parameter it omits: one whose type the tier's callers cannot
				// see, which only a parameter received only if available can be. It passes a deferred parameter it takes
				// as its autoclosure's call, which the narrower tier's autoclosure defers in turn.
				let tierParameterSet = Set(parameters.map(\.property))
				let parameterArguments = tierParameters[index + 1].map { parameter in
					let value = if !tierParameterSet.contains(parameter.property) {
						"nil"
					} else if parameter.isDeferred {
						"\(parameter.internalName)()"
					} else {
						parameter.property.label
					}
					return "\(parameter.generatedOnlyArgumentLabel): \(value)"
				}
				let narrowerTier = signature.tiers[index + 1]
				let builderArguments = signature.builders.map { "\($0.generatedOnlyArgumentLabel(inTierAt: narrowerTier)): \($0.internalName)" }
				body = "\(bodyIndent)self.init(\((parameterArguments + builderArguments).joined(separator: ", ")))"
			}
			let marker = tier == .public
				? seamRoot.unreadTypeComment?.markerLine(namedBy: parameters.map(\.property.typeDescription) + signature.holes.map(\.property.typeDescription), indent: Self.standardIndent).map { "\($0)\n" }
				: nil
			// Each initializer has the type's isolation, or the one `generatedInitializerAttributes` spells, never the seam's own
			// initializer's: it builds the tree, whose isolation the own initializer, which only stores built values, does not
			// tell. A deliberate gap against the tree built in one module, where the caller's isolation builds it.
			let declarationPrefix = "\(Self.standardIndent)\(attributesPrefix)\(tier.spelledOnGeneratedDeclaration) \(initializerKeyword)"
			// A builder the caller passes can be held by a wrapper the seam builds, such as an instantiator, and called later.
			let plainDocumentation = if signature.builders.isEmpty {
				"\(Self.standardIndent)/// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained."
			} else {
				"\(Self.standardIndent)/// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained but the builders, which can be called after this initializer returns."
			}
			// A tier that takes no argument has one initializer, `init()`, which the two would both spell and which code of
			// either kind can call, whatever the setting. Otherwise the initializer only generated code calls points code
			// people write at the plain one above it where the module generates it, and at the setting where it does not.
			let takesNoArgument = parameters.isEmpty && signature.builders.isEmpty
			let generatedOnlyDocumentation = if takesNoArgument {
				"\(Self.standardIndent)/// Code you write and code SafeDI generates can both call this initializer."
			} else if seamRoot.generatesPlainInitializers {
				"""
				\(Self.standardIndent)/// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				\(Self.standardIndent)/// From code you write, call the initializer above instead.
				"""
			} else {
				"""
				\(Self.standardIndent)/// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				\(Self.standardIndent)/// To call this type from code you write, set `\(SafeDIConfigurationVisitor.generatePlainDependencyTreeInitializersArgumentLabel): true` in this module’s `#\(SafeDIConfigurationVisitor.macroName)`.
				"""
			}
			let generatedOnlyInitializer = """
			\(generatedOnlyDocumentation)
			\(declarationPrefix)(\(generatedOnlyParameterList(of: parameters, inTierAt: tier))) {
			\(body)
			\(Self.standardIndent)}
			"""
			if seamRoot.generatesPlainInitializers, !takesNoArgument {
				// The plain initializer forwards its values, so the closures the other one holds capture its own parameters
				// and never what its caller wrote.
				// A builder that takes nothing is handed to the generated-only initializer as the levels of its builder, every member
				// of which calls it, built by functions the initializer declares (`LevelsWithoutScope`).
				var levelsWithoutScope = LevelsWithoutScope(scopeEnums: signature.scopeEnums)
				var bodyLines = levelsWithoutScope.functionDeclarations(reachedFrom: signature.builders.map(\.enumKey), indent: bodyIndent)
				let forwardedArguments = parameters.map { "\($0.generatedOnlyArgumentLabel): \($0.property.label)" }
					+ signature.builders.map { builder in
						"\(builder.generatedOnlyArgumentLabel(inTierAt: tier)): \(levelsWithoutScope.call(ofLevel: builder.enumKey, handing: builder.label(inTierAt: tier)))"
					}
				bodyLines.append("\(bodyIndent)self.init(\(forwardedArguments.joined(separator: ", ")))")
				initializers.append("""
				\(marker ?? "")\(plainDocumentation)
				\(declarationPrefix)(\(plainParameterList(of: parameters, inTierAt: tier))) {
				\(bodyLines.joined(separator: "\n"))
				\(Self.standardIndent)}
				""")
				initializers.append(generatedOnlyInitializer)
			} else {
				initializers.append((marker ?? "") + generatedOnlyInitializer)
			}
		}
		// The scope types of the seam's builders before the initializers that build them. A case's forwarded value is as
		// visible as the enum, which is spelled `public` but is no wider than the seam.
		let scopeTypes = Self.ownScopeTypeDeclarations(
			builders: signature.builders,
			scopeEnums: signature.scopeEnums,
			holes: signature.holes,
			typesDeclaredEscaping: typesDeclaredEscaping,
			unreadTypeComment: seamRoot.unreadTypeComment,
			namesForwardedTypes: signature.tiers.first == .public,
			declaresLevelsWithoutScope: false,
		)
		// The class each of the tree's boxes is, after the initializers, in the order of their names (`boxedLoops`).
		var members = scopeTypes + initializers
		for (_, declaration) in loopLevelsTypesInTree.sorted(by: { $0.key < $1.key }) {
			members.append(declaration)
		}
		return """
		extension \(typeName) {
		\(members.joined(separator: "\n\n"))
		}

		\(Self.guardEnumDeclaration(extending: typeName, named: signature.guardTypeName))
		"""
	}

	/// The `let` that binds an alias's `property` to `fulfillingExpression`, a value of
	/// `fulfillingTypeDescription`. When `erasedToConcreteExistential` is set, the fulfilling
	/// value is wrapped in a no-label initializer of the property's type, unwrapped when the
	/// property is optional, as an `@Received(onlyIfAvailable: true)` alias's property must be.
	///
	/// Set `fulfillingValueMayBeOptional` when `fulfillingExpression` may name an optional
	/// binding: a mock binds an `onlyIfAvailable` alias's fulfilling dependency from an
	/// optional override where no enclosing scope provides it, and from a non-optional
	/// value where one does. The wrapper is then mapped over the fulfilling value promoted
	/// to an optional, which compiles either way and binds `nil` when the fulfilling value is `nil`.
	static func aliasDeclaration(
		of property: Property,
		fulfilledBy fulfillingExpression: String,
		ofType fulfillingTypeDescription: TypeDescription,
		erasedToConcreteExistential: Bool,
		fulfillingValueMayBeOptional: Bool,
	) -> String {
		"let \(property.asSource) = \(aliasValue(of: property, fulfilledBy: fulfillingExpression, ofType: fulfillingTypeDescription, erasedToConcreteExistential: erasedToConcreteExistential, fulfillingValueMayBeOptional: fulfillingValueMayBeOptional))"
	}

	/// The value an alias of `property` is bound to from `fulfillingExpression`: that expression, or, for an erased
	/// alias, the existential wrapping it, mapped over an optional value where the expression may be `nil`.
	///
	/// An erased alias of a dependency declared optional (`ofType: Secret?.self`) is always mapped, required or
	/// `onlyIfAvailable`, whatever binding it reads: a forwarded optional, a mock's optional parameter or override, or
	/// the non-optional value a required `token: Secret?` resolves to. It is `nil` where the dependency is, and
	/// `(token as Secret?).map { AnyAuth($0) }` compiles over `Secret` and `Secret?` alike, so production, mocks, and
	/// seams bind it with one expression. Never decide the wrapping from the binding alone.
	private static func aliasValue(
		of property: Property,
		fulfilledBy fulfillingExpression: String,
		ofType fulfillingTypeDescription: TypeDescription,
		erasedToConcreteExistential: Bool,
		fulfillingValueMayBeOptional: Bool,
	) -> String {
		let existentialTypeSource = property.typeDescription.unwrapped.asSource
		return if !erasedToConcreteExistential {
			fulfillingExpression
		} else if fulfillingValueMayBeOptional || fulfillingTypeDescription.isOptional {
			// The fulfilling type's optional form, spelled once: an alias of a property declared optional (`ofType:
			// Secret?.self`) maps over `Secret?`, never `Secret??`.
			"(\(fulfillingExpression) as \(fulfillingTypeDescription.isOptional ? fulfillingTypeDescription.asSource : TypeDescription.optional(fulfillingTypeDescription).asSource)).map { \(existentialTypeSource)($0) }"
		} else {
			"\(existentialTypeSource)(\(fulfillingExpression))"
		}
	}

	/// Follows `code`, an alias's assignment, with a comment naming its `@Received` declaration, `declarationReference`
	/// (`Type.label`, `DependencyTreeGenerator.aliasedDependency(_:fulfilledBy:erasedToConcreteExistential:onlyIfAvailable:declaredBy:)`), which the compiler shows in the
	/// excerpt of a diagnostic it reports at the assignment. The comment names no file or line, so the generated code
	/// is the same whichever integration generates it and wherever the declaration sits in its file.
	///
	/// SafeDI does not validate that an aliased dependency’s declared type can be fulfilled by
	/// the fulfilling dependency’s type; the Swift compiler checks the generated assignment.
	static func referencingDeclaration(
		of code: String,
		by declarationReference: String?,
	) -> String {
		guard let declarationReference else { return code }
		return "\(code) // Declared as \(declarationReference)"
	}

	// MARK: Mock Root Parameters

	/// A call of another module's public mock in an internal mock's tree, at the mock root's level or inside a fill, with
	/// whether it is made inside a `@Sendable` function (`fillPlaces(insideSendableFunction:)`). Each builder whose places it
	/// fills is of the family of its hole type that a builder the call passed up would be of: the
	/// `@Sendable` one where the called builder is or the call is made inside a `@Sendable` function, which captures it.
	struct FilledCall {
		let generator: ScopeGenerator
		let isInsideSendableFunction: Bool
		/// The calls whose fills hold this call, nearest first, one of which a call that re-enters an enclosing call's level
		/// function re-enters (`reenteredBuilders`).
		let enclosingCalls: [ScopeGenerator]

		/// Each builder the call fills a place of, with its family, in the order the call passes them.
		var filledBuilders: [(builder: SeamSignature.Builder, family: MockRootParameters.SeamMockBuilder.Family)] {
			guard let publicMockCall = generator.publicMockCall else { return [] }
			return generator.builderCallArguments.compactMap { argument in
				guard argument.builderStruct?.rootDispatcherKey != nil,
				      let builder = publicMockCall.builders.first(where: { $0.label == argument.label })
				else { return nil }
				return (builder, MockRootParameters.SeamMockBuilder.Family(holeType: builder.enumKey.holeType, isSendable: builder.enumKey.isSendable || isInsideSendableFunction))
			}
		}

		/// Each builder the call passes the level function of an enclosing call's builder, re-entering it, with the nearest
		/// enclosing call that passes that function and its label there: the call passes what the enclosing call passes.
		var reenteredBuilders: [(label: String, enclosingCall: ScopeGenerator, enclosingLabel: String)] {
			generator.builderCallArguments.compactMap { argument in
				guard argument.builderStruct == nil, let enclosingFill = argument.enclosingFill else { return nil }
				for enclosingCall in enclosingCalls {
					if let enclosingArgument = enclosingCall.builderCallArguments.first(where: { $0.builderStruct?.rootDispatcherKey == enclosingFill.key }) {
						return (argument.label, enclosingCall, enclosingArgument.label)
					}
				}
				return nil
			}
		}
	}

	/// Those of `onlyIfAvailableReceivedProperties` that are among `receivedOnlyByPublicMockCalls`, each matched by the value
	/// it stands for, since a mock spells each as the most explicit of its receivers' spellings and takes a lazily received
	/// one as its instance.
	static func onlyIfAvailableReceivedProperties(_ onlyIfAvailableReceivedProperties: [Property], receivedOnlyBy receivedOnlyByPublicMockCalls: Set<Property>) -> Set<Property> {
		let receivedOnlyByPublicMockCallsByValue = Set(receivedOnlyByPublicMockCalls.map(\.asValidatedForDependencyCycles.asUnwrappedProperty))
		var properties = Set<Property>()
		for property in onlyIfAvailableReceivedProperties where receivedOnlyByPublicMockCallsByValue.contains(property.asValidatedForDependencyCycles.asUnwrappedProperty) {
			properties.insert(property)
		}
		return properties
	}

	/// The properties only the calls of other modules' public mocks in a mock's tree receive that the mock takes no
	/// parameter or override for: those every call omits. A mock takes each a call passes, a public mock as a parameter
	/// and an internal one as an override, but an internal mock leaves out one whose label `labelsReadInsideSendableFunctions`
	/// holds.
	static func receivedOnlyByPublicMockCallsLeftOut(receivedOnlyByPublicMockCalls: Set<Property>, passedByPublicMockCalls: Set<Property>, labelsReadInsideSendableFunctions: Set<String>) -> Set<Property> {
		var leftOut = receivedOnlyByPublicMockCalls.subtracting(passedByPublicMockCalls)
		for property in passedByPublicMockCalls where labelsReadInsideSendableFunctions.contains(property.label) {
			leftOut.insert(property)
		}
		return leftOut
	}

	/// The names of the flat parameters of a public mock root with `parameters`; the lowering names an internal mock's
	/// (`MockLowering.lowerRootSignature`).
	static func mockRootParameterNames(of parameters: MockRootParameters) -> MockRootParameterNames {
		let treeProperties = parameters.treeNames.rootProperties
		let namesDeclaredInBuilderFunctions = parameters.treeNames.namesDeclaredInBuilderFunctions
		let treeBindingNames = Self.bindingNames(of: treeProperties, labels: Set(treeProperties.map(\.label)), labelMap: parameters.rootLabelMap)
		let uncoveredDependencyNames = parameters.flatUncoveredParameters.map(\.label)
		// Disambiguate flat received parameter labels when collisions exist.
		// Include onlyIfAvailable labels so flat params with the same label
		// get disambiguated: an onlyIfAvailable override keeps its label over
		// a flat received parameter.
		// Forwarded parameters keep their original labels (must match init signature).
		// A flat received parameter is named apart from the root's tree bindings too: a tree node with
		// its label and another type does not provide it, and the parameter would be hidden by it.
		var otherFlatLabels = parameters.forwardedDependencies.map(\.property.label)
			+ parameters.rootDefaultParameters.map(\.label)
		otherFlatLabels += uncoveredDependencyNames
			+ parameters.seamMockBuilders.map(\.label)
			+ parameters.onlyIfAvailableReceivedProperties.filter { !parameters.onlyIfAvailableReceivedPropertiesOnlyPublicMockCallsReceive.contains($0) }.map(\.label)
		// Map of (label → (type → disambiguatedLabel)) for flat received
		// parameters whose label collided with another flat parameter. Builder calls
		// for child nodes that would reference the original label must substitute
		// the disambiguated name so the generated code references a real binding.
		let preferredNames = parameters.flatReceivedProperties.map(\.label)
		let namesInScope = Set(otherFlatLabels).union(treeBindingNames)
		// The instance of a `LazilyInstantiated` beside a forwarded property is named after
		// its `LazilyInstantiated`, and is only ever read by the wrapper bound below, so a
		// receive of the forwarded property is not passed it.
		let flatReceivedNames = Self.namesApart(
			preferredNames: preferredNames,
			typeDescriptions: parameters.flatReceivedProperties.map { property in
				parameters.lazilyInstantiatedPropertyByInstanceBesideForwardedProperty[property]?.typeDescription ?? property.typeDescription
			},
			namesInScope: namesInScope,
			reservedNames: namesDeclaredInBuilderFunctions,
		)
		let onlyIfAvailableOverrides: [OnlyIfAvailableOverride] = if parameters.onlyIfAvailableReceivedProperties.isEmpty {
			[]
		} else {
			// A public mock takes what only its calls receive as parameters of its own, so it takes no override named after
			// the others (`onlyIfAvailableReceivedPropertiesOnlyPublicMockCallsReceive` is empty).
			Self.onlyIfAvailableOverrides(
				for: parameters.onlyIfAvailableReceivedProperties,
				namedAfter: parameters.lazilyInstantiatedPropertyByInstanceBesideForwardedProperty,
				namesInMockScope: Set(parameters.forwardedDependencies.map(\.property.label))
					.union(parameters.rootDefaultParameters.map(\.label))
					.union(uncoveredDependencyNames)
					.union(treeBindingNames),
				reservedNames: Set(flatReceivedNames).union(namesDeclaredInBuilderFunctions),
			)
		}
		return MockRootParameterNames(
			treeBindingNames: treeBindingNames,
			namesDeclaredInBuilderFunctions: namesDeclaredInBuilderFunctions,
			otherFlatLabels: otherFlatLabels,
			flatReceivedNames: flatReceivedNames,
			onlyIfAvailableOverrides: onlyIfAvailableOverrides,
		)
	}

	/// The arguments of the initializer, or hand-written mock, that the mock of `instantiable` constructs it with which take
	/// a default value and are none of its dependencies, each with its default: `mock()` takes each under its label
	/// (`MockRootParameters.rootDefaultParameters`), which no binding of its tree keeps.
	static func defaultValuedMockParameterArguments(of instantiable: Instantiable) -> [(argument: Initializer.Argument, defaultExpression: String)] {
		let rootConstructionInitializer = instantiable.mockInitializer ?? instantiable.initializer
		let dependencyLabels = Set(instantiable.dependencies.map(\.property.label))
		return (rootConstructionInitializer?.arguments ?? []).compactMap { argument in
			guard !dependencyLabels.contains(argument.innerLabel),
			      !argument.isLeftToItsDefault,
			      let defaultExpression = argument.defaultValueExpression
			else { return nil }
			return (argument, defaultExpression)
		}
	}

	/// The names a mock root with `parameters` binds at its body's top level. `generateMockRootCode` binds them, and a public
	/// mock's finding of a site of a hole bound apart reads them (`publicMockHoleSiteBoundApartFinding`), so the two agree on
	/// which sites are bound apart.
	static func mockRootTopLevelNames(of parameters: MockRootParameters, parameterNames: MockRootParameterNames) -> MockRootTopLevelNames {
		// Wrap the instance of each lazily instantiated dependency the mock cannot build, under a name of its
		// own. Types that receive the dependency as `LazilyInstantiated` are passed that name. Rebinding it
		// under the dependency's label where they are built would hide the parameter that holds the instance
		// from the types built there that receive it by value. One wrapper is bound for each wrapper type a
		// label is received as: a receive of `x: LazilyInstantiated<X>?` is passed the binding a receive of
		// `x: LazilyInstantiated<X>` is. Wrappers of one kind around instances of different types under one
		// label are named apart by their instance types, as flat parameters sharing a label are, and so is a
		// wrapper whose name the mock's scope already holds: a parameter, an override, or a binding of the
		// tree, or that a builder function beneath it declares. Renaming the generated binding leaves every
		// label the declarations wrote as it is.
		var lazilyInstantiatedPropertiesToBind = [Property]()
		var lazilyInstantiatedPropertiesSeen = Set<Property>()
		for receivedProperty in parameters.lazilyInstantiatedReceivedProperties
			where lazilyInstantiatedPropertiesSeen.insert(receivedProperty.asUnwrappedProperty).inserted
		{
			lazilyInstantiatedPropertiesToBind.append(receivedProperty.asUnwrappedProperty)
		}
		let onlyIfAvailableOverrides = parameterNames.onlyIfAvailableOverrides
		let lazilyInstantiatedBindingNames = Self.namesApart(
			preferredNames: lazilyInstantiatedPropertiesToBind.map { lazilyInstantiatedProperty in
				"\(lazilyInstantiatedProperty.label)_\(lazilyInstantiatedProperty.propertyType.isSendable ? "sendableLazilyInstantiated" : "lazilyInstantiated")".spelledAsJoinedIdentifier
			},
			typeDescriptions: lazilyInstantiatedPropertiesToBind.map(\.asValidatedForDependencyCycles.typeDescription),
			namesInScope: Set(parameterNames.otherFlatLabels + parameters.flatReceivedProperties.map(\.label))
				.union(parameterNames.flatReceivedNames)
				.union(parameters.flatUncoveredParameters.map(\.label))
				.union(onlyIfAvailableOverrides.map(\.name))
				.union(parameterNames.treeBindingNames)
				.union(parameterNames.namesDeclaredInBuilderFunctions),
			reservedNames: [],
		)
		var lazilyInstantiatedBindingNameByProperty = [Property: String]()
		for (lazilyInstantiatedProperty, bindingName) in zip(lazilyInstantiatedPropertiesToBind, lazilyInstantiatedBindingNames) {
			lazilyInstantiatedBindingNameByProperty[lazilyInstantiatedProperty] = bindingName
		}
		// A wrapper a public mock takes as a parameter is that parameter, which binds nothing apart.
		if !parameters.publicMockWrapperParameterByInstance.isEmpty {
			var parameterNameByInstance = [Property: String]()
			for (property, name) in zip(parameters.flatReceivedProperties, parameterNames.flatReceivedNames) {
				parameterNameByInstance[property] = name
			}
			for override in onlyIfAvailableOverrides {
				parameterNameByInstance[override.receivedProperty] = override.name
			}
			for (instance, wrapper) in parameters.publicMockWrapperParameterByInstance {
				lazilyInstantiatedBindingNameByProperty[wrapper.asUnwrappedProperty] = parameterNameByInstance[instance]
			}
		}
		var lazilyInstantiatedBindingNameMap = [String: [TypeDescription: String]]()
		for receivedProperty in parameters.lazilyInstantiatedReceivedProperties {
			lazilyInstantiatedBindingNameMap[receivedProperty.label, default: [:]][receivedProperty.typeDescription] = lazilyInstantiatedBindingNameByProperty[receivedProperty.asUnwrappedProperty]
		}
		// A call of another module's public mock that takes the wrapper only if available is passed the wrapper a required
		// receive of the label makes the mock bind, as it reads that declaration (`NearestDeclarations.resolvingBinding(of:)`): the
		// call receives the optional form, which no parameter of this mock stands for.
		for receivedProperty in parameters.lazilyInstantiatedReceivedProperties where !receivedProperty.typeDescription.isOptional {
			let optionalType = TypeDescription.optional(receivedProperty.typeDescription)
			if lazilyInstantiatedBindingNameMap[receivedProperty.label]?[optionalType] == nil {
				lazilyInstantiatedBindingNameMap[receivedProperty.label]?[optionalType] = lazilyInstantiatedBindingNameByProperty[receivedProperty]
			}
		}

		// Sibling-disambig map renames local `let` bindings when the root's own
		// `.instantiated` dep label collides with a promoted sibling — the return
		// call must reference the renamed local.
		let treeProperties = parameters.treeNames.rootProperties
		var siblingDisambiguationMap = [String: [TypeDescription: String]]()
		for property in treeProperties {
			if let disambiguated = parameters.rootLabelMap[property.label]?[property.typeDescription], disambiguated != property.label {
				siblingDisambiguationMap[property.label, default: [:]][property.typeDescription] = disambiguated
			}
		}
		// The root's own aliases are bound in the same scope as the dependencies promoted
		// to the root and the `onlyIfAvailable` override bindings. Bind an alias whose label
		// one of those already binds under a name of its own, and pass that name to the root
		// and to the alias's receivers in the tree.
		let treePropertyNodeBindingNames = Set(treeProperties.map { property in
			siblingDisambiguationMap[property.label]?[property.typeDescription] ?? property.label
		})
		let rootBindingNames = treePropertyNodeBindingNames
			.union(onlyIfAvailableOverrides.map(\.name))
			.union(lazilyInstantiatedBindingNameMap.values.flatMap(\.values))
		return MockRootTopLevelNames(
			lazilyInstantiatedPropertiesToBind: lazilyInstantiatedPropertiesToBind,
			lazilyInstantiatedBindingNames: lazilyInstantiatedBindingNames,
			lazilyInstantiatedBindingNameMap: lazilyInstantiatedBindingNameMap,
			siblingDisambiguationMap: siblingDisambiguationMap,
			treePropertyNodeBindingNames: treePropertyNodeBindingNames,
			rootBindingNames: rootBindingNames,
			// An alias whose label a flat received parameter has would hide that parameter from the dependencies promoted
			// beside it, whose trees receive it: the alias does not provide the receive (`isProvidedByTree`), or the mock
			// would take no parameter for it – an optional alias beside a required non-optional receive, or an alias of
			// another type. That alias is bound under a name of its own too, so that `mock()` keeps its signature.
			namesAliasesAreBoundApartFrom: rootBindingNames.union(parameterNames.flatReceivedNames),
		)
	}

	/// The parameters this scope's `mock()` takes as a mock root. See `MockRootParameters`.
	/// - Parameter mockDefaults: The hand-written mock a flat parameter of each type defaults to.
	/// What the classification of a mock root's parameters (`mockRootParameters(instantiable:mockDefaults:treeNames:)`)
	/// reads of the mock's tree: the names it binds and declares, and the `@Instantiated` dependencies no node builds.
	struct MockTreeNames {
		/// An `@Instantiated` dependency of the mocked type or of a type of its tree that the mock cannot build.
		struct UncoveredDependency {
			/// The dependency, as the first type to instantiate it declares it.
			let dependency: Dependency
			/// Whether a builder function around a type passed it declares its label.
			let isHiddenWhereReferenced: Bool
			/// Whether a type built inside a `@Sendable` builder function instantiates it.
			let isInstantiatedInSendableFunction: Bool
			/// The types that create it: the mocked type, then the types of its tree depth first, each type's children in the
			/// order it declares them, each type once.
			let creatingTypes: [TypeDescription]
		}

		/// The properties of the property nodes at the root's level, in order.
		let rootProperties: [Property]
		/// The `@Instantiated` dependencies of the mocked type that the mock cannot build, in its declaration order.
		let mockedTypeUncoveredDependencies: [Dependency]
		/// The `@Instantiated` dependencies the mock cannot build, each once by property: the mocked type's, then each type's
		/// in the order a walk of the tree in generation order first meets them.
		let uncoveredDependencies: [UncoveredDependency]
		/// The labels of the dependencies of every node of the tree, which its builder functions declare.
		let namesDeclaredInBuilderFunctions: Set<String>
		/// The names of the builder functions of every node of the tree.
		let builderFunctionNames: Set<String>
		/// The properties the mocked type and the types of its tree instantiate only if available that nothing fulfills, each
		/// once, in the order a walk of the tree in generation order first meets them. One a type built inside a `@Sendable`
		/// builder function declares is left out: it is bound to `nil` there, since the function could not capture an override.
		var unavailableDependencyProperties = [Property]()
		/// The places inside the fills of the tree's calls of other modules' public mocks (`FillPlace`), in the order the calls
		/// are generated, each a place of a builder `mock()` takes. The query and a public mock's promotion read a tree that
		/// holds no internal mock's call, so their names leave these four empty (`treeNames(of:readsFills:)`).
		var fillPlaces = [FillPlace]()
		/// The labels the types of those fills' trees declare.
		var namesDeclaredInFills = Set<String>()
		/// The calls of other modules' public mocks that fill builders, at the root's level or inside fills (`FilledCall`).
		var filledCalls = [FilledCall]()
		/// The families those calls fill places of, where the names are read from the root's world, which holds no
		/// generator for `filledCalls` to name (`MockTreeNamesFromWorld`); `nil` where they are read from the tree.
		var filledFamiliesOfWorld: [FilledFamily]?
		/// The builders the driver made once for the root's one filled call, where the module's roots share it and
		/// `filledFamiliesOfWorld` is its list (`SharedFilledCallBuilders`); `nil` otherwise.
		var sharedFilledCallBuilders: SharedFilledCallBuilders?
		/// The family of each builder the tree's calls pass up, by the property each call's leaf receives it as.
		var passedUpBuilderFamilies = [Property: MockLowering.PassedUpBuilderFamily]()
		/// Every node of the tree that builds a type, a node that closes a cycle included, each before its children, depth
		/// first in generation order.
		var propertyNodes = [PropertyNode]()
		/// The properties the sites of holes at the root's level bind, in generation order.
		var rootHoleSiteProperties = [Property]()

		/// A node of the mock's tree that builds a type: what it builds, and where it is in the tree.
		struct PropertyNode {
			/// The index in `propertyNodes` of the node whose type declares this node's property, or `nil` for a node at the
			/// root's level.
			let parentIndex: Int?
			let property: Property
			/// The declaration the node builds its type from.
			let instantiable: Instantiable
			let erasedToConcreteExistential: Bool
			/// Whether the node closes a cycle, so it builds nothing beneath it.
			let isPropertyCycle: Bool
			/// The node's generator.
			let generator: ScopeGenerator
			/// Whether the node is built inside a `@Sendable` builder function: its own, or one around it.
			let isInsideSendableFunction: Bool

			/// Whether the node builds its type with the type's hand-written mock: where the mock returns the type the
			/// property builds, as `MockConstruction` decides it.
			var usesMockInitializer: Bool {
				instantiable.mockReturnTypeIsCompatible(withPropertyType: property.typeDescription.asInstantiatedType)
			}
		}
	}

	/// The parameters of the mock of `instantiable`, classified from what its root receives and declares (`inputs`) and from
	/// `treeNames`: the one classification, which a mock root's generator and its world both fill the inputs of.
	static func mockRootParameters(
		instantiable: Instantiable,
		mockDefaults: [TypeDescription: FlatParameterMockDefault],
		treeNames: MockTreeNames,
		inputs: MockRootParameterInputs,
	) -> MockRootParameters {
		let mockBuilders = inputs.mockBuilders
		let typesDeclaredEscaping = inputs.typesDeclaredEscaping
		let propertiesToDeclare = inputs.propertiesToDeclare
		let requiredReceivedProperties = inputs.requiredReceivedProperties
		let receivedOnlyByPublicMockCalls = inputs.receivedOnlyByPublicMockCalls
		// A public mock another module generated builds what its call does not pass, so `mock()` takes no parameter or
		// override for what every such call omits. It takes what the calls pass, as a receive only if available that
		// defaults to `nil`: a public mock as a parameter, so that its own callers can hand one instance down the chain, and
		// an internal mock as an override, as it takes its own tree's.
		let receivedOnlyByPublicMockCallsLeftOut = Self.receivedOnlyByPublicMockCallsLeftOut(
			receivedOnlyByPublicMockCalls: receivedOnlyByPublicMockCalls,
			passedByPublicMockCalls: inputs.passedByPublicMockCalls,
			labelsReadInsideSendableFunctions: inputs.passedByPublicMockCallLabelsReadInsideSendableFunctions,
		)
		// Each in the mocked type's own spelling where it receives the dependency, and otherwise in the most explicit of its
		// receivers' spellings in the tree, which the flat parameters and the `onlyIfAvailable` overrides and parameters declare.
		let receivedProperties = MockedTypeSpellings(of: instantiable, treeReceivedProperties: inputs.receivedProperties).spellings(of: inputs.receivedProperties.subtracting(receivedOnlyByPublicMockCallsLeftOut))
		let onlyIfAvailableUnwrappedReceivedProperties = receivedOnlyByPublicMockCalls.isEmpty
			? inputs.onlyIfAvailableUnwrappedReceivedProperties
			: inputs.onlyIfAvailableUnwrappedReceivedProperties.filter { property in
				receivedProperties.contains(property) || receivedProperties.contains(property.asOptionalProperty)
			}

		// 2. Identify flat parameters.

		// Forwarded dependencies → flat parameters on mock(). Defaults may be supplied
		// from the construction initializer or from a hand-written mock on the forwarded type.
		let forwardedDependencies = instantiable.dependencies
			.filter { $0.source == .forwarded }
			.sorted { $0.property < $1.property }

		// Root type's own non-dependency defaults (from init or customMock).
		let rootConstructionInitializer: Initializer? = if let mockInitializer = instantiable.mockInitializer {
			mockInitializer
		} else {
			instantiable.initializer
		}
		var rootDefaultParameters = [MockRootParameters.RootDefaultParameter]()
		// The parameters of `mock()` that keep their labels, which a binding of the root's tree would hide: the
		// forwarded parameters, which are passed on under their labels, and the default-valued ones, whose labels
		// are those of the construction initializer.
		var parametersKeepingTheirLabels = forwardedDependencies.map(\.property)
		for (argument, defaultExpression) in Self.defaultValuedMockParameterArguments(of: instantiable) {
			// A throwing `@autoclosure` is taken as one that does not throw, since the mock calls it where it builds the type,
			// outside any function that throws; its default throws nothing, or the parameter is left to it.
			let typeDescription = argument.typeDescription.autoclosureTakenWithoutThrowing
			rootDefaultParameters.append(MockRootParameters.RootDefaultParameter(
				label: argument.label,
				typeSource: typeDescription.asFunctionParameter.asSource,
				defaultExpression: defaultExpression,
				typeDescription: typeDescription.strippingEscaping,
			))
			parametersKeepingTheirLabels.append(Property(label: argument.label, typeDescription: argument.typeDescription))
		}
		// A forwarded parameter takes the default the construction gives the parameter of its label, else the hand-written
		// mock its type has.
		var constructionDefaults = [String: String]()
		for argument in rootConstructionInitializer?.arguments ?? [] {
			constructionDefaults[argument.innerLabel] = argument.defaultValueExpression
		}
		var forwardedParameterDefaults = [String: ForwardedParameterDefault]()
		for dependency in forwardedDependencies {
			if let constructionDefault = constructionDefaults[dependency.property.label] {
				forwardedParameterDefaults[dependency.property.label] = .constructionDefault(constructionDefault)
			} else if let mockDefault = mockDefaults[dependency.property.typeDescription] {
				forwardedParameterDefaults[dependency.property.label] = .handWrittenMock(mockDefault)
			}
		}

		// Non-instantiable received dependencies and uncovered @Instantiated dependencies → flat parameters.
		let treeProperties = treeNames.rootProperties
		let treePropertyLabels = Set(treeProperties.map(\.label))
		let forwardedPropertySet = instantiable.forwardedReceivableProperties
		/// Whether a property the mocked type forwards fulfills a receive of `property`. A forwarded
		/// `x: X` fulfills an `x: X?` too.
		func isFulfilledByForwardedProperty(_ property: Property) -> Bool {
			forwardedPropertySet.contains(property) || forwardedPropertySet.contains(property.asUnwrappedProperty)
		}

		// A tree node binds a non-optional value, even when it is promoted for a required `x: X?`.
		/// Whether the tree provides a received property, as a scope provides one to the scopes beneath it
		/// (`provides`). A promoted node also provides the non-optional form of its optional property: a
		/// mock builds it, so it binds a non-optional value even when it is promoted for a required `x: X?`.
		/// An `onlyIfAvailable` alias of an optional property binds an optional value, so it does not.
		func isProvidedByTree(_ property: Property) -> Bool {
			Self.provides(property, declaredProperties: propertiesToDeclare, forwardedProperties: [])
				|| (!property.typeDescription.isOptional
					&& treePropertyLabels.contains(property.label)
					&& treeProperties.contains { $0.label == property.label && $0.typeDescription == .optional(property.typeDescription) })
		}

		// The lazily instantiated dependencies the tree receives and the mock cannot build. The caller of
		// `mock()` passes the instance of such a dependency, exactly as for one received by value, and the
		// mock wraps it for the types that receive it as `LazilyInstantiated`. A node of another form under
		// the dependency's label, such as an `Instantiator` the mock builds, does not provide it. A node that
		// declares the instance does, though the wrapper cannot be made from it: the node is declared among the
		// tree's bindings, after the wrappers. The mock builds no node for the instance itself beside a received
		// wrapper, which it promotes instead, so that node is a wrapper of the other kind, such as a
		// `SendableLazilyInstantiated<X>` the tree requires beside an `onlyIfAvailable` `LazilyInstantiated<X>?`.
		// An instance the mocked type instantiates and the mock cannot build does provide it, and the wrapper is made
		// from it: `mock()` takes that instance as a parameter, which is in scope before any binding, so the dependency
		// and the wrapper are one instance, as when the mock builds the dependency as the wrapper. The instance of a
		// wrapper the mocked type instantiates and the mock cannot build provides only that wrapper: `mock()` takes the
		// wrapper, which makes no wrapper of the other kind, so the mock takes the instance as well, as it builds a
		// wrapper of the other kind beside a wrapper it builds.
		let mockedTypeUncoveredDependencies = treeNames.mockedTypeUncoveredDependencies
		let mockedTypeUncoveredProperties = Set(mockedTypeUncoveredDependencies.map(\.property))
		let mockedTypeUncoveredWrapperInstanceProperties = Set(mockedTypeUncoveredDependencies.compactMap(\.lazilyInstantiatedInstanceProperty))
		/// Whether the tree provides `property` to the receives the caller of `mock()` would otherwise pass it to by
		/// value: the instance a received wrapper is made from, or a received property itself.
		func isProvidedByTreeByValue(_ property: Property) -> Bool {
			isProvidedByTree(property) && !mockedTypeUncoveredWrapperInstanceProperties.contains(property.asUnwrappedProperty)
		}
		let lazilyInstantiatedReceivedProperties = receivedProperties
			.filter {
				$0.typeDescription.lazilyInstantiatedInstanceType != nil
					&& !isProvidedByTree($0)
					&& (!isProvidedByTreeByValue($0.asValidatedForDependencyCycles) || mockedTypeUncoveredProperties.contains($0.asValidatedForDependencyCycles.asUnwrappedProperty))
					&& !isFulfilledByForwardedProperty($0)
			}
			.sorted()
		// The instance of such a dependency can have the label and type of a property the mocked type forwards. The
		// forwarded value comes from outside the tree, so it is not that instance: `mock()` takes the instance as well,
		// under a name of its own, and a receive of the forwarded property is still passed the forwarded value. Each
		// such instance is keyed to the `LazilyInstantiated` it is named after.
		var lazilyInstantiatedPropertyByInstanceBesideForwardedProperty = [Property: Property]()
		for lazilyInstantiatedProperty in lazilyInstantiatedReceivedProperties.reversed()
			where isFulfilledByForwardedProperty(lazilyInstantiatedProperty.asValidatedForDependencyCycles)
		{
			lazilyInstantiatedPropertyByInstanceBesideForwardedProperty[lazilyInstantiatedProperty.asValidatedForDependencyCycles] = lazilyInstantiatedProperty.asUnwrappedProperty
		}
		let lazilyInstantiatedPropertiesBesideForwardedProperties = Set(lazilyInstantiatedPropertyByInstanceBesideForwardedProperty.values)
		// Received properties as the caller of `mock()` provides them: by value.
		let receivedParameterProperties: Set<Property>
		let onlyIfAvailableUnwrappedReceivedParameterProperties: Set<Property>
		if lazilyInstantiatedReceivedProperties.isEmpty {
			receivedParameterProperties = receivedProperties
			onlyIfAvailableUnwrappedReceivedParameterProperties = onlyIfAvailableUnwrappedReceivedProperties
		} else {
			// A `LazilyInstantiated` the mocked type forwards is passed on as it is, so it is not a parameter. The instance
			// of one beside a forwarded property is classified by its own receives, which may require it when every
			// receive of the forwarded property is only if available, or the other way around.
			func isBesideForwardedProperty(_ property: Property) -> Bool {
				lazilyInstantiatedPropertiesBesideForwardedProperties.contains(property.asUnwrappedProperty)
			}
			// A property received by value and the instance of a `LazilyInstantiated` received under its label are one
			// parameter, which `==` reads as one where the two spell a protocol apart, with and without `any`, so the form the
			// mock's order lists first, the one received by value, decides how the parameter is spelled, on every run.
			var receivedParameterPropertiesInMockOrder = Set<Property>()
			for receivedProperty in receivedProperties.sorted(by: { $0.precedesInMockOrder($1) })
				where !isFulfilledByForwardedProperty(receivedProperty) || isBesideForwardedProperty(receivedProperty)
			{
				receivedParameterPropertiesInMockOrder.insert(receivedProperty.asValidatedForDependencyCycles)
			}
			receivedParameterProperties = receivedParameterPropertiesInMockOrder
			// A dependency some receiver requires, as `LazilyInstantiated` or by value, is required.
			onlyIfAvailableUnwrappedReceivedParameterProperties = Set(onlyIfAvailableUnwrappedReceivedProperties.map(\.asValidatedForDependencyCycles))
				.subtracting(
					requiredReceivedProperties.lazy
						.filter { !isFulfilledByForwardedProperty($0) || isBesideForwardedProperty($0) }
						.map(\.asValidatedForDependencyCycles.asUnwrappedProperty),
				)
		}

		let receivedNonOptionalProperties = Set(
			receivedParameterProperties
				.filter { !$0.typeDescription.isOptional },
		)
		var flatReceivedProperties = [Property]()
		var onlyIfAvailableReceivedProperties = [Property]()
		for receivedProperty in receivedParameterProperties.sorted(by: { $0.precedesInMockOrder($1) }) {
			// A forwarded `x: X` fulfills an `x: X?` too, though not the instance of a `LazilyInstantiated` beside it.
			guard lazilyInstantiatedPropertyByInstanceBesideForwardedProperty[receivedProperty] != nil
				|| !forwardedPropertySet.contains(receivedProperty),
				!receivedProperty.typeDescription.isOptional
				|| (
					!receivedNonOptionalProperties.contains(receivedProperty.asUnwrappedProperty)
						&& (lazilyInstantiatedPropertyByInstanceBesideForwardedProperty[receivedProperty] != nil || !forwardedPropertySet.contains(receivedProperty.asUnwrappedProperty))
				)
			else { continue }
			// Optional, defaulting to `nil`, only when every receiver — directly or
			// through an alias, whose fulfilling property is non-optional — receives it
			// `onlyIfAvailable`. A property any receiver requires is a required parameter.
			// A receive of a property the tree provides is handed that node: the mock root's own
			// receive, or an alias's fulfilling property. A tree node with the label and another
			// type does not provide it: the receivers are handed a parameter or an override of
			// their own type, named apart from that node below. Nor does the instance of a wrapper the
			// mocked type instantiates and the mock cannot build provide a wrapper of the other kind.
			guard !isProvidedByTreeByValue(receivedProperty) else { continue }
			if onlyIfAvailableUnwrappedReceivedParameterProperties.contains(receivedProperty.asUnwrappedProperty) {
				onlyIfAvailableReceivedProperties.append(receivedProperty)
			} else {
				flatReceivedProperties.append(receivedProperty)
			}
		}
		// A property instantiated only if available that nothing fulfills takes an override too, which defaults to `nil`, the
		// value production binds. The type that declares it binds it from the override, so it reads no declaration above it.
		// A public mock takes a builder for it instead, as a seam does, which a module that calls the mock and sees a
		// declaration that fulfills the type fills at each place; one spelled as no hole can be stays `nil` there.
		var unavailableDependencyOverrideProperties = Set<Property>()
		for property in treeNames.unavailableDependencyProperties
			where instantiable.generateMock != .public
			&& !receivedParameterProperties.contains(property)
			&& !receivedParameterProperties.contains(property.asUnwrappedProperty)
			&& !isFulfilledByForwardedProperty(property)
		{
			unavailableDependencyOverrideProperties.insert(property)
			onlyIfAvailableReceivedProperties.append(property)
		}
		if !unavailableDependencyOverrideProperties.isEmpty {
			onlyIfAvailableReceivedProperties.sort(by: { $0.precedesInMockOrder($1) })
		}
		// A received dependency the mock cannot build defaults to the hand-written mock its type has, as a forwarded one does.
		var flatReceivedParameterMockDefaults = [Property: FlatParameterMockDefault]()
		for property in flatReceivedProperties {
			flatReceivedParameterMockDefaults[property] = mockDefaults[property.typeDescription]
		}

		var uncoveredDependencies = UncoveredDependencies()
		for uncovered in treeNames.uncoveredDependencies {
			uncoveredDependencies.add(uncovered.dependency, isHiddenWhereReferenced: uncovered.isHiddenWhereReferenced, isInstantiatedInSendableFunction: uncovered.isInstantiatedInSendableFunction)
		}

		// Every name the mock root's scope generates – a binding of the tree, a parameter, or an override
		// named apart, a lazily instantiated wrapper, or an alias renamed – is referenced inside the builder
		// functions beneath it, so it is named apart from the names those functions declare, too. A
		// declaration there of a name the root's scope generates would hide the root's binding from the code
		// in that function, which would then read the declaration instead.
		let namesDeclaredInBuilderFunctions = treeNames.namesDeclaredInBuilderFunctions
		// A promoted dependency whose label a parameter that keeps its label has is named apart from it, since
		// its binding would hide the parameter from the mocked type and from the receivers of the parameter.
		let rootLabelMap = Self.disambiguatePropertyLabels(
			forProperties: treeProperties,
			besideParametersKeepingTheirLabels: parametersKeepingTheirLabels,
			reservedNames: namesDeclaredInBuilderFunctions,
		)
		let treeBindingNames = Self.bindingNames(of: treeProperties, labels: treePropertyLabels, labelMap: rootLabelMap)

		// An uncovered dependency is a `mock()` parameter under its label, unless another uncovered dependency
		// has the label and another type, a forwarded or default-valued parameter has it, a binding of the
		// root's tree has it, the mocked type receives or aliases a dependency under it, which the mock binds
		// under its label, or a builder function around a type that is passed the dependency declares it,
		// which would hide the parameter there. Those are named apart, and each type that is passed one is
		// passed its name. A parameter or override for a dependency only the tree receives under its label is
		// the one renamed, below.
		let uncoveredDependencyNames = Self.namesApart(
			preferredNames: uncoveredDependencies.properties.map(\.label),
			typeDescriptions: uncoveredDependencies.properties.map(\.typeDescription),
			namesInScope: Set(forwardedDependencies.map(\.property.label))
				.union(rootDefaultParameters.map(\.label))
				.union(treeBindingNames)
				.union(instantiable.dependencies.lazy.compactMap { dependency in
					switch dependency.source {
					case .received, .aliased:
						dependency.property.label
					case .instantiated, .forwarded:
						nil
					}
				}),
			reservedNames: namesDeclaredInBuilderFunctions
				.union(flatReceivedProperties.map(\.label))
				.union(onlyIfAvailableReceivedProperties.map(\.label)),
			hiddenEntries: uncoveredDependencies.indicesHiddenWhereReferenced,
		)
		var creatingTypesByProperty = [Property: [TypeDescription]]()
		for uncovered in treeNames.uncoveredDependencies {
			creatingTypesByProperty[uncovered.dependency.property] = uncovered.creatingTypes
		}
		let uncoveredParameters = uncoveredDependencies.properties.indices.map { index in
			let property = uncoveredDependencies.properties[index]
			let isSendableAutoclosure = uncoveredDependencies.indicesInstantiatedInSendableFunction.contains(index)
			return MockRootParameters.UncoveredParameter(
				property: property,
				label: uncoveredDependencyNames[index],
				// A `@Sendable` autoclosure spells the value it returns, which `@escaping` cannot apply to.
				typeSource: !isSendableAutoclosure && typesDeclaredEscaping.contains(property.typeDescription)
					? property.typeDescription.asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping).asSource
					: uncoveredDependencies.typeSources[index],
				instantiatedType: uncoveredDependencies.instantiatedTypes[index],
				isSendableAutoclosure: isSendableAutoclosure,
				creatingTypes: creatingTypesByProperty[property] ?? [],
			)
		}
		// A type that generates its dependency tree takes, in its internal mock, a builder for each hole type and family, in
		// place of its places' parameters and of the builders its calls of other modules' public mocks pass up for it
		// (`SeamMockBuilder`). Every other internal mock takes one for each hole type and family its calls pass up. Every
		// internal mock also takes one for each hole type and family of the places inside the fills of its calls
		// (`FillPlace`), where its twin's fill calls the builder its seam takes. The query reads no module's public mocks, so
		// the tree it reads holds no call of one (`MockTreeNames.fillPlaces`).
		//
		// A deliberate gap from the production twin: an internal mock of a type that generates no dependency tree keeps a
		// flat parameter for each type its own tree instantiates that nothing fulfills, outside every fill, as for a seam it
		// builds itself whose hole nothing fills, where the twin takes the seam's builder: flat parameters are its API, and
		// its own tree passes one value per name. Inside a fill it takes a builder, as its twin does. The other site of the
		// gap is `fillPlaces(insideSendableFunction:)`.
		// An internal mock's override of a receive only if available that only the calls of other modules' public mocks in its
		// tree make is named apart from the builders and the flat received parameters, which keep their labels beside it
		// (`mockRootParameterNames(of:)`), so that taking the override renames no parameter of `mock()`.
		let onlyIfAvailableReceivedPropertiesOnlyPublicMockCallsReceive: Set<Property> = if instantiable.generateMock == .public || receivedOnlyByPublicMockCalls.isEmpty {
			[]
		} else {
			Self.onlyIfAvailableReceivedProperties(onlyIfAvailableReceivedProperties, receivedOnlyBy: receivedOnlyByPublicMockCalls)
		}
		let seamMockBuilderLabelsOfOtherParameters = Set(forwardedDependencies.map(\.property.label))
			.union(rootDefaultParameters.map(\.label))
			.union(onlyIfAvailableReceivedProperties.lazy.filter { !onlyIfAvailableReceivedPropertiesOnlyPublicMockCallsReceive.contains($0) }.map(\.label))
			.union(instantiable.generatesDependencyTree ? [] : uncoveredParameters.map(\.label))
			.union([ReservedName.mockOverridesParameterName])
		// The builders the driver made once for the root's one filled call are the root's where the root adds no builder of
		// its own and none of its names is one of their labels: every claim then gives the label the driver's gave, and no
		// builder is called by a name apart (`SharedFilledCallBuilders`).
		let sharedFilledCallBuilders: SharedFilledCallBuilders? = if instantiable.generateMock != .public,
		                                                             let shared = treeNames.sharedFilledCallBuilders,
		                                                             !instantiable.generatesDependencyTree || uncoveredParameters.isEmpty,
		                                                             treeNames.fillPlaces.isEmpty,
		                                                             flatReceivedProperties.allSatisfy({ treeNames.passedUpBuilderFamilies[$0] == nil && !shared.labels.contains($0.label) }),
		                                                             shared.labels.isDisjoint(with: seamMockBuilderLabelsOfOtherParameters),
		                                                             shared.labels.isDisjoint(with: treeBindingNames),
		                                                             shared.labels.isDisjoint(with: namesDeclaredInBuilderFunctions),
		                                                             shared.labels.isDisjoint(with: treeNames.namesDeclaredInFills)
		{
			shared
		} else {
			nil
		}
		let seamMockBuilders: [MockRootParameters.SeamMockBuilder] = if let sharedFilledCallBuilders {
			sharedFilledCallBuilders.builders
		} else if instantiable.generateMock != .public {
			Self.seamMockBuilders(
				of: instantiable.generatesDependencyTree ? uncoveredParameters : [],
				fillPlaces: treeNames.fillPlaces,
				passedUpBuilders: treeNames.passedUpBuilderFamilies,
				otherParameterLabels: seamMockBuilderLabelsOfOtherParameters,
				flatReceivedProperties: flatReceivedProperties,
				filledFamilies: treeNames.filledFamiliesOfWorld ?? Self.filledFamilies(of: treeNames.filledCalls),
				typesDeclaredEscaping: typesDeclaredEscaping,
				builderFunctionNames: treeNames.builderFunctionNames,
				// The fills' labels name the builders apart only where a fill calls one; a builder `mock()` takes optional is
				// read by the calls inside fills too, so its name is apart from them whatever the fills call.
				namesBoundInTheTree: treeBindingNames.union(namesDeclaredInBuilderFunctions).union(treeNames.fillPlaces.isEmpty ? [] : treeNames.namesDeclaredInFills),
				namesBoundInTheFills: treeNames.namesDeclaredInFills,
			)
		} else {
			[]
		}
		let passedUpPropertiesBuiltBySeamMockBuilders = Set(seamMockBuilders.flatMap(\.passedUpProperties))
		flatReceivedProperties.removeAll { passedUpPropertiesBuiltBySeamMockBuilders.contains($0) }
		let builtProperties = Set(seamMockBuilders.flatMap(\.places).map(\.property))
		let flatUncoveredParameters = uncoveredParameters.filter { !builtProperties.contains($0.property) }

		var parameters = MockRootParameters(
			treeNames: treeNames,
			rootLabelMap: rootLabelMap,
			forwardedDependencies: forwardedDependencies,
			forwardedParameterDefaults: forwardedParameterDefaults,
			rootConstructionInitializer: rootConstructionInitializer,
			rootDefaultParameters: rootDefaultParameters,
			flatReceivedProperties: flatReceivedProperties,
			flatReceivedParameterMockDefaults: flatReceivedParameterMockDefaults,
			onlyIfAvailableReceivedProperties: onlyIfAvailableReceivedProperties,
			unavailableDependencyOverrideProperties: unavailableDependencyOverrideProperties,
			onlyIfAvailableReceivedPropertiesOnlyPublicMockCallsReceive: onlyIfAvailableReceivedPropertiesOnlyPublicMockCallsReceive,
			flatUncoveredParameters: flatUncoveredParameters,
			uncoveredParameters: uncoveredParameters,
			seamMockBuilders: seamMockBuilders,
			lazilyInstantiatedReceivedProperties: lazilyInstantiatedReceivedProperties,
			lazilyInstantiatedPropertyByInstanceBesideForwardedProperty: lazilyInstantiatedPropertyByInstanceBesideForwardedProperty,
			publicMockWrapperParameterByInstance: instantiable.generateMock == .public
				? Self.publicMockWrapperParameters(
					replacing: flatReceivedProperties + onlyIfAvailableReceivedProperties,
					lazilyInstantiatedReceivedProperties: lazilyInstantiatedReceivedProperties,
					besideForwardedProperties: lazilyInstantiatedPropertiesBesideForwardedProperties,
					receivedProperties: receivedProperties,
				)
				: [:],
			receivedOnlyByPublicMockCallsLeftOut: receivedOnlyByPublicMockCallsLeftOut,
			typesDeclaredEscaping: typesDeclaredEscaping,
			mockBuilders: mockBuilders,
		)
		parameters.filledCallBuildersByFamilyOfSharedCall = sharedFilledCallBuilders?.buildersByFamily
		return parameters
	}

	/// The wrapper a public mock takes in place of each of `parameters`, the received values it takes, that is the
	/// instance of a `LazilyInstantiated` or `SendableLazilyInstantiated` its tree receives, keyed by the parameter. A
	/// public mock takes such a value as the wrapper, as the type's initializer takes it, optional where the parameter
	/// is, so a caller hands its own wrapper and nothing builds the value before the tree reads it, as in production.
	///
	/// A type of the tree that receives the value by value reads the wrapper's instance where it is built
	/// (`instancesReadThroughPublicMockWrapperParameters(of:mockDefaults:)`), which only a wrapper the mock requires offers.
	///
	/// A deliberate gap from that rule, documented in `public-mock-builders.md`: the mock still takes the instance, and
	/// wraps it, where its tree receives the value in both wrapper kinds, which no one parameter holds; where the mock
	/// names the instance apart beside a forwarded property of its label; and where its tree receives the value only if
	/// available and also by value, since an optional wrapper offers no instance.
	static func publicMockWrapperParameters(
		replacing parameters: [Property],
		lazilyInstantiatedReceivedProperties: [Property],
		besideForwardedProperties: Set<Property>,
		receivedProperties: Set<Property>,
	) -> [Property: Property] {
		guard !lazilyInstantiatedReceivedProperties.isEmpty else { return [:] }
		var wrappersByInstance = [Property: Set<Property>]()
		for wrapper in lazilyInstantiatedReceivedProperties where !besideForwardedProperties.contains(wrapper.asUnwrappedProperty) {
			wrappersByInstance[wrapper.asValidatedForDependencyCycles.asUnwrappedProperty, default: []].insert(wrapper.asUnwrappedProperty)
		}
		var wrapperByParameter = [Property: Property]()
		for parameter in parameters {
			let instance = parameter.asUnwrappedProperty
			guard let wrappers = wrappersByInstance[instance],
			      wrappers.count == 1,
			      let wrapper = wrappers.first
			else { continue }
			if parameter.typeDescription.isOptional {
				guard !receivedProperties.contains(instance), !receivedProperties.contains(instance.asOptionalProperty) else { continue }
				wrapperByParameter[parameter] = wrapper.asOptionalProperty
			} else {
				wrapperByParameter[parameter] = wrapper
			}
		}
		return wrapperByParameter
	}

	/// The values of `parameters`, a public mock's, taken as a wrapper (`publicMockWrapperParameters(…)`) that its tree,
	/// which receives `receivedProperties`, also receives by value, and so reads as the wrapper's instance.
	static func instancesReadThroughPublicMockWrapperParameters(of parameters: MockRootParameters, receivedProperties: Set<Property>) -> Set<Property> {
		Set(parameters.publicMockWrapperParameterByInstance.keys.filter { instance in
			receivedProperties.contains(instance) || receivedProperties.contains(instance.asOptionalProperty)
		})
	}

	/// The builders an internal mock takes: for `uncoveredParameters`, the `@Instantiated` dependencies the tree of a type
	/// that generates its dependency tree cannot build, one per hole type and family, as the type's readable initializer
	/// takes them, and one per hole type and family that the tree's calls of other modules' public mocks pass up, as the
	/// readable initializer of the mock's production tree takes it, in label order. A place built inside a `@Sendable`
	/// function, or held in a `Sendable` wrapper, is the `@Sendable` family's. `mock()` lists them among its flat received
	/// parameters by label. A builder a call of another module's public mock passes up (`passedUpBuilders`) is the mock's
	/// builder of its hole type and family, and no parameter of its own (`passedUpProperties`), in whatever form the call
	/// passes it up, so the mock takes one builder per hole type and family, as its twin does, and a second call never
	/// renames the first's builder. Where the forms differ, the builder takes the type the twin takes (`parameterType(of:)`
	/// below), and a call whose form takes a value the builder does not is handed an adapter (`SeamMockBuilder.adapters`).
	///
	/// A builder is labeled from what it builds alone, as a seam's builder is (`DependencyTreeGenerator.stems(of:)`), with
	/// `_` appended while another parameter of `mock()` has the label (`otherParameterLabels`, and the flat received
	/// properties it is not). The body calls it by its label, unless a name the tree binds at any level has it
	/// (`namesBoundInTheTree`): then by a name of its own apart from every builder function of the tree, which `mock()`
	/// binds first.
	///
	/// The places inside the fills of the tree's calls (`fillPlaces`) join the families of the type's own places, so one
	/// builder serves every place of a hole type and family, and add families of their own.
	/// - Parameter passedUpBuilders: The family of each builder the calls pass up, by the property each call's leaf receives
	///   it as, with whether a `@Sendable` builder function captures it, which `mock()` takes `@Sendable`.
	static func seamMockBuilders(
		of uncoveredParameters: [MockRootParameters.UncoveredParameter],
		fillPlaces: [FillPlace],
		passedUpBuilders: [Property: MockLowering.PassedUpBuilderFamily],
		otherParameterLabels: Set<String>,
		flatReceivedProperties: [Property],
		filledFamilies: [FilledFamily],
		typesDeclaredEscaping: Set<TypeDescription>,
		builderFunctionNames: Set<String>,
		namesBoundInTheTree: Set<String>,
		namesBoundInTheFills: Set<String>,
	) -> [MockRootParameters.SeamMockBuilder] {
		var placesByFamily = [MockRootParameters.SeamMockBuilder.Family: [MockRootParameters.UncoveredParameter]]()
		var familiesInOrder = [MockRootParameters.SeamMockBuilder.Family]()
		for uncovered in uncoveredParameters {
			let family = MockRootParameters.SeamMockBuilder.Family(
				holeType: SeamSignature.HoleType(instantiatedType: uncovered.instantiatedType.spelledCanonically, builtType: uncovered.property.typeDescription.builtTypeOfWrapper.spelledCanonically),
				isSendable: uncovered.isSendableAutoclosure || uncovered.property.propertyType.isSendable,
			)
			if placesByFamily[family] == nil {
				familiesInOrder.append(family)
			}
			placesByFamily[family, default: []].append(uncovered)
		}
		var fillPlacesByFamily = [MockRootParameters.SeamMockBuilder.Family: [FillPlace]]()
		for fillPlace in fillPlaces {
			let family = MockRootParameters.SeamMockBuilder.Family(of: fillPlace)
			if placesByFamily[family] == nil, fillPlacesByFamily[family] == nil {
				familiesInOrder.append(family)
			}
			fillPlacesByFamily[family, default: []].append(fillPlace)
		}
		// The type a builder the calls pass up is taken as: `@Sendable` where a `@Sendable` builder function captures it, an
		// instantiator's `Builder` through its `Sendable` twin (`TypeDescription.asSendableBuilder`).
		func passedUpType(of property: Property) -> TypeDescription {
			passedUpBuilders[property]?.isCapturedBySendableFunction == true && !property.typeDescription.isSendableFunction ? property.typeDescription.asSendableBuilder : property.typeDescription
		}
		// Every builder the calls pass up joins the builder of its family, in the order of the flat received properties, which
		// is a sorted order; a family the mock builds no place of is a builder of its own, after those it builds places of.
		var passedUpPropertiesByFamily = [MockRootParameters.SeamMockBuilder.Family: [Property]]()
		for property in flatReceivedProperties {
			guard let family = passedUpBuilders[property]?.family else { continue }
			if placesByFamily[family] == nil, fillPlacesByFamily[family] == nil, passedUpPropertiesByFamily[family] == nil {
				familiesInOrder.append(family)
			}
			passedUpPropertiesByFamily[family, default: []].append(property)
		}
		// Each builder a call fills places of joins the builder of its family where the mock takes one; every other family is a
		// builder `mock()` takes optional, which replaces the calls' fills of its places where it is passed.
		guard !familiesInOrder.isEmpty || !filledFamilies.isEmpty else { return [] }
		GenerationWork.record(filledFamilies.count, by: .makingBuildersOfFilledFamilies)
		let requiredFamilies = Set(familiesInOrder)
		let optionalFamilies = filledFamilies.filter { !requiredFamilies.contains($0.family) }
		var holeTypes = [SeamSignature.HoleType]()
		for family in familiesInOrder where !holeTypes.contains(family.holeType) {
			holeTypes.append(family.holeType)
		}
		let stems = DependencyTreeGenerator.stems(of: holeTypes)
		let optionalStems = Self.stemsOfOptionalBuilders(
			of: optionalFamilies.map { ($0.family.holeType, $0.receivedProperty) },
			besideOwnHoleTypes: familiesInOrder.filter { passedUpPropertiesByFamily[$0] == nil }.map(\.holeType),
			passedUpHoleTypes: familiesInOrder.compactMap { family in passedUpPropertiesByFamily[family]?.first.map { (family.holeType, $0) } },
			requiredStems: stems,
		)
		// The type a family's builder is taken as: where its own places and the calls take it in one type, that type, and
		// where they take it in other forms of a builder that forwards one value – a plain place's builder beside an
		// `Instantiator`'s of a type that conforms to `Instantiable` by hand, which forwards its `ForwardedProperties` – the
		// type the twin takes, the form of its own places and of every place the calls pass up together. Calls whose places
		// forward different values are an error the mock root reports first
		// (`DependencyTreeGenerator.placesForwardingOtherValuesErrors`). A builder taken as a `@Sendable` builder function
		// captures it is of the `@Sendable` family and taken `@Sendable` (`passedUpType(of:)`), so it is one builder with the
		// `@Sendable` builder of its hole type, as an internal mock's own places of a hole type built both directly and inside
		// a `@Sendable` function share one `@Sendable` builder, where a seam's initializer takes a builder of each family.
		func parameterType(of family: MockRootParameters.SeamMockBuilder.Family) -> TypeDescription {
			let ownPlaceProperties = placesByFamily[family, default: []].map(\.property) + fillPlacesByFamily[family, default: []].map(\.dependency.property)
			let propertiesPassedUp = passedUpPropertiesByFamily[family, default: []]
			let agreedType = if ownPlaceProperties.isEmpty, let firstPassedUp = propertiesPassedUp.first {
				passedUpType(of: firstPassedUp).asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping)
			} else {
				MockRootParameters.SeamMockBuilder.parameterType(ofPlaceProperties: ownPlaceProperties, in: family)
			}
			guard propertiesPassedUp.contains(where: { passedUpType(of: $0).strippingEscaping.asSource != agreedType.strippingEscaping.asSource }) else { return agreedType }
			return MockRootParameters.SeamMockBuilder.parameterType(
				ofPlaceProperties: ownPlaceProperties + propertiesPassedUp.flatMap { passedUpBuilders[$0]?.placeProperties ?? [] },
				in: family,
			)
		}
		let passedUpProperties = Set(passedUpPropertiesByFamily.values.flatMap(\.self))
		var labels = GeneratedNameAllocator(reserving: otherParameterLabels.union(flatReceivedProperties.filter { !passedUpProperties.contains($0) }.map(\.label)))
		var builders = familiesInOrder.map { family in
			let stem = stems[family.holeType, default: ""]
			let label = labels.claim(family.isSendable ? DependencyTreeGenerator.sendableBuilderLabel(ofStem: stem) : DependencyTreeGenerator.plainBuilderLabel(ofStem: stem))
			var builder = MockRootParameters.SeamMockBuilder(label: label, internalName: label, family: family, places: placesByFamily[family, default: []], fillPlaces: fillPlacesByFamily[family, default: []], passedUpProperties: passedUpPropertiesByFamily[family, default: []], parameterType: parameterType(of: family))
			builder.filledCallBuilders = filledFamilies.first { $0.family == family }?.callBuilders ?? []
			return builder
		}
		// The optional builders claim their labels after every builder `mock()` took before, so none of those labels moves.
		for filled in optionalFamilies {
			let stem = optionalStems[filled.family.holeType, default: ""]
			let label = labels.claim(filled.family.isSendable ? DependencyTreeGenerator.sendableBuilderLabel(ofStem: stem) : DependencyTreeGenerator.plainBuilderLabel(ofStem: stem))
			var builder = MockRootParameters.SeamMockBuilder(label: label, internalName: label, family: filled.family, places: [], fillPlaces: [], passedUpProperties: [], parameterType: MockRootParameters.SeamMockBuilder.parameterType(ofPlaceProperties: filled.placeProperties, in: filled.family))
			builder.filledCallBuilders = filled.callBuilders
			builder.isOptional = true
			builders.append(builder)
		}
		builders.sort { $0.label < $1.label }
		// A builder whose label a name of the tree has is called by a name apart from every builder function of the tree.
		let namesBoundInTheTreeAndFills = namesBoundInTheTree.union(namesBoundInTheFills)
		var names = GeneratedNameAllocator(reserving: builderFunctionNames.union(namesBoundInTheTreeAndFills))
		for index in builders.indices where (builders[index].filledCallBuilders.isEmpty ? namesBoundInTheTree : namesBoundInTheTreeAndFills).contains(builders[index].label) {
			builders[index].internalName = names.claim(functionName(toBuildPropertyNamed: builders[index].label))
		}
		// A call that passes a builder up in a form that takes a value, where the builder takes nothing, is handed an adapter,
		// named apart from the builders, the tree's builder functions and the locals `mock()` binds for its parameters.
		names.reserve(otherParameterLabels.union(flatReceivedProperties.map(\.label)).map { functionName(toBuildPropertyNamed: $0) })
		// Whether a builder of `builderType` takes a value: a wrapper's `Builder`, where a builder that takes nothing is a
		// function type.
		func takesValue(_ builderType: TypeDescription) -> Bool {
			if case .nested = builderType.strippingEscaping {
				true
			} else {
				false
			}
		}
		for index in builders.indices where !takesValue(builders[index].parameterType) {
			for property in builders[index].passedUpProperties where takesValue(passedUpType(of: property)) {
				builders[index].adapters.append(.init(
					property: property,
					name: names.claim(functionName(toBuildPropertyNamed: builders[index].label)),
					typeDescription: passedUpType(of: property).strippingEscaping,
				))
			}
		}
		return builders
	}

	/// The stems of the hole types of the builders `mock()` takes optional, each with the property a call would receive its
	/// builder as, in sorted order: from one pass over every hole type of the mock's builders, in the order a lifted gate's
	/// mock would read them (its own and its fills' places, then what its calls pass up in the sorted order of the properties
	/// they are received as), unless that pass would rename one of `requiredStems`, those of the builders the mock takes
	/// required, which then keep theirs while the optional builders' hole types take stems from a pass over themselves
	/// alone.
	static func stemsOfOptionalBuilders(
		of optionalHoleTypes: [(holeType: SeamSignature.HoleType, receivedProperty: Property)],
		besideOwnHoleTypes ownHoleTypes: [SeamSignature.HoleType],
		passedUpHoleTypes: [(holeType: SeamSignature.HoleType, receivedProperty: Property)],
		requiredStems: [SeamSignature.HoleType: String],
	) -> [SeamSignature.HoleType: String] {
		guard !optionalHoleTypes.isEmpty else { return [:] }
		var unionHoleTypes = [SeamSignature.HoleType]()
		for holeType in ownHoleTypes + (passedUpHoleTypes + optionalHoleTypes).sorted(by: { $0.receivedProperty < $1.receivedProperty }).map(\.holeType) where !unionHoleTypes.contains(holeType) {
			unionHoleTypes.append(holeType)
		}
		let unionStems = DependencyTreeGenerator.stems(of: unionHoleTypes)
		if requiredStems.allSatisfy({ unionStems[$0.key] == $0.value }) {
			return unionStems
		} else {
			var optionalOnly = [SeamSignature.HoleType]()
			for (holeType, _) in optionalHoleTypes where !optionalOnly.contains(holeType) {
				optionalOnly.append(holeType)
			}
			return DependencyTreeGenerator.stems(of: optionalOnly)
		}
	}

	// MARK: Mock scope context

	// MARK: MockConstruction

	// MARK: Mock configuration

	/// The nested configuration struct name (used in struct definitions).
	static let mockConfigurationStructName = "SafeDIMockConfiguration"

	/// Whether this argument is a non-dependency defaulted parameter that the
	/// mock call site elides: a `_`-labeled one, or a throwing `@autoclosure`
	/// whose default throws (`Initializer.Argument.isLeftToItsDefault`). Elided parameters are
	/// filled in by Swift's default-argument thunk in the callee's
	/// declaration context, which preserves `Self`-binding and unqualified
	/// name lookup inside the default expression. Dependency parameters
	/// (even when shaped `_ dep: Dep = …`) are never elided — the override
	/// flow must thread the resolved binding through to the callee.
	/// `validateUnlabeledDefaultShape` on the macro rejects the shapes
	/// where eliding would produce an uncallable signature (non-trailing
	/// `_`-labeled default).
	static func isElidedInCallSite(_ argument: Initializer.Argument, dependencyInnerLabels: Set<String>) -> Bool {
		argument.isLeftToItsDefault
			&& !dependencyInnerLabels.contains(argument.innerLabel)
	}

	/// The `@Instantiated` dependencies of a mock's types that the mock cannot build, which `mock()` takes as
	/// parameters, one for each label and type, in the order they are found.
	private struct UncoveredDependencies {
		private(set) var properties = [Property]()
		/// The type each parameter is spelled with.
		private(set) var typeSources = [String]()
		/// The type each dependency instantiates, which no `@Instantiable` declaration fulfills.
		private(set) var instantiatedTypes = [TypeDescription]()
		/// Each dependency.
		private(set) var dependencies = [Dependency]()
		/// The indices of the dependencies whose label a builder function around a type passed them declares.
		private(set) var indicesHiddenWhereReferenced = Set<Int>()
		/// The indices of the dependencies that a type built inside a `@Sendable` builder function instantiates
		/// (`MockRootParameters.UncoveredParameter.isSendableAutoclosure`).
		private(set) var indicesInstantiatedInSendableFunction = Set<Int>()

		/// Adds a dependency the lowering's walk lists once, having merged every type that creates it
		/// (`MockTreeNames.uncoveredDependencies`), so no dependency is added twice.
		mutating func add(_ dependency: Dependency, isHiddenWhereReferenced: Bool, isInstantiatedInSendableFunction: Bool) {
			let property = dependency.property
			let index = properties.count
			properties.append(property)
			// Route through `asFunctionParameter` so closure types surface
			// as `@escaping` — matching the `rootDefaultParameters` and
			// flat-received emission conventions. Idempotent for non-closures.
			typeSources.append(property.propertyType.isConstant
				? property.typeDescription.asInstantiatedTypeSpelledAsDeclared.asFunctionParameter.asSource
				: property.typeDescription.asFunctionParameter.asSource)
			instantiatedTypes.append(dependency.asInstantiatedType)
			dependencies.append(dependency)
			if isHiddenWhereReferenced {
				indicesHiddenWhereReferenced.insert(index)
			}
			if isInstantiatedInSendableFunction {
				indicesInstantiatedInSendableFunction.insert(index)
			}
		}
	}

	// MARK: Mock Parameter Naming

	/// Computes disambiguated property labels for the properties of a list of nodes at the same scope level.
	/// Nodes that share a `propertyLabel` are named by `identifierSafeNames`, preferring the
	/// type each node builds and falling back to its property type: a mock root that declares
	/// `x: X` itself can also be given a promoted `x: Instantiator<X>` or `x: LazilyInstantiated<X>`,
	/// and each needs its own name. A disambiguated label is never one of `reservedNames`.
	/// - Parameter parametersKeepingTheirLabels: The parameters of the function whose body binds `nodes` that
	///   keep their labels, which a node's binding would hide: a mock root's `@Forwarded` and default-valued
	///   parameters. A node that shares a label with one is named apart from it, as from a sibling: a mocked
	///   type that forwards `x: X` while a dependency it receives requires `x: Instantiator<X>` gets the entry
	///   `x_Instantiator__X`.
	/// Returns a dictionary mapping each node's label and property type to its disambiguated label.
	static func disambiguatePropertyLabels(
		forProperties nodes: [Property],
		besideParametersKeepingTheirLabels parametersKeepingTheirLabels: [Property] = [],
		reservedNames: Set<String> = [],
	) -> [String: [TypeDescription: String]] {
		let labels = nodes.map(\.label)
		let parameterLabels = Set(parametersKeepingTheirLabels.map(\.label))
		let collidingLabels = collidingLabels(in: labels).union(parameterLabels.intersection(labels))
		let collidingNodes = nodes.filter { collidingLabels.contains($0.label) }
		let collidingNames = identifierSafeNames(
			for: collidingNodes.map {
				let instantiatedTypeDescription = $0.typeDescription.asInstantiatedType
				return (
					label: $0.label,
					suffixTypes: [instantiatedTypeDescription.simplified, instantiatedTypeDescription, $0.typeDescription],
				)
			},
			besideEntriesKeepingTheirNames: parametersKeepingTheirLabels.compactMap { parameter in
				guard collidingLabels.contains(parameter.label) else { return nil }
				let instantiatedTypeDescription = parameter.typeDescription.asInstantiatedType
				return (
					label: parameter.label,
					suffixTypes: [instantiatedTypeDescription.simplified, instantiatedTypeDescription, parameter.typeDescription],
				)
			},
			// Labels that don't need disambiguation stay as they are, and so do the parameters' labels.
			reservedNames: Set(labels).subtracting(collidingLabels).union(parameterLabels).union(reservedNames),
		)
		var result = [String: [TypeDescription: String]]()
		for node in nodes where !collidingLabels.contains(node.label) {
			result[node.label, default: [:]][node.typeDescription] = node.label
		}
		for (node, name) in zip(collidingNodes, collidingNames) {
			result[node.label, default: [:]][node.typeDescription] = name
		}
		return result
	}

	/// The names `properties`, the property children of one scope whose labels are `labels`, are bound to:
	/// each property’s label, disambiguated as `labelMap`, from `disambiguatePropertyLabels`, names it when
	/// siblings or a parameter that keeps its label share it.
	static func bindingNames(
		of properties: [Property],
		labels: Set<String>,
		labelMap: [String: [TypeDescription: String]],
	) -> Set<String> {
		guard labels.count < properties.count
			|| labelMap.contains(where: { label, namesByTypeDescription in namesByTypeDescription.values.contains { $0 != label } })
		else { return labels }
		return Set(properties.map { labelMap[$0.label]?[$0.typeDescription] ?? $0.label })
	}

	/// The overrides of a mock root's `onlyIfAvailable` received properties, one per property, in the
	/// order of `receivedProperties`, each named for its `SafeDIOverrides` field and its `mock()` binding.
	///
	/// An override is named by its label, unless the label is one of `namesInMockScope` – a `mock()`
	/// parameter the binding would hide, or a binding of the root's tree it would redeclare – or another
	/// override has the same label. Those overrides are named apart by `identifierSafeNames`, as sibling
	/// entries are: by the label followed by the type of the field, never taking a name in
	/// `namesInMockScope`, in `reservedNames`, or that another override is named by. Every input is a label
	/// or a type of the mock root's scope, in an order fixed by them, so the names depend only on what the
	/// declarations say.
	/// - Parameter lazilyInstantiatedPropertyByInstance: The `LazilyInstantiated` a property is the instance of, when
	///   the override is named after it rather than after its own type.
	// D1 lane hook (lane D): the lowering names the overrides and parameters of `mock()` apart as the emitter does.
	static func onlyIfAvailableOverrides(
		for receivedProperties: [Property],
		namedAfter lazilyInstantiatedPropertyByInstance: [Property: Property],
		namesInMockScope: Set<String>,
		reservedNames: Set<String>,
	) -> [OnlyIfAvailableOverride] {
		let typeDescriptions = receivedProperties.map { property in
			property.typeDescription.isOptional ? property.typeDescription : .optional(property.typeDescription)
		}
		let names = namesApart(
			preferredNames: receivedProperties.map(\.label),
			typeDescriptions: receivedProperties.indices.map { index in
				lazilyInstantiatedPropertyByInstance[receivedProperties[index]].map { .optional($0.typeDescription) } ?? typeDescriptions[index]
			},
			namesInScope: namesInMockScope,
			reservedNames: reservedNames,
		)
		return receivedProperties.indices.map { index in
			OnlyIfAvailableOverride(
				receivedProperty: receivedProperties[index],
				typeDescription: typeDescriptions[index],
				name: names[index],
			)
		}
	}

	/// The names of entries bound in one scope, in the order of `preferredNames`: each entry's preferred name,
	/// unless another entry prefers it too, it is one of `namesInScope`, or the entry is in `hiddenEntries`, whose
	/// preferred name a declaration hides where the entry is referenced. Those entries are named apart by
	/// `identifierSafeNames`: by the preferred name followed by the entry's type in `typeDescriptions`, never
	/// taking a name in `namesInScope`, in `reservedNames`, or that another entry prefers or is named by.
	// D1 lane hook (lane D): the lowering names the parameters of `mock()` apart as the emitter does.
	static func namesApart(
		preferredNames: [String],
		typeDescriptions: [TypeDescription],
		namesInScope: Set<String>,
		reservedNames: Set<String>,
		hiddenEntries: Set<Int> = [],
	) -> [String] {
		let collidingNames = collidingLabels(in: preferredNames).union(namesInScope.intersection(preferredNames))
		guard !collidingNames.isEmpty || !hiddenEntries.isEmpty else { return preferredNames }
		let collidingIndices = preferredNames.indices.filter { collidingNames.contains(preferredNames[$0]) || hiddenEntries.contains($0) }
		let disambiguatedNames = identifierSafeNames(
			for: collidingIndices.map { index in
				(label: preferredNames[index], suffixTypes: [typeDescriptions[index].simplified, typeDescriptions[index]])
			},
			reservedNames: namesInScope.union(reservedNames).union(preferredNames),
		)
		var names = preferredNames
		for (index, name) in zip(collidingIndices, disambiguatedNames) {
			names[index] = name
		}
		return names
	}

	/// The labels that appear more than once in `labels`.
	private static func collidingLabels(in labels: [String]) -> Set<String> {
		var seenLabels = Set<String>()
		var collidingLabels = Set<String>()
		for label in labels where !seenLabels.insert(label).inserted {
			collidingLabels.insert(label)
		}
		return collidingLabels
	}

	/// Returns the disambiguated property label for a node, given a disambiguation map.
	static func disambiguatedLabel(
		for property: Property,
		labelMap: [String: [TypeDescription: String]],
	) -> String {
		// safedi-source-rule: allow forceUnwrap — every caller passes the `labelMap` that `disambiguatePropertyLabels` made of properties that include `property`, and it names each of them.
		labelMap[property.label]![property.typeDescription]!
	}

	/// Names apart entries that share a label, deriving every name from type structure so that
	/// each is a valid Swift identifier no matter how its types are spelled.
	///
	/// Each entry lists suffix types in order of preference. An entry is named
	/// `<label>_<suffix type’s asIdentifier>` with the first suffix type whose `asIdentifier`
	/// no other entry with its label shares at the same position, nor any of
	/// `entriesKeepingTheirNames` with its label, or with its last suffix type when every position
	/// is shared. Then, in entry order, underscores are appended until the name is neither reserved
	/// nor already given to an earlier entry. `entriesKeepingTheirNames` are not named: they list
	/// their suffix types only so that an entry is named apart from them as from a sibling, and
	/// list as many as each entry.
	///
	/// - Parameter step: The step whose work the naming counts as (`GenerationWork`), or `nil` where it is not counted: the
	///   callers that name builder functions and a mock's parameters as code is emitted, which no test of the work measures.
	static func identifierSafeNames(
		for entries: [(label: String, suffixTypes: [TypeDescription])],
		besideEntriesKeepingTheirNames entriesKeepingTheirNames: [(label: String, suffixTypes: [TypeDescription])] = [],
		reservedNames: Set<String>,
		countingWorkAs step: GenerationWork.Step? = nil,
	) -> [String] {
		let suffixesPerEntry = entries.map { $0.suffixTypes.map(\.asIdentifier) }
		// How many entries share each label and suffix at each position, and the suffixes of the entries keeping their
		// names, found once for every entry to look up: scanning every entry for every entry grew with the square of the
		// entries, which a seam with a place at thousands of sites has.
		var entryCounts = [LabeledSuffix: Int]()
		for (entry, suffixes) in zip(entries, suffixesPerEntry) {
			for (position, suffix) in suffixes.enumerated() {
				entryCounts[LabeledSuffix(label: entry.label, position: position, suffix: suffix), default: 0] += 1
			}
		}
		var suffixesKeepingTheirNames = Set<LabeledSuffix>()
		for entry in entriesKeepingTheirNames {
			for (position, suffixType) in entry.suffixTypes.enumerated() {
				suffixesKeepingTheirNames.insert(LabeledSuffix(label: entry.label, position: position, suffix: suffixType.asIdentifier))
			}
		}
		GenerationWork.record(suffixesPerEntry.joined().count + entriesKeepingTheirNames.map(\.suffixTypes.count).reduce(0, +), by: step)
		let sharedEntryCounts = GenerationWork.Shared(entryCounts)
		let sharedSuffixesKeepingTheirNames = GenerationWork.Shared(suffixesKeepingTheirNames)
		var takenNames = reservedNames
		return entries.indices.map { index in
			let suffixes = suffixesPerEntry[index]
			let suffix = suffixes.indices.first { position in
				let entryCountBySuffix = GenerationWork.taking(sharedEntryCounts, by: step)
				let suffixesOfEntriesKeepingTheirNames = GenerationWork.taking(sharedSuffixesKeepingTheirNames, by: step)
				let labeledSuffix = LabeledSuffix(label: entries[index].label, position: position, suffix: suffixes[position])
				// The entry itself is the one entry with its label and suffix at this position.
				return entryCountBySuffix[labeledSuffix, default: 0] == 1 && !suffixesOfEntriesKeepingTheirNames.contains(labeledSuffix)
			}.map { suffixes[$0] } ?? suffixes[suffixes.count - 1]
			var name = "\(entries[index].label)_\(suffix)".spelledAsJoinedIdentifier
			while takenNames.contains(name) {
				name = "\(name)_".spelledAsJoinedIdentifier
			}
			takenNames.insert(name)
			return name
		}
	}

	/// A suffix an entry of `identifierSafeNames(for:besideEntriesKeepingTheirNames:reservedNames:countingWorkAs:)` could be
	/// named with: its label, the suffix type's position among the entry's, and that type's `asIdentifier`.
	private struct LabeledSuffix: Hashable {
		let label: String
		let position: Int
		let suffix: String
	}

	/// `expression` as the default of an `@autoclosure` parameter: parenthesized when it is a closure literal, which
	/// Swift otherwise reads as the autoclosure itself, so that `(() -> Void)? = {}` would declare a closure that
	/// returns `()`. In parentheses, it is the value the autoclosure returns.
	static func autoclosureDefault(_ expression: String) -> String {
		var parser = Parser(expression)
		return if ExprSyntax.parse(from: &parser).is(ClosureExprSyntax.self) {
			"(\(expression))"
		} else {
			expression
		}
	}

	// MARK: Mock Override Reads
}

// MARK: - Instantiable

extension Instantiable {
	// D1 lane hook (lane D): the mock lowering spells the comment too.
	static let incorrectlyConfiguredComment = "/* @Instantiable type is incorrectly configured. Fix errors from @Instantiable macro to fix this error. */"

	fileprivate func generateArgumentList(
		unavailableProperties: Set<Property>? = nil,
		lazilyInstantiatedInstanceProperties: Set<Property> = [],
	) throws -> String {
		try initializer?
			.createInitializerArgumentList(
				given: dependencies,
				unavailableProperties: unavailableProperties,
				lazilyInstantiatedInstanceProperties: lazilyInstantiatedInstanceProperties,
			) ?? Self.incorrectlyConfiguredComment
	}
}

// MARK: - Property.PropertyType

extension Property.PropertyType {
	/// Whether the property is an `Instantiator`, `ErasedInstantiator`, or `LazilyInstantiated`, which a
	/// `@Sendable` function cannot capture.
	var isNonSendableWrapper: Bool {
		!isConstant && !isSendable
	}
}

extension SeamSignature.Hole.Field {
	/// This field, declaring `property`, a form of its own property, and keeping everything else it holds.
	func withProperty(_ property: Property) -> SeamSignature.Hole.Field {
		SeamSignature.Hole.Field(
			property: property,
			access: access,
			accessCause: accessCause,
			declaringType: declaringType,
			declarationLocation: declarationLocation,
			isReceivedOnlyIfAvailable: isReceivedOnlyIfAvailable,
			parameterTakingType: parameterTakingType,
			deferral: deferral,
			bindsMemo: bindsMemo,
			isSeamParameter: isSeamParameter,
			isBoundByPublicMockRoot: isBoundByPublicMockRoot,
		)
	}

	/// The field as a fill that reads it from its struct binds it: a deferred parameter's binds the memo, its
	/// `LazilyInstantiated` (or `SendableLazilyInstantiated`), under the field's label, so the fill's tree reads its instance
	/// where it reads the value and the value is created when the tree reads it, as inline. The field keeps its own property,
	/// which decides what it satisfies; only the type it is bound as (`boundTypeAsFunctionParameter`) and the spelling of its
	/// reads change (`Scope.fillUnderConstruction`). It stays the seam's parameter (`seamParameterOrigin`), which a place inside
	/// the fill carries on (`SeamBuilderParameters.fields(of:)`).
	var bindingItsMemo: SeamSignature.Hole.Field {
		SeamSignature.Hole.Field(
			property: property,
			access: access,
			accessCause: accessCause,
			declaringType: declaringType,
			declarationLocation: declarationLocation,
			isReceivedOnlyIfAvailable: isReceivedOnlyIfAvailable,
			parameterTakingType: parameterTakingType,
			deferral: deferral,
			bindsMemo: true,
			isSeamParameter: isSeamParameter,
			isBoundByPublicMockRoot: isBoundByPublicMockRoot,
			seamParameterOrigin: seamParameterOrigin,
		)
	}

	/// The field as a fill is handed it where it takes `memo`, the memo of a deferred parameter that a level on a carried route
	/// holds, or one its routes make (`FillDispatcher.memosHanded(toFillOf:labels:readingSendableWrapper:among:)`): a field of that parameter's
	/// form and deferral, which the fill binds as the memo, or by value where its tree reads it inside a `@Sendable` function,
	/// as it binds a passed-up place's (`Scope.fillUnderConstruction`). The field the place carries can be another level's
	/// form of the label, further out, such as the wrapper a type above the deferring seam declares; the memo is the value
	/// the route hands.
	func handedAsMemo(_ memo: ScopeGenerator.FillDispatcher.HandedMemo) -> SeamSignature.Hole.Field {
		SeamSignature.Hole.Field(
			property: memo.property,
			access: access,
			accessCause: accessCause,
			declaringType: declaringType,
			declarationLocation: declarationLocation,
			isReceivedOnlyIfAvailable: isReceivedOnlyIfAvailable,
			parameterTakingType: parameterTakingType,
			deferral: memo.deferral,
			bindsMemo: bindsMemo,
			isSeamParameter: isSeamParameter,
			seamParameterOrigin: isBoundByPublicMockRoot ? nil : seamParameterOrigin,
		)
	}

	/// The field's label in the type a function that is handed it takes it as (`boundTypeAsFunctionParameter`), with no type
	/// declared escaping: what the root dispatcher hands a target that takes the field's memo is found by it
	/// (`ScopeGenerator.FillCallerReads.memoArgumentByMemo`).
	var memoProperty: Property {
		Property(label: property.label, typeDescription: boundTypeAsFunctionParameter(amongTypesDeclaredEscaping: []))
	}

	/// The declaration a function that is handed the field as its parameter declares: the memo's where the field
	/// `bindsMemo`, else the field's own.
	var takenDeclaration: Property {
		bindsMemo ? memoProperty : property
	}

	/// The type a function that is handed the field takes it as: the memo's where the field `bindsMemo`, else the field's own,
	/// as a function parameter.
	func boundTypeAsFunctionParameter(amongTypesDeclaredEscaping typesDeclaredEscaping: Set<TypeDescription>) -> TypeDescription {
		if bindsMemo, let memoType {
			memoType
		} else {
			property.typeDescription.asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping)
		}
	}

	/// What code reads the field from its struct under: a deferred parameter's memo where the field `bindsMemo`, else the
	/// field's own name.
	func memberName(bindingMemo: Bool) -> String {
		bindingMemo && isDeferredParameter ? memoName : property.label.spelledAsMemberReference
	}
}

extension SeamCall {
	/// The line before a call of the seam's generated initializer that names the seam's guard enum, so that a call generated
	/// from another signature fails to compile there rather than pass `nil` where the initializer expects a value, with a
	/// comment saying what to do then.
	func guardLine(for concreteType: TypeDescription) -> String {
		callGuard(for: concreteType).spelled
	}

	/// The guard line's record, of a call of `concreteType`.
	func callGuard(for concreteType: TypeDescription) -> CallGuard {
		CallGuard(calledType: concreteType, guardTypeName: guardTypeName, comment: comment)
	}
}

extension TypeDescription {
	/// This type, or, for a throwing `@autoclosure`, the `@autoclosure` that does not throw and returns the same value: how a
	/// mock takes a default-valued `@autoclosure` it calls where it builds the type (`Initializer.Argument.isLeftToItsDefault`).
	// D1 lane hook (lane D): the mock lowering takes the parameter so too.
	var autoclosureTakenWithoutThrowing: TypeDescription {
		guard case let .attributed(.closure(arguments, isAsync, true, _, returnType), specifiers, attributes) = self,
		      // safedi-source-rule: allow stringScan — `attributes` is a type’s `[String]` of attributes: membership among a few elements, no scan of text.
		      attributes.contains("autoclosure")
		else { return self }
		return .attributed(.closure(arguments: arguments, isAsync: isAsync, doesThrow: false, thrownType: nil, returnType: returnType), specifiers: specifiers, attributes: attributes)
	}
}

extension ScopeGenerator: CycleParameterSearchNode {}

extension Instantiable {
	/// The names this declaration's initializers declare `@escaping`, and each name an alias of one of them fulfills it with.
	var typesDeclaredEscapingByItsDeclaration: Set<TypeDescription> {
		var typesDeclaredEscaping = Set(initializer?.typesDeclaredEscaping ?? [])
		typesDeclaredEscaping.formUnion(mockInitializer?.typesDeclaredEscaping ?? [])
		// An alias hands its receiver the value of the property it names, so a name that fulfills a property of a name
		// its initializers declare `@escaping` is a function type too, which a generated parameter of it must also spell
		// `@escaping`: `nameDeclaredEscaping` of that name spelled `@escaping`, which is `nil` for any type but a name. An
		// erased alias hands the value to an initializer instead, which may take any type.
		let initializerTypesDeclaredEscaping = typesDeclaredEscaping
		for dependency in dependencies where initializerTypesDeclaredEscaping.contains(dependency.property.typeDescription) {
			if case let .aliased(fulfillingProperty: fulfillingProperty, erasedToConcreteExistential: false, onlyIfAvailable: _) = dependency.source,
			   let fulfillingName = TypeDescription.attributed(fulfillingProperty.typeDescription, specifiers: [], attributes: ["escaping"]).nameDeclaredEscaping
			{
				typesDeclaredEscaping.insert(fulfillingName)
			}
		}
		return typesDeclaredEscaping
	}
}
