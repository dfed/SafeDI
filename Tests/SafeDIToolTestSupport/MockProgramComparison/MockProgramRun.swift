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

/// A value one side's run holds: what an expression of a mock evaluates to when the mock runs on symbols.
indirect enum MockProgramValue: Hashable {
	/// An instance a construction, a member call or a member read made.
	case instance(Int)
	/// A value the mock's caller supplies: a parameter of `mock()`, a path read through one, or a fresh argument a
	/// comparison hands both sides' builders.
	case symbol(String)
	case literal(String)
	case none
	/// A configuration made with every default (`.init()`, `T.SafeDIMockConfiguration()`): each field reads as its default,
	/// an override as none and a nested configuration as a configuration of its defaults.
	case defaultConfiguration
	/// A configuration made with fields (`.init(field: …)`): the fields named, the rest default.
	case configuration([String: MockProgramValue])
	/// A function or closure value, by its index in the run's builders.
	case builder(Int)
	/// A value of the entered places' struct, by its index in the run's entered values (`MockProgramEntered`).
	case entered(Int)
	/// A value of one of SafeDI's wrappers (`Instantiator<T>`, `LazilyInstantiated<T>`, …): it only holds what it is made
	/// with, so making one is no event, and reading its instance or instantiating it runs the builder it holds.
	case wrapper(String, [MockProgramValue])
	/// A `LazilyInstantiated` (or `SendableLazilyInstantiated`), by its index in the run's lazy cells: an object whose first
	/// read of its instance runs its builder and keeps the instance for every later read, so which reads share one is
	/// what the comparison pairs.
	case lazy(Int)
	/// A tuple of two or more elements, with each element's label: it only holds its elements, so making one is no event.
	case tuple([String?], [MockProgramValue])
}

/// What a run does that the other side's run must do alike.
enum MockProgramEvent {
	case construct(type: String, labels: [String?], arguments: [MockProgramValue], instance: Int, line: Int)
	case callMember(base: MockProgramValue, member: String, labels: [String?], arguments: [MockProgramValue], instance: Int, line: Int)
	case readMember(base: MockProgramValue, member: String, instance: Int, line: Int)
	/// A call of a value the mock's caller supplied, such as an override's closure.
	case callInput(input: String, labels: [String?], arguments: [MockProgramValue], instance: Int, line: Int)
	/// An `if let` on a value the caller supplies: what each branch does, and the instance the `if` evaluates to.
	case branch(input: String, then: [MockProgramEvent], thenResult: MockProgramValue?, else: [MockProgramEvent], elseResult: MockProgramValue?, instance: Int, line: Int)

	var line: Int {
		switch self {
		case let .construct(_, _, _, _, line), let .callMember(_, _, _, _, _, line), let .readMember(_, _, _, line), let .callInput(_, _, _, _, line), let .branch(_, _, _, _, _, _, line):
			line
		}
	}
}

/// A place the entered places' model holds (`MockEnteredSlot.mockEnteredPlacesDeclaration`): made once for each distinct
/// place, so that a cycle that enters the same places again reaches the same values.
struct MockProgramPlace: Hashable {
	let slot: Int?
	let isNearestOfType: Bool
	let configured: MockProgramValue
	/// The configuration's type, where the run knows it.
	let configuredType: String?
	let isLeftOut: Bool
	let above: Int?
}

/// A value of the entered places' struct.
struct MockProgramEntered: Hashable {
	let configuration: MockProgramValue
	let top: Int?
	let isLeftOut: Bool
}

/// A scope of one run: the names a body binds, each to a value or a function.
final class MockProgramScope {
	enum Binding {
		case value(MockProgramValue)
		case function(MockProgramFunction, MockProgramScope)
	}

	let identifier: Int
	let parent: MockProgramScope?
	var bindings = [String: Binding]()
	/// The names a `let` of this scope's body binds that the run has not reached yet. Before its declaration, Swift 6.2.1
	/// reads an outer binding of the name where one exists (`let analytics = analytics` in a nested function reads the
	/// enclosing function's), and refuses the read ("use of local variable before its declaration") where none does.
	var declaredLater = Set<String>()
	/// The type each parameter of the function this scope runs is declared with, by name.
	var parameterTypes = [String: String]()

	init(identifier: Int, parent: MockProgramScope?) {
		self.identifier = identifier
		self.parent = parent
	}

	func resolve(_ name: String) -> Binding? {
		bindings[name] ?? parent?.resolve(name)
	}

	/// The type the parameter `name` resolves to is declared with, where `name` resolves to a parameter.
	func declaredParameterType(of name: String) -> String? {
		guard bindings[name] == nil else { return parameterTypes[name] }
		return parent?.declaredParameterType(of: name)
	}

	/// Whether `name`, read here, names a `let` not declared yet.
	func isDeclaredLater(_ name: String) -> Bool {
		if bindings[name] != nil {
			false
		} else if declaredLater.contains(name) {
			parent?.resolve(name) == nil
		} else {
			parent?.isDeclaredLater(name) ?? false
		}
	}
}

/// A function or closure value: its code and the scope it reads.
struct MockProgramBuilder {
	enum Code {
		case function(MockProgramFunction)
		case closure(MockProgramClosure)
		/// A method of the entered places' struct, bound to a value of it.
		case enteredMethod(String, Int)
	}

	let code: Code
	let scope: MockProgramScope
	/// The inputs the `if let`s around the builder's creation decided: true where present.
	let decided: [String: Bool]

	var codeIdentifier: String {
		switch code {
		case let .function(function): "f\(function.identifier)"
		case let .closure(closure): "c\(closure.identifier)"
		case let .enteredMethod(name, entered): "e\(name)\(entered)"
		}
	}

	var arity: Int {
		switch code {
		case let .function(function): function.parameters.count
		case let .closure(closure): closure.arity
		case .enteredMethod: 0
		}
	}

	var attributes: [String] {
		switch code {
		case let .function(function): function.attributes
		case let .closure(closure): closure.attributes
		case .enteredMethod: []
		}
	}
}

/// One side's run of a mock: its instances, builders, scopes and entered places, and the events it records.
struct MockProgramRun {
	static let callDepthLimit = 400

	let homes: [String: MockProgramFunction]
	var builders = [MockProgramBuilder]()
	var instanceCount = 0
	var scopeCount = 0
	var events = [MockProgramEvent]()
	var depth = 0
	/// The `if let`s on inputs the run is inside, and the branch each took.
	var decided = [String: Bool]()
	var places = [MockProgramPlace]()
	var placeIndex = [MockProgramPlace: Int]()
	var entered = [MockProgramEntered]()
	var enteredIndex = [MockProgramEntered: Int]()
	/// The forms of entered places the mock declared, by the name of their value with none entered.
	var enteredForms = [String: MockProgramEnteredForm]()
	/// The function whose body is running, innermost last: a closure runs in the function that wrote it.
	var functionStack = [MockProgramFunction]()
	/// The function each instance was made in, which the comparison holds to the same attributes on both sides.
	var functionOfInstance = [Int: MockProgramFunction]()
	/// Each lazy cell's type and builder, and the instance its first read made.
	var lazyCells = [(type: String, builder: MockProgramValue)]()
	var lazyInstances = [Int: MockProgramValue]()
	/// Whether a lazy cell's first read records what its builder does apart from the events around the read, in
	/// `lazyBuilds`: the proof then compares that build where its value is first compared, so a cell read earlier on one
	/// side than the other, which changes only when its value is created, is no difference. Against production, where
	/// the order is what is judged, the build stays in place.
	var detachesLazyBuilds = false
	/// What each detached first read of a lazy cell did, and the value it made.
	var lazyBuilds = [(events: [MockProgramEvent], result: MockProgramValue)]()
	/// The detached build that made each instance a lazy cell holds.
	var lazyBuildOfInstance = [Int: Int]()
	/// The types the text declares each value with, as a binding's or a parameter's.
	var declaredTypes = [MockProgramValue: Set<String>]()
	/// The type of the parameter the argument being evaluated is handed to, which names the configuration type of an
	/// `entering` handed straight to a function.
	var handedEnteredType: String?

