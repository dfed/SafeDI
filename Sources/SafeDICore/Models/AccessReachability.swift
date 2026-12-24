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

/// A module, as far as SafeDITool knows it: the name the compiler gives it, and the package it is compiled in, as
/// `-package-name` names it (under SwiftPM, the package's identity, of which `-package-name` carries the C99-mangled
/// form). The name is `nil` when SafeDITool does not know it. The package is `nil` when SafeDITool is not told one: a
/// named module is then in no package, as a module the compiler receives no `-package-name` for is, and a module whose
/// name SafeDITool does not know may be in any package.
public struct ModuleIdentity: Codable, Hashable, Sendable {
	public init(moduleName: String?, packageName: String?) {
		self.moduleName = moduleName
		self.packageName = packageName
	}

	public let moduleName: String?
	public let packageName: String?

	/// The names, in order, of the modules among `emitter` and `declarer` SafeDITool was not told the package of, when
	/// that is why the code `emitter` generates needs `public` access to `declarer`'s declarations, which
	/// `AccessLevel.required(toConstructFrom:declaredIn:isOwnFile:)` gave for the two: one of them has no package, so
	/// SafeDITool is not told the two are in one package. Empty otherwise, for two modules in different packages, which
	/// need `public` whatever SafeDITool is told. Asked only where the code needs `public` access: a `package`
	/// declaration, which these remedies are for, satisfies every other requirement.
	static func namesOfModulesWithoutPackage(emitter: ModuleIdentity, declarer: ModuleIdentity) -> [String] {
		[emitter, declarer].filter { $0.packageName == nil }.compactMap(\.moduleName).sorted()
	}

	/// The remedy a diagnostic that asks for `public` access across `emitter` and `declarer` offers first when SafeDITool
	/// was not told the package of one of them (`namesOfModulesWithoutPackage(emitter:declarer:)`) and the declaration is
	/// `package`: giving the module, or both, the package name, should the two be in one package. It comes first because
	/// a `package` declaration says its author meant the two modules to share a package, so a module whose build names no
	/// package is the likelier cause. `nil` when the requirement is not for that reason, or the declaration is not
	/// `package`.
	public static func packageNameRemedy(emitter: ModuleIdentity, declarer: ModuleIdentity, declaredLevel: AccessLevel) -> String? {
		switch declaredLevel {
		case .package:
			let moduleNames = namesOfModulesWithoutPackage(emitter: emitter, declarer: declarer)
			return packageNameGiving(to: moduleNames, emitter: emitter, declarer: declarer).map { giving in
				giving + (moduleNames.count == 1 ? " if the two are in one package" : " if they are in one package")
			}
		case .open, .public, .internal, .fileprivate, .private:
			return nil
		}
	}

	/// The remedy a diagnostic that asks for `public` access across `emitter` and `declarer` offers after widening to
	/// `public` when SafeDITool was not told the package of one of them (`namesOfModulesWithoutPackage(emitter:declarer:)`)
	/// and the declaration is narrower than `package`: should the two be in one package, giving the module, or both,
	/// the package name and making the declaration, which the remedy calls "it", `package`. Widening comes first, since
	/// its fix-it inserts `public`. `nil` when the requirement is not for that reason, or the declaration is `package`
	/// or wider.
	public static func packageNameAndAccessRemedy(emitter: ModuleIdentity, declarer: ModuleIdentity, declaredLevel: AccessLevel) -> String? {
		switch declaredLevel {
		case .internal, .fileprivate, .private:
			packageNameGiving(to: namesOfModulesWithoutPackage(emitter: emitter, declarer: declarer), emitter: emitter, declarer: declarer).map { giving in
				"if the two modules are in one package, \(giving) and make it `\(AccessLevel.package.spelling)`"
			}
		case .open, .public, .package:
			nil
		}
	}

