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

/// A model of the scoped dependencies required for an `@Instantiable` in the reachable dependency tree.
final class Scope: Hashable {
	// MARK: Initialization

	/// - Parameters:
	///   - dependenciesLeftOut: The dependencies `instantiable` declared before a mock scope left them out because the
	///     type's hand-written mock is not passed them.
	///   - builtInlineSeamComment: The comment that ends each line of a production tree that constructs the type: a
	///     seam this run builds inline, because SafeDI does not know which module declares it. `nil` for every other
	///     scope.
	///   - seamCall: How a tree that reaches this scope calls it, when the scope stands for a seam whose generated
	///     initializer another tree calls: `instantiable` then declares the initializer's parameters as its
	///     dependencies and builds nothing. `nil` for every other scope.
	///   - isUnavailableDependency: Whether the scope stands for an `@Instantiated(onlyIfAvailable: true)` property that
	///     no production declaration fulfills: it builds nothing, and generated code binds its property to `nil`.
	init(
		instantiable: Instantiable,
		dependenciesLeftOut: [Dependency] = [],
		builtInlineSeamComment: String? = nil,
		seamCall: SeamCall? = nil,
		publicMockCall: PublicMockCall? = nil,
		isUnavailableDependency: Bool = false,
	) {
		self.isUnavailableDependency = isUnavailableDependency
		self.instantiable = instantiable
		self.dependenciesLeftOut = dependenciesLeftOut
		self.builtInlineSeamComment = builtInlineSeamComment
		self.seamCall = seamCall
		self.publicMockCall = publicMockCall
	}

	deinit {
		// A chain of scopes can be as long as the module has types, so the scopes this one instantiates are
		// released one at a time rather than from within this deinitializer.
		var propertiesToGenerate = [PropertyToGenerate]()
		swap(&propertiesToGenerate, &self.propertiesToGenerate)
		DeferredRelease.release(consume propertiesToGenerate)
	}

	// MARK: Equatable

	static func == (lhs: Scope, rhs: Scope) -> Bool {
		// Scopes are only identical if they are the same object
		lhs === rhs
	}

	// MARK: Hashable

	func hash(into hasher: inout Hasher) {
		hasher.combine(ObjectIdentifier(self))
	}

	// MARK: Internal

	let instantiable: Instantiable

	/// The dependencies of the type that this scope does not build or receive, because a mock builds the type
	/// with a hand-written mock that is not passed them. Always empty in a scope of the dependency tree.
	let dependenciesLeftOut: [Dependency]

	/// The comment that ends each line of a production tree that constructs the type, or `nil` for none.
	let builtInlineSeamComment: String?

	/// Whether this scope stands for an `@Instantiated(onlyIfAvailable: true)` property that no production declaration
	/// fulfills (`DependencyTreeGenerator.instantiates(_:)`). Its `instantiable` names the type a declaration would
	/// fulfill and declares no dependency, and generated code binds the property to `nil`, a declaration of its label like
	/// the one a fulfilled property gets, so every receive, rename and argument beneath reads it as it reads that one.
	let isUnavailableDependency: Bool

	/// How a tree that reaches this scope calls the seam it stands for, or `nil` for a scope that builds its type.
	let seamCall: SeamCall?

	/// How a mock tree that reaches this scope calls the public mock another module generated for its type, which the
	/// tree cannot build itself: `instantiable` then declares the mock's signature as its dependencies and builds
	/// nothing. `nil` for every other scope.
	let publicMockCall: PublicMockCall?

	/// The builders the call `seamCall` or `publicMockCall` stands for passes, or `nil` for a scope that builds its type.
	var calledBuilders: CalledBuilders? {
		seamCall?.calledBuilders ?? publicMockCall?.calledBuilders
	}

	/// The properties that this scope is responsible for instantiating.
	var propertiesToGenerate = [PropertyToGenerate]()

	/// For a scope that calls a seam (`seamCall`) or another module's public mock (`publicMockCall`), how the call passes
	/// each place the builders it passes reach, in the order they reach them. Empty for every other scope.
	var holeArguments = [HoleArgument]()

	/// For a scope that calls another module's public mock, by each filled place's site, what the tree of the type that
	/// fills it receives: the forms its fill reads, which type the fill's parameters (see `parameterField(of:reading:)`).
	/// Empty for every other scope.
	var fillReceivedProperties = [SeamSignature.Hole.Site: Set<Property>]()

	/// For a scope that calls a seam, by each filled place whose fields hold a `LazilyInstantiated`, the labels the tree of
	/// the type that fills it reads in no form it requires: a fill takes such a wrapper optionally where the caller hands
	/// it (see `Fill.optionalLazilyInstantiatedLabels`). Empty for every other scope.
	var fillLabelsReadOnlyIfAvailable = [SeamSignature.Hole.Site: Set<String>]()

	/// How a seam call passes the builder for one of the seam's holes.
	enum HoleArgument {
		/// A function the caller generates, which builds the hole's property with the scope of the type that fulfills
		/// it in the caller's declarations.
		case fill(SeamSignature.Hole, Scope)
		/// The builder of the seam whose tree makes the call, which takes it from its own caller, since the caller's
		/// declarations hold no type that fulfills the hole's property.
		case passUp(SeamSignature.Hole)

		/// The hole the argument is passed for.
		var hole: SeamSignature.Hole {
			switch self {
			case let .fill(hole, _), let .passUp(hole):
				hole
			}
		}
	}