	/// What each field of a configuration is when nothing sets it, by field name: its declared default, or `nil` where the
	/// configurations that declare a field of that name give it defaults apart (`MockProgramText.fieldDefaults`).
	var fieldDefaults = [String: MockProgramExpression?]()
	/// The lines of the root file's functions the run called: what shows an edit of a function this mock never calls.
	var calledRootFunctionLines = Set<Int>()

	/// `MockProgramText.scopeBuilderFields` of the texts this run reads.
	var scopeBuilderFields = [String: [String: MockProgramScopeBuilderField]]()

	init(homes: [String: MockProgramFunction]) {
		self.homes = homes
	}

	/// A field a configuration's value leaves unset: its declared default, evaluated where nothing is bound; a field no
	/// configuration declares is a configuration left default, and an override defaults to none.
	mutating func defaultValue(ofField member: String) throws -> MockProgramValue {
		switch fieldDefaults[member] {
		case let .some(.some(expression)):
			try evaluate(expression, in: newScope(parent: nil))
		case .some(.none):
			.symbol("the default of the field \(member)")
		case .none:
			member == "safeDIBuilder" ? .none : .defaultConfiguration
		}
	}

	func fault(_ line: Int?, _ reason: String) -> MockProgramFault {
		MockProgramFault(stage: "run", line: line, reason: reason)
	}

	/// Whether a name no scope binds names a type: a type's name starts with a capital letter, and a type the generator
	/// declares beside a mock (a configuration of a type the mock enters, `__safeDI_<Type>_MockConfiguration`) after its
	/// reserved prefix.
	static func namesAType(_ name: String) -> Bool {
		let unprefixed = name.hasPrefix("__safeDI_") ? name.dropFirst("__safeDI_".count) : Substring(name)
		return unprefixed.first?.isUppercase == true
	}

	func defect(_ line: Int?, _ reason: String) -> MockProgramFault {
		MockProgramFault(stage: "run", line: line, reason: reason, isTextDefect: true)
	}

	mutating func newScope(parent: MockProgramScope?) -> MockProgramScope {
		scopeCount += 1
		return MockProgramScope(identifier: scopeCount, parent: parent)
	}

	mutating func newInstance() -> Int {
		instanceCount += 1
		if let function = functionStack.last {
			functionOfInstance[instanceCount] = function
		}
		return instanceCount
	}

	/// The Optional types parameters of functions the mock declares, only ever called, declare values that are not `nil`
	/// with: such a parameter takes the value as its type with one Optional level fewer would (`declaredTypes` keeps them as
	/// written).
	var optionalParameterTypes = [MockProgramValue: Set<String>]()

	/// The values the text declares with a type no other declaration of them shares: a text that does not compile.
	var typeConflicts = [String]()

	/// Notes that the text declares `value` with `type`. A builder's type is checked against its code instead (`check`).
	/// A value of the caller's overrides is declared by the overrides' initializer first, and a binding of it must agree.
	mutating func declare(_ value: MockProgramValue, type: String?, line: Int = 0) {
		guard let type else { return }
		switch value {
		case .builder, .entered, .none, .defaultConfiguration, .literal, .tuple:
			return
		case .instance, .symbol, .configuration, .wrapper, .lazy:
			if case .symbol = value, let types = declaredTypes[value], !types.contains(type) {
				typeConflicts.append("line \(line): \(value) declared \(type), which is declared \(types.sorted())")
			}
			declaredTypes[value, default: []].insert(type)
		}
	}

	/// Runs `statements` in `scope`, every local function of theirs declared first, as Swift lets a local function call
	/// one declared after it, and returns the value they return: a `return`'s, or, with `implicitlyReturningLastExpression`,
	/// the last statement's where it is an expression.
	mutating func run(_ statements: [MockProgramStatement], in scope: MockProgramScope, implicitlyReturningLastExpression: Bool) throws -> MockProgramValue? {
		for case let .function(function) in statements {
			scope.bindings[function.name] = .function(function, scope)
		}
		for case let .binding(name, _, _, _) in statements {
			scope.declaredLater.insert(name)
		}
		for (index, statement) in statements.enumerated() {
			switch statement {
			case .function:
				break
			case let .enteredPlaces(form):
				enteredForms[form.noneEnteredName] = form
				scope.bindings[form.noneEnteredName] = .value(.entered(internEntered(MockProgramEntered(configuration: .literal("()"), top: nil, isLeftOut: false))))
			case let .binding(name, type, expression, line):
				let value = try evaluate(expression, in: scope)
				try check(value, declaredType: type, line: line)
				declare(value, type: type, line: line)
				scope.bindings[name] = .value(value)
				scope.declaredLater.remove(name)
			case let .returning(expression):
				return try evaluate(expression, in: scope)
			case let .expression(expression):
				let value = try evaluate(expression, in: scope)
				if implicitlyReturningLastExpression, index == statements.count - 1 {
					return value
				}
			}
		}
		return nil
	}

	/// A declared type a value must fit. A builder's declared function type must say `@Sendable` exactly where the
	/// builder's code does, so that dropping the attribute from either is seen.
	func check(_ value: MockProgramValue, declaredType: String?, line: Int) throws {
		guard let declaredType, case let .builder(index) = value else { return }
		let declaresSendable = declaredType.contains("@Sendable")
		let isSendable = builders[index].attributes.contains("@Sendable")
		guard declaresSendable == isSendable || !declaredType.contains("->") else {
			throw fault(line, "a builder bound as \(declaredType) is \(isSendable ? "" : "not ")@Sendable")
		}
	}

