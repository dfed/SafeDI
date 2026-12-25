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

// MARK: - Cross-module matrix

/// A family of the cross-module matrix: graphs of two modules in which a library's types leave places that the app's
/// types fill, and the filling types lead back into the library. Release acceptance judges each family as a corpus of
/// its own (`GraphFuzzerReleaseAcceptanceCorpus.crossModuleFilled` and `.crossModuleFills`).
enum GraphFuzzerCrossModuleMatrixFamily: String, CaseIterable, Sendable {
	/// A seam whose places the app fills with types that hold a builder of the seam again, crossed with what such a loop
	/// carries round: an optional value nothing provides, and a label the loop reads only if available.
	case filled
	/// How the app's own types fill the places a library type leaves: the places' forms, what a filling type reads (its
	/// own label, the other place's, a value of the library, a forwarded value, an optional nothing provides), how far
	/// beneath it, and which library type it opens again.
	case fills

	/// The family's properties, in the order a line names them, each with its values, the first its default.
	var axes: [(name: String, values: [String])] {
		switch self {
		case .filled:
			[
				// What the app's top type is.
				("output", ["production", "seam", "mock", "publicMock", "allMocks", "allPublic"]),
				// How the seam `S` holds a second type `M` of its module.
				("middle", ["none", "V", "I", "SI"]),
				// Which library type declares the place, its form; `Fill` in the app fills it.
				("holder", ["S", "M"]),
				("hole", ["E", "SE", "V", "L", "SL"]),
				// What `Fill` holds of the library, and which type.
				("back", ["I", "SI", "E", "SE"]),
				("backTo", ["S", "M"]),
				// `M` holds a builder of the seam as well.
				("inner", ["none", "I", "SI"]),
				// A second place at the seam, filled by a type that leads back too, or holds a builder of itself.
				("second", ["none", "E", "SE", "V", "self"]),
				// Who has an optional property nothing fulfills, and its form.
				("absent", ["none", "S", "M", "Fill", "S+M"]),
				("absentForm", ["V", "E", "SE"]),
				// The type of the label `x` the loop may read, its form, who declares it, who reads it and how.
				("carried", ["none", "Fill", "S", "Leaf", "nobody"]),
				("form", ["V", "L", "SL", "I", "SI", "E", "SE"]),
				("provider", ["top", "mid"]),
				("reader", ["S", "M", "Fill", "S+M"]),
				("read", ["oia", "same"]),
				// What the top type holds (`x`: only the label), and in which form.
				("top", ["S", "Fill", "M", "x"]),
				("topForm", ["V", "I", "SI", "L"]),
				("top2", ["none", "S", "Fill", "M"]),
				("top2Form", ["I", "SI", "V"]),
				// Which of the library's types are seams.
				("seams", ["S", "S+M", "none"]),
				// What the seam forwards.
				("forwards", ["none", "Int"]),
				// Where a reader declares the label among its properties.
				("position", ["first", "last"]),
			]
		case .fills:
			[
				("output", ["production", "seam", "allMocks", "allPublic", "publicMock"]),
				// How the library type `S` holds a second library type `M`.
				("middle", ["none", "V", "I", "SI", "L"]),
				// The first place: who holds it, its form (`O`: optional, only if available), and whether it names the
				// type that fills it or only the protocol.
				("pAt", ["S", "M"]),
				("pForm", ["V", "E", "SE", "L", "SL", "O"]),
				("pBy", ["listed", "named"]),
				// The second place.
				("q", ["none", "S", "M"]),
				("qForm", ["V", "E", "SE", "L", "SL", "O"]),
				("qBy", ["listed", "named"]),
				// A value of the library, a value a library type forwards, and an optional value nothing provides.
				("leaf", ["none", "S", "M"]),
				("leafForm", ["V", "L", "SL", "I"]),
				("user", ["none", "S", "M"]),
				("open", ["none", "S", "M"]),
				// What the type that fills the first place reads, twice, how, and how far beneath it.
				("readP", Self.reads),
				("manP", Self.manners),
				("whereP", ["self", "sub", "subBuilder", "subSendable"]),
				("readP2", Self.reads),
				("manP2", Self.manners),
				// What the type that fills the second place reads.
				("readQ", Self.reads),
				("manQ", Self.manners),
				("whereQ", ["self", "sub", "subBuilder", "subSendable"]),
				// What each filling type opens again: a library type, `X`, or the other filling type.
				("opensP", ["none", "S", "M", "X", "Q"]),
				("opensPForm", ["I", "SI", "E", "V", "L"]),
				("opensQ", ["none", "S", "M", "X", "P"]),
				("opensQForm", ["I", "SI", "E", "V", "L"]),
				// `X`, a library type only the app's types open: the label it reads, how, and what it opens.
				("x", ["none", "own", "other", "leaf", "m"]),
				("xMan", ["oia", "same"]),
				("xOpens", ["S", "M", "none"]),
				// `M` reads a place `S` holds.
				("m", ["none", "own", "other"]),
				// What the top type holds, and a second library tree between it and `S`.
				("top", ["S", "M", "fillP"]),
				("topForm", ["V", "I", "SI", "L"]),
				("top2", ["none", "S", "M", "fillP", "fillQ"]),
				("through", ["none", "same"]),
				("seams", ["S", "S+M"]),
				// Whether each type declares its properties in written or reversed order.
				("order", ["first", "last"]),
			]
		}
	}

