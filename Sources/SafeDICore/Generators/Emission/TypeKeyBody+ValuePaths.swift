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

extension BuiltPlaceRecord {
	/// The reads the place's construction makes where it is built: its arguments, then the reads of each alternative's
	/// closure and of the values that must be absent, then the reads of its construction value.
	var constructionReads: [PlaceRead] {
		OldAnswer.called("TypeKeyBody+ValuePaths:constructionReads:24")
		guard let sharingFields else { return arguments }
		var reads = [PlaceRead]()
		for (position, argument) in arguments.enumerated() {
			if let value = sharingFields.argumentValues[position] {
				reads.append(contentsOf: value.reads)
			} else {
				reads.append(argument)
			}
		}
		for alternative in alternatives {
			reads.append(contentsOf: alternative.closure.reads)
			for absent in alternative.requiresAbsent {
				reads.append(contentsOf: absent.reads)
			}
		}
		if let constructionValue {
			reads.append(contentsOf: constructionValue.value.reads)
		}
		return reads
	}

	/// The values the place's function is handed and declares for its body: what its wrapper forwards, then its passed
	/// arguments, which a read in its body resolves to as it resolves to a forwarded value.
	var parameterProperties: [Property] {
		OldAnswer.called("TypeKeyBody+ValuePaths:parameterProperties:48")
		guard let sharingFields else { return forwardedProperties }
		return forwardedProperties + sharingFields.passedArguments.map { Property(label: $0.parameterName, typeDescription: $0.type) }
	}

	/// The reads the place's call makes in its parent's body: what it passes its cycle parameters, then the reads of what
	/// it hands its passed arguments.
	var callSiteReads: [PlaceRead] {
		OldAnswer.called("TypeKeyBody+ValuePaths:callSiteReads:55")
		guard let sharingFields else { return callCycleArguments }
		return callCycleArguments + sharingFields.passedArguments.flatMap(\.value.reads)
	}

	/// The shape of what the place's construction does besides calling its target, for a structural key: never a label a
	/// read names apart from the read itself.
	func constructionShape(shapes: inout StructuralKeyParts) -> [String] {
		OldAnswer.called("TypeKeyBody+ValuePaths:constructionShape:62")
		guard sharingFields != nil else { return [] }
		var shape = [String]()
		for alternative in alternatives {
			var requiresAbsent = [String]()
			for value in alternative.requiresAbsent {
				requiresAbsent.append(shapes.shape(of: value))
			}
			shape.append("alternative|\(shapes.shape(of: alternative.closure))|\(alternative.bindingName ?? "")|\(requiresAbsent.joined(separator: ","))|\(alternative.use)|\(alternative.resultWrapper?.asSource ?? "")|\(alternative.answersBeforeBody)")
		}
		for (position, value) in argumentValues.sorted(by: { $0.key < $1.key }) {
			shape.append("argumentValue|\(position)|\(shapes.shape(of: value))")
		}
		if let constructionValue {
			shape.append("value|\(shapes.shape(of: constructionValue.value))|\(constructionValue.resultWrapper?.asSource ?? "")")
		}
		if let functionReturnType {
			shape.append("returns|\(functionReturnType.asSource)")
		}
		return shape
	}
}

extension ClosingPlaceRecord {
	/// The reads the closing call makes: what it passes the cycle parameters, then the reads of its passed arguments, then
	/// the re-entries it uses.
	var callSiteReads: [PlaceRead] {
		OldAnswer.called("TypeKeyBody+ValuePaths:callSiteReads:88")
		let reads = passedArguments.isEmpty ? cycleArguments : cycleArguments + passedArguments.flatMap(\.value.reads)
		return reentryUse.map { reads + $0.reads } ?? reads
	}
}

extension ValuePath {
	/// The ordinary reads the path makes, in the order it is spelled.
	var reads: [PlaceRead] {
		OldAnswer.called("TypeKeyBody+ValuePaths:reads:96")
		return switch self {
		case .rootDeclaration,
		     .passedArgument,
		     .emptyInitialization:
			[]
		case let .read(read):
			[read]
		case let .memberRead(_, base):
			base.reads
		case let .call(_, value, arguments, _):
			value.reads + arguments
		case let .implicitMemberCall(_, arguments):
			arguments
		case let .spliced(segments):
			segments.flatMap(\.reads)
		}
	}

