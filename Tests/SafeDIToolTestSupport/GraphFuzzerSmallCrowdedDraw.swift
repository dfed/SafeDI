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

/// The "small and crowded" draw: a graph of three to six types, `T0` its root, that share two or three labels, each
/// declared by one type, with a random form on every edge – instantiated by value, through an `Instantiator`, a
/// `LazilyInstantiated` or either one's `Sendable` form, or received plainly, only if available, renamed, renamed only if
/// available, as a wrapper, or forwarded – so that cycles are likely. `generateMock: true` goes on a random set of the
/// types, so a mock root can be any of them, and three graphs in five add `S`, a type in a second module
/// (`GraphFuzzerModule.seamModule`) that is a seam, a public mock, or a seam with a mock, together with one of the labels'
/// types now and then. Some types are actors, and one graph in ten receives a label now and then as another type than the
/// one that declares it.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. The fixture holds one file
/// per type, each named `S<seed>_<name>`; in a graph with a second module every file names its module and the app's
/// files import the second module, as the seam corpus's files do.
enum GraphFuzzerSmallCrowdedDraw {
	static let randomSeedMask: UInt64 = 0x736D_616C_6C43_726F

	/// The form of an `@Instantiated` property.
	enum InstantiatedForm: CaseIterable, Equatable {
		case value
		case instantiator
		case lazy
		case sendableInstantiator
		case sendableLazy

		func spelling(of type: String) -> String {
			switch self {
			case .value:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			case .lazy:
				"LazilyInstantiated<\(type)>"
			case .sendableInstantiator:
				"SendableInstantiator<\(type)>"
			case .sendableLazy:
				"SendableLazilyInstantiated<\(type)>"
			}
		}

		var isInstantiator: Bool {
			switch self {
			case .instantiator, .sendableInstantiator:
				true
			case .value, .lazy, .sendableLazy:
				false
			}
		}
	}

	/// The form of a property that reads a shared label.
	enum ReceivedForm: CaseIterable, Equatable {
		case received
		case onlyIfAvailable
		case renamed
		case renamedOnlyIfAvailable
		case receivedWrapper
		case onlyIfAvailableWrapper
		case forwarded
	}

	/// What the type in the second module is.
	enum SecondModuleMode: CaseIterable, Equatable {
		case seam
		case publicMock
		case seamWithMock
	}

	/// A property of a drawn type, naming the types it holds by their unprefixed names (`T1`, `S`).
	enum Edge: Equatable {
		case instantiated(form: InstantiatedForm, label: String, type: String)
		/// A read of `dependencyName`, a shared label, whose property is labeled `label` and holds `type`, wrapped in
		/// `wrapper` for the wrapper forms.
		case received(form: ReceivedForm, label: String, type: String, dependencyName: String, wrapper: InstantiatedForm?)

		var label: String {
			switch self {
			case let .instantiated(_, label, _), let .received(_, label, _, _, _):
				label
			}
		}

		var isForwarded: Bool {
			switch self {
			case let .received(form, _, _, _, _):
				form == .forwarded
			case .instantiated:
				false
			}
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// `T0` through `T<n - 1>`; `T0` is the root.
		let typeNames: [String]
		/// `v1` through `v<count>`.
		let labels: [String]
		/// The type that declares each label, in `labels`' order.
		let owners: [String]
		let drawsMistypedReceive: Bool
		let secondModuleMode: SecondModuleMode?
		/// The types declared in the second module, `S` among them.
		let secondModuleTypeNames: Set<String>
		let actorTypeNames: Set<String>
		let mockedTypeNames: Set<String>
		/// The label each type forwards, when it forwards one.
		let forwardedLabelByTypeName: [String: String]
		let edgesByTypeName: [String: [Edge]]

		var allTypeNames: [String] {
			secondModuleMode == nil ? typeNames : typeNames + [secondModuleTypeName]
		}

		func owner(of label: String) -> String {
			owners[labels.firstIndex(of: label) ?? 0]
		}
	}

	static let secondModuleTypeName = "S"
	static let rootTypeName = "T0"