	enum PropertyToGenerate {
		case instantiated(Property, Scope, erasedToConcreteExistential: Bool)
		/// An `@Instantiated` property of a seam's tree whose type no production `@Instantiable` declaration the seam's
		/// module can see fulfills: the generated initializer takes a builder for it, which builds it here.
		case hole(Property, erasedToConcreteExistential: Bool, declarationLocation: Dependency.DeclarationLocation?)
		case aliased(
			Property,
			fulfilledBy: Property,
			erasedToConcreteExistential: Bool,
			onlyIfAvailable: Bool,
			/// The `@Received` declaration the alias’s assignment names in a comment, `Type.label`.
			declarationReference: String,
		)

		/// The property this scope declares.
		var property: Property {
			switch self {
			case let .instantiated(property, _, _),
			     let .hole(property, _, _),
			     let .aliased(property, _, _, _, _):
				property
			}
		}

		/// The scope of the tree this builds, or `nil` for a hole or an alias, which build none.
		var builtScope: Scope? {
			switch self {
			case let .instantiated(_, scope, _):
				scope
			case .hole, .aliased:
				nil
			}
		}

		/// The by-value property with which types further down the tree receive the instance of the lazily
		/// instantiated property this declares. `nil` when it declares none.
		var lazilyInstantiatedInstanceProperty: Property? {
			switch self {
			case let .instantiated(property, _, _), let .hole(property, _, _):
				property.asLazilyInstantiatedInstanceProperty
			case let .aliased(property, _, _, _, _):
				property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding
			}
		}

		/// The property this scope declares, followed by `lazilyInstantiatedInstanceProperty` when there is one.
		var receivableProperties: [Property] {
			if let lazilyInstantiatedInstanceProperty {
				[property, lazilyInstantiatedInstanceProperty]
			} else {
				[property]
			}
		}
	}

	/// Every property this scope declares. A lazily instantiated property this scope puts in scope is followed by
	/// the property that receives its instance by value. One it only receives is not: whichever scope created it
	/// already offers that instance, and an `onlyIfAvailable` receive may have nothing behind it.
	private(set) lazy var properties: [Property] = instantiable
		.dependencies
		.flatMap(\.receivableProperties)

	private(set) lazy var createdProperties = Self.createdProperties(of: instantiable)

	/// The properties a scope of `instantiable` creates: those its type instantiates, is forwarded, or declares as an alias,
	/// each with the by-value form of a lazily instantiated one. A scope's own (`createdProperties`), and a record's, which
	/// a mock root's cycle validation reads (`DependencyTreeGenerator.closesByReceiving(of:declaredBy:)`), are this.
	static func createdProperties(of instantiable: Instantiable) -> Set<Property> {
		Set(
			instantiable
				.dependencies
				.filter {
					switch $0.source {
					case .instantiated, .forwarded:
						// The source is being injected into the dependency tree.
						true
					case .aliased:
						// This property is being re-injected into the dependency tree under a new alias.
						true
					case .received:
						false
					}
				}
				// A lazily instantiated property can also be received by value, as the instance it creates.
				.flatMap(\.receivableProperties),
		)
	}

	/// The created property that provides each form, for `ScopeRecord.createdBinding(of:)`. A type's labels are distinct, so no two
	/// of its created properties provide one form.
	private(set) lazy var createdBindings: [Property: Property] = {
		// Most created properties provide two forms: the property and its optional form.
		var createdBindings = [Property: Property](minimumCapacity: 2 * instantiable.dependencies.count { !$0.source.isReceived })
		for dependency in instantiable.dependencies where !dependency.source.isReceived {
			for form in CycleParameter.forms(providedBy: dependency.property) where createdBindings[form] == nil {
				createdBindings[form] = dependency.property
			}
		}
		return createdBindings
	}()

	/// The by-value properties with which types further down the tree receive the instance of a lazily
	/// instantiated property this scope’s type forwards.
	private(set) lazy var forwardedLazilyInstantiatedInstanceProperties: [Property] = instantiable
		.dependencies
		.filter { $0.source == .forwarded }
		.compactMap(\.lazilyInstantiatedInstanceProperty)

	/// The `@Instantiated` dependencies of this scope's type that it does not generate, because no scope builds
	/// their type: a mock is passed each as a `mock()` parameter, which the scopes this scope builds receive, as
	/// they would receive the property this scope generated. Always empty in a scope of the dependency tree,
	/// whose validation rejects a dependency no scope builds. Read only once `propertiesToGenerate` is complete.
	private(set) lazy var instantiatedDependenciesNotGenerated: [Dependency] = {
		// A mock root can generate the dependency as the `LazilyInstantiated` its tree receives. One set, not a scan of the
		// children per dependency: a record freezes this for every scope of its map, a root of a thousand children included.
		var generatedProperties = Set<Property>(minimumCapacity: propertiesToGenerate.count)
		for propertyToGenerate in propertiesToGenerate {
			generatedProperties.insert(propertyToGenerate.property)
			if let instanceProperty = propertyToGenerate.lazilyInstantiatedInstanceProperty {
				generatedProperties.insert(instanceProperty)
			}
		}
		return instantiable.dependencies.filter { dependency in
			switch dependency.source {
			case .instantiated:
				!generatedProperties.contains(dependency.property)
			case .received, .aliased, .forwarded:
				false
			}
		}
	}()

	/// The properties this scope declares for the scopes it builds, which those scopes therefore do not receive
	/// from the scopes above it: those it generates and its type's `instantiatedDependenciesNotGenerated`. A
	/// lazily instantiated property also declares the property that receives its instance by value. Read only
	/// once `propertiesToGenerate` is complete.
	private(set) lazy var propertiesToDeclare = Set(
		propertiesToGenerate.flatMap(\.receivableProperties)
			+ instantiatedDependenciesNotGenerated.flatMap(\.receivableProperties),
	)