	/// The functions the path names that a statement before it declares (`ValueSegment.declaredFunction`), in the order
	/// it is spelled.
	var declaredFunctionNames: [String] {
		OldAnswer.called("TypeKeyBody+ValuePaths:declaredFunctionNames:117")
		return switch self {
		case .rootDeclaration,
		     .read,
		     .passedArgument,
		     .emptyInitialization,
		     .implicitMemberCall:
			[]
		case let .memberRead(_, base):
			base.declaredFunctionNames
		case let .call(_, value, _, _):
			value.declaredFunctionNames
		case let .spliced(segments):
			segments.flatMap { segment -> [String] in
				switch segment {
				case .text:
					[]
				case let .value(value):
					value.declaredFunctionNames
				case let .declaredFunction(name):
					[name]
				}
			}
		}
	}

	/// The names of the passed arguments the path reads.
	var passedArgumentNames: [String] {
		OldAnswer.called("TypeKeyBody+ValuePaths:passedArgumentNames:144")
		return switch self {
		case .rootDeclaration,
		     .read,
		     .emptyInitialization,
		     .implicitMemberCall:
			[]
		case let .passedArgument(name):
			[name]
		case let .memberRead(_, base):
			base.passedArgumentNames
		case let .call(_, value, _, _):
			value.passedArgumentNames
		case let .spliced(segments):
			segments.flatMap { segment -> [String] in
				guard case let .value(value) = segment else { return [] }
				return value.passedArgumentNames
			}
		}
	}
}

extension ValueSegment {
	/// The reads the segment makes, in the order it is spelled.
	var reads: [PlaceRead] {
		OldAnswer.called("TypeKeyBody+ValuePaths:reads:168")
		return switch self {
		case .text,
		     .declaredFunction:
			[]
		case let .value(value):
			value.reads
		}
	}
}

extension PlaceRead {
	/// The read for a structural key: its argument label, label, property, and whether it reads `nil`.
	var shape: String {
		OldAnswer.called("TypeKeyBody+ValuePaths:shape:181")
		return "\(argumentLabel):\(label):\(property.asSource):\(source == .nil)"
	}
}

extension PassedArgument {
	/// The argument for a caller's structural key: its parameter, its type and the shape of its value.
	func part(parts: inout StructuralKeyParts) -> StructuralKeyParts.Part {
		OldAnswer.called("TypeKeyBody+ValuePaths:part:188")
		return .passed(
			parameterName: parameterName,
			type: type.asSource,
			value: parts.id(of: value),
			staysOutsideSendableFunctions: staysOutsideSendableFunctions,
		)
	}

	/// The argument for a closer's structural key: a read as its parameter, its type and the label it reads, never the
	/// declaration that resolves to, which `checkEveryRead` proves alike at every member; any other value as a built
	/// place's call keys it (`part(parts:)`), so a closing call and a built call of one function that hand alike values
	/// share a key. Each value is checked as a built call's is (`checkValuePaths`, `checkSendableMarks`).
	func closerPart(parts: inout StructuralKeyParts) -> StructuralKeyParts.Part {
		OldAnswer.called("TypeKeyBody+ValuePaths:closerPart:201")
		return switch value {
		case let .read(read):
			.passedRead(parameterName: parameterName, type: type.asSource, label: read.label)
		case .rootDeclaration,
		     .passedArgument,
		     .memberRead,
		     .call,
		     .implicitMemberCall,
		     .emptyInitialization,
		     .spliced:
			part(parts: &parts)
		}
	}
}

extension TypeKeyLayout {
	// MARK: Passed arguments and value paths

