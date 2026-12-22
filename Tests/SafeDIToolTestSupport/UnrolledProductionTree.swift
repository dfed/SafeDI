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

import Foundation

/// A production app written as one line per type, the fixture it stands for, and the tree the Manual says its root
/// builds, written out place by place.
///
/// A line reads `Name = property; property`, with `Sendable ` before the name of a type that is `Sendable`, and the
/// first line is the root. A property reads `+ label: Type` when the type instantiates it, `- label: Type` when it
/// receives it and `> label: Type` when it is forwarded, with `?` after the sign for one that is only if available. A
/// property that spells a protocol names the type that fulfills it: `+ label: any Shape = Circle`. `- label: Type from
/// other: Type` renames, and may keep the label. A property of type `AnyShape` holds a wrapper around an `any Shape`,
/// which the property that instantiates it, and each rename of this type, makes around what it reads.
///
/// The written-out tree shares no code with the generator and holds no function that two places call: each place builds
/// its own type with the values in reach there, and each builder's closure holds the whole tree beneath it, down to
/// `depth` calls. What a place reads is the nearest declaration above it, or `nil` where a receive only if available
/// finds none. A builder read again beneath itself is written out again, which no reader can tell from the same builder.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
struct UnrolledProductionTree {
	struct Property: Equatable {
		indirect enum Source: Equatable {
			case instantiated
			case received
			case forwarded
			/// A receive of `Property`, which declares it again under this property's label and type.
			case renamed(Property)
		}

		enum Form: Equatable { case value, lazy, builder }

		let source: Source
		let onlyIfAvailable: Bool
		let label: String
		/// The type as written, without the `?` of a property only if available.
		let spelledType: String
		/// The type of the instance the property holds or builds.
		let instanceType: String
		/// The type a receive looks for: `spelledType` without a lazily instantiated wrapper around it or a `?` after it.
		let readType: String
		let form: Form
		/// The protocol a property that spells `any Shape` or `AnyShape` holds a value of.
		let heldProtocol: String?
		/// Whether the property's instance is a wrapper around the instance of `instanceType`.
		let isWrapper: Bool

		var declaration: String {
			let renamed: Property? = if case let .renamed(renamed) = source {
				renamed
			} else {
				nil
			}
			let arguments = [
				source == .instantiated && heldProtocol != nil ? #"fulfilledByType: "\#(instanceType)""# : nil,
				renamed.map { #"fulfilledByDependencyNamed: "\#($0.label)", ofType: \#($0.spelledType.replacing("any ", with: "")).self"# },
				isWrapper && (source == .instantiated || renamed != nil) ? "erasedToConcreteExistential: true" : nil,
				onlyIfAvailable ? "onlyIfAvailable: true" : nil,
			].compactMap(\.self)
			let attribute = switch source {
			case .instantiated: "@Instantiated"
			case .received, .renamed: "@Received"
			case .forwarded: "@Forwarded"
			}
			return "\(attribute)\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))") let \(label): \(declaredType)"
		}

		/// What a receive looks for: a declaration of the same label and the same type. An instance and its lazily
		/// instantiated wrapper are one dependency, which a receive reads in the form it spells (`isRead(by:)`).
		var dependency: String {
			"\(label): \(readType)"
		}

		/// Whether `receive`, of the same `dependency`, reads this declaration: an instance is read from a declaration of the
		/// instance or of a wrapper, and a wrapper only from one of the same wrapper.
		func isRead(by receive: Property) -> Bool {
			receive.form == .value || spelledType == receive.spelledType
		}

		/// The type of the wrapper an `isWrapper` property holds.
		var wrapperType: String {
			form == .builder ? instanceType : readType
		}

		var declaredType: String {
			guard onlyIfAvailable else { return spelledType }
			return spelledType.hasPrefix("any ") ? "(\(spelledType))?" : "\(spelledType)?"
		}
	}

	struct Declaration {
		let name: String
		let isSendable: Bool
		let properties: [Property]

		/// Whether `property` renames what `properties` instantiate or are handed. One that keeps the label it renames never
		/// does: it is the type's one declaration of the label.
		func declaresWhatIsRenamed(by property: Property) -> Bool {
			guard case let .renamed(renamed) = property.source, renamed.label != property.label else { return false }
			return properties.contains { ($0.source == .instantiated || $0.source == .forwarded) && $0.dependency == renamed.dependency }
		}

