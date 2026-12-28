import Foundation

/// What a reading of one app found.
public struct Reading {
	public enum Verdict: String { case right = "RIGHT", wrong = "WRONG", window = "WINDOW", crash = "CRASH", cut = "CUT", notRead = "NOT-READ", notCompared = "NOT-COMPARED", noRoot = "NO-ROOT" }
	public var verdict = Verdict.right
	/// Each kind of finding with how often it was seen, and the shortest way to the first.
	public var counts: [String: Int] = [:]
	public var first: [String: String] = [:]
	/// Every finding with its place, up to 500 of them.
	public var all: Set<String> = []
	/// One finding, taken apart: what a type gets at a place and what stands nearest above it.
	public struct Finding: Codable, Hashable {
		public var what: String, type: String, property: String, way: String
		/// How many objects of the type stand on the way there, this one included.
		public var round: Int
		public var found: String, expected: String
	}

	/// The same findings as `all`, up to 200 of them.
	public var findings: [Finding] = []
	/// Places whose value the walk couldn't look into, though SafeDI builds it.
	public var closed: Set<String> = []
	public var reason = ""
	public var states = 0
	/// Every place was followed until nothing new could come.
	public var isWhole = false
	public var deepest = 0
	public var steps = 0
	/// Types that SafeDI builds in this app and that the walk never came by.
	public var unreached: [String] = []
	/// Received properties the walk came by but couldn't compare.
	public var uncompared: Set<String> = []
	/// What a generated initializer takes and doesn't use. What stands there may be lost on its way, or nothing beneath may ask for it.
	public var unused: [String] = []
	/// Statements of the app's own initializers that were passed over, because they set nothing and use something unknown.
	public var passedOver: Set<String> = []
	public init() {}

	init(unreadable error: any Error) {
		verdict = .notRead
		reason = "\(error)"
	}
}

/// The declarations above a place, which types beneath it can receive.
final class Surroundings {
	struct Entry {
		let value: Value
		/// Where the value was declared: what a builder opens is built there.
		let home: Surroundings
		/// It stands further out than a declaration of the same label that is just being built.
		var isFurther = false
		var aliasOf: String?
		var isForeign = false
		var form = ""
		/// It needs, itself or beneath it, the property that is just being built, so it may not be there yet.
		var isBlocked = false
	}

	let identifier: Int
	var entries: [String: Entry]
	/// The forms in which something above has a value of the key.
	func forms(_ key: String) -> [String] {
		var forms: Set<String> = [], place: Surroundings? = self
		while let here = place {
			if let entry = here.entries[key], !entry.value.isNone {
				forms.insert(entry.form)
			}
			place = here.outer
		}
		return forms.sorted()
	}

	let outer: Surroundings?
	var way: Walk.Way?
	/// The type of the object that these surroundings belong to.
	var nominal: Nominal?
	/// The type whose properties these are.
	var kind: Rules.Kind?
	init(identifier: Int, entries: [String: Entry], outer: Surroundings?) {
		self.identifier = identifier
		self.entries = entries
		self.outer = outer
	}
}

/// Opens every builder and lazy value of an app until nothing new can be reached, and compares each received value with the nearest declaration above it.
///
/// Two places of the walk are the same when their closures run the same code over the same pattern of shared objects. A loop therefore ends by itself once
/// a round looks like an earlier one, however deep the rounds have to go before they do.
final class Walk {
	private struct Edge {
		var number = 0
		let property: Rules.Property
		let value: Value
		let home: Surroundings
		let way: Way
	}

	/// The way to a place, kept as a chain so that long ones cost nothing.
	final class Way {
		let step: String, before: Way?, length: Int
		init(_ step: String, _ before: Way?) {
			self.step = step
			self.before = before
			length = (before?.length ?? -1) + 1
		}

		var text: String {
			var steps: [String] = [], place: Way? = self
			while let way = place {
				steps.append(way.step); place = way.before
			}
			return steps.reversed().joined(separator: ".")
		}
	}

	private let program: Program
	private let rules: Rules
	private let interpreter: Interpreter
	private var reading = Reading()
	private var queue: [Edge] = []
	private var seen: Set<Fingerprint> = []
	/// The builders that stand in the queue or have been opened. Whoever only holds one of them doesn’t look into it again: what comes of it is found where it’s opened.
	private var opened: Set<Int> = []
	private var met: Set<ObjectIdentifier> = []
	private let stateLimit: Int
	private let findingsLimit = 1_000_000
	/// In a mock, what it hands to several types without any of them declaring it: the first one to receive it says which value it is.
	private var promoted: [String: Surroundings.Entry] = [:]
	private var isMock = false
	private var outermost: Surroundings?
	/// The module of the mock that is read.
	private var outermostModule: Module?
	/// Three times the longest way among 150,000 apps read.
	private static let longestWay = 1_000
	/// The entries of `safeDIOverrides` that a test sets, and what was seen at each place then.
	fileprivate var overriding: Set<String>?
	fileprivate var states = [OpenedState()], target: [Int: Int] = [:]
	private var stateOf: [Fingerprint: Int] = [:], state = 0, edges = 0, stateWay: Way?
	fileprivate var traits: [String: String] = [:]
	private lazy var entriesHeld = EntriesHeld(interpreter)
	/// Values that builders were opened with.
	private var forwarded: Set<Int> = []
	private var handedOn: [Int: [Value]] = [:]
	private static let places = ProcessInfo.processInfo.environment["PLACES"] != nil
	private var handed: [(String, Value)] = []
	private static let unmerged = ProcessInfo.processInfo.environment["UNMERGED"].flatMap(Int.init)
	private var unmergedLength = 0, opening = 0

	convenience init(_ program: Program, stateLimit: Int) throws {
		try self.init(program, Rules(program), Interpreter(program), stateLimit: stateLimit)
	}

	init(_ program: Program, _ rules: Rules, _ interpreter: Interpreter, stateLimit: Int) {
		self.program = program
		self.stateLimit = stateLimit
		self.rules = rules
		self.interpreter = interpreter
	}

	/// A mock that SafeDI wrote, to be read from its own type on.
	struct Mock {
		let nominal: Nominal, code: Code
		var name: String {
			nominal.qualifiedName + "." + code.name
		}
	}

	static func mocks(of program: Program) -> [Mock] {
		var seen: Set<ObjectIdentifier> = []
		return program.instantiables.map(\.nominal).filter { seen.insert(ObjectIdentifier($0)).inserted }.flatMap { nominal in
			nominal.staticFunctions.keys.sorted().flatMap { nominal.staticFunctions[$0] ?? [] }.filter { code in
				guard code.isGenerated, let returned = code.returnType, case let .nominal(made, _, _)? = try? program.resolve(returned, code.context) else { return false }
				return made === nominal && code.name.lowercased().contains("mock") && !code.parameters.contains { $0.name == "safeDIBuilder" }
			}.map { Mock(nominal: nominal, code: $0) }
		}
	}

	func read(_ mock: Mock? = nil, passing: Parameter? = nil) -> Reading {
		do {
			if let mock {
				try follow(mock, passing)
			} else {
				try follow()
			}
		} catch let error as NotRead {
			reading.verdict = .notRead
			reading.reason = error.description
		} catch let error as Crash {
			reading.verdict = .crash
			reading.reason = error.description
		} catch {
			reading.verdict = .notRead
			reading.reason = "\(error)"
		}
		reading.steps = interpreter.steps
		reading.passedOver = interpreter.passedOver
		reading.states = seenBefore + seen.count
		reading.unused = program.instantiables.map(\.nominal).flatMap { nominal in nominal.unusedParameters.map { "\(nominal.name).\($0)" } }.sorted()
		reading.unreached = rules.kinds.values.filter { !met.contains(ObjectIdentifier($0.nominal)) }.map(\.nominal.name).sorted()
		// A wrong value found before the reader had to stop is wrong all the same.
		if ["OLDER", "NIL", "EXTRA", "SHARED", "SAME-TWICE", "IGNORED"].contains(where: { reading.counts[$0] != nil }) {
			reading.verdict = .wrong
		} else if reading.verdict == .right || reading.verdict == .cut, reading.counts["WINDOW"] != nil {
			reading.verdict = .window
		} else if reading.verdict == .right, !reading.uncompared.isEmpty {
			reading.verdict = .notCompared
			reading.reason = "can't compare " + reading.uncompared.sorted().prefix(3).joined(separator: ", ")
		}
		return reading
	}

	private func found(_ what: String, _ way: Way, _ detail: String, in above: Surroundings? = nil, found value: String = "", expected: String = "") {
		if reading.findings.count < 200, let dot = detail.firstIndex(of: "."), above != nil {
			let type = String(detail[..<dot]), property = String(detail[detail.index(after: dot)...].prefix { $0 != "," })
			var round = 1, place = above
			while let here = place {
				if here.nominal?.name == type {
					round += 1
				}
				place = here.outer
			}
			reading.findings.append(.init(what: what, type: type, property: property, way: way.text, round: round, found: value, expected: expected))
		}
		reading.counts[what, default: 0] += 1
		if reading.all.count < 20_000 {
			reading.all.insert("\(what) \(detail) at \(way.text)")
		}
		if reading.first[what] == nil {
			reading.first[what] = "\(detail) at \(way.text)"
		}
	}

	/// Where a value comes from: the place above that declares it.
	private func origin(_ value: Value, _ key: String, _ above: Surroundings?) -> String {
		if value.isNone {
			return "nil"
		}
		var entry = above?.entries[key], isNearest = true
		while let here = entry {
			if !here.value.isNone {
				if (try? same(value, here.value)) == true || isOneBuilder(value, here.value) {
					return (isNearest ? "the nearest one: " : "") + place(here, key)
				}
				isNearest = false
			}
			entry = here.home.outer?.entries[key]
		}
		return "one that nothing above declares"
	}

	private func isOneBuilder(_ one: Value, _ other: Value) -> Bool {
		if case let .builder(one) = one, case let .builder(other) = other {
			one.closure === other.closure
		} else {
			false
		}
	}

	private func place(_ entry: Surroundings.Entry, _ key: String) -> String {
		let label = key.prefix { $0 != "|" }
		return entry.isForeign ? (entry.home.way.map { "\($0.text).\(label), forwarded" } ?? "\(label) handed in from outside") : "\(entry.home.way?.text ?? "?").\(label)"
	}

	private func count(_ what: String) {
		reading.counts[what, default: 0] += 1
	}

	private var isWrongEnough: Bool {
		["OLDER", "NIL", "EXTRA", "SHARED", "SAME-TWICE"].contains { reading.counts[$0, default: 0] >= findingsLimit }
	}

