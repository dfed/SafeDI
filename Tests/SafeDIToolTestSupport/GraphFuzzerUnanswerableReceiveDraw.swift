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

/// The "unanswerable receive beside a rename" draw: a receive only if available that no type of the module answers, of a
/// label a cycle member forwards and another type renames only if available. `UaRoot` (`isRoot: true`) builds `UaHolder`
/// and `UaEntry` through `Instantiator`s; `UaEntry` builds `UaForward` through one, which forwards `uaValue: UaHolder`
/// and builds `UaRename`, which holds `uaLazyHolder: UaHolder` lazily (a `LazilyInstantiated` or an `Instantiator`) and
/// renames `uaValue` only if available as `uaValueAlias: UaHolder?`. `UaHolder` builds `UaReader` through an
/// `Instantiator`, which builds `UaForward` again, closing the cycle, and receives `uaValue` only if available as a type
/// nothing declares (`UaOther?`, or now and then `UaHolder`'s wrapper `UaBox?`). Now and then `UaEntry` also builds
/// `UaReader` by value. Counted, the unanswerable receive left the function that builds `UaRename` no parameter for its
/// rename, which refused `UaRoot` ("production root tree (kind notLaidOut)"), which 2.4.5 generates. Each type's
/// properties are in an order of their own.
///
/// The draw takes a stream of its own (`randomSeedMask`) and draws a graph of its own types alone, so no corpus graph
/// changes with it. Its judge compiles the generated code and compares its values with `knownRightTree`, a hand-built
/// `UaRoot.init()`, on every route the graph builds `UaForward`, `UaRename` and `UaReader` on (`probes`).
struct GraphFuzzerUnanswerableReceiveDraw {
	static let randomSeedMask: UInt64 = 0x556E616E73776572

	/// How `UaRename` holds its own `UaHolder`.
	enum LazyHolder: CaseIterable, Equatable {
		case lazilyInstantiated
		case instantiator
	}

