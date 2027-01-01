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

/// How a seam's carriers hand a level's values to their members: the one place that decides it, which the carrier's
/// declaration, the seam's tree and the caller's carrier all read. The seam's own module computes it from all of the seam's
/// enums and records it on them (`ScopeEnum.takesValuesPositionally`, `ScopeEnum.Values.runs`), since a caller is told only
/// of the enums that still lead to a place.
///
/// A level's values are what its type binds before a case's property, so the values of one level's cases are prefixes
/// of one sequence, but for those of a library type's calls, which hand on what the library type forwards wherever its
/// type binds it, and are prefixes of a sequence of their own (`Sequence`). Where a library type forwards at most
/// `maximumPositionalValues` values, a call leaves out those that the library type it builds is forwarded too, so calls that
/// leave out different ones have a sequence each, of no more values than that. A level whose longest case takes at most
/// `maximumPositionalValues` values, each at least as visible as the carrier's `public` members are where the seam's type
/// caps them (`ScopeEnum.carrierMemberAccess`), hands them positionally: a struct costs a narrow level more to form and copy
/// than its few arguments do. Every other level is cut into runs at the lengths its cases take (each plain carrier enum of
/// the level, across hole types), each sequence into its own, and each run is a struct, `__safeDI_<Level>Values<end>`, with
/// `_` appended where another sequence's run has the name, holding the run's fields and the struct of the run before it as
/// `previous`. The seam's tree forms each run's struct once, where it first binds a case of that length, from the one
/// before, and a member takes exactly the struct of its case's length. So a member of a wide level takes one argument
/// however many values its level binds, a run's fields are spelled once per level rather than once per member, which
/// positional values would grow with the square of the level, and a value narrower than the carrier keeps the access its
/// type proves: a struct field at its own access, never a positional argument of a wider member.
///
/// A case of a `@Sendable` enum that leads into a library type's call takes what that library type is forwarded. There is
/// one such case for each hole type the library type leads to, so more values than `maximumPositionalValues` are one run,
/// `__safeDI_<Library>ForwardedValues<end>`, which every hole type's case takes, and which the seam's tree forms once for
/// each call: positional values would be written once per value and hole type. How many there are decides it, which a caller
/// sees in the case.
struct SeamCarrierValues: Sendable {
	/// The most values a level hands its members positionally, chosen from compile and run times of wide and deep seams.
	static let maximumPositionalValues = 8

	/// The sequences cut into runs, in the order the enums first meet them, never by name: renaming a type reorders nothing.
	private let sequences: [Sequence]
	/// How a member takes the values of each case, by where they end.
	private var useByEnd: [End: Use]

	/// The struct of what each library type is forwarded, by the library type.
	private let runByForwardingLibrary: [TypeDescription: Run]

	/// No level: a tree whose seam declares no carrier with values.
	init() {
		sequences = []
		useByEnd = [:]
		runByForwardingLibrary = [:]
	}

	/// The runs of each level of `scopeEnums`' plain carriers, as the seam's module recorded them on the enums
	/// (`recordHowMembersTakeValues(in:memberAccess:)`): some of the level's cases may not be among these, and the enums that
	/// are can't say where the runs of the others end. A level whose enums take their values positionally
	/// (`ScopeEnum.takesValuesPositionally`) takes no struct. Each case is looked up again once, so this grows with the cases.
	init(scopeEnums: [SeamSignature.ScopeEnum]) {
		self.init(sequences: Self.sequences(of: scopeEnums).filter { !$0.takesValuesPositionally })
		var steps = 0
		for scopeEnum in scopeEnums {
			for enumCase in scopeEnum.cases {
				guard let values = enumCase.values, !values.runs.isEmpty, let level = Self.level(ofEnum: scopeEnum.type, isSendable: scopeEnum.key.isSendable, fields: values.fields) else { continue }
				let end = End(of: level, fields: values.fields)
				let run = Self.run(endingAt: values.fields.count, among: values.runs)
				guard useByEnd[end]?.runs.count != values.runs.count || useByEnd[end]?.run != run else { continue }
				steps += 1
				useByEnd[end] = Use(run: run, runs: values.runs, count: values.fields.count)
			}
		}
		GenerationWork.record(steps, by: .declaringLevelsOfHoleTypes)
	}

