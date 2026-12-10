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

/// The home of each mocked type the module's pass of rows lays out (`MockWorldsSharing.homes()`): a `static func` in the
/// type's own extension that builds the type as each `mock()` of the module builds it, which every `mock()` and every
/// other home calls in place of declaring the row's function. A home takes what the row's function captured, then the
/// function's own parameters, and holds the function's body beneath the functions of the rows it calls that are no home.
///
/// Holds each home's declaration, made once per module before any world is lowered, so that every world calls one text:
/// what it holds lives as long as the module's mock generation. Work: each home visits the rows it holds once, so the
/// module's homes visit at most the rows times the homes that reach each (an unmocked row two homes reach is written in
/// both, as the design accepts), and each world visits its references once.
struct MockHomes: Sendable {
	/// One mocked type's home.
	struct Home: Sendable {
		let row: Int32
		let type: TypeDescription
		let mockAttributes: String
		/// Whether the home is of a row built in the `@Sendable` family (`MockBuilderHome.isSendable`): `nonisolated`, spelled
		/// from the row's `@Sendable` text, and callable from any caller.
		let isSendable: Bool
		/// The labels the row's function captures, which the home takes first and each call hands as `label: label`.
		let capturedLabels: [String]
		let capturedTypes: [TypeDescription]
		/// Whether the row's function takes its configuration and nothing else of its own (`MockBuilderHome.ownParameters`), so
		/// a `mock()` of the type can be one call of the home (`ownHomeCall(of:fields:indent:)`).
		let takesOnlyItsConfiguration: Bool
		/// The text of the row's function the home is spelled from, which a world's reference must name to call it.
		let key: RowTextKey

		/// The name the home is declared under: a type may have one home of each family.
		var functionName: String {
			isSendable ? ReservedName.sendableMockBuilderFunctionName : ReservedName.mockBuilderFunctionName
		}
	}

	/// The homes, by row.
	let homeByRow: [Int32: Home]
	/// The homes outside the `@Sendable` family, by the type each is of: a type has at most one.
	let homeByType: [TypeDescription: Home]
	/// Each home's declaration, by row.
	let declarationByRow: [Int32: Declaration]
	/// The rows that may have a home before the pass lays any out, which these homes are spelled from.
	let table: Table

	/// A home's declaration: its text, a member of its type's extension, the rows of the homes it calls, and the names its
	/// text gives what a world's text would name otherwise, which the claims of a world restore
	/// (`MockHomeClaims.Home.renamed`).
	struct Declaration: Sendable {
		let text: String
		let calledRows: [Int32]
		/// The name of the local function each home call in the text replaces, in text order.
		let callNames: [String]
		/// The name of each function the text declares or calls through a home, by the text the function is spelled from.
		let functionNames: [RowTextKey: String]
		/// The rows whose text the declaration spells: the home's own row, then each row it declares as a local function, in
		/// the order it declares them. The file that hosts the home imports what these rows need imported themselves.
		let heldRows: [Int32]
	}

	/// The homes of `table`, the module's rows' (`MockHomes.Table`), spelled from `prelaid`, the module's pass of rows;
	/// `nil` where no row has a home, or a home cannot be spelled from the pass's text, where every world keeps its rows'
	/// functions, as without homes.
	init?(table: Table, prelaid: PrelaidRows) {
		var candidates = [Int32: Home]()
		for (row, home) in table.homeByRow {
			// What only the pass's layout knows: the row's skeleton, whether its class is `Sendable` of itself, and its text.
			guard let skeleton = prelaid.skeletons[row] else { continue }
			let prelaidClass = prelaid.classes[skeleton.passClass]
			let key = RowTextKey(row: row, isSendable: home.isSendable, parameters: prelaidClass.parameters)
			guard home.isSendable || !prelaidClass.isSendableOfItself, prelaid.texts[key] != nil else { continue }
			// The pass's text takes a label as a parameter where its calls pass the function other declarations of it, as a
			// call from a function placed beside the one that declares it does, though the row's own reads, of one world's
			// variant, capture it. The text's parameter is what its body reads, so the home takes the label once, as that
			// parameter, and each call hands it what the world's call of the function hands it.
			let passedReadLabels = Set(prelaidClass.passedReadLabels)
			let capturedParameters = home.capturedParameters.filter { !passedReadLabels.contains($0.label) }
			candidates[row] = Home(
				row: row,
				type: home.type,
				mockAttributes: home.mockAttributes,
				isSendable: home.isSendable,
				capturedLabels: capturedParameters.map(\.label),
				capturedTypes: capturedParameters.map(\.typeDescription),
				takesOnlyItsConfiguration: home.ownParameters.map(\.label) == [ReservedName.mockOverridesParameterName],
				key: key,
			)
		}
		self.table = table
		// Each candidate's own text is in the pass (the guard above), and the pass decides before this point which rows it
		// lays out and which have homes, so no test or corpus graph has a candidate the pass's text cannot spell. Should one
		// ever have none, the module keeps every world's row functions, as without homes, which is always correct, rather
		// than spelling the other homes again without it in rounds no input reaches.
		var declarationByRow = [Int32: Declaration]()
		for (row, home) in candidates {
			guard let declaration = Self.declaration(of: home, among: candidates, prelaid: prelaid) else { return nil }
			declarationByRow[row] = declaration
		}
		let homeByRow = candidates
		guard !homeByRow.isEmpty else { return nil }
		self.homeByRow = homeByRow
		self.declarationByRow = declarationByRow
		// Only a type with one row of a family that could have a home has one of that family, so no two homes share a type
		// and a family. A `mock()` is one call of its type's home of the plain family alone.
		homeByType = Dictionary(homeByRow.values.filter { !$0.isSendable }.map { ($0.type, $0) }, uniquingKeysWith: { first, _ in first })
	}

	/// A `mock()` that is one call of its own type's home: the home, the name in `mock()`'s scope of the value it hands
	/// each label the home captures, in the home's order, and the arguments it forwards the home's row, each
	/// `label: name`, in property order.
	struct OneCall {
		let home: Home
		let capturedArguments: [String]
		let forwardedArguments: [String]
		/// The labels the home captures that `mock()`'s signature binds none of, in the home's order: values the root binds
		/// as nodes of its level, such as those promoted to the mock, which the call is handed under their labels where
		/// the root's body binds them before any other node (`ownHomeCall(of:after:fields:indent:)`).
		let promotedCaptures: [String]
	}