	static func fixture(forSeed seed: UInt64) -> GraphFuzzerFixture {
		render(draw(seed: seed))
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let typeCount = random.integer(in: 3...6)
		let typeNames = (0..<typeCount).map { "T\($0)" }
		let nonRootTypeNames = Array(typeNames.dropFirst())
		let labelCount = random.integer(in: 2...3)
		let labels = (1...labelCount).map { "v\($0)" }
		// One type per label, never the root; with fewer types than labels, a type declares two.
		let owners: [String] = if nonRootTypeNames.count >= labelCount {
			sample(nonRootTypeNames, count: labelCount, using: &random)
		} else {
			(0..<labelCount).map { nonRootTypeNames[$0 % nonRootTypeNames.count] }
		}
		func owner(of label: String) -> String {
			owners[labels.firstIndex(of: label) ?? 0]
		}
		let drawsMistypedReceive = random.percentChance(10)
		let drawsSecondModule = random.percentChance(60)
		let secondModuleMode: SecondModuleMode? = drawsSecondModule ? random.element(of: SecondModuleMode.allCases) : nil
		// The second module holds `S` and, now and then, one label's type.
		var secondModuleTypeNames = Set<String>()
		if drawsSecondModule {
			secondModuleTypeNames.insert(secondModuleTypeName)
			if random.percentChance(40) {
				secondModuleTypeNames.insert(random.element(of: owners))
			}
		}
		var actorTypeNames = Set<String>()
		for typeName in nonRootTypeNames where random.percentChance(15) {
			actorTypeNames.insert(typeName)
		}
		var mockedTypeNames = Set<String>()
		for typeName in typeNames where random.percentChance(45) {
			mockedTypeNames.insert(typeName)
		}
		if mockedTypeNames.isEmpty {
			mockedTypeNames.insert(random.element(of: typeNames))
		}
		// A type that forwards a shared label is built only through an instantiator.
		var forwardedLabelByTypeName = [String: String]()
		for typeName in nonRootTypeNames where random.percentChance(20) {
			let candidates = labels.filter { owner(of: $0) != typeName }
			if !candidates.isEmpty {
				forwardedLabelByTypeName[typeName] = random.element(of: candidates)
			}
		}
		let allTypeNames = drawsSecondModule ? typeNames + [secondModuleTypeName] : typeNames
		let instantiableTypeNames = drawsSecondModule ? nonRootTypeNames + [secondModuleTypeName] : nonRootTypeNames
		// A type of the second module sees only the second module's types.
		func isVisible(from source: String, to target: String) -> Bool {
			!(secondModuleTypeNames.contains(source) && !secondModuleTypeNames.contains(target))
		}

		var edgesByTypeName = [String: [Edge]]()
		for typeName in allTypeNames {
			var usedLabels = Set<String>()
			var edges = [Edge]()
			for _ in 0..<random.integer(in: 1...3) {
				if random.percentChance(50) {
					// Instantiate another type.
					let otherTypeNames = instantiableTypeNames.filter { $0 != typeName }
					let target = random.element(of: otherTypeNames.isEmpty ? nonRootTypeNames : otherTypeNames)
					guard isVisible(from: typeName, to: target), target != typeName else { continue }
					var form = random.element(of: InstantiatedForm.allCases)
					if forwardedLabelByTypeName[target] != nil, !form.isInstantiator {
						form = random.element(of: [.instantiator, .sendableInstantiator])
					}
					// The label the target declares, if it declares one, and otherwise its own name.
					var dependencyName = labels.first { owner(of: $0) == target } ?? target.lowercased()
					if random.percentChance(30) {
						// A second instance, under another label.
						dependencyName += "X"
					}
					let label = dependencyName + (form.isInstantiator ? "Builder" : "")
					guard usedLabels.insert(label).inserted else { continue }
					edges.append(.instantiated(form: form, label: label, type: target))
				} else {
					// Read a shared label.
					let dependencyName = random.element(of: labels)
					var target = owner(of: dependencyName)
					guard isVisible(from: typeName, to: target), target != typeName, typeName != rootTypeName else { continue }
					if drawsMistypedReceive, random.percentChance(30) {
						let otherTypeNames = nonRootTypeNames.filter { $0 != target && $0 != typeName && isVisible(from: typeName, to: $0) }
						if !otherTypeNames.isEmpty {
							target = random.element(of: otherTypeNames)
						}
					}
					var form = random.element(of: ReceivedForm.allCases)
					if form == .forwarded, forwardedLabelByTypeName[typeName] != dependencyName {
						form = .received
					}
					let wrapper: InstantiatedForm?
					let label: String
					switch form {
					case .receivedWrapper, .onlyIfAvailableWrapper:
						let drawnWrapper = random.element(of: [InstantiatedForm.instantiator, .lazy])
						wrapper = drawnWrapper
						label = dependencyName + (drawnWrapper.isInstantiator ? "Builder" : "")
					case .renamed, .renamedOnlyIfAvailable:
						wrapper = nil
						label = dependencyName + "Alias"
					case .received, .onlyIfAvailable, .forwarded:
						wrapper = nil
						label = dependencyName
					}
					guard usedLabels.insert(label).inserted else { continue }
					edges.append(.received(form: form, label: label, type: target, dependencyName: dependencyName, wrapper: wrapper))
				}
			}
			if let forwardedLabel = forwardedLabelByTypeName[typeName], !edges.contains(where: \.isForwarded), !usedLabels.contains(forwardedLabel), isVisible(from: typeName, to: owner(of: forwardedLabel)) {
				edges.append(.received(form: .forwarded, label: forwardedLabel, type: owner(of: forwardedLabel), dependencyName: forwardedLabel, wrapper: nil))
			}
			edgesByTypeName[typeName] = edges
		}
		// The root declares most labels it does not declare already, so that most reads have a provider.
		let rootDeclaredLabels = labels.filter { _ in random.percentChance(75) }
		var rootEdges = edgesByTypeName[rootTypeName] ?? []
		for dependencyName in rootDeclaredLabels where !rootEdges.contains(where: { $0.label == dependencyName }) {
			let target = owner(of: dependencyName)
			guard isVisible(from: rootTypeName, to: target) else { continue }
			var form = random.element(of: [InstantiatedForm.value, .value, .lazy, .instantiator])
			if forwardedLabelByTypeName[target] != nil, form == .value || form == .lazy {
				form = .instantiator
			}
			let label = dependencyName + (form == .instantiator ? "Builder" : "")
			guard !rootEdges.contains(where: { $0.label == label }) else { continue }
			rootEdges.insert(.instantiated(form: form, label: label, type: target), at: random.integer(in: 0...rootEdges.count))
		}
		edgesByTypeName[rootTypeName] = rootEdges

		return Draw(
			seed: seed,
			typeNames: typeNames,
			labels: labels,
			owners: owners,
			drawsMistypedReceive: drawsMistypedReceive,
			secondModuleMode: secondModuleMode,
			secondModuleTypeNames: secondModuleTypeNames,
			actorTypeNames: actorTypeNames,
			mockedTypeNames: mockedTypeNames,
			forwardedLabelByTypeName: forwardedLabelByTypeName,
			edgesByTypeName: edgesByTypeName,
		)
	}

