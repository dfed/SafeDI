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

/// The "mutate what we have" draw: each seed takes one of a fixed list of graphs the tests already hold (`seedGraphs`)
/// and applies one or two small mutations to it (`Operator`): another wrapper on a property, `onlyIfAvailable` toggled,
/// a receive renamed or its rename dropped, two properties swapped, a back edge that receives a label another type
/// declares, a property relabeled to share another type's label, `generateMock: .public` toggled, `@Instantiated` and
/// `@Received` swapped, or a class made an actor and back. No mutation makes a root receive or instantiates a wrapper
/// only if available, which the macro rejects; a mutant may still be a graph the tool rejects, and the tests count the
/// ones it accepts.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Seed `n` mutates
/// `seedGraphs[n % seedGraphs.count]` in its round `n / seedGraphs.count`, drawn from a generator seeded by the seed
/// graph's name and the round, so a seed graph's mutants are the same in each round whatever its place in the list. The
/// fixture holds one file per type, each named `S<seed>_<name>`, rendered as `GraphFuzzerSmallCrowdedDraw` renders its
/// graphs, so a small and crowded graph read into this model renders to the same text.
enum GraphFuzzerMutationDraw {
	static let randomSeedMask: UInt64 = 0x6D75746174654772

	typealias Form = GraphFuzzerSmallCrowdedDraw.InstantiatedForm

	/// A property of a type, naming the type it holds by its unprefixed name.
	struct Property: Equatable {
		enum Kind: Equatable {
			case instantiated
			case received
			case forwarded
		}

		var kind: Kind
		var label: String
		var typeName: String
		var form: Form
		var onlyIfAvailable: Bool
		/// The label a renamed receive reads (`fulfilledByDependencyNamed:`), or `nil`.
		var dependencyName: String?

		/// The property's type as the model spells it, without the prefix: `SendableInstantiator<T4>?`.
		var typeSpelling: String {
			form.spelling(of: typeName) + (onlyIfAvailable ? "?" : "")
		}
	}

	/// Which mock a type generates.
	enum MockMode: Equatable {
		case noMock
		case internalMock
		case publicMock
	}

	/// A type of a graph, by its unprefixed name.
	struct TypeDeclaration: Equatable {
		let name: String
		var isRoot: Bool
		var isActor: Bool
		var isSeam: Bool
		var mockMode: MockMode
		/// Whether the type is declared in the second module (`GraphFuzzerModule.seamModule`), which sees only its own types.
		var isInSecondModule: Bool
		var properties: [Property]
	}

	struct Graph: Equatable {
		var types: [TypeDeclaration]

		var isSplit: Bool {
			types.contains(where: \.isInSecondModule)
		}

		func type(named name: String) -> TypeDeclaration? {
			types.first { $0.name == name }
		}

		/// Whether `source` may name `target`: a type of the second module sees only the second module's types.
		func isVisible(from source: TypeDeclaration, to targetName: String) -> Bool {
			!(source.isInSecondModule && type(named: targetName)?.isInSecondModule == false)
		}
	}

	/// A mutation kind, after the out-of-repository mutator the draw ports, which keeps the same eight kinds and their
	/// candidates; `actor` is this draw's own.
	enum Operator: String, CaseIterable, Equatable {
		/// Another form on a property that is not forwarded: by value or through any of the four wrappers.
		case wrapper
		/// `onlyIfAvailable` added to or removed from a receive, with the type made optional or not.
		case onlyIfAvailable
		/// A plain receive renamed (`fulfilledByDependencyNamed:` its old label), or a renamed one made plain.
		case rename
		/// Two properties of a type swapped, with their initializer parameters.
		case reorder
		/// A type receives a label another type declares, in the same form; a label an ancestor declares three times as
		/// often.
		case backEdge
		/// A property relabeled to a label another type declares, one of the same type where there is one.
		case shareLabel
		/// `generateMock: .public` added, removed, or put in place of `generateMock: true`.
		case publicMock
		/// `@Instantiated` and `@Received` swapped on a property that is not renamed.
		case instantiatedReceived
		/// A class made an actor, or an actor a class.
		case actor
	}