	/// Why a mocked type's `mock()` is not one call of its own type's home, though the type has one
	/// (`oneCall(of:signature:overridesBoundBeforeNodes:rootNodeProperties:)`).
	enum OneCallRefusal: String, Error {
		/// The mocked type's root enters a cycle, whose entered places its body hands (the cycles lane's arm).
		case entersCycle
		/// The mocked type's configuration is of the `Sendable` form.
		case sendableConfiguration
		/// The row has no home.
		case noHome
		/// The home spells other attributes than the mocked type's `mock()`.
		case mockAttributesDiffer
		/// `mock()` takes a default-valued argument of the mocked type's initializer, which the home reads from its configuration.
		case rootDefaultParameter
		/// `mock()` wraps an instance it takes in a `LazilyInstantiated`, where the home's row reads the wrapper.
		case lazilyInstantiatedBinding
		/// `mock()` takes a builder.
		case builder
		/// `mock()` binds an override of a dependency instantiated only if available that nothing fulfills.
		case unavailableDependencyOverride
		/// `mock()` reads a parameter it takes as a `@Sendable` autoclosure into a local.
		case sendableAutoclosure
		/// The home captures a value `mock()` binds as a node of its level, such as one promoted to the mock, and the root's
		/// body binds another node first, so that a call handed it would build the nodes in another order.
		case captureBoundByNode
		/// `mock()` takes a value the home does not capture, so the home's row was laid out in another variant.
		case valueNotCaptured
		/// The home captures a value under a label `mock()`'s level binds as a node of another type (an instance where the
		/// home's row takes its `LazilyInstantiated` wrapper, say), so the home's row was laid out in another variant, whose
		/// call that node would not fit.
		case captureOfAnotherForm
	}

	/// Whether a mock root of a type is laid out, or is one call of its own type's home, as far as the facts of the type's
	/// declaration and the module say, before any row exists.
	enum OneCallDecision: Equatable, Sendable {
		case oneCall
		case laidOut(OneCallRefusal)
	}

	/// Why a mock root of `instantiable` is laid out whatever its row: it enters a cycle (`rootOnCycle`), or its
	/// configuration is of the `Sendable` form; `nil` where its row decides (`oneCallRowFacts(ofRow:mockAttributes:)`).
	static func oneCallDeclarationFacts(of instantiable: Instantiable, sendableConfigurationTypeNames: Set<String>, rootOnCycle: Bool) -> OneCallRefusal? {
		guard !rootOnCycle else { return .entersCycle }
		guard !sendableConfigurationTypeNames.contains(instantiable.concreteInstantiable.asSource) else { return .sendableConfiguration }
		return nil
	}

	/// The call of `home`, its own type's, that a `mock()` taking `signature` and binding `overridesBoundBeforeNodes` before
	/// its nodes is, or why it is none: each label the home captures is a flat received or uncovered parameter of `mock()`,
	/// or an override it binds, of the captured type, handed under its name in `mock()`'s scope, or else a node of the
	/// root's level, handed under its label (`OneCall.promotedCaptures`), and `mock()` takes nothing the home does not
	/// capture. Linear in the home's captures and `mock()`'s parameters.
	static func oneCall(of home: Home, signature: MockLowering.RootSignature, overridesBoundBeforeNodes: [ScopeGenerator.OnlyIfAvailableOverride], rootNodeProperties: Set<Property>) -> Result<OneCall, OneCallRefusal> {
		guard signature.rootDefaultParameters.isEmpty else { return .failure(.rootDefaultParameter) }
		guard signature.lazilyInstantiatedBindings.isEmpty else { return .failure(.lazilyInstantiatedBinding) }
		guard signature.passedUpBuilders.isEmpty else { return .failure(.builder) }
		guard signature.unavailableDependencyOverrideNames.isEmpty else { return .failure(.unavailableDependencyOverride) }
		guard !signature.uncoveredRootParameters.contains(where: \.isSendableAutoclosure) else { return .failure(.sendableAutoclosure) }
		// The values `mock()` binds from its signature, by label and type: each is one of the home's captures.
		var nameByCapture = [String: [TypeDescription: String]]()
		for parameter in signature.flatReceivedParameters + signature.uncoveredParameters {
			nameByCapture[parameter.property.label, default: [:]][parameter.property.typeDescription] = parameter.name
		}
		for override in overridesBoundBeforeNodes {
			nameByCapture[override.receivedProperty.label, default: [:]][override.receivedProperty.typeDescription] = override.name
		}
		let boundCount = nameByCapture.values.reduce(0) { $0 + $1.count }
		var capturedArguments = [String]()
		var promotedCaptures = [String]()
		for (label, type) in zip(home.capturedLabels, home.capturedTypes) {
			if let name = nameByCapture[label]?[type] {
				capturedArguments.append(name)
			} else {
				// A node of the root's level is handed under its label, so it must be the value the home's row captured, of
				// the same type: a node of another form is another variant's.
				guard rootNodeProperties.contains(Property(label: label, typeDescription: type)) else { return .failure(.captureOfAnotherForm) }
				capturedArguments.append(label)
				promotedCaptures.append(label)
			}
		}
		guard capturedArguments.count - promotedCaptures.count == boundCount else { return .failure(.valueNotCaptured) }
		// The row's function is handed each `@Forwarded` value as its own parameter, before its configuration.
		return .success(OneCall(home: home, capturedArguments: capturedArguments, forwardedArguments: signature.forwardedParameters.map { "\($0.property.label): \($0.name)" }, promotedCaptures: promotedCaptures))
	}

	/// The statement of a `mock()` that is one call of its own type's home, handing it each value it captures and a
	/// configuration made of each of `fields`, the members of the mock's overrides, read from them, at `indent`.
	static func ownHomeCall(of oneCall: OneCall, fields: [MockLowering.OverridesField], indent: String) -> String {
		let overrides = ReservedName.mockOverridesParameterName
		var arguments = zip(oneCall.home.capturedLabels, oneCall.capturedArguments).map { "\($0): \($1)" } + oneCall.forwardedArguments
		arguments.append("\(overrides): .init(\(fields.map { "\($0.name): \(overrides).\($0.name)" }.joined(separator: ", ")))")
		return "\(indent)return \(oneCall.home.type.asSource).\(ReservedName.mockBuilderFunctionName)(\(arguments.joined(separator: ", ")))"
	}

