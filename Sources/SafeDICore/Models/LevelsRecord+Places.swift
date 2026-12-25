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

// The places a module that calls a library fills, read from what the library's file says of its builders.

extension LevelsRecord {
	/// The places the builders reach, and the levels, as a call of the library reads them.
	///
	/// A place is listed once for each root level of its library, plain or `@Sendable`, that leads to it: with the values the
	/// members on the shortest way hand on, and beside them what other ways hand under a label (`Hole.factsOfOtherWays`). The
	/// places are in the order of their distance from the builders, equally near ones in the order of the members that lead there.
	///
	/// Work: each level's members once for each time what reaches the level changes, which each label a level is handed does
	/// at most once for each form of it, and the way to each place.
	/// - Parameter signaturesBeneath: The signatures of at least the libraries the record names (`librariesBeneath`), by type.
	func placesHandedToCallers(signaturesBeneath: [TypeDescription: SeamSignature]) -> (holes: [SeamSignature.Hole], scopeEnums: [SeamSignature.ScopeEnum]) {
		var reader = LevelsRecordReader(self, signaturesBeneath: signaturesBeneath)
		let holes = reader.holes()
		return (holes, reader.scopeEnums(holding: holes))
	}

	/// The labels out of reach at each place the builders reach, by its case (`SeamSignature.Hole.fillCaseKey`), as the levels
	/// on the ways there and the libraries beneath say, and what the record lists at the place.
	func labelsOutOfReach(signaturesBeneath: [TypeDescription: SeamSignature]) -> [String: (withheld: Set<String>, replaced: Set<String>)] {
		var reader = LevelsRecordReader(self, signaturesBeneath: signaturesBeneath)
		return reader.labelsOutOfReach()
	}
}

/// Reads the places a record's levels lead to (`LevelsRecord.placesHandedToCallers()`).
private struct LevelsRecordReader {
	init(_ record: LevelsRecord, signaturesBeneath: [TypeDescription: SeamSignature]) {
		self.record = record
		var indexByKey = [SeamSignature.ScopeEnum.Key: Int]()
		for (index, level) in record.levels.enumerated() where indexByKey[level.key] == nil {
			indexByKey[level.key] = index
		}
		self.indexByKey = indexByKey
		for library in record.librariesBeneath {
			guard let signature = signaturesBeneath[library] else { continue }
			let keyByLabel = Dictionary(signature.builders.map { ($0.label, $0.enumKey) }, uniquingKeysWith: { first, _ in first })
			for hole in signature.holes {
				let labels = LabelsBeneath(of: hole)
				GenerationWork.record(1 + labels.withheld.count + labels.replaced.count, by: .readingLevelsRecords)
				labelsBeneathByCase[hole.fillCaseKey, default: LabelsBeneath()].formUnion(labels)
				if let key = keyByLabel[hole.builderLabel] {
					labelsBeneathByKey[key, default: LabelsBeneath()].formUnion(labels)
				}
			}
		}
	}

	/// The holes of the places the builders reach.
	mutating func holes() -> [SeamSignature.Hole] {
		let reached = reachedFromBuilders()
		var holes = [SeamSignature.Hole]()
		for index in reached.levels.indices {
			let level = record.levels[reached.levels[index].opening.level]
			for (position, member) in level.members.enumerated() {
				if case let .place(place?) = member.kind {
					holes.append(hole(of: place, at: position, ofLevelAt: index, in: reached))
				}
			}
		}
		return holes
	}

	/// See `LevelsRecord.labelsOutOfReach(signaturesBeneath:)`.
	mutating func labelsOutOfReach() -> [String: (withheld: Set<String>, replaced: Set<String>)] {
		var labels = [String: (withheld: Set<String>, replaced: Set<String>)]()
		for reachedLevel in reachedFromBuilders().levels {
			let level = record.levels[reachedLevel.opening.level]
			for member in level.members {
				guard case let .place(place?) = member.kind else { continue }
				let key = level.fillCaseKey(of: member)
				labels[key, default: ([], [])].withheld.formUnion(forms(at: member, of: level, beneath: reachedLevel).filter(\.value.isHidden).keys)
				labels[key, default: ([], [])].withheld.formUnion(place.labelsWithheld)
				labels[key, default: ([], [])].replaced.formUnion(labelsReplaced(at: place, caseKey: key))
			}
		}
		return labels
	}

