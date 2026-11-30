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
	/// The claim of `declaration` as `seamCall` where it calls another module's seam (`TypeFactsConstruction.seamCall`), or is
	/// a fill's node built as such a call (`callsSeamPassingEveryBuilderUp(_:in:)`), which
	/// discharges stage 1's refusal of a construction other than an initializer, and its refusal of a call that passes
	/// builders where the call passes each builder up from the seam whose tree makes it (`ConstructionScope.HoleArgument.passUp`);
	/// `nil` for any other node, and for every node of a mock root's world, which builds every seam inline. Every other
	/// check of stage 1 still runs on it. A call that fills a place is claimed above it (`filledSeamCallClaim(of:in:filledCalls:)`). It
	/// discharges the refusal of a receive only if available too: the leaf receives only if available each parameter the
	/// seam takes so, which the call is passed `nil` for where `OnlyIfAvailableAnswers` finds it unavailable. The engine binds
	/// a call in place as a built place of its form, a wrapper of its function where the property is one (`InPlaceCall`),
	/// whose function takes the values the seam forwards, which the wrapper hands it.
	static func seamCallClaim(of declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordLoopFacts) -> NodeRecordClaim? {
		guard !world.isMockWorld, callsSeamPassingEveryBuilderUp(declaration, in: world) else { return nil }
		// A call held in a wrapper, erased or not, or in a `@Sendable` function is bound as a built place of its form is, which
		// discharges what that form's claim does.
		let wrapperDischarges = (erasedClaim(of: declaration, in: world) ?? lazyClaim(of: declaration, in: world) ?? sendableClaim(of: declaration, in: world))?.discharges ?? []
		return NodeRecordClaim(
			kind: .seamCall,
			// Every builder the call passes is passed up: a call that fills a place is claimed above (`filledSeamCallClaim(of:in:filledCalls:)`).
			discharges: Set<NodeRecordRefusal>([.construction, .fill, .onlyIfAvailable]).union(wrapperDischarges),
			refusals: [],
		)
	}

	/// Whether `declaration` is built as a call of another module's seam that fills none of its places: a node whose
	/// construction is the call, or, once records of filled calls are on, a fill's node, which its call builds as the
	/// fill's tree builds it, a call of a seam too, which its scope says (`FillFacts.treesHoldCall(_:in:)`), where the call
	/// passes the seam no builder: one it passes up reads the levels the fill is handed, which no record reads yet
	/// (`FillFacts.fillsHoldCall(_:in:)`).
	static func callsSeamPassingEveryBuilderUp(_ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts) -> Bool {
		switch world.construction(of: declaration) {
		case .seamCall:
			true
		case .fill:
			NodeRecordsObservation.recordsFilledCalls && world.scope(of: declaration).seamCall != nil && world.scope(of: declaration).holeArguments.isEmpty
		case .initializer, .handWrittenMock, .publicMockCall, .constructionFunction:
			false
		}
	}

	/// The record of `declaration`'s place, a node of kind `seamCall`, in any form: a call the engine spells where its place is
	/// written (`InPlaceCall`), whose function begins with the call's guard line (`CallFields.leadingStatement`) and builds
	/// `children` after it (after `loopRebindings`, the members of a loop of builders it makes again, before it), and whose construction calls the seam's tier's initializer (the scope's instantiable is the
	/// seam's leaf) with `builtByInitializerRecord`'s arguments and, where the call passes builders up, the member of the
	/// struct it passes each (`SeamCallRoutes`). Its `text` is empty: the engine spells the call from the record.
	/// - Parameters:
	///   - answers: Which of the parameters the call's leaf receives only if available the call is passed `nil` for.
	///   - lazilyInstantiatedInstanceProperties: The by-value properties the call passes as the instance of a lazily
	///     instantiated property declared above it.
	/// - Throws: `NodeRecordRefusal.fill` where the call passes a builder up that `routes` holds no one read for, and
	///   `NodeRecordRefusal.builderLoop` where the call makes a member of a loop of builders again other than its own
	///   property, unforwarded and under its own label.
	static func seamCallRecord(
		of declaration: DeclarationID,
		variant: VariantID,
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordLoopFacts,
		routes: SeamCallRoutes,
		answers: OnlyIfAvailableAnswers,
		lazilyInstantiatedInstanceProperties: Set<Property>,
		typesDeclaredEscaping: Set<TypeDescription>,
		loopRebindings: [GeneratedCode],
		children: [GeneratedCode],
	) throws -> AliasPlaceRecord {
		let scope = world.scope(of: declaration)
		// A call that makes a member of a loop of builders again rebinds it at the top of its function, before the seam's guard
		// (`loopRebindings`), as the tree writes it: the construction reads that rebinding, never a declaration outside the
		// function, so the member is not passed `nil` where the caller declares it after the call.
		let reboundLabels = Set(world.madeAgainProperties(of: variant).map(\.label))
		let unavailableProperties = answers.unavailableProperties(of: variant).filter { !reboundLabels.contains($0.label) }
		let construction = try builtByInitializerRecord(of: declaration, variant: variant, in: world, unavailableProperties: unavailableProperties, lazilyInstantiatedInstanceProperties: lazilyInstantiatedInstanceProperties.union(answers.rootWrappersInstancesRead(by: variant)), alwaysDeclaresFunction: true, typesDeclaredEscaping: typesDeclaredEscaping, children: [])
		var arguments = construction.arguments
		// A value the call is forwarded is its function's parameter, which no declaration outside it answers.
		var reads = construction.arguments.filter { read in !construction.forwardedProperties.contains { $0.label == read.label } }
		var argumentValues = [Int: ValuePath]()
		var closureArguments = [ClosureArgumentEntry]()
		// A call that passes nothing up passes no builder: the tier's builders take what the seam's tree builds.
		for builder in scope.holeArguments.isEmpty ? [] : scope.seamCall?.calledBuilders.builders ?? [] {
			guard let passedUp = routes.read(passedUpBy: declaration, to: builder) else { throw NodeRecordRefusal.fill }
			let label = builder.generatedOnlyArgumentLabel
			let structProperty = Property(label: passedUp.structName, typeDescription: passedUp.read.structType)
			// SafeDI cannot tell the struct is `Sendable`, as for a hole site's read of it.
			let structRead = PlaceRead(argumentLabel: label, label: passedUp.structName, property: structProperty, source: .binding(label: passedUp.structName), staysOutsideSendableFunctions: true)
			argumentValues[arguments.count] = passedUp.read.member.value(reading: structRead, caseName: passedUp.read.caseName)
			arguments.append(structRead)
			closureArguments.append(ClosureArgumentEntry(label: label, value: .passedOn(passedUp.read)))
			if !reads.contains(where: { $0.label == passedUp.structName }) {
				reads.append(PlaceRead(argumentLabel: passedUp.structName, label: passedUp.structName, property: structProperty, source: .binding(label: passedUp.structName), staysOutsideSendableFunctions: true))
			}
		}
		var record = BuiltPlaceRecord(
			property: construction.property,
			isErased: construction.isErased,
			concreteType: construction.concreteType,
			isExtension: construction.isExtension,
			target: .initializer(construction.concreteType),
			arguments: arguments,
			forwardedProperties: construction.forwardedProperties,
			cycleParameters: [],
			callCycleArguments: [],
			functionName: construction.functionName,
			isSendable: construction.isSendable,
			typesDeclaredEscaping: typesDeclaredEscaping,
			lineEnd: "",
			hasFunction: true,
			children: [],
			node: PlanNode(),
		)
		if !argumentValues.isEmpty {
			record.argumentValues = argumentValues
		}
		// Never `nil`: the node is of kind `seamCall` (`seamCallClaim(of:in:)`), whose construction is a call of the seam.
		record.callFields = CallFields(leadingStatement: scope.seamCall?.callGuard(for: construction.concreteType), closureArguments: closureArguments)
		// A call that makes a member of a loop of builders again rebinds it before the seam's guard, as the tree writes it: a
		// call written in place makes its own property again (`InPlaceCall.rebindsItself`), and its construction reads that
		// rebinding. Any other rebinding (another member's, a rename, one of a function that is forwarded values, or a call
		// that builds children after its guard) keeps the tree.
		let madeAgain = world.madeAgain(of: variant)
		for (member, rebound) in zip(madeAgain, world.madeAgainProperties(of: variant)) {
			guard member == declaration, rebound == construction.property, construction.forwardedProperties.isEmpty, children.isEmpty else { throw NodeRecordRefusal.builderLoop }
			for (position, argument) in record.arguments.enumerated() where argument.label == rebound.label {
				record.argumentValues[position] = .passedArgument(rebound.label)
			}
		}
		var alias = AliasPlaceRecord(property: construction.property, fulfillingProperty: nil, text: "", reads: reads)
		alias.declaredFunctionNames = [construction.functionName]
		alias.call = InPlaceCall(record: record, statementsBeforeLeadingStatement: Array(loopRebindings.dropLast(madeAgain.count)), statementsAfterLeadingStatement: children, rebindsItself: !madeAgain.isEmpty)
		return alias
	}
}