	/// The passed arguments the statement at `index` of `body` hands the function it calls, as its own place records them.
	func passedArguments(ofStatementAt index: Int, inBody body: Int) -> [PassedArgument] {
		OldAnswer.called("TypeKeyBody+ValuePaths:passedArguments:221")
		return switch bodies[body].statements[index] {
		case .built:
			passedArgumentsByCall[[body, index]] ?? []
		case let .closer(record, _):
			record.passedArguments
		case let .function(record, _):
			// The binding of a function a place written as text declares hands it what it takes beside the forwarded values.
			record.function?.bindingArguments ?? []
		case .inline,
		     .alias:
			[]
		}
	}

	/// Whether every value path of every place names only passed arguments its function takes, the root's only those of
	/// `rootPassedArgumentNames`, and each ordinary read in a path reads in the type key's code what it reads in the path
	/// key's.
	func checkValuePaths() -> Bool {
		OldAnswer.called("TypeKeyBody+ValuePaths:checkValuePaths:239")
		for body in bodies.indices where skeletonsByBody[body] == nil {
			let owner = classByBody[body]
			// A function a place written as text declares takes its binding's arguments (`CallingFunction.passedParameters`).
			let takenNames = owner == 0 ? rootPassedArgumentNames : Set(representative(of: owner)?.passedArguments.map(\.parameterName) ?? callingFunction(ofClass: owner)?.passedParameters.map(\.label) ?? [])
			let statements = bodies[body].statements
			func check(_ path: ValuePath, before index: Int) -> Bool {
				guard path.passedArgumentNames.allSatisfy(takenNames.contains),
				      // A function is in scope only where a statement before the value's in its own body declares it.
				      path.declaredFunctionNames.allSatisfy({ bodies[body].positionsByDeclaredFunction[$0]?.contains(where: { $0 < index }) == true })
				else { return false }
				return path.reads.allSatisfy { read in
					checkRead(read, inBody: body, before: index, owner: owner, isNilAtEveryMember: read.source == .nil)
				}
			}
			if let record = bodies[body].record {
				guard record.argumentValues.keys.allSatisfy({ $0 < record.arguments.count }) else { return false }
				for path in record.argumentValues.values {
					guard check(path, before: statements.count) else { return false }
				}
				for path in record.alternatives.flatMap({ [$0.closure] + $0.requiresAbsent }) + (record.constructionValue.map { [$0.value] } ?? []) {
					guard check(path, before: statements.count) else { return false }
				}
			}
			for index in statements.indices {
				if case let .inline(record) = statements[index] {
					guard record.argumentValues.keys.allSatisfy({ $0 < record.arguments.count }) else { return false }
					for path in record.argumentValues.values {
						guard check(path, before: index) else { return false }
					}
					for path in record.alternatives.flatMap({ [$0.closure] + $0.requiresAbsent }) + (record.constructionValue.map { [$0.value] } ?? []) {
						guard check(path, before: index) else { return false }
					}
				}
				for argument in passedArguments(ofStatementAt: index, inBody: body) {
					guard check(argument.value, before: index) else { return false }
				}
			}
		}
		return true
	}

	/// Whether no value that stays outside `@Sendable` functions is read, or handed on, by a class whose function is
	/// `@Sendable`.
	func checkSendableMarks() -> Bool {
		OldAnswer.called("TypeKeyBody+ValuePaths:checkSendableMarks:283")
		for owner in membersByClass.indices.dropFirst() where isDecorated[owner] {
			for member in membersByClass[owner] {
				// A function written as text reads only what its statements read, which the loop below checks.
				guard bodies[member].record.map({ record in
					!record.constructionReads.contains(where: \.staysOutsideSendableFunctions)
						&& !record.passedArguments.contains(where: \.staysOutsideSendableFunctions)
				}) ?? (bodies[member].callingFunction != nil)
				else { return false }
				for (index, statement) in bodies[member].statements.enumerated() {
					let reads: [PlaceRead] = switch statement {
					case let .built(child):
						bodies[child].record?.callCycleArguments ?? []
					case let .inline(record):
						record.constructionReads
					case let .closer(record, _):
						record.callSiteReads
					case .alias:
						// A place written as text reads what the layout's text reads list (another lane's).
						[]
					case let .function(record, _):
						record.listedReads
					}
					let passed = passedArguments(ofStatementAt: index, inBody: member)
					guard !reads.contains(where: \.staysOutsideSendableFunctions),
					      !passed.contains(where: { $0.staysOutsideSendableFunctions || $0.value.reads.contains(where: \.staysOutsideSendableFunctions) })
					else { return false }
				}
			}
		}
		return true
	}

