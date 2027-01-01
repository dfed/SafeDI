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

import SafeDICore
import SafeDIToolLibrary
import Testing

/// What every run of the multi-module harness checks of the signatures of library types (`SeamSignature`) and the records of
/// public mocks (`LevelsRecord`) a module info file holds.
enum StoredPlaceGraphChecks {
	/// A signature or record a run computed and the one a reader of the file it wrote decodes in its place, with what the
	/// two are, as an issue names it.
	struct Pair<Stored> {
		let subject: String
		let computed: Stored?
		let read: Stored?
	}

	/// Records an issue for each signature or record the module info file of the module named `moduleName` holds that does
	/// not read back as the one its run computed, for every multi-module test and every graph the fuzzer builds. Nothing
	/// turns it off.
	///
	/// Two of them are compared as values, every stored property of each at every depth
	/// (`firstDifference(between:and:at:)`), not as the bytes a file holds of them: a property the file's layout left
	/// out would be missing from both encodings.
	static func expectGraphsReadBackAsComputed(_ pairs: [Pair<some Any>], byRunOfModuleNamed moduleName: String, sourceLocation: SourceLocation) {
		for pair in pairs {
			if let difference = firstDifference(between: pair.read as Any, and: pair.computed as Any, at: pair.subject) {
				Issue.record("What the run of module `\(moduleName)` wrote reads back as something else than it computed: \(difference)", sourceLocation: sourceLocation)
			}
		}
	}

	/// Records an issue for each seam whose signature `file`, the module info file the run of the module named
	/// `moduleName` wrote, holds as another one than `computedSignatures`, the signatures that run computed
	/// (`Generate.Output.seamSignaturesWrittenToModuleInfo`), and for a file whose signatures do not decode.
	static func expectGraphsReadBackAsComputed(ofSeamSignatures computedSignatures: [StoredSeamSignature], in file: ModuleInfoFile, writtenByRunOfModuleNamed moduleName: String, sourceLocation: SourceLocation) {
		do {
			let readSignatures = try file.seamSignaturesReadBack
			let readBySeam = Dictionary(readSignatures.map { ($0.seamType, $0.signature) }, uniquingKeysWith: { first, _ in first })
			let computedSeams = Set(computedSignatures.map(\.seamType))
			let pairs = computedSignatures.map { computed in
				Pair(subject: "the signature of seam `\(computed.seamType.asSource)`", computed: computed.signature, read: readBySeam[computed.seamType] ?? nil)
			} + readSignatures.filter { !computedSeams.contains($0.seamType) }.map { read in
				Pair(subject: "the signature of seam `\(read.seamType.asSource)`", computed: nil, read: read.signature)
			}
			expectGraphsReadBackAsComputed(pairs, byRunOfModuleNamed: moduleName, sourceLocation: sourceLocation)
		} catch {
			Issue.record("The seam signatures the run of module `\(moduleName)` wrote do not decode: \(error)", sourceLocation: sourceLocation)
		}
	}

	/// Records an issue for each public mock whose record (`LevelsRecord`) `file`, the module info file the run of the module named
	/// `moduleName` wrote, holds as another one than that of `computedPlans`, the plans that run computed
	/// (`Generate.Output.publicMockPlansWrittenToModuleInfo`), for a plan the file holds that the run did not compute, and
	/// for a file whose plans do not decode. A plan the run computed and the file leaves out is none: a file holds no plan
	/// that nests more deeply than a reader reads (`ModulePublicMockPlans`).
	///
	/// A public mock takes every value as it is, so a record that holds a field of a deferred parameter is an issue as well:
	/// a reader of the file wouldn't unwrap the value (`LevelsRecord`).
	static func expectGraphsReadBackAsComputed(ofPublicMockPlans computedPlans: [StoredPublicMockPlan], in file: ModuleInfoFile, writtenByRunOfModuleNamed moduleName: String, sourceLocation: SourceLocation) {
		do {
			let computedByMockedType = Dictionary(computedPlans.map { ($0.mockedType, $0.levelsRecord) }, uniquingKeysWith: { first, _ in first })
			let pairs = try file.publicMockPlansReadBack.map { read in
				Pair(subject: "the record of the public mock of `\(read.mockedType.asSource)`", computed: computedByMockedType[read.mockedType], read: read.levelsRecord)
			}
			for pair in pairs {
				for field in (pair.read?.levels ?? []).flatMap(\.members).flatMap({ $0.values?.fields ?? [] }) where field.isDeferredParameter {
					Issue.record("What the run of module `\(moduleName)` wrote holds a deferred parameter’s field: \(pair.subject) carries `\(field.property.label)`", sourceLocation: sourceLocation)
				}
			}
			expectGraphsReadBackAsComputed(pairs, byRunOfModuleNamed: moduleName, sourceLocation: sourceLocation)
		} catch {
			Issue.record("The public mock plans the run of module `\(moduleName)` wrote do not decode: \(error)", sourceLocation: sourceLocation)
		}
	}