	/// The statements of a `mock()` that is one call of its own type's home, which captures values the root binds as nodes
	/// of its level (`OneCall.promotedCaptures`): the statements of the root's laid out body, `statements`, that bind those
	/// values, where they are its first statements and each binds one under its label, then the call. The home's body is
	/// the rest of the root's, in the same order, so the call builds every node in the order the body would; `nil` where
	/// another statement comes before one of them, as the call would then build that node after them.
	static func ownHomeCall(of oneCall: OneCall, after statements: String, fields: [MockLowering.OverridesField], indent: String) -> String? {
		var promoted = Set(oneCall.promotedCaptures)
		var kept = [String]()
		for line in GeneratedCodeText.lines(of: statements) {
			// A statement opens at the body's indentation; a deeper line or a closing bracket continues the one before it.
			let body = line.dropFirst(indent.count)
			let opensStatement = line.hasPrefix(indent) && body.utf8.first.map { ![UInt8(ascii: " "), UInt8(ascii: "}"), UInt8(ascii: ")")].contains($0) } == true
			if opensStatement {
				guard !promoted.isEmpty else { break }
				guard let label = boundLabel(of: body), promoted.remove(label) != nil else { return nil }
			}
			kept.append(line)
		}
		guard promoted.isEmpty else { return nil }
		kept.append(ownHomeCall(of: oneCall, fields: fields, indent: indent))
		return kept.joined(separator: "\n")
	}

	/// The name `statement` binds with `let`, or `nil` where it binds none.
	private static func boundLabel(of statement: Substring) -> String? {
		guard statement.hasPrefix("let ") else { return nil }
		let name = statement.dropFirst("let ".count)
		guard let end = name.utf8.firstIndex(where: { $0 == UInt8(ascii: " ") || $0 == UInt8(ascii: ":") }) else { return nil }
		return String(name[..<end])
	}

	/// Whether code whose `mock()` or home spells `callerAttributes` may call `home`: the two spell the same attributes,
	/// compared as written, none and none alike. A home that spells none takes its type's isolation, which need not be its
	/// caller's: in a module whose declarations default to the main actor, a home of a type that spells no attributes is
	/// isolated as its type is, while a caller spelling `@MainActor` reads its configuration's fields there, so a caller
	/// of other attributes builds the row in a local function of its own `mock()`, which takes the `mock()`'s isolation.
	/// A `Sendable` home is `nonisolated`, so any caller may call it.
	static func may(callFromAttributes callerAttributes: String, _ home: Home) -> Bool {
		home.isSendable || may(callFromAttributes: callerAttributes, homeAttributes: home.mockAttributes)
	}

	/// The same, for a home that spells `homeAttributes`.
	static func may(callFromAttributes callerAttributes: String, homeAttributes: String) -> Bool {
		homeAttributes == callerAttributes
	}

	/// The call of `home` that replaces a call of the function named `name`: `name(` becomes this text, which hands the
	/// home each label it captures under the label, before the function's own arguments.
	static func callOpening(of home: Home) -> String {
		var opening = "\(home.type.asSource).\(home.functionName)("
		for label in home.capturedLabels {
			opening += "\(label): \(label), "
		}
		return opening
	}

