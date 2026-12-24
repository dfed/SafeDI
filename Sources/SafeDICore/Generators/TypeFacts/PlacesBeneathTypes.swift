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

/// The open places beneath each declaration of a module, places no type of the module fills, and the builders a library or a
/// public mock takes for those beneath its own root (`builders(ofRoot:of:besides:scopeTypeNames:proof:instantiables:)`).
///
/// Worked out once for the module, whatever the number of its libraries and mocks. Every row is keyed by a declaration and
/// whether it is built inside a `@Sendable` function, never by a root, and holds each kind of place beneath it once. A root
/// reads its own row, and one more where its type stands in a loop, so its work grows with its own list alone.
struct PlacesBeneathTypes: Sendable {
	/// An open place, or a place of a called library or public mock that the call passes on to its own caller.
	struct Place: Sendable {
		/// The declaration that holds the place or makes the call that passes it on.
		let declaration: Int
		/// The type that declares the place.
		let ownerType: TypeDescription
		let property: Property
		let holeType: SeamSignature.HoleType
		let erasedToConcreteExistential: Bool
		let declarationLocation: Dependency.DeclarationLocation?
		/// What a call passes on, or `nil` for a place the declaration holds itself.
		let passedOn: PassedOn?
	}

	/// A place of a called type that a call passes on to its own caller, through one of the called type's builders: a place that
	/// two of them reach is passed on twice.
	struct PassedOn: Sendable {
		let hole: SeamSignature.Hole
		/// The key of the root enum of the called type's builder that reaches the place.
		let builderKey: SeamSignature.ScopeEnum.Key
		/// The enum beneath that root enum whose case builds the place, and the case's name.
		let member: (enumKey: SeamSignature.ScopeEnum.Key, caseName: String)
	}

	/// A place beneath a root, with the builders that are asked for it.
	struct PlaceBeneath: Sendable {
		let place: Place
		/// Whether some way to the place builds it outside every `@Sendable` function, with the plain builder.
		fileprivate(set) var takesPlainBuilder: Bool
		/// Whether some way to the place builds it with the `Sendable` builder.
		fileprivate(set) var takesSendableBuilder: Bool
	}

	/// What a builder's form, type and access follow from: places that are alike in it are one kind, wherever they stand.
	private struct Kind: Hashable {
		let holeType: SeamSignature.HoleType
		/// Whether the place takes the `@Sendable` builder wherever it stands.
		let isSendable: Bool
		/// The type of the property that holds the place.
		let propertyType: TypeDescription
		let origin: Origin

		/// Whether the place is held in a wrapper that is not `Sendable` and that hands its builder a value.
		var isHeldPlainlyAndForwardsValue: Bool {
			switch origin {
			case .own:
				!isSendable && propertyType.propertyType.isAnyInstantiator && propertyType.forwardedTypeOfWrapper != nil
			case .passedOn:
				false
			}
		}

		enum Origin: Hashable {
			case own(ownerModuleName: String?)
			case passedOn(calledType: TypeDescription, access: AccessLevel, accessCause: TypeAccessProof.Cause?)
		}
	}

	/// Columns that say which numbers below a count a row holds, one for each bit of a number that is set and one for each that is
	/// not. Two numbers differ in a bit, so a union of rows that holds another number, or two, holds a column that says so, and
	/// the columns grow with the count's logarithm, not with the count.
	private struct NumberColumns {
		init(startingAt start: Int32, count: Int) {
			let bitCount = Int32(Int.bitWidth - (count - 1).leadingZeroBitCount)
			range = start..<(start + 2 * bitCount)
		}

		let range: Range<Int32>

		func columns(of number: Int32) -> [Int32] {
			(0..<Int32(range.count / 2)).map { bit in range.lowerBound + 2 * bit + (number >> bit) & 1 }
		}