	/// Where `read` first differs from `computed`, and how, or `nil` where they hold the same values: every stored
	/// property of each, at every depth, in the order they are stored, the members of a set or a dictionary in the order
	/// of their descriptions. A source position counts as absent, as a module info file holds none: `read` came from a
	/// file, and `computed` holds the positions of its module's own declarations.
	static func firstDifference(between read: Any, and computed: Any, at path: String) -> String? {
		firstDifference(between: read, and: computed).map { difference in
			"\(([path] + difference.labels.reversed()).joined(separator: ".")) \(difference.description)"
		}
	}

	/// How two values differ, and the labels of the stored properties and members that lead there, the innermost first. The
	/// path is written out only for a difference, since a signature of a few hundred places holds millions of properties.
	private struct Difference {
		var labels = [String]()
		let description: String
	}

	private static func firstDifference(between read: Any, and computed: Any) -> Difference? {
		if areSamePath(read, computed) {
			return nil
		}
		switch (withoutPosition(read), withoutPosition(computed)) {
		case (nil, nil):
			return nil
		case let (read?, nil):
			return Difference(description: "is read as `\(read)`, and was computed as absent")
		case let (nil, computed?):
			return Difference(description: "is read as absent, and was computed as `\(computed)`")
		case let (read?, computed?):
			guard type(of: read) == type(of: computed) else {
				return Difference(description: "is read as a `\(type(of: read))`, and was computed as a `\(type(of: computed))`")
			}
			let readMirror = Mirror(reflecting: read)
			let computedMirror = Mirror(reflecting: computed)
			guard readMirror.children.count == computedMirror.children.count else {
				return Difference(description: "is read with \(readMirror.children.count) members, and was computed with \(computedMirror.children.count)")
			}
			guard !readMirror.children.isEmpty else {
				return String(describing: read) == String(describing: computed) ? nil : Difference(description: "is read as `\(read)`, and was computed as `\(computed)`")
			}
			guard readMirror.displayStyle == .set || readMirror.displayStyle == .dictionary else {
				return firstDifference(between: readMirror.children, and: computedMirror.children, of: read)
			}
			guard !holdSameMembers(read, computed) else {
				return nil
			}
			return firstDifference(between: inOrderOfDescriptions(readMirror.children), and: inOrderOfDescriptions(computedMirror.children), of: read)
		}
	}

	/// Whether both values are a list of properties that hold the same in every stored property. Nearly all that a signature
	/// holds is these, in the ways to its places, and reading each through `Mirror` took minutes for a library of 22 layers.
	private static func areSamePath(_ read: Any, _ computed: Any) -> Bool {
		guard let read = read as? [Property], let computed = computed as? [Property] else {
			return false
		}
		return read.count == computed.count && zip(read, computed).allSatisfy { read, computed in
			read.label == computed.label && read.hashValue == computed.hashValue && areSpelledAlike(read.typeDescription, computed.typeDescription)
		}
	}