	/// The levels as a call reads them, each place's case with the sites of its `holes`, or, where the library's own tree fills
	/// it on every way, with the site on the shortest way from its library's root level.
	func scopeEnums(holding holes: [SeamSignature.Hole]) -> [SeamSignature.ScopeEnum] {
		var sitesByMember = [String: [SeamSignature.Hole.Site]]()
		for hole in holes {
			sitesByMember[hole.fillCaseKey, default: []].append(hole.site)
		}
		return record.levels.enumerated().map { index, level in
			SeamSignature.ScopeEnum(
				key: level.key,
				typeName: level.typeName,
				rootTypeName: level.rootTypeName,
				builderLabel: level.builderLabel,
				cases: level.members.enumerated().map { position, member in
					let kind: SeamSignature.ScopeEnum.Case.Kind
					switch member.kind {
					case .place:
						let sites = sitesByMember[level.fillCaseKey(of: member)]
						kind = .place(sites: sites ?? [siteOfFilledPlace[MemberOfLevel(level: index, member: position)] ?? SeamSignature.Hole.Site(seamType: level.key.seamType, path: [member.property])])
					case let .nested(key, type, isIndirect):
						kind = .nested(enumKey: key, enumType: type, isIndirect: isIndirect)
					case let .inner(key, type, isIndirect):
						kind = .inner(enumKey: key, enumType: type, isIndirect: isIndirect)
					case let .fill(innerKey, innerType, key, type, isIndirect):
						kind = .fill(innerKey: innerKey, innerEnumType: innerType, enumKey: key, enumType: type, isIndirect: isIndirect)
					}
					var enumCase = SeamSignature.ScopeEnum.Case(storing: member.name, kind: kind, values: member.values, memberValuesTypeName: member.memberValuesTypeName)
					enumCase.property = member.property
					return enumCase
				},
				takesValuesPositionally: level.takesValuesPositionally,
			)
		}
	}

	fileprivate typealias Field = SeamSignature.Hole.Field

	/// A level, and whether the root level of its library that leads to it is the `@Sendable` one.
	fileprivate struct Opening {
		let level: Int
		let isSendable: Bool
		/// The builder whose root level leads here.
		let builder: Int
	}

	/// A level reached, by the shortest way, and what every way to it hands on.
	fileprivate struct ReachedLevel {
		let opening: Opening
		/// The level the shortest way comes from, and its member that leads here; `nil` for a level a walk starts at.
		let parent: (index: Int, member: Int)?
		/// What a type beneath reads of each label on the shortest way, the outermost declaration first.
		var fieldsOnShortestWay: [Field]
		/// The forms of each label some way hands on.
		var formsByLabel: [String: Forms]
	}

	/// What ways to a level hand on of one label.
	fileprivate struct Forms: Equatable {
		var fields = [Field]()
		/// Whether some way hands nothing under the label, and hides what is declared above it.
		var isHidden = false
		/// Whether some way leaves the label to what is above the level the walk starts at.
		var isPassed = false

		/// Adds `other`'s forms, and says whether there was one to add.
		mutating func formUnion(_ other: Self) -> Bool {
			let added = other.fields.filter { !fields.contains($0) }
			fields += added
			let isChanged = !added.isEmpty || other.isHidden && !isHidden || other.isPassed && !isPassed
			isHidden = isHidden || other.isHidden
			isPassed = isPassed || other.isPassed
			return isChanged
		}

		static let passed: Self = {
			var forms = Self()
			forms.isPassed = true
			return forms
		}()
	}

	fileprivate struct ReachedLevels {
		/// In the order of their distance.
		var levels = [ReachedLevel]()
	}

