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

/// The families of `GraphFuzzerSpellingDraw` beside `spellingAtPlace`: a value that reaches its reader in two forms, and
/// receives that wrap the value above them.
extension GraphFuzzerSpellingDraw {
	/// How a type holds `service`, which the types beneath it receive.
	enum Holding: String, CaseIterable, Sendable {
		case value
		case lazy
		case sendableLazy
		case forwarded
		case forwardedLazy
		case onlyIfAvailable
		case none

		var isForwarded: Bool {
			self == .forwarded || self == .forwardedLazy
		}

		var isLazy: Bool {
			self == .lazy || self == .sendableLazy || self == .forwardedLazy
		}

		/// The spelling of the property that holds a `type`.
		func spelling(of type: String) -> String {
			switch self {
			case .value, .forwarded, .none: type
			case .lazy, .forwardedLazy: "LazilyInstantiated<\(type)>"
			case .sendableLazy: "SendableLazilyInstantiated<\(type)>"
			case .onlyIfAvailable: "\(type)?"
			}
		}

		/// The property, or `nil` for `none`. `fulfillment` is what its attribute says of the type that fulfills it.
		func member(of type: String, fulfillment: String = "") -> Member? {
			let attribute = switch self {
			case .value, .lazy, .sendableLazy: "@Instantiated" + (fulfillment.isEmpty ? "" : "(\(fulfillment))")
			case .forwarded, .forwardedLazy: "@Forwarded"
			case .onlyIfAvailable: "@Instantiated(\(fulfillment.isEmpty ? "" : "\(fulfillment), ")onlyIfAvailable: true)"
			case .none: ""
			}
			return self == .none ? nil : Member(attribute: attribute, label: "service", type: spelling(of: type))
		}

		/// What the type is built with, `value` being the object to hold.
		func arguments(holding value: String) -> String {
			switch self {
			case .forwarded: value
			case .forwardedLazy: "LazilyInstantiated { \(value) }"
			case .value, .lazy, .sendableLazy, .onlyIfAvailable, .none: ""
			}
		}

		/// The object that `holder` holds.
		func object(of holder: String) -> String {
			"\(holder).service" + (isLazy ? ".instance" : "")
		}
	}

	/// How a type holds another it builds.
	enum Building: String, CaseIterable, Sendable {
		case value
		case instantiator
		case sendableInstantiator

		func member(_ label: String, _ type: String) -> Member {
			let spelling = switch self {
			case .value: type
			case .instantiator: "Instantiator<\(type)>"
			case .sendableInstantiator: "SendableInstantiator<\(type)>"
			}
			return Member(attribute: "@Instantiated", label: label, type: spelling)
		}

		func object(_ expression: String) -> String {
			self == .value ? expression : "\(expression).instantiate()"
		}

		static func building(sendably: Bool) -> Building {
			sendably ? .sendableInstantiator : .instantiator
		}
	}

	// MARK: Two forms above one read

	/// How `Reader` reads the `service` above it.
	private enum Reading: String, CaseIterable {
		case required
		case onlyIfAvailable
		case lazy
		case lazyOnlyIfAvailable
		case sendableLazyOnlyIfAvailable
		case renamedToProtocol
		case renamedOnlyIfAvailable
		case erased
		case erasedUnderItsOwnLabelOnlyIfAvailable

		var member: Member {
			let rename = "fulfilledByDependencyNamed: \"service\", ofType: Service.self"
			return switch self {
			case .required: Member(attribute: "@Received", label: "service", type: "Service")
			case .onlyIfAvailable: Member(attribute: "@Received(onlyIfAvailable: true)", label: "service", type: "Service?")
			case .lazy: Member(attribute: "@Received", label: "service", type: "LazilyInstantiated<Service>")
			case .lazyOnlyIfAvailable: Member(attribute: "@Received(onlyIfAvailable: true)", label: "service", type: "LazilyInstantiated<Service>?")
			case .sendableLazyOnlyIfAvailable: Member(attribute: "@Received(onlyIfAvailable: true)", label: "service", type: "SendableLazilyInstantiated<Service>?")
			case .renamedToProtocol: Member(attribute: "@Received(\(rename))", label: "renamed", type: "any Serving")
			case .renamedOnlyIfAvailable: Member(attribute: "@Received(\(rename), onlyIfAvailable: true)", label: "renamed", type: "Service?")
			case .erased: Member(attribute: "@Received(\(rename), erasedToConcreteExistential: true)", label: "renamed", type: "AnyServing")
			case .erasedUnderItsOwnLabelOnlyIfAvailable: Member(attribute: "@Received(\(rename), erasedToConcreteExistential: true, onlyIfAvailable: true)", label: "service", type: "AnyServing?")
			}
		}

