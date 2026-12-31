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

import Foundation

/// TRIAL. What a module's file says of a public mock's builders besides what the files of the modules whose public mocks it calls
/// say already: the levels of the mock's own tree, those levels beneath of which this mock says something else, and which plans
/// the rest is read from.
///
/// Its levels' indices are of `declarations`, not of the whole record's.
public struct LevelsRecordAdditions: Codable, Sendable {
	public init(builders: [SeamSignature.Builder], called: [Called], levels: [LevelsRecord.Level], declarations: [LevelsRecord.DeclarationNotHanded], addedCount: Int, declarationsLeftOut: [LevelsRecord.DeclarationNotHanded], beneath: Beneath) {
		self.builders = builders
		self.called = called
		self.levels = levels
		self.declarations = declarations
		self.addedCount = addedCount
		self.declarationsLeftOut = declarationsLeftOut
		self.beneath = beneath
	}

	public let builders: [SeamSignature.Builder]
	/// The plans the mock calls, in the order its own levels lead to them. A level that is not one of `levels` is as the first of
	/// them that holds it says.
	public let called: [Called]
	public let levels: [LevelsRecord.Level]
	/// The declarations that this mock adds to those of the plans it calls, then others that `levels` name.
	public let declarations: [LevelsRecord.DeclarationNotHanded]
	/// How many of `declarations` the mock adds.
	public let addedCount: Int
	/// Those of the called plans that the mock's record does not list.
	public let declarationsLeftOut: [LevelsRecord.DeclarationNotHanded]
	/// What this mock adds alike to the places of the plans it calls.
	public let beneath: Beneath

	/// What a mock adds to each place of the plans it calls of which they say anything.
	public struct Beneath: Codable, Sendable {
		public init(declarationsNotBound: [LevelsRecord.DeclarationNotHanded] = [], labelsWithheld: [String] = [], labelsReplaced: [String] = [], labelsBoundAbove: [String] = [], labelsNotOnWay: [String] = [], declarationsNotWithheld: [LevelsRecord.DeclarationNotHanded] = []) {
			self.declarationsNotBound = declarationsNotBound
			self.labelsWithheld = labelsWithheld
			self.labelsReplaced = labelsReplaced
			self.labelsBoundAbove = labelsBoundAbove
			self.labelsNotOnWay = labelsNotOnWay
			self.declarationsNotWithheld = declarationsNotWithheld
		}

		/// Those that this mock adds and that no way to the places beneath binds. Each other they bind.
		public let declarationsNotBound: [LevelsRecord.DeclarationNotHanded]
		public let labelsWithheld: [String]
		public let labelsReplaced: [String]
		public let labelsBoundAbove: [String]
		public let labelsNotOnWay: [String]
		public let declarationsNotWithheld: [LevelsRecord.DeclarationNotHanded]
	}

	/// A plan of another module's file.
	public struct Called: Codable, Hashable, Sendable {
		public init(moduleName: String, mockedType: TypeDescription, checksum: UInt64) {
			self.moduleName = moduleName
			self.mockedType = mockedType
			self.checksum = checksum
		}

		public let moduleName: String
		public let mockedType: TypeDescription
		/// The checksum of the plans in that module's file, which hold the checksums of those beneath them in turn.
		public let checksum: UInt64
	}
}

/// TRIAL. A plan as a file holds it, with the plans it is told by.
public final class LevelsRecordInFiles: Sendable {
	/// - Parameter called: The plans of `additions.called`, in their order.
	public init(additions: LevelsRecordAdditions, called: [LevelsRecordInFiles], reference: LevelsRecordAdditions.Called?) {
		self.additions = additions
		self.called = called
		self.reference = reference
	}

	/// A plan stored whole.
	public convenience init(whole record: LevelsRecord, reference: LevelsRecordAdditions.Called?) {
		self.init(additions: LevelsRecordAdditions(builders: record.builders, called: [], levels: record.levels, declarations: record.declarationsNotHanded, addedCount: record.declarationsNotHanded.count, declarationsLeftOut: [], beneath: .init()), called: [], reference: reference)
	}

	public let additions: LevelsRecordAdditions
	let called: [LevelsRecordInFiles]
	/// How another plan names this one, or `nil` for one no file holds.
	public let reference: LevelsRecordAdditions.Called?

	/// The whole record.
	public func record() -> LevelsRecord {
		var reader = Reader(self)
		return reader.record()
	}

