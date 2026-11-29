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

/// The function a mocked type's extension declares to build one of the module's rows (`MockWorldsRows.Row`) once for
/// every world that calls it, in place of each world declaring the row as a local function of its `mock()`: its home.
/// What the module's pass decides of a row alone, before any world is lowered; whether a call uses the home is the
/// calling world's to decide.
struct MockBuilderHome: Equatable, Sendable {
	/// What the module's pass decides of one row: its home, or why it keeps a local function.
	enum Decision: Equatable, Sendable {
		case home(MockBuilderHome)
		case local(LocalReason)
	}

	/// Why a row keeps a local function in every world that calls it.
	enum LocalReason: Equatable, Sendable {
		/// The row has no record, or its record builds no function.
		case noFunction
		/// The row's type has a mock that is no generated internal one: a hand-written or public mock is already a call.
		case noGeneratedInternalMock
		/// The row's type has no mock and is declared outside the module's own files, or by an `@Instantiable` extension,
		/// whose extended type may be another module's: no extension of another module's type declares a home.
		case declaredInAnotherModule
		/// The row's type has no mock and is generic, or spelled as no concrete type an extension can extend.
		case notConcreteType
		/// The row's type has no mock and is built erased to an existential.
		case erased
		/// The row's type has no mock, and it or a type enclosing it is narrower than `internal`.
		case narrowerThanInternal
		/// The row's type's mock is written by another module's run, whose extension is not this run's to write in.
		case mockWrittenElsewhere
		/// The row's function is not handed its type's configuration, so it is no mocked place: it takes nothing, or the
		/// type's override closure alone, which a type with nothing to configure is handed.
		case notHandedConfiguration
		/// The row's type is built by a construction spelled `nonisolated` (`MockHome.typeRefusal(of:)`), while the
		/// type's own `mock()` proves its subtree in the type's isolation.
		case nonisolatedInitializer
		/// The row is built in the `@Sendable` family, where a home of a type on a global actor cannot be called.
		case sendableFamily

		var description: String {
			switch self {
			case .noFunction: "no function"
			case .noGeneratedInternalMock: "no generated internal mock"
			case .declaredInAnotherModule: "declared in another module"
			case .notConcreteType: "not a concrete type"
			case .erased: "erased"
			case .narrowerThanInternal: "narrower than internal"
			case .mockWrittenElsewhere: "mock written by another module"
			case .notHandedConfiguration: "not handed its configuration"
			case .nonisolatedInitializer: "nonisolated initializer"
			case .sendableFamily: "built in the Sendable family"
			}
		}
	}

	/// The row's type, whose extension declares the home.
	let type: TypeDescription
	/// The type's `mockAttributes`, which the home spells, and which a caller's must equal unless they are empty.
	let mockAttributes: String
	/// The labels the row's function captures from above, each with the type of the declaration it captures, in the
	/// order of the row's reads (`MockWorldsRows.Row.reads`), which is every world's: the home takes each as a parameter,
	/// before the row's own.
	let capturedParameters: [Property]
	/// The parameters the row's function takes, in the order it declares them (`TypeKeyBody`'s spelling of a class): what
	/// its wrapper forwards, the labels it is passed from above, then its passed arguments, its configuration among them.
	let ownParameters: [Property]
}