	private func follow() throws {
		let own = program.instantiables.filter(\.isRoot)
		let last = program.modules.last
		// Libraries alone: the last one's screens, or everyone's where the last one has none.
		let screens = program.instantiables.filter(\.generatesTree), top = screens.filter { $0.nominal.module === last }
		let roots = own.isEmpty ? (top.isEmpty ? screens : top) : own
		var walked = 0
		// Then the screens that none of these opens: their code is part of the app too, and "right" has to speak for it.
		for (index, root) in (roots + screens).enumerated() {
			guard index < roots.count || !met.contains(ObjectIdentifier(root.nominal)) else { continue }
			// What a caller may leave out is handed in first and left out then: both have to be right.
			for leavesOut in [false, true] {
				seenBefore += seen.count
				seen = []
				offered = []
				var given: [String: (value: Value, form: String)] = [:], hasOptional = false
				guard let value = try interpreter.root(root.nominal, { parameter, code in
					guard var type = parameter.type else { throw NotRead("a root's parameter without a type") }
					if parameter.isAutoclosure, case let .function(_, returned) = type {
						type = returned
					}
					let use = TypeUse(expression: type, context: code.context), optional = try self.optionalCores(type, code.context)
					if !optional.isEmpty || self.isOptional(type) {
						hasOptional = true
					}
					if !leavesOut {
						self.offered.formUnion(optional)
					}
					let value = try self.madeUp(use, parameter.name, leavesOut: leavesOut)
					// A library's screen gets from an app above it what its types receive and it doesn't declare.
					let label = (parameter.label ?? parameter.name).withoutPrefix("__safeDI_")
					let normal = try self.rules.normal(type, code.context)
					given[label + "|" + (normal.isBuilder ? "b" : "") + normal.core] = (value, normal.form)
					return value
				}) else { break }
				if leavesOut, !hasOptional {
					break
				}
				walked += 1
				guard let object = object(value) else { break }
				let nothing = Surroundings(identifier: interpreter.next(), entries: [:], outer: nil)
				for (key, value) in given {
					nothing.entries[key] = .init(value: value.value, home: nothing, isForeign: true, form: value.form)
				}
				try enter(object, nothing, Way(root.nominal.name + (leavesOut ? "(nil)" : ""), nil), isRoot: true)
				if try !openAll() {
					return
				}
			}
		}
		if walked == 0 {
			reading.verdict = .noRoot
		} else {
			reading.isWhole = !isWrongEnough
		}
	}

	/// The types of what the root's caller hands in for places that no type of the app or its libraries can fill.
	private var offered: Set<String> = []
	/// The states of the roots before this one.
	private var seenBefore = 0

	/// The types of the optional values that a carrier, a list of builders or a closure gives.
	private func optionalCores(_ type: TypeExpression, _ context: TypeContext) throws -> [String] {
		if case let .function(_, returned) = type {
			return isOptional(returned) ? [try rules.normal(returned, context).core] : []
		}
		guard case let .named(path) = type.withoutOptional, path.last?.name.hasPrefix("__safeDI_") ?? false else { return [] }
		return try path.flatMap(\.arguments).flatMap { argument in
			let deeper = try optionalCores(argument, context)
			return isOptional(argument) && deeper.isEmpty ? [try rules.normal(argument, context).core] : deeper
		}
	}

	private func isOptional(_ type: TypeExpression) -> Bool {
		switch type {
		case .optional: true
		case let .tuple(elements): elements.count == 1 && isOptional(elements[0].type)
		case .named, .function, .collection, .unknown: false
		}
	}

	/// What a test passes to the mock for a parameter that it could leave out: every type that receives it with no nearer declaration has to get that very value.
	private var passed: (value: Value, key: String, form: String)?
	/// The forms in which the mock takes that label and type by other parameters: who asks for one of them isn't given what is passed.
	private var otherForms: Set<String> = []
	/// The same for a parameter that no type receives, such as a default of the mocked type's own or a library's open place: its value, or one that it makes, has to arrive somewhere.
	private var hasLoosePassed = false
	/// What the walk made at one call of a closure that a library takes from its app.
	private var madeOutside: Set<Int> = []
	/// The object and property that declare such a value, once the walk has met it there.
	private var tokenOwners: [Int: String] = [:]
	private var loosePassed: Set<Int> = []
	private var isMakingPassed = false

	/// The label and type under which types receive what stands for the parameter. Two parameters of one label are told apart by their types' names behind it.
	private func received(_ parameter: Parameter, _ type: TypeExpression, _ context: TypeContext) throws -> (key: String, form: String)? {
		let normal = try rules.normal(type, context)
		// What only optional readers ask for is never a parameter that has to be passed: that one fills a library's place of the same label.
		let asked = Set(rules.kinds.values.flatMap { $0.properties.filter { $0.kind == .received && (parameter.initial != nil || !$0.onlyIfAvailable) }.map(\.from) })
		var label = parameter.name
		while true {
			let key = label + "|" + (normal.isBuilder ? "b" : "") + normal.core
			if asked.contains(key) {
				return (key, normal.form)
			}
			guard let cut = label.lastIndex(of: "_"), cut > label.startIndex else { return nil }
			label = String(label[..<cut])
		}
	}

	private func identifiers(_ value: Value) -> [Int] {
		switch value {
		case let .token(token): [token.identifier] + (token.source.map { identifiers(.token($0)) } ?? [])
		case let .closure(closure): [closure.identifier]
		case let .lazy(lazy): [lazy.identifier, lazy.closure.identifier]
		case let .builder(builder): [builder.identifier, builder.closure.identifier]
		default: []
		}
	}

	private func follow(_ mock: Mock, _ passing: Parameter?) throws {
		isMock = true
		outermostModule = mock.nominal.module
		let nothing = Surroundings(identifier: interpreter.next(), entries: [:], outer: nil)
		outermost = nothing
		// `Root.mock(engine: Engine())` makes a new one each time the mock asks, so one that stands in two places or openings shows.
		let value = try interpreter.mock(mock.code, of: mock.nominal, everyTime: { parameter, value in
			guard passing == nil, case let .token(first) = value else { return nil }
			return {
				let made = self.interpreter.token(parameter.name, madeFrom: first)
				if case let .token(token) = made {
					self.madeOutside.insert(token.identifier)
				}
				return made
			}
		}) { parameter, code in
			if let overriding, parameter.name == "safeDIOverrides", !overriding.isEmpty, let type = parameter.type {
				return try self.overrides(TypeUse(expression: type, context: code.context), "", overriding)
			}
			let isPassed = parameter.name == passing?.name
			guard parameter.initial == nil || isPassed else { return nil }
			guard var type = parameter.type else { throw NotRead("a mock's parameter without a type") }
			if parameter.isAutoclosure, case let .function(_, returned) = type {
				type = returned
			}
			// Two parameters of one name are told apart by a suffix, so a name alone doesn't say which types get the value: the first one to receive it does.
			let value = try self.madeUp(TypeUse(expression: type, context: code.context), parameter.name)
			self.handed.append((parameter.name, value))
			if isPassed {
				let asked = try self.received(parameter, type, code.context)
				// Where a required parameter shares its label and type with another, one of them can be a type's own value, so it only has to arrive somewhere.
				let isShared = try parameter.initial == nil && asked != nil && mock.code.parameters.contains { other in
					guard other.name != parameter.name, var type = other.type else { return false }
					if other.isAutoclosure, case let .function(_, returned) = type {
						type = returned
					}
					return try self.received(other, type, code.context)?.key == asked?.key
				}
				if let asked, !isShared {
					self.passed = (value, asked.key, asked.form)
					for other in mock.code.parameters where other.name != parameter.name {
						guard var type = other.type else { continue }
						if other.isAutoclosure, case let .function(_, returned) = type {
							type = returned
						}
						if let another = try self.received(other, type, code.context), another.key == asked.key, another.form != asked.form {
							self.otherForms.insert(another.form)
						}
					}
					nothing.entries[asked.key] = .init(value: value, home: nothing, isForeign: true, form: asked.form)
				} else {
					self.hasLoosePassed = true
					// An initializer that doesn't keep what it is given has been given it all the same.
					self.interpreter.watch = { value in
						self.noteArrival(of: value)
					}
					let use = TypeUse(expression: type, context: code.context), name = parameter.name
					if case let .token(token) = value {
						if case let .function(_, returned) = type.withoutOptional {
							let identifier = self.interpreter.next()
							// Who keeps the closure itself has been given it, called or not.
							self.loosePassed.insert(identifier)
							return .closure(Closure(identifier: identifier, body: .inventing(name) {
								let made = try self.madeUp(use.with(returned), name)
								if case let .token(token) = made {
									self.loosePassed.insert(token.identifier)
								}
								return made
							}, returnType: use.with(returned)))
						}
						self.loosePassed.insert(token.identifier)
						return value
					}
					self.isMakingPassed = true
					defer { self.isMakingPassed = false }
					let made = try self.madeUp(use, name)
					self.loosePassed.formUnion(self.identifiers(made))
					return made
				}
			}
			return value
		}
		guard let object = object(value) else { throw NotRead("a mock that gives something else") }
		try enter(object, nothing, Way(mock.name, nil), isRoot: true)
		if try openAll() {
			reading.isWhole = !isWrongEnough
		}
		if hasLoosePassed, reading.counts["arrived"] == nil, reading.isWhole, let passing {
			found("IGNORED", Way(mock.name, nil), "\(mock.nominal.name).\(passing.name)", in: nothing, found: "nothing that the test passes", expected: "it or what it makes, somewhere")
		}
	}

	private func enqueue(_ edge: Edge) {
		if edge.property.isBuilder, case let .builder(builder) = edge.value {
			opened.insert(builder.identifier)
		}
		append(edge, named: nil)
	}

	private func append(_ edge: Edge, named name: String?) {
		var edge = edge
		if overriding != nil {
			edges += 1
			edge.number = edges
			var step = name ?? relative(edge.way)
			while states[state].next[step] != nil {
				step += "'"
			}
			states[state].next[step] = edges
		}
		queue.append(edge)
	}

	/// Opens what stands in the queue and what comes by that; false where there was no end.
	private func openAll() throws -> Bool {
		var index = 0
		while index < queue.count, !isWrongEnough {
			let edge = queue[index]
			index += 1
			if let limit = Self.unmerged {
				if edge.way.length > unmergedLength {
					reading.deepest = unmergedLength
					unmergedLength = edge.way.length
				}
				opening += 1
				guard opening <= limit else { return true }
				try open(edge)
				if index > 4_096 {
					queue.removeFirst(index); index = 0
				}
				continue
			}
			if overriding != nil {
				let print = try fingerprint(edge)
				if let known = stateOf[print] {
					target[edge.number] = known; continue
				}
				state = states.count
				stateOf[print] = state
				target[edge.number] = state
				states.append(OpenedState())
				stateWay = edge.way
				seenBefore += 1
				if seenBefore > stateLimit {
					reading.verdict = .cut
					reading.reason = "more than \(stateLimit) states"
					return false
				}
			} else {
				guard try seen.insert(fingerprint(edge)).inserted else {
					claimBeneath(edge); continue
				}
			}
			if seenBefore + seen.count > stateLimit {
				reading.verdict = .cut
				reading.reason = "more than \(stateLimit) states"
				return false
			}
			reading.deepest = max(reading.deepest, edge.way.length)
			// Values that hold the last round's value inside them never repeat.
			guard edge.way.length <= Self.longestWay else { throw NotRead("a way of more than \(Self.longestWay) steps") }
			try open(edge)
			// Once more: what the first opening left behind may change the second.
			if edge.property.isBuilder {
				append(edge, named: "again")
			}
			if index > 4_096 {
				queue.removeFirst(index); index = 0
			}
		}
		queue = []
		if Self.unmerged != nil {
			reading.deepest = 100_000
		}
		return true
	}

	// MARK: Overrides

	private func relative(_ way: Way) -> String {
		var steps: [String] = [], place: Way? = way
		while let here = place, here !== stateWay {
			steps.append(here.step); place = here.before
		}
		return steps.reversed().joined(separator: ".")
	}