	/// Giving `moduleNames`, the modules among `emitter` and `declarer` SafeDITool was not told the package of, the
	/// other's package name, or one name between them. It names the setting of each integration whose runs can lack a
	/// package name, those that pass `--module-name`: Tuist, Bazel and a custom build. The SwiftPM plugin knows the
	/// package of every module it names, and the Xcode project plugin names no module. `nil` when `moduleNames` is empty.
	private static func packageNameGiving(to moduleNames: [String], emitter: ModuleIdentity, declarer: ModuleIdentity) -> String? {
		let ways = "(`SWIFT_PACKAGE_NAME` under Tuist, `package_name` on `safedi_swift_library` under Bazel, `--package-name` in a custom build)"
		// A `public` requirement between modules one of which has no package names both modules.
		if moduleNames.count == 1, let moduleName = moduleNames.first, let otherModuleName = [emitter, declarer].first(where: { $0.packageName != nil })?.moduleName {
			return "give module `\(moduleName)` the package name of module `\(otherModuleName)` \(ways)"
		} else if moduleNames.isEmpty {
			return nil
		} else {
			return "give modules \(moduleNames.map { "`\($0)`" }.joined(separator: " and ")) the same package name \(ways)"
		}
	}
}

/// The access a declaration needs for the code SafeDI generates in one module to use it.
public enum AccessRequirement: Codable, Hashable, Sendable {
	/// The code is in the declaration's own module: `internal` access suffices.
	case `internal`
	/// The code is in another module of the declaration's package: `package` access suffices.
	case package
	/// The code is in a module of another package: only `public` or `open` access suffices.
	case `public`
	/// The code is in another module, and SafeDITool does not know whether that module is in the declaration's package,
	/// because it does not know the name of one of the two, and the package of one of the two. `package` access is
	/// assumed to suffice; the compiler reports the construction when the two modules are in different packages.
	case packageUnverified
}

extension AccessLevel {
	/// The access with which code outside the declaration can use the type an `@Instantiable` declaration declares:
	/// the level the declaration spells, capped by the level of each type declaration enclosing it in its file.
	///
	/// A declaration that spells no access modifier is `internal`, unless it is directly inside an extension, whose
	/// level is the default of the declarations directly inside it (`fileprivate` for a `private` extension). The
	/// outermost enclosing type declaration follows the same rule. An extension caps nothing, and the type it extends
	/// is declared elsewhere, so its access is unknown and caps nothing either.
	///
	/// The type an extension-based `@Instantiable` declares is declared elsewhere too, so its access is unknown, and
	/// its extension caps nothing whatever level it spells: Swift lets code use a member of an extension that spells a
	/// more permissive level than the extension, and only warns at the member. So this returns `open`, which caps
	/// nothing, for such a declaration, and its `instantiate()` and mock methods have the levels they have by
	/// themselves.
	public static func effective(ofTypeDeclaredBy instantiable: Instantiable) -> AccessLevel {
		if instantiable.declarationType.isExtension {
			.open
		} else {
			effective(of: instantiable.access, enclosedBy: instantiable.enclosingTypeAccess, directlyInside: instantiable.enclosingExtensionAccess)
		}
	}

	/// The own level (`ownLevel(of:directlyInside:)`) of a type declaration with `access`, capped by that of each of
	/// `enclosingTypeAccess`, the type declarations enclosing it in its file, outermost first. Only the outermost of them
	/// all can be directly inside an extension, whose access is `enclosingExtensionAccess`.
	static func effective(of access: AccessDeclaration, enclosedBy enclosingTypeAccess: [AccessDeclaration], directlyInside enclosingExtensionAccess: AccessDeclaration?) -> AccessLevel {
		var effectiveLevel = AccessLevel.open
		var extensionAccess = enclosingExtensionAccess
		for enclosingAccess in enclosingTypeAccess {
			effectiveLevel = effectiveLevel.capped(by: ownLevel(of: enclosingAccess, directlyInside: extensionAccess))
			extensionAccess = nil
		}
		return effectiveLevel.capped(by: ownLevel(of: access, directlyInside: extensionAccess))
	}

	/// The access with which code outside the declaration can use `member` – a construction initializer, an
	/// `instantiate()` method, or a hand-written mock method: the level the member spells, or, when it spells none,
	/// `internal` for a member of a type declaration, whatever the type's level, and the extension's level for a
	/// member of an extension (`fileprivate` for a `private` extension), capped by `typeAccess`.
	/// - Parameters:
	///   - declaration: The declaration `member` is declared in: `Instantiable.access` for the construction
	///     initializer or `instantiate()` method, and `Instantiable.mockDeclarationAccess` for the hand-written mock.
	///   - typeAccess: The effective access of the type `member` constructs, as
	///     `effective(ofTypeDeclaredBy:)` returns it.
	public static func effective(ofMember member: Initializer, declaredIn declaration: AccessDeclaration, ofTypeWithEffectiveAccess typeAccess: AccessLevel) -> AccessLevel {
		ownLevel(of: member.access, declaredIn: declaration).capped(by: typeAccess)
	}