	/// The runs of `sequences`, cut where the cases among the enums they were found in end.
	private init(sequences sequencesToCut: [Sequence]) {
		var sequences = [Sequence]()
		var useByEnd = [End: Use]()
		var runByForwardingLibrary = [TypeDescription: Run]()
		var takenNames = Set<String>()
		for var sequence in sequencesToCut {
			sequence.runs = sequence.lengths.sorted().map { end in
				let typeName = InventedName(.run, of: "\(sequence.level.name)Values\(end)").free { takenNames.contains($0) }
				takenNames.insert(typeName)
				return Run(end: end, typeName: typeName)
			}
			for run in sequence.runs {
				useByEnd[End(of: sequence.level, fields: sequence.longest[..<run.end])] = Use(run: run, runs: sequence.runs, count: run.end)
			}
			if let library = sequence.level.forwardingLibrary {
				runByForwardingLibrary[library] = sequence.runs.last
			}
			sequences.append(sequence)
		}
		self.sequences = sequences
		self.useByEnd = useByEnd
		self.runByForwardingLibrary = runByForwardingLibrary
	}

	/// Records on `ownEnums`, a seam's own, how the members of each level take its values, which every caller reads there: only
	/// the seam's own module sees all of them. A level takes them positionally where its longest case takes at most
	/// `maximumPositionalValues` values, each at least as visible as `memberAccess`, the access the seam's type caps its
	/// carriers' `public` members at; every case of another level holds the level's runs. What a library type is forwarded is
	/// one run, which a caller sees whole in any case that takes it.
	static func recordHowMembersTakeValues(in ownEnums: inout [SeamSignature.ScopeEnum], memberAccess: AccessLevel) {
		let sequences = sequences(of: ownEnums)
		let sequencesOfLevels = sequences.filter { $0.level.forwardingLibrary == nil }
		let namesOfLevelsCutIntoRuns = Set(sequencesOfLevels.lazy.filter { sequence in
			sequence.longest.count > maximumPositionalValues || sequence.longest.contains { AccessLevel.normalized($0.access) < AccessLevel.normalized(memberAccess) }
		}.map(\.level.name))
		let namesOfPositionalLevels = Set(sequencesOfLevels.map(\.level.name)).subtracting(namesOfLevelsCutIntoRuns)
		let carrierValues = Self(sequences: sequences.filter { $0.level.forwardingLibrary != nil || namesOfLevelsCutIntoRuns.contains($0.level.name) })
		for enumIndex in ownEnums.indices {
			let scopeEnum = ownEnums[enumIndex]
			guard let levelName = level(ofEnum: scopeEnum.type) else { continue }
			if namesOfPositionalLevels.contains(levelName) {
				ownEnums[enumIndex].takesValuesPositionally = true
			} else if namesOfLevelsCutIntoRuns.contains(levelName) {
				for (caseIndex, enumCase) in scopeEnum.cases.enumerated() {
					guard let fields = enumCase.values?.fields, !fields.isEmpty else { continue }
					ownEnums[enumIndex].cases[caseIndex].values?.runs = carrierValues.useByEnd[End(of: Level(name: levelName), fields: fields)]?.runs ?? []
				}
			}
		}
	}

	/// The run of `runs`, which are in order, that ends at `end`: every case of a level asks.
	private static func run(endingAt end: Int, among runs: [Run]) -> Run? {
		runs[..<numberOfRuns(among: runs, endingBy: end)].last.flatMap { $0.end == end ? $0 : nil }
	}

	/// How many of `runs`, which are in order, end at `end` or before it, found without reading each.
	private static func numberOfRuns(among runs: [Run], endingBy end: Int) -> Int {
		var candidates = runs[...]
		while !candidates.isEmpty {
			let middle = candidates.startIndex + candidates.count / 2
			candidates = runs[middle].end > end ? candidates[..<middle] : candidates[(middle + 1)...]
		}
		return candidates.startIndex
	}

	/// Whose values a sequence holds.
	private struct Level: Hashable {
		/// What the names of its structs begin with.
		let name: String
		/// The library type that is forwarded the values, or `nil` for a level of the plain carriers, which `name` tells apart.
		var forwardingLibrary: TypeDescription?
	}

	/// The level whose values a case of the enum `enumType` takes as `fields`, or `nil` where the case takes them positionally
	/// whatever the seam's module decides.
	private static func level(ofEnum enumType: TypeDescription, isSendable: Bool, fields: [SeamSignature.Hole.Field]) -> Level? {
		if let name = level(ofEnum: enumType) {
			Level(name: name)
		} else if isSendable, takesForwardedValuesInStruct(fields), let library = fields.first?.declaringType {
			Level(name: ReservedName.forwardedValuesTypeNameStem(ofSeamStem: DependencyTreeGenerator.seamStem(of: library)), forwardingLibrary: library)
		} else {
			nil
		}
	}