	private func record(_ object: Object, _ kind: Rules.Kind, _ values: [String: Value], _ above: Surroundings, _ way: Way) {
		let place = relative(way)
		for property in kind.properties {
			let name = place + "|" + object.nominal.name + "." + property.label
			traits[object.nominal.name + "." + property.label] = "\(property.kind)" + (property.onlyIfAvailable ? " only if available" : "")
			// What a type makes only if it can, and can't, is handed in from above like a received value.
			let isHandedIn = property.kind == .received || (property.kind == .instantiated && property.onlyIfAvailable && (property.targets.isEmpty || values[property.label].map(isSet) == true))
			var text = values[property.label].map { describe($0, isHandedIn ? property : nil, above) } ?? "?"
			if property.kind == .instantiated, !property.isBuilder, let value = values[property.label] {
				let owner: String? = if case let .lazy(lazy) = value {
					lazy.owner
				} else {
					self.object(value)?.owner
				}
				if let owner, owner != "\(object.nominal.name).\(property.label) #\(object.identifier)" {
					text += " shared"
				}
			}
			states[state].seen[name] = (object.setBy.map { "[in " + $0 + "] " } ?? "") + text
		}
		// What the type keeps beside its dependencies: a test can set a value with a default in the initializer too.
		for (label, value) in object.fields where !label.hasPrefix("__safeDI_") && !kind.properties.contains(where: { $0.label == label }) {
			let name = place + "|" + object.nominal.name + "." + label
			traits[object.nominal.name + "." + label] = "its own"
			states[state].seen[name] = describe(value, nil, above)
		}
	}

	private func isSet(_ value: Value) -> Bool {
		if case let .object(object) = value {
			object.setBy != nil
		} else {
			false
		}
	}

	private func describe(_ value: Value, _ property: Rules.Property?, _ above: Surroundings) -> String {
		var text = switch value {
		case .none: "nil"
		case let .token(token): token.name + (handedOn[token.identifier].map { "(" + $0.map { describeHanded($0, above) }.sorted().joined(separator: ", ") + ")" } ?? "")
		// An erased builder gives a wrapper; what a test set is the object inside.
		case let .object(outer): outer.setBy ?? object(value)?.setBy ?? "object"
		case let .builder(builder): switch builder.closure.body {
			case let .inventing(name, _), let .overriding(name, _): "builder " + name
			case let .madeUp(.token(token)): "builder " + token.name
			case .code, .expression, .reference, .initializer, .madeUp, .opening: "builder"
			}
		// Whether something has read it already depends on the order of the walk; what it holds is told where it's opened.
		case .lazy: "lazy"
		case let .integer(number): "\(number)"
		case let .string(string): string
		case let .boolean(value): "\(value)"
		case let .closure(closure): switch closure.body {
			case let .inventing(name, _), let .overriding(name, _): "closure " + name
			case let .madeUp(.token(token)): "closure " + token.name
			case .code, .expression, .reference, .initializer, .madeUp, .opening: "closure"
			}
		case .void, .number, .tuple, .array, .metatype, .wrapperType, .enumeration: "value"
		}
		if let property, !value.isNone {
			text += " " + relation(value, property.from, above)
		}
		return text
	}

	private func relation(_ value: Value, _ key: String, _ above: Surroundings) -> String {
		var entry = above.entries[key] ?? promoted[key], isNearest = true
		if entry == nil {
			return "from the mock"
		}
		while let here = entry {
			if !here.value.isNone {
				if (try? same(value, here.value)) == true || isOneBuilder(value, here.value) {
					return isNearest ? "nearest" : "older"
				}
				isNearest = false
			}
			entry = here.home.outer?.entries[key]
		}
		return "other"
	}

	private func describeHanded(_ value: Value, _ above: Surroundings) -> String {
		if case let .object(object) = value {
			for key in above.entries.keys.sorted() where (try? same(value, above.entries[key]!.value)) == true {
				return object.nominal.name + "=" + key
			}
			return object.nominal.name
		}
		return describe(value, nil, above)
	}

	/// The initializer SafeDI writes for `SafeDIOverrides` or a type's configuration in it.
	private func configuration(_ type: TypeUse) throws -> (Nominal, Code)? {
		let whole = try program.expanded(type)
		guard case let .nominal(nominal, _, _)? = try program.resolve(whole.expression.withoutOptional, whole.context, whole.bindings), nominal.name == "SafeDIOverrides" || nominal.name.hasSuffix("MockConfiguration"), let code = nominal.initializers.max(by: { $0.parameters.count < $1.parameters.count }) else { return nil }
		return (nominal, code)
	}

	/// Everything a test can set, by its way: "gone", "sBuilder.gone", and "sBuilder.()" for how the type itself is made.
	func entries(of mock: Mock) throws -> [String] {
		guard let parameter = mock.code.parameters.first(where: { $0.name == "safeDIOverrides" }), let type = parameter.type else { return [] }
		var found: [String] = []
		func look(_ type: TypeUse, _ way: String, _ above: [Nominal]) throws {
			guard let (nominal, code) = try configuration(type) else { return }
			for parameter in code.parameters {
				guard let inner = parameter.type else { continue }
				let use = TypeUse(expression: inner, context: code.context), name = way + (parameter.label == nil || parameter.label == "_" ? "()" : parameter.name)
				if let (next, _) = try configuration(use) {
					if !above.contains(where: { $0 === next }), found.count < 200 {
						try look(use, name + ".", above + [nominal])
					}
				} else {
					found.append(name)
				}
			}
		}
		try look(TypeUse(expression: type, context: mock.code.context), "", [])
		return found
	}

	private func overrides(_ type: TypeUse, _ way: String, _ set: Set<String>) throws -> Value {
		guard let (nominal, code) = try configuration(type) else { throw NotRead("a configuration without an initializer") }
		return try interpreter.make(nominal, by: code) { _, parameter in
			guard let inner = parameter.type else { return nil }
			let use = TypeUse(expression: inner, context: code.context), name = way + (parameter.label == nil || parameter.label == "_" ? "()" : parameter.name)
			if set.contains(name) {
				return try self.setValue(use, name, name.hasSuffix("()") ? nominal.outer : nil)
			}
			return set.contains(where: { $0.hasPrefix(name + ".") }) ? try self.overrides(use, name + ".", set) : nil
		}
	}

	private func setValue(_ type: TypeUse, _ name: String, _ made: Nominal?) throws -> Value {
		let mark = "SET " + name, whole = try program.expanded(type)
		guard case let .function(_, returned) = whole.expression.withoutOptional else { return try madeUp(type, mark) }
		let result = whole.with(returned)
		return .closure(Closure(identifier: interpreter.next(), body: .overriding(mark) { arguments in
			var nominal = made
			if case let .nominal(named, _, _)? = try self.program.resolve(returned.withoutOptional, whole.context, whole.bindings), named.kind != .proto {
				nominal = named
			}
			if let nominal, nominal.isInstantiable {
				let fitting = nominal.initializers.filter { !$0.isGenerated && $0.parameters.count == arguments.count }
				if fitting.count == 1, case let .object(object) = try self.interpreter.make(nominal, by: fitting[0], { index, _ in arguments[index] }) {
					object.setBy = mark
					return .object(object)
				}
			}
			let value = try self.madeUp(result, mark)
			if case let .token(token) = value {
				self.handedOn[token.identifier] = arguments
			}
			return value
		}, returnType: result))
	}

	// MARK: Made-up values

	private func madeUp(_ type: TypeUse, _ name: String, leavesOut: Bool = false) throws -> Value {
		if leavesOut, isOptional(try program.expanded(type).expression) || isOptional(type.expression) {
			return .none
		}
		if let forced = try wrapper(type) {
			let inner = Closure(identifier: interpreter.next(), body: .madeUp(interpreter.token(name + "()")), returnType: nil)
			return forced.contains("Lazily") ? .lazy(LazyValue(identifier: interpreter.next(), closure: inner)) : .builder(Builder(identifier: interpreter.next(), closure: inner))
		}
		let whole = try program.expanded(type)
		if case let .tuple(elements) = whole.expression.withoutOptional {
			if elements.isEmpty {
				return .void
			}
			return try .tuple(elements.map { try ($0.label, madeUp(whole.with($0.type), $0.label ?? name)) })
		}
		if case let .named(path) = whole.expression.withoutOptional, path.last?.name == "Void" {
			return .void
		}
		if case let .nominal(nominal, _, bindings)? = try program.resolve(whole.expression.withoutOptional, whole.context, whole.bindings), nominal.name.hasPrefix("__safeDI_") {
			return try carrier(nominal, whole.bindings.merging(bindings) { $1 }, leavesOut: leavesOut)
		}
		return interpreter.token(name)
	}

	/// What an app hands a library for the places it leaves open: closures that make a new value each time.
	private func carrier(_ nominal: Nominal, _ bindings: [String: TypeUse], leavesOut: Bool) throws -> Value {
		count("places")
		let object = Object(identifier: interpreter.next(), nominal: nominal), isPassed = isMakingPassed
		for property in nominal.stored {
			guard let type = property.type else { throw NotRead("a place without a type") }
			let use = TypeUse(expression: type, context: property.context, bindings: bindings), name = "\(nominal.name).\(property.name)"
			if case let .function(_, returned) = type.withoutOptional {
				let closure = Closure(identifier: interpreter.next(), body: .inventing(name) {
					let before = self.isMakingPassed
					self.isMakingPassed = isPassed
					defer { self.isMakingPassed = before }
					let made = try self.madeUp(use.with(returned), name, leavesOut: leavesOut)
					if case let .token(token) = made {
						self.madeOutside.insert(token.identifier)
					}
					if isPassed, case let .token(token) = made {
						self.loosePassed.insert(token.identifier)
					}
					return made
				}, returnType: use.with(returned))
				object.fields[property.name] = .closure(closure)
			} else {
				object.fields[property.name] = try madeUp(use, name, leavesOut: leavesOut)
			}
		}
		return .object(object)
	}

	private func wrapper(_ type: TypeUse) throws -> String? {
		guard case let .outside(name, _, _)? = try program.resolve(type.expression.withoutOptional, type.context, type.bindings), Program.wrappers.contains(name) else { return nil }
		return name
	}

	/// What the walk opens a builder with.
	private func arguments(_ property: Rules.Property) throws -> [Value] {
		let values = try forwardedValues(property)
		for value in values {
			if case let .token(token) = value {
				forwarded.insert(token.identifier)
			} else if case let .tuple(elements) = value {
				for case let .token(token) in elements.map(\.value) {
					forwarded.insert(token.identifier)
				}
			}
		}
		return values
	}

	private func forwardedValues(_ property: Rules.Property) throws -> [Value] {
		if let forwarded = property.forwarded {
			// The macro declares `ForwardedProperties`, so the type comes without it here.
			if case let .named(path) = forwarded.expression.withoutOptional, path.count > 1, path.last?.name == "ForwardedProperties",
			   case let .nominal(nominal, _, _)? = try program.resolve(.named(Array(path.dropLast())), forwarded.context, forwarded.bindings), let kind = rules.kind(nominal)
			{
				return try arguments(kind)
			}
			let value = try madeUp(forwarded, property.label)
			if case .void = value {
				return []
			}
			return [value]
		}
		guard let target = property.core, let kind = rules.kind(target) else { return [] }
		return try arguments(kind)
	}