	mutating func evaluate(_ expression: MockProgramExpression, in scope: MockProgramScope) throws -> MockProgramValue {
		switch expression {
		case let .literal(text):
			return .literal(text)
		case .nilLiteral:
			return .none
		case let .typeName(type):
			return .literal(type)
		case let .implicitMember(name):
			guard name == "init" else { return .literal("." + name) }
			return .defaultConfiguration
		case let .name(name, line):
			guard !scope.isDeclaredLater(name) else { throw defect(line, "\(name) is read before it is declared") }
			switch scope.resolve(name) {
			case let .value(value):
				return value
			case let .function(function, definingScope):
				try checkCaptures(function.freeNames, of: name, in: definingScope, line: line)
				builders.append(MockProgramBuilder(code: .function(function), scope: definingScope, decided: decided))
				return .builder(builders.count - 1)
			case nil:
				// A type's name read as a value, such as an argument `Owner.self`; never a lowercase name.
				guard Self.namesAType(name) else { throw defect(line, "\(name) is bound nowhere") }
				return .literal(name)
			}
		case let .closure(closure):
			try checkCaptures(closure.freeNames, of: "a closure", in: scope, line: closure.line)
			builders.append(MockProgramBuilder(code: .closure(closure), scope: scope, decided: decided))
			return .builder(builders.count - 1)
		case let .optionalMember(base, member, line):
			let value = try evaluate(base, in: scope)
			guard value != .none else { return .none }
			return try read(member, of: value, line: line)
		case let .member(base, member, line):
			if let home = home(member, of: base, labels: nil, in: scope) {
				builders.append(MockProgramBuilder(code: .function(home), scope: newScope(parent: nil), decided: decided))
				return .builder(builders.count - 1)
			}
			let value = try evaluate(base, in: scope)
			return try read(member, of: value, line: line)
		case let .ifLet(name, valueExpression, then, otherwise, line):
			let value = try evaluate(valueExpression, in: scope)
			switch value {
			case .none, .defaultConfiguration:
				return try runBranch(otherwise, in: scope, line: line)
			case let .symbol(input):
				if let present = decided[input] {
					return present ? try runBranch(then, binding: name, to: value, in: scope, line: line) : try runBranch(otherwise, in: scope, line: line)
				}
				let outerEvents = events
				let outerDecided = decided
				let outerLazyInstances = lazyInstances
				events = []
				decided[input] = true
				let thenResult = try runBranchResult(then, binding: name, to: value, in: scope)
				let thenEvents = events
				let thenLazyInstances = lazyInstances
				events = []
				decided[input] = false
				lazyInstances = outerLazyInstances
				let elseResult = try runBranchResult(otherwise, binding: nil, to: nil, in: scope)
				let elseEvents = events
				let elseLazyInstances = lazyInstances
				events = outerEvents
				decided = outerDecided
				// What both branches do first, alike, is done whatever the input: it is recorded before the branch, so that
				// where a side reads the input changes nothing.
				var aligned = [Int: Int]()
				var common = 0
				while common < thenEvents.count, common < elseEvents.count, sameEvent(thenEvents[common], elseEvents[common], aligning: &aligned) {
					common += 1
				}
				events += thenEvents.prefix(common)
				// A cell both branches read first, each building it apart alike, is one value after the `if`, whichever ran. A
				// cell's build can read another cell the branches built, so the cells are aligned in the order their builds
				// finished, which puts each cell a build reads before the cell that build makes; a dictionary's order would
				// leave a cell unaligned on some runs.
				var newlyBuilt = [(thenBuild: Int, elseBuild: Int, thenMade: Int, elseMade: Int)]()
				for (cell, thenInstance) in thenLazyInstances where outerLazyInstances[cell] == nil {
					guard case let .instance(thenMade) = thenInstance, case let .instance(elseMade)? = elseLazyInstances[cell],
					      let thenBuild = lazyBuildOfInstance[thenMade], let elseBuild = lazyBuildOfInstance[elseMade]
					else { continue }
					newlyBuilt.append((thenBuild, elseBuild, thenMade, elseMade))
				}
				for (thenBuild, elseBuild, thenMade, elseMade) in newlyBuilt.sorted(by: { $0.thenBuild < $1.thenBuild })
					where lazyBuilds[thenBuild].events.count == lazyBuilds[elseBuild].events.count
				{
					var buildAligned = aligned
					var alike = true
					for (thenEvent, elseEvent) in zip(lazyBuilds[thenBuild].events, lazyBuilds[elseBuild].events) where alike {
						alike = sameEvent(thenEvent, elseEvent, aligning: &buildAligned)
					}
					guard alike else { continue }
					aligned = buildAligned
					aligned[elseMade] = thenMade
				}
				// A lazy cell keeps an instance after the `if` only where both branches read it alike.
				lazyInstances = outerLazyInstances
				for (cell, instance) in thenLazyInstances where outerLazyInstances[cell] == nil {
					if let other = elseLazyInstances[cell], sameValue(instance, other, aligned: aligned) {
						lazyInstances[cell] = instance
					}
				}
				let renamedElse = elseEvents.dropFirst(common).map { renamed($0, by: aligned) }
				let renamedElseResult = elseResult.map { renamed($0, by: aligned) }
				let thenRest = Array(thenEvents.dropFirst(common))
				if thenRest.isEmpty, renamedElse.isEmpty, let thenResult, let renamedElseResult, thenResult == renamedElseResult {
					return thenResult
				}
				let instance = newInstance()
				events.append(.branch(input: input, then: thenRest, thenResult: thenResult, else: renamedElse, elseResult: renamedElseResult, instance: instance, line: line))
				return .instance(instance)
			case .instance, .literal, .configuration, .builder, .entered, .wrapper, .lazy, .tuple:
				// An instance the mock made, or a value it wrote, is never `nil`.
				return try runBranch(then, binding: name, to: value, in: scope, line: line)
			}
		case let .call(callee, arguments, line):
			return try call(callee, arguments, in: scope, line: line)
		case let .tuple(elements):
			return try .tuple(elements.map(\.label), elements.map { try evaluate($0.value, in: scope) })
		case let .conditional(condition, then, otherwise, line):
			switch try evaluate(condition, in: scope) {
			case .literal("true"):
				return try evaluate(then, in: scope)
			case .literal("false"):
				return try evaluate(otherwise, in: scope)
			case .instance, .symbol, .literal, .none, .defaultConfiguration, .configuration, .builder, .entered, .wrapper, .lazy, .tuple:
				throw fault(line, "a condition whose value the run does not know")
			}
		}
	}

	/// Swift refuses a use of a local function or a closure that captures a `let` before its declaration, through the
	/// local functions it calls as well.
	func checkCaptures(_ freeNames: [String], of user: String, in scope: MockProgramScope, line: Int) throws {
		var visited = Set<String>()
		var pending = freeNames.map { ($0, scope) }
		while let (name, nameScope) = pending.popLast() {
			guard visited.insert(name).inserted else { continue }
			guard !nameScope.isDeclaredLater(name) else { throw defect(line, "\(user) captures \(name) before it is declared") }
			if case let .function(function, definingScope)? = nameScope.resolve(name) {
				pending += function.freeNames.map { ($0, definingScope) }
			}
		}
	}

	private mutating func runBranch(_ statements: [MockProgramStatement], binding name: String? = nil, to value: MockProgramValue? = nil, in scope: MockProgramScope, line: Int) throws -> MockProgramValue {
		guard let result = try runBranchResult(statements, binding: name, to: value, in: scope) else {
			throw fault(line, "an `if` whose branch has no value")
		}
		return result
	}

	private mutating func runBranchResult(_ statements: [MockProgramStatement], binding name: String?, to value: MockProgramValue?, in scope: MockProgramScope) throws -> MockProgramValue? {
		let branchScope = newScope(parent: scope)
		if let name, let value {
			branchScope.bindings[name] = .value(value)
		}
		return try run(statements, in: branchScope, implicitlyReturningLastExpression: true)
	}