/// How a seam's own tree passes its builders' structs up to the seams it calls (`SeamSignature.callRoutes`): for each node
/// that calls a seam and each builder of that seam, the read of the struct it passes, where every path from the root to the
/// node passes the same one. Empty for a tree that is no seam's, whose calls pass nothing up.
struct SeamCallRoutes: Sendable {
	init() {
		readsByCall = [:]
	}

	/// The routes of `seamTree`, whose world is `world`.
	init(world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordLoopFacts, seamTree: DependencyTreeGenerator.RootScopeInfo.SeamTree) {
		guard !seamTree.callRoutes.isEmpty else {
			readsByCall = [:]
			return
		}
		let seamHoles = seamTree.makeSeamHoles()
		var routesByCall = [Call: (read: PassedUp?, count: Int)]()
		for callRoute in seamTree.callRoutes where !callRoute.reentersEnclosingFill {
			// The node at the end of the route's path: each step the child of the step before built as the step's property. A
			// path into a fill names no edge's property, and leaves its call without a read.
			var declaration: DeclarationID? = world.rootDeclaration
			for property in callRoute.sitePath {
				declaration = declaration.flatMap { node in world.edges(from: node).first { world.property(of: $0) == property } }
			}
			guard let declaration, declaration != world.rootDeclaration,
			      let calledBuilder = world.scope(of: declaration).seamCall?.calledBuilders.builders.first(where: { $0.enumKey == callRoute.innerKey })
			else { continue }
			// A call whose case is nested in another's binds the payloads of the cases on its route before the places that lead
			// to it, which no record of this kind holds; one inside a fill hands the fill's struct. Neither has a read here.
			let writesOnlyTheCall = callRoute.route.isEmpty && !callRoute.handsFillLevelStruct
			let read = !writesOnlyTheCall ? nil : seamHoles.routeCase(at: callRoute.sitePath, innerKey: callRoute.innerKey)?.passedUpStruct.map { passedUpStruct in
				PassedUp(
					read: PassedOnRead(calledType: world.scope(of: declaration).instantiable.concreteInstantiable, builderLabel: calledBuilder.label, structType: passedUpStruct.type, caseName: passedUpStruct.caseName, member: passedUpStruct.member),
					structName: passedUpStruct.name,
				)
			}
			let call = Call(declaration: declaration, innerKey: callRoute.innerKey)
			if let (knownRead, count) = routesByCall[call] {
				// Two paths that pass two structs make two records of one node: no one read.
				routesByCall[call] = (knownRead == read ? read : nil, count + 1)
			} else {
				routesByCall[call] = (read, 1)
			}
		}
		// A read stands for the node only where a route reaches it along every path from the root.
		let pathCounts = Self.pathCounts(in: world)
		readsByCall = routesByCall.compactMapValues { route in route.read }.filter { call, _ in
			routesByCall[call]?.count == pathCounts[Int(call.declaration)]
		}
	}