	/// `count` distinct elements of `elements`, in the order drawn.
	private static func sample(_ elements: [String], count: Int, using random: inout GraphFuzzerRandomNumberGenerator) -> [String] {
		var pool = elements
		for index in 0..<count {
			pool.swapAt(index, random.integer(in: index...(pool.count - 1)))
		}
		return Array(pool.prefix(count))
	}

	static func render(_ draw: Draw) -> GraphFuzzerFixture {
		let prefix = GraphFuzzerFixture.typeNamePrefix(forSeed: draw.seed)
		let isSplit = draw.secondModuleMode != nil
		let presentModules: Set<GraphFuzzerModule> = [.seamModule, .samePackageCaller]
		var files = [String]()
		for typeName in draw.allTypeNames {
			let header: String = if !isSplit {
				""
			} else if draw.secondModuleTypeNames.contains(typeName) {
				GraphFuzzerModule.seamModule.fileHeader(omitsPackageName: false, presentModules: presentModules)
			} else {
				GraphFuzzerModule.samePackageCaller.fileHeader(omitsPackageName: false, presentModules: presentModules)
			}
			files.append(header + declaration(of: typeName, in: draw, prefix: prefix))
		}
		return GraphFuzzerFixture(seed: draw.seed, swiftFileContent: files)
	}

	private static func declaration(of typeName: String, in draw: Draw, prefix: String) -> String {
		var arguments = [String]()
		if typeName == rootTypeName {
			arguments.append("isRoot: true")
		}
		if typeName == secondModuleTypeName, let mode = draw.secondModuleMode {
			switch mode {
			case .seam:
				arguments.append("generateDependencyTree: true")
			case .publicMock:
				arguments.append("generateMock: .public")
			case .seamWithMock:
				arguments.append("generateDependencyTree: true")
				arguments.append("generateMock: true")
			}
		} else if draw.mockedTypeNames.contains(typeName) {
			arguments.append("generateMock: true")
		}
		let attribute = arguments.isEmpty ? "@Instantiable" : "@Instantiable(\(arguments.joined(separator: ", ")))"
		let properties = (draw.edgesByTypeName[typeName] ?? []).map { property(of: $0, prefix: prefix) }
		let parameters = properties.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		let isActor = draw.actorTypeNames.contains(typeName)
		var lines = [attribute]
		lines.append(isActor ? "public actor \(prefix)\(typeName): Instantiable {" : "public final class \(prefix)\(typeName): Instantiable, @unchecked Sendable {")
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

	private static func property(of edge: Edge, prefix: String) -> (attribute: String, label: String, type: String) {
		switch edge {
		case let .instantiated(form, label, type):
			return ("@Instantiated", label, form.spelling(of: prefix + type))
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
			case .forwarded:
				return ("@Forwarded", label, type)
			}
		}
	}
}
