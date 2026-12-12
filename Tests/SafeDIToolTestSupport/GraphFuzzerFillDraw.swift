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

/// The fill draw: graphs whose mocks and production trees call another module's public mock or seam and fill what it
/// cannot build itself. `H`, the called type, lives in the library module (`GraphFuzzerModule.seamModule`) as a public
/// mock, a seam, or a seam with a mock of its own; seven public mocks in ten have an internal initializer, so that no
/// production tree builds `H` and the app's mocks build it only by calling its public mock (`callsPublicMockOnly`), and
/// the app declares no root. `H`'s tree, `H` and the library types `L1` through `L3`, receives the shared labels `v1`
/// through `v3` (of the library's leaf types `V1` through `V3`) in every received form – plainly, only if available,
/// renamed, renamed only if available, or as a wrapper – and, in most graphs, instantiates `any P`, a hole no library
/// declaration fulfills, which the app's `Impl` fills. The app module (`GraphFuzzerModule.samePackageCaller`) declares
/// `T0`, its root, and `T1` through `T4`, which build the labels' values and `H` in every instantiated form, at one place
/// or several, receive the labels too, and build one another, so cycles through instantiators are likely;
/// `generateMock: true` goes on a random set of the app's types, whose mocks are the calling mocks. A graph holds its
/// wrappers in their `Sendable` forms or in their plain ones, one property in ten in any form. `Impl`, the fill, receives
/// the labels, builds a label's value the app's types build too, closes a cycle back through `H` with an instantiator, as
/// a library type now and then does, and in two hole graphs in five builds an app type, a body only the fill's tree
/// writes. One graph in three adds an inner module (`GraphFuzzerModule.seamDependency`) beneath the library, whose `G`, a
/// public mock or a seam that `H` builds, receives `w1` and holds a hole, `any Q`, that the library's `QImpl` fills, so
/// fills nest across three modules; beneath a public mock `H` with an internal initializer, half of the public mocks `G`
/// have one too, so that `H`'s public mock calls `G`'s.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Every type is `public`,
/// so the oracles judge a graph of this draw through itself (`GraphFuzzerGenerator.isCorpusDraw(_:)`). Each type has a
/// file of its own, named `S<seed>_<name>`; `Impl`'s file says it fills a hole, so the visible build declares it in the
/// library (`GraphFuzzerFixture.withoutHoles`), except where `Impl` builds an app type, which the library cannot name.
enum GraphFuzzerFillDraw {
	static let randomSeedMask: UInt64 = 0x66696C6C44726177

	typealias InstantiatedForm = GraphFuzzerSmallCrowdedDraw.InstantiatedForm

	/// The form of a property that reads a shared label.
	enum ReceivedForm: CaseIterable, Equatable {
		case received
		case onlyIfAvailable
		case renamed
		case renamedOnlyIfAvailable
		case receivedWrapper
		case onlyIfAvailableWrapper

		var isOnlyIfAvailable: Bool {
			switch self {
			case .onlyIfAvailable, .renamedOnlyIfAvailable, .onlyIfAvailableWrapper:
				true
			case .received, .renamed, .receivedWrapper:
				false
			}
		}
	}

	/// What a called type is.
	enum CalledMode: CaseIterable, Equatable {
		case publicMock
		case seam
		case seamWithMock
	}

	/// The module a type is declared in.
	enum Module: Equatable {
		case app
		case library
		case inner

		var fuzzerModule: GraphFuzzerModule {
			switch self {
			case .app:
				.samePackageCaller
			case .library:
				.seamModule
			case .inner:
				.seamDependency
			}
		}
	}

	/// A property of a drawn type, naming the types it holds by their unprefixed names (`T1`, `H`, `P`).
	enum Edge: Equatable {
		/// An `@Instantiated` property; `isExistential` spells `type` as `any` of a protocol, a hole.
		case instantiated(form: InstantiatedForm, label: String, type: String, isExistential: Bool)
		/// A read of `dependencyName`, a shared label, whose property is labeled `label` and holds `type`, wrapped in
		/// `wrapper` for the wrapper forms.
		case received(form: ReceivedForm, label: String, type: String, dependencyName: String, wrapper: InstantiatedForm?)

