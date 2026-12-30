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
import SwiftParser
import SwiftSyntax

// MARK: - Loop matrix

/// A graph of the loop matrix: one label followed through a loop of types, spelled by one value for each property of
/// the graph. The base, seam and public mock corpora draw large graphs at random, so a graph that combines two given
/// properties may never come up; the loop matrix lists its graphs (`GraphFuzzerLoopMatrix.graphs`), so that every pair
/// of property values that can stand together does.
///
/// `Root` holds the loop, through `Mid` where there is one (the type that holds it is the type *above* the loop). The
/// loop's types are `A`, `B` and `C`. The label, `leaf`, is declared somewhere and read somewhere else, in the form the
/// declaration has or in another. The first value of each property is the one a graph that says nothing about it has.
struct GraphFuzzerLoopMatrixGraph: Hashable {
	/// The loop's types: none (`A` holds `B`, and nothing closes), `A` alone, `A` and `B`, all three in a ring, the ring
	/// with a second way back from `B` to `A`, or two loops that share `A`.
	enum Shape: String, CaseIterable {
		case none
		case one
		case two
		case three
		case chord
		case eight
	}

	/// How a property holds a type.
	enum Holding: String, CaseIterable {
		case value
		case instantiator
		case erased
		case sendableInstantiator
		case sendableErased
		case lazy
		case sendableLazy

		var isSendable: Bool {
			switch self {
			case .sendableInstantiator, .sendableErased, .sendableLazy:
				true
			case .value, .instantiator, .erased, .lazy:
				false
			}
		}
	}

	/// Where the type above enters the loop: at `A`, at `A` and at `B`, or at `A` twice, under a second label in another
	/// form.
	enum Entry: String, CaseIterable {
		case first
		case firstAndSecond
		case firstTwice
	}

	/// The type between the root and the loop.
	enum Middle: String, CaseIterable {
		case none
		case value
		case instantiator
	}

	/// What the label names: a type outside the loop, one outside it that builds `A` itself, the loop's `A` or `B`, or
	/// the loop's own property that holds `A` or `B`, which no other property declares.
	enum Named: String, CaseIterable {
		case leaf
		case leafBuildingA
		case a
		case b
		case propertyHoldingA
		case propertyHoldingB
	}

	/// The form the label is declared in.
	enum Form: String, CaseIterable {
		case value
		case anyProtocol
		case protocolWithoutAny
		case typeAlias
		case lazy
		case sendableLazy
		case instantiator
		case sendableInstantiator
		case erased
		case sendableErased
		case forwarded
		case onlyIfAvailable
		/// Only if available, of a type nothing fulfills.
		case onlyIfAvailableAbsent
		/// Of a type that isn't `@Instantiable`, which a mock or a seam takes as a parameter.
		case notInstantiable
		case lazyAnyProtocol
		case forwardedClosure
		case forwardedOptional

		var isForwarded: Bool {
			switch self {
			case .forwarded, .forwardedClosure, .forwardedOptional:
				true
			case .value, .anyProtocol, .protocolWithoutAny, .typeAlias, .lazy, .sendableLazy, .instantiator, .sendableInstantiator, .erased, .sendableErased, .onlyIfAvailable, .onlyIfAvailableAbsent, .notInstantiable, .lazyAnyProtocol:
				false
			}
		}
	}

	/// The types that declare the label.
	enum Declarer: String, CaseIterable {
		case above
		case root
		case a
		case b
		case aboveAndA
		case aboveAndB
		case aAndB
		case rootAndMiddle
		case nowhere
		case c
		case aAndC
		case bAndC
		case aboveAndAAndB

		/// The declaring types, with `above` the type that holds the loop.
		func typeNames(above: String) -> [String] {
			switch self {
			case .above:
				[above]
			case .root:
				["Root"]
			case .a:
				["A"]
			case .b:
				["B"]
			case .aboveAndA:
				[above, "A"]
			case .aboveAndB:
				[above, "B"]
			case .aAndB:
				["A", "B"]
			case .rootAndMiddle:
				["Root", "Mid"]
			case .nowhere:
				[]
			case .c:
				["C"]
			case .aAndC:
				["A", "C"]
			case .bAndC:
				["B", "C"]
			case .aboveAndAAndB:
				[above, "A", "B"]
			}
		}
	}

	/// The form of every declaration of the label but the first.
	enum LaterForm: String, CaseIterable {
		case same
		case value
		case lazy
		case sendableLazy
		case instantiator
		case lazyAnyProtocol

		func form(first: Form) -> Form {
			switch self {
			case .same:
				first
			case .value:
				.value
			case .lazy:
				.lazy
			case .sendableLazy:
				.sendableLazy
			case .instantiator:
				.instantiator
			case .lazyAnyProtocol:
				.lazyAnyProtocol
			}
		}
	}

	/// Whether a declaration of the label stands before its type's other properties or after them.
	enum Position: String, CaseIterable {
		case first
		case last
	}

	/// The type that receives the label under another name than it is declared under: none, the type above, or `A`.
	enum Rename: String, CaseIterable {
		case none
		case above
		case a
	}

	/// The type that declares a second label of the same type, which `B` reads.
	enum Twin: String, CaseIterable {
		case none
		case root
		case a
	}

	/// Whether the labelled type reads a label of its own, declared by the root and again inside the loop.
	enum LeafReads: String, CaseIterable {
		case none
		case required
		case onlyIfAvailable
	}

	/// A type that reads the label: one of the loop's, a type one of them holds by value or through an instantiator, a
	/// type beside the loop, or the type above.
	enum Reader: String, CaseIterable {
		case a
		case b
		case belowA
		case belowB
		case builderBelowA
		case builderBelowB
		case beside
		case builderBeside
		case above
		case c
	}

	/// The second type that reads the label.
	enum SecondReader: String, CaseIterable {
		case none
		case a
		case b
		case belowA
		case belowB
		case builderBelowB
		case beside
		case above
		case c

		var reader: Reader? {
			switch self {
			case .none:
				nil
			case .a:
				.a
			case .b:
				.b
			case .belowA:
				.belowA
			case .belowB:
				.belowB
			case .builderBelowB:
				.builderBelowB
			case .beside:
				.beside
			case .above:
				.above
			case .c:
				.c
			}
		}
	}

	/// The form a reader receives the label in. `other` is another spelling or type of the declaration's, and `second`
	/// the form of its second declaration.
	enum ReadForm: String, CaseIterable {
		case same
		case other
		case value
		case lazy
		case renamed
		case second
		case onlyIfAvailable
		case onlyIfAvailableOther
		case onlyIfAvailableValue
		case onlyIfAvailableLazy
		case onlyIfAvailableSendableLazy
		case onlyIfAvailableInstantiator
		case onlyIfAvailableLazyAnyProtocol
		case onlyIfAvailableAbsent
		case onlyIfAvailableRenamed
		case onlyIfAvailableSecond
	}

	/// The types that each read a second label, of a type that isn't `@Instantiable`, which the mock or seam takes a
	/// builder of.
	enum SuppliedBuilder: String, CaseIterable {
		case none
		case a
		case b
		case aAndB
		case belowA

		var readerTypeNames: [String] {
			switch self {
			case .none:
				[]
			case .a:
				["A"]
			case .b:
				["B"]
			case .aAndB:
				["A", "B"]
			case .belowA:
				["Deep"]
			}
		}
	}

	/// What SafeDI generates for the graph: a root, a mock of one or every type, a seam, or any of these across two
	/// modules, the loop in the first (`library…`) or in the second, where it fills a seam of the first (`fill…`).
	enum Output: String, CaseIterable {
		case production
		case mock
		case mockOfA
		case publicMock
		case publicMockOfA
		case publicMockOfAll
		case seam
		case seamInLoop
		case library
		case librarySeam
		case libraryPublicMock
		/// A mock of the root where `A` has a hand-written `mock()`.
		case handWrittenMockOfA
		case fill
		case fillMock

		/// Whether the second module fills a seam of the first.
		var fillsSeam: Bool {
			switch self {
			case .fill, .fillMock:
				true
			case .production, .mock, .mockOfA, .publicMock, .publicMockOfA, .publicMockOfAll, .seam, .seamInLoop, .library, .librarySeam, .libraryPublicMock, .handWrittenMockOfA:
				false
			}
		}

		/// Whether the loop is in a module of its own beneath the root's.
		var isLibrary: Bool {
			switch self {
			case .library, .librarySeam, .libraryPublicMock:
				true
			case .production, .mock, .mockOfA, .publicMock, .publicMockOfA, .publicMockOfAll, .seam, .seamInLoop, .handWrittenMockOfA, .fill, .fillMock:
				false
			}
		}

		/// The arguments of each type's `@Instantiable`, by the type's name: `nil` the argument every type has.
		func argument(ofTypeNamed typeName: String) -> String? {
			switch (self, typeName) {
			case (.production, "Root"), (.seamInLoop, "Root"), (.library, "Root"), (.librarySeam, "Root"), (.fill, "Root"):
				"isRoot: true"
			case (.mock, "Root"), (.handWrittenMockOfA, "Root"), (.libraryPublicMock, "Root"), (.fillMock, "Root"), (.mockOfA, "A"):
				"generateMock: true"
			case (.publicMock, "Root"), (.publicMockOfA, "A"), (.libraryPublicMock, "A"), (.publicMockOfAll, _):
				"generateMock: .public"
			case (.seam, "Root"), (.seamInLoop, "A"), (.librarySeam, "A"), (.fill, "Mid"), (.fillMock, "Mid"):
				"generateDependencyTree: true"
			case (.production, _), (.mock, _), (.mockOfA, _), (.publicMock, _), (.publicMockOfA, _), (.seam, _), (.seamInLoop, _), (.library, _), (.librarySeam, _), (.libraryPublicMock, _), (.handWrittenMockOfA, _), (.fill, _), (.fillMock, _):
				nil
			}
		}
	}

	/// Whether every `@Instantiable` type's initializer also takes a value with a default.
	enum DefaultedParameters: String, CaseIterable {
		case none
		case everyType
	}

	/// The order of each type's properties and of its initializer's parameters: as the graph is written, or reversed.
	enum PropertyOrder: String, CaseIterable {
		case written
		case reversed
	}

	var shape = Shape.none
	/// The property that closes the loop.
	var close = Holding.instantiator
	/// The loop's other properties.
	var along = Holding.value
	/// How the type above holds the loop.
	var enter = Holding.value
	var entry = Entry.first
	var middle = Middle.none
	var named = Named.leaf
	var form = Form.value
	var declared = Declarer.above
	var laterForm = LaterForm.same
	var position = Position.first
	var rename = Rename.none
	var twin = Twin.none
	var leafReads = LeafReads.none
	var reader = Reader.a
	var read = ReadForm.same
	var secondReader = SecondReader.none
	var secondRead = ReadForm.same
	var supplied = SuppliedBuilder.none
	var output = Output.production
	var defaults = DefaultedParameters.none
	var order = PropertyOrder.written
}

extension GraphFuzzerLoopMatrixGraph {
	/// A property of a graph: its name in a listed graph's line, its values, and how a line's value is read and written.
	struct Axis {
		let name: String
		let values: [String]
		let value: (GraphFuzzerLoopMatrixGraph) -> String
		/// Sets the property to the value of a raw name, and returns whether the property has that value.
		let setValue: (inout GraphFuzzerLoopMatrixGraph, String) -> Bool

		init<Value: RawRepresentable & CaseIterable>(_ name: String, _ keyPath: WritableKeyPath<GraphFuzzerLoopMatrixGraph, Value>) where Value.RawValue == String {
			self.name = name
			values = Value.allCases.map(\.rawValue)
			value = { $0[keyPath: keyPath].rawValue }
			setValue = { graph, rawValue in
				guard let value = Value(rawValue: rawValue) else { return false }
				graph[keyPath: keyPath] = value
				return true
			}
		}
	}

