/// What the manual promises about an app: a received property is the nearest declaration of its label and type above it.
final class Rules {
	struct Property {
		let kind: Program.Property.Kind
		let label: String
		/// The label and type under which types beneath receive it.
		let key: String
		/// The label and type it's received by, which a rename makes another than `key`.
		let from: String
		let isBuilder: Bool
		let isLazy: Bool
		/// The wrappers around the type. A property that receives only what is available gets nothing from a declaration in another form.
		let form: String
		/// The same of the declaration a renamed property asks for.
		let fromForm: String
		let onlyIfAvailable: Bool
		let isOptional: Bool
		/// The types that can be built for it.
		let targets: [Nominal]
		/// The type of what a builder is opened with, for an erased one.
		let forwarded: TypeUse?
		let core: Nominal?
	}

	final class Kind {
		let nominal: Nominal
		let source: Program.Instantiable
		var properties: [Property] = []
		init(nominal: Nominal, source: Program.Instantiable) {
			self.nominal = nominal
			self.source = source
		}
	}

	let program: Program
	private let isBesideAnother: Bool
	private(set) var kinds: [ObjectIdentifier: Kind] = [:]
	private var fulfillers: [String: [Nominal]] = [:]
	/// For each key, every type a builder or lazy value under it can make.
	private(set) var targetsByKey: [String: [Nominal]] = [:]
	private var blockedByKey: [String: Set<String>] = [:]
	private var optionallyReached: [ObjectIdentifier: [String]] = [:]
	private var reached: [ObjectIdentifier: [String]] = [:]

	/// - Parameter isBesideAnother: Whether two versions' values are compared, so that a name no type has only leaves the property without a type to be made.
	init(_ program: Program, isBesideAnother: Bool = false) throws {
		self.isBesideAnother = isBesideAnother
		self.program = program
		for instantiable in program.instantiables {
			let nominal = instantiable.nominal
			fulfillers[nominal.qualifiedName, default: []].append(nominal)
			for type in instantiable.additionalTypes {
				fulfillers[try normal(type, instantiable.context).core, default: []].append(nominal)
			}
		}
		for instantiable in program.instantiables {
			let kind = kinds[ObjectIdentifier(instantiable.nominal)] ?? Kind(nominal: instantiable.nominal, source: instantiable)
			kinds[ObjectIdentifier(instantiable.nominal)] = kind
			for property in instantiable.properties + instantiable.receivesUnseen {
				kind.properties.append(try rule(property, instantiable.context))
			}
		}
		for kind in kinds.values {
			for property in kind.properties where property.kind == .instantiated {
				for target in property.targets where !(targetsByKey[property.key, default: []].contains { $0 === target }) {
					targetsByKey[property.key, default: []].append(target)
				}
			}
		}
	}

	/// The types that can stand behind a property. A received one holds what its declaration can.
	func targets(of property: Property) -> [Nominal] {
		if property.kind == .received {
			return targetsByKey[property.from] ?? property.targets
		}
		return property.targets.isEmpty ? targetsByKey[property.key] ?? [] : property.targets
	}

	struct Normal { var core: String, form = "", isBuilder = false, isLazy = false, isOptional = false, forwarded: TypeUse? = nil, nominal: Nominal? = nil }

	/// A type without what doesn't tell declarations apart: optionals, `any`, builders and lazy values around it.
	func normal(_ type: TypeExpression, _ context: TypeContext) throws -> Normal {
		var use = TypeUse(expression: type, context: context), result = Normal(core: "")
		var outermost = true
		for _ in 0..<50 {
			switch use.expression {
			case let .optional(wrapped):
				if outermost {
					result.isOptional = true
				} else {
					result.form += "?"
				}
				use = use.with(wrapped)
				continue
			case .named:
				switch try program.resolve(use.expression, use.context, use.bindings) {
				case let .nominal(nominal, types, _)?:
					// The app's own spelling: a typealias isn't the type for SafeDI.
					if case let .named(path) = use.expression {
						result.form += path.last?.name ?? ""
					}
					result.core = nominal.qualifiedName + (types.isEmpty ? "" : "<" + (try types.map { try normal($0.expression, $0.context).core }.joined(separator: ", ")) + ">")
					result.nominal = nominal
					return result
				case let .outside(name, types, place)? where Program.wrappers.contains(name):
					result.form += name + " "
					guard let last = types.last else { result.core = name; return result }
					if name.contains("Instantiator") {
						result.isBuilder = true
						if name.contains("Erased"), let first = types.first {
							result.forwarded = TypeUse(expression: first, context: place)
						}
					} else {
						result.isLazy = true
					}
					outermost = false
					use = TypeUse(expression: last, context: place)
					continue
				case let .outside(name, types, place)?:
					result.core = name + (types.isEmpty ? "" : "<" + (try types.map { try normal($0, place).core }.joined(separator: ", ")) + ">")
					return result
				case let .use(next)?:
					if case let .named(path) = use.expression {
						result.form += path.last?.name ?? ""
					}
					use = next
					continue
				case nil:
					result.core = use.expression.text
					return result
				}
			case let .function(parameters, returned):
				result.core = "(" + (try parameters.map { try normal($0, use.context).core }.joined(separator: ", ")) + ") -> " + (try normal(returned, use.context).core)
				return result
			case .tuple, .collection, .unknown:
				result.core = use.expression.text
				return result
			}
		}
		throw NotRead("type \(type.text) without an end")
	}