	/// The properties this scope declares for the scopes it builds: those it generates, which for a mock root
	/// include the received dependencies promoted to its children, those its type instantiates that it does not
	/// generate, and those its type forwards. A property declared here shadows one with the same label that was
	/// lazily instantiated further up the tree. Read only once `propertiesToGenerate` is complete.
	fileprivate lazy var declaredProperties: [Property] = propertiesToGenerate.map(\.property)
		+ instantiatedDependenciesNotGenerated.map(\.property)
		+ instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property)

	/// The labels of `declaredProperties`.
	private(set) lazy var declaredLabels = Set(declaredProperties.map(\.label))

	/// `declaredProperties` in `Property` order, each with the forms it provides (`CycleParameter.forms(providedBy:)`),
	/// which every tree that builds this scope declares beneath it.
	private(set) lazy var sortedDeclaredPropertyForms: [(property: Property, forms: Set<Property>)] = declaredProperties
		.sorted()
		.map { (property: $0, forms: CycleParameter.forms(providedBy: $0)) }

	/// The by-value properties with which the scopes this scope builds receive the instance of a lazily
	/// instantiated property this scope declares. A mock root can declare a property itself and also be given
	/// a promoted lazily instantiated property with the same label. Types that receive the property by value
	/// are then built with the root's own. Read only once `propertiesToGenerate` is complete.
	private(set) lazy var declaredLazilyInstantiatedInstanceProperties = Set(
		(
			propertiesToGenerate.compactMap(\.lazilyInstantiatedInstanceProperty)
				+ instantiatedDependenciesNotGenerated.compactMap(\.lazilyInstantiatedInstanceProperty)
				+ forwardedLazilyInstantiatedInstanceProperties,
		).filter { !declaredProperties.contains($0) },
	)

	/// The properties this scope makes available to the scopes it builds: those it creates, and those a mock
	/// root builds because a type in its tree receives them. Read only once `propertiesToGenerate` is complete.
	private(set) lazy var providedProperties = createdProperties.union(
		propertiesToGenerate.flatMap { propertyToGenerate in
			switch propertyToGenerate {
			case .instantiated, .hole:
				// A lazily instantiated property is also provided by value, as the instance it creates.
				propertyToGenerate.receivableProperties
			case .aliased:
				// An alias is created, so it is already in `createdProperties`.
				[Property]()
			}
		},
	)

	/// A received property this scope requires an ancestor to provide, with the location of the declaration that requires it.
	struct RequiredReceivedProperty {
		/// The property an ancestor must provide: the fulfilling property for an aliased dependency, the declared property otherwise.
		let property: Property
		/// The declared property of an aliased dependency, which receives `property` under its own label and type. `nil`
		/// for a dependency that receives `property` as declared.
		let aliasProperty: Property?
		let declarationLocation: Dependency.DeclarationLocation?
		/// The range of the identifier a fix-it can rename to a near-match. `nil` for an aliased dependency, whose
		/// unfulfilled name lives in the `@Received(fulfilledByDependencyNamed:)` attribute, not in an identifier token.
		let identifierRange: Dependency.SourceRange?
		/// The range of the type annotation a fix-it can rewrite to a near-match’s type. `nil` for an aliased dependency,
		/// whose unfulfilled type lives in the `@Received(ofType:)` argument, not in the type annotation.
		let typeAnnotationRange: Dependency.SourceRange?
		/// The range of the `@Received` attribute when it has no arguments, which a fix-it can rewrite to
		/// `@Received(onlyIfAvailable: true)`. `nil` for an aliased dependency, whose attribute always has arguments.
		let bareAttributeRange: Dependency.SourceRange?
	}

	/// The received properties this scope requires an ancestor to provide. An alias of a property this scope creates
	/// refers to that property, so it requires nothing of an ancestor: what that property needs, its own declaration
	/// requires. No alias of this scope renames another (SafeDITool rejects that before it validates a tree that builds
	/// the scope), so such a property is one the scope instantiates or is forwarded.
	private(set) lazy var requiredReceivedProperties: [RequiredReceivedProperty] = instantiable
		.dependencies
		.compactMap {
			switch $0.source {
			case let .received(onlyIfAvailable):
				if onlyIfAvailable {
					nil
				} else {
					RequiredReceivedProperty(
						property: $0.property,
						aliasProperty: nil,
						declarationLocation: $0.declarationLocation,
						identifierRange: $0.identifierRange,
						typeAnnotationRange: $0.typeAnnotationRange,
						bareAttributeRange: $0.bareAttributeRange,
					)
				}
			case let .aliased(fulfillingProperty, _, onlyIfAvailable):
				if onlyIfAvailable || createdProperties.contains(fulfillingProperty) {
					nil
				} else {
					RequiredReceivedProperty(
						property: fulfillingProperty,
						aliasProperty: $0.property,
						declarationLocation: $0.declarationLocation,
						identifierRange: nil,
						typeAnnotationRange: nil,
						bareAttributeRange: nil,
					)
				}
			case .forwarded,
			     .instantiated:
				nil
			}
		}
}

/// A case of a place graph as a set tells it apart: its indices are its own graph's, so two graphs' cases are told apart by
/// the graph's identity, which orders nothing.
extension CalledBuilders {
	/// What the one fill of a case nested by type binds, `places` being the call's places of the case
	/// (`ScopeGenerator.caseFields(of:)`). A place inside a fill of an inner seam's builder reads, through the scope value
	/// the inner seam handed that fill, a label that some route of the inner seam's enum holds and another does not: on that
	/// other route inline reads the caller's declaration, as for a label one place of the case carries and another does not,
	/// so such a label, by its place's site in `labelsSomeInnerRouteLacksBySite` (`InnerScopeReaders.labelsSomeInnerRouteLacks(of:)`),
	/// is read of the caller's scope too. A call's record finds it once (`ScopeRecord.caseFieldsByCaseKey`), for the tree's
	/// fills, the records' and the per-type facts' fill rows.
	static func caseFields(of places: [SeamSignature.Hole], labelsSomeInnerRouteLacksBySite: [SeamSignature.Hole.Site: Set<String>]) -> ScopeGenerator.CaseFields {
		var caseFields = ScopeGenerator.caseFields(of: places)
		let fieldLabels = Set(caseFields.fields.map(\.property.label))
		for place in places {
			caseFields.callerReadLabels.formUnion(labelsSomeInnerRouteLacksBySite[place.site, default: []].intersection(fieldLabels))
		}
		return caseFields
	}
}

