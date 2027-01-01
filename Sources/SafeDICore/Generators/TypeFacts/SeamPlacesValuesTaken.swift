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

// What the function of a library's type takes from above, as a seam's place graph lists it at the levels of a function
// that a closing call makes `@Sendable`.

/// The values each function takes, for the levels opened anew inside a `@Sendable` function. A call inside such a function that
/// closes a loop on a plain builder function builds the type in a `@Sendable` function too, which can't capture the level of
/// the function around it. It opens a level that holds what the function binds, and the function takes as a parameter what its
/// type or anything it builds receives from above: the nearest declaration of each, whatever declares it farther up.
///
/// Holds one entry per value that the types of one tree declare, for as long as the tree's levels are listed.
struct SeamPlacesValuesTaken {
	/// - Parameter labelsReceivedOnlyIfAvailable: Of the values that a function takes only if available, the labels of those to
	///   list; `nil` lists all.
	init(world: TypeFactsGraph, tree: TypeFactsTree, listing labelsReceivedOnlyIfAvailable: Set<String>? = nil) {
		self.world = world
		self.labelsReceivedOnlyIfAvailable = labelsReceivedOnlyIfAvailable
		self.tree = tree
		guard tree.variants.contains(where: { tree.isMadeSendableByClosingCall($0, in: world) }) else {
			declarationByProperty = [:]
			declarationAboveByRow = [:]
			receiveOfCalledLibraryByRow = [:]
			labelsHeldByCalledLibraryByType = [:]
			columnsNotAlwaysHandedByVariant = [:]
			return
		}
		var declarationByProperty = [Property: Declaration]()
		var sources = [LabelSource]()
		// What a library that the tree calls hands the types that fill its places: its own types declare that above them.
		var receivesOfCalledLibraries = [(row: Int, label: String, receive: Declaration)]()
		var labelsBoundByEdge = [Int: Set<String>]()
		var labelsHeldByCalledLibraryByType = [TypeDescription: Set<String>]()
		let root = world.declaration(of: tree.rootVariant)
		let columnsOfRoot = world.receives.receivedIncludingFills(inRow: Int(root))
		GenerationWork.record(columnsOfRoot.count, by: .collectingValuesDeclaredInLibrary)
		// What the seam’s caller hands the seam, in a form that the types of the tree don’t decide.
		var labelsHandedByCaller = Set(columnsOfRoot.map { world.propertyTable[Int($0)].label })
		for declaration in tree.declarations {
			let node = world.graph.nodes[Int(declaration)]
			guard node.key.leaf == .none else { continue }
			GenerationWork.record(1 + node.scope.instantiable.dependencies.count, by: .collectingValuesDeclaredInLibrary)
			let edgeOffset = world.graph.edgeOffset(of: Int(declaration))
			let targets = world.edges(from: declaration)
			for (index, target) in targets.enumerated() {
				let bound = world.receives.boundFromScopeStruct(atEdge: edgeOffset + index)
				GenerationWork.record(1 + bound.count, by: .collectingValuesDeclaredInLibrary)
				// The scope’s fill edges follow its property edges (`SeamSiteWalk.filledHole(ofEdge:)`).
				let holeFilled = node.scope.hole(ofFillBeforeLast: targets.count - 1 - index)
				let targetNode = world.graph.nodes[Int(target)]
				// The node of an open place holds the type that declares the place, which the edge doesn’t build.
				if holeFilled != nil || targetNode.key.leaf == .none {
					let labelsHeld = holeFilled?.labelsHeldOnEveryWay ?? []
					let typeBuilt = targetNode.scope.instantiable.concreteInstantiable
					labelsHeldByCalledLibraryByType[typeBuilt] = labelsHeldByCalledLibraryByType[typeBuilt]?.intersection(labelsHeld) ?? labelsHeld
				}
				// Only a fill binds such values.
				guard !bound.isEmpty else { continue }
				let fields = holeFilled?.fields ?? []
				GenerationWork.record(fields.count, by: .collectingValuesDeclaredInLibrary)
				let fieldByLabel = fields.reduce(into: [String: SeamSignature.Hole.Field]()) { $0[$1.property.label] = $1 }
				for property in bound {
					let label = world.propertyTable[Int(property)].label
					let field = fieldByLabel[label]
					let declaration = field.map { Declaration(type: $0.declaringType, location: $0.declarationLocation) }
					labelsBoundByEdge[edgeOffset + index, default: []].insert(label)
					sources.append(LabelSource(label: label, declaration: declaration, lazyWrapper: nil, beginning: .handedTo(row: Int(target))))
					if let field, let declaration, field.isReceivedOnlyIfAvailable {
						receivesOfCalledLibraries.append((Int(target), label, declaration))
					}
				}
			}
			for dependency in node.scope.instantiable.dependencies {
				switch dependency.source {
				case .forwarded where declaration == root:
					// The seam's caller forwards it, and so holds it too.
					labelsHandedByCaller.insert(dependency.property.label)
				case .instantiated, .forwarded, .aliased:
					let declarationOfValue = Declaration(type: node.scope.instantiable.concreteInstantiable, location: dependency.declarationLocation)
					let instanceProperty = dependency.property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding
					sources.append(LabelSource(
						label: dependency.property.label,
						declaration: declarationOfValue,
						lazyWrapper: instanceProperty != nil && dependency.property.propertyType.isSendable ? dependency.property : nil,
						beginning: .declaredBy(row: Int(declaration)),
					))
					for property in [dependency.property, instanceProperty].compactMap(\.self) where declarationByProperty[property] == nil {
						declarationByProperty[property] = declarationOfValue
					}
				case .received:
					break
				}
			}
		}
		self.declarationByProperty = declarationByProperty
		self.labelsHeldByCalledLibraryByType = labelsHeldByCalledLibraryByType
		receiveOfCalledLibraryByRow = receivesOfCalledLibraries.reduce(into: [:]) { receivesByRow, labelHanded in
			guard receivesByRow[labelHanded.row]?[labelHanded.label] == nil else { return }
			receivesByRow[labelHanded.row, default: [:]][labelHanded.label] = labelHanded.receive
		}
		let declarationAboveByRow = Self.declarationAboveByRow(from: sources, labelsHandedByCaller: labelsHandedByCaller, labelsBoundByEdge: labelsBoundByEdge, tree: tree, in: world)
		self.declarationAboveByRow = declarationAboveByRow
		columnsNotAlwaysHandedByVariant = Self.columnsNotAlwaysHandedByVariant(declarationAboveByRow: declarationAboveByRow, tree: tree, in: world)
	}