		/// Whether `row` holds two numbers.
		func holdTwo(in row: Set<Int32>) -> Bool {
			stride(from: range.lowerBound, to: range.upperBound, by: 2).contains { row.contains($0) && row.contains($0 + 1) }
		}

		/// Whether `row` holds a number that is not `number`.
		func holdAnother(than number: Int32, in row: Set<Int32>) -> Bool {
			!Set(range).subtracting(columns(of: number)).isDisjoint(with: row)
		}
	}

	init(in declarations: TypeFactsModuleDeclarations) {
		let nodes = declarations.graph.nodes
		var kinds = TypeFactsInterner<Kind>()
		var ownPlaces = [[Place]](repeating: [], count: nodes.count)
		var ownKinds = [[Int32]](repeating: [], count: nodes.count)
		var ways = [[(target: Int, isSendable: Bool)]](repeating: [], count: nodes.count)
		// A fill is built where its call's caller hands it over, so what leads back through one closes no loop of the module's own.
		var waysThroughNoFill = [Set<Int>](repeating: [], count: nodes.count)
		// The place that each way of a call fills, by the way's position.
		var filledSites = [[(way: Int, site: SeamSignature.Hole.Site)]](repeating: [], count: nodes.count)
		for (declaration, node) in nodes.enumerated() where node.key.leaf == .none {
			for child in declarations.children(of: declaration) {
				let childNode = nodes[child.declaration]
				switch childNode.key.leaf {
				case .hole:
					guard let property = childNode.property else { continue }
					let place = Place(of: property, erasedToConcreteExistential: childNode.key.erasedToConcreteExistential, heldBy: node.scope.instantiable, at: declaration)
					ownPlaces[declaration].append(place)
					ownKinds[declaration].append(kinds.id(of: Kind(
						holeType: place.holeType,
						isSendable: property.propertyType.isSendable,
						propertyType: property.typeDescription,
						origin: .own(ownerModuleName: node.scope.instantiable.moduleName),
					)))
				case .alias:
					break
				case .none:
					// A public mock's call decides for each of its fills on its own way there, not once for the call.
					if let filledHole = child.filledHole, node.scope.publicMockCall == nil {
						filledSites[declaration].append((ways[declaration].count, filledHole.site))
					}
					ways[declaration].append((child.declaration, child.filledHole?.isSendable == true || TypeFactsGraph.opens(childNode).isSendable))
					if !node.key.isFill, !childNode.key.isFill {
						waysThroughNoFill[declaration].insert(child.declaration)
					}
				}
			}
			for (passedOn, builder) in Self.placesPassedOn(by: node.scope) {
				ownPlaces[declaration].append(Place(passingOn: passedOn, at: declaration))
				ownKinds[declaration].append(kinds.id(of: Kind(
					holeType: builder.enumKey.holeType,
					isSendable: builder.enumKey.isSendable,
					propertyType: passedOn.hole.property.typeDescription,
					origin: .passedOn(calledType: builder.enumKey.seamType, access: builder.tierAccess, accessCause: builder.accessCause),
				)))
			}
		}

		let fillWork = Self.buildInsideWhatIsFilledAgainInside(filling: filledSites, along: &ways)

		// Every way into a loop that some way round goes through a `@Sendable` function leads inside one.
		let loops = ScopeGenerator.stronglyConnectedComponents(of: waysThroughNoFill)
		var loopsWithSendableWay = Set<Int>()
		for (declaration, ways) in ways.enumerated() {
			for way in ways where way.isSendable && loops[way.target] == loops[declaration] {
				loopsWithSendableWay.insert(loops[declaration])
			}
		}
		var membersByLoop = [Int: [Int]]()
		var loopsByType = [TypeDescription: [Int]]()
		for (declaration, node) in nodes.enumerated() where node.property != nil && node.key.leaf == .none && !node.key.isFill && loopsWithSendableWay.contains(loops[declaration]) {
			let loop = loops[declaration]
			membersByLoop[loop, default: []].append(declaration)
			let type = node.scope.instantiable.concreteInstantiable
			if loopsByType[type]?.contains(loop) != true {
				loopsByType[type, default: []].append(loop)
			}
		}

		// The declaration each loop is entered at, by its number in the loop.
		var entryColumnsByLoop = [Int: NumberColumns]()
		var entryNumberByDeclaration = [Int32](repeating: 0, count: nodes.count)
		var columnCount = Int32(2 * kinds.values.count)
		for loop in membersByLoop.keys.sorted() {
			let members = membersByLoop[loop, default: []]
			for (number, member) in members.enumerated() {
				entryNumberByDeclaration[member] = Int32(number)
			}
			let columns = NumberColumns(startingAt: columnCount, count: members.count)
			entryColumnsByLoop[loop] = columns
			columnCount = columns.range.upperBound
		}
		// The type that holds each place inside a `@Sendable` function, for the kinds of place whose builder takes a value and
		// that a root's type holds, by its number among the types that hold the kind.
		let rootTypes = Set(declarations.roots.map { nodes[$0].scope.instantiable.concreteInstantiable })
		var holderNumbersByKind = [Int32: [TypeDescription: Int32]]()
		for (declaration, node) in nodes.enumerated() {
			for kind in ownKinds[declaration] where kinds.values[Int(kind)].isHeldPlainlyAndForwardsValue {
				let holder = node.scope.instantiable.concreteInstantiable
				let number = Int32(holderNumbersByKind[kind]?.count ?? 0)
				if holderNumbersByKind[kind]?[holder] == nil {
					holderNumbersByKind[kind, default: [:]][holder] = number
				}
			}
		}
		var holderColumnsByKind = [Int32: NumberColumns]()
		for kind in holderNumbersByKind.keys.sorted() {
			let holderNumbers = holderNumbersByKind[kind, default: [:]]
			if holderNumbers.keys.contains(where: rootTypes.contains) {
				let columns = NumberColumns(startingAt: columnCount, count: holderNumbers.count)
				holderColumnsByKind[kind] = columns
				columnCount = columns.range.upperBound
			}
		}

		// The states: each declaration built outside a `@Sendable` function, and inside one.
		let graph = OrderedGraph<Int32>(roots: Array(0..<Int32(2 * nodes.count))) { state in
			let (declaration, inside) = Int(state).quotientAndRemainder(dividingBy: 2)
			return ways[declaration].map { way in
				Int32(2 * way.target + (inside == 1 || way.isSendable || loopsWithSendableWay.contains(loops[way.target]) ? 1 : 0))
			}
		}
		var rowByState = [Int32](repeating: 0, count: graph.nodes.count)
		for (row, state) in graph.nodes.enumerated() {
			rowByState[Int(state)] = Int32(row)
		}
		let beneath = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: graph.nodes.count, columnCount: Int(columnCount)) { row, insert in
				let (declaration, inside) = Int(graph.nodes[row]).quotientAndRemainder(dividingBy: 2)
				for kind in ownKinds[declaration] {
					insert(2 * kind + (inside == 1 || kinds.values[Int(kind)].isSendable ? 1 : 0))
					if inside == 1, let columns = holderColumnsByKind[kind], let number = holderNumbersByKind[kind]?[nodes[declaration].scope.instantiable.concreteInstantiable] {
						columns.columns(of: number).forEach(insert)
					}
				}
				for way in ways[declaration] where loops[way.target] != loops[declaration] {
					entryColumnsByLoop[loops[way.target]]?.columns(of: entryNumberByDeclaration[way.target]).forEach(insert)
				}
			},
			hidden: BitRows(rowCount: graph.nodes.count, columnCount: Int(columnCount)) { _, _ in },
		)
		rows = beneath.rows
		self.rowByState = rowByState
		self.kinds = kinds.values
		self.graph = graph
		ownPlaceKinds = ownKinds
		self.ownPlaces = ownPlaces
		self.loopsByType = loopsByType
		self.entryColumnsByLoop = entryColumnsByLoop
		self.holderNumbersByKind = holderNumbersByKind
		self.holderColumnsByKind = holderColumnsByKind

		// What the members of each loop build outside a `@Sendable` function, as if each were built outside one.
		let kindColumnCount = Int32(2 * kinds.values.count)
		var work = fillWork + beneath.work + graph.nodes.count + ownKinds.reduce(ways.reduce(0) { $0 + $1.count }) { $0 + $1.count }
		columnsBuiltPlainlyByLoop = membersByLoop.mapValues { members in
			var columns = Set<Int32>()
			for member in members {
				let row = beneath.rows.columns(inRow: Int(rowByState[2 * member]))
				work += row.count
				columns.formUnion(row.lazy.filter { $0 < kindColumnCount && $0 % 2 == 0 })
			}
			return columns
		}
		GenerationWork.record(work, by: .listingPlacesBeneathTypes)
	}

	/// The places that each declaration of the module, by its index, holds itself or passes on from a call it is, in the order
	/// it builds them.
	let ownPlaces: [[Place]]

	/// The places beneath the declaration at `root`, each once: a declaration's own before those of its children, and those in the
	/// order the declaration builds them (`TypeFactsModuleDeclarations.children(of:)`), at the first way that leads there.
	///
	/// It steps into no declaration without a place beneath it, so its work is that of the levels that lead to the places. The plain
	/// builder that only a mock's own type in a loop asks for (`builders(ofRoot:of:besides:scopeTypeNames:proof:instantiables:)`)
	/// is not among the answers, which hold what the ways ask for.
	func places(beneathRoot root: Int) -> [PlaceBeneath] {
		var found = [PlaceBeneath]()
		// Where `found` holds each declaration's first own place.
		var firstIndexByDeclaration = [Int: Int]()
		var visitedRows = Set<Int32>()
		var rowsToVisit = [rowByState[2 * root]]
		var work = 0
		while let row = rowsToVisit.popLast() {
			guard visitedRows.insert(row).inserted else { continue }
			let (declaration, inside) = Int(graph.nodes[Int(row)]).quotientAndRemainder(dividingBy: 2)
			let firstIndex = firstIndexByDeclaration[declaration] ?? found.count
			if firstIndexByDeclaration.updateValue(firstIndex, forKey: declaration) == nil {
				found.append(contentsOf: ownPlaces[declaration].map { PlaceBeneath(place: $0, takesPlainBuilder: false, takesSendableBuilder: false) })
			}
			for (position, kind) in ownPlaceKinds[declaration].enumerated() {
				if inside == 1 || kinds[Int(kind)].isSendable {
					found[firstIndex + position].takesSendableBuilder = true
				} else {
					found[firstIndex + position].takesPlainBuilder = true
				}
			}
			let ways = graph.edgeIndices(from: Int(row))
			work += 1 + ways.count + ownPlaceKinds[declaration].count
			for way in ways.reversed() where leadsToPlace(fromRow: Int(graph.edgeTargets[way])) {
				rowsToVisit.append(graph.edgeTargets[way])
			}
		}
		GenerationWork.record(work, by: .listingPlacesBeneathTypes)
		return found
	}

	/// Whether a place stands beneath the state of `row`.
	private func leadsToPlace(fromRow row: Int) -> Bool {
		rows.columns(inRow: row).contains { $0 < Int32(2 * kinds.count) }
	}

	/// A builder that a library or a public mock takes for the places beneath it.
	struct Builder: Sendable {
		/// The key of the root enum the builder is handed.
		let enumKey: SeamSignature.ScopeEnum.Key
		/// The label the widest tier takes the builder under.
		let label: String
		/// The label each narrower tier takes the builder under, where it differs from `label`.
		let narrowerTierLabels: [AccessLevel: String]
		/// The parameter's type, as the initializer only generated code calls spells it.
		let parameterType: TypeDescription
		/// The parameter's type, as the initializer people call spells it.
		let readableParameterType: TypeDescription
		/// The access each tier that takes the builder must have no more than.
		let tierAccess: AccessLevel
		/// How the narrowest type the builder's type names is proven, or `nil` when every type it names is `public`.
		let accessCause: TypeAccessProof.Cause?
		/// The called type whose builder narrows this one, or `nil` when a place does.
		let narrowingInnerSeam: TypeDescription?
	}

	/// The builders that `seam`, a library's type or a public mock's whose root is the declaration at `root`, takes, in the
	/// order it takes them.
	/// - Parameters:
	///   - parameters: The labels of its other parameters, each with the access of the narrowest tier that takes it, which the
	///     builders are named apart from.
	///   - instantiables: The declarations its module reads, by the types they fulfill.
	func builders(
		ofRoot root: Int,
		of seam: Instantiable,
		besides parameters: [(label: String, access: AccessLevel)],
		scopeTypeNames: DependencyTreeGenerator.ScopeTypeNames,
		proof: TypeAccessProof,
		instantiables: [TypeDescription: Instantiable],
	) -> [Builder] {
		let seamType = seam.concreteInstantiable
		let seamTypeAccess = DependencyTreeGenerator.parameterAccess(seam.effectiveTypeAccess)
		let row = Set(rows.columns(inRow: Int(rowByState[2 * root])))
		let columns = kindColumns(inRow: row, building: seamType)
		var kindsByHoleType = [SeamSignature.HoleType: (plain: [Int], sendable: [Int])]()
		for column in columns {
			let (kind, inside) = Int(column).quotientAndRemainder(dividingBy: 2)
			if inside == 1 {
				kindsByHoleType[kinds[kind].holeType, default: ([], [])].sendable.append(kind)
			} else {
				kindsByHoleType[kinds[kind].holeType, default: ([], [])].plain.append(kind)
			}
		}
		let holeTypes = kindsByHoleType.keys.sorted { ($0.instantiatedType.asSource, $0.builtType.asSource) < ($1.instantiatedType.asSource, $1.builtType.asSource) }
		let names = DependencyTreeGenerator.tierNames(of: holeTypes, parameters: parameters, widestTier: seamTypeAccess)
		var builders = [(plainLabel: String, builder: Builder)]()
		for holeType in holeTypes {
			let stem = names.stemByHoleType[holeType, default: ""]
			let (plain, sendable) = kindsByHoleType[holeType, default: ([], [])]
			let builtTypes = (plain + sendable).map { kinds[$0].propertyType.builtTypeOfWrapper }
			let builtType = (builtTypes.first ?? holeType.builtType).mostExplicitSpelling(among: builtTypes)
			for (isSendable, builtKinds) in [(false, plain), (true, sendable)] where !builtKinds.isEmpty {
				let enumName = "\(isSendable ? scopeTypeNames.sendable : scopeTypeNames.plain)\(stem)".spelledAsIdentifier
				let enumType: TypeDescription = scopeTypeNames.areQualified ? .nested(name: enumName, parentType: seamType, generics: []) : .simple(name: enumName, generics: [])
				let label = names.tiers[0].label(ofStem: stem, isSendable: isSendable)
				var narrowerTierLabels = [AccessLevel: String]()
				for tier in names.tiers.dropFirst() {
					let tierLabel = tier.label(ofStem: stem, isSendable: isSendable)
					if tierLabel != label {
						narrowerTierLabels[tier.tier] = tierLabel
					}
				}
				let access = Self.access(ofBuilderOf: builtKinds.map { kinds[$0] }, of: seam, seamTypeAccess: seamTypeAccess, proof: proof, instantiables: instantiables)
				builders.append((names.tiers[0].label(ofStem: stem, isSendable: false), Builder(
					enumKey: SeamSignature.ScopeEnum.Key(seamType: seamType, holeType: holeType, isSendable: isSendable),
					label: label,
					narrowerTierLabels: narrowerTierLabels,
					parameterType: ReservedName.levelType(ofEnum: enumType, built: builtType),
					readableParameterType: DependencyTreeGenerator.readableBuilderType(
						of: DependencyTreeGenerator.builderForm(ofPlacesTyped: builtKinds.filter { !isSendable || !isHeldInsideOnly(by: seamType, kind: $0, row: row) }.map { kinds[$0].propertyType }),
						returning: builtType,
						isSendable: isSendable,
					),
					tierAccess: access.level,
					accessCause: access.cause,
					narrowingInnerSeam: access.calledType,
				)))
			}
		}
		GenerationWork.record(columns.count + builders.count, by: .listingPlacesBeneathTypes)
		return builders.enumerated().sorted { ($0.element.plainLabel, $0.offset) < ($1.element.plainLabel, $1.offset) }.map(\.element.builder)
	}

	/// The columns of the kinds of places beneath a root that builds `type` and whose own row is `row`.
	///
	/// A root whose type also stands in a loop with a `Sendable` way round, entered at more than one declaration, takes a plain
	/// builder too for what the loop builds plainly: another entry leads back to the root's type from inside the loop.
	private func kindColumns(inRow row: Set<Int32>, building type: TypeDescription) -> [Int32] {
		var columns = row.filter { $0 < Int32(2 * kinds.count) }
		for loop in loopsByType[type, default: []] where entryColumnsByLoop[loop]?.holdTwo(in: row) == true {
			columns.formUnion(columnsBuiltPlainlyByLoop[loop, default: []])
		}
		return columns.sorted()
	}

	/// Whether every place of `kind` built inside a `@Sendable` function beneath a root that builds `type`, whose own row is
	/// `row`, is one `type` holds, which is built again there beneath itself. The builder's form doesn't follow such a place: the type a
	/// person writes takes no value for it.
	private func isHeldInsideOnly(by type: TypeDescription, kind: Int, row: Set<Int32>) -> Bool {
		guard let columns = holderColumnsByKind[Int32(kind)], let number = holderNumbersByKind[Int32(kind)]?[type] else { return false }
		return !columns.holdAnother(than: number, in: row)
	}

	/// Marks as `Sendable` each way from a library's call to a fill that something beneath the call asks for again from inside a
	/// `@Sendable` function: the function for the fill is then `@Sendable` itself, so what the fill builds is built inside one.
	///
	/// A place is filled by the caller's own type whichever call of the library fills it, so a call beneath that fills the same
	/// place asks for the fill again. The loops of all ways, those through fills included, are read once each, after those they
	/// lead to: which places the calls beneath fill, and which of them are filled inside a `@Sendable` function. A way marked
	/// adds the places filled beneath it to the latter, once.
	/// - Returns: The work done: each way, with the places filled beneath it.
	private static func buildInsideWhatIsFilledAgainInside(
		filling filledSites: [[(way: Int, site: SeamSignature.Hole.Site)]],
		along ways: inout [[(target: Int, isSendable: Bool)]],
	) -> Int {
		guard filledSites.contains(where: { !$0.isEmpty }) else { return 0 }
		var siteNumbers = TypeFactsInterner<SeamSignature.Hole.Site>()
		// Targets come before what leads to them, in the order the loops are named.
		let loops = ScopeGenerator.stronglyConnectedComponents(of: ways.map { Set($0.map(\.target)) })
		var membersByLoop = [[Int]](repeating: [], count: (loops.max() ?? 0) + 1)
		for (declaration, loop) in loops.enumerated() {
			membersByLoop[loop].append(declaration)
		}
		var filledBeneathLoop = [Set<Int32>]()
		var filledInsideBeneathLoop = [Set<Int32>]()
		var work = 0
		for (loop, members) in membersByLoop.enumerated() {
			var filled = Set<Int32>()
			var filledInside = Set<Int32>()
			var waysBySite = [Int32: [(declaration: Int, way: Int)]]()
			var leadsBackInside = false
			for declaration in members {
				for (way, site) in filledSites[declaration] {
					let number = siteNumbers.id(of: site)
					filled.insert(number)
					waysBySite[number, default: []].append((declaration, way))
				}
				for way in ways[declaration] {
					if loops[way.target] == loop {
						leadsBackInside = leadsBackInside || way.isSendable
					} else {
						filled.formUnion(filledBeneathLoop[loops[way.target]])
						filledInside.formUnion(way.isSendable ? filledBeneathLoop[loops[way.target]] : filledInsideBeneathLoop[loops[way.target]])
						work += 1 + filledBeneathLoop[loops[way.target]].count
					}
				}
			}
			if leadsBackInside {
				filledInside = filled
			}
			var sitesToVisit = Array(filledInside)
			while let site = sitesToVisit.popLast() {
				for (declaration, way) in waysBySite.removeValue(forKey: site) ?? [] where !ways[declaration][way].isSendable {
					ways[declaration][way].isSendable = true
					let target = loops[ways[declaration][way].target]
					let filledInsideNow = target == loop ? filled : filledBeneathLoop[target]
					work += 1 + filledInsideNow.count
					sitesToVisit.append(contentsOf: filledInsideNow.subtracting(filledInside))
					filledInside.formUnion(filledInsideNow)
				}
			}
			filledBeneathLoop.append(filled)
			filledInsideBeneathLoop.append(filledInside)
		}
		return work + ways.count
	}

	/// The access of a builder of places of `kinds`, as `seam` takes it: that of the narrowest place, or of the narrowest
	/// called type whose places it passes on where that is narrower, capped at the seam.
	private static func access(
		ofBuilderOf kinds: [Kind],
		of seam: Instantiable,
		seamTypeAccess: AccessLevel,
		proof: TypeAccessProof,
		instantiables: [TypeDescription: Instantiable],
	) -> (level: AccessLevel, cause: TypeAccessProof.Cause?, calledType: TypeDescription?) {
		var narrowestOwn: (level: AccessLevel, cause: TypeAccessProof.Cause?, calledType: TypeDescription?) = (seamTypeAccess, nil, nil)
		var passedOn = [(level: AccessLevel, cause: TypeAccessProof.Cause?, calledType: TypeDescription)]()
		for kind in kinds {
			switch kind.origin {
			case let .own(ownerModuleName):
				let access = proof.access(ofParameterTyped: kind.propertyType, mentionedFrom: .declaration(seam), admittedModules: Set([seam.moduleName, ownerModuleName]))
				if access.level < narrowestOwn.level {
					narrowestOwn = (access.level, access.cause, nil)
				}
			case let .passedOn(calledType, builderAccess, accessCause):
				let access = proof.access(ofParameterTyped: calledType, mentionedFrom: .declaration(seam), admittedModules: Set([seam.moduleName, instantiables[calledType]?.moduleName]))
				passedOn.append((min(access.level, builderAccess), accessCause ?? access.cause, calledType))
			}
		}
		return passedOn.reduce(narrowestOwn) { narrowest, access in
			access.level < narrowest.level ? (access.level, access.cause, access.calledType) : narrowest
		}
	}

	/// The places that `scope`, a call, passes on to its own caller, each with the called type's builder that reaches it.
	private static func placesPassedOn(by scope: ConstructionScope) -> [(passedOn: PassedOn, builder: SeamSignature.Builder)] {
		guard let calledBuilders = scope.calledBuilders else { return [] }
		var holes = [SeamSignature.Hole]()
		for argument in scope.holeArguments {
			switch argument {
			case .fill:
				break
			case let .passUp(hole):
				holes.append(hole)
			}
		}
		guard !holes.isEmpty else { return [] }
		return calledBuilders.builders.flatMap { builder in
			let memberBySite = membersBySite(from: builder.enumKey, in: calledBuilders.enumsByKey)
			return holes.compactMap { hole in
				memberBySite[hole.site].map { (PassedOn(hole: hole, builderKey: builder.enumKey, member: $0), builder) }
			}
		}
	}

	/// The first case that builds each place the enum of `key` reaches, its own cases before those of the enums they hold.
	private static func membersBySite(
		from key: SeamSignature.ScopeEnum.Key,
		in enumsByKey: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum],
	) -> [SeamSignature.Hole.Site: (enumKey: SeamSignature.ScopeEnum.Key, caseName: String)] {
		var memberBySite = [SeamSignature.Hole.Site: (enumKey: SeamSignature.ScopeEnum.Key, caseName: String)]()
		var visitedKeys: Set = [key]
		var keysToVisit = [key]
		var nextIndex = 0
		while nextIndex < keysToVisit.count {
			let visitedKey = keysToVisit[nextIndex]
			nextIndex += 1
			for enumCase in enumsByKey[visitedKey]?.cases ?? [] {
				switch enumCase.kind {
				case let .place(sites):
					for site in sites where memberBySite[site] == nil {
						memberBySite[site] = (visitedKey, enumCase.name)
					}
				case let .nested(innerKey, _, _),
				     let .inner(innerKey, _, _),
				     let .fill(_, _, innerKey, _, _):
					if visitedKeys.insert(innerKey).inserted {
						keysToVisit.append(innerKey)
					}
				}
			}
		}
		return memberBySite
	}

	private let kinds: [Kind]
	/// For each state, two columns for each kind, a plain place's and that of one inside a `@Sendable` function, and after those the
	/// columns of the entries into each loop.
	private let rows: BitRows
	private let rowByState: [Int32]
	/// The states, in the order of their rows, with the ways between them.
	private let graph: OrderedGraph<Int32>
	/// The kind of each of a declaration's own places (`ownPlaces`).
	private let ownPlaceKinds: [[Int32]]
	/// The loops with a `Sendable` way round that each type stands in.
	private let loopsByType: [TypeDescription: [Int]]
	private let entryColumnsByLoop: [Int: NumberColumns]
	/// The types that hold each kind of place whose builder takes a value, numbered, and the columns of the numbers.
	private let holderNumbersByKind: [Int32: [TypeDescription: Int32]]
	private let holderColumnsByKind: [Int32: NumberColumns]
	private let columnsBuiltPlainlyByLoop: [Int: Set<Int32>]
}

