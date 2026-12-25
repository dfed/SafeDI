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
	/// at most once for each form of it, with the labels the member itself says and those in which two ways differ; and for each
	/// place the labels it is handed and the way there.
	/// - Parameter librariesBeneath: What the files of at least the libraries the record names, and of those they name in turn,
	///   say.
	func placesHandedToCallers(librariesBeneath: LibrariesBeneath) -> (holes: [SeamSignature.Hole], scopeEnums: [SeamSignature.ScopeEnum]) {
		var reader = LevelsRecordReader(self, libraries: librariesBeneath.named(by: self))
		let holes = reader.holes()
		return (holes, reader.scopeEnums(holding: holes))
	}

	/// `labels`, by the case of the place (`SeamSignature.Hole.fillCaseKey`), without those that the levels on the ways to
	/// the place, the libraries beneath and the record's own place say are out of its reach.
	func labelsNotSaid(of labels: [String: LabelsOutOfReach], libraries: LibrariesNamed) -> [String: LabelsOutOfReach] {
		var reader = LevelsRecordReader(self, libraries: libraries)
		return reader.labelsNotSaid(of: labels)
	}

	/// The labels a place's ways declare that a fill of it cannot read: those no way hands on, and those of which a way hands
	/// another value than one module's.
	struct LabelsOutOfReach {
		var withheld = Set<String>()
		/// Those of `withheld` under which the place itself carries no value on a way that withholds them.
		var withheldWithoutField = Set<String>()
		var replaced = Set<String>()
		/// See `LevelsRecord.Place.wrappersHiddenByFields`.
		var wrappersHiddenByFields = Set<Property>()

		var count: Int {
			withheld.count + replaced.count + wrappersHiddenByFields.count
		}

		var isEmpty: Bool {
			withheld.isEmpty && replaced.isEmpty && wrappersHiddenByFields.isEmpty
		}
	}
}

/// What the files of the libraries of modules beneath say of the labels out of a place's reach, which the record of a library
/// that calls them leaves out.
struct LibrariesBeneath: Sendable {
	func holds(_ library: LevelsRecord.Library) -> Bool {
		file(of: library) != nil
	}

	/// Adds what `record`, that of `library`, says. The libraries it names are held before it.
	mutating func add(_ record: LevelsRecord, of library: LevelsRecord.Library) {
		var labelsListed = [String: LevelsRecord.LabelsOutOfReach]()
		var labelsWithheld = [SeamSignature.ScopeEnum.Key: [String]]()
		// What the record names and does not list is its own module's.
		var moduleNames = Dictionary((record.librariesCalled + record.librariesBeneath).map { ($0.type, $0.moduleName) }, uniquingKeysWith: { first, _ in first })
		let librariesListingLabels = record.librariesCalled.filter { file(of: $0)?.labelsListed.isEmpty == false }
		// Places of one call hide the same labels, whose storage the reader of the file shares, and then share one value here.
		var ofLastPlace: (place: LevelsRecord.Place, labels: LevelsRecord.LabelsOutOfReach)?
		for level in record.levels {
			GenerationWork.record(level.members.count, by: .readingLevelsRecords)
			if !level.labelsWithheld.isEmpty, level.key.seamType == library.type {
				labelsWithheld[level.key] = level.labelsWithheld
			}
			for type in [level.key.seamType] + level.members.compactMap(\.kind.libraryCalled) where moduleNames[type] == nil {
				moduleNames[type] = library.moduleName
			}
			for member in level.members {
				guard case let .place(place?) = member.kind, !librariesListingLabels.isEmpty || !place.labelsWithheld.isEmpty || !place.labelsReplaced.isEmpty || !place.wrappersHiddenByFields.isEmpty else { continue }
				let caseKey = level.fillCaseKey(of: member)
				if librariesListingLabels.isEmpty, let ofLastPlace, ofLastPlace.place.labelsWithheld == place.labelsWithheld, ofLastPlace.place.labelsReplaced == place.labelsReplaced, ofLastPlace.place.wrappersHiddenByFields == place.wrappersHiddenByFields {
					GenerationWork.record(1, by: .readingLevelsRecords)
					labelsListed[caseKey] = ofLastPlace.labels
					continue
				}
				var labels = self.labelsListed(atPlaceOf: caseKey, by: librariesListingLabels)
				labels.withheld.formUnion(place.labelsWithheld)
				labels.replaced.formUnion(place.labelsReplaced)
				labels.wrappersHiddenByFields.formUnion(place.wrappersHiddenByFields)
				GenerationWork.record(1 + labels.count, by: .readingLevelsRecords)
				labelsListed[caseKey] = labels
				ofLastPlace = (place, labels)
			}
		}
		files[library.moduleName, default: [:]][library.type] = File(record: record, labelsWithheld: labelsWithheld, labelsListed: labelsListed, moduleNames: moduleNames)
	}

	/// The libraries `record` names, each of which is held.
	func named(by record: LevelsRecord) -> LibrariesNamed {
		LibrariesNamed(called: record.librariesCalled, beneath: record.librariesBeneath, files: self)
	}

	/// The libraries a record of `signature` can name in place of what their files say: those held whose levels or places the
	/// signature's levels name, and whose files say something. A run that calls the signature's library reads the file of each
	/// library named, so one that says nothing costs it a file for nothing. A type two modules declare that both lead to is not one of them, since a level is known by its
	/// type's name, so the record itself says what those levels withhold.
	/// - Parameter moduleNameOfLibrary: The module that declares a library of another module that the signature's module calls,
	///   or `nil` for one of its own.
	func named(by signature: SeamSignature, moduleNameOfLibrary: (TypeDescription) -> String?) -> LibrariesNamed {
		var typesNamed = [TypeDescription]()
		var found = Set<TypeDescription>()
		var typesCalledByLibrary = [TypeDescription: [TypeDescription]]()
		let keys = Set(signature.scopeEnums.map(\.key))
		var typesFilled = Set<TypeDescription>()
		for scopeEnum in signature.scopeEnums {
			typesFilled.formUnion(scopeEnum.cases.compactMap { enumCase in
				if case let .fill(innerKey, _, _, _, _) = enumCase.kind, !keys.contains(innerKey) {
					innerKey.seamType
				} else {
					nil
				}
			})
			let typesCalled = scopeEnum.cases.compactMap(\.kind.libraryCalled)
			GenerationWork.record(1 + scopeEnum.cases.count, by: .readingLevelsRecords)
			typesCalledByLibrary[scopeEnum.key.seamType, default: []] += typesCalled
			typesNamed += ([scopeEnum.key.seamType] + typesCalled).filter { found.insert($0).inserted }
		}
		var declaringModuleByType = [TypeDescription: DeclaringModule]()
		func add(_ module: DeclaringModule, of type: TypeDescription) {
			declaringModuleByType[type] = declaringModuleByType[type].map { $0 == module ? $0 : .several } ?? module
		}
		var called = [LevelsRecord.Library]()
		var librariesOfModule = [signature.seamType]
		var reached = Set(librariesOfModule)
		while let library = librariesOfModule.popLast() {
			add(.own, of: library)
			for type in typesCalledByLibrary[library] ?? [] where reached.insert(type).inserted {
				if let moduleName = moduleNameOfLibrary(type) {
					let library = LevelsRecord.Library(moduleName: moduleName, type: type)
					called.append(library)
					add(.other(moduleName), of: type)
					for (type, moduleName) in file(of: library)?.moduleNames ?? [:] where found.contains(type) {
						GenerationWork.record(1, by: .readingLevelsRecords)
						add(.other(moduleName), of: type)
					}
				} else {
					librariesOfModule.append(type)
				}
			}
		}
		func isNamed(_ library: LevelsRecord.Library) -> Bool {
			// What a library whose places a level fills hides there follows from its levels, not from its labels alone.
			file(of: library).map { $0.saysLabels || typesFilled.contains(library.type) } == true && declaringModuleByType[library.type] == .other(library.moduleName)
		}
		called = called.filter(isNamed)
		let typesOfCalled = Set(called.map(\.type))
		return LibrariesNamed(
			called: called,
			beneath: typesNamed.compactMap { type in
				guard case let .other(moduleName) = declaringModuleByType[type] else { return nil }
				let library = LevelsRecord.Library(moduleName: moduleName, type: type)
				return isNamed(library) && !typesOfCalled.contains(type) ? library : nil
			},
			files: self,
		)
	}