		/// Whether the value `holding` holds has the form this reads, so that a read only if available isn’t `nil`.
		func reads(_ holding: Holding) -> Bool {
			switch self {
			case .required, .onlyIfAvailable, .renamedToProtocol, .renamedOnlyIfAvailable, .erased, .erasedUnderItsOwnLabelOnlyIfAvailable: holding != .none
			case .lazy, .lazyOnlyIfAvailable: holding == .lazy || holding == .forwardedLazy
			case .sendableLazyOnlyIfAvailable: holding == .sendableLazy
			}
		}

		/// The object that `reader` read, of `AnyObject?`.
		func object(of reader: String) -> String {
			let expression = "\(reader).\(member.label)"
			return switch self {
			case .required, .onlyIfAvailable, .renamedToProtocol, .renamedOnlyIfAvailable: "(\(expression) as AnyObject?)"
			case .lazy, .lazyOnlyIfAvailable: "((\(expression) as LazilyInstantiated<Service>?)?.instance as AnyObject?)"
			case .sendableLazyOnlyIfAvailable: "((\(expression) as SendableLazilyInstantiated<Service>?)?.instance as AnyObject?)"
			case .erased, .erasedUnderItsOwnLabelOnlyIfAvailable: "((\(expression) as AnyServing?)?.wrapped as AnyObject?)"
			}
		}
	}

	/// `Left` and `Right` each hold `service` their way and build a `Hall`, which builds the `Reader`.
	static func twoFormsAboveOneReadApps() -> [App] {
		var apps = [App]()
		let holdings = Holding.allCases
		for (index, left) in holdings.enumerated() {
			for right in holdings.dropFirst(index + 1) {
				for reading in Reading.allCases {
					for (leftIsSendable, rightIsSendable, readerIsSendable) in [(false, false, false), (true, false, false), (false, true, false), (true, true, false), (true, false, true), (false, true, true), (true, true, true)] {
						var declarations = [
							Declaration("Service", [], conformances: "Instantiable, Serving"),
							Declaration("Reader", [reading.member]),
							Declaration("Hall", [Building.building(sendably: readerIsSendable).member("readerBuilder", "Reader")]),
						]
						var statements = ["let service = Service()", "let root = Root()"]
						var checks = [Check]()
						for (side, type, holding, isSendable) in [("left", "Left", left, leftIsSendable), ("right", "Right", right, rightIsSendable)] {
							declarations.append(Declaration(type, [holding.member(of: "Service"), Building.building(sendably: isSendable).member("hallBuilder", "Hall")].compactMap(\.self)))
							statements.append("let \(side) = root.\(side)Builder.instantiate(\(holding.arguments(holding: "service")))")
							statements.append("let \(side)Reader = \(side).hallBuilder.instantiate().readerBuilder.instantiate()")
							let object = reading.object(of: "\(side)Reader")
							checks.append(reading.reads(holding)
								? Check(name: "the reader beneath \(side) reads its service", condition: "\(object) === (\(holding.object(of: side)) as AnyObject?)")
								: Check(name: "the reader beneath \(side) reads nothing", condition: "\(object) == nil"))
						}
						declarations.append(Declaration("Root", [Building.instantiator.member("leftBuilder", "Left"), Building.instantiator.member("rightBuilder", "Right")], macroArguments: "isRoot: true"))
						let sendableBuilders = [(leftIsSendable, "left"), (rightIsSendable, "right"), (readerIsSendable, "reader")].filter(\.0).map(\.1)
						apps.append(App(
							family: .twoFormsAboveOneRead,
							axisValues: ["\(left.rawValue) and \(right.rawValue)", "read \(reading.rawValue)", "Sendable: " + (sendableBuilders.isEmpty ? "none" : sendableBuilders.joined(separator: " "))],
							buildsSendably: !sendableBuilders.isEmpty,
							library: nil,
							app: Module(sources: servingSources, declarations: declarations),
							statements: statements,
							checks: checks,
						))
					}
				}
			}
		}
		return apps
	}

	// MARK: Renames that wrap

	/// How `Leaf` receives the wrapper `Home` made, if there is a `Leaf`.
	private enum LeafRead: String, CaseIterable {
		case none
		case onlyIfAvailable
		case required
		case lazy
	}