	/// The declaration of `home`, spelled from the pass's text of its row and of each row it calls that is no home it may
	/// call, which it declares as its local functions, or `nil` where the pass holds no text one of them is spelled from.
	private static func declaration(of home: Home, among homes: [Int32: Home], prelaid: PrelaidRows) -> Declaration? {
		guard let skeleton = prelaid.skeletons[home.row] else { return nil }
		let classes = prelaid.classes
		let captured = Set(home.capturedLabels)
		// A row is called through its home where its function would not be `@Sendable`, the home may call it, and the home
		// takes every label it captures: a `@Sendable` caller makes its callees `@Sendable`, so which rows are local and
		// which are `@Sendable` settle together, each pass only adding to the `@Sendable` set.
		// A class's members build one text, so the class is called through the home of whichever member has one, never
		// only its representative's, which is the first member in the module's row order.
		func calledHome(ofClass passClass: Int, isSendable: Bool) -> Home? {
			let homed = classes[passClass].rows.compactMap { homes[$0] }
			guard homed.count == 1, let callee = homed.first, callee.isSendable == isSendable, callee.row != home.row, may(callFromAttributes: home.mockAttributes, callee), Set(callee.capturedLabels).isSubset(of: captured) else { return nil }
			return callee
		}
		// A `Sendable` home's own function is `@Sendable`, so what it declares is too.
		var sendableClasses: Set<Int> = home.isSendable ? [skeleton.passClass] : []
		var localClasses = [Int]()
		while true {
			localClasses = []
			var reached: Set<Int> = [skeleton.passClass]
			var pending = [skeleton.passClass]
			var addsSendable = false
			while let passClass = pending.popLast() {
				let isSendable = sendableClasses.contains(passClass)
				for callee in classes[passClass].calleeClasses.reversed() {
					guard let callee else { continue }
					let calleeIsSendable = isSendable || classes[callee].isSendableOfItself
					// A callee called through a home keeps its family too, which names the home it is called through.
					if calleeIsSendable, sendableClasses.insert(callee).inserted {
						addsSendable = true
					}
					guard calledHome(ofClass: callee, isSendable: calleeIsSendable) == nil else { continue }
					if reached.insert(callee).inserted {
						pending.append(callee)
					}
				}
				if passClass != skeleton.passClass {
					localClasses.append(passClass)
				}
			}
			guard addsSendable else { break }
		}
		// The functions are declared in the order a walk from the row first reaches them, each named apart from the
		// home's parameters and from each other.
		var allocator = GeneratedNameAllocator(reserving: captured)
		allocator.reserve(classes[skeleton.passClass].reservedParameterNames)
		for passClass in localClasses {
			allocator.reserve(classes[passClass].reservedParameterNames)
		}
		var functionNames = [Int: String]()
		var homeCallOpenings = [String: String]()
		var calledRows = [Int32]()
		for passClass in [skeleton.passClass] + localClasses {
			for callee in classes[passClass].calleeClasses {
				guard let callee, functionNames[callee] == nil else { continue }
				functionNames[callee] = allocator.claim(classes[callee].functionBaseName)
				if let calledHome = calledHome(ofClass: callee, isSendable: sendableClasses.contains(callee)), let name = functionNames[callee] {
					homeCallOpenings[name] = callOpening(of: calledHome)
					calledRows.append(calledHome.row)
				}
			}
		}
		functionNames[skeleton.passClass] = allocator.claim(classes[skeleton.passClass].functionBaseName)
		func reference(ofClass passClass: Int) -> RowReference? {
			guard let row = classes[passClass].row else { return nil }
			return RowReference(
				key: passClass == skeleton.passClass ? home.key : RowTextKey(row: row, isSendable: sendableClasses.contains(passClass), parameters: classes[passClass].parameters),
				ownName: functionNames[passClass],
				calleeNames: classes[passClass].calleeClasses.map { $0.flatMap { functionNames[$0] } },
			)
		}
		let indentation = TypeKeyBody.rootStatementIndentation
		var references = [RowReference]()
		var markedLines = [String]()
		var heldRows = [home.row]
		for passClass in localClasses {
			guard let reference = reference(ofClass: passClass) else { return nil }
			markedLines.append(indentation + NameSlots.rowReference(references.count))
			references.append(reference)
			heldRows.append(reference.key.row)
		}
		guard let ownReference = reference(ofClass: skeleton.passClass),
		      let ownFunction = NameSlots.replacingRowReferences(in: indentation + NameSlots.rowReference(0), references: [ownReference], texts: prelaid.texts),
		      let localFunctions = NameSlots.replacingRowReferences(in: markedLines.joined(separator: "\n"), references: references, texts: prelaid.texts),
		      let ownName = functionNames[skeleton.passClass],
		      let (parameters, _, body) = splitFunction(ownFunction, named: ownName, attributes: home.isSendable ? sendableFunctionAttributes : "", indentation: indentation)
		else { return nil }
		var homeParameters = zip(home.capturedLabels, home.capturedTypes).map { "\($0): \($1.asSource)" }
		if !parameters.isEmpty {
			homeParameters.append(parameters)
		}
		let attributesPrefix = home.isSendable ? "nonisolated " : home.mockAttributes.isEmpty ? "" : "\(home.mockAttributes) "
		// The home returns the type whose extension declares it, whichever place the pass laid its row out for first: a
		// row built for an erased instantiator returns the existential, which the type's own `mock()`, calling the home,
		// does not, and each erased place converts the value where it hands it on. The row's body builds the type itself.
		let homeType = home.type.asSource
		var text = "    \(attributesPrefix)static func \(home.functionName)(\(homeParameters.joined(separator: ", "))) -> \(homeType) {\n"
		if !localFunctions.isEmpty {
			text += localFunctions + "\n"
		}
		// The row's body is written inside a local function at the root's indentation; the home is one level further out.
		text += Self.outdentingByOneLevel(body) + "\n    }"
		guard let called = replacingCalls(in: text, openings: homeCallOpenings) else { return nil }
		var functionNamesByKey = [RowTextKey: String]()
		for (passClass, name) in functionNames {
			guard let row = classes[passClass].row else { continue }
			let key = passClass == skeleton.passClass ? home.key : RowTextKey(row: row, isSendable: sendableClasses.contains(passClass), parameters: classes[passClass].parameters)
			functionNamesByKey[key] = name
		}
		return Declaration(text: called.text, calledRows: calledRows, callNames: called.names, functionNames: functionNamesByKey, heldRows: heldRows)
	}

	/// `code` with one level of indentation, four spaces, removed from each line that starts with it. Run once per home.
	private static func outdentingByOneLevel(_ code: String) -> String {
		let level = Array("    ".utf8)
		return GeneratedCodeText.lines(of: code).map { line in
			line.utf8.starts(with: level) ? String(decoding: line.utf8.dropFirst(level.count), as: UTF8.self) : line
		}.joined(separator: "\n")
	}

	/// How the pass spells a `@Sendable` row's function before `func` (`ScopeGenerator.localFunctionPrefix(isSendable:)`
	/// in a mock).
	private static let sendableFunctionAttributes = "@Sendable nonisolated "

	/// `function`, a function's text whose first line declares `name` after `attributes` at `indentation` and whose last
	/// line closes it there: its parameters' text, its return type and the lines between; `nil` for any other text.
	private static func splitFunction(_ function: String, named name: String, attributes: String, indentation: String) -> (parameters: String, returnType: String, body: String)? {
		let bytes = Array(function.utf8)
		guard let firstLineEnd = bytes.firstIndex(of: UInt8(ascii: "\n")), let lastLineStart = bytes.lastIndex(of: UInt8(ascii: "\n")) else { return nil }
		let header = Array(bytes[..<firstLineEnd])
		let opening = Array("\(indentation)\(attributes)func \(name)(".utf8)
		let returnArrow = Array(") -> ".utf8)
		let closing = Array(" {".utf8)
		guard header.starts(with: opening), header.reversed().starts(with: closing.reversed()), String(decoding: bytes[(lastLineStart + 1)...], as: UTF8.self) == "\(indentation)}" else { return nil }
		var arrow: Int?
		var index = header.count - closing.count - returnArrow.count
		while index >= opening.count {
			if Array(header[index..<(index + returnArrow.count)]) == returnArrow {
				arrow = index
				break
			}
			index -= 1
		}
		guard let arrow else { return nil }
		return (
			String(decoding: header[opening.count..<arrow], as: UTF8.self),
			String(decoding: header[(arrow + returnArrow.count)..<(header.count - closing.count)], as: UTF8.self),
			String(decoding: bytes[(firstLineEnd + 1)..<lastLineStart], as: UTF8.self),
		)
	}