	private func arguments(_ kind: Rules.Kind) throws -> [Value] {
		let sources = kind.source.properties.filter { $0.kind == .forwarded }
		let values = try sources.map { source in try (label: Optional(source.label), value: madeUp(TypeUse(expression: source.type, context: kind.source.context), source.label)) }
		if values.isEmpty {
			return []
		}
		return values.count == 1 ? [values[0].value] : [.tuple(values)]
	}

	// MARK: Following

	private func noteArrival(of value: Value) {
		if identifiers(value).contains(where: loosePassed.contains) {
			count("arrived")
		}
	}

	private func open(_ edge: Edge) throws {
		// A place that a library leaves open to its app holds nothing of the library's.
		if isInvented(edge.value) {
			count("places"); return
		}
		if edge.property.isBuilder {
			guard case let .builder(builder) = edge.value else { throw NotRead("\(edge.property.label) isn't a builder") }
			let handedOver = try arguments(edge.property)
			lookTwice(builder, edge)
			let first = try interpreter.call(builder.closure, handedOver)
			noteArrival(of: first)
			if overriding != nil {
				states[state].seen["()"] = describe(first, nil, edge.home)
			}
			if let object = object(first) {
				try expect(object, edge.property)
				try checkForwarded(handedOver, object, edge)
				claim(object, openedBy: edge)
				let key = edge.property.kind == .received ? edge.property.from : edge.property.key
				var entries = edge.home.entries
				if block(&entries, edge.home, key) {
					let above = Surroundings(identifier: interpreter.next(), entries: entries, outer: edge.home.outer)
					above.kind = edge.home.kind
					above.nominal = edge.home.nominal
					try enter(object, above, edge.way)
				} else {
					try enter(object, edge.home, edge.way)
				}
			} else if !edge.property.targets.isEmpty, !first.isNone, !isInvented(first) {
				reading.closed.insert("\(edge.property.key) at \(edge.way.text)")
			}
		} else {
			guard case let .lazy(lazy) = edge.value else { throw NotRead("\(edge.property.label) isn't lazy") }
			let first = try interpreter.read(lazy)
			noteArrival(of: first)
			if overriding != nil {
				states[state].seen["()"] = describe(first, nil, edge.home)
			}
			claim(first, for: lazy.owner ?? edge.way.text, edge.way, in: edge.home)
			try enterDeclared(first, edge.property, edge.home, edge.way)
		}
	}

	/// Two openings of one builder each make what the opened type declares. The walk itself opens a builder once, so what the code makes outside the builder and hands to every opening would never show there.
	private func lookTwice(_ builder: Builder, _ edge: Edge) {
		do {
			var declared: [[String: String]] = []
			for _ in 0..<2 {
				let value = try interpreter.call(builder.closure, arguments(edge.property))
				var here: [String: String] = [:]
				if let object = object(value) {
					if isMadeBySafeDI(object) {
						here["@\(object.identifier)"] = "\(object.nominal.name) of \(edge.property.label)"
					}
					try collectDeclared(object, [], into: &here)
				}
				declared.append(here)
			}
			count("openedTwice")
			for (key, name) in declared[0].sorted(by: { $0.key < $1.key }) where declared[1][key] != nil {
				found("SHARED", edge.way, name + ", in every opening of \(edge.property.label)", in: edge.home, found: "one object for every opening", expected: "one of its own")
			}
		} catch {
			count("notOpenedTwice")
			reading.uncompared.insert("\(edge.property.label), opened twice")
		}
	}

	/// Everything that the types from this object down declare and build with it, by what tells it from others. What stands behind a builder is looked at where that builder is opened.
	private func collectDeclared(_ object: Object, _ building: [ObjectIdentifier], into declared: inout [String: String]) throws {
		let nominal = ObjectIdentifier(object.nominal)
		guard let kind = rules.kind(object.nominal), !building.contains(nominal), !object.isFromOwnMock else { return }
		for property in kind.properties where property.kind == .instantiated && !property.isBuilder {
			guard var value = object.fields[property.label] ?? object.given[property.label] else { continue }
			let name = "\(object.nominal.name).\(property.label)"
			if case let .lazy(lazy) = value {
				declared["lazy \(lazy.identifier)"] = name
				value = try interpreter.read(lazy)
			}
			if case let .token(token) = value, madeOutside.contains(token.identifier) {
				declared["t\(token.identifier)"] = name
			}
			guard let inner = self.object(value) else { continue }
			if isMadeBySafeDI(inner), inner.setBy == nil {
				declared["@\(inner.identifier)"] = name
			}
			try collectDeclared(inner, building + [nominal], into: &declared)
		}
	}

	/// What the walk handed the builder has to arrive in the properties that are forwarded.
	private func checkForwarded(_ handedOver: [Value], _ object: Object, _ edge: Edge) throws {
		guard let only = handedOver.first, let kind = rules.kind(object.nominal), !object.isFromOwnMock else { return }
		let forwarded = kind.properties.filter { $0.kind == .forwarded }
		for property in forwarded {
			var expected: Value? = forwarded.count == 1 ? only : nil
			if case let .tuple(parts) = only, let part = parts.first(where: { $0.label == property.label }) {
				expected = part.value
			}
			guard let expected, let value = object.fields[property.label] ?? object.given[property.label] else {
				count("unforwarded")
				reading.uncompared.insert("\(object.nominal.name).\(property.label), forwarded")
				continue
			}
			let isSame = property.isBuilder ? try? gives(value, the: expected, property) : try same(value, expected)
			switch isSame {
			case true?: count("forwarded")
			case false?: found("OLDER", edge.way, "\(object.nominal.name).\(property.label)", in: edge.home, found: origin(value, property.key, edge.home), expected: "what the builder is opened with")
			case nil:
				count("unforwarded")
				reading.uncompared.insert("\(object.nominal.name).\(property.label), forwarded")
			}
		}
	}

	/// Whether a builder gives what a made-up one gives; nil where the second isn't made up.
	private func gives(_ value: Value, the madeUp: Value, _ property: Rules.Property) throws -> Bool? {
		guard case let .builder(one) = value, case let .builder(other) = madeUp else { return nil }
		if one.closure === other.closure {
			return true
		}
		let arguments = try arguments(property)
		guard case let .token(second) = try interpreter.call(other.closure, arguments) else { return nil }
		guard case let .token(first) = try interpreter.call(one.closure, arguments) else { return false }
		return first === second
	}

	// MARK: Owners

	/// Notes who declares a value. Two types that each declare their own never hold one object, one wrapper or one value that the caller made, whatever it gives.
	private func claim(_ value: Value, for own: String, _ way: Way, in above: Surroundings) {
		let name = String(own.prefix { $0 != " " }), everyOtherApp = "every other app of the program"
		func check(_ owner: String?, _ what: String) {
			if let owner, owner != own {
				found("SHARED", way, "\(name), also \(owner)", in: above, found: "\(what) \(owner)", expected: "one of its own")
			}
		}
		if case let .lazy(lazy) = value {
			if !isInvented(value) {
				check(lazy.isMadeOnce ? lazy.owner ?? everyOtherApp : lazy.owner, "the wrapper of")
			}
			lazy.owner = own
		} else if case let .token(token) = value {
			if forwarded.contains(token.identifier) {
				found("SHARED", way, name, in: above, found: "what a builder is opened with", expected: "one of its own")
			} else if madeOutside.contains(token.identifier) {
				check(tokenOwners[token.identifier], "what the caller made for")
				tokenOwners[token.identifier] = own
			}
		} else if let made = object(value), isMadeBySafeDI(made) {
			check(made.isMadeOnce ? made.owner ?? everyOtherApp : made.owner, "the object of")
			made.owner = own
		}
	}

	private func claim(_ object: Object, openedBy edge: Edge) {
		if let owner = object.owner ?? (object.isMadeOnce ? "in every other app" : nil), isMadeBySafeDI(object) {
			found("SAME-TWICE", edge.way, "\(object.nominal.name) of \(edge.property.label), also \(owner)")
		}
		object.owner = "opened by \(edge.property.label)"
	}

	/// A place that looks like an earlier one isn't followed again, but what it holds may be an object that the earlier one holds too.
	private func claimBeneath(_ edge: Edge) {
		guard !isInvented(edge.value) else { return }
		do {
			if case let .builder(builder) = edge.value {
				if let object = try object(interpreter.call(builder.closure, arguments(edge.property))) {
					claim(object, openedBy: edge)
					try claimBeneath(object, [], edge.way, edge.home)
				}
			} else if case let .lazy(lazy) = edge.value {
				let value = try interpreter.read(lazy)
				claim(value, for: lazy.owner ?? edge.way.text, edge.way, in: edge.home)
				if let object = object(value) {
					try claimBeneath(object, [], edge.way, edge.home)
				}
			}
			count("lookedInto")
		} catch {
			count("notLookedInto")
		}
	}

	private func claimBeneath(_ object: Object, _ building: [ObjectIdentifier], _ way: Way, _ above: Surroundings) throws {
		let nominal = ObjectIdentifier(object.nominal)
		guard let kind = rules.kind(object.nominal), !building.contains(nominal), !object.isFromOwnMock else { return }
		for property in kind.properties where property.kind == .instantiated && !property.isBuilder {
			guard var value = object.fields[property.label] ?? object.given[property.label] else { continue }
			let own = "\(object.nominal.name).\(property.label) #\(object.identifier)", next = Way(property.label, way)
			claim(value, for: own, next, in: above)
			if case let .lazy(lazy) = value {
				value = try interpreter.read(lazy)
				claim(value, for: own, next, in: above)
			}
			if let inner = self.object(value) {
				try claimBeneath(inner, building + [nominal], next, above)
			}
		}
	}

	private func isMadeBySafeDI(_ object: Object) -> Bool {
		rules.kind(object.nominal) != nil && !object.isKept
	}

	/// Goes into a value from the property that declares it. While it's being built it isn't there yet for what stands beneath it.
	private func enterDeclared(_ value: Value, _ property: Rules.Property, _ home: Surroundings, _ way: Way) throws {
		guard let object = object(value) else {
			if !property.targets.isEmpty, !value.isNone, !isInvented(value) {
				reading.closed.insert("\(property.key) at \(way.text)")
			}
			return
		}
		try expect(object, property)
		var entries = home.entries
		func further(_ key: String) -> Surroundings.Entry? {
			home.outer?.entries[key].map { .init(value: $0.value, home: $0.home, isFurther: true, form: $0.form) }
		}
		entries[property.key] = further(property.key)
		for (key, entry) in home.entries where entry.aliasOf == property.key && entry.home === home {
			entries[key] = further(key)
		}
		block(&entries, home, property.key)
		let above = Surroundings(identifier: interpreter.next(), entries: entries, outer: home.outer)
		above.nominal = home.nominal
		try enter(object, above, way)
	}

	/// Which places are the same is worked out from the types a property can hold, so an object of any other type would make that wrong.
	private func expect(_ object: Object, _ property: Rules.Property) throws {
		// Beside another version, what counts is that both hand over the same.
		guard overriding == nil else { return }
		let targets = rules.targets(of: property)
		guard targets.contains(where: { $0 === object.nominal }) else { throw NotRead("\(object.nominal.name) in \(property.key)") }
	}