	/// `member` of `value`: a path of an input stays an input, a configuration's field is the field or its default, and a
	/// member of an instance is read once, as an event.
	mutating func read(_ member: String, of value: MockProgramValue, line: Int) throws -> MockProgramValue {
		switch value {
		case let .symbol(path):
			return .symbol(path + "." + member)
		case .defaultConfiguration:
			return try defaultValue(ofField: member)
		case let .configuration(fields):
			if let field = fields[member] {
				return field
			}
			return try defaultValue(ofField: member)
		case let .entered(index):
			let enteredValue = entered[index]
			switch member {
			case "configuration":
				return enteredValue.configuration
			case "isLeftOut":
				return .literal(enteredValue.isLeftOut ? "true" : "false")
			case "leavingOut":
				return .entered(internEntered(MockProgramEntered(configuration: enteredValue.configuration, top: enteredValue.top, isLeftOut: true)))
			case "entering", "enteringNearest", "passing":
				builders.append(MockProgramBuilder(code: .enteredMethod(member, index), scope: newScope(parent: nil), decided: decided))
				return .builder(builders.count - 1)
			default:
				throw fault(line, "the entered places have no member \(member)")
			}
		case let .wrapper(_, arguments):
			guard member == "instance", arguments.count == 1, case let .builder(index) = arguments[0] else {
				throw fault(line, "a member \(member) of a wrapper")
			}
			return try invoke(index, labels: nil, with: [], line: line)
		case let .lazy(cell):
			guard member == "instance", case let .builder(index) = lazyCells[cell].builder else {
				throw defect(line, "a member \(member) of a lazy wrapper")
			}
			if let instance = lazyInstances[cell] {
				return instance
			}
			guard detachesLazyBuilds else {
				let instance = try invoke(index, labels: nil, with: [], line: line)
				lazyInstances[cell] = instance
				return instance
			}
			let outerEvents = events
			events = []
			let instance = try invoke(index, labels: nil, with: [], line: line)
			lazyBuilds.append((events, instance))
			events = outerEvents
			if case let .instance(made) = instance {
				lazyBuildOfInstance[made] = lazyBuilds.count - 1
			}
			lazyInstances[cell] = instance
			return instance
		case .instance, .literal:
			let instance = newInstance()
			events.append(.readMember(base: value, member: member, instance: instance, line: line))
			return .instance(instance)
		case .none, .builder:
			throw defect(line, "a member \(member) of a value that has none")
		case .tuple:
			throw fault(line, "a member \(member) of a tuple")
		}
	}

	mutating func call(_ callee: MockProgramExpression, _ arguments: [MockProgramArgument], in scope: MockProgramScope, line: Int) throws -> MockProgramValue {
		let labels = arguments.map(\.label)
		// A configuration's initializer: a value, never an event.
		if case let .implicitMember(name) = callee {
			guard name == "init" else { throw fault(line, "a call of .\(name)") }
			return try configuration(arguments, in: scope)
		}
		if case let .member(.name(typeName, _), "init", _) = callee, scope.resolve(typeName) == nil {
			return try configuration(arguments, in: scope)
		}
		if case let .name(name, _) = callee, scope.resolve(name) == nil, Self.namesModuleConfiguration(name) {
			return try configuration(arguments, in: scope)
		}
		if case let .member(.name(typeName, _), "SafeDIMockConfiguration", _) = callee, scope.resolve(typeName) == nil {
			return try configuration(arguments, in: scope)
		}
		if case let .member(.typeName(_), "SafeDIMockConfiguration", _) = callee {
			return try configuration(arguments, in: scope)
		}
		switch callee {
		case let .typeName(type):
			return try construct(type, arguments, in: scope, line: line)
		case let .name(name, _) where scope.resolve(name) == nil:
			guard Self.namesAType(name) else { throw defect(line, "a call of \(name), bound nowhere") }
			return try construct(name, arguments, in: scope, line: line)
		case let .member(base, member, _):
			if let home = home(member, of: base, labels: labels, in: scope) {
				builders.append(MockProgramBuilder(code: .function(home), scope: newScope(parent: nil), decided: decided))
				return try invoke(.builder(builders.count - 1), arguments: arguments, in: scope, line: line)
			}
			if case let .name(typeName, _) = base, scope.resolve(typeName) == nil {
				guard Self.namesAType(typeName) else { throw defect(line, "a call of \(typeName).\(member), bound nowhere") }
				// A static member of a type, such as a hand-written mock or `instantiate()`: an event, compared by name. An
				// argument of `instantiate()` that hands the parameter of its label the default a configuration made with
				// every default gives that field is the parameter's own default, which the configuration copies from the
				// declaration, so it is left out, as a call that elides the argument leaves it.
				var passed = [MockProgramArgument]()
				for argument in arguments where try member != "instantiate" || !handsConfigurationDefault(argument, in: scope) {
					passed.append(argument)
				}
				let values = try passed.map { try evaluate($0.value, in: scope) }
				let instance = newInstance()
				events.append(.callMember(base: .literal(typeName), member: member, labels: passed.map(\.label), arguments: values, instance: instance, line: line))
				return .instance(instance)
			}
			let baseValue = try evaluate(base, in: scope)
			switch baseValue {
			case let .wrapper(_, wrapped):
				guard member == "instantiate", wrapped.count == 1, case let .builder(index) = wrapped[0] else {
					throw fault(line, "a call of \(member) on a wrapper")
				}
				let values = try arguments.map { try evaluate($0.value, in: scope) }
				return try invoke(index, labels: nil, with: values, line: line)
			case .instance, .literal:
				let values = try arguments.map { try evaluate($0.value, in: scope) }
				let instance = newInstance()
				events.append(.callMember(base: baseValue, member: member, labels: labels, arguments: values, instance: instance, line: line))
				return .instance(instance)
			case .defaultConfiguration:
				// A field of a configuration made with every default, called: the default the configuration declares, named
				// by the configuration's type where the text spells it, or where the entered places it is read from type it.
				let values = try arguments.map { try evaluate($0.value, in: scope) }
				let instance = newInstance()
				events.append(.callInput(input: "\(defaultConfigurationType(of: base, in: scope) ?? "a default configuration").\(member)", labels: labels, arguments: values, instance: instance, line: line))
				return .instance(instance)
			case let .configuration(fields) where fields[MockProgramScopeBuilderField.noScopeLabel] != nil:
				return try invokeNoScopeField(member, of: fields, arguments: arguments, in: scope, line: line)
			case .symbol, .none, .configuration, .builder, .entered, .lazy, .tuple:
				break
			}
		case .name, .call, .closure, .ifLet, .conditional, .literal, .nilLiteral, .implicitMember, .optionalMember, .tuple:
			break
		}
		let calleeValue = try evaluate(callee, in: scope)
		return try invoke(calleeValue, arguments: arguments, in: scope, line: line)
	}

