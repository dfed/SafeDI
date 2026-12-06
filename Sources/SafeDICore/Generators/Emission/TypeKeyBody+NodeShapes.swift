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
	/// deep as the module has types; each body's code is walked once.
	mutating func shapeNumber(of built: BuiltPlaceRecord) -> Int {
		if let number = shapeNumbersByNode[built.node] {
			return number
		}
		var stack = [built]
		while let current = stack.last {
			guard shapeNumbersByNode[current.node] == nil else {
				stack.removeLast()
				continue
			}
			var pending = [BuiltPlaceRecord]()
			let body = bodyShape(of: current.children, pending: &pending)
			guard pending.isEmpty else {
				stack.append(contentsOf: pending)
				continue
			}
			stack.removeLast()
			let shape: NodeShape = if current.callFields != nil || !current.alternatives.isEmpty {
				.unique(ObjectIdentifier(current.node))
			} else {
				.record(RecordShape(current, body: body))
			}
			shapeNumbersByNode[current.node] = numbersByShape[shape] ?? {
				let number = numbersByShape.count
				numbersByShape[shape] = number
				return number
			}()
		}
		return shapeNumbersByNode[built.node] ?? 0
	}

	/// The pieces of a body's code, each place built by a function of its own taken by its number, or, where a place's
	/// number is not computed yet, `pending` holding that place's record.
	private func bodyShape(of codes: [GeneratedCode], pending: inout [BuiltPlaceRecord]) -> [ShapePiece] {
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
					if case let .built(built) = plan.record {
						if let number = shapeNumbersByNode[built.node] {
							pieces.append(.place(number))
						} else {
							pending.append(built)
						}
					} else {
						// A cycle-closing scope or a place written as text: its record and its code say all it builds. A closer's code
						// is spelled from its record where it is laid out, so the record is read too.
						switch plan.record {
						case let .closer(closer):
							pieces.append(.closer(ClosingShape(closer)))
						case let .alias(alias):
							pieces.append(.alias(AliasShape(alias)))
						case .built, .none:
							pieces.append(.open("place"))
						}
						stack.append(.close(.close))
						stack.append(.code(plan.code))
					}
				// A place's code holds no `.omittingRootFunctions`, which stands only around a root's body
				// (`GeneratedCode.statementsAreLaidOutByTypeKey`), so the walk reads it as a root function's code, never meeting it.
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

	enum NodeShape: Hashable {
		case record(RecordShape)
		case unique(ObjectIdentifier)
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
