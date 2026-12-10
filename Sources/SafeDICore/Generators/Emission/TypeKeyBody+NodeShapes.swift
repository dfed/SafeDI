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

extension TypeKeyLayout {
	// MARK: Node shapes

	/// What a view is keyed by in place of its plan node (`ViewKey.node`, `ClosedOnStatementKey.node`): one number for every
	/// plan node whose record and body are alike. A plan node is made once each time a generator writes its code, so two
	/// places hold one node exactly when they share a generator, which the construction memo decides and which must reach
	/// no output (`ConstructionSharingSchedule`): a place built again rather than shared holds a node of its own, alike in
	/// every way. Keyed by its node, it was a view of its own, so its function was declared once more under another name
	/// (graph fuzzer seed 2420 of the base corpus with lazily drawn nested labels). Two nodes take one number where their
	/// records hold the same values, with each place their bodies build taken by its own number, so the views a body is laid
	/// out as follow what it builds, never which generator built it. A record that holds a value no comparison here reads
	/// (a call of another module's code, or a construction's alternatives) keeps a number of its own, as its node did.
	/// The numbers are computed once per node, children first, with a stack of the layout's own, since a plan can be as
	/// deep as the module has types; each body's code is walked once to find its places, and again to make its shape only
	/// where another node's record holds the same property, function name and flags (`ShapeBucket`).
	mutating func shapeNumber(of built: BuiltPlaceRecord) -> Int {
		if let number = shapeNumbersByNode[built.node] {
			return number
		}
		// Each node's body is walked for its places once: the places it pushes are numbered before the node is on top of the
		// stack again, since each is numbered or found numbered when it leaves the stack, so the node is then numbered as it is.
		// The top is read in place and moved off the stack, so a record is copied only as a place's level hands it over.
		var stack = [(record: built, pushedItsPlaces: false)]
		while let top = stack.indices.last {
			guard shapeNumbersByNode[stack[top].record.node] == nil else {
				stack.removeLast()
				continue
			}
			if !stack[top].pushedItsPlaces {
				let pending = placesWithoutNumber(in: stack[top].record.children)
				guard pending.isEmpty else {
					stack[top].pushedItsPlaces = true
					stack.append(contentsOf: pending.map { (record: $0, pushedItsPlaces: false) })
					continue
				}
			}
			let current = stack.removeLast()
			shapeNumbersByNode[current.record.node] = number(ofShapeOf: current.record)
		}
		return shapeNumbersByNode[built.node] ?? 0
	}

	/// The number of the shape of `record`, every place of whose body has its number: the number of the first node before it
	/// whose shape is the same, or a new one, which a record holding a value no comparison here reads always takes.
	private mutating func number(ofShapeOf record: BuiltPlaceRecord) -> Int {
		guard record.callFields == nil, record.alternatives.isEmpty else {
			shapeCount += 1
			return shapeCount - 1
		}
		let bucket = ShapeBucket(record)
		// Most nodes are the first of their bucket, which hashes the bucket once to find it empty and fill it.
		guard !Self.numbersFirstOfBucket(record, as: shapeCount, among: &numberedNodesByBucket[bucket, default: []]) else {
			shapeCount += 1
			return shapeCount - 1
		}
		var numbered = numberedNodesByBucket[bucket, default: []]
		let shape = RecordShape(record, body: bodyShape(of: record.children))
		for index in numbered.indices {
			let numberedShape = numbered[index].shape ?? RecordShape(numbered[index].record, body: bodyShape(of: numbered[index].record.children))
			numbered[index].shape = numberedShape
			guard numberedShape != shape else {
				numberedNodesByBucket[bucket] = numbered
				return numbered[index].number
			}
		}
		numbered.append(NumberedNode(number: shapeCount, record: record, shape: shape))
		numberedNodesByBucket[bucket] = numbered
		shapeCount += 1
		return shapeCount - 1
	}

	/// Whether `record` is the first node of the bucket whose nodes are `numbered`, which it then joins as `number`, its
	/// shape made only once another node joins it.
	private static func numbersFirstOfBucket(_ record: BuiltPlaceRecord, as number: Int, among numbered: inout [NumberedNode]) -> Bool {
		guard numbered.isEmpty else { return false }
		numbered.append(NumberedNode(number: number, record: record, shape: nil))
		return true
	}