	/// `path` as a statement before `index` of `owner`'s body spells it, or `nil` where a read cannot be spelled.
	func spelledValuePath(_ path: ValuePath, inClass owner: Int, before index: Int) -> String? {
		OldAnswer.called("TypeKeyBody+ValuePaths:spelledValuePath:317")
		switch path {
		case let .rootDeclaration(name),
		     let .passedArgument(name):
			return name
		case let .read(read):
			return spelledValue(of: read, inClass: owner, before: index)
		case let .emptyInitialization(type):
			return "\(type.asSource)()"
		case let .memberRead(names, base):
			return spelledValuePath(base, inClass: owner, before: index).map { "\($0).\(names.joined(separator: "."))" }
		case let .call(name, value, arguments, argumentsWrapper):
			guard let receiver = spelledValuePath(value, inClass: owner, before: index) else { return nil }
			var spelledArguments = [String]()
			for argument in arguments {
				guard let value = spelledValue(of: argument, inClass: owner, before: index) else { return nil }
				spelledArguments.append("\(argument.argumentLabel.spelledAsArgumentLabel): \(value)")
			}
			let joined = spelledArguments.joined(separator: ", ")
			if let argumentsWrapper {
				return "\(receiver).\(name)(\(argumentsWrapper.asSource)(\(joined)))"
			} else {
				return "\(receiver).\(name)(\(joined))"
			}
		case let .implicitMemberCall(name, arguments):
			var spelledArguments = [String]()
			for argument in arguments {
				guard let value = spelledValue(of: argument, inClass: owner, before: index) else { return nil }
				spelledArguments.append("\(argument.argumentLabel.spelledAsArgumentLabel): \(value)")
			}
			return ".\(name)(\(spelledArguments.joined(separator: ", ")))"
		case let .spliced(segments):
			var spelled = ""
			for segment in segments {
				switch segment {
				case let .text(text):
					spelled += text
				case let .value(value):
					guard let value = spelledValuePath(value, inClass: owner, before: index) else { return nil }
					spelled += value
				case let .declaredFunction(name):
					spelled += name
				}
			}
			return spelled
		}
	}

	/// The value `read` passes where a statement before `index` of `owner`'s body makes it.
	func spelledValue(of read: PlaceRead, inClass owner: Int, before index: Int) -> String? {
		OldAnswer.called("TypeKeyBody+ValuePaths:spelledValue:366")
		guard read.source != .nil else { return "nil" }
		// A read of a local no statement before it binds is not spelled `nil`, which would compile wherever the parameter is
		// optional and pass nothing where the user passed a value: the layout fails, and the mock is refused.
		guard let declaredType = type(of: typeLookUp(read.label, inClass: owner, before: index), label: read.label) else { return nil }
		return Self.spelledRead(read, declaredAs: declaredType)
	}