/// A scope whose generator `ScopeRecord.createScopeGenerator` is creating, with what the generator is created from once
/// the generators of the scopes it creates exist.
struct ScopeGeneratorUnderConstruction: Sendable {
	/// The fills of a call that passes fills, each with the scope it builds.
	typealias CallFills = [(fill: Fill, scope: ConstructionScope, context: ScopeRecord.FillContext)]

	/// The fills of the call `scope` makes, which passes `holeArguments`: a static function of the call's facts, which a
	/// world's fill judge and the facts of its fills' hidings read.
	/// - Parameters:
	///   - fillLabelsReadOnlyAsPlaceField: What the pass before found of each fill, by key; empty without a pass before.
	///   - fillSendableWrapperReads: What the pass before found of each fill, by key; empty without a pass before.
	///   - dispatchers: The call's dispatchers, made once for its record: the fills read only their keys and cases.
	static func callFills(
		of scope: ConstructionScope,
		holeArguments: [ConstructionScope.HoleArgument],
		fillLabelsReadOnlyAsPlaceField: [String: Set<String>] = [:],
		fillSendableWrapperReads: [String: [String: Property]] = [:],
		dispatchers: [ScopeGenerator.FillDispatcher],
	) -> CallFills {
		var fillsOfThisCall = CallFills()
		// Every other place of a case nested by type is filled by one function, the first place's: it can read whatever
		// field any place of the case carries, each from the case or from the dispatchers that lead to it, in the form every
		// route can hand it (`ScopeGenerator.caseFields(of:)`).
		var placesByCaseKey = [String: [SeamSignature.Hole]]()
		let waysOfArguments = holeArguments.map { argument in
			if case let .fill(hole, _, _) = argument {
				hole.ways
			} else {
				[SeamSignature.Hole]()
			}
		}
		for case let (.fill(hole, _, _), ways) in zip(holeArguments, waysOfArguments) where hole.enumPlace != nil {
			placesByCaseKey[ScopeGenerator.fillCaseKey(of: hole), default: []] += ways
		}
		// What each case's one fill binds, read over every route to the case, which the call's record found once
		// (`ScopeRecord.caseFieldsByCaseKey`).
		var caseFieldsByCaseKey = scope.caseFieldsByCaseKey
		// A public mock's caller decides per route, and a route whose nearest type binds another form of a value its fill
		// reads converts it, so the fill takes each value its case's payload does not carry in the form it reads
		// (`parameterField(of:reading:)`). A route on which no type binds the value hands the fill the caller's, which the root
		// level function takes.
		var fillsReenterCall = false
		if scope.publicMockCall != nil, let calledBuilders = scope.calledBuilders {
			fillsReenterCall = Self.callsInsideFills(of: holeArguments, reenter: calledBuilders)
		}
		if scope.publicMockCall != nil {
			for (caseKey, places) in placesByCaseKey {
				guard var caseFields = caseFieldsByCaseKey[caseKey] else { continue }
				let carriedLabels = Set(places.flatMap { $0.enumPlace?.values.map(\.property.label) ?? [] })
				let reads = places.reduce(into: Set<Property>()) { reads, place in
					reads.formUnion(scope.fillReceivedProperties[place.site] ?? [])
				}
				caseFields.fields = caseFields.fields.map { field in
					let label = field.property.label
					guard !carriedLabels.contains(label) else { return field }
					let fieldsOfLabel = places.flatMap { $0.fields.filter { $0.property.label == label } }
					return Self.parameterField(of: fieldsOfLabel, reading: reads.filter { $0.label == label }) ?? field
				}
				caseFieldsByCaseKey[caseKey] = caseFields
			}
		}
		// A call inside a fill of this call that re-enters one of its level functions hands that function what it reads of
		// its own scope, so a value a fill reads of the caller's scope that no place of
		// its case carries is the fill's to take too, rather than the declaration enclosing this call that the fill's
		// function would capture: inline reads the declaration nearest the place, which for a place the re-entering call
		// reaches is the one nearest that call. Each such label is typed as `ScopeGenerator.FillDispatcher` types a
		// dispatcher's parameter, by a form that is no optional, then in `Property` order. Without such a call the fill
		// reads the same declaration either way, and keeps capturing it.
		// The levels hand the fill the called mock's by-value copy of it, which holds the same value: a fill that reads the
		// caller's wrapper beside its place's fields, which the copy does not provide, is passed up where its called type is
		// re-entered, directly or through the fills of the calls its fills make, before any fill is built
		// (`DependencyTreeGenerator.holeTypesTheFillGatesPassUp(of:in:lazilyHeldValues:)`), and an optional copy where a
		// fill requires the value is an error.
		if fillsReenterCall {
			for (caseKey, places) in placesByCaseKey {
				guard var caseFields = caseFieldsByCaseKey[caseKey], let firstPlace = places.first else { continue }
				let fieldLabels = Set(caseFields.fields.map(\.property.label))
				var formsByLabel = [String: Set<Property>]()
				for place in places {
					for property in scope.fillReceivedProperties[place.site] ?? [] where !fieldLabels.contains(property.label) {
						formsByLabel[property.label, default: []].insert(property)
					}
				}
				for label in formsByLabel.keys.sorted() {
					let forms = formsByLabel[label, default: []].sorted()
					guard let property = forms.first(where: { !$0.typeDescription.isOptional }) ?? forms.first else { continue }
					caseFields.fields.append(SeamSignature.Hole.Field(property: property, access: .public, declaringType: firstPlace.scopeSeamType, declarationLocation: nil))
					caseFields.callerReadLabels.insert(label)
				}
				caseFieldsByCaseKey[caseKey] = caseFields
			}
		}
		var caseKeysFilled = Set<String>()
		for case let (.fill(hole, fulfillingScope, fillContext), ways) in zip(holeArguments, waysOfArguments) {
			let key = ScopeGenerator.fillKey(of: hole)
			let caseKey = ScopeGenerator.fillCaseKey(of: hole)
			if hole.enumPlace != nil, !caseKeysFilled.insert(caseKey).inserted {
				// The first stands for the place with every way to it, and each further one for its way alone.
				for (index, way) in ways.enumerated() {
					fillsOfThisCall.append((Fill(hole: way, key: key, fields: way.fields, emitsCode: false, caseHoles: index == 0 ? ways : [way]), fulfillingScope, fillContext))
				}
				continue
			}
			let caseFields = caseFieldsByCaseKey[caseKey]
			var fill = Fill(
				hole: hole,
				key: key,
				fields: caseFields?.fields ?? hole.fields,
				emitsCode: true,
				caseHoles: placesByCaseKey[caseKey] ?? [hole],
				callerReadLabels: caseFields?.callerReadLabels ?? [],
			)
			// A label a route binds as a `LazilyInstantiated` and the caller hands from its own scope stays the wrapper, so the
			// instance is created where the fill's tree reads it, as inline; where every read of it is only if available, the
			// fill takes it optionally (`Scope.fillLabelsReadOnlyIfAvailable`, set for the places whose fields hold a wrapper,
			// each filled by the same type).
			for field in fill.fields where fill.callerReadLabels.contains(field.property.label) && field.property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding != nil {
				let places = placesByCaseKey[caseKey] ?? [hole]
				if places.contains(where: { scope.fillLabelsReadOnlyIfAvailable[$0.site]?.contains(field.property.label) == true }) {
					fill.optionalLazilyInstantiatedLabels.insert(field.property.label)
				}
			}
			fillsOfThisCall.append((fill, fulfillingScope, fillContext))
			// What the place holds on another way to it is judged as a further place of its case.
			for way in ways.dropFirst() {
				fillsOfThisCall.append((Fill(hole: way, key: key, fields: way.fields, emitsCode: false, caseHoles: [way]), fulfillingScope, fillContext))
			}
		}
		// A level on a carried route binds a deferred parameter from a call the caller's seam makes, whose memo holds what that
		// call passed, which no declaration of the caller's is (`FillDispatcher.Case.carriesDeferredFields`). A fill some route
		// hands such a memo takes a memo, so the value is created when its tree reads it on every route, as inline: its field
		// is that parameter's, which it binds as the memo (`fillUnderConstruction`), and a route that hands another form makes
		// the memo of what it hands (`FillDispatcher.memosHanded(toFills:ofPublicMockCall:labelsReadOnlyAsPlaceField:readingSendableWrapper:among:)`, the rule the per-type facts share). A public mock's caller hands values.
		// A fill whose tree reads a label only as the place's own field of it, the wrapper a type further out declares, takes
		// that field, which the pass before found (`ScopeGenerator.fillLabelsReadOnlyAsPlaceField`): inline reads that
		// declaration, which the levels hand on past the deferring seam's (`FillDispatcher.Case.handsOn(_:)`).
		let handedMemosByKey = ScopeGenerator.FillDispatcher.memosHanded(
			toFills: fillsOfThisCall.compactMap { $0.fill.emitsCode ? ScopeGenerator.FillDispatcher.EmittedFill(key: $0.fill.key, hole: $0.fill.hole, fields: $0.fill.fields) : nil },
			ofPublicMockCall: scope.publicMockCall != nil,
			labelsReadOnlyAsPlaceField: fillLabelsReadOnlyAsPlaceField,
			readingSendableWrapper: fillSendableWrapperReads,
			among: dispatchers,
		)
		for index in fillsOfThisCall.indices {
			let fill = fillsOfThisCall[index].fill
			guard let handedMemos = handedMemosByKey[fill.key] else { continue }
			fillsOfThisCall[index].fill.fields = fill.fields.map { field in
				handedMemos.memoByLabel[field.property.label].map { field.handedAsMemo($0) } ?? field
			}
			fillsOfThisCall[index].fill.labelsHandedAsMemo = Set(handedMemos.memoByLabel.keys)
			fillsOfThisCall[index].fill.plainMemoRoutesOfSendableWrapperReads = handedMemos.plainMemoRoutesOfSendableWrapperReads
			fillsOfThisCall[index].fill.memoOriginsByLabel = handedMemos.memoOriginsByLabel
		}
		return fillsOfThisCall
	}