		var label: String {
			switch self {
			case let .instantiated(_, label, _, _), let .received(_, label, _, _, _):
				label
			}
		}
	}

	/// A drawn type.
	struct DrawnType: Equatable {
		let name: String
		let module: Module
		/// The arguments of its `@Instantiable`, as spelled.
		let attributeArguments: [String]
		let edges: [Edge]
		/// Whether its file says it fills a hole of a type its module cannot see.
		let fillsHole: Bool
		/// Whether its initializer is internal, so that another module's mock builds it only by calling its public mock.
		var initializerIsInternal = false
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let calledMode: CalledMode
		/// The mode of `G`, when the graph has an inner module.
		let innerMode: CalledMode?
		let labels: [String]
		let drawsHole: Bool
		/// Whether `H` is a public mock whose initializer is internal, so that the app's mocks build it only by calling its
		/// public mock and filling what it takes, and the app declares no root.
		let callsPublicMockOnly: Bool
		/// The app's types whose mocks the draw generates.
		let mockedTypeNames: [String]
		/// The types, in the order their files are listed: the inner module's, the library's, then the app's.
		let types: [DrawnType]

		var drawsInnerModule: Bool {
			innerMode != nil
		}

		/// The app's types that build `H`, by value or in a wrapper.
		var callerTypeNames: [String] {
			types.filter { $0.module == .app && $0.edges.contains(where: \.instantiatesCalledType) }.map(\.name)
		}

		/// Whether a type other than an app type builds `H`: a cycle back through the called type.
		var closesCycleThroughCalledType: Bool {
			types.contains { $0.module != .app && $0.edges.contains(where: \.instantiatesCalledType) }
		}
	}

	static let calledTypeName = "H"
	static let innerTypeName = "G"
	static let rootTypeName = "T0"