	/// The construction of `record`, made before `index` of `owner`'s body: its construction value or its call, `call`,
	/// after each alternative in order.
	///   - argumentValuesAsRead: The values of the construction's arguments with none of those at the given positions
	///     replaced, for a closure called with them as the place reads them
	///     (`ConstructionAlternative.positionsCalledWithArgumentAsRead`).
	///   - keptCallErasure: The type `call` is erased to where the record erases, if any, so that an alternative that builds
	///     the place with some arguments left to their defaults
	///     (`ConstructionAlternative.Use.constructionWhenSet(keepingArgumentsAt:)`) erases its call alike.
	func spelledConstruction(of record: BuiltPlaceRecord, call: String, argumentValues: [String], argumentValuesAsRead: (Set<Int>) -> [String]?, erasingKeptCallTo keptCallErasure: TypeDescription?, inClass owner: Int, before index: Int) -> String? {
		OldAnswer.called("TypeKeyBody+ValuePaths:spelledConstruction:382")
		var construction = call
		if let constructionValue = record.constructionValue {
			guard let value = spelledValuePath(constructionValue.value, inClass: owner, before: index) else { return nil }
			construction = constructionValue.resultWrapper.map { "\($0.asSource)(\(value))" } ?? value
		}
		for alternative in record.alternatives.reversed() {
			guard let (conditions, value) = spelledAlternative(alternative, of: record, argumentValues: argumentValues, argumentValuesAsRead: argumentValuesAsRead, erasingKeptCallTo: keptCallErasure, inClass: owner, before: index) else { return nil }
			if conditions.isEmpty {
				construction = value
			} else {
				let otherwise = construction.hasPrefix("if ") ? construction : "{ \(construction) }"
				construction = "if \(conditions.joined(separator: ", ")) { \(value) } else \(otherwise)"
			}
		}
		return construction
	}

	/// The statements a function whose body builds `record`'s children writes before them, each returning the value of one
	/// of the record's first alternatives that answer with nothing the body builds (`ConstructionAlternative.answersBeforeBody`)
	/// where its conditions hold, so the function builds no child where one answers, as 2.4.5 decides at the place's
	/// wrapper; and `record` without those alternatives, whose construction the function returns after its body. The
	/// arguments are those of
	/// `spelledConstruction(of:call:argumentValues:argumentValuesAsRead:erasingKeptCallTo:inClass:before:)`.
	func spelledEarlyReturns(of record: BuiltPlaceRecord, argumentValues: [String], argumentValuesAsRead: (Set<Int>) -> [String]?, erasingKeptCallTo keptCallErasure: TypeDescription?, inClass owner: Int, before index: Int) -> (statements: [String], record: BuiltPlaceRecord)? {
		OldAnswer.called("TypeKeyBody+ValuePaths:spelledEarlyReturns:406")
		var statements = [String]()
		var record = record
		// An alternative with no condition, neither bound nor requiring a value absent, answers always: it is left to the
		// construction.
		while let alternative = record.alternatives.first, alternative.answersBeforeBody, alternative.bindingName != nil || !alternative.requiresAbsent.isEmpty {
			guard let spelled = spelledAlternative(alternative, of: record, argumentValues: argumentValues, argumentValuesAsRead: argumentValuesAsRead, erasingKeptCallTo: keptCallErasure, inClass: owner, before: index) else { return nil }
			statements.append("if \(spelled.conditions.joined(separator: ", ")) { return \(spelled.value) }")
			record.alternatives.removeFirst()
		}
		GenerationWork.record(statements.count, by: .spellingEarlyReturns)
		return (statements, record)
	}