	struct Mutation: Equatable {
		let kind: Operator
		let description: String
	}

	struct SeedGraph {
		/// The test or fixture the graph comes from.
		let name: String
		let graph: Graph
	}

	struct Mutant: Equatable {
		let seed: UInt64
		let seedGraphName: String
		let mutations: [Mutation]
		let graph: Graph
	}

	static func fixture(forSeed seed: UInt64) -> GraphFuzzerFixture {
		render(mutant(forSeed: seed).graph, seed: seed)
	}

	static func mutant(forSeed seed: UInt64) -> Mutant {
		let seedGraph = seedGraphs[Int(seed % UInt64(seedGraphs.count))]
		let round = seed / UInt64(seedGraphs.count)
		var random = GraphFuzzerRandomNumberGenerator(seed: nameHash(of: seedGraph.name) ^ (round &* 0x9E3779B97F4A7C15) ^ randomSeedMask)
		var mutations = [Mutation]()
		var graph = seedGraph.graph
		// A draw whose mutations undo each other draws again, as the ported mutator retries.
		for _ in 0..<30 where graph == seedGraph.graph {
			mutations = []
			graph = seedGraph.graph
			for _ in 0..<random.integer(in: 1...2) {
				let available = Operator.allCases.compactMap { kind -> (Operator, [(String, Graph)])? in
					let found = candidates(of: kind, in: graph)
					return found.isEmpty ? nil : (kind, found)
				}
				guard !available.isEmpty else { break }
				let (kind, found) = random.element(of: available)
				let (description, mutated) = random.element(of: found)
				mutations.append(Mutation(kind: kind, description: description))
				graph = mutated
			}
		}
		return Mutant(seed: seed, seedGraphName: seedGraph.name, mutations: mutations, graph: graph)
	}

	/// FNV-1a of `name`'s bytes: a hash that is the same in every process, unlike `Hasher`.
	private static func nameHash(of name: String) -> UInt64 {
		var hash: UInt64 = 0xCBF29CE484222325
		for byte in name.utf8 {
			hash = (hash ^ UInt64(byte)) &* 0x100000001B3
		}
		return hash
	}

	// MARK: Candidates