	/// What the file of `library` says.
	fileprivate func file(of library: LevelsRecord.Library) -> File? {
		files[library.moduleName]?[library.type]
	}

	/// The labels one of `libraries` lists at the place whose case is `caseKey`.
	fileprivate func labelsListed(atPlaceOf caseKey: String, by libraries: [LevelsRecord.Library]) -> LevelsRecord.LabelsOutOfReach {
		let listed = libraries.compactMap { file(of: $0)?.labelsListed[caseKey] }
		guard var labels = listed.first else { return LevelsRecord.LabelsOutOfReach() }
		for ofLibrary in listed.dropFirst() {
			labels.withheld.formUnion(ofLibrary.withheld)
			labels.replaced.formUnion(ofLibrary.replaced)
			labels.wrappersHiddenByFields.formUnion(ofLibrary.wrappersHiddenByFields)
		}
		return labels
	}

	/// What the file of one library says.
	fileprivate struct File {
		let record: LevelsRecord
		/// The labels each of the library's own levels withholds.
		let labelsWithheld: [SeamSignature.ScopeEnum.Key: [String]]
		/// The labels the record or one beneath it lists at a place the library hands on, by the case of the place.
		let labelsListed: [String: LevelsRecord.LabelsOutOfReach]
		/// The module that declares each library type the record's levels name.
		let moduleNames: [TypeDescription: String]

		var saysLabels: Bool {
			!labelsWithheld.isEmpty || labelsListed.contains { !$0.value.isEmpty }
		}
	}

	/// By the name of the library's module, then by its type: Swift looks up each new type of key once per run, which costs
	/// more than the second look-up.
	private var files = [String: [TypeDescription: File]]()

	/// Which module declares a library type that a signature's levels name.
	private enum DeclaringModule: Equatable {
		case own
		case other(String)
		case several
	}
}

/// The libraries of modules beneath that one record names, with what their files say.
struct LibrariesNamed {
	/// None, for a record that says everything itself.
	init() {
		self.init(called: [], beneath: [], files: LibrariesBeneath())
	}

	fileprivate init(called: [LevelsRecord.Library], beneath: [LevelsRecord.Library], files: LibrariesBeneath) {
		self.called = called
		self.beneath = beneath
		self.files = files
		libraryByType = Dictionary((called + beneath).map { ($0.type, $0) }, uniquingKeysWith: { first, _ in first })
	}

	/// See `LevelsRecord.librariesCalled`.
	let called: [LevelsRecord.Library]
	/// See `LevelsRecord.librariesBeneath`.
	let beneath: [LevelsRecord.Library]

	/// The library the record means by `type`, or `nil` where the record itself says what the type's levels withhold.
	func library(_ type: TypeDescription) -> LevelsRecord.Library? {
		libraryByType[type]
	}

	/// The labels `level` withholds, as its own library's file says.
	fileprivate func labelsWithheld(by level: SeamSignature.ScopeEnum.Key) -> [String] {
		library(level.seamType).flatMap { files.file(of: $0)?.labelsWithheld[level] } ?? []
	}

	/// The labels a library that the record's own levels call lists at the place whose case is `caseKey`.
	fileprivate func labelsListed(atPlaceOf caseKey: String) -> LevelsRecord.LabelsOutOfReach {
		files.labelsListed(atPlaceOf: caseKey, by: called)
	}

	/// The labels out of reach at the places that the builder whose root level is `key` leads to, which a caller that fills
	/// them hides from its own places beneath the fills. A library whose places another fills in turn is read once, however
	/// many lead to it.
	fileprivate func labelsHidden(atPlacesOf key: SeamSignature.ScopeEnum.Key) -> Set<String> {
		var labels = Set<String>()
		var levelsRead = [String: Set<SeamSignature.ScopeEnum.Key>]()
		var pending = [library(key.seamType).map { (library: $0, key: key) }].compactMap(\.self)
		while let level = pending.popLast() {
			guard let record = files.file(of: level.library)?.record, levelsRead[level.library.moduleName, default: []].insert(level.key).inserted else { continue }
			let librariesOfRecord = files.named(by: record)
			var reader = LevelsRecordReader(record, libraries: librariesOfRecord, readsFills: false)
			let (ownLabels, caseKeys, filled) = reader.labelsHidden(atPlacesOf: level.key)
			labels.formUnion(ownLabels)
			for caseKey in caseKeys {
				labels.formUnion(files.labelsListed(atPlaceOf: caseKey, by: [level.library]).withheld)
			}
			pending += filled.compactMap { key in librariesOfRecord.library(key.seamType).map { (library: $0, key: key) } }
		}
		return labels
	}

	private let files: LibrariesBeneath
	private let libraryByType: [TypeDescription: LevelsRecord.Library]
}

/// Reads the places a record's levels lead to (`LevelsRecord.placesHandedToCallers()`).
private struct LevelsRecordReader {
	/// - Parameter readsFills: Whether to read what the libraries whose places a level fills hide there. A caller that reads
	///   those libraries itself passes `false`.
	init(_ record: LevelsRecord, libraries: LibrariesNamed, readsFills: Bool = true) {
		self.record = record
		self.libraries = libraries
		var indexByKey = [SeamSignature.ScopeEnum.Key: Int]()
		for (index, level) in record.levels.enumerated() where indexByKey[level.key] == nil {
			indexByKey[level.key] = index
		}
		self.indexByKey = indexByKey
		// Many levels withhold the same labels, whose storage the reader of the file shares, and then share one set here.
		var labelsWithheldByLevel = [Set<String>]()
		var ofLastLevel = (own: [String](), beneath: [String](), labels: Set<String>())
		for level in record.levels {
			let beneath = libraries.labelsWithheld(by: level.key)
			if level.labelsWithheld.isEmpty, beneath.isEmpty {
				labelsWithheldByLevel.append([])
			} else {
				if ofLastLevel.own != level.labelsWithheld || ofLastLevel.beneath != beneath {
					ofLastLevel = (level.labelsWithheld, beneath, Set(level.labelsWithheld).union(beneath))
				}
				labelsWithheldByLevel.append(ofLastLevel.labels)
			}
		}
		self.labelsWithheldByLevel = labelsWithheldByLevel
		var labelsHiddenByFill = [SeamSignature.ScopeEnum.Key: Set<String>]()
		for level in record.levels where readsFills {
			for member in level.members {
				if case let .fill(innerKey, _, _, _, _) = member.kind, indexByKey[innerKey] == nil, labelsHiddenByFill[innerKey] == nil {
					labelsHiddenByFill[innerKey] = libraries.labelsHidden(atPlacesOf: innerKey)
				}
			}
		}
		self.labelsHiddenByFill = labelsHiddenByFill
		var labels = [String]()
		var numberByLabel = [String: Int]()
		func number(_ label: String) {
			if numberByLabel[label] == nil {
				numberByLabel[label] = labels.count
				labels.append(label)
			}
		}
		// Members of many levels hold the same fields, whose storage the reader of the file shares.
		var fieldsNumbered = [Field]()
		var labelsNumbered = Set<String>()
		for (index, level) in record.levels.enumerated() {
			if !labelsWithheldByLevel[index].isEmpty, labelsWithheldByLevel[index] != labelsNumbered {
				labelsNumbered = labelsWithheldByLevel[index]
				labelsNumbered.sorted().forEach(number)
			}
			for member in level.members {
				// A set has no order, and the sharing of the tables follows the numbers.
				member.values?.labelsBoundLater.filter { numberByLabel[$0] == nil }.sorted().forEach(number)
				if let fields = member.values?.fields, !fields.isEmpty, fields != fieldsNumbered {
					fields.forEach { number($0.property.label) }
					fieldsNumbered = fields
				}
				if case let .fill(innerKey, _, _, _, _) = member.kind {
					labelsHiddenByFill[innerKey]?.sorted().forEach(number)
				}
			}
		}
		self.labels = labels
		self.numberByLabel = numberByLabel
		var formsOfLastSet = (hidden: Set<String>(), forms: FormsByLabel(labelCount: labels.count))
		func formsHiding(_ hidden: Set<String>) -> FormsByLabel {
			if hidden.isEmpty {
				return FormsByLabel(labelCount: labels.count)
			} else {
				if formsOfLastSet.hidden != hidden {
					GenerationWork.record(hidden.count, by: .readingLevelsRecords)
					formsOfLastSet = (hidden, FormsByLabel(hidden.compactMap { label in numberByLabel[label].map { ($0, .hidden) } }, labelCount: labels.count))
				}
				return formsOfLastSet.forms
			}
		}
		formsWithheldByLevel = labelsWithheldByLevel.map(formsHiding)
		formsHiddenByFill = labelsHiddenByFill.mapValues(formsHiding)
	}