extension PlacesBeneathTypes.Place {
	/// The place that `owner` holds for `property`.
	fileprivate init(of property: Property, erasedToConcreteExistential: Bool, heldBy owner: Instantiable, at declaration: Int) {
		let dependency = owner.dependencies.first { $0.property == property }
		self.init(
			declaration: declaration,
			ownerType: owner.concreteInstantiable,
			property: property,
			holeType: SeamSignature.HoleType(
				instantiatedType: (dependency?.asInstantiatedType ?? property.typeDescription.asInstantiatedType).spelledCanonically,
				builtType: property.typeDescription.builtTypeOfWrapper.spelledCanonically,
			),
			erasedToConcreteExistential: erasedToConcreteExistential,
			declarationLocation: dependency?.declarationLocation,
			passedOn: nil,
		)
	}

	/// The place of a called type that the call at `declaration` passes on.
	fileprivate init(passingOn passedOn: PlacesBeneathTypes.PassedOn, at declaration: Int) {
		let hole = passedOn.hole
		self.init(
			declaration: declaration,
			ownerType: hole.ownerType,
			property: hole.property,
			holeType: hole.holeType,
			erasedToConcreteExistential: hole.erasedToConcreteExistential,
			declarationLocation: hole.declarationLocation,
			passedOn: passedOn,
		)
	}
}