extension MockWorldsSharing {
	/// For each of the module's rows, in the order of `rows.rows`, the home its type's extension declares for it, or why
	/// every world that calls it keeps a local function. Each is a fact of the row and its declaration, never of a world:
	/// a row is never on a cycle (`MockWorldsRows`), and what its subtree reads from above is its reads, so a home takes
	/// what each home beneath it takes and its row does not bind. One visit per row.
	///
	/// A row of a type with no mock at all (`generateMock` off, no hand-written mock) has a home too, where an extension
	/// of the module's own may declare it: the type is declared in the module's own files (`isDeclaredInModule`) by a
	/// type declaration, not an `@Instantiable` extension, is concrete and not generic, is not built erased, and it and
	/// each type enclosing it are at least `internal`. Its home sits in the extension of a mocked type that calls it
	/// (`MockHomes.declarationsByHost(callers:selfHostedTypes:)`), inside the mock condition, so no public API changes.
	func homes(isDeclaredInModule: (Instantiable) -> Bool) -> [MockBuilderHome.Decision] {
		rows.rows.map { row in
			guard case let .success(.built(record)) = row.content, record.hasFunction else { return .local(.noFunction) }
			let declaration = shared.graph.declaration(of: row.sharedVariant)
			let instantiable = shared.graph.scope(of: declaration).instantiable
			switch instantiable.generateMock {
			case .internal:
				guard indexByMockedType[instantiable.concreteInstantiable] != nil else { return .local(.mockWrittenElsewhere) }
			case .public:
				return .local(.noGeneratedInternalMock)
			case .none:
				guard instantiable.mockInitializer == nil else { return .local(.noGeneratedInternalMock) }
				if let refusal = Self.refusalOfHomeWithoutMock(of: instantiable, isErased: shared.graph.isErased(declaration), isDeclaredInModule: isDeclaredInModule) {
					return .local(refusal)
				}
			}
			let configurationType = NodeRecords.mockConfigurationType(of: instantiable)
			guard record.passedArguments.contains(where: { $0.parameterName == ReservedName.mockOverridesParameterName && $0.type == configurationType }) else { return .local(.notHandedConfiguration) }
			guard MockHome.typeRefusal(of: instantiable) == nil else { return .local(.nonisolatedInitializer) }
			guard !row.isInSendableFamily else { return .local(.sendableFamily) }
			return .home(MockBuilderHome(
				type: instantiable.concreteInstantiable,
				mockAttributes: instantiable.mockAttributes,
				capturedParameters: row.reads.compactMap { read in
					guard !read.isPassed, let type = read.type else { return nil }
					return Property(label: read.label, typeDescription: type)
				},
				ownParameters: record.forwardedProperties
					+ row.reads.compactMap { read in
						guard read.isPassed, let type = read.type else { return nil }
						return Property(label: read.label, typeDescription: type)
					}
					+ record.passedArguments.map { Property(label: $0.parameterName, typeDescription: $0.type) },
			))
		}
	}

	/// Why a row of `instantiable`, a type with no mock, can have no home in an extension of the module's own, or `nil`
	/// where it can.
	private static func refusalOfHomeWithoutMock(of instantiable: Instantiable, isErased: Bool, isDeclaredInModule: (Instantiable) -> Bool) -> MockBuilderHome.LocalReason? {
		guard !instantiable.declarationType.isExtension, isDeclaredInModule(instantiable) else { return .declaredInAnotherModule }
		guard instantiable.concreteInstantiable.isConcreteAndNotGeneric else { return .notConcreteType }
		guard !isErased else { return .erased }
		guard !instantiable.access.level.isPrivateOrFilePrivate, !instantiable.enclosingTypeAccess.contains(where: \.level.isPrivateOrFilePrivate) else { return .narrowerThanInternal }
		return nil
	}

	/// What a test reads of the homes (`MockBuilderHomesObservation`).
	func homesReport(isDeclaredInModule: (Instantiable) -> Bool) -> MockBuilderHomesReport {
		MockBuilderHomesReport(rows: zip(rows.rows, homes(isDeclaredInModule: isDeclaredInModule)).enumerated().map { id, rowAndHome in
			let property = shared.graph.property(of: shared.graph.declaration(of: rowAndHome.0.sharedVariant)).map { "\($0.label): \($0.typeDescription.asSource)" } ?? "root"
			switch rowAndHome.1 {
			case let .home(home):
				let captured = home.capturedParameters.map { "\($0.label): \($0.typeDescription.asSource)" }.joined(separator: ", ")
				let own = home.ownParameters.map { "\($0.label): \($0.typeDescription.asSource)" }.joined(separator: ", ")
				return "\(id) \(property): \(home.type.asSource) home(captured \(captured) | own \(own))"
			case let .local(reason):
				return "\(id) \(property): local, \(reason.description)"
			}
		})
	}
}

/// What a test reads of the module's homes (`MockWorldsSharing.homes()`).
public struct MockBuilderHomesReport: Equatable, Sendable {
	/// One line per row of the module, in row order, after its property: its home's type and parameters, the captured ones
	/// before a bar and the row's own after it, or `local` and why.
	public let rows: [String]
}

/// Only a test sets it.
public enum MockBuilderHomesObservation {
	/// Handed the module's homes after the mock worlds' pre-pass, where it runs.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (MockBuilderHomesReport) -> Void>?
	/// Whether the mocks the worlds' pre-pass lays out call their types' homes (`MockHomes`), which the module then
	/// declares in each homed type's extension. Off unless a test turns it on, until the switch flips.
	@TaskLocal public static var writesHomes = false
}

extension TypeDescription {
	/// Whether the type is a named type with no generic argument at any level, which an extension can extend as spelled.
	fileprivate var isConcreteAndNotGeneric: Bool {
		switch self {
		case let .simple(_, generics):
			generics.isEmpty
		case let .nested(_, parentType, generics):
			generics.isEmpty && parentType.isConcreteAndNotGeneric
		case .any, .array, .attributed, .closure, .composition, .dictionary, .implicitlyUnwrappedOptional, .metatype, .optional, .some, .tuple, .unknown, .variadic, .void:
			false
		}
	}
}