	/// The access a declaration needs for the code SafeDI generates in `emitter` to construct the type it declares.
	/// - Parameters:
	///   - emitter: The module the generated code compiles in.
	///   - declarer: The module that declares the declaration.
	///   - isOwnFile: Whether the declaration is in one of `emitter`'s own files, which decides that the two modules
	///     are one whatever their recorded names say, even two different names: the module compiles each of its own
	///     files, so it reaches a declaration in one with `internal` access whatever name is recorded for it, and a
	///     recorded name can be missing.
	@inline(never)
	public static func required(toConstructFrom emitter: ModuleIdentity, declaredIn declarer: ModuleIdentity, isOwnFile: Bool) -> AccessRequirement {
		// Never inlined, for Swift 6.3.3: inlined into `DependencyTreeGenerator.createSeamScopeMapping`, this function
		// crashed the compiler with `-Osize` while 2.3.0-alpha-1 was published (signal 11, a SIL verification error on
		// a `borrowed from` instruction before ownership is lowered), because the copy-to-borrow optimization
		// mishandled the borrow of `emitter.moduleName` that the comparison below makes. Binding
		// `declarer.moduleName` too did not avoid it. The crash was last seen then: Swift 6.3.3 now compiles this
		// file without the attribute under `-O`, which published builds pass, and under `-Osize`. Removing the
		// attribute changes what is inlined in shipped code, so it is a change of its own.
		if isOwnFile {
			.internal
		} else if let emitterModuleName = emitter.moduleName, emitterModuleName == declarer.moduleName {
			.internal
		} else if let emitterPackageName = emitter.packageName, let declarerPackageName = declarer.packageName {
			emitterPackageName == declarerPackageName ? .package : .public
		} else if emitter.moduleName != nil, declarer.moduleName != nil {
			// Two named modules, one of which SafeDITool is told no package of: that module has none, and `package`
			// access never reaches across it.
			.public
		} else {
			.packageUnverified
		}
	}

	/// Whether code that needs `requirement` can use a declaration with this level: `open` and `public` satisfy every
	/// requirement, `package` every one but `public`, `internal` only `internal`, and `fileprivate` and `private` none,
	/// since SafeDI generates code in files of its own.
	public func satisfies(_ requirement: AccessRequirement) -> Bool {
		switch requirement {
		case .internal:
			rank >= AccessLevel.internal.rank
		case .package, .packageUnverified:
			rank >= AccessLevel.package.rank
		case .public:
			rank >= AccessLevel.public.rank
		}
	}

	/// The less permissive of this level and `other`.
	public func capped(by other: AccessLevel) -> AccessLevel {
		rank <= other.rank ? self : other
	}

	/// The level of a member of an extension at this level that spells no access modifier: this level, but
	/// `fileprivate` for a `private` extension, whose members its whole file can use.
	public var asDefaultOfExtensionMembers: AccessLevel {
		switch self {
		case .private:
			.fileprivate
		case .open, .public, .package, .internal, .fileprivate:
			self
		}
	}

	/// The level a type declaration has by itself, before the declarations enclosing it cap it: the level it spells,
	/// or, when it spells none, the default of `enclosingExtension` it is directly inside, if any, and `internal`
	/// otherwise.
	static func ownLevel(of declaration: AccessDeclaration, directlyInside enclosingExtension: AccessDeclaration?) -> AccessLevel {
		if declaration.spellsAccessModifier {
			declaration.level
		} else {
			enclosingExtension?.level.asDefaultOfExtensionMembers ?? .internal
		}
	}

	/// The level a member has by itself, before its type caps it: the level it spells, or, when it spells none, the
	/// default of the declaration it is declared in.
	static func ownLevel(of member: AccessDeclaration, declaredIn declaration: AccessDeclaration) -> AccessLevel {
		if member.spellsAccessModifier {
			member.level
		} else if declaration.isExtension {
			declaration.level.asDefaultOfExtensionMembers
		} else {
			.internal
		}
	}

