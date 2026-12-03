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

extension MockWorldsSharing {
	/// What a test observes of the sharing (`MockWorldSharingObservation`): the rows that hold a record, each world clean
	/// or built whole with its reason, every way a clean world's records differ from those of the same world built
	/// whole, and every label whose receives pinned wherever their type is built differ between a world's pins
	/// (`pinsByWorld()`) and the world built whole's, as do the receives of each world's root, pins applied, from its top
	/// graph and from the world built whole. A clean world's records are made here again (`NodeRecords.init(cleanWorld:frontierCalls:rows:rowOfVariant:expandedRows:outerDeclarations:)`),
	/// as its root's lowering made them, to compare them record by record with the world built whole its oracle made
	/// (`CleanLoweringOracle`); each root's clean lowering beside its oracle's is a difference too, and the report counts
	/// the roots laid out clean, those that fell back to the world built whole, and the worlds a clean root's lowering built
	/// whole.
	///
	/// A clean world's configuration records are made here too: the rows' entries (`MockWorldsConfigurationRecords`), each
	/// clean world's surface over them (`NodeRecords.mockConfigurationSurface(in:rowByVariant:configurations:handWrittenMockDefaultParameters:)`)
	/// and the module's records in root order (`MockWorldsConfigurationRecords.configurationRecordsInRootOrder(of:)`), each
	/// compared with the worlds built whole (`configurationDifferences(…)`).
	///
	/// - Parameters:
	///   - worldsBuiltWhole: Each world built whole as its lowering hands it over, in the order of `worlds`; `nil` for a
	///     world whose lowering handed none.
	///   - lowerings: How each mock root left unbuilt was lowered, by mocked type, in the order of the roots.
	///   - typesBuiltWholeByLowering: The mocked types whose worlds a root's lowering built whole, the oracle of a clean
	///     lowering aside (`CleanLoweringOracle`).
	///   - handWrittenMockDefaultParameters: The defaults of each type's hand-written mock, which a configuration's
	///     default-valued fields default to (`ScopeGenerator.MockContext.handWrittenMockDefaultParameters`).
	///   - moduleConfigurationEntryCount: How many entries the module's own configuration records made for the clean roots.
	///   - configurationEntriesExpandedCount: How many of them the module expanded into its roots' records.
	///   - worldsWalkedForImports: How many roots left with no tree folded their imports over their world.
	///   - sharedDeclarationsVisitedForImports: How many shared declarations the clean roots' imports visited.
	func report(worldsBuiltWhole: [MockWorldBuiltWhole?], lowerings: [(mockedType: TypeDescription, lowering: UnbuiltMockRootLowering)], typesBuiltWholeByLowering: Set<TypeDescription>, handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]], moduleConfigurationEntryCount: Int, configurationEntriesExpandedCount: Int, worldsWalkedForImports: Int, sharedDeclarationsVisitedForImports: Int, worldsBuiltWholeForNames: Int, topGraphNaming: MockWorldsTopGraphNaming?) -> MockWorldSharingReport {
		// Each shared declaration's number, in the order the worlds first meet it.
		var declarationNumbers = [Int32: Int]()
		// The worlds' walks, which the report alone reads of their whole reach.
		let parentsInWalkOrder = worlds.indices.map { shared.standInWorld(ofWorld: $0).parentsInWalkOrder(in: shared).shared }
		for parents in parentsInWalkOrder {
			for (declaration, _) in parents where declarationNumbers[declaration] == nil {
				declarationNumbers[declaration] = declarationNumbers.count
			}
		}
		var reportedWorlds = [MockWorldSharingReport.World]()
		var differences = [String]()
		// The worlds built whole that a clean world stands beside, whose rows `MockWorldsRows.differences` compares beneath
		// the frontier; `nil` for a world built whole.
		var cleanWorldsBuiltWhole = [MockWorldBuiltWhole?]()
		// Each clean world's records and the top graph they are of, by world; `nil` for a world built whole.
		var cleanWorlds = [(records: NodeRecords, topGraph: TypeFactsGraph)?]()
		for (index, (world, builtWhole)) in zip(worlds, worldsBuiltWhole).enumerated() {
			let recordCountBuiltWhole = builtWhole?.records?.recordCount ?? TypeFactsGraph(root: world.root, forMockGeneration: true).variantCount - 1
			switch outcome(ofWorld: index, builtWhole: builtWhole) {
			case let .clean(records, topGraph: topGraph, builtWhole: comparedWith, wholeRecords: wholeRecords, outerDeclarations: outerDeclarations):
				let frontierVariants = Set(shared.standInWorld(ofWorld: index).frontierCalls.map(\.frontierVariant))
				let ownRecordCount = (0..<Int32(topGraph.variantCount)).count { variant in
					variant != topGraph.rootVariant && !frontierVariants.contains(variant) && records.records[Int(variant)] != nil
				}
				reportedWorlds.append(MockWorldSharingReport.World(mockedType: world.mockedType.asSource, builtWholeReason: nil, ownRecordCount: ownRecordCount, sharedRecordCount: frontierVariants.count, recordCountBuiltWhole: recordCountBuiltWhole))
				differences += Self.differences(ofClean: records, in: topGraph, frontierVariants: frontierVariants, from: comparedWith, wholeRecords: wholeRecords)
				differences += Self.outerDeclarationDifferences(of: outerDeclarations, from: comparedWith)
				differences += Self.layoutDifferences(ofClean: records, declaredInside: outerDeclarations, from: comparedWith, wholeRecords: wholeRecords)
				cleanWorldsBuiltWhole.append(comparedWith)
				cleanWorlds.append((records, topGraph))
			case let .builtWhole(reason):
				reportedWorlds.append(MockWorldSharingReport.World(mockedType: world.mockedType.asSource, builtWholeReason: reason, ownRecordCount: recordCountBuiltWhole, sharedRecordCount: 0, recordCountBuiltWhole: recordCountBuiltWhole))
				cleanWorldsBuiltWhole.append(nil)
				cleanWorlds.append(nil)
			}
		}
		// What each world pins wherever a type is built, from its top graph and the pin columns, against the world built
		// whole, whatever the world's outcome: a pin is a fact of the world's declarations, read whether or not it takes rows.
		for (index, (world, pins)) in zip(worlds, pinsByWorld()).enumerated() {
			// The oracle's world built whole makes its records' facts apart from every other world, counting no step, as the
			// other oracles' worlds built whole count none.
			let whole = GenerationWork.$observer.withValue(nil) {
				var recordFacts = TypeFactsRecordFacts.ByRecord()
				return UnbuiltMockRoot.worldBuiltWhole(of: world.root, recordFacts: &recordFacts)
			}
			let wholePins = TypeFactsMockRootPins(graph: whole.graph, root: 0, edgeIsFill: whole.edgeFacts.map(\.isFill)).pinnedWhereverBuilt
			let differingLabels = Set(wholePins.keys).union(pins.pinnedWhereverBuilt.keys).filter { wholePins[$0] != pins.pinnedWhereverBuilt[$0] }.sorted()
			differences += Self.difference(if: !differingLabels.isEmpty, "\(world.mockedType.asSource): the receives pinned wherever their type is built of \(differingLabels) differ from the world built whole’s")
			// What the root's level receives, its pins applied, from the top graph's rows and the pin columns, against the
			// world built whole: the top graph's root orders its children by it.
			let topLevel = Self.rootLevelReceives(of: shared.standInWorld(ofWorld: index).topGraph)
			let wholeLevel = Self.rootLevelReceives(of: whole)
			differences += Self.difference(if: topLevel != wholeLevel, "\(world.mockedType.asSource): the root’s level receives \(topLevel) from its top graph, \(wholeLevel) built whole")
		}
		// The module's pass of rows, and each clean world read from what it read of its rows, against the world built whole.
		let prelaidWorlds = worlds.indices.compactMap { index -> PrelaidRowsWorld? in
			guard let records = cleanWorlds[index]?.records, let wholeRecords = cleanWorldsBuiltWhole[index]?.records, let outerDeclarations = outerDeclarations(ofWorld: index) else { return nil }
			return PrelaidRowsWorld(mockedType: worlds[index].mockedType.asSource, rootBody: records.rootBody, wholeRootBody: wholeRecords.rootBody, outerDeclarations: outerDeclarations)
		}
		let prelaidInputs = prelaidRowInputs()
		let prelaidRowsComparison = TypeKeyBody.prelaidRowsComparison(of: prelaidWorlds, prelaid: TypeKeyBody.modulePassOfRows(prelaidInputs))
		differences += prelaidRowsComparison.differences
		differences += expandedRowDifferences()
		// Each input of the module's pass of rows is the row its record names.
		differences += prelaidInputs.flatMap { input in
			Self.difference(if: input.record.row != input.row, "the module’s prelaid input of row \(input.row) holds the record of row \(input.record.row.map(String.init) ?? "none")")
		}
		var configurations = MockWorldsConfigurationRecords(rows: rows)
		let configurationDifferences = configurationDifferences(ofCleanWorlds: cleanWorlds, worldsBuiltWhole: worldsBuiltWhole, configurations: &configurations, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters)
		var entryCountByRow = [Int](repeating: 0, count: rows.rows.count)
		for entry in configurations.entries {
			entryCountByRow[Int(entry.row)] += 1
		}
		// Beneath each clean world's frontier: each row it takes, against the world built whole.
		differences += rows.differences(fromWorldsBuiltWhole: cleanWorldsBuiltWhole)
		let graph = shared.graph
		let reportedRows = rows.rows.enumerated().compactMap { id, row -> MockWorldSharingReport.Row? in
			guard case .success = row.content else { return nil }
			let declaration = graph.declaration(of: row.sharedVariant)
			let property = graph.property(of: declaration)
			// Every world that takes the row reaches its declaration only through the world's root.
			let isEveryParentTheRoot = rows.rowOfVariantByWorld.indices.allSatisfy { world in
				rows.rowOfVariantByWorld[world].row(of: row.sharedVariant) != Int32(id) || parentsInWalkOrder[world].first { $0.declaration == declaration }?.parents.allSatisfy { $0 == .top(rootTableDeclarations[world]) } == true
			}
			return MockWorldSharingReport.Row(
				declaration: declarationNumbers[declaration] ?? Int(declaration),
				label: property?.label ?? "",
				type: property?.typeDescription.asSource ?? "",
				isEveryParentTheRoot: isEveryParentTheRoot,
				namesRead: row.namesLog.map { "\($0.question.name)(\($0.question.argument)): \($0.answer)" },
				configurationEntryCount: entryCountByRow[id],
			)
		}
		// Each root's clean lowering beside its oracle's, and how many worlds a clean root's lowering built whole.
		differences += lowerings.compactMap(\.lowering.oracleDifference)
		let cleanTypes = lowerings.filter { $0.lowering.path == .cleanWorld }.map(\.mockedType)
		return MockWorldSharingReport(
			rows: reportedRows,
			worlds: reportedWorlds,
			differences: differences,
			configurationEntryCount: configurations.entries.count,
			moduleConfigurationEntryCount: moduleConfigurationEntryCount,
			configurationEntriesExpandedCount: configurationEntriesExpandedCount,
			configurationDifferences: configurationDifferences,
			worldsLaidOutAgainWholeCount: prelaidRowsComparison.laidOutAgainWholeCount,
			worldsReadingRowsAsLeavesCount: prelaidRowsComparison.readingRowsAsLeavesCount,
			cleanWorldsLoweredCount: cleanTypes.count,
			cleanWorldFallbackCount: lowerings.count { $0.lowering.path == .worldBuiltWholeAfterCleanWorldRefused },
			worldsBuiltWholeForCleanRootsCount: cleanTypes.count(where: typesBuiltWholeByLowering.contains),
			worldsWalkedForImports: worldsWalkedForImports,
			sharedDeclarationsVisitedForImports: sharedDeclarationsVisitedForImports,
			worldsBuiltWholeForNames: worldsBuiltWholeForNames,
			topGraphDeclarationsVisitedForNames: topGraphNaming?.treeNamesDeclarationVisits ?? 0,
			sharedDeclarationsReadForNames: topGraphNaming?.sharedDeclarationsRead ?? 0,
		)
	}

	/// Every way the configuration records of the clean worlds, made from the rows' entries, differ from those of the
	/// worlds built whole, each line starting with the mocked type, filling `configurations` as the clean worlds' walks ask
	/// it, in the order of `worlds`. For each clean world, its surface expanded whole, once per path as the tree builds it
	/// (an expansion as large as the tree, made only here), against the records and the root's overrides of the world built
	/// whole (`NodeRecords.mockRootSurface(in:handWrittenMockDefaultParameters:)`), the first record of each concrete type
	/// and construction as text, since the walk of a world built whole enters a place again only on a new entry
	/// (`NodeRecords.mockConfigurationItems(in:frontier:handWrittenMockDefaultParameters:)`) and so leaves out the records a
	/// path repeats, which no reader takes; then, over every world, the first record of each concrete type and construction in root order, which every reader of the records
	/// takes (`MockWorldsConfigurationRecords.configurationRecordsInRootOrder(of:)`), against the same of the worlds built
	/// whole, a world built whole giving its own records to both.
	private func configurationDifferences(
		ofCleanWorlds cleanWorlds: [(records: NodeRecords, topGraph: TypeFactsGraph)?],
		worldsBuiltWhole: [MockWorldBuiltWhole?],
		configurations: inout MockWorldsConfigurationRecords,
		handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]],
	) -> [String] {
		var differences = [String]()
		var itemsByWorld = [[MockWorldConfigurationSurface.Item]]()
		var wholeRecordsByWorld = [[MockLowering.ConfigurationRecord]]()
		for (index, (cleanWorld, builtWhole)) in zip(cleanWorlds, worldsBuiltWhole).enumerated() {
			let wholeSurface = builtWhole.flatMap { builtWhole in builtWhole.records?.mockRootSurface(in: builtWhole.world, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters) }
			let wholeRecords = wholeSurface?.configurations ?? []
			wholeRecordsByWorld.append(wholeRecords)
			guard let cleanWorld, let builtWhole else {
				itemsByWorld.append(wholeRecords.map(MockWorldConfigurationSurface.Item.record))
				continue
			}
			let name = builtWhole.mockedType
			var rowByVariant = [Int32?](repeating: nil, count: cleanWorld.topGraph.variantCount)
			for call in shared.standInWorld(ofWorld: index).frontierCalls {
				rowByVariant[Int(call.frontierVariant)] = rows.rowOfVariantByWorld[index].row(of: call.sharedVariant)
			}
			guard let surface = cleanWorld.records.mockConfigurationSurface(in: cleanWorld.topGraph, rowByVariant: rowByVariant, configurations: &configurations, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters) else { differences.append("\(name): the clean world’s configuration records are refused"); itemsByWorld.append([]); continue }
			itemsByWorld.append(surface.items)
			var expandedOnThisPath = [Bool](repeating: false, count: configurations.entries.count)
			let expanded = configurations.records(expanding: surface.items, expanded: &expandedOnThisPath, skipsExpanded: false)
			let cleanFirstRecords = Self.firstRecordOfEachConstruction(in: [expanded])
			let wholeWorldFirstRecords = Self.firstRecordOfEachConstruction(in: [wholeRecords])
			differences += Self.difference(if: cleanFirstRecords != wholeWorldFirstRecords, "\(name): the first configuration record of each construction is \(cleanFirstRecords), built whole \(wholeWorldFirstRecords)")
			let wholeOverridesFields = wholeSurface?.overridesFields.map { "\($0)" } ?? []
			differences += Self.difference(if: surface.overridesFields.map { "\($0)" } != wholeOverridesFields, "\(name): the root’s overrides are \(surface.overridesFields), built whole \(wholeOverridesFields)")
		}
		let firstRecords = Self.firstRecordOfEachConstruction(in: configurations.configurationRecordsInRootOrder(of: itemsByWorld).recordsByWorld)
		let wholeFirstRecords = Self.firstRecordOfEachConstruction(in: wholeRecordsByWorld)
		differences += Self.difference(if: firstRecords != wholeFirstRecords, "the first configuration record of each construction in root order is \(firstRecords), built whole \(wholeFirstRecords)")
		return differences
	}

	/// The first record of each concrete type and construction across `recordsByRoot`, in root order and then each root's
	/// order, as text apart from its walk order: what every reader of configuration records takes, which the oracles
	/// compare rather than every record, since a walk of a world built whole leaves out the records a path repeats
	/// (`NodeRecords.mockConfigurationItems(in:frontier:handWrittenMockDefaultParameters:)`).
	static func firstRecordOfEachConstruction(in recordsByRoot: [[MockLowering.ConfigurationRecord]]) -> [String] {
		struct Construction: Hashable {
			let concreteType: TypeDescription
			let usesMockInitializer: Bool
		}
		var constructions = Set<Construction>()
		var firstRecords = [String]()
		for records in recordsByRoot {
			for var record in records where constructions.insert(Construction(concreteType: record.concreteType, usesMockInitializer: record.usesMockInitializer)).inserted {
				// A walk order is read only as an order within its walk, so it is left out of the text compared.
				record.oneWayConstruction?.walkOrder = 0
				firstRecords.append("\(record)")
			}
		}
		return firstRecords
	}

	/// What a world is: clean, with its records, its top graph read with its root's names, and the world built whole they
	/// are compared with, or built whole, and why.
	private enum WorldOutcome {
		case clean(NodeRecords, topGraph: TypeFactsGraph, builtWhole: MockWorldBuiltWhole, wholeRecords: NodeRecords, outerDeclarations: [Property])
		case builtWhole(MockWorldSharingReport.BuiltWholeReason)
	}

	/// Whether the world at `index` is clean, and its records where it is: built whole for the pre-pass's reason
	/// (`MockWorldsSharing.reasonWorldIsBuiltWhole(ofWorld:)`), but for a shared variant with no row, which yields to
	/// records refused built whole, beside which no clean records can be compared, as it did before the pre-pass decided;
	/// then records refused built whole; and last a refusal of the clean records themselves.
	private func outcome(ofWorld index: Int, builtWhole: MockWorldBuiltWhole?) -> WorldOutcome {
		let sharedWorld = shared.standInWorld(ofWorld: index)
		var topGraph = sharedWorld.topGraph
		let reason = reasonWorldIsBuiltWhole(ofWorld: index)
		if let reason, reason != .reachesSharedVariantThatIsNoRow {
			return .builtWhole(reason)
		}
		guard let builtWhole, let wholeRecords = builtWhole.records else { return .builtWhole(.recordsRefused) }
		// A world the pre-pass decides clean names its root, so its outer declarations are read from its top graph.
		guard reason == nil, let outerDeclarations = outerDeclarations(ofWorld: index) else { return .builtWhole(reason ?? .rootKeepsTree) }
		let rowOfVariant = rows.rowOfVariantByWorld[index]
		topGraph.mockRootNames = builtWhole.world.mockRootNames
		let cleanWorld = topGraph
		let made = NodeRecords.refusingWhatRecordsThrow { try NodeRecords(cleanWorld: cleanWorld, frontierCalls: sharedWorld.frontierCalls, rows: rows, rowOfVariant: rowOfVariant, expandedRows: expandedRows, outerDeclarations: outerDeclarations) }
		guard case let .success(records) = made else { return .builtWhole(.cleanRecordsRefused) }
		return .clean(records, topGraph: cleanWorld, builtWhole: builtWhole, wholeRecords: wholeRecords, outerDeclarations: outerDeclarations)
	}

	/// A line where what a clean world's records are declared inside, read from its top graph
	/// (`MockWorldsSharing.outerDeclarations(ofMockedType:)`), differs from what its root's lowering declared the world
	/// built whole inside, each declaration compared by its label and its spelling, in order; none where both are alike.
	private static func outerDeclarationDifferences(of outerDeclarations: [Property], from builtWhole: MockWorldBuiltWhole) -> [String] {
		func spelled(_ declarations: [Property]) -> [String] {
			declarations.map { "\($0.label): \($0.typeDescription.asSource)" }
		}
		let clean = spelled(outerDeclarations)
		let whole = spelled(builtWhole.outerDeclarations)
		return difference(if: clean != whole, "\(builtWhole.mockedType): the top graph’s outer declarations are \(clean), built whole \(whole)")
	}

	/// A line where the clean world's records lay out otherwise than the records of the world built whole
	/// (`TypeKeyBody.statements(ofRootBody:outerDeclarations:namesInScope:rootPassedArgumentNames:laysOutEveryLoop:)`, as the
	/// mock root's lowering lays them out), starting with the mocked type; none where both lay out alike.
	private static func layoutDifferences(ofClean records: NodeRecords, declaredInside outerDeclarations: [Property], from builtWhole: MockWorldBuiltWhole, wholeRecords: NodeRecords) -> [String] {
		let laysOutAlike = TypeKeyBody.laysOutAlike(records.rootBody, wholeRecords.rootBody, outerDeclarations: outerDeclarations, namesInScope: Set(outerDeclarations.map(\.label)), rootPassedArgumentNames: [ReservedName.mockOverridesParameterName])
		return laysOutAlike ? [] : ["\(builtWhole.mockedType): the clean world lays out otherwise than the world built whole"]
	}

	/// Every way the records of a clean world's top graph, its frontier's rows' records included, differ from the
	/// records of the world built whole, each line starting with the mocked type: each variant paired with the world built
	/// whole's by what a call of it hands it (`TypeFactsGraph.Seed.Projection`), each record resolved with the overrides its
	/// own world's first parent of its declaration hands its children, as the walk places it, its fields compared as the
	/// rows' are (`MockWorldsRows.differences(between:and:resolvedTo:)`), and the declarations each body of the world's own
	/// builds. The rows beneath the frontier are compared by `MockWorldsRows.differences(fromWorldsBuiltWhole:)`.
	private static func differences(ofClean records: NodeRecords, in topGraph: TypeFactsGraph, frontierVariants: Set<Int32>, from builtWhole: MockWorldBuiltWhole, wholeRecords: NodeRecords) -> [String] {
		let whole = builtWhole.world
		var wholeVariantsBySeed = [TypeFactsGraph.Seed.Projection: [Int32]]()
		for variant in 0..<whole.variants.count {
			wholeVariantsBySeed[whole.seed(of: variant).projection, default: []].append(Int32(variant))
		}
		func overrides(ofParentOf declaration: DeclarationID, in world: TypeFactsGraph) -> ValuePath {
			NodeRecords.mockOverridesOfChildren(of: world.parents(of: declaration).first?.parent ?? world.rootDeclaration, in: world, slots: nil)
		}
		func callees(ofBody body: [NodeRecords.BodyEntry], in world: TypeFactsGraph) -> [TypeFactsDeclaration] {
			body.compactMap { entry in
				guard case let .place(callee) = entry else { return nil }
				return world.graph.nodes[Int(world.declaration(of: callee))]
			}
		}
		var differences = [String]()
		for variant in 0..<Int32(topGraph.variantCount) {
			let label = "\(builtWhole.mockedType): v\(variant) of the clean world"
			let matching = wholeVariantsBySeed[topGraph.seed(of: Int(variant)).projection] ?? []
			differences += difference(if: matching.count != 1, "\(label) matches \(matching.count) variants of the world built whole")
			guard matching.count == 1, let wholeVariant = matching.first else { continue }
			if !frontierVariants.contains(variant) {
				let cleanCallees = callees(ofBody: records.bodyEntries[Int(variant)], in: topGraph)
				let wholeCallees = callees(ofBody: wholeRecords.bodyEntries[Int(wholeVariant)], in: whole)
				differences += difference(if: cleanCallees != wholeCallees, "\(label): its body builds \(cleanCallees.count) places, the world built whole’s \(wholeCallees.count)")
			}
			guard let cleanRecord = records.records[Int(variant)], let wholeRecord = wholeRecords.records[Int(wholeVariant)] else {
				differences += difference(if: records.records[Int(variant)] != nil || wholeRecords.records[Int(wholeVariant)] != nil, "\(label): one of the two worlds has no record of it")
				continue
			}
			let cleanOverrides = overrides(ofParentOf: topGraph.declaration(of: variant), in: topGraph)
			differences += MockWorldsRows.differences(between: cleanRecord.resolvingBuiltRecordsHandedToChildren(to: cleanOverrides), and: wholeRecord, resolvedTo: overrides(ofParentOf: whole.declaration(of: wholeVariant), in: whole)).map { "\(label): \($0)" }
		}
		return differences
	}

	/// `text` as the one difference, where `isDifferent` holds; otherwise none, spelled only for a difference.
	/// The receives of a graph's root, its pins applied, as sorted spellings: what it receives, then what it receives only
	/// if available unwrapped.
	private static func rootLevelReceives(of graph: TypeFactsGraph) -> [[String]] {
		let receives = graph.rootReceives
		return [receives.received, receives.onlyIfAvailableUnwrapped].map { rows in
			rows.columns(inRow: 0).map { graph.propertyTable[Int($0)].asSource }.sorted()
		}
	}

	/// A line for each question the module's expansion of a row a world reaches asked of the expanding world's names
	/// (`MockWorldsExpandedRows.Row.namesRead`) that the world's own names answer otherwise: where none differs, the world's
	/// own expansion of each row it reaches, which reads its names only through those questions, is the module's.
	private func expandedRowDifferences() -> [String] {
		var differences = [String]()
		let namedWorlds = worlds.indices.compactMap { index in worlds[index].names.map { (index: index, mockedType: worlds[index].mockedType, names: $0.names) } }
		for (index, mockedType, names) in namedWorlds {
			for rowID in rows.rowOfVariantByWorld[index].rows {
				for (question, answer) in expandedRows.rowsByID[rowID]?.namesRead ?? [] {
					differences += Self.difference(if: question.answer(in: names) != answer, "\(mockedType.asSource): the module’s expansion of row \(rowID) read \(MockWorldQuestion.names(question).name) as \(answer), the world’s names answer \(question.answer(in: names))")
				}
			}
		}
		return differences
	}

	private static func difference(if isDifferent: Bool, _ text: @autoclosure () -> String) -> [String] {
		isDifferent ? [text()] : []
	}
}
