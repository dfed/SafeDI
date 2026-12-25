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

/// A draw of small apps that hold one property in each spelling it lists, at every place of a graph, each beside what it must
/// read. Where the corpora draw random graphs and judge most of them against another build of the same graph, this draw
/// lists its apps (`apps(in:)`) and knows each one's right answer from its source alone, so it also judges a graph that
/// no other path of SafeDI builds rightly.
///
/// Its families (`Family`):
/// - `spellingAtPlace`: `item` in each of the spellings `GraphFuzzerSpellingDraw.spellings` lists (instantiated, forwarded,
///   received and renamed, each in every form a property can have), declared by `Subject`, which stands at each `Place`.
/// - `twoFormsAboveOneRead`: one `Reader` beneath two parents that hold its label in two forms, or one that does not hold it.
/// - `erasingRename`: a receive that wraps the value above it in a concrete existential
///   (`erasedToConcreteExistential: true`), under the value's own label or another.
/// - `erasingRenameThreeRounds`: that receive under its own label, three rounds deep, in a loop and written out as three types.
/// - `lazyHandedThroughSendable`: a lazy value handed through `@Sendable` functions beside a plain one.
///
/// `selection` picks the apps the suite judges: for each family, enough that each pair of values of its axes that some app
/// holds, or each three (`Family.coverage`), is held by one it judges. The declaration order of a type's properties
/// (`Order`) and the way the tool is run (`MultiModuleIntegration`) are two of those axes.
///
/// What an app must read follows the Manual: a receive holds the object of its label's nearest declaration above it, a lazy
/// value's instance is its holder's instance, and a receive only if available is `nil` where nothing above gives its type.
///
/// Cells not drawn, each with its reason:
/// - A library between two others: `GraphFuzzerPassedPlaceDraw` and `GraphFuzzerPlaceBeingBuiltDraw` draw it.
/// - Two places filled one inside the other: `GraphFuzzerFillsInsideFillsDraw` draws them.
/// - A public mock's own values: `GraphFuzzerMockValueInTwoFormsDraw` draws them.
/// - A property typed as a tuple, a nested type, a user's generic type or a typealias: how such a type parses decides nothing
///   about the place that hands it on. The seam corpus hands each but the generic one through a seam's initializer
///   (`GraphFuzzerSpelling`), and the base corpus forwards a tuple with a generic type of the app
///   (`GraphFuzzerForwardedTupleElement.generic`).
///
/// Cost: the ordinary suite judges part of its apps, `SAFEDI_SPELLING_DRAW_EVERY_APP` all of them
/// (`SafeDIToolGraphFuzzerSpellingDrawTests`), with its other tests about 495 s of processor time in a debug build.
enum GraphFuzzerSpellingDraw {
	/// "Spelling" in ASCII.
	static let randomSeedMask: UInt64 = 0x5370656C6C696E67

	enum Family: String, CaseIterable, Sendable {
		case spellingAtPlace
		case twoFormsAboveOneRead
		case erasingRename
		case erasingRenameThreeRounds
		case lazyHandedThroughSendable

		/// What `selection(of:)` holds of the family.
		var coverage: Coverage {
			switch self {
			case .spellingAtPlace, .twoFormsAboveOneRead:
				.everyPairOfValues
			case .erasingRename, .erasingRenameThreeRounds, .lazyHandedThroughSendable:
				.everyThreeValues
			}
		}
	}

	/// The order of each type's properties and of its initializer's parameters.
	enum Order: String, CaseIterable, Sendable {
		case written
		case reversed
	}

	/// One property.
	struct Member: Equatable, Sendable {
		let attribute: String
		let label: String
		let type: String
	}

	/// One `@Instantiable` class.
	struct Declaration: Equatable, Sendable {
		init(_ name: String, _ members: [Member], macroArguments: String = "", conformances: String = "Instantiable", keepsOrder: Bool = false) {
			self.name = name
			self.members = members
			self.macroArguments = macroArguments
			self.conformances = conformances
			self.keepsOrder = keepsOrder
		}

		let name: String
		let members: [Member]
		let macroArguments: String
		let conformances: String
		/// Whether `Order.reversed` leaves the type as written, for one whose arguments a test passes in order.
		let keepsOrder: Bool