	/// What the file of the module that declares the mock holds of `record`, or `nil` where that says something else once read.
	/// - Parameters:
	///   - planCalled: The plan of the public mock of a type that the mock can call, as a file holds it.
	static func additions(to record: LevelsRecord, of mockedType: TypeDescription, planCalled: (TypeDescription) -> LevelsRecordInFiles?) -> LevelsRecordInFiles? {
		var typesCalled = [TypeDescription]()
		var typesSeen: Set<TypeDescription> = [mockedType]
		var ownLevels = [LevelsRecord.Level]()
		for level in record.levels where level.key.seamType == mockedType {
			ownLevels.append(level)
			for member in level.members {
				for key in member.kind.levelsNamed where typesSeen.insert(key.seamType).inserted {
					typesCalled.append(key.seamType)
				}
			}
		}
		let called = typesCalled.compactMap(planCalled)
		guard !called.isEmpty else { return nil }
		let ownKeys = Set(ownLevels.lazy.map(\.key))
		func files(levels: [LevelsRecord.Level], declarations: (added: [LevelsRecord.DeclarationNotHanded], leftOut: [LevelsRecord.DeclarationNotHanded]), beneath: LevelsRecordAdditions.Beneath) -> LevelsRecordInFiles {
			var table = declarations.added
			var indexInTable = Dictionary(uniqueKeysWithValues: zip(table, table.indices))
			func index(_ index: Int) -> Int {
				let declaration = record.declarationsNotHanded[index]
				if let known = indexInTable[declaration] {
					return known
				} else {
					indexInTable[declaration] = table.count
					table.append(declaration)
					return table.count - 1
				}
			}
			let levels = levels.map { $0.mappingIndices { $0.map(index) } }
			return LevelsRecordInFiles(
				additions: LevelsRecordAdditions(
					builders: record.builders,
					called: called.compactMap(\.reference),
					levels: levels,
					declarations: table,
					addedCount: declarations.added.count,
					declarationsLeftOut: declarations.leftOut,
					beneath: beneath,
				),
				called: called,
				reference: nil,
			)
		}
		// What the mock adds is told from what the plans beneath list.
		var reader = Reader(files(levels: ownLevels, declarations: ([], []), beneath: .init()))
		let declarations = reader.declarationsBesides(record.declarationsNotHanded)
		// What the mock adds alike to the places beneath is asked of the places themselves.
		let notBound = reader.declarationsNotBoundBeneath(in: record, besides: ownKeys, adding: declarations.added)
		func reading(_ beneath: LevelsRecordAdditions.Beneath) -> (levels: [SeamSignature.ScopeEnum.Key: LevelsRecord.Level], record: LevelsRecord) {
			var reader = Reader(files(levels: ownLevels, declarations: declarations, beneath: beneath))
			let read = reader.record()
			return (Dictionary(read.levels.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first }), read)
		}
		var beneath = LevelsRecordAdditions.Beneath(declarationsNotBound: notBound)
		var (levelsRead, read) = reading(beneath)
		if let added = Self.addedAlike(to: record, besides: ownKeys, read: levelsRead, declarationsNotBound: notBound) {
			beneath = added
			(levelsRead, read) = reading(beneath)
		}
		let changed = record.levels.filter { level in
			ownKeys.contains(level.key) || levelsRead[level.key].map { $0.says(sameAs: level) } != true
		}
		var second = files(levels: changed, declarations: declarations, beneath: beneath)
		// TRIAL: wrong additions, which the comparison has to find.
		if ProcessInfo.processInfo.environment["SAFEDI_TRIAL_PLANT"] == "additions" {
			second = files(levels: changed, declarations: declarations, beneath: .init())
		}
		let readAgain = second.record()
		if ProcessInfo.processInfo.environment["SAFEDI_TRIAL_SIZES"] != nil {
			print("TRIAL", mockedType.asSource, "own", ownLevels.count, "of", record.levels.count, "called", called.count, "levels read", read.levels.count, readAgain.levels.count, "declarations", record.declarationsNotHanded.count, read.declarationsNotHanded.count, readAgain.declarationsNotHanded.count, read.declarationsNotHanded == record.declarationsNotHanded)
			func name(_ level: LevelsRecord.Level) -> String {
				level.key.seamType.asSource + "/" + level.typeName + (level.key.isSendable ? "+S" : "")
			}
			if readAgain.levels.map(\.key) != record.levels.map(\.key) {
				print("TRIAL ORDER read", readAgain.levels.map(name), "held", record.levels.map(name))
			}
			for (words, read) in [("FIRST", read), ("SECOND", readAgain)] {
				let levelsRead = Dictionary(uniqueKeysWithValues: read.levels.map { ($0.key, $0) })
				for level in record.levels where !ownKeys.contains(level.key) || words == "SECOND" {
					guard let other = levelsRead[level.key] else {
						print("TRIAL", words, name(level), "not read")
						continue
					}
					guard !other.says(sameAs: level) else { continue }
					var lines = Set<String>()
					for (member, otherMember) in zip(level.members, other.members) {
						guard case let .place(place?) = member.kind, case let .place(otherPlace?) = otherMember.kind else { continue }
						for (one, two) in [(place.notHandedByPlainBuilder, otherPlace.notHandedByPlainBuilder), (place.notHandedBySendableBuilder, otherPlace.notHandedBySendableBuilder)] {
							for (field, otherField) in zip(Mirror(reflecting: one).children, Mirror(reflecting: two).children) where "\(field.value)" != "\(otherField.value)" {
								lines.insert("\(member.name).\(field.label ?? ""): held \(field.value) read \(otherField.value)")
							}
						}
					}
					print("TRIAL", words, name(level), lines.sorted())
				}
			}
		}
		return readAgain.says(sameAs: record) ? second : nil
	}

	/// TRIAL. As `additions(to:of:planCalled:)`, of a record of the levels near the mock alone: its own, those of the mocks it calls and those of the
	/// mocks that they call. The last have to be read as `near` says them, and stand for all levels farther off, which are read by the same rule.
	/// `nil` where they are not.
	static func additions(near: LevelsRecord, ownKeys: Set<SeamSignature.ScopeEnum.Key>, keysCalled: Set<SeamSignature.ScopeEnum.Key>, called: [LevelsRecordInFiles]) -> LevelsRecordInFiles? {
		func files(levels: [LevelsRecord.Level], added: [LevelsRecord.DeclarationNotHanded], beneath: LevelsRecordAdditions.Beneath) -> LevelsRecordInFiles {
			var table = added
			var indexInTable = Dictionary(uniqueKeysWithValues: zip(table, table.indices))
			let levels = levels.map { level in
				level.mappingIndices { indices in
					indices.map { index in
						let declaration = near.declarationsNotHanded[index]
						if let known = indexInTable[declaration] {
							return known
						} else {
							indexInTable[declaration] = table.count
							table.append(declaration)
							return table.count - 1
						}
					}
				}
			}
			return LevelsRecordInFiles(additions: LevelsRecordAdditions(builders: near.builders, called: called.compactMap(\.reference), levels: levels, declarations: table, addedCount: added.count, declarationsLeftOut: [], beneath: beneath), called: called, reference: nil)
		}
		let keysRead = Set(near.levels.lazy.map(\.key))
		let ownLevels = near.levels.filter { ownKeys.contains($0.key) }
		let keysOfRule = ownKeys.union(keysCalled)
		let first = Reader(files(levels: ownLevels, added: [], beneath: .init()))
		let added = first.declarationsBesides(near.declarationsNotHanded).added
		let notBound = first.declarationsNotBoundBeneath(in: near, besides: keysOfRule, adding: added)
		func reading(_ beneath: LevelsRecordAdditions.Beneath) -> [SeamSignature.ScopeEnum.Key: LevelsRecord.Level] {
			var reader = Reader(files(levels: ownLevels, added: added, beneath: beneath))
			return Dictionary(reader.record(only: keysRead).levels.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
		}
		var beneath = LevelsRecordAdditions.Beneath(declarationsNotBound: notBound)
		var levelsRead = reading(beneath)
		if let addedAlike = addedAlike(to: near, besides: keysOfRule, read: levelsRead, declarationsNotBound: notBound) {
			beneath = addedAlike
			levelsRead = reading(beneath)
		}
		var changed = [LevelsRecord.Level]()
		for level in near.levels {
			if ownKeys.contains(level.key) {
				changed.append(level)
			} else if levelsRead[level.key].map({ $0.says(sameAs: level) }) != true {
				guard keysCalled.contains(level.key) else { return nil }
				changed.append(level)
			}
		}
		return files(levels: changed, added: added, beneath: beneath)
	}

	/// The declarations that the plans of `called` list together.
	static func declarations(ofPlansCalled called: [LevelsRecordInFiles]) -> [LevelsRecord.DeclarationNotHanded] {
		Reader(LevelsRecordInFiles(additions: LevelsRecordAdditions(builders: [], called: [], levels: [], declarations: [], addedCount: 0, declarationsLeftOut: [], beneath: .init()), called: called, reference: nil)).declarationsListed
	}

	/// What most places of `record` in levels that `ownKeys` lacks say besides what `read` says of them, or `nil` for nothing.
	private static func addedAlike(to record: LevelsRecord, besides ownKeys: Set<SeamSignature.ScopeEnum.Key>, read: [SeamSignature.ScopeEnum.Key: LevelsRecord.Level], declarationsNotBound: [LevelsRecord.DeclarationNotHanded]) -> LevelsRecordAdditions.Beneath? {
		var placeCount = 0
		var withheld = [String: Int]()
		var replaced = [String: Int]()
		var boundAbove = [String: Int]()
		var notOnWay = [String: Int]()
		var notWithheld = [Int: Int]()
		for level in record.levels where !ownKeys.contains(level.key) {
			guard let read = read[level.key], read.members.count == level.members.count else { continue }
			for (member, memberRead) in zip(level.members, read.members) {
				guard case let .place(place?) = member.kind, case let .place(placeRead?) = memberRead.kind else { continue }
				for (notHanded, notHandedRead) in [(place.notHandedByPlainBuilder, placeRead.notHandedByPlainBuilder), (place.notHandedBySendableBuilder, placeRead.notHandedBySendableBuilder)] where !notHanded.saysNothing {
					placeCount += 1
					func count<Listed: Hashable>(_ held: [Listed], _ read: [Listed], in counts: inout [Listed: Int]) {
						for listed in held where !read.contains(listed) {
							counts[listed, default: 0] += 1
						}
					}
					count(notHanded.labelsWithheld, notHandedRead.labelsWithheld, in: &withheld)
					count(notHanded.labelsReplaced, notHandedRead.labelsReplaced, in: &replaced)
					count(notHanded.labelsBoundAbove, notHandedRead.labelsBoundAbove, in: &boundAbove)
					count(notHanded.labelsNotOnWay, notHandedRead.labelsNotOnWay, in: &notOnWay)
					count(notHanded.indicesNotWithheld, notHandedRead.indicesNotWithheld, in: &notWithheld)
				}
			}
		}
		func ofMost<Listed: Comparable>(_ counts: [Listed: Int]) -> [Listed] {
			counts.filter { $0.value * 2 > placeCount }.map(\.key).sorted()
		}
		let beneath = LevelsRecordAdditions.Beneath(declarationsNotBound: declarationsNotBound, labelsWithheld: ofMost(withheld), labelsReplaced: ofMost(replaced), labelsBoundAbove: ofMost(boundAbove), labelsNotOnWay: ofMost(notOnWay), declarationsNotWithheld: ofMost(notWithheld).map { record.declarationsNotHanded[$0] })
		return beneath.labelsWithheld.isEmpty && beneath.labelsReplaced.isEmpty && beneath.labelsBoundAbove.isEmpty && beneath.labelsNotOnWay.isEmpty && beneath.declarationsNotWithheld.isEmpty ? nil : beneath
	}

	/// Reads the whole record from the plans it is told by.
	private struct Reader {
		init(_ plan: LevelsRecordInFiles) {
			// The plan first, then each it calls before the next, each once: the first that holds a level tells of it.
			var pending: [(plan: LevelsRecordInFiles, caller: Int?)] = [(plan, nil)]
			var indexByPlan = [ObjectIdentifier: Int]()
			while let (plan, caller) = pending.popLast() {
				guard indexByPlan[ObjectIdentifier(plan)] == nil else { continue }
				indexByPlan[ObjectIdentifier(plan)] = plans.count
				plans.append(plan)
				callers.append(caller)
				let index = plans.count - 1
				for called in plan.called.reversed() {
					pending.append((called, index))
				}
			}
			numbersByPlan = Array(repeating: [], count: plans.count)
			declaredByPlan = Array(repeating: [:], count: plans.count)
			for index in plans.indices {
				numbersByPlan[index] = plans[index].additions.declarations.map { number(of: $0) }
			}
			// A plan stands after its caller on one way, and a plan that several call may stand before the later of them.
			var isDone = [Bool](repeating: false, count: plans.count)
			for start in plans.indices {
				var stack = [start]
				while let index = stack.last {
					guard !isDone[index] else {
						stack.removeLast()
						continue
					}
					let called = plans[index].called.compactMap { indexByPlan[ObjectIdentifier($0)] }
					let waiting = called.filter { !isDone[$0] }
					if waiting.isEmpty {
						declaredByPlan[index] = declared(by: index, calling: called)
						isDone[index] = true
						stack.removeLast()
					} else {
						stack += waiting
					}
				}
			}
			for index in plans.indices {
				for (position, level) in plans[index].additions.levels.enumerated() where holderByKey[level.key] == nil {
					holderByKey[level.key] = (index, position)
				}
			}
		}

		/// - Parameter only: The levels to read, or `nil` for all.
		mutating func record(only keysRead: Set<SeamSignature.ScopeEnum.Key>? = nil) -> LevelsRecord {
			let whole = plans[0]
			// In the record's order, that of its properties and types.
			let listed = declaredByPlan[0].values.flatMap(\.self).sorted { declarations[$0] < declarations[$1] }
			indexInRecord = Array(repeating: -1, count: declarations.count)
			for (index, number) in listed.enumerated() {
				indexInRecord[number] = index
			}
			var levels = [LevelsRecord.Level]()
			var keysSeen = Set<SeamSignature.ScopeEnum.Key>()
			var keys = [SeamSignature.ScopeEnum.Key]()
			func add(_ key: SeamSignature.ScopeEnum.Key) {
				if keysRead?.contains(key) != false, keysSeen.insert(key).inserted {
					keys.append(key)
				}
			}
			// The mock's own levels first, then those beneath.
			let ownType = whole.additions.builders.first?.enumKey.seamType
			var keysBeneath = [SeamSignature.ScopeEnum.Key]()
			func name(_ key: SeamSignature.ScopeEnum.Key) {
				if key.seamType == ownType {
					add(key)
				} else {
					keysBeneath.append(key)
				}
			}
			// Its file holds them in their order.
			for level in whole.additions.levels where level.key.seamType == ownType {
				add(level.key)
			}
			whole.additions.builders.forEach { name($0.enumKey) }
			var next = 0
			while true {
				if next == keys.count {
					guard !keysBeneath.isEmpty else { break }
					keysBeneath.forEach(add)
					keysBeneath = []
					guard next < keys.count else { break }
				}
				let key = keys[next]
				next += 1
				guard let (index, position) = holderByKey[key] else { continue }
				let level = level(at: position, ofPlanAt: index)
				levels.append(level)
				for member in level.members {
					member.kind.levelsNamed.forEach(name)
				}
			}
			return LevelsRecord(builders: whole.additions.builders, levels: levels, declarationsNotHanded: listed.map { declarations[$0] })
		}

		/// What the first plan's whole record lists, in any order.
		var declarationsListed: [LevelsRecord.DeclarationNotHanded] {
			declaredByPlan[0].values.flatMap(\.self).sorted().map { declarations[$0] }
		}

		/// `listed` that no plan called lists, and those they list that `listed` lacks.
		func declarationsBesides(_ listed: [LevelsRecord.DeclarationNotHanded]) -> (added: [LevelsRecord.DeclarationNotHanded], leftOut: [LevelsRecord.DeclarationNotHanded]) {
			let known = Set(declaredByPlan[0].values.lazy.flatMap(\.self))
			let numbers = listed.map { numberByDeclaration[$0] }
			let kept = Set(numbers.lazy.compactMap(\.self))
			return (
				added: zip(listed, numbers).filter { $1.map(known.contains) != true }.map(\.0),
				leftOut: known.subtracting(kept).sorted { declarations[$0] < declarations[$1] }.map { declarations[$0] },
			)
		}

		/// Those of `added` that the places of `record` in levels that `ownKeys` lacks mostly do not bind.
		func declarationsNotBoundBeneath(in record: LevelsRecord, besides ownKeys: Set<SeamSignature.ScopeEnum.Key>, adding added: [LevelsRecord.DeclarationNotHanded]) -> [LevelsRecord.DeclarationNotHanded] {
			let added = Set(added)
			var addedByLabel = [String: [Int]]()
			for (index, declaration) in record.declarationsNotHanded.enumerated() where added.contains(declaration) {
				addedByLabel[declaration.property.label, default: []].append(index)
			}
			var votes = [Int: Int]()
			for level in record.levels where !ownKeys.contains(level.key) {
				for case let .place(place?) in level.members.lazy.map(\.kind) {
					for notHanded in [place.notHandedByPlainBuilder, place.notHandedBySendableBuilder] {
						for (isBound, indices) in [(true, notHanded.indicesBound), (false, notHanded.indicesNotBound)] where !indices.isEmpty {
							let indices = Set(indices)
							for label in Set(indices.lazy.map { record.declarationsNotHanded[$0].property.label }) {
								for index in addedByLabel[label] ?? [] {
									votes[index, default: 0] += indices.contains(index) == isBound ? -1 : 1
								}
							}
						}
					}
				}
			}
			return votes.filter { $0.value > 0 }.map(\.key).sorted().map { record.declarationsNotHanded[$0] }
		}

		private var plans = [LevelsRecordInFiles]()
		private var callers = [Int?]()
		private var declarations = [LevelsRecord.DeclarationNotHanded]()
		private var numberByDeclaration = [LevelsRecord.DeclarationNotHanded: Int]()
		private var numbersByPlan: [[Int]]
		/// By plan and label, the numbers of the declarations that the plan's whole record lists.
		private var declaredByPlan: [[String: [Int]]]
		private var holderByKey = [SeamSignature.ScopeEnum.Key: (plan: Int, position: Int)]()
		private var indexInRecord = [Int]()
		/// By plan and label, what the callers above the plan add to its declarations, bound and not bound by its places.
		private var addedAbove = [Int: [String: (bound: [Int], notBound: [Int])]]()

		private mutating func number(of declaration: LevelsRecord.DeclarationNotHanded) -> Int {
			if let known = numberByDeclaration[declaration] {
				return known
			} else {
				declarations.append(declaration)
				numberByDeclaration[declaration] = declarations.count - 1
				return declarations.count - 1
			}
		}

		private mutating func declared(by index: Int, calling called: [Int]) -> [String: [Int]] {
			var declared = called.first.map { declaredByPlan[$0] } ?? [:]
			if called.count > 1 {
				var seen = Set(declared.values.lazy.flatMap(\.self))
				for other in called.dropFirst() {
					for (label, numbers) in declaredByPlan[other] {
						for number in numbers where seen.insert(number).inserted {
							declared[label, default: []].append(number)
						}
					}
				}
			}
			for number in numbersByPlan[index].prefix(plans[index].additions.addedCount) {
				declared[declarations[number].property.label, default: []].append(number)
			}
			for declaration in plans[index].additions.declarationsLeftOut {
				let number = number(of: declaration)
				declared[declaration.property.label]?.removeAll { $0 == number }
			}
			return declared
		}

		private mutating func added(abovePlanAt index: Int, of label: String) -> (bound: [Int], notBound: [Int]) {
			// The callers above whose own is not known yet, then each beneath the one before it.
			var unknown = [Int]()
			var current: Int? = index
			var above = (bound: [Int](), notBound: [Int]())
			while let plan = current {
				if let known = addedAbove[plan]?[label] {
					above = known
					break
				}
				unknown.append(plan)
				current = callers[plan]
			}
			for plan in unknown.reversed() {
				if let caller = callers[plan] {
					let ofCaller = declaredByPlan[caller][label] ?? []
					let ofPlan = declaredByPlan[plan][label] ?? []
					if ofCaller.count != ofPlan.count || !(plans[caller].called.count == 1 && plans[caller].additions.declarationsLeftOut.isEmpty) && ofCaller != ofPlan {
						// A plan that calls one other lists that one's first.
						let added = plans[caller].called.count == 1 && plans[caller].additions.declarationsLeftOut.isEmpty ? Array(ofCaller.dropFirst(ofPlan.count)) : ofCaller.filter { !ofPlan.contains($0) }
						let notBound = numbersNotBound(beneathPlanAt: caller)
						above.notBound += added.filter(notBound.contains)
						above.bound += added.filter { !notBound.contains($0) }
					}
				}
				addedAbove[plan, default: [:]][label] = above
			}
			return above
		}

		private var numbersNotBoundByPlan = [Int: Set<Int>]()

		private mutating func numbersNotBound(beneathPlanAt index: Int) -> Set<Int> {
			if let known = numbersNotBoundByPlan[index] {
				return known
			}
			let numbers = Set(plans[index].additions.beneath.declarationsNotBound.map { number(of: $0) })
			numbersNotBoundByPlan[index] = numbers
			return numbers
		}

		/// What the callers above a plan add alike to its places.
		private struct Above {
			var labelsNotBound = Set<String>()
			var labelsWithheld = [String]()
			var labelsReplaced = [String]()
			var labelsBoundAbove = [String]()
			var labelsNotOnWay = [String]()
			var declarationsNotWithheld = [Int]()
		}

		private var alikeByPlan = [Int: Above]()

		private mutating func added(abovePlanAt index: Int) -> Above {
			if let known = alikeByPlan[index] {
				return known
			}
			var above = Above()
			var current = index
			while let caller = callers[current] {
				let beneath = plans[caller].additions.beneath
				above.labelsNotBound.formUnion(beneath.declarationsNotBound.lazy.map(\.property.label))
				above.labelsWithheld += beneath.labelsWithheld
				above.labelsReplaced += beneath.labelsReplaced
				above.labelsBoundAbove += beneath.labelsBoundAbove
				above.labelsNotOnWay += beneath.labelsNotOnWay
				above.declarationsNotWithheld += beneath.declarationsNotWithheld.map { number(of: $0) }
				current = caller
			}
			alikeByPlan[index] = above
			return above
		}

		private mutating func level(at position: Int, ofPlanAt index: Int) -> LevelsRecord.Level {
			let level = plans[index].additions.levels[position]
			guard level.members.contains(where: \.kind.levelsNamed.isEmpty) else { return level }
			return level.mappingPlaces { _, place in
				let plain = notHanded(place.notHandedByPlainBuilder, ofPlanAt: index)
				let sendable = notHanded(place.notHandedBySendableBuilder, ofPlanAt: index)
				return LevelsRecord.Place(ownerType: place.ownerType, property: place.property, instantiatedType: place.instantiatedType, declarationLocation: place.declarationLocation, erasedToConcreteExistential: place.erasedToConcreteExistential, declaringModuleNames: index == 0 ? place.declaringModuleNames : [], libraryModule: place.libraryModule, tierAccess: place.tierAccess, accessCause: place.accessCause, notHandedByPlainBuilder: plain, notHandedBySendableBuilder: sendable)
			}
		}

		private mutating func notHanded(_ notHanded: LevelsRecord.Place.NotHanded, ofPlanAt index: Int) -> LevelsRecord.Place.NotHanded {
			guard !notHanded.saysNothing else { return notHanded }
			let numbers = numbersByPlan[index]
			let indexInRecord = indexInRecord
			func inRecord(_ indices: [Int]) -> [Int] {
				indices.filter { numbers.indices.contains($0) }.map { indexInRecord[numbers[$0]] }.filter { $0 >= 0 }.sorted()
			}
			guard index != 0 else {
				return notHanded.listing(indicesBound: inRecord(notHanded.indicesBound), indicesNotBound: inRecord(notHanded.indicesNotBound), indicesNotWithheld: inRecord(notHanded.indicesNotWithheld))
			}
			var bound = [Int]()
			var notBound = [Int]()
			func add(_ numbersOfLabel: [Int], label: String, areBound: Bool) {
				let above = added(abovePlanAt: index, of: label)
				let all = declaredByPlan[0][label] ?? []
				let known = (numbersOfLabel + (areBound ? above.bound : above.notBound)).filter { indexInRecord[$0] >= 0 }
				let boundCount = areBound ? known.count : all.count - known.count
				guard boundCount != all.count, boundCount > 0 else { return }
				func others() -> [Int] {
					let known = Set(known)
					return all.filter { !known.contains($0) }
				}
				if boundCount <= all.count / 2 {
					bound += areBound ? known : others()
				} else {
					notBound += areBound ? others() : known
				}
			}
			for (areBound, indices) in [(true, notHanded.indicesBound), (false, notHanded.indicesNotBound)] {
				var byLabel = [(label: String, numbers: [Int])]()
				for index in indices where numbers.indices.contains(index) {
					let label = declarations[numbers[index]].property.label
					if byLabel.last?.label == label {
						byLabel[byLabel.count - 1].numbers.append(numbers[index])
					} else if let position = byLabel.firstIndex(where: { $0.label == label }) {
						byLabel[position].numbers.append(numbers[index])
					} else {
						byLabel.append((label, [numbers[index]]))
					}
				}
				for (label, numbers) in byLabel {
					add(numbers, label: label, areBound: areBound)
				}
			}
			let above = added(abovePlanAt: index)
			if !notHanded.bindsWhatItsWayDeclares {
				// Of a label that the place's own plan has one declaration of, or all of which the place binds, that plan lists nothing.
				var labelsListed = Set<String>()
				for index in notHanded.indicesBound + notHanded.indicesNotBound where numbers.indices.contains(index) {
					labelsListed.insert(declarations[numbers[index]].property.label)
				}
				for label in above.labelsNotBound where !labelsListed.contains(label) {
					// A caller between may be the first to declare one: the place's own plan then has none, and the place binds that caller's.
					add(declaredByPlan[index][label] ?? [], label: label, areBound: true)
				}
			}
			func adding(_ labels: [String], to listed: [String]) -> [String] {
				labels.isEmpty ? listed : Set(listed).union(labels).sorted()
			}
			return LevelsRecord.Place.NotHanded(
				labelsWithheld: adding(above.labelsWithheld, to: notHanded.labelsWithheld),
				labelsReplaced: adding(above.labelsReplaced, to: notHanded.labelsReplaced),
				labelsBoundAbove: adding(above.labelsBoundAbove, to: notHanded.labelsBoundAbove),
				wrappersHiddenByFields: notHanded.wrappersHiddenByFields,
				boundFromCallersArgument: notHanded.boundFromCallersArgument,
				bindsWhatItsWayDeclares: notHanded.bindsWhatItsWayDeclares,
				typesOffItsWay: notHanded.typesOffItsWay,
				indicesBound: bound.map { indexInRecord[$0] }.sorted(),
				indicesNotBound: notBound.map { indexInRecord[$0] }.sorted(),
				labelsNotOnWay: adding(above.labelsNotOnWay, to: notHanded.labelsNotOnWay),
				indicesNotWithheld: Set(inRecord(notHanded.indicesNotWithheld)).union(above.declarationsNotWithheld.map { indexInRecord[$0] }.filter { $0 >= 0 }).sorted(),
			)
		}
	}
}