	/// The holes of the places the builders reach.
	mutating func holes() -> [SeamSignature.Hole] {
		let reached = reachedFromBuilders()
		var holes = [SeamSignature.Hole]()
		for index in reached.levels.indices where !reached.levels[index].isInsideOwnLoop {
			let level = record.levels[reached.levels[index].opening.level]
			GenerationWork.record(level.members.count, by: .readingLevelsRecords)
			let formsInLevel = withholding(labelsOfLevelAt: reached.levels[index].opening.level, from: reached.levels[index].forms)
			for (position, member) in level.members.enumerated() {
				if case let .place(place?) = member.kind {
					holes.append(hole(of: place, at: position, ofLevelAt: index, handing: formsInLevel, in: reached))
				}
			}
		}
		return holes
	}

	/// The labels that the levels beneath the root level of `key` hide from a place on some way, in the order of their
	/// numbers, the cases of the places, and the root levels of the libraries whose places those levels fill without a level
	/// of theirs in the record.
	mutating func labelsHidden(atPlacesOf key: SeamSignature.ScopeEnum.Key) -> (labels: [String], caseKeys: [String], filled: [SeamSignature.ScopeEnum.Key]) {
		readCalledLibraries(of: [key])
		guard let through = throughCalledLibraryByKey[key] else { return ([], [], []) }
		var caseKeys = [String]()
		var filled = [SeamSignature.ScopeEnum.Key]()
		for reachedLevel in through.reached.levels {
			let level = record.levels[reachedLevel.opening.level]
			GenerationWork.record(level.members.count, by: .readingLevelsRecords)
			for member in level.members {
				switch member.kind {
				case .place:
					caseKeys.append(level.fillCaseKey(of: member))
				case let .fill(innerKey, _, _, _, _):
					if indexByKey[innerKey] == nil {
						filled.append(innerKey)
					}
				case .nested, .inner:
					continue
				}
			}
		}
		return (through.forms.all.filter(\.forms.isHidden).map { labels[$0.number] }, caseKeys, filled)
	}

	/// See `LevelsRecord.labelsNotSaid(of:libraries:)`.
	mutating func labelsNotSaid(of labels: [String: LevelsRecord.LabelsOutOfReach]) -> [String: LevelsRecord.LabelsOutOfReach] {
		var remaining = labels
		let reached = reachedFromBuilders()
		for reachedLevel in reached.levels where !reachedLevel.isInsideOwnLoop {
			let level = record.levels[reachedLevel.opening.level]
			let formsInLevel = withholding(labelsOfLevelAt: reachedLevel.opening.level, from: reachedLevel.forms)
			for (position, member) in level.members.enumerated() {
				guard case .place(_?) = member.kind else { continue }
				let caseKey = level.fillCaseKey(of: member)
				guard var ofPlace = remaining[caseKey] else { continue }
				GenerationWork.record(1 + ofPlace.count, by: .listingLabelsOutOfReach)
				let forms = adding(position, ofLevelAt: reachedLevel.opening.level, to: formsInLevel)
				let listed = libraries.labelsListed(atPlaceOf: caseKey)
				// The levels hand on what a passing-up library's own levels bind too, which the place doesn't carry: the value is
				// there, and is not the one a fill may read.
				ofPlace.replaced.formUnion(ofPlace.withheldWithoutField.filter { label in
					guard let ofLabel = numberByLabel[label].flatMap({ forms[$0] }) else { return false }
					return !ofLabel.isHidden && !ofLabel.fields.isEmpty
				})
				ofPlace.replaced.subtract(listed.replaced)
				ofPlace.wrappersHiddenByFields.subtract(listed.wrappersHiddenByFields)
				ofPlace.withheld = ofPlace.withheld.filter { !listed.withheld.contains($0) && !ofPlace.replaced.contains($0) && numberByLabel[$0].flatMap { forms[$0] }?.isHidden != true }
				remaining[caseKey] = ofPlace
			}
		}
		return remaining
	}

	/// The levels as a call reads them, each place's case with the sites of its `holes`, or, where the library's own tree fills
	/// it on every way, with the site on the shortest way from its library's root level.
	mutating func scopeEnums(holding holes: [SeamSignature.Hole]) -> [SeamSignature.ScopeEnum] {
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
						kind = .place(sites: sites ?? [siteOfFilledPlace(member: position, ofLevelAt: index) ?? SeamSignature.Hole.Site(seamType: level.key.seamType, path: [member.property])])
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
		/// Whether another way than the shortest leads here too.
		var hasOtherWay = false
		/// Whether the shortest way leads through a fill, whose type may be forwarded a value that it hands up with a place.
		let isBeneathFill: Bool
		/// Whether every way leads through the library itself again, whose places a walk of its tree lists where it meets them
		/// first: beneath another builder of the library's, a loop makes no further place.
		var isInsideOwnLoop = false
		/// The forms of each label some way hands on.
		var forms: FormsByLabel
		/// Those above the root level of the library the level is one of, which the values it takes as parameters come from.
		var formsAboveLibrary: FormsByLabel

		/// Adds what the way through `way` hands on, and says whether it adds any. A way read again hands on what it did and
		/// more, so where no other leads here its forms are taken as they are, with none compared.
		mutating func add(_ forms: FormsByLabel, aboveLibrary formsAboveLibrary: FormsByLabel, from way: (index: Int, member: Int)) -> Bool {
			hasOtherWay = hasOtherWay || parent.map { $0 != way } != false
			if hasOtherWay {
				let addsForms = self.forms.formUnion(forms)
				return self.formsAboveLibrary.formUnion(formsAboveLibrary) || addsForms
			} else {
				let isChanged = !self.forms.isShared(with: forms) || !self.formsAboveLibrary.isShared(with: formsAboveLibrary)
				self.forms = forms
				self.formsAboveLibrary = formsAboveLibrary
				return isChanged
			}
		}

		/// Whether `member`, one of the level's, is a call by which a library hands up the places of the library it calls, with
		/// none of its own values.
		func handsUpPlaces(ofCallBy member: LevelsRecord.Member) -> Bool {
			switch member.kind {
			case .inner: !isBeneathFill
			case .place, .nested, .fill: false
			}
		}
	}

	/// What ways to a level hand on of one label.
	fileprivate struct Forms {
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

		static let hidden: Self = {
			var forms = Self()
			forms.isHidden = true
			return forms
		}()
	}