	/// Whether the walk made the value up for a place that a library leaves open to its app.
	private func isInvented(_ value: Value) -> Bool {
		if case .token = value {
			return true
		}
		return false
	}

	/// The app's object inside a value: itself, or what an erasing wrapper holds.
	private func object(_ value: Value, _ depth: Int = 0) -> Object? {
		switch value {
		case let .object(object):
			if rules.kind(object.nominal) != nil {
				return object
			}
			guard depth < 3 else { return nil }
			for (_, field) in object.fields.sorted(by: { $0.key < $1.key }) {
				if let found = self.object(field, depth + 1) {
					return found
				}
			}
			return nil
		case let .enumeration(_, _, values):
			for value in values {
				if let found = object(value, depth + 1) {
					return found
				}
			}
			return nil
		case .none, .void, .integer, .number, .string, .boolean, .closure, .builder, .lazy, .tuple, .array, .metatype, .wrapperType, .token: return nil
		}
	}

	/// Marks what can't be there before the property is.
	@discardableResult
	private func block(_ entries: inout [String: Surroundings.Entry], _ home: Surroundings, _ key: String) -> Bool {
		guard let kind = home.kind else { return false }
		var isAny = false
		for blocked in rules.blocked(kind, by: key) where entries[blocked]?.home === home {
			entries[blocked]?.isBlocked = true
			isAny = true
		}
		return isAny
	}

	/// Whether anything above declares the property in the very form it's received in.
	private func hasForm(_ property: Rules.Property, _ above: Surroundings) -> Bool {
		var place: Surroundings? = above
		while let here = place {
			if let entry = here.entries[property.from], entry.form == property.fromForm, !entry.value.isNone {
				return true
			}
			place = here.outer
		}
		return false
	}

	private func enter(_ object: Object, _ above: Surroundings, _ way: Way, isRoot: Bool = false) throws {
		guard let kind = rules.kind(object.nominal) else { return }
		met.insert(ObjectIdentifier(object.nominal))
		if hasLoosePassed {
			for value in object.fields.values {
				noteArrival(of: value)
			}
		}
		let here = Surroundings(identifier: interpreter.next(), entries: above.entries, outer: above)
		here.kind = kind
		here.way = way
		here.nominal = object.nominal
		var values: [String: Value] = [:]
		for property in kind.properties {
			let value = object.isFromOwnMock && property.kind == .received ? object.given[property.label] : object.fields[property.label] ?? object.given[property.label]
			if let value {
				values[property.label] = value
			} else {
				count("unstored")
				reading.uncompared.insert("\(object.nominal.name).\(property.label)")
			}
		}
		if overriding != nil {
			record(object, kind, values, above, way)
		}
		var isWrong = false
		for property in kind.properties where property.kind == .received {
			guard let value = values[property.label] else { continue }
			let name = "\(object.nominal.name).\(property.label)"
			if Self.places {
				let mine = Set(identifiers(value))
				let from = handed.filter { (try? same(value, $0.1)) == true || isOneBuilder(value, $0.1) || !mine.isDisjoint(with: identifiers($0.1)) || (property.isBuilder && (try? gives(value, the: $0.1, property)) == true) }.map(\.0)
				reading.all.insert("SEES \(name) at \(way.text) = \(value.isNone ? "nil" : from.isEmpty ? origin(value, property.from, above) : from.joined(separator: "+"))")
			}
			// A renamed value may come from a property beside it.
			let beside: Surroundings.Entry? = property.key == property.from ? nil : kind.properties.first { $0.kind != .received && $0.key == property.from }.flatMap { source in values[source.label].map { .init(value: $0, home: here, form: source.form) } }
			guard let nearest = beside ?? above.entries[property.from] ?? promoted[property.from].flatMap({ $0.value.isNone ? nil : $0 }) else {
				if isMock, let outermost {
					if value.isNone {
						count("absent"); continue
					}
					promoted[property.from] = .init(value: value, home: outermost, isForeign: property.isBuilder, form: property.fromForm)
					here.entries[property.from] = promoted[property.from]
					if property.key != property.from {
						here.entries[property.key] = .init(value: value, home: outermost, aliasOf: property.from, form: property.form)
					}
					count("promoted")
					if let made = self.object(value) {
						try enter(made, outermost, Way(property.label + "^", way))
					} else if case .token = value {} else if property.isBuilder || property.isLazy {
						enqueue(Edge(property: property, value: value, home: outermost, way: Way(property.label + "^", way)))
					}
					continue
				}
				if isRoot {
					here.entries[property.from] = .init(value: value, home: here, isForeign: true)
					here.entries[property.key] = .init(value: value, home: here, isForeign: true)
				} else if !value.isNone {
					found("EXTRA", way, name, in: above, found: origin(value, property.from, above), expected: "nil")
					isWrong = true
				}
				continue
			}
			if value.isNone, !nearest.value.isNone, nearest.isFurther {
				count("ownLabel"); continue
			}
			if value.isNone, !nearest.value.isNone, property.onlyIfAvailable, nearest.form != property.fromForm, !hasForm(property, above) {
				count("otherForm"); continue
			}
			if value.isNone, !nearest.value.isNone, property.onlyIfAvailable, nearest.isBlocked {
				count("circular"); continue
			}
			if value.isNone != nearest.value.isNone {
				found(value.isNone ? "NIL" : "EXTRA", way, name, in: above, found: origin(value, property.from, above), expected: value.isNone ? place(nearest, property.from) : "nil")
				isWrong = true
				continue
			}
			if value.isNone {
				count("bothNil"); continue
			}
			// What a test passes stands for the nearest value wherever nothing nearer is declared.
			if let passed, nearest.isForeign, nearest.home === outermost, property.from == passed.key {
				if try (property.isBuilder ? gives(value, the: passed.value, property) : same(value, passed.value)) == true {
					count("arrived"); continue
				}
				// A value for one thread can't stand where one for every thread is asked for.
				if property.fromForm.contains("Sendable") && !passed.form.contains("Sendable") || otherForms.contains(property.fromForm) {
					count("otherForm"); continue
				}
				found("IGNORED", way, name, in: above, found: origin(value, property.from, above), expected: "what the test passes")
				continue
			}
			if property.isBuilder {
				if !nearest.isForeign {
					enqueue(Edge(property: property, value: value, home: nearest.home, way: Way(property.label + "^", way)))
					count("builders")
				} else {
					// A builder from outside the app is told by what it gives.
					switch try? gives(value, the: nearest.value, property) {
					case true?: count("checked")
					case false?:
						count("checked")
						found("OLDER", way, name, in: above, found: origin(value, property.from, above), expected: place(nearest, property.from))
						isWrong = true
					case nil where isMock:
						// One that the mock makes itself is followed from where the mock stands.
						enqueue(Edge(property: property, value: value, home: nearest.home, way: Way(property.label + "^", way)))
						count("builders")
					case nil:
						count("foreign")
						reading.uncompared.insert(name)
					}
				}
			} else {
				switch try same(value, nearest.value) {
				case true?: count("checked")
				case false?:
					count("checked")
					found("OLDER", way, name, in: above, found: origin(value, property.from, above), expected: place(nearest, property.from))
					isWrong = true
				case nil:
					count("uncompared")
					reading.uncompared.insert(name)
				}
			}
			if property.key != property.from {
				here.entries[property.key] = .init(value: value, home: nearest.home, aliasOf: beside == nil ? nil : property.from, isForeign: nearest.isForeign, form: property.form)
			}
		}
		// What stands beneath a wrong value is wrong for the same reason.
		if isWrong {
			return
		}
		for property in kind.properties where property.kind != .received {
			guard let value = values[property.label] else { continue }
			here.entries[property.key] = .init(value: value, home: here, isForeign: property.kind == .forwarded, form: property.form)
		}
		for property in kind.properties where property.kind == .instantiated {
			guard let value = values[property.label] else { continue }
			let name = "\(object.nominal.name).\(property.label)"
			let next = Way(property.label, way)
			if value.isNone {
				count("empty")
				if property.targets.isEmpty {
					if let core = property.key.split(separator: "|", maxSplits: 1).last, offered.contains(String(core)) {
						found("WINDOW", way, name, in: above, found: "nil", expected: "what the app's caller hands in")
					}
				} else if canBuild(property, here) {
					found("WINDOW", way, name, in: above, found: "nil", expected: "one of its own: " + property.targets.map(\.name).sorted().joined(separator: " or "))
				} else {
					count("emptyRightly")
				}
				continue
			}
			if property.isBuilder {
				enqueue(Edge(property: property, value: value, home: here, way: next))
			} else {
				let own = "\(name) #\(object.identifier)"
				claim(value, for: own, next, in: above)
				if case .lazy = value {
					enqueue(Edge(property: property, value: value, home: here, way: next)); continue
				}
				reading.deepest = max(reading.deepest, next.length)
				try enterDeclared(value, property, here, next)
			}
		}
	}

	/// A mock can't make a type of a module that comes after its own.
	private func isSeen(_ nominal: Nominal) -> Bool {
		guard let mocked = outermostModule, let own = program.modules.firstIndex(where: { $0 === mocked }), let other = program.modules.firstIndex(where: { $0 === nominal.module }) else { return true }
		return other <= own
	}

	/// Whether the types that could fill an empty place find what they need there.
	private func canBuild(_ property: Rules.Property, _ surroundings: Surroundings) -> Bool {
		var available = Set(surroundings.entries.filter { !$0.value.value.isNone }.keys)
		available.remove(property.key)
		return property.targets.contains { isSeen($0) && canBuild($0, available, []) }
	}

	private func canBuild(_ nominal: Nominal, _ available: Set<String>, _ building: [ObjectIdentifier]) -> Bool {
		guard let kind = rules.kind(nominal) else { return false }
		if building.contains(ObjectIdentifier(nominal)) {
			return true
		}
		var beneath = available
		for property in kind.properties where property.kind != .received {
			beneath.insert(property.key)
		}
		for property in kind.properties where property.kind == .received && !property.onlyIfAvailable {
			guard available.contains(property.from) || (property.key != property.from && beneath.contains(property.from)) else { return false }
			beneath.insert(property.key)
		}
		for property in kind.properties where property.kind == .instantiated && !property.targets.isEmpty && !property.isOptional {
			guard property.targets.contains(where: { canBuild($0, beneath, building + [ObjectIdentifier(nominal)]) }) else { return false }
		}
		return true
	}

	// MARK: Comparing

	private func plain(_ value: Value) throws -> Value {
		var value = value
		while case let .lazy(lazy) = value {
			value = try interpreter.read(lazy)
		}
		return value
	}