		func source(in order: Order) -> String {
			let members = order == .reversed && !keepsOrder ? members.reversed() : members
			let parameters = members.map { "\($0.label): \(Self.parameterType(of: $0.type))" }.joined(separator: ", ")
			var lines = ["@Instantiable" + (macroArguments.isEmpty ? "" : "(\(macroArguments))"), "public final class \(name): \(conformances) {", "    public init(\(parameters)) {"]
			lines += members.map { "        self.\($0.label) = \($0.label)" }
			lines += ["    }", ""]
			lines += members.map { "    \($0.attribute) public let \($0.label): \($0.type)" }
			lines += ["}", ""]
			return lines.joined(separator: "\n")
		}

		/// A closure that is not optional is taken `@escaping`.
		private static func parameterType(of type: String) -> String {
			type.hasPrefix("() ->") || type.hasPrefix("@Sendable () ->") ? "@escaping \(type)" : type
		}
	}

	/// A module: declarations written out, then its `@Instantiable` classes.
	struct Module: Equatable, Sendable {
		var sources = [String]()
		var declarations = [Declaration]()
	}

	/// One condition that holds when the app reads what it must.
	struct Check: Equatable, Sendable {
		let name: String
		let condition: String
	}

	struct App: Equatable, Sendable {
		let family: Family
		/// The app's value on each of its family's axes, in the order of the axes.
		let axisValues: [String]
		/// Whether a `SendableInstantiator` builds one of its types.
		let buildsSendably: Bool
		/// The module `App` depends on, or `nil` where there is one module.
		let library: Module?
		let app: Module
		/// The statements that build the app's objects, which `checks` name.
		let statements: [String]
		let checks: [Check]

		var name: String {
			"\(family.rawValue): " + axisValues.joined(separator: ", ")
		}
	}

	/// An app as it is judged: in one order, by one integration.
	struct Entry: Equatable, Sendable {
		let app: App
		let order: Order
		let integration: MultiModuleIntegration

		var name: String {
			"\(app.name), \(order.rawValue), \(integration)"
		}

		/// The app's axis values and the two of the entry.
		var axisValues: [String] {
			app.axisValues + [order.rawValue, "\(integration)"]
		}
	}

	/// Every app of `family`, in a fixed order.
	static func apps(in family: Family) -> [App] {
		switch family {
		case .spellingAtPlace:
			spellingAtPlaceApps()
		case .twoFormsAboveOneRead:
			twoFormsAboveOneReadApps()
		case .erasingRename:
			erasingRenameApps()
		case .erasingRenameThreeRounds:
			erasingRenameThreeRoundsApps()
		case .lazyHandedThroughSendable:
			lazyHandedThroughSendableApps()
		}
	}

	/// Entries of `family` that hold every pair of axis values some app of the family holds, and every three of them in the
	/// families whose apps are few for each value. The apps without `@Sendable` functions hold all they can first, since the
	/// tool refuses many an app with one, and a refused app judges none of the values it holds.
	static func selection(of family: Family) -> [Entry] {
		let entries = apps(in: family).flatMap { app in
			Order.allCases.flatMap { order in
				MultiModuleIntegration.allCases.map { Entry(app: app, order: order, integration: $0) }
			}
		}
		let plain = covering(entries.filter { !$0.app.buildsSendably }, holding: family.coverage)
		return plain + covering(entries.filter(\.app.buildsSendably), holding: family.coverage, beside: plain)
	}

	/// What the entries `covering(_:holding:)` picks hold together.
	enum Coverage: Sendable {
		case everyValue
		case everyPairOfValues
		case everyThreeValues
	}