	/// What a filling type reads: its own label, the other place's, a value of the library, a value a library type
	/// forwards, the second library type, an optional value nothing provides.
	private static let reads = ["none", "own", "other", "leaf", "user", "m", "open"]
	/// How it reads it: only if available, as declared, under another label, or both.
	private static let manners = ["oia", "same", "renamed", "oiaRenamed"]
}

/// A graph of the cross-module matrix: the value of each of its family's properties.
struct GraphFuzzerCrossModuleMatrixGraph: Hashable {
	let family: GraphFuzzerCrossModuleMatrixFamily
	let values: [String: String]

	/// The graph a line lists, `output=seam middle=V …`: each property the line doesn't name has its default. `nil` when
	/// a word names no property, no value of it, or a property twice.
	init?(family: GraphFuzzerCrossModuleMatrixFamily, line: String) {
		var values = [String: String]()
		for word in line.split(separator: " ") {
			let parts = word.split(separator: "=", omittingEmptySubsequences: false).map(String.init)
			guard parts.count == 2, values[parts[0]] == nil,
			      let axis = family.axes.first(where: { $0.name == parts[0] }),
			      axis.values.contains(parts[1])
			else { return nil }
			values[parts[0]] = parts[1]
		}
		for axis in family.axes where values[axis.name] == nil {
			values[axis.name] = axis.values[0]
		}
		self.family = family
		self.values = values
	}

	/// The line that lists the graph: each property whose value isn't its default.
	var line: String {
		family.axes.filter { values[$0.name] != $0.values[0] }.map { "\($0.name)=\(values[$0.name] ?? "")" }.joined(separator: " ")
	}

	/// The graph's source, or `nil` when its properties contradict each other.
	var source: GraphFuzzerLoopMatrixSource? {
		var draft = GraphFuzzerCrossModuleMatrixDraft(values: values)
		switch family {
		case .filled:
			guard draft.buildFilled() else { return nil }
		case .fills:
			guard draft.buildFills() else { return nil }
		}
		return draft.makeSource()
	}
}

enum GraphFuzzerCrossModuleMatrix {
	/// The listed graphs of `family`, in order: a graph's index is its seed.
	static func graphs(of family: GraphFuzzerCrossModuleMatrixFamily) -> [GraphFuzzerCrossModuleMatrixGraph] {
		switch family {
		case .filled:
			filledGraphs
		case .fills:
			fillsGraphs
		}
	}

	/// The lines of `family`'s list, one a graph. An empty line lists the graph of every property's default.
	static func listedLines(of family: GraphFuzzerCrossModuleMatrixFamily) -> [String] {
		switch family {
		case .filled:
			filledList.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
		case .fills:
			fillsList.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
		}
	}

	/// The source of the graph of `seed` in `family`.
	static func source(forSeed seed: UInt64, of family: GraphFuzzerCrossModuleMatrixFamily) throws -> GraphFuzzerLoopMatrixSource {
		let graphs = graphs(of: family)
		guard graphs.indices.contains(Int(clamping: seed)), let source = graphs[Int(clamping: seed)].source else {
			throw GraphFuzzerInfrastructureError(description: "The cross-module matrix lists no \(family.rawValue) graph \(seed) that can be built.")
		}
		return source
	}

	/// How many of `family`'s first graphs a pull request judges: the fewest the test matrix found that hold every pair of
	/// values its graphs hold. A release judges every graph.
	static func pullRequestGraphCount(of family: GraphFuzzerCrossModuleMatrixFamily) -> Int {
		switch family {
		case .filled:
			110
		case .fills:
			388
		}
	}

