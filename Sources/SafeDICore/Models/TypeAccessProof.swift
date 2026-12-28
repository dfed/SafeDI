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

/// How visible each type a seam's generated initializer or a public mock names is, as far as SafeDI can prove it from the
/// declarations it reads (decision 54). A seam parameter is as visible as the narrowest type it names. Each type it names
/// is in one of two states:
///
/// - RECORDED: an `@Instantiable` declaration of it (an ENTRY), or its plain declaration (`PlainTypeDeclaration`) –
///   outside every `#if` block or in a clause SafeDI scans, directly inside an extension or not – proves it exactly, at
///   the level its chain spells, which the compiler enforces, capped by the proof of the type an enclosing extension
///   extends. A type declared in several clauses a platform condition decides counts as the narrowest of them.
/// - UNREAD: no declaration SafeDI reads declares it, nor a type enclosing it: it is a framework's, a fetched package's, a
///   binary target's, a type of a first-party module that does not run SafeDI, or one declared only in clauses the
///   reported conditions skip. It counts as `public`: only a `public` declaration can be named across a module SafeDI
///   does not read, except a `package` one of a first-party module of the same package, which then fails to compile at
///   the generated declaration (`unreadTypes(namedBy:mentionedFrom:)` lists such types for a comment there). A type
///   nested in a recorded type that SafeDI reads no declaration of – a `typealias` in a protocol's body, a member a macro
///   generates – counts as the type that encloses it.
///
/// A type whose spelling SafeDI cannot read is in neither: it counts as `internal`, raised by the mentions of the
/// declarations in the seam's module or in a module whose declaration receives the parameter.
///
/// A type's plain declarations are looked up in the mentioning module first, then, for a mention spelled with a module's
/// name (`Core.Theme`), in that module, then among the declarations another module declares `package` or wider; the
/// narrowest candidate wins, since SafeDI cannot tell which one a mention names.
///
/// Every declaration of the map is an ENTRY, of one of three kinds: a type declaration outside every extension, whose
/// access is its spelled chain, which the compiler enforces, so no mention raises it (EXACT); a type declaration inside
/// an extension, bounded by the extended type's own exact entry of the same module when there is one, by its exact plain
/// declaration, by the exact proof of the nearest type enclosing it that SafeDI reads when it reads none of the extended
/// type, or by `public` when the extended type is unread (then EXACT too), and otherwise by the extension's spelled
/// level, `internal` when it spells none or extends a nested type; and an extension-based declaration, exact at its
/// type's plain declaration, or at `public` when its type is unread, and otherwise bounded by the level its extension
/// spells capped by the exact proof of the type directly enclosing its type, when SafeDI reads that type's declaration
/// exactly – Swift requires the extended type's own level to reach the extension's, and the enclosing type caps it –
/// which is EXACT when the spelled level reaches that proof, and by `internal` otherwise. An entry that is not exact is
/// raised by every mention of its type, at the level of the member that mentions it capped by the proof of the entry
/// that member belongs to – a least fixed point, which depends on no declaration order or name.
///
/// The proof reads only the map the signature is computed from, so the seam's module and every caller compute the same
/// proofs. A mention is the type of an argument of a construction initializer, `instantiate(…)` method or hand-written
/// mock method whose inner label is the label of a dependency of the entry it is recorded on: what the code SafeDI
/// generates passes that argument, so the compiler has checked the type against the member's access. A result type,
/// another initializer, a default-valued argument bound to no dependency, and a member with generic parameters
/// mention nothing.
public struct TypeAccessProof: Sendable {
	/// - Parameters:
	///   - instantiables: The declaration map the signature is computed from.
	///   - plainTypeDeclarations: The plain type declarations of the modules whose declarations the map holds, each
	///     with the module that declares it, or `nil` when SafeDITool does not know it.
	///   - isOwnFile: Whether a file is one of the run's own files, which lets two declarations of a module SafeDI knows
	///     no name of count as one module's; `nil` where the computation is of another module's seams, whose module is
	///     named.
	///   - reach: Which declarations a mention in each module can name (`ModuleReach`): a plain declaration or an entry
	///     SafeDI knows a mention cannot name proves nothing about the type it names.
	public init(instantiables: [TypeDescription: Instantiable], plainTypeDeclarations: [PlainTypeDeclaration], isOwnFile: (@Sendable (String) -> Bool)?, reach: ModuleReach) {
		self.instantiables = instantiables
		var entries = [TypeDescription: Instantiable]()
		for (key, instantiable) in instantiables where key == instantiable.concreteInstantiable {
			entries[key] = instantiable
		}
		self.entries = entries
		self.reach = reach
		/// The entry of `type` that a mention in the module named `moduleName` resolves to: `nil` when there is none, or when
		/// SafeDI knows that module cannot name it, as it drops a plain declaration (`ModuleReach.cannotName(_:from:)`).
		func nameableEntry(of type: TypeDescription, mentionedFrom moduleName: String?) -> Instantiable? {
			entries[type].flatMap { reach.cannotName($0, from: moduleName) ? nil : $0 }
		}
		// A declaration no other file can name names nothing a seam's generated initializer or a mock can mention.
		let plainTypeDeclarations = PlainTypeDeclarations(
			plainTypeDeclarations,
			entryTypes: Set(entries.keys),
			moduleNames: Set(instantiables.values.compactMap(\.moduleName)),
			isOwnFile: isOwnFile,
			reach: reach,
		)
		self.plainTypeDeclarations = plainTypeDeclarations

		// The exact starts, computed before the fixed point and memoized by type: each step through a bounding entry or
		// plain declaration removes a component of the type, so the recursion ends.
		var kinds = [TypeDescription: EntryKind]()
		var unreadExtendedTypesByEntry = [TypeDescription: TypeDescription]()
		func kind(of type: TypeDescription) -> EntryKind? {
			if let kind = kinds[type] {
				return kind
			}
			guard let entry = entries[type] else { return nil }
			let entryKind: EntryKind
			if entry.declarationType.isExtension {
				// The type an extension-based declaration declares is declared elsewhere: its plain declaration, when
				// SafeDI records one the extension's module can name, is its access, and without any, the type is unread
				// and so `public`.
				let candidates = plainTypeDeclarations.candidates(named: entry.concreteInstantiable, mentionedFrom: .declaration(entry))
				if let resolved = exactResolution(of: candidates) {
					entryKind = .plainDeclaration(resolved)
				} else if candidates.isEmpty, enclosingTypesAreUnread(of: entry.concreteInstantiable, mentionedFrom: .declaration(entry)) {
					unreadExtendedTypesByEntry[type] = entry.concreteInstantiable
					entryKind = .typeDeclaration(level: .public)
				} else {
					entryKind = .extensionBased(
						extensionLevel: Self.spelledLevel(of: entry.access),
						isMockOnly: entry.mockOnly,
						enclosingType: exactEnclosingType(of: entry.concreteInstantiable, for: entry),
					)
				}
			} else if let enclosingExtension = entry.enclosingExtensionAccess {
				let extendedType = entry.typeExtendedAroundIt
				let ownLevel = AccessLevel.normalized(AccessLevel.effective(ofTypeDeclaredBy: entry))
				let candidates = extendedType.map { plainTypeDeclarations.candidates(named: $0, mentionedFrom: .declaration(entry)) } ?? []
				if let extendedType,
				   let bounding = nameableEntry(of: extendedType, mentionedFrom: entry.moduleName),
				   let boundingKind = kind(of: extendedType),
				   let boundingProof = boundingKind.exactProof,
				   Self.isInSameModule(entry, bounding, isOwnFile: isOwnFile)
				{
					entryKind = .exactInExtension(extendedType: extendedType, ownLevel: ownLevel, extendedTypeProof: boundingProof, extendedTypeIsPlain: boundingKind.isPlainDeclaration)
				} else if let extendedType, let resolved = exactResolution(of: candidates) {
					// No `@Instantiable` declaration of the extended type bounds the entry, but its plain declaration,
					// which the compiler caps the entry by, does.
					entryKind = .exactInExtension(extendedType: extendedType, ownLevel: ownLevel, extendedTypeProof: resolved.level, extendedTypeIsPlain: true)
				} else if let extendedType, nameableEntry(of: extendedType, mentionedFrom: entry.moduleName) == nil, candidates.isEmpty, let enclosing = exactProofOfNearestEnclosingType(of: extendedType, for: entry) {
					// SafeDI reads no declaration of the extended type, but one of a type enclosing it, which caps it, as it
					// caps any type nested in it that SafeDI reads no declaration of.
					entryKind = .exactInExtension(extendedType: extendedType, ownLevel: ownLevel, extendedTypeProof: enclosing.level, extendedTypeIsPlain: enclosing.isPlain, extendedTypeEnclosingType: enclosing.type)
				} else if let extendedType, nameableEntry(of: extendedType, mentionedFrom: entry.moduleName) == nil, candidates.isEmpty, enclosingTypesAreUnread(of: extendedType, mentionedFrom: .declaration(entry)) {
					// No declaration SafeDI reads declares the extended type, which is therefore `public`.
					unreadExtendedTypesByEntry[type] = extendedType
					entryKind = .exactInExtension(extendedType: extendedType, ownLevel: ownLevel, extendedTypeProof: .public, extendedTypeIsPlain: false)
				} else {
					entryKind = .inExtension(
						extendedType: extendedType,
						extension: enclosingExtension,
						start: ownLevel.capped(by: extendedType.map { Self.extensionBound(enclosingExtension, extendedType: $0) } ?? .internal),
					)
				}
			} else {
				entryKind = .typeDeclaration(level: AccessLevel.normalized(AccessLevel.effective(ofTypeDeclaredBy: entry)))
			}
			kinds[type] = entryKind
			return entryKind
		}
		/// The exact plain declarations among `candidates`, when every one of them has an exact level, and the narrowest of
		/// those levels; `nil` when there is none, or when one of them is inside an extension of a type SafeDI proves only by
		/// mentions, whose levels the fixed point decides.
		func exactResolution(of candidates: [PlainTypeDeclaration]) -> ResolvedPlainTypeDeclarations? {
			guard !candidates.isEmpty else { return nil }
			var levels = [AccessLevel]()
			for candidate in candidates {
				guard let level = exactLevel(of: candidate) else { return nil }
				levels.append(level)
			}
			guard let level = levels.min(), let first = candidates.first else { return nil }
			return ResolvedPlainTypeDeclarations(type: first.typeDescription, level: level, declarations: candidates)
		}
		/// The level of `declaration`, capped by the exact proof of the type an extension it is in extends, or `nil` when
		/// that type's proof is not exact.
		func exactLevel(of declaration: PlainTypeDeclaration) -> AccessLevel? {
			let ownLevel = AccessLevel.normalized(declaration.levelBeforeExtendedTypeCap)
			guard let extendedType = declaration.extendedType else { return ownLevel }
			let mentioningModule = MentioningModule.plainDeclaration(declaration)
			if nameableEntry(of: extendedType, mentionedFrom: declaration.moduleName) != nil {
				return kind(of: extendedType)?.exactProof.map(ownLevel.capped(by:))
			}
			let candidates = plainTypeDeclarations.candidates(named: extendedType, mentionedFrom: mentioningModule)
			if candidates.isEmpty {
				return enclosingTypesAreUnread(of: extendedType, mentionedFrom: mentioningModule) ? ownLevel : nil
			}
			return exactResolution(of: candidates).map { ownLevel.capped(by: $0.level) }
		}
		/// The nearest type enclosing `type` that SafeDI reads a declaration of, as `entry`'s module names it, with its exact
		/// proof and whether its plain declaration is that proof, or `nil` when there is none, or its proof is not exact: an
		/// entry of another module, or one SafeDI proves only by mentions.
		func exactProofOfNearestEnclosingType(of type: TypeDescription, for entry: Instantiable) -> (type: TypeDescription, level: AccessLevel, isPlain: Bool)? {
			var prefix = type.withoutGenericArguments?.popNested
			while let enclosingType = prefix {
				if let enclosingEntry = nameableEntry(of: enclosingType, mentionedFrom: entry.moduleName) {
					guard let enclosingKind = kind(of: enclosingType), let proof = enclosingKind.exactProof, Self.isInSameModule(entry, enclosingEntry, isOwnFile: isOwnFile) else { return nil }
					return (enclosingType, proof, enclosingKind.isPlainDeclaration)
				} else {
					let candidates = plainTypeDeclarations.candidates(named: enclosingType, mentionedFrom: .declaration(entry))
					guard candidates.isEmpty else { return exactResolution(of: candidates).map { (enclosingType, $0.level, true) } }
					prefix = enclosingType.popNested
				}
			}
			return nil
		}
		/// The type directly enclosing `type`, as `entry`'s module names it, when SafeDI reads its declaration exactly: its
		/// own exact entry of the same module, or its exact plain declarations; `nil` otherwise. Swift checks the level an
		/// extension of `type` spells against `type`'s own level alone, and a type SafeDI reads no declaration of may cap
		/// `type` below it, so a type further out never stands in for this one.
		func exactEnclosingType(of type: TypeDescription, for entry: Instantiable) -> ExactEnclosingType? {
			type.withoutGenericArguments?.popNested.flatMap { enclosingType -> ExactEnclosingType? in
				if let enclosingEntry = nameableEntry(of: enclosingType, mentionedFrom: entry.moduleName) {
					guard let proof = kind(of: enclosingType)?.exactProof, Self.isInSameModule(entry, enclosingEntry, isOwnFile: isOwnFile) else { return nil }
					return ExactEnclosingType(type: enclosingType, proof: proof, declaration: .entry)
				} else {
					return exactResolution(of: plainTypeDeclarations.candidates(named: enclosingType, mentionedFrom: .declaration(entry)))
						.map { ExactEnclosingType(type: enclosingType, proof: $0.level, declaration: .plainDeclarations($0)) }
				}
			}
		}
		/// Whether no declaration SafeDI reads declares a type that encloses `type`.
		func enclosingTypesAreUnread(of type: TypeDescription, mentionedFrom mentioningModule: MentioningModule) -> Bool {
			var prefix = type.withoutGenericArguments?.popNested
			while let enclosingType = prefix {
				guard nameableEntry(of: enclosingType, mentionedFrom: mentioningModule.moduleName) == nil, plainTypeDeclarations.candidates(named: enclosingType, mentionedFrom: mentioningModule).isEmpty else { return false }
				prefix = enclosingType.popNested
			}
			return true
		}
		for type in entries.keys {
			_ = kind(of: type)
		}
		self.kinds = kinds
		self.unreadExtendedTypesByEntry = unreadExtendedTypesByEntry

		// The mentions whose types the fixed point or a reader of mentions decides: the types of the entries that are not
		// exact, and the spellings SafeDI cannot read. An exact entry's proof is its start, which no mention raises, and a
		// type with no entry is proven by its plain declarations; the mentions of those explain only the error that
		// `declarationsProving(typesNamedBy:admittedModules:)` reports, which collects every mention again.
		let mentions = Self.mentions(in: instantiables, entries: entries, reach: reach, ofTypesWhere: { type in
			if case .unknown = type {
				true
			} else {
				kinds[type].map { $0.exactProof == nil } ?? false
			}
		})
		self.mentions = mentions

		// The least fixed point: every entry that is not exact starts at its bound and is raised by each mention of its
		// type, at the mentioning member's level capped by its carrier's current proof, never above `public`.
		var raisedProofs = kinds.compactMapValues(\.raisedStart)
		let raisedTypes = raisedProofs.keys.sorted()
		var changed = true
		while changed {
			changed = false
			for type in raisedTypes {
				let raised = (mentions[type] ?? []).reduce(raisedProofs[type] ?? .internal) { level, mention in
					max(level, mention.ownLevel.capped(by: Self.proof(of: mention.carrier, kinds: kinds, raisedProofs: raisedProofs)))
				}
				if raised != raisedProofs[type] {
					raisedProofs[type] = raised
					changed = true
				}
			}
		}
		self.raisedProofs = raisedProofs
	}