	static var axes: [Axis] {
		[
			Axis("shape", \.shape),
			Axis("close", \.close),
			Axis("along", \.along),
			Axis("enter", \.enter),
			Axis("entry", \.entry),
			Axis("middle", \.middle),
			Axis("named", \.named),
			Axis("form", \.form),
			Axis("declared", \.declared),
			Axis("laterForm", \.laterForm),
			Axis("position", \.position),
			Axis("rename", \.rename),
			Axis("twin", \.twin),
			Axis("leafReads", \.leafReads),
			Axis("reader", \.reader),
			Axis("read", \.read),
			Axis("secondReader", \.secondReader),
			Axis("secondRead", \.secondRead),
			Axis("supplied", \.supplied),
			Axis("output", \.output),
			Axis("defaults", \.defaults),
			Axis("order", \.order),
		]
	}

	/// The graph a line lists, `shape=two close=lazy …`: each property the line doesn't name has its default, the one
	/// `GraphFuzzerLoopMatrixGraph()` has. `nil` when a word names no property, no value of it, or a property twice.
	init?(line: String) {
		self.init()
		var named = Set<String>()
		for word in line.split(separator: " ") {
			let parts = word.split(separator: "=", omittingEmptySubsequences: false).map(String.init)
			guard parts.count == 2, named.insert(parts[0]).inserted,
			      let axis = Self.axes.first(where: { $0.name == parts[0] }),
			      axis.setValue(&self, parts[1])
			else { return nil }
		}
	}

	/// The line that lists the graph: each property whose value isn't its default.
	var line: String {
		let defaultGraph = GraphFuzzerLoopMatrixGraph()
		return Self.axes.filter { $0.value(self) != $0.value(defaultGraph) }.map { "\($0.name)=\($0.value(self))" }.joined(separator: " ")
	}
}

// MARK: - Building a graph

/// The Swift source of a loop matrix graph, with bare type names, which `fixture(seed:)` prefixes.
struct GraphFuzzerLoopMatrixSource {
	struct Property: Equatable {
		let attribute: String
		let label: String
		let type: String
	}

	/// A type `@Instantiable` decorates.
	struct InstantiableType {
		let name: String
		let module: GraphFuzzerModule
		let attributeArguments: [String]
		let protocolNames: [String]
		var properties: [Property]
		let hasHandWrittenMock: Bool
	}

	/// A declaration SafeDI doesn't read as `@Instantiable`: a protocol, a type alias, or a plain class.
	struct SupportingDeclaration {
		let name: String
		let module: GraphFuzzerModule
		let text: String
	}

	/// The counter each class draws its creation stamp from (`DifferentialValueCreationStamp`), so that a comparison sees
	/// an object made earlier or later.
	static let creationCounterName = "CreationCounter"

	/// The stamp each class stores.
	static let creationStamp = DifferentialValueCreationStamp.property(counterNamed: creationCounterName)

	/// The class whose object each `@Instantiable` structure of an app with `passesOverrides` stores, and that property.
	static let structureIdentityName = "StructureIdentity"
	static let structureIdentity = DifferentialValueCreationStamp.identityProperty(ofTypeNamed: structureIdentityName)

	/// The classes that aren't `@Instantiable`, so that a mock or a seam takes a builder of them.
	static let builtTypeNames: Set<String> = ["Engine", "Leaf"]

	/// Whether the graph names its modules, as one with two does, and as one with a seam does: where SafeDI doesn't know
	/// the name of a seam's module, the seam can't take a builder of a type nothing fulfills.
	let namesModules: Bool
	let isSendable: Bool
	let takesDefaultedParameter: Bool
	var types: [InstantiableType]
	var supportingDeclarations: [SupportingDeclaration]
	/// The class that fulfills each protocol and type alias, by its name.
	let fulfillingTypeNames: [String: String]
	/// The type each type alias the probes write a value of names, by the alias's name, where its text is the app's own
	/// rather than the fuzzer's.
	var typeAliases = [String: String]()

	/// The type each generic type alias the probes write a value of names, such as `(Value) -> Void`, by the alias's name with
	/// its parameters, `Handler<Value>`, where its text is the app's own.
	var genericTypeAliases = [String: String]()

	/// The `@Instantiable` structures among `types`. The describer walks into a structure a probe passes, since a structure
	/// has no identity to know a sample by, so a probe passes none that holds a builder.
	var structureNames = Set<String>()
	/// The plain classes whose initializer takes only the route they are made on, `init(route: String)`.
	var routeTypeNames = Set<String>()
	/// Whether the probes call a builder of a type that is forwarded more than one property.
	var callsBuildersOfSeveralForwardedProperties = false
	/// Whether an entry that requires an optional no sample stands for is called with `nil`, rather than skipped.
	var passesNilWhereAnOptionalHasNoSample = false
	/// Whether each mock is also called once for each place `safeDIOverrides` offers, with a value there.
	var passesOverrides = false
	/// Whether a probe that overrides a place tells apart where a path leaves the way to it (`DifferentialValueProbe`).
	var followsWaysToOverriddenPlaces = false
	/// The parameters of each type's initializer, by the type's name, which say what an override that is handed what the
	/// type is built from builds it with, and how a sample of a type the probes know no other way is built.
	var initializerParameters = [String: [InitializerParameter]]()

	/// The actors among the types whose initializers `initializerParameters` holds.
	var actorNames = Set<String>()

	struct InitializerParameter: Equatable {
		let label: String
		let type: String
	}
}

/// Builds a graph's source from its properties, or finds that they contradict each other.
private struct GraphFuzzerLoopMatrixBuilder {
	typealias Graph = GraphFuzzerLoopMatrixGraph
	typealias Property = GraphFuzzerLoopMatrixSource.Property

	private let graph: Graph
	/// The loop's types, in the order it runs through them.
	private let loop: [String]
	/// The type that holds the loop.
	private let above: String
	private let declarers: [String]
	/// The type the label names: `Leaf`, or the loop's type.
	private var target: String
	private var typeNames = [String]()
	private var propertiesByTypeName = [String: [Property]]()
	/// The types an erased instantiator builds, each of which has a wrapper, `Any<Type>`.
	private var erasedTypeNames = [String]()

	private init(graph: Graph) {
		self.graph = graph
		loop = switch graph.shape {
		case .none, .two:
			["A", "B"]
		case .one:
			["A"]
		case .three, .chord, .eight:
			["A", "B", "C"]
		}
		above = graph.middle == .none ? "Root" : "Mid"
		declarers = graph.declared.typeNames(above: above)
		target = switch graph.named {
		case .a:
			"A"
		case .b:
			"B"
		case .leaf, .leafBuildingA, .propertyHoldingA, .propertyHoldingB:
			"Leaf"
		}
	}

	static func source(of graph: Graph) -> GraphFuzzerLoopMatrixSource? {
		var builder = GraphFuzzerLoopMatrixBuilder(graph: graph)
		guard builder.propertiesAgree else { return nil }
		return builder.build()
	}

	// MARK: Contradictions

	private var namesLoopType: Bool {
		graph.named == .a || graph.named == .b
	}

	private var namesLoopProperty: Bool {
		graph.named == .propertyHoldingA || graph.named == .propertyHoldingB
	}

	private var readers: [Graph.Reader] {
		[graph.reader] + (graph.secondReader.reader.map { [$0] } ?? [])
	}

	/// Whether the graph's properties can stand together. A property that says nothing beside the others must have its
	/// default value, so that no two graphs have one text.
	private var propertiesAgree: Bool {
		laterFormAndSecondReadSaySomething && shapeHasWhatOthersName && labelCanBeDeclared && forwardedLabelIsForwarded && readersReadWhatCanBe && renameHasALabel && fillIsASeamCall
	}

	private var laterFormAndSecondReadSaySomething: Bool {
		(declarers.count >= 2 || graph.laterForm == .same)
			&& (graph.secondReader != .none || graph.secondRead == .same)
			&& graph.secondReader.reader != graph.reader
	}

	/// Whether the loop has the types the other properties name.
	private var shapeHasWhatOthersName: Bool {
		let namesC = graph.declared == .c || graph.declared == .aAndC || graph.declared == .bAndC || readers.contains(.c)
		switch graph.shape {
		case .none:
			return graph.close == .instantiator && !namesC
		case .one:
			let readsFromB = readers.contains(.b) || readers.contains(.belowB) || readers.contains(.builderBelowB)
			let declaresInB = declarers.contains("B")
			let suppliesB = graph.supplied == .b || graph.supplied == .aAndB
			return graph.along == .value && graph.entry != .firstAndSecond && !readsFromB && !declaresInB && !suppliesB && !namesC
				&& graph.named != .b && graph.named != .propertyHoldingB && graph.twin == .none
		case .two:
			return !namesC
		case .three, .chord, .eight:
			return true
		}
	}

	private var labelCanBeDeclared: Bool {
		if readers.contains(.above), graph.declared != .root {
			false
		} else if namesLoopProperty, graph.declared != .nowhere || graph.form != .value {
			false
		} else if graph.named == .leafBuildingA, graph.form == .notInstantiable || graph.output.fillsSeam {
			false
		} else if namesLoopType, graph.form == .notInstantiable || graph.leafReads != .none {
			false
		} else if graph.middle == .none, graph.declared == .root || graph.declared == .rootAndMiddle {
			false
		} else if graph.form == .notInstantiable, declarers.count >= 2, graph.laterForm != .same {
			false
		} else if graph.declared == .nowhere {
			graph.position == .first && graph.rename == .none && graph.leafReads == .none && !graph.form.isForwarded
				&& graph.form != .onlyIfAvailable && graph.form != .onlyIfAvailableAbsent && graph.form != .notInstantiable
		} else {
			true
		}
	}

	/// Whether a forwarded label is declared only by a type that an instantiator builds.
	private var forwardedLabelIsForwarded: Bool {
		guard graph.form.isForwarded else { return true }
		return switch declarers {
		case ["A"]:
			graph.enter != .value && graph.enter != .lazy && graph.enter != .sendableLazy
		case ["Mid"]:
			graph.middle == .instantiator
		default:
			false
		}
	}

	/// Whether each read names a type there can be, and no type renames the label it renames already: the macros reject
	/// both.
	private var readersReadWhatCanBe: Bool {
		let reads = [(graph.reader, graph.read)] + (graph.secondReader.reader.map { [($0, graph.secondRead)] } ?? [])
		return reads.allSatisfy { reader, read in
			let isRenamed = read == .renamed || read == .onlyIfAvailableRenamed
			let renamesAlready = (graph.rename == .above && reader == .above) || (graph.rename == .a && reader == .a)
			return !(isRenamed && renamesAlready) && !(graph.form == .notInstantiable && read == .onlyIfAvailableInstantiator)
		}
	}

	private var renameHasALabel: Bool {
		let canRename = switch graph.form {
		case .value, .anyProtocol, .protocolWithoutAny, .typeAlias, .lazy, .sendableLazy, .onlyIfAvailable, .notInstantiable, .lazyAnyProtocol:
			true
		case .instantiator, .sendableInstantiator, .erased, .sendableErased, .forwarded, .onlyIfAvailableAbsent, .forwardedClosure, .forwardedOptional:
			false
		}
		return switch graph.rename {
		case .none:
			true
		case .above:
			canRename && (graph.declared == .above || graph.declared == .root || graph.declared == .aboveAndB)
		case .a:
			canRename && !declarers.contains("A") && (declarers.count < 2 || graph.declared == .aboveAndB)
		}
	}

	/// Whether `Mid` can be a seam whose hole the second module fills with the loop.
	private var fillIsASeamCall: Bool {
		guard graph.output.fillsSeam else { return true }
		let entersThroughInstantiator = switch graph.enter {
		case .instantiator, .sendableInstantiator, .erased, .sendableErased:
			true
		case .value, .lazy, .sendableLazy:
			false
		}
		let readsBesideLoop = readers.contains(.above) || readers.contains(.beside) || readers.contains(.builderBeside)
		let declaresLoopTypeInSeam = namesLoopType && (graph.declared == .above || graph.declared == .rootAndMiddle || graph.declared == .aboveAndA || graph.declared == .aboveAndB || graph.declared == .aboveAndAAndB)
		return graph.middle != .none && graph.entry != .firstTwice && !entersThroughInstantiator
			&& !(graph.named != .leaf && graph.named != .leafBuildingA && readsBesideLoop) && !declaresLoopTypeInSeam
	}

	// MARK: Properties