	static func fixture(forSeed seed: UInt64) -> GraphFuzzerFixture {
		render(draw(seed: seed))
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let calledMode = random.element(of: CalledMode.allCases)
		let labelCount = random.integer(in: 1...3)
		let labels = (1...labelCount).map { "v\($0)" }
		let libraryTypeNames = (1...random.integer(in: 1...3)).map { "L\($0)" }
		let appTypeNames = (0..<random.integer(in: 2...5)).map { "T\($0)" }
		let drawsHole = random.percentChance(70)
		let innerMode: CalledMode? = random.percentChance(33) ? random.element(of: [CalledMode.publicMock, .seam]) : nil
		let callsPublicMockOnly = calledMode == .publicMock && random.percentChance(70)
		// `G`, a public mock beneath a public mock `H` no production tree builds, now and then has an internal initializer too,
		// so that `H`'s public mock calls `G`'s.
		let innerInitializerIsInternal = callsPublicMockOnly && innerMode == .publicMock && random.percentChance(50)

		// A graph holds its wrappers in their `Sendable` forms or in their plain ones, so that a `@Sendable` builder seldom
		// captures a plain wrapper, which the tool rejects; one property in ten takes any form.
		let usesSendableWrappers = random.percentChance(40)
		let familyForms: [InstantiatedForm] = usesSendableWrappers ? [.value, .sendableInstantiator, .sendableLazy] : [.value, .instantiator, .lazy]
		func instantiatedForm() -> InstantiatedForm {
			random.percentChance(10) ? random.element(of: InstantiatedForm.allCases) : random.element(of: familyForms)
		}
		/// An instantiator form: a type built again inside its own tree is built only through one, which closes the cycle.
		func cycleForm() -> InstantiatedForm {
			usesSendableWrappers ? .sendableInstantiator : .instantiator
		}
		func valueType(of label: String) -> String {
			"V" + label.dropFirst()
		}
		func receivedEdge(of label: String, form drawnForm: ReceivedForm? = nil) -> Edge {
			let form = drawnForm ?? random.element(of: ReceivedForm.allCases)
			switch form {
			case .receivedWrapper, .onlyIfAvailableWrapper:
				let wrapper = random.element(of: usesSendableWrappers ? [InstantiatedForm.sendableInstantiator, .sendableLazy] : [.instantiator, .lazy])
				return .received(form: form, label: label + (wrapper.isInstantiator ? "Builder" : ""), type: valueType(of: label), dependencyName: label, wrapper: wrapper)
			case .renamed, .renamedOnlyIfAvailable:
				return .received(form: form, label: label + "Alias", type: valueType(of: label), dependencyName: label, wrapper: nil)
			case .received, .onlyIfAvailable:
				return .received(form: form, label: label, type: valueType(of: label), dependencyName: label, wrapper: nil)
			}
		}
		func instantiatedEdge(of type: String, dependencyName: String, form drawnForm: InstantiatedForm, isExistential: Bool = false) -> Edge {
			// An `Instantiator` builds only an `Instantiable` type, which an existential is not, so a hole held in one is held in
			// the lazy wrapper of the same family.
			let form: InstantiatedForm = switch drawnForm {
			case .instantiator where isExistential:
				.lazy
			case .sendableInstantiator where isExistential:
				.sendableLazy
			case .value, .instantiator, .lazy, .sendableInstantiator, .sendableLazy:
				drawnForm
			}
			return .instantiated(form: form, label: dependencyName + (form.isInstantiator ? "Builder" : ""), type: type, isExistential: isExistential)
		}
		/// Appends `edge` unless `edges` holds its label already.
		func append(_ edge: Edge, to edges: inout [Edge]) {
			guard !edges.contains(where: { $0.label == edge.label }) else { return }
			edges.append(edge)
		}

		var types = [DrawnType]()

		// The inner module: `G`, whose hole `any Q` the library's `QImpl` fills.
		// `H` builds the `w1` that `G` receives most of the time; otherwise `G` receives it only if it is available, since the
		// app cannot name `W1`.
		let calledTypeBuildsInnerValue = innerMode != nil && random.percentChance(70)
		if let innerMode {
			var edges = [Edge]()
			edges.append(.received(form: calledTypeBuildsInnerValue && random.percentChance(50) ? .received : .onlyIfAvailable, label: "w1", type: "W1", dependencyName: "w1", wrapper: nil))
			append(instantiatedEdge(of: "Q", dependencyName: "q", form: instantiatedForm(), isExistential: true), to: &edges)
			types.append(DrawnType(name: innerTypeName, module: .inner, attributeArguments: arguments(of: innerMode), edges: edges, fillsHole: false, initializerIsInternal: innerInitializerIsInternal))
			types.append(DrawnType(name: "W1", module: .inner, attributeArguments: [], edges: [], fillsHole: false))
		}

		// The library: `H`, the types of its tree, the labels' types, and `QImpl`.
		var calledTypeEdges = [Edge]()
		append(instantiatedEdge(of: libraryTypeNames[0], dependencyName: libraryTypeNames[0].lowercased(), form: instantiatedForm()), to: &calledTypeEdges)
		for _ in 0..<random.integer(in: 0...2) {
			switch random.integer(in: 0...2) {
			case 0:
				let target = random.element(of: libraryTypeNames)
				let dependencyName = target.lowercased() + (random.percentChance(30) ? "X" : "")
				append(instantiatedEdge(of: target, dependencyName: dependencyName, form: instantiatedForm()), to: &calledTypeEdges)
			case 1:
				append(receivedEdge(of: random.element(of: labels)), to: &calledTypeEdges)
			default:
				if drawsHole {
					append(instantiatedEdge(of: "P", dependencyName: "p", form: instantiatedForm(), isExistential: true), to: &calledTypeEdges)
				}
			}
		}
		if innerMode != nil {
			// `H` builds `G` and, most of the time, the `w1` it receives.
			append(instantiatedEdge(of: innerTypeName, dependencyName: "g", form: instantiatedForm()), to: &calledTypeEdges)
			if calledTypeBuildsInnerValue {
				append(instantiatedEdge(of: "W1", dependencyName: "w1", form: .value), to: &calledTypeEdges)
			}
		}
		types.append(DrawnType(name: calledTypeName, module: .library, attributeArguments: arguments(of: calledMode), edges: calledTypeEdges, fillsHole: false, initializerIsInternal: callsPublicMockOnly))
		for (index, typeName) in libraryTypeNames.enumerated() {
			var edges = [Edge]()
			for _ in 0..<random.integer(in: 1...3) {
				let roll = random.integer(in: 0...99)
				if roll < 40 {
					append(receivedEdge(of: random.element(of: labels)), to: &edges)
				} else if roll < 65 {
					if drawsHole {
						let dependencyName = "p" + (random.percentChance(30) ? "X" : "")
						append(instantiatedEdge(of: "P", dependencyName: dependencyName, form: instantiatedForm(), isExistential: true), to: &edges)
					}
				} else if roll < 88 {
					// A later library type by any form, an earlier one or itself only through a wrapper.
					let target = random.element(of: libraryTypeNames)
					let form = libraryTypeNames.firstIndex(of: target).map { $0 > index } == true ? instantiatedForm() : cycleForm()
					append(instantiatedEdge(of: target, dependencyName: target.lowercased(), form: form), to: &edges)
				} else {
					// A cycle back through the called type.
					append(instantiatedEdge(of: calledTypeName, dependencyName: "h", form: cycleForm()), to: &edges)
				}
			}
			types.append(DrawnType(name: typeName, module: .library, attributeArguments: [], edges: edges, fillsHole: false))
		}
		for label in labels {
			var edges = [Edge]()
			// Now and then a label's type reads another label only if it is available.
			if random.percentChance(20), let other = labels.first(where: { $0 != label }) {
				edges.append(receivedEdge(of: other, form: .onlyIfAvailable))
			}
			types.append(DrawnType(name: valueType(of: label), module: .library, attributeArguments: [], edges: edges, fillsHole: false))
		}
		if innerMode != nil {
			var edges = [Edge]()
			if random.percentChance(50) {
				edges.append(receivedEdge(of: random.element(of: labels)))
			}
			types.append(DrawnType(name: "QImpl", module: .library, attributeArguments: ["fulfillingAdditionalTypes: [(any \(prefixMarker)Q).self]"], edges: edges, fillsHole: false))
		}

		// The app: the root, the types between, and `Impl`, the hole's fill.
		var appEdges = [String: [Edge]]()
		for (index, typeName) in appTypeNames.enumerated() {
			var edges = [Edge]()
			for _ in 0..<random.integer(in: 1...3) {
				let roll = random.integer(in: 0...99)
				if roll < 30 {
					let dependencyName = "h" + (random.percentChance(30) ? "X" : "")
					append(instantiatedEdge(of: calledTypeName, dependencyName: dependencyName, form: instantiatedForm()), to: &edges)
				} else if roll < 55, appTypeNames.count > 1 {
					let target = random.element(of: appTypeNames.filter { $0 != rootTypeName })
					let form = appTypeNames.firstIndex(of: target).map { $0 > index } == true ? instantiatedForm() : cycleForm()
					append(instantiatedEdge(of: target, dependencyName: target.lowercased(), form: form), to: &edges)
				} else if roll < 75 {
					let label = random.element(of: labels)
					append(instantiatedEdge(of: valueType(of: label), dependencyName: label, form: random.percentChance(50) ? .value : instantiatedForm()), to: &edges)
				} else if typeName != rootTypeName {
					append(receivedEdge(of: random.element(of: labels)), to: &edges)
				}
			}
			appEdges[typeName] = edges
		}
		// The root declares most labels, so that most reads have a provider, and builds `H` when no app type does.
		var rootEdges = appEdges[rootTypeName] ?? []
		for label in labels where random.percentChance(90) {
			let roll = random.integer(in: 0...99)
			let form: InstantiatedForm = roll < 60 ? .value : roll < 85 ? (usesSendableWrappers ? .sendableLazy : .lazy) : cycleForm()
			let edge = instantiatedEdge(of: valueType(of: label), dependencyName: label, form: form)
			guard !rootEdges.contains(where: { $0.label == edge.label }) else { continue }
			rootEdges.insert(edge, at: random.integer(in: 0...rootEdges.count))
		}
		if !appEdges.values.contains(where: { $0.contains(where: \.instantiatesCalledType) }), !rootEdges.contains(where: \.instantiatesCalledType) {
			append(instantiatedEdge(of: calledTypeName, dependencyName: "h", form: instantiatedForm()), to: &rootEdges)
		}
		appEdges[rootTypeName] = rootEdges
		var mockedTypeNames = appTypeNames.filter { _ in random.percentChance(50) }
		var implEdges = [Edge]()
		if drawsHole {
			for _ in 0..<random.integer(in: 0...2) {
				let roll = random.integer(in: 0...99)
				if roll < 55 {
					append(receivedEdge(of: random.element(of: labels)), to: &implEdges)
				} else if roll < 80 {
					// The fill builds a leaf the app's types build too.
					let label = random.element(of: labels)
					append(instantiatedEdge(of: valueType(of: label), dependencyName: label, form: random.percentChance(50) ? .value : instantiatedForm()), to: &implEdges)
				} else {
					// The fill closes a cycle back through the called type.
					append(instantiatedEdge(of: calledTypeName, dependencyName: "h", form: cycleForm()), to: &implEdges)
				}
			}
			if random.percentChance(30) {
				mockedTypeNames.append("Impl")
			}
		}
		if callsPublicMockOnly, !mockedTypeNames.contains(rootTypeName) {
			// No production tree builds `H`, so `T0` is no root, and its mock calls `H`'s.
			mockedTypeNames.insert(rootTypeName, at: 0)
		}
		if mockedTypeNames.isEmpty {
			mockedTypeNames.append(random.element(of: appTypeNames))
		}
		for typeName in appTypeNames {
			var arguments = typeName == rootTypeName && !callsPublicMockOnly ? ["isRoot: true"] : []
			if mockedTypeNames.contains(typeName) {
				arguments.append("generateMock: true")
			}
			types.append(DrawnType(name: typeName, module: .app, attributeArguments: arguments, edges: appEdges[typeName] ?? [], fillsHole: false))
		}
		if drawsHole {
			var arguments = ["fulfillingAdditionalTypes: [(any \(prefixMarker)P).self]"]
			if mockedTypeNames.contains("Impl") {
				arguments.append("generateMock: true")
			}
			types.append(DrawnType(name: "Impl", module: .app, attributeArguments: arguments, edges: implEdges, fillsHole: true))
		}
		// Drawn after everything else, so that no graph without it changes: two hole graphs in five have the fill build an app
		// type, a body only the fill's tree writes. Its file then says nothing of the hole, since the visible build, which
		// declares the fill in the library, could not name the app type.
		if drawsHole, random.percentChance(40), let implIndex = types.firstIndex(where: { $0.name == "Impl" }) {
			let target = random.element(of: appTypeNames.filter { $0 != rootTypeName })
			var edges = types[implIndex].edges
			append(instantiatedEdge(of: target, dependencyName: target.lowercased(), form: instantiatedForm()), to: &edges)
			types[implIndex] = DrawnType(name: "Impl", module: .app, attributeArguments: types[implIndex].attributeArguments, edges: edges, fillsHole: false)
		}

		return Draw(
			seed: seed,
			calledMode: calledMode,
			innerMode: innerMode,
			labels: labels,
			drawsHole: drawsHole,
			callsPublicMockOnly: callsPublicMockOnly,
			mockedTypeNames: mockedTypeNames,
			types: types,
		)
	}