	/// The forms of labels by their number, in a tree that levels share: a level adds only what its member changes, and
	/// joining two ways looks only at the labels in which they differ. A label without forms is left to what is above the
	/// level the walk starts at.
	fileprivate struct FormsByLabel {
		/// A tree over the numbers' bits, the highest first, so that labels numbered in a row share branches: a leaf below the
		/// last bit holds the forms of one label.
		private final class Node: Sendable {
			init(forms: Forms? = nil, even: Node? = nil, odd: Node? = nil) {
				self.forms = forms
				self.even = even
				self.odd = odd
				holdsFields = forms?.fields.isEmpty == false || even?.holdsFields == true || odd?.holdsFields == true
				leavesEachLabel = forms?.isPassed != false && even?.leavesEachLabel != false && odd?.leavesEachLabel != false
				bindsEachLabel = forms.map { !$0.isPassed } ?? (even?.bindsEachLabel == true && odd?.bindsEachLabel == true)
			}

			let forms: Forms?
			let even: Node?
			let odd: Node?
			/// Whether a label beneath has a field.
			let holdsFields: Bool
			/// Whether some way leaves each label beneath to what is above, so that a way that says nothing of them adds nothing.
			let leavesEachLabel: Bool
			/// Whether no way leaves a label beneath to what is above, so that what is above adds nothing to them.
			let bindsEachLabel: Bool
		}

		/// No forms, for labels numbered below `labelCount`.
		init(labelCount: Int) {
			depth = Int.bitWidth - max(labelCount - 1, 0).leadingZeroBitCount
		}

		/// The forms of `labels`, of which the last with a number counts.
		init(_ labels: [(number: Int, forms: Forms)], labelCount: Int) {
			self.init(labelCount: labelCount)
			root = Self.node(of: labels, bitsLeft: depth)
		}

		private static func node(of labels: [(number: Int, forms: Forms)], bitsLeft: Int) -> Node? {
			guard let last = labels.last else { return nil }
			if bitsLeft == 0 {
				return Node(forms: last.forms)
			} else {
				return Node(
					even: node(of: labels.filter { $0.number >> (bitsLeft - 1) & 1 == 0 }, bitsLeft: bitsLeft - 1),
					odd: node(of: labels.filter { $0.number >> (bitsLeft - 1) & 1 == 1 }, bitsLeft: bitsLeft - 1),
				)
			}
		}

		let depth: Int
		private var root: Node?

		subscript(number: Int) -> Forms? {
			get {
				var node = root
				for bit in (0..<depth).reversed() {
					node = number >> bit & 1 == 0 ? node?.even : node?.odd
				}
				return node?.forms
			}
			set {
				var above = [(bit: Int, node: Node?)]()
				var node = root
				for bit in (0..<depth).reversed() {
					above.append((bit, node))
					node = number >> bit & 1 == 0 ? node?.even : node?.odd
				}
				var changed = newValue.map { Node(forms: $0) }
				for (bit, node) in above.reversed() {
					let (even, odd) = number >> bit & 1 == 0 ? (changed, node?.odd) : (node?.even, changed)
					changed = even == nil && odd == nil ? nil : Node(even: even, odd: odd)
				}
				root = changed
			}
		}

		/// The labels that have forms, by number, in no order that anything may depend on but the numbers'.
		var all: [(number: Int, forms: Forms)] {
			found(where: { _ in true })
		}

		/// The forms beneath a call by which a library hands up the place of the library it calls. The place carries only what
		/// its own library hands it: what the calling library's levels bind is out of its reach, and a parameter of the calling
		/// library is what `formsAboveLibrary`, those above its root level, hand on. What `library`, the one called, is forwarded
		/// reaches the place inside that library, so of such a label only what `formsAboveCall`, those of the calling level, say.
		func handingUpPlaces(of library: TypeDescription, formsAboveCall: Self, formsAboveLibrary: Self) -> Self {
			var beneath = self
			for (number, formsOfCall) in found(where: \.holdsFields) where !formsOfCall.fields.isEmpty {
				GenerationWork.record(1, by: .readingLevelsRecords)
				let isForwarded = formsOfCall.fields.contains { $0.declaringType == library && !$0.isSeamParameter }
				var ofLabel = isForwarded ? formsAboveCall[number] ?? .passed : formsOfCall
				let fields = ofLabel.fields
				ofLabel.fields = []
				ofLabel.isHidden = ofLabel.isHidden || fields.contains { !$0.isSeamParameter }
				if fields.contains(where: \.isSeamParameter) {
					_ = ofLabel.formUnion(formsAboveLibrary[number] ?? .passed)
				}
				beneath[number] = ofLabel
			}
			return beneath
		}

		/// Leaves what a fill of the place binds of each field (`SeamSignature.Hole.Field.boundInFill(ofPlaceHandedUp:)`): the
		/// label of one it doesn't bind is left to what is above the call.
		mutating func bindDeferredFieldsInFill(ofPlaceHandedUp isHandedUp: Bool) {
			for (number, var ofLabel) in found(where: \.holdsFields) where ofLabel.fields.contains(where: \.isDeferredParameter) {
				let bound = ofLabel.fields.compactMap { $0.boundInFill(ofPlaceHandedUp: isHandedUp) }
				ofLabel.isPassed = ofLabel.isPassed || bound.count < ofLabel.fields.count
				ofLabel.fields = bound
				self[number] = ofLabel
			}
		}

		/// The labels that have forms, by number, of the nodes that `isEntered` admits.
		private func found(where isEntered: (Node) -> Bool) -> [(number: Int, forms: Forms)] {
			var found = [(number: Int, forms: Forms)]()
			var pending = [(node: root, number: 0, bitsLeft: depth)]
			while let (node, number, bitsLeft) = pending.popLast() {
				guard let node, isEntered(node) else { continue }
				if let forms = node.forms {
					found.append((number, forms))
				} else {
					pending.append((node.odd, number | 1 << (bitsLeft - 1), bitsLeft - 1))
					pending.append((node.even, number, bitsLeft - 1))
				}
			}
			return found
		}

		/// Whether the two hold the same tree. Trees that differ may still say the same.
		func isShared(with other: Self) -> Bool {
			root === other.root
		}

		/// Adds the forms of another way, and says whether it adds any. Only labels whose forms the two don't share are looked
		/// at, and of those not the ones `other` says nothing of and some way here leaves too: many ways that each hide labels
		/// of their own are joined in one look at each such label.
		mutating func formUnion(_ other: Self) -> Bool {
			var count = 0
			let joined = Self.joined(root, other.root, bitsLeft: depth, count: &count)
			GenerationWork.record(count, by: .readingLevelsRecords)
			defer { root = joined }
			return joined !== root
		}

		/// These forms for what stands beneath what hands on `nearer`: a label some way of `nearer` leaves has the forms here
		/// too. The labels `nearer` binds as a whole branch of its tree are shared with it, with none looked at.
		func beneath(_ nearer: Self) -> Self {
			var count = 0
			var beneath = self
			beneath.root = Self.beneath(nearer.root, root, bitsLeft: depth, count: &count)
			GenerationWork.record(count, by: .readingLevelsRecords)
			return beneath
		}

		private static func joined(_ node: Node?, _ other: Node?, bitsLeft: Int, count: inout Int) -> Node? {
			guard node !== other, other != nil || node?.leavesEachLabel == false else { return node }
			if bitsLeft == 0 {
				count += 1
				var forms = node?.forms ?? .passed
				let hasFields = !forms.fields.isEmpty
				let otherForms = other?.forms ?? .passed
				guard forms.formUnion(otherForms) else { return node }
				let isAsOther = !hasFields && forms.isHidden == otherForms.isHidden && forms.isPassed == otherForms.isPassed
				return isAsOther ? other : Node(forms: forms)
			} else {
				let even = joined(node?.even, other?.even, bitsLeft: bitsLeft - 1, count: &count)
				let odd = joined(node?.odd, other?.odd, bitsLeft: bitsLeft - 1, count: &count)
				return sharing(even: even, odd: odd, with: node, or: other)
			}
		}

		private static func beneath(_ nearer: Node?, _ node: Node?, bitsLeft: Int, count: inout Int) -> Node? {
			guard let nearer else { return node }
			guard let node, !nearer.bindsEachLabel else { return nearer }
			if bitsLeft == 0 {
				count += 1
				var forms = nearer.forms ?? .passed
				forms.isPassed = false
				_ = forms.formUnion(node.forms ?? .passed)
				return Node(forms: forms)
			} else {
				let even = beneath(nearer.even, node.even, bitsLeft: bitsLeft - 1, count: &count)
				let odd = beneath(nearer.odd, node.odd, bitsLeft: bitsLeft - 1, count: &count)
				return sharing(even: even, odd: odd, with: node, or: nearer)
			}
		}

		/// The node over `even` and `odd`: one of the two joined where it holds the same.
		private static func sharing(even: Node?, odd: Node?, with node: Node?, or other: Node?) -> Node? {
			if let node, node.even === even, node.odd === odd {
				node
			} else if let other, other.even === even, other.odd === odd {
				other
			} else {
				Node(even: even, odd: odd)
			}
		}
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
		let forms: FormsByLabel
		/// The labels that every way hides or leaves, and some way hides.
		let labelsHidden: Set<String>
		/// `labelsHidden`, as forms.
		let formsHidden: FormsByLabel
		/// The numbers of the labels that some way hides and another binds.
		let numbersHiddenOnSomeWay: [Int]
	}