	private var isSendable: Bool {
		[graph.close, graph.along, graph.enter].contains(where: \.isSendable)
			|| graph.form == .sendableLazy || graph.form == .sendableInstantiator || graph.form == .sendableErased || graph.laterForm == .sendableLazy
			|| graph.read == .onlyIfAvailableSendableLazy || graph.secondRead == .onlyIfAvailableSendableLazy
	}

	private mutating func declareType(_ name: String) {
		if propertiesByTypeName[name] == nil {
			propertiesByTypeName[name] = []
			typeNames.append(name)
		}
	}

	/// Adds `property` to the type named `typeName`, first or last, and returns whether the type had no property of its
	/// label.
	@discardableResult
	private mutating func add(_ property: Property, to typeName: String, first: Bool = false) -> Bool {
		declareType(typeName)
		guard propertiesByTypeName[typeName]?.contains(where: { $0.label == property.label }) == false else { return false }
		if first {
			propertiesByTypeName[typeName]?.insert(property, at: 0)
		} else {
			propertiesByTypeName[typeName]?.append(property)
		}
		return true
	}

	/// What the type an erased instantiator builds is forwarded: the label's type where that type declares it forwarded,
	/// or nothing.
	private func forwardedType(of typeName: String) -> String {
		guard graph.form.isForwarded, declarers.first == typeName else { return "()" }
		return switch graph.form {
		case .forwardedClosure:
			"@Sendable () -> Void"
		case .forwardedOptional:
			"\(target)?"
		case .value, .anyProtocol, .protocolWithoutAny, .typeAlias, .lazy, .sendableLazy, .instantiator, .sendableInstantiator, .erased, .sendableErased, .forwarded, .onlyIfAvailable, .onlyIfAvailableAbsent, .notInstantiable, .lazyAnyProtocol:
			target
		}
	}

	private mutating func erasedInstantiator(of typeName: String, isSendable: Bool) -> (attribute: String, type: String) {
		if !erasedTypeNames.contains(typeName) {
			erasedTypeNames.append(typeName)
		}
		return (
			#"@Instantiated(fulfilledByType: "\#(typeName)", erasedToConcreteExistential: true)"#,
			"\(isSendable ? "Sendable" : "")ErasedInstantiator<\(forwardedType(of: typeName)), Any\(typeName)>",
		)
	}

	/// Makes `owner` hold `held` as `holding` says.
	private mutating func hold(_ held: String, in owner: String, as holding: Graph.Holding, label: String? = nil) {
		let label = label ?? held.lowercased()
		// A seam's property of a type only the module that fills it has is of that type's protocol.
		let heldType = graph.output.fillsSeam && owner == "Mid" && loop.contains(held) ? "any \(held)Protocol" : held
		let property: Property
		switch holding {
		case .value:
			property = Property(attribute: "@Instantiated", label: label, type: heldType)
		case .lazy:
			property = Property(attribute: "@Instantiated", label: label, type: "LazilyInstantiated<\(heldType)>")
		case .sendableLazy:
			property = Property(attribute: "@Instantiated", label: label, type: "SendableLazilyInstantiated<\(heldType)>")
		case .instantiator:
			property = Property(attribute: "@Instantiated", label: "\(label)Builder", type: "Instantiator<\(heldType)>")
		case .sendableInstantiator:
			property = Property(attribute: "@Instantiated", label: "\(label)Builder", type: "SendableInstantiator<\(heldType)>")
		case .erased, .sendableErased:
			let (attribute, type) = erasedInstantiator(of: held, isSendable: holding.isSendable)
			property = Property(attribute: attribute, label: "any\(held)Builder", type: type)
		}
		add(property, to: owner)
	}

	/// A declaration of the label in `form`, and the other type a reader may read it as.
	private mutating func spelled(_ form: Graph.Form) -> (attribute: String, type: String, otherType: String) {
		switch form {
		case .value, .notInstantiable:
			return ("@Instantiated", target, "any LeafProtocol")
		case .forwarded:
			return ("@Forwarded", target, "any LeafProtocol")
		case .forwardedClosure:
			return ("@Forwarded", "@Sendable () -> Void", "() -> Void")
		case .forwardedOptional:
			return ("@Forwarded", "\(target)?", target)
		case .anyProtocol:
			return ("@Instantiated", "any LeafProtocol", "LeafProtocol")
		case .protocolWithoutAny:
			return ("@Instantiated", "LeafProtocol", "any LeafProtocol")
		case .typeAlias:
			return ("@Instantiated", "LeafAlias", "any LeafProtocol")
		case .lazyAnyProtocol:
			return ("@Instantiated", "LazilyInstantiated<any LeafProtocol>", "any LeafProtocol")
		case .lazy:
			return ("@Instantiated", "LazilyInstantiated<\(target)>", target)
		case .sendableLazy:
			return ("@Instantiated", "SendableLazilyInstantiated<\(target)>", target)
		case .instantiator:
			return ("@Instantiated", "Instantiator<\(target)>", target)
		case .sendableInstantiator:
			return ("@Instantiated", "SendableInstantiator<\(target)>", "Instantiator<\(target)>")
		case .erased:
			let (attribute, type) = erasedInstantiator(of: target, isSendable: false)
			return (attribute, type, "Any\(target)")
		case .sendableErased:
			let (attribute, type) = erasedInstantiator(of: target, isSendable: true)
			return (attribute, type, String(type.dropFirst("Sendable".count)))
		case .onlyIfAvailable:
			return ("@Instantiated(onlyIfAvailable: true)", "\(target)?", target)
		case .onlyIfAvailableAbsent:
			return ("@Instantiated(onlyIfAvailable: true)", "(any AbsentProtocol)?", "any AbsentProtocol")
		}
	}

	private static func optional(_ type: String) -> String {
		if type.hasSuffix("?") {
			type
		} else if type.hasPrefix("any ") || type.contains("->") {
			"(\(type))?"
		} else {
			"\(type)?"
		}
	}

	private static func metatype(of type: String) -> String {
		type.contains(" ") ? "(\(type)).self" : "\(type).self"
	}

	/// The label as a reader finds it: its name, the type it is declared in, the other type a reader may read it as, and
	/// the type a rename gives it.
	private struct Label {
		var name = "leaf"
		var type: String
		var otherType: String
		var renamedType: String
	}

	// MARK: Building