	/// What the levels of a called library hand on from their root level to the places a fill fills, and the shortest way there.
	fileprivate struct ThroughCalledLibrary {
		let reached: ReachedLevels
		/// The level and the member of the nearest place.
		let place: (index: Int, member: Int)?
		let fieldsOnShortestWay: [Field]
		let formsByLabel: [String: Forms]
	}

	fileprivate struct MemberOfLevel: Hashable {
		let level: Int
		let member: Int
	}

	/// What a library beneath says of a place, or of every place one of its builders fills.
	fileprivate struct LabelsBeneath {
		init() {}

		init(of hole: SeamSignature.Hole) {
			for way in hole.ways {
				withheld.formUnion(way.uncarriedDeclarations.map(\.property.label))
				replaced.formUnion(way.cycleReentryDeclarations.map(\.property.label))
				replaced.formUnion(way.reenteringCallDeclarations.map(\.property.label))
				replaced.formUnion(way.reenteringPlaceFields.map(\.carried.field.property.label))
				replaced.formUnion(way.declarationsHiddenByFields.map(\.property.label))
				handed.formUnion(way.fields.map(\.property.label))
			}
		}

		/// The labels some way there keeps out of reach, and those it hands another value of than one module's.
		private(set) var withheld = Set<String>()
		private(set) var replaced = Set<String>()
		/// The labels some way there hands a value of.
		private(set) var handed = Set<String>()

		mutating func formUnion(_ other: Self) {
			withheld.formUnion(other.withheld)
			replaced.formUnion(other.replaced)
			handed.formUnion(other.handed)
		}
	}

	private let record: LevelsRecord
	/// By the case of the place, for a place a library beneath hands up.
	private var labelsBeneathByCase = [String: LabelsBeneath]()
	/// By the builder, for a place of a library beneath that a type of the record's library fills.
	private var labelsBeneathByKey = [SeamSignature.ScopeEnum.Key: LabelsBeneath]()
	private let indexByKey: [SeamSignature.ScopeEnum.Key: Int]
	private var throughCalledLibraryByKey = [SeamSignature.ScopeEnum.Key: ThroughCalledLibrary]()
	private var siteOfFilledPlace = [MemberOfLevel: SeamSignature.Hole.Site]()

	private mutating func reachedFromBuilders() -> ReachedLevels {
		levelsReached(from: record.builders.enumerated().compactMap { builder, taken in
			indexByKey[taken.enumKey].map { Opening(level: $0, isSendable: taken.enumKey.isSendable, builder: builder) }
		})
	}

	/// The levels `starts` lead to, `starts` first, each once for each root level of its library that leads there.
	private mutating func levelsReached(from starts: [Opening]) -> ReachedLevels {
		var reached = ReachedLevels()
		var indexByOpening = [Int: Int]()
		func number(of opening: Opening) -> Int {
			opening.level * 2 + (opening.isSendable ? 1 : 0)
		}
		for start in starts where indexByOpening[number(of: start)] == nil {
			indexByOpening[number(of: start)] = reached.levels.count
			reached.levels.append(ReachedLevel(opening: start, parent: nil, fieldsOnShortestWay: [], formsByLabel: [:]))
		}
		var pending = Array(reached.levels.indices)
		var isPending = [Bool](repeating: true, count: pending.count)
		var next = 0
		while next < pending.count {
			let index = pending[next]
			next += 1
			isPending[index] = false
			let opening = reached.levels[index].opening
			for (position, member) in record.levels[opening.level].members.enumerated() {
				guard let key = member.kind.levelHeld, let level = indexByKey[key] else { continue }
				var forms = Self.adding(member, of: record.levels[opening.level], to: reached.levels[index].formsByLabel)
				var through: ThroughCalledLibrary?
				if case let .fill(innerKey, innerType, _, _, _) = member.kind, innerType != nil {
					through = throughCalledLibrary(of: innerKey)
					forms = Self.adding(through?.formsByLabel ?? [:], to: forms)
				}
				var labelsBeneath: LabelsBeneath?
				if case let .fill(innerKey, _, _, _, _) = member.kind {
					labelsBeneath = labelsBeneathByKey[innerKey]
					forms = Self.adding(labelsBeneath, to: forms)
				}
				GenerationWork.record(1 + forms.count, by: .readingLevelsRecords)
				let isSendable = if case .inner = member.kind {
					key.isSendable
				} else {
					opening.isSendable
				}
				let held = Opening(level: level, isSendable: isSendable, builder: opening.builder)
				if let known = indexByOpening[number(of: held)] {
					if reached.levels[known].parent != nil, reached.levels[known].add(forms), !isPending[known] {
						isPending[known] = true
						pending.append(known)
					}
				} else {
					var fields = Self.adding(member, of: record.levels[opening.level], to: reached.levels[index].fieldsOnShortestWay)
					fields = through.map { Self.adding($0.fieldsOnShortestWay, to: fields) } ?? fields
					fields = Self.adding(labelsBeneath, to: fields)
					indexByOpening[number(of: held)] = reached.levels.count
					pending.append(reached.levels.count)
					isPending.append(true)
					reached.levels.append(ReachedLevel(opening: held, parent: (index, position), fieldsOnShortestWay: fields, formsByLabel: forms))
				}
			}
		}
		return reached
	}