	/// Whether both types are spelled alike. The spellings that ways are full of are compared without `Mirror`, but not with
	/// `==`, which takes `any P` and `P` for one type.
	private static func areSpelledAlike(_ read: TypeDescription, _ computed: TypeDescription) -> Bool {
		if case let .simple(readName, readGenerics) = read, case let .simple(computedName, computedGenerics) = computed {
			readName == computedName && readGenerics.count == computedGenerics.count && zip(readGenerics, computedGenerics).allSatisfy { areSpelledAlike($0, $1) }
		} else if case let .any(readConstraint) = read, case let .any(computedConstraint) = computed {
			areSpelledAlike(readConstraint, computedConstraint)
		} else {
			firstDifference(between: read, and: computed) == nil
		}
	}

	/// The first difference between the members of two values of one type, taken in pairs; `read` is the one read from the file.
	private static func firstDifference(between readChildren: some Sequence<Mirror.Child>, and computedChildren: some Sequence<Mirror.Child>, of read: Any) -> Difference? {
		for (index, (readChild, computedChild)) in zip(readChildren, computedChildren).enumerated() where !isKeptOutOfFiles(readChild.label, of: read) {
			guard readChild.label == computedChild.label else {
				return Difference(description: "is read as `\(readChild.label ?? "")`, and was computed as `\(computedChild.label ?? "")`")
			}
			if var difference = firstDifference(between: readChild.value, and: computedChild.value) {
				difference.labels.append(readChild.label ?? String(index))
				return difference
			}
		}
		return nil
	}

	/// Whether each member of the set or dictionary `read` has one in `computed` that is equal to it and that doesn’t differ in
	/// any stored property either: two members can be equal and hold different values, where a type’s `==` leaves one out. Looking
	/// a member up takes no description of it, which prints all that it holds.
	private static func holdSameMembers(_ read: Any, _ computed: Any) -> Bool {
		if let read = read as? Set<AnyHashable>, let computed = computed as? Set<AnyHashable> {
			read.allSatisfy { member in
				computed.firstIndex(of: member).map { firstDifference(between: member.base, and: computed[$0].base) == nil } ?? false
			}
		} else if let read = read as? [AnyHashable: Any], let computed = computed as? [AnyHashable: Any] {
			read.allSatisfy { key, value in
				computed.index(forKey: key).map { index in
					firstDifference(between: key.base, and: computed[index].key.base) == nil && firstDifference(between: value, and: computed[index].value) == nil
				} ?? false
			}
		} else {
			false
		}
	}

	/// The members of a set or a dictionary in the order of their descriptions, each described once.
	private static func inOrderOfDescriptions(_ children: Mirror.Children) -> [Mirror.Child] {
		children.map { (description: String(describing: $0.value), child: $0) }.sorted { $0.description < $1.description }.map(\.child)
	}

	/// Whether the stored property of `value` labeled `label` is one that a type leaves out of every file on purpose: the
	/// property a case of a scope enum is for, and whether an actor takes the level of a loop there, which only the module that
	/// generates the library type reads.
	private static func isKeptOutOfFiles(_ label: String?, of value: Any) -> Bool {
		value is SeamSignature.ScopeEnum.Case && ["property", "isLevelOfLoopTakenByActor"].contains(label)
	}

	/// `value` out of every optional that wraps it, or `nil` where an optional holds nothing or `value` is a source
	/// position. A type whose name is marked as hidden by a type of the module is the type without the mark, which no file
	/// holds: each module that reads the file marks the names that it hides itself.
	private static func withoutPosition(_ value: Any) -> Any? {
		var value = value
		while true {
			guard !(value is Dependency.DeclarationLocation), !(value is Dependency.SourceRange) else {
				return nil
			}
			if case let .hidden(type, _) = value as? TypeDescription {
				value = type
				continue
			}
			let mirror = Mirror(reflecting: value)
			guard mirror.displayStyle == .optional else {
				return value
			}
			guard let wrapped = mirror.children.first?.value else {
				return nil
			}
			value = wrapped
		}
	}
}