	/// Whether a case of a `@Sendable` enum that takes `fields` takes them in the one struct of what the library type it leads
	/// to is forwarded. A case inside a fill that is filled itself, which also takes what the fill around it is forwarded, takes
	/// them in a struct of its own.
	static func takesForwardedValuesInStruct(_ fields: [SeamSignature.Hole.Field]) -> Bool {
		fields.count > maximumPositionalValues && fields.allSatisfy { $0.declaringType == fields.first?.declaringType }
	}

	/// Values that cases of a level of a seam's plain carriers take, each case's a prefix of the longest: what the type binds
	/// before each property (`SeamScopeEnumsByType` cuts those cases of every hole type from what the type binds), or, where
	/// they don't begin so, what a call hands on, the values among them that the library type forwards, without those that the
	/// library type it builds is forwarded too (`SeamScopeEnumsByType`, `fieldsHandedOn(toCall:among:)`).
	private struct Sequence {
		let level: Level
		var lengths = Set<Int>()
		var longest: [SeamSignature.Hole.Field]
		var takesValuesPositionally = false
		var runs = [Run]()

		/// Whether `fields`, the values of a case of the level that begin with the same `Labels` as the sequence, begin it or
		/// are begun by it. Of the sequences with more values than `Labels` compares, one is what the type binds, in its order,
		/// and the other the values among them that it is forwarded, so they agree where they agree on the last value of the
		/// shorter.
		func isBegun(by fields: [SeamSignature.Hole.Field]) -> Bool {
			let last = min(fields.count, longest.count) - 1
			return fields[last].property.label == longest[last].property.label
		}
	}

	/// The labels of the first values of a level, at most `maximumPositionalValues`: the only ones by which calls that leave
	/// out different values can differ, as they do so only where the library type forwards no more.
	private struct Labels: Hashable {
		init(of level: Level, fields: some Collection<SeamSignature.Hole.Field>) {
			self.level = level
			labels = fields.prefix(maximumPositionalValues).map(\.property.label)
		}

		let level: Level
		let labels: [String]
	}

	/// Where the values of a case end: how many they are, the first ones' labels, and the last one's, which together tell
	/// apart the sequences of the level.
	private struct End: Hashable {
		init(of level: Level, fields: some BidirectionalCollection<SeamSignature.Hole.Field>) {
			first = Labels(of: level, fields: fields)
			count = fields.count
			lastLabel = fields.last?.property.label
		}

		let first: Labels
		let count: Int
		let lastLabel: String?
	}

	/// The sequences of the levels of `scopeEnums`' carriers that take values, but for those a `@Sendable` one takes positionally, in the order the enums first meet them,
	/// never by name: renaming a type reorders nothing. A level of the plain carriers has at most two of more than
	/// `maximumPositionalValues` values, and a library type's forwarded values are one. Each case looks up its sequence by at
	/// most that many beginnings of its values, only those as long as a sequence of the level, however many sequences the
	/// level has, so this grows with the cases.
	private static func sequences(of scopeEnums: [SeamSignature.ScopeEnum]) -> [Sequence] {
		var sequences = [Sequence]()
		var indicesByBeginning = [Labels: [Int]]()
		var indexByAllLabels = [Labels: Int]()
		// How many values the sequences of each level in `indexByAllLabels` have, with how many of them have as many.
		var sequencesByCount = [Level: [Int: Int]]()
		var steps = 0
		for scopeEnum in scopeEnums {
			for enumCase in scopeEnum.cases {
				guard let fields = enumCase.values?.fields, !fields.isEmpty, let level = level(ofEnum: scopeEnum.type, isSendable: scopeEnum.key.isSendable, fields: fields) else { continue }
				let compared = min(fields.count, maximumPositionalValues)
				var existing = indicesByBeginning[Labels(of: level, fields: fields), default: []].first { index in
					steps += 1
					return sequences[index].isBegun(by: fields)
				}
				for count in sequencesByCount[level, default: [:]].keys.filter({ $0 < compared }).sorted(by: >) where existing == nil {
					steps += 1
					existing = indexByAllLabels[Labels(of: level, fields: fields[..<count])]
				}
				let index: Int
				if let existing {
					index = existing
				} else {
					index = sequences.count
					sequences.append(Sequence(level: level, longest: []))
				}
				sequences[index].takesValuesPositionally = sequences[index].takesValuesPositionally || scopeEnum.takesValuesPositionally
				sequences[index].lengths.insert(fields.count)
				if sequences[index].longest.count < fields.count {
					if indexByAllLabels.removeValue(forKey: Labels(of: level, fields: sequences[index].longest)) != nil {
						let count = sequences[index].longest.count
						let others = sequencesByCount[level, default: [:]][count, default: 0] - 1
						sequencesByCount[level, default: [:]][count] = others > 0 ? others : nil
					}
					for count in sequences[index].longest.count..<max(compared, sequences[index].longest.count) {
						indicesByBeginning[Labels(of: level, fields: fields[...count]), default: []].append(index)
					}
					sequences[index].longest = fields
					if fields.count < maximumPositionalValues {
						indexByAllLabels[Labels(of: level, fields: fields)] = index
						sequencesByCount[level, default: [:]][fields.count, default: 0] += 1
					}
				}
			}
		}
		GenerationWork.record(steps, by: .declaringLevelsOfHoleTypes)
		return sequences
	}