	/// What a called library's levels hand on beneath the root level of `key` to its places.
	private mutating func throughCalledLibrary(of key: SeamSignature.ScopeEnum.Key) -> ThroughCalledLibrary? {
		if let known = throughCalledLibraryByKey[key] {
			return known
		} else if let level = indexByKey[key] {
			// A call inside a fill that opens the same library again adds nothing its first opening doesn't.
			throughCalledLibraryByKey[key] = ThroughCalledLibrary(reached: ReachedLevels(), place: nil, fieldsOnShortestWay: [], formsByLabel: [:])
			let reached = levelsReached(from: [Opening(level: level, isSendable: key.isSendable, builder: 0)])
			var nearest: (index: Int, member: Int)?
			var fieldsOnShortestWay = [Field]()
			var formsByLabel: [String: Forms]?
			for (index, reachedLevel) in reached.levels.enumerated() {
				for (position, member) in record.levels[reachedLevel.opening.level].members.enumerated() {
					guard case .place = member.kind else { continue }
					let forms = Self.adding(member, of: record.levels[reachedLevel.opening.level], to: reachedLevel.formsByLabel)
					GenerationWork.record(1 + forms.count, by: .readingLevelsRecords)
					if nearest == nil {
						nearest = (index, position)
						fieldsOnShortestWay = Self.adding(member, of: record.levels[reachedLevel.opening.level], to: reachedLevel.fieldsOnShortestWay)
					}
					formsByLabel = formsByLabel.map { Self.joining($0, forms).joined } ?? forms
					let memberOfLevel = MemberOfLevel(level: reachedLevel.opening.level, member: position)
					if siteOfFilledPlace[memberOfLevel] == nil {
						siteOfFilledPlace[memberOfLevel] = SeamSignature.Hole.Site(
							seamType: record.levels[reachedLevel.opening.level].key.seamType,
							path: way(toMember: position, ofLevelAt: index, in: reached).declaredPath.map(\.property),
						)
					}
				}
			}
			let through = ThroughCalledLibrary(
				reached: reached,
				place: nearest,
				// A fill binds a value of the called library's parameter from that library's level: the value is no parameter of the
				// library whose tree fills the place.
				fieldsOnShortestWay: fieldsOnShortestWay.map { $0.boundFromParameter(false) },
				formsByLabel: (formsByLabel ?? [:]).mapValues { forms in
					var forms = forms
					forms.fields = forms.fields.map { $0.boundFromParameter(false) }
					return forms
				},
			)
			throughCalledLibraryByKey[key] = through
			return through
		} else {
			return nil
		}
	}