	/// Every graph one mutation of `kind` makes of `graph`, each with its description, in declaration order.
	static func candidates(of kind: Operator, in graph: Graph) -> [(String, Graph)] {
		var found = [(String, Graph)]()
		func replacing(_ typeIndex: Int, with type: TypeDeclaration) -> Graph {
			var mutated = graph
			mutated.types[typeIndex] = type
			return mutated
		}
		switch kind {
		case .wrapper:
			for (typeIndex, type) in graph.types.enumerated() {
				for (index, property) in type.properties.enumerated() where property.kind != .forwarded {
					// The macro instantiates only if available a property by value.
					for form in Form.allCases where form != property.form && !(property.kind == .instantiated && property.onlyIfAvailable && form != .value) {
						var mutated = type
						mutated.properties[index].form = form
						found.append(("wrapper \(type.name).\(property.label): \(property.typeSpelling) -> \(mutated.properties[index].typeSpelling)", replacing(typeIndex, with: mutated)))
					}
				}
			}
		case .onlyIfAvailable:
			for (typeIndex, type) in graph.types.enumerated() {
				for (index, property) in type.properties.enumerated() where property.kind == .received {
					var mutated = type
					mutated.properties[index].onlyIfAvailable.toggle()
					found.append(("only-if-available \(type.name).\(property.label): \(property.onlyIfAvailable ? "remove" : "add")", replacing(typeIndex, with: mutated)))
				}
			}
		case .rename:
			for (typeIndex, type) in graph.types.enumerated() {
				let labels = Set(type.properties.map(\.label))
				for (index, property) in type.properties.enumerated() where property.kind == .received {
					var mutated = type
					if let dependencyName = property.dependencyName {
						guard !labels.contains(dependencyName) else { continue }
						mutated.properties[index].label = dependencyName
						mutated.properties[index].dependencyName = nil
						found.append(("rename \(type.name).\(property.label) -> plain @Received \(dependencyName)", replacing(typeIndex, with: mutated)))
					} else {
						var suffix = 2
						while labels.contains("\(property.label)\(suffix)") {
							suffix += 1
						}
						mutated.properties[index].label = "\(property.label)\(suffix)"
						mutated.properties[index].dependencyName = property.label
						found.append(("rename \(type.name).\(property.label) -> fulfilledByDependencyNamed \"\(property.label)\" as \(property.label)\(suffix)", replacing(typeIndex, with: mutated)))
					}
				}
			}
		case .reorder:
			for (typeIndex, type) in graph.types.enumerated() where type.properties.count > 1 {
				for first in 0..<(type.properties.count - 1) {
					for second in (first + 1)..<type.properties.count {
						var mutated = type
						mutated.properties.swapAt(first, second)
						found.append(("reorder \(type.name): \(type.properties[first].label) <-> \(type.properties[second].label)", replacing(typeIndex, with: mutated)))
					}
				}
			}
		case .backEdge:
			var other = [(String, Graph)]()
			// A root receives nothing, which the macro checks.
			for (typeIndex, type) in graph.types.enumerated() where !type.isRoot {
				let labels = Set(type.properties.map(\.label))
				let ancestors = ancestorNames(of: type.name, in: graph)
				var seen = Set<String>()
				for declaring in graph.types where declaring.name != type.name {
					for property in declaring.properties where property.kind != .forwarded && !labels.contains(property.label) && graph.isVisible(from: type, to: property.typeName) {
						let received = Property(kind: .received, label: property.label, typeName: property.typeName, form: property.form, onlyIfAvailable: false, dependencyName: nil)
						guard seen.insert("\(received.label): \(received.typeSpelling)").inserted else { continue }
						var mutated = type
						mutated.properties.append(received)
						let isAncestor = ancestors.contains(declaring.name)
						let candidate = ("back-edge \(type.name) receives \(received.label): \(received.typeSpelling) (from \(isAncestor ? "ancestor" : "other") \(declaring.name))", replacing(typeIndex, with: mutated))
						if isAncestor {
							found += [candidate, candidate, candidate]
						} else {
							other.append(candidate)
						}
					}
				}
			}
			found += other
		case .shareLabel:
			var spellingsByLabel = [String: [(owner: String, spelling: String)]]()
			for type in graph.types {
				for property in type.properties {
					spellingsByLabel[property.label, default: []].append((type.name, property.typeSpelling))
				}
			}
			for (typeIndex, type) in graph.types.enumerated() {
				let labels = Set(type.properties.map(\.label))
				for (index, property) in type.properties.enumerated() {
					var sameType = [String]()
					var otherType = [String]()
					for label in spellingsByLabel.keys.sorted() where label != property.label && !labels.contains(label) {
						let users = (spellingsByLabel[label] ?? []).filter { $0.owner != type.name }
						guard !users.isEmpty else { continue }
						if users.contains(where: { $0.spelling == property.typeSpelling }) {
							sameType.append(label)
						} else {
							otherType.append(label)
						}
					}
					for label in sameType.isEmpty ? otherType : sameType {
						var mutated = type
						mutated.properties[index].label = label
						found.append(("share-label \(type.name).\(property.label) -> \(label) (\(sameType.isEmpty ? "kept" : "same") type)", replacing(typeIndex, with: mutated)))
					}
				}
			}
		case .publicMock:
			for (typeIndex, type) in graph.types.enumerated() {
				var mutated = type
				switch type.mockMode {
				case .publicMock:
					mutated.mockMode = .noMock
					found.append(("public-mock \(type.name): remove", replacing(typeIndex, with: mutated)))
				case .internalMock:
					mutated.mockMode = .publicMock
					found.append(("public-mock \(type.name): true -> .public", replacing(typeIndex, with: mutated)))
				case .noMock:
					mutated.mockMode = .publicMock
					found.append(("public-mock \(type.name): add", replacing(typeIndex, with: mutated)))
				}
			}
		case .instantiatedReceived:
			for (typeIndex, type) in graph.types.enumerated() {
				for (index, property) in type.properties.enumerated() where property.dependencyName == nil {
					var mutated = type
					switch property.kind {
					case .instantiated:
						// A root receives nothing, which the macro checks.
						guard !type.isRoot else { continue }
						mutated.properties[index].kind = .received
					case .received:
						// The macro instantiates only if available a property by value.
						guard !property.onlyIfAvailable || property.form == .value else { continue }
						mutated.properties[index].kind = .instantiated
					case .forwarded:
						continue
					}
					found.append(("instantiated-received \(type.name).\(property.label): \(property.kind) -> \(mutated.properties[index].kind)", replacing(typeIndex, with: mutated)))
				}
			}
		case .actor:
			for (typeIndex, type) in graph.types.enumerated() {
				var mutated = type
				mutated.isActor.toggle()
				found.append(("actor \(type.name): \(type.isActor ? "class" : "actor")", replacing(typeIndex, with: mutated)))
			}
		}
		return found
	}

