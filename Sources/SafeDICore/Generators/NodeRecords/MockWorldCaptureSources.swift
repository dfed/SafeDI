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

/// What the `Sendable` capture check reads of a world (`DeclarationsAnsweringReads`): its declarations, variants, calls
/// and reads, by the world's IDs.
protocol SendableCaptureSources {
	var rootDeclaration: DeclarationID { get }
	var rootVariant: VariantID { get }
	var variantCount: Int { get }
	func edgeFacts(from declaration: DeclarationID) -> ArraySlice<TypeFactsEdge>
	func reads(of declaration: DeclarationID) -> ArraySlice<ReadID>
	func read(_ read: ReadID) -> Read
	func text(ofLabel label: WorldLabelID) -> String
	func declaration(of variant: VariantID) -> DeclarationID
	func calls(of variant: VariantID) -> ArraySlice<VariantID>
	func sources(ofCall edgeIndex: Int, of variant: VariantID) -> ArraySlice<AnswerSource>
	func scope(of declaration: DeclarationID) -> ConstructionScope
	func property(of declaration: DeclarationID) -> Property?
	func kind(of declaration: DeclarationID) -> TypeFactsKind
}

extension DeclarationsAnsweringReads {
	/// A world of node records, read as it is (`NodeRecordSources`).
	struct WholeWorld<World: NodeRecordSources>: SendableCaptureSources {
		let world: World

		var rootDeclaration: DeclarationID {
			world.rootDeclaration
		}

		var rootVariant: VariantID {
			world.rootVariant
		}

		var variantCount: Int {
			world.variantCount
		}

		func edgeFacts(from declaration: DeclarationID) -> ArraySlice<TypeFactsEdge> {
			world.edgeFacts(from: declaration)
		}

		func reads(of declaration: DeclarationID) -> ArraySlice<ReadID> {
			world.reads(of: declaration)
		}

		func read(_ read: ReadID) -> Read {
			world.read(read)
		}

		func text(ofLabel label: WorldLabelID) -> String {
			world.text(ofLabel: label)
		}

		func declaration(of variant: VariantID) -> DeclarationID {
			world.declaration(of: variant)
		}

		func calls(of variant: VariantID) -> ArraySlice<VariantID> {
			world.calls(of: variant)
		}

		func sources(ofCall edgeIndex: Int, of variant: VariantID) -> ArraySlice<AnswerSource> {
			world.sources(ofCall: edgeIndex, of: variant)
		}

		func scope(of declaration: DeclarationID) -> ConstructionScope {
			world.scope(of: declaration)
		}

		func property(of declaration: DeclarationID) -> Property? {
			world.property(of: declaration)
		}

		func kind(of declaration: DeclarationID) -> TypeFactsKind {
			world.kind(of: declaration)
		}
	}
}