	// MARK: Public

	/// What proves a seam parameter's access: its level, and the narrowest type its type names with how that type is
	/// proven, which a diagnostic explains. `nil` cause when every type it names is `public`.
	public struct ParameterAccess: Sendable {
		public let level: AccessLevel
		public let cause: Cause?
	}

	/// How the narrowest type a parameter names is proven.
	indirect public enum Cause: Codable, Hashable, Sendable {
		/// The type's own `@Instantiable` declaration, outside every extension, proves it.
		case ownDeclaration(type: TypeDescription, level: AccessLevel)
		/// The type's plain declarations (`PlainTypeDeclaration`), each in its module, prove it at `level`, the
		/// narrowest of their levels. `namesModules` when a declaration is in another module than the one whose
		/// declaration mentions the type, so a diagnostic names each declaration's module.
		case plainDeclaration(type: TypeDescription, level: AccessLevel, declarations: [PlainTypeDeclaration], namesModules: Bool)
		/// The type is declared inside an extension of `extendedType`, whose own declaration bounds it – its
		/// `@Instantiable` declaration in the same module, or, when `extendedTypeIsPlain`, its plain declaration: at its
		/// own level `ownLevel`, capped by `extendedTypeLevel`. `extendedTypeDeclarations` are the extended type's plain
		/// declarations when the type is itself a plain declaration, which a diagnostic notes; empty otherwise. When SafeDI
		/// reads no declaration of `extendedType` itself, `extendedTypeEnclosingType` is the nearest type enclosing it that
		/// SafeDI reads, whose declaration bounds it instead.
		case declarationInExtensionOfRecordedType(type: TypeDescription, ownLevel: AccessLevel, extendedType: TypeDescription, extendedTypeLevel: AccessLevel, spellsOwnLevel: Bool, extendedTypeIsPlain: Bool, extendedTypeDeclarations: [PlainTypeDeclaration] = [], extendedTypeEnclosingType: TypeDescription? = nil)
		/// The type is declared inside an extension SafeDI does not read as bounding it, or is an extension-based
		/// declaration – a `mockOnly` one when `isMockOnly` – : it is proven at its extension's bound, raised by
		/// `raisingProvers` when any mentions it more widely. `extensionLevel` is the level the extension spells, `nil` when
		/// it spells none. For an extension-based declaration, `enclosingTypeLevel` is the exact proof of the type directly
		/// enclosing the declared type when SafeDI reads that type's declaration exactly, which caps a level the extension
		/// spells, and `nil` when it does not, and counts the extension as `internal` whatever it spells.
		case declarationInExtension(type: TypeDescription, level: AccessLevel, extendedType: TypeDescription?, extensionLevel: AccessLevel?, isExtensionBased: Bool, enclosingTypeLevel: AccessLevel?, raisingProvers: [Prover], isMockOnly: Bool)
		/// Members SafeDI records that mention the type, whose spelling SafeDI cannot read, prove it: `provers`, every one
		/// at `level`, the widest, among the members of declarations in `mentioningModuleName`, the module whose generated
		/// code mentions the type (`nil` when its name is unknown), or in the module of a declaration that receives the
		/// parameter.
		case signatures(type: TypeDescription, level: AccessLevel, provers: [Prover], mentioningModuleName: String?)
		/// Nothing proves the type, whose spelling SafeDI cannot read.
		case unproven(type: TypeDescription)
		/// The type is nested in `enclosingType`, which `cause` proves, and SafeDI reads no declaration of the type
		/// itself: a `typealias` in a protocol's body, a member a macro generates, or the type of an extension-based
		/// declaration whose extension spells at least `enclosingType`'s level, which Swift requires the type's own level
		/// to reach. Swift caps a nested type at the type that encloses it.
		case enclosedBy(type: TypeDescription, enclosingType: TypeDescription, cause: Cause)
	}

	/// A member that mentions a type, at the level it proves the type: its own level capped by the proof of the entry
	/// it belongs to, which `cap` says is the reason when it is narrower than the member's own.
	public struct Prover: Codable, Hashable, Sendable {
		public init(carrier: TypeDescription, member: MemberKind, argumentLabels: [String], level: AccessLevel, location: Dependency.DeclarationLocation?, cap: Cause?) {
			self.carrier = carrier
			self.member = member
			self.argumentLabels = argumentLabels
			self.level = level
			self.location = location
			self.cap = cap
		}

		/// The entry the member is recorded on.
		public let carrier: TypeDescription
		public let member: MemberKind
		public let argumentLabels: [String]
		public let level: AccessLevel
		public let location: Dependency.DeclarationLocation?
		/// Why the member proves less than its own level, or `nil` when it proves its own level.
		public let cap: Cause?

		/// The member as a diagnostic names it: `Badge.init(theme:)`.
		public var name: String {
			let labels = argumentLabels.map { "\($0):" }.joined()
			return switch member {
			case .initializer:
				"`\(carrier.asSource).init(\(labels))`"
			case .instantiateMethod:
				"`\(carrier.asSource).instantiate(\(labels))`"
			case let .mockMethod(name):
				"`\(carrier.asSource).\(name)(\(labels))`"
			}
		}
	}

	/// The module whose code mentions a type, in which SafeDI resolves the type's name to its plain declaration.
	public struct MentioningModule: Sendable {
		/// A mention in the code SafeDI generates for `declaration`, in its module and in a file of its own beside it.
		public static func declaration(_ declaration: Instantiable) -> MentioningModule {
			MentioningModule(moduleName: declaration.moduleName, sourceFilePath: declaration.sourceFilePath, isRunsOwnModule: false)
		}

		/// A mention in the code SafeDI generates for the module named `moduleName`, or `nil` when its name is unknown,
		/// which is the run's own module when `isRunsOwnModule`.
		public static func generatedCode(ofModuleNamed moduleName: String?, isRunsOwnModule: Bool) -> MentioningModule {
			MentioningModule(moduleName: moduleName, sourceFilePath: nil, isRunsOwnModule: isRunsOwnModule)
		}