	/// `forms` beneath `member` of `level`.
	private static func adding(_ member: LevelsRecord.Member, of level: LevelsRecord.Level, to forms: [String: Forms]) -> [String: Forms] {
		var forms = forms
		for label in level.labelsWithheld {
			forms[label] = Forms(isHidden: true)
		}
		for label in member.values?.labelsBoundLater ?? [] {
			forms[label] = Forms(isHidden: true)
		}
		for field in member.values?.fields ?? [] {
			forms[field.property.label] = Forms(fields: [field.boundFromParameter(field.seamParameterOrigin != nil)])
		}
		return forms
	}

	/// `forms` beneath a fill of a place to which a called library's levels hand `added`.
	private static func adding(_ added: [String: Forms], to forms: [String: Forms]) -> [String: Forms] {
		var beneath = forms
		for (label, ofLabel) in added {
			var ofLabel = ofLabel
			if ofLabel.isPassed {
				ofLabel.isPassed = false
				_ = ofLabel.formUnion(forms[label] ?? .passed)
			}
			beneath[label] = ofLabel
		}
		return beneath
	}

	/// `forms` beneath a place of which a library beneath says `labels`.
	private static func adding(_ labels: LabelsBeneath?, to forms: [String: Forms]) -> [String: Forms] {
		var forms = forms
		for label in labels?.withheld ?? [] {
			if labels?.handed.contains(label) == true {
				forms[label, default: Forms()].isHidden = true
			} else {
				forms[label] = Forms(isHidden: true)
			}
		}
		return forms
	}

	/// `fields` beneath a place of which a library beneath says `labels`.
	private static func adding(_ labels: LabelsBeneath?, to fields: [Field]) -> [Field] {
		guard let labels, !labels.withheld.isEmpty else { return fields }
		return fields.filter { !labels.withheld.contains($0.property.label) || labels.handed.contains($0.property.label) }
	}

	/// What some way to `member`, a place of `level`, hands on of each label.
	private func forms(at member: LevelsRecord.Member, of level: LevelsRecord.Level, beneath reachedLevel: ReachedLevel) -> [String: Forms] {
		Self.adding(labelsBeneathByCase[level.fillCaseKey(of: member)], to: Self.adding(member, of: level, to: reachedLevel.formsByLabel))
	}

	/// The labels replaced at `place`, whose case is `caseKey`, sorted.
	private func labelsReplaced(at place: LevelsRecord.Place, caseKey: String) -> [String] {
		(labelsBeneathByCase[caseKey]?.replaced ?? []).union(place.labelsReplaced).sorted()
	}

	/// The forms of two ways, and whether `other` adds any to `forms`.
	fileprivate static func joining(_ forms: [String: Forms], _ other: [String: Forms]) -> (joined: [String: Forms], isChanged: Bool) {
		var joined = forms
		var isChanged = false
		for (label, ofLabel) in other {
			isChanged = joined[label, default: .passed].formUnion(ofLabel) || isChanged
		}
		for label in forms.keys where other[label] == nil {
			isChanged = joined[label, default: .passed].formUnion(.passed) || isChanged
		}
		return (joined, isChanged)
	}

	/// `fields` beneath `member` of `level`: the nearest declaration of each label, in the order of the declarations.
	private static func adding(_ member: LevelsRecord.Member, of level: LevelsRecord.Level, to fields: [Field]) -> [Field] {
		let bound = member.values?.fields.map { $0.boundFromParameter($0.seamParameterOrigin != nil) } ?? []
		let boundLabels = Set(bound.map(\.property.label)).union(member.values?.labelsBoundLater ?? []).union(level.labelsWithheld)
		return fields.filter { !boundLabels.contains($0.property.label) } + bound
	}

	/// `fields` beneath a fill of a place to which a called library's levels hand `added`.
	private static func adding(_ added: [Field], to fields: [Field]) -> [Field] {
		let labels = Set(added.map(\.property.label))
		return fields.filter { !labels.contains($0.property.label) } + added
	}

	// MARK: Ways