	/// `Page` holds `service`, `Home` wraps it, and `Leaf` receives the wrapper. A rename only
	/// if available that keeps its label and type takes the value as it is, so in a loop both `Home`s hold the one of `Page`.
	static func erasingRenameApps() -> [App] {
		var apps = [App]()
		let holdings: [(holding: Holding, isProtocol: Bool)] = [(.value, false), (.lazy, false), (.sendableLazy, false), (.forwarded, false), (.forwardedLazy, false), (.none, false), (.value, true), (.lazy, true)]
		for (holding, isProtocol) in holdings {
			for label in ["service", "wrapped"] {
				for isOnlyIfAvailable in [true, false] {
					// Nothing to read, and a rename onto itself.
					if !isOnlyIfAvailable, holding == .none || label == "service" && !isProtocol {
						continue
					}
					for (leafRead, building) in leafReads(isOnlyIfAvailable: isOnlyIfAvailable, holding: label == "service" && !isProtocol ? holding : .none) {
						for isInLoop in [false, true] {
							let value = isProtocol ? "any Serving" : "AnyServing"
							let itemType = "AnyServing" + (isOnlyIfAvailable ? "?" : "")
							let rename = Member(attribute: "@Received(fulfilledByDependencyNamed: \"service\", ofType: \(isProtocol ? "Serving" : value).self, erasedToConcreteExistential: true\(isOnlyIfAvailable ? ", onlyIfAvailable: true" : ""))", label: label, type: itemType)
							var home = [rename]
							var declarations = [implementation]
							if let leaf = leafMember(leafRead, label: label, type: itemType, isOnlyIfAvailable: isOnlyIfAvailable) {
								declarations.append(Declaration("Leaf", [leaf]))
								home.append(building.member("leaf", "Leaf"))
							}
							if isInLoop {
								home.append(Building.instantiator.member("homeBuilder", "Home"))
							}
							declarations.append(Declaration("Home", home))
							declarations.append(Declaration("Page", [holding.member(of: value, fulfillment: "fulfilledByType: \"Implementation\"" + (isProtocol ? "" : ", erasedToConcreteExistential: true")), Building.instantiator.member("homeBuilder", "Home")].compactMap(\.self)))
							declarations.append(pageRoot)
							var statements = pageStatements(holding)
							var checks = [Check]()
							for round in isInLoop ? ["home", "again"] : ["home"] {
								if round == "again" {
									statements.append("let again = home.homeBuilder.instantiate()")
								}
								let wrapped = "(\(round).\(label) as AnyServing?)?.wrapped"
								let check = if holding == .none {
									Check(name: "\(round) wraps nothing", condition: "\(wrapped) == nil")
								} else if !isProtocol, label == "service" {
									Check(name: "\(round) holds what page holds", condition: "(\(round).service as AnyServing?) === \(holding.object(of: "page"))")
								} else {
									Check(name: "\(round) wraps what page holds", condition: "\(wrapped) === \(holding.object(of: "page"))")
								}
								checks.append(check)
								checks += leafChecks(leafRead, building, round: round, label: label)
							}
							apps.append(App(
								family: .erasingRename,
								axisValues: ["\(holding.rawValue)\(isProtocol ? " of a protocol" : "")", label == "service" ? "same label" : "new label", isOnlyIfAvailable ? "only if available" : "required", "leaf \(leafRead.rawValue)", "leaf by \(building.rawValue)", isInLoop ? "in a loop" : "no loop"],
								buildsSendably: building == .sendableInstantiator,
								library: nil,
								app: Module(sources: servingSources, declarations: declarations),
								statements: statements,
								checks: checks,
							))
						}
					}
				}
			}
		}
		return apps
	}

