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
import SafeDICore
import Testing

/// The checks of step 0 of the per-type facts design: every place a tree's build walks against the world's graph
/// (`TypeFactsReport`), which the memo oracle hands every test and fuzzer graph.
///
/// 1. Each place maps to a node: the root to the graph's root, each other place to its parent's node's edge.
/// 2. Each place that does not close a cycle builds its node's instantiated edges, in order, then some of its fills, in
///    order; one that closes a cycle builds nothing and repeats a node of its path.
/// 3. A place's subtree reads of the context above it only what its node declares it reads (`readsFromAbove`).
/// 4. Places of one node whose declared reads are answered alike build children answered alike, in the same order: the
///    node and those answers are a variant.
/// 5. The first place of each node is on the node's first route.
/// 6. As 4, for a pair one of whose places closes a cycle, and so builds what the place it closes on builds.
/// 7. As 5, against a walk that stops where a place closes a cycle, as the tree does.
/// 8. As 2's second half, for a closing place inside a fill, which can close on the path of the filled seam.
/// 9. As 3, for a place whose subtree closes a cycle, which reads the cycle parameters it passes.
/// 10. Places the world's variants map to one variant (the root place to the root's, each other to the variant its parent's
///     variant calls at the edge the place is built for) answer their declared reads alike, but for what a parameter
///     carries: a read only if available (rule 1) compares only by the class of what the place passes, `nil`, a value, a
///     `LazilyInstantiated` or a `SendableLazilyInstantiated`, read from the place's own answer (`Place.answeredReads`,
///     what the tree's construction log records), never from the variant's key; and whether a wrapper is still being
///     built (rule 2) is left out. Two places of one variant that pass two classes are a finding: the key merged two
///     parameter types.
/// 41. Each read only if available a place's subtree makes of the context above it is answered none by the facts wherever
///     the tree passes it `nil` (`onlyIfAvailableComparisons(of:)`); a value the facts answer none is counted apart.
///
/// Findings are recorded as issues only where `SAFEDI_TYPE_FACTS_STRICT` is set, until every graph passes; a run that
/// sets `SAFEDI_TYPE_FACTS_LOG` to a file appends a line per tree to it, with each check's count of findings and its
/// first finding, for a sweep.
enum TypeFactsChecks {
	static func check(_ report: TypeFactsReport) {
		let result = findings(of: report)
		let environment = ProcessInfo.processInfo.environment
		if environment["SAFEDI_TYPE_FACTS_STRICT"] != nil {
			for (check, findings) in result.findingsByCheck.sorted(by: { $0.key < $1.key }) {
				for finding in findings.prefix(3) {
					Issue.record(Comment(rawValue: "Type facts check \(check), root \(report.root): \(finding)"))
				}
			}
			for finding in result.check10OwedUncovered.prefix(3) {
				Issue.record(Comment(rawValue: "Type facts check 10, root \(report.root): \(finding)"))
			}
		}
		if let path = environment["SAFEDI_TYPE_FACTS_LOG"], !path.isEmpty {
			append(result.line, toFileAt: path)
		}
		ParameterTally.shared.add(result, root: report.root)
	}

	/// What check 35 found in every world this process observed, each function and variant counted once however many
	/// times the oracle built its root: the graph fuzzer's long run prints it in its report (`parameter-facts`).
	final class ParameterTally: Sendable {
		static let shared = ParameterTally()

		struct Counts: Equatable {
			/// Functions whose parameter the facts drop because every call passes `nil` for it, and the roots that hold one.
			var droppedParameterFunctions = 0
			var droppedParameterRoots = 0
			/// The facts' parameters the tree captures instead, by the calls into their variant: none, one, two or more.
			var capturedParametersByCalls = [0, 0, 0]
		}

		var counts: Counts {
			lock.withLock {
				Counts(
					droppedParameterFunctions: droppedParameterFunctions.count,
					droppedParameterRoots: Set(droppedParameterFunctions.map { $0.prefix { $0 != "|" } }).count,
					capturedParametersByCalls: capturedParametersByVariant.values.reduce(into: [0, 0, 0]) { $0[min($1.calls, 2)] += $1.count },
				)
			}
		}

		func add(_ result: Result, root: String) {
			guard !result.check35DroppedParameterFunctions.isEmpty || !result.check35CapturedParameterVariants.isEmpty else { return }
			lock.withLock {
				for function in result.check35DroppedParameterFunctions {
					droppedParameterFunctions.insert("\(root)|\(function)")
				}
				for captured in result.check35CapturedParameterVariants {
					capturedParametersByVariant["\(root)|\(captured.variant)"] = (captured.calls, captured.count)
				}
			}
		}

		private let lock = NSLock()
		nonisolated(unsafe) private var droppedParameterFunctions = Set<String>()
		nonisolated(unsafe) private var capturedParametersByVariant = [String: (calls: Int, count: Int)]()
	}

	struct Result {
		var findingsByCheck = [Int: [String]]()
		/// How many comparisons each column check made, so a check that never fires shows.
		var comparedByCheck = [Int: Int]()
		var variantCount = 0
		var worstNode = ""
		var worstNodeVariantCount = 0
		var factsVariantCount = 0
		/// Pairs of places of one variant that check 10 compared after setting aside a read one of them asks, answered none.
		var check10ExemptedPairs = 0
		/// Variants check 34 sets aside by shape: inside only by another variant's closing place, or a fill a fill's chain marks.
		var check34ExemptedVariants = 0
		/// Worlds whose fold of closing calls dropped a closing of a variant met again, which check 38 leaves out: the tree
		/// builds that node again where the shared variant is met, so no place of the variant says the mark. The records
		/// read no closing-call mark: a member met again so is built two ways, from the per-type plan.
		var check38RefusedWorlds = 0
		/// Check 38's variants of a twin group one of whose twins its own `Sendable` wrapper makes `@Sendable`.
		var check38ExemptedTwins = 0
		/// Only-if-available reads one place of a pair asks and passes `nil` or the declared form, which the other does not ask.
		var check10SilentNilReads = 0
		/// Estimates of where the variants join `nil` to a function other than 2.4.x's, which passes it to the function of the
		/// first place that passes anything: the declarations' reads, those where 2.4.x writes fewer functions for the read,
		/// and the places they hold.
		var nilOrderReads = 0
		var nilOrderFewerFunctions = 0
		var nilOrderPlaces = 0
		/// Check 10's findings by the fact a producer still owes that tells the two places apart (`owedFacts(answering:)`),
		/// a finding once per fact. Each fact's count goes to 0 when its producer lands; `unowed` stays 0.
		var check10OwedByFact = [String: Int]()
		/// Check 10's findings whose owed fact the node's `owedFacts` lacks, which `TypeFactsOwedFacts` must cover.
		var check10OwedUncovered = [String]()
		/// A proxy for rule 3's `@Sendable` gap: nodes two or more of whose reads by label are answered by a value at one
		/// place and by a `SendableLazilyInstantiated` at another. Wider than the gap: it does not ask whether the node is
		/// reached inside a `@Sendable` function, which the report does not say.
		var sendableGapProxyNodes = 0
		/// Places check 35 leaves out: a place closes on their function whose variant in the facts is another.
		var check35ClosedOnByAnotherVariant = 0
		/// The facts' parameters of the variants check 35 compared that the tree's function does not take, because it
		/// captures the value where it is nested, each variant counted at its first place; and the text they would add
		/// were each a parameter: its declaration in the signature and its argument at each call of the variant.
		var check35CapturedParameters = 0
		/// The variants those parameters are of, each with the calls into it and how many it has.
		var check35CapturedParameterVariants = [(variant: Int, calls: Int, count: Int)]()
		/// The functions whose every parameter the facts lack is one the facts drop, the rest being in the tree's order:
		/// a parameter that every call passes `nil` (approved difference 18).
		var check35DroppedParameterFunctions = [String]()
		var check35CapturedParameterBytes = 0
		var line = ""
		/// Check 41's reads whose label the tree passes `nil` in one form and a value in another at one place: rule 1's one
		/// answer per label cannot be both, and the comparison leaves them out.
		var check41PassesBoth = 0
		/// Check 41's reads the tree passes a value the facts answer none, which no finding counts (`valueAnsweredNone`).
		var check41ValueAnsweredNone = 0
		var check41FirstValueAnsweredNone: String?
	}