	/// The way to a member, from the level its walk starts at.
	fileprivate struct Way {
		/// The properties to the call of each library that hands the place up, outermost first.
		var passedUpRoute = [SeamSignature.Hole.DeclaredProperty]()
		/// The properties from the root level of the library that holds the place to the place.
		var declaredPath = [SeamSignature.Hole.DeclaredProperty]()
		/// The properties, and what each builds, since the last fill's place or the library's root level, the place left out.
		var stack = [(property: Property, concreteType: TypeDescription)]()
		var typesToOwner = [SeamSignature.Hole.PathType]()
		var route = [SeamSignature.Hole.RouteStep]()
		/// The first library called on the way that hands the place up.
		var firstLibrary: TypeDescription?
	}

	/// The shortest way to the member at `position` of the level at `index` of `reached`.
	private func way(toMember position: Int, ofLevelAt index: Int, in reached: ReachedLevels) -> Way {
		var steps = [(index: Int, member: Int)]()
		var step: (index: Int, member: Int)? = (index, position)
		while let current = step {
			steps.append(current)
			step = reached.levels[current.index].parent
		}
		var way = Way()
		for (index, position) in steps.reversed() {
			let level = record.levels[reached.levels[index].opening.level]
			let member = level.members[position]
			let declared = SeamSignature.Hole.DeclaredProperty(property: member.property, declaringType: level.describedType, declarationLocation: nil)
			switch member.kind {
			case .place:
				way.declaredPath.append(declared)
			case let .nested(key, _, _):
				way.declaredPath.append(declared)
				way.append(level: indexByKey[key].map { record.levels[$0] }, builtBy: member.property)
				way.route.append(member.routeStep)
			case let .inner(key, _, _):
				way.passedUpRoute += way.declaredPath + [declared]
				way.declaredPath = []
				way.stack = []
				way.route = []
				way.firstLibrary = way.firstLibrary ?? key.seamType
				way.append(level: indexByKey[key].map { record.levels[$0] }, builtBy: nil)
			case let .fill(innerKey, _, key, _, _):
				way.declaredPath.append(declared)
				way.route.append(member.routeStep)
				way.append(level: indexByKey[innerKey].map { record.levels[$0] }, builtBy: nil)
				way.stack = []
				if let through = throughCalledLibraryByKey[innerKey], let place = through.place {
					let inner = self.way(toMember: place.member, ofLevelAt: place.index, in: through.reached)
					way.declaredPath += inner.passedUpRoute + inner.declaredPath
					way.typesToOwner += inner.typesToOwner
					way.stack = inner.stack
				}
				way.append(level: indexByKey[key].map { record.levels[$0] }, builtBy: way.declaredPath.last?.property)
			}
		}
		return way
	}