	/// The types whose instantiated properties reach `name`, directly or through others.
	private static func ancestorNames(of name: String, in graph: Graph) -> Set<String> {
		var parentsByName = [String: [String]]()
		for type in graph.types {
			for property in type.properties where property.kind == .instantiated {
				parentsByName[property.typeName, default: []].append(type.name)
			}
		}
		var ancestors = Set<String>()
		var pending = [name]
		while let next = pending.popLast() {
			for parent in parentsByName[next] ?? [] where ancestors.insert(parent).inserted {
				pending.append(parent)
			}
		}
		ancestors.remove(name)
		return ancestors
	}

	// MARK: Rendering

	static func render(_ graph: Graph, seed: UInt64) -> GraphFuzzerFixture {
		let prefix = GraphFuzzerFixture.typeNamePrefix(forSeed: seed)
		let presentModules: Set<GraphFuzzerModule> = [.seamModule, .samePackageCaller]
		let files = graph.types.map { type in
			let header: String = if !graph.isSplit {
				""
			} else if type.isInSecondModule {
				GraphFuzzerModule.seamModule.fileHeader(omitsPackageName: false, presentModules: presentModules)
			} else {
				GraphFuzzerModule.samePackageCaller.fileHeader(omitsPackageName: false, presentModules: presentModules)
			}
			return header + declaration(of: type, prefix: prefix)
		}
		return GraphFuzzerFixture(seed: seed, swiftFileContent: files)
	}