	static func findings(of report: TypeFactsReport) -> Result {
		var result = Result()
		func add(_ check: Int, _ finding: String) {
			result.findingsByCheck[check, default: []].append(finding)
		}
		let places = report.places
		var childrenByPlace = [[Int]](repeating: [], count: places.count)
		for (index, place) in places.enumerated() {
			if let parent = place.parent {
				childrenByPlace[parent].append(index)
			}
		}
		func nodeDescription(_ node: Int?) -> String {
			node.map { "\($0) \(report.nodes[$0].description)" } ?? "none"
		}
		func path(of index: Int) -> [Int] {
			var path = [index]
			var current = index
			while let parent = places[current].parent {
				path.append(parent)
				current = parent
			}
			return path.reversed()
		}
		/// The nearest place above a closing place whose node's cycle key is its node's: the place whose builder function a
		/// closing place calls.
		func closedOnPlace(of index: Int) -> Int? {
			guard let node = places[index].node else { return nil }
			return path(of: index).dropLast().last { places[$0].node.map { report.nodes[$0].cycleKey } == report.nodes[node].cycleKey }
		}
		// Check 1.
		if let root = places.first, root.node != 0 {
			add(1, "the root place maps to \(nodeDescription(root.node))")
		}
		for place in places where place.node == nil {
			add(1, "place \(place.declaration) maps to no node")
		}
		// Check 2.
		for (index, place) in places.enumerated() {
			guard let node = place.node else { continue }
			let children = childrenByPlace[index]
			if place.closesCycle {
				if !children.isEmpty {
					add(2, "closing place \(place.declaration) builds \(children.count) children")
				}
				if closedOnPlace(of: index) == nil {
					// Inside a fill, a place can close on the path of the seam whose hole the fill fills, which is no place of
					// this tree (check 8).
					let isInsideFill = path(of: index).contains { places[$0].isFill }
					add(isInsideFill ? 8 : 2, "closing place \(place.declaration) repeats no node of its path")
				}
				continue
			}
			let edges = report.nodes[node].edges
			let instantiatedEdgeCount = report.nodes[node].instantiatedEdgeCount
			let instantiatedChildren = children.filter { !places[$0].isFill }.map { places[$0].node }
			// An alias or a hole is a leaf of the graph that no place builds.
			let expected = edges.prefix(instantiatedEdgeCount).filter { !report.nodes[$0].isLeaf }.map { Optional($0) }
			if instantiatedChildren != Array(expected) {
				add(2, "place \(place.declaration) builds \(instantiatedChildren.map(nodeDescription)) where its node has \(expected.map(nodeDescription))")
			}
			var fillEdges = edges.dropFirst(instantiatedEdgeCount)[...]
			for fillChild in children where places[fillChild].isFill {
				guard let fillNode = places[fillChild].node, let position = fillEdges.firstIndex(of: fillNode) else {
					add(2, "place \(place.declaration) builds fill \(places[fillChild].declaration) that is not among its node's fill edges, in order")
					break
				}
				fillEdges = fillEdges[(position + 1)...]
			}
		}
		// Check 3, and 9 for a place whose subtree closes a cycle: what the closing place passes the function it calls, a
		// cycle parameter, is read from above it, and no declared read stands for cycle parameters yet.
		var subtreeClosesCycle = places.map(\.closesCycle)
		for index in places.indices.reversed() {
			if subtreeClosesCycle[index], let parent = places[index].parent {
				subtreeClosesCycle[parent] = true
			}
		}
		var declaredReadsByNode = [Int: Set<String>]()
		for (index, place) in places.enumerated() {
			guard let node = place.node else { continue }
			let declared = declaredReadsByNode[node] ?? declaredReads(of: report.nodes[node])
			declaredReadsByNode[node] = declared
			let undeclared = Set(place.reads).subtracting(declared).sorted()
			if !undeclared.isEmpty {
				add(subtreeClosesCycle[index] ? 9 : 3, "place \(index) \(place.declaration) reads \(undeclared) from above, which its node does not declare")
			}
		}
		// Check 4.
		var variantByKey = [String: Int]()
		var variantCountByNode = [Int: Int]()
		let variantByPlace = places.map { place in
			let key = "\(place.node.map(String.init) ?? "none")|\(place.answeredReads.joined(separator: "|"))"
			if let variant = variantByKey[key] {
				return variant
			}
			variantByKey[key] = variantByKey.count
			if let node = place.node {
				variantCountByNode[node, default: 0] += 1
			}
			return variantByKey.count - 1
		}
		var firstPlaceByVariant = [Int: Int]()
		for (index, place) in places.enumerated() {
			let variant = variantByPlace[index]
			guard let first = firstPlaceByVariant[variant] else {
				firstPlaceByVariant[variant] = index
				continue
			}
			// A closing place calls the builder function of the place it closes on, so it builds what that place builds.
			func builtChildren(of place: Int) -> [Int] {
				guard places[place].closesCycle else { return childrenByPlace[place] }
				return closedOnPlace(of: place).map { childrenByPlace[$0] } ?? []
			}
			let builtByPlace = builtChildren(of: index)
			let builtByFirst = builtChildren(of: first)
			let children = builtByPlace.map { variantByPlace[$0] }
			let firstChildren = builtByFirst.map { variantByPlace[$0] }
			if children != firstChildren {
				let differing = zip(builtByPlace, builtByFirst).first { variantByPlace[$0] != variantByPlace[$1] }
				let detail = differing.map { child, firstChild in
					"; child \(places[child].declaration) answers \(Set(places[child].answeredReads).symmetricDifference(places[firstChild].answeredReads).sorted()) otherwise, cycle reads \(places[child].cycleReads.count) and \(places[firstChild].cycleReads.count)"
				} ?? "; \(children.count) children against \(firstChildren.count)"
				// A pair with a closing place is told apart (check 6): its children are those of the place it closes on, built
				// in that place's context, which only cycle parameters carry to the call.
				add(place.closesCycle || places[first].closesCycle ? 6 : 4, "places \(first) and \(index) of \(nodeDescription(place.node)) are answered alike but build otherwise\(detail)")
			}
		}
		result.variantCount = variantByKey.count
		if let worst = variantCountByNode.max(by: { $0.value < $1.value || $0.value == $1.value && $0.key > $1.key }) {
			result.worstNode = report.nodes[worst.key].description
			result.worstNodeVariantCount = worst.value
		}
		// The kind every receive only if available of a label declares in a node's subtree, `nil` where two disagree or none does.
		var declaredKindsByNode = [Int: [String: String?]]()
		func declaredKind(of label: String, beneath root: Int) -> String? {
			if let kinds = declaredKindsByNode[root] {
				return kinds[label] ?? nil
			}
			var kinds = [String: String?]()
			var visited: Set = [root]
			var stack = [root]
			while let node = stack.popLast() {
				for property in report.nodes[node].onlyIfAvailableUnwrapped {
					let propertyLabel = String(property.prefix { $0 != ":" })
					let kind = parameterClass(of: "x = \(property)")
					if let existing = kinds[propertyLabel] {
						if existing != kind {
							kinds[propertyLabel] = .some(nil)
						}
					} else {
						kinds[propertyLabel] = kind
					}
				}
				for target in report.nodes[node].edges where visited.insert(target).inserted {
					stack.append(target)
				}
			}
			declaredKindsByNode[root] = kinds
			return kinds[label] ?? nil
		}
		// Check 10.
		var factsVariantByPlace = [Int?](repeating: nil, count: places.count)
		// The edge of its parent's node that each place is built at.
		var edgeByPlace = [Int?](repeating: nil, count: places.count)
		if let root = places.first, root.node == 0, !report.variantNodes.isEmpty {
			factsVariantByPlace[0] = 0
		}
		for (index, children) in childrenByPlace.enumerated() {
			guard let variant = factsVariantByPlace[index], let node = places[index].node else { continue }
			let edges = report.nodes[node].edges
			var cursor = 0
			for child in children {
				guard let childNode = places[child].node, let edge = edges[cursor...].firstIndex(of: childNode) else { continue }
				factsVariantByPlace[child] = report.variantCalls[variant][edge]
				edgeByPlace[child] = edge
				cursor = edge + 1
			}
		}
		var firstPlaceByFactsVariant = [Int: Int]()
		for (index, variant) in factsVariantByPlace.enumerated() {
			guard let variant else { continue }
			guard let first = firstPlaceByFactsVariant[variant] else {
				firstPlaceByFactsVariant[variant] = index
				continue
			}
			let declared = places[index].node.map { Set(report.nodes[$0].readsFromAbove) } ?? []
			// A read one place's construction asks and the other's does not (a seam leaf or fill asking its hole's own label)
			// is equal to the other's silence only where its answer is none; any other answer stays a finding.
			var answers = keyedAnswers(of: places[index], declared: declared)
			var firstAnswers = keyedAnswers(of: places[first], declared: declared)
			let askedByBoth = Set(answers.map(readOfAnswer)).intersection(firstAnswers.map(readOfAnswer))
			let isSilentNone = { (answer: String) in !askedByBoth.contains(readOfAnswer(answer)) && answer.hasSuffix(" = none") }
			let exempted = answers.filter(isSilentNone).count + firstAnswers.filter(isSilentNone).count
			answers = answers.filter { !isSilentNone($0) }
			firstAnswers = firstAnswers.filter { !isSilentNone($0) }
			if exempted > 0 {
				result.check10ExemptedPairs += 1
			}
			// A read only if available compares by the key rule A gives what each place passes: a value and a wrapper of the
			// form every receive of the label in the callee's subtree declares share the optional parameter (`declared`), `nil`
			// passes through any optional parameter (rule A's second stage keys it with a wrapper where no declared form
			// reaches), and a wrapper answering a read of another form is a class of its own. The declared form is `nil`
			// where two receives in the subtree disagree; a binding inside the subtree that hides a deeper receive is not set
			// apart. A read one place asks that the other does not is silent while its class is `declared` or `nil`
			// (`check10SilentNilReads`), and a finding otherwise.
			let keyedClass = { (node: Int?, read: String, passed: String) -> String in
				let label = String(read.dropFirst("optional(".count).dropLast())
				return passed == "nil" ? "nil" : passed == "value" || passed == node.flatMap { declaredKind(of: label, beneath: $0) } ? "declared" : passed
			}
			let classes = passedClasses(of: places[index])
			let firstClasses = passedClasses(of: places[first])
			for read in Set(classes.keys).union(firstClasses.keys) {
				let keyed = classes[read].map { keyedClass(places[index].node, read, $0) }
				let firstKeyed = firstClasses[read].map { keyedClass(places[first].node, read, $0) }
				switch (keyed, firstKeyed) {
				case let (.some(passed), .some(firstPassed)):
					if passed != "nil", firstPassed != "nil", passed != firstPassed {
						answers.insert("\(read) passes \(passed)")
						firstAnswers.insert("\(read) passes \(firstPassed)")
					}
				case let (.some(passed), .none), let (.none, .some(passed)):
					if passed == "declared" || passed == "nil" {
						result.check10SilentNilReads += 1
					} else if keyed != nil {
						answers.insert("\(read) passes \(passed)")
					} else {
						firstAnswers.insert("\(read) passes \(passed)")
					}
				case (.none, .none):
					break
				}
			}
			if answers != firstAnswers {
				let differing = answers.symmetricDifference(firstAnswers)
				let finding = "places \(first) and \(index) of \(nodeDescription(places[index].node)) share variant \(variant) but answer \(differing.sorted()) otherwise"
				add(10, finding)
				let owed = places[index].node.map { report.nodes[$0].owedFacts } ?? []
				// A class counts only where the node owes its producer's fact; a shape whose fact the tree lacks is unowed.
				for owedFact in owedFacts(answering: differing) {
					if owed.contains(owedFact) {
						result.check10OwedByFact[owedFact, default: 0] += 1
					} else {
						result.check10OwedByFact["unowed", default: 0] += 1
						result.check10OwedUncovered.append("\(owedFact) by its shape but not in the node’s owed facts \(owed.sorted()): \(finding)")
					}
				}
			}
		}
		// Check 40: each place of a mock passes `nil` to the receives only if available the pins along its path say it pins.
		var comparedPins = 0
		for (index, variant) in factsVariantByPlace.enumerated() where report.forMockGeneration && !places[index].closesCycle && variant != nil {
			comparedPins += 1
			if places[index].receivesPassedNil != places[index].pinsPassNil {
				add(40, "place \(index) \(places[index].declaration) passes `nil` to \(places[index].receivesPassedNil) where the pins along its path pin \(places[index].pinsPassNil)")
			}
		}
		// An alias leaf has no place of its own: the parent's place logs the nearest declaration of the fulfilling label, whose
		// form (`none`, a value, a lazy wrapper) the leaf's text follows, so places whose variants call one variant of the leaf
		// must hand it one form.
		var aliasFormByLeafVariant = [Int: (place: Int, form: String)]()
		for (index, variant) in factsVariantByPlace.enumerated() {
			guard let variant, let node = places[index].node else { continue }
			for (edge, target) in report.nodes[node].edges.enumerated() where report.nodes[target].isLeaf {
				for read in report.nodes[target].readsFromAbove where read.hasPrefix("alias(") {
					let label = read.dropFirst("alias(".count).dropLast()
					guard let answer = places[index].answeredReads.first(where: { $0.hasPrefix("value(\(label)) = ") }) else { continue }
					let form = aliasForm(of: answer)
					let leafVariant = report.variantCalls[variant][edge]
					if let existing = aliasFormByLeafVariant[leafVariant] {
						if existing.form != form {
							add(10, "places \(existing.place) and \(index) call variant \(leafVariant) of \(nodeDescription(target)) but hand \(read) \(existing.form) and \(form)")
						}
					} else {
						aliasFormByLeafVariant[leafVariant] = (index, form)
					}
				}
			}
		}
		var answerFormsByNodeAndLabel = [Int: [String: Set<Character>]]()
		for place in places {
			guard let node = place.node else { continue }
			for answer in place.answeredReads {
				guard let form = bindingForm(of: answer) else { continue }
				let read = readOfAnswer(answer)
				let label = String(read.drop { $0 != "(" }.dropFirst().prefix { $0 != ")" })
				answerFormsByNodeAndLabel[node, default: [:]][label, default: []].insert(form)
			}
		}
		for formsByLabel in answerFormsByNodeAndLabel.values where formsByLabel.values.count(where: { $0.isSuperset(of: ["v", "s"]) }) >= 2 {
			result.sendableGapProxyNodes += 1
		}
		// Per declaration and read only if available: 2.4.x's functions (one per class a place passes, `nil` joining the
		// first place's in declaration order) against the variants' (`nil` joining the class its variant's other places
		// pass, apart where they pass none).
		var placesByNodeAndRead = [Int: [String: [(variant: Int?, passed: String)]]]()
		for (index, place) in places.enumerated() {
			guard let node = place.node else { continue }
			for (read, passed) in passedClasses(of: place) {
				let label = String(read.dropFirst("optional(".count).dropLast())
				let keyed = passed == "nil" ? "nil" : passed == "value" || passed == declaredKind(of: label, beneath: node) ? "declared" : passed
				placesByNodeAndRead[node, default: [:]][read, default: []].append((factsVariantByPlace[index], keyed))
			}
		}
		for (_, placesByRead) in placesByNodeAndRead {
			for (_, readPlaces) in placesByRead where readPlaces.contains(where: { $0.passed == "nil" }) {
				guard let firstPassed = readPlaces.first(where: { $0.passed != "nil" })?.passed else { continue }
				var classByVariant = [Int: String]()
				for place in readPlaces where place.passed != "nil" {
					if let variant = place.variant {
						classByVariant[variant] = place.passed
					}
				}
				let joined = readPlaces.map { $0.passed != "nil" ? $0.passed : $0.variant.flatMap { classByVariant[$0] } ?? "nil" }
				let functions = Set(readPlaces.map(\.passed)).subtracting(["nil"]).count
				let variantFunctions = Set(joined).count
				guard zip(readPlaces, joined).contains(where: { $0.passed == "nil" && $1 != firstPassed }) else { continue }
				result.nilOrderReads += 1
				result.nilOrderPlaces += readPlaces.count
				if functions < variantFunctions {
					result.nilOrderFewerFunctions += 1
				}
			}
		}
		// Check 35 (34 is the production Sendable mark’s): a variant’s parameters, read from the facts alone, are the
		// cycle parameters of the function the tree builds at each of its places. A place that closes a cycle builds no
		// function.
		// A function a place closes on whose own variant in the facts is another (a member built two ways, which is two
		// declarations, or a call whose answers key it apart from the function’s first call) is two variants in the facts,
		// which hold its parameters apart: counted, and no finding.
		var placesClosedOnByAnotherVariant = Set<Int>()
		var variantsWithParametersTheTreeCaptures = Set<Int>()
		for (index, place) in places.enumerated() where place.closesCycle {
			if let closedOn = closedOnPlace(of: index), factsVariantByPlace[closedOn] != factsVariantByPlace[index] {
				placesClosedOnByAnotherVariant.insert(closedOn)
			}
		}
		for (index, place) in places.enumerated() {
			guard !place.closesCycle, let variant = factsVariantByPlace[index], let generator = place.generator, let node = place.node, report.nodes[node].owedFacts.isEmpty else { continue }
			guard !placesClosedOnByAnotherVariant.contains(index) else {
				result.check35ClosedOnByAnotherVariant += 1
				continue
			}
			result.comparedByCheck[35, default: 0] += 1
			// The facts' variant takes a parameter for every read its function does not capture, where the tree's function
			// takes one only for a label declared again inside a cycle that closes on it: the tree's are among the facts',
			// in the facts' order.
			// The generator's cycle parameter is the value where a production function takes the wrapper a lazily
			// instantiated declaration answers it with (`TypeFactsWorld.parameterType(of:_:arrivals:)`), which the facts
			// give: compared as the value.
			let factsParameters = report.forMockGeneration ? report.variantParameters[variant] : report.variantParameters[variant].map { parameter in
				for wrapper in ["SendableLazilyInstantiated<", "LazilyInstantiated<"] {
					guard let range = parameter.range(of: ": \(wrapper)"), parameter.hasSuffix(">"), !generator.cycleParameters.contains(parameter) else { continue }
					return parameter[..<range.lowerBound] + ": " + parameter[range.upperBound...].dropLast()
				}
				return parameter
			}
			var remaining = factsParameters[...]
			let areAmongTheFacts = generator.cycleParameters.allSatisfy { parameter in
				guard let position = remaining.firstIndex(of: parameter) else { return false }
				remaining = remaining[(position + 1)...]
				return true
			}
			if areAmongTheFacts, factsParameters.count > generator.cycleParameters.count, variantsWithParametersTheTreeCaptures.insert(variant).inserted {
				var treeParameters = generator.cycleParameters[...]
				let callCount = report.variantCalls.reduce(0) { $0 + $1.count { $0 == variant } }
				result.check35CapturedParameterVariants.append((variant, callCount, factsParameters.count - generator.cycleParameters.count))
				for parameter in factsParameters {
					guard parameter != treeParameters.first else {
						treeParameters = treeParameters.dropFirst()
						continue
					}
					result.check35CapturedParameters += 1
					// `label: Type, ` in the signature, and `label: label, ` at each call.
					let label = parameter.prefix { $0 != ":" }
					result.check35CapturedParameterBytes += parameter.utf8.count + 2 + callCount * (2 * label.utf8.count + 4)
				}
			}
			if !areAmongTheFacts {
				var treeParameters = generator.cycleParameters[...]
				let factsAreAmongTheTree = factsParameters.allSatisfy { parameter in
					guard let position = treeParameters.firstIndex(of: parameter) else { return false }
					treeParameters = treeParameters[(position + 1)...]
					return true
				}
				if factsAreAmongTheTree, generator.cycleParameters.filter({ !factsParameters.contains($0) }).allSatisfy({ $0.hasSuffix("?") }) {
					result.check35DroppedParameterFunctions.append(nodeDescription(node))
				}
				add(35, "the function of \(nodeDescription(node)) takes \(generator.cycleParameters) where the facts give its variant \(factsParameters)")
			}
		}
		// Check 41.
		for comparison in onlyIfAvailableComparisons(of: report) {
			result.comparedByCheck[41, default: 0] += 1
			switch comparison.agreement {
			case .agrees:
				break
			case .treePassesBoth:
				result.check41PassesBoth += 1
			case .nilAnsweredByValue:
				add(41, comparison.description)
			case .valueAnsweredNone:
				result.check41ValueAnsweredNone += 1
				result.check41FirstValueAnsweredNone = result.check41FirstValueAnsweredNone ?? comparison.description
			}
		}
		// Check 33.
		if !report.forMockGeneration {
			for (variant, family) in report.variantFamilies.enumerated() where family != "plain" && !(report.holesArePlaces && report.nodes[report.variantNodes[variant]].holdsCaseBeneath) {
				add(33, "a production variant of a body holding no case keys by family: v\(variant) of \(report.nodes[report.variantNodes[variant]].description)")
			}
		}
		result.factsVariantCount = report.variantNodes.count
		// Check 5.
		var nodesSeen = Set<Int>()
		for (index, place) in places.enumerated() {
			guard let node = place.node, nodesSeen.insert(node).inserted else { continue }
			let route = path(of: index).map { places[$0].node }
			let firstRoute = report.nodes[node].firstRoute.map { Optional($0) }
			if route != firstRoute {
				add(5, "the first place of \(nodeDescription(node)) has route \(route.map { $0.map(String.init) ?? "none" }) where the graph's first route is \(report.nodes[node].firstRoute)")
			}
		}
		// Check 7: the first route of a walk of the graph that, as the tree does, does not descend an edge to a node whose
		// cycle key a node on its path has, which a place there closes a cycle on.
		var closingAwareRoute = [Int: [Int]]()
		var stack: [(node: Int, edge: Int)] = [(0, 0)]
		var route = [0]
		var descended: Set = [0]
		closingAwareRoute[0] = [0]
		while let frame = stack.last {
			let edges = report.nodes[frame.node].edges
			guard frame.edge < edges.count else {
				stack.removeLast()
				route.removeLast()
				continue
			}
			stack[stack.count - 1].edge += 1
			let target = edges[frame.edge]
			let closes = route.contains { report.nodes[$0].cycleKey == report.nodes[target].cycleKey }
			if closingAwareRoute[target] == nil {
				closingAwareRoute[target] = route + [target]
			}
			// A node first reached where a place closes on it is descended where it is first reached otherwise.
			if !closes, descended.insert(target).inserted {
				stack.append((target, 0))
				route.append(target)
			}
		}
		var nodesSeenAgain = Set<Int>()
		for (index, place) in places.enumerated() {
			guard let node = place.node, nodesSeenAgain.insert(node).inserted else { continue }
			let placeRoute = path(of: index).compactMap { places[$0].node }
			if placeRoute != closingAwareRoute[node] {
				add(7, "the first place of \(nodeDescription(node)) has route \(placeRoute) where the walk that stops where a place closes a cycle first reaches it by \(closingAwareRoute[node] ?? [])")
			}
		}
		var compared = [Int: Int]()
		columnChecks(of: report, subtreeClosesCycle: subtreeClosesCycle, closedOnPlace: closedOnPlace, childrenByPlace: childrenByPlace, add: add, compared: &compared)
		// Check 34.
		// A place a closing place of another variant closes on: the old tree builds the two variants' bodies as the closed-on
		// place's one function, which the closing place's `@Sendable` function makes `@Sendable`, where the facts world keys
		// them apart by family (a seam's body with a case beneath).
		var closedOnByOtherVariant = Set<Int>()
		for (index, place) in places.enumerated() where place.closesCycle {
			if let closedOn = closedOnPlace(of: index), let closingVariant = factsVariantByPlace[index], let closedOnVariant = factsVariantByPlace[closedOn], closingVariant != closedOnVariant {
				closedOnByOtherVariant.insert(closedOn)
			}
		}
		var placesMarkByVariant = [Bool?](repeating: nil, count: report.variantNodes.count)
		var ownPlacesMarkByVariant = [Bool](repeating: false, count: report.variantNodes.count)
		var everyPlaceIsBeneathFill = [Bool](repeating: true, count: report.variantNodes.count)
		for case let (index, variant?) in factsVariantByPlace.enumerated() {
			let placePath = path(of: index)
			// A fill of a `Sendable` hole is a `@Sendable` closure, which the generator's place does not record: its edge says.
			func isSendableFunction(_ place: Int) -> Bool {
				guard places[place].generator?.buildsInSendableFunction != true else { return true }
				guard places[place].isFill, let parent = places[place].parent, let parentNode = places[parent].node, let edge = edgeByPlace[place] else { return false }
				return report.nodes[parentNode].edgeFacts[edge].opens == "otherSendableFunction"
			}
			placesMarkByVariant[variant] = (placesMarkByVariant[variant] ?? false) || placePath.contains(where: isSendableFunction)
			ownPlacesMarkByVariant[variant] = ownPlacesMarkByVariant[variant] || placePath.contains { !closedOnByOtherVariant.contains($0) && isSendableFunction($0) }
			everyPlaceIsBeneathFill[variant] = everyPlaceIsBeneathFill[variant] && placePath.contains { places[$0].isFill }
		}
		// A twin group shares one function, so a plain variant of a group whose function is `@Sendable` is marked, and so
		// is every plain variant its calls hand the mark on to: those are marked apart from their family.
		var markedApartFromFamily = Set<Int>()
		var groupWorklist = report.variantOneFunctionGroups.indices.filter { report.variantOneFunctionGroups[$0] != nil && report.variantBuildsInSendableFunction[$0] && report.variantFamilies[$0] == "plain" }
		while let variant = groupWorklist.popLast() {
			guard markedApartFromFamily.insert(variant).inserted else { continue }
			for callee in report.variantCalls[variant] where report.variantBuildsInSendableFunction[callee] && report.variantFamilies[callee] == "plain" {
				groupWorklist.append(callee)
			}
		}
		for (variant, mark) in report.variantBuildsInSendableFunction.enumerated() {
			let node = report.nodes[report.variantNodes[variant]]
			if let placesMark = placesMarkByVariant[variant] {
				compared[34, default: 0] += 1
				// Two shapes the places' marks miss: a variant whose places are inside only by a closing place of another
				// variant (above), and a fill a `Sendable` fill's chain makes `@Sendable`, which 2.4.x writes `@Sendable`
				// (`generate_declaresFillsSendable_whenSendableFillRefersToThemInChain`) and no place records.
				let isExempt = placesMark ? !ownPlacesMarkByVariant[variant] : everyPlaceIsBeneathFill[variant]
				if placesMark != mark, isExempt {
					result.check34ExemptedVariants += 1
				} else if placesMark != mark {
					add(34, "v\(variant) of \(node.description) is marked \(mark ? "inside" : "outside") a `@Sendable` function where its places say \(placesMark ? "inside" : "outside")")
				}
			}
			if report.forMockGeneration || (report.holesArePlaces && node.holdsCaseBeneath), !markedApartFromFamily.contains(variant), mark != (report.variantFamilies[variant] == "sendable") {
				add(34, "v\(variant) of \(node.description), keyed \(report.variantFamilies[variant]), is marked \(mark ? "inside" : "outside") a `@Sendable` function")
			}
		}
		// Check 38.
		// A variant is made `@Sendable` by a closing call exactly where one of its places' functions is: `@Sendable`
		// without its own property being a `Sendable` wrapper, so only a cycle closed on it from inside a `@Sendable`
		// function, or into a `Sendable` wrapper, made it so.
		var placesMadeSendableByClosingCall = [Bool?](repeating: nil, count: report.variantNodes.count)
		var variantsMadeSendableByOwnWrapper = Set<Int>()
		// A fill's sendability is its own fold's (check 37).
		for case let (index, variant?) in factsVariantByPlace.enumerated() where !places[index].closesCycle && !places[index].isFill {
			// A place whose own `Sendable` wrapper makes its function `@Sendable` cannot say whether a closing call does too.
			guard let generator = places[index].generator else { continue }
			guard generator.isMadeSendableByClosingCall || !generator.buildsInSendableFunction else {
				variantsMadeSendableByOwnWrapper.insert(variant)
				continue
			}
			placesMadeSendableByClosingCall[variant] = (placesMadeSendableByClosingCall[variant] ?? false) || generator.isMadeSendableByClosingCall
		}
		if report.dropsClosingOfVariantMetAgain {
			result.check38RefusedWorlds += 1
		}
		// Twins of one group are one function (`TypeFactsGraph.twinGroups`), which the type key lays out once: where a
		// twin's own `Sendable` wrapper makes it `@Sendable`, so is every twin's, and no place says whether a closing call
		// does too.
		let groupsMadeSendableByOwnWrapper = Set(variantsMadeSendableByOwnWrapper.compactMap { report.variantOneFunctionGroups[$0] })
		for case let (variant, placesMark?) in placesMadeSendableByClosingCall.enumerated() where !report.dropsClosingOfVariantMetAgain {
			guard !groupsMadeSendableByOwnWrapper.contains(where: { $0 == report.variantOneFunctionGroups[variant] }) else {
				result.check38ExemptedTwins += 1
				continue
			}
			compared[38, default: 0] += 1
			let mark = report.variantIsMadeSendableByClosingCall[variant]
			if placesMark != mark {
				add(38, "v\(variant) of \(report.nodes[report.variantNodes[variant]].description) is \(mark ? "" : "not ")made `@Sendable` by a closing call where its places say it is\(placesMark ? "" : " not")")
			}
		}
		// A member made again in a marked body is built inside that body's `@Sendable` function, so its body is marked too:
		// the fold over edges marks it as its parent's call of it (check 32), which `sendableMarks` relies on. Where no
		// parent of the maker is marked, the maker's edge opens the function and the maker receives a plain member's builder
		// from outside it, the capture error a loop that mixes plain and `Sendable` members gets
		// (`run_throwsSendableCaptureError_whenSendableBuilderRequiresBuilderThatIsNotSendableOnItsLoop`).
		var markedCallerCountByVariant = [Int](repeating: 0, count: report.variantCalls.count)
		for (caller, calls) in report.variantCalls.enumerated() where report.variantBuildsInSendableFunction[caller] {
			for callee in calls {
				markedCallerCountByVariant[callee] += 1
			}
		}
		for (maker, calls) in report.variantMadeAgainCalls.enumerated() where report.variantBuildsInSendableFunction[maker] {
			for callee in calls {
				compared[34, default: 0] += 1
				if !report.variantBuildsInSendableFunction[callee], markedCallerCountByVariant[maker] == 0 {
					result.check34ExemptedVariants += 1
				} else if !report.variantBuildsInSendableFunction[callee] {
					add(34, "v\(maker) of \(report.nodes[report.variantNodes[maker]].description) is marked inside a `@Sendable` function and makes v\(callee) of \(report.nodes[report.variantNodes[callee]].description) again, marked outside")
				}
			}
		}
		compared[40] = comparedPins
		result.comparedByCheck.merge(compared) { $0 + $1 }
		let unwalkedNodes = report.nodes.count - nodesSeen.count - report.nodes.count(where: \.isLeaf)
		let twinNodes = report.nodes.count { $0.twin >= 0 }
		var line = "root=\(report.root) mock=\(report.forMockGeneration) nodes=\(report.nodes.count) unwalkedNodes=\(unwalkedNodes) places=\(places.count) variants=\(result.variantCount) factsVariants=\(result.factsVariantCount) worst=\(result.worstNodeVariantCount) twins=\(twinNodes)"
		for check in 1...lastCheck {
			line.append(" check\(check)=\(result.findingsByCheck[check]?.count ?? 0)")
		}
		line.append(" check10Exempted=\(result.check10ExemptedPairs) check34Exempted=\(result.check34ExemptedVariants) check38Refused=\(result.check38RefusedWorlds) check38ExemptedTwins=\(result.check38ExemptedTwins) check10SilentNil=\(result.check10SilentNilReads) nilOrderReads=\(result.nilOrderReads) nilOrderFewerFunctions=\(result.nilOrderFewerFunctions) nilOrderPlaces=\(result.nilOrderPlaces) sendableGapProxy=\(result.sendableGapProxyNodes) check35ClosedOnByAnotherVariant=\(result.check35ClosedOnByAnotherVariant) check35CapturedParameters=\(result.check35CapturedParameters) check35CapturedParameterBytes=\(result.check35CapturedParameterBytes)")
		var fillRefusalCounts = [String: Int]()
		for refusal in report.fillRefusals {
			fillRefusalCounts[refusal ?? "modeled", default: 0] += 1
		}
		line.append(" fills=\(fillRefusalCounts.sorted { $0.key < $1.key }.map { "\($0.key):\($0.value)" }.joined(separator: ","))")
		line.append(" check10Owed=\(result.check10OwedByFact.sorted { $0.key < $1.key }.map { "\($0.key):\($0.value)" }.joined(separator: ",")) check10OwedUncovered=\(result.check10OwedUncovered.count) check41PassesBoth=\(result.check41PassesBoth) check41ValueAnsweredNone=\(result.check41ValueAnsweredNone) test=\(Test.current?.name ?? "")")
		for check in 11...lastCheck {
			line.append(" compared\(check)=\(result.comparedByCheck[check] ?? 0)")
		}
		for check in 1...lastCheck {
			if let first = result.findingsByCheck[check]?.first {
				line.append(" first\(check)=«\(first.replacingOccurrences(of: "\n", with: " "))»")
			}
		}
		if let first = result.check41FirstValueAnsweredNone {
			line.append(" firstValueAnsweredNone37=«\(first)»")
		}
		result.line = line + "\n"
		return result
	}