	/// The modifier a fix-it gives a declaration so that it satisfies `requirement`.
	static func spelling(satisfying requirement: AccessRequirement) -> String {
		level(satisfying: requirement).spelling
	}

	/// The narrowest level that satisfies `requirement`, `package` where the package is assumed.
	static func level(satisfying requirement: AccessRequirement) -> AccessLevel {
		switch requirement {
		case .internal:
			.internal
		case .package, .packageUnverified:
			.package
		case .public:
			.public
		}
	}

	/// The order of the levels, from the least permissive.
	private var rank: Int {
		switch self {
		case .private:
			0
		case .fileprivate:
			1
		case .internal:
			2
		case .package:
			3
		case .public:
			4
		case .open:
			5
		}
	}
}

/// A declaration whose access decides whether code can construct an `@Instantiable` type one way – with its
/// initializer or `instantiate()` method, or with its hand-written mock method – with the level the declaration has by
/// itself. The construction compiles where every one of these levels satisfies what the constructing code needs:
/// together they are what `AccessLevel.effective(ofTypeDeclaredBy:)` and
/// `AccessLevel.effective(ofMember:declaredIn:ofTypeWithEffectiveAccess:)` combine.
struct AccessNeed: Hashable, Sendable {
	/// What the declaration is.
	enum Declaration: Hashable, Sendable {
		/// The declaration of a type: the constructed type, or a type that encloses it in its file.
		case type(TypeDescription)
		/// An extension that the declaration of a type directly inside it takes its level from, because that
		/// declaration spells none: the constructed type, or the outermost type that encloses it in its file.
		case extensionDeclaringType(TypeDescription)
		/// An extension that a method constructing the type takes its level from, because the method spells none.
		case extensionDeclaringMember(Member)
		/// A method that constructs the type.
		case member(Member)

		/// The type the declaration declares, itself or through the extension it takes its level from; `nil` for a
		/// method that constructs a type, or the extension that declares one.
		var declaredType: TypeDescription? {
			switch self {
			case let .type(type), let .extensionDeclaringType(type):
				type
			case .extensionDeclaringMember, .member:
				nil
			}
		}
	}

	/// A method that constructs an `@Instantiable` type.
	enum Member: Hashable, Sendable {
		case initializer
		case instantiateMethod
		case mockMethod(name: String)

		/// Whether the method is a hand-written mock method.
		var isMockMethod: Bool {
			switch self {
			case .initializer, .instantiateMethod:
				false
			case .mockMethod:
				true
			}
		}
	}

	let declaration: Declaration
	/// What a fix-it edits to change the declaration's level.
	let access: AccessDeclaration
	/// The level the declaration has by itself, before the declarations enclosing it cap it.
	let level: AccessLevel
	/// Whether the declaration is in the module that declares the type's hand-written mock method, which can differ
	/// from the module that declares the type. Only a mock method, or the extension it takes its level from, is.
	let isDeclaredWithMockMethod: Bool
}