	/// The hole of `place`, the member at `position` of the level at `index` of `reached`.
	private func hole(of place: LevelsRecord.Place, at position: Int, ofLevelAt index: Int, in reached: ReachedLevels) -> SeamSignature.Hole {
		let reachedLevel = reached.levels[index]
		let level = record.levels[reachedLevel.opening.level]
		let member = level.members[position]
		let builder = record.builders[reachedLevel.opening.builder]
		let way = way(toMember: position, ofLevelAt: index, in: reached)
		let caseKey = level.fillCaseKey(of: member)
		let fields = Self.adding(labelsBeneathByCase[caseKey], to: Self.adding(member, of: level, to: reachedLevel.fieldsOnShortestWay))
		let forms = forms(at: member, of: level, beneath: reachedLevel)
		let labelsReplaced = labelsReplaced(at: place, caseKey: caseKey)
		GenerationWork.record(1 + forms.count + way.passedUpRoute.count + way.declaredPath.count, by: .readingLevelsRecords)
		let stack = way.stack.reversed().flatMap { entry in
			(entry.property.asLazilyInstantiatedInstanceProperty.map { [(property: $0, concreteType: entry.concreteType)] } ?? []) + [entry]
		}
		let labelsNotHanded = Set(place.labelsWithheld).union(forms.filter(\.value.isHidden).keys)
		return SeamSignature.Hole(
			storing: place.ownerType,
			declaringModuleNames: place.declaringModuleNames,
			property: place.property,
			instantiatedType: place.instantiatedType,
			declarationLocation: place.declarationLocation,
			erasedToConcreteExistential: place.erasedToConcreteExistential,
			sitePath: way.declaredPath.map(\.property),
			declaredSitePath: way.declaredPath.dropLast() + [SeamSignature.Hole.DeclaredProperty(property: place.property, declaringType: place.ownerType, declarationLocation: place.declarationLocation)],
			fillPropertyStack: stack.map(\.property),
			fillConcreteTypeStack: stack.map(\.concreteType),
			builderLabel: builder.label,
			narrowerTierBuilderLabels: builder.narrowerTierLabels,
			internalName: builder.internalName,
			scopeSeamType: level.key.seamType,
			scopeSeamModule: place.libraryModule,
			typesToOwner: way.typesToOwner,
			scopeTypeName: level.typeName,
			enumPlace: SeamSignature.Hole.EnumPlace(
				nestedByTypeIn: level.typeName,
				rootEnumTypeName: level.rootTypeName,
				caseName: member.name,
				valuesTypeName: member.values?.typeName,
				memberValuesTypeName: member.memberValuesTypeName,
				isBuiltBySendableBuilder: reachedLevel.opening.isSendable,
				route: way.route,
				values: member.values?.fields ?? [],
			),
			wrapperFunctionName: nil,
			fields: fields,
			tierAccess: place.tierAccess,
			accessCause: place.accessCause,
			uncarriedDeclarations: labelsNotHanded.sorted().map { SeamSignature.Hole.UncarriedDeclaration(ofLabel: $0, at: place) },
			cycleReentryDeclarations: labelsReplaced.map { SeamSignature.Hole.CycleReentryDeclaration(ofLabel: $0, at: place) },
			reenteringCallDeclarations: [],
			reenteringPlaceFields: [],
			declarationsHiddenByFields: [],
			factsOfOtherWays: Self.factsOfOtherWays(among: forms, besides: fields, labelsNotHanded: labelsNotHanded, labelsReplaced: Set(labelsReplaced), at: place),
			innerSeamType: way.firstLibrary,
			passedUpRoute: way.passedUpRoute,
			isSendable: builder.enumKey.isSendable,
		)
	}

	/// What `forms` hold of each label that the shortest way, which hands `fields`, doesn't, the labels in their order: a
	/// dictionary has none. Each of these tells of its label whether it is one of `labelsReplaced`, or, where the way hands
	/// nothing under it, one of `labelsNotHanded`, as the place's hole does.
	private static func factsOfOtherWays(among forms: [String: Forms], besides fields: [Field], labelsNotHanded: Set<String>, labelsReplaced: Set<String>, at place: LevelsRecord.Place) -> [SeamSignature.Hole.FactsOfOtherWay] {
		let fieldByLabel = Dictionary(fields.map { ($0.property.label, $0) }, uniquingKeysWith: { _, last in last })
		return forms.sorted { $0.key < $1.key }.flatMap { label, ofLabel in
			let onShortestWay = fieldByLabel[label]
			let otherFields = ofLabel.fields.filter { $0 != onShortestWay }.map(Optional.some) + (onShortestWay != nil && (ofLabel.isHidden || ofLabel.isPassed) ? [nil] : [])
			return otherFields.map { field in
				SeamSignature.Hole.FactsOfOtherWay(
					label: label,
					fields: field.map { [$0] } ?? [],
					uncarriedDeclarations: field == nil && labelsNotHanded.contains(label) ? [SeamSignature.Hole.UncarriedDeclaration(ofLabel: label, at: place)] : [],
					cycleReentryDeclarations: labelsReplaced.contains(label) ? [SeamSignature.Hole.CycleReentryDeclaration(ofLabel: label, at: place)] : [],
					reenteringCallDeclarations: [],
					reenteringPlaceFields: [],
					declarationsHiddenByFields: [],
				)
			}
		}
	}
}