	/// What tells a value from others: an object by itself, a struct by what it holds. Nil where nothing does.
	private func mark(_ value: Value, _ depth: Int = 0) throws -> String? {
		switch try plain(value) {
		case .none: return "nil"
		case .void: return "()"
		case let .integer(number): return "\(number)"
		case let .number(number): return "\(number)"
		case let .string(text): return "\"\(text)\""
		case let .boolean(value): return "\(value)"
		case let .token(token): return "t\(token.identifier)"
		case let .object(object):
			if object.nominal.kind == .reference {
				return "@\(object.identifier)"
			}
			if depth > 3 {
				return nil
			}
			let parts = try object.fields.sorted { $0.key < $1.key }.compactMap { try mark($0.value, depth + 1) }
			return parts.isEmpty ? nil : object.nominal.name + "(" + parts.joined(separator: ",") + ")"
		case let .tuple(elements):
			return try "(" + elements.compactMap { try mark($0.value, depth + 1) }.joined(separator: ",") + ")"
		case let .array(elements): return try "[" + elements.compactMap { try mark($0, depth + 1) }.joined(separator: ",") + "]"
		case let .enumeration(nominal, name, values): return try nominal.name + "." + name + "(" + values.compactMap { try mark($0, depth + 1) }.joined(separator: ",") + ")"
		case let .closure(closure): return mark(closure)
		case .builder, .lazy, .metatype, .wrapperType: return nil
		}
	}

	private func mark(_ closure: Closure) -> String? {
		switch closure.body {
		case let .code(code, frame): "c\(code.identifier) \(frame?.identifier ?? 0)"
		case let .madeUp(.token(token)): "t\(token.identifier)()"
		case let .reference(codes, frame, _): "r\(codes[0].identifier) \(frame?.identifier ?? 0)"
		case let .inventing(name, _): "i\(name)"
		case .madeUp, .expression, .initializer, .opening, .overriding: nil
		}
	}

	/// Whether what a value holds tells it from every other one: something in it has an identity, and nothing in it goes unmarked.
	private func isTold(_ value: Value) throws -> Bool {
		var hasIdentity = false, isWhole = true
		func look(_ value: Value, _ depth: Int) throws {
			if depth > 3 {
				isWhole = false; return
			}
			switch try plain(value) {
			case .none, .void, .integer, .number, .string, .boolean: break
			case .token: hasIdentity = true
			case let .object(object):
				if object.nominal.kind == .reference {
					hasIdentity = true
				} else {
					for field in object.fields.values {
						try look(field, depth + 1)
					}
				}
			case let .tuple(elements): for element in elements {
					try look(element.value, depth + 1)
				}
			case let .array(elements): for element in elements {
					try look(element, depth + 1)
				}
			case let .enumeration(_, _, elements): for element in elements {
					try look(element, depth + 1)
				}
			case let .closure(closure): if mark(closure) == nil {
					isWhole = false
				} else {
					hasIdentity = true
				}
			case .builder, .lazy, .metatype, .wrapperType: isWhole = false
			}
		}
		try look(value, 0)
		return hasIdentity && isWhole
	}

	/// Whether two values are one and the same, or nil where they can't be compared.
	private func same(_ left: Value, _ right: Value) throws -> Bool? {
		if case .builder = left {
			return nil
		}
		if case let .object(one) = try plain(left), case let .object(other) = try plain(right) {
			if one === other {
				return true
			}
			// Each call of an initializer makes a value of its own, also where two structs hold the same.
			if one.nominal === other.nominal, rules.kind(one.nominal) != nil {
				return false
			}
		}
		guard let first = try mark(left), let second = try mark(right) else { return nil }
		if first == second {
			return try isTold(left) ? true : nil
		}
		if case let .closure(one) = try plain(left), case .closure = try plain(right) {
			// A closure may stand in for another: then both give the same.
			guard case let .code(code, _) = one.body else { return false }
			let values = code.parameters.map { interpreter.token($0.name) }
			guard let one = try mark(interpreter.call(plain(left), values)), let other = try mark(interpreter.call(plain(right), values)) else { return nil }
			return one == other
		}
		// A wrapper made anew around one object counts as that object.
		func inner(_ value: Value) throws -> [String] {
			guard case let .object(object) = try plain(value) else { return [] }
			return try object.fields.values.flatMap { field -> [String] in
				let own = try mark(field).map { [$0] } ?? []
				// A wrapper may keep only a property of what it's made of. That property belongs to one object alone.
				guard case let .token(token) = try plain(field), let source = token.source, source.members.contains(where: { name, member in
					if name != "()", case let .token(member) = member {
						member === token
					} else {
						false
					}
				}) else { return own }
				return own + ["t\(source.identifier)"]
			}.filter { $0.hasPrefix("@") || $0.hasPrefix("t") }.sorted()
		}
		func innermost(_ value: Value, _ wrapper: Nominal) throws -> [String] {
			var value = value
			var seen: Set<Int> = []
			while case let .object(object) = try plain(value), seen.insert(object.identifier).inserted {
				let next = try object.fields.values.first {
					if case let .object(held) = try plain($0) {
						held.nominal === wrapper
					} else {
						false
					}
				}
				guard let next else { break }
				value = next
			}
			return try inner(value)
		}
		if case let .object(one) = try plain(left), case let .object(other) = try plain(right), one.nominal === other.nominal {
			guard rules.kind(one.nominal) == nil else { return false }
			let held = try inner(left)
			if try !held.isEmpty && held == inner(right) {
				return true
			}
			// An app's wrapper can stand around another one of its own kind: then the object inside both counts.
			let wrapped = try innermost(left, one.nominal)
			return try !wrapped.isEmpty && wrapped == innermost(right, one.nominal)
		}
		// It may also keep only something that the object made for itself while it was built, which no other object holds from there.
		func isOwn(_ wrapper: Value, of value: Value) throws -> Bool {
			guard case let .object(wrapper) = try plain(wrapper), case let .object(object) = try plain(value), rules.kind(wrapper.nominal) == nil, object.nominal.kind == .reference else { return false }
			let made = try object.fields.values.compactMap { field -> Int? in
				guard case let .object(part) = try plain(field), part.nominal.kind == .reference, part.identifier > object.identifier, rules.kind(part.nominal) == nil else { return nil }
				return part.identifier
			}
			return try wrapper.fields.values.contains {
				if case let .object(held) = try plain($0) {
					made.contains(held.identifier)
				} else {
					false
				}
			}
		}
		return try inner(left).contains(second) || inner(right).contains(first) || isOwn(left, of: right) || isOwn(right, of: left)
	}

	// MARK: States

	struct Fingerprint: Hashable {
		var first: UInt64 = 0xCBF29CE484222325, second: UInt64 = 0x9E3779B97F4A7C15
		mutating func add(_ number: Int) {
			let bits = UInt64(bitPattern: Int64(number))
			first = (first ^ bits) &* 0x00000100000001B3
			first ^= first >> 29
			second = (second &+ bits) &* 0xBF58476D1CE4E5B9
			second ^= second >> 31
		}
	}

	/// The place an edge leads to: the code that runs, what it holds and what it should hold, with objects numbered in the order they're come by.
	private func fingerprint(_ edge: Edge) throws -> Fingerprint {
		var state = State(rules: rules, interpreter: interpreter, promoted: promoted, followed: loosePassed, opened: opened)
		state.isOverriding = !(overriding ?? []).isEmpty
		state.entries = entriesHeld
		state.print.add(edge.property.isBuilder ? 1 : 2)
		state.text(edge.property.key)
		if edge.property.isBuilder {
			state.visitOpening(edge.value)
		} else {
			state.visitMade(edge.value)
		}
		state.visit(edge.home, rules.targets(of: edge.property))
		if !edge.property.isBuilder {
			let hidden = edge.home.entries.filter { $0.key == edge.property.key || ($0.value.aliasOf == edge.property.key && $0.value.home === edge.home) }.keys.sorted()
			for key in hidden {
				state.visit(edge.home.outer?.entries[key])
			}
		}
		return state.print
	}

	private struct State {
		let rules: Rules
		let interpreter: Interpreter
		let promoted: [String: Surroundings.Entry]
		/// What stands for the one parameter that a test gives: elsewhere the same place may hold another value.
		let followed: Set<Int>
		let opened: Set<Int>
		var isOverriding = false
		var entries: EntriesHeld?
		var print = Fingerprint()
		private static let overridesEntered: Set = ["__safeDI_Entered", "__safeDI_SendableEntered", "__safeDI_Place", "__safeDI_SendablePlace", "__safeDI_Made", "__safeDI_SendableMade", "__safeDI_Configured", "__safeDI_SendableConfigured"]
		private var numbers: [Int: Int] = [:]
		private var places: [String: Int] = [:]
		private var functions: [Int: [Int: Int]] = [:]

		init(rules: Rules, interpreter: Interpreter, promoted: [String: Surroundings.Entry], followed: Set<Int>, opened: Set<Int>) {
			self.opened = opened
			self.promoted = promoted
			self.followed = followed
			self.rules = rules
			self.interpreter = interpreter
		}

		mutating func text(_ text: String) {
			for byte in text.utf8 {
				print.add(Int(byte))
			}
			print.add(-1)
		}

		/// True the first time something is come by.
		private mutating func isNew(_ identifier: Int) -> Bool {
			if let known = numbers[identifier] {
				print.add(known)
				return false
			}
			numbers[identifier] = numbers.count
			print.add(followed.contains(identifier) ? -3 : -2)
			return true
		}

		/// A lazy value that something has read already is an object, and what's beneath it was built then. Whoever goes into it looks at all of that.
		mutating func visitMade(_ value: Value) {
			switch value {
			case let .lazy(lazy):
				guard case let .value(made) = source(of: lazy) else { visit(value); return }
				print.add(-52)
				visitMade(made)
			case let .object(object):
				print.add(-53)
				guard isNew(object.identifier) else { return }
				text(object.nominal.name)
				if let setBy = object.setBy {
					text(setBy)
				}
				let received = Set((rules.kind(object.nominal)?.properties ?? []).filter { $0.kind == .received }.map(\.label))
				for (name, field) in object.fields.sorted(by: { $0.key < $1.key }) {
					text(name)
					if received.contains(name) {
						visit(field)
					} else {
						visitMade(field)
					}
				}
			case .none, .void, .integer, .number, .string, .boolean, .closure, .builder, .tuple, .array, .metatype, .wrapperType, .token, .enumeration: visit(value)
			}
		}

		/// The builder that is opened next: here its content counts.
		mutating func visitOpening(_ value: Value) {
			guard case let .builder(builder) = value else { visit(value); return }
			print.add(-20)
			_ = isNew(builder.identifier)
			visit(builder.closure)
		}

		mutating func visit(_ value: Value) {
			switch value {
			case .none: print.add(-10)
			case .void: print.add(-11)
			case let .integer(number): print.add(-12); print.add(number)
			case let .number(number): print.add(-13); print.add(Int(bitPattern: UInt(number.bitPattern)))
			case let .string(string): print.add(-14); text(string)
			case let .boolean(value): print.add(value ? -15 : -16)
			case let .token(token):
				print.add(-17)
				if isNew(token.identifier), isOverriding {
					text(token.name)
				}
			case let .object(object):
				print.add(-18)
				// Which overrides are the nearest: the reader never sets one, so they are the same everywhere.
				if Self.overridesEntered.contains(object.nominal.name) {
					if isOverriding, let entries {
						text(entries.entered(object))
					}
					return
				}
				if isOverriding, let entries, EntriesHeld.isConfiguration(object) {
					text(entries.held(by: value))
					return
				}
				guard isNew(object.identifier) else { return }
				text(object.nominal.name)
				if let setBy = object.setBy {
					text(setBy)
				}
				// Generated code hands an app's own objects on without looking inside.
				if object.nominal.isInstantiable {
					return
				}
				for (name, field) in object.fields.sorted(by: { $0.key < $1.key }) {
					text(name); visit(field)
				}
			case let .closure(closure):
				print.add(-19)
				switch source(of: closure) {
				case let .value(value): print.add(-50); visit(value)
				case let .lazy(lazy): print.add(-51); visit(.lazy(lazy))
				case let .closure(closure): visit(closure)
				}
			case let .builder(builder): print.add(-20); if isNew(builder.identifier) {
					if opened.contains(builder.identifier) {
						print.add(-60)
					} else {
						visit(builder.closure)
					}
				}
			case let .lazy(lazy):
				print.add(-21)
				switch source(of: lazy) {
				case let .value(value): print.add(-50); visit(value)
				case let .lazy(lazy): if isNew(lazy.identifier) {
						visit(lazy.closure)
					}
				case let .closure(closure): visit(closure)
				}
			case let .tuple(elements): print.add(-23); for element in elements {
					visit(element.value)
				}
			case let .array(elements): print.add(-24); print.add(elements.count); for element in elements {
					visit(element)
				}
			case let .metatype(nominal, _, _): print.add(-25); text(nominal.qualifiedName)
			case let .wrapperType(name, _, _): print.add(-26); text(name)
			case let .enumeration(nominal, name, values): print.add(-27); text(nominal.name); text(name); for value in values {
					visit(value)
				}
			}
		}