	/// How an answered read's nearest bindings hold the label, for the `@Sendable` gap proxy: `s` for a
	/// `SendableLazilyInstantiated`, `l` for a `LazilyInstantiated`, `v` for a value, `nil` where nothing binds it.
	private static func bindingForm(of answer: String) -> Character? {
		guard let start = answer.range(of: " = bindings [") else { return nil }
		let bindings = answer[start.upperBound...].prefix { $0 != "]" }
		guard !bindings.isEmpty else { return nil }
		if bindings.contains("SendableLazilyInstantiated<") {
			return "s"
		} else if bindings.contains("LazilyInstantiated<") {
			return "l"
		} else {
			return "v"
		}
	}

	/// The facts a producer still owes that tell apart the answers two places of one variant give, the symmetric
	/// difference of their keyed answers: per read, for two answers of one read, the first
	/// field that differs names it (`fillBeingBuilt` for being built at one only, `mockRootRecord` for what is pinned or
	/// read above, `mockRootBinding` for what the mock root binds, `madeAgain` for a builder's bindings); `unowed`
	/// otherwise, a read one place asks among them.
	static func owedFacts(answering differing: Set<String>) -> Set<String> {
		var answersByRead = [String: [String]]()
		for answer in differing {
			answersByRead[readOfAnswer(answer), default: []].append(answer)
		}
		var owed = Set<String>()
		for (_, answers) in answersByRead {
			if answers.count == 2 {
				let (first, second) = (answers[0], answers[1])
				let differs = { (field: String) in self.field(field, of: first) != self.field(field, of: second) }
				if (field("being built", of: first) == "[]") != (field("being built", of: second) == "[]") {
					owed.insert("fillBeingBuilt")
				} else if differs("pinned above") || differs("read above") {
					owed.insert("mockRootRecord")
				} else if differs("bound by mock root") {
					owed.insert("mockRootBinding")
				} else if differs("bindings"), first.contains("Instantiator<") {
					owed.insert("madeAgain")
				} else {
					owed.insert("unowed")
				}
			} else if answers.count == 1, field("being built", of: answers[0]) != "[]" {
				// One place reads a label being built that the other does not read at all: a call beneath one fill of a
				// declaration passes that fill on, and beneath another fills the place itself.
				owed.insert("fillBeingBuilt")
			} else {
				owed.insert("unowed")
			}
		}
		return owed
	}