extension LevelsRecordReader.ReachedLevel {
	/// Adds what another way here hands on, and says whether it adds any form.
	fileprivate mutating func add(_ forms: [String: LevelsRecordReader.Forms]) -> Bool {
		let (joined, isChanged) = LevelsRecordReader.joining(formsByLabel, forms)
		if isChanged {
			formsByLabel = joined
		}
		return isChanged
	}
}

extension LevelsRecordReader.Way {
	/// Adds the type `level` describes, which the property `property` builds, or a library that is called where there is none.
	fileprivate mutating func append(level: LevelsRecord.Level?, builtBy property: Property?) {
		guard let level else { return }
		typesToOwner.append(SeamSignature.Hole.PathType(type: level.describedType, moduleName: level.moduleName))
		if let property {
			stack.append((property, level.describedType))
		}
	}
}

extension LevelsRecord.Level {
	/// The type the level describes: the library's own for a root level.
	var describedType: TypeDescription {
		key.describedType ?? key.seamType
	}

	/// The key of `member`'s case, as a place's hole spells it (`SeamSignature.Hole.fillCaseKey`).
	func fillCaseKey(of member: LevelsRecord.Member) -> String {
		"\(key.seamType.asSource) \(SeamSignature.ScopeEnum.nestedType(named: typeName, in: rootTypeName).asSource) \(member.name)"
	}
}

extension LevelsRecord.Member {
	/// The step of a way through the member. What it carries, its level's member says.
	fileprivate var routeStep: SeamSignature.Hole.RouteStep {
		let leadsIntoFill = if case .fill = kind {
			true
		} else {
			false
		}
		return SeamSignature.Hole.RouteStep(caseName: name, values: nil, leadsIntoFill: leadsIntoFill)
	}
}

extension LevelsRecord.Kind {
	/// The level the member leads to, or `nil` for a place.
	var levelHeld: SeamSignature.ScopeEnum.Key? {
		switch self {
		case .place: nil
		case let .nested(level, _, _), let .inner(level, _, _), let .fill(_, _, level, _, _): level
		}
	}
}

extension SeamSignature.Hole.Field {
	/// The field, as one bound from a parameter of the library whose tree holds the place, or as none.
	fileprivate func boundFromParameter(_ isSeamParameter: Bool) -> Self {
		if isSeamParameter == self.isSeamParameter {
			self
		} else {
			Self(property: property, access: access, accessCause: accessCause, declaringType: declaringType, declarationLocation: declarationLocation, isReceivedOnlyIfAvailable: isReceivedOnlyIfAvailable, parameterTakingType: parameterTakingType, deferral: deferral, bindsMemo: bindsMemo, isSeamParameter: isSeamParameter, isBoundByPublicMockRoot: isBoundByPublicMockRoot, seamParameterOrigin: seamParameterOrigin)
		}
	}
}

extension SeamSignature.Hole.UncarriedDeclaration {
	/// A declaration of `label` that some way to `place` does not hand on, of which the record holds the label alone. The run
	/// that reads it reports no finding about it: it runs again and computes the library's signature, which says which it is.
	fileprivate init(ofLabel label: String, at place: LevelsRecord.Place) {
		self.init(property: Property(label: label, typeDescription: .void(.tuple)), declaringType: place.ownerType, declarationLocation: nil, builtAfter: nil, reason: .other)
	}
}

extension SeamSignature.Hole.CycleReentryDeclaration {
	/// A declaration of `label` whose value at `place` is another than one module's, of which the record holds the label
	/// alone, as `UncarriedDeclaration.init(ofLabel:at:)`.
	fileprivate init(ofLabel label: String, at place: LevelsRecord.Place) {
		self.init(property: Property(label: label, typeDescription: .void(.tuple)), declaringType: place.ownerType, declarationLocation: nil, parameterTakingType: nil, closedOnProperty: place.property, closedOnBuiltType: place.instantiatedType, closedOnDeclaringType: place.ownerType, reenteringType: place.ownerType)
	}
}