	private mutating func build() -> GraphFuzzerLoopMatrixSource? {
		declareLoop()
		let declaration = spelled(graph.form)
		let renamedType = switch graph.form {
		case .lazy, .sendableLazy:
			target
		case .lazyAnyProtocol:
			"any LeafProtocol"
		case .value, .anyProtocol, .protocolWithoutAny, .typeAlias, .instantiator, .sendableInstantiator, .erased, .sendableErased, .forwarded, .onlyIfAvailable, .onlyIfAvailableAbsent, .notInstantiable, .forwardedClosure, .forwardedOptional:
			declaration.type
		}
		var label = Label(type: declaration.type, otherType: declaration.otherType, renamedType: renamedType)
		if namesLoopProperty {
			guard let loopLabel = labelOfLoopProperty() else { return nil }
			label = loopLabel
		}
		guard declareLabel(declaration: (declaration.attribute, declaration.type)) else { return nil }
		if graph.rename != .none {
			add(
				Property(attribute: #"@Received(fulfilledByDependencyNamed: "leaf0", ofType: \#(Self.metatype(of: label.renamedType)))"#, label: "leaf", type: label.renamedType),
				to: graph.rename == .above ? above : "A",
				first: graph.position == .first,
			)
			label.type = label.renamedType
			if label.renamedType == target {
				label.otherType = "any LeafProtocol"
			}
		}
		guard addRead(of: label, in: graph.reader, as: graph.read, readerName: "Reader") else { return nil }
		if let secondReader = graph.secondReader.reader {
			guard addRead(of: label, in: secondReader, as: graph.secondRead, readerName: "Second") else { return nil }
		}
		addTwin()
		for typeName in graph.supplied.readerTypeNames {
			declareType(typeName)
			propertiesByTypeName[typeName]?.append(Property(attribute: "@Instantiated", label: "engine", type: "Engine"))
		}
		if graph.supplied == .belowA {
			hold("Deep", in: "A", as: .value)
		}
		if graph.leafReads != .none {
			let token = Property(attribute: "@Instantiated", label: "token", type: "Token")
			add(token, to: "Root", first: true)
			add(token, to: loop.contains("B") ? "B" : "A", first: true)
		}
		return makeSource()
	}

	private mutating func declareLoop() {
		for typeName in ["Root"] + (graph.middle == .none ? [] : ["Mid"]) + loop {
			declareType(typeName)
		}
		switch graph.middle {
		case .none:
			break
		case .value:
			hold("Mid", in: "Root", as: .value)
		case .instantiator:
			hold("Mid", in: "Root", as: .instantiator)
		}
		hold("A", in: above, as: graph.enter)
		switch graph.entry {
		case .first:
			break
		case .firstAndSecond:
			hold("B", in: above, as: graph.enter)
		case .firstTwice:
			let isInstantiator = graph.enter == .instantiator || graph.enter == .sendableInstantiator
			hold("A", in: above, as: isInstantiator ? .value : .instantiator, label: "other")
		}
		switch graph.shape {
		case .none:
			hold("B", in: "A", as: graph.along)
		case .one:
			hold("A", in: "A", as: graph.close)
		case .two:
			hold("B", in: "A", as: graph.along)
			hold("A", in: "B", as: graph.close)
		case .three:
			hold("B", in: "A", as: graph.along)
			hold("C", in: "B", as: graph.along)
			hold("A", in: "C", as: graph.close)
		case .chord:
			hold("B", in: "A", as: graph.along)
			hold("C", in: "B", as: graph.along)
			hold("A", in: "C", as: graph.close)
			hold("A", in: "B", as: graph.close)
		case .eight:
			hold("B", in: "A", as: graph.along)
			hold("A", in: "B", as: graph.close)
			hold("C", in: "A", as: graph.along)
			hold("A", in: "C", as: graph.close)
		}
	}

	/// The label a graph reads where it names a property of the loop: the property that closes the loop, or the one `A`
	/// holds `B` by. `nil` when the loop has none.
	private mutating func labelOfLoopProperty() -> Label? {
		let holdsA = graph.named == .propertyHoldingA
		let held = holdsA ? "A" : "B"
		let owner = holdsA ? (graph.shape == .none || graph.shape == .two ? "B" : loop[loop.count - 1]) : "A"
		guard let property = propertiesByTypeName[owner]?.first(where: { $0.type == held || $0.type.hasSuffix("<\(held)>") || $0.type.hasSuffix(" Any\(held)>") }) else { return nil }
		target = held
		let holding = holdsA ? graph.close : graph.along
		return Label(name: property.label, type: property.type, otherType: property.type, renamedType: holding == .lazy || holding == .sendableLazy ? held : property.type)
	}

	/// Declares the label in each type that declares it, and returns whether each could.
	private mutating func declareLabel(declaration: (attribute: String, type: String)) -> Bool {
		for (index, declarer) in declarers.enumerated() {
			let property: Property
			if index == 0 {
				property = Property(attribute: declaration.attribute, label: graph.rename == .none ? "leaf" : "leaf0", type: declaration.type)
			} else {
				let later = spelled(graph.laterForm.form(first: graph.form))
				property = Property(attribute: later.attribute, label: "leaf", type: later.type)
			}
			guard add(property, to: declarer, first: graph.position == .first) else { return false }
		}
		return true
	}

	/// The type a reader reads the label as, or `nil` when the form is the declaration's own or says nothing about it.
	private func readType(of label: Label, as form: Graph.ReadForm) -> String? {
		func differing(_ type: String) -> String? {
			type == label.type || label.type == "\(type)?" ? nil : type
		}
		switch form {
		case .same, .onlyIfAvailable:
			return label.type
		case .other, .onlyIfAvailableOther:
			return namesLoopProperty ? nil : label.otherType
		case .value, .onlyIfAvailableValue:
			return differing(target)
		case .lazy, .onlyIfAvailableLazy:
			return differing("LazilyInstantiated<\(target)>")
		case .onlyIfAvailableSendableLazy:
			return differing("SendableLazilyInstantiated<\(target)>")
		case .onlyIfAvailableInstantiator:
			return differing("Instantiator<\(target)>")
		case .onlyIfAvailableLazyAnyProtocol:
			return label.type == "LazilyInstantiated<any LeafProtocol>" ? nil : "LazilyInstantiated<any LeafProtocol>"
		case .onlyIfAvailableAbsent:
			return "any AbsentProtocol"
		case .renamed, .onlyIfAvailableRenamed:
			return label.renamedType
		case .second, .onlyIfAvailableSecond:
			guard declarers.count >= 2 else { return nil }
			return switch graph.laterForm {
			case .same:
				nil
			case .value:
				differing(target)
			case .lazy:
				differing("LazilyInstantiated<\(target)>")
			case .sendableLazy:
				differing("SendableLazilyInstantiated<\(target)>")
			case .instantiator:
				differing("Instantiator<\(target)>")
			case .lazyAnyProtocol:
				label.type == "LazilyInstantiated<any LeafProtocol>" ? nil : "LazilyInstantiated<any LeafProtocol>"
			}
		}
	}

	private mutating func addRead(of label: Label, in reader: Graph.Reader, as form: Graph.ReadForm, readerName: String) -> Bool {
		guard let type = readType(of: label, as: form) else { return false }
		let isOnlyIfAvailable: Bool
		let isRenamed: Bool
		switch form {
		case .same, .other, .value, .lazy, .second:
			isOnlyIfAvailable = false
			isRenamed = false
		case .renamed:
			isOnlyIfAvailable = false
			isRenamed = true
		case .onlyIfAvailable, .onlyIfAvailableOther, .onlyIfAvailableValue, .onlyIfAvailableLazy, .onlyIfAvailableSendableLazy, .onlyIfAvailableInstantiator, .onlyIfAvailableLazyAnyProtocol, .onlyIfAvailableAbsent, .onlyIfAvailableSecond:
			isOnlyIfAvailable = true
			isRenamed = false
		case .onlyIfAvailableRenamed:
			isOnlyIfAvailable = true
			isRenamed = true
		}
		let arguments = (isRenamed ? [#"fulfilledByDependencyNamed: "\#(label.name)""#, "ofType: \(Self.metatype(of: label.renamedType))"] : []) + (isOnlyIfAvailable ? ["onlyIfAvailable: true"] : [])
		let property = Property(
			attribute: arguments.isEmpty ? "@Received" : "@Received(\(arguments.joined(separator: ", ")))",
			label: isRenamed ? "renamed" : label.name,
			type: isOnlyIfAvailable ? Self.optional(type) : type,
		)
		func addReader(beneath owner: String, as holding: Graph.Holding) -> Bool {
			add(property, to: readerName)
			hold(readerName, in: owner, as: holding)
			return true
		}
		return switch reader {
		case .a:
			add(property, to: "A")
		case .b:
			add(property, to: "B")
		case .c:
			add(property, to: "C")
		case .above:
			add(property, to: above)
		case .belowA:
			addReader(beneath: "A", as: .value)
		case .belowB:
			addReader(beneath: "B", as: .value)
		case .builderBelowA:
			addReader(beneath: "A", as: .instantiator)
		case .builderBelowB:
			addReader(beneath: "B", as: .instantiator)
		case .beside:
			addReader(beneath: above, as: .value)
		case .builderBeside:
			addReader(beneath: above, as: .instantiator)
		}
	}

	private mutating func addTwin() {
		let declarer: String
		switch graph.twin {
		case .none:
			return
		case .root:
			declarer = "Root"
		case .a:
			declarer = "A"
		}
		// A twin that isn't forwarded is instantiated, which a required property of an optional type can't be.
		let twin = spelled(graph.form == .forwardedOptional ? .value : graph.form)
		add(Property(attribute: graph.form.isForwarded ? "@Instantiated" : twin.attribute, label: "twin", type: twin.type), to: declarer, first: graph.position == .first)
		propertiesByTypeName["B"]?.append(Property(attribute: "@Received", label: "twin", type: twin.type))
	}

	// MARK: Source

	private func makeSource() -> GraphFuzzerLoopMatrixSource {
		let output = graph.output
		let isSplit = output.fillsSeam || output.isLibrary
		let namesModules = isSplit || output == .seam || output == .seamInLoop
		let spelledTypes = propertiesByTypeName.values.flatMap { $0.flatMap { [$0.attribute, $0.type] } } + erasedTypeNames.map { "Any\($0)" }
		func spells(_ name: String) -> Bool {
			spelledTypes.contains { $0.range(of: "\\b\(name)\\b", options: .regularExpression) != nil }
		}
		let spellsAlias = spells("LeafAlias")
		let spellsProtocol = spells("LeafProtocol")
		let declaresProtocol = spellsAlias || spellsProtocol
		let libraryModule = isSplit ? GraphFuzzerModule.seamModule : .samePackageCaller
		let sendableConformance = isSendable ? ", Sendable" : ""

		/// The module of each of the graph's own types: the seam and what only it holds are beneath a fill, and the loop is
		/// beneath a library's root.
		func module(ofTypeNamed typeName: String) -> GraphFuzzerModule {
			if output.fillsSeam {
				let isSeamSide = typeName == "Mid" || ((typeName == "Reader" || typeName == "Second") && propertiesByTypeName["Mid"]?.contains { $0.label == typeName.lowercased() || $0.label == "\(typeName.lowercased())Builder" } == true)
				return isSeamSide ? libraryModule : .samePackageCaller
			} else if output.isLibrary {
				return typeName == "Root" || typeName == "Mid" ? .samePackageCaller : libraryModule
			} else {
				return .samePackageCaller
			}
		}

		var supportingDeclarations = [GraphFuzzerLoopMatrixSource.SupportingDeclaration]()
		func support(_ name: String, in module: GraphFuzzerModule? = nil, _ text: String) {
			supportingDeclarations.append(GraphFuzzerLoopMatrixSource.SupportingDeclaration(name: name, module: module ?? libraryModule, text: text))
		}
		func supportClass(_ name: String, conformances: String) {
			support(name, """
			public final class \(name)\(conformances) {
				public init() {}

				\(GraphFuzzerLoopMatrixSource.creationStamp)
			}
			""")
		}
		/// A class whose values a mock or a seam takes a builder of.
		func supportBuiltClass(_ name: String, conformances: String) {
			support(name, """
			public final class \(name)\(conformances) {
				public init(place: String = "", handed: [Any] = []) {
					self.place = place
					self.handed = handed
				}

				/// Where in the graph the builder that made this was called, and with what.
				public let place: String
				public let handed: [Any]

				\(GraphFuzzerLoopMatrixSource.creationStamp)
			}
			""")
		}
		var fulfillingTypeNames = [String: String]()
		if declaresProtocol {
			support("LeafProtocol", "public protocol LeafProtocol: AnyObject\(sendableConformance) {}")
			fulfillingTypeNames["LeafProtocol"] = target
		}
		if spellsAlias {
			support("LeafAlias", "public typealias LeafAlias = any LeafProtocol")
			fulfillingTypeNames["LeafAlias"] = target
		}
		if spells("AbsentProtocol") {
			support("AbsentProtocol", "public protocol AbsentProtocol: AnyObject\(sendableConformance) {}")
			// What a probe passes where generated code takes the value as a parameter. SafeDI reads no type of it.
			supportClass("AbsentStandIn", conformances: ": AbsentProtocol\(isSendable ? ", @unchecked Sendable" : "")")
			fulfillingTypeNames["AbsentProtocol"] = "AbsentStandIn"
		}

		var types = [GraphFuzzerLoopMatrixSource.InstantiableType]()
		let namesLeaf = target == "Leaf"
		let declaresLeaf = spells("Leaf") || spells("AnyLeaf") || (namesLeaf && declaresProtocol)
		let leafConformances = declaresProtocol ? ["LeafProtocol"] : []
		let leafFulfills = declaresProtocol ? ["fulfillingAdditionalTypes: [\((["LeafProtocol.self"] + (spellsAlias ? ["LeafAlias.self"] : [])).joined(separator: ", "))]"] : []
		if declaresLeaf, graph.form == .notInstantiable {
			supportBuiltClass("Leaf", conformances: ": \((leafConformances + ["@unchecked Sendable"]).joined(separator: ", "))")
		} else if declaresLeaf {
			var leafProperties = [Property]()
			if graph.named == .leafBuildingA {
				leafProperties.append(Property(attribute: "@Instantiated", label: "aBuilder", type: "Instantiator<A>"))
			}
			switch graph.leafReads {
			case .none:
				break
			case .required:
				leafProperties.append(Property(attribute: "@Received", label: "token", type: "Token"))
			case .onlyIfAvailable:
				leafProperties.append(Property(attribute: "@Received(onlyIfAvailable: true)", label: "token", type: "Token?"))
			}
			types.append(GraphFuzzerLoopMatrixSource.InstantiableType(name: "Leaf", module: libraryModule, attributeArguments: leafFulfills, protocolNames: leafConformances, properties: leafProperties, hasHandWrittenMock: false))
		}
		if graph.leafReads != .none {
			types.append(GraphFuzzerLoopMatrixSource.InstantiableType(name: "Token", module: libraryModule, attributeArguments: [], protocolNames: [], properties: [], hasHandWrittenMock: false))
		}
		if graph.supplied != .none {
			supportBuiltClass("Engine", conformances: isSendable ? ": @unchecked Sendable" : "")
		}
		if graph.defaults == .everyType {
			supportClass("Stamp", conformances: ": Sendable")
		}
		for typeName in erasedTypeNames {
			support("Any\(typeName)", in: typeName == "Leaf" ? nil : module(ofTypeNamed: typeName), """
			public final class Any\(typeName)\(isSendable ? ": Sendable" : "") {
				public init(_ value: \(typeName)) {
					self.value = value
				}

				public let value: \(typeName)

				\(GraphFuzzerLoopMatrixSource.creationStamp)
			}
			""")
		}
		for typeName in loop where spells("\(typeName)Protocol") {
			support("\(typeName)Protocol", "public protocol \(typeName)Protocol: AnyObject\(sendableConformance) {}")
			fulfillingTypeNames["\(typeName)Protocol"] = typeName
		}
		support(GraphFuzzerLoopMatrixSource.creationCounterName, DifferentialValueCreationStamp.counterDeclaration(named: GraphFuzzerLoopMatrixSource.creationCounterName))
		for typeName in typeNames {
			var protocolNames = [String]()
			var fulfilledTypes = [String]()
			if typeName == target, declaresProtocol {
				protocolNames.append("LeafProtocol")
				fulfilledTypes += (spellsProtocol ? ["LeafProtocol.self"] : []) + (spellsAlias ? ["LeafAlias.self"] : [])
			}
			if fulfillingTypeNames["\(typeName)Protocol"] == typeName, typeName != "Leaf" {
				protocolNames.append("\(typeName)Protocol")
				fulfilledTypes.append("\(typeName)Protocol.self")
			}
			let fulfills = fulfilledTypes.isEmpty ? [] : ["fulfillingAdditionalTypes: [\(fulfilledTypes.joined(separator: ", "))]"]
			let argument = output.argument(ofTypeNamed: typeName).map { [$0] } ?? []
			types.append(GraphFuzzerLoopMatrixSource.InstantiableType(
				name: typeName,
				module: module(ofTypeNamed: typeName),
				// `generateMock` follows the types a declaration fulfills, as the macro's parameters do.
				attributeArguments: argument.first?.hasPrefix("generateMock") == true ? fulfills + argument : argument + fulfills,
				protocolNames: protocolNames,
				properties: propertiesByTypeName[typeName] ?? [],
				hasHandWrittenMock: output == .handWrittenMockOfA && typeName == "A",
			))
		}
		switch graph.order {
		case .written:
			break
		case .reversed:
			for index in types.indices {
				types[index].properties.reverse()
			}
		}
		return GraphFuzzerLoopMatrixSource(
			namesModules: namesModules,
			isSendable: isSendable,
			takesDefaultedParameter: graph.defaults == .everyType,
			types: types,
			supportingDeclarations: supportingDeclarations,
			fulfillingTypeNames: fulfillingTypeNames,
		)
	}
}

extension GraphFuzzerLoopMatrixGraph {
	/// The graph's source, or `nil` when its properties contradict each other, such as a reader that declares the label
	/// itself.
	var source: GraphFuzzerLoopMatrixSource? {
		GraphFuzzerLoopMatrixBuilder.source(of: self)
	}
}

// MARK: - Fixture

extension GraphFuzzerLoopMatrixSource {
	/// The graph's fixture, its type names prefixed as `seed`'s are: each type in a file of its own, and the supporting
	/// declarations of each module in another. Each module that declares a seam generates the readable initializer too, as
	/// the seam corpus's do, so that a probe can call it.
	func fixture(seed: UInt64) -> GraphFuzzerFixture {
		let modules = [GraphFuzzerModule.seamModule, .samePackageCaller]
		let declaresLibrary = types.contains { $0.module == .seamModule }
		var contents = [String]()
		func add(_ content: String, in module: GraphFuzzerModule, fileName: String?) {
			var lines = [String]()
			if namesModules {
				lines.append(GraphFuzzerModule.marker + module.name)
			}
			if let fileName {
				lines.append(GraphFuzzerFixture.fileNameMarker + fileName)
			}
			if declaresLibrary, module == .samePackageCaller {
				lines.append("import \(GraphFuzzerModule.seamModule.name)")
			}
			contents.append(((lines.isEmpty ? [] : [lines.joined(separator: "\n"), ""]) + [content, ""]).joined(separator: "\n"))
		}
		for module in modules {
			let supporting = supportingDeclarations.filter { $0.module == module }
			if let first = supporting.first {
				// The test harness names a file without an `@Instantiable` type after its first type.
				add(supporting.map(\.text).joined(separator: "\n\n"), in: module, fileName: "\(first.name).swift")
			}
			for type in types where type.module == module {
				add(text(of: type), in: module, fileName: nil)
			}
		}
		return .seamCorpusFixture(seed: seed, swiftFileContent: contents.map { prefixingTypeNames(in: $0, seed: seed) })
	}

	/// `text` with the prefix of `seed`'s type names before the name of each type of the graph.
	func prefixingTypeNames(in text: String, seed: UInt64) -> String {
		let names = types.map(\.name) + supportingDeclarations.map(\.name)
		return text.replacingOccurrences(of: #"(?<![.\w])(\#(names.joined(separator: "|")))(?!\w)"#, with: "\(GraphFuzzerFixture.typeNamePrefix(forSeed: seed))$1", options: .regularExpression)
	}

	func text(of type: InstantiableType) -> String {
		let attribute = type.attributeArguments.isEmpty ? "@Instantiable" : "@Instantiable(\(type.attributeArguments.joined(separator: ", ")))"
		let conformances = type.protocolNames + ["Instantiable"] + (isSendable ? ["@unchecked Sendable"] : [])
		let parameters = type.properties.map { "\($0.label): \($0.type.hasSuffix(") -> Void") ? "@escaping " : "")\($0.type)" }
		var lines = [attribute, "public final class \(type.name): \(conformances.joined(separator: ", ")) {"]
		lines.append("\tpublic init(\((parameters + (takesDefaultedParameter ? ["stamp: Stamp = Stamp()"] : [])).joined(separator: ", "))) {")
		lines += (type.properties.map(\.label) + (takesDefaultedParameter ? ["stamp"] : [])).map { "\t\tself.\($0) = \($0)" }
		lines.append("\t}")
		if type.hasHandWrittenMock {
			lines += [
				"",
				"\tpublic static func mock(\(parameters.joined(separator: ", "))) -> \(type.name) {",
				"\t\t\(type.name)(\(type.properties.map { "\($0.label): \($0.label)" }.joined(separator: ", ")))",
				"\t}",
			]
		}
		if !type.properties.isEmpty {
			lines.append("")
			lines += type.properties.map { "\t\($0.attribute) public let \($0.label): \($0.type)" }
		}
		if takesDefaultedParameter {
			lines += ["", "\tpublic let stamp: Stamp"]
		}
		lines += ["", "\t\(Self.creationStamp)", "}"]
		return lines.joined(separator: "\n")
	}
}

// MARK: - Probes

extension GraphFuzzerLoopMatrixSource {
	/// The probes of a loop matrix graph: each root, seam and mock the tool generated an entry of for a person to call,
	/// called with what it requires, with that and each other parameter alone, and with every parameter. Unlike
	/// `GraphFuzzerFixture.differentialValueProbes(generatedFiles:)`, which skips an entry with a required parameter, these
	/// pass one, so that a mock that ignores a value it is handed, or a seam that calls the wrong builder, builds another
	/// value. Each passed object is a sample named by its parameter (`differentialValueSample(_:named:)`), so that
	/// two values of one type that change places differ.
	///
	/// A public mock that takes a builder also has a `__safeDI_mock`, which another module's generated code calls with a
	/// builder for each place the mocked tree builds the value at. Each is called once more with builders that tell the
	/// place and what they were handed (`BuilderPlaces`), since a mock that calls one place's builder at another looks
	/// right to a person, who passes one builder for all. So is the initializer of a seam that leaves a place open, which
	/// only the generated code of the module above calls: a root above reaches its places through builders of its own, which
	/// build one value at every place.
	///
	/// Where the source `passesOverrides`, each mock is also called once for each place its `safeDIOverrides` offers, however
	/// deep, with a value of that place's own there: a mock that drops an override, calls it at another place or hands it
	/// other values than the last release does differs.
	///
	/// No probe calls an entry that requires a value no sample stands for.
	func probes(generatedFiles: [String: String], seed: UInt64) -> [DifferentialValueProbe] {
		var probes = [DifferentialValueProbe]()
		for call in entryCalls(generatedFiles: generatedFiles, seed: seed) {
			for probe in call.probes where !probes.contains(where: { $0.name == probe.name }) {
				probes.append(probe)
			}
		}
		return probes
	}

	/// The names of the probes that call each entry of `generatedFiles`, by the entry with its labels,
	/// `Root.mock(service:safeDIOverrides:)`: none for an entry that requires a value no sample stands for.
	func probeNamesByEntry(generatedFiles: [String: String], seed: UInt64) -> [String: Set<String>] {
		Dictionary(entryCalls(generatedFiles: generatedFiles, seed: seed).map { call in
			("\(call.callee)(\(call.labels.map { "\($0):" }.joined()))", Set(call.probes.map(\.name)))
		}, uniquingKeysWith: { $0.union($1) })
	}

	/// The parameters of `generatedFiles`' entries that no probe passes a value, since no sample stands for one:
	/// `Root.mock(service:)`.
	func parametersWithoutSamples(generatedFiles: [String: String], seed: UInt64) -> [String] {
		entryCalls(generatedFiles: generatedFiles, seed: seed).flatMap { call in call.labelsWithoutSamples.map { "\(call.callee)(\($0):)" } }
	}

	/// The property that the builder of a place is declared for in `generatedFiles`, `Row.badge`, by the name of the probe that
	/// supplies the builder and the place's name, `__safeDI_badgeBuilder > rowBuilder > badge`, or `nil` where the generated
	/// code has no such place. Two places of one property in one round are places of one builder that a module above declares
	/// once.
	func declaredProperties(generatedFiles: [String: String], seed: UInt64) -> GraphFuzzerReleaseRule.DeclaredPropertyOfPlace {
		let declarations = entryDeclarations(generatedFiles: generatedFiles, seed: seed)
		let entryByProbeName = Dictionary(declarations.entries.filter(\.takesBuilderForEachPlace).compactMap { entry in
			var places = BuilderPlaces(builderTypes: declarations.builderTypes, samples: declarations.samples)
			return places.probe(of: entry).map { ($0.name, entry) }
		}, uniquingKeysWith: { first, _ in first })
		return { probe, place in
			entryByProbeName[probe].flatMap { entry in
				BuilderPlaces(builderTypes: declarations.builderTypes, samples: declarations.samples).declaredProperty(ofPlace: place.components(separatedBy: " > "), of: entry)
			}
		}
	}

	/// The entries that `generatedFiles` declare, with the builder and override types their parameters name.
	private func entryDeclarations(generatedFiles: [String: String], seed: UInt64) -> (entries: [Entry], builderTypes: [String: BuilderType], overrideTypes: [String: [Entry.Parameter]], samples: Samples) {
		let samples = Samples(source: self, typeNamePrefix: GraphFuzzerFixture.typeNamePrefix(forSeed: seed))
		let typeNames = Set((types.map(\.name) + initializerParameters.keys).map { samples.typeNamePrefix + $0 })
		var entries = [Entry]()
		var builderTypes = [String: BuilderType]()
		var overrideTypes = [String: [Entry.Parameter]]()
		for (_, contents) in generatedFiles.sorted(by: { $0.key < $1.key }) {
			let collector = EntryCollector(typeNames: typeNames)
			collector.walk(Parser.parse(source: contents))
			entries += collector.entries
			builderTypes.merge(collector.builderTypes) { first, _ in first }
			overrideTypes.merge(collector.overrideTypes) { first, _ in first }
		}
		// Another module's code names a library's builder type beneath the alias of the library's type.
		for (alias, typeName) in GraphFuzzerTypeAliases.typesByAlias(declaredIn: generatedFiles.values) {
			for (name, builderType) in builderTypes where name.hasPrefix("\(typeName).") {
				builderTypes[alias + name.dropFirst(typeName.count)] = builderType
			}
		}
		return (entries, builderTypes, overrideTypes, samples)
	}

	/// Each entry of `generatedFiles` with the probes that call it.
	private func entryCalls(generatedFiles: [String: String], seed: UInt64) -> [(callee: String, labels: [String], probes: [DifferentialValueProbe], labelsWithoutSamples: [String])] {
		let (entries, builderTypes, overrideTypes, samples) = entryDeclarations(generatedFiles: generatedFiles, seed: seed)
		return entries.map { entry in
			let labels = entry.parameters.map(\.label)
			if entry.takesBuilderForEachPlace {
				var places = BuilderPlaces(builderTypes: builderTypes, samples: samples)
				return (entry.callee, labels, [places.probe(of: entry)].compactMap(\.self), [])
			} else {
				let arguments = entry.parameters.map { parameter in
					samples.expression(of: parameter.type, named: parameter.label).map { "\(parameter.label): \($0)" }
				}
				let labelsWithoutSamples = zip(entry.parameters, arguments).filter { $1 == nil }.map(\.0.label)
				guard zip(entry.parameters, arguments).allSatisfy({ $0.hasDefault || $1 != nil }) else { return (entry.callee, labels, [], labelsWithoutSamples) }
				var probes = [DifferentialValueProbe]()
				func addCall(passing isPassed: (_ index: Int) -> Bool) {
					let passed = arguments.indices.filter { !entry.parameters[$0].hasDefault || isPassed($0) }.compactMap { arguments[$0] }
					probes.append(DifferentialValueProbe("\(entry.callee)(\(passed.joined(separator: ", ")))"))
				}
				addCall { _ in false }
				for index in arguments.indices {
					addCall { $0 == index }
				}
				addCall { _ in true }
				guard passesOverrides, entry.parameters.contains(where: { $0.label == "safeDIOverrides" }) else { return (entry.callee, labels, probes, labelsWithoutSamples) }
				var overrides = OverridePlaces(overrideTypes: overrideTypes, samples: samples)
				let required = zip(entry.parameters, arguments).compactMap { $0.hasDefault ? nil : $1 }
				for place in overrides.places(ofStructureNamed: "\(entry.callee.prefix { $0 != "." }).\(OverridePlaces.overridesName)") {
					probes.append(DifferentialValueProbe(
						name: "\(entry.callee)(\((required + ["safeDIOverrides: \(place.name)"]).joined(separator: ", ")))",
						expression: "\(entry.callee)(\((required + ["safeDIOverrides: \(place.expression)"]).joined(separator: ", ")))",
						followedLabels: followsWaysToOverriddenPlaces ? place.name.components(separatedBy: ".") : [],
					))
				}
				for combination in OverridePlaces.Combination.allCases {
					guard let value = overrides.value(ofStructureNamed: "\(entry.callee.prefix { $0 != "." }).\(OverridePlaces.overridesName)", setting: combination) else { continue }
					probes.append(DifferentialValueProbe(
						name: "\(entry.callee)(\((required + ["safeDIOverrides: \(combination.rawValue)"]).joined(separator: ", ")))",
						expression: "\(entry.callee)(\((required + ["safeDIOverrides: \(value)"]).joined(separator: ", ")))",
					))
				}
				return (entry.callee, labels, probes, labelsWithoutSamples.filter { $0 != "safeDIOverrides" } + overrides.placesWithoutSamples.map { "safeDIOverrides.\($0)" })
			}
		}
	}

	/// The sample each instantiator whose type is forwarded the label is called with.
	func forwardedPropertiesSamples(seed: UInt64) -> [DifferentialValueSample] {
		let samples = Samples(source: self, typeNamePrefix: GraphFuzzerFixture.typeNamePrefix(forSeed: seed))
		return types.compactMap { type in
			let forwarded = type.properties.filter { $0.attribute == "@Forwarded" }
			guard let property = forwarded.first else { return nil }
			func sample(of property: Property) -> String? {
				switch property.type {
				case "Int":
					"differentialValueOpeningNumber()"
				case "String":
					"\"\(property.label) \\(differentialValueOpeningNumber())\""
				default:
					samples.expression(of: samples.type(property.type), named: property.label)
				}
			}
			let written = forwarded.compactMap(sample(of:))
			let expression: String
			if forwarded.count > 1, callsBuildersOfSeveralForwardedProperties {
				guard written.count == forwarded.count else { return nil }
				expression = "(\(zip(forwarded, written).map { "\($0.label): \($1)" }.joined(separator: ", ")))"
			} else {
				guard let first = sample(of: property) else { return nil }
				expression = first
			}
			return DifferentialValueSample(type: "\(samples.typeNamePrefix)\(type.name).ForwardedProperties", expression: expression)
		}
	}

	/// What a person calls to build a type: its generated `mock()`, or the initializer of a root or a seam.
	private struct Entry {
		struct Parameter {
			let label: String
			let type: TypeSyntax
			let hasDefault: Bool
			/// What the parameter is called where it has no label, as a configuration's `safeDIBuilder`.
			var name: String?
		}

		let callee: String
		let parameters: [Parameter]
		/// Whether only generated code calls the entry, with a builder for each place it leaves open: a public mock's
		/// `__safeDI_mock`, or a seam's initializer whose parameters' labels begin with `__safeDI_`.
		let takesBuilderForEachPlace: Bool
	}

	/// A type generated code passes a public mock's or a seam's builders in: one builder for each place, or another such type
	/// for what lies beneath it.
	private struct BuilderType {
		struct Member {
			let label: String
			/// How many values the builder takes, or `nil` for a member that holds another `BuilderType` itself, which a place
			/// that is built at once, not by a builder, has.
			let parameterCount: Int?
			/// What the member is or its builder returns: another `BuilderType`, or the built value's placeholder.
			let returnType: String
		}

		/// The type the generated code extends, which the members' types are spelled beneath.
		let extendedTypeName: String
		let members: [Member]

		static let name = "__safeDI_Builder"
		static let builtTypePlaceholder = "__safeDI_Built"

		init(extendedTypeName: String, members: MemberBlockItemListSyntax) {
			self.extendedTypeName = extendedTypeName
			self.members = members.compactMap { member in
				guard let binding = member.decl.as(VariableDeclSyntax.self)?.bindings.first, let type = binding.typeAnnotation?.type else { return nil }
				let function = type.as(FunctionTypeSyntax.self) ?? type.as(AttributedTypeSyntax.self)?.baseType.as(FunctionTypeSyntax.self)
				return Member(label: binding.pattern.trimmedDescription, parameterCount: function?.parameters.count, returnType: (function?.returnClause.type ?? type).trimmedDescription)
			}
		}

		/// Whether a declaration of generated code is such a type: a mock's or a seam's scope nests a structure, `name`, and a
		/// seam's extension declares a class for each place it leaves open, `__safeDI_EngineCarrier`.
		static func isDeclared(byName name: String, genericParameters: GenericParameterClauseSyntax?) -> Bool {
			name.hasPrefix("__safeDI_") && genericParameters?.parameters.first?.name.text == builtTypePlaceholder
		}
	}

	private final class EntryCollector: SyntaxVisitor {
		init(typeNames: Set<String>) {
			self.typeNames = typeNames
			super.init(viewMode: .sourceAccurate)
		}

		private(set) var entries = [Entry]()
		/// Each builder type, by its name beneath the extended type's, `A.SafeDIMockScope_Engine.__safeDI_Builder`.
		private(set) var builderTypes = [String: BuilderType]()
		/// The parameters of each structure a mock takes overrides in, by its name beneath the extended type's,
		/// `A.SafeDIOverrides`.
		private(set) var overrideTypes = [String: [Entry.Parameter]]()

		override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
			let typeName = node.extendedType.trimmedDescription.split(separator: ".").last.map(String.init) ?? ""
			guard typeNames.contains(typeName) else { return .skipChildren }
			for member in node.memberBlock.members {
				if let function = member.decl.as(FunctionDeclSyntax.self), function.name.text == "mock" || function.name.text == "__safeDI_mock" {
					addEntry(calling: "\(typeName).\(function.name.text)", parameters: function.signature.parameterClause.parameters, takesBuilderForEachPlace: function.name.text == "__safeDI_mock")
				} else if let structure = member.decl.as(StructDeclSyntax.self), OverridePlaces.holdsOverrides(structureNamed: structure.name.text) {
					addOverrideType(structure, named: "\(typeName).\(structure.name.text)")
				} else if let initializer = member.decl.as(InitializerDeclSyntax.self) {
					let parameters = initializer.signature.parameterClause.parameters
					addEntry(calling: typeName, parameters: parameters, takesBuilderForEachPlace: parameters.contains { $0.firstName.text.hasPrefix("__safeDI_") })
				}
			}
			addBuilderTypes(in: node.memberBlock, beneath: typeName, extendedTypeName: typeName)
			return .skipChildren
		}

		/// A public mock's configuration of a type beneath it, which is declared outside every type.
		override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
			if OverridePlaces.holdsOverrides(structureNamed: node.name.text) {
				addOverrideType(node, named: node.name.text)
			}
			return .skipChildren
		}

		private let typeNames: Set<String>

		/// Adds the entry, unless it is a `mock()` only generated code calls: a parameter's label then begins with `__safeDI_`.
		private func addEntry(calling callee: String, parameters: FunctionParameterListSyntax, takesBuilderForEachPlace: Bool) {
			guard takesBuilderForEachPlace || !parameters.contains(where: { $0.firstName.text.hasPrefix("__safeDI_") }) else { return }
			entries.append(Entry(callee: callee, parameters: parameters.map { parameter in
				Entry.Parameter(label: parameter.firstName.text, type: parameter.type, hasDefault: parameter.defaultValue != nil)
			}, takesBuilderForEachPlace: takesBuilderForEachPlace))
		}

		private func addOverrideType(_ structure: StructDeclSyntax, named name: String) {
			overrideTypes[name] = structure.memberBlock.members.lazy.compactMap { $0.decl.as(InitializerDeclSyntax.self) }.first?.signature.parameterClause.parameters.map { parameter in
				Entry.Parameter(label: parameter.firstName.text, type: parameter.type, hasDefault: parameter.defaultValue != nil, name: parameter.secondName?.text)
			}
		}

		private func addBuilderTypes(in memberBlock: MemberBlockSyntax, beneath path: String, extendedTypeName: String) {
			for member in memberBlock.members {
				if let enumeration = member.decl.as(EnumDeclSyntax.self) {
					addBuilderTypes(in: enumeration.memberBlock, beneath: "\(path).\(enumeration.name.text)", extendedTypeName: extendedTypeName)
				} else if let structure = member.decl.as(StructDeclSyntax.self), BuilderType.isDeclared(byName: structure.name.text, genericParameters: structure.genericParameterClause) {
					builderTypes["\(path).\(structure.name.text)"] = BuilderType(extendedTypeName: extendedTypeName, members: structure.memberBlock.members)
				} else if let carrier = member.decl.as(ClassDeclSyntax.self), BuilderType.isDeclared(byName: carrier.name.text, genericParameters: carrier.genericParameterClause) {
					builderTypes["\(path).\(carrier.name.text)"] = BuilderType(extendedTypeName: extendedTypeName, members: carrier.memberBlock.members)
				}
			}
		}
	}

	/// Writes the call of an entry that takes a builder for each place, whose builders each tell the place they are called
	/// for. A loop's builder types name one another, so each is made by a local function, called when a builder beneath it is.
	private struct BuilderPlaces {
		init(builderTypes: [String: BuilderType], samples: Samples) {
			self.builderTypes = builderTypes
			self.samples = samples
		}

		/// The probe of `entry`, or `nil` when it takes a value of neither a builder type nor one a sample stands for.
		mutating func probe(of entry: Entry) -> DifferentialValueProbe? {
			var arguments = [String]()
			var names = [String]()
			for parameter in entry.parameters where !parameter.hasDefault {
				let type = resolved(parameter.type.trimmedDescription, spelledBeneath: String(entry.callee.prefix { $0 != "." }), building: BuilderType.builtTypePlaceholder)
				if let builder = expression(ofBuilderType: type, place: "\"\(parameter.label)\"") {
					arguments.append("\(parameter.label): \(builder)")
					names.append("\(parameter.label): each place")
				} else if let sample = samples.expression(of: parameter.type, named: parameter.label) {
					arguments.append("\(parameter.label): \(sample)")
					names.append("\(parameter.label): a sample")
				} else {
					return nil
				}
			}
			return DifferentialValueProbe(
				name: "\(entry.callee)(\(names.joined(separator: ", ")))",
				expression: "{ \(functions.map { "\($0); " }.joined())return \(entry.callee)(\(arguments.joined(separator: ", "))) }()",
			)
		}

		/// The property that the builder at `place`, the labels that lead to it from a parameter of `entry`, is declared for: the
		/// scope that declares the builder, which generated code names for the type whose property it is, and its label there,
		/// with the number of times the labels pass each scope. `nil` where the generated code declares no such place.
		func declaredProperty(ofPlace place: [String], of entry: Entry) -> GraphFuzzerReleaseRule.DeclaredProperty? {
			guard let parameter = entry.parameters.first(where: { $0.label == place.first }) else { return nil }
			var type = resolved(parameter.type.trimmedDescription, spelledBeneath: String(entry.callee.prefix { $0 != "." }), building: BuilderType.builtTypePlaceholder)
			var property: GraphFuzzerReleaseRule.DeclaredProperty?
			var roundsByScope = [String: Int]()
			for label in place.dropFirst() {
				guard let (name, builtType) = Self.split(type), let builderType = builderTypes[name], let member = builderType.members.first(where: { $0.label == label }) else { return nil }
				let scope = name.split(separator: ".").last { $0 != BuilderType.name }.map(String.init)
				property = scope.map { scope in
					roundsByScope[scope, default: 0] += 1
					return .init(name: "\(scope).\(label)", roundsByType: roundsByScope)
				}
				type = resolved(member.returnType, spelledBeneath: builderType.extendedTypeName, building: builtType)
			}
			return property
		}

		private let builderTypes: [String: BuilderType]
		private let samples: Samples
		private var functionNamesByType = [String: String]()
		private var functions = [String]()

		/// A value of the builder type `type`, `Path.__safeDI_Builder<T>`, whose places begin with `place`, an expression of a
		/// string, or `nil` when the generated code declares no such type.
		private mutating func expression(ofBuilderType type: String, place: String) -> String? {
			guard let functionName = functionNamesByType[type] ?? writtenFunctionName(forBuilderType: type) else { return nil }
			return "\(functionName)(\(place))"
		}

		/// The name of the function this writes for the builder type `type`, or `nil` when the generated code declares no such type.
		private mutating func writtenFunctionName(forBuilderType type: String) -> String? {
			guard let (name, builtType) = Self.split(type), let builderType = builderTypes[name] else { return nil }
			let functionName = "builder\(functionNamesByType.count)"
			functionNamesByType[type] = functionName
			var arguments = [String]()
			for member in builderType.members {
				let place = "place + \" > \(member.label)\""
				let returnType = resolved(member.returnType, spelledBeneath: builderType.extendedTypeName, building: builtType)
				let built: String
				if Self.split(returnType).map({ builderTypes.keys.contains($0.name) }) == true {
					guard let value = expression(ofBuilderType: returnType, place: place) else { return nil }
					built = member.parameterCount.map { Samples.closure(takingUnused: $0, returning: value) } ?? value
				} else if member.returnType == BuilderType.builtTypePlaceholder, let parameterCount = member.parameterCount {
					guard let value = samples.builtValue(ofTypeNamed: builtType, place: place, parameterCount: parameterCount) else { return nil }
					built = value
				} else if member.returnType.hasSuffix(".Builder"), let parameterCount = member.parameterCount {
					// Where the place holds an instantiator, its builder is one of that instantiator, `Instantiator<T>.Builder`.
					guard let value = samples.builtValue(ofTypeNamed: builtType, place: place, parameterCount: 1) else { return nil }
					built = Samples.closure(takingUnused: parameterCount, returning: value)
				} else {
					return nil
				}
				arguments.append("\(member.label): \(built)")
			}
			functions.append("@Sendable func \(functionName)(_ place: String) -> \(type) { .init(\(arguments.joined(separator: ", "))) }")
			return functionName
		}

		/// `type`, a type an extension of `extendedTypeName` spells, with the extension's own builder types spelled in full and
		/// the placeholder replaced by `builtType`. What a library's builder type builds for a module above it may be another
		/// builder type, of the places beneath: `Mid.__safeDI_PartCarrier<Scope.__safeDI_Builder<__safeDI_Built>>`.
		private func resolved(_ type: String, spelledBeneath extendedTypeName: String, building builtType: String) -> String {
			guard type != BuilderType.builtTypePlaceholder else { return builtType }
			guard let (name, argument) = Self.split(type) else { return type }
			let nameBeneath = "\(extendedTypeName).\(name)"
			return "\(builderTypes.keys.contains(nameBeneath) ? nameBeneath : name)<\(resolved(argument, spelledBeneath: extendedTypeName, building: builtType))>"
		}

		/// The name and the generic arguments of `type`, or `nil` where it has none.
		private static func split(_ type: String) -> (name: String, argument: String)? {
			guard let argumentStart = type.firstIndex(of: "<"), type.hasSuffix(">") else { return nil }
			return (String(type[..<argumentStart]), String(type[type.index(after: argumentStart)...].dropLast()))
		}
	}

	/// Writes a `safeDIOverrides` for each place a mock offers one, with a value at that place alone, and two that set
	/// several places at once.
	private struct OverridePlaces {
		init(overrideTypes: [String: [Entry.Parameter]], samples: Samples) {
			self.overrideTypes = overrideTypes
			self.samples = samples
		}

		/// The structure a mock takes its overrides in, and the one that holds those of a type beneath it.
		static let overridesName = "SafeDIOverrides"
		private static let configurationName = "SafeDIMockConfiguration"

		/// Whether a structure of that name holds overrides. A public mock's configurations are named for their module and
		/// type, `__safeDI_App_Engine_MockConfiguration`.
		static func holdsOverrides(structureNamed name: String) -> Bool {
			name == overridesName || name == configurationName || (name.hasPrefix("__safeDI_") && name.hasSuffix("_MockConfiguration"))
		}

		/// The places no sample stands for a value of, found by `places(ofStructureNamed:)`.
		private(set) var placesWithoutSamples = [String]()

		/// The places of the structure `name` and of those beneath it, each by its path, `screenBuilder.leaf`, with the
		/// structure that holds a value there.
		mutating func places(ofStructureNamed name: String) -> [(name: String, expression: String)] {
			places(ofStructureNamed: name, beneath: [], visiting: [name])
		}

		/// The places a `safeDIOverrides` sets at once, each to a value of its own. A place set alone doesn't tell which of
		/// two builders of one type a reader was handed, since both build a new instance.
		enum Combination: String, CaseIterable {
			/// Every place, so that each builder of a type is handed what the places beneath it build.
			case everyPlace = "every place"
			/// Every place but the builders of the types that hold places themselves, so that the app's own code hands on what
			/// the places build.
			case everyInnermostPlace = "every innermost place"
		}

		/// The structure `name` with the places of `combination` set, or `nil` where that is none.
		func value(ofStructureNamed name: String, setting combination: Combination) -> String? {
			value(ofStructureNamed: name, setting: combination, beneath: [], visiting: [name])
		}

		private let overrideTypes: [String: [Entry.Parameter]]
		private let samples: Samples

		/// The name of the structure `type` names, and that name beneath the type that declares it, or `nil` where it holds
		/// no overrides.
		private static func structureName(of type: TypeSyntax) -> String? {
			let typeNames = type.trimmedDescription.split(separator: ".").suffix(2)
			return typeNames.last.flatMap { holdsOverrides(structureNamed: String($0)) ? typeNames.joined(separator: ".") : nil }
		}

		private func value(ofStructureNamed structureName: String, setting combination: Combination, beneath path: [String], visiting: Set<String>) -> String? {
			let arguments = (overrideTypes[structureName] ?? []).compactMap { parameter -> String? in
				let place = path + [parameter.name ?? parameter.label]
				let value: String? = if let nestedName = Self.structureName(of: parameter.type) {
					visiting.contains(nestedName) ? nil : self.value(ofStructureNamed: nestedName, setting: combination, beneath: place, visiting: visiting.union([nestedName]))
				} else {
					parameter.label == "_" && combination == .everyInnermostPlace ? nil : samples.override(of: parameter.type, named: place.joined(separator: "."))
				}
				return value.map { "\(parameter.label == "_" ? "" : "\(parameter.label): ")\($0)" }
			}
			return arguments.isEmpty ? nil : ".init(\(arguments.joined(separator: ", ")))"
		}

		private mutating func places(ofStructureNamed structureName: String, beneath path: [String], visiting: Set<String>) -> [(name: String, expression: String)] {
			var places = [(name: String, expression: String)]()
			for parameter in overrideTypes[structureName] ?? [] {
				let place = path + [parameter.name ?? parameter.label]
				func structure(holding value: String) -> String {
					".init(\(parameter.label == "_" ? "" : "\(parameter.label): ")\(value))"
				}
				if let nestedName = Self.structureName(of: parameter.type) {
					guard !visiting.contains(nestedName) else { continue }
					places += self.places(ofStructureNamed: nestedName, beneath: place, visiting: visiting.union([nestedName])).map { ($0.name, structure(holding: $0.expression)) }
				} else if let value = samples.override(of: parameter.type, named: place.joined(separator: ".")) {
					places.append((place.joined(separator: "."), structure(holding: value)))
				} else {
					placesWithoutSamples.append(place.joined(separator: "."))
				}
			}
			return places
		}
	}

	/// Writes the values probes pass to generated code.
	private struct Samples {
		init(source: GraphFuzzerLoopMatrixSource, typeNamePrefix: String) {
			self.typeNamePrefix = typeNamePrefix
			propertiesByTypeName = Dictionary(uniqueKeysWithValues: source.types.map { ($0.name, $0.properties) })
			fulfillingTypeNames = source.fulfillingTypeNames
			supportingTypeNames = Set(source.supportingDeclarations.map(\.name))
			namesOfProtocolsRequiringNothing = Set(source.supportingDeclarations.filter { $0.text.hasPrefix("public protocol ") && $0.text.hasSuffix("{}") }.map(\.name))
			placeRecordingTypeNames = Set(source.supportingDeclarations.filter { $0.text.contains(Self.placeRecordingInitializer) }.map(\.name))
			typeAliases = source.typeAliases
			genericTypeAliases = source.genericTypeAliases
			structureNames = source.structureNames
			routeTypeNames = source.routeTypeNames
			passesNilWhereAnOptionalHasNoSample = source.passesNilWhereAnOptionalHasNoSample
			initializerParameters = source.initializerParameters
			passesOverrides = source.passesOverrides
			actorNames = source.actorNames
		}

		/// What the initializer of a class that records where its builder was called says, which a listed app's class of the
		/// same name, as the test matrix wrote it, may lack.
		private static let placeRecordingInitializer = "public init(place: String = \"\", handed: [Any] = [])"

		let typeNamePrefix: String

		/// A value of `type`, whose objects are samples named `name`, or `nil` when there is none, as for `SafeDIOverrides`.
		/// An optional gets a value too.
		func expression(of type: TypeSyntax, named name: String) -> String? {
			expression(of: type, naming: "\"\(name)\"", visiting: [])
		}

		/// A value of `type` for a place `safeDIOverrides` offers, named `name`. A builder that is handed what the type's
		/// initializer takes builds the type of it, so that what it is handed is compared too.
		func override(of type: TypeSyntax, named name: String) -> String? {
			if let function = Self.function(of: type), !function.parameters.isEmpty,
			   let parameters = initializerParameters[bareName(of: function.returnClause.type.trimmedDescription)],
			   parameters.map({ normalized($0.type) }) == function.parameters.map({ normalized($0.type.trimmedDescription) })
			{
				let builtType = function.returnClause.type.trimmedDescription
				// An actor's initializer takes a value that isn't `Sendable` only where nothing else holds it, which the compiler
				// can't tell of a closure's parameter: "sending value of non-Sendable type risks causing data races" (Swift 6.2).
				let isActor = actorNames.contains(bareName(of: builtType))
				let arguments = parameters.enumerated().map { index, parameter in
					"\(parameter.label == "_" ? "" : "\(parameter.label): ")\(isActor ? "handed" : "$")\(index)"
				}
				let handed = isActor ? parameters.indices.map { "nonisolated(unsafe) let handed\($0) = $\($0); " }.joined() + "return " : ""
				return "{ \(handed)differentialValueSample(\(builtType)(\(arguments.joined(separator: ", "))), named: \"\(name)\", showingWhatItHolds: true) }"
			} else {
				return expression(of: type, named: name)
			}
		}

		/// The function `type` is, or holds as an optional.
		private static func function(of type: TypeSyntax) -> FunctionTypeSyntax? {
			if let optional = type.as(OptionalTypeSyntax.self) {
				function(of: optional.wrappedType)
			} else if let tuple = type.as(TupleTypeSyntax.self), tuple.elements.count == 1, let element = tuple.elements.first {
				function(of: element.type)
			} else if let attributed = type.as(AttributedTypeSyntax.self) {
				function(of: attributed.baseType)
			} else {
				type.as(FunctionTypeSyntax.self)
			}
		}

		/// `type` as the app spells it, so that a generated spelling and the initializer's compare.
		private func normalized(_ type: String) -> String {
			type.replacingOccurrences(of: typeNamePrefix, with: "").replacingOccurrences(of: "@escaping ", with: "").replacingOccurrences(of: "sending ", with: "").filter { !$0.isWhitespace }
		}

		/// A closure that takes `parameterCount` arguments it doesn't read and returns `value`.
		static func closure(takingUnused parameterCount: Int, returning value: String) -> String {
			"{ \(parameterCount == 0 ? "" : Array(repeating: "_", count: parameterCount).joined(separator: ", ") + " in ")\(value) }"
		}

		/// A builder of a type `GraphFuzzerLoopMatrixSource.builtTypeNames` names, whose value tells `place` and the
		/// arguments the builder was called with; for another type, such as a protocol an app's type fills, a builder of
		/// its sample, named `place`; or `nil` where it has no sample. A class made on a route tells `place` alone too. The
		/// arguments of either are described after the rest of the probe.
		func builtValue(ofTypeNamed prefixedName: String, place: String, parameterCount: Int) -> String? {
			guard !routeTypeNames.contains(bareName(of: prefixedName)) else {
				return Self.builder(takingCountOfParameters: parameterCount, of: "\(prefixedName)(route: \(place))")
			}
			guard GraphFuzzerLoopMatrixSource.builtTypeNames.contains(bareName(of: prefixedName)), placeRecordingTypeNames.contains(bareName(of: prefixedName)) else {
				return expression(of: type(prefixedName), naming: place, visiting: []).map { Self.builder(takingCountOfParameters: parameterCount, of: $0) }
			}
			let handed = "[\(Self.arguments(countOfParameters: parameterCount))]"
			return "{ differentialValue(\(prefixedName)(place: \(place), handed: \(handed)), handed: \(handed), areShown: true) }"
		}

		/// A closure that makes `value` and tells the describer the `count` arguments it was handed.
		private static func builder(takingCountOfParameters count: Int, of value: String) -> String {
			"{ differentialValue(\(value), handed: [\(arguments(countOfParameters: count))]) }"
		}

		private static func arguments(countOfParameters count: Int) -> String {
			(0..<count).map { "$\($0)" }.joined(separator: ", ")
		}

		func type(_ text: String) -> TypeSyntax {
			var parser = Parser(text)
			return TypeSyntax.parse(from: &parser)
		}

		private let propertiesByTypeName: [String: [Property]]
		private let fulfillingTypeNames: [String: String]
		private let supportingTypeNames: Set<String>
		/// The supporting classes whose initializer records the place their builder was called at and what it was handed.
		private let placeRecordingTypeNames: Set<String>
		/// The supporting protocols any class can conform to.
		private let namesOfProtocolsRequiringNothing: Set<String>
		private let typeAliases: [String: String]
		private let genericTypeAliases: [String: String]
		private let structureNames: Set<String>
		private let routeTypeNames: Set<String>
		private let passesNilWhereAnOptionalHasNoSample: Bool
		private let initializerParameters: [String: [GraphFuzzerLoopMatrixSource.InitializerParameter]]
		private let passesOverrides: Bool
		private let actorNames: Set<String>

		/// - Parameters:
		///   - naming: An expression of the name an object the sample holds is marked with, or `nil` for what another sample
		///     holds, which the describer never shows: a wrapper there builds nothing.
		///   - visiting: The types being built around this one. A type that takes itself by value, through a type that reads
		///     it, has no sample.
		private func expression(of type: TypeSyntax, naming: String?, visiting: Set<String>) -> String? {
			if let optional = type.as(OptionalTypeSyntax.self) {
				guard naming != nil else { return "nil" }
				return expression(of: optional.wrappedType, naming: naming, visiting: visiting) ?? (passesNilWhereAnOptionalHasNoSample ? "nil" : nil)
			} else if let attributed = type.as(AttributedTypeSyntax.self) {
				let isAutoclosure = attributed.attributes.contains { $0.trimmedDescription == "@autoclosure" }
				return isAutoclosure
					? attributed.baseType.as(FunctionTypeSyntax.self).flatMap { expression(of: $0.returnClause.type, naming: naming, visiting: visiting) }
					: expression(of: attributed.baseType, naming: naming, visiting: visiting)
			} else if let existential = type.as(SomeOrAnyTypeSyntax.self) {
				return expression(of: existential.constraint, naming: naming, visiting: visiting)
			} else if let tuple = type.as(TupleTypeSyntax.self), tuple.elements.count == 1, let element = tuple.elements.first {
				return expression(of: element.type, naming: naming, visiting: visiting)
			} else if let tuple = type.as(TupleTypeSyntax.self) {
				let elements = tuple.elements.compactMap { element in
					expression(of: element.type, naming: naming, visiting: visiting).map { "\(element.firstName.map { "\($0.text): " } ?? "")\($0)" }
				}
				return elements.count == tuple.elements.count ? "(\(elements.joined(separator: ", ")))" : nil
			} else if let array = type.as(ArrayTypeSyntax.self) {
				return expression(of: array.element, naming: naming, visiting: visiting).map { "[\($0)]" }
			} else if let function = type.as(FunctionTypeSyntax.self) {
				let returnType = function.returnClause.type.trimmedDescription
				let returnsNothing = returnType == "Void" || returnType == "()"
				if returnsNothing, function.parameters.isEmpty, let naming {
					return "differentialValueAction(named: \(naming))"
				}
				let returned = returnsNothing ? "()" : expression(of: function.returnClause.type, naming: naming, visiting: visiting)
				return returned.map { Self.closure(takingUnused: function.parameters.count, returning: $0) }
			} else if let member = type.as(MemberTypeSyntax.self) {
				let outerName = bareName(of: member.baseType.trimmedDescription)
				let nestedName = bareName(of: member.name.text)
				// A structure a class nests, which a listed app's own text declares, beside a type of its name outside it.
				guard !supportingTypeNames.contains("\(outerName).\(nestedName)") else {
					let built = "\(typeNamePrefix)\(outerName).\(typeNamePrefix)\(nestedName)()"
					return Self.marked(built, naming: naming)
				}
				guard !passesOverrides || nestedName != "Builder" else {
					return builderAlias(of: member.baseType, naming: naming, visiting: visiting)
				}
				return expression(ofTypeNamed: member.name.text, genericArguments: member.genericArgumentClause, naming: naming, visiting: visiting)
			} else if let identifier = type.as(IdentifierTypeSyntax.self) {
				return expression(ofTypeNamed: identifier.name.text, genericArguments: identifier.genericArgumentClause, naming: naming, visiting: visiting)
			} else {
				return nil
			}
		}

		private func expression(ofTypeNamed prefixedName: String, genericArguments: GenericArgumentClauseSyntax?, naming: String?, visiting: Set<String>) -> String? {
			// A public mock's builder type is no wrapper: only `BuilderPlaces` writes its value.
			guard prefixedName != BuilderType.name else { return nil }
			if let genericArguments {
				if let aliased = aliasedType(named: bareName(of: prefixedName), genericArguments: genericArguments.arguments.map(\.argument.trimmedDescription)) {
					return expression(of: type(aliased), naming: naming, visiting: visiting)
				} else {
					return wrapperExpression(named: prefixedName, genericArguments: genericArguments.arguments.compactMap { argument in
						switch argument.argument {
						case let .type(type):
							type
						default:
							nil
						}
					}, naming: naming, visiting: visiting) ?? builtOfInitializerParameters(ofTypeNamed: bareName(of: prefixedName), spelled: "\(typeNamePrefix)\(bareName(of: prefixedName))\(genericArguments.trimmedDescription)", visiting: visiting).map { Self.marked($0, naming: naming) }
				}
			}
			let name = bareName(of: prefixedName)
			let built: String
			if let value = Self.standardLibraryValue(ofTypeNamed: name, naming: naming) {
				return value
			} else if let aliased = typeAliases[name] {
				return expression(of: type(aliased), naming: naming, visiting: visiting.union([name]))
			} else if let fulfillingTypeName = fulfillingTypeNames[name] {
				if let value = expression(ofTypeNamed: typeNamePrefix + fulfillingTypeName, genericArguments: nil, naming: naming, visiting: visiting) {
					return value
				} else if namesOfProtocolsRequiringNothing.contains(name) {
					// The type that fulfills the protocol takes itself by value: a class of the test's own stands in for it.
					built = "{ final class StandIn: \(typeNamePrefix)\(name) {}; return StandIn() }()"
				} else {
					return nil
				}
			} else if let properties = propertiesByTypeName[name] {
				guard !visiting.contains(name) else { return nil }
				var arguments = [String]()
				for property in properties {
					guard let value = expression(of: type(property.type), naming: nil, visiting: visiting.union([name])) else { return nil }
					arguments.append("\(property.label): \(value)")
				}
				built = "\(typeNamePrefix)\(name)(\(arguments.joined(separator: ", ")))"
				// Each structure of a set with overrides has an identity, by which the describer names the sample and opens nothing it holds.
				guard naming == nil || passesOverrides || !structureNames.contains(name) || !built.contains(Self.unreachableSample) else { return nil }
			} else if supportingTypeNames.contains(name), name.hasPrefix("Any") {
				guard let value = expression(ofTypeNamed: typeNamePrefix + name.dropFirst("Any".count), genericArguments: nil, naming: nil, visiting: visiting) else { return nil }
				built = "\(typeNamePrefix)\(name)(\(value))"
			} else if supportingTypeNames.contains(name) {
				built = "\(typeNamePrefix)\(name)(\(routeTypeNames.contains(name) ? "route: \"probe\"" : ""))"
			} else if let value = builtOfInitializerParameters(ofTypeNamed: name, spelled: typeNamePrefix + name, visiting: visiting) {
				built = value
			} else if passesOverrides, name == "Bool" {
				return "true"
			} else if passesOverrides, name == "Float" {
				return naming.map { "Float(differentialValueNumber(named: \($0)))" } ?? "0"
			} else {
				return nil
			}
			return Self.marked(built, naming: naming)
		}