extension LevelsRecord.DeclarationNotHanded {
	fileprivate static func < (lhs: Self, rhs: Self) -> Bool {
		(lhs.property, lhs.declaringType) < (rhs.property, rhs.declaringType)
	}
}

extension LevelsRecord.Kind {
	/// The levels the member names, in order.
	var levelsNamed: [SeamSignature.ScopeEnum.Key] {
		switch self {
		case .place: []
		case let .nested(level, _, _), let .inner(level, _, _): [level]
		case let .fill(innerLevel, _, level, _, _): [innerLevel, level]
		}
	}

	fileprivate func says(sameAs other: Self) -> Bool {
		switch (self, other) {
		case let (.place(place), .place(otherPlace)):
			switch (place, otherPlace) {
			case (nil, nil): true
			case let (place?, otherPlace?): place.says(sameAs: otherPlace)
			case (_?, nil), (nil, _?): false
			}
		case let (.nested(level, type, isIndirect), .nested(otherLevel, otherType, isOtherIndirect)),
		     let (.inner(level, type, isIndirect), .inner(otherLevel, otherType, isOtherIndirect)):
			level == otherLevel && type == otherType && isIndirect == isOtherIndirect
		case let (.fill(inner, innerType, level, type, isIndirect), .fill(otherInner, otherInnerType, otherLevel, otherType, isOtherIndirect)):
			inner == otherInner && innerType == otherInnerType && level == otherLevel && type == otherType && isIndirect == isOtherIndirect
		case (.place, _), (.nested, _), (.inner, _), (.fill, _):
			false
		}
	}
}

