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

// MARK: - Sample values

/// The sample values the base corpus's value oracle hands generated code where a value is forwarded: to an
/// instantiator with forwarded properties the describer calls (`DifferentialValueSample`), and to a mock whose
/// required parameters are forwarded values, beside the mirror that forwards the same values
/// (`GraphFuzzerMockMirror`). Each is a Swift expression the probe executable evaluates, a fresh value each time.
///
/// A sample is built by hand from what the fixture declares: `nil` for an optional, a fixed value of a standard type,
/// an empty collection, a closure that does nothing, a plain type's `init()`, an erasing type around a sample of what
/// it erases, a SafeDI wrapper, and a graph's type through its initializer (or its extension's `instantiate(…)`) with
/// a sample of each property – the type that fulfills a protocol standing in for the protocol. The describer shows a
/// sample, every class instance the expression marks with `differentialValueSample(_:)`, without what it holds, so
/// what a sample's own properties hold never matters: a builder a sample holds is one the describer never calls and
/// generated code never reaches (`differentialValueUnreachableSample()`), except a forwarded `LazilyInstantiated`'s,
/// whose instance generated code reads for a receiver of the instance, and which builds a marked sample. A type has no
/// sample when it, or a property its initializer takes by value, is none of these: an existential with no fulfilling
/// type and no plain class that conforms to it, a type of the graph whose initializer another module or package hides and
/// that has no public mock a caller knows of (`publicMockParametersByTypeName`), or one that takes itself by value
/// through its properties. A graph split across modules gets samples only where its caller asks for them
/// (`includesGraphsSplitAcrossModules`): the probe executable is no module of its packages, so a type whose declaration or
/// initializer is `package` has none.
struct GraphFuzzerSampleValues {
	/// - Parameters:
	///   - includesGraphsSplitAcrossModules: Whether a graph split across modules gets samples.
	///   - publicMockParametersByTypeName: The parameters without a default of each public `mock()` generated for the graph,
	///     by the mocked type: what builds a type whose initializer the probes cannot call.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	init(fixture: GraphFuzzerFixture, model: GraphFuzzerMockMirrorModel, includesGraphsSplitAcrossModules: Bool = false, publicMockParametersByTypeName: [String: [GraphFuzzerMirrorProperty]] = [:]) {
		self.model = model
		isAvailable = includesGraphsSplitAcrossModules || fixture.modules == nil
		var constructibleTypeNames = Set<String>()
		var plainTypeNames = Set<String>()
		var classTypeNames = Set<String>()
		var erasedTypeByErasingTypeName = [String: String]()
		var qualifiedNameByNestedTypeName = [String: String]()
		var instantiateMethodCountByTypeName = [String: Int]()
		var aliasedTypeByName = [String: String]()
		var plainClassNameByProtocolName = [String: String]()
		var namesOfProtocolsWithoutRequirements = Set<String>()
		var argumentLabelsByTypeName = [String: [String]]()
		for content in fixture.swiftFileContent {
			let lines = content.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
			for (index, line) in lines.enumerated() {
				let indentation = line.prefix { $0 == "\t" }.count
				let trimmed = line.trimmingCharacters(in: .whitespaces)
				let (modifier, declaration) = Self.splittingAccessModifier(of: trimmed)
				if declaration.hasPrefix("final class ") || declaration.hasPrefix("struct ") {
					let keyword = declaration.hasPrefix("struct ") ? "struct " : "final class "
					let name = String(declaration.dropFirst(keyword.count).prefix { $0.isLetter || $0.isNumber || $0 == "_" })
					let extensionModifier = indentation == 1 ? Self.modifierOfExtension(directlyAround: index, in: lines) : nil
					// A type without a modifier has that of the extension around it.
					guard Self.isVisibleToTheProbes(modifier.isEmpty ? extensionModifier ?? "" : modifier) else { continue }
					if extensionModifier != nil, let extendedType = Self.extendedTypeName(around: index, in: lines) {
						// A type nested through an extension is out of scope by its name alone.
						qualifiedNameByNestedTypeName[name] = "\(extendedType).\(name)"
					}
					if indentation == 0, keyword == "final class ", let conformances = declaration.split(separator: ":", maxSplits: 1).dropFirst().first,
					   // A class of the storing fixture holds the stamp of its creation before its initializer.
					   lines.dropFirst(index + 1).first(where: { !$0.isEmpty && !$0.contains("let \(DifferentialValueCreationStamp.label) = ") })?.contains("init() {") == true
					{
						for conformance in conformances.split(whereSeparator: { ", {}".contains($0) }) where plainClassNameByProtocolName[String(conformance)] == nil {
							plainClassNameByProtocolName[String(conformance)] = name
						}
					}
					if keyword == "final class " {
						classTypeNames.insert(name)
					}
					if declaration.hasSuffix("{}") {
						// No stored property: the implicit `init()`, internal, which the probes reach through `@testable`.
						if indentation == 0 {
							plainTypeNames.insert(name)
						}
						continue
					}
					if indentation == 0, Self.takesNothingWithoutAnInitializer(lines[(index + 1)...]) {
						plainTypeNames.insert(name)
						continue
					}
					guard let initializer = lines[(index + 1)...].lazy.map({ $0.trimmingCharacters(in: .whitespaces) }).first(where: { $0.contains("init(") || $0 == "}" }),
					      case let (initializerModifier, initializerDeclaration) = Self.splittingAccessModifier(of: initializer),
					      initializerDeclaration.hasPrefix("init("),
					      Self.isVisibleToTheProbes(initializerModifier)
					else { continue }
					if initializerDeclaration.hasPrefix("init() {") {
						// A nested helper type is named through the types around it, as the fixture spells it.
						plainTypeNames.insert(name)
					} else if indentation == 0, initializerDeclaration.hasPrefix("init(_ value: "), let end = initializerDeclaration.range(of: ") {") {
						erasedTypeByErasingTypeName[name] = String(initializerDeclaration[initializerDeclaration.index(initializerDeclaration.startIndex, offsetBy: "init(_ value: ".count)..<end.lowerBound])
					} else if indentation == 0 {
						constructibleTypeNames.insert(name)
						argumentLabelsByTypeName[name] = Self.argumentLabels(of: initializerDeclaration)
					}
				} else if indentation == 0, declaration.hasPrefix("protocol "), declaration.hasSuffix(" {}"), Self.isVisibleToTheProbes(modifier) {
					namesOfProtocolsWithoutRequirements.insert(String(declaration.dropFirst("protocol ".count).prefix { $0.isLetter || $0.isNumber || $0 == "_" }))
				} else if declaration.hasPrefix("static func instantiate("), Self.isVisibleToTheProbes(modifier.isEmpty ? Self.modifierOfExtension(directlyAround: index, in: lines) ?? "" : modifier),
				          // An extension's `instantiate(…)`, of the type the closest extension above it extends, when not nested.
				          let extendedType = Self.extendedTypeName(around: index, in: lines)
				{
					if !extendedType.contains(".") {
						constructibleTypeNames.insert(extendedType)
						argumentLabelsByTypeName[extendedType] = Self.argumentLabels(of: declaration)
						instantiateMethodCountByTypeName[extendedType, default: 0] += 1
					}
				} else if indentation == 0, declaration.hasPrefix("typealias "), Self.isVisibleToTheProbes(modifier), let equalSign = declaration.range(of: " = ") {
					aliasedTypeByName[String(declaration[..<equalSign.lowerBound].dropFirst("typealias ".count))] = String(declaration[equalSign.upperBound...])
				}
			}
		}
		self.argumentLabelsByTypeName = argumentLabelsByTypeName
		self.constructibleTypeNames = constructibleTypeNames
		self.plainTypeNames = plainTypeNames
		self.classTypeNames = classTypeNames
		self.erasedTypeByErasingTypeName = erasedTypeByErasingTypeName
		self.qualifiedNameByNestedTypeName = qualifiedNameByNestedTypeName
		typeNamesInstantiatedInSeveralModules = Set(instantiateMethodCountByTypeName.filter { $0.value > 1 }.keys)
		self.aliasedTypeByName = aliasedTypeByName
		self.plainClassNameByProtocolName = plainClassNameByProtocolName
		self.namesOfProtocolsWithoutRequirements = namesOfProtocolsWithoutRequirements
		self.publicMockParametersByTypeName = publicMockParametersByTypeName
	}

	/// Whether the graph gets samples at all.
	let isAvailable: Bool

	/// An expression of a sample value of `type`, each class instance it holds by value marked as a sample, or `nil` when
	/// the type has none.
	/// - Parameter name: The name each marked instance gets, so that two samples of one type which change places differ. With
	///   one, a `String` is the name and an `Int` or a `Double` its length, and an optional holds its value's sample where
	///   the value has one, so that a value which gets lost differs from the one handed in. What a function returns is marked
	///   with it too.
	func expression(ofType type: String, named name: String? = nil) -> String? {
		guard isAvailable else { return nil }
		return expression(ofType: type, isMarked: true, named: name, visiting: [])
	}

	/// The sample of each type of the graph with forwarded properties that has one: its `ForwardedProperties`, the one
	/// forwarded property's value, or a tuple of them in label order, in the model's type order.
	var forwardedPropertiesSamples: [DifferentialValueSample] {
		guard isAvailable else { return [] }
		return model.typeOrder.compactMap { typeName -> DifferentialValueSample? in
			guard let type = model.types[typeName], !type.isExtension else { return nil }
			let forwardedProperties = type.dependencies.filter { $0.source == .forwarded }.map(\.property).sorted()
			guard !forwardedProperties.isEmpty, let value = forwardedPropertiesExpression(of: forwardedProperties, numbersElements: true) else { return nil }
			return DifferentialValueSample(type: "\(typeName).ForwardedProperties", expression: value)
		}
	}

	/// An expression of `properties`' values as an instantiator takes them: the one property's value, or a tuple of
	/// them in label order, or `nil` when one of them has no sample.
	/// - Parameters:
	///   - wrappersBuiltAroundInstances: Lazily instantiated properties whose sample wraps an instance built up front, as a
	///     mock that takes the instance and wraps it builds it before the wrapper reads it.
	///   - numbersElements: Whether each string, number, date and identifier of a tuple is numbered anew at each call,
	///     which only the describer can do. A value that stands alone is numbered there (`registerSample(of:_:)`).
	func forwardedPropertiesExpression(of properties: [GraphFuzzerMirrorProperty], wrappersBuiltAroundInstances: Set<GraphFuzzerMirrorProperty> = [], numbersElements: Bool = false) -> String? {
		guard isAvailable else { return nil }
		let values = properties.sorted().map { property in
			let value: String? = if wrappersBuiltAroundInstances.contains(property), let instance = property.lazilyInstantiatedInstance {
				expression(ofType: instance.type).map { "\(property.type)({ let instance = \($0); return { instance } }())" }
			} else if numbersElements, properties.count > 1, let numberedValue = DifferentialValueSampleWriter.numberedExpression(ofStandardType: property.type) {
				numberedValue
			} else {
				expression(ofType: property.type)
			}
			return value.map { (label: property.label, value: $0) }
		}
		guard values.allSatisfy({ $0 != nil }) else { return nil }
		let labeledValues = values.compactMap(\.self)
		return labeledValues.count == 1
			? labeledValues[0].value
			: "(\(labeledValues.map { "\($0.label): \($0.value)" }.joined(separator: ", ")))"
	}

	// MARK: Private

	private let model: GraphFuzzerMockMirrorModel
	/// The graph's types the probes can build through an initializer or an extension's `instantiate(…)` that takes a
	/// sample of each property.
	private let constructibleTypeNames: Set<String>
	/// What the initializer or `instantiate(…)` of each of these types takes its arguments under.
	private let argumentLabelsByTypeName: [String: [String]]
	/// The fixture's types with an `init()`: a class without stored properties, or a helper type that declares one.
	private let plainTypeNames: Set<String>
	/// The fixture's classes the probes can name, whose instances a sample marks.
	private let classTypeNames: Set<String>
	/// The type each erasing type, `AnyT<n>`, erases, which its unlabeled initializer takes.
	private let erasedTypeByErasingTypeName: [String: String]
	/// The way to each type nested through an extension, such as `Dock.Pin`, by the type's own name.
	private let qualifiedNameByNestedTypeName: [String: String]
	/// The types several extensions give an `instantiate(…)`, each in a module of its own: the probes import them all, so
	/// a call of one is ambiguous.
	private let typeNamesInstantiatedInSeveralModules: Set<String>
	/// What each type alias of the fixture stands for.
	private let aliasedTypeByName: [String: String]
	/// The first class with an `init()` that conforms to each protocol, which stands in for a protocol no type of the
	/// graph fulfills.
	private let plainClassNameByProtocolName: [String: String]
	/// The protocols that ask nothing of a conforming type, which a class of the sample's own stands in for where the
	/// graph has none.
	private let namesOfProtocolsWithoutRequirements: Set<String>
	private let publicMockParametersByTypeName: [String: [GraphFuzzerMirrorProperty]]

	/// - Parameters:
	///   - isMarked: Whether each class instance the value is, or holds as an element, is marked as a sample: true for
	///     what generated code is handed, false for what a sample holds, which the describer never shows.
	///   - name: The name a marked instance gets, if any (`expression(ofType:named:)`).
	///   - visiting: The graph's types being built by value around this one, which a type its properties take by value
	///     again cannot be.
	private func expression(ofType rawType: String, isMarked: Bool, named name: String? = nil, visiting: Set<String>) -> String? {
		let type = rawType.trimmingCharacters(in: .whitespaces)
		if let aliasedType = aliasedTypeByName[type] {
			return expression(ofType: aliasedType, isMarked: isMarked, named: name, visiting: visiting)
		} else if let signature = Self.functionSignature(of: type) {
			let body: String
			if signature.returnType == "Void" || signature.returnType == "()" {
				body = ""
			} else if let returnValue = expression(ofType: signature.returnType, isMarked: isMarked && name != nil, named: name, visiting: visiting) {
				body = " \(returnValue) "
			} else {
				return nil
			}
			return signature.parameterCount == 0
				? "{\(body.isEmpty ? " " : body)}"
				: "{ \(Array(repeating: "_", count: signature.parameterCount).joined(separator: ", ")) in\(body.isEmpty ? " " : body)}"
		} else if type.hasSuffix("?") {
			guard name != nil else { return "nil" }
			var wrappedType = String(type.dropLast())
			if wrappedType.hasPrefix("("), wrappedType.hasSuffix(")"), GraphFuzzerMirrorTypes.tupleElements(of: wrappedType).count < 2 {
				wrappedType = String(wrappedType.dropFirst().dropLast())
			}
			return expression(ofType: wrappedType, isMarked: isMarked, named: name, visiting: visiting) ?? "nil"
		} else if type == "Void" || type == "()" {
			return "()"
		} else if type.hasPrefix("("), type.hasSuffix(")") {
			let elements = GraphFuzzerMirrorTypes.tupleElements(of: type)
			guard !elements.isEmpty else { return nil }
			var values = [String]()
			for element in elements {
				guard let value = expression(ofType: element.type, isMarked: isMarked, named: name, visiting: visiting) else { return nil }
				values.append("\(element.label): \(value)")
			}
			return "(\(values.joined(separator: ", ")))"
		} else if type.hasPrefix("[") {
			return Self.isDictionaryLiteralType(type) ? "[:]" : "[]"
		} else if let (genericName, arguments) = GraphFuzzerMirrorTypes.generic(type) {
			return genericExpression(ofType: type, name: genericName, arguments: arguments, isMarked: isMarked, sampleName: name, visiting: visiting)
		} else if let name, type == "String" || type == "Swift.String" {
			return "\"\(name)\""
		} else if let name, ["Int", "Swift.Int", "Double"].contains(type) {
			return type == "Double" ? "Double(differentialValueNumber(named: \"\(name)\"))" : "differentialValueNumber(named: \"\(name)\")"
		} else if let standardValue = Self.standardValues[type] {
			return standardValue
		} else {
			return namedTypeExpression(ofType: type, isMarked: isMarked, sampleName: name, visiting: visiting)
		}
	}

	/// A wrapper is built without its generic arguments, which every place a sample is written in gives it: an expression
	/// cannot spell a generic argument that is a function type with attributes.
	private func genericExpression(ofType type: String, name: String, arguments: [String], isMarked: Bool, sampleName: String?, visiting: Set<String>) -> String? {
		let built: String
		switch name {
		case "Array", "Set", "Swift.Array", "Swift.Set":
			return "[]"
		case "Dictionary", "Swift.Dictionary":
			return "[:]"
		case "Result", "Swift.Result":
			guard arguments.count == 2, let success = expression(ofType: arguments[0], isMarked: isMarked, named: sampleName, visiting: visiting) else { return nil }
			return "\(type).success(\(success))"
		case "Instantiator", "SendableInstantiator":
			// A builder a sample holds, or one handed to generated code, which passes it on and never calls it.
			guard arguments.count == 1 else { return nil }
			let takesForwardedProperties = model.types[arguments[0]]?.dependencies.contains { $0.source == .forwarded } == true
			built = "\(name) { \(takesForwardedProperties ? "_ in " : "")differentialValueUnreachableSample() }"
		case "ErasedInstantiator", "SendableErasedInstantiator":
			guard arguments.count == 2 else { return nil }
			let takesForwardedProperties = arguments[0] != "()" && arguments[0] != "Void"
			built = "\(name) { \(takesForwardedProperties ? "_ in " : "")differentialValueUnreachableSample() }"
		case "LazilyInstantiated", "SendableLazilyInstantiated":
			guard arguments.count == 1 else { return nil }
			if isMarked {
				// Generated code reads the instance of a forwarded one for a receiver of the instance.
				guard let instance = expression(ofType: arguments[0], isMarked: true, named: sampleName, visiting: visiting) else { return nil }
				built = "\(name) { \(instance) }"
			} else {
				built = "\(name) { differentialValueUnreachableSample() }"
			}
		default:
			guard plainTypeNames.contains(Self.lastComponent(of: name)) else { return nil }
			return "\(type)()"
		}
		return isMarked ? Self.marked(built, named: sampleName) : built
	}

	private func namedTypeExpression(ofType type: String, isMarked: Bool, sampleName: String?, visiting: Set<String>) -> String? {
		let protocolName = type.hasPrefix("any ") ? String(type.dropFirst("any ".count)) : type
		if let built = constructedExpression(ofType: type, isMarked: isMarked, sampleName: sampleName, visiting: visiting) {
			return isMarked ? Self.marked(built, named: sampleName) : built
		} else if let parameters = publicMockParametersByTypeName[type], !visiting.contains(type) {
			// The initializer is hidden from the probes, or is given a value that has no sample.
			let arguments = parameters.map { parameter in
				expression(ofType: parameter.type, isMarked: false, visiting: visiting.union([type])).map { "\(parameter.label): \($0)" }
			}
			guard arguments.allSatisfy({ $0 != nil }) else { return nil }
			let built = "\(type).mock(\(arguments.compactMap(\.self).joined(separator: ", ")))"
			return isMarked ? Self.marked(built, named: sampleName) : built
		} else if let scopeTypeName = model.scopeTypeName(of: type), scopeTypeName != type,
		          // A protocol a type of the graph fulfills, which an instance of that type is.
		          let value = expression(ofType: scopeTypeName, isMarked: isMarked, named: sampleName, visiting: visiting)
		{
			return value
		} else if let conformingClassName = plainClassNameByProtocolName[protocolName] {
			let built = "\(conformingClassName)()"
			return isMarked ? Self.marked(built, named: sampleName) : built
		} else if namesOfProtocolsWithoutRequirements.contains(protocolName) {
			let built = "{ () -> any \(protocolName) in final class ConformingSample: \(protocolName) {}; return ConformingSample() }()"
			return isMarked ? Self.marked(built, named: sampleName) : built
		} else if plainTypeNames.contains(Self.lastComponent(of: type)), model.types[type] == nil || !constructibleTypeNames.contains(type) {
			// A type that an `instantiate(…)` builds stores what the method takes where the value oracle compares it, so its
			// `init()` is gone there: without a sample of each value the type has none.
			let built = "\(qualifiedNameByNestedTypeName[type] ?? type)()"
			// A helper struct is described by what it holds, which is nothing.
			return isMarked && classTypeNames.contains(Self.lastComponent(of: type)) ? Self.marked(built, named: sampleName) : built
		} else {
			return nil
		}
	}

	/// An expression that builds `type`, a type of the graph or one that erases another, through its own initializer or
	/// `instantiate(…)`, or `nil` when it has none the probes can call with samples. A structure that erases another type
	/// has no identity the describer could tell a sample by, so what it holds is marked in its place: otherwise the
	/// describer would look inside and call a builder the erased instance holds.
	private func constructedExpression(ofType type: String, isMarked: Bool, sampleName: String?, visiting: Set<String>) -> String? {
		if let declaration = model.types[type], constructibleTypeNames.contains(type) {
			guard !visiting.contains(type) else { return nil }
			if declaration.isExtension, typeNamesInstantiatedInSeveralModules.contains(type) {
				return plainTypeNames.contains(type) ? "\(type)()" : nil
			}
			var arguments = [String]()
			// Release acceptance reverses the properties and leaves the initializer as it is.
			let dependenciesInOrder = argumentLabelsByTypeName[type, default: []].compactMap { label in declaration.dependencies.first { $0.property.label == label } }
			for dependency in dependenciesInOrder.count == declaration.dependencies.count ? dependenciesInOrder : declaration.dependencies {
				guard let value = expression(ofType: dependency.property.type, isMarked: false, visiting: visiting.union([type])) else { return nil }
				arguments.append("\(dependency.property.label): \(value)")
			}
			return declaration.isExtension
				? "\(type).instantiate(\(arguments.joined(separator: ", ")))"
				: "\(type)(\(arguments.joined(separator: ", ")))"
		} else if let erasedType = erasedTypeByErasingTypeName[type] {
			let marksErasedInstance = isMarked && !classTypeNames.contains(type)
			return expression(ofType: erasedType, isMarked: marksErasedInstance, named: marksErasedInstance ? sampleName : nil, visiting: visiting).map { "\(type)(\($0))" }
		} else {
			return nil
		}
	}

	/// The labels that `declaration`, an initializer or a function written on one line, takes its arguments under, in order.
	private static func argumentLabels(of declaration: String) -> [String] {
		var labels = [String]()
		var depth = 0
		var label = ""
		for character in declaration.replacingOccurrences(of: "->", with: "") {
			switch character {
			case "(", "[", "<":
				depth += 1
				label = ""
			case ")", "]", ">":
				depth -= 1
				guard depth > 0 else { return labels }
			case "," where depth == 1:
				label = ""
			case ":" where depth == 1:
				labels.append(String(label.split(separator: " ").first ?? ""))
			default:
				label.append(character)
			}
		}
		return labels
	}

	/// `built`, marked as a sample, with `name` if it has one.
	private static func marked(_ built: String, named name: String?) -> String {
		"differentialValueSample(\(built)\(name.map { ", named: \"\($0)\"" } ?? ""))"
	}

	/// The fixed value of each standard type a fixture spells.
	private static let standardValues = [
		"Int": "0",
		"Swift.Int": "0",
		"Double": "0",
		"Bool": "false",
		"String": "\"\"",
		"Swift.String": "\"\"",
		"Date": "Foundation.Date(timeIntervalSinceReferenceDate: 0)",
		"Foundation.Date": "Foundation.Date(timeIntervalSinceReferenceDate: 0)",
		"UUID": "Foundation.UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))",
		"Foundation.UUID": "Foundation.UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))",
	]

	private static func lastComponent(of type: String) -> String {
		String(type.split(separator: ".").last ?? Substring(type))
	}

	/// Whether `type`, spelled `[…]`, is a dictionary: a colon outside every bracket within it.
	private static func isDictionaryLiteralType(_ type: String) -> Bool {
		var depth = 0
		for character in type.dropFirst().dropLast() {
			switch character {
			case "[", "(", "<":
				depth += 1
			case "]", ")", ">":
				depth -= 1
			case ":" where depth == 0:
				return true
			default:
				break
			}
		}
		return false
	}

	/// The number of parameters and the return type of `type` when it is a function type, its attributes and isolation
	/// before its parameters, and `async` and `throws` after: `nil` for any other type.
	static func functionSignature(of type: String) -> (parameterCount: Int, returnType: String)? {
		var rest = Substring(type).drop { $0 == " " }
		while !rest.hasPrefix("(") {
			if rest.hasPrefix("@") {
				rest = rest.dropFirst().drop { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "." }
				if rest.hasPrefix("(") {
					guard let group = balancedGroup(at: rest) else { return nil }
					rest = rest[group.end...]
				}
			} else if rest.hasPrefix("nonisolated(") {
				rest = rest.dropFirst("nonisolated".count)
				guard let group = balancedGroup(at: rest) else { return nil }
				rest = rest[group.end...]
			} else if rest.hasPrefix("sending ") {
				rest = rest.dropFirst("sending ".count)
			} else {
				return nil
			}
			rest = rest.drop { $0 == " " }
		}
		guard let parameters = balancedGroup(at: rest) else { return nil }
		rest = rest[parameters.end...].drop { $0 == " " }
		if rest.hasPrefix("async") {
			rest = rest.dropFirst("async".count).drop { $0 == " " }
		}
		if rest.hasPrefix("throws") {
			rest = rest.dropFirst("throws".count)
			if rest.hasPrefix("(") {
				guard let thrownType = balancedGroup(at: rest) else { return nil }
				rest = rest[thrownType.end...]
			}
			rest = rest.drop { $0 == " " }
		}
		guard rest.hasPrefix("->") else { return nil }
		let parameterList = parameters.inner.trimmingCharacters(in: .whitespaces)
		let parameterCount = parameterList.isEmpty ? 0 : GraphFuzzerMirrorTypes.generic("<\(parameterList)>")?.arguments.count ?? 1
		return (parameterCount, rest.dropFirst(2).trimmingCharacters(in: .whitespaces))
	}

	/// The parenthesized group `text` begins with: what it holds, and where it ends.
	private static func balancedGroup(at text: Substring) -> (inner: Substring, end: Substring.Index)? {
		guard text.hasPrefix("(") else { return nil }
		var depth = 0
		var index = text.startIndex
		while index < text.endIndex {
			switch text[index] {
			case "(":
				depth += 1
			case ")":
				depth -= 1
				if depth == 0 {
					return (text[text.index(after: text.startIndex)..<index], text.index(after: index))
				}
			default:
				break
			}
			index = text.index(after: index)
		}
		return nil
	}

	/// The type the closest extension above line `index` of `lines` extends, as it spells the type.
	private static func extendedTypeName(around index: Int, in lines: [String]) -> String? {
		lines[..<index].lazy.map { splittingAccessModifier(of: $0).declaration }.last { $0.hasPrefix("extension ") }.map { declaration in
			String(declaration.dropFirst("extension ".count).prefix { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "." })
		}
	}

	/// The access modifier of the top-level extension that line `index` of `lines` stands in, `""` for none, or `nil` where it
	/// stands in no extension.
	private static func modifierOfExtension(directlyAround index: Int, in lines: [String]) -> String? {
		guard let surroundingLine = lines[..<index].last(where: { !$0.isEmpty && !$0.hasPrefix("\t") }) else { return nil }
		let (modifier, declaration) = splittingAccessModifier(of: surroundingLine)
		return declaration.hasPrefix("extension ") ? modifier : nil
	}

	/// The access modifier `line` begins with, `""` for none, and the rest of the line, past a global actor before it.
	private static func splittingAccessModifier(of line: String) -> (modifier: String, declaration: String) {
		let line = line.hasPrefix("@MainActor ") ? String(line.dropFirst("@MainActor ".count)) : line
		for modifier in ["public", "package", "internal", "open", "fileprivate", "private"] where line.hasPrefix(modifier + " ") {
			return (modifier, String(line.dropFirst(modifier.count + 1)))
		}
		return ("", line)
	}

	/// Whether the top-level type whose lines after its first begin `lines` declares no initializer and gives every stored
	/// property a value, as a helper class does in a fixture whose types store when they were created: it has the implicit
	/// `init()`, internal, which the probes reach through `@testable`.
	private static func takesNothingWithoutAnInitializer(_ lines: ArraySlice<String>) -> Bool {
		let members = lines.prefix { $0 != "}" }.map { $0.trimmingCharacters(in: .whitespaces) }
		return !members.isEmpty && members.allSatisfy { $0.hasPrefix("let ") && $0.contains(" = ") }
	}

	/// Whether the probe executable, which `@testable import`s the fixture's module and is no module of its package,
	/// can name a declaration with `modifier`.
	private static func isVisibleToTheProbes(_ modifier: String) -> Bool {
		modifier == "" || modifier == "public" || modifier == "internal" || modifier == "open"
	}
}