		/// The extension `declaration` is inside, which names the type it extends in the declaration's module and file.
		static func plainDeclaration(_ declaration: PlainTypeDeclaration) -> MentioningModule {
			MentioningModule(moduleName: declaration.moduleName, sourceFilePath: declaration.sourceFilePath, isRunsOwnModule: false)
		}

		let moduleName: String?
		let sourceFilePath: String?
		/// Whether the mention is in the run's own module, whose files hold the declarations of a module SafeDI knows no
		/// name of.
		let isRunsOwnModule: Bool
	}

	/// The kind of a member that proves.
	public enum MemberKind: Codable, Hashable, Sendable {
		case initializer
		case instantiateMethod
		case mockMethod(name: String)
	}

	/// The access of a seam parameter of type `type`: the narrowest proof among the types it names, a type with no entry
	/// proven by its plain declaration as `seam`'s module names it, and otherwise only by the members of declarations
	/// whose module is among `admittedModules` – the seam's own and those of the declarations that receive the
	/// parameter – `nil` naming a module SafeDI does not know, which matches only itself.
	/// - Parameter mentioningModule: Where the generated code that takes the parameter is: a seam's, or the public mocks
	///   of a module, in whose module SafeDI resolves the name of a type the parameter mentions.
	public func access(ofParameterTyped type: TypeDescription, mentionedFrom mentioningModule: MentioningModule, admittedModules: Set<String?>) -> ParameterAccess {
		var narrowest: (level: AccessLevel, cause: Cause)?
		for mentionedType in Self.mentionedTypes(in: type) {
			let cause = cause(of: mentionedType, mentionedFrom: mentioningModule, admittedModules: admittedModules)
			guard let cause else { continue }
			let level = cause.level
			if narrowest.map({ level < $0.level }) ?? (level < .public) {
				narrowest = (level, cause)
			}
		}
		return ParameterAccess(level: narrowest?.level ?? .public, cause: narrowest?.cause)
	}

	/// The types that `types` name which no declaration SafeDI reads declares – no entry, no plain declaration a mention
	/// in `mentioningModule` resolves to, and no recorded type enclosing them – and that counts as `public` therefore,
	/// with the unread types that the entries and plain declarations they name are declared in extensions of, and those of
	/// the type enclosing an extension-based entry they name, which caps it, each once, ordered by spelling, without
	/// generic arguments. A standard type – Swift's, Foundation's, Dispatch's or SafeDI's –
	/// is never listed, nor a spelling SafeDI cannot read, which counts as `internal`. The code SafeDI generates in a
	/// module that does not read every first-party module names these types in a comment: a `package` type of a module
	/// that does not run SafeDI is one of them, and fails to compile at a `public` declaration.
	public func unreadTypes(namedBy types: [TypeDescription], mentionedFrom mentioningModule: MentioningModule) -> [TypeDescription] {
		var unreadTypes = Set<TypeDescription>()
		var typesToVisit = types.flatMap(Self.mentionedTypes(in:))
		while let mentionedType = typesToVisit.popLast() {
			guard let type = mentionedType.withoutGenericArguments, !Self.isAllowlisted(type) else { continue }
			// The type enclosing an extension-based entry, when SafeDI reads its declaration exactly, caps the entry, and
			// SafeDI may count it `public` unread: an entry of a type it reads no declaration of, or a plain declaration
			// in an extension of one. The enclosing type has one component fewer, so the walk ends.
			let mentionedKind = entryKind(of: mentionedType, mentionedFrom: mentioningModule)
			if case let .extensionBased(_, _, enclosingType?) = mentionedKind {
				typesToVisit.append(enclosingType.type)
			}
			// An entry is read, as is the plain declaration of the type an extension-based entry declares, but the type
			// either one is declared in an extension of may not be. An entry the mention cannot name is not what it names.
			let unreadExtendedType = [mentionedType, type]
				.filter { entryKind(of: $0, mentionedFrom: mentioningModule) != nil }
				.compactMap { unreadExtendedTypesByEntry[$0] }
				.first
			if let extendedType = unreadExtendedType, !Self.isAllowlisted(extendedType) {
				unreadTypes.insert(extendedType)
			}
			let candidates = plainTypeDeclarations.candidates(named: type, mentionedFrom: mentioningModule)
			if !candidates.isEmpty {
				for extendedType in candidates.compactMap(\.extendedType) where isUnread(extendedType, mentionedFrom: mentioningModule) && !Self.isAllowlisted(extendedType) {
					unreadTypes.insert(extendedType)
				}
			} else if mentionedKind == nil, isUnread(type, mentionedFrom: mentioningModule) {
				unreadTypes.insert(type)
			}
		}
		return unreadTypes.sorted()
	}

	/// The entries whose proving members, read from `admittedModules` for a type with no entry and from every module
	/// for an entry, mention a type `type` names, and, for each such member of an entry that is not exact, the entries
	/// that mention that entry's type, transitively: what a type's proof depends on.
	public func declarationsProving(typesNamedBy type: TypeDescription, admittedModules: Set<String?>) -> Set<TypeDescription> {
		var proving = Set<TypeDescription>()
		var typesToVisit = Self.mentionedTypes(in: type)
		var visitedTypes = Set<TypeDescription>()
		// Only an error about a seam whose callers compute it otherwise reads this, so every mention is collected again
		// here rather than kept by every proof.
		let mentions = Self.mentions(in: instantiables, entries: entries, reach: reach, ofTypesWhere: { _ in true })
		while let visitedType = typesToVisit.popLast() {
			guard visitedTypes.insert(visitedType).inserted else { continue }
			let isEntry = kinds[visitedType] != nil
			for mention in mentions[visitedType] ?? [] where isEntry || admittedModules.contains(mention.moduleName) {
				proving.insert(mention.carrier)
				if let carrierKind = kinds[mention.carrier], carrierKind.exactProof == nil {
					typesToVisit.append(mention.carrier)
				}
			}
		}
		return proving
	}

	// MARK: Internal

	/// The types `type` names, in the order the compiler meets them, each a type the compiler checks against a
	/// member's access: a type, its generic arguments and those of the types enclosing it, and the types inside every
	/// optional, collection, tuple, closure, metatype, attribute, existential and composition. `Void` names nothing; a
	/// description the parser could not read is named as written.
	public static func mentionedTypes(in type: TypeDescription) -> [TypeDescription] {
		var mentioned = [TypeDescription]()
		var typesToVisit = [type]
		while let visited = typesToVisit.popLast() {
			var children = [TypeDescription]()
			switch visited {
			case .void:
				break
			case let .simple(_, generics):
				mentioned.append(visited)
				children = generics
			case let .nested(_, parentType, generics):
				mentioned.append(visited)
				children = parentType.genericArgumentsOfThisAndEnclosingTypes + generics
			case .unknown:
				mentioned.append(visited)
			case let .composition(types):
				children = Array(types)
			case let .optional(wrapped),
			     let .implicitlyUnwrappedOptional(wrapped),
			     let .some(wrapped),
			     let .any(wrapped),
			     let .metatype(wrapped, _),
			     let .attributed(wrapped, _, _),
			     let .array(wrapped),
			     let .variadic(wrapped):
				children = [wrapped]
			case let .dictionary(key, value):
				children = [key, value]
			case let .tuple(elements):
				children = elements.map(\.typeDescription)
			case let .closure(arguments, _, _, thrownType, returnType):
				children = arguments + (thrownType.map { [$0] } ?? []) + [returnType]
			}
			typesToVisit.append(contentsOf: children.reversed())
		}
		return mentioned
	}

	// MARK: Private

	private let instantiables: [TypeDescription: Instantiable]
	private let entries: [TypeDescription: Instantiable]
	private let plainTypeDeclarations: PlainTypeDeclarations
	private let kinds: [TypeDescription: EntryKind]
	/// The type each entry inside an extension, or extension-based entry, is bounded by that no declaration SafeDI reads
	/// declares, by the entry's type.
	private let unreadExtendedTypesByEntry: [TypeDescription: TypeDescription]
	/// The mentions of the types whose proofs mentions decide (`init`), by the type each mentions.
	private let mentions: [TypeDescription: [Mention]]
	/// The proof of each entry that is not exact, by its type: the least fixed point.
	private let raisedProofs: [TypeDescription: AccessLevel]
	private let reach: ModuleReach

	/// The kind of the entry of `type` that a mention in `mentioningModule` resolves to: `nil` when there is none, or when
	/// SafeDI knows that module cannot name it (`ModuleReach.cannotName(_:from:)`), as it drops a plain declaration, so the
	/// mention names another type of the name, or one SafeDI does not read.
	private func entryKind(of type: TypeDescription, mentionedFrom mentioningModule: MentioningModule) -> EntryKind? {
		guard let entry = entries[type], !reach.cannotName(entry, from: mentioningModule.moduleName) else { return nil }
		return kinds[type]
	}

	private enum EntryKind: Sendable {
		/// Outside every extension: exact at its spelled chain.
		case typeDeclaration(level: AccessLevel)
		/// An extension-based declaration of a type whose plain declaration bounds it: exact.
		case plainDeclaration(ResolvedPlainTypeDeclarations)
		/// Inside an extension of a type whose own exact entry of the same module, or whose plain declaration, bounds
		/// it – or, for a type SafeDI reads no declaration of, those of `extendedTypeEnclosingType`, the nearest type
		/// enclosing it: exact.
		case exactInExtension(extendedType: TypeDescription, ownLevel: AccessLevel, extendedTypeProof: AccessLevel, extendedTypeIsPlain: Bool, extendedTypeEnclosingType: TypeDescription? = nil)
		/// Inside an extension that bounds it at `start`.
		case inExtension(extendedType: TypeDescription?, extension: AccessDeclaration, start: AccessLevel)
		/// An extension-based declaration – a `mockOnly` one when `isMockOnly` – of a type SafeDI reads no exact
		/// declaration of, on an extension that spells `extensionLevel` (`nil` when it spells none). Swift requires the type's own level to reach the extension's, and
		/// `enclosingType`, the type directly enclosing it when SafeDI reads that type's declaration exactly, caps it: so
		/// the entry is bounded at the spelled level capped by `enclosingType`'s proof, exact when the spelled level
		/// reaches that proof, and at `internal` without both.
		case extensionBased(extensionLevel: AccessLevel?, isMockOnly: Bool, enclosingType: ExactEnclosingType?)

		var exactProof: AccessLevel? {
			switch self {
			case let .typeDeclaration(level):
				level
			case let .plainDeclaration(resolved):
				resolved.level
			case let .exactInExtension(_, ownLevel, extendedTypeProof, _, _):
				ownLevel.capped(by: extendedTypeProof)
			case let .extensionBased(extensionLevel, _, enclosingType):
				if let extensionLevel, let enclosingType, extensionLevel >= enclosingType.proof {
					enclosingType.proof
				} else {
					nil
				}
			case .inExtension:
				nil
			}
		}