	/// `text` with each call of a function `openings` names, its name directly followed by `(`, opened as `openings` says,
	/// and the names it replaced, in text order; `nil` where such a name is read otherwise than as a call, which the home
	/// cannot replace.
	static func replacingCalls(in text: String, openings: [String: String]) -> (text: String, names: [String])? {
		guard !openings.isEmpty else { return (text, []) }
		var names = [String]()
		func isIdentifierByte(_ byte: UInt8) -> Bool {
			byte == UInt8(ascii: "_") || (byte >= UInt8(ascii: "a") && byte <= UInt8(ascii: "z")) || (byte >= UInt8(ascii: "A") && byte <= UInt8(ascii: "Z")) || (byte >= UInt8(ascii: "0") && byte <= UInt8(ascii: "9"))
		}
		let bytes = Array(text.utf8)
		var output = [UInt8]()
		output.reserveCapacity(bytes.count)
		var position = 0
		while position < bytes.count {
			let precededByName = position > 0 && (isIdentifierByte(bytes[position - 1]) || bytes[position - 1] == UInt8(ascii: "."))
			guard isIdentifierByte(bytes[position]), !precededByName else {
				output.append(bytes[position])
				position += 1
				continue
			}
			var end = position
			while end < bytes.count, isIdentifierByte(bytes[end]) {
				end += 1
			}
			let identifier = String(decoding: bytes[position..<end], as: UTF8.self)
			if let opening = openings[identifier] {
				guard end < bytes.count, bytes[end] == UInt8(ascii: "(") else { return nil }
				names.append(identifier)
				output.append(contentsOf: opening.utf8)
				position = end + 1
			} else {
				output.append(contentsOf: bytes[position..<end])
				position = end
			}
		}
		return (String(decoding: output, as: UTF8.self), names)
	}

	/// A world's text, `laidText` with its `references` (`TypeKeyBody.laidWorldReadingPrelaidRows`), spelled with each
	/// row its `mock()`, which spells `mockAttributes`, may call through a home called there, and every row only such
	/// rows call left out; with the rows of the homes it calls, in the order it first calls them. `nil` where it calls
	/// no home, or a home's call cannot replace the function's, where the world keeps its rows' functions.
	func world(laidText: String, references: [RowReference], mockAttributes: String, texts: [RowTextKey: PrelaidFunctionText]) -> (text: String, calledRows: [Int32], claims: MockHomeClaims?)? {
		var referenceByName = [String: Int]()
		for (index, reference) in references.enumerated() {
			if let name = reference.ownName {
				referenceByName[name] = index
			}
		}
		// The world's own statements call the rows it reads as leaves; only the rows' functions call those beneath them.
		var isKept = [Bool](repeating: false, count: references.count)
		var openings = [String: String]()
		var calledRows = [Int32]()
		var pending = references.indices.filter { !references[$0].isLeafDescendant }.reversed().map(\.self)
		while let index = pending.popLast() {
			let reference = references[index]
			if let home = homeByRow[reference.key.row], home.key == reference.key, Self.may(callFromAttributes: mockAttributes, home), let name = reference.ownName {
				if openings[name] == nil {
					openings[name] = Self.callOpening(of: home)
					calledRows.append(home.row)
				}
				continue
			}
			guard !isKept[index] else { continue }
			isKept[index] = true
			pending += reference.calleeNames.compactMap { $0.flatMap { referenceByName[$0] } }.reversed()
		}
		guard !calledRows.isEmpty else { return nil }
		// A row the world no longer declares leaves no line behind: its marker stands alone on its line.
		var leftOut = Set<String>()
		for index in references.indices where !isKept[index] {
			leftOut.insert(NameSlots.rowReference(index))
		}
		GenerationWork.record(leftOut.count, by: .claimingNamesBeneathHomes)
		var lines = [String]()
		var lineStart = laidText.utf8.startIndex
		let utf8 = laidText.utf8
		var keptText = ""
		func appendLine(_ line: Substring.UTF8View) {
			let content = line.drop { $0 == UInt8(ascii: " ") }
			guard !leftOut.contains(String(decoding: content, as: UTF8.self)) else { return }
			lines.append(String(decoding: line, as: UTF8.self))
		}
		var index = utf8.startIndex
		while index < utf8.endIndex {
			if utf8[index] == UInt8(ascii: "\n") {
				appendLine(Substring(laidText[lineStart..<index]).utf8)
				lineStart = utf8.index(after: index)
			}
			index = utf8.index(after: index)
		}
		appendLine(Substring(laidText[lineStart...]).utf8)
		keptText = lines.joined(separator: "\n")
		guard let spelled = NameSlots.replacingRowReferences(in: keptText, references: references, texts: texts), let called = Self.replacingCalls(in: spelled, openings: openings) else { return nil }
		let recordedClaims = MockHomeClaimsObservation.recorded { claims(laidText: laidText, references: references, isKept: isKept, calledRows: calledRows, callNames: called.names) }
		return (called.text, calledRows, recordedClaims)
	}

	/// What a test records of a world that calls homes, so that a review can put each home back as the world's local
	/// function (`MockHomeClaims`), from the world's `laidText` and `references` without homes, which `isKept` says it
	/// keeps, the rows of the homes it calls and the names of the functions each call replaced; `nil` where a row it leaves
	/// out is no function of the world's own level, which the review cannot put back.
	private func claims(laidText: String, references: [RowReference], isKept: [Bool], calledRows: [Int32], callNames: [String]) -> MockHomeClaims? {
		let level = "        "
		var indexByMarker = [String: Int]()
		for index in references.indices {
			indexByMarker[NameSlots.rowReference(index)] = index
		}
		var order = [[String]]()
		var isInsideFunction = false
		var isInsideStatement = false
		var leftOutIndices = [Int]()
		for line in GeneratedCodeText.lines(of: laidText) {
			let content = String(line.drop { $0 == " " })
			let isAtLevel = line.utf8.starts(with: level.utf8) && !line.utf8.dropFirst(level.utf8.count).starts(with: " ".utf8)
			if let index = indexByMarker[content] {
				// A world declares every row's function at its own level, so a marker anywhere else is no shape the review knows.
				guard isAtLevel, !isInsideFunction, let name = references[index].ownName else { return nil }
				order.append([isKept[index] ? "K" : "R", name])
				if !isKept[index] {
					leftOutIndices.append(index)
				}
				isInsideStatement = false
				continue
			}
			if isInsideFunction {
				isInsideFunction = line != "\(level)}"
				continue
			}
			guard isAtLevel, !(isInsideStatement && content == "}") else { continue }
			let header = content.utf8.starts(with: "@Sendable nonisolated ".utf8) ? String(content.dropFirst("@Sendable nonisolated ".count)) : content
			if header.utf8.starts(with: "func ".utf8) {
				order.append(["K", String(header.dropFirst("func ".count).prefix { $0 != "(" })])
				isInsideFunction = true
				isInsideStatement = false
			} else {
				order.append(["S"])
				isInsideStatement = true
			}
		}
		let keptNames = Set(order.compactMap { $0.first == "K" ? $0.last : nil })
		var worldNameByKey = [RowTextKey: String]()
		for reference in references {
			guard let name = reference.ownName else { continue }
			guard worldNameByKey.updateValue(name, forKey: reference.key) == nil else { return nil }
		}
		var homeRows = Set<Int32>()
		var pending = calledRows
		while let row = pending.popLast() {
			guard homeRows.insert(row).inserted, let declaration = declarationByRow[row] else { continue }
			pending += declaration.calledRows
		}
		var homes = [String: MockHomeClaims.Home]()
		for index in leftOutIndices {
			let reference = references[index]
			guard homeRows.contains(reference.key.row), let home = homeByRow[reference.key.row], home.key == reference.key, let declaration = declarationByRow[home.row], let name = reference.ownName else { continue }
			// A callee the world declares itself, at its own level, is no reference of the world's: the review keeps the name
			// the home gives it where the world keeps a function of that name, and its comparison of the restored text with the
			// tree's judges the guess.
			var renamed = [String: String]()
			for (key, homeName) in declaration.functionNames {
				guard let worldName = worldNameByKey[key] ?? (keptNames.contains(homeName) ? homeName : nil) else { return nil }
				renamed[homeName] = worldName
			}
			homes[name] = MockHomeClaims.Home(type: home.type.asSource, home: home.functionName, declaration: declaration.text, captures: home.capturedLabels, calls: declaration.callNames, renamed: renamed)
		}
		return MockHomeClaims(order: order, calls: callNames, homes: homes)
	}