extension LevelsRecord.Place {
	fileprivate func says(sameAs other: Self) -> Bool {
		ownerType == other.ownerType && property == other.property && instantiatedType == other.instantiatedType && declarationLocation == other.declarationLocation && erasedToConcreteExistential == other.erasedToConcreteExistential && declaringModuleNames == other.declaringModuleNames && libraryModule == other.libraryModule && tierAccess == other.tierAccess && accessCause == other.accessCause && notHandedByPlainBuilder.says(sameAs: other.notHandedByPlainBuilder) && notHandedBySendableBuilder.says(sameAs: other.notHandedBySendableBuilder)
	}
}

extension LevelsRecord.Place.NotHanded {
	fileprivate func says(sameAs other: Self) -> Bool {
		labelsWithheld == other.labelsWithheld && labelsReplaced == other.labelsReplaced && labelsBoundAbove == other.labelsBoundAbove && wrappersHiddenByFields == other.wrappersHiddenByFields && boundFromCallersArgument == other.boundFromCallersArgument && bindsWhatItsWayDeclares == other.bindsWhatItsWayDeclares && typesOffItsWay == other.typesOffItsWay && indicesBound == other.indicesBound && indicesNotBound == other.indicesNotBound && labelsNotOnWay == other.labelsNotOnWay && indicesNotWithheld == other.indicesNotWithheld
	}