		/// The level the fixed point starts an entry that is not exact at, which mentions of its type raise; `nil` for an
		/// exact entry, whose proof is its `exactProof` and which no mention raises.
		var raisedStart: AccessLevel? {
			switch self {
			case .typeDeclaration, .plainDeclaration, .exactInExtension:
				nil
			case let .inExtension(_, _, start):
				start
			case let .extensionBased(extensionLevel, _, enclosingType):
				if let extensionLevel, let enclosingType {
					extensionLevel >= enclosingType.proof ? nil : extensionLevel.capped(by: enclosingType.proof)
				} else {
					.internal
				}
			}
		}

		/// Whether the entry's access is its type's plain declaration's.
		var isPlainDeclaration: Bool {
			switch self {
			case .plainDeclaration:
				true
			case .typeDeclaration, .exactInExtension, .inExtension, .extensionBased:
				false
			}
		}
	}

	/// The type directly enclosing an extension-based declaration's type, whose declaration SafeDI reads exactly, with
	/// its proof.
	private struct ExactEnclosingType: Sendable {
		/// The declaration that proves the enclosing type.
		enum Declaration: Sendable {
			/// Its own `@Instantiable` declaration of the same module.
			case entry
			/// Its plain declarations, as the extension's module names them.
			case plainDeclarations(ResolvedPlainTypeDeclarations)
		}

		let type: TypeDescription
		let proof: AccessLevel
		let declaration: Declaration
	}

	private struct Mention: Sendable {
		let carrier: TypeDescription
		let member: MemberKind
		let argumentLabels: [String]
		/// The member's own level, before its carrier's proof caps it.
		let ownLevel: AccessLevel
		let moduleName: String?
		let location: Dependency.DeclarationLocation?
	}

	private struct MemberKey: Hashable {
		let carrier: TypeDescription
		let member: MemberKind
		let location: Dependency.DeclarationLocation?
	}

	/// A mention found in a pass over the map in its own order, with what puts it in the order a pass in key order
	/// would record it in: the index of the entry it is recorded on, and its position among that entry's mentions.
	private struct FoundMention {
		let mentionedType: TypeDescription
		let mention: Mention
		let memberKey: MemberKey
		let index: Dictionary<TypeDescription, Instantiable>.Index
		let position: Int
	}

	/// The proof of `type`: an exact entry's exact proof, the fixed point's for one that is not exact, and `internal` for a
	/// type with no entry, which only a spelling SafeDI cannot read asks for.
	private static func proof(of type: TypeDescription, kinds: [TypeDescription: EntryKind], raisedProofs: [TypeDescription: AccessLevel]) -> AccessLevel {
		kinds[type]?.exactProof ?? raisedProofs[type] ?? .internal
	}

	private func proof(of type: TypeDescription) -> AccessLevel {
		Self.proof(of: type, kinds: kinds, raisedProofs: raisedProofs)
	}

	/// The mentions of the types `isCollected` admits, from every member of every entry of the map, under each key it is
	/// recorded on – a `mockOnly` merge carries its mock under the key it merges into – each member read once, under the
	/// first key in key order that carries it, and each type's mentions in that order. A member names an entry of the type
	/// it mentions only where its module may name that entry. The map is read in its own order and only the mentions
	/// found are put in key order, so a proof whose mentions decide nothing sorts nothing.
	private static func mentions(
		in instantiables: [TypeDescription: Instantiable],
		entries: [TypeDescription: Instantiable],
		reach: ModuleReach,
		ofTypesWhere isCollected: (TypeDescription) -> Bool,
	) -> [TypeDescription: [Mention]] {
		var found = [FoundMention]()
		for index in instantiables.indices {
			let carrier = instantiables[index].value
			let dependencyLabels = Set(carrier.dependencies.map(\.property.label))
			var position = 0
			for member in provingMembers(of: carrier) {
				let memberKey = MemberKey(carrier: carrier.concreteInstantiable, member: member.kind, location: member.location)
				for argument in member.initializer.arguments where dependencyLabels.contains(argument.innerLabel) {
					for mentionedType in mentionedTypes(in: argument.typeDescription) where isCollected(mentionedType) && (entries[mentionedType].map { !reach.cannotName($0, from: member.moduleName) } ?? true) {
						found.append(FoundMention(
							mentionedType: mentionedType,
							mention: Mention(
								carrier: carrier.concreteInstantiable,
								member: member.kind,
								argumentLabels: member.initializer.arguments.map(\.label),
								ownLevel: member.ownLevel,
								moduleName: member.moduleName,
								location: member.location,
							),
							memberKey: memberKey,
							index: index,
							position: position,
						))
						position += 1
					}
				}
			}
		}
		guard !found.isEmpty else { return [:] }
		// A member is read under the first key in key order that carries it, which may be a key whose declaration mentions
		// nothing collected: a member's mentions follow the dependencies of the declaration a key holds.
		let foundMemberKeys = Set(found.map(\.memberKey))
		let foundCarriers = Set(foundMemberKeys.map(\.carrier))
		var firstIndexByMemberKey = [MemberKey: Dictionary<TypeDescription, Instantiable>.Index]()
		for index in instantiables.indices where foundCarriers.contains(instantiables[index].value.concreteInstantiable) {
			for member in provingMembers(of: instantiables[index].value) {
				let memberKey = MemberKey(carrier: instantiables[index].value.concreteInstantiable, member: member.kind, location: member.location)
				let isFirst = foundMemberKeys.contains(memberKey) && (firstIndexByMemberKey[memberKey].map { instantiables[index].key < instantiables[$0].key } ?? true)
				if isFirst {
					firstIndexByMemberKey[memberKey] = index
				}
			}
		}
		var mentions = [TypeDescription: [Mention]]()
		let kept = found
			.filter { firstIndexByMemberKey[$0.memberKey] == $0.index }
			.sorted { left, right in
				left.index == right.index ? left.position < right.position : instantiables[left.index].key < instantiables[right.index].key
			}
		for foundMention in kept {
			mentions[foundMention.mentionedType, default: []].append(foundMention.mention)
		}
		return mentions
	}

	private struct ProvingMember {
		let kind: MemberKind
		let initializer: Initializer
		let ownLevel: AccessLevel
		let moduleName: String?
		let location: Dependency.DeclarationLocation?
	}

	/// The two members of `instantiable` that prove: its construction initializer or `instantiate(…)` method, and its
	/// hand-written mock method, each without generic parameters, each at its own level.
	private static func provingMembers(of instantiable: Instantiable) -> [ProvingMember] {
		var members = [ProvingMember]()
		if let initializer = instantiable.initializer, !initializer.hasGenericParameter {
			members.append(ProvingMember(
				kind: instantiable.declarationType.isExtension ? .instantiateMethod : .initializer,
				initializer: initializer,
				ownLevel: AccessLevel.normalized(AccessLevel.ownLevel(of: initializer.access, declaredIn: instantiable.access)),
				moduleName: instantiable.moduleName,
				location: initializer.access.declarationStartLocation ?? instantiable.declarationLocation,
			))
		}
		if let mockInitializer = instantiable.mockInitializer, !mockInitializer.hasGenericParameter {
			members.append(ProvingMember(
				kind: .mockMethod(name: instantiable.customMockName ?? InstantiableVisitor.mockMethodName),
				initializer: mockInitializer,
				ownLevel: AccessLevel.normalized(AccessLevel.ownLevel(of: mockInitializer.access, declaredIn: instantiable.mockDeclarationAccess ?? instantiable.access)),
				moduleName: instantiable.mockDeclarationModuleName,
				location: mockInitializer.access.declarationStartLocation ?? instantiable.mockDeclarationLocation,
			))
		}
		return members
	}

	/// The level an extension bounds a declaration inside it at: its spelled level when it spells one and extends a type
	/// declared at the top level, which the compiler then requires the type to reach, and `internal` otherwise.
	private static func extensionBound(_ extensionAccess: AccessDeclaration, extendedType: TypeDescription) -> AccessLevel {
		extensionAccess.spellsAccessModifier && extendedType.popNested == nil
			? AccessLevel.normalized(extensionAccess.level.asDefaultOfExtensionMembers)
			: .internal
	}

	/// The level an extension spells, as a generated declaration can take it, or `nil` when it spells none.
	private static func spelledLevel(of extensionAccess: AccessDeclaration) -> AccessLevel? {
		extensionAccess.spellsAccessModifier ? AccessLevel.normalized(extensionAccess.level.asDefaultOfExtensionMembers) : nil
	}

	/// Whether two declarations are in one module: both name it, or both are in the run's own files.
	private static func isInSameModule(_ left: Instantiable, _ right: Instantiable, isOwnFile: (@Sendable (String) -> Bool)?) -> Bool {
		if let leftModuleName = left.moduleName, let rightModuleName = right.moduleName {
			leftModuleName == rightModuleName
		} else {
			// Without both names, only the run's own files are known to be one module's; a computation of another
			// module's seam, which passes no `isOwnFile`, has none.
			[left.sourceFilePath, right.sourceFilePath].allSatisfy { filePath in filePath.flatMap { isOwnFile?($0) } == true }
		}
	}

	/// The names of the standard types every module can name: Swift's, Foundation's and Dispatch's, and SafeDI's
	/// wrappers. Such a type, like any other no declaration SafeDI reads declares, counts as `public`; the list only
	/// keeps the comment that names such types (`unreadTypes(namedBy:mentionedFrom:)`) from naming these on nearly every
	/// generated `public` declaration. A module's own declaration of one of these names is what a mention names, and is
	/// read as any plain declaration is.
	private static let allowlistedNames = WellKnownTypeNames.swift.union(WellKnownTypeNames.foundation).union(WellKnownTypeNames.safeDI)

	/// Whether `type`, spelled without generic arguments, is one of the standard types `allowlistedNames` names, spelled
	/// alone or qualified by its module's name, or the `Builder` a SafeDI wrapper declares (`Instantiator.Builder`), which
	/// the same comment would otherwise name. A SafeDI wrapper qualified by its module's name is read as the wrapper alone
	/// (`TypeDescription.member(named:of:generics:)`).
	private static func isAllowlisted(_ type: TypeDescription) -> Bool {
		switch type {
		case let .simple(name, _):
			allowlistedNames.contains(name)
		case let .nested("Builder", .simple(wrapperName, []), _) where WellKnownTypeNames.safeDIWrappersDeclaringBuilder.contains(wrapperName):
			true
		case let .nested(name, .simple(moduleName, []), _):
			(moduleName == "Swift" || moduleName == "Foundation" || moduleName == "Dispatch") && allowlistedNames.contains(name)
		case .any, .array, .attributed, .closure, .composition, .dictionary, .implicitlyUnwrappedOptional, .metatype, .nested, .optional, .some, .tuple, .unknown, .variadic, .void:
			false
		}
	}