/// One mock world of the mock worlds' pre-pass as the `Sendable` capture check reads it, over its top graph and the
/// variants of the mock worlds' shared graph its calls reach (`MockWorldsSharedGraph`), with no graph of the world built
/// whole. A call of a frontier lands on the shared variant the frontier's call is (`MockWorldsSharedGraph.FrontierCall`),
/// so a walk from the root meets the variants the world built whole holds, each variant's calls in edge order, as the
/// world's walk meets them.
///
/// The top graph keeps its own IDs. A shared variant the world reaches, and a shared declaration such a variant is of,
/// binds an answer for, or builds as a child, takes the next ID after the top graph's, in the order the world's calls
/// first reach it; a shared read is the top graph's count of reads past its own ID; a shared label takes the top graph's
/// ID of its text where the top graph has it, and else the top graph's count of labels past its own, so that one label is
/// one ID across both graphs, as the walk's fold of receive types keys it.
///
/// Made for one world's check, on the task that runs it, and dropped with it: it holds the shared variants and
/// declarations the world reaches, their calls, sources, reads and edges, by the world's IDs.
struct MockWorldCaptureSources: SendableCaptureSources {
	init(world: MockWorldsSharedGraph.World, shared: TypeFactsGraph) {
		let top = world.topGraph
		self.top = top
		self.shared = shared
		let topDeclarationCount = Int32(top.declarationCount)
		let topVariantCount = Int32(top.variantCount)
		let topReadCount = Int32(top.readTable.count)
		let topLabelCount = Int32(top.labelTexts.count)

		// The shared variant each call of a frontier lands on, by its caller and edge.
		var sharedVariantByCall = [Int64: Int32]()
		for call in world.frontierCalls {
			sharedVariantByCall[Int64(call.caller) << 32 | Int64(call.edgeIndex)] = call.sharedVariant
		}
		// The shared variants the world's calls reach, numbered in the order the calls first reach them.
		var sharedVariants = [Int32]()
		var idBySharedVariant = [Int32: VariantID]()
		var pending = Array(world.frontierCalls.map(\.sharedVariant).reversed())
		while let variant = pending.popLast() {
			guard idBySharedVariant[variant] == nil else { continue }
			idBySharedVariant[variant] = topVariantCount + Int32(sharedVariants.count)
			sharedVariants.append(variant)
			pending += shared.calls(of: variant).reversed()
		}
		sharedVariantsReached = sharedVariants.count
		// The shared declarations the walk can ask of, by their IDs here: first those of the variants reached and those
		// their calls bind an answer for, whose edges, reads and calls are read; then the children those build.
		var sharedDeclarations = [DeclarationID]()
		var idBySharedDeclaration = [DeclarationID: DeclarationID]()
		func id(ofSharedDeclaration declaration: DeclarationID) -> DeclarationID {
			if let id = idBySharedDeclaration[declaration] {
				return id
			} else {
				let id = topDeclarationCount + Int32(sharedDeclarations.count)
				idBySharedDeclaration[declaration] = id
				sharedDeclarations.append(declaration)
				return id
			}
		}
		var calls = [[VariantID]]()
		var sources = [[[AnswerSource]]]()
		var variantDeclarations = [DeclarationID]()
		for variant in sharedVariants {
			variantDeclarations.append(id(ofSharedDeclaration: shared.declaration(of: variant)))
			let callees = shared.calls(of: variant)
			calls.append(callees.compactMap { idBySharedVariant[$0] })
			sources.append(callees.indices.map { index in
				shared.sources(ofCall: index - callees.startIndex, of: variant).map { source in
					switch source.kind {
					case .bound:
						AnswerSource.bound(id(ofSharedDeclaration: source.payload), answer: source.answer)
					case .none, .passedThrough:
						source
					}
				}
			})
		}
		var edgeFacts = [[TypeFactsEdge]]()
		var reads = [[ReadID]]()
		var labelIDBySharedLabel = [WorldLabelID: WorldLabelID]()
		let topLabelIDByText = Dictionary(top.labelTexts.enumerated().map { ($1, WorldLabelID($0)) }, uniquingKeysWith: { first, _ in first })
		let declarationsRead = sharedDeclarations.count
		for index in 0..<declarationsRead {
			let declaration = sharedDeclarations[index]
			edgeFacts.append(shared.edgeFacts(from: declaration).map { edge in
				TypeFactsEdge(
					child: id(ofSharedDeclaration: edge.child),
					buildPosition: edge.buildPosition,
					loop: edge.loop,
					opens: edge.opens,
					isFill: edge.isFill,
					bindingsBefore: edge.bindingsBefore,
					isCallEdge: edge.isCallEdge,
				)
			})
			reads.append(shared.reads(of: declaration).map { read in
				let label = shared.read(read).label
				if label >= 0, labelIDBySharedLabel[label] == nil {
					labelIDBySharedLabel[label] = topLabelIDByText[shared.text(ofLabel: label)] ?? topLabelCount + label
				}
				return topReadCount + read
			})
		}
		self.topVariantCount = topVariantCount
		self.topReadCount = topReadCount
		self.topLabelCount = topLabelCount
		self.sharedVariants = sharedVariants
		self.sharedDeclarations = sharedDeclarations
		sharedVariantDeclarations = variantDeclarations
		sharedCalls = calls
		sharedSources = sources
		sharedEdgeFacts = edgeFacts
		sharedReads = reads
		self.labelIDBySharedLabel = labelIDBySharedLabel
		// Each top variant's calls, a call of a frontier landing on the shared variant it is.
		topCalls = (0..<top.variantCount).map { variant in
			top.calls(of: VariantID(variant)).enumerated().map { edgeIndex, callee in
				sharedVariantByCall[Int64(variant) << 32 | Int64(edgeIndex)].flatMap { idBySharedVariant[$0] } ?? callee
			}
		}
	}

	/// How many shared variants the world's calls reach, which the check counts as work.
	let sharedVariantsReached: Int

	var rootDeclaration: DeclarationID {
		top.rootDeclaration
	}

	var rootVariant: VariantID {
		top.rootVariant
	}

	var variantCount: Int {
		Int(topVariantCount) + sharedVariants.count
	}

	func edgeFacts(from declaration: DeclarationID) -> ArraySlice<TypeFactsEdge> {
		sharedIndex(of: declaration).map { sharedEdgeFacts[$0][...] } ?? top.edgeFacts(from: declaration)
	}

	func reads(of declaration: DeclarationID) -> ArraySlice<ReadID> {
		sharedIndex(of: declaration).map { sharedReads[$0][...] } ?? top.reads(of: declaration)
	}