	/// The graphs of `family` on which this tree's generator traps, which would end a run and its report, so release
	/// acceptance does not run this tree over them and reads each as rejected (`trappingRun`). Each is an open defect
	/// `listedSeedsByRelease` lists; the fix that removes the trap removes its seed here.
	static func seedsTrappingThisTree(of family: GraphFuzzerCrossModuleMatrixFamily) -> Set<UInt64> {
		switch family {
		case .filled:
			[]
		case .fills:
			// Index out of range in `TypeKeyLayout.type(of:label:)` while a mock is laid out.
			[254]
		}
	}

	/// What release acceptance reads for a graph on which this tree's generator traps.
	static let trappingRun = GraphFuzzerReleaseRun(outcome: .rejected(diagnostics: "error: \(trapDiagnostic)"))

	/// The error `trappingRun` reports.
	static let trapDiagnostic = "This tree’s generator traps on this graph, so release acceptance does not run it (GraphFuzzerCrossModuleMatrix.seedsTrappingThisTree)."

	/// Each pair of values of two properties `graph` holds.
	static func valuePairs(of graph: GraphFuzzerCrossModuleMatrixGraph) -> Set<String> {
		let values = graph.family.axes.map { "\($0.name)=\(graph.values[$0.name] ?? "")" }
		var pairs = Set<String>()
		for first in values.indices {
			for second in values.indices where second > first {
				pairs.insert("\(values[first]) \(values[second])")
			}
		}
		return pairs
	}

	private static let filledGraphs = listedLines(of: .filled).compactMap { GraphFuzzerCrossModuleMatrixGraph(family: .filled, line: $0) }
	private static let fillsGraphs = listedLines(of: .fills).compactMap { GraphFuzzerCrossModuleMatrixGraph(family: .fills, line: $0) }
}

// MARK: - Building a graph

/// A graph being built: its types in declaration order, each with its properties, and what the library module declares
/// besides them.
private struct GraphFuzzerCrossModuleMatrixDraft {
	typealias Property = GraphFuzzerLoopMatrixSource.Property

	init(values: [String: String]) {
		self.values = values
	}

	let values: [String: String]
	/// The types, in the order the module's file declares them.
	private(set) var typeNames = [String]()
	private var propertiesByTypeName = [String: [Property]]()
	private var attributeArgumentsByTypeName = [String: [String]]()
	/// The types the library module declares; the app declares the rest.
	private var libraryTypeNames = Set<String>()
	/// The types an erased builder boxes (`AnyS`), declared beside the type.
	private var boxedTypeNames = Set<String>()
	/// The protocols the library declares, each with the type that conforms to it.
	private var protocols = [(name: String, conformingTypeName: String?)]()
	/// The value types the library declares beside the protocols.
	private var valueTypeNames = [String]()

	private subscript(_ key: String) -> String {
		values[key] ?? ""
	}

	private static func form(_ form: String, of type: String) -> String {
		switch form {
		case "L": "LazilyInstantiated<\(type)>"
		case "SL": "SendableLazilyInstantiated<\(type)>"
		case "I": "Instantiator<\(type)>"
		case "SI": "SendableInstantiator<\(type)>"
		case "E": "ErasedInstantiator<(), \(type)>"
		case "SE": "SendableErasedInstantiator<(), \(type)>"
		default: type
		}
	}

	private static func labelSuffix(ofForm form: String) -> String {
		switch form {
		case "V": ""
		case "L", "SL": "Lazy"
		default: "Builder"
		}
	}

	private static func lowercasingFirst(_ name: String) -> String {
		name.prefix(1).lowercased() + name.dropFirst()
	}

	/// The optional of `type`, as a property that receives it only if available spells it.
	private static func optional(_ type: String) -> String {
		type.contains(" ") && !type.contains("<") ? "(\(type))?" : "\(type)?"
	}

	private mutating func declare(_ name: String, inLibrary isInLibrary: Bool) {
		guard propertiesByTypeName[name] == nil else { return }
		typeNames.append(name)
		propertiesByTypeName[name] = []
		attributeArgumentsByTypeName[name] = []
		if isInLibrary {
			libraryTypeNames.insert(name)
		}
	}

	private func declares(_ name: String) -> Bool {
		propertiesByTypeName[name] != nil
	}