	/// The read of the struct `declaration`'s call passes `builder` of the seam it calls, or `nil` where no one read stands for
	/// every path to the node.
	func read(passedUpBy declaration: DeclarationID, to builder: SeamSignature.Builder) -> PassedUp? {
		readsByCall[Call(declaration: declaration, innerKey: builder.enumKey)]
	}

	private struct Call: Hashable {
		let declaration: DeclarationID
		let innerKey: SeamSignature.ScopeEnum.Key
	}

	/// The member a call passes up, and the name the seam's tree binds the struct it is called on under.
	struct PassedUp: Equatable, Sendable {
		let read: PassedOnRead
		let structName: String
	}

	private let readsByCall: [Call: PassedUp]

	/// How many paths reach each declaration from the root, counting each up to `Int.max`: every declaration's parents
	/// are counted before it.
	private static func pathCounts(in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordLoopFacts) -> [Int] {
		var counts = [Int](repeating: 0, count: world.declarationCount)
		var parentsLeft = [Int](repeating: 0, count: world.declarationCount)
		for declaration in 0..<Int32(world.declarationCount) {
			for child in world.edges(from: declaration) {
				parentsLeft[Int(child)] += 1
			}
		}
		counts[Int(world.rootDeclaration)] = 1
		var ready = [world.rootDeclaration]
		while let declaration = ready.popLast() {
			for child in world.edges(from: declaration) {
				let (sum, overflows) = counts[Int(child)].addingReportingOverflow(counts[Int(declaration)])
				counts[Int(child)] = overflows ? Int.max : sum
				parentsLeft[Int(child)] -= 1
				if parentsLeft[Int(child)] == 0 {
					ready.append(child)
				}
			}
		}
		return counts
	}
}