	/// The declarations of the homes this module writes, grouped by the mocked type whose extension, in that type's own
	/// file, declares them (its host), each host's by homed type in type order. The homes written are those `callers`
	/// reach through home calls, and no other: a home nothing calls can take a configuration of its type that no mock of
	/// the module reads, which is then never generated (a mocked type whose own `mock()` takes its default-valued
	/// argument, built in the module only inside fills). Each home of a type in `selfHostedTypes`, which this run mocks,
	/// sits in its type's own extension, whichever caller reaches it, so a caller that stops calling a home another
	/// caller still reaches moves it to no other file. `callers` are the mocked types
	/// whose `mock()`s call homes, each with the rows of the homes it calls, in source order (file path, then position),
	/// so renaming a type moves no home.
	///
	/// A home of a type this run does not mock sits in the extension of its parent's host, the host of the first home in
	/// that order that calls it, so it changes with the file that declares what calls it; one no written home calls sits
	/// with the first caller in source order whose `mock()` calls it. Linear in the homes and their calls: each row is
	/// hosted once, and each home's calls are read once per pass, of which there are two. Each declaration comes with the
	/// rows its text spells (`Declaration.heldRows`), whose own imports its host's file takes.
	func declarationsByHost(callers: [(host: TypeDescription, calledRows: [Int32])], selfHostedTypes: [TypeDescription]) -> [TypeDescription: [(type: TypeDescription, text: String, rows: [Int32])]] {
		let selfHosted = Set(selfHostedTypes)
		var hostByRow = [Int32: TypeDescription]()
		var queue = [Int32]()
		var next = 0
		func host(_ row: Int32, by candidate: TypeDescription) {
			guard hostByRow[row] == nil, let home = homeByRow[row], declarationByRow[row] != nil else { return }
			hostByRow[row] = selfHosted.contains(home.type) ? home.type : candidate
			queue.append(row)
		}
		func hostingCalls() {
			while next < queue.count {
				let row = queue[next]
				next += 1
				guard let parentHost = hostByRow[row], let declaration = declarationByRow[row] else { continue }
				for called in declaration.calledRows {
					host(called, by: parentHost)
				}
			}
		}
		var reached = Set<Int32>()
		var pendingReached = callers.flatMap(\.calledRows)
		while let row = pendingReached.popLast() {
			guard reached.insert(row).inserted else { continue }
			pendingReached += declarationByRow[row]?.calledRows ?? []
		}
		for type in selfHostedTypes {
			guard let home = homeByType[type], reached.contains(home.row) else { continue }
			host(home.row, by: type)
		}
		hostingCalls()
		var calledByHome = Set<Int32>()
		for row in queue {
			calledByHome.formUnion(declarationByRow[row]?.calledRows ?? [])
		}
		for caller in callers {
			for row in caller.calledRows where !calledByHome.contains(row) {
				host(row, by: caller.host)
			}
		}
		hostingCalls()
		for caller in callers {
			for row in caller.calledRows {
				host(row, by: caller.host)
			}
		}
		hostingCalls()
		var textsByHost = [TypeDescription: [(type: TypeDescription, isSendable: Bool, text: String, rows: [Int32])]]()
		for row in queue {
			guard let home = homeByRow[row], let declaration = declarationByRow[row], let host = hostByRow[row] else { continue }
			textsByHost[host, default: []].append((type: home.type, isSendable: home.isSendable, text: declaration.text, rows: declaration.heldRows))
		}
		// A type's plain home comes before its `Sendable` one.
		return textsByHost.mapValues { texts in
			texts.sorted { ($0.type, $0.isSendable ? 1 : 0) < ($1.type, $1.isSendable ? 1 : 0) }.map { (type: $0.type, text: $0.text, rows: $0.rows) }
		}
	}
}