	init(seed: UInt64) {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ Self.randomSeedMask)
		lazyHolder = random.percentChance(50) ? .lazilyInstantiated : .instantiator
		readsWrapperType = random.percentChance(25)
		entryBuildsReader = random.percentChance(30)
		func shuffled(_ labels: [String]) -> [String] {
			var labels = labels
			for index in labels.indices.reversed() {
				labels.swapAt(index, random.integer(in: 0...index))
			}
			return labels
		}
		rootOrder = shuffled(["uaHolderBuilder", "uaEntryBuilder"])
		entryOrder = shuffled(entryBuildsReader ? ["uaForwardBuilder", "uaReader"] : ["uaForwardBuilder"])
		forwardOrder = shuffled(["uaValue", "uaRename"])
		renameOrder = shuffled(["uaLazyHolder", "uaValueAlias"])
		readerOrder = shuffled(["uaForwardBuilder", "uaValue"])
	}

	let lazyHolder: LazyHolder
	/// Whether `UaReader`'s unanswerable receive reads `UaBox?`, a type nothing declares that holds a `UaHolder`, rather
	/// than `UaOther?`.
	let readsWrapperType: Bool
	/// Whether `UaEntry` also builds `UaReader` by value, so the unanswerable receive is built on a second route.
	let entryBuildsReader: Bool
	let rootOrder: [String]
	let entryOrder: [String]
	let forwardOrder: [String]
	let renameOrder: [String]
	let readerOrder: [String]

	/// The type `UaReader` receives `uaValue` as, only if available.
	var unansweredType: String {
		readsWrapperType ? "UaBox" : "UaOther"
	}

	/// The spelling of `UaRename`'s own holder.
	var lazyHolderType: String {
		switch lazyHolder {
		case .lazilyInstantiated: "LazilyInstantiated<UaHolder>"
		case .instantiator: "Instantiator<UaHolder>"
		}
	}

	/// The graph's files, each named after the type it declares.
	var files: [String: String] {
		let declarations: [String: String] = [
			"uaHolderBuilder": "@Instantiated let uaHolderBuilder: Instantiator<UaHolder>",
			"uaEntryBuilder": "@Instantiated let uaEntryBuilder: Instantiator<UaEntry>",
		]
		var files = [
			"UaRoot.swift": Self.type("UaRoot", attribute: "@Instantiable(isRoot: true)", rootOrder.map { declarations[$0] ?? "" }),
			"UaEntry.swift": Self.type("UaEntry", entryOrder.map { label in
				label == "uaReader" ? "@Instantiated let uaReader: UaReader" : "@Instantiated let uaForwardBuilder: Instantiator<UaForward>"
			}),
			"UaForward.swift": Self.type("UaForward", forwardOrder.map { label in
				label == "uaValue" ? "@Forwarded let uaValue: UaHolder" : "@Instantiated let uaRename: UaRename"
			}),
			"UaRename.swift": Self.type("UaRename", renameOrder.map { label in
				label == "uaLazyHolder"
					? "@Instantiated let uaLazyHolder: \(lazyHolderType)"
					: #"@Received(fulfilledByDependencyNamed: "uaValue", ofType: UaHolder.self, onlyIfAvailable: true) let uaValueAlias: UaHolder?"#
			}),
			"UaHolder.swift": Self.type("UaHolder", ["@Instantiated let uaReaderBuilder: Instantiator<UaReader>"]),
			"UaReader.swift": Self.type("UaReader", readerOrder.map { label in
				label == "uaValue" ? "@Received(onlyIfAvailable: true) let uaValue: \(unansweredType)?" : "@Instantiated let uaForwardBuilder: Instantiator<UaForward>"
			}),
		]
		files[readsWrapperType ? "UaBox.swift" : "UaOther.swift"] = readsWrapperType
			? "public final class UaBox {\n    public init(holder: UaHolder) {\n        self.holder = holder\n    }\n\n    let holder: UaHolder\n}\n"
			: "public final class UaOther {\n    public init() {}\n}\n"
		return files
	}

	/// `UaRoot.init()` built by hand: the values the generated code must build on every route.
	var knownRightTree: String {
		func arguments(_ order: [String], _ values: [String: String]) -> String {
			order.map { "\($0): \(values[$0] ?? "")" }.joined(separator: ", ")
		}
		let lazyHolderValue = switch lazyHolder {
		case .lazilyInstantiated: "LazilyInstantiated<UaHolder>(holder)"
		case .instantiator: "Instantiator<UaHolder>(holder)"
		}
		let reader = "UaReader(\(arguments(readerOrder, ["uaForwardBuilder": "Instantiator<UaForward> { forward(uaValue: $0) }", "uaValue": "nil"])))"
		return """
		extension UaRoot {
		    public convenience init() {
		        func holder() -> UaHolder {
		            UaHolder(uaReaderBuilder: Instantiator<UaReader> { reader() })
		        }
		        func reader() -> UaReader {
		            \(reader)
		        }
		        func forward(uaValue: UaHolder) -> UaForward {
		            UaForward(\(arguments(forwardOrder, ["uaValue": "uaValue", "uaRename": "UaRename(\(arguments(renameOrder, ["uaLazyHolder": lazyHolderValue, "uaValueAlias": "uaValue"])))"])))
		        }
		        func entry() -> UaEntry {
		            UaEntry(\(arguments(entryOrder, ["uaForwardBuilder": "Instantiator<UaForward> { forward(uaValue: $0) }", "uaReader": "reader()"])))
		        }
		        self.init(\(arguments(rootOrder, ["uaHolderBuilder": "Instantiator<UaHolder>(holder)", "uaEntryBuilder": "Instantiator<UaEntry>(entry)"])))
		    }
		}
		"""
	}

	/// Every route the graph builds `UaForward`, and so `UaRename`, and `UaReader` on: through `UaEntry`, through
	/// `UaHolder`'s reader, and through `UaRename`'s own holder, each forwarding a holder the root builds.
	var probes: [DifferentialValueProbe] {
		let lazyHolderValue = switch lazyHolder {
		case .lazilyInstantiated: "uaLazyHolder.instance"
		case .instantiator: "uaLazyHolder.instantiate()"
		}
		let forwarded = "UaRoot().uaHolderBuilder.instantiate()"
		var probes = [
			DifferentialValueProbe("UaRoot()"),
			DifferentialValueProbe("UaRoot().uaEntryBuilder.instantiate().uaForwardBuilder.instantiate(\(forwarded))"),
			DifferentialValueProbe("UaRoot().uaHolderBuilder.instantiate().uaReaderBuilder.instantiate().uaForwardBuilder.instantiate(\(forwarded))"),
			DifferentialValueProbe("UaRoot().uaEntryBuilder.instantiate().uaForwardBuilder.instantiate(\(forwarded)).uaRename.\(lazyHolderValue).uaReaderBuilder.instantiate().uaForwardBuilder.instantiate(\(forwarded))"),
		]
		if entryBuildsReader {
			probes.append(DifferentialValueProbe("UaRoot().uaEntryBuilder.instantiate().uaReader.uaForwardBuilder.instantiate(\(forwarded))"))
		}
		return probes
	}

	/// A final class `name` that stores each of `declarations`, its initializer taking them in their order.
	private static func type(_ name: String, attribute: String = "@Instantiable", _ declarations: [String]) -> String {
		let properties = declarations.map { declaration -> (label: String, type: String) in
			let property = declaration[declaration.range(of: " let ")!.upperBound...]
			return (String(property.prefix { $0 != ":" }), property.drop { $0 != ":" }.dropFirst().trimmingCharacters(in: .whitespaces))
		}
		let parameters = properties.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		let assignments = properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n")
		return """
		\(attribute)
		public final class \(name): Instantiable {
		    public init(\(parameters)) {
		\(assignments)
		    }

		\(declarations.map { "    \($0)" }.joined(separator: "\n"))
		}

		"""
	}
}