	/// Whether no declaration SafeDI reads declares `type`, as a mention in `mentioningModule` names it, nor a type that
	/// encloses it: no entry, and no plain declaration of either.
	private func isUnread(_ type: TypeDescription, mentionedFrom mentioningModule: MentioningModule) -> Bool {
		var remainingType: TypeDescription? = type.withoutGenericArguments
		while let checkedType = remainingType {
			guard entryKind(of: checkedType, mentionedFrom: mentioningModule) == nil, plainTypeDeclarations.candidates(named: checkedType, mentionedFrom: mentioningModule).isEmpty else { return false }
			remainingType = checkedType.popNested
		}
		return entryKind(of: type, mentionedFrom: mentioningModule) == nil
	}

	/// How `type`, a type a parameter names, is proven, or `nil` for a type no declaration SafeDI reads declares, nor a
	/// type enclosing it, which is `public`.
	private func cause(of type: TypeDescription, mentionedFrom mentioningModule: MentioningModule, admittedModules: Set<String?>) -> Cause? {
		if let kind = entryKind(of: type, mentionedFrom: mentioningModule) {
			let level = proof(of: type)
			switch kind {
			case .typeDeclaration:
				return .ownDeclaration(type: type, level: level)
			case let .plainDeclaration(resolved):
				return resolved.cause(mentionedFrom: mentioningModule, isOwnFile: plainTypeDeclarations.isOwnFile)
			case let .exactInExtension(extendedType, ownLevel, extendedTypeProof, extendedTypeIsPlain, extendedTypeEnclosingType):
				return .declarationInExtensionOfRecordedType(
					type: type,
					ownLevel: ownLevel,
					extendedType: extendedType,
					extendedTypeLevel: extendedTypeProof,
					spellsOwnLevel: entries[type]?.access.spellsAccessModifier ?? false,
					extendedTypeIsPlain: extendedTypeIsPlain,
					extendedTypeEnclosingType: extendedTypeEnclosingType,
				)
			case let .inExtension(extendedType, extensionAccess, _):
				return .declarationInExtension(
					type: type,
					level: level,
					extendedType: extendedType,
					extensionLevel: Self.spelledLevel(of: extensionAccess),
					isExtensionBased: false,
					enclosingTypeLevel: nil,
					raisingProvers: shallowProvers(of: type, atLevel: level),
					isMockOnly: false,
				)
			case let .extensionBased(extensionLevel, isMockOnly, enclosingType):
				if let enclosingType, kind.exactProof != nil {
					// The extension spells at least the enclosing type's level, which is therefore the type's own. When it
					// spells exactly that level, widening the enclosing type, which `.enclosedBy`'s remedy names, leaves the
					// type at the extension's level, which a second error then names (`SeamAccessExplanation.causeRemedies`).
					let enclosingTypeCause: Cause? = switch enclosingType.declaration {
					case .entry:
						cause(of: enclosingType.type, mentionedFrom: mentioningModule, admittedModules: admittedModules)
					case let .plainDeclarations(resolved):
						resolved.cause(mentionedFrom: mentioningModule, isOwnFile: plainTypeDeclarations.isOwnFile)
					}
					return enclosingTypeCause.map { .enclosedBy(type: type, enclosingType: enclosingType.type, cause: $0) }
				} else {
					return .declarationInExtension(
						type: type,
						level: level,
						extendedType: type,
						extensionLevel: extensionLevel,
						isExtensionBased: true,
						enclosingTypeLevel: enclosingType?.proof,
						raisingProvers: shallowProvers(of: type, atLevel: level),
						isMockOnly: isMockOnly,
					)
				}
			}
		}
		if case .unknown = type {
			// A spelling SafeDI cannot read could name any type: it counts as `internal`, raised by mentions.
			return mentionedCause(of: type, mentionedFrom: mentioningModule, admittedModules: admittedModules)
		}
		if let cause = cause(among: plainTypeDeclarations.candidates(named: type, mentionedFrom: mentioningModule), mentionedFrom: mentioningModule, admittedModules: admittedModules) {
			return cause
		}
		// A type nested in a type SafeDI reads, which it reads no declaration of, is capped by the nearest such type.
		var enclosingType = type.withoutGenericArguments?.popNested
		while let prefix = enclosingType {
			if entryKind(of: prefix, mentionedFrom: mentioningModule) != nil || !plainTypeDeclarations.candidates(named: prefix, mentionedFrom: mentioningModule).isEmpty {
				return cause(of: prefix, mentionedFrom: mentioningModule, admittedModules: admittedModules).map { .enclosedBy(type: type, enclosingType: prefix, cause: $0) }
			}
			enclosingType = prefix.popNested
		}
		// No declaration SafeDI reads declares the type: only a `public` declaration can be named from the modules it
		// does not read.
		return nil
	}

	/// How a type is proven by `candidates`, its plain declarations a mention resolves to: the narrowest of them, each at
	/// its own level, capped by the proof of the type an extension it is in extends. `nil` when there is no candidate.
	private func cause(among candidates: [PlainTypeDeclaration], mentionedFrom mentioningModule: MentioningModule, admittedModules: Set<String?>) -> Cause? {
		var narrowest: (level: AccessLevel, cause: Cause)?
		var uncappedDeclarations = [PlainTypeDeclaration]()
		var uncappedLevel: AccessLevel?
		for candidate in candidates {
			let ownLevel = AccessLevel.normalized(candidate.levelBeforeExtendedTypeCap)
			let extendedTypeCap = candidate.extendedType.flatMap { extendedType in
				cause(of: extendedType, mentionedFrom: .plainDeclaration(candidate), admittedModules: admittedModules).map { (extendedType: extendedType, cause: $0) }
			}
			if let extendedTypeCap, extendedTypeCap.cause.level < ownLevel {
				let candidateCause: Cause = switch extendedTypeCap.cause {
				case let .plainDeclaration(_, _, declarations, _):
					.declarationInExtensionOfRecordedType(type: candidate.typeDescription, ownLevel: ownLevel, extendedType: extendedTypeCap.extendedType, extendedTypeLevel: extendedTypeCap.cause.level, spellsOwnLevel: candidate.access.spellsAccessModifier, extendedTypeIsPlain: true, extendedTypeDeclarations: declarations)
				case .ownDeclaration:
					.declarationInExtensionOfRecordedType(type: candidate.typeDescription, ownLevel: ownLevel, extendedType: extendedTypeCap.extendedType, extendedTypeLevel: extendedTypeCap.cause.level, spellsOwnLevel: candidate.access.spellsAccessModifier, extendedTypeIsPlain: false)
				case .declarationInExtensionOfRecordedType, .declarationInExtension, .signatures, .unproven, .enclosedBy:
					// The extended type is proven otherwise than by its own declaration, which that proof explains.
					.enclosedBy(type: candidate.typeDescription, enclosingType: extendedTypeCap.extendedType, cause: extendedTypeCap.cause)
				}
				if narrowest.map({ candidateCause.level < $0.level }) ?? true {
					narrowest = (candidateCause.level, candidateCause)
				}
			} else {
				uncappedDeclarations.append(candidate)
				uncappedLevel = min(uncappedLevel ?? ownLevel, ownLevel)
			}
		}
		if let uncappedLevel, narrowest.map({ uncappedLevel < $0.level }) ?? true, let first = uncappedDeclarations.first {
			narrowest = (uncappedLevel, ResolvedPlainTypeDeclarations(type: first.typeDescription, level: uncappedLevel, declarations: uncappedDeclarations).cause(mentionedFrom: mentioningModule, isOwnFile: plainTypeDeclarations.isOwnFile))
		}
		return narrowest?.cause
	}

	/// How the admitted mentions prove `type`, whose spelling SafeDI cannot read: at the widest level of a mention,
	/// starting at `internal`.
	private func mentionedCause(of type: TypeDescription, mentionedFrom mentioningModule: MentioningModule, admittedModules: Set<String?>) -> Cause {
		let admittedMentions = (mentions[type] ?? []).filter { admittedModules.contains($0.moduleName) }
		guard let level = admittedMentions.map({ $0.ownLevel.capped(by: proof(of: $0.carrier)) }).max() else {
			return .unproven(type: type)
		}
		return .signatures(type: type, level: level, provers: provers(of: type, atLevel: level, admittedModules: admittedModules), mentioningModuleName: mentioningModule.moduleName)
	}

	/// The members that prove `type` at `level`, in source order, each with why it proves less than its own level;
	/// from every module when `admittedModules` is `nil`.
	private func provers(of type: TypeDescription, atLevel level: AccessLevel, admittedModules: Set<String?>?) -> [Prover] {
		var seen = Set<MemberKey>()
		return (mentions[type] ?? [])
			.filter { mention in admittedModules.map { $0.contains(mention.moduleName) } ?? true }
			.filter { $0.ownLevel.capped(by: proof(of: $0.carrier)) == level }
			.filter { seen.insert(MemberKey(carrier: $0.carrier, member: $0.member, location: $0.location)).inserted }
			.sorted { left, right in
				left.location == right.location
					? left.carrier < right.carrier
					: Dependency.DeclarationLocation.precedesInSourceOrder(left.location, right.location)
			}
			.map { mention in
				let carrierProof = proof(of: mention.carrier)
				return Prover(
					carrier: mention.carrier,
					member: mention.member,
					argumentLabels: mention.argumentLabels,
					level: level,
					location: mention.location,
					// The carrier's own proof, when it caps the member: guarded against a cycle of carriers by the
					// member being narrower than its own level only where its carrier's proof is.
					cap: mention.ownLevel > carrierProof ? carrierCause(mention.carrier) : nil,
				)
			}
	}

	/// Why the entry of `carrier` is proven at its level, for a member it caps.
	private func carrierCause(_ carrier: TypeDescription) -> Cause? {
		guard let kind = kinds[carrier] else { return nil }
		let level = proof(of: carrier)
		switch kind {
		case .typeDeclaration:
			return .ownDeclaration(type: carrier, level: level)
		case let .plainDeclaration(resolved):
			// A carrier's cap names the modules: no seam's module is at hand to tell them apart from.
			return .plainDeclaration(type: resolved.type, level: resolved.level, declarations: resolved.declarations, namesModules: true)
		case let .exactInExtension(extendedType, ownLevel, extendedTypeProof, extendedTypeIsPlain, extendedTypeEnclosingType):
			return .declarationInExtensionOfRecordedType(type: carrier, ownLevel: ownLevel, extendedType: extendedType, extendedTypeLevel: extendedTypeProof, spellsOwnLevel: entries[carrier]?.access.spellsAccessModifier ?? false, extendedTypeIsPlain: extendedTypeIsPlain, extendedTypeEnclosingType: extendedTypeEnclosingType)
		case let .inExtension(extendedType, extensionAccess, _):
			return .declarationInExtension(type: carrier, level: level, extendedType: extendedType, extensionLevel: Self.spelledLevel(of: extensionAccess), isExtensionBased: false, enclosingTypeLevel: nil, raisingProvers: shallowProvers(of: carrier, atLevel: level), isMockOnly: false)
		case let .extensionBased(extensionLevel, isMockOnly, enclosingType):
			if let enclosingType, kind.exactProof != nil {
				// The extension spells at least the enclosing type's level, which is therefore the carrier's own.
				let enclosingTypeCause: Cause? = switch enclosingType.declaration {
				case .entry:
					carrierCause(enclosingType.type)
				case let .plainDeclarations(resolved):
					.plainDeclaration(type: resolved.type, level: resolved.level, declarations: resolved.declarations, namesModules: true)
				}
				return enclosingTypeCause.map { .enclosedBy(type: carrier, enclosingType: enclosingType.type, cause: $0) }
			} else {
				return .declarationInExtension(type: carrier, level: level, extendedType: carrier, extensionLevel: extensionLevel, isExtensionBased: true, enclosingTypeLevel: enclosingType?.proof, raisingProvers: shallowProvers(of: carrier, atLevel: level), isMockOnly: isMockOnly)
			}
		}
	}

