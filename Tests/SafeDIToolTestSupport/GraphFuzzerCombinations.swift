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

/// A feature generation treats differently, in production or in a mock, which the combination draw puts on one branch
/// of a small graph so that every feature it draws touches the others.
enum GraphFuzzerCombinationFeature: String, CaseIterable, Comparable, Sendable {
	case instantiator
	case sendableWrapper
	case lazilyInstantiated
	case actor
	case cycle
	case lazyMember
	case rename
	case onlyIfAvailable
	case forwarded
	case defaultValue
	case passedOverride
	case typeErased
	case sameLabelTwice
	case seam
	case holeAndFill
	case publicMock
	case secondModule
	case autoclosure
	case sendableFunction

	static func < (lhs: Self, rhs: Self) -> Bool {
		allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
	}

	/// Features a graph that draws this one draws as well, because the feature has no meaning without them.
	var implied: Set<Self> {
		switch self {
		case .holeAndFill: [.seam]
		case .sendableFunction: [.sendableWrapper, .onlyIfAvailable]
		case .autoclosure: [.defaultValue]
		case .instantiator, .sendableWrapper, .lazilyInstantiated, .actor, .cycle, .lazyMember, .rename, .onlyIfAvailable,
		     .forwarded, .defaultValue, .passedOverride, .typeErased, .sameLabelTwice, .seam, .publicMock, .secondModule:
			[]
		}
	}

	/// Every set of three features, in a fixed order.
	static var triples: [[Self]] {
		var triples = [[Self]]()
		for first in allCases.indices {
			for second in allCases.indices where second > first {
				for third in allCases.indices where third > second {
					triples.append([allCases[first], allCases[second], allCases[third]])
				}
			}
		}
		return triples
	}
}

/// The combination the generator draws in place of a corpus graph, while `GraphFuzzerGenerator.drawnCombination` is set.
struct GraphFuzzerCombination: Sendable {
	init(features: some Sequence<GraphFuzzerCombinationFeature>) {
		var drawn = Set(features)
		for feature in drawn {
			drawn.formUnion(feature.implied)
		}
		self.features = drawn
	}

	/// The features drawn, with those they imply.
	let features: Set<GraphFuzzerCombinationFeature>

	/// Whether the graph splits across modules, which the seam corpus's fixture handling needs.
	var isSplit: Bool {
		features.contains(.seam) || features.contains(.secondModule)
	}