	fileprivate var saysNothing: Bool {
		says(sameAs: .none)
	}

	fileprivate func listing(indicesBound: [Int], indicesNotBound: [Int], indicesNotWithheld: [Int]) -> Self {
		Self(labelsWithheld: labelsWithheld, labelsReplaced: labelsReplaced, labelsBoundAbove: labelsBoundAbove, wrappersHiddenByFields: wrappersHiddenByFields, boundFromCallersArgument: boundFromCallersArgument, bindsWhatItsWayDeclares: bindsWhatItsWayDeclares, typesOffItsWay: typesOffItsWay, indicesBound: indicesBound, indicesNotBound: indicesNotBound, labelsNotOnWay: labelsNotOnWay, indicesNotWithheld: indicesNotWithheld)
	}
}

extension LevelsRecord.Level {
	fileprivate func says(sameAs other: Self) -> Bool {
		key == other.key && moduleName == other.moduleName && moduleNameOfSeamTypeAlias == other.moduleNameOfSeamTypeAlias && typeName == other.typeName && rootTypeName == other.rootTypeName && builderLabel == other.builderLabel && describesActor == other.describesActor && takesValuesPositionally == other.takesValuesPositionally && labelsWithheld == other.labelsWithheld && members.count == other.members.count && zip(members, other.members).allSatisfy { member, otherMember in
			member.name == otherMember.name && member.property == otherMember.property && member.values == otherMember.values && member.memberValuesTypeName == otherMember.memberValuesTypeName && member.fillsPlaceNeverAskedForBefore == otherMember.fillsPlaceNeverAskedForBefore && member.isLevelSentToActor == otherMember.isLevelSentToActor && member.kind.says(sameAs: otherMember.kind)
		}
	}