	/// The conditions under which `alternative` of `record` answers, and the value it answers with, made before `index` of
	/// `owner`'s body, with the arguments of
	/// `spelledConstruction(of:call:argumentValues:argumentValuesAsRead:erasingKeptCallTo:inClass:before:)`.
	private func spelledAlternative(_ alternative: ConstructionAlternative, of record: BuiltPlaceRecord, argumentValues: [String], argumentValuesAsRead: (Set<Int>) -> [String]?, erasingKeptCallTo keptCallErasure: TypeDescription?, inClass owner: Int, before index: Int) -> (conditions: [String], value: String)? {
		OldAnswer.called("TypeKeyBody+ValuePaths:spelledAlternative:423")
		guard let closure = spelledValuePath(alternative.closure, inClass: owner, before: index) else { return nil }
		var conditions = [String]()
		if let bindingName = alternative.bindingName {
			conditions.append(bindingName == closure ? "let \(bindingName)" : "let \(bindingName) = \(closure)")
		} else if case .constructionWhenSet = alternative.use {
			conditions.append(closure)
		}
		for absent in alternative.requiresAbsent {
			guard let value = spelledValuePath(absent, inClass: owner, before: index) else { return nil }
			conditions.append("\(value) == nil")
		}
		let callee = alternative.bindingName ?? closure
		guard let valuesAsRead = alternative.positionsCalledWithArgumentAsRead.isEmpty ? argumentValues : argumentValuesAsRead(alternative.positionsCalledWithArgumentAsRead) else { return nil }
		var calledWith = valuesAsRead
		for (position, pieces) in alternative.argumentsMadeOfOtherArguments {
			var value = ""
			for piece in pieces {
				switch piece {
				case let .text(text):
					value += text
				case let .argument(at: other):
					value += valuesAsRead[other]
				}
			}
			calledWith[position] = value
		}
		let result = switch alternative.use {
		case .calledWithConstructionArguments:
			"\(callee)(\(calledWith.joined(separator: ", ")))"
		case .calledWithNoArguments:
			"\(callee)()"
		case let .calledWithArguments(positions):
			"\(callee)(\(positions.map { calledWith[$0] }.joined(separator: ", ")))"
		case let .calledWithTupleOfArguments(positions):
			"\(callee)((\(positions.map { "\(record.arguments[$0].label): \(calledWith[$0])" }.joined(separator: ", "))))"
		case .boundValue:
			callee
		case let .wrapped(wrapperType):
			"\(wrapperType.spelledForConstruction)(\(callee))"
		case let .constructionWhenSet(positions):
			Self.spelledCall(of: record, keeping: positions.map { (calledWith[$0], record.arguments[$0]) }, erasedTo: keptCallErasure)
		}
		return (conditions, alternative.resultWrapper.map { "\($0.asSource)(\(result))" } ?? result)
	}
}

/// The parts of the structural keys of one partition of places into classes (`computeClasses`), each an id. A key was a
/// list of strings, each a part spelled out: a passed argument's type, value and flags spelled into one string, and a
/// value path spelled out again at each of its member reads. Two parts take one id exactly when they are alike in what
/// their strings spelled, so two keys are equal exactly when their strings were, and no class moves; a part's value path
/// is an id too, made of its base's id. Ids are handed out in the order parts are first met and are read only for
/// equality, never for order. It holds one entry per distinct part and path met, and dies with `computeClasses`.
struct StructuralKeyParts {
	/// A part of a structural key. Each case is a kind of string the key held, so no two kinds of part are alike.
	enum Part: Hashable {
		/// What the place builds and how, as `structuralKey(of:isInSendableFamily:parts:)` lists it.
		case header(
			concreteType: String,
			callee: String,
			isExtension: Bool,
			lineEnd: String,
			isInSendableFamily: Bool,
			forwardedProperties: [String],
			reads: [String],
		)
		case argument(argumentLabel: String, label: String, property: String)
		/// A part spelled as text: what a construction does besides calling its target, or an inline or alias statement.
		case text(String)
		case parameter(name: String, type: String)
		/// A parameter a variant of the per-type plan takes for a label its body's answers declare.
		case variantParameter(String)
		/// A call of a built place's function or a closer's, and the rename a closer rebinds of a loop member, if any; for a
		/// built place that declares only its function (`BuiltPlaceRecord.declaresOnlyItsFunction`), its declaration, which
		/// binds nothing; the value its binding reads first, if any (`BuiltPlaceRecord.wrapperValueTriedFirst`); and how it
		/// uses the re-entries its body holds (`ReentryUse.structuralKey`).
		case call(property: String, isErased: Bool, isExtension: Bool, rebindsRenameAs: String?, declaresOnlyItsFunction: Bool, triedFirst: String?, reentryUse: String?)
		/// A function a place written as text declares before its binding (`AliasPlaceRecord.function`): what its
		/// declaration spells besides its statements and its call, which the body's own parts hold.
		case callingFunction(name: String, isSendable: Bool, parameters: [String], typesDeclaredEscaping: [String], returnType: String)
		/// The statement of a place written as text that declares such a function: its binding and the function's name.
		case functionStatement(property: String, functionName: String, reads: [String], binding: String)
		case passedArgumentCount(Int)
		case passed(parameterName: String, type: String, value: Int, staysOutsideSendableFunctions: Bool)
		case passedRead(parameterName: String, type: String, label: String)
	}