	/// The members that raise `type` to `level`, without their own caps: a diagnostic names them, not why they are
	/// capped in turn.
	private func shallowProvers(of type: TypeDescription, atLevel level: AccessLevel) -> [Prover] {
		guard level > (kinds[type]?.raisedStart ?? .internal) else { return [] }
		var seen = Set<MemberKey>()
		return (mentions[type] ?? [])
			.filter { $0.ownLevel.capped(by: proof(of: $0.carrier)) == level }
			.filter { seen.insert(MemberKey(carrier: $0.carrier, member: $0.member, location: $0.location)).inserted }
			.sorted { left, right in
				left.location == right.location
					? left.carrier < right.carrier
					: Dependency.DeclarationLocation.precedesInSourceOrder(left.location, right.location)
			}
			.map { Prover(carrier: $0.carrier, member: $0.member, argumentLabels: $0.argumentLabels, level: level, location: $0.location, cap: nil) }
	}
}

extension TypeAccessProof.Cause {
	/// The level the cause proves.
	public var level: AccessLevel {
		switch self {
		case let .ownDeclaration(_, level),
		     let .plainDeclaration(_, level, _, _),
		     let .declarationInExtension(_, level, _, _, _, _, _, _),
		     let .signatures(_, level, _, _):
			level
		case let .declarationInExtensionOfRecordedType(_, ownLevel, _, extendedTypeLevel, _, _, _, _):
			ownLevel.capped(by: extendedTypeLevel)
		case .unproven:
			.internal
		case let .enclosedBy(_, _, cause):
			cause.level
		}
	}
}

// MARK: - TypeAccessProof.NestedTypeQualifier

extension TypeAccessProof {
	/// Qualifies each type a member of a declaration spells by the nested type's own name as Swift resolves the type's
	/// outermost name there, so that code outside the declaration names the same type: member lookup comes before the
	/// enclosing scopes, so a type nested in the declaration's type that SafeDI reads a declaration of wins, then one
	/// nested in the type enclosing it, and so on outward. Written in `Outer.Child`, `Theme` is `Outer.Child.Theme` when
	/// SafeDI reads that declaration, else `Outer.Theme` when it reads that one. A member of an extension is written at
	/// file scope, where only the extended type's members come before the top level. A name SafeDI reads no nested
	/// declaration of – a top-level type, a module's name, a name already qualified from the outermost, or a type the
	/// declaration's type inherits from a superclass or a protocol – is kept as written, as is every name after the
	/// outermost. Normalization qualifies every type the declarations spell with it
	/// (`normalizingInstantiableTypes(of:plainTypeDeclarations:)`), so the code SafeDI generates outside a declaration,
	/// and the access the proof reads, name the type the declaration names.
	///
	/// It is a class so that each closure its qualification passes down a type holds one reference to it: as a struct,
	/// every call copied its sets and dictionaries into the closure, retaining each and releasing it again, once per type
	/// a declaration spells.
	public final class NestedTypeQualifier: Sendable {
		/// A qualifier over the declarations of one run, before normalization: `instantiables`, unnormalized, and
		/// `plainTypeDeclarations`, each with the module that declares it.
		///
		/// A declaration SafeDI knows no module of is read as being in the module of the declaration that mentions it:
		/// normalization runs before the run knows its own files, and such a declaration is in one of them, or in a
		/// directory a configuration adds. A declaration of a module the mentioning module cannot name (`reach`) qualifies
		/// nothing there.
		public init(instantiables: [Instantiable], plainTypeDeclarations: [PlainTypeDeclaration], reach: ModuleReach) {
			let instantiableTypes = Set(instantiables.flatMap(\.instantiableTypes))
			self.instantiableTypes = instantiableTypes
			let plainTypeDeclarations = PlainTypeDeclarations(
				plainTypeDeclarations,
				entryTypes: Set(instantiables.map(\.concreteInstantiable)),
				moduleNames: Set(instantiables.compactMap(\.moduleName)),
				isOwnFile: { _ in true },
				reach: reach,
			)
			self.plainTypeDeclarations = plainTypeDeclarations
			var namesOfNestedInstantiableTypes = Set<String>()
			// An instantiable type is not spelled with `any`: a declaration's type is a name, and each
			// `fulfillingAdditionalTypes:` entry is read through `asInstantiatedType`, which drops `any` from every type but
			// the generic of a SafeDI wrapper the entry names (`Instantiator<any P>.self`), a wrapper listed as a type the
			// declaration fulfills, which SafeDI does not support.
			for case let .nested(name, _, _) in instantiableTypes {
				namesOfNestedInstantiableTypes.insert(name)
			}
			self.namesOfNestedInstantiableTypes = namesOfNestedInstantiableTypes
			namesOfNestedTypes = plainTypeDeclarations.namesOfNestedDeclarations
				.union(namesOfNestedInstantiableTypes.map(\.spelledWithoutBackticks))
		}

		/// `type`, which a member of `enclosingType` spells, with the type it instantiates qualified among the instantiable
		/// types as `TypeDescription.qualifyingInstantiatedType(within:amongInstantiableTypes:searchingTypesEnclosingIt:namesOfNestedInstantiableTypes:)`
		/// qualifies it, or `nil` when that keeps the name as written.
		/// - Parameter searchingTypesEnclosingIt: Whether the member is written inside the types enclosing `enclosingType`,
		///   rather than in an extension at file scope.
		public func qualifyingInstantiatedType(
			in type: TypeDescription,
			writtenWithin enclosingType: TypeDescription,
			searchingTypesEnclosingIt: Bool,
		) -> TypeDescription? {
			type.qualifyingInstantiatedType(
				within: enclosingType,
				amongInstantiableTypes: instantiableTypes,
				searchingTypesEnclosingIt: searchingTypesEnclosingIt,
				namesOfNestedInstantiableTypes: namesOfNestedInstantiableTypes,
			)
		}

		/// `type`, which a member of `enclosingType` spells, with each type it names qualified as Swift resolves the type's
		/// outermost name there, or `nil` when it qualifies none of them.
		/// - Parameters:
		///   - searchingTypesEnclosingIt: Whether the member is written inside the types enclosing `enclosingType`, as a
		///     member of a type declared inside them is, rather than in an extension at file scope.
		///   - mentioningModule: The module of the declaration the member belongs to, in which the name resolves.
		public func qualifyingNestedTypes(
			in type: TypeDescription,
			writtenWithin enclosingType: TypeDescription,
			searchingTypesEnclosingIt: Bool,
			mentionedFrom mentioningModule: MentioningModule,
		) -> TypeDescription? {
			// Every option nests the name in `enclosingType` or a type enclosing it, so it names a nested declaration of the
			// name, unless the outermost of those types has a module's name: a mention spelled with a module's name first
			// names that module's declarations, top-level ones too (`PlainTypeDeclarations.candidates`).
			let searchesEveryName = enclosingType.outermostTypeName.map(plainTypeDeclarations.moduleNames.contains) ?? false
			// Most types name nothing a nested declaration has the name of, and walking one to nest its names copies what
			// the closure below holds at every level, so such a type is found by a walk that builds and copies nothing.
			guard searchesEveryName || type.namesOutermostName(where: mayNameNestedType) else { return nil }
			return type.nestingOutermostNamesIfAny { name in
				guard searchesEveryName || mayNameNestedType(name) else { return nil }
				// The options run from the most qualified outward and end with the name as written, which is kept.
				let options = TypeDescription.nestedOptions(referencedType: .simple(name: name), within: enclosingType).dropLast()
				return (searchingTypesEnclosingIt ? options : options.prefix(1))
					.first { option in
						instantiableTypes.contains(option) || !plainTypeDeclarations.candidates(named: option, mentionedFrom: mentioningModule).isEmpty
					}?
					.popNested
			}
		}

		/// Whether `name` may be the name of a nested instantiable type or of a nested plain declaration a mention can find,
		/// which a declaration records without its backticks.
		private func mayNameNestedType(_ name: String) -> Bool {
			// A raw identifier holding a period cannot be told from the names around it in a declaration's key. Removing
			// backticks removes no period, so the name as written is searched for one.
			guard !name.utf8.contains(UInt8(ascii: ".")) else { return true }
			// Many runs read no nested type, and then no name is hashed.
			return !namesOfNestedTypes.isEmpty && namesOfNestedTypes.contains(name.spelledWithoutBackticks)
		}

		private let instantiableTypes: Set<TypeDescription>
		/// The name of each nested type among `instantiableTypes`, without the types enclosing it.
		private let namesOfNestedInstantiableTypes: Set<String>
		/// The name of each nested instantiable type and of each nested plain declaration, without the types enclosing it
		/// and without backticks.
		private let namesOfNestedTypes: Set<String>
		private let plainTypeDeclarations: PlainTypeDeclarations
	}
}

// MARK: - TypeAccessProof.ModuleReach

extension TypeAccessProof {
	/// Which declarations of other modules a mention in a module can name, which it cannot, and which SafeDI cannot tell. A
	/// mention can name a declaration of a module the run of `generate` for the mentioning module reads
	/// (`Generate.modulesRead(byRunOfModuleNamed:dependencyModuleNamesByModuleName:membership:)`) at a level that reaches
	/// it (`AccessLevel.required(toConstructFrom:declaredIn:isOwnFile:)`); the module whose view the declarations are reads
	/// every module of the view. It cannot name one too narrow for it – `internal`, or `package` in a package SafeDI knows
	/// differs – nor one of a module its run does not read when SafeDI knows that run reads every module it can import: the
	/// target graph lists each module's dependencies, direct or not. Otherwise SafeDI cannot tell: a `package` declaration
	/// across a package boundary SafeDI is not told of, or one of a module the run did not read, which a module of a run
	/// given module info files can still import (a module beneath one it lists). The proof and the names a module cannot
	/// name (`distinguishingTypesUnnameable`) both read a mention through this one rule
	/// (`PlainTypeDeclarations.meaning(of:mentionedFrom:)`), and each settles what SafeDI cannot tell its own safe way: the
	/// proof counts such a declaration, since it decides how public a generated parameter may be, and the rename reads it
	/// as one the mention may name, which keeps the name whole.
	public struct ModuleReach: Sendable {
		/// SafeDI is not told what each module reads, as `query needs` is not: a mention can name every declaration of
		/// `package` level or wider.
		public static let unknown = ModuleReach(viewerModuleName: nil, modulesReadByModuleName: nil, packageNameByModuleName: [:])