extension Instantiable {
	/// The declarations whose access decides whether code can construct this type with its hand-written mock method
	/// when `constructingWithMockMethod` is set and the type has one, and otherwise with its initializer or
	/// `instantiate()` method: the type declarations that enclose the type in its file, outermost first, the type's
	/// declaration, and the method. A declaration that takes its level from the extension it is directly inside is
	/// represented by that extension. An extension-based `@Instantiable` declares no type, and its extension caps
	/// nothing, so only its method is listed.
	func accessNeeds(constructingWithMockMethod: Bool) -> [AccessNeed] {
		var accessNeeds = [AccessNeed]()
		if !declarationType.isExtension {
			// The types enclosing this one, outermost first, the type an enclosing extension extends among them. Those
			// declared in this file are the innermost, one for each recorded access.
			var enclosingTypes = [TypeDescription]()
			var enclosingType = concreteInstantiable.popNested
			while let type = enclosingType {
				enclosingTypes.insert(type, at: 0)
				enclosingType = type.popNested
			}
			let typeDeclarations = zip(enclosingTypeAccess, enclosingTypes.suffix(enclosingTypeAccess.count))
				.map { (access: $0, type: $1) }
				+ [(access: access, type: concreteInstantiable)]
			for (index, typeDeclaration) in typeDeclarations.enumerated() {
				// Only the outermost declaration in the file can be directly inside an extension.
				let enclosingExtension = index == 0 ? enclosingExtensionAccess : nil
				if !typeDeclaration.access.spellsAccessModifier, let enclosingExtension, enclosingExtension.spellsAccessModifier {
					accessNeeds.append(AccessNeed(
						declaration: .extensionDeclaringType(typeDeclaration.type),
						access: enclosingExtension,
						level: enclosingExtension.level.asDefaultOfExtensionMembers,
						isDeclaredWithMockMethod: false,
					))
				} else {
					accessNeeds.append(AccessNeed(
						declaration: .type(typeDeclaration.type),
						access: typeDeclaration.access,
						level: AccessLevel.ownLevel(of: typeDeclaration.access, directlyInside: enclosingExtension),
						isDeclaredWithMockMethod: false,
					))
				}
			}
		}

		let member: AccessNeed.Member
		let memberAccess: AccessDeclaration
		let declaringDeclaration: AccessDeclaration
		// The pipeline sets, copies, and clears a hand-written mock and the access of the declaration that declares it
		// together.
		if constructingWithMockMethod, let mockInitializer, let mockDeclarationAccess {
			member = .mockMethod(name: customMockName ?? InstantiableVisitor.mockMethodName)
			memberAccess = mockInitializer.access
			declaringDeclaration = mockDeclarationAccess
		} else if let initializer {
			member = declarationType.isExtension ? .instantiateMethod : .initializer
			memberAccess = initializer.access
			declaringDeclaration = access
		} else {
			// A type without a construction initializer is misconfigured, which the macro reports, and its generated
			// construction is a placeholder that calls no method.
			return accessNeeds
		}
		if !memberAccess.spellsAccessModifier, declaringDeclaration.isExtension, declaringDeclaration.spellsAccessModifier {
			// The method takes its level from its extension, which is what must widen.
			accessNeeds.append(AccessNeed(
				declaration: .extensionDeclaringMember(member),
				access: declaringDeclaration,
				level: declaringDeclaration.level.asDefaultOfExtensionMembers,
				isDeclaredWithMockMethod: member.isMockMethod,
			))
		} else {
			accessNeeds.append(AccessNeed(
				declaration: .member(member),
				access: memberAccess,
				level: AccessLevel.ownLevel(of: memberAccess, declaredIn: declaringDeclaration),
				isDeclaredWithMockMethod: member.isMockMethod,
			))
		}
		return accessNeeds
	}
}

extension PlainTypeDeclaration {
	/// The declarations whose access decides whether code can name this type, before the type an enclosing extension
	/// extends caps it: the type declarations that enclose it in its file, outermost first, and its own declaration, each
	/// with the level it has by itself. The outermost one, when it spells no level and is directly inside an extension
	/// that spells one, is represented by that extension, as `Instantiable.accessNeeds(constructingWithMockMethod:)`
	/// represents it.
	var accessNeeds: [AccessNeed] {
		// The types enclosing this one, outermost first. Those declared in this file are the innermost, one for each
		// recorded access.
		var enclosingTypes = [TypeDescription]()
		var enclosingType = typeDescription.popNested
		while let type = enclosingType {
			enclosingTypes.insert(type, at: 0)
			enclosingType = type.popNested
		}
		return zip(enclosingTypes.suffix(enclosingTypeAccess.count) + [typeDescription], enclosingTypeAccess + [access]).enumerated().map { index, typeDeclaration in
			let (type, access) = typeDeclaration
			// Only the outermost declaration in the file can be directly inside an extension.
			let enclosingExtension = index == 0 ? enclosingExtensionAccess : nil
			return if !access.spellsAccessModifier, let enclosingExtension, enclosingExtension.spellsAccessModifier {
				AccessNeed(
					declaration: .extensionDeclaringType(type),
					access: enclosingExtension,
					level: enclosingExtension.level.asDefaultOfExtensionMembers,
					isDeclaredWithMockMethod: false,
				)
			} else {
				AccessNeed(
					declaration: .type(type),
					access: access,
					level: AccessLevel.ownLevel(of: access, directlyInside: enclosingExtension),
					isDeclaredWithMockMethod: false,
				)
			}
		}
	}
}