		/// A value of the type `name` names, spelled `spelling`, built with a sample for each parameter of its initializer, or
		/// `nil` where one has none.
		private func builtOfInitializerParameters(ofTypeNamed name: String, spelled spelling: String, visiting: Set<String>) -> String? {
			guard let parameters = initializerParameters[name], !visiting.contains(name) else { return nil }
			var arguments = [String]()
			for parameter in parameters {
				guard let value = expression(of: type(parameter.type), naming: nil, visiting: visiting.union([name])) else { return nil }
				arguments.append("\(parameter.label == "_" ? "" : "\(parameter.label): ")\(value)")
			}
			return "\(spelling)(\(arguments.joined(separator: ", ")))"
		}

		/// A closure for the `Builder` of the wrapper `type`, `ErasedInstantiator<Int, any Api>.Builder`, which takes the
		/// forwarded properties.
		private func builderAlias(of type: TypeSyntax, naming: String?, visiting: Set<String>) -> String? {
			guard case let .type(builtType)? = type.as(IdentifierTypeSyntax.self)?.genericArgumentClause?.arguments.last?.argument else { return nil }
			return expression(of: builtType, naming: naming, visiting: visiting).map { Self.closure(takingUnused: 1, returning: $0) }
		}

		/// `built`, marked with the name `naming` is an expression of.
		private static func marked(_ built: String, naming: String?) -> String {
			naming.map { "differentialValueSample(\(built), named: \($0))" } ?? built
		}