	private let record: LevelsRecord
	private let libraries: LibrariesNamed
	private let indexByKey: [SeamSignature.ScopeEnum.Key: Int]
	/// By the level's index: what its own record says, or that of the library beneath whose level it is.
	private let labelsWithheldByLevel: [Set<String>]
	/// `labelsWithheldByLevel`, as forms.
	private let formsWithheldByLevel: [FormsByLabel]
	/// By the root level of a library whose places a level fills, where the record holds no level of that library: what its
	/// own file and those beneath it hide there (`LibrariesNamed.labelsHidden(atPlacesOf:)`).
	private let labelsHiddenByFill: [SeamSignature.ScopeEnum.Key: Set<String>]
	/// `labelsHiddenByFill`, as forms.
	private let formsHiddenByFill: [SeamSignature.ScopeEnum.Key: FormsByLabel]
	/// The labels that the record or a library beneath lists as not handed to a place, and what they follow from.
	private struct LabelsNotHanded {
		/// The labels the place's own record withholds.
		let own: [String]
		/// The labels the libraries beneath withhold at the place.
		let listed: Set<String>
		let wrappersHidden: [Property]
		let ownerType: TypeDescription
		let labels: Set<String>
		/// The numbers of those of `labels` that have one, in order.
		let numbers: [Int]
		/// One declaration for each of `labels`, in their order.
		let declarations: [SeamSignature.Hole.UncarriedDeclaration]
	}

	/// What a member binds and hides.
	private struct FormsOfMember {
		/// The numbers of the labels the member's level binds only after it, in order.
		let numbersHidden: [Int]
		let fields: [Field]
		let forms: FormsByLabel

		/// The forms of a member that binds `fields` too and hides the labels of `numbers`, which are in order: these, changed
		/// where the two differ, as neighbors in a level do by a label or two. `nil` where building them anew is less work.
		func hiding(_ numbers: [Int], bindingFields fields: [Field]) -> FormsByLabel? {
			let changedCount = abs(numbers.count - numbersHidden.count)
			guard fields.isEmpty, self.fields.isEmpty, changedCount * forms.depth <= numbers.count else { return nil }
			let added = LevelsRecordReader.numbers(numbers, besides: numbersHidden)
			let removed = LevelsRecordReader.numbers(numbersHidden, besides: numbers)
			guard (added.count + removed.count) * forms.depth <= numbers.count else { return nil }
			var changed = forms
			for number in added {
				changed[number] = .hidden
			}
			for number in removed {
				changed[number] = nil
			}
			return changed
		}
	}

	/// The labels a level or member says something of, and the number of each.
	private let labels: [String]
	private let numberByLabel: [String: Int]
	/// What the last place's own record and the libraries beneath list as replaced, together and in order.
	private var labelsReplacedAtLastPlace: (own: [String], listed: Set<String>, labels: Set<String>, sorted: [String])?
	/// Those of the last place: places of one call share them.
	private var labelsNotHandedAtLastPlace: LabelsNotHanded?
	private var formsByMember = [Int: [Int: FormsByLabel]]()
	/// By the number of the first label a member binds, or -1 for one that binds none, the last forms built for such a member:
	/// many levels bind the same.
	private var formsByFirstNumber = [Int: (labelsBoundLater: Set<String>, fields: [Field], forms: FormsByLabel)]()
	/// What the last member whose forms were built binds and hides.
	private var formsOfLastMember: FormsOfMember?
	private var throughCalledLibraryByKey = [SeamSignature.ScopeEnum.Key: ThroughCalledLibrary]()
	private var wayToNearestPlaceByKey = [SeamSignature.ScopeEnum.Key: Way]()
	/// The module of each type a level describes, once a place's further way names a type that takes a parameter.
	private var moduleNameByType: [TypeDescription: String]?
	/// Where a walk of a called library's levels meets each of their places first.
	private var filledPlaces = [Int: [Int: (key: SeamSignature.ScopeEnum.Key, index: Int)]]()

	private mutating func reachedFromBuilders() -> ReachedLevels {
		let openings = record.builders.enumerated().compactMap { builder, taken in
			indexByKey[taken.enumKey].map { Opening(level: $0, isSendable: taken.enumKey.isSendable, builder: builder) }
		}
		readCalledLibraries(of: rootLevelsFilled(beneath: openings.map(\.level)))
		return levelsReached(from: openings)
	}

	/// The root levels of the libraries whose places the levels beneath `levels` fill, each once, in the order a walk of the
	/// levels meets them.
	private func rootLevelsFilled(beneath levels: [Int]) -> [SeamSignature.ScopeEnum.Key] {
		var filled = [SeamSignature.ScopeEnum.Key]()
		var found = Set<SeamSignature.ScopeEnum.Key>()
		var pending = levels
		var reached = Set(levels)
		var next = 0
		while next < pending.count {
			let level = record.levels[pending[next]]
			next += 1
			GenerationWork.record(level.members.count, by: .readingLevelsRecords)
			for member in level.members {
				if case let .fill(innerKey, _, _, _, _) = member.kind, indexByKey[innerKey] != nil, found.insert(innerKey).inserted {
					filled.append(innerKey)
				}
				if let held = member.kind.levelHeld.flatMap({ indexByKey[$0] }), reached.insert(held).inserted {
					pending.append(held)
				}
			}
		}
		return filled
	}

	/// Reads what the libraries whose root levels are `keys` hand on (`throughCalledLibraryByKey`), those whose places their
	/// own levels fill before each. It holds the libraries it is in the midst of in a list, never on the stack of a thread,
	/// which many libraries that each fill the next would use up.
	private mutating func readCalledLibraries(of keys: [SeamSignature.ScopeEnum.Key]) {
		var opened = [(key: SeamSignature.ScopeEnum.Key?, filled: ArraySlice<SeamSignature.ScopeEnum.Key>)]()
		opened.append((nil, keys[...]))
		while var last = opened.popLast() {
			if let key = last.filled.popFirst() {
				opened.append(last)
				if throughCalledLibraryByKey[key] == nil, let level = indexByKey[key] {
					// A call inside a fill that opens the same library again adds nothing its first opening doesn't.
					throughCalledLibraryByKey[key] = ThroughCalledLibrary(reached: ReachedLevels(), place: nil, fieldsOnShortestWay: [], forms: FormsByLabel(labelCount: labels.count), labelsHidden: [], formsHidden: FormsByLabel(labelCount: labels.count), numbersHiddenOnSomeWay: [])
					opened.append((key, rootLevelsFilled(beneath: [level])[...]))
				}
			} else if let key = last.key, let level = indexByKey[key] {
				throughCalledLibraryByKey[key] = throughCalledLibrary(of: key, at: level)
			}
		}
	}