	/// By function that a closing call makes `@Sendable`, the values it takes only if available that are spelled without a `?`, as a
	/// receive under another name spells them, and that some call hands nothing: the call finds no declaration, so it passes
	/// `nil`, or the seam’s or mock’s own optional parameter. Where every call hands a declaration, a caller’s type may require the value.
	///
	/// Follows the calls of this tree alone, since a mock that shares functions with another may hand them less. Reads each
	/// source of each call once, and nothing where no such value is spelled so.
	private static func columnsNotAlwaysHandedByVariant(declarationAboveByRow: [Int: [String: DeclarationAbove]], tree: TypeFactsTree, in world: TypeFactsGraph) -> [VariantID: Set<Int32>] {
		var columnsByVariant = [VariantID: [Int32]]()
		for variant in tree.variants where tree.isMadeSendableByClosingCall(variant, in: world) {
			let row = Int(world.declaration(of: variant))
			guard let declarationAboveByLabel = declarationAboveByRow[row] else { continue }
			let columns = world.receives.receivedIncludingFills(inRow: row)
			GenerationWork.record(columns.count, by: .collectingValuesDeclaredInLibrary)
			let required = Set(world.receives.requiredIncludingFills.columns(inRow: row))
			let columnsSpelledAlwaysThere = columns.filter { column in
				let property = world.propertyTable[Int(column)]
				return !required.contains(column) && (!property.typeDescription.isOptional || declarationAboveByLabel[property.label]?.lazyWrapper != nil) && declarationAboveByLabel[property.label] != nil
			}
			if !columnsSpelledAlwaysThere.isEmpty {
				columnsByVariant[variant] = Array(columnsSpelledAlwaysThere)
			}
		}
		guard !columnsByVariant.isEmpty else { return [:] }

		/// A read of a variant, by its position among the variant’s reads.
		struct ReadOfVariant: Hashable {
			let variant: VariantID
			let position: Int
		}
		var readsNotAlwaysHanded = Set<ReadOfVariant>()
		var readsHandedOnByRead = [ReadOfVariant: [ReadOfVariant]]()
		var pending = [ReadOfVariant]()
		func handNothing(to read: ReadOfVariant) {
			if readsNotAlwaysHanded.insert(read).inserted {
				pending.append(read)
			}
		}
		for (position, _) in world.keys(of: tree.rootVariant).enumerated() {
			handNothing(to: ReadOfVariant(variant: tree.rootVariant, position: position))
		}
		for caller in tree.variants {
			for (edgeIndex, callee) in world.calls(of: caller).enumerated() {
				let sources = world.sources(ofCall: edgeIndex, of: caller)
				GenerationWork.record(1 + sources.count, by: .collectingValuesDeclaredInLibrary)
				for (position, source) in sources.enumerated() {
					let read = ReadOfVariant(variant: callee, position: position)
					switch source.kind {
					case .none:
						handNothing(to: read)
					case .bound:
						break
					case .passedThrough:
						readsHandedOnByRead[ReadOfVariant(variant: caller, position: Int(source.payload)), default: []].append(read)
					}
				}
			}
		}
		while let read = pending.popLast() {
			for readHandedOn in readsHandedOnByRead[read] ?? [] {
				handNothing(to: readHandedOn)
			}
		}

		return columnsByVariant.reduce(into: [:]) { columnsNotAlwaysHandedByVariant, entry in
			let (variant, columns) = entry
			let reads = world.reads(of: world.declaration(of: variant))
			GenerationWork.record(reads.count, by: .collectingValuesDeclaredInLibrary)
			let readsNotAlwaysHandedOfVariant = Set(reads.enumerated().filter { position, _ in
				readsNotAlwaysHanded.contains(ReadOfVariant(variant: variant, position: position))
			}.map { world.readTable[Int($0.element)] })
			// A production world reads a label only if available once per form, a mock’s world once for all its forms (`Read.form`).
			columnsNotAlwaysHandedByVariant[variant] = Set(columns.filter { column in
				let label = world.propertyFacts.labels[Int(column)]
				let form = world.propertyFacts.unwrapped[Int(column)]
				return [ReadChannel.optional, .optionalValue].contains { channel in
					[form, -1].contains { readsNotAlwaysHandedOfVariant.contains(Read(channel, label: label, form: $0)) }
				}
			})
		}
	}