		/// A value of `String`, `Int` or `Double`, which no mark tells apart, so it is the name or the name's number; or `nil`
		/// for another type.
		/// Without one the describer calls no builder that forwards such a value, and nothing beneath it is compared.
		private static func standardLibraryValue(ofTypeNamed name: String, naming: String?) -> String? {
			switch name {
			case "String":
				naming ?? "\"\""
			case "Int":
				naming.map { "differentialValueNumber(named: \($0))" } ?? "0"
			case "Double":
				naming.map { "Double(differentialValueNumber(named: \($0)))" } ?? "0"
			default:
				nil
			}
		}

		/// The name the graph gives the type `name` names, with the seed's prefix as generated code has it, or without.
		private func bareName(of name: String) -> String {
			name.hasPrefix(typeNamePrefix) ? String(name.dropFirst(typeNamePrefix.count)) : name
		}

		/// What the generic type alias `name` names with its parameters replaced by `genericArguments`, or `nil` for a type that
		/// is no such alias.
		private func aliasedType(named name: String, genericArguments: [String]) -> String? {
			for (declared, aliased) in genericTypeAliases {
				let parts = declared.dropLast().split(separator: "<", maxSplits: 1)
				guard parts.count == 2, parts[0] == name else { continue }
				let parameters = parts[1].split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
				guard parameters.count == genericArguments.count else { return nil }
				return zip(parameters, genericArguments).reduce(aliased) { type, replacement in
					type.replacingOccurrences(of: #"\b\#(replacement.0)\b"#, with: replacement.1, options: .regularExpression)
				}
			}
			return nil
		}

		/// What a builder a sample holds returns, which stops the run when it's called.
		private static let unreachableSample = "differentialValueUnreachableSample()"

		/// An instantiator or a lazily instantiated value that builds a sample of what it names.
		private func wrapperExpression(named name: String, genericArguments: [TypeSyntax], naming: String?, visiting: Set<String>) -> String? {
			// Any other generic type is the app's own, such as `Box<Int>`, which no sample stands for.
			guard let builtType = genericArguments.last, name.hasSuffix("Instantiator") || name.hasSuffix("LazilyInstantiated") else { return nil }
			let takesForwardedValue = genericArguments.count == 2
				? genericArguments[0].trimmedDescription != "()"
				: name.hasSuffix("Instantiator") && propertiesByTypeName[bareName(of: builtType.trimmedDescription)]?.contains { $0.attribute == "@Forwarded" } == true
			let built = naming == nil ? Self.unreachableSample : expression(of: builtType, naming: naming, visiting: visiting)
			return built.map { "\(name) { \(takesForwardedValue ? "_ in " : "")\($0) }" }
		}
	}
}