	/// The records of the places built by a function of their own in a body's code that have no number yet.
	private func placesWithoutNumber(in codes: [GeneratedCode]) -> [BuiltPlaceRecord] {
		var pending = [BuiltPlaceRecord]()
		// In the order `bodyShape(of:)` reads the code, so the places' numbers are given in the order they were.
		var stack = Array(codes.reversed())
		while let code = stack.popLast() {
			switch code.node {
			case .text:
				break
			case let .sequence(children), let .lines(children):
				stack.append(contentsOf: children.reversed())
			case let .indented(child, _), let .rootFunction(_, child), let .sendableFunction(child), let .omittingRootFunctions(child, _):
				stack.append(child)
			case let .place(plan):
				if case let .built(built) = plan.record {
					if shapeNumbersByNode[built.node] == nil {
						pending.append(built)
					}
				} else {
					stack.append(plan.code)
				}
			}
		}
		return pending
	}

	/// A plan node given a number of a shape of its own: the record of the first node of the shape, and its shape once it
	/// was made.
	struct NumberedNode {
		let number: Int
		let record: BuiltPlaceRecord
		var shape: RecordShape?
	}

	/// What two records of one shape hold alike, read before their shapes are made: the property, the function's name and
	/// whether there is one, and whether the place is `Sendable`, each a field of `RecordShape`.
	struct ShapeBucket: Hashable {
		init(_ record: BuiltPlaceRecord) {
			property = record.property
			functionName = record.functionName
			hasFunction = record.hasFunction
			isSendable = record.isSendable
		}

		let property: Property
		let functionName: String
		let hasFunction: Bool
		let isSendable: Bool
	}

	/// The pieces of a body's code, each place built by a function of its own taken by its number, which every such place
	/// has (`placesWithoutNumber(in:)`).
	private func bodyShape(of codes: [GeneratedCode]) -> [ShapePiece] {
		var pieces = [ShapePiece]()
		var stack = codes.reversed().map { ShapeStep.code($0) }
		while let step = stack.popLast() {
			switch step {
			case let .close(piece):
				pieces.append(piece)
			case let .code(code):
				switch code.node {
				case let .text(text):
					pieces.append(.text(text))
				case let .sequence(children):
					pieces.append(.open("sequence"))
					stack.append(.close(.close))
					stack.append(contentsOf: children.reversed().map { .code($0) })
				case let .lines(children):
					pieces.append(.open("lines"))
					stack.append(.close(.close))
					stack.append(contentsOf: children.reversed().map { .code($0) })
				case let .indented(child, indentation):
					pieces.append(.open("indented \(indentation)"))
					stack.append(.close(.close))
					stack.append(.code(child))
				case let .place(plan):
					// A place built by a function of its own is taken by its number. A cycle-closing scope or a place written as text:
					// its record and its code say all it builds. A closer's code is spelled from its record where it is laid out, so
					// the record is read too.
					switch plan.record {
					case let .built(built):
						pieces.append(.place(shapeNumbersByNode[built.node] ?? -1))
					case let .closer(closer):
						pieces.append(.closer(ClosingShape(closer)))
						stack.append(.close(.close))
						stack.append(.code(plan.code))
					case let .alias(alias):
						pieces.append(.alias(AliasShape(alias)))
						stack.append(.close(.close))
						stack.append(.code(plan.code))
					}
				// A record's children are its node's code, which holds no `.omittingRootFunctions`: only a root's hoisting wraps
				// code in one, around the root's own body (`RootFunctionHoisting`), after its nodes are recorded.
				case let .rootFunction(_, inPlace), let .omittingRootFunctions(inPlace, _):
					pieces.append(.open("rootFunction"))
					stack.append(.close(.close))
					stack.append(.code(inPlace))
				case let .sendableFunction(child):
					pieces.append(.open("sendableFunction"))
					stack.append(.close(.close))
					stack.append(.code(child))
				}
			}
		}
		return pieces
	}

	private enum ShapeStep {
		case code(GeneratedCode)
		case close(ShapePiece)
	}

	enum ShapePiece: Hashable {
		case text(String)
		case open(String)
		case close
		case place(Int)
		case closer(ClosingShape)
		case alias(AliasShape)
	}

