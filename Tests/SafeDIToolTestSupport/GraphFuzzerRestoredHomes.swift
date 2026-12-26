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

/// A run's generated mock files with every home (`__safeDI_mockBuilder…`) put back as the local functions of each
/// `mock()` that reaches it, from the claims the run recorded (`MockHomeClaimsObservation`): the projection the
/// `review-expectation-diffs` skill's `restoreHomes` makes. Two runs whose mocks build alike, but whose homes one module
/// places in other files, or gains or loses where a mock needs one, project to the same text, while a value built
/// otherwise inside a home stays a difference. A file the claims do not fit is returned as it is.
///
/// A `mock()` written from its types' bodies records no claims: a function its module's mocks share is the function the
/// `mock()` would declare itself, but for what it reads from around it, so its homes are written out from the text alone
/// (`writingOutHomes(of:declared:)`).
enum GraphFuzzerRestoredHomes {
	/// `files`, each with its homes put back, from `claimsByType`, the claims of each mocked type's `mock()` by the type's
	/// spelling. A home is read from the file that declares it, whichever file of `files` that is.
	static func restoring(_ files: [String: String], claimsByType: [String: MockHomeClaims]) -> [String: String] {
		let declared = declaredHomes(in: files.keys.sorted().compactMap { files[$0] })
		var restored = [String: String]()
		for (name, text) in files {
			let withClaimedHomes = restoring(text, claimsByType: claimsByType, declared: declared)
			let recordsClaims = ExpectationRecording.homeClaims(of: text, among: claimsByType)?.contains { $0.skip != true } ?? false
			restored[name] = passingOverridesInPlace(recordsClaims ? withClaimedHomes : writingOutHomes(of: withClaimedHomes, declared: declared))
		}
		return restored
	}

	/// `text` with each local function of a `mock()` that takes its overrides as its last parameter, `safeDIOverrides`,
	/// where every call of it in that `mock()` hands one read of the mock's overrides (`safeDIOverrides.t1Builder`),
	/// reading that read in its body in place of the parameter, and its calls handing nothing for it; and a wrapper
	/// (an instantiator, erased or not, or a `LazilyInstantiated`) whose closure only calls such a function with no
	/// argument made of the function itself. A home's
	/// local functions take what they build from as a parameter, since the home is handed its configuration, while the
	/// `mock()` without homes reads its overrides where it declares the function; the two build alike.
	static func passingOverridesInPlace(_ text: String) -> String {
		var lines = text.components(separatedBy: "\n")
		var index = 0
		while index < lines.count {
			guard matches(mockMember, lines[index].trimmingCharacters(in: .whitespaces)), matches(mockName, lines[index]) else {
				index += 1
				continue
			}
			while index < lines.count, !lines[index].trimmingTrailingWhitespace.hasSuffix("{") {
				index += 1
			}
			var end = index + 1
			while end < lines.count, lines[end] != "    }" {
				end += 1
			}
			guard end < lines.count else { return text }
			let body = (try? overridesPassedInPlace(in: Array(lines[(index + 1)..<end]))) ?? Array(lines[(index + 1)..<end])
			lines.replaceSubrange((index + 1)..<end, with: body)
			index += body.count + 2
		}
		let joined = lines.joined(separator: "\n")
		return handingFunctionsThatTakeNothing(joined)
	}