	private static func declaration(of type: TypeDeclaration, prefix: String) -> String {
		var arguments = [String]()
		if type.isRoot {
			arguments.append("isRoot: true")
		}
		if type.isSeam {
			arguments.append("generateDependencyTree: true")
		}
		switch type.mockMode {
		case .noMock:
			break
		case .internalMock:
			arguments.append("generateMock: true")
		case .publicMock:
			arguments.append("generateMock: .public")
		}
		let attribute = arguments.isEmpty ? "@Instantiable" : "@Instantiable(\(arguments.joined(separator: ", ")))"
		let properties = type.properties.map { property(of: $0, prefix: prefix) }
		let parameters = properties.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		var lines = [attribute]
		lines.append(type.isActor ? "public actor \(prefix)\(type.name): Instantiable {" : "public final class \(prefix)\(type.name): Instantiable, @unchecked Sendable {")
		if properties.isEmpty {
			lines.append("\tpublic init() {}")
		} else {
			lines.append("\tpublic init(\(parameters)) {")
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
		return lines.joined(separator: "\n") + "\n"
	}

	private static func property(of property: Property, prefix: String) -> (attribute: String, label: String, type: String) {
		let base = property.form.spelling(of: prefix + property.typeName)
		let type = base + (property.onlyIfAvailable ? "?" : "")
		var arguments = [String]()
		if let dependencyName = property.dependencyName {
			arguments.append("fulfilledByDependencyNamed: \"\(dependencyName)\"")
			arguments.append("ofType: \(base).self")
		}
		if property.onlyIfAvailable {
			arguments.append("onlyIfAvailable: true")
		}
		let name = switch property.kind {
		case .instantiated:
			"@Instantiated"
		case .received:
			"@Received"
		case .forwarded:
			"@Forwarded"
		}
		return (arguments.isEmpty ? name : "\(name)(\(arguments.joined(separator: ", ")))", property.label, type)
	}

	// MARK: Seed graphs

	/// The graphs the draw mutates, in a fixed order: a graph a read review found that a mutation of it showed a defect in
	/// (`headP8`), two hand-written regression tests of a public mock and an actor's argument, and the small and crowded
	/// draw's graphs the tool accepts and every oracle passes in its oracle batch, read into this model.
	static let seedGraphs: [SeedGraph] = [
		SeedGraph(name: "read review head P8", graph: headP8),
		SeedGraph(name: "mock_compilesPublicMock_whenActorInItsTreeHasArgumentHoldingInstantiator", graph: publicMockAboveActor),
		SeedGraph(name: "mock_compilesPublicActorMock_whenActorsArgumentHoldsInstantiator", graph: publicActorMock),
	] + smallCrowdedSeeds.map { seed in
		SeedGraph(name: "small and crowded \(seed)", graph: graph(of: GraphFuzzerSmallCrowdedDraw.draw(seed: seed)))
	}

	/// The small and crowded draw's seeds in its oracle batch that pass every oracle today.
	static let smallCrowdedSeeds: [UInt64] = [5, 6, 9, 10, 19, 20, 22, 24, 25, 27, 28, 29, 30, 32, 35, 37, 41, 43, 44, 49, 50, 54, 57, 61, 63, 71, 74, 76, 77, 78, 79, 81, 84, 86]

	/// A public mock `S` builds the actor `T0` by value, whose argument `T2` builds `T4` through a `SendableInstantiator`, as
	/// `S` does beside it; `T4` builds a leaf `X`.
	static let headP8 = Graph(types: [
		TypeDeclaration(name: "T4", isRoot: false, isActor: false, isSeam: false, mockMode: .noMock, isInSecondModule: false, properties: [
			Property(kind: .instantiated, label: "t4", typeName: "X", form: .value, onlyIfAvailable: false, dependencyName: nil),
		]),
		TypeDeclaration(name: "X", isRoot: false, isActor: false, isSeam: false, mockMode: .noMock, isInSecondModule: false, properties: []),
		TypeDeclaration(name: "S", isRoot: false, isActor: false, isSeam: false, mockMode: .publicMock, isInSecondModule: false, properties: [
			Property(kind: .instantiated, label: "t0", typeName: "T0", form: .value, onlyIfAvailable: false, dependencyName: nil),
			Property(kind: .instantiated, label: "t4", typeName: "T4", form: .sendableInstantiator, onlyIfAvailable: false, dependencyName: nil),
		]),
		TypeDeclaration(name: "T0", isRoot: false, isActor: true, isSeam: false, mockMode: .noMock, isInSecondModule: false, properties: [
			Property(kind: .instantiated, label: "t2", typeName: "T2", form: .value, onlyIfAvailable: false, dependencyName: nil),
		]),
		TypeDeclaration(name: "T2", isRoot: false, isActor: false, isSeam: false, mockMode: .noMock, isInSecondModule: false, properties: [
			Property(kind: .instantiated, label: "t4", typeName: "T4", form: .sendableInstantiator, onlyIfAvailable: false, dependencyName: nil),
		]),
	])

	/// `SafeDIToolMockActorArgumentTests.mock_compilesPublicMock_whenActorInItsTreeHasArgumentHoldingInstantiator`'s graph.
	static let publicMockAboveActor = Graph(types: [
		TypeDeclaration(name: "Root", isRoot: false, isActor: false, isSeam: false, mockMode: .publicMock, isInSecondModule: false, properties: [
			Property(kind: .instantiated, label: "store", typeName: "Store", form: .value, onlyIfAvailable: false, dependencyName: nil),
		]),
	] + publicActorMock.types.map { type in
		var type = type
		type.mockMode = .noMock
		return type
	})

	/// `SafeDIToolMockActorArgumentTests.mock_compilesPublicActorMock_whenActorsArgumentHoldsInstantiator`'s graph.
	static let publicActorMock = Graph(types: [
		TypeDeclaration(name: "Store", isRoot: false, isActor: true, isSeam: false, mockMode: .publicMock, isInSecondModule: false, properties: [
			Property(kind: .instantiated, label: "worker", typeName: "Worker", form: .value, onlyIfAvailable: false, dependencyName: nil),
		]),
		TypeDeclaration(name: "Worker", isRoot: false, isActor: false, isSeam: false, mockMode: .noMock, isInSecondModule: false, properties: [
			Property(kind: .instantiated, label: "childBuilder", typeName: "Child", form: .instantiator, onlyIfAvailable: false, dependencyName: nil),
		]),
		TypeDeclaration(name: "Child", isRoot: false, isActor: false, isSeam: false, mockMode: .noMock, isInSecondModule: false, properties: []),
	])

	/// A small and crowded draw read into this model, which renders to the same text (`render(_:seed:)`).
	static func graph(of draw: GraphFuzzerSmallCrowdedDraw.Draw) -> Graph {
		Graph(types: draw.allTypeNames.map { typeName in
			let isSecondModuleType = typeName == GraphFuzzerSmallCrowdedDraw.secondModuleTypeName
			let mode = isSecondModuleType ? draw.secondModuleMode : nil
			let mockMode: MockMode = switch mode {
			case .publicMock:
				.publicMock
			case .seamWithMock:
				.internalMock
			case .seam:
				.noMock
			case nil:
				draw.mockedTypeNames.contains(typeName) ? .internalMock : .noMock
			}
			return TypeDeclaration(
				name: typeName,
				isRoot: typeName == GraphFuzzerSmallCrowdedDraw.rootTypeName,
				isActor: draw.actorTypeNames.contains(typeName),
				isSeam: mode == .seam || mode == .seamWithMock,
				mockMode: mockMode,
				isInSecondModule: draw.secondModuleTypeNames.contains(typeName),
				properties: (draw.edgesByTypeName[typeName] ?? []).map(property(of:)),
			)
		})
	}

	private static func property(of edge: GraphFuzzerSmallCrowdedDraw.Edge) -> Property {
		switch edge {
		case let .instantiated(form, label, type):
			Property(kind: .instantiated, label: label, typeName: type, form: form, onlyIfAvailable: false, dependencyName: nil)
		case let .received(form, label, type, dependencyName, wrapper):
			switch form {
			case .received:
				Property(kind: .received, label: label, typeName: type, form: .value, onlyIfAvailable: false, dependencyName: nil)
			case .onlyIfAvailable:
				Property(kind: .received, label: label, typeName: type, form: .value, onlyIfAvailable: true, dependencyName: nil)
			case .renamed:
				Property(kind: .received, label: label, typeName: type, form: .value, onlyIfAvailable: false, dependencyName: dependencyName)
			case .renamedOnlyIfAvailable:
				Property(kind: .received, label: label, typeName: type, form: .value, onlyIfAvailable: true, dependencyName: dependencyName)
			case .receivedWrapper:
				Property(kind: .received, label: label, typeName: type, form: wrapper ?? .value, onlyIfAvailable: false, dependencyName: nil)
			case .onlyIfAvailableWrapper:
				Property(kind: .received, label: label, typeName: type, form: wrapper ?? .value, onlyIfAvailable: true, dependencyName: nil)
			case .forwarded:
				Property(kind: .forwarded, label: label, typeName: type, form: .value, onlyIfAvailable: false, dependencyName: nil)
			}
		}
	}
}