extension TypeKeyBody {
	/// The text `spelledWorldReadingPrelaidRows(ofRootBody:leadingStatements:outerDeclarations:prelaid:)` spells for the
	/// `mock()` of a type whose `mockAttributes` are `mockAttributes`, calling the homes `prelaid` holds where a world that reads its rows
	/// as leaves may (`MockHomes.world(laidText:references:mockAttributes:texts:)`), with the rows of the homes it calls.
	static func spelledStatementsReadingPrelaidRows(ofRootBody rootBody: [GeneratedCode], leadingStatements: [GeneratedCode], outerDeclarations: [Property], prelaid: PrelaidRows, mockAttributes: String) -> (text: String, calledHomeRows: [Int32], homeClaims: MockHomeClaims?)? {
		// A world reads each row it may call the home of as that call, never walking it or naming what is beneath it,
		// unless one such row is laid out under another key than its home's, where the world keeps every row's function.
		let readsRowAsCall: (@Sendable (Int32) -> Bool)? = if let homes = prelaid.homes {
			{ @Sendable row in homes.homeByRow[row].map { MockHomes.may(callFromAttributes: mockAttributes, $0) } == true }
		} else {
			nil
		}
		let laidCallingHomes = readsRowAsCall.flatMap { readsRowAsCall in
			laidWorldReadingPrelaidRows(ofRootBody: rootBody, leadingStatements: leadingStatements, outerDeclarations: outerDeclarations, prelaid: prelaid, readsRowAsCall: readsRowAsCall)
		}
		let callsEveryHomeItReads = laidCallingHomes.map { laid in
			laid.references.allSatisfy { reference in prelaid.homes?.homeByRow[reference.key.row].map { !MockHomes.may(callFromAttributes: mockAttributes, $0) || $0.key == reference.key } ?? true }
		} == true
		if callsEveryHomeItReads, let laid = laidCallingHomes, laid.readsRowsAsLeaves, let homes = prelaid.homes, let world = homes.world(laidText: laid.text, references: laid.references, mockAttributes: mockAttributes, texts: prelaid.texts) {
			// The claims a review restores the world's local functions from name every row beneath its homes, which a world
			// that calls them reads none of: a test that observes them has them of the world read with its rows. Where that world
			// walks the homed row itself, so it calls no home (base corpus seed 556), the claims are the calling world's own:
			// a world that calls a home always records claims.
			let claims = MockHomeClaimsObservation.recorded {
				laidWorldReadingPrelaidRows(ofRootBody: rootBody, leadingStatements: leadingStatements, outerDeclarations: outerDeclarations, prelaid: prelaid)
					.flatMap { laid in homes.world(laidText: laid.text, references: laid.references, mockAttributes: mockAttributes, texts: prelaid.texts)?.claims } ?? world.claims
			}
			return (world.text, world.calledRows, claims)
		}
		// A world that cannot read its rows as calls of their homes keeps every row's function, as a world without homes does.
		guard let laid = laidWorldReadingPrelaidRows(ofRootBody: rootBody, leadingStatements: leadingStatements, outerDeclarations: outerDeclarations, prelaid: prelaid) else { return nil }
		return NameSlots.replacingRowReferences(in: laid.text, references: laid.references, texts: prelaid.texts).map { ($0, [], nil) }
	}
}

/// What a test records of a `mock()` that calls homes, from which a review of changed expectations puts each home back as
/// the local function the `mock()` declared without homes (`restoreHomes` in the `review-expectation-diffs` skill): the
/// items of its body in order, `["S"]` for a statement, `["K", name]` for a function it keeps and `["R", name]` for one a
/// home stands for; the name of the function each home call in its text replaced, in text order; and, by name, each home
/// it reaches.
public struct MockHomeClaims: Codable, Equatable, Sendable {
	/// A home a `mock()` reaches, as the review puts it back.
	public struct Home: Codable, Equatable, Sendable {
		public init(type: String, home: String, declaration: String, captures: [String], calls: [String], renamed: [String: String]) {
			self.type = type
			self.home = home
			self.declaration = declaration
			self.captures = captures
			self.calls = calls
			self.renamed = renamed
		}

		/// The homed type, as its extension spells it.
		public let type: String
		/// The home's name.
		public let home: String
		/// The home's declaration, which another output may hold.
		public let declaration: String
		/// The labels the home takes before the function's own parameters.
		public let captures: [String]
		/// The name, in the home's text, of the function each home call in that text replaced, in text order.
		public let calls: [String]
		/// The name the `mock()` gives each name the home's text declares.
		public let renamed: [String: String]
	}

	public let order: [[String]]
	public let calls: [String]
	public let homes: [String: Home]
	/// How many items of the `mock()`'s body come before those `order` lists; every item after them is a statement.
	public var prefix: Int?
	/// Whether the `mock()` is one call of its own type's home (`MockHomes.ownHomeCall(of:fields:indent:)`), whose body the
	/// review writes out as the `mock()`'s, with each home that body calls put back as a local function.
	public var callsOwnHome: Bool?

	/// How many items of a `mock()`'s body `lines` hold: each line at the body's level that does not close an item.
	static func itemCount(of lines: [String]) -> Int {
		let level = "        "
		var count = 0
		for line in GeneratedCodeText.lines(of: lines.joined(separator: "\n")) where line.utf8.starts(with: level.utf8) && !line.utf8.dropFirst(level.utf8.count).starts(with: " ".utf8) && line != "\(level)}" {
			count += 1
		}
		return count
	}
}

/// What a test observes of the homes each `mock()` calls.
public enum MockHomeClaimsObservation {
	/// Handed, by mocked type, the claims of each `mock()` that calls homes, where set. Only a test sets it.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable ([TypeDescription: MockHomeClaims]) -> Void>?

	/// Whether each `mock()` that calls homes records its claims: where a test observes them, or where it observes node
	/// records, whose comparison of a root's text with its walk's puts the root's homes back from them first.
	static var recordsClaims: Bool {
		observer != nil || NodeRecordsObservation.observer != nil
	}

	/// `claims()` where each `mock()` that calls homes records its claims (`recordsClaims`), else `nil`. A run's work
	/// (`GenerationWork`) counts them only where a test observes them: node records' comparison is no run's work.
	static func recorded(_ claims: () -> MockHomeClaims?) -> MockHomeClaims? {
		guard recordsClaims else { return nil }
		guard observer == nil else { return claims() }
		return GenerationWork.$observer.withValueInItsOwnFrame(nil) { claims() }
	}
}

extension MockHomes {
	/// Which of the module's rows may have a home, from what is known before the module's pass of rows lays any out: a
	/// row has one where its decision homes it (`MockWorldsSharing.homes(isDeclaredInModule:)`), no other row of its
	/// type has such a decision, it is an input of the pass, whose function exists, and each label it captures is
	/// captured under one type by every input that captures it (`TypeKeyBody.modulePassOfRows(_:)`). Rows are added in
	/// rounds (`adding(decisions:inputs:)`), each costing what it adds: a later row only takes homes away, where it gives
	/// a type a second homed row or a label a second type, and each type and label does so once.
	struct Table: Sendable {
		/// `calleesByRow` is each row's callees (`MockWorldsRows.Row.callees`): an input's record places the rows it calls, so
		/// each of them is laid out wherever the input is.
		init(decisions: [MockBuilderHome.Decision], inputs: [RowPrelayInput], calleesByRow: [[Int32]]) {
			self.calleesByRow = calleesByRow
			adding(decisions: decisions.enumerated().map { (Int32($0.offset), $0.element) }, inputs: inputs)
		}