		/// - Parameters:
		///   - viewer: The module whose view of the declarations this is, which reads every module of the view.
		///   - instantiables: The declarations of the view, which name each module's package.
		///   - plainTypeDeclarations: The plain declarations of the view, which name each module's package too.
		///   - modulesReadByRunOfModule: The modules the run of `generate` for the named module reads, itself included.
		public init(
			viewer: ModuleIdentity,
			instantiables: some Sequence<Instantiable>,
			plainTypeDeclarations: [PlainTypeDeclaration],
			modulesReadByRunOfModule: (_ moduleName: String) -> ModulesRead,
		) {
			var packageNameByModuleName = [String: String?]()
			// Every declaration of one module records one package.
			for (moduleName, packageName) in instantiables.map({ ($0.moduleName, $0.packageName) }) + plainTypeDeclarations.map({ ($0.moduleName, $0.packageName) }) {
				if let moduleName {
					packageNameByModuleName[moduleName] = packageName
				}
			}
			if let viewerModuleName = viewer.moduleName {
				packageNameByModuleName[viewerModuleName] = viewer.packageName
			}
			var modulesReadByModuleName = [String: ModulesRead]()
			for moduleName in packageNameByModuleName.keys where moduleName != viewer.moduleName {
				modulesReadByModuleName[moduleName] = modulesReadByRunOfModule(moduleName)
			}
			self.init(viewerModuleName: viewer.moduleName, modulesReadByModuleName: modulesReadByModuleName, packageNameByModuleName: packageNameByModuleName)
		}

		private init(viewerModuleName: String?, modulesReadByModuleName: [String: ModulesRead]?, packageNameByModuleName: [String: String?]) {
			self.viewerModuleName = viewerModuleName
			self.modulesReadByModuleName = modulesReadByModuleName
			self.packageNameByModuleName = packageNameByModuleName
		}

		/// How a mention in the module named `mentioningModuleName`, or in a module whose name SafeDI does not know, reaches
		/// the declarations of a type's name in the module named `declaringModuleName`, the narrowest of which is at `level`.
		public func reach(ofDeclarationsIn declaringModuleName: String, at level: AccessLevel, from mentioningModuleName: String?) -> Reach {
			guard let modulesReadByModuleName,
			      let mentioningModuleName,
			      mentioningModuleName != declaringModuleName
			else { return .nameable }
			let mentioningModule = ModuleIdentity(moduleName: mentioningModuleName, packageName: packageNameByModuleName[mentioningModuleName] ?? nil)
			let declaringModule = ModuleIdentity(moduleName: declaringModuleName, packageName: packageNameByModuleName[declaringModuleName] ?? nil)
			let reachByLevel: Reach
			if level.satisfies(AccessLevel.required(toConstructFrom: mentioningModule, declaredIn: declaringModule, isOwnFile: false)) {
				reachByLevel = .nameable
			} else if level.satisfies(.package), mentioningModule.packageName == nil || declaringModule.packageName == nil {
				reachByLevel = .undetermined
			} else {
				return .unreachable
			}
			// The viewer reads every module of its view.
			guard mentioningModuleName != viewerModuleName,
			      let modulesRead = modulesReadByModuleName[mentioningModuleName],
			      !modulesRead.moduleNames.contains(declaringModuleName)
			else { return reachByLevel }
			return modulesRead.includesEveryModuleItCanImport ? .unreachable : .undetermined
		}

		/// Whether SafeDI knows that a mention in the module named `mentioningModuleName` cannot name `entry`, the
		/// `@Instantiable` declaration of the type the mention names, read as `PlainTypeDeclarations.meaning(of:mentionedFrom:)`
		/// reads a plain declaration: at the level its type has by itself, which is unknown, so `open`, for an extension's.
		func cannotName(_ entry: Instantiable, from mentioningModuleName: String?) -> Bool {
			guard let declaringModuleName = entry.moduleName else { return false }
			return reach(ofDeclarationsIn: declaringModuleName, at: AccessLevel.effective(ofTypeDeclaredBy: entry), from: mentioningModuleName) == .unreachable
		}

		/// How a mention reaches the declarations of a module.
		public enum Reach: Sendable {
			/// The mention can name them.
			case nameable
			/// SafeDI cannot tell whether the mention can name them: they are `package`, across a package boundary SafeDI is not
			/// told of, or the run of the mentioning module does not read their module, which the module may still import.
			case undetermined
			/// SafeDI knows the mention cannot name them: they are too narrow, or the mentioning module cannot import their
			/// module.
			case unreachable
		}

		/// The modules the run of `generate` for one module reads, and whether SafeDI knows the module can import no other.
		public struct ModulesRead: Sendable {
			public init(moduleNames: Set<String>, includesEveryModuleItCanImport: Bool) {
				self.moduleNames = moduleNames
				self.includesEveryModuleItCanImport = includesEveryModuleItCanImport
			}

			/// The modules the run reads, the module itself included.
			public let moduleNames: Set<String>
			/// Whether the module can import no module SafeDI reads but `moduleNames`: true under the target graph, which lists
			/// the module's dependencies, direct or not; false for a run given module info files, whose module can import a
			/// module beneath one it lists, and for a module SafeDI is told nothing of.
			public let includesEveryModuleItCanImport: Bool
		}

		private let viewerModuleName: String?
		/// The modules the run of each module other than the viewer reads, or `nil` when SafeDI is not told.
		private let modulesReadByModuleName: [String: ModulesRead]?
		private let packageNameByModuleName: [String: String?]
	}

	/// What a mention of a type's name in one module means, by the one rule the proof and `distinguishingTypesUnnameable`
	/// read (`PlainTypeDeclarations.meaning(of:mentionedFrom:)`): the declarations it can name, those SafeDI cannot tell it
	/// can, and, by omission, those SafeDI knows it cannot. Each reader settles what SafeDI cannot tell its own safe way.
	public struct MentionMeaning: Sendable {
		/// The declarations the mention may name, in the order of their files and within a file in source order: the
		/// module's own, or else the declarations `package` or wider of every module but those SafeDI knows it cannot name
		/// (`ModuleReach.Reach.unreachable`), and those of no known module. The proof counts each: a declaration it drops
		/// could make a generated parameter wider than the type it takes.
		public let declarations: [PlainTypeDeclaration]
		/// The modules whose declaration of the name the mention can name.
		public let moduleNames: Set<String>
		/// The modules whose declaration of the name SafeDI cannot tell whether the mention can name
		/// (`ModuleReach.Reach.undetermined`).
		public let undeterminedModuleNames: Set<String>
		/// Whether a declaration of the name is in a file SafeDI knows no module of, which the mention may name.
		public let mayMeanDeclarationOfUnknownModule: Bool

		/// The modules whose declaration of the name the mention may name, which the rename reads as named.
		public var moduleNamesItMayMean: Set<String> {
			moduleNames.union(undeterminedModuleNames)
		}

		/// Whether SafeDI records one module's declaration of the name that the mention can certainly name, and no other.
		public var isSingleKnownDeclaration: Bool {
			moduleNames.count == 1 && undeterminedModuleNames.isEmpty && !mayMeanDeclarationOfUnknownModule
		}

		/// Whether the mention can name a declaration of the module named `moduleName` and SafeDI records no other that it may name.
		func isOnlyDeclaration(inModuleNamed moduleName: String?) -> Bool {
			isSingleKnownDeclaration && moduleName.map(moduleNames.contains) == true
		}
	}
}

// MARK: - TypeAccessProof.MentionedDeclarations

extension TypeAccessProof {
	/// The type declarations of one run, plain and `@Instantiable`, and which of them a mention of a type's name in a module
	/// names, by the rule the proof reads a plain declaration by.
	public struct MentionedDeclarations: Sendable {
		/// - Parameters:
		///   - instantiables: The declarations of the run. An `@Instantiable` type declaration is no plain declaration and is
		///     one a mention can name; an extension declares no type, and a `mockOnly` declaration names one declared elsewhere.
		///   - plainTypeDeclarations: The plain declarations of the run, each with its module.
		///   - reach: Which declarations a mention in each module can name.
		///   - names: The names that a mention is asked about, or `nil` for every name. Only the declarations that one of them
		///     can lead to are read, those a `typealias` of the name stands for included.
		public init(instantiables: [Instantiable], plainTypeDeclarations: [PlainTypeDeclaration], reach: ModuleReach, names: Set<String>? = nil) {
			let moduleNames = Set(instantiables.compactMap(\.moduleName)).union(plainTypeDeclarations.compactMap(\.moduleName))
			let namesReached = names.map { Self.namesReached(from: $0, plainTypeDeclarations: plainTypeDeclarations) }
			func isRead(_ type: TypeDescription) -> Bool {
				guard let namesReached else { return true }
				return type.outermostTypeName.map(namesReached.contains) ?? false
			}
			let instantiables = instantiables.filter { isRead($0.concreteInstantiable) }
			let plainTypeDeclarations = plainTypeDeclarations.filter { isRead($0.typeDescription) }
			let instantiableTypeDeclarations = instantiables
				.filter { !$0.mockOnly && !$0.declarationType.isExtension }
				.map {
					PlainTypeDeclaration(
						typeDescription: $0.concreteInstantiable,
						access: $0.access,
						enclosingTypeAccess: $0.enclosingTypeAccess,
						enclosingExtensionAccess: $0.enclosingExtensionAccess,
						moduleName: $0.moduleName,
						packageName: $0.packageName,
						sourceFilePath: $0.sourceFilePath,
					)
				}
			declarations = PlainTypeDeclarations(
				plainTypeDeclarations + instantiableTypeDeclarations,
				entryTypes: Set(instantiables.map(\.concreteInstantiable)),
				moduleNames: moduleNames,
				isOwnFile: nil,
				reach: reach,
			)
		}

		/// `names` and every name on the way of a type alias of one of them, whose first may be a module's.
		private static func namesReached(from names: Set<String>, plainTypeDeclarations: [PlainTypeDeclaration]) -> Set<String> {
			var aliasedTypesByName = [String: [TypeDescription]]()
			for declaration in plainTypeDeclarations {
				if let aliasedType = declaration.aliasedType, let name = declaration.typeDescription.outermostTypeName {
					aliasedTypesByName[name, default: []].append(aliasedType)
				}
			}
			var namesReached = names
			var namesToFollow = Array(names)
			while let name = namesToFollow.popLast() {
				for aliasedType in aliasedTypesByName[name] ?? [] {
					var type: TypeDescription? = aliasedType
					while let typeToRead = type {
						if let name = typeToRead.outermostTypeName, namesReached.insert(name).inserted {
							namesToFollow.append(name)
						}
						type = typeToRead.droppingOutermostType
					}
				}
			}
			return namesReached
		}