	/// Whether a call inside the trees of `holeArguments`' fills reaches one of `calledBuilders`' enums again, so that it
	/// re-enters a level function the call that passes those fills declares for it: a call of the same builder, which
	/// re-enters its root level function, or of another module's public mock that holds a builder of a type whose places
	/// the call fills (`.inner`), which re-enters the level function of that type's enum.
	private static func callsInsideFills(of holeArguments: [ConstructionScope.HoleArgument], reenter calledBuilders: CalledBuilders) -> Bool {
		let enumKeys = Set(calledBuilders.enumsByKey.keys)
		var visited = Set<ObjectIdentifier>()
		var scopesToVisit = holeArguments.compactMap { argument -> ConstructionScope? in
			guard case let .fill(_, scope, _) = argument else { return nil }
			return scope
		}
		while let scope = scopesToVisit.popLast() {
			guard visited.insert(ObjectIdentifier(scope.identity)).inserted else { continue }
			if let innerBuilders = scope.calledBuilders, innerBuilders.enumsByKey.keys.contains(where: enumKeys.contains) {
				return true
			}
			for case let .fill(_, fillScope, _) in scope.holeArguments {
				scopesToVisit.append(fillScope)
			}
			for case let .instantiated(_, childScope, _, _) in scope.propertiesToGenerate {
				scopesToVisit.append(childScope)
			}
		}
		return false
	}