	func read(_ read: ReadID) -> Read {
		guard read >= topReadCount else { return top.read(read) }
		let sharedRead = shared.read(read - topReadCount)
		return sharedRead.label >= 0 ? Read(sharedRead.channel, label: labelIDBySharedLabel[sharedRead.label] ?? topLabelCount + sharedRead.label) : sharedRead
	}

	func text(ofLabel label: WorldLabelID) -> String {
		label < topLabelCount ? top.text(ofLabel: label) : shared.text(ofLabel: label - topLabelCount)
	}

	func declaration(of variant: VariantID) -> DeclarationID {
		variant < topVariantCount ? top.declaration(of: variant) : sharedVariantDeclarations[Int(variant - topVariantCount)]
	}

	func calls(of variant: VariantID) -> ArraySlice<VariantID> {
		variant < topVariantCount ? topCalls[Int(variant)][...] : sharedCalls[Int(variant - topVariantCount)][...]
	}

	func sources(ofCall edgeIndex: Int, of variant: VariantID) -> ArraySlice<AnswerSource> {
		variant < topVariantCount ? top.sources(ofCall: edgeIndex, of: variant) : sharedSources[Int(variant - topVariantCount)][edgeIndex][...]
	}

	func scope(of declaration: DeclarationID) -> ConstructionScope {
		sharedIndex(of: declaration).map { shared.scope(of: sharedDeclarations[$0]) } ?? top.scope(of: declaration)
	}

	func property(of declaration: DeclarationID) -> Property? {
		sharedIndex(of: declaration).map { shared.property(of: sharedDeclarations[$0]) } ?? top.property(of: declaration)
	}

	func kind(of declaration: DeclarationID) -> TypeFactsKind {
		sharedIndex(of: declaration).map { shared.kind(of: sharedDeclarations[$0]) } ?? top.kind(of: declaration)
	}

	private let top: TypeFactsGraph
	private let shared: TypeFactsGraph
	private let topVariantCount: Int32
	private let topReadCount: Int32
	private let topLabelCount: Int32
	/// The shared variants reached, by their IDs here less the top graph's count of variants, and their declarations,
	/// calls and sources by the IDs here.
	private let sharedVariants: [Int32]
	private let sharedVariantDeclarations: [DeclarationID]
	private let sharedCalls: [[VariantID]]
	private let sharedSources: [[[AnswerSource]]]
	/// The shared declarations the walk can ask of, by their IDs here less the top graph's count of declarations, and the
	/// edges and reads of those whose variants are reached or whose answers are bound, by the IDs here; empty for a child
	/// whose own edges and reads no walk reads.
	private let sharedDeclarations: [DeclarationID]
	private let sharedEdgeFacts: [[TypeFactsEdge]]
	private let sharedReads: [[ReadID]]
	private let labelIDBySharedLabel: [WorldLabelID: WorldLabelID]
	private let topCalls: [[VariantID]]

	/// The position among `sharedDeclarations` of the declaration whose ID here is `declaration`, or `nil` for a top one.
	private func sharedIndex(of declaration: DeclarationID) -> Int? {
		let index = Int(declaration) - top.declarationCount
		return index >= 0 ? index : nil
	}
}

/// Whether each declaration of the mock worlds' shared graph opens a `@Sendable` function, itself or beneath it, which
/// the capture check of a mock world reads at its frontier (`DeclarationsAnsweringReads`) rather than scanning the
/// shared declarations again for each world. Built once per module, with the pre-pass (`MockWorldsSharing`), and held as
/// long as it: a bit per shared declaration.
struct MockWorldsCaptureColumn: Sendable {
	init(shared: TypeFactsGraph) {
		let graph = shared.graph
		// Each component's number is lower than that of every other component that reaches it, and on this acyclic graph
		// each node is a component of its own, so in the order of their components a node is judged after every node it
		// builds.
		var opens = [Bool](repeating: false, count: graph.nodes.count)
		for node in graph.nodes.indices.sorted(by: { graph.componentByNode[$0] < graph.componentByNode[$1] }) {
			let opensAtOrBeneath = shared.edgeFacts(from: DeclarationID(node)).contains { edge in
				DeclarationsAnsweringReads.opensSendableFunction(edge) || opens[Int(edge.child)]
			}
			opens[node] = opensAtOrBeneath
		}
		opensByDeclaration = opens
		GenerationWork.record(graph.nodes.count, by: .findingMockSendableCapture)
	}

	/// Whether the shared declaration `declaration`, or one it builds beneath it, opens a `@Sendable` function.
	func opensSendableFunction(atOrBeneath declaration: Int32) -> Bool {
		opensByDeclaration[Int(declaration)]
	}

	private let opensByDeclaration: [Bool]
}