	private func rule(_ property: Program.Property, _ context: TypeContext) throws -> Property {
		var normal = try normal(property.type, context)
		if property.isSendableClosure {
			normal.form += "@Sendable "
		}
		let key = property.label + "|" + (normal.isBuilder ? "b" : "") + normal.core
		var from = key, fromForm = normal.form
		if let renamed = property.renamedFrom {
			var source = try self.normal(renamed.type, context)
			if property.receivesSendableClosure {
				source.form += "@Sendable "
			}
			from = renamed.label + "|" + (source.isBuilder ? "b" : "") + source.core
			fromForm = source.form
		}
		// `Title<Int>` is built by whatever builds `Title`.
		var targets = fulfillers[normal.core] ?? normal.nominal.flatMap { fulfillers[$0.qualifiedName] } ?? []
		if let name = property.fulfilledByType {
			let parts = name.prefix { $0 != "<" }.split(separator: ".").map { (name: String($0), arguments: [TypeExpression]()) }
			if case let .nominal(nominal, _, _)? = try program.resolve(.named(parts), context) {
				// It may name a protocol that a type fulfills.
				targets = nominal.isInstantiable ? [nominal] : fulfillers[nominal.qualifiedName] ?? [nominal]
			} else if !isBesideAnother {
				throw NotRead("fulfilledByType \(name)")
			}
		}
		return Property(kind: property.kind, label: property.label, key: key, from: from, isBuilder: normal.isBuilder, isLazy: normal.isLazy, form: normal.form, fromForm: fromForm, onlyIfAvailable: property.onlyIfAvailable, isOptional: normal.isOptional, targets: targets, forwarded: normal.forwarded, core: normal.nominal)
	}

	/// The properties of a type that can't be made before one of its properties is, by key: they or what's beneath them receive it.
	func blocked(_ kind: Kind, by key: String) -> Set<String> {
		let name = "\(kind.nominal.qualifiedName) \(key)"
		if let known = blockedByKey[name] {
			return known
		}
		var found: Set<String> = [key], grows = true
		while grows {
			grows = false
			for property in kind.properties where property.kind == .instantiated && !found.contains(property.key) {
				if !found.isDisjoint(with: reach(property.targets)) {
					found.insert(property.key); grows = true
				}
			}
		}
		found.remove(key)
		blockedByKey[name] = found
		return found
	}

	func kind(_ nominal: Nominal) -> Kind? {
		kinds[ObjectIdentifier(nominal)]
	}

	/// The keys that a type or any type beneath it receives from above the type, sorted.
	func reach(_ nominals: [Nominal]) -> [String] {
		if reached.isEmpty {
			workOutReach()
		}
		if nominals.count == 1 {
			return reached[ObjectIdentifier(nominals[0])] ?? []
		}
		return nominals.reduce(into: Set<String>()) { $0.formUnion(reached[ObjectIdentifier($1)] ?? []) }.sorted()
	}

	/// The keys that a type or any type beneath it receives only if they're available. Whether that is so depends on every declaration above, also on
	/// those behind a nearer one in another form.
	func optionalReach(_ nominals: [Nominal]) -> [String] {
		var seen: Set<ObjectIdentifier> = [], pending = nominals, keys: Set<String> = []
		if nominals.count == 1, let known = optionallyReached[ObjectIdentifier(nominals[0])] {
			return known
		}
		while let nominal = pending.popLast() {
			guard seen.insert(ObjectIdentifier(nominal)).inserted, let kind = kind(nominal) else { continue }
			for property in kind.properties {
				if property.kind == .received, property.onlyIfAvailable {
					keys.insert(property.from)
				}
				if property.kind == .instantiated {
					pending += property.targets
				}
			}
		}
		let result = keys.sorted()
		if nominals.count == 1 {
			optionallyReached[ObjectIdentifier(nominals[0])] = result
		}
		return result
	}

	private func workOutReach() {
		var needs: [ObjectIdentifier: Set<String>] = [:], users: [ObjectIdentifier: Set<ObjectIdentifier>] = [:], pending = Set(kinds.keys)
		for (identifier, kind) in kinds {
			needs[identifier] = Set(kind.properties.filter { $0.kind == .received }.map(\.from))
			for property in kind.properties where property.kind == .instantiated {
				for target in property.targets {
					users[ObjectIdentifier(target), default: []].insert(identifier)
				}
			}
		}
		while let identifier = pending.popFirst() {
			guard let kind = kinds[identifier] else { continue }
			let stored = Set(kind.nominal.stored.map(\.name))
			let declared = kind.properties.filter { stored.contains($0.label) && ($0.kind != .received || $0.key != $0.from) }
			var found = needs[identifier] ?? []
			for property in kind.properties where property.kind == .instantiated {
				var beneath = property.targets.reduce(into: Set<String>()) { $0.formUnion(needs[ObjectIdentifier($1)] ?? []) }
				// While a value is being built, what stands beneath it gets an earlier one of its name.
				for other in declared where property.isBuilder || (other.key != property.key && other.from != property.key) {
					beneath.remove(other.key)
				}
				found.formUnion(beneath)
			}
			if found != needs[identifier] {
				needs[identifier] = found
				pending.formUnion(users[identifier] ?? [])
			}
		}
		reached = needs.mapValues { $0.sorted() }
	}
}