	/// A fill of a seam call: the hole it fills, its key (see `ScopeGenerator.fillKey(of:)`).
	struct Fill: Sendable {
		/// The place the fill fills, without the declarations bound from the call's arguments that the caller binds itself
		/// (`fillUnderConstruction`).
		var hole: SeamSignature.Hole
		let key: String
		/// The fields the fill can bind: its hole's, or every place's of a case nested by type, for the fill that generates
		/// the case's code; a deferred parameter's the fill reads from the struct, as its memo (`fillUnderConstruction`).
		var fields: [SeamSignature.Hole.Field]
		/// Whether the fill's code is generated (see `ScopeGenerator.fillEmitsCode`).
		let emitsCode: Bool
		/// The places the fill stands for: its hole, or, for the fill that generates the code of a case nested by type, every
		/// place of the case, in builder order.
		let caseHoles: [SeamSignature.Hole]
		/// For the fill that generates the code of a case nested by type, the labels of `fields` that a level holds on some
		/// route to the case and none holds on another, where the root dispatcher hands the fill the caller's declaration
		/// (see `ScopeGenerator.caseFields(of:)`).
		var callerReadLabels = Set<String>()
		/// The labels among `callerReadLabels` of a `LazilyInstantiated` field whose tree reads every form only if available:
		/// the fill takes the wrapper optionally, which the root dispatcher passes `nil` where the caller declares none, and its
		/// tree reads the instance through the optional (see `fillUnderConstruction`).
		var optionalLazilyInstantiatedLabels = Set<String>()
		/// The labels of the fields of the hole's struct the fill binds from the struct (see `fillUnderConstruction`):
		/// every field but one bound from a deferred parameter, which the fill reads from the caller's scope.
		var boundLabels = Set<String>()
		/// The labels of `fields` some route hands the fill as the memo of a deferred parameter that a level on a carried route
		/// holds (`ScopeGenerator.FillDispatcher.memosHanded(toFillOf:labels:readingSendableWrapper:among:)`): each such field is a deferred
		/// parameter's, which the fill binds from what it is handed, as its memo (see `fillUnderConstruction`).
		var labelsHandedAsMemo = Set<String>()
		/// By each label the fill takes a `LazilyInstantiated` memo of while its tree reads the label as a
		/// `SendableLazilyInstantiated` too, the routes that hand a seam's `LazilyInstantiated`
		/// (`ScopeGenerator.FillDispatcher.HandedMemos`), which validation reports.
		var plainMemoRoutesOfSendableWrapperReads = [String: [ScopeGenerator.FillDispatcher.PlainMemoRoute]]()
		/// By each of `labelsHandedAsMemo`, the deferred parameters whose memos the routes hand
		/// (`ScopeGenerator.FillDispatcher.HandedMemos.memoOriginsByLabel`), which validation judges the fill's reads against.
		var memoOriginsByLabel = [String: [SeamSignature.Hole.Field.SeamParameterOrigin]]()
	}

	/// `fill` with the fields it binds from its struct, and those fields: every field but one bound from a deferred
	/// parameter, unless it reads such a field from the struct (`readsDeferredFieldsFromStruct`, a label of
	/// `deferredLabelsBoundFromStruct`, or one some route hands it as a memo), which it binds as the memo, except a label of
	/// `deferredLabelsBoundByValue` that is not deferred `@Sendable`, which it binds by value (`fillUnderConstruction`).
	static func boundFill(
		_ fill: Fill,
		readsDeferredFieldsFromStruct: Bool,
		deferredLabelsBoundFromStruct: Set<String>,
		deferredLabelsBoundByValue: Set<String>,
	) -> (fill: Fill, boundFields: [SeamSignature.Hole.Field]) {
		var fill = fill
		func isBoundFromStruct(_ field: SeamSignature.Hole.Field) -> Bool {
			field.isDeferredParameter && (readsDeferredFieldsFromStruct || deferredLabelsBoundFromStruct.contains(field.property.label) || fill.labelsHandedAsMemo.contains(field.property.label))
		}
		func isBoundByValue(_ field: SeamSignature.Hole.Field) -> Bool {
			deferredLabelsBoundByValue.contains(field.property.label) && field.deferral != .deferred(isSendable: true)
		}
		fill.fields = fill.fields.map { isBoundFromStruct($0) && !isBoundByValue($0) ? $0.bindingItsMemo : $0 }
		let boundFields = fill.fields.filter { !$0.isDeferredParameter || isBoundFromStruct($0) }
		fill.boundLabels = Set(boundFields.map(\.property.label))
		return (fill, boundFields)
	}