	/// The graph's declarations: one branch `Root` → `A` → `B` → `C`, a value `v` declared at the root or at `A` and
	/// received by `C` (and, with a hole, by the fill), with each drawn feature applied along that branch. `random` draws
	/// where each feature sits, so the graphs of one combination differ.
	func declarations(prefix: String, random: inout GraphFuzzerRandomNumberGenerator) -> [GraphFuzzerGenerator.TypeDeclaration] {
		typealias TypeDeclaration = GraphFuzzerGenerator.TypeDeclaration
		typealias PropertyDeclaration = GraphFuzzerGenerator.PropertyDeclaration
		typealias ParameterDeclaration = GraphFuzzerGenerator.ParameterDeclaration
		func has(_ feature: GraphFuzzerCombinationFeature) -> Bool {
			features.contains(feature)
		}
		func name(_ suffix: String) -> String {
			"\(prefix)\(suffix)"
		}
		let allMainActor = has(.actor) && random.percentChance(50)
		let valueIsActor = has(.actor) && !allMainActor
		let isSendableGraph = has(.sendableWrapper) && !allMainActor
		// The value is not `Sendable` where a `Sendable` builder's subtree reads it only if available.
		let valueIsSendable = isSendableGraph && !has(.sendableFunction)
		let valueType = name("V")
		let protocolName = name("VApi")
		let valueSpelling = has(.typeErased) ? "any \(protocolName)" : valueType
		let lazyWrapper = isSendableGraph && random.percentChance(50) ? "SendableLazilyInstantiated" : "LazilyInstantiated"
		let builderWrapper = isSendableGraph ? "SendableInstantiator" : "Instantiator"

		// Where the value is declared: at the root or at `A`.
		let valueAtRoot = random.percentChance(has(.passedOverride) ? 70 : 40)
		// An only-if-available value is now and then declared nowhere.
		let valueDeclared = !has(.onlyIfAvailable) || random.percentChance(75)
		let declaredValueType = has(.lazyMember) ? "\(lazyWrapper)<\(valueSpelling)>" : valueSpelling

		// The edges Root→A (0), A→B (1), B→C (2), each a plain value or a wrapper.
		var edgeKinds = ["", "", ""]
		if has(.instantiator) {
			edgeKinds[random.integer(in: 0...2)] = "Instantiator"
		}
		if has(.lazilyInstantiated) {
			edgeKinds[random.integer(in: 0...2)] = "LazilyInstantiated"
		}
		if has(.sendableWrapper) {
			// Between the value's declarer and its receiver where the receiver reads it inside a `Sendable` builder.
			let edge = has(.sendableFunction) ? random.integer(in: (valueAtRoot ? 0 : 1)...2) : random.integer(in: 0...2)
			edgeKinds[edge] = allMainActor ? "Instantiator" : random.percentChance(70) ? "SendableInstantiator" : "SendableLazilyInstantiated"
		}
		if has(.forwarded) {
			// A type that forwards a property is built through a builder.
			edgeKinds[1] = isSendableGraph ? "SendableInstantiator" : "Instantiator"
		}
		if isSendableGraph {
			edgeKinds = edgeKinds.map { $0 == "Instantiator" ? "SendableInstantiator" : $0 == "LazilyInstantiated" ? "SendableLazilyInstantiated" : $0 }
		}
		let lowerModule: GraphFuzzerModule = .seamModule
		// With a seam, `B` and everything beneath it live in the seam's module; with a second module alone, the value does.
		let lowerHoldsBranch = has(.seam) || (has(.secondModule) && random.percentChance(50) && !has(.cycle))
		// The relations the features sit in, drawn for every combination: the reader built in a second place, the root a
		// mock root too, `B` reading the value itself, and a public mock reader in the module beneath.
		let rootIsMockRoot = random.percentChance(50)
		// `C` reads `B`'s forwarded property only where it is built beneath `B`.
		let cReadsForwarded = has(.forwarded) && random.percentChance(70)
		let secondPlaceKind: String? = !cReadsForwarded && random.percentChance(60) ? random.element(of: ["", builderWrapper, isSendableGraph ? "SendableLazilyInstantiated" : "LazilyInstantiated"]) : nil
		let bReadsValue = has(.passedOverride) || random.percentChance(30)
		let readerInLower = lowerHoldsBranch || (has(.publicMock) && !has(.cycle) && !has(.forwarded) && random.percentChance(50))
		func property(_ edge: Int, label: String, type: String) -> PropertyDeclaration {
			let kind = edgeKinds[edge]
			return kind.isEmpty
				? PropertyDeclaration(attribute: "@Instantiated", label: label, type: type)
				: PropertyDeclaration(attribute: "@Instantiated", label: label + (kind.hasSuffix("Instantiator") ? "Builder" : ""), type: "\(kind)<\(type)>")
		}

		let readsRenamed = has(.rename)
		func receiveForm(_ readerLabel: String) -> PropertyDeclaration {
			let readsWrapper = has(.lazyMember) && random.percentChance(40)
			let readType = readsWrapper ? declaredValueType : valueSpelling
			let isOptional = has(.onlyIfAvailable)
			let spelledType = isOptional ? "(\(readType))?" : readType
			if readsRenamed {
				let ofType = readType.hasPrefix("any ") ? "(\(readType))" : readType
				return PropertyDeclaration(
					attribute: "@Received(fulfilledByDependencyNamed: \"v\", ofType: \(ofType).self\(isOptional ? ", onlyIfAvailable: true" : ""))",
					label: readerLabel,
					type: spelledType,
				)
			}
			return PropertyDeclaration(attribute: isOptional ? "@Received(onlyIfAvailable: true)" : "@Received", label: "v", type: spelledType)
		}

		var declarations = [TypeDeclaration]()
		func append(
			_ suffix: String,
			arguments: [String] = [],
			module: GraphFuzzerModule? = nil,
			isActor: Bool = false,
			isSendable: Bool = isSendableGraph,
			fillsHole: Bool = false,
			extraConformances: [String] = [],
			extraDeclarations: [String] = [],
			defaults: [ParameterDeclaration] = [],
			_ properties: [PropertyDeclaration],
		) {
			var properties = properties
			for index in properties.indices.reversed() {
				properties.swapAt(index, random.integer(in: 0...index))
			}
			var declaration = TypeDeclaration(
				name: name(suffix),
				instantiableArguments: arguments,
				properties: properties,
				declaresHelperTypes: false,
				additionalConformances: extraConformances + (isSendable && !isActor && !allMainActor ? ["@unchecked Sendable"] : []),
				additionalDeclarations: extraDeclarations,
				defaultValuedParameters: defaults,
			)
			declaration.module = module
			declaration.isActor = isActor
			declaration.globalActor = allMainActor ? "@MainActor" : nil
			declaration.fillsHole = fillsHole
			declarations.append(declaration)
		}
		func defaults(_ index: Int) -> [ParameterDeclaration] {
			guard has(.defaultValue), random.percentChance(60) || index == 2 else { return [] }
			if has(.autoclosure), random.percentChance(60) {
				return [ParameterDeclaration(name: "countedDefault", type: "@autoclosure @escaping @Sendable () -> Int", defaultValue: "\(index)", isStored: false)]
			}
			return [ParameterDeclaration(name: "flag", type: random.percentChance(50) ? "Int" : "Int?", defaultValue: "\(index)")]
		}

		let valueProperty = PropertyDeclaration(attribute: "@Instantiated", label: "v", type: declaredValueType)
		// The root, a production root.
		append("Root", arguments: rootIsMockRoot ? ["isRoot: true", "generateMock: true"] : ["isRoot: true"], (valueAtRoot && valueDeclared ? [valueProperty] : []) + [property(0, label: "a", type: name("A"))])
		// `A`, a mock root.
		var aProperties = [property(1, label: "b", type: name("B"))]
		if !valueAtRoot, valueDeclared {
			aProperties.append(valueProperty)
		}
		if let secondPlaceKind {
			// The reader built again beside `B`, where it sees another provider of the value, or none.
			aProperties.append(secondPlaceKind.isEmpty
				? PropertyDeclaration(attribute: "@Instantiated", label: "c2", type: name("C"))
				: PropertyDeclaration(attribute: "@Instantiated", label: "c2" + (secondPlaceKind.hasSuffix("Instantiator") ? "Builder" : ""), type: "\(secondPlaceKind)<\(name("C"))>"))
		}
		if has(.sameLabelTwice), has(.passedOverride) || random.percentChance(50) {
			// A sibling of `B` that declares the label again: of another type, or of the value's own type with the reader
			// built beneath it, where it reads this provider and elsewhere the first.
			aProperties.append(PropertyDeclaration(attribute: "@Instantiated", label: "d", type: name("D")))
			let readerBeneathD = !cReadsForwarded && random.percentChance(50)
			append(
				"D",
				arguments: random.percentChance(50) ? ["generateMock: true"] : [],
				readerBeneathD
					? [PropertyDeclaration(attribute: "@Instantiated", label: "v", type: declaredValueType), PropertyDeclaration(attribute: "@Instantiated", label: "cAtD", type: name("C"))]
					: [PropertyDeclaration(attribute: "@Instantiated", label: "v", type: name("V2"))],
			)
		}
		append("A", arguments: ["generateMock: true"], defaults: defaults(0), aProperties)

		// `B`, a seam, a public mock, or a mock root.
		var bProperties = [property(2, label: "c", type: name("C"))]
		if has(.forwarded) {
			bProperties.append(PropertyDeclaration(attribute: "@Forwarded", label: "f", type: name("F")))
		}
		if bReadsValue {
			bProperties.append(receiveForm("vAtB"))
		}
		// `B` declares the label again only where it does not read it under that label itself.
		if has(.sameLabelTwice), !aProperties.contains(where: { $0.label == "d" }), !bReadsValue || readsRenamed {
			bProperties.append(PropertyDeclaration(attribute: "@Instantiated", label: "v", type: random.percentChance(50) ? name("V2") : declaredValueType))
		}
		if has(.holeAndFill) {
			bProperties.append(PropertyDeclaration(attribute: "@Instantiated", label: "hole", type: "any \(name("Hole"))"))
		}
		let publicMockAtB = has(.publicMock) && !has(.seam)
		var bArguments = [String]()
		if has(.seam) {
			bArguments.append("generateDependencyTree: true")
		}
		if publicMockAtB {
			bArguments.append("generateMock: .public")
		} else if bReadsValue || random.percentChance(50) {
			bArguments.append("generateMock: true")
		}
		var bExtra = [String]()
		if has(.holeAndFill) {
			bExtra.append("public protocol \(name("Hole"))\(isSendableGraph ? ": Sendable" : "") {}")
		}
		if has(.forwarded) {
			bExtra.append("public struct \(name("F"))\(isSendableGraph ? ": Sendable" : "") {\n\tpublic init() {}\n}")
		}
		append("B", arguments: bArguments, module: lowerHoldsBranch ? lowerModule : nil, extraDeclarations: bExtra, defaults: defaults(1), bProperties)

		// `C`, the receiver.
		var cProperties = [receiveForm("renamedV")]
		if cReadsForwarded {
			cProperties.append(PropertyDeclaration(attribute: "@Received", label: "f", type: name("F")))
		}
		if has(.cycle) {
			// Closes a cycle through a builder: to `A` where `C` can name it, else to `B`.
			let target = lowerHoldsBranch || random.percentChance(30) ? "B" : "A"
			let kind = has(.lazilyInstantiated) && random.percentChance(30) ? (isSendableGraph ? "SendableLazilyInstantiated" : "LazilyInstantiated") : builderWrapper
			// A type that forwards a property is built through a builder.
			let closingKind = target == "B" && has(.forwarded) ? builderWrapper : kind
			let label = "\(target.lowercased())\(closingKind.hasSuffix("Instantiator") ? "Builder" : "Lazy")"
			cProperties.append(PropertyDeclaration(attribute: "@Instantiated", label: label, type: "\(closingKind)<\(name(target))>"))
		}
		var cArguments = ["generateMock: true"]
		var cInitializerAccess: GraphFuzzerGenerator.AccessLevel?
		if has(.publicMock), !publicMockAtB {
			cArguments = ["generateMock: .public"]
			// Only mocks call an `internal` initializer from another module, so only where every place of `C` is in its own.
			if lowerHoldsBranch, secondPlaceKind == nil, !aProperties.contains(where: { $0.label == "d" }), random.percentChance(40) {
				cInitializerAccess = .internal
			}
		}
		append("C", arguments: cArguments, module: readerInLower ? lowerModule : nil, defaults: defaults(2), cProperties)
		if let cInitializerAccess, let index = declarations.lastIndex(where: { $0.name == name("C") }) {
			declarations[index].initializerAccess = cInitializerAccess
		}

		// The value, and what it fulfills.
		let valueModule: GraphFuzzerModule? = readerInLower || has(.secondModule) ? lowerModule : nil
		append(
			"V",
			arguments: has(.typeErased) ? ["fulfillingAdditionalTypes: [\(protocolName).self]"] : [],
			module: valueModule,
			isActor: valueIsActor,
			isSendable: valueIsSendable,
			extraConformances: has(.typeErased) ? [protocolName] : [],
			extraDeclarations: has(.typeErased) ? ["public protocol \(protocolName)\(valueIsSendable || valueIsActor ? ": Sendable" : "") {}"] : [],
			[],
		)
		if has(.sameLabelTwice) {
			append("V2", module: lowerHoldsBranch ? lowerModule : nil, [])
		}
		if has(.holeAndFill) {
			// The fill, in the caller's module, reads the value too.
			append(
				"Fill",
				arguments: ["fulfillingAdditionalTypes: [\(name("Hole")).self]"],
				fillsHole: true,
				extraConformances: [name("Hole")],
				[receiveForm("renamedV")],
			)
		}
		return declarations
	}
}