	/// By label, what declares it above each row that receives it: from `sources` down the edges for as long as each row beneath
	/// receives the label, up to an edge that binds it anew (`labelsBoundByEdge`). Where several declarations reach a row on
	/// different ways, the first in source order, since the order in which the tree lists its types follows the order of their
	/// properties. Reads each edge once per label that some row receives, and once more where a later declaration has another form.
	private static func declarationAboveByRow(from sources: [LabelSource], labelsHandedByCaller: Set<String>, labelsBoundByEdge: [Int: Set<String>], tree: TypeFactsTree, in world: TypeFactsGraph) -> [Int: [String: DeclarationAbove]] {
		let labelsReceivedByRow = tree.declarations.reduce(into: [Int: Set<String>]()) { labelsByRow, declaration in
			let columns = world.receives.receivedIncludingFills(inRow: Int(declaration))
			GenerationWork.record(1 + columns.count, by: .collectingValuesDeclaredInLibrary)
			labelsByRow[Int(declaration)] = Set(columns.map { world.propertyTable[Int($0)].label })
		}
		let labelsReceived = labelsReceivedByRow.values.reduce(into: Set<String>()) { $0.formUnion($1) }
		var declarationAboveByRow = [Int: [String: DeclarationAbove]]()
		var pending = [Int]()
		for source in sources.filter({ labelsReceived.contains($0.label) }).sorted(by: { Dependency.DeclarationLocation.precedesInSourceOrder($0.declaration?.location, $1.declaration?.location) }) {
			let label = source.label
			let lazyWrapper = labelsHandedByCaller.contains(label) ? nil : source.lazyWrapper
			func hand(to row: Int) {
				guard labelsReceivedByRow[row]?.contains(label) == true else { return }
				if let declarationAbove = declarationAboveByRow[row]?[label] {
					guard declarationAbove.lazyWrapper != nil, declarationAbove.lazyWrapper != lazyWrapper else { return }
					declarationAboveByRow[row]?[label]?.lazyWrapper = nil
				} else {
					declarationAboveByRow[row, default: [:]][label] = DeclarationAbove(declaration: source.declaration, lazyWrapper: lazyWrapper)
				}
				pending.append(row)
			}
			switch source.beginning {
			case let .declaredBy(row):
				pending.append(row)
			case let .handedTo(row):
				hand(to: row)
			}
			while let row = pending.popLast() {
				let edgeOffset = world.graph.edgeOffset(of: row)
				let targets = world.edges(from: Int32(row))
				GenerationWork.record(1 + targets.count, by: .collectingValuesDeclaredInLibrary)
				for (index, target) in targets.enumerated() where labelsBoundByEdge[edgeOffset + index]?.contains(label) != true {
					hand(to: Int(target))
				}
			}
		}
		return declarationAboveByRow
	}