	/// The levels `starts` lead to, `starts` first, each once for each root level of its library that leads there. The
	/// libraries whose places those levels fill are read before (`readCalledLibraries(of:)`).
	private mutating func levelsReached(from starts: [Opening]) -> ReachedLevels {
		var reached = ReachedLevels()
		var indexByOpening = [Int: Int]()
		let levelsOfStarts = Set(starts.map(\.level))
		func number(of opening: Opening) -> Int {
			opening.level * 2 + (opening.isSendable ? 1 : 0)
		}
		for start in starts where indexByOpening[number(of: start)] == nil {
			indexByOpening[number(of: start)] = reached.levels.count
			let forms = FormsByLabel(labelCount: labels.count)
			reached.levels.append(ReachedLevel(opening: start, parent: nil, isBeneathFill: false, forms: forms, formsAboveLibrary: forms))
		}
		var pending = Array(reached.levels.indices)
		var isPending = [Bool](repeating: true, count: pending.count)
		var next = 0
		while next < pending.count {
			let index = pending[next]
			next += 1
			isPending[index] = false
			let opening = reached.levels[index].opening
			let formsInLevel = withholding(labelsOfLevelAt: opening.level, from: reached.levels[index].forms)
			GenerationWork.record(record.levels[opening.level].members.count, by: .readingLevelsRecords)
			for (position, member) in record.levels[opening.level].members.enumerated() {
				guard let key = member.kind.levelHeld, let level = indexByKey[key] else { continue }
				var forms = adding(position, ofLevelAt: opening.level, to: formsInLevel)
				if case let .fill(innerKey, innerType, _, _, _) = member.kind {
					if let through = throughCalledLibraryByKey[innerKey] {
						forms = Self.beneath(through, passingValues: innerType != nil, of: forms)
					} else if let hidden = formsHiddenByFill[innerKey] {
						forms = forms.beneath(hidden)
					}
				}
				if reached.levels[index].handsUpPlaces(ofCallBy: member) {
					forms = forms.handingUpPlaces(of: key.seamType, formsAboveCall: formsInLevel, formsAboveLibrary: reached.levels[index].formsAboveLibrary)
				}
				let formsAboveLibrary = if case .inner = member.kind {
					forms
				} else {
					reached.levels[index].formsAboveLibrary
				}
				let isSendable = if case .inner = member.kind {
					key.isSendable
				} else {
					opening.isSendable
				}
				let held = Opening(level: level, isSendable: isSendable, builder: opening.builder)
				let isInsideOwnLoop = reached.levels[index].isInsideOwnLoop || levelsOfStarts.contains(level)
				if let known = indexByOpening[number(of: held)] {
					guard reached.levels[known].parent != nil else { continue }
					let addsForms = reached.levels[known].add(forms, aboveLibrary: formsAboveLibrary, from: (index, position))
					let leavesOwnLoop = reached.levels[known].isInsideOwnLoop && !isInsideOwnLoop
					if leavesOwnLoop {
						reached.levels[known].isInsideOwnLoop = false
					}
					if addsForms || leavesOwnLoop, !isPending[known] {
						isPending[known] = true
						pending.append(known)
					}
				} else {
					indexByOpening[number(of: held)] = reached.levels.count
					pending.append(reached.levels.count)
					isPending.append(true)
					reached.levels.append(ReachedLevel(opening: held, parent: (index, position), isBeneathFill: reached.levels[index].isBeneathFill || member.kind.isFill, isInsideOwnLoop: isInsideOwnLoop, forms: forms, formsAboveLibrary: formsAboveLibrary))
				}
			}
		}
		return reached
	}

	/// What a called library's levels hand on beneath `level`, the root level of `key`, to its places.
	private mutating func throughCalledLibrary(of key: SeamSignature.ScopeEnum.Key, at level: Int) -> ThroughCalledLibrary {
		let reached = levelsReached(from: [Opening(level: level, isSendable: key.isSendable, builder: 0)])
		var nearest: (index: Int, member: Int)?
		var forms: FormsByLabel?
		for (index, reachedLevel) in reached.levels.enumerated() {
			let formsInLevel = withholding(labelsOfLevelAt: reachedLevel.opening.level, from: reachedLevel.forms)
			GenerationWork.record(record.levels[reachedLevel.opening.level].members.count, by: .readingLevelsRecords)
			for (position, member) in record.levels[reachedLevel.opening.level].members.enumerated() {
				guard case .place = member.kind else { continue }
				var formsOfPlace = adding(position, ofLevelAt: reachedLevel.opening.level, to: formsInLevel)
				formsOfPlace.bindDeferredFieldsInFill(ofPlaceHandedUp: record.levels[reachedLevel.opening.level].key.seamType != key.seamType)
				nearest = nearest ?? (index, position)
				if forms?.formUnion(formsOfPlace) == nil {
					forms = formsOfPlace
				}
				if filledPlaces[reachedLevel.opening.level]?[position] == nil {
					filledPlaces[reachedLevel.opening.level, default: [:]][position] = (key, index)
				}
			}
		}
		// A fill binds a value of the called library's parameter from that library's level: the value is no parameter of the
		// library whose tree fills the place.
		var formsForFills = FormsByLabel(labelCount: labels.count)
		for (number, var ofLabel) in forms?.all ?? [] {
			ofLabel.fields = ofLabel.fields.map { $0.boundFromParameter(false) }
			formsForFills[number] = ofLabel
		}
		let hidden = formsForFills.all.filter(\.forms.isHidden)
		let numbersHidden = hidden.filter(\.forms.fields.isEmpty).map(\.number)
		return ThroughCalledLibrary(
			reached: reached,
			place: nearest,
			fieldsOnShortestWay: nearest.map { nearest in
				let isHandedUp = record.levels[reached.levels[nearest.index].opening.level].key.seamType != key.seamType
				return fieldsOnShortestWay(toMember: nearest.member, ofLevelAt: nearest.index, in: reached).compactMap { $0.boundInFill(ofPlaceHandedUp: isHandedUp)?.boundFromParameter(false) }
			} ?? [],
			forms: formsForFills,
			labelsHidden: Set(numbersHidden.map { labels[$0] }),
			formsHidden: FormsByLabel(numbersHidden.map { ($0, .hidden) }, labelCount: labels.count),
			numbersHiddenOnSomeWay: hidden.filter { !$0.forms.fields.isEmpty }.map(\.number),
		)
	}

	/// `forms` for the members of the level at `index` of the record, without the labels the level withholds.
	private func withholding(labelsOfLevelAt index: Int, from forms: FormsByLabel) -> FormsByLabel {
		forms.beneath(formsWithheldByLevel[index])
	}

	/// `forms`, those for the members of the level at `index` of the record, beneath its member at `position`.
	private mutating func adding(_ position: Int, ofLevelAt index: Int, to forms: FormsByLabel) -> FormsByLabel {
		forms.beneath(formsBound(byMemberAt: position, ofLevelAt: index))
	}

	/// What the member at `position` of the level at `index` of the record binds and hides, worked out once, so that ways
	/// which lead through it share it.
	private mutating func formsBound(byMemberAt position: Int, ofLevelAt index: Int) -> FormsByLabel {
		if let known = formsByMember[index]?[position] {
			return known
		} else {
			let values = record.levels[index].members[position].values
			let labelsBoundLater = values?.labelsBoundLater ?? []
			let fields = values?.fields ?? []
			let firstNumber = fields.first.flatMap { numberByLabel[$0.property.label] } ?? -1
			let forms: FormsByLabel
			if let known = formsByFirstNumber[firstNumber], known.fields == fields, known.labelsBoundLater == labelsBoundLater {
				forms = known.forms
			} else {
				GenerationWork.record(1 + labelsBoundLater.count + fields.count, by: .readingLevelsRecords)
				let numbersHidden = labelsBoundLater.compactMap { numberByLabel[$0] }.sorted()
				if let changed = formsOfLastMember?.hiding(numbersHidden, bindingFields: fields) {
					forms = changed
				} else {
					let bound = fields.compactMap { field in
						numberByLabel[field.property.label].map { (number: $0, forms: Forms(fields: [field.boundFromParameter(field.seamParameterOrigin != nil)])) }
					}
					forms = FormsByLabel(numbersHidden.map { (number: $0, forms: .hidden) } + bound, labelCount: labels.count)
				}
				formsByFirstNumber[firstNumber] = (labelsBoundLater, fields, forms)
				formsOfLastMember = FormsOfMember(numbersHidden: numbersHidden, fields: fields, forms: forms)
			}
			formsByMember[index, default: [:]][position] = forms
			return forms
		}
	}

	/// `forms` beneath a fill of a place to which a called library's levels hand what `through` says. A fill that isn't handed
	/// that library's level reads none of its values, and none of what it hides.
	private static func beneath(_ through: ThroughCalledLibrary, passingValues: Bool, of forms: FormsByLabel) -> FormsByLabel {
		if passingValues {
			return forms.beneath(through.forms)
		} else {
			var beneath = forms.beneath(through.formsHidden)
			for number in through.numbersHiddenOnSomeWay {
				GenerationWork.record(1, by: .readingLevelsRecords)
				var above = forms[number] ?? Forms()
				above.isHidden = true
				beneath[number] = above
			}
			return beneath
		}
	}