	private static func overridesPassedInPlace(in body: [String]) throws -> [String] {
		var body = body
		var changed = true
		while changed {
			changed = false
			// Each local function that takes overrides, by the lines it spans: a call inside one reads that function's
			// overrides, not the mock's, so only the calls outside every such function decide a read.
			var functions = [(start: Int, end: Int, header: NSTextCheckingResult)]()
			for (start, line) in body.enumerated() {
				guard let header = localFunctionWithOverrides.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)) else { continue }
				var end = start + 1
				while end < body.count, body[end] != "        }" {
					end += 1
				}
				guard end < body.count else { throw ClaimsDoNotFit.unexpected }
				functions.append((start, end, header))
			}
			let outside = body.indices.filter { index in !functions.contains { $0.start <= index && index <= $0.end } }.map { body[$0] }.joined(separator: "\n")
			for (start, end, header) in functions {
				let line = body[start]
				let name = (line as NSString).substring(with: header.range(at: 1))
				// A call inside another function that still takes overrides hands a read of that function's overrides, which
				// is not yet one of the mock's: the calls outside decide only once no such call is left, or a call there keeps
				// handing an argument the function no longer takes.
				let calledInsideAnother = functions.contains { other in
					other.start != start && body[(other.start + 1)..<other.end].contains { matches(callOf(name), $0) }
				}
				guard !calledInsideAnother else { continue }
				// A function beneath it that takes overrides of its own would read the substituted name as its own.
				guard !body[(start + 1)..<end].contains(where: { $0.contains("safeDIOverrides:") && $0.contains("func ") }), let read = singleOverridesArgument(ofCallsOf: name, in: outside) else { continue }
				// The overrides' type can be a function type, whose commas and `->` the parameters are split around.
				var parameters = topLevelParts(of: (line as NSString).substring(with: header.range(at: 2)))
				guard parameters.last?.hasPrefix("safeDIOverrides: ") == true else { continue }
				parameters.removeLast()
				body[start] = (line as NSString).replacingCharacters(in: header.range(at: 2), with: parameters.joined(separator: ", "))
				for inner in (start + 1)..<end {
					body[inner] = overridesParameter.stringByReplacingMatches(in: body[inner], range: NSRange(location: 0, length: (body[inner] as NSString).length), withTemplate: NSRegularExpression.escapedTemplate(for: read))
				}
				let escapedRead = NSRegularExpression.escapedPattern(for: read)
				let handedOverrides = expression("(\\b\(NSRegularExpression.escapedPattern(for: name))\\((?:[^()]|\\([^()]*\\))*?)(?:, )?safeDIOverrides: \(escapedRead)\\)")
				body = body.map { handedOverrides.stringByReplacingMatches(in: $0, range: NSRange(location: 0, length: ($0 as NSString).length), withTemplate: "$1)") }
				changed = true
				break
			}
		}
		return body
	}

	/// `text` with each builder whose closure only calls a local function that takes nothing handed that function itself.
	private static func handingFunctionsThatTakeNothing(_ text: String) -> String {
		zeroArgumentInstantiator.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: (text as NSString).length), withTemplate: "$1($2)")
	}

	/// The one read of the mock's overrides every call of `name` in `text` hands as its last argument, `safeDIOverrides`;
	/// `nil` where `text` calls it otherwise, hands two reads, or never calls it.
	private static func singleOverridesArgument(ofCallsOf name: String, in text: String) -> String? {
		let nsText = text as NSString
		let calls = expression("(?<![\\w.])\(NSRegularExpression.escapedPattern(for: name))\\(").matches(in: text, range: NSRange(location: 0, length: nsText.length))
		var reads = Set<String>()
		for call in calls {
			var depth = 1
			var position = call.range.location + call.range.length
			let start = position
			while position < nsText.length, depth > 0 {
				let character = nsText.character(at: position)
				if character == 40 {
					depth += 1
				} else if character == 41 {
					depth -= 1
				}
				position += 1
			}
			guard depth == 0, let last = topLevelParts(of: nsText.substring(with: NSRange(location: start, length: position - 1 - start))).last, let read = overridesArgument.firstMatch(in: last, range: NSRange(location: 0, length: (last as NSString).length)) else { return nil }
			reads.insert((last as NSString).substring(with: read.range(at: 1)))
		}
		guard reads.count == 1 else { return nil }
		return reads.first
	}

	/// `text`, a mock file with its homes put back, with each `mock()`'s builder functions in one form whichever places
	/// share them: each local bound to one read of the mock's overrides (`let __safeDI_x__safeDIBuilder =
	/// safeDIOverrides.x`) read in place, each local function that takes its overrides and that the `mock()`'s calls hand
	/// several reads split into one copy per read, named `__safeDI_` and the read's last field as a function of one place
	/// is, with every function then reading its read in place (`passingOverridesInPlace(_:)`), and the `mock()`'s local
	/// functions declared last, in name order. A module decides which places share a builder function from every mock it
	/// generates, so a root's mock can make two places of one drawn mock share one function where the corpus's mock
	/// declares one each, or read an override through a local where the corpus's mock hands it: each copy builds what the
	/// shared function builds for its read, and a local function builds nothing where it is declared (base corpus seeds
	/// 1544 and 1633).
	static func splittingSharedBuilderFunctions(_ text: String) -> String {
		let inPlace = passingOverridesInPlace(transformingMockBodies(of: text, readingOverridesLocalsInPlace))
		return transformingMockBodies(of: passingOverridesInPlace(transformingMockBodies(of: inPlace) { try splittingFunctionsHandedSeveralReads(in: $0) }), declaringLocalFunctionsLast)
	}

	/// `text` with the body of each `mock()` it declares transformed by `transform`, or as it is where `transform` throws.
	private static func transformingMockBodies(of text: String, _ transform: ([String]) throws -> [String]) -> String {
		var lines = text.components(separatedBy: "\n")
		var index = 0
		while index < lines.count {
			guard matches(mockMember, lines[index].trimmingCharacters(in: .whitespaces)), matches(mockName, lines[index]) else {
				index += 1
				continue
			}
			while index < lines.count, !lines[index].trimmingTrailingWhitespace.hasSuffix("{") {
				index += 1
			}
			var end = index + 1
			while end < lines.count, lines[end] != "    }" {
				end += 1
			}
			guard end < lines.count else { return text }
			let body = (try? transform(Array(lines[(index + 1)..<end]))) ?? Array(lines[(index + 1)..<end])
			lines.replaceSubrange((index + 1)..<end, with: body)
			index += body.count + 2
		}
		return lines.joined(separator: "\n")
	}

	/// `body` without each local the `mock()` binds to one read of its overrides, that read written where the local was.
	private static func readingOverridesLocalsInPlace(_ body: [String]) -> [String] {
		var body = body
		while let index = body.firstIndex(where: { matches(overridesLocal, $0) }) {
			let line = body[index]
			guard let name = firstGroup(of: overridesLocal, in: line), let read = secondGroup(of: overridesLocal, in: line) else { break }
			body.remove(at: index)
			let use = expression("(?<![\\w.])\(NSRegularExpression.escapedPattern(for: name))(?!\\w)")
			body = body.map { use.stringByReplacingMatches(in: $0, range: NSRange(location: 0, length: ($0 as NSString).length), withTemplate: NSRegularExpression.escapedTemplate(for: read)) }
		}
		return body
	}

	/// `body` with each local function that takes its overrides, whose calls outside every such function each hand one
	/// read of the mock's overrides but not all the same read, declared once per read: each copy named `__safeDI_` and the
	/// read's last field, taking the read as before, and each call calling the copy of the read it hands.
	private static func splittingFunctionsHandedSeveralReads(in body: [String]) throws -> [String] {
		var body = body
		var functions = [(start: Int, end: Int, name: String)]()
		for (start, line) in body.enumerated() {
			guard let name = firstGroup(of: localFunctionWithOverrides, in: line) else { continue }
			var end = start + 1
			while end < body.count, body[end] != "        }" {
				end += 1
			}
			guard end < body.count else { throw ClaimsDoNotFit.unexpected }
			functions.append((start, end, name))
		}
		let outside = body.indices.filter { index in !functions.contains { $0.start <= index && index <= $0.end } }.map { body[$0] }.joined(separator: "\n")
		for (start, end, name) in functions.reversed() {
			let calledInsideAnother = functions.contains { other in
				other.start != start && body[(other.start + 1)..<other.end].contains { matches(callOf(name), $0) }
			}
			guard !calledInsideAnother, singleOverridesArgument(ofCallsOf: name, in: outside) == nil, let reads = overridesArguments(ofCallsOf: name, in: outside), reads.count > 1 else { continue }
			let declaration = Array(body[start...end])
			var copies = [String]()
			for read in reads {
				guard let field = read.split(separator: ".").last else { throw ClaimsDoNotFit.unexpected }
				let copyName = "__safeDI_\(field)"
				copies.append(contentsOf: [declaration[0].replacingOccurrences(of: "func \(name)(", with: "func \(copyName)(")] + declaration.dropFirst())
				let handed = expression("(?<![\\w.])\(NSRegularExpression.escapedPattern(for: name))\\(((?:[^()]|\\([^()]*\\))*?)safeDIOverrides: \(NSRegularExpression.escapedPattern(for: read))\\)")
				body = body.map { handed.stringByReplacingMatches(in: $0, range: NSRange(location: 0, length: ($0 as NSString).length), withTemplate: NSRegularExpression.escapedTemplate(for: copyName) + "($1safeDIOverrides: " + NSRegularExpression.escapedTemplate(for: read) + ")") }
			}
			body.replaceSubrange(start...end, with: copies)
		}
		return body
	}

	/// Every read of the mock's overrides the calls of `name` in `text` hand as their last argument, `safeDIOverrides`,
	/// in the order of their first call; `nil` where a call hands something else.
	private static func overridesArguments(ofCallsOf name: String, in text: String) -> [String]? {
		let nsText = text as NSString
		var reads = [String]()
		for call in callOf(name).matches(in: text, range: NSRange(location: 0, length: nsText.length)) {
			var depth = 1
			var position = call.range.location + call.range.length
			let start = position
			while position < nsText.length, depth > 0 {
				let character = nsText.character(at: position)
				if character == 40 {
					depth += 1
				} else if character == 41 {
					depth -= 1
				}
				position += 1
			}
			guard depth == 0, let last = topLevelParts(of: nsText.substring(with: NSRange(location: start, length: position - 1 - start))).last, let read = firstGroup(of: overridesArgument, in: last) else { return nil }
			if !reads.contains(read) {
				reads.append(read)
			}
		}
		return reads
	}

	/// `body` with its local functions at the `mock()`'s own level moved after its other lines, in name order.
	private static func declaringLocalFunctionsLast(_ body: [String]) throws -> [String] {
		var functions = [(name: String, lines: [String])]()
		var rest = [String]()
		var index = 0
		while index < body.count {
			guard let name = firstGroup(of: localFunction, in: body[index]) else {
				rest.append(body[index])
				index += 1
				continue
			}
			var end = index + 1
			while end < body.count, body[end] != "        }" {
				end += 1
			}
			guard end < body.count else { throw ClaimsDoNotFit.unexpected }
			functions.append((name, Array(body[index...end])))
			index = end + 1
		}
		return rest + functions.sorted { $0.name < $1.name }.flatMap(\.lines)
	}

	/// `text` with its homes put back; `text` itself where it declares no home and none of its `mock()`s calls one, or
	/// where the claims do not fit it.
	static func restoring(_ text: String, claimsByType: [String: MockHomeClaims], declared: [HomeKey: [String]]) -> String {
		guard let worlds = ExpectationRecording.homeClaims(of: text, among: claimsByType) else { return text }
		return (try? restoring(text, worlds: worlds, declared: declared)) ?? text
	}

	struct HomeKey: Hashable {
		let type: String
		let home: String
	}

	/// Every home `texts` declare, by extended type and home name: the lines of its declaration, header to `    }`.
	static func declaredHomes(in texts: [String]) -> [HomeKey: [String]] {
		var homes = [HomeKey: [String]]()
		for text in texts {
			let lines = text.components(separatedBy: "\n")
			var extensionType: String?
			var index = 0
			while index < lines.count {
				if let type = firstGroup(of: extensionHeader, in: lines[index]) {
					extensionType = type
				}
				if let home = firstGroup(of: homeHeader, in: lines[index]), let extensionType {
					var end = index + 1
					while end < lines.count, lines[end] != "    }" {
						end += 1
					}
					homes[HomeKey(type: extensionType, home: home)] = Array(lines[index...min(end, lines.count - 1)])
					index = end
				}
				index += 1
			}
		}
		return homes
	}

	private enum ClaimsDoNotFit: Error {
		case unexpected
	}

	private static func restoring(_ text: String, worlds: [ExpectationRecording.RecordedHomeClaims], declared: [HomeKey: [String]]) throws -> String {
		let lines = text.components(separatedBy: "\n")
		var kept = [String]()
		var index = 0
		while index < lines.count {
			if matches(homeHeader, lines[index]) {
				while index < lines.count, lines[index] != "    }" {
					index += 1
				}
				index += 1
				continue
			}
			kept.append(lines[index])
			index += 1
		}
		var remainingWorlds = worlds[...]
		var result = [String]()
		index = 0
		while index < kept.count {
			let trimmed = kept[index].trimmingCharacters(in: .whitespaces)
			guard matches(mockMember, trimmed), matches(mockName, kept[index]) else {
				result.append(kept[index])
				index += 1
				continue
			}
			let start = index
			while index < kept.count, !kept[index].trimmingTrailingWhitespace.hasSuffix("{") {
				index += 1
			}
			guard index < kept.count else { throw ClaimsDoNotFit.unexpected }
			let signature = Array(kept[start...index])
			var end = index + 1
			while end < kept.count, kept[end] != "    }" {
				end += 1
			}
			guard end < kept.count else { throw ClaimsDoNotFit.unexpected }
			var body = Array(kept[(index + 1)..<end])
			index = end + 1
			guard let world = remainingWorlds.popFirst() else { throw ClaimsDoNotFit.unexpected }
			let order: [[String]]
			let calls: [String]
			let homes: [String: MockHomeClaims.Home]
			// A `mock()` that is one call of its own type's home claims nothing more (`callsOwnHome`): the home's body is
			// written out as the `mock()`'s, as for a world that recorded no claims.
			if world.skip != true, world.callsOwnHome != true, let worldOrder = world.order, let worldCalls = world.calls, let worldHomes = world.homes {
				(order, calls, homes) = (worldOrder, worldCalls, worldHomes)
			} else if let ownHome = try ownHomeInlined(body, declared: declared) {
				// The items before the call that the claims keep as written (`prefix`) are no items of the order.
				(body, order, calls, homes) = (ownHome.body, Array(ownHome.order.dropFirst(world.prefix ?? 0)), ownHome.calls, ownHome.homes)
			} else {
				result += signature + body + ["    }"]
				continue
			}
			var capturedCount = [HomeKey: Int]()
			for claim in homes.values {
				capturedCount[HomeKey(type: claim.type, home: claim.home)] = claim.captures.count
			}
			var bodyCalls = calls[...]
			let items = body.isEmpty ? [] : try bodyItems(of: try callsRestored(in: body.joined(separator: "\n"), names: &bodyCalls, capturedCount: capturedCount).components(separatedBy: "\n"))
			let prefix = world.skip == true ? 0 : world.prefix ?? 0
			guard prefix <= items.count else { throw ClaimsDoNotFit.unexpected }
			var newBody = items.prefix(prefix).flatMap(\.lines)
			var statements = items.dropFirst(prefix).filter { $0.functionName == nil }.map(\.lines)[...]
			var functions = [String: [String]]()
			var functionNames = [String]()
			for item in items.dropFirst(prefix) {
				if let name = item.functionName {
					functions[name] = item.lines
					functionNames.append(name)
				}
			}
			var listedFunctionNames = Set<String>()
			var restoredFunctions = [String: [String]]()
			for name in homes.keys.sorted() {
				guard let claim = homes[name], let declaration = declared[HomeKey(type: claim.type, home: claim.home)], declaration.count >= 2 else { throw ClaimsDoNotFit.unexpected }
				// The home is read from the output that declares it, never from the claim, which only names it.
				guard claim.declaration == declaration.joined(separator: "\n"), let parameters = secondGroup(of: homeHeader, in: declaration[0]) else { throw ClaimsDoNotFit.unexpected }
				var homeCalls = claim.calls[...]
				var homeText = try callsRestored(in: declaration[1..<(declaration.count - 1)].joined(separator: "\n"), names: &homeCalls, capturedCount: capturedCount)
				homeText = renaming(homeText, by: claim.renamed)
				var own = [String]()
				for item in try bodyItems(of: homeText.components(separatedBy: "\n")) {
					if let functionName = item.functionName {
						// A home's function that reads the overrides the home is handed, or that differs from a function of its
						// name another home or the `mock()` itself declares, stays inside the function the home is put back as: side by side in the
						// `mock()`, it would read the mock's overrides, or be taken for the other home's function.
						let readsHomesOverrides = item.lines.dropFirst().contains { matches(overridesParameter, $0) } && !item.lines[0].contains("safeDIOverrides: ")
						let sideBySide = restoredFunctions[functionName] ?? functions[functionName]
						if !readsHomesOverrides, sideBySide == nil {
							restoredFunctions[functionName] = item.lines
						} else if readsHomesOverrides || sideBySide != item.lines {
							own += item.lines.map { $0.isEmpty ? $0 : "    " + $0 }
						}
					} else {
						// A home's own body is one level further out than the local function it restores.
						own += item.lines.map { $0.isEmpty ? $0 : "    " + $0 }
					}
				}
				let ownParameters = topLevelParts(of: parameters).dropFirst(claim.captures.count)
				restoredFunctions[name] = ["        func \(name)(\(ownParameters.joined(separator: ", "))) -> \(claim.type) {"] + own + ["        }"]
			}
			for entry in order {
				switch entry.first {
				case "S":
					guard let statement = statements.popFirst() else { throw ClaimsDoNotFit.unexpected }
					newBody += statement
				case "K":
					// A function the claims list as kept that only a home the `mock()` calls declares, which declares the
					// function its row reaches beneath the home, is put back from that home.
					guard entry.count == 2, let function = functions[entry[1]] ?? restoredFunctions[entry[1]] else { throw ClaimsDoNotFit.unexpected }
					listedFunctionNames.insert(entry[1])
					newBody += function
				default:
					guard entry.count == 2, let function = restoredFunctions[entry[1]] else { throw ClaimsDoNotFit.unexpected }
					newBody += function
				}
			}
			// A function of the `mock()`'s own that the claims, read from the world without homes, name otherwise (a copy the
			// world without homes shares with a row a home now builds) stays, after the items the claims list.
			for name in functionNames where !listedFunctionNames.contains(name) {
				newBody += functions[name] ?? []
			}
			// The statements after the items the claims list, such as the `return`, stay as they are.
			newBody += statements.flatMap(\.self)
			result += signature + newBody + ["    }"]
		}
		guard remainingWorlds.isEmpty else { throw ClaimsDoNotFit.unexpected }
		return withoutEmptiedHomeBlocks(result.joined(separator: "\n"))
	}

	/// The body of a `mock()` that is one call of its own type's home (`MockHomes.ownHomeCall(of:fields:indent:)`), handing
	/// it each member of its overrides as it is, as the `mock()` declared without homes writes it: the home's body, whose
	/// last statement builds the type itself where the configuration, which takes no builder, would call one; with the
	/// claims that put back each home that body calls. `nil` where the body is no such call. A `mock()` that calls its own
	/// home records no claims, so each home call beneath it is named as the `mock()` without homes names its function,
	/// `__safeDI_` and the configuration's field the call reads, and captures the labels the call hands it as themselves.
	private static func ownHomeInlined(_ body: [String], declared: [HomeKey: [String]]) throws -> (body: [String], order: [[String]], calls: [String], homes: [String: MockHomeClaims.Home])? {
		// The call is the body's last line, after the statements that bind the values the home captures, each handed under
		// its own name (a root that promotes them first), or the `mock()`'s own parameters, which it hands the same way.
		guard let last = body.last, let call = ownHomeCall.firstMatch(in: last, range: NSRange(location: 0, length: (last as NSString).length)) else { return nil }
		let line = last as NSString
		let prefix = Array(body.dropLast())
		let key = HomeKey(type: line.substring(with: call.range(at: 1)), home: line.substring(with: call.range(at: 2)))
		for argument in topLevelParts(of: line.substring(with: call.range(at: 4))) {
			guard matches(forwardedField, argument) else { throw ClaimsDoNotFit.unexpected }
		}
		guard let declaration = declared[key], declaration.count >= 3 else { throw ClaimsDoNotFit.unexpected }
		var inlined = Array(declaration[1..<(declaration.count - 1)])
		let built = inlined[inlined.count - 1] as NSString
		guard let build = unconfiguredBuild.firstMatch(in: inlined[inlined.count - 1], range: NSRange(location: 0, length: built.length)) else { throw ClaimsDoNotFit.unexpected }
		inlined[inlined.count - 1] = "        return " + built.substring(with: build.range(at: 1))
		var homes = [String: MockHomeClaims.Home]()
		// The `mock()` without homes binds the values its functions capture before it declares them.
		var order = try bodyItems(of: prefix).map { $0.functionName.map { ["K", $0] } ?? ["S"] }
		func claimHomes(calledIn text: String) throws -> [String] {
			var names = [String]()
			let nsText = text as NSString
			for match in homeCall.matches(in: text, range: NSRange(location: 0, length: nsText.length)) {
				let calledKey = HomeKey(type: nsText.substring(with: match.range(at: 1)), home: nsText.substring(with: match.range(at: 2)))
				var position = match.range.location + match.range.length
				var captures = [String]()
				while let argument = capturedArgument.firstMatch(in: text, options: .anchored, range: NSRange(location: position, length: nsText.length - position)) {
					captures.append(nsText.substring(with: argument.range(at: 1)))
					position = argument.range.location + argument.range.length
				}
				guard let field = configurationField.firstMatch(in: text, options: .anchored, range: NSRange(location: position, length: nsText.length - position)), let calledDeclaration = declared[calledKey], calledDeclaration.count >= 2 else { throw ClaimsDoNotFit.unexpected }
				let name = "__safeDI_" + nsText.substring(with: field.range(at: 1))
				names.append(name)
				guard homes[name] == nil else { continue }
				let calledText = calledDeclaration[1..<(calledDeclaration.count - 1)].joined(separator: "\n")
				homes[name] = MockHomeClaims.Home(type: calledKey.type, home: calledKey.home, declaration: calledDeclaration.joined(separator: "\n"), captures: captures, calls: [], renamed: [:])
				let nestedCalls = try claimHomes(calledIn: calledText)
				homes[name] = MockHomeClaims.Home(type: calledKey.type, home: calledKey.home, declaration: calledDeclaration.joined(separator: "\n"), captures: captures, calls: nestedCalls, renamed: [:])
				// The `mock()` without homes declares each function a home declares, then the function the home stands for.
				for item in try bodyItems(of: calledText.components(separatedBy: "\n")) {
					if let functionName = item.functionName, !order.contains(["R", functionName]) {
						order.append(["R", functionName])
					}
				}
				order.append(["R", name])
			}
			return names
		}
		let calls = try claimHomes(calledIn: inlined.joined(separator: "\n"))
		for item in try bodyItems(of: inlined) {
			order.append(item.functionName.map { ["K", $0] } ?? ["S"])
		}
		return (prefix + inlined, order, calls, homes)
	}

	/// `text`, a file whose `mock()`s record no claims, without the homes it declares, and with each home a `mock()` reaches
	/// declared in that `mock()` as a local function, named `__safeDI_` and the last field its first call reads, whose
	/// calls call it. The homes' own local functions stand beside it. `text` itself where a `mock()` calls a home `declared`
	/// does not hold, or two functions of one name differ.
	private static func writingOutHomes(of text: String, declared: [HomeKey: [String]]) -> String {
		var fits = true
		let written = transformingMockBodies(of: text) { body in
			do {
				return try writingOutHomes(calledIn: body, declared: declared)
			} catch {
				fits = false
				throw error
			}
		}
		guard fits else { return text }
		var kept = [String]()
		var isInsideHome = false
		for line in written.components(separatedBy: "\n") {
			isInsideHome = isInsideHome || matches(homeHeader, line)
			if !isInsideHome {
				kept.append(line)
			}
			if line == "    }" {
				isInsideHome = false
			}
		}
		return withoutEmptiedHomeBlocks(kept.joined(separator: "\n"))
	}

	private static func writingOutHomes(calledIn body: [String], declared: [HomeKey: [String]]) throws -> [String] {
		var functions = [String: [String]]()
		var written = [String]()
		var nameByHome = [HomeKey: String]()
		for item in try bodyItems(of: body) {
			if let name = item.functionName {
				functions[name] = item.lines
			}
		}

		func declare(_ name: String, _ lines: [String]) throws {
			guard let sideBySide = functions[name] else {
				functions[name] = lines
				written += lines
				return
			}
			guard sideBySide == lines else { throw ClaimsDoNotFit.unexpected }
		}

		func callingLocalFunctions(_ text: String) throws -> String {
			let nsText = text as NSString
			var output = ""
			var position = 0
			for match in sharedHomeCall.matches(in: text, range: NSRange(location: 0, length: nsText.length)) {
				let key = HomeKey(type: nsText.substring(with: match.range(at: 1)), home: nsText.substring(with: match.range(at: 2)))
				let rest = nsText.substring(from: match.range.location + match.range.length)
				output += nsText.substring(with: NSRange(location: position, length: match.range.location - position))
				output += try localName(of: key, calledWith: rest) + "("
				position = match.range.location + match.range.length
			}
			return output + nsText.substring(from: position)
		}

		func localName(of key: HomeKey, calledWith arguments: String) throws -> String {
			try nameByHome[key] ?? declareLocalFunction(of: key, calledWith: arguments)
		}

		func declareLocalFunction(of key: HomeKey, calledWith arguments: String) throws -> String {
			guard let declaration = declared[key], let parameters = secondGroup(of: homeHeader, in: declaration[0]), let type = declaration[0].components(separatedBy: " -> ").last else { throw ClaimsDoNotFit.unexpected }
			let field = firstGroup(of: configurationField, in: arguments.prefix { $0 != "\n" }.description) ?? key.type.components(separatedBy: ".").joined()
			// A module can give two homes one name, or a home the name of a function the `mock()` declares, each built through a
			// field of one label (base corpus seed 4077).
			let fieldName = "__safeDI_" + field
			let isTaken = nameByHome.values.contains(fieldName) || functions[fieldName].map { !$0[0].hasSuffix(" -> \(type)") } ?? false
			let name = isTaken ? fieldName + "__" + key.type.components(separatedBy: ".").joined() : fieldName
			nameByHome[key] = name
			var own = [String]()
			for item in try bodyItems(of: try callingLocalFunctions(declaration[1..<(declaration.count - 1)].joined(separator: "\n")).components(separatedBy: "\n")) {
				if let functionName = item.functionName {
					try declare(functionName, item.lines)
				} else {
					own += item.lines.map { $0.isEmpty ? $0 : "    " + $0 }
				}
			}
			try declare(name, ["        func \(name)(\(parameters)) -> \(type)"] + own + ["        }"])
			return name
		}

		let withCalls = try callingLocalFunctions(body.joined(separator: "\n")).components(separatedBy: "\n")
		return written + withCalls
	}

	/// `text`, a mock file with its homes put back, with each `mock()`'s local functions in one form whichever of them its
	/// module's mocks share: a function reading from around it each value every call of it hands under the value's own name,
	/// where no caller declares that name again, and the functions declared before the statements, in the order the
	/// `mock()` first calls them, each named by its place in that order. A shared function takes such a value as a
	/// parameter, where a local function reads what the `mock()` holds; a local function builds nothing where it is
	/// declared; and what each function builds, and with what, stays compared. A builder whose closure only calls a function
	/// that then takes nothing is handed that function, as `passingOverridesInPlace(_:)` writes it (base corpus seed 2413).
	static func declaringFunctionsAsFirstCalled(_ text: String) -> String {
		transformingMockBodies(of: text) { body in
			let items = try bodyItems(of: body)
			var functions = [String: [String]]()
			for item in items {
				if let name = item.functionName {
					guard functions.updateValue(item.lines, forKey: name) == nil else { throw ClaimsDoNotFit.unexpected }
				}
			}
			let statements = items.filter { $0.functionName == nil }.flatMap(\.lines)
			let handed = try readingValuesFromAround(functions: functions, statements: statements)
			var order = [String]()
			func visit(_ text: String) {
				let nsText = text as NSString
				for match in localName.matches(in: text, range: NSRange(location: 0, length: nsText.length)) {
					let name = nsText.substring(with: match.range(at: 1))
					guard let lines = handed.functions[name], !order.contains(name) else { continue }
					order.append(name)
					visit(lines.dropFirst().joined(separator: "\n"))
				}
			}
			visit(handed.statements.joined(separator: "\n"))
			order += handed.functions.keys.filter { !order.contains($0) }.sorted()
			let renamed = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($0.element, "__safeDI_\($0.offset)") })
			let written = renaming((order.flatMap { handed.functions[$0] ?? [] } + handed.statements).joined(separator: "\n"), by: renamed)
			return handingFunctionsThatTakeNothing(written).components(separatedBy: "\n")
		}
	}

	/// `text` with the places each `mock()` enters by number numbered in the order the `mock()` names them. A module numbers
	/// the places of its mocks' loops once, for all of its mocks in the order of their names, so a renaming of types gives a
	/// place another number, and only which calls name the same place says what a mock builds. A call names the place it
	/// enters first, and after it by a number each what the place has in common with others: a walk key and the way its type
	/// is built. These are numbered in the order the `mock()` names them too, each kind for itself.
	static func numberingPlacesAsFirstEntered(_ text: String) -> String {
		transformingMockBodies(of: text) { body in
			let code = body.joined(separator: "\n")
			func numbered(_ pattern: NSRegularExpression, in text: String) -> String {
				let named = pattern.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length)).map { match in
					(range: match.range(at: 2), number: (text as NSString).substring(with: match.range(at: 2)))
				}
				var numbers = [String: Int]()
				for name in named {
					numbers[name.number] = numbers[name.number] ?? numbers.count
				}
				var output = text
				for name in named.reversed() {
					output = (output as NSString).replacingCharacters(in: name.range, with: "\(numbers[name.number] ?? 0)")
				}
				return output
			}
			return [placeEntered, sharedWalkKeyNamed, constructionNamed].reduce(code) { numbered($1, in: $0) }.components(separatedBy: "\n")
		}
	}

	/// `text` with each `mock()`'s places as a module of other mocks would write them too: numbered as the `mock()` enters
	/// them (`numberingPlacesAsFirstEntered(_:)`), and without `nearestOfType: true`, which a place is entered with in every
	/// mock of the module once any of its mocks builds the place's type through a second dependency in a loop.
	static func readingPlacesAsOneMocks(_ text: String) -> String {
		numberingPlacesAsFirstEntered(text).replacingOccurrences(of: ", nearestOfType: true", with: "")
	}

	/// A parameter of a local function: the function's name and the value's.
	private struct Parameter: Hashable {
		let function: String
		let value: String
	}

	/// `functions` and the `statements` of one `mock()`, without each parameter that every call hands under its own name
	/// (`mark: mark`), where no function that calls declares that name itself, so that it can only be the `mock()`'s.
	private static func readingValuesFromAround(functions: [String: [String]], statements: [String]) throws -> (functions: [String: [String]], statements: [String]) {
		var parametersByFunction = [String: [String]]()
		for (name, lines) in functions {
			parametersByFunction[name] = topLevelParts(of: secondGroup(of: localFunctionParameters, in: lines[0]) ?? "")
		}
		// Each text that calls: `nil` for the statements, else a function's body.
		let callers: [(name: String?, lines: [String])] = [(nil, statements)] + functions.map { ($0.key, Array($0.value.dropFirst())) }
		var readFromAround = Set(parametersByFunction.flatMap { name, parameters in parameters.map { Parameter(function: name, value: valueName(of: $0)) } })
			.filter { $0.value != "safeDIOverrides" }
		var callersByParameter = [Parameter: [String?]]()
		for (caller, lines) in callers {
			let text = lines.joined(separator: "\n")
			for name in functions.keys {
				for arguments in argumentsOfCalls(of: name, in: text) {
					for parameter in parametersByFunction[name] ?? [] {
						let value = valueName(of: parameter)
						let key = Parameter(function: name, value: value)
						// A name declared deeper than the `mock()`'s own statements is a closure's.
						let isDeclaredByCaller = lines.contains { ($0.contains("let \(value) = ") || $0.contains("let \(value): ")) && (caller != nil || $0.hasPrefix("         ")) }
						if arguments.contains("\(value): \(value)"), !isDeclaredByCaller {
							callersByParameter[key, default: []].append(caller)
						} else {
							readFromAround.remove(key)
						}
					}
				}
			}
		}
		// A caller that takes the value as a parameter it keeps hands its own.
		var changed = true
		while changed {
			let kept = readFromAround.filter { parameter in
				guard let callers = callersByParameter[parameter] else { return false }
				return callers.allSatisfy { caller in
					guard let caller, parametersByFunction[caller]?.contains(where: { valueName(of: $0) == parameter.value }) == true else { return true }
					return readFromAround.contains(Parameter(function: caller, value: parameter.value))
				}
			}
			changed = kept.count != readFromAround.count
			readFromAround = kept
		}
		func withoutArguments(_ lines: [String]) -> [String] {
			var text = lines.joined(separator: "\n")
			for parameter in readFromAround.sorted(by: { ($0.function, $0.value) < ($1.function, $1.value) }) {
				let value = NSRegularExpression.escapedPattern(for: parameter.value)
				let argument = expression("((?<![\\w.])\(NSRegularExpression.escapedPattern(for: parameter.function))\\((?:[^()\n]|\\([^()\n]*\\))*?)(?<![\\w.])\(value): \(value)(?:, |(?=\\)))")
				text = argument.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: (text as NSString).length), withTemplate: "$1").replacingOccurrences(of: ", )", with: ")")
			}
			return text.components(separatedBy: "\n")
		}
		var written = [String: [String]]()
		for (name, lines) in functions {
			let header = lines[0] as NSString
			guard let match = localFunctionParameters.firstMatch(in: lines[0], range: NSRange(location: 0, length: header.length)) else { throw ClaimsDoNotFit.unexpected }
			let kept = (parametersByFunction[name] ?? []).filter { !readFromAround.contains(Parameter(function: name, value: valueName(of: $0))) }
			written[name] = [header.replacingCharacters(in: match.range(at: 2), with: kept.joined(separator: ", "))] + withoutArguments(Array(lines.dropFirst()))
		}
		return (written, withoutArguments(statements))
	}

	/// The name a parameter as a function declares it (`mark: S1_Mark`) gives its value.
	private static func valueName(of parameter: String) -> String {
		parameter.prefix { $0 != ":" }.description
	}

	/// The arguments of each call of `name` in `text`.
	private static func argumentsOfCalls(of name: String, in text: String) -> [[String]] {
		let nsText = text as NSString
		return callOf(name).matches(in: text, range: NSRange(location: 0, length: nsText.length)).map { call in
			var depth = 1
			let start = call.range.location + call.range.length
			var end = start
			while end < nsText.length {
				let character = nsText.character(at: end)
				if character == 40 {
					depth += 1
				} else if character == 41 {
					depth -= 1
				}
				guard depth > 0 else { break }
				end += 1
			}
			return topLevelParts(of: nsText.substring(with: NSRange(location: start, length: end - start)))
		}
	}

	private struct BodyItem {
		let functionName: String?
		let lines: [String]
	}

	/// A body as a function for each function at eight spaces and a statement for the lines between.
	private static func bodyItems(of lines: [String]) throws -> [BodyItem] {
		var items = [BodyItem]()
		var index = 0
		while index < lines.count {
			if let name = firstGroup(of: localFunction, in: lines[index]) {
				var end = index + 1
				while end < lines.count, lines[end] != "        }" {
					end += 1
				}
				guard end < lines.count else { throw ClaimsDoNotFit.unexpected }
				items.append(BodyItem(functionName: name, lines: Array(lines[index...end])))
				index = end + 1
				continue
			}
			var end = index + 1
			while end < lines.count, lines[end].hasPrefix("         ") || lines[end].hasPrefix("        }") || lines[end].isEmpty {
				end += 1
			}
			items.append(BodyItem(functionName: nil, lines: Array(lines[index..<end])))
			index = end
		}
		return items
	}

	/// Each home call in `text` as a call of the local function `names` gives next, its captured arguments gone.
	private static func callsRestored(in text: String, names: inout ArraySlice<String>, capturedCount: [HomeKey: Int]) throws -> String {
		let nsText = text as NSString
		var output = ""
		var position = 0
		while let match = homeCall.firstMatch(in: text, range: NSRange(location: position, length: nsText.length - position)) {
			output += nsText.substring(with: NSRange(location: position, length: match.range.location - position))
			guard let name = names.popFirst() else { throw ClaimsDoNotFit.unexpected }
			output += name + "("
			position = match.range.location + match.range.length
			let key = HomeKey(type: nsText.substring(with: match.range(at: 1)), home: nsText.substring(with: match.range(at: 2)))
			guard let count = capturedCount[key] else { throw ClaimsDoNotFit.unexpected }
			for _ in 0..<count {
				guard let argument = capturedArgument.firstMatch(in: text, options: .anchored, range: NSRange(location: position, length: nsText.length - position)) else { throw ClaimsDoNotFit.unexpected }
				position = argument.range.location + argument.range.length
			}
		}
		return output + nsText.substring(from: position)
	}

	/// `text` with each name it declares renamed as the `mock()` names it.
	private static func renaming(_ text: String, by renamed: [String: String]) -> String {
		let nsText = text as NSString
		var output = ""
		var position = 0
		for match in localName.matches(in: text, range: NSRange(location: 0, length: nsText.length)) {
			output += nsText.substring(with: NSRange(location: position, length: match.range.location - position))
			let name = nsText.substring(with: match.range(at: 1))
			output += renamed[name].map { $0 + (match.range(at: 2).location == NSNotFound ? "" : "(") } ?? nsText.substring(with: match.range)
			position = match.range.location + match.range.length
		}
		return output + nsText.substring(from: position)
	}

	private static func topLevelParts(of text: String) -> [String] {
		var parts = [String]()
		var depth = 0
		var current = ""
		var previous: Character?
		for character in text {
			defer { previous = character }
			if "(<[".contains(character) {
				depth += 1
			} else if ")]".contains(character) || character == ">" && previous != "-" {
				// The `>` of a function type's `->` closes nothing.
				depth -= 1
			}
			if character == ",", depth == 0 {
				parts.append(current.trimmingCharacters(in: .whitespaces))
				current = ""
			} else {
				current.append(character)
			}
		}
		if !current.trimmingCharacters(in: .whitespaces).isEmpty {
			parts.append(current.trimmingCharacters(in: .whitespaces))
		}
		return parts
	}

	/// `text` without an extension that held only homes, and without a block that held only such extensions: a mock's file
	/// holds the homes it hosts, each in its type's extension, in one block.
	private static func withoutEmptiedHomeBlocks(_ text: String) -> String {
		let nsText = text as NSString
		var output = ""
		var position = 0
		for match in emptiedHomeBlock.matches(in: text, range: NSRange(location: 0, length: nsText.length)) {
			output += nsText.substring(with: NSRange(location: position, length: match.range.location - position))
			let chunks = nsText.substring(with: match.range(at: 1)).components(separatedBy: "\n\n").filter { chunk in
				emptiedExtension.firstMatch(in: chunk, options: .anchored, range: NSRange(location: 0, length: (chunk as NSString).length)).map { $0.range.length == (chunk as NSString).length } != true
			}
			if !chunks.isEmpty {
				output += "\n\n#if DEBUG\n" + chunks.joined(separator: "\n\n") + "\n#endif"
			}
			position = match.range.location + match.range.length
		}
		return output + nsText.substring(from: position)
	}

	private static func firstGroup(of expression: NSRegularExpression, in line: String) -> String? {
		guard let match = expression.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)) else { return nil }
		return (line as NSString).substring(with: match.range(at: 1))
	}

	private static func secondGroup(of expression: NSRegularExpression, in line: String) -> String? {
		guard let match = expression.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)) else { return nil }
		return (line as NSString).substring(with: match.range(at: 2))
	}

	private static func matches(_ expression: NSRegularExpression, _ line: String) -> Bool {
		expression.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)) != nil
	}

	/// A call of the local function `name`.
	private static func callOf(_ name: String) -> NSRegularExpression {
		expression("(?<![\\w.])\(NSRegularExpression.escapedPattern(for: name))\\(")
	}

	private static func expression(_ pattern: String, options: NSRegularExpression.Options = []) -> NSRegularExpression {
		try! NSRegularExpression(pattern: pattern, options: options)
	}

	/// The place a call enters by its number, `.entering(3, …`.
	private static let placeEntered = expression("(\\.entering(?:FieldFirst)?\\()([0-9]+)(?=[,)])")
	/// The walk key that the place a call enters shares with others, `sharedWalkKey: 5`.
	private static let sharedWalkKeyNamed = expression("(, sharedWalkKey: )([0-9]+)(?=[,)])")
	/// The way the place's type is built, `builtAlike: 2`.
	private static let constructionNamed = expression("(, builtAlike: )([0-9]+)(?=[,)])")
	private static let homeHeader = expression(#"^    (?:\S+ )*static func (__safeDI_mockBuilder\w*)\((.*)\) -> \S+ \{$"#)
	private static let extensionHeader = expression(#"^(?:\S+ )*extension (\S+) \{$"#)
	private static let homeCall = expression(#"(?<![\w.])([A-Z]\w*)\.(__safeDI_mockBuilder\w*)\("#)
	private static let localFunctionWithOverrides = expression(#"^ {8}(?:@Sendable nonisolated )?func (\w+)\((.*safeDIOverrides: .*)\) -> .+ \{$"#)
	private static let overridesParameter = expression(#"(?<![\w.])safeDIOverrides(?![\w:])"#)
	private static let overridesLocal = expression(#"^ {8}let (__safeDI_\w+) = (safeDIOverrides(?:\.\w+)+)$"#)
	private static let overridesArgument = expression(#"^safeDIOverrides: (safeDIOverrides(?:\.\w+)+)$"#)
	private static let zeroArgumentInstantiator = expression(#"(\b(?:Sendable)?(?:(?:Erased)?Instantiator|LazilyInstantiated)<[^\n]*>) \{\n *(__safeDI_\w+)\(\)\n *\}"#)
	private static let sharedHomeCall = expression(#"(?<![\w.])((?:[A-Z]\w*\.)*[A-Z]\w*)\.(__safeDI_mockBuilder\w*)\("#)
	private static let ownHomeCall = expression(#"^        return ([A-Z]\w*)\.(__safeDI_mockBuilder\w*)\(((?:\w+: \w+, )*)safeDIOverrides: \.init\((.*)\)\)$"#)
	private static let forwardedField = expression(#"^(\w+): safeDIOverrides\.\1$"#)
	private static let unconfiguredBuild = expression(#"^        (?:return )?if let safeDIBuilder = safeDIOverrides\.safeDIBuilder \{ safeDIBuilder\(.*\) \} else \{ (.*) \}$"#)
	private static let configurationField = expression(#"safeDIOverrides: safeDIOverrides\.(\w+)\)"#)
	private static let capturedArgument = expression(#"(\w+): \1, "#)
	private static let localName = expression(#"(?<![\w.])(__safeDI_\w+)(\()?"#)
	private static let localFunction = expression(#"^ {8}(?:@Sendable nonisolated )?func (\w+)\(.*\) -> .+ \{$"#)
	private static let localFunctionParameters = expression(#"^ {8}(?:@Sendable nonisolated )?func (\w+)\((.*)\) -> .+ \{$"#)
	private static let mockMember = expression(#"^(?:(?:public|package|internal|fileprivate|private|nonisolated|@\w+) )*static func "#)
	private static let mockName = expression(#"\bstatic func (?:__safeDI_)?mock\b"#)
	private static let emptiedHomeBlock = expression(#"\n\n#if DEBUG\n(.*?)\n#endif(?=\n|$)"#, options: .dotMatchesLineSeparators)
	private static let emptiedExtension = expression(#"(?:\S+ )*extension \S+ \{\n\}"#)
}

extension String {
	fileprivate var trimmingTrailingWhitespace: String {
		var text = self
		while let last = text.last, last.isWhitespace {
			text.removeLast()
		}
		return text
	}
}