	/// The text an answer gives after one of its fields' names, up to the next field: `[]` of `being built []`.
	private static func field(_ name: String, of answer: String) -> Substring {
		let names = [" = bindings ", " being built ", " passed ", " pinned above ", " read above ", " bound by mock root "]
		guard let start = answer.range(of: name == "bindings" ? " = bindings " : " \(name) ") else { return "" }
		let rest = answer[start.upperBound...]
		let end = names.compactMap { rest.range(of: $0)?.lowerBound }.min() ?? rest.endIndex
		return rest[..<end]
	}

	/// The class of what a place passes each read only if available it asks, by read: `nil` where a mock passes it `nil`.
	private static func passedClasses(of place: TypeFactsReport.Place) -> [String: String] {
		var classes = [String: String]()
		for answer in place.answeredReads where answer.hasPrefix("optional(") {
			classes[readOfAnswer(answer)] = parameterClass(of: answer)
		}
		for answer in place.answeredReads where answer.hasPrefix("mock(") && answer.hasSuffix(" = true") {
			classes["optional(" + readOfAnswer(answer).dropFirst("mock(".count)] = "nil"
		}
		return classes
	}

	/// The class of what a place passes a read only if available, from its answer's text: `nil`, a `LazilyInstantiated`, a
	/// `SendableLazilyInstantiated`, or a value of any other type.
	private static func parameterClass(of answer: String) -> String {
		let passed = answer.drop { $0 != "=" }.dropFirst(2)
		return if passed == "nil" {
			"nil"
		} else if passed.contains("SendableLazilyInstantiated<") {
			"sendableLazilyInstantiated"
		} else if passed.contains("LazilyInstantiated<") {
			"lazilyInstantiated"
		} else {
			"value"
		}
	}