	/// What a type at the member at `position` of the level at `index` of `reached` reads of each label on the shortest way:
	/// the nearest declaration of each, the outermost first.
	private func fieldsOnShortestWay(toMember position: Int, ofLevelAt index: Int, in reached: ReachedLevels) -> [Field] {
		var boundNearer = Set<String>()
		// What the levels nearer the place hide, each level's labels as it holds them: they are asked, never joined.
		var hiddenNearer = [Set<String>]()
		func isBoundNearer(_ field: Field) -> Bool {
			boundNearer.contains(field.property.label) || hiddenNearer.contains { $0.contains(field.property.label) }
		}
		var groups = [[Field]]()
		var step: (index: Int, member: Int)? = (index, position)
		while let (index, position) = step {
			let level = reached.levels[index].opening.level
			let member = record.levels[level].members[position]
			guard !reached.levels[index].handsUpPlaces(ofCallBy: member) else { break }
			if case let .fill(innerKey, innerType, _, _, _) = member.kind {
				let through = throughCalledLibraryByKey[innerKey]
				if innerType != nil, let through {
					groups.append(through.fieldsOnShortestWay.filter { !isBoundNearer($0) })
					boundNearer.formUnion(through.fieldsOnShortestWay.map(\.property.label))
				} else {
					hiddenNearer.append(through?.labelsHidden ?? labelsHiddenByFill[innerKey] ?? [])
				}
			}
			let fields = member.values?.fields ?? []
			groups.append(fields.filter { !isBoundNearer($0) }.map { $0.boundFromParameter($0.seamParameterOrigin != nil) })
			boundNearer.formUnion(fields.map(\.property.label))
			hiddenNearer += [member.values?.labelsBoundLater ?? [], labelsWithheldByLevel[level]].filter { !$0.isEmpty }
			GenerationWork.record(1 + fields.count, by: .readingLevelsRecords)
			step = reached.levels[index].parent
		}
		return groups.reversed().flatMap(\.self)
	}

	/// The site of a place that the library's own tree fills on every way, on the shortest way from the root level of the
	/// library that holds it.
	private mutating func siteOfFilledPlace(member position: Int, ofLevelAt level: Int) -> SeamSignature.Hole.Site? {
		guard let (key, index) = filledPlaces[level]?[position], let through = throughCalledLibraryByKey[key] else { return nil }
		return SeamSignature.Hole.Site(
			seamType: record.levels[level].key.seamType,
			path: way(toMember: position, ofLevelAt: index, in: through.reached).declaredPath.map(\.property),
		)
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

	/// The way to the nearest place of the called library whose root level is `key`, worked out once, after those of the
	/// libraries that fills on it lead through.
	private mutating func wayToNearestPlace(of key: SeamSignature.ScopeEnum.Key) -> Way? {
		var pending = [key]
		var opened = Set<SeamSignature.ScopeEnum.Key>()
		while let last = pending.last {
			if wayToNearestPlaceByKey[last] == nil, let through = throughCalledLibraryByKey[last], let place = through.place {
				if opened.insert(last).inserted {
					pending += fills(onWayToMember: place.member, ofLevelAt: place.index, in: through.reached).filter { wayToNearestPlaceByKey[$0] == nil && !opened.contains($0) }
					continue
				}
				wayToNearestPlaceByKey[last] = way(toMember: place.member, ofLevelAt: place.index, in: through.reached, throughFills: wayToNearestPlaceByKey)
			}
			pending.removeLast()
		}
		return wayToNearestPlaceByKey[key]
	}

	/// The root levels of the libraries whose places the shortest way to a member fills.
	private func fills(onWayToMember position: Int, ofLevelAt index: Int, in reached: ReachedLevels) -> [SeamSignature.ScopeEnum.Key] {
		var fills = [SeamSignature.ScopeEnum.Key]()
		var step: (index: Int, member: Int)? = (index, position)
		while let current = step {
			if case let .fill(innerKey, _, _, _, _) = record.levels[reached.levels[current.index].opening.level].members[current.member].kind {
				fills.append(innerKey)
			}
			step = reached.levels[current.index].parent
		}
		return fills
	}

	/// The shortest way to the member at `position` of the level at `index` of `reached`.
	private mutating func way(toMember position: Int, ofLevelAt index: Int, in reached: ReachedLevels) -> Way {
		let fills = fills(onWayToMember: position, ofLevelAt: index, in: reached)
		let wayThroughFill = Dictionary(fills.compactMap { key in wayToNearestPlace(of: key).map { (key, $0) } }, uniquingKeysWith: { first, _ in first })
		return way(toMember: position, ofLevelAt: index, in: reached, throughFills: wayThroughFill)
	}

	/// The shortest way, where `wayThroughFill` holds the way to the nearest place of each library that a fill on it leads
	/// through.
	private func way(toMember position: Int, ofLevelAt index: Int, in reached: ReachedLevels, throughFills wayThroughFill: [SeamSignature.ScopeEnum.Key: Way]) -> Way {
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
				if let inner = wayThroughFill[innerKey] {
					way.declaredPath += inner.passedUpRoute + inner.declaredPath
					way.typesToOwner += inner.typesToOwner
					way.stack = inner.stack
				}
				way.append(level: indexByKey[key].map { record.levels[$0] }, builtBy: way.declaredPath.last?.property)
			}
		}
		return way
	}

	/// The hole of `place`, the member at `position` of the level at `index` of `reached`, whose members `formsInLevel` reach.
	private mutating func hole(of place: LevelsRecord.Place, at position: Int, ofLevelAt index: Int, handing formsInLevel: FormsByLabel, in reached: ReachedLevels) -> SeamSignature.Hole {
		let reachedLevel = reached.levels[index]
		let level = record.levels[reachedLevel.opening.level]
		let member = level.members[position]
		let builder = record.builders[reachedLevel.opening.builder]
		let way = way(toMember: position, ofLevelAt: index, in: reached)
		let caseKey = level.fillCaseKey(of: member)
		let fields = fieldsOnShortestWay(toMember: position, ofLevelAt: index, in: reached)
		let forms = adding(position, ofLevelAt: reachedLevel.opening.level, to: formsInLevel).all
		let labelsListed = libraries.labelsListed(atPlaceOf: caseKey)
		let labelsReplaced: (own: [String], listed: Set<String>, labels: Set<String>, sorted: [String])
		if let labelsReplacedAtLastPlace, labelsReplacedAtLastPlace.own == place.labelsReplaced, labelsReplacedAtLastPlace.listed == labelsListed.replaced {
			labelsReplaced = labelsReplacedAtLastPlace
		} else {
			let labels = labelsListed.replaced.union(place.labelsReplaced)
			labelsReplaced = (place.labelsReplaced, labelsListed.replaced, labels, labels.sorted())
			labelsReplacedAtLastPlace = labelsReplaced
		}
		GenerationWork.record(1 + forms.count + way.passedUpRoute.count + way.declaredPath.count, by: .readingLevelsRecords)
		let stack = way.stack.reversed().flatMap { entry in
			(entry.property.asLazilyInstantiatedInstanceProperty.map { [(property: $0, concreteType: entry.concreteType)] } ?? []) + [entry]
		}
		// A label under which several wrappers are hidden tells of one of them on each way.
		let wrappersHidden = labelsListed.wrappersHiddenByFields.union(place.wrappersHiddenByFields).sorted()
		let hiddenByFields = wrappersHidden.map { SeamSignature.Hole.DeclarationHiddenByField(property: $0, declaringType: place.ownerType, declarationLocation: nil, calledSeam: level.key.seamType, receivingSeam: level.key.seamType) }
		let listed: LabelsNotHanded
		if let labelsNotHandedAtLastPlace, labelsNotHandedAtLastPlace.own == place.labelsWithheld, labelsNotHandedAtLastPlace.listed == labelsListed.withheld, labelsNotHandedAtLastPlace.wrappersHidden == wrappersHidden, labelsNotHandedAtLastPlace.ownerType == place.ownerType {
			listed = labelsNotHandedAtLastPlace
		} else {
			let wrapperHiddenByLabel = Dictionary(wrappersHidden.map { ($0.label, $0) }, uniquingKeysWith: { first, _ in first })
			let labels = labelsListed.withheld.union(place.labelsWithheld).union(wrapperHiddenByLabel.keys)
			listed = LabelsNotHanded(
				own: place.labelsWithheld,
				listed: labelsListed.withheld,
				wrappersHidden: wrappersHidden,
				ownerType: place.ownerType,
				labels: labels,
				numbers: labels.compactMap { numberByLabel[$0] }.sorted(),
				declarations: labels.sorted().map { SeamSignature.Hole.UncarriedDeclaration(ofLabel: $0, property: wrapperHiddenByLabel[$0], at: place) },
			)
			labelsNotHandedAtLastPlace = listed
		}
		let labelsHidden = Self.numbers(forms.lazy.filter(\.forms.isHidden).map(\.number), besides: listed.numbers).map { labels[$0] }.sorted()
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
			uncarriedDeclarations: Self.inOrderOfLabels(listed.declarations, labelsHidden.map { SeamSignature.Hole.UncarriedDeclaration(ofLabel: $0, property: nil, at: place) }),
			cycleReentryDeclarations: labelsReplaced.sorted.map { SeamSignature.Hole.CycleReentryDeclaration(ofLabel: $0, at: place) },
			reenteringCallDeclarations: [],
			reenteringPlaceFields: [],
			declarationsHiddenByFields: hiddenByFields,
			factsOfOtherWays: factsOfOtherWays(among: forms, besides: fields, labelsListedAsNotHanded: listed.labels, labelsReplaced: labelsReplaced.labels, hiddenByFields: hiddenByFields, at: place),
			innerSeamType: way.firstLibrary,
			passedUpRoute: way.passedUpRoute,
			isSendable: builder.enumKey.isSendable,
		)
	}

	/// Those of `numbers` that `others` lacks. Both are in order.
	private static func numbers(_ numbers: some Sequence<Int>, besides others: [Int]) -> [Int] {
		var remaining = others[...]
		return numbers.filter { number in
			remaining = remaining.drop { $0 < number }
			return remaining.first != number
		}
	}

	/// `first` and `second`, each of which holds one declaration of a label in the order of the labels, and none of the other's,
	/// joined in that order.
	private static func inOrderOfLabels(_ first: [SeamSignature.Hole.UncarriedDeclaration], _ second: [SeamSignature.Hole.UncarriedDeclaration]) -> [SeamSignature.Hole.UncarriedDeclaration] {
		guard !second.isEmpty else { return first }
		var joined = [SeamSignature.Hole.UncarriedDeclaration]()
		joined.reserveCapacity(first.count + second.count)
		var remaining = second[...]
		for declaration in first {
			let before = remaining.prefix { $0.property.label < declaration.property.label }
			joined += before
			remaining = remaining[before.endIndex...]
			joined.append(declaration)
		}
		return joined + remaining
	}

	/// The module that declares `type`, one a level describes.
	private mutating func moduleName(of type: TypeDescription) -> String? {
		let names: [TypeDescription: String]
		if let moduleNameByType {
			names = moduleNameByType
		} else {
			GenerationWork.record(record.levels.count, by: .readingLevelsRecords)
			names = Dictionary(record.levels.compactMap { level in level.moduleName.map { (level.describedType, $0) } }, uniquingKeysWith: { first, _ in first })
			moduleNameByType = names
		}
		return names[type]
	}

	/// What `forms` hold of each label that the shortest way, which hands `fields`, doesn't, the labels in their order.
	/// Where a way hands nothing under a label, some way hides it or it is one of `labelsListedAsNotHanded`. Nothing is told
	/// of the labels of `labelsReplaced`: the hole's own way says of each that its value is another, whoever reads it.
	private mutating func factsOfOtherWays(among forms: [(number: Int, forms: Forms)], besides fields: [Field], labelsListedAsNotHanded: Set<String>, labelsReplaced: Set<String>, hiddenByFields: [SeamSignature.Hole.DeclarationHiddenByField], at place: LevelsRecord.Place) -> [SeamSignature.Hole.FactsOfOtherWay] {
		let fieldByNumber = Dictionary(fields.compactMap { field in numberByLabel[field.property.label].map { ($0, field) } }, uniquingKeysWith: { _, last in last })
		// Most labels hidden from a place have no field on any way, so what tells of none is left out before a label is read.
		let otherFieldsByLabel = forms.compactMap { number, ofLabel -> (label: String, isHidden: Bool, fields: [Field?])? in
			guard !ofLabel.fields.isEmpty || !fieldByNumber.isEmpty else { return nil }
			let onShortestWay = fieldByNumber[number]
			let otherFields = ofLabel.fields.filter { $0 != onShortestWay }.map(Optional.some) + (onShortestWay != nil && (ofLabel.isHidden || ofLabel.isPassed) ? [nil] : [])
			return otherFields.isEmpty || labelsReplaced.contains(labels[number]) ? nil : (labels[number], ofLabel.isHidden, otherFields)
		}
		return otherFieldsByLabel.sorted { $0.label < $1.label }.flatMap { label, isHidden, otherFields in
			otherFields.map { field in
				SeamSignature.Hole.FactsOfOtherWay(
					label: label,
					fields: field.map { [$0] } ?? [],
					uncarriedDeclarations: field == nil && (isHidden || labelsListedAsNotHanded.contains(label)) ? [SeamSignature.Hole.UncarriedDeclaration(ofLabel: label, property: nil, at: place)] : [],
					cycleReentryDeclarations: [],
					reenteringCallDeclarations: [],
					reenteringPlaceFields: [],
					declarationsHiddenByFields: field == nil ? [] : hiddenByFields.filter { $0.property.label == label },
					typesTakingParameters: field?.parameterTakingType.map { [SeamSignature.Hole.PathType(type: $0, moduleName: moduleName(of: $0))] } ?? [],
				)
			}
		}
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
		SeamSignature.Hole.RouteStep(caseName: name, values: nil, leadsIntoFill: kind.isFill)
	}
}