	/// The field a public mock caller's fill of a case nested by type takes for one label, given `fields`, the case's places'
	/// fields of that label in place order, and `reads`, the forms of it the fill's tree receives: the form it reads that
	/// provides every other (`CycleParameter.forms(providedBy:)`, the relation the per-place decision `holesFilled` fills
	/// by), else the first place's field that provides every form it reads, so a route whose nearest type binds a form
	/// that provides it fills the place, as the per-place decision does. `nil`
	/// where the fill reads no form of the label, or no field provides every form it reads: no place of the case is then
	/// filled through the label, and the fill keeps its first place's field.
	private static func parameterField(of fields: [SeamSignature.Hole.Field], reading reads: Set<Property>) -> SeamSignature.Hole.Field? {
		guard let firstField = fields.first, !reads.isEmpty else { return nil }
		let property = reads.sorted().first { reads.isSubset(of: CycleParameter.forms(providedBy: $0)) }
			?? fields.map(\.property).first { reads.isSubset(of: CycleParameter.forms(providedBy: $0)) }
		guard let property else { return nil }
		return SeamSignature.Hole.Field(
			property: property,
			access: firstField.access,
			accessCause: firstField.accessCause,
			declaringType: firstField.declaringType,
			declarationLocation: firstField.declarationLocation,
			isReceivedOnlyIfAvailable: firstField.isReceivedOnlyIfAvailable,
			deferral: firstField.deferral,
		)
	}

	/// The sites of the places a call whose builders `holeArguments` are fills.
	private static func filledSites(of holeArguments: [ConstructionScope.HoleArgument]) -> Set<SeamSignature.Hole.Site> {
		Set(holeArguments.compactMap { holeArgument in
			if case let .fill(hole, _, _) = holeArgument {
				hole.site
			} else {
				nil
			}
		})
	}
}

extension Instantiable {
	/// The properties the type is forwarded. A lazily instantiated one is followed by the property that
	/// receives its instance by value.
	var forwardedReceivableProperties: Set<Property> {
		Set(
			dependencies
				.filter { $0.source == .forwarded }
				.flatMap(\.receivableProperties),
		)
	}
}

// MARK: - ErasedInstantiatorForwardedPropertiesMismatchError

/// An `@Instantiated` `ErasedInstantiator` or `SendableErasedInstantiator` whose first generic argument is not the
/// `@Forwarded` properties of the type it builds. Reported at the property's declaration.
struct ErasedInstantiatorForwardedPropertiesMismatchError: SourceLocatedError {
	/// The error for `property`, declared on `parent` at `declarationLocation` to build `builtInstantiable`, or
	/// `nil` when `property` is not an erased instantiator or its first generic argument matches. The location is found
	/// only for an error: finding it reads the parent's dependencies, and a check runs for every child.
	init?(
		property: Property,
		declarationLocation: @autoclosure () -> Dependency.DeclarationLocation?,
		parent: TypeDescription,
		builtInstantiable: Instantiable,
		declaringModuleNames: [String],
		declaredTypeNames: DeclaredTypeNames,
	) {
		guard !property.firstGenericMatchesForwardedProperties(of: builtInstantiable, declaringModuleNames: declaringModuleNames, declaredTypeNames: declaredTypeNames) else { return nil }
		self.property = property
		self.declarationLocation = declarationLocation()
		self.parent = parent
		builtType = builtInstantiable.concreteInstantiable
		// The forwarded properties are spelled out rather than as `ForwardedProperties` on the built type, which the
		// module that declares the property may not be able to see.
		forwardedPropertiesType = builtInstantiable.forwardedProperties.asForwardedPropertiesTypeDescription
	}

	var sourceDiagnostics: [SourceDiagnostic] {
		[
			SourceDiagnostic(
				severity: .error,
				location: declarationLocation,
				message: "The first generic argument of `\(property.asSource)` on `\(parent.asSource)` must be the @\(Dependency.Source.forwardedRawValue) properties of `\(builtType.asSource)`, which it builds. Declare it as `\(property.propertyType.isSendable ? Dependency.sendableErasedInstantiatorType : Dependency.erasedInstantiatorType)<\(forwardedPropertiesType.asSource), \(property.typeDescription.asInstantiatedType.asSource)>`.",
			),
		]
	}

	private let property: Property
	private let declarationLocation: Dependency.DeclarationLocation?
	private let parent: TypeDescription
	private let builtType: TypeDescription
	private let forwardedPropertiesType: TypeDescription
}

extension Property {
	/// Whether the property, when it is an `ErasedInstantiator` or `SendableErasedInstantiator` that builds
	/// `builtInstantiable`, has the `@Forwarded` properties of `builtInstantiable` as its first generic argument.
	/// Any other property matches, as does one that builds a type with no `@Forwarded` properties. The comparison sees
	/// through what a declaration's spelling alone shows to be the same type
	/// (`TypeDescription.withoutSpellingDifferences(qualifiedByModulesNamed:orDeclaringModulesNamed:declaredTypeNames:)`), since the generated code
	/// reads the elements by label; it does not resolve a typealias, so a spelling only the compiler can see through is
	/// rejected, with an error that names a spelling it accepts. Whether a mock builds a received property that matches is
	/// narrower: see `mockBuildsFirstGeneric(of:)`.
	/// - Parameter declaringModuleNames: The modules, beside `Swift` and the built type's, whose name it sees through as a
	///   qualifier of either spelling, of a type no other module declares a type of the name of.
	func firstGenericMatchesForwardedProperties(of builtInstantiable: Instantiable, declaringModuleNames: [String], declaredTypeNames: DeclaredTypeNames) -> Bool {
		// Most properties are no erased instantiator, so the built type's forwarded properties are listed only for one.
		guard propertyType.isErasedInstantiator,
		      let forwardedArgument = generics?.first
		else { return true }
		let forwardedProperties = builtInstantiable.forwardedProperties
		guard !forwardedProperties.isEmpty else { return true }
		let modulesNames = ["Swift"] + (builtInstantiable.moduleName.map { [$0] } ?? [])
		// The forwarded argument is the same as `InstantiableName.ForwardedProperties`, or names the `ForwardedProperties` of a
		// type the fulfiller also fulfills: that type's conformance is trusted, as at an `Instantiator` of it. A mock does not
		// share this (`mockBuildsFirstGeneric(of:)`).
		return builtInstantiable.instantiableTypes.contains { forwardedArgument == .nested(name: Dependency.forwardedPropertiesType, parentType: $0) }
			// The forwarded argument is the same as the type the macro generates for `InstantiableName.ForwardedProperties`:
			// the type of the only `@Forwarded` property, or the tuple of all of them.
			|| forwardedArgument.withoutSpellingDifferences(qualifiedByModulesNamed: modulesNames, orDeclaringModulesNamed: declaringModuleNames, declaredTypeNames: declaredTypeNames)
			== forwardedProperties.asForwardedPropertiesTypeDescription.withoutSpellingDifferences(qualifiedByModulesNamed: modulesNames, orDeclaringModulesNamed: declaringModuleNames, declaredTypeNames: declaredTypeNames)
	}