	/// Calls `calleeValue` with `arguments`, evaluated in `scope`.
	mutating func invoke(_ calleeValue: MockProgramValue, arguments: [MockProgramArgument], in scope: MockProgramScope, line: Int) throws -> MockProgramValue {
		let labels = arguments.map(\.label)
		switch calleeValue {
		case let .builder(index):
			let builder = builders[index]
			if case let .enteredMethod(name, entered) = builder.code {
				return try callEnteredMethod(name, of: entered, arguments: arguments, in: scope, line: line)
			}
			var parameterTypes = [String?](repeating: nil, count: arguments.count)
			if case let .function(function) = builder.code, function.parameters.count == arguments.count {
				parameterTypes = function.parameters.map(\.type)
			}
			var values = [MockProgramValue]()
			for (argument, parameterType) in zip(arguments, parameterTypes) {
				handedEnteredType = parameterType
				defer { handedEnteredType = nil }
				try values.append(evaluate(argument.value, in: scope))
			}
			return try invoke(index, labels: labels, with: values, line: line)
		case let .symbol(input):
			let values = try arguments.map { try evaluate($0.value, in: scope) }
			let instance = newInstance()
			events.append(.callInput(input: input, labels: labels, arguments: values, instance: instance, line: line))
			return .instance(instance)
		case .instance:
			// A function an `if let` or `??` chose between the caller's and a default: its call is an event on that value.
			let values = try arguments.map { try evaluate($0.value, in: scope) }
			let instance = newInstance()
			events.append(.callMember(base: calleeValue, member: "callAsFunction", labels: labels, arguments: values, instance: instance, line: line))
			return .instance(instance)
		case .literal, .none, .defaultConfiguration, .configuration, .entered, .wrapper, .lazy, .tuple:
			throw defect(line, "a call of a value that is no function")
		}
	}

	/// Runs builder `index` with `values`, as a call with `labels` does: a function's labels must be its parameters'.
	mutating func invoke(_ index: Int, labels: [String?]?, with values: [MockProgramValue], line: Int) throws -> MockProgramValue {
		let builder = builders[index]
		guard depth < Self.callDepthLimit else { throw fault(line, "calls nested deeper than \(Self.callDepthLimit)") }
		depth += 1
		defer { depth -= 1 }
		let outerDecided = decided
		decided = builder.decided
		defer { decided = outerDecided }
		let scope = newScope(parent: builder.scope)
		switch builder.code {
		case let .function(function):
			guard values.count == function.parameters.count, labels.map({ $0 == function.parameters.map(\.label) }) ?? true else {
				throw defect(line, "a call of \(function.name) that does not fit its parameters")
			}
			// A home is a static function of its type's extension, where a name no scope binds is the type's own member or the
			// module's, such as a default value the user's code declares: an input both sides read, never a defect.
			if function.isInRootFile {
				calledRootFunctionLines.insert(function.line)
			}
			if let homeType = function.homeType {
				for name in function.freeNames where scope.resolve(name) == nil && !Self.namesAType(name) {
					scope.bindings[name] = .value(.symbol(homeType + "." + name))
				}
			}
			for (parameter, value) in zip(function.parameters, values) {
				let bound = try bound(value, toParameterOfType: parameter.type, line: line)
				// A parameter of a function the mock declares, which is only ever called, declares a value that is not `nil` with
				// one Optional level fewer: `T?` takes it as `T` would, so the other side's `T` declares the same value. A
				// caller handing `nil` gives another value, which the comparison sees.
				declare(bound, type: parameter.type)
				if function.isOnlyCalled, let type = parameter.type, type.hasSuffix("?"), !type.hasSuffix("??"), bound != .none {
					optionalParameterTypes[bound, default: []].insert(type)
				}
				scope.bindings[parameter.name] = .value(bound)
				scope.parameterTypes[parameter.name] = parameter.type
			}
			functionStack.append(function)
			defer { functionStack.removeLast() }
			guard let result = try run(function.body, in: scope, implicitlyReturningLastExpression: function.body.count == 1) else {
				throw fault(function.line, "\(function.name) returns no value")
			}
			return result
		case let .closure(closure):
			guard values.count == closure.arity else { throw defect(line, "a closure called with \(values.count) arguments, which takes \(closure.arity)") }
			let names = closure.parameterNames ?? (0..<closure.anonymousParameterCount).map { "$\($0)" }
			for (name, value) in zip(names, values) {
				scope.bindings[name] = .value(value)
			}
			// `{}`: a closure of `Void`.
			guard !closure.body.isEmpty else { return .literal("()") }
			guard let result = try run(closure.body, in: scope, implicitlyReturningLastExpression: true) else {
				throw fault(closure.line, "a closure returns no value")
			}
			return result
		case .enteredMethod:
			throw fault(line, "a method of the entered places handed on")
		}
	}

	/// `value` bound to a parameter of `type`: a value of the entered places' struct takes the configuration type the
	/// parameter names, which an `entering` that looks for the nearest of its type reads.
	mutating func bound(_ value: MockProgramValue, toParameterOfType type: String?, line: Int) throws -> MockProgramValue {
		try check(value, declaredType: type, line: line)
		guard let type, case let .entered(index) = value, let top = entered[index].top, places[top].configuredType == nil,
		      let form = enteredForms.values.first(where: { type.hasPrefix($0.enteredTypeName + "<") }), type.hasSuffix(">")
		else { return value }
		let configurationType = String(type.dropFirst(form.enteredTypeName.count + 1).dropLast())
		let place = places[top]
		let typed = internPlace(MockProgramPlace(slot: place.slot, isNearestOfType: place.isNearestOfType, configured: place.configured, configuredType: configurationType, isLeftOut: place.isLeftOut, above: place.above))
		let value = entered[index]
		return .entered(internEntered(MockProgramEntered(configuration: value.configuration, top: typed, isLeftOut: value.isLeftOut)))
	}

	private mutating func configuration(_ arguments: [MockProgramArgument], in scope: MockProgramScope) throws -> MockProgramValue {
		guard !arguments.isEmpty else { return .defaultConfiguration }
		// A builder of a public mock's places made from a builder that takes nothing: the type of the parameter it is handed
		// to names the builder, whose fields `invokeNoScopeField` reads. Handed to a mock the texts do not declare (another
		// type's `__safeDI_mock`, an event), it is a value that event takes, as any configuration is, and no field of it is
		// called here.
		let handedType = handedEnteredType
		if arguments.map(\.label) == [MockProgramScopeBuilderField.noScopeLabel], let builderType = handedType.flatMap({ scopeBuilderType(named: $0) }) {
			return try .configuration([MockProgramScopeBuilderField.noScopeLabel: evaluate(arguments[0].value, in: scope), MockProgramScopeBuilderField.scopeField: .literal(builderType)])
		}
		var fields = [String: MockProgramValue]()
		for argument in arguments {
			guard let label = argument.label else { throw fault(nil, "a configuration made with an unlabeled argument") }
			fields[label] = try evaluate(argument.value, in: scope)
		}
		return .configuration(fields)
	}

	/// The whole name of the type that nests the builder of places `type` spells (`Panel.SafeDIMockScope_Service` of
	/// `Panel.SafeDIMockScope_Service.__safeDI_Builder<any Service>`), where the texts declare that builder.
	func scopeBuilderType(named type: String) -> String? {
		let withoutGenerics = type.firstIndex(of: "<").map { String(type[..<$0]) } ?? type
		let suffix = "." + MockProgramScopeBuilderField.builderTypeName
		guard withoutGenerics.hasSuffix(suffix) else { return nil }
		let nesting = String(withoutGenerics.dropLast(suffix.count))
		if scopeBuilderFields[nesting] != nil {
			return nesting
		}
		let candidates = scopeBuilderFields.keys.filter { $0.hasSuffix("." + nesting) }
		return candidates.count == 1 ? candidates.first : nil
	}