	/// `Home` renames `service` under its own label in each of three rounds. A receive only if available of `AnyServing` keeps
	/// the type too, so every round holds the value of `Page` as it is. A required receive passes over `AnyServing?`, which
	/// does not give `AnyServing`, so every round wraps what `Page` holds, once.
	static func erasingRenameThreeRoundsApps() -> [App] {
		var apps = [App]()
		for holding in [Holding.value, .lazy, .sendableLazy, .forwarded, .forwardedLazy] {
			for isOnlyIfAvailable in [true, false] {
				for (leafRead, building) in leafReads(isOnlyIfAvailable: true, holding: holding) {
					for isInLoop in [false, true] {
						let rename = Member(attribute: "@Received(fulfilledByDependencyNamed: \"service\", ofType: AnyServing.self, erasedToConcreteExistential: true\(isOnlyIfAvailable ? ", onlyIfAvailable: true" : ""))", label: "service", type: "AnyServing?")
						var home = [rename]
						var declarations = [implementation]
						if let leaf = leafMember(leafRead, label: "service", type: "AnyServing?", isOnlyIfAvailable: true) {
							declarations.append(Declaration("Leaf", [leaf]))
							home.append(building.member("leaf", "Leaf"))
						}
						if isInLoop {
							declarations.append(Declaration("Home", home + [Building.instantiator.member("homeBuilder", "Home")]))
						} else {
							declarations.append(Declaration("Home", home + [Building.instantiator.member("homeBuilder", "SecondHome")]))
							declarations.append(Declaration("SecondHome", home + [Building.instantiator.member("homeBuilder", "ThirdHome")]))
							declarations.append(Declaration("ThirdHome", home))
						}
						declarations.append(Declaration("Page", [holding.member(of: "AnyServing", fulfillment: "fulfilledByType: \"Implementation\", erasedToConcreteExistential: true"), Building.instantiator.member("homeBuilder", "Home")].compactMap(\.self)))
						declarations.append(pageRoot)
						var statements = pageStatements(holding)
						var checks = [Check]()
						for (round, before) in [("home", ""), ("again", "home"), ("third", "again")] {
							if !before.isEmpty {
								statements.append("let \(round) = \(before).homeBuilder.instantiate()")
							}
							let held = "(\(round).service as AnyServing?)"
							checks.append(isOnlyIfAvailable
								? Check(name: "\(round) holds what page holds", condition: "\(held) === \(holding.object(of: "page"))")
								: Check(name: "\(round) wraps what page holds", condition: "\(held)?.wrapped === \(holding.object(of: "page"))"))
							checks += leafChecks(leafRead, building, round: round, label: "service")
						}
						apps.append(App(
							family: .erasingRenameThreeRounds,
							axisValues: [holding.rawValue, isOnlyIfAvailable ? "only if available" : "required", "leaf \(leafRead.rawValue)", "leaf by \(building.rawValue)", isInLoop ? "in a loop" : "written out"],
							buildsSendably: building == .sendableInstantiator,
							library: nil,
							app: Module(sources: servingSources, declarations: declarations),
							statements: statements,
							checks: checks,
						))
					}
				}
			}
		}
		return apps
	}

	/// The reads of `Leaf` and how `Home` holds it. A lazy read of a wrapper that is no optional is rejected, and so is one
	/// of a label `Home` declares again below a `holding` that is such a lazy value (`is hidden in chain`).
	private static func leafReads(isOnlyIfAvailable: Bool, holding: Holding) -> [(LeafRead, Building)] {
		LeafRead.allCases.filter { $0 != .lazy || isOnlyIfAvailable && holding != .lazy && holding != .forwardedLazy }.flatMap { read in
			(read == .none ? [.value] : Building.allCases).map { (read, $0) }
		}
	}

	private static func leafMember(_ read: LeafRead, label: String, type: String, isOnlyIfAvailable: Bool) -> Member? {
		switch read {
		case .none:
			nil
		case .onlyIfAvailable:
			Member(attribute: "@Received(onlyIfAvailable: true)", label: label, type: "AnyServing?")
		case .required:
			Member(attribute: "@Received", label: label, type: type)
		case .lazy:
			Member(attribute: isOnlyIfAvailable ? "@Received(onlyIfAvailable: true)" : "@Received", label: label, type: "LazilyInstantiated<AnyServing>" + (isOnlyIfAvailable ? "?" : ""))
		}
	}

	private static func leafChecks(_ read: LeafRead, _ building: Building, round: String, label: String) -> [Check] {
		let leaf = building.object("\(round).leaf") + ".\(label)"
		return switch read {
		case .none:
			[]
		case .onlyIfAvailable, .required:
			[Check(name: "the leaf of \(round) reads its wrapper", condition: "(\(leaf) as AnyServing?) === (\(round).\(label) as AnyServing?)")]
		case .lazy:
			[Check(name: "the leaf of \(round) reads nothing lazily", condition: "\(leaf)?.instance == nil")]
		}
	}

	private static func pageStatements(_ holding: Holding) -> [String] {
		(holding.isForwarded ? ["let service = AnyServing(Implementation())"] : []) + [
			"let page = Root().pageBuilder.instantiate(\(holding.arguments(holding: "service")))",
			"let home = page.homeBuilder.instantiate()",
		]
	}