	/// The runs of each seam's levels among `scopeEnums`, by seam. Each enum is read once, with its own seam's.
	static func bySeam(of scopeEnums: [SeamSignature.ScopeEnum]) -> [TypeDescription: SeamCarrierValues] {
		Dictionary(grouping: scopeEnums, by: \.key.seamType)
			.mapValues(SeamCarrierValues.init(scopeEnums:))
			.filter { !$0.value.isEmpty }
	}

	/// The level a seam's plain carrier enum describes, which names the level's structs whatever hole type the enum is of:
	/// `__safeDI_` and the type the enum is nested for, nothing for the seam's own root; `nil` for an enum that is no plain
	/// carrier.
	static func level(ofEnum enumType: TypeDescription) -> String? {
		guard let carrier = ReservedName.seamCarrier(ofEnum: enumType), !carrier.isSendable else { return nil }
		return ReservedName.builderFunctionNamePrefix + (carrier.describedTypeName ?? "")
	}

	/// Whether no level is cut into runs.
	var isEmpty: Bool {
		sequences.isEmpty
	}

	/// How a member of the enum `enumType` takes `fields`, its case's values: the struct of the run they end, or positionally
	/// where they are cut into no runs. `nil` where the enum is no carrier, or a `@Sendable` one whose case takes few values.
	func use(ofEnum enumType: TypeDescription, fields: [SeamSignature.Hole.Field]) -> Use? {
		guard let carrier = ReservedName.seamCarrier(ofEnum: enumType) else { return nil }
		return Self.level(ofEnum: enumType, isSendable: carrier.isSendable, fields: fields).map { level in
			useByEnd[End(of: level, fields: fields)] ?? Use(run: nil, runs: [], count: fields.count)
		}
	}

	/// The struct of what the library type `library` is forwarded, or `nil` where they are handed positionally.
	func run(ofValuesForwardedTo library: TypeDescription) -> Run? {
		runByForwardingLibrary[library]
	}

	/// A run of a sequence of values, which a struct holds.
	typealias Run = SeamSignature.ScopeEnum.ValuesRun

	/// How a member takes its case's values.
	struct Use: Hashable, Sendable {
		/// The run whose struct the member takes, or `nil` where it takes each value positionally.
		let run: Run?
		/// The runs of the sequence the values begin.
		let runs: [Run]
		/// How many values the member's case has.
		let count: Int

		/// The positions of the values the member takes positionally.
		var extras: Range<Int> {
			(run?.end ?? 0)..<count
		}

		/// The names a closure or function that takes the values names its parameters, for `fields`, its values, under
		/// `payloadName`: the struct under the payload's name, then each value after it under the payload's name joined with
		/// its label.
		func parameterNames(of fields: [SeamSignature.Hole.Field], inPayloadNamed payloadName: String) -> [String] {
			var names = run == nil ? [String]() : [payloadName]
			for field in fields[extras.clamped(to: 0..<fields.count)] {
				names.append(SeamHoles.argumentName(of: field, inPayloadNamed: payloadName))
			}
			return names
		}

		/// What reads the value at `index` of `fields` from the parameters `parameterNames(of:inPayloadNamed:)` names: the
		/// struct's field, through `previous` for a run before the struct's own, or the value's own parameter. A deferred
		/// parameter's field holds its memo, whose instance is the value, unless `bindingMemo`.
		func read(ofFieldAt index: Int, of fields: [SeamSignature.Hole.Field], inPayloadNamed payloadName: String, bindingMemo: Bool) -> String {
			let field = fields[index]
			guard let hops = hops(toFieldAt: index) else { return SeamHoles.argumentRead(of: field, inPayloadNamed: payloadName, bindingMemo: bindingMemo) }
			let path = payloadName + String(repeating: ".\(SeamCarrierValues.previousName)", count: hops) + "." + field.property.label.spelledAsMemberReference
			return field.wrapperTypeHanded != nil && !bindingMemo ? "\(path).\(Dependency.lazilyInstantiatedInstancePropertyName)" : path
		}