	/// Calls the field `member` of a builder of places made from `builder`, which takes nothing: each field ignores what it
	/// is handed, and gives what `builder` builds or the builder of the places beneath made from `builder` too.
	private mutating func invokeNoScopeField(_ member: String, of fields: [String: MockProgramValue], arguments: [MockProgramArgument], in scope: MockProgramScope, line: Int) throws -> MockProgramValue {
		guard let builder = fields[MockProgramScopeBuilderField.noScopeLabel], case let .literal(builderType)? = fields[MockProgramScopeBuilderField.scopeField],
		      let field = scopeBuilderFields[builderType]?[member]
		else { throw fault(line, "a call of \(member) that no builder of places declares") }
		for argument in arguments {
			_ = try evaluate(argument.value, in: scope)
		}
		switch field {
		case .built:
			return try invoke(builder, arguments: [], in: scope, line: line)
		case let .nested(nestedType):
			return .configuration([MockProgramScopeBuilderField.noScopeLabel: builder, MockProgramScopeBuilderField.scopeField: .literal(nestedType)])
		}
	}

	/// SafeDI's wrappers of a builder, whose values `MockProgramValue.wrapper` holds.
	static let wrapperTypeNames: Set<String> = ["Instantiator", "ErasedInstantiator", "SendableInstantiator", "SendableErasedInstantiator", "LazilyInstantiated", "SendableLazilyInstantiated"]

	private mutating func construct(_ type: String, _ arguments: [MockProgramArgument], in scope: MockProgramScope, line: Int) throws -> MockProgramValue {
		if let open = type.firstIndex(of: "<"), Self.wrapperTypeNames.contains(String(type[..<open])) {
			let values = try arguments.map { try evaluate($0.value, in: scope) }
			if type.hasPrefix("LazilyInstantiated<") || type.hasPrefix("SendableLazilyInstantiated<") {
				guard values.count == 1 else { throw fault(line, "a lazy wrapper made with \(values.count) arguments") }
				lazyCells.append((type, values[0]))
				return .lazy(lazyCells.count - 1)
			}
			return .wrapper(type, values)
		}
		// An initializer a production file declares (`MockProgramText.productionAsHomes`) runs inlined, as a home does: the
		// seam's initializer as its caller calls it, and the plain one that forwards to it.
		let labelsKey = "(" + arguments.map { ($0.label ?? "_") + ":" }.joined() + ")"
		if let home = homes[type + "." + MockProgramText.productionInitializerName + labelsKey] {
			let values = try arguments.map { try evaluate($0.value, in: scope) }
			builders.append(MockProgramBuilder(code: .function(home), scope: newScope(parent: nil), decided: decided))
			return try invoke(builders.count - 1, labels: arguments.map(\.label), with: values, line: line)
		}
		// A type only generated code names (a seam's carrier): it holds what it is made with, as a configuration does, so
		// a change of its shape between releases is no change of the program.
		if Self.namesGeneratedType(type) {
			var fields = [String: MockProgramValue]()
			for argument in arguments {
				guard let label = argument.label else { throw fault(line, "a generated \(type) made with an unlabeled argument") }
				fields[label] = try evaluate(argument.value, in: scope)
			}
			return .configuration(fields)
		}
		// An initializer handed the field of its configuration made with every default, by the parameter's label, is handed
		// the parameter's own default, which the configuration copies from the declaration: it is left out, as a call that
		// elides the argument leaves it (as for `instantiate()`, `handsConfigurationDefault(_:in:)`).
		var passed = [MockProgramArgument]()
		for argument in arguments where try !handsConfigurationDefault(argument, in: scope) {
			passed.append(argument)
		}
		let values = try passed.map { try evaluate($0.value, in: scope) }
		let instance = newInstance()
		events.append(.construct(type: type, labels: passed.map(\.label), arguments: values, instance: instance, line: line))
		return .instance(instance)
	}

	/// Whether `type`'s own name, after its generic arguments are dropped, is one only SafeDI's generated code declares.
	static func namesGeneratedType(_ type: String) -> Bool {
		let withoutGenerics = type.firstIndex(of: "<").map { String(type[..<$0]) } ?? type
		return withoutGenerics.split(separator: ".").last?.hasPrefix("__safeDI_") == true
	}

	/// Whether `argument` reads, by its own label, the field of a configuration made with every default
	/// (`title: __safeDI_entered.configuration.title` where the places hold `.init()`, or
	/// `flag: Badge.SafeDIMockConfiguration().flag`): the default that configuration gives the field. Only a chain of
	/// members is read, rooted at a name or at a configuration made with no argument, which does nothing.
	mutating func handsConfigurationDefault(_ argument: MockProgramArgument, in scope: MockProgramScope) throws -> Bool {
		guard let label = argument.label, case let .member(base, member, _) = argument.value, member == label else { return false }
		var current = base
		while case let .member(inner, _, _) = current {
			current = inner
		}
		switch current {
		case let .name(name, _):
			guard scope.resolve(name) != nil else { return false }
		case let .call(.member(_, callee, _), arguments, _) where arguments.isEmpty && (callee == "SafeDIMockConfiguration" || callee == "init"):
			break
		case let .call(.implicitMember("init"), arguments, _) where arguments.isEmpty:
			break
		case .name, .literal, .nilLiteral, .member, .optionalMember, .implicitMember, .call, .typeName, .closure, .ifLet, .conditional, .tuple:
			return false
		}
		let eventCount = events.count
		defer { events.removeSubrange(eventCount...) }
		return try evaluate(base, in: scope) == .defaultConfiguration
	}

	/// The home `member` names on the type `base` spells, by the labels of the call where the type declares several of its
	/// name: `base` spelled as the extension that declares the home spells its type, whole (`Feature.Gadget`, the home
	/// `extension Feature.Gadget` declares), its first name bound nowhere in `scope`.
	func home(_ member: String, of base: MockProgramExpression, labels: [String?]?, in scope: MockProgramScope) -> MockProgramFunction? {
		var components = [String]()
		var current = base
		while case let .member(inner, name, _) = current {
			components.insert(name, at: 0)
			current = inner
		}
		guard case let .name(first, _) = current, scope.resolve(first) == nil else { return nil }
		let type = ([first] + components).joined(separator: ".")
		if let labels, let home = homes[type + "." + member + "(" + labels.map { ($0 ?? "_") + ":" }.joined() + ")"] {
			return home
		}
		return homes[type + "." + member]
	}

	// MARK: Branches alike