	/// What a cycle-closing place's record holds, its types also by spelling.
	struct ClosingShape: Hashable {
		init(_ record: ClosingPlaceRecord) {
			property = record.property
			spellings = [record.property.typeDescription.asSource, record.rebindsRenameAs?.typeDescription.asSource ?? ""]
				+ record.forwardedProperties.map(\.typeDescription.asSource)
				+ record.cycleArguments.map(\.property.typeDescription.asSource)
			isErased = record.isErased
			isExtension = record.isExtension
			closedOnFunctionName = record.closedOnFunctionName
			forwardedProperties = record.forwardedProperties
			cycleArguments = record.cycleArguments
			passedArguments = record.passedArguments
			targetVariant = record.targetVariant
			rebindsLoopMember = record.rebindsLoopMember
			rebindsRenameAs = record.rebindsRenameAs
			wrapperValueTriedFirst = record.wrapperValueTriedFirst
		}

		let property: Property
		let spellings: [String]
		let isErased: Bool
		let isExtension: Bool
		let closedOnFunctionName: String
		let forwardedProperties: [Property]
		let cycleArguments: [PlaceRead]
		let passedArguments: [PassedArgument]
		let targetVariant: Int?
		let rebindsLoopMember: Bool
		let rebindsRenameAs: Property?
		let wrapperValueTriedFirst: String?
	}

	/// What a place written as text records besides its text, its types also by spelling.
	struct AliasShape: Hashable {
		init(_ record: AliasPlaceRecord) {
			property = record.property
			fulfillingProperty = record.fulfillingProperty
			spellings = [record.property.typeDescription.asSource, record.fulfillingProperty?.typeDescription.asSource ?? ""]
			text = record.text
			reads = record.reads
			readsOnlyIfAvailable = record.readsOnlyIfAvailable
		}

		let property: Property
		let fulfillingProperty: Property?
		let spellings: [String]
		let text: String
		let reads: [PlaceRead]?
		let readsOnlyIfAvailable: Bool
	}

	/// What a built place's record holds, its types also by spelling, which `TypeDescription`'s `==` reads past `any`.
	struct RecordShape: Hashable {
		init(_ record: BuiltPlaceRecord, body: [ShapePiece]) {
			property = record.property
			spellings = [record.property.typeDescription.asSource, record.concreteType.asSource, record.functionReturnType?.asSource ?? ""]
				+ record.forwardedProperties.map(\.typeDescription.asSource)
				+ record.cycleParameters.map(\.typeDescription.asSource)
				+ record.passedArguments.map(\.type.asSource)
				+ record.typesDeclaredEscaping.map(\.asSource).sorted()
			isErased = record.isErased
			concreteType = record.concreteType
			isExtension = record.isExtension
			target = record.target
			arguments = record.arguments
			forwardedProperties = record.forwardedProperties
			cycleParameters = record.cycleParameters
			callCycleArguments = record.callCycleArguments
			functionName = record.functionName
			isSendable = record.isSendable
			typesDeclaredEscaping = record.typesDeclaredEscaping
			lineEnd = record.lineEnd
			hasFunction = record.hasFunction
			passedArguments = record.passedArguments
			constructionValue = record.constructionValue
			argumentValues = record.argumentValues
			flags = [
				record.returnsPropertyType,
				record.functionAlwaysWritesReturn,
				record.wrapsCallOnOneLine,
				record.declaresOnlyItsFunction,
				record.returnsInsteadOfBindingItsWrapper,
				record.omitsTargetLeadingLine,
			]
			wrapperValueTriedFirst = record.wrapperValueTriedFirst
			row = record.row
			labelsCallPassesNil = record.labelsCallPassesNil
			leadingLineBefore = record.leadingLineBefore
			self.body = body
		}

		let property: Property
		let spellings: [String]
		let isErased: Bool
		let concreteType: TypeDescription
		let isExtension: Bool
		let target: ConstructionTarget
		let arguments: [PlaceRead]
		let forwardedProperties: [Property]
		let cycleParameters: [Property]
		let callCycleArguments: [PlaceRead]
		let functionName: String
		let isSendable: Bool
		let typesDeclaredEscaping: Set<TypeDescription>
		let lineEnd: String
		let hasFunction: Bool
		let passedArguments: [PassedArgument]
		let constructionValue: ConstructionValue?
		let argumentValues: [Int: ValuePath]
		let flags: [Bool]
		let wrapperValueTriedFirst: String?
		let row: Int32?
		let labelsCallPassesNil: Set<String>
		let leadingLineBefore: String?
		let body: [ShapePiece]
	}
}