extension SeamSignature.ScopeEnum.Case.Kind {
	/// The library the case calls, or whose places it fills.
	fileprivate var libraryCalled: TypeDescription? {
		switch self {
		case .place, .nested: nil
		case let .inner(key, _, _), let .fill(key, _, _, _, _): key.seamType
		}
	}
}

extension LevelsRecord.Kind {
	fileprivate var isFill: Bool {
		switch self {
		case .place, .nested, .inner: false
		case .fill: true
		}
	}

	/// The library the member calls, or whose places it fills.
	fileprivate var libraryCalled: TypeDescription? {
		switch self {
		case .place, .nested: nil
		case let .inner(level, _, _), let .fill(level, _, _, _, _): level.seamType
		}
	}

	/// The level the member leads to, or `nil` for a place.
	var levelHeld: SeamSignature.ScopeEnum.Key? {
		switch self {
		case .place: nil
		case let .nested(level, _, _), let .inner(level, _, _), let .fill(_, _, level, _, _): level
		}
	}
}

extension SeamSignature.Hole.Field {
	/// The field as a fill of a called library's place binds it for the places beneath the fill, or `nil` where it doesn't: a
	/// deferred parameter's, unless the called library hands the place up from another (`SeamPlacesAssembly`).
	fileprivate func boundInFill(ofPlaceHandedUp isHandedUp: Bool) -> Self? {
		if !isDeferredParameter {
			self
		} else if isHandedUp {
			Self(property: property, access: access, accessCause: accessCause, declaringType: declaringType, declarationLocation: declarationLocation, isReceivedOnlyIfAvailable: isReceivedOnlyIfAvailable, parameterTakingType: parameterTakingType, isSeamParameter: isSeamParameter, isBoundByPublicMockRoot: isBoundByPublicMockRoot, seamParameterOrigin: seamParameterOrigin)
		} else {
			nil
		}
	}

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
	/// - Parameter property: The declaration, where the record holds it.
	fileprivate init(ofLabel label: String, property: Property?, at place: LevelsRecord.Place) {
		self.init(property: property ?? Property(label: label, typeDescription: .void(.tuple)), declaringType: place.ownerType, declarationLocation: nil, builtAfter: nil, reason: .other)
	}
}

extension SeamSignature.Hole.CycleReentryDeclaration {
	/// A declaration of `label` whose value at `place` is another than one module's, of which the record holds the label
	/// alone, as `UncarriedDeclaration.init(ofLabel:at:)`.
	fileprivate init(ofLabel label: String, at place: LevelsRecord.Place) {
		self.init(property: Property(label: label, typeDescription: .void(.tuple)), declaringType: place.ownerType, declarationLocation: nil, parameterTakingType: nil, closedOnProperty: place.property, closedOnBuiltType: place.instantiatedType, closedOnDeclaringType: place.ownerType, reenteringType: place.ownerType)
	}
}