		/// The home each row that may have one would be.
		private(set) var homeByRow = [Int32: MockBuilderHome]()

		/// Adds `decisions`, each row's, and `inputs`, the rows of them the pass takes.
		mutating func adding(decisions: [(row: Int32, decision: MockBuilderHome.Decision)], inputs: [RowPrelayInput]) {
			var touched = [Int32]()
			for (row, decision) in decisions {
				guard case let .home(home) = decision else { continue }
				homingDecisionByRow[row] = home
				let family = HomeFamily(type: home.type, isSendable: home.isSendable)
				homedRowsByType[family, default: []].append(row)
				// A type's second homed row of a family takes the first's home away; any later one has none to take.
				if let rows = homedRowsByType[family], rows.count <= 2 {
					touched += rows
				}
			}
			for input in inputs where input.record.hasFunction {
				let capturedReads = input.reads.filter { !$0.isPassed }
				capturedLabelsByRow[input.row] = capturedReads.map(\.label)
				for read in capturedReads {
					rowsByCapturedLabel[read.label, default: []].append(input.row)
					let typeSource = read.type?.asSource ?? ""
					// A label's second type takes the home of every row that captures it; a later type has none to take.
					if typeSourcesByLabel[read.label, default: []].insert(typeSource).inserted, typeSourcesByLabel[read.label]?.count == 2 {
						for capturingRow in rowsByCapturedLabel[read.label] ?? [] {
							touched.append(capturingRow)
							touched += placedRowsByInput[capturingRow] ?? []
						}
					}
				}
				touched.append(input.row)
				// The rows the input's record places, each laid out where the input is.
				var stack = calleesByRow[Int(input.row)]
				var placed = Set<Int32>()
				while let callee = stack.popLast() {
					guard placed.insert(callee).inserted else { continue }
					reachingInputsByRow[callee, default: []].append(input.row)
					stack += calleesByRow[Int(callee)]
				}
				placedRowsByInput[input.row] = placed.sorted()
				touched += placedRowsByInput[input.row] ?? []
			}
			for row in touched {
				homeByRow[row] = mayHaveHome(row) ? homingDecisionByRow[row] : nil
			}
		}

		/// Whether a mock root whose `mock()` spells `mockAttributes` and whose own row is `row` is one call of its home, from
		/// this table alone: the row may have a home, the root may call it, and the home captures nothing. A home that
		/// captures a value is one call only where `mock()` binds each from its signature
		/// (`MockHomes.oneCall(of:signature:overridesBoundBeforeNodes:rootNodeProperties:)`), which these facts do not class yet, so a caller
		/// deciding before the signature counts it laid out (`OneCallRefusal.captureBoundByNode`).
		func oneCallRowFacts(ofRow row: Int32, mockAttributes: String) -> OneCallDecision {
			// A `mock()` is no `@Sendable` function, so only a home of the plain family can be all of one.
			guard let home = homeByRow[row], !home.isSendable else { return .laidOut(.noHome) }
			guard MockHomes.may(callFromAttributes: mockAttributes, homeAttributes: home.mockAttributes) else { return .laidOut(.mockAttributesDiffer) }
			guard home.capturedParameters.isEmpty else { return .laidOut(.captureBoundByNode) }
			return .oneCall
		}

		private let calleesByRow: [[Int32]]
		private var reachingInputsByRow = [Int32: [Int32]]()
		private var placedRowsByInput = [Int32: [Int32]]()
		private var homingDecisionByRow = [Int32: MockBuilderHome]()
		private var homedRowsByType = [HomeFamily: [Int32]]()
		private var capturedLabelsByRow = [Int32: [String]]()
		private var rowsByCapturedLabel = [String: [Int32]]()
		private var typeSourcesByLabel = [String: Set<String>]()

		/// A type and a family of its rows, `@Sendable` or not: each may have one home.
		private struct HomeFamily: Hashable, Sendable {
			let type: TypeDescription
			let isSendable: Bool
		}

		/// Whether `row` may have a home: its decision homes it, no other row of its type has such a decision, and it is an
		/// input the pass takes or a row placed by one.
		private func mayHaveHome(_ row: Int32) -> Bool {
			guard let home = homingDecisionByRow[row], homedRowsByType[HomeFamily(type: home.type, isSendable: home.isSendable)]?.count == 1 else { return false }
			return isTakenInput(row) || (reachingInputsByRow[row] ?? []).contains(where: isTakenInput)
		}

		/// Whether `row` is an input the pass takes: its function exists, and each label it captures is captured under one type.
		private func isTakenInput(_ row: Int32) -> Bool {
			guard let capturedLabels = capturedLabelsByRow[row] else { return false }
			return capturedLabels.allSatisfy { typeSourcesByLabel[$0]?.count == 1 }
		}
	}
}

/// What a test observes of whether each mock root of a clean world whose type has a home it may call is one call of that
/// home (`MockHomes.oneCall(of:signature:overridesBoundBeforeNodes:rootNodeProperties:)`).
public enum MockOneCallObservation {
	/// Handed each such root and, where it is no call of its home, why (`MockHomes.OneCallRefusal`), where set. Only a test
	/// sets it.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (_ root: String, _ refusal: String?) -> Void>?

	/// The call `outcome` holds, if any, which `observer` is handed for `root` with the refusal otherwise.
	static func observed(_ outcome: Result<MockHomes.OneCall, MockHomes.OneCallRefusal>, root: TypeDescription) -> MockHomes.OneCall? {
		switch outcome {
		case let .success(oneCall):
			// A call handed values the root binds as nodes is reported once its body shows they come first
			// (`observed(callsOwnHome:root:)`).
			if oneCall.promotedCaptures.isEmpty {
				observer?(root.asSource, nil)
			}
			return oneCall
		case let .failure(refusal):
			observer?(root.asSource, refusal.rawValue)
			return nil
		}
	}

	/// Hands `observer` whether the root, whose own home captures values it binds as nodes, is one call of that home.
	static func observed(callsOwnHome: Bool, root: TypeDescription) {
		observer?(root.asSource, callsOwnHome ? nil : MockHomes.OneCallRefusal.captureBoundByNode.rawValue)
	}
}
