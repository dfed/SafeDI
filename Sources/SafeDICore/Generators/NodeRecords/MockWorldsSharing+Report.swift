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
	/// or built whole with its reason, and every way a clean world's records differ from those of the same world built
	/// whole. A clean world's records are made here (`NodeRecords.init(cleanWorld:frontierCalls:rows:rowOfVariant:outerDeclarations:)`),
	/// only where a test observes them: each mock root is still laid out from its world built whole, so the generated code
	/// does not read them.
	///
	/// - Parameter worldsBuiltWhole: Each world built whole as its lowering hands it over, in the order of `worlds`; `nil`
	///   for a world whose lowering handed none.
	func report(worldsBuiltWhole: [MockWorldBuiltWhole?]) -> MockWorldSharingReport {
		// Each shared declaration's number, in the order the worlds first meet it.
		var declarationNumbers = [Int32: Int]()
		for world in shared.worlds {
			for (declaration, _) in world.parentsByDeclaration where declarationNumbers[declaration] == nil {
				declarationNumbers[declaration] = declarationNumbers.count
			}
		}
		var reportedWorlds = [MockWorldSharingReport.World]()
		var differences = [String]()
		// The worlds built whole that a clean world stands beside, whose rows `MockWorldsRows.differences` compares beneath
		// the frontier; `nil` for a world built whole.
		var cleanWorldsBuiltWhole = [MockWorldBuiltWhole?]()
		for (index, (world, builtWhole)) in zip(worlds, worldsBuiltWhole).enumerated() {
			let recordCountBuiltWhole = builtWhole?.records?.recordCount ?? TypeFactsGraph(root: world.root, forMockGeneration: true).variantCount - 1
			switch outcome(ofWorld: index, builtWhole: builtWhole) {
			case let .clean(records, topGraph: topGraph, builtWhole: comparedWith, wholeRecords: wholeRecords):
				let frontierVariants = Set(shared.worlds[index].frontierCalls.map(\.frontierVariant))
				let ownRecordCount = (0..<Int32(topGraph.variantCount)).count { variant in
					variant != topGraph.rootVariant && !frontierVariants.contains(variant) && records.records[Int(variant)] != nil
				}
				reportedWorlds.append(MockWorldSharingReport.World(mockedType: world.mockedType.asSource, builtWholeReason: nil, ownRecordCount: ownRecordCount, sharedRecordCount: frontierVariants.count, recordCountBuiltWhole: recordCountBuiltWhole))
				differences += Self.differences(ofClean: records, in: topGraph, frontierVariants: frontierVariants, from: comparedWith, wholeRecords: wholeRecords)
				cleanWorldsBuiltWhole.append(comparedWith)
			case let .builtWhole(reason):
				reportedWorlds.append(MockWorldSharingReport.World(mockedType: world.mockedType.asSource, builtWholeReason: reason, ownRecordCount: recordCountBuiltWhole, sharedRecordCount: 0, recordCountBuiltWhole: recordCountBuiltWhole))
				cleanWorldsBuiltWhole.append(nil)
			}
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
				rows.rowOfVariantByWorld[world][Int(row.sharedVariant)] != Int32(id) || shared.worlds[world].parentsByDeclaration.first { $0.declaration == declaration }?.parents.allSatisfy { $0 == .top(rootTableDeclarations[world]) } == true
			}
			return MockWorldSharingReport.Row(
				declaration: declarationNumbers[declaration] ?? Int(declaration),
				label: property?.label ?? "",
				type: property?.typeDescription.asSource ?? "",
				isEveryParentTheRoot: isEveryParentTheRoot,
				namesRead: row.namesLog.map { "\($0.question.name)(\($0.question.argument)): \($0.answer)" },
			)
		}
		return MockWorldSharingReport(rows: reportedRows, worlds: reportedWorlds, differences: differences)
	}

	/// What a world is: clean, with its records, its top graph read with its root's names, and the world built whole they
	/// are compared with, or built whole, and why.
	private enum WorldOutcome {
		case clean(NodeRecords, topGraph: TypeFactsGraph, builtWhole: MockWorldBuiltWhole, wholeRecords: NodeRecords)
		case builtWhole(MockWorldSharingReport.BuiltWholeReason)
	}

	/// Whether the world at `index` is clean, and its records where it is. Where several reasons apply, the first in this
	/// order is the world's: what its own graph holds first, a hole and then a cycle through its root, since either keeps
	/// the table from sharing anything of the world whatever names it has (`MockWorldsTable`), a hole before a root that
	/// keeps its tree by ruling; then a root that keeps its tree, which holds no names to take rows with; then the table's
	/// reason (`MockWorldsSharedGraph.World.builtWholeReason`), a fact of the world's calls into the shared graph; then
	/// records refused built whole, beside which no clean records can be compared; then a shared variant the world reaches
	/// that has no row; and last a refusal of the clean records themselves.
	private func outcome(ofWorld index: Int, builtWhole: MockWorldBuiltWhole?) -> WorldOutcome {
		let sharedWorld = shared.worlds[index]
		var topGraph = sharedWorld.topGraph
		guard !(0..<Int32(topGraph.declarationCount)).contains(where: { topGraph.kind(of: $0) == .hole }) else { return .builtWhole(.rootReachesHole) }
		// The root's own declaration is on no cycle of its graph: a cycle through the root runs through a declaration that
		// builds the root's type again.
		let rootType = topGraph.scope(of: topGraph.rootDeclaration).instantiable.concreteInstantiable
		guard !(0..<Int32(topGraph.declarationCount)).contains(where: { topGraph.isOnCycle($0) && topGraph.scope(of: $0).instantiable.concreteInstantiable == rootType }) else { return .builtWhole(.rootOnCycle) }
		guard worlds[index].names != nil else { return .builtWhole(.rootKeepsTree) }
		guard let builtWhole, let wholeRecords = builtWhole.records, sharedWorld.builtWholeReason == nil else { return .builtWhole(sharedWorld.builtWholeReason ?? .recordsRefused) }
		// Every row the world takes, its frontier's and those they call, holds a record.
		let rowOfVariant = rows.rowOfVariantByWorld[index]
		var isVisited = [Bool](repeating: false, count: rows.rows.count)
		var pending = sharedWorld.frontierCalls.map { rowOfVariant[Int($0.sharedVariant)] }
		while let row = pending.popLast() {
			guard let row, case .success = rows.rows[Int(row)].content else { return .builtWhole(.reachesSharedVariantThatIsNoRow) }
			guard !isVisited[Int(row)] else { continue }
			isVisited[Int(row)] = true
			pending += rows.rows[Int(row)].callees.map(Optional.some)
		}
		topGraph.mockRootNames = builtWhole.world.mockRootNames
		let cleanWorld = topGraph
		let made = NodeRecords.refusingWhatRecordsThrow { try NodeRecords(cleanWorld: cleanWorld, frontierCalls: sharedWorld.frontierCalls, rows: rows, rowOfVariant: rowOfVariant, outerDeclarations: builtWhole.outerDeclarations) }
		guard case let .success(records) = made else { return .builtWhole(.cleanRecordsRefused) }
		return .clean(records, topGraph: cleanWorld, builtWhole: builtWhole, wholeRecords: wholeRecords)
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
			let placed: PlaceRecord = if case let .built(built) = cleanRecord {
				.built(built.resolvingHandedToChildrenByPlacingBody(to: cleanOverrides))
			} else {
				cleanRecord
			}
			differences += MockWorldsRows.differences(between: placed, and: wholeRecord, resolvedTo: overrides(ofParentOf: whole.declaration(of: wholeVariant), in: whole)).map { "\(label): \($0)" }
		}
		return differences
	}

	/// `text` as the one difference, where `isDifferent` holds; otherwise none, spelled only for a difference.
	private static func difference(if isDifferent: Bool, _ text: @autoclosure () -> String) -> [String] {
		isDifferent ? [text()] : []
	}
}