		/// How many runs before the struct's own hold the value at `index`, or `nil` where the member takes it positionally:
		/// the runs that end after the value, but for the struct's own. Every value that a member reads asks.
		func hops(toFieldAt index: Int) -> Int? {
			guard let run, index < run.end else { return nil }
			return SeamCarrierValues.numberOfRuns(among: runs, endingBy: run.end - 1) - SeamCarrierValues.numberOfRuns(among: runs, endingBy: index)
		}

		/// The struct's type, as `seamType` (the seam, where a caller spells it) qualifies it.
		func structType(qualifiedBy seamType: TypeDescription?) -> TypeDescription? {
			run?.structType(qualifiedBy: seamType)
		}
	}

	/// The name of a run's struct's field that holds the run before it.
	static let previousName = "previous"

	/// The declarations of every level's structs, in the order the enums first meet the sequences, then run order, each `nonisolated` and as
	/// visible as the carrier it is handed through, each field at its own access.
	func declarations(typesDeclaredEscaping: Set<TypeDescription>, indent: String) -> [String] {
		var declarations = [String]()
		let memberIndent = indent + ScopeGenerator.standardIndent
		let bodyIndent = memberIndent + ScopeGenerator.standardIndent
		for sequence in sequences {
			var previousRun: Run?
			for run in sequence.runs {
				let fields = sequence.longest[(previousRun?.end ?? 0)..<run.end]
				let previous = previousRun?.structType(qualifiedBy: nil)
				// A public struct is `Sendable` without saying so only where it is `@frozen` and every field is `Sendable`, which
				// Swift 6.2 then finds for itself: an actor's initializer takes what a `@Sendable` member returns only where what
				// the member is handed is ("sending … risks causing data races"). `@frozen` asks for `public` fields alone.
				let isFrozen = sequence.level.forwardingLibrary != nil && fields.allSatisfy { AccessLevel.normalized($0.access) == .public }
				var lines = [
					"\(indent)/// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.",
					"\(indent)\(isFrozen ? "@frozen " : "")nonisolated public struct \(run.typeName) {",
				]
				var parameters = [String]()
				if let previous {
					lines.append("\(memberIndent)public let \(Self.previousName): \(previous.asSource)")
					parameters.append("\(Self.previousName): \(previous.asSource)")
				}
				for field in fields {
					let type = field.wrapperTypeHanded ?? field.property.typeDescription
					lines.append("\(memberIndent)\(AccessLevel.normalized(field.access).spelling) let \(field.property.label.spelledAsMemberDeclarationName): \(type.asSource)")
					parameters.append("\(field.property.label.spelledAsAssigningParameter(labeled: field.property.label)): \((field.wrapperTypeHanded ?? field.property.typeDescription.asFunctionParameter(amongTypesDeclaredEscaping: typesDeclaredEscaping)).asSource)")
				}
				lines.append("")
				lines.append("\(memberIndent)init(\(parameters.joined(separator: ", "))) {")
				if previous != nil {
					lines.append("\(bodyIndent)self.\(Self.previousName) = \(Self.previousName)")
				}
				for field in fields {
					lines.append("\(bodyIndent)self.\(field.property.label.spelledAsMemberDeclarationName) = \(field.property.label.spelledAsAssigningParameterName)")
				}
				lines.append("\(memberIndent)}")
				lines.append("\(indent)}")
				declarations.append(lines.joined(separator: "\n"))
				previousRun = run
			}
		}
		return declarations
	}
}

extension SeamSignature.ScopeEnum.ValuesRun {
	/// The name the seam's tree binds the struct under: the struct's own, `__safeDI_<Level>Values<end>`, with `_values` for
	/// `Values`, so two structs never share one.
	var bindingName: String {
		let end = typeName.reversed().prefix { $0.isNumber || $0 == "_" }.count
		return "\(typeName.dropLast("Values".count + end))_values\(typeName.suffix(end))"
	}

	/// The struct's type, as `seamType` (the seam, where a caller spells it) qualifies it.
	func structType(qualifiedBy seamType: TypeDescription?) -> TypeDescription {
		guard let seamType else { return .simple(name: typeName, generics: []) }
		return .nested(name: typeName, parentType: seamType, generics: [])
	}
}