	/// Whether two events one run recorded in the two branches of one `if let` do the same, with the instances the second
	/// branch made named by those the first made (`aligning`, which the match extends).
	func sameEvent(_ first: MockProgramEvent, _ second: MockProgramEvent, aligning aligned: inout [Int: Int]) -> Bool {
		func same(_ firstValues: [MockProgramValue], _ secondValues: [MockProgramValue]) -> Bool {
			firstValues.count == secondValues.count && zip(firstValues, secondValues).allSatisfy { sameValue($0, $1, aligned: aligned) }
		}
		func align(_ firstInstance: Int, _ secondInstance: Int) -> Bool {
			aligned[secondInstance] = firstInstance
			return true
		}
		switch (first, second) {
		case let (.construct(firstType, firstLabels, firstArguments, firstInstance, _), .construct(secondType, secondLabels, secondArguments, secondInstance, _)):
			return firstType == secondType && firstLabels == secondLabels && same(firstArguments, secondArguments) && align(firstInstance, secondInstance)
		case let (.callMember(firstBase, firstMember, firstLabels, firstArguments, firstInstance, _), .callMember(secondBase, secondMember, secondLabels, secondArguments, secondInstance, _)):
			return firstMember == secondMember && firstLabels == secondLabels && sameValue(firstBase, secondBase, aligned: aligned) && same(firstArguments, secondArguments) && align(firstInstance, secondInstance)
		case let (.readMember(firstBase, firstMember, firstInstance, _), .readMember(secondBase, secondMember, secondInstance, _)):
			return firstMember == secondMember && sameValue(firstBase, secondBase, aligned: aligned) && align(firstInstance, secondInstance)
		case let (.callInput(firstInput, firstLabels, firstArguments, firstInstance, _), .callInput(secondInput, secondLabels, secondArguments, secondInstance, _)):
			return firstInput == secondInput && firstLabels == secondLabels && same(firstArguments, secondArguments) && align(firstInstance, secondInstance)
		case let (.branch(firstInput, firstThen, firstThenResult, firstElse, firstElseResult, firstInstance, _), .branch(secondInput, secondThen, secondThenResult, secondElse, secondElseResult, secondInstance, _)):
			guard firstInput == secondInput, firstThen.count == secondThen.count, firstElse.count == secondElse.count else { return false }
			for (firstEvent, secondEvent) in zip(firstThen, secondThen) where !sameEvent(firstEvent, secondEvent, aligning: &aligned) {
				return false
			}
			for (firstEvent, secondEvent) in zip(firstElse, secondElse) where !sameEvent(firstEvent, secondEvent, aligning: &aligned) {
				return false
			}
			guard sameOptionalValue(firstThenResult, secondThenResult, aligned: aligned), sameOptionalValue(firstElseResult, secondElseResult, aligned: aligned) else { return false }
			return align(firstInstance, secondInstance)
		case (.construct, _), (.callMember, _), (.readMember, _), (.callInput, _), (.branch, _):
			return false
		}
	}

	private func sameOptionalValue(_ first: MockProgramValue?, _ second: MockProgramValue?, aligned: [Int: Int]) -> Bool {
		switch (first, second) {
		case (nil, nil): true
		case let (first?, second?): sameValue(first, second, aligned: aligned)
		case (nil, _?), (_?, nil): false
		}
	}

	/// Whether two values the branches of one `if let` hold are one value: instances as aligned, and builders of one code
	/// that capture the same values.
	func sameValue(_ first: MockProgramValue, _ second: MockProgramValue, aligned: [Int: Int]) -> Bool {
		switch (first, second) {
		case let (.instance(firstInstance), .instance(secondInstance)):
			return firstInstance == secondInstance || aligned[secondInstance] == firstInstance
		case let (.builder(firstBuilder), .builder(secondBuilder)):
			guard firstBuilder != secondBuilder else { return true }
			let firstCode = builders[firstBuilder]
			let secondCode = builders[secondBuilder]
			guard firstCode.codeIdentifier == secondCode.codeIdentifier else { return false }
			let firstCaptures = capturedValues(of: firstCode)
			let secondCaptures = capturedValues(of: secondCode)
			guard firstCaptures.count == secondCaptures.count else { return false }
			return zip(firstCaptures, secondCaptures).allSatisfy { $0.name == $1.name && sameOptionalValue($0.value, $1.value, aligned: aligned) }
		case let (.wrapper(firstType, firstArguments), .wrapper(secondType, secondArguments)):
			return firstType == secondType && firstArguments.count == secondArguments.count && zip(firstArguments, secondArguments).allSatisfy { sameValue($0, $1, aligned: aligned) }
		case let (.configuration(firstFields), .configuration(secondFields)):
			return Set(firstFields.keys) == Set(secondFields.keys) && firstFields.keys.allSatisfy { sameOptionalValue(firstFields[$0], secondFields[$0], aligned: aligned) }
		case let (.lazy(firstCell), .lazy(secondCell)):
			return firstCell == secondCell
		case let (.tuple(firstLabels, firstElements), .tuple(secondLabels, secondElements)):
			return firstLabels == secondLabels && zip(firstElements, secondElements).allSatisfy { sameValue($0, $1, aligned: aligned) }
		case (.lazy, _), (.instance, _), (.builder, _), (.wrapper, _), (.configuration, _), (.symbol, _), (.literal, _), (.none, _), (.defaultConfiguration, _), (.entered, _), (.tuple, _):
			return first == second
		}
	}

	/// The values a builder's code reads from its scopes, by name, in its free names' order: a function bound in a scope
	/// reads as no value.
	func capturedValues(of builder: MockProgramBuilder) -> [(name: String, value: MockProgramValue?)] {
		let names: [String] = switch builder.code {
		case let .function(function): function.freeNames
		case let .closure(closure): closure.freeNames
		case .enteredMethod: []
		}
		return names.map { name in
			switch builder.scope.resolve(name) {
			case let .value(value): (name, value)
			case .function, nil: (name, nil)
			}
		}
	}

	/// `event` with each instance `renaming` names renamed.
	func renamed(_ event: MockProgramEvent, by renaming: [Int: Int]) -> MockProgramEvent {
		func values(_ values: [MockProgramValue]) -> [MockProgramValue] {
			values.map { renamed($0, by: renaming) }
		}
		func instance(_ instance: Int) -> Int {
			renaming[instance] ?? instance
		}
		switch event {
		case let .construct(type, labels, arguments, made, line):
			return .construct(type: type, labels: labels, arguments: values(arguments), instance: instance(made), line: line)
		case let .callMember(base, member, labels, arguments, made, line):
			return .callMember(base: renamed(base, by: renaming), member: member, labels: labels, arguments: values(arguments), instance: instance(made), line: line)
		case let .readMember(base, member, made, line):
			return .readMember(base: renamed(base, by: renaming), member: member, instance: instance(made), line: line)
		case let .callInput(input, labels, arguments, made, line):
			return .callInput(input: input, labels: labels, arguments: values(arguments), instance: instance(made), line: line)
		case let .branch(input, then, thenResult, otherwise, elseResult, made, line):
			return .branch(input: input, then: then.map { renamed($0, by: renaming) }, thenResult: thenResult.map { renamed($0, by: renaming) }, else: otherwise.map { renamed($0, by: renaming) }, elseResult: elseResult.map { renamed($0, by: renaming) }, instance: instance(made), line: line)
		}
	}

	/// `value` with each instance `renaming` names renamed. A builder keeps its index: the instances it captures are read
	/// through its scope when it runs, and the comparison relates them there.
	func renamed(_ value: MockProgramValue, by renaming: [Int: Int]) -> MockProgramValue {
		switch value {
		case let .instance(instance):
			.instance(renaming[instance] ?? instance)
		case let .wrapper(type, arguments):
			.wrapper(type, arguments.map { renamed($0, by: renaming) })
		case let .configuration(fields):
			.configuration(fields.mapValues { renamed($0, by: renaming) })
		case let .tuple(labels, elements):
			.tuple(labels, elements.map { renamed($0, by: renaming) })
		case .builder, .symbol, .literal, .none, .defaultConfiguration, .entered, .lazy:
			value
		}
	}