		/// Where the value of a closure or lazy value comes from, past every one that only hands on another's. Each round of a loop may wrap the same value
		/// once more, which changes nothing about it.
		private enum Source { case value(Value), lazy(LazyValue), closure(Closure) }

		private func source(of lazy: LazyValue) -> Source {
			if case let .read(value) = lazy.state {
				return .value(value)
			}
			let source = source(of: lazy.closure)
			if case .closure = source {
				return .lazy(lazy)
			}
			return source
		}

		private func source(of closure: Closure) -> Source {
			var closure = closure
			while true {
				let expression: Expression, frame: Frame
				switch closure.body {
				case let .expression(inner, place, _): (expression, frame) = (inner, place)
				case let .code(code, place?):
					guard code.parameters.isEmpty, code.captures.isEmpty, code.body.count == 1, case let .returning(inner?) = code.body[0] else { return .closure(closure) }
					// The closure's own frame would be the first; the names stand in the ones around it.
					(expression, frame) = (inner, Frame(count: 0, parent: place, currentSelf: nil, identifier: 0))
				case .code, .reference, .initializer, .madeUp, .inventing, .overriding, .opening: return .closure(closure)
				}
				func value(_ expression: Expression) -> Value? {
					guard case let .local(depth, slot, _) = expression else { return nil }
					var place: Frame? = frame
					for _ in 0..<depth {
						place = place?.parent
					}
					return place.flatMap { $0.slots.indices.contains(slot) ? $0.slots[slot] : nil }
				}
				switch expression {
				case .local:
					guard let found = value(expression) else { return .closure(closure) }
					return .value(found)
				case let .member(base, "instance"):
					guard case let .lazy(lazy)? = value(base) else { return .closure(closure) }
					return source(of: lazy)
				case let .call(.member(base, name), arguments) where arguments.isEmpty:
					guard let next = carried(name, by: base, frame) else { return .closure(closure) }
					closure = next
				case let .call(.member(base, name), _):
					// The same with values handed on, where it makes another carrier.
					guard let next = carried(name, by: base, frame), next.returnType?.expression.text.contains("Carrier") ?? false, let made = try? interpreter.call(closure, []) else { return .closure(closure) }
					return .value(made)
				case let .call(callee, arguments):
					guard arguments.isEmpty, case let .closure(next)? = value(callee) else { return .closure(closure) }
					closure = next
				default: return .closure(closure)
				}
			}
		}

		/// `{ up().againBuilder() }` gives what the closure in the carrier that `up()` makes gives. A carrier only holds closures, and nothing tells
		/// two of them apart, so making one here changes nothing.
		private func carried(_ name: String, by base: Expression, _ frame: Frame) -> Closure? {
			guard case let .call(.local(depth, slot, _), arguments) = base, arguments.isEmpty else { return nil }
			var place: Frame? = frame
			for _ in 0..<depth {
				place = place?.parent
			}
			guard let place, place.slots.indices.contains(slot), case let .closure(maker)? = place.slots[slot], case let .object(carrier)? = try? interpreter.call(maker, []), carrier.nominal.name.hasPrefix("__safeDI_"), case let .closure(found)? = carrier.fields[name] else { return nil }
			return found
		}

		private mutating func visit(_ closure: Closure) {
			switch closure.body {
			case let .code(code, frame):
				print.add(code.identifier)
				guard isNew(closure.identifier) else { return }
				for (_, value) in closure.captured {
					visit(value)
				}
				if let frame {
					visit(code, frame)
				}
			case let .expression(expression, frame, code):
				guard isNew(closure.identifier) else { return }
				visit(expression, frame, code)
			case let .reference(codes, frame, currentSelf):
				for code in codes {
					print.add(code.identifier); if let frame {
						visit(function: code, frame)
					}
				}
				if let currentSelf {
					visit(currentSelf)
				}
			case let .initializer(nominal, _): text(nominal.qualifiedName)
			case let .madeUp(value): visit(value)
			case let .inventing(name, _): text(name)
			case let .overriding(name, _): text(name)
			case let .opening(builder): visit(.builder(builder))
			}
		}

		/// What a function or closure reaches of the frame it's declared in.
		private mutating func visit(_ code: Code, _ frame: Frame) {
			let free = code.free
			for reference in free.variables {
				visit(frame, reference.depth, reference.slot)
			}
			for (depth, function) in free.functions {
				var place: Frame? = frame
				for _ in 0..<depth {
					place = place?.parent
				}
				if let place {
					visit(function: function, place)
				}
			}
			if free.mentionsSelf {
				var place: Frame? = frame
				while let frame = place, frame.currentSelf == nil {
					place = frame.parent
				}
				if let found = place?.currentSelf {
					visit(found)
				}
			}
		}

		private mutating func visit(function: Code, _ frame: Frame) {
			print.add(function.identifier)
			if let known = functions[frame.identifier]?[function.identifier] {
				print.add(known); return
			}
			functions[frame.identifier, default: [:]][function.identifier] = functions.count * 1_000 + functions[frame.identifier, default: [:]].count
			visit(function, frame)
		}

		private mutating func visit(_ frame: Frame, _ depth: Int, _ slot: Int) {
			var place: Frame? = frame
			for _ in 0..<depth {
				place = place?.parent
			}
			guard let value = place?.slots[slot] else { print.add(-30); return }
			visit(value)
		}

		/// An argument that is worked out later: whatever it names. Its closures have been listed with the code around it, so all of that code's names count.
		private mutating func visit(_ expression: Expression, _ frame: Frame, _ code: Code) {
			switch expression {
			case let .literal(value): visit(value)
			case let .local(depth, slot, _): visit(frame, depth, slot)
			case let .localFunctions(functions, _):
				for (depth, function) in functions {
					var place: Frame? = frame
					for _ in 0..<depth {
						place = place?.parent
					}
					if let place {
						visit(function: function, place)
					}
				}
			case let .name(name, _): text(name)
			case .currentSelf: print.add(-31)
			case let .member(base, name): text(name); visit(base, frame, code)
			case let .subscripted(base, key): visit(base, frame, code); visit(key, frame, code)
			case let .count(base): visit(base, frame, code)
			case let .implicitMember(name): text(name)
			case let .call(callee, arguments): visit(callee, frame, code); for argument in arguments {
					visit(argument.value, frame, code)
				}
			case let .closure(inner): print.add(inner.identifier); visit(inner, frame)
			case let .tuple(elements): for element in elements {
					visit(element.value, frame, code)
				}
			case let .array(elements): for element in elements {
					visit(element, frame, code)
				}
			case let .dictionary(elements): for (key, value) in elements {
					visit(key, frame, code); visit(value, frame, code)
				}
			case let .optionalChaining(inner), let .chain(inner), let .forceUnwrap(inner), let .not(inner), let .cast(inner, _, _), let .metatype(inner), let .attempt(inner): visit(inner, frame, code)
			case let .ternary(condition, then, otherwise): visit(condition, frame, code); visit(then, frame, code); visit(otherwise, frame, code)
			case let .binary(name, left, right): text(name); visit(left, frame, code); visit(right, frame, code)
			case let .type(type): text(type.text)
			case .assign, .discard, .interpolation, .conditional, .notRead: print.add(frame.identifier)
			}
		}

		mutating func visit(_ entry: Surroundings.Entry?) {
			guard let entry else { print.add(-40); return }
			print.add((entry.isFurther ? -41 : -42) - (entry.isBlocked ? 20 : 0))
			visit(entry.value)
		}

		mutating func visit(_ surroundings: Surroundings, _ targets: [Nominal]) {
			let keys = rules.reach(targets), optionalKeys = rules.optionalReach(targets)
			let name = "\(surroundings.identifier) \(keys) \(optionalKeys)"
			if let known = places[name] {
				print.add(-43); print.add(known); return
			}
			places[name] = places.count
			for key in optionalKeys {
				for form in surroundings.forms(key) {
					text(form)
				}
			}
			for key in keys {
				let entry = surroundings.entries[key] ?? promoted[key]
				visit(entry)
				if let entry, case .builder = entry.value {
					visit(entry.home, rules.targetsByKey[key] ?? [])
				}
			}
		}
	}
}

/// What generated code keeps of `safeDIOverrides` on its way through a mock, told by the entries that a test has set and nothing else.
private final class EntriesHeld {
	private let interpreter: Interpreter
	private var known: [Int: String] = [:]
	init(_ interpreter: Interpreter) {
		self.interpreter = interpreter
	}

	static func isConfiguration(_ object: Object) -> Bool {
		object.nominal.name == "SafeDIOverrides" || object.nominal.name.hasSuffix("MockConfiguration")
	}

	func held(by value: Value) -> String {
		var found: Set<String> = []
		func look(_ value: Value) {
			switch value {
			case let .object(object):
				if let known = known[object.identifier] {
					found.formUnion(known.split(separator: "+").map(String.init))
					return
				}
				for field in object.fields.values {
					look(field)
				}
			case let .token(token): if token.name.hasPrefix("SET ") {
					found.insert(token.name)
				}
			case let .closure(closure): switch closure.body {
				case let .overriding(name, _): found.insert(name)
				case let .madeUp(value): look(value)
				case .code, .expression, .reference, .initializer, .inventing, .opening: break
				}
			case let .builder(builder): look(.closure(builder.closure))
			case let .lazy(lazy): look(.closure(lazy.closure))
			case .none, .void, .integer, .number, .string, .boolean, .tuple, .array, .metatype, .wrapperType, .enumeration: break
			}
		}
		look(value)
		let text = found.sorted().joined(separator: "+")
		if case let .object(object) = value {
			known[object.identifier] = text
		}
		return text
	}

	private func configuration(_ object: Object) -> Value {
		if let made = object.fields["made"], case let .object(inner) = made {
			return configuration(inner)
		}
		if let configured = object.fields["configured"], case let .object(inner) = configured {
			return configuration(inner)
		}
		if let kept = object.fields["kept"], !kept.isNone {
			return kept
		}
		if let make = object.fields["make"], case let .closure(closure) = make {
			return (try? interpreter.call(closure, [])) ?? .none
		}
		return object.fields["configuration"] ?? .none
	}