	/// The id of `part`.
	mutating func id(of part: Part) -> Int {
		OldAnswer.called("TypeKeyBody+ValuePaths:id:511")
		guard let id = idsByPart[part] else {
			let id = idsByPart.count
			idsByPart[part] = id
			return id
		}
		return id
	}

	/// The id of `value`'s shape, spelled for a part spelled as text.
	mutating func shape(of value: ValuePath) -> String {
		OldAnswer.called("TypeKeyBody+ValuePaths:shape:521")
		return "v\(id(of: value))"
	}

	// MARK: Private

	private enum Node: Hashable {
		case rootDeclaration(String)
		case read(String)
		case passedArgument(String)
		case member(name: String, base: Int)
		case call(name: String, value: Int, arguments: [String], argumentsWrapper: String?)
		case implicitMemberCall(name: String, arguments: [String])
		case emptyInitialization(String)
		case spliced([Segment])
	}

	/// A segment of a spliced path: its text, its value's id, or the function's name, each a case of its own so no two
	/// kinds of segment are alike.
	private enum Segment: Hashable {
		case text(String)
		case value(Int)
		case declaredFunction(String)
	}

	private var idsByPart = [Part: Int]()
	private var idsByNode = [Node: Int]()

	/// The id of `value`, reached through its member reads without recursing, since a chain of them can be as deep as the
	/// configurations it reads through.
	mutating func id(of value: ValuePath) -> Int {
		OldAnswer.called("TypeKeyBody+ValuePaths:id:551")
		var members = [String]()
		var current = value
		var node: Node
		reading: while true {
			switch current {
			case let .memberRead(names, base):
				members = names
				current = base
			case let .rootDeclaration(name):
				node = .rootDeclaration(name)
				break reading
			case let .read(read):
				node = .read(read.shape)
				break reading
			case let .passedArgument(name):
				node = .passedArgument(name)
				break reading
			case let .call(name, value, arguments, argumentsWrapper):
				node = Node.call(
					name: name,
					value: id(of: value),
					arguments: arguments.map(\.shape),
					argumentsWrapper: argumentsWrapper?.asSource,
				)
				break reading
			case let .implicitMemberCall(name, arguments):
				node = .implicitMemberCall(name: name, arguments: arguments.map(\.shape))
				break reading
			case let .emptyInitialization(type):
				node = .emptyInitialization(type.asSource)
				break reading
			case let .spliced(segments):
				var spliced = [Segment]()
				for segment in segments {
					switch segment {
					case let .text(text):
						spliced.append(.text(text))
					case let .value(value):
						spliced.append(.value(id(of: value)))
					case let .declaredFunction(name):
						spliced.append(.declaredFunction(name))
					}
				}
				node = .spliced(spliced)
				break reading
			}
		}
		return id(of: node, beneath: members)
	}

	/// The id of `node` read through `members`, the read nearest the node first.
	private mutating func id(of node: Node, beneath members: [String]) -> Int {
		OldAnswer.called("TypeKeyBody+ValuePaths:id:603")
		var id = id(of: node)
		for member in members {
			id = self.id(of: .member(name: member, base: id))
		}
		return id
	}

	private mutating func id(of node: Node) -> Int {
		OldAnswer.called("TypeKeyBody+ValuePaths:id:611")
		guard let id = idsByNode[node] else {
			let id = idsByNode.count
			idsByNode[node] = id
			return id
		}
		return id
	}
}

extension TypeKeyLayout {
	/// The call of `record`'s construction with only the given arguments, erased to `erasedType` where the record erases.
	static func spelledCall(of record: BuiltPlaceRecord, keeping arguments: [(value: String, read: PlaceRead)], erasedTo erasedType: TypeDescription?) -> String {
		OldAnswer.called("TypeKeyBody+ValuePaths:spelledCall:623")
		var call = Expression.construction(record.target, arguments: labeled(arguments.map(\.value), of: arguments.map(\.read)))
		if let erasedType {
			call = call.erased(to: erasedType, where: record.isErased)
		}
		return call.spelled
	}
}