	/// Those of `entries`, all of one family, that hold each value of its axes, or each two or three of them, that one of
	/// `entries` holds and none of `others` does: for each not yet held, the one of up to thirty entries with it that holds the most not yet held.
	static func covering(_ entries: [Entry], holding coverage: Coverage, beside others: [Entry] = []) -> [Entry] {
		// Each axis value as a number, so that two or three are one too.
		var numbers = [String: Int]()
		let values = (entries + others).map { entry in
			entry.axisValues.enumerated().map { axis, value in
				let key = "\(axis) \(value)"
				let number = numbers[key] ?? numbers.count
				numbers[key] = number
				return number
			}
		}
		let valueCount = numbers.count
		func items(of values: [Int]) -> [Int] {
			let pairs = values.indices.flatMap { second in
				values[..<second].map { (last: second, number: $0 * valueCount + values[second]) }
			}
			return switch coverage {
			case .everyValue:
				values
			case .everyPairOfValues:
				pairs.map(\.number)
			case .everyThreeValues:
				pairs.flatMap { pair in
					values[(pair.last + 1)...].map { pair.number * valueCount + $0 }
				}
			}
		}
		let items = values.prefix(entries.count).map(items(of:))
		var entriesByItem = [Int: [Int]]()
		var itemsInOrder = [Int]()
		for (index, items) in items.enumerated() {
			for item in items {
				if entriesByItem[item] == nil {
					itemsInOrder.append(item)
				}
				entriesByItem[item, default: []].append(index)
			}
		}
		var random = GraphFuzzerRandomNumberGenerator(seed: randomSeedMask)
		var held = Set(values.dropFirst(entries.count).flatMap(items(of:)))
		var selected = [Int]()
		// The item fewest entries hold comes first, since those entries hold others on the way.
		let itemsByRarity = itemsInOrder.enumerated().sorted { first, second in
			(entriesByItem[first.element]?.count ?? 0, first.offset) < (entriesByItem[second.element]?.count ?? 0, second.offset)
		}.map(\.element)
		for item in itemsByRarity where !held.contains(item) {
			let holders = entriesByItem[item] ?? []
			let candidates = holders.count <= 30 ? holders : (0..<30).map { _ in random.element(of: holders) }
			var best: (index: Int, count: Int)?
			for candidate in candidates {
				let count = items[candidate].count { !held.contains($0) }
				if count > best?.count ?? 0 {
					best = (candidate, count)
				}
			}
			if let best {
				selected.append(best.index)
				held.formUnion(items[best.index])
			}
		}
		return selected.sorted().map { entries[$0] }
	}

	/// The modules of `entry`, every type's name starting with `prefix`, so that many apps compile in one batch.
	static func modules(of entry: Entry, prefix: String) -> [ModuleFixture] {
		func fixture(_ name: String, _ module: Module, dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).map { "import \($0)\n" }.joined()
			let source = (module.sources + module.declarations.map { $0.source(in: entry.order) }).joined(separator: "\n")
			return ModuleFixture(name: name, packageName: "apppackage", swiftFileContentByFilePath: ["\(name).swift": imports + "\n" + prefixing(source, with: prefix, in: entry.app)], dependencies: dependencies)
		}
		if let library = entry.app.library {
			return [fixture("Library", library, dependencies: []), fixture("App", entry.app.app, dependencies: ["Library"])]
		} else {
			return [fixture("App", entry.app.app, dependencies: [])]
		}
	}

	/// The one probe of `entry`: it names each check that does not hold.
	static func probePaths(of entry: Entry, prefix: String) -> [GraphFuzzerTemplateDraw.ProbePath] {
		var statements = entry.app.statements
		statements.append("var wrong = [String]()")
		for check in entry.app.checks {
			statements.append("if !(\(check.condition)) { wrong.append(\"\(check.name)\") }")
		}
		statements.append("return wrong.isEmpty ? \"right\" : \"wrong: \" + wrong.joined(separator: \", \")")
		return [GraphFuzzerTemplateDraw.ProbePath(
			name: entry.name,
			expression: "{ () -> String in " + prefixing(statements.joined(separator: "; "), with: prefix, in: entry.app) + " }()",
			expected: "right",
		)]
	}

	/// `entry` for the template's oracle, `index` telling its types from the other entries' of a batch.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of entry: Entry, index: Int) -> GraphFuzzerTemplateOracle.Graph {
		let prefix = "A\(index)_"
		return GraphFuzzerTemplateOracle.Graph(name: entry.name, modules: modules(of: entry, prefix: prefix), integration: entry.integration, probePaths: probePaths(of: entry, prefix: prefix))
	}

	/// `source` with `prefix` before every name `app` declares.
	private static func prefixing(_ source: String, with prefix: String, in app: App) -> String {
		let modules = [app.library, app.app].compactMap(\.self)
		var names = modules.flatMap { $0.declarations.map(\.name) }
		for declared in modules.flatMap(\.sources) {
			let words = declared.split(whereSeparator: { !$0.isLetter })
			for (word, next) in zip(words, words.dropFirst()) where ["protocol", "class", "func"].contains(word) {
				names.append(String(next))
			}
		}
		return source.replacingOccurrences(of: #"\b("# + names.joined(separator: "|") + #")\b"#, with: prefix + "$1", options: .regularExpression)
	}
}