	private func one(_ object: Object) -> (String, isAny: Bool) {
		let configuration = configuration(object), held = held(by: configuration)
		var text = held
		if case let .object(inner) = configuration {
			text += " in " + inner.nominal.qualifiedName
		}
		for (name, field) in object.fields.sorted(by: { $0.key < $1.key }) {
			switch field {
			case let .boolean(value): text += " \(name)=\(value)"
			case let .integer(value): if name == "slot" || name == "sharedWalkKey" {
					text += " \(name)=\(value)"
				}
			case .none, .void, .number, .string, .object, .closure, .builder, .lazy, .tuple, .array, .metatype, .wrapperType, .token, .enumeration: break
			}
		}
		return (text, !held.isEmpty)
	}

	/// The configuration in hand and those of the places above it, by slot. Where none of them holds an entry that is set, they are all alike.
	func entered(_ object: Object) -> String {
		var (text, isAny) = one(object), next = object.fields["top"] ?? object.fields["above"]
		while case let .object(place)? = next {
			let (more, isSet) = one(place)
			text += " < " + more
			isAny = isAny || isSet
			next = place.fields["above"]
		}
		return isAny ? text : ""
	}
}

/// What was seen when one builder or lazy value was opened, by the place beneath it, and the openings that come after it.
struct OpenedState {
	var seen: [String: String] = [:]
	var next: [String: Int] = [:]
}

/// Reads one app: its modules in the order they're built, each with the code SafeDI generated for it.
public func read(_ modules: [ModuleSource], conditions: Set<String> = [], stateLimit: Int = 20_000) -> Reading {
	func read(_ conditions: Set<String>) -> Reading {
		do {
			return try Walk(Program(modules, conditions: conditions), stateLimit: stateLimit).read()
		} catch {
			return Reading(unreadable: error)
		}
	}
	return withSwiftFive(modules, read(conditions)) { read(conditions.union([Lowering.swiftFive])) }
}

/// Code that differs between Swift 6 and Swift 5 is read once for each. Swift 5's reading counts where Swift 6's has no fault of its own.
private func withSwiftFive(_ modules: [ModuleSource], _ six: Reading, _ readFive: () -> Reading) -> Reading {
	guard six.verdict == .right, modules.contains(where: { $0.generated.contains("#if swift(") }) else { return six }
	var five = readFive()
	guard five.verdict != .right else { return six }
	five.reason = five.reason.isEmpty ? "in Swift 5" : "in Swift 5: \(five.reason)"
	return five
}

/// Which of a mock's parameters are followed one by one to the types that receive them.
public enum FollowedParameters: String, Sendable {
	case none
	/// Those that a test can leave out.
	case optional = "passed"
	/// Those that a test has to pass: two of one type that are swapped show here, and one that no type is given.
	case required
}

/// Reads every mock SafeDI wrote for an app, each from its own type on, by name.
public func readMocks(_ modules: [ModuleSource], conditions: Set<String> = [], following: FollowedParameters = .none, stateLimit: Int = 20_000) -> [(name: String, reading: Reading)] {
	func read(_ conditions: Set<String>) -> [(name: String, reading: Reading)] {
		do {
			let program = try Program(modules, conditions: conditions.union(["DEBUG"])), rules = try Rules(program), interpreter = Interpreter(program)
			return Walk.mocks(of: program).flatMap { mock -> [(name: String, reading: Reading)] in
				let passed: [Parameter?] = switch following {
				case .none: [nil]
				case .optional: mock.code.parameters.filter { $0.initial != nil && $0.name != "safeDIOverrides" }
				case .required: mock.code.parameters.filter { $0.initial == nil }
				}
				return passed.map { parameter in
					interpreter.startOver()
					return (mock.name + (parameter.map { "(\($0.name))" } ?? ""), Walk(program, rules, interpreter, stateLimit: stateLimit).read(mock, passing: parameter))
				}
			}
		} catch {
			return [("", Reading(unreadable: error))]
		}
	}
	let six = read(conditions)
	guard modules.contains(where: { $0.generated.contains("#if swift(") }) else { return six }
	let five = Dictionary(read(conditions.union([Lowering.swiftFive])).map { ($0.name, $0.reading) }, uniquingKeysWith: { first, _ in first })
	return six.map { name, reading in (name, withSwiftFive(modules, reading) { five[name] ?? reading }) }
}

/// How one version's mock differs from another's when a test sets something.
public struct OverrideRow: Codable, Sendable {
	public var mock = "", set = "", against = "", verdict = ""
	public var differences: [[String]] = []
	public var states = 0
}

private struct Seen {
	var states: [OpenedState], target: [Int: Int], traits: [String: String], reading: Reading
	/// What the walk itself finds wrong, by place: a type that receives something else than the nearest one above it.
	var wrong: Set<String> {
		reading.all.filter { line in ["OLDER", "NIL", "EXTRA", "SHARED", "SAME-TWICE"].contains { line.hasPrefix($0 + " ") } }
	}

	func reaches(_ name: String) -> Bool {
		states.contains { $0.seen.values.contains { $0.contains(name) } }
	}
}

/// Sets each thing that a test can set in a mock, one alone and all together, and compares what every place gets with the same mock of the other versions.
public func compareOverrides(_ versions: [(name: String, modules: [ModuleSource])], only: Set<String>?, conditions: Set<String> = [], stateLimit: Int = 20_000) -> [OverrideRow] {
	struct Version { let name: String, program: Program, rules: Rules, interpreter: Interpreter, mocks: [String: Walk.Mock] }
	var ready: [Version] = [], rows: [OverrideRow] = []
	for version in versions {
		do {
			let program = try Program(version.modules, conditions: conditions.union(["DEBUG"]))
			ready.append(.init(name: version.name, program: program, rules: try Rules(program, isBesideAnother: true), interpreter: Interpreter(program), mocks: Dictionary(Walk.mocks(of: program).map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })))
		} catch {
			rows.append(.init(mock: "", set: "", against: version.name, verdict: "NOT-READ \(error)"))
		}
	}
	guard let ours = ready.first, ours.name == versions[0].name else { return rows }
	func see(_ version: Version, _ mock: Walk.Mock, _ set: Set<String>) -> Seen {
		version.interpreter.startOver()
		let walk = Walk(version.program, version.rules, version.interpreter, stateLimit: stateLimit)
		walk.overriding = set
		let reading = walk.read(mock)
		return Seen(states: walk.states, target: walk.target, traits: walk.traits, reading: reading)
	}
	for name in ours.mocks.keys.sorted() where only?.contains(name) ?? true {
		guard let mock = ours.mocks[name] else { continue }
		func entries(_ version: Version, _ mock: Walk.Mock) -> [String] {
			(try? Walk(version.program, version.rules, version.interpreter, stateLimit: stateLimit).entries(of: mock)) ?? []
		}
		let own = entries(ours, mock)
		let others = ready.dropFirst().map { version in (version, version.mocks[name], version.mocks[name].map { entries(version, $0) } ?? []) }
		let all = Set(own).union(others.flatMap(\.2)).sorted()
		var summary = OverrideRow(mock: name, set: "", against: "", verdict: "READ")
		summary.differences = [["entries", "\(all.count)"], all]
		var known: [String: Set<[String]>] = [:], wrongAnyway: Set<String> = []
		for setting in [[]] + all.map({ [$0] }) + (all.count > 1 ? [all] : []) {
			let title = setting.isEmpty ? "nothing" : setting.count == 1 ? setting[0] : "everything"
			let mine = see(ours, mock, Set(setting).intersection(own))
			summary.states += mine.states.count
			if !mine.reading.isWhole {
				rows.append(.init(mock: name, set: title, against: ours.name, verdict: "NOT-READ \(mine.reading.reason)"))
			}
			if setting.count == 1, own.contains(setting[0]), mine.reading.isWhole, !mine.reaches("SET " + setting[0]) {
				let also = others.filter { other in other.2.contains(setting[0]) && other.1.map { !see(other.0, $0, Set(setting)).reaches("SET " + setting[0]) } ?? false }.map(\.0.name)
				rows.append(.init(mock: name, set: title, against: also.joined(separator: "+"), verdict: "REACHES-NOBODY"))
			}
			let wrong = mine.wrong
			if setting.isEmpty {
				wrongAnyway = wrong
			}
			if setting.isEmpty ? !wrong.isEmpty : !wrong.isSubset(of: wrongAnyway) {
				rows.append(.init(mock: name, set: title, against: "", verdict: "WRONG", differences: [wrong.subtracting(setting.isEmpty ? [] : wrongAnyway).sorted()]))
			}
			for (version, other, theirs) in others {
				guard let other else {
					if setting.isEmpty {
						rows.append(.init(mock: name, set: title, against: version.name, verdict: "NO-MOCK"))
					}
					continue
				}
				if setting.count == 1, own.contains(setting[0]) != theirs.contains(setting[0]) {
					rows.append(.init(mock: name, set: title, against: version.name, verdict: own.contains(setting[0]) ? "ONLY-OURS" : "ONLY-THEIRS"))
					continue
				}
				let its = see(version, other, Set(setting).intersection(theirs))
				if !its.reading.isWhole {
					rows.append(.init(mock: name, set: title, against: version.name, verdict: "OTHER-NOT-READ \(its.reading.reason)"))
				}
				let found = differences(mine, its)
				if setting.isEmpty {
					known[version.name] = Set(found.map { [$0[1], $0[2], $0[3]] })
				}
				let new = setting.isEmpty ? found : found.filter { !(known[version.name]?.contains([$0[1], $0[2], $0[3]]) ?? false) }
				if !new.isEmpty {
					rows.append(.init(mock: name, set: title, against: version.name, verdict: "DIFFERS", differences: new, states: mine.states.count))
				}
			}
		}
		rows.append(summary)
	}
	return rows
}

/// Both walks side by side: two places are the same when the same ways lead to them, however either walk merged its rounds.
private func differences(_ mine: Seen, _ its: Seen) -> [[String]] {
	var found: [[String]] = [], known: Set<[String]> = [], pairs: Set<[Int]> = [[0, 0]], queue = [(0, 0, "")], index = 0
	func add(_ way: String, _ place: String, _ ours: String, _ theirs: String) {
		guard known.insert([place, ours, theirs]).inserted, found.count < 200 else { return }
		found.append([way, place, ours, theirs, mine.traits[place] ?? its.traits[place] ?? ""])
	}
	while index < queue.count {
		let (one, other, way) = queue[index]
		index += 1
		let left = mine.states[one], right = its.states[other]
		for place in Set(left.seen.keys).union(right.seen.keys).sorted() where left.seen[place] != right.seen[place] {
			let parts = place.split(separator: "|", omittingEmptySubsequences: false)
			add(way + "/" + parts[0], String(parts.last!), left.seen[place] ?? "not there", right.seen[place] ?? "not there")
		}
		for step in Set(left.next.keys).union(right.next.keys).sorted() {
			guard let first = left.next[step], let second = right.next[step] else {
				add(way, "opening " + step, left.next[step] == nil ? "no" : "yes", right.next[step] == nil ? "no" : "yes")
				continue
			}
			guard let to = mine.target[first], let there = its.target[second] else { continue }
			if pairs.insert([to, there]).inserted {
				queue.append((to, there, way + "/" + step))
			}
		}
	}
	return found
}