	/// Whether a mock that receives the property can build it, for an `ErasedInstantiator` or
	/// `SendableErasedInstantiator` that builds `builtInstantiable`: its first generic argument names
	/// `InstantiableName.ForwardedProperties`, or is the type of the only `@Forwarded` property, or a tuple of the
	/// `@Forwarded` properties whose every element's type is one bare name. Any other property can be built, as can one
	/// that builds a type with no `@Forwarded` properties.
	///
	/// A deliberate gap beside `firstGenericMatchesForwardedProperties(of:)`, which also accepts a tuple whose elements
	/// are not one bare name, and `X.ForwardedProperties` for any other type `X` the fulfiller fulfills: a mock takes a
	/// received property of either as a `mock()` parameter, as it did when SafeDI rejected a declaration of it. Building it would remove the parameter that callers of the mock pass,
	/// and bring the built type's tree into the mock, whose cycles, hidden labels, and access no tree had to pass.
	func mockBuildsFirstGeneric(of builtInstantiable: Instantiable) -> Bool {
		// Most properties are no erased instantiator, so the built type's forwarded properties are listed only for one.
		guard propertyType.isErasedInstantiator,
		      let forwardedArgument = generics?.first
		else { return true }
		let forwardedProperties = builtInstantiable.forwardedProperties
		guard !forwardedProperties.isEmpty else { return true }
		return forwardedArgument == .nested(name: "ForwardedProperties", parentType: builtInstantiable.concreteInstantiable)
			|| (forwardedProperties.count == 1 && forwardedArgument == forwardedProperties[0].typeDescription)
			|| forwardedArgument == forwardedProperties.asTupleTypeDescriptionOfBareElements
	}
}

extension Instantiable {
	/// The type's `@Forwarded` properties, in declaration order.
	fileprivate var forwardedProperties: [Property] {
		dependencies
			.filter { $0.source == .forwarded }
			.map(\.property)
	}
}

// MARK: - SeamHoles

/// How a level's member names and reads the values of a payload it takes one by one.
enum SeamHoles {
	/// The name under which a member of a seam's carrier, or a fill it calls, takes `field` of a level's values, which a
	/// builder struct's member took as the payload named `payloadName`: the payload's name joined with the field's label.
	static func argumentName(of field: SeamSignature.Hole.Field, inPayloadNamed payloadName: String) -> String {
		"\(payloadName)_\(field.property.label)".spelledAsJoinedIdentifier
	}

	/// What reads `field` from the arguments `argumentName(of:inPayloadNamed:)` names, as `<payload>.<field>` read it from a
	/// payload struct: a deferred parameter's field is handed as its memo, whose instance is the value.
	static func argumentRead(of field: SeamSignature.Hole.Field, inPayloadNamed payloadName: String, bindingMemo: Bool) -> String {
		let name = argumentName(of: field, inPayloadNamed: payloadName)
		return field.isDeferredParameter && !bindingMemo ? "\(name).\(Dependency.lazilyInstantiatedInstancePropertyName)" : name
	}
}

// MARK: - MockReceivesPassedNil

/// The receives only if available in a mock's trees that production passes `nil`, since a required receive of their
/// label pins the declaration they read to a form they cannot read, as
/// `DependencyTreeGenerator.receivesPassedNilInMockTree` finds them.
struct MockReceivesPassedNil: Sendable {
	/// By label and then by the concrete type that declares each, the receives a required receive on their own type, or
	/// beneath it, pins: production passes them `nil` wherever their type is built. Each is the property it receives, an
	/// alias's fulfilling property.
	var pinnedWhereverBuilt = [String: [TypeDescription: Set<Property>]]()
	/// The labels of which a required receive above some receive only if available pins it. Production passes such a
	/// receive `nil` only in the places beneath a required receive that pins it, so the mock judges each place against
	/// the required receives above it.
	var labelsPinnedFromAbove = Set<String>()
	/// Where `labelsPinnedFromAbove` holds any label, the properties of the children the mock root promotes, whose trees
	/// production builds above the mocked type, so that the mocked type's own required receives pin nothing in them.
	var promotedProperties = Set<Property>()
}

extension Property {
	/// The forms a receive of this property only if available reads, in the order it prefers them: itself, its
	/// unwrapped form, and that form made optional. An `onlyIfAvailable` alias of `x: X` therefore reads a declaration
	/// of `x: X?` too, as an `onlyIfAvailable` receive of `x: X?` reads one of `x: X`.
	var formsReadByOnlyIfAvailableReceive: [Property] {
		let unwrappedProperty = asUnwrappedProperty
		return if unwrappedProperty == self {
			[self, asOptionalProperty]
		} else {
			[self, unwrappedProperty]
		}
	}
}