	/// Stands for the seed's type name prefix in an attribute argument until the draw is rendered.
	private static let prefixMarker = "<prefix>"

	private static func arguments(of mode: CalledMode) -> [String] {
		switch mode {
		case .publicMock:
			["generateMock: .public"]
		case .seam:
			["generateDependencyTree: true"]
		case .seamWithMock:
			["generateDependencyTree: true", "generateMock: true"]
		}
	}

	static func render(_ draw: Draw) -> GraphFuzzerFixture {
		let prefix = GraphFuzzerFixture.typeNamePrefix(forSeed: draw.seed)
		var presentModules: Set<GraphFuzzerModule> = [.seamModule, .samePackageCaller]
		if draw.drawsInnerModule {
			presentModules.insert(.seamDependency)
		}
		let files = draw.types.map { type in
			type.module.fuzzerModule.fileHeader(omitsPackageName: false, fillsHole: type.fillsHole, presentModules: presentModules) + declaration(of: type, prefix: prefix)
		}
		return GraphFuzzerFixture(seed: draw.seed, swiftFileContent: files)
	}

	private static func declaration(of type: DrawnType, prefix: String) -> String {
		let arguments = type.attributeArguments.map { $0.replacingOccurrences(of: prefixMarker, with: prefix) }
		let attribute = arguments.isEmpty ? "@Instantiable" : "@Instantiable(\(arguments.joined(separator: ", ")))"
		let properties = type.edges.map { property(of: $0, prefix: prefix) }
		let parameters = properties.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		let conformance = type.attributeArguments.first { $0.hasPrefix("fulfillingAdditionalTypes") }.map { _ in type.name == "QImpl" ? ", \(prefix)Q" : ", \(prefix)P" } ?? ""
		var lines = [attribute]
		lines.append("public final class \(prefix)\(type.name): Instantiable\(conformance), @unchecked Sendable {")
		let initializerAccess = type.initializerIsInternal ? "" : "public "
		if properties.isEmpty {
			lines.append("\t\(initializerAccess)init() {}")
		} else {
			lines.append("\t\(initializerAccess)init(\(parameters)) {")
			for property in properties {
				lines.append("\t\tself.\(property.label) = \(property.label)")
			}
			lines.append("\t}")
			lines.append("")
			for property in properties {
				lines.append("\t\(property.attribute) let \(property.label): \(property.type)")
			}
		}
		lines.append("}")
		// The hole's protocol is declared beside the type that first holds it in its module.
		if type.name == calledTypeName || type.name == innerTypeName {
			let protocolName = type.name == calledTypeName ? "P" : "Q"
			lines.append("")
			lines.append("public protocol \(prefix)\(protocolName): Sendable {}")
		}
		return lines.joined(separator: "\n") + "\n"
	}