	private static let pageRoot = Declaration("Root", [Building.instantiator.member("pageBuilder", "Page")], macroArguments: "isRoot: true")
	private static let implementation = Declaration("Implementation", [], macroArguments: "fulfillingAdditionalTypes: [Serving.self]", conformances: "Serving, Instantiable")
	private static let servingSources = [
		"public protocol Serving: AnyObject, Sendable {}\n",
		"public final class AnyServing: Serving {\n    public init(_ wrapped: any Serving) { self.wrapped = wrapped }\n    public let wrapped: any Serving\n}\n",
	]

	// MARK: A lazy value handed through `@Sendable` functions

	/// `Left` holds a lazy `service` and builds a `Grid`, itself or through a `Frame`; `Grid` builds the `Cell` that receives
	/// `service`, and `Right` holds it another way, or there is no `Right`.
	static func lazyHandedThroughSendableApps() -> [App] {
		var apps = [App]()
		for left in [Holding.lazy, .forwardedLazy, .sendableLazy] {
			for right in [Holding.value, .none, .lazy, .forwarded] {
				for frame in [nil] + Building.allCases.map(Optional.some) {
					for cellIsSendable in [true, false] {
						for reading in [Reading.required, .onlyIfAvailable, .lazy] {
							for isInLoop in [false, true] {
								let cell = [reading.member] + (isInLoop ? [Building.instantiator.member("gridBuilder", "Grid")] : [])
								var declarations = [
									Declaration("Service", [], conformances: "Instantiable, Sendable"),
									Declaration("Cell", cell),
									Declaration("Grid", [Building.building(sendably: cellIsSendable).member("cellBuilder", "Cell")]),
								]
								var statements = ["let service = Service()", "let other = Service()", "let root = Root()", "let left = root.leftBuilder.instantiate(\(left.arguments(holding: "service")))"]
								let leftMember = left.member(of: "Service")
								if let frame {
									declarations.append(Declaration("Frame", [frame.member("grid", "Grid")]))
									declarations.append(Declaration("Left", [leftMember, Building.instantiator.member("frameBuilder", "Frame")].compactMap(\.self)))
									statements.append("let leftGrid = \(frame.object("left.frameBuilder.instantiate().grid"))")
								} else {
									declarations.append(Declaration("Left", [leftMember, Building.instantiator.member("gridBuilder", "Grid")].compactMap(\.self)))
									statements.append("let leftGrid = left.gridBuilder.instantiate()")
								}
								var root = [Building.instantiator.member("leftBuilder", "Left")]
								if right != .none {
									declarations.append(Declaration("Right", [right.member(of: "Service"), Building.instantiator.member("gridBuilder", "Grid")].compactMap(\.self)))
									root.append(Building.instantiator.member("rightBuilder", "Right"))
									statements.append("let right = root.rightBuilder.instantiate(\(right.arguments(holding: "other")))")
									statements.append("let rightGrid = right.gridBuilder.instantiate()")
								}
								declarations.append(Declaration("Root", root, macroArguments: "isRoot: true"))
								var checks = [Check]()
								for (side, holding) in [("left", left)] + (right == .none ? [] : [("right", right)]) {
									statements.append("let \(side)Cell = \(side)Grid.cellBuilder.instantiate()")
									checks.append(Check(name: "the cell beneath \(side) reads its service", condition: "\(reading.object(of: "\(side)Cell")) === \(holding.object(of: side))"))
									if isInLoop {
										statements.append("let \(side)CellAgain = \(side)Cell.gridBuilder.instantiate().cellBuilder.instantiate()")
										checks.append(Check(name: "the second cell beneath \(side) reads its service", condition: "\(reading.object(of: "\(side)CellAgain")) === \(holding.object(of: side))"))
									}
								}
								apps.append(App(
									family: .lazyHandedThroughSendable,
									axisValues: [left.rawValue, "beside \(right.rawValue)", "frame " + (frame?.rawValue ?? "none"), cellIsSendable ? "Sendable cells" : "plain cells", "read \(reading.rawValue)", isInLoop ? "in a loop" : "no loop"],
									buildsSendably: cellIsSendable || frame == .sendableInstantiator,
									library: nil,
									app: Module(declarations: declarations),
									statements: statements,
									checks: checks,
								))
							}
						}
					}
				}
			}
		}
		return apps
	}
}