	/// What the function of `variant` takes from above and some type above it in the tree declares, one value per label, in label order;
	/// empty for a function that no closing call makes `@Sendable`. The function takes what its own type receives and what
	/// anything it builds receives, so it has each value in hand where it fills a place.
	///
	/// A value that no type above the function declares is the seam's own parameter, whatever other types of the tree declare one
	/// of its name. The seam's caller holds it, and what fills a place reads it there, so a level that listed it would hide it
	/// from every place beneath. Where the types receive one label in several forms, the function takes the form that gives them
	/// all: a lazy wrapper rather than its instance, and a value something requires rather than one received only if available.
	/// A value that every type receives only if available is `nil` where nothing above declares it, and so is a read of the
	/// level's value beneath it, as in one module.
	/// Such a value is left out where the function’s type is built only as the fill of places of called libraries that all hold
	/// the value itself: what the calling module fills beneath reads it there, also where it requires the value, and a level that
	/// listed the optional would hide it.
	func values(atVariant variant: VariantID) -> [Value] {
		let declarationAboveByLabel = declarationAboveByRow[Int(world.declaration(of: variant))] ?? [:]
		let labelsNotAlwaysHanded = Set((columnsNotAlwaysHandedByVariant[variant] ?? []).map { world.propertyTable[Int($0)].label })
		return valuesReceived(atVariant: variant).map { value in
			if let declarationAbove = declarationAboveByLabel[value.property.label], let lazyWrapper = declarationAbove.lazyWrapper, let declaration = declarationAbove.declaration, lazyWrapper.asLazilyInstantiatedInstanceProperty == value.property.asUnwrappedProperty, !labelsNotAlwaysHanded.contains(lazyWrapper.label) {
				Value(property: lazyWrapper, isOnlyIfAvailable: false, declaration: declaration, declarationAbove: nil, receiveOfCalledLibrary: nil)
			} else {
				value
			}
		}
	}

	/// `values(atVariant:)` in the forms in which the types receive them.
	private func valuesReceived(atVariant variant: VariantID) -> [Value] {
		let row = Int(world.declaration(of: variant))
		guard let declarationAboveByLabel = declarationAboveByRow[row], variant != tree.rootVariant, tree.isMadeSendableByClosingCall(variant, in: world) else { return [] }
		let columns = world.receives.receivedIncludingFills(inRow: row)
		GenerationWork.record(columns.count, by: .collectingValuesDeclaredInLibrary)
		let required = Set(world.receives.requiredIncludingFills.columns(inRow: row))
		let instantiable = world.graph.nodes[row].scope.instantiable
		let labelsHeldByCalledLibrary = labelsHeldByCalledLibraryByType[instantiable.concreteInstantiable] ?? []
		var valueByLabel = [String: Value]()
		for column in columns {
			let property = world.propertyTable[Int(column)]
			guard let declarationAbove = declarationAboveByLabel[property.label], required.contains(column) || !labelsHeldByCalledLibrary.contains(property.label), let declaration = declarationByProperty[property] ?? declarationByProperty[property.asUnwrappedProperty] else { continue }
			let value = Value(
				property: columnsNotAlwaysHandedByVariant[variant]?.contains(column) == true && !property.typeDescription.isOptional ? property.asOptionalProperty : property,
				isOnlyIfAvailable: !required.contains(column),
				declaration: instantiable.dependencies.first { $0.source.isReceived && $0.property.label == property.label }.map { ownReceive in
					Declaration(type: instantiable.concreteInstantiable, location: ownReceive.declarationLocation)
				} ?? declaration,
				declarationAbove: required.contains(column) ? declarationAbove.declaration : nil,
				receiveOfCalledLibrary: required.contains(column) ? nil : receiveOfCalledLibraryByRow[row]?[property.label],
			)
			if valueByLabel[property.label].map({ value.givesMoreForms(than: $0) }) ?? true {
				valueByLabel[property.label] = value
			}
		}
		return valueByLabel.values.filter { value in
			!value.isOnlyIfAvailable || labelsReceivedOnlyIfAvailable?.contains(value.property.label) != false
		}.sorted { $0.property.label < $1.property.label }
	}