		/// What the type itself reads from above it, by its receives and its renames.
		func readFromAbove(requiredOnly: Bool) -> Set<String> {
			Set(properties.filter { !(requiredOnly && $0.onlyIfAvailable) }.compactMap { property in
				switch property.source {
				case .received: property.dependency
				case let .renamed(renamed): declaresWhatIsRenamed(by: property) ? nil : renamed.dependency
				case .instantiated, .forwarded: nil
				}
			})
		}
	}

	/// - Parameters:
	///   - name: Prefixes every type, so that several apps compile together.
	///   - reversesProperties: Whether each type declares its properties in the opposite order.
	///   - depth: How many calls of builders in a row the tree is written out for, and walked.
	init(_ name: String, _ lines: String, reversesProperties: Bool = false, depth: Int = 3) {
		self.name = name
		self.depth = depth
		let written = lines.split(separator: "\n").map { line -> (name: String, isSendable: Bool, properties: [Substring]) in
			let halves = line.split(separator: "=", maxSplits: 1)
			let words = halves[0].split(separator: " ")
			return (
				name: String(words.last!),
				isSendable: words.count > 1,
				properties: halves.count > 1 ? halves[1].split(separator: ";") : [],
			)
		}
		let protocols = Set(lines.matches(of: #/any (\w+)|\bAny([A-Z]\w*)/#).compactMap { ($0.output.1 ?? $0.output.2).map(String.init) })
		let wrappers = Set(protocols.map { "Any\($0)" })
		let names = protocols.union(wrappers).union(written.map(\.name))
		func qualified(_ type: String) -> String {
			type.replacing(#/\w+/#) { word in
				names.contains(String(word.output)) || word.output.hasPrefix("Plain") ? "\(name)\(word.output)" : String(word.output)
			}
		}
		declarations = written.map { type in
			let properties = type.properties.map { text -> Property in
				let halves = text.split(separator: "=").map { $0.trimmingCharacters(in: .whitespaces) }
				let sign = halves[0].prefix { $0 != " " }
				let spellings = halves[0].dropFirst(sign.count).split(separator: " from ")
				func property(_ spelling: Substring, source: Property.Source) -> Property {
					let labelAndType = spelling.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
					let spelled = labelAndType[1]
					let inner = spelled.firstMatch(of: #/^\w+<(.+)>$/#).map { String($0.output.1) } ?? (spelled.hasSuffix("?") ? String(spelled.dropLast()) : spelled)
					let form = spelled.contains("LazilyInstantiated<") ? Property.Form.lazy : spelled.contains("Instantiator<") ? .builder : .value
					return Property(
						source: source,
						onlyIfAvailable: sign.hasSuffix("?"),
						label: labelAndType[0],
						spelledType: qualified(spelled),
						instanceType: qualified(halves.count > 1 ? halves[1] : inner),
						readType: qualified(form == .builder ? spelled : inner),
						form: form,
						heldProtocol: inner.firstMatch(of: #/^(?:any |Any)(\w+)$/#).map { qualified(String($0.output.1)) },
						isWrapper: wrappers.contains(inner),
					)
				}
				let source: Property.Source = if spellings.count > 1 {
					.renamed(property(spellings[1], source: .received))
				} else {
					sign.hasPrefix("+") ? .instantiated : sign.hasPrefix("-") ? .received : .forwarded
				}
				return property(spellings[0], source: source)
			}
			return Declaration(name: "\(name)\(type.name)", isSendable: type.isSendable, properties: reversesProperties ? properties.reversed() : properties)
		}
		declarationsByName = Dictionary(uniqueKeysWithValues: declarations.map { ($0.name, $0) })
	}

	let name: String
	let depth: Int
	let declarations: [Declaration]

	private let declarationsByName: [String: Declaration]

	// MARK: The fixture

	/// The types, the protocols and the plain values they name, and the counter their creation stamps come from.
	var fixture: String {
		let properties = declarations.flatMap(\.properties)
		let spelledProtocols = properties.filter { declarationsByName[$0.instanceType] != nil }.reduce(into: [String: [String]]()) { result, property in
			guard let heldProtocol = property.heldProtocol, !result[property.instanceType, default: []].contains(heldProtocol) else { return }
			result[property.instanceType, default: []].append(heldProtocol)
		}
		let plainTypes = Set(properties.flatMap { $0.spelledType.matches(of: #/\w*Plain\w*/#).map { String($0.output) } }).sorted()
		let types = declarations.enumerated().map { index, declaration -> String in
			let protocols = spelledProtocols[declaration.name] ?? []
			let arguments = [
				index == 0 ? "isRoot: true" : nil,
				protocols.isEmpty ? nil : "fulfillingAdditionalTypes: [\(protocols.map { "\($0).self" }.joined(separator: ", "))]",
			].compactMap(\.self)
			let conformances = ["Instantiable"] + protocols + (declaration.isSendable ? ["Sendable"] : [])
			return """
			@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
			public final class \(declaration.name): \(conformances.joined(separator: ", ")) {
			    public init(\(declaration.properties.map { "\($0.label): \($0.declaredType)" }.joined(separator: ", "))) {
			\(declaration.properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(declaration.properties.map { "    \($0.declaration)\n" }.joined())    \(DifferentialValueCreationStamp.property(counterNamed: "\(name)Counter"))
			}
			"""
		}
		let values = plainTypes.map { "public struct \($0): Sendable {\n    public init(number: Int) { self.number = number }\n    public let number: Int\n}" }
		let protocols = spelledProtocols.sorted { $0.key < $1.key }.flatMap { type, names in
			names.map { "public protocol \($0): \(declarationsByName[type]!.isSendable ? "Sendable" : "AnyObject") {}" }
		}
		let wrappers = wrappersByName.map { wrapper, heldProtocol in
			"public final class \(wrapper): \(heldProtocol) {\n    public init(_ wrapped: any \(heldProtocol)) { self.wrapped = wrapped }\n    public let wrapped: any \(heldProtocol)\n}"
		}
		return (types + protocols + wrappers + values).joined(separator: "\n\n")
	}

	/// Each wrapper a property spells and the protocol of the value it holds, sorted by name.
	private var wrappersByName: [(key: String, value: String)] {
		declarations.flatMap(\.properties).reduce(into: [String: String]()) { result, property in
			guard property.isWrapper, let heldProtocol = property.heldProtocol else { return }
			result[property.wrapperType] = heldProtocol
		}.sorted { $0.key < $1.key }
	}

	// MARK: The tree

	/// The name of the function that builds the root by hand.
	var expectedRoot: String {
		"expected\(declarations[0].name)()"
	}

	/// The expression whose value two trees agree on when every place holds the same instances, reached by the same calls:
	/// a line for each place, with its path, its type and how many instances of the app were made up to it, from the root on.
	func walk(_ root: String) -> String {
		"\(name)Walk().lines(\(root))"
	}

	/// The tree by hand, the walk, and the counter, in a file the tool does not read.
	var handBuiltTree: String {
		var writer = Writer(tree: self)
		let body = writer.instance(of: declarations[0], above: nil, depth: 0)
		return """
		\(DifferentialValueCreationStamp.counterDeclaration(named: "\(name)Counter"))

		func \(expectedRoot) -> \(declarations[0].name) {
		    \(body)
		}

		\(walkDeclaration)
		"""
	}

	/// What each type reads from above it: what it or a type beneath it receives and nothing between declares. Where
	/// `requiredOnly`, receives only if available are left out.
	private func dependenciesReadFromAbove(requiredOnly: Bool) -> [String: Set<String>] {
		var result = [String: Set<String>]()
		var changed = true
		while changed {
			changed = false
			for declaration in declarations {
				let beneath = declaration.properties.filter { $0.source == .instantiated }.reduce(into: Set<String>()) { $0.formUnion(result[$1.instanceType, default: []]) }
				let dependencies = beneath
					.subtracting(declaration.properties.filter { $0.source != .received }.map(\.dependency))
					.union(declaration.readFromAbove(requiredOnly: requiredOnly))
				if dependencies != result[declaration.name] {
					result[declaration.name] = dependencies
					changed = true
				}
			}
		}
		return result
	}

	/// The receives of an instance, not of its wrapper, that nothing beneath `declaration` answers: its own as declared, then
	/// those of each type it instantiates, as declared. A type is visited again where it can now reach a value that no
	/// earlier visit could and that is not found yet: one that a type declaring it again hid on the way there before.
	private func instancesReadFromAbove(by declaration: Declaration) -> [Property] {
		let readFromAbove = dependenciesReadFromAbove(requiredOnly: false)
		var found = Set<String>()
		var reachableAtEarlierVisits = [String: Set<String>]()
		var ordered = [Property]()
		func visit(_ type: Declaration, _ reachable: Set<String>) {
			let reachable = reachable.intersection(readFromAbove[type.name, default: []])
			if let earlier = reachableAtEarlierVisits[type.name] {
				guard !reachable.subtracting(found).isSubset(of: earlier) else { return }
			}
			reachableAtEarlierVisits[type.name, default: []].formUnion(reachable)
			for property in type.properties where property.source == .received && property.form == .value && reachable.contains(property.dependency) && found.insert(property.dependency).inserted {
				ordered.append(property)
			}
			for property in type.properties where property.source == .instantiated {
				guard let instantiated = declarationsByName[property.instanceType] else { continue }
				visit(instantiated, reachable.subtracting(type.properties.filter { $0.source != .received }.map(\.dependency)))
			}
		}
		visit(declaration, readFromAbove[declaration.name, default: []])
		return ordered
	}

	/// `declaration`'s instances, wrappers and renames in the order a person builds them: as declared, but each after those
	/// it reads, itself or through a builder declared beside it. Of some that wait for each other, the last one declared that
	/// requires none of the rest goes first.
	private func creationOrder(of declaration: Declaration) -> [Property] {
		let created = declaration.properties.filter { $0.source != .received && $0.source != .forwarded }
		let builders = Dictionary(uniqueKeysWithValues: created.filter { $0.source == .instantiated && $0.form == .builder }.map { ($0.dependency, $0) })
		func siblingsRead(by property: Property, following next: (String) -> Property?, from readFromAbove: [String: Set<String>]) -> Set<String> {
			var dependencies = Set<String>()
			var pending = [property]
			while let property = pending.popLast() {
				let read: Set<String> = if case let .renamed(renamed) = property.source {
					declaration.declaresWhatIsRenamed(by: property) ? [renamed.dependency] : []
				} else {
					readFromAbove[property.instanceType, default: []]
				}
				for dependency in read where dependencies.insert(dependency).inserted {
					pending += [next(dependency)].compactMap(\.self)
				}
			}
			return dependencies
		}
		let read = dependenciesReadFromAbove(requiredOnly: false)
		let required = dependenciesReadFromAbove(requiredOnly: true)
		let siblings = Dictionary(uniqueKeysWithValues: created.map { ($0.dependency, $0) })
		var remaining = created.filter { builders[$0.dependency] == nil }
		var ordered = [Property]()
		while !remaining.isEmpty {
			let waiting = Set(remaining.map(\.dependency))
			func waits(_ property: Property, by readFromAbove: [String: Set<String>]) -> Bool {
				!siblingsRead(by: property, following: { builders[$0] }, from: readFromAbove)
					.subtracting([property.dependency]).isDisjoint(with: waiting)
			}
			/// Every sibling still to build that `property` waits for, through the others.
			func reached(from property: Property) -> Set<String> {
				siblingsRead(by: property, following: { waiting.contains($0) || builders[$0] != nil ? siblings[$0] : nil }, from: read)
					.intersection(waiting)
			}
			let next = remaining.firstIndex { !waits($0, by: read) } ?? remaining.lastIndex { property in
				!waits(property, by: required) && reached(from: property).allSatisfy { other in
					reached(from: remaining.first { $0.dependency == other }!).contains(property.dependency)
				}
			}
			ordered.append(remaining.remove(at: next ?? 0))
		}
		return ordered
	}

	/// What one place declares: the variables bound so far, and its builders, which are written out where they are read.
	private final class Scope {
		init(above: Scope?) {
			self.above = above
		}

		let above: Scope?
		var variables = [String: (name: String, property: Property)]()
		var builders = [String: Property]()
		/// The instances the place declares, built or not: one that is not built yet hides what is declared above it.
		var instances = [String: Property]()

		/// The nearest scope that declares what `receive` reads, this one or one above it.
		func nearest(readBy receive: Property) -> Scope? {
			let dependency = receive.dependency
			let declared = instances[dependency] ?? variables[dependency]?.property ?? builders[dependency]
			return declared?.isRead(by: receive) == true ? self : above?.nearest(readBy: receive)
		}
	}

	private struct Writer {
		let tree: UnrolledProductionTree
		private var variableCount = 0

		init(tree: UnrolledProductionTree) {
			self.tree = tree
		}

		private mutating func variable(for label: String) -> String {
			variableCount += 1
			return "\(label.filter { $0 != "`" })_\(variableCount)"
		}

		/// An expression that builds `declaration` beneath `above`, `forwarded` holding the variables of what it is handed.
		mutating func instance(of declaration: Declaration, above: Scope?, forwarded: [String: (name: String, property: Property)] = [:], depth: Int) -> String {
			let scope = Scope(above: above)
			scope.variables = forwarded
			for builder in declaration.properties where builder.source == .instantiated && builder.form == .builder {
				scope.builders[builder.dependency] = builder
			}
			var statements = [String]()
			let instances = tree.creationOrder(of: declaration)
			scope.instances = Dictionary(uniqueKeysWithValues: instances.map { ($0.dependency, $0) })
			for property in instances {
				let variable = variable(for: property.label)
				if case let .renamed(renamed) = property.source {
					let owner = declaration.declaresWhatIsRenamed(by: property) ? scope : above ?? Scope(above: nil)
					statements.append("let \(variable)_read: \(renamed.declaredType) = \(value(of: renamed, in: owner, depth: depth))")
					let wrapped = property.onlyIfAvailable ? "\(variable)_read.map { \(property.wrapperType)($0) }" : "\(property.wrapperType)(\(variable)_read)"
					statements.append("let \(variable): \(property.declaredType) = \(property.isWrapper ? wrapped : "\(variable)_read")")
					scope.variables[property.dependency] = (variable, property)
					continue
				}
				guard let child = tree.declarationsByName[property.instanceType] else {
					// Instantiated only if available, and nothing fulfills it.
					continue
				}
				let built = instance(of: child, above: scope, depth: depth)
				let value = property.isWrapper ? "\(property.wrapperType)(\(built))" : built
				statements.append("let \(variable): \(property.spelledType) = \(property.form == .lazy ? ".init { \(value) }" : value)")
				scope.variables[property.dependency] = (variable, property)
			}
			let arguments = declaration.properties.map { "\($0.label): \(value(of: $0, in: scope, depth: depth))" }
			return "{ () -> \(declaration.name) in \((statements + ["return \(declaration.name)(\(arguments.joined(separator: ", ")))"]).joined(separator: "; ")) }()"
		}

		private mutating func value(of property: Property, in scope: Scope, depth: Int) -> String {
			let unavailable = property.onlyIfAvailable ? "nil" : #"fatalError("nothing provides \#(property.label)")"#
			guard let owner = scope.nearest(readBy: property) else { return unavailable }
			if let variable = owner.variables[property.dependency] {
				return switch (variable.property.form, property.form) {
				case (.lazy, .value): "\(variable.name)\(variable.property.onlyIfAvailable ? "?" : "").instance"
				case (.value, .lazy): "\(property.spelledType) { \(variable.name) }"
				case (.lazy, .lazy), (.value, .value), (.builder, _), (_, .builder): variable.name
				}
			} else if let builder = owner.builders[property.dependency] {
				let type = tree.declarationsByName[builder.instanceType]!
				let (instances, scope) = instancesTakenOutOfWrappers(for: builder, of: type, in: owner)
				let value = builderValue(builder, of: type, in: scope, depth: depth)
				return instances.isEmpty ? value : "{ () -> \(builder.spelledType) in \(instances.joined(separator: "; ")); return \(value) }()"
			} else {
				return unavailable
			}
		}

		private mutating func builderValue(_ builder: Property, of type: Declaration, in scope: Scope, depth: Int) -> String {
			let parameters = type.properties.filter { $0.source == .forwarded }
			guard depth < tree.depth else {
				return "\(builder.spelledType) { \(parameters.isEmpty ? "" : "_ in ")fatalError() }"
			}
			let forwarded = Dictionary(uniqueKeysWithValues: parameters.map { ($0.dependency, (name: variable(for: $0.label), property: $0)) })
			let names = parameters.map { forwarded[$0.dependency]!.name }.joined(separator: ", ")
			return "\(builder.spelledType) { \(parameters.isEmpty ? "" : "\(names) in ")\(instance(of: type, above: scope, forwarded: forwarded, depth: depth + 1)) }"
		}

		/// A `@Sendable` closure cannot capture a plain lazily instantiated wrapper, so each instance that `builder`, one of
		/// `owner`’s, reads out of one beneath it is read before the closure: what the type it builds receives, in the order it
		/// declares it, then what each type that type instantiates receives, and so on down.
		private mutating func instancesTakenOutOfWrappers(for builder: Property, of type: Declaration, in owner: Scope) -> (statements: [String], scope: Scope) {
			guard builder.spelledType.hasPrefix("Sendable") else { return ([], owner) }
			let scope = Scope(above: owner)
			var statements = [String]()
			for receive in tree.instancesReadFromAbove(by: type) {
				guard let variable = owner.nearest(readBy: receive)?.variables[receive.dependency],
				      variable.property.form == .lazy, !variable.property.spelledType.hasPrefix("Sendable")
				else { continue }
				let name = self.variable(for: receive.label)
				statements.append("let \(name) = \(variable.name)\(variable.property.onlyIfAvailable ? "?" : "").instance")
				scope.variables[receive.dependency] = (name, receive)
			}
			return (statements, scope)
		}
	}

	// MARK: The walk

	/// A type with a function for each type, which lists what an instance holds and calls every builder in turn.
	private var walkDeclaration: String {
		let functions = declarations.map { declaration -> String in
			// Builders last, once the walk has met the instances it hands them.
			let properties = declaration.properties.filter { $0.form != .builder } + declaration.properties.filter { $0.form == .builder }
			let lines = properties.compactMap { property -> String? in
				let path = "path + \".\(property.label.filter { $0 != "`" })\""
				guard let type = declarationsByName[property.instanceType] else {
					return property.source == .instantiated ? nil : "lines.append(\(path) + \" \\(String(describing: value.\(property.label)))\")"
				}
				let visit = switch property.form {
				case .value: "visit(held\(property.isWrapper ? "" : " as! \(type.name)"), \(path), depth)"
				case .lazy: "visit(held.instance\(property.isWrapper ? "" : " as! \(type.name)"), \(path), depth)"
				case .builder:
					"if depth < \(depth), \(Self.arguments(of: type).condition) { visit(held.instantiate(\(Self.arguments(of: type).list)) as! \(type.name), \(path) + \"()\", depth + 1) }"
				}
				let held = "let held: \(property.spelledType) = value.\(property.label)"
				guard property.onlyIfAvailable else { return "do { \(held); \(visit) }" }
				return "if let held: \(property.spelledType) = value.\(property.label) { \(visit) } else { lines.append(\(path) + \" nil\") }"
			}
			return """
			    func visit(_ value: \(declaration.name), _ path: String, _ depth: Int) {
			        lines.append("\\(path) \(declaration.name)#\\(value.\(DifferentialValueCreationStamp.label) - stampBefore)")
			        first\(declaration.name) = first\(declaration.name) ?? value
			        guard path.count < 400 else { return }
			\(lines.map { "        \($0)\n" }.joined())    }
			"""
		}
		let holders = Dictionary(grouping: declarations.flatMap(\.properties).filter(\.isWrapper), by: \.wrapperType)
		let wrapperFunctions = holders.keys.sorted().map { wrapper in
			"""
			    func visit(_ value: \(wrapper), _ path: String, _ depth: Int) {
			        lines.append("\\(path) wraps")
			        if let inner = value.wrapped as? \(wrapper) { visit(inner, path, depth) }
			\(Set(holders[wrapper]!.map(\.instanceType)).sorted().map { "        if let inner = value.wrapped as? \($0) { visit(inner, path, depth) }\n" }.joined())    }
			"""
		}
		return """
		public final class \(name)Walk {
		    var lines = [String]()
		    var count = 0
		    var stampBefore = 0
		\(declarations.map { "    var first\($0.name): \($0.name)?\n" }.joined())
		    func next() -> Int { count += 1; return count }

		    func lines(_ root: @autoclosure () -> \(declarations[0].name)) -> [String] {
		        stampBefore = \(name)Counter.next()
		        visit(root(), "root", 0)
		        return lines
		    }

		\((functions + wrapperFunctions).joined(separator: "\n\n"))
		}
		"""
	}

	/// The values the walk hands to a builder of `type`: new ones, or the instance of the type it met first.
	private static func arguments(of type: Declaration) -> (condition: String, list: String) {
		let forwarded = type.properties.filter { $0.source == .forwarded }
		let values = forwarded.map { property -> (condition: String?, value: String) in
			switch property.spelledType {
			case "String", "String?": (nil, #""\(next())""#)
			case "[String]": (nil, #"["\(next())"]"#)
			case "Int": (nil, "next()")
			case let type where type.contains("Plain"): (nil, "\(type)(number: next())")
			case let type:
				(
					"let argument\(property.instanceType) = first\(property.instanceType)",
					property.isWrapper ? "\(type)(argument\(property.instanceType))" : "argument\(property.instanceType)",
				)
			}
		}
		let conditions = values.compactMap(\.condition)
		let list = zip(forwarded, values).map { forwarded.count > 1 ? "\($0.label): \($1.value)" : $1.value }.joined(separator: ", ")
		return (conditions.isEmpty ? "true" : conditions.joined(separator: ", "), forwarded.count > 1 ? "(\(list))" : list)
	}
}