	private static func property(of edge: Edge, prefix: String) -> (attribute: String, label: String, type: String) {
		switch edge {
		case let .instantiated(form, label, type, isExistential):
			return ("@Instantiated", label, form.spelling(of: (isExistential ? "any " : "") + prefix + type))
		case let .received(form, label, type, dependencyName, wrapper):
			let type = prefix + type
			switch form {
			case .received:
				return ("@Received", label, type)
			case .onlyIfAvailable:
				return ("@Received(onlyIfAvailable: true)", label, type + "?")
			case .renamed:
				return ("@Received(fulfilledByDependencyNamed: \"\(dependencyName)\", ofType: \(type).self)", label, type)
			case .renamedOnlyIfAvailable:
				return ("@Received(fulfilledByDependencyNamed: \"\(dependencyName)\", ofType: \(type).self, onlyIfAvailable: true)", label, type + "?")
			case .receivedWrapper:
				return ("@Received", label, wrapper?.spelling(of: type) ?? type)
			case .onlyIfAvailableWrapper:
				return ("@Received(onlyIfAvailable: true)", label, (wrapper?.spelling(of: type) ?? type) + "?")
			}
		}
	}
}

extension GraphFuzzerFillDraw.Edge {
	/// Whether the property reads a shared label.
	var isReceived: Bool {
		switch self {
		case .received:
			true
		case .instantiated:
			false
		}
	}

	/// Whether the property builds `H`, the called type.
	var instantiatesCalledType: Bool {
		switch self {
		case let .instantiated(_, _, type, _):
			type == GraphFuzzerFillDraw.calledTypeName
		case .received:
			false
		}
	}
}