	/// The labels of the values that the functions of each type take only if available, for the types that have any.
	var labelsTakenOnlyIfAvailableByType: [TypeDescription: Set<String>] {
		guard !declarationByProperty.isEmpty else { return [:] }
		return tree.variants.reduce(into: [:]) { labelsByType, variant in
			let labels = valuesReceived(atVariant: variant).filter(\.isOnlyIfAvailable).map(\.property.label)
			guard !labels.isEmpty else { return }
			labelsByType[world.graph.nodes[Int(world.declaration(of: variant))].scope.instantiable.concreteInstantiable, default: []].formUnion(labels)
		}
	}

	/// Of the labels that types take only if available (`labelsByType`), those that some place beneath such a type goes without,
	/// where no level lists them: some way there hands the value on not at all, only if available, or from an earlier round. So
	/// does a way through a plain level that a `@Sendable` function makes anew, where the type that declares the value can't hand
	/// it on.
	///
	/// A place that no level hands the value at all goes without it only where a type above the place declares it. Elsewhere the
	/// value is the seam’s own parameter, which the seam’s caller holds, and a level that listed it would hide it there.
	static func labelsLacking(atPlaces holes: [SeamSignature.Hole], scopeEnums: [SeamSignature.ScopeEnum], of seam: TypeDescription, among labelsByType: [TypeDescription: Set<String>], instantiables: [TypeDescription: Instantiable]) -> Set<String> {
		var labelsLacking = Set<String>()
		let labelsTaken = labelsByType.values.reduce(into: Set<String>()) { $0.formUnion($1) }
		var labelsDeclaredByType = [TypeDescription: Set<String>]()
		func labelsDeclared(by type: TypeDescription) -> Set<String> {
			if let labels = labelsDeclaredByType[type] {
				return labels
			} else {
				let dependencies = instantiables[type]?.dependencies ?? []
				GenerationWork.record(1 + dependencies.count, by: .collectingValuesDeclaredInLibrary)
				let labels = Set(dependencies.filter { !$0.source.isReceived }.map(\.property.label)).intersection(labelsTaken)
				labelsDeclaredByType[type] = labels
				return labels
			}
		}
		for hole in holes {
			GenerationWork.record(1 + hole.typesToOwner.count + hole.fields.count, by: .collectingValuesDeclaredInLibrary)
			var labels = hole.typesToOwner.reduce(into: Set<String>()) { $0.formUnion(labelsByType[$1.type] ?? []) }
			guard !labels.isEmpty else { continue }
			let labelsOfEarlierRounds = Set(hole.cycleReentryDeclarations.map(\.property.label) + hole.reenteringCallDeclarations.map(\.property.label))
			labels.subtract(hole.fields.filter { field in
				!field.isReceivedOnlyIfAvailable && !field.property.typeDescription.isOptional && !labelsOfEarlierRounds.contains(field.property.label)
			}.map(\.property.label))
			let labelsHandedOn = Set(hole.fields.map(\.property.label))
			let labelsDeclaredAbove = ([seam] + hole.typesToOwner.map(\.type)).reduce(into: Set<String>()) { $0.formUnion(labelsDeclared(by: $1)) }
			labelsLacking.formUnion(labels.filter { labelsHandedOn.contains($0) || labelsDeclaredAbove.contains($0) })
		}
		for scopeEnum in scopeEnums where scopeEnum.key.isSendable {
			guard let type = scopeEnum.key.describedType else { continue }
			GenerationWork.record(1 + scopeEnum.cases.count, by: .collectingValuesDeclaredInLibrary)
			let labels = labelsDeclared(by: type)
			guard !labels.isEmpty else { continue }
			for enumCase in scopeEnum.cases {
				guard case let .nested(level, _, _) = enumCase.kind, !level.isSendable else { continue }
				labelsLacking.formUnion(labels.subtracting(enumCase.values?.fields.map(\.property.label) ?? []))
			}
		}
		return labelsLacking
	}