	private mutating func append(_ property: Property, to name: String) {
		propertiesByTypeName[name, default: []].append(property)
	}

	private func properties(of name: String) -> [Property] {
		propertiesByTypeName[name] ?? []
	}

	private mutating func decorate(_ name: String, with argument: String) {
		attributeArgumentsByTypeName[name, default: []].append(argument)
	}

	/// The property through which a type holds `name` in `form`, with an erased builder boxing it.
	private mutating func hold(_ name: String, as form: String, label: String? = nil, forwardedType: String? = nil) -> Property {
		let label = label ?? Self.lowercasingFirst(name) + Self.labelSuffix(ofForm: form)
		if form == "E" || form == "SE" {
			boxedTypeNames.insert(name)
			var type = Self.form(form, of: "Any\(name)")
			if let forwardedType {
				type = type.replacingOccurrences(of: "<()", with: "<\(forwardedType)")
			}
			return Property(attribute: "@Instantiated(fulfilledByType: \"\(name)\", erasedToConcreteExistential: true)", label: label, type: type)
		}
		return Property(attribute: "@Instantiated", label: label, type: Self.form(form, of: name))
	}

	// MARK: filled

	/// Builds a `filled` graph, or returns `false` when its properties contradict each other.
	mutating func buildFilled() -> Bool {
		let hasMiddle = self["middle"] != "none"
		if !hasMiddle, ["holder", "backTo", "top", "top2"].contains(where: { self[$0] == "M" }) || self["absent"].contains("M") || self["reader"].contains("M") || self["inner"] != "none" || self["seams"] == "S+M" {
			return false
		}
		if self["carried"] == "none", self["top"] == "x" || [self["form"], self["provider"], self["reader"], self["read"]] != ["V", "top", "S", "oia"] {
			return false
		}
		if self["absent"] == "none", self["absentForm"] != "V" {
			return false
		}
		if self["top2"] == "none", self["top2Form"] != "I" {
			return false
		}
		if self["top"] == "x", self["topForm"] != "V" {
			return false
		}
		let forwardsInt = self["forwards"] == "Int"
		func hold(_ name: String, as form: String) -> Property {
			self.hold(name, as: form, forwardedType: name == "S" && forwardsInt ? "Int" : nil)
		}
		func place(filledBy name: String, protocolName: String, form: String, label: String) -> Property {
			Property(attribute: "@Instantiated(fulfilledByType: \"\(name)\")", label: label, type: Self.form(form, of: "any \(protocolName)"))
		}
		declare("Top", inLibrary: false)
		declare("S", inLibrary: true)
		declare("Fill", inLibrary: false)
		protocols.append(("V", "Fill"))
		if hasMiddle {
			declare("M", inLibrary: true)
			append(hold("M", as: self["middle"]), to: "S")
		}
		append(place(filledBy: "Fill", protocolName: "V", form: self["hole"], label: "hole"), to: self["holder"])
		append(hold(self["backTo"], as: self["back"]), to: "Fill")
		if self["inner"] != "none" {
			append(hold("S", as: self["inner"]), to: "M")
		}
		if self["second"] != "none" {
			let isSelf = self["second"] == "self"
			declare("Fill2", inLibrary: false)
			protocols.append(("P", "Fill2"))
			append(place(filledBy: "Fill2", protocolName: "P", form: isSelf ? "E" : self["second"], label: "other"), to: "S")
			append(hold(isSelf ? "Fill2" : "S", as: "I"), to: "Fill2")
		}
		if self["absent"] != "none" {
			protocols.append(("Gone", nil))
			let type = ["V": "(any Gone)?", "E": "ErasedInstantiator<(), any Gone>?", "SE": "SendableErasedInstantiator<(), any Gone>?"][self["absentForm"]] ?? ""
			for name in self["absent"].split(separator: "+").map(String.init) {
				append(Property(attribute: "@Instantiated(onlyIfAvailable: true)", label: "gone", type: type), to: name)
			}
		}
		if self["carried"] != "none" {
			let carried = self["carried"]
			let form = self["form"]
			let carriedType = ["Fill": "any V", "S": "S", "Leaf": "Leaf", "nobody": "Token"][carried] ?? ""
			if ["E", "SE"].contains(form) && carried != "Fill" || ["I", "SI"].contains(form) && ["Fill", "nobody"].contains(carried) || carried == "S" && forwardsInt && ["V", "L", "SL"].contains(form) {
				return false
			}
			let type = Self.form(form, of: carriedType)
			if carried == "Leaf" {
				declare("Leaf", inLibrary: true)
			}
			if carried == "nobody" {
				valueTypeNames.append("Token")
				if self["read"] != "oia" || self["provider"] != "top" {
					return false
				}
			} else {
				var provider = "Top"
				if self["provider"] == "mid" {
					declare("Mid", inLibrary: false)
					append(Property(attribute: "@Instantiated", label: "mid", type: "Mid"), to: "Top")
					provider = "Mid"
				}
				append(Property(attribute: carried == "Fill" ? "@Instantiated(fulfilledByType: \"Fill\")" : "@Instantiated", label: "x", type: type), to: provider)
			}
			let read = self["read"] == "same"
				? Property(attribute: "@Received", label: "x", type: type)
				: Property(attribute: "@Received(onlyIfAvailable: true)", label: "x", type: Self.optional(type))
			for name in self["reader"].split(separator: "+").map(String.init) {
				if self["position"] == "first" {
					propertiesByTypeName[name, default: []].insert(read, at: 0)
				} else {
					append(read, to: name)
				}
			}
		} else if self["position"] != "first" {
			return false
		}
		let holdsTop = declares("Mid") ? "Mid" : "Top"
		for (name, form) in [(self["top"], self["topForm"]), (self["top2"], self["top2Form"])] where name != "none" && name != "x" {
			if name == "S", forwardsInt, ["V", "L"].contains(form) {
				return false
			}
			let property = hold(name, as: form)
			guard !properties(of: holdsTop).contains(where: { $0.label == property.label }) else { return false }
			append(property, to: holdsTop)
		}
		if forwardsInt {
			let holdsSeamDirectly = typeNames.contains { properties(of: $0).contains { $0.type.range(of: #"^(Sendable)?LazilyInstantiated<S>$|^S$"#, options: .regularExpression) != nil } }
			guard !holdsSeamDirectly else { return false }
			append(Property(attribute: "@Forwarded", label: "count", type: "Int"), to: "S")
		}
		let output = self["output"]
		if ["production", "allMocks", "allPublic"].contains(output) {
			decorate("Top", with: "isRoot: true")
		}
		if output == "seam" {
			decorate("Top", with: "generateDependencyTree: true")
		}
		for name in ["S": ["S"], "S+M": ["S", "M"], "none": []][self["seams"]] ?? [] {
			decorate(name, with: "generateDependencyTree: true")
		}
		if output == "mock" || output == "publicMock" {
			decorate("Top", with: "generateMock: \(output == "mock" ? "true" : ".public")")
		}
		if output == "allMocks" || output == "allPublic" {
			for name in typeNames {
				decorate(name, with: "generateMock: \(output == "allMocks" ? "true" : ".public")")
			}
		}
		// A box the app declares can't be named by a library type.
		for boxed in boxedTypeNames where !libraryTypeNames.contains(boxed) {
			if libraryTypeNames.contains(where: { properties(of: $0).contains { $0.type.range(of: "\\bAny\(boxed)\\b", options: .regularExpression) != nil } }) {
				return false
			}
		}
		return true
	}

	// MARK: fills

	/// Builds a `fills` graph, or returns `false` when its properties contradict each other.
	mutating func buildFills() -> Bool {
		let hasMiddle = self["middle"] != "none"
		if !hasMiddle, ["pAt", "q", "leaf", "user", "open", "opensP", "opensQ", "xOpens", "top", "top2"].contains(where: { self[$0] == "M" }) || self["m"] != "none" || self["seams"] == "S+M" {
			return false
		}
		let hasX = self["opensP"] == "X" || self["opensQ"] == "X"
		let hasQ = self["q"] != "none"
		if !hasX, self["x"] != "none" || self["xMan"] != "oia" || self["xOpens"] != "S" {
			return false
		}
		if !hasQ, self["opensP"] == "Q" || self["opensQ"] != "none" || self["readQ"] != "none" || [self["readP"], self["readP2"], self["x"], self["m"]].contains("other") || self["top2"] == "fillQ" || self["qForm"] != "V" || self["qBy"] != "listed" {
			return false
		}
		if hasX, self["x"] == "none", self["xOpens"] == "none" {
			return false
		}
		for (read, manner) in [("readP", "manP"), ("readP2", "manP2"), ("readQ", "manQ")] where self[read] == "none" && self[manner] != "oia" {
			return false
		}
		if self["readP2"] != "none", self["readP2"] == self["readP"] {
			return false
		}
		if self["readP"] == "none", self["readP2"] == "none", self["whereP"] != "self" {
			return false
		}
		if self["readQ"] == "none", self["whereQ"] != "self" {
			return false
		}
		if self["opensP"] == "none", self["opensPForm"] != "I" {
			return false
		}
		if self["opensQ"] == "none", self["opensQForm"] != "I" {
			return false
		}
		if self["leaf"] == "none", self["leafForm"] != "V" {
			return false
		}
		let forwardingTypeName = self["user"]
		/// The property through which a type holds `name`, or `nil` where `name` forwards a value and `form` builds it.
		func hold(_ name: String, as form: String, label: String? = nil) -> Property? {
			let forwards = name == forwardingTypeName
			if ["V", "L", "SL"].contains(form), forwards {
				return nil
			}
			return self.hold(name, as: form, label: label, forwardedType: forwards ? "User" : nil)
		}
		func place(_ protocolName: String, form: String, by: String) -> Property? {
			let type = "any \(protocolName)"
			let fillingTypeName = "Fill\(protocolName)"
			let label = protocolName.lowercased() + "Place"
			if form == "O" {
				return Property(attribute: "@Instantiated(\(by == "named" ? "fulfilledByType: \"\(fillingTypeName)\", " : "")onlyIfAvailable: true)", label: label, type: "(\(type))?")
			}
			if ["E", "SE"].contains(form), by == "listed" {
				return nil
			}
			return Property(attribute: by == "named" ? "@Instantiated(fulfilledByType: \"\(fillingTypeName)\")" : "@Instantiated", label: label, type: Self.form(form, of: type))
		}
		var isValid = true
		func append(_ property: Property?, to name: String) {
			if let property {
				self.append(property, to: name)
			} else {
				isValid = false
			}
		}
		declare("S", inLibrary: true)
		var heldMiddle: Property?
		if hasMiddle {
			declare("M", inLibrary: true)
			heldMiddle = hold("M", as: self["middle"], label: "m")
			append(heldMiddle, to: "S")
		}
		let firstPlace = place("P", form: self["pForm"], by: self["pBy"])
		append(firstPlace, to: self["pAt"])
		let secondPlace = hasQ ? place("Q", form: self["qForm"], by: self["qBy"]) : nil
		if hasQ {
			append(secondPlace, to: self["q"])
		}
		let leafProperty = Property(attribute: "", label: "leaf", type: Self.form(self["leafForm"], of: "Leaf"))
		if self["leaf"] != "none" {
			declare("Leaf", inLibrary: true)
			append(Property(attribute: "@Instantiated", label: "leaf", type: leafProperty.type), to: self["leaf"])
		}
		if self["user"] != "none" {
			append(Property(attribute: "@Forwarded", label: "user", type: "User"), to: self["user"])
		}
		let openProperty = Property(attribute: "@Instantiated(onlyIfAvailable: true)", label: "open", type: "(any Open)?")
		if self["open"] != "none" {
			append(openProperty, to: self["open"])
		}
		guard isValid else { return false }
		func label(_ read: String, readBy filling: String) -> Property? {
			switch read {
			case "own": filling == "P" ? firstPlace : secondPlace
			case "other": filling == "P" ? secondPlace : firstPlace
			case "leaf": self["leaf"] != "none" ? leafProperty : nil
			case "user": self["user"] != "none" ? Property(attribute: "", label: "user", type: "User") : nil
			case "m": heldMiddle
			case "open": self["open"] != "none" ? openProperty : nil
			default: nil
			}
		}
		func reading(_ read: String, manner: String, readBy filling: String) -> Property? {
			guard let declared = label(read, readBy: filling) else { return nil }
			let label = declared.label
			let type = declared.type
			let optional = type.hasSuffix("?") ? type : Self.optional(type)
			let metatype = type.contains(" ") || type.contains("?") ? "(\(type)).self" : "\(type).self"
			switch manner {
			case "same":
				return Property(attribute: "@Received", label: label, type: type)
			case "renamed":
				return Property(attribute: "@Received(fulfilledByDependencyNamed: \"\(label)\", ofType: \(metatype))", label: "\(label)Too", type: type)
			case "oiaRenamed":
				return Property(attribute: "@Received(fulfilledByDependencyNamed: \"\(label)\", ofType: \(metatype), onlyIfAvailable: true)", label: "\(label)Too", type: optional)
			default:
				return Property(attribute: "@Received(onlyIfAvailable: true)", label: label, type: optional)
			}
		}
		let fillings: [(name: String, reads: [(String, String)], depth: String, opens: String, opensForm: String)] = [
			("P", [(self["readP"], self["manP"]), (self["readP2"], self["manP2"])], self["whereP"], self["opensP"], self["opensPForm"]),
			("Q", [(self["readQ"], self["manQ"])], self["whereQ"], self["opensQ"], self["opensQForm"]),
		]
		for filling in fillings where filling.name == "P" || hasQ {
			let name = "Fill\(filling.name)"
			declare(name, inLibrary: false)
			var reader = name
			if filling.depth != "self" {
				reader = "Sub\(filling.name)"
				declare(reader, inLibrary: false)
				append(hold(reader, as: ["sub": "V", "subBuilder": "I", "subSendable": "SI"][filling.depth] ?? ""), to: name)
			}
			for (read, manner) in filling.reads where read != "none" {
				append(reading(read, manner: manner, readBy: filling.name), to: reader)
			}
			if filling.opens != "none" {
				append(hold(["Q": "FillQ", "P": "FillP"][filling.opens] ?? filling.opens, as: filling.opensForm), to: name)
			}
		}
		if hasX {
			declare("X", inLibrary: true)
			if self["x"] != "none" {
				append(reading(self["x"], manner: self["xMan"], readBy: "P"), to: "X")
			}
			if self["xOpens"] != "none" {
				append(hold(self["xOpens"], as: "I"), to: "X")
			}
		}
		if self["m"] != "none" {
			guard self[self["m"] == "own" ? "pAt" : "q"] == "S" else { return false }
			append(reading(self["m"], manner: "oia", readBy: "P"), to: "M")
		}
		declare("Top", inLibrary: false)
		var holdsTop = "Top"
		if self["through"] != "none" {
			declare("Vault", inLibrary: true)
			append(Property(attribute: "@Instantiated", label: "vault", type: "Vault"), to: "Top")
			holdsTop = "Vault"
			if self["top"] == "fillP" || self["top2"].hasPrefix("fill") {
				return false
			}
		}
		if self["top"] == self["top2"] {
			return false
		}
		for (name, form) in [(self["top"], self["topForm"]), (self["top2"], "I")] where name != "none" {
			append(hold(["fillP": "FillP", "fillQ": "FillQ"][name] ?? name, as: form), to: holdsTop)
		}
		guard isValid, typeNames.allSatisfy({ Set(properties(of: $0).map(\.label)).count == properties(of: $0).count }) else { return false }
		if self["order"] == "last" {
			for name in typeNames {
				propertiesByTypeName[name]?.reverse()
			}
		}
		let output = self["output"]
		if ["production", "allMocks", "allPublic"].contains(output) {
			decorate("Top", with: "isRoot: true")
		}
		if output == "seam" {
			decorate("Top", with: "generateDependencyTree: true")
		}
		for name in self["seams"].split(separator: "+").map(String.init) + (self["through"] != "none" ? ["Vault"] : []) {
			decorate(name, with: "generateDependencyTree: true")
		}
		protocols.append(("P", "FillP"))
		if hasQ {
			protocols.append(("Q", "FillQ"))
		}
		if self["open"] != "none" {
			protocols.append(("Open", "RealOpen"))
			declare("RealOpen", inLibrary: false)
		}
		if self["user"] != "none" {
			valueTypeNames.append("User")
		}
		for name in typeNames {
			let fulfilled = ["FillP": "P", "FillQ": "Q", "RealOpen": "Open"][name]
			if let fulfilled {
				decorate(name, with: "fulfillingAdditionalTypes: [\(fulfilled).self]")
			}
			if output == "publicMock", name == "Top" {
				decorate(name, with: "generateMock: .public")
			}
			if output == "allMocks" || output == "allPublic" {
				decorate(name, with: "generateMock: \(output == "allMocks" ? "true" : ".public")")
			}
		}
		return true
	}

	// MARK: Source

	func makeSource() -> GraphFuzzerLoopMatrixSource {
		var supportingDeclarations = [GraphFuzzerLoopMatrixSource.SupportingDeclaration]()
		func support(_ name: String, in module: GraphFuzzerModule = .seamModule, _ text: String) {
			supportingDeclarations.append(GraphFuzzerLoopMatrixSource.SupportingDeclaration(name: name, module: module, text: text))
		}
		var fulfillingTypeNames = [String: String]()
		for declared in protocols {
			support(declared.name, "public protocol \(declared.name): Sendable {}")
			if let conformingTypeName = declared.conformingTypeName {
				fulfillingTypeNames[declared.name] = conformingTypeName
			} else {
				// A class SafeDI doesn't read, so that a probe can pass a value where the graph has none.
				let standInName = "\(declared.name)StandIn"
				support(standInName, """
				public final class \(standInName): \(declared.name) {
					public init() {}

					\(GraphFuzzerLoopMatrixSource.creationStamp)
				}
				""")
				fulfillingTypeNames[declared.name] = standInName
			}
		}
		for name in valueTypeNames {
			// A class, so that the value of each opening is an instance of its own: two structures without properties read alike,
			// and a round that is handed another round's value would pass.
			support(name, "public final class \(name): Sendable {\n\tpublic init() {}\n}")
		}
		support(GraphFuzzerLoopMatrixSource.creationCounterName, DifferentialValueCreationStamp.counterDeclaration(named: GraphFuzzerLoopMatrixSource.creationCounterName))
		var types = [GraphFuzzerLoopMatrixSource.InstantiableType]()
		for name in typeNames {
			let module: GraphFuzzerModule = libraryTypeNames.contains(name) ? .seamModule : .samePackageCaller
			let protocolNames = protocols.filter { $0.conformingTypeName == name }.map(\.name)
			types.append(GraphFuzzerLoopMatrixSource.InstantiableType(
				name: name,
				module: module,
				attributeArguments: Self.ordered(attributeArgumentsByTypeName[name] ?? []),
				protocolNames: protocolNames,
				properties: properties(of: name),
				hasHandWrittenMock: false,
			))
			if boxedTypeNames.contains(name) {
				support("Any\(name)", in: module, """
				public final class Any\(name): Sendable {
					public init(_ value: \(name)) {
						self.value = value
					}

					public let value: \(name)

					\(GraphFuzzerLoopMatrixSource.creationStamp)
				}
				""")
			}
		}
		return GraphFuzzerLoopMatrixSource(
			namesModules: true,
			isSendable: true,
			takesDefaultedParameter: false,
			types: types,
			supportingDeclarations: supportingDeclarations,
			fulfillingTypeNames: fulfillingTypeNames,
		)
	}

	/// `arguments` in the order `@Instantiable` takes them.
	private static func ordered(_ arguments: [String]) -> [String] {
		let order = ["isRoot", "generateDependencyTree", "fulfillingAdditionalTypes", "generateMock"]
		return arguments.enumerated().sorted { first, second in
			let firstRank = order.firstIndex { first.element.hasPrefix($0) } ?? order.count
			let secondRank = order.firstIndex { second.element.hasPrefix($0) } ?? order.count
			return (firstRank, first.offset) < (secondRank, second.offset)
		}.map(\.element)
	}
}

// MARK: - Fixture

extension GraphFuzzerLoopMatrixSource {
	/// The fixture of a cross-module matrix graph, its type names prefixed as `seed`'s are: one file a module, which
	/// declares the module's supporting declarations and then its types in the graph's order, each box after its type,
	/// as the test matrix wrote them, since the order of declarations can decide what SafeDI accepts.
	func crossModuleFixture(seed: UInt64) -> GraphFuzzerFixture {
		var contents = [String]()
		for (module, fileName) in [(GraphFuzzerModule.seamModule, "Library"), (.samePackageCaller, "App")] {
			var lines = [GraphFuzzerModule.marker + module.name, GraphFuzzerFixture.fileNameMarker + "\(fileName).swift"]
			if module == .samePackageCaller {
				lines.append("import \(GraphFuzzerModule.seamModule.name)")
			}
			var parts = [lines.joined(separator: "\n")]
			let boxNames = Set(types.map { "Any\($0.name)" })
			parts += supportingDeclarations.filter { $0.module == module && !boxNames.contains($0.name) }.map(\.text)
			for type in types where type.module == module {
				parts.append(text(of: type))
				if let box = supportingDeclarations.first(where: { $0.name == "Any\(type.name)" }) {
					parts.append(box.text)
				}
			}
			contents.append(prefixingTypeNames(in: parts.joined(separator: "\n\n") + "\n", seed: seed))
		}
		return .seamCorpusFixture(seed: seed, swiftFileContent: contents)
	}
}