	/// The form of the nearest declaration an answered value read names, as an alias of its label is bound to it.
	private static func aliasForm(of answer: String) -> String {
		let bindings = field("bindings", of: answer)
		return if answer.hasSuffix(" = none") {
			"none"
		} else if bindings.contains("SendableLazilyInstantiated<") {
			"sendableLazilyInstantiated"
		} else if bindings.contains("LazilyInstantiated<") {
			"lazilyInstantiated"
		} else {
			"value"
		}
	}

	/// The read an answered read names, `value(x)` of `value(x) = none`.
	private static func readOfAnswer(_ answer: String) -> String {
		String(answer.prefix { $0 != " " })
	}

	/// A place's answered reads as a variant's key compares them: a read only if available by the class of what the place
	/// passes (rule 1, `parameterClass(of:)`), given the node's declared reads as the report spells them, and what is
	/// still being built left out of a read whose declaration is a wrapper (rule 2), which the text shows by its type.
	private static func keyedAnswers(of place: TypeFactsReport.Place, declared: Set<String>) -> Set<String> {
		var answers = Set<String>()
		// A mock read's answer, whether the place passes `nil`, is a value one optional parameter carries, so it keys no
		// variant (`TypeFactsMockRootPins`); check 40 compares it place by place.
		for answer in place.answeredReads where !answer.hasPrefix("optional(") && !answer.hasPrefix("mock(") {
			// A nearest declaration that only receives only if available read (`optionalValue`) keys by rule 1 too.
			let read = String(answer.prefix { $0 != " " })
			if read.hasPrefix("value("), !declared.contains(read), declared.contains("optionalValue(" + read.dropFirst("value(".count)) {
				continue
			}
			let isWrapper = answer.contains("Instantiator<") || answer.contains("LazilyInstantiated<")
			answers.insert(isWrapper ? answer.replacingOccurrences(of: #" being built \[[^\]]*\]"#, with: "", options: .regularExpression) : answer)
		}
		return answers
	}

	/// A node's declared reads as a logged read is spelled: an `optionalValue` read is logged as `value`'s is.
	private static func declaredReads(of node: TypeFactsReport.Node) -> Set<String> {
		var reads = Set(node.readsFromAbove)
		for read in node.readsFromAbove where read.hasPrefix("optionalValue(") {
			reads.insert("value(" + read.dropFirst("optionalValue(".count))
		}
		return reads
	}

	/// One read only if available at one place, as check 41 compares it: what the tree passes it there (`nil` or the
	/// declaration's binding, each form the place's subtree reads in, from the place's construction log), and the facts'
	/// answer, the source of the call that builds the place resolved through the calls above it: `none`, or `bound` with
	/// the answer's form.
	struct OnlyIfAvailableComparison: Equatable, CustomStringConvertible {
		enum Agreement: Equatable {
			case agrees
			/// The tree passes `nil` in one form and a value in another.
			case treePassesBoth
			/// The tree passes `nil` and the facts answer a declaration: the finding.
			case nilAnsweredByValue
			/// The tree passes a value the facts answer none: what a root is handed that the facts do not seed yet, a seam's
			/// parameter or a mock root's binding (`TypeFactsGraph`'s `rootAnswer`).
			case valueAnsweredNone
		}

		let place: Int
		let declaration: String
		let read: String
		/// What the tree passes, each form's answer sorted: `nil` or the binding.
		let tree: [String]
		let facts: String

		var agreement: Agreement {
			let treePassesNil = tree.allSatisfy { $0 == "nil" }
			let treePassesValue = tree.allSatisfy { $0 != "nil" }
			guard treePassesNil || treePassesValue else { return .treePassesBoth }
			switch (treePassesNil, facts == "none") {
			case (true, true), (false, false):
				return .agrees
			case (true, false):
				return .nilAnsweredByValue
			case (false, true):
				return .valueAnsweredNone
			}
		}

		var description: String {
			"place \(place) \(declaration) \(read): tree \(tree.joined(separator: ", ")), facts \(facts)"
		}
	}

	/// Check 41's comparisons, in place order, then in the order of each place's node's reads: every read only if
	/// available a place's node reads from above it that the place's construction log answers, but those a mock root pins
	/// to `nil` (`mock(<label>) = true`), which the facts answer on the `mock` channel. What the tree passes is the logged
	/// binding, or `nil` where the declaration is generated after the place's branch (`isGeneratedLater`). Where the tree passes `nil`, the
	/// facts must answer none: the label's nearest declaration provides no form the read reads, a form it reads is being
	/// built there, or it is built after the branch that leads to the place.
	static func onlyIfAvailableComparisons(of report: TypeFactsReport) -> [OnlyIfAvailableComparison] {
		let places = report.places
		var factsVariantByPlace = [Int?](repeating: nil, count: places.count)
		var edgeByPlace = [Int?](repeating: nil, count: places.count)
		var childrenByPlace = [[Int]](repeating: [], count: places.count)
		for (index, place) in places.enumerated() {
			if let parent = place.parent {
				childrenByPlace[parent].append(index)
			}
		}
		if let root = places.first, root.node == 0, !report.variantNodes.isEmpty {
			factsVariantByPlace[0] = 0
		}
		for (index, children) in childrenByPlace.enumerated() {
			guard let variant = factsVariantByPlace[index], let node = places[index].node else { continue }
			let edges = report.nodes[node].edges
			var cursor = 0
			for child in children {
				guard let childNode = places[child].node, let edge = edges[cursor...].firstIndex(of: childNode) else { continue }
				factsVariantByPlace[child] = report.variantCalls[variant][edge]
				edgeByPlace[child] = edge
				cursor = edge + 1
			}
		}
		return onlyIfAvailableComparisons(of: report, factsVariantByPlace: factsVariantByPlace, edgeByPlace: edgeByPlace)
	}

	private static func onlyIfAvailableComparisons(of report: TypeFactsReport, factsVariantByPlace: [Int?], edgeByPlace: [Int?]) -> [OnlyIfAvailableComparison] {
		let places = report.places
		/// The facts' answer to `read` at the place, followed up through each call that passes its caller's answer through.
		func factsAnswer(to read: String, at index: Int) -> String? {
			var current = index
			while true {
				guard let node = places[current].node, let position = report.nodes[node].readsFromAbove.firstIndex(of: read) else { return nil }
				guard let parent = places[current].parent else {
					return position < report.rootSources.count ? report.rootSources[position] : nil
				}
				guard let parentVariant = factsVariantByPlace[parent], let edge = edgeByPlace[current] else { return nil }
				let source = report.variantCallSources[parentVariant][edge][position]
				guard source == "passedThrough" else { return source }
				current = parent
			}
		}
		/// Whether the nearest declaration of `label` above the place is a child its scope generates after the child the place
		/// is on the path of, which the tree passes `nil` for (`propertiesGeneratedLater`), though the place's construction
		/// log, which reads declarations whatever their order, names it. A scope's forwarded properties are bound before
		/// its children, and a child the place is built inside is being built, which the log answers.
		func isGeneratedLater(_ label: String, above index: Int) -> Bool {
			var current = index
			while let parent = places[current].parent {
				guard let currentNode = places[current].node, let parentNode = places[parent].node, let generator = places[parent].generator else { return false }
				let currentLabel = report.nodes[currentNode].label
				if let declaring = generator.childLabels.firstIndex(of: label) {
					guard currentLabel != label,
					      let current = generator.childLabels.firstIndex(of: currentLabel),
					      let declaringPosition = generator.orderedIndices.firstIndex(of: declaring),
					      let currentPosition = generator.orderedIndices.firstIndex(of: current)
					else { return false }
					return declaringPosition > currentPosition
				}
				guard !report.nodes[parentNode].bindings.contains(where: { $0.hasPrefix("\(label): ") }) else { return false }
				current = parent
			}
			return false
		}
		var comparisons = [OnlyIfAvailableComparison]()
		for (index, place) in places.enumerated() {
			guard let node = place.node, factsVariantByPlace[index] != nil else { continue }
			for read in report.nodes[node].readsFromAbove where read.hasPrefix("optional(") {
				let label = String(read.dropFirst("optional(".count).dropLast())
				guard !place.answeredReads.contains("mock(\(label)) = true") else { continue }
				let logged = place.answeredReads.filter { $0.hasPrefix("\(read) = ") }.map { String($0.dropFirst("\(read) = ".count)) }.sorted()
				let tree = !logged.isEmpty && isGeneratedLater(label, above: index) ? logged.map { _ in "nil" } : logged
				guard !tree.isEmpty, let facts = factsAnswer(to: read, at: index) else { continue }
				comparisons.append(OnlyIfAvailableComparison(place: index, declaration: place.declaration, read: read, tree: tree, facts: facts))
			}
		}
		return comparisons
	}

	/// The last check's number; 38 is unused, so its count stays 0.
	static let lastCheck = 42

	/// Checks 11 to 31: each column of the graph against what the generator decided at each place.
	///
	/// 11. The children: as many as the node's listed edges, each of its edge's label.
	/// 12. The order the place builds its children in is the edges' positions; 13 where the place's subtree closes a cycle,
	///     the place is inside a fill or passes one beneath it, whose receives the node's union does not see alike, or the
	///     place is a mock's root, whose pins order it too.
	/// 14. Each child's loop of builders is the edge's loop; 15 as 13.
	/// 16. What the place receives, required, only if available, through an alias, is the node's union; 17 as 13, or in a
	///     mock, where a receive a required one pins is passed `nil`, a fill beneath only where each receive it adds is of a
	///     label a fill reads.
	/// 18. The names declared `@escaping` beneath are the node's; 19 as 13.
	/// 20. A place built in a `Sendable` wrapper builds in a `@Sendable` function; 21 a function made `@Sendable` only by a
	///     cycle closed from inside one, which the edge does not open.
	/// 22. Two nodes share a cycle identity exactly when they share a cycle key.
	/// 23. A closing place shares its node's cycle identity with the place it closes on, and closes on its own node by a
	///     call edge; 24 on another node, its twin.
	/// 25. The children's bindings follow the order the place builds them, each at its edge's count of bindings before.
	/// 26. Each binding is declared in the node's module.
	/// 27. A place's parent's node is among its node's parents.
	/// 28. A place passes at most its node's fills, each along a fill edge.
	/// 29. Every type the place's subtree builds is among its node's types beneath.
	/// 30. A node holds a hole beneath exactly when a hole is reachable from it along edges that are not fills.
	/// 31. How the place is constructed: a seam call, a call of another module's public mock, a type built with its
	///     hand-written mock.
	/// 32. Oracle B: each member a variant makes again is called as the variant that each body calling the maker calls for
	///     that member at its own edge, and the maker has such a body. It reads the variants alone, so it runs on every tree
	///     with a loop of builders, refused or not.
	/// 36. What the place requires, the receives inside the fills beneath it counted, is its node's fold along every
	///     edge (`requiredIncludingFills`), in a production world, outside a fill, and where no cycle explains a
	///     difference (34 and 35 are other lanes' checks).
	/// 37. Each fill a place passes builds in a `@Sendable` function (`ScopeGenerator.buildsInSendableFunction(ofFill:)`)
	///     exactly where the facts' fold says so (`TypeFactsFill.buildsInSendableFunction`, `TypeFactsFillSendability`),
	///     the fill's edge found by the fill's key, since two fills of one call can fill places of one property.
	/// 38. A variant is made `@Sendable` by a closing call (`TypeFactsGraph.closingCallSendableMarks`) exactly where one
	///     of its places' functions is `@Sendable` though its property is no `Sendable` wrapper.
	/// 39. Each fill a place passes takes the memos the place's generator hands it (`Scope.Fill.labelsHandedAsMemo`, the
	///     fill's fields of those labels), exactly the facts' column (`TypeFactsFill.handedMemoStart`): which labels, each
	///     memo's property, and its deferral, the `SendableLazilyInstantiated` its tree reads beside the value applied
	///     (`ScopeGenerator.FillDispatcher.sendableWrapperReads(ofLabelsHandedAsMemo:labelsReadOnlyAsPlaceField:among:)`),
	///     the fill's edge found by its key as in 37.
	/// 42. Each place that closes no cycle builds in a `@Sendable` function (`ScopeGenerator.buildsInSendableFunction`)
	///     exactly where its node's column says so (`TypeFactsGraph.buildsInSendableFunction`): a `Sendable` wrapper's
	///     function, or one a cycle closed beneath it from inside a `@Sendable` function that does not enclose it makes
	///     `@Sendable`, which 20 and 21 read from the edge alone. Its findings are places of a node whose cycle is entered at
	///     another of its nodes, and places beneath an edge to a node the fold finished before, whose closed cycles the
	///     fold does not hand on (`TypeFactsFillSendability.Columns.nodeBuildsInSendableFunction`).
	///
	/// 33, outside the columns: a production world keys by family only the bodies
	/// of a seam's tree with a hole beneath, fills included, which read their cases from the `@Sendable` carrier inside a
	/// `@Sendable` function.
	/// Every other body serves its places inside and outside a `@Sendable` function, the mark folded over its calls, as
	/// 2.4.x writes it.
	///
	/// 34, outside the columns: a variant is marked built inside a `@Sendable` function exactly when one of its places is,
	/// itself or a place above it building in one, a fill of a `Sendable` hole among them; where the world keys the variant
	/// by family, the mark is its family, or a twin group's when a group shares one function of either family; a member a
	/// marked body makes again is marked. Exempt by shape: a variant inside only by another variant's closing place, and a
	/// fill beneath fills marked by a fill's chain.
	///
	/// Check 40, beside check 10, reads each place's path: a place of a mock passes `nil` to exactly the receives only if
	/// available the pins along its path pin (`TypeFactsMockRootPins.receivesPassedNil(alongPath:)`), as the walk judged
	/// them. A pin keys no variant, so check 10 leaves mock reads out.
	private static func columnChecks(
		of report: TypeFactsReport,
		subtreeClosesCycle: [Bool],
		closedOnPlace: (Int) -> Int?,
		childrenByPlace: [[Int]],
		add: (Int, String) -> Void,
		compared: inout [Int: Int],
	) {
		let places = report.places
		let nodes = report.nodes
		var isInsideFill = places.map(\.isFill)
		for index in places.indices {
			if let parent = places[index].parent, isInsideFill[parent] {
				isInsideFill[index] = true
			}
		}
		// The fills a place's subtree passes, whose reads from the caller's scope its generator receives, and so orders its
		// children by: the node's union leaves a fill's reads out until the receives of a fill's fields are a column.
		var fillNodesBeneath = places.map { _ in Set<Int>() }
		for index in places.indices.reversed() {
			for child in childrenByPlace[index] {
				fillNodesBeneath[index].formUnion(fillNodesBeneath[child])
				if places[child].isFill, let fillNode = places[child].node {
					fillNodesBeneath[index].insert(fillNode)
				}
			}
		}
		func count(_ check: Int) {
			compared[check, default: 0] += 1
		}
		for (index, place) in places.enumerated() {
			guard let node = place.node, let generator = place.generator else { continue }
			let facts = nodes[node]
			let fillNodes = fillNodesBeneath[index].sorted()
			let explained = subtreeClosesCycle[index] || isInsideFill[index] || !fillNodes.isEmpty
			// Check 31. A fill's construction is the fill, whatever builds its fulfiller.
			if facts.construction != "fill" {
				count(31)
			}
			if facts.construction != "fill", generator.callsSeam != (facts.construction == "seamCall") || generator.callsPublicMock != (facts.construction == "publicMockCall") || generator.constructsWithHandWrittenMock && facts.construction != "handWrittenMock" {
				add(31, "place \(index) \(place.declaration) is \(facts.construction) where its generator calls a seam \(generator.callsSeam), a public mock \(generator.callsPublicMock), a hand-written mock \(generator.constructsWithHandWrittenMock)")
			}
			// Check 27.
			if let parent = place.parent, let parentNode = places[parent].node {
				count(27)
				if !facts.parents.contains(parentNode) {
					add(27, "place \(index) \(place.declaration)'s parent's node \(parentNode) is not among its node's parents \(facts.parents)")
				}
			}
			// Check 26.
			count(26)
			if facts.bindingModules.contains(where: { $0 != facts.module }) {
				add(26, "node \(node) \(facts.description) declares bindings in modules \(facts.bindingModules) beside its own \(facts.module)")
			}
			// Check 29.
			if !place.closesCycle {
				count(29)
				var stack = [index]
				var built = Set<String>()
				while let current = stack.popLast() {
					built.insert(places[current].builtType)
					// A fill's types are the call's fill edges', which a node's types beneath leave out.
					stack.append(contentsOf: childrenByPlace[current].filter { !places[$0].isFill })
				}
				let missing = built.subtracting(facts.typesBeneath).sorted()
				if !missing.isEmpty {
					add(29, "place \(index) \(place.declaration)'s subtree builds \(missing) that its node's types beneath lack")
				}
			}
			// Check 28.
			let fillChildren = childrenByPlace[index].filter { places[$0].isFill }
			if !fillChildren.isEmpty {
				count(28)
				let fillTargets = zip(facts.edges, facts.edgeFacts).filter(\.1.isFill).map(\.0)
				if fillChildren.count > facts.fillCount || fillChildren.contains(where: { places[$0].node.map { !fillTargets.contains($0) } ?? true }) {
					add(28, "place \(index) \(place.declaration) passes \(fillChildren.count) fills where its node passes \(facts.fillCount)")
				}
				// Check 37.
				for fillChild in fillChildren {
					guard let fillKey = places[fillChild].fillKey, let edge = facts.edgeFacts.first(where: { $0.isFill && $0.fillKey == fillKey }) else { continue }
					count(37)
					if places[fillChild].fillBuildsInSendableFunction != edge.fillBuildsInSendableFunction {
						add(37, "place \(index) \(place.declaration) builds fill \(places[fillChild].declaration) in a `@Sendable` function \(places[fillChild].fillBuildsInSendableFunction.map { "\($0)" } ?? "unrecorded") where the facts say \(edge.fillBuildsInSendableFunction) (the seam takes it `@Sendable` \(edge.fillHoleIsSendable))")
					}
					// Check 39.
					count(39)
					if places[fillChild].fillHandedMemos != edge.fillHandedMemos {
						add(39, "place \(index) \(place.declaration) hands fill \(places[fillChild].declaration) the memos \(places[fillChild].fillHandedMemos.map { "\($0)" } ?? "unrecorded") where the facts say \(edge.fillHandedMemos)")
					}
				}
			}
			// Check 23 and 24.
			if place.closesCycle, let closedOn = closedOnPlace(index), let closedOnNode = places[closedOn].node {
				count(23)
				if facts.cycleKeyID != nodes[closedOnNode].cycleKeyID {
					add(23, "closing place \(index) \(place.declaration) has cycle identity \(facts.cycleKeyID) where the place it closes on has \(nodes[closedOnNode].cycleKeyID)")
				} else if closedOnNode == node {
					if let parent = place.parent, let parentNode = places[parent].node, let edge = nodes[parentNode].edges.firstIndex(of: node), !nodes[parentNode].edgeFacts[edge].isCallEdge {
						add(23, "closing place \(index) \(place.declaration) closes on its own node by an edge that is no call edge")
					}
				} else {
					count(24)
					if facts.twin < 0 {
						add(24, "closing place \(index) \(place.declaration) closes on node \(closedOnNode), another node of its identity, where its node has no twin")
					}
				}
			}
			guard !place.closesCycle else { continue }
			// Check 11.
			let childEdges = Array(zip(facts.edges, facts.edgeFacts).filter { !$0.1.isFill }.enumerated())
			count(11)
			if generator.childCount != childEdges.count || generator.childLabels != childEdges.map({ nodes[$0.element.0].label }) {
				add(11, "place \(index) \(place.declaration) builds children \(generator.childLabels) where its node lists \(childEdges.map { nodes[$0.element.0].label })")
				continue
			}
			// Check 12 and 13.
			let expectedOrder = childEdges.sorted { $0.element.1.buildPosition < $1.element.1.buildPosition }.map(\.offset)
			// A mock root orders its children by what its pins pass `nil` too (`MockReceivesPassedNil`), which the node's
			// receives leave to the variants.
			let isExplainedOrder = explained || report.forMockGeneration && place.parent == nil
			count(isExplainedOrder ? 13 : 12)
			// A child that lists a property a sibling before it lists is never built, and follows those built.
			if Array(expectedOrder.prefix(generator.orderedIndices.count)) != generator.orderedIndices {
				add(isExplainedOrder ? 13 : 12, "place \(index) \(place.declaration) builds its children \(generator.childLabels) in order \(generator.orderedIndices) where its node's positions give \(expectedOrder)")
			}
			// Check 14 and 15.
			let expectedLoops = childEdges.map(\.element.1.loop)
			let generatorLoops = generator.loopByChildIndex.map { $0 < 0 ? -1 : childEdges[$0].element.1.buildPosition }
			count(explained ? 15 : 14)
			if expectedLoops != generatorLoops {
				add(explained ? 15 : 14, "place \(index) \(place.declaration) has loops \(generatorLoops) where its node's edges have \(expectedLoops)")
			}
			// Check 25.
			count(25)
			let childBindings = generator.orderedIndices.map { child -> String in
				let bindingIndex = childEdges[child].element.1.bindingsBefore
				return bindingIndex < facts.bindings.count ? String(facts.bindings[bindingIndex].prefix { $0 != ":" }) : ""
			}
			let orderedLabels = generator.orderedIndices.map { generator.childLabels[$0] }
			if childBindings != orderedLabels {
				add(25, "place \(index) \(place.declaration) binds its children \(orderedLabels) where its node's bindings give \(childBindings)")
			}
			// Check 16 and 17.
			// A node on a cycle receives what its whole cycle receives, a fixed point no one place of it need reach.
			let isExplainedReceive = explained || report.forMockGeneration || facts.isOnCycle
			count(isExplainedReceive ? 17 : 16)
			let receiveDifferences = [
				("received", generator.received, facts.received),
				("required", generator.required, facts.required),
				("only if available", generator.onlyIfAvailableUnwrapped, facts.onlyIfAvailableUnwrapped),
				("through an alias", generator.requiredAliasFulfilling, facts.requiredAliasFulfilling),
			].filter { spellingsOfOneType($0.1) != spellingsOfOneType($0.2) }
			if !receiveDifferences.isEmpty {
				// Explained only where the node's union, a fixed point over every build of the type, holds what the place's
				// generator receives: a place on a cycle, beneath one that closes a cycle, or built for a mock sees less,
				// never more.
				// A label one receiver requires is required (`collectReceivedProperties`), so a place that receives it only if
				// available where the union requires it sees less too.
				// A fill beneath adds what its tree reads, in any form its tree reads it: the caller hands it a wrapper of a
				// value it declares, or a value whose wrapper the fill reads.
				let fillReads = Set(fillNodes.flatMap { nodes[$0].received + nodes[$0].required + nodes[$0].onlyIfAvailableUnwrapped + nodes[$0].requiredAliasFulfilling })
				let fillLabels = Set(fillReads.map { String($0.prefix { $0 != ":" }) })
				let requiredUnwrapped = spellingsOfOneType(facts.required).map { $0.hasSuffix("?") ? String($0.dropLast()) : $0 }
				let isSubset = receiveDifferences.allSatisfy { name, generatorSet, nodeSet in
					let nodeHolds = name == "only if available" ? Set(spellingsOfOneType(nodeSet)).union(requiredUnwrapped) : Set(spellingsOfOneType(nodeSet))
					return Set(spellingsOfOneType(generatorSet)).subtracting(nodeHolds).allSatisfy { fillLabels.contains(String($0.prefix { $0 != ":" })) }
				}
				let differences = receiveDifferences.map { "\($0.0) \($0.1) where its node's union is \($0.2)" }.joined(separator: ", ")
				add(isExplainedReceive && isSubset ? 17 : 16, "place \(index) \(place.declaration) receives \(differences)")
			}
			// Check 36. The fold along every edge counts what the fills beneath read, as the generator's required receives do.
			if !subtreeClosesCycle[index], !isInsideFill[index], !report.forMockGeneration, !facts.isOnCycle {
				count(36)
				if spellingsOfOneType(generator.required) != spellingsOfOneType(facts.requiredIncludingFills) {
					add(36, "place \(index) \(place.declaration) requires \(generator.required) where its node's fold including fills is \(facts.requiredIncludingFills)")
				}
			}
			// Check 18 and 19.
			count(explained ? 19 : 18)
			if generator.typesDeclaredEscaping != facts.typesDeclaredEscaping {
				add(explained ? 19 : 18, "place \(index) \(place.declaration) declares \(generator.typesDeclaredEscaping) escaping where its node's union is \(facts.typesDeclaredEscaping)")
			}
			// Check 42.
			count(42)
			if generator.buildsInSendableFunction != facts.buildsInSendableFunction {
				add(42, "place \(index) \(place.declaration) builds in a `@Sendable` function \(generator.buildsInSendableFunction) where its node's column says \(facts.buildsInSendableFunction)")
			}
			// Check 20 and 21.
			if let parent = place.parent, let parentNode = places[parent].node, let edge = nodes[parentNode].edges.firstIndex(of: node) {
				let opensSendable = ["sendableInstantiatorBuilder", "sendableLazyWrapper"].contains(nodes[parentNode].edgeFacts[edge].opens)
				count(20)
				if opensSendable, !generator.buildsInSendableFunction {
					add(20, "place \(index) \(place.declaration)'s edge opens a `@Sendable` function its generator does not build in")
				} else if !opensSendable, generator.buildsInSendableFunction {
					add(subtreeClosesCycle[index] ? 21 : 20, "place \(index) \(place.declaration) builds in a `@Sendable` function its edge does not open")
				}
			}
		}
		// Check 22. Keys compare by their bytes: Swift reads two encodings of one label as two names, which `String` equates.
		var identityByKey = [[UInt8]: Int]()
		var keyByIdentity = [Int: [UInt8]]()
		for (index, node) in nodes.enumerated() where !node.isLeaf {
			count(22)
			let key = Array(node.cycleKey.utf8)
			if let identity = identityByKey[key], identity != node.cycleKeyID {
				add(22, "node \(index) \(node.description) has identity \(node.cycleKeyID) where another of key \(node.cycleKey) has \(identity)")
			} else if let otherKey = keyByIdentity[node.cycleKeyID], otherKey != key {
				add(22, "node \(index) \(node.description) shares identity \(node.cycleKeyID) with key \(String(decoding: otherKey, as: UTF8.self))")
			}
			identityByKey[key] = node.cycleKeyID
			keyByIdentity[node.cycleKeyID] = key
		}
		// Check 30.
		var holdsHole = nodes.map { $0.kind == "hole" }
		var changed = true
		while changed {
			changed = false
			for index in nodes.indices.reversed() where !holdsHole[index] {
				for (target, edge) in zip(nodes[index].edges, nodes[index].edgeFacts) where !edge.isFill && holdsHole[target] {
					holdsHole[index] = true
					changed = true
				}
			}
		}
		for (index, node) in nodes.enumerated() {
			count(30)
			if node.holdsHoleBeneath != holdsHole[index] {
				add(30, "node \(index) \(node.description) holds a hole beneath \(node.holdsHoleBeneath) where its edges reach one \(holdsHole[index])")
			}
		}
		// Check 32.
		guard report.variantMadeAgainCalls.contains(where: { !$0.isEmpty }) else { return }
		var edgeCallersByVariant = [[Int]](repeating: [], count: report.variantCalls.count)
		for (caller, calls) in report.variantCalls.enumerated() {
			for callee in calls {
				edgeCallersByVariant[callee].append(caller)
			}
		}
		for (maker, calls) in report.variantMadeAgainCalls.enumerated() {
			let makerNode = nodes[report.variantNodes[maker]]
			for (member, callee) in zip(report.variantMadeAgain[maker], calls) {
				count(32)
				let parents = edgeCallersByVariant[maker]
				if parents.isEmpty {
					add(32, "v\(maker) of \(makerNode.description) makes again v\(callee) and no body calls it at an edge")
				}
				for parent in parents {
					let parentNode = nodes[report.variantNodes[parent]]
					for (edge, target) in parentNode.edges.enumerated() where target == member && report.variantCalls[parent][edge] != callee {
						add(32, "v\(maker) of \(makerNode.description) makes again v\(callee) of node \(member), where its parent v\(parent) calls v\(report.variantCalls[parent][edge])")
					}
				}
			}
		}
	}

	/// The properties as one type: the columns intern a property's first spelling, while the generator's sets keep the most
	/// explicit (`insertKeepingMostExplicitSpelling`), and `TypeDescription`'s `==` reads `any P` as `P` and
	/// `throws(any Error)` as `throws`.
	private static func spellingsOfOneType(_ properties: [String]) -> [String] {
		properties.map { property in
			property
				.replacingOccurrences(of: #"(?<![A-Za-z0-9_])any "#, with: "", options: .regularExpression)
				.replacingOccurrences(of: "throws(Error)", with: "throws")
		}.sorted()
	}

	/// Appends `line` to the file at `path`, creating it, for a sweep's log.
	static func append(_ line: String, toFileAt path: String) {
		let descriptor = open(path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
		guard descriptor >= 0 else { return }
		defer { close(descriptor) }
		let bytes = Array(line.utf8)
		_ = bytes.withUnsafeBufferPointer { write(descriptor, $0.baseAddress, $0.count) }
	}
}