	// MARK: The entered places

	mutating func internEntered(_ value: MockProgramEntered) -> Int {
		if let index = enteredIndex[value] {
			return index
		}
		entered.append(value)
		enteredIndex[value] = entered.count - 1
		return entered.count - 1
	}

	mutating func internPlace(_ place: MockProgramPlace) -> Int {
		if let index = placeIndex[place] {
			return index
		}
		places.append(place)
		placeIndex[place] = places.count - 1
		return places.count - 1
	}

	/// Whether the place at `index` or one above it was entered under `slot`.
	func has(_ index: Int, _ slot: Int) -> Bool {
		var current: Int? = index
		while let place = current {
			if places[place].slot == slot {
				return true
			}
			current = places[place].above
		}
		return false
	}

	/// The nearest place of `type` at or above `top` entered for the nearest of its type, as `nearest(_:)` finds it.
	func nearest(ofType type: String?, from top: Int?) -> Int? {
		var current = top
		while let place = current {
			if places[place].isNearestOfType {
				guard let type, let configuredType = places[place].configuredType else { return nil }
				if configuredType == type {
					return places[place].isLeftOut ? nil : place
				}
			}
			current = places[place].above
		}
		return nil
	}

	private mutating func callEnteredMethod(_ name: String, of index: Int, arguments: [MockProgramArgument], in scope: MockProgramScope, line: Int) throws -> MockProgramValue {
		let base = entered[index]
		switch name {
		case "entering":
			guard (2...4).contains(arguments.count), arguments[0].label == nil, arguments[1].label == nil,
			      case let .literal(slotText) = arguments[0].value, let slot = Int(slotText)
			else { throw defect(line, "an `entering` the generator never writes") }
			// `nearestOfType:`, then `keepsHanded:`, each `true` or `false` where written.
			var flags = ["nearestOfType": false, "keepsHanded": false]
			for (offset, argument) in arguments.dropFirst(2).enumerated() {
				guard let label = argument.label, label == ["nearestOfType", "keepsHanded"][offset], case let .literal(flag) = argument.value, flag == "true" || flag == "false" else {
					throw defect(line, "an `entering` the generator never writes")
				}
				flags[label] = flag == "true"
			}
			let nearestOfType = flags["nearestOfType"] == true
			// A place that keeps what it is handed reads no nearest place, but is the nearest of its type for those beneath,
			// unless the places it is entered from were entered left out.
			let readsNearest = nearestOfType && (flags["keepsHanded"] != true || base.isLeftOut)
			let handedType = Self.configurationType(of: arguments[1].value) ?? enteredConfigurationType(of: handedEnteredType)
			if let top = base.top, has(top, slot) {
				var place = top
				while places[place].slot != slot, let above = places[place].above {
					place = above
				}
				let found = places[place]
				if handedType == nil || found.configuredType == nil || found.configuredType == handedType {
					let configuration = try found.isLeftOut ? evaluate(arguments[1].value, in: scope) : found.configured
					return .entered(internEntered(MockProgramEntered(configuration: configuration, top: place, isLeftOut: found.isLeftOut)))
				}
			}
			if readsNearest {
				guard let handedType else { throw fault(line, "an `entering` of the nearest of a type the comparator cannot name") }
				if let nearest = nearest(ofType: handedType, from: base.top) {
					let configuration = places[nearest].configured
					let place = internPlace(MockProgramPlace(slot: slot, isNearestOfType: true, configured: configuration, configuredType: handedType, isLeftOut: false, above: base.top))
					return .entered(internEntered(MockProgramEntered(configuration: configuration, top: place, isLeftOut: false)))
				}
			}
			let configuration = try evaluate(arguments[1].value, in: scope)
			let place = internPlace(MockProgramPlace(slot: slot, isNearestOfType: nearestOfType, configured: configuration, configuredType: handedType, isLeftOut: base.isLeftOut, above: base.top))
			return .entered(internEntered(MockProgramEntered(configuration: configuration, top: place, isLeftOut: base.isLeftOut)))
		case "enteringNearest":
			guard arguments.count == 1, arguments[0].label == nil else { throw defect(line, "an `enteringNearest` the generator never writes") }
			let configuration = try evaluate(arguments[0].value, in: scope)
			let place = internPlace(MockProgramPlace(slot: nil, isNearestOfType: true, configured: configuration, configuredType: Self.configurationType(of: arguments[0].value), isLeftOut: base.isLeftOut, above: base.top))
			return .entered(internEntered(MockProgramEntered(configuration: configuration, top: place, isLeftOut: base.isLeftOut)))
		case "passing":
			guard arguments.count == 1, arguments[0].label == nil else { throw defect(line, "a `passing` the generator never writes") }
			let configuration = try evaluate(arguments[0].value, in: scope)
			return .entered(internEntered(MockProgramEntered(configuration: configuration, top: base.top, isLeftOut: base.isLeftOut)))
		default:
			throw fault(line, "the entered places have no method \(name)")
		}
	}

	/// `T` of a parameter type `__safeDI_Entered<T>` (or the `Sendable` form's).
	func enteredConfigurationType(of parameterType: String?) -> String? {
		guard let parameterType, parameterType.hasSuffix(">"), let form = enteredForms.values.first(where: { parameterType.hasPrefix($0.enteredTypeName + "<") }) else { return nil }
		return String(parameterType.dropFirst(form.enteredTypeName.count + 1).dropLast())
	}

	/// The configuration type an expression spells, where it makes one: `T.SafeDIMockConfiguration()`.
	/// A public mock's configuration of a type, which its module declares: `__safeDI_T_MockConfiguration`.
	static func namesModuleConfiguration(_ name: String) -> Bool {
		name.hasPrefix("__safeDI_") && name.hasSuffix("_MockConfiguration")
	}

	/// The type of the configuration made with every default that `expression` reads: the type its text spells, or the
	/// configuration type of the entered places whose `configuration` it reads (`__safeDI_entered.configuration`), as the
	/// function parameter that holds them declares it, so that a default read through the places is named as the same
	/// default spelled out is.
	func defaultConfigurationType(of expression: MockProgramExpression, in scope: MockProgramScope) -> String? {
		if let type = Self.configurationType(of: expression) {
			return type
		}
		guard case let .member(.name(name, _), "configuration", _) = expression, let type = scope.declaredParameterType(of: name),
		      let form = enteredForms.values.first(where: { type.hasPrefix($0.enteredTypeName + "<") }), type.hasSuffix(">")
		else { return nil }
		return String(type.dropFirst(form.enteredTypeName.count + 1).dropLast())
	}

	static func configurationType(of expression: MockProgramExpression) -> String? {
		if case let .call(.name(name, _), _, _) = expression, namesModuleConfiguration(name) {
			return name
		}
		guard case let .call(.member(base, "SafeDIMockConfiguration", _), _, _) = expression else { return nil }
		switch base {
		case let .name(name, _): return name + ".SafeDIMockConfiguration"
		case let .typeName(name): return name + ".SafeDIMockConfiguration"
		case let .member(_, name, _): return name + ".SafeDIMockConfiguration"
		case .literal, .nilLiteral, .implicitMember, .call, .closure, .ifLet, .conditional, .optionalMember, .tuple: return nil
		}
	}
}