		/// What a mention of `type` in `mentioningModule` means, as `PlainTypeDeclarations.meaning(of:mentionedFrom:)` finds
		/// it for the proof too.
		public func meaning(of type: TypeDescription, mentionedFrom mentioningModule: MentioningModule) -> MentionMeaning {
			declarations.meaning(of: type, mentionedFrom: mentioningModule)
		}

		/// How many declarations of `type`, in any module, `meaning(of:mentionedFrom:)` reads.
		func numberOfDeclarations(of type: TypeDescription) -> Int {
			declarations.numberOfDeclarations(of: type)
		}

		/// The type a mention of `type` in `mentioningModule` means once every `typealias` on the way is followed, each in the
		/// module that declares it, or `nil` where SafeDI can’t tell: where it knows no single declaration of a name, or an alias
		/// stands for more than a type’s name.
		func declaredType(meantBy type: TypeDescription, mentionedFrom mentioningModule: MentioningModule) -> DeclaredType? {
			var type = type
			var mentioningModule = mentioningModule
			var followedAliases = Set<DeclaredType>()
			while true {
				let meaning = meaning(of: type, mentionedFrom: mentioningModule)
				guard meaning.isSingleKnownDeclaration, let moduleName = meaning.moduleNames.first, let declaration = meaning.declarations.first else { return nil }
				let declaredType = DeclaredType(moduleName: moduleName, name: declaration.typeDescription.plainDeclarationKey)
				let aliasedTypes = Set(meaning.declarations.map(\.aliasedType))
				guard aliasedTypes.count == 1, let aliasedType = aliasedTypes.first else { return nil }
				guard let aliasedType else { return declaredType }
				guard followedAliases.insert(declaredType).inserted else { return nil }
				type = aliasedType
				mentioningModule = .generatedCode(ofModuleNamed: moduleName, isRunsOwnModule: false)
			}
		}

		/// A type by the module that declares it and its name there, with the types enclosing it.
		struct DeclaredType: Hashable {
			let moduleName: String
			let name: String
		}

		private let declarations: PlainTypeDeclarations
	}
}

// MARK: - TypeAccessProof.PlainTypeDeclarations

extension TypeAccessProof {
	/// The plain type declarations the proof reads, by the type each declares, and how a mention of a type's name
	/// resolves to them.
	fileprivate struct PlainTypeDeclarations: Sendable {
		/// - Parameters:
		///   - plainTypeDeclarations: The declarations, each with its module.
		///   - entryTypes: The types the proof's entries declare.
		///   - moduleNames: The names of the modules the proof's entries are declared in, which, with those of the
		///     declarations, a mention can spell before a type's name.
		///   - isOwnFile: Whether a file is one of the run's own files.
		///   - reach: Which declarations of other modules a mention in each module can name.
		init(_ plainTypeDeclarations: [PlainTypeDeclaration], entryTypes: Set<TypeDescription>, moduleNames: Set<String>, isOwnFile: (@Sendable (String) -> Bool)?, reach: ModuleReach) {
			var declarationsByType = [String: [PlainTypeDeclaration]]()
			// A declaration no other file can name is never what a mention in another file names.
			for declaration in plainTypeDeclarations.sortedByDeclaration() where declaration.isVisibleOutsideItsFile {
				declarationsByType[declaration.typeDescription.plainDeclarationKey, default: []].append(declaration)
			}
			self.declarationsByType = declarationsByType
			self.entryTypes = entryTypes
			self.moduleNames = moduleNames.union(plainTypeDeclarations.compactMap(\.moduleName))
			self.isOwnFile = isOwnFile
			self.reach = reach
		}

		let isOwnFile: (@Sendable (String) -> Bool)?

		/// The plain declarations a mention of `type` in a declaration of the module of `mentioning` names: those
		/// `meaning(of:mentionedFrom:)` finds.
		func candidates(named type: TypeDescription, mentionedFrom mentioningModule: MentioningModule) -> [PlainTypeDeclaration] {
			meaning(of: type, mentionedFrom: mentioningModule).declarations
		}

		/// What a mention of `type` in a declaration of the module of `mentioningModule` means: the declarations
		/// `declarationsNamed(_:mentionedFrom:)` finds by name, less those of another module SafeDI knows the mentioning
		/// module cannot name (`ModuleReach`), with the modules of those it keeps, apart by whether SafeDI can tell the
		/// mention names them. The declarations of one module are kept or dropped together, by the narrowest of them.
		func meaning(of type: TypeDescription, mentionedFrom mentioningModule: MentioningModule) -> MentionMeaning {
			let declarations = declarationsNamed(type, mentionedFrom: mentioningModule)
			var levelByModuleName = [String: AccessLevel]()
			for declaration in declarations {
				if let moduleName = declaration.moduleName {
					levelByModuleName[moduleName] = levelByModuleName[moduleName].map(declaration.levelBeforeExtendedTypeCap.capped(by:)) ?? declaration.levelBeforeExtendedTypeCap
				}
			}
			var moduleNames = Set<String>()
			var undeterminedModuleNames = Set<String>()
			for (moduleName, level) in levelByModuleName {
				switch reach.reach(ofDeclarationsIn: moduleName, at: level, from: mentioningModule.moduleName) {
				case .nameable:
					moduleNames.insert(moduleName)
				case .undetermined:
					undeterminedModuleNames.insert(moduleName)
				case .unreachable:
					break
				}
			}
			return MentionMeaning(
				declarations: declarations.filter { declaration in
					declaration.moduleName.map { moduleNames.contains($0) || undeterminedModuleNames.contains($0) } ?? true
				},
				moduleNames: moduleNames,
				undeterminedModuleNames: undeterminedModuleNames,
				mayMeanDeclarationOfUnknownModule: declarations.contains { $0.moduleName == nil },
			)
		}

		/// How many declarations of `type` there are, in any module.
		func numberOfDeclarations(of type: TypeDescription) -> Int {
			declarationsByType[type.plainDeclarationKey]?.count ?? 0
		}

		/// The plain declarations a mention of `type` in a declaration of the module of `mentioning` names by its name, in
		/// the order of their files and within a file in source order (two clauses of a platform-conditioned block can each
		/// declare it); empty when SafeDI records none that module can name. A mention spelled with a module's name before the type's
		/// (`Core.Theme`), where the view holds a module of that name and no type of it, names that module's declarations
		/// of the rest. Otherwise the mentioning module's own declaration is what Swift resolves the name to, and without
		/// one, a declaration another module declares `package` or wider: the only kind another module can name, and none
		/// when the mentioning module itself declares the nested type's outermost type, which shadows every other module's
		/// type of that name there (a module that only extends another module's type declares no type, and so names that
		/// type's members). A
		/// declaration SafeDI knows no module of that is not in one of the run's own files – read from a directory a
		/// configuration adds, or by a run of the Xcode project plugin – is taken at its level when that is `package` or
		/// wider, whichever package it is in. Generic arguments name nothing a declaration records.
		private func declarationsNamed(_ type: TypeDescription, mentionedFrom mentioningModule: MentioningModule) -> [PlainTypeDeclaration] {
			guard let type = type.withoutGenericArguments else { return [] }
			if let moduleName = type.outermostTypeName,
			   moduleNames.contains(moduleName),
			   !entryTypes.contains(.simple(name: moduleName)),
			   declarationsByType[TypeDescription.simple(name: moduleName).plainDeclarationKey] == nil,
			   let typeInModule = type.droppingOutermostType
			{
				return (declarationsByType[typeInModule.plainDeclarationKey] ?? []).filter { $0.moduleName == moduleName }
			} else {
				let declarations = declarationsByType[type.plainDeclarationKey] ?? []
				let mentioningModuleDeclarations = declarations.filter { mentioningModule.declares($0, isOwnFile: isOwnFile) }
				guard mentioningModuleDeclarations.isEmpty else { return mentioningModuleDeclarations }
				// The mentioning module's own declaration of a nested type's outermost type shadows every other module's
				// type of that name there, so a declaration another module nests in its own is not what the mention names;
				// an extension declares no type, so a module that only extends another's type names that type's members.
				// Own is by module name alone, nameless to nameless: a run that knows no module name counts a named
				// module's declaration as its own above, and must not shadow that module's nested types with it.
				let outermostTypeDeclarations = type.droppingOutermostType == nil
					? []
					: type.outermostTypeName.flatMap { declarationsByType[TypeDescription.simple(name: $0).plainDeclarationKey] } ?? []
				guard !outermostTypeDeclarations.contains(where: { $0.moduleName == mentioningModule.moduleName }) else { return [] }
				return declarations.filter { declaration in
					(declaration.moduleName != nil || declaration.sourceFilePath.flatMap { isOwnFile?($0) } != true)
						&& AccessLevel.normalized(declaration.levelBeforeExtendedTypeCap) >= .package
				}
			}
		}

		/// The name of each nested declaration a mention can find, without the types enclosing it: what follows the last
		/// period of its key (`TypeDescription.plainDeclarationKey`).
		var namesOfNestedDeclarations: Set<String> {
			var names = Set<String>()
			for key in declarationsByType.keys {
				if let lastPeriod = key.utf8.lastIndex(of: UInt8(ascii: ".")) {
					names.insert(String(key[key.utf8.index(after: lastPeriod)...]))
				}
			}
			return names
		}

		/// The declarations, by the type each declares (`TypeDescription.plainDeclarationKey`).
		private let declarationsByType: [String: [PlainTypeDeclaration]]
		private let entryTypes: Set<TypeDescription>
		private let reach: ModuleReach
		/// The names of the modules a mention can spell before a type's name.
		let moduleNames: Set<String>
	}

	/// The plain declarations a mention of a type names: `level`, the narrowest of their levels, proves the type.
	fileprivate struct ResolvedPlainTypeDeclarations: Sendable {
		let type: TypeDescription
		let level: AccessLevel
		/// In the order of their files, and within a file in source order.
		let declarations: [PlainTypeDeclaration]

		/// The cause, as a diagnostic about a mention in `mentioning`'s module explains it.
		func cause(mentionedFrom mentioningModule: MentioningModule, isOwnFile: (@Sendable (String) -> Bool)?) -> Cause {
			.plainDeclaration(
				type: type,
				level: level,
				declarations: declarations,
				namesModules: !declarations.allSatisfy { mentioningModule.declares($0, isOwnFile: isOwnFile) },
			)
		}
	}
}

extension TypeAccessProof.MentioningModule {
	/// Whether `declaration` is in this module: both name it, or, without both names, the declaration is in one of the
	/// run's own files and so is the mention.
	fileprivate func declares(_ declaration: PlainTypeDeclaration, isOwnFile: (@Sendable (String) -> Bool)?) -> Bool {
		if let moduleName, let declarationModuleName = declaration.moduleName {
			moduleName == declarationModuleName
		} else {
			declaration.sourceFilePath.flatMap { isOwnFile?($0) } == true
				&& (isRunsOwnModule || sourceFilePath.flatMap { isOwnFile?($0) } == true)
		}
	}
}