	fileprivate func mappingIndices(_ mapped: ([Int]) -> [Int]) -> Self {
		mappingPlaces { _, place in
			func mapping(_ notHanded: LevelsRecord.Place.NotHanded) -> LevelsRecord.Place.NotHanded {
				notHanded.listing(indicesBound: mapped(notHanded.indicesBound), indicesNotBound: mapped(notHanded.indicesNotBound), indicesNotWithheld: mapped(notHanded.indicesNotWithheld))
			}
			return place.listing(notHandedByPlainBuilder: mapping(place.notHandedByPlainBuilder), notHandedBySendableBuilder: mapping(place.notHandedBySendableBuilder))
		}
	}
}

extension SeamSignature.ScopeEnum {
	/// The levels that the enum's cases name.
	var levelsNamed: [Key] {
		cases.flatMap { LevelsRecord.Kind(of: $0, placeAt: { _ in nil }).levelsNamed }
	}
}

extension LevelsRecord {
	/// TRIAL. The record without what its places list of the declarations they bind.
	func sayingLess() -> Self {
		Self(builders: builders, levels: levels.map { $0.mappingIndices { _ in [] } }, declarationsNotHanded: declarationsNotHanded)
	}

	/// TRIAL. Prints where the records differ.
	func printDifferences(from other: Self) {
		func name(_ level: Level) -> String {
			level.key.seamType.asSource + "/" + level.typeName + (level.key.isSendable ? "+S" : "")
		}
		print("TRIAL DIFF declarations", declarationsNotHanded == other.declarationsNotHanded, "keys in order", levels.map(\.key) == other.levels.map(\.key), "builders", builders == other.builders)
		print("TRIAL DIFF table", declarationsNotHanded.enumerated().map { "\($0.offset) \($0.element.property.label)@\($0.element.declaringType.asSource)" })
		let levelsOfOther = Dictionary(other.levels.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
		for level in levels {
			guard let otherLevel = levelsOfOther[level.key] else {
				print("TRIAL DIFF", name(level), "missing")
				continue
			}
			guard !level.says(sameAs: otherLevel) else { continue }
			for (member, otherMember) in zip(level.members, otherLevel.members) {
				guard case let .place(place?) = member.kind, case let .place(otherPlace?) = otherMember.kind else { continue }
				for (one, two) in [(place.notHandedByPlainBuilder, otherPlace.notHandedByPlainBuilder), (place.notHandedBySendableBuilder, otherPlace.notHandedBySendableBuilder)] {
					for (field, otherField) in zip(Mirror(reflecting: one).children, Mirror(reflecting: two).children) where "\(field.value)" != "\(otherField.value)" {
						print("TRIAL DIFF \(name(level)) \(member.name).\(field.label ?? ""): held \(field.value) near \(otherField.value)")
					}
				}
			}
			print("TRIAL DIFF withheld by level", name(level), level.labelsWithheld, otherLevel.labelsWithheld)
		}
	}

	func says(sameAs other: Self) -> Bool {
		builders == other.builders && levels.count == other.levels.count && declarationsNotHanded == other.declarationsNotHanded && zip(levels, other.levels).allSatisfy { $0.says(sameAs: $1) }
	}
}
