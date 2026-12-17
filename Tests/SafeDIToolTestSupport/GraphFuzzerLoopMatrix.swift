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
		/// As `leaf`, declared a struct.
		case structLeaf
		/// As `leaf`, one specialization of a generic type, which an extension makes `@Instantiable`.
		case genericLeaf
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
		/// A closure each type that holds it calls, spelled, spelled `@Sendable`, optional, or by a type alias of each.
		case forwardedCalledClosure
		case forwardedCalledSendableClosure
		case forwardedCalledOptionalClosure
		case forwardedClosureAlias
		case forwardedSendableClosureAlias
		case forwardedOptionalClosureAlias

		/// The type of a closure each type that holds it calls, and the other spelling a reader may read it as.
		var calledClosureType: (type: String, otherType: String)? {
			switch self {
			case .forwardedCalledClosure:
				("() -> Mark", "Handler")
			case .forwardedCalledSendableClosure:
				("@Sendable () -> Mark", "() -> Mark")
			case .forwardedCalledOptionalClosure:
				("(() -> Mark)?", "() -> Mark")
			case .forwardedClosureAlias:
				("Handler", "() -> Mark")
			case .forwardedSendableClosureAlias:
				("SendableHandler", "Handler")
			case .forwardedOptionalClosureAlias:
				("Handler?", "Handler")
			case .value, .anyProtocol, .protocolWithoutAny, .typeAlias, .lazy, .sendableLazy, .instantiator, .sendableInstantiator, .erased, .sendableErased, .forwarded, .onlyIfAvailable, .onlyIfAvailableAbsent, .notInstantiable, .lazyAnyProtocol, .forwardedClosure, .forwardedOptional:
				nil
			}
		}

		var isForwarded: Bool {
			switch self {
			case .forwarded, .forwardedClosure, .forwardedOptional, .forwardedCalledClosure, .forwardedCalledSendableClosure, .forwardedCalledOptionalClosure, .forwardedClosureAlias, .forwardedSendableClosureAlias, .forwardedOptionalClosureAlias:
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
		/// `A` receives the label under its own name, as a protocol its type fulfills.
		case aKeepingName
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

	/// How the loop's types are declared.
	enum LoopTypeKind: String, CaseIterable {
		case finalClass
		case structure
		case actor
	}

	/// What the name of a forwarded closure's type alias names beside it, in a second loop that forwards a struct under the
	/// same label: nothing else, a struct nested in the type that forwards it where the alias is nested or not, or one a
	/// second module nests.
	enum AliasNameReuse: String, CaseIterable {
		case none
		case bothNested
		case structNested
		case structNestedInSecondModule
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
	var loopTypes = LoopTypeKind.finalClass
	var aliasNameReuse = AliasNameReuse.none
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
			Axis("loopTypes", \.loopTypes),
			Axis("aliasNameReuse", \.aliasNameReuse),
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
		/// Whether the property is a closure that its type calls, which returns a `Mark`.
		var isCalledClosure = false
	}

	/// How a type `@Instantiable` decorates is declared.
	enum TypeKind {
		case finalClass
		case structure
		case actor
		/// A generic class, one specialization of which an extension makes `@Instantiable`.
		case genericClass
	}

	/// A type `@Instantiable` decorates.
	struct InstantiableType {
		let name: String
		var kind = TypeKind.finalClass
		let module: GraphFuzzerModule
		let attributeArguments: [String]
		let protocolNames: [String]
		var properties: [Property]
		let hasHandWrittenMock: Bool
		/// A declaration nested in the type, which the type's forwarded property names.
		var nestedDeclaration: String?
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

	/// The classes that aren't `@Instantiable`, so that a mock or a seam takes a builder of them.
	static let builtTypeNames: Set<String> = ["Engine", "Leaf"]

	/// Whether the graph names its modules, as one with two does, and as one with a seam does: where SafeDI doesn't know
	/// the name of a seam's module, the seam can't take a builder of a type nothing fulfills.
	let namesModules: Bool
	let isSendable: Bool
	let takesDefaultedParameter: Bool
	let types: [InstantiableType]
	let supportingDeclarations: [SupportingDeclaration]
	/// The class that fulfills each protocol and type alias, by its name.
	let fulfillingTypeNames: [String: String]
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
		case .leaf, .leafBuildingA, .propertyHoldingA, .propertyHoldingB, .structLeaf:
			"Leaf"
		case .genericLeaf:
			"Box<Int>"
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

	/// Each type that reads the label, with the form it receives it in.
	private var reads: [(reader: Graph.Reader, read: Graph.ReadForm)] {
		var reads = [(reader: graph.reader, read: graph.read)]
		if let secondReader = graph.secondReader.reader {
			reads.append((reader: secondReader, read: graph.secondRead))
		}
		return reads
	}

	/// Whether the graph's properties can stand together. A property that says nothing beside the others must have its
	/// default value, so that no two graphs have one text.
	private var propertiesAgree: Bool {
		laterFormAndSecondReadSaySomething && shapeHasWhatOthersName && labelCanBeDeclared && forwardedLabelIsForwarded && readersReadWhatCanBe && renameHasALabel && fillIsASeamCall
			&& calledClosureIsReadAsOne && valueLabelIsSpelledAsAValue && loopTypesCanBeValues && reusedAliasNameStandsAlone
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
		reads.allSatisfy { reader, read in
			let isRenamed = read == .renamed || read == .onlyIfAvailableRenamed
			let renamesAlready = (graph.rename == .above && reader == .above) || (graph.rename == .a && reader == .a)
			return !(isRenamed && renamesAlready) && !(graph.form == .notInstantiable && read == .onlyIfAvailableInstantiator)
		}
	}

	private var renameHasALabel: Bool {
		let canRename = switch graph.form {
		case .value, .anyProtocol, .protocolWithoutAny, .typeAlias, .lazy, .sendableLazy, .onlyIfAvailable, .notInstantiable, .lazyAnyProtocol:
			true
		case .instantiator, .sendableInstantiator, .erased, .sendableErased, .forwarded, .onlyIfAvailableAbsent, .forwardedClosure, .forwardedOptional, .forwardedCalledClosure, .forwardedCalledSendableClosure, .forwardedCalledOptionalClosure, .forwardedClosureAlias, .forwardedSendableClosureAlias, .forwardedOptionalClosureAlias:
			false
		}
		return switch graph.rename {
		case .none:
			true
		case .above:
			canRename && (graph.declared == .above || graph.declared == .root || graph.declared == .aboveAndB)
		case .a:
			canRename && !declarers.contains("A") && (declarers.count < 2 || graph.declared == .aboveAndB)
		case .aKeepingName:
			labelCanKeepItsName
		}
	}

	/// Whether `A` can receive the label under its own name: only a type beneath `A` reads it as the protocol.
	private var labelCanKeepItsName: Bool {
		guard graph.form == .value, graph.named == .leaf, graph.twin == .none, graph.declared == .above || graph.declared == .root else { return false }
		return reads.allSatisfy { reader, read in
			(reader == .belowA || reader == .builderBelowA) && (read == .same || read == .renamed || read == .onlyIfAvailable || read == .onlyIfAvailableRenamed)
		}
	}

	/// Whether a closure the types that hold it call is the only thing the label names.
	private var calledClosureIsReadAsOne: Bool {
		guard graph.form.calledClosureType != nil else { return true }
		return graph.named == .leaf && graph.twin == .none && graph.leafReads == .none
			&& [graph.read, graph.secondRead].allSatisfy {
				switch $0 {
				case .same, .other, .renamed, .onlyIfAvailable, .onlyIfAvailableOther, .onlyIfAvailableRenamed:
					true
				case .value, .lazy, .second, .onlyIfAvailableValue, .onlyIfAvailableLazy, .onlyIfAvailableSendableLazy, .onlyIfAvailableInstantiator, .onlyIfAvailableLazyAnyProtocol, .onlyIfAvailableAbsent, .onlyIfAvailableSecond:
					false
				}
			}
	}

	/// Whether a label that names a struct or a specialization is of no protocol, since the graph's protocols are of
	/// classes, and not erased.
	private var valueLabelIsSpelledAsAValue: Bool {
		guard graph.named == .structLeaf || graph.named == .genericLeaf else { return true }
		let isSpelled = switch graph.form {
		case .value, .lazy, .sendableLazy, .instantiator, .sendableInstantiator:
			true
		case .anyProtocol, .protocolWithoutAny, .typeAlias, .erased, .sendableErased, .forwarded, .onlyIfAvailable, .onlyIfAvailableAbsent, .notInstantiable, .lazyAnyProtocol, .forwardedClosure, .forwardedOptional, .forwardedCalledClosure, .forwardedCalledSendableClosure, .forwardedCalledOptionalClosure, .forwardedClosureAlias, .forwardedSendableClosureAlias, .forwardedOptionalClosureAlias:
			false
		}
		return isSpelled && graph.laterForm != .lazyAnyProtocol && !(graph.named == .genericLeaf && graph.leafReads != .none)
	}

	/// Whether the loop's types can be structs or actors: the graph's protocols are of classes.
	private var loopTypesCanBeValues: Bool {
		graph.loopTypes == .finalClass || (!graph.output.fillsSeam && !namesLoopType)
	}

	/// Whether a graph with two meanings of one name has only the properties its two loops are built from.
	private var reusedAliasNameStandsAlone: Bool {
		guard graph.aliasNameReuse != .none else { return true }
		var plain = Graph()
		plain.shape = .two
		plain.enter = .instantiator
		plain.declared = .a
		plain.reader = .belowA
		plain.form = graph.form
		plain.read = graph.read
		plain.output = graph.output
		plain.order = graph.order
		plain.aliasNameReuse = graph.aliasNameReuse
		let isGenerated = switch graph.output {
		case .production, .mock, .publicMock, .seam:
			true
		case .mockOfA, .publicMockOfA, .publicMockOfAll, .seamInLoop, .library, .librarySeam, .libraryPublicMock, .handWrittenMockOfA, .fill, .fillMock:
			false
		}
		return graph == plain && isGenerated && (graph.read == .same || graph.read == .renamed)
			&& (graph.form == .forwardedClosureAlias || graph.form == .forwardedSendableClosureAlias)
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
			|| graph.form == .forwardedCalledSendableClosure || graph.form == .forwardedSendableClosureAlias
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
		case .forwardedCalledClosure, .forwardedCalledSendableClosure, .forwardedCalledOptionalClosure, .forwardedClosureAlias, .forwardedSendableClosureAlias, .forwardedOptionalClosureAlias:
			graph.form.calledClosureType?.type ?? target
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
		case .forwardedCalledClosure, .forwardedCalledSendableClosure, .forwardedCalledOptionalClosure, .forwardedClosureAlias, .forwardedSendableClosureAlias, .forwardedOptionalClosureAlias:
			return ("@Forwarded", form.calledClosureType?.type ?? target, form.calledClosureType?.otherType ?? target)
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
		guard graph.aliasNameReuse == .none else { return sourceReusingAliasName() }
		declareLoop()
		let declaration = spelled(graph.form)
		let renamedType = switch graph.form {
		case .lazy, .sendableLazy:
			target
		case .lazyAnyProtocol:
			"any LeafProtocol"
		case .value, .anyProtocol, .protocolWithoutAny, .typeAlias, .instantiator, .sendableInstantiator, .erased, .sendableErased, .forwarded, .onlyIfAvailable, .onlyIfAvailableAbsent, .notInstantiable, .forwardedClosure, .forwardedOptional, .forwardedCalledClosure, .forwardedCalledSendableClosure, .forwardedCalledOptionalClosure, .forwardedClosureAlias, .forwardedSendableClosureAlias, .forwardedOptionalClosureAlias:
			declaration.type
		}
		var label = Label(type: declaration.type, otherType: declaration.otherType, renamedType: renamedType)
		if namesLoopProperty {
			guard let loopLabel = labelOfLoopProperty() else { return nil }
			label = loopLabel
		}
		guard declareLabel(declaration: (declaration.attribute, declaration.type)) else { return nil }
		if graph.rename == .aKeepingName {
			add(
				Property(attribute: #"@Received(fulfilledByDependencyNamed: "leaf", ofType: \#(Self.metatype(of: target)))"#, label: "leaf", type: "any LeafRole"),
				to: "A",
				first: graph.position == .first,
			)
			label = Label(type: "any LeafRole", otherType: "LeafRole", renamedType: "any LeafRole")
		} else if graph.rename != .none {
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
				property = Property(attribute: declaration.attribute, label: graph.rename == .none || graph.rename == .aKeepingName ? "leaf" : "leaf0", type: declaration.type, isCalledClosure: graph.form.calledClosureType != nil)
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
			isCalledClosure: graph.form.calledClosureType != nil,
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
		if spells("LeafRole") {
			// Only the class names it, as a conformance: SafeDI knows of no type that fulfills it.
			support("LeafRole", "public protocol LeafRole: AnyObject\(sendableConformance) {}")
			fulfillingTypeNames["LeafRole"] = target
		}
		if graph.form.calledClosureType != nil {
			supportClass("Mark", conformances: ": @unchecked Sendable")
			if spells("Handler") {
				support("Handler", "public typealias Handler = () -> Mark")
			}
			if spells("SendableHandler") {
				support("SendableHandler", "public typealias SendableHandler = @Sendable () -> Mark")
			}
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
		let leafConformances = (declaresProtocol ? ["LeafProtocol"] : []) + (spells("LeafRole") ? ["LeafRole"] : [])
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
			types.append(GraphFuzzerLoopMatrixSource.InstantiableType(name: "Leaf", kind: graph.named == .structLeaf ? .structure : .finalClass, module: libraryModule, attributeArguments: leafFulfills, protocolNames: leafConformances, properties: leafProperties, hasHandWrittenMock: false))
		}
		if spells("Box") {
			types.append(GraphFuzzerLoopMatrixSource.InstantiableType(name: "Box", kind: .genericClass, module: libraryModule, attributeArguments: [], protocolNames: [], properties: [], hasHandWrittenMock: false))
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
				kind: loop.contains(typeName) ? graph.loopTypes.typeKind : .finalClass,
				module: module(ofTypeNamed: typeName),
				// `generateMock` follows the types a declaration fulfills, as the macro's parameters do.
				attributeArguments: argument.first?.hasPrefix("generateMock") == true ? fulfills + argument : argument + fulfills,
				protocolNames: protocolNames,
				properties: propertiesByTypeName[typeName] ?? [],
				hasHandWrittenMock: output == .handWrittenMockOfA && typeName == "A",
			))
		}
		return GraphFuzzerLoopMatrixSource(
			namesModules: namesModules,
			isSendable: isSendable,
			takesDefaultedParameter: graph.defaults == .everyType,
			types: inPropertyOrder(types),
			supportingDeclarations: supportingDeclarations,
			fulfillingTypeNames: fulfillingTypeNames,
		)
	}

	private func inPropertyOrder(_ types: [GraphFuzzerLoopMatrixSource.InstantiableType]) -> [GraphFuzzerLoopMatrixSource.InstantiableType] {
		switch graph.order {
		case .written:
			return types
		case .reversed:
			var types = types
			for index in types.indices {
				types[index].properties.reverse()
			}
			return types
		}
	}

	/// The source of a graph whose root holds two loops: one beneath `List`, which forwards a closure by the alias
	/// `Handler`, and one beneath `Grid`, which forwards a struct it nests under the same name.
	private func sourceReusingAliasName() -> GraphFuzzerLoopMatrixSource {
		let sendsClosure = graph.form == .forwardedSendableClosureAlias
		let builder = sendsClosure ? "SendableInstantiator" : "Instantiator"
		let aliasDeclaration = "public typealias Handler = \(sendsClosure ? "@Sendable " : "")() -> Mark"
		let structDeclaration = "public struct Handler\(sendsClosure ? ": Sendable" : "") {\n\tpublic init() {}\n}"
		let nestsAlias = graph.aliasNameReuse == .bothNested
		let listModule = graph.aliasNameReuse == .structNestedInSecondModule ? GraphFuzzerModule.seamModule : .samePackageCaller

		func support(_ name: String, _ text: String) -> GraphFuzzerLoopMatrixSource.SupportingDeclaration {
			GraphFuzzerLoopMatrixSource.SupportingDeclaration(name: name, module: listModule, text: text)
		}
		func type(_ name: String, in module: GraphFuzzerModule, _ properties: [Property], nesting nestedDeclaration: String? = nil) -> GraphFuzzerLoopMatrixSource.InstantiableType {
			GraphFuzzerLoopMatrixSource.InstantiableType(name: name, module: module, attributeArguments: graph.output.argument(ofTypeNamed: name).map { [$0] } ?? [], protocolNames: [], properties: properties, hasHandWrittenMock: false, nestedDeclaration: nestedDeclaration)
		}
		/// `holder`, which forwards the label, and the loop of `first` and `second` beneath it, where `first` holds the reader.
		func loop(beneath holder: String, _ first: String, _ second: String, in module: GraphFuzzerModule, readType: String, isCalledClosure: Bool, nesting nestedDeclaration: String?) -> [GraphFuzzerLoopMatrixSource.InstantiableType] {
			let read = graph.read == .renamed
				? Property(attribute: #"@Received(fulfilledByDependencyNamed: "leaf", ofType: \#(readType).self)"#, label: "renamed", type: readType, isCalledClosure: isCalledClosure)
				: Property(attribute: "@Received", label: "leaf", type: readType, isCalledClosure: isCalledClosure)
			return [
				type(holder, in: module, [
					Property(attribute: "@Forwarded", label: "leaf", type: "Handler", isCalledClosure: isCalledClosure),
					Property(attribute: "@Instantiated", label: "\(first.lowercased())Builder", type: "\(builder)<\(first)>"),
					Property(attribute: "@Instantiated", label: "otherBuilder", type: "Instantiator<\(first)>"),
				], nesting: nestedDeclaration),
				type(first, in: module, [
					Property(attribute: "@Instantiated", label: "\(second.lowercased())Builder", type: "\(builder)<\(second)>"),
					Property(attribute: "@Instantiated", label: "reader", type: "\(holder)Reader"),
				]),
				type(second, in: module, [Property(attribute: "@Instantiated", label: first.lowercased(), type: first)]),
				type("\(holder)Reader", in: module, [read]),
			]
		}
		let root = type("Root", in: .samePackageCaller, [
			Property(attribute: "@Instantiated", label: "listBuilder", type: "Instantiator<List>"),
			Property(attribute: "@Instantiated", label: "gridBuilder", type: "Instantiator<Grid>"),
		])
		return GraphFuzzerLoopMatrixSource(
			namesModules: graph.output == .seam || listModule == .seamModule,
			isSendable: sendsClosure,
			takesDefaultedParameter: false,
			types: inPropertyOrder(
				loop(beneath: "List", "A", "B", in: listModule, readType: nestsAlias ? "List.Handler" : "Handler", isCalledClosure: true, nesting: nestsAlias ? aliasDeclaration : nil)
					+ loop(beneath: "Grid", "C", "D", in: .samePackageCaller, readType: "Grid.Handler", isCalledClosure: false, nesting: structDeclaration)
					+ [root],
			),
			supportingDeclarations: [
				support("Mark", """
				public final class Mark: Sendable {
					public init() {}
				}
				"""),
				support(GraphFuzzerLoopMatrixSource.creationCounterName, DifferentialValueCreationStamp.counterDeclaration(named: GraphFuzzerLoopMatrixSource.creationCounterName)),
			] + (nestsAlias ? [] : [support("Handler", aliasDeclaration)]),
			fulfillingTypeNames: [:],
		)
	}
}

extension GraphFuzzerLoopMatrixGraph.LoopTypeKind {
	fileprivate var typeKind: GraphFuzzerLoopMatrixSource.TypeKind {
		switch self {
		case .finalClass:
			.finalClass
		case .structure:
			.structure
		case .actor:
			.actor
		}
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
	private func prefixingTypeNames(in text: String, seed: UInt64) -> String {
		let names = types.map(\.name) + supportingDeclarations.map(\.name)
		return text.replacingOccurrences(of: #"(?<!\w)(\#(names.joined(separator: "|")))(?!\w)"#, with: "\(GraphFuzzerFixture.typeNamePrefix(forSeed: seed))$1", options: .regularExpression)
	}

	private func text(of type: InstantiableType) -> String {
		let attribute = type.attributeArguments.isEmpty ? "@Instantiable" : "@Instantiable(\(type.attributeArguments.joined(separator: ", ")))"
		let keyword: String
		switch type.kind {
		case .finalClass:
			keyword = "final class"
		case .structure:
			keyword = "struct"
		case .actor:
			keyword = "actor"
		case .genericClass:
			return """
			public final class \(type.name)<Element>: @unchecked Sendable {
				public init() {}

				\(Self.creationStamp)
			}

			\(attribute)
			extension \(type.name): Instantiable {
				public static func instantiate() -> \(type.name)<Int> {
					\(type.name)<Int>()
				}
			}
			"""
		}
		// An actor is `Sendable` already.
		let conformances = type.protocolNames + ["Instantiable"] + (isSendable && type.kind != .actor ? ["@unchecked Sendable"] : [])
		let parameters = type.properties.map { property in
			let isEscaping = property.type.hasSuffix(") -> Void") || (property.isCalledClosure && !property.type.hasSuffix("?"))
			return "\(property.label): \(isEscaping ? "@escaping " : "")\(property.type)"
		}
		let calledProperties = type.properties.filter(\.isCalledClosure).map { (label: $0.label, optionalMark: $0.type.hasSuffix("?") ? "?" : "") }
		var lines = [attribute, "public \(keyword) \(type.name): \(conformances.joined(separator: ", ")) {"]
		if let nestedDeclaration = type.nestedDeclaration {
			lines += nestedDeclaration.split(separator: "\n").map { "\t\($0)" } + [""]
		}
		lines.append("\tpublic init(\((parameters + (takesDefaultedParameter ? ["stamp: Stamp = Stamp()"] : [])).joined(separator: ", "))) {")
		lines += (type.properties.map(\.label) + (takesDefaultedParameter ? ["stamp"] : [])).map { "\t\tself.\($0) = \($0)" }
		lines += calledProperties.map { "\t\t\($0.label)Returned = \($0.label)\($0.optionalMark)()" }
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
		lines += calledProperties.map { "\tpublic let \($0.label)Returned: Mark\($0.optionalMark)" }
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
	/// right to a person, who passes one builder for all.
	///
	/// No probe passes `safeDIOverrides`, or calls an entry that requires a value no sample stands for.
	func probes(generatedFiles: [String: String], seed: UInt64) -> [DifferentialValueProbe] {
		let samples = Samples(source: self, typeNamePrefix: GraphFuzzerFixture.typeNamePrefix(forSeed: seed))
		let typeNames = Set(types.map { samples.typeNamePrefix + $0.name })
		var entries = [Entry]()
		var builderTypes = [String: BuilderType]()
		for (_, contents) in generatedFiles.sorted(by: { $0.key < $1.key }) {
			let collector = EntryCollector(typeNames: typeNames)
			collector.walk(Parser.parse(source: contents))
			entries += collector.entries
			builderTypes.merge(collector.builderTypes) { first, _ in first }
		}
		var probes = [DifferentialValueProbe]()
		func add(_ probe: DifferentialValueProbe) {
			if !probes.contains(where: { $0.name == probe.name }) {
				probes.append(probe)
			}
		}
		for entry in entries {
			if entry.takesBuilderForEachPlace {
				var places = BuilderPlaces(builderTypes: builderTypes, samples: samples)
				if let probe = places.probe(of: entry) {
					add(probe)
				}
			} else {
				let arguments = entry.parameters.map { parameter in
					samples.expression(of: parameter.type, named: parameter.label).map { "\(parameter.label): \($0)" }
				}
				guard zip(entry.parameters, arguments).allSatisfy({ $0.hasDefault || $1 != nil }) else { continue }
				func addCall(passing isPassed: (_ index: Int) -> Bool) {
					let passed = arguments.indices.filter { !entry.parameters[$0].hasDefault || isPassed($0) }.compactMap { arguments[$0] }
					add(DifferentialValueProbe("\(entry.callee)(\(passed.joined(separator: ", ")))"))
				}
				addCall { _ in false }
				for index in arguments.indices {
					addCall { $0 == index }
				}
				addCall { _ in true }
			}
		}
		return probes
	}

	/// The sample each instantiator whose type is forwarded the label is called with. Erased instantiators are called too,
	/// since a loop of them would otherwise be compared no further than its first.
	func forwardedPropertiesSamples(seed: UInt64) -> [DifferentialValueSample] {
		let samples = Samples(source: self, typeNamePrefix: GraphFuzzerFixture.typeNamePrefix(forSeed: seed))
		return [.callingErasedInstantiators] + types.compactMap { type in
			guard let property = type.properties.first(where: { $0.attribute == "@Forwarded" }),
			      let expression = samples.expression(ofForwarded: property, in: type)
			else { return nil }
			return DifferentialValueSample(type: "\(samples.typeNamePrefix)\(type.name).ForwardedProperties", expression: expression)
		}
	}

	/// What a person calls to build a type: its generated `mock()`, or the initializer of a root or a seam.
	private struct Entry {
		struct Parameter {
			let label: String
			let type: TypeSyntax
			let hasDefault: Bool
		}

		let callee: String
		let parameters: [Parameter]
		/// Whether the entry is a public mock's `__safeDI_mock`.
		let takesBuilderForEachPlace: Bool
	}

	/// A type generated code passes a public mock's builders in: one builder for each place, or another such type for what
	/// lies beneath it.
	private struct BuilderType {
		struct Member {
			let label: String
			let parameterCount: Int
			/// What the builder returns: the type of another `BuilderType`, or the built value's placeholder.
			let returnType: String
		}

		/// The type the generated code extends, which the members' types are spelled beneath.
		let extendedTypeName: String
		let members: [Member]

		static let name = "__safeDI_Builder"
		static let builtTypePlaceholder = "__safeDI_Built"
	}

	private final class EntryCollector: SyntaxVisitor {
		init(typeNames: Set<String>) {
			self.typeNames = typeNames
			super.init(viewMode: .sourceAccurate)
		}

		private(set) var entries = [Entry]()
		/// Each builder type, by its name beneath the extended type's, `A.SafeDIMockScope_Engine.__safeDI_Builder`.
		private(set) var builderTypes = [String: BuilderType]()

		override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
			let typeName = node.extendedType.trimmedDescription.split(separator: ".").last.map(String.init) ?? ""
			guard typeNames.contains(typeName) else { return .skipChildren }
			for member in node.memberBlock.members {
				if let function = member.decl.as(FunctionDeclSyntax.self), function.name.text == "mock" || function.name.text == "__safeDI_mock" {
					addEntry(calling: "\(typeName).\(function.name.text)", parameters: function.signature.parameterClause.parameters, takesBuilderForEachPlace: function.name.text == "__safeDI_mock")
				} else if let enumeration = member.decl.as(EnumDeclSyntax.self) {
					addBuilderTypes(in: enumeration, beneath: typeName, extendedTypeName: typeName)
				} else if let initializer = member.decl.as(InitializerDeclSyntax.self) {
					addEntry(calling: typeName, parameters: initializer.signature.parameterClause.parameters, takesBuilderForEachPlace: false)
				}
			}
			return .skipChildren
		}

		private let typeNames: Set<String>

		/// Adds the entry, unless only generated code calls it: a parameter's label then begins with `__safeDI_`.
		private func addEntry(calling callee: String, parameters: FunctionParameterListSyntax, takesBuilderForEachPlace: Bool) {
			guard !parameters.contains(where: { $0.firstName.text.hasPrefix("__safeDI_") }) else { return }
			entries.append(Entry(callee: callee, parameters: parameters.map { parameter in
				Entry.Parameter(label: parameter.firstName.text, type: parameter.type, hasDefault: parameter.defaultValue != nil)
			}, takesBuilderForEachPlace: takesBuilderForEachPlace))
		}

		private func addBuilderTypes(in enumeration: EnumDeclSyntax, beneath path: String, extendedTypeName: String) {
			let path = "\(path).\(enumeration.name.text)"
			for member in enumeration.memberBlock.members {
				if let nested = member.decl.as(EnumDeclSyntax.self) {
					addBuilderTypes(in: nested, beneath: path, extendedTypeName: extendedTypeName)
				} else if let structure = member.decl.as(StructDeclSyntax.self), structure.name.text == BuilderType.name {
					builderTypes["\(path).\(BuilderType.name)"] = BuilderType(extendedTypeName: extendedTypeName, members: structure.memberBlock.members.compactMap { member in
						guard let binding = member.decl.as(VariableDeclSyntax.self)?.bindings.first,
						      let type = binding.typeAnnotation?.type,
						      let function = type.as(FunctionTypeSyntax.self) ?? type.as(AttributedTypeSyntax.self)?.baseType.as(FunctionTypeSyntax.self)
						else { return nil }
						return BuilderType.Member(label: binding.pattern.trimmedDescription, parameterCount: function.parameters.count, returnType: function.returnClause.type.trimmedDescription)
					})
				}
			}
		}
	}

	/// Writes the call of a public mock's `__safeDI_mock` whose builders each tell the place they are called for. A loop's
	/// builder types name one another, so each is made by a local function, called when a builder beneath it is.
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
				if let builder = expression(ofBuilderType: parameter.type.trimmedDescription, spelledBeneath: nil, builtType: nil, place: "\"\(parameter.label)\"") {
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

		private let builderTypes: [String: BuilderType]
		private let samples: Samples
		private var functionNamesByType = [String: String]()
		private var functions = [String]()

		/// A value of the builder type `type`, `Path.__safeDI_Builder<T>`, whose places begin with `place`, an expression of a
		/// string, or `nil` when the generated code declares no such type.
		private mutating func expression(ofBuilderType type: String, spelledBeneath extendedTypeName: String?, builtType: String?, place: String) -> String? {
			guard let argumentStart = type.firstIndex(of: "<"), type.hasSuffix(">") else { return nil }
			let spelledName = String(type[..<argumentStart])
			let name = extendedTypeName.map { "\($0).\(spelledName)" } ?? spelledName
			let builtType = builtType ?? String(type[type.index(after: argumentStart)...].dropLast())
			guard let functionName = functionNamesByType[name] ?? writtenFunctionName(forBuilderTypeNamed: name, builtType: builtType) else { return nil }
			return "\(functionName)(\(place))"
		}

		/// The name of the function this writes for the builder type `name`, or `nil` when the generated code declares no such type.
		private mutating func writtenFunctionName(forBuilderTypeNamed name: String, builtType: String) -> String? {
			guard let builderType = builderTypes[name] else { return nil }
			let functionName = "builder\(functionNamesByType.count)"
			functionNamesByType[name] = functionName
			var arguments = [String]()
			for member in builderType.members {
				let place = "place + \" > \(member.label)\""
				let built: String
				if member.returnType == BuilderType.builtTypePlaceholder {
					guard let value = samples.builtValue(ofTypeNamed: builtType, place: place, parameterCount: member.parameterCount) else { return nil }
					built = value
				} else {
					guard let value = expression(ofBuilderType: member.returnType, spelledBeneath: builderType.extendedTypeName, builtType: builtType, place: place) else { return nil }
					built = Samples.closure(takingUnused: member.parameterCount, returning: value)
				}
				arguments.append("\(member.label): \(built)")
			}
			functions.append("@Sendable func \(functionName)(_ place: String) -> \(name)<\(builtType)> { .init(\(arguments.joined(separator: ", "))) }")
			return functionName
		}
	}

	/// Writes the values probes pass to generated code.
	private struct Samples {
		init(source: GraphFuzzerLoopMatrixSource, typeNamePrefix: String) {
			self.typeNamePrefix = typeNamePrefix
			propertiesByTypeName = Dictionary(uniqueKeysWithValues: source.types.map { ($0.name, $0.properties) })
			fulfillingTypeNames = source.fulfillingTypeNames
			supportingTypeNames = Set(source.supportingDeclarations.map(\.name))
		}

		let typeNamePrefix: String

		/// A value of `type`, whose objects are samples named `name`, or `nil` when there is none, as for `SafeDIOverrides`.
		/// An optional gets a value too.
		func expression(of type: TypeSyntax, named name: String) -> String? {
			expression(of: type, naming: { "differentialValueSample(\($0), named: \"\(name)\")" }, visiting: [])
		}

		/// A value of the property a type forwards, which may name a declaration the type nests.
		func expression(ofForwarded property: Property, in type: InstantiableType) -> String? {
			if property.isCalledClosure {
				expression(of: self.type("() -> Mark"), named: property.label)
			} else if type.nestedDeclaration != nil {
				"\(typeNamePrefix)\(type.name).\(supportingTypeNames.contains(property.type) ? typeNamePrefix : "")\(property.type)()"
			} else {
				expression(of: self.type(property.type), named: property.label)
			}
		}

		/// A closure that takes `parameterCount` arguments it doesn't read and returns `value`.
		static func closure(takingUnused parameterCount: Int, returning value: String) -> String {
			"{ \(parameterCount == 0 ? "" : Array(repeating: "_", count: parameterCount).joined(separator: ", ") + " in ")\(value) }"
		}

		/// A builder of a type `GraphFuzzerLoopMatrixSource.builtTypeNames` names, whose value tells `place` and the
		/// arguments the builder was called with, or `nil` for another type.
		func builtValue(ofTypeNamed prefixedName: String, place: String, parameterCount: Int) -> String? {
			guard GraphFuzzerLoopMatrixSource.builtTypeNames.contains(bareName(of: prefixedName)), supportingTypeNames.contains(bareName(of: prefixedName)) else { return nil }
			let handed = (0..<parameterCount).map { "$\($0)" }
			return "{ \(prefixedName)(place: \(place), handed: [\(handed.joined(separator: ", "))]) }"
		}

		func type(_ text: String) -> TypeSyntax {
			var parser = Parser(text)
			return TypeSyntax.parse(from: &parser)
		}

		private let propertiesByTypeName: [String: [Property]]
		private let fulfillingTypeNames: [String: String]
		private let supportingTypeNames: Set<String>

		/// - Parameters:
		///   - naming: Marks an object the sample holds, or `nil` for what another sample holds, which the describer never
		///     shows: a wrapper there builds nothing.
		///   - visiting: The types being built around this one. A type that takes itself by value, through a type that reads
		///     it, has no sample.
		private func expression(of type: TypeSyntax, naming: ((String) -> String)?, visiting: Set<String>) -> String? {
			if let optional = type.as(OptionalTypeSyntax.self) {
				return naming == nil ? "nil" : expression(of: optional.wrappedType, naming: naming, visiting: visiting)
			} else if let attributed = type.as(AttributedTypeSyntax.self) {
				let isAutoclosure = attributed.attributes.contains { $0.trimmedDescription == "@autoclosure" }
				return isAutoclosure
					? attributed.baseType.as(FunctionTypeSyntax.self).flatMap { expression(of: $0.returnClause.type, naming: naming, visiting: visiting) }
					: expression(of: attributed.baseType, naming: naming, visiting: visiting)
			} else if let existential = type.as(SomeOrAnyTypeSyntax.self) {
				return expression(of: existential.constraint, naming: naming, visiting: visiting)
			} else if let tuple = type.as(TupleTypeSyntax.self), tuple.elements.count == 1, let element = tuple.elements.first {
				return expression(of: element.type, naming: naming, visiting: visiting)
			} else if let function = type.as(FunctionTypeSyntax.self) {
				let returnType = function.returnClause.type.trimmedDescription
				let returned = returnType == "Void" || returnType == "()" ? "()" : expression(of: function.returnClause.type, naming: naming, visiting: visiting)
				return returned.map { Self.closure(takingUnused: function.parameters.count, returning: $0) }
			} else if let member = type.as(MemberTypeSyntax.self) {
				return expression(ofTypeNamed: member.name.text, genericArguments: member.genericArgumentClause, naming: naming, visiting: visiting)
			} else if let identifier = type.as(IdentifierTypeSyntax.self) {
				return expression(ofTypeNamed: identifier.name.text, genericArguments: identifier.genericArgumentClause, naming: naming, visiting: visiting)
			} else {
				return nil
			}
		}

		private func expression(ofTypeNamed prefixedName: String, genericArguments: GenericArgumentClauseSyntax?, naming: ((String) -> String)?, visiting: Set<String>) -> String? {
			if bareName(of: prefixedName) == "Box", propertiesByTypeName["Box"] != nil {
				let built = "\(typeNamePrefix)Box<Int>()"
				return naming.map { $0(built) } ?? built
			} else if let genericArguments {
				return wrapperExpression(named: prefixedName, genericArguments: genericArguments.arguments.compactMap { argument in
					switch argument.argument {
					case let .type(type):
						type
					default:
						nil
					}
				}, naming: naming, visiting: visiting)
			}
			let name = bareName(of: prefixedName)
			let built: String
			if let fulfillingTypeName = fulfillingTypeNames[name] {
				return expression(ofTypeNamed: typeNamePrefix + fulfillingTypeName, genericArguments: nil, naming: naming, visiting: visiting)
			} else if name == "Handler" || name == "SendableHandler", supportingTypeNames.contains(name) {
				return expression(of: type("() -> Mark"), naming: naming, visiting: visiting)
			} else if let properties = propertiesByTypeName[name] {
				guard !visiting.contains(name) else { return nil }
				var arguments = [String]()
				for property in properties {
					guard let value = expression(of: type(property.type), naming: nil, visiting: visiting.union([name])) else { return nil }
					arguments.append("\(property.label): \(value)")
				}
				built = "\(typeNamePrefix)\(name)(\(arguments.joined(separator: ", ")))"
			} else if supportingTypeNames.contains(name), name.hasPrefix("Any") {
				guard let value = expression(ofTypeNamed: typeNamePrefix + name.dropFirst("Any".count), genericArguments: nil, naming: nil, visiting: visiting) else { return nil }
				built = "\(typeNamePrefix)\(name)(\(value))"
			} else if supportingTypeNames.contains(name) {
				built = "\(typeNamePrefix)\(name)()"
			} else {
				return nil
			}
			return naming.map { $0(built) } ?? built
		}

		/// The name the graph gives the type `name` names, with the seed's prefix as generated code has it, or without.
		private func bareName(of name: String) -> String {
			name.hasPrefix(typeNamePrefix) ? String(name.dropFirst(typeNamePrefix.count)) : name
		}

		/// An instantiator or a lazily instantiated value that builds a sample of what it names.
		private func wrapperExpression(named name: String, genericArguments: [TypeSyntax], naming: ((String) -> String)?, visiting: Set<String>) -> String? {
			guard let builtType = genericArguments.last else { return nil }
			let takesForwardedValue = genericArguments.count == 2
				? genericArguments[0].trimmedDescription != "()"
				: name.hasSuffix("Instantiator") && propertiesByTypeName[bareName(of: builtType.trimmedDescription)]?.contains { $0.attribute == "@Forwarded" } == true
			let built = naming == nil ? "differentialValueUnreachableSample()" : expression(of: builtType, naming: naming, visiting: visiting)
			return built.map { "\(name) { \(takesForwardedValue ? "_ in " : "")\($0) }" }
		}
	}
}