	/// `values(atVariant:)` as the declarations a level lists, but for a label in `labelsBound`, which the function binds
	/// otherwise.
	func declarations(atVariant variant: VariantID, labelsBound: Set<String>, drafter: SeamPlacesDeclarationDrafter) -> [SeamSignature.Places.Declaration] {
		values(atVariant: variant).filter { !labelsBound.contains($0.property.label) }.map { value in
			let fieldAccess = drafter.access?.access(of: value.property, declaredBy: value.declaration.type)
			let declaration = value.receiveOfCalledLibrary ?? value.declarationAbove ?? value.declaration
			return SeamSignature.Places.Declaration(
				field: SeamSignature.Hole.Field(
					property: value.property,
					access: fieldAccess?.level ?? .internal,
					accessCause: fieldAccess?.cause,
					declaringType: declaration.type,
					declarationLocation: declaration.location,
					isReceivedOnlyIfAvailable: value.isOnlyIfAvailable,
					parameterTakingType: nil,
					isSeamParameter: false,
				),
				isBoundBeforeNextProperty: true,
				builtAfter: nil,
				reason: .other,
				isForwarded: false,
				cycleParameterOrigin: nil,
				alias: nil,
				isBoundFromCallersArgument: false,
				isCycleParameter: false,
				isReboundByBuilderFunction: false,
				isFieldOfSeamParameter: false,
				fillFieldHiding: nil,
				buildability: nil,
			)
		}
	}

	private let world: TypeFactsGraph
	private let tree: TypeFactsTree
	private let labelsReceivedOnlyIfAvailable: Set<String>?
	/// What the types of the tree declare, but for what the seam's caller forwards, each with the first type that does.
	private let declarationByProperty: [Property: Declaration]
	/// By label that some type above each row declares and the row receives, that declaration; `nil` where the library
	/// that hands the row the label lists no field of it.
	private let declarationAboveByRow: [Int: [String: DeclarationAbove]]
	/// By label, where a library that the tree calls receives a value only if available that it hands the row, which fills its
	/// place.
	private let receiveOfCalledLibraryByRow: [Int: [String: Declaration]]
	/// For each type that the tree builds only as the fill of a place of a library that the tree calls, the labels of the values
	/// that every such place holds for certain on every way to it.
	private let labelsHeldByCalledLibraryByType: [TypeDescription: Set<String>]
	/// The values that a function takes only if available and some call doesn’t hand it, spelled without a `?`
	/// (`columnsNotAlwaysHandedByVariant(declarationAboveByRow:tree:in:)`).
	private let columnsNotAlwaysHandedByVariant: [VariantID: Set<Int32>]

	/// Where a type of the tree declares a value.
	struct Declaration {
		let type: TypeDescription
		let location: Dependency.DeclarationLocation?
	}

	/// Where the tree begins to hand a label down.
	private struct LabelSource {
		enum Beginning {
			/// The type that declares the label, which hands it to what it builds.
			case declaredBy(row: Int)
			/// What fills a place of a library that the tree calls, which that library hands the label.
			case handedTo(row: Int)
		}

		let label: String
		let declaration: Declaration?
		/// What the type declares, if that is a `Sendable` lazy wrapper whose instance can be received.
		let lazyWrapper: Property?
		let beginning: Beginning
	}

	/// What declares a label above a row.
	private struct DeclarationAbove {
		let declaration: Declaration?
		/// The `Sendable` lazy wrapper that every declaration above the row is.
		var lazyWrapper: Property?
	}

	/// A value the function of a scope takes from above it.
	struct Value {
		let property: Property
		/// Whether nothing the function builds requires it.
		let isOnlyIfAvailable: Bool
		/// The receive of the function's own type, or, where only something beneath receives the value, where the library
		/// declares it.
		let declaration: Declaration
		/// Of a value that something the function builds requires, the declaration above the function that an error names. Each type
		/// that the value passes on the way down receives it too, and which of them have a level of their own follows the order of
		/// the properties that open a loop.
		let declarationAbove: Declaration?
		/// Where the value reaches the function only as an optional because a library that it fills a place of receives it only
		/// if available, that receive: the one to change for a reader that requires the value.
		let receiveOfCalledLibrary: Declaration?

		/// Whether reads of other forms of the label find more in this value than in `other`.
		func givesMoreForms(than other: Value) -> Bool {
			if isOnlyIfAvailable == other.isOnlyIfAvailable {
				property.propertyType.isLazilyInstantiated && !other.property.propertyType.isLazilyInstantiated
			} else {
				!isOnlyIfAvailable
			}
		}
	}
}
