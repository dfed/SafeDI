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

/// The draw of a public mock that takes a value and hands it to readers in every round of a dependency loop. `Screen`
/// (`generateMock: .public`) builds `Ring1`, which builds the next ring, up to the last of one to three, whose builder makes
/// `Screen` or one of the rings again. Each of them builds a reader of `mark: Mark?`, only if available, by itself, inside a
/// `Panel`, or through a builder. In most graphs one of the rings receives `mark: Instantiator<Mark>`. In half the graphs one
/// of the rings has an internal mock of its own, which changes nothing of `Screen`'s.
///
/// The probes walk three rounds of the loop and read, for each reader in turn, whether it holds the `Mark` that the test
/// passes to `Screen.mock()` (`1`) or none (`0`). A ring that receives the builder hides the value from its own reader and
/// from those beneath it. In a later round the type that the loop makes again, beneath that ring, reads none either, but the
/// rings between it and the receiver read the value once more. SafeDI 2.4.6 reads the same in every graph drawn.
///
/// What each round is judged by, the first included: where no ring receives the builder, an app that builds `mark` above
/// `Screen` holds the same tree, and its readers hold the value in every round. Where one does, no app can hold the tree, since
/// `mark` would stand on one way as a value and beneath it as a builder. There a reader takes the nearest `mark` above it, as
/// everywhere, and a builder isn’t the value, so the receiver’s reader and those beneath it read none from the first round on.
///
/// In some graphs that make `Ring1` again, `Screen` and the last ring both build it through `nextBuilder: Instantiator<Ring1>`
/// (`entersThroughClosingProperty`). `Ring1`'s reader then reads the value in every round, as in the first.
///
/// In some graphs the loop's builders have keywords for labels, `Type` and `default` (`labelsBuildersWithKeywords`), which the
/// mock's code has to escape in some places and may not in others.
///
/// Every type's name starts with `P<seed>_`, so that the comparator compiles many seeds' graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// Cells not drawn, each with its reason:
/// - Declaration order: each type's order is drawn as written or reversed (`isReversed`), not every permutation.
/// - A module boundary, and a value that a type of the loop requires or builds itself: `GraphFuzzerPublicMockCallInLoopDraw`
///   draws both.
/// - A second public mock on a ring, and a loop that makes `Screen` again where a ring between `Ring1` and the last one
///   receives the builder: their readers differ from 2.4.6's. No app can hold either tree with the value above the builder,
///   since SafeDI refuses to hide it, so nothing says which reading is right.
/// - `Screen` as the receiver of the builder: its mock then has no way to take the value.
/// - A `SendableInstantiator` in the loop: `SafeDIToolMockValueOfSeveralFormsReleasedValueTests` holds it.
/// - Two parents of a ring outside the loop: `SafeDIToolPublicMockLoopEnteredTwiceTests` enters a loop at two of its types.
/// - The integrations apart: both write the mocks of a single module alike.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerPublicMockValueInLoopDraw {
	/// "MarkLoop" in ASCII.
	static let randomSeedMask: UInt64 = 0x4D61726B4C6F6F70

	/// How a type of the loop holds its reader.
	enum ReaderEdge: CaseIterable, Equatable {
		case value
		case inPanel
		case builder
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How each type of the loop holds its reader: `Screen`, `Ring1` and so on.
		let readerEdges: [ReaderEdge]
		/// Whether each type but the last holds the next through a builder.
		let buildsNextThroughBuilder: [Bool]
		/// The index of the type that the last one's builder makes again; `Screen` is 0.
		let closesAt: Int
		/// The index of the ring that receives `mark: Instantiator<Mark>`, if one does.
		let receivesBuilder: Int?
		/// The index of the ring with an internal mock of its own, if one has it.
		let hasInternalMock: Int?
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool
		/// Whether `Screen` builds `Ring1` through the property by which the last ring makes it again.
		let entersThroughClosingProperty: Bool
		/// Whether the labels of the loop's builders are keywords.
		let labelsBuildersWithKeywords: Bool

		var typePrefix: String {
			"P\(seed)_"
		}

		/// Whether a round after the first reads other than it would if the builder's receiver hid nothing.
		var laterRoundsHideTheValue: Bool {
			!entersThroughClosingProperty && receivesBuilder.map { closesAt <= $0 } ?? false
		}

		func typeName(_ index: Int) -> String {
			typePrefix + (index == 0 ? "Screen" : "Ring\(index)")
		}

		/// The label of the last type's builder.
		var closingLabel: String {
			if entersThroughClosingProperty {
				nextBuilderLabel
			} else {
				labelsBuildersWithKeywords ? "`default`" : "againBuilder"
			}
		}

		/// The label of the builder by which a type holds the next one.
		var nextBuilderLabel: String {
			labelsBuildersWithKeywords ? "`Type`" : "nextBuilder"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let last = random.integer(in: 1...3)
		let closesAt = random.integer(in: 0...last)
		let receivesBuilder = random.percentChance(80) ? random.integer(in: 1...last) : nil
		// The doc comment's cell that is not drawn: that loop makes `Ring1` again instead.
		let isLeftOut = closesAt == 0 && receivesBuilder.map { $0 > 1 && $0 < last } == true
		let readerEdges = (0...last).map { _ in random.element(of: ReaderEdge.allCases) }
		var buildsNextThroughBuilder = (0..<last).map { _ in random.percentChance(30) }
		let hasInternalMock = random.percentChance(50) ? random.integer(in: 1...last) : nil
		let isReversed = random.percentChance(50)
		// Rolled after the rest, so that a graph without it is drawn as before the roll came.
		let entersThroughClosingProperty = random.percentChance(50) && (isLeftOut ? 1 : closesAt) == 1
		if entersThroughClosingProperty {
			buildsNextThroughBuilder[0] = true
		}
		let labelsBuildersWithKeywords = random.percentChance(40)
		return Draw(
			seed: seed,
			readerEdges: readerEdges,
			buildsNextThroughBuilder: buildsNextThroughBuilder,
			closesAt: isLeftOut ? 1 : closesAt,
			receivesBuilder: receivesBuilder,
			hasInternalMock: hasInternalMock,
			isReversed: isReversed,
			entersThroughClosingProperty: entersThroughClosingProperty,
			labelsBuildersWithKeywords: labelsBuildersWithKeywords,
		)
	}

	/// The only module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", _ properties: [(attribute: String, label: String, type: String)]) -> String {
			let properties = draw.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(name): Instantiable, @unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		let loop = draw.readerEdges.enumerated().map { index, readerEdge in
			var properties = [(attribute: String, label: String, type: String)]()
			if draw.receivesBuilder == index {
				properties.append(("@Received", "mark", "Instantiator<\(prefix)Mark>"))
			}
			switch readerEdge {
			case .value:
				properties.append(("@Instantiated", "reader", "\(prefix)Reader"))
			case .inPanel:
				properties.append(("@Instantiated", "panel", "\(prefix)Panel"))
			case .builder:
				properties.append(("@Instantiated", "readerBuilder", "Instantiator<\(prefix)Reader>"))
			}
			if index == draw.buildsNextThroughBuilder.count {
				properties.append(("@Instantiated", draw.closingLabel, "Instantiator<\(draw.typeName(draw.closesAt))>"))
			} else if draw.buildsNextThroughBuilder[index] {
				properties.append(("@Instantiated", draw.nextBuilderLabel, "Instantiator<\(draw.typeName(index + 1))>"))
			} else {
				properties.append(("@Instantiated", "next", draw.typeName(index + 1)))
			}
			let attribute = if index == 0 {
				"@Instantiable(generateMock: .public)"
			} else if draw.hasInternalMock == index {
				"@Instantiable(generateMock: true)"
			} else {
				"@Instantiable"
			}
			return type(draw.typeName(index), attribute: attribute, properties)
		}
		let read = [
			type("\(prefix)Panel", [("@Instantiated", "reader", "\(prefix)Reader")]),
			type("\(prefix)Reader", [("@Received(onlyIfAvailable: true)", "mark", "\(prefix)Mark?")]),
			type("\(prefix)Mark", []),
		]
		return [
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + (loop + read).joined(separator: "\n")]),
		]
	}

	/// Which readers hold the passed value in each of `roundCount` rounds: a word per round, a digit per reader.
	static func expectedReads(of draw: Draw, roundCount: Int) -> String {
		(0..<roundCount).map { round in
			let first = round == 0 ? 0 : draw.closesAt
			return (first..<draw.readerEdges.count).map { index in
				guard let receivesBuilder = draw.receivesBuilder else { return "1" }
				let isHidden = index >= receivesBuilder
				let isMadeBeneathTheReceiver = round > 0 && !draw.entersThroughClosingProperty && (index == draw.closesAt || draw.closesAt > receivesBuilder)
				return isHidden || isMadeBeneathTheReceiver ? "0" : "1"
			}.joined()
		}.joined(separator: " ")
	}

	/// The probes of `draw`'s graph: one passes the value, one passes nothing.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		let roundCount = 3
		var statements = [String]()
		var words = [String]()
		for round in 0..<roundCount {
			var read = [String]()
			for index in (round == 0 ? 0 : draw.closesAt)..<draw.readerEdges.count {
				let place = "place\(round)_\(index)"
				if round > 0, index == draw.closesAt {
					statements.append("let \(place) = place\(round - 1)_\(draw.readerEdges.count - 1).\(draw.closingLabel).instantiate()")
				} else if index > 0 {
					statements.append("let \(place) = place\(round)_\(index - 1).\(draw.buildsNextThroughBuilder[index - 1] ? "\(draw.nextBuilderLabel).instantiate()" : "next")")
				}
				let reader = switch draw.readerEdges[index] {
				case .value: "reader"
				case .inPanel: "panel.reader"
				case .builder: "readerBuilder.instantiate()"
				}
				read.append("read(\(place).\(reader))")
			}
			statements.append("let word\(round): String = [\(read.joined(separator: ", "))].joined()")
			words.append("word\(round)")
		}
		func probe(_ name: String, arguments: String, expected: String) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			let setUp = [
				"let passed = \(prefix)Mark()",
				"func read(_ reader: \(prefix)Reader) -> String { reader.mark === passed ? \"1\" : reader.mark == nil ? \"0\" : \"other\" }",
				"let place0_0 = \(draw.typeName(0)).mock(\(arguments))",
			]
			return .init(
				name: name,
				expression: "{ () -> String in \((setUp + statements).joined(separator: "; ")); return [\(words.joined(separator: ", "))].joined(separator: \" \") }()",
				expected: expected,
			)
		}
		let expected = expectedReads(of: draw, roundCount: roundCount)
		// A mock that takes the label in two forms names the value's parameter after its type.
		let label = draw.receivesBuilder == nil ? "mark" : "mark_\(prefix)Mark"
		return [
			probe("passed", arguments: "\(label): passed", expected: expected),
			probe("nothing", arguments: "", expected: expected.replacingOccurrences(of: "1", with: "0")),
		]
	}

	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "value a public mock takes for a loop, seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}
}
