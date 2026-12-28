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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// How SafeDITool writes its scan cache and `.safedi` module info files and reads them back, verified on files written for real sources.
struct Old412SafeDIToolBinaryFileTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Round trip


	/// The types a module info file writes only inside the signature of a seam, or the plan of a public mock, its module
	/// declares.
	private static let seamSignatureMembers: [any BinarySchemaMember.Type] = [
		StoredSeamSignature.self,
		StoredPublicMockPlan.self,
		StoredPublicMockPlan.Parameter.self,
		StoredPublicMockPlan.Role.self,
		StoredPublicMockPlan.NestedOmission.self,
		StoredPublicMockPlan.Receiver.self,
		SeamSignature.self,
		SeamSignature.Receiver.self,
		SeamSignature.NestedSeamCall.self,
		SeamSignature.Parameter.self,
		SeamSignature.Parameter.Deferral.self,
		SeamSignature.Hole.self,
		SeamSignature.Hole.Field.self,
		SeamSignature.Hole.Field.SeamParameterOrigin.self,
		SeamSignature.Hole.UncarriedDeclaration.self,
		SeamSignature.Hole.UncarriedDeclaration.Reason.self,
		SeamSignature.Hole.UncarriedDeclaration.SendableFunction.self,
		SeamSignature.Hole.UncarriedDeclaration.AliasOrigin.self,
		SeamSignature.Hole.UncarriedDeclaration.CycleParameterOrigin.self,
		SeamSignature.Hole.UncarriedDeclaration.PresentedPlace.self,
		SeamSignature.Hole.CycleReentryDeclaration.self,
		SeamSignature.Hole.ReenteringCallDeclaration.self,
		SeamSignature.Hole.FieldOfReenteringPlace.self,
		SeamSignature.Hole.ReenteringPlaceField.self,
		SeamSignature.Hole.DeclarationHiddenByField.self,
		SeamSignature.Hole.PathType.self,
		SeamSignature.Hole.EnumPlace.self,
		SeamSignature.Hole.RouteStep.self,
		SeamSignature.Hole.RouteStep.Values.self,
		SeamSignature.Hole.RouteStep.InnerScope.self,
		SeamSignature.Hole.DeclaredProperty.self,
		SeamSignature.Hole.Site.self,
		SeamSignature.HoleType.self,
		SeamSignature.ScopeEnum.self,
		SeamSignature.ScopeEnum.Key.self,
		SeamSignature.ScopeEnum.Values.self,
		SeamSignature.ScopeEnum.Case.self,
		SeamSignature.ScopeEnum.Case.Kind.self,
		SeamSignature.Builder.self,
		TypeAccessProof.Cause.self,
		TypeAccessProof.Prover.self,
		TypeAccessProof.MemberKind.self,
		ModuleIdentity.self,
		AccessRequirement.self,
	]

	// MARK: Dumping

	// MARK: Nesting

	enum NestingShape: CaseIterable, Sendable {
		case optional
		case generic
		case tuple
		case closure
		case dictionary
		/// An optional inside a seam signature, whose outermost type descriptions a `.safedi` writes once.
		case shared
	}

	// MARK: Module info

	/// A module whose public mock takes a builder for each of `builderCount` values no type of the module fulfills, so
	/// that each builder's place lists the values bound before it and those bound after it.
	private static func publicMockSource(builderCount: Int) -> String {
		var source = (0..<builderCount).map { "public protocol Api\($0) {}" }.joined(separator: "\n")
		source += "\n\n@Instantiable(generateMock: .public)\npublic struct Home: Instantiable {\n    public init("
		source += (0..<builderCount).map { "api\($0): any Api\($0)" }.joined(separator: ", ")
		source += ") {}\n\n"
		source += (0..<builderCount).map { "    @Instantiated let api\($0): any Api\($0)" }.joined(separator: "\n")
		source += "\n}"
		return source
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func publicMockPlans(ofModuleWithBuilderCount builderCount: Int) async throws -> ModulePublicMockPlans {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [Self.publicMockSource(builderCount: builderCount)],
			buildCombinedOutput: true,
			filesToDelete: &filesToDelete,
			moduleMembershipArguments: ["--module-name", "Feature", "--package-name", "Shop"],
		)
		return try ModuleInfoFile(moduleInfoData: Data(contentsOf: URL(fileURLWithPath: output.writtenModuleInfoOutputPath))).publicMockPlans
	}

	/// A module whose seam instantiates `placeCount` values no type of the module fulfills, all on the seam's own type, so
	/// that each place's level lists the values bound before it and those bound after it.
	private static func seamSource(placeCount: Int) -> String {
		var source = (0..<placeCount).map { "public protocol Api\($0) {}" }.joined(separator: "\n")
		source += "\n\n@Instantiable(generateDependencyTree: true)\npublic struct Home: Instantiable {\n    public init("
		source += (0..<placeCount).map { "api\($0): any Api\($0)" }.joined(separator: ", ")
		source += ") {}\n\n"
		source += (0..<placeCount).map { "    @Instantiated let api\($0): any Api\($0)" }.joined(separator: "\n")
		source += "\n}"
		return source
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func seamSignatures(ofModuleWithPlaceCount placeCount: Int) async throws -> ModuleSeamSignatures {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [Self.seamSource(placeCount: placeCount)],
			buildCombinedOutput: true,
			filesToDelete: &filesToDelete,
			moduleMembershipArguments: ["--module-name", "Feature", "--package-name", "Shop"],
		)
		return try ModuleInfoFile(moduleInfoData: Data(contentsOf: URL(fileURLWithPath: output.writtenModuleInfoOutputPath))).seamSignatures
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsBackEachPlacesSiblings_whenPublicMockPlanWritesThemAsDifferences() async throws {
		// Twelve builders, whose places are stored in the order of their labels (`api0Builder`, `api10Builder`, `api11Builder`, `api1Builder`),
		// so that a place's lists differ from those of a place written long before it.
		let builderCount = 12
		let plan = try #require(try await publicMockPlans(ofModuleWithBuilderCount: builderCount).decoded.first)

		let labels = (0..<builderCount).map { "api\($0)" }
		let indicesInLabelOrder = (0..<builderCount).sorted { labels[$0] + "Builder" < labels[$1] + "Builder" }
		#expect(plan.holes.map(\.property.label) == indicesInLabelOrder.map { labels[$0] })
		for (hole, index) in zip(plan.holes, indicesInLabelOrder) {
			#expect(hole.fields.map(\.property.label) == Array(labels[..<index]), "fields of \(labels[index])")
			#expect(hole.fields.map(\.property.typeDescription.asSource) == (0..<index).map { "any Api\($0)" }, "fields of \(labels[index])")
			#expect(hole.enumPlace?.values.map(\.property.label) == Array(labels[..<index]), "values of \(labels[index])")
			#expect(hole.uncarriedDeclarations.map(\.property.label) == Array(labels[index...]), "declarations bound after \(labels[index])")
			#expect(hole.uncarriedDeclarations.map(\.builtAfter?.label) == [nil] + Array(repeating: labels[index], count: builderCount - index - 1), "declarations bound after \(labels[index])")
			#expect(hole.uncarriedDeclarations.map(\.labelsHeldAboveSeam) == labels[index...].map { [$0] }, "declarations bound after \(labels[index])")
		}
		// A place's fields, its case's payload and its scope's are one list, written in one slot, so they are one storage
		// once read: of the last place here, whose list is long enough to be written as a difference.
		func storage(_ fields: [SeamSignature.Hole.Field]) -> UnsafeRawPointer? {
			fields.withUnsafeBufferPointer { UnsafeRawPointer($0.baseAddress) }
		}
		let lastPlace = try #require(indicesInLabelOrder.firstIndex(of: builderCount - 1))
		let lastHole = plan.holes[lastPlace]
		#expect(lastHole.fields.count == builderCount - 1)
		#expect(try storage(#require(lastHole.enumPlace).values) == storage(lastHole.fields))
		#expect(try storage(#require(plan.scopeEnums[lastPlace].cases.first?.values).fields) == storage(lastHole.fields))
		#expect(plan.scopeEnums.count == builderCount)
		for (scopeEnum, index) in zip(plan.scopeEnums, indicesInLabelOrder) {
			let values = try #require(scopeEnum.cases.first?.values)
			#expect(values.fields.map(\.property.label) == Array(labels[..<index]), "case of \(labels[index])")
			#expect(values.labelsBoundLater == Set(labels[index...]), "case of \(labels[index])")
		}
	}

	// MARK: Private

	/// `café` with a precomposed `é` (U+00E9), the spelling Unicode Normalization Form C produces.
	private static let precomposedCafe = "caf\u{E9}"
	/// `café` with `e` followed by a combining acute accent (U+0301), the spelling Normalization Form D produces.
	private static let decomposedCafe = "cafe\u{301}"

	/// A type that forwards a value of `typeSource`.
	private static func deepSource(forwarding typeSource: String) -> String {
		"""
		@Instantiable
		public struct Deep: Instantiable {
		    public init(value: \(typeSource)) {
		        self.value = value
		    }

		    @Forwarded let value: \(typeSource)
		}
		"""
	}

	private static let upstreamServiceSource = """
	@Instantiable
	public struct UpstreamService: Instantiable {
	    public init() {}
	}
	"""

	private static let upstreamPublicMockSource = """
	@Instantiable(generateMock: .public)
	public struct UpstreamService: Instantiable {
	    init(store: Store) {
	        self.store = store
	    }

	    @Instantiated let store: Store
	}

	@Instantiable
	struct Store: Instantiable {
	    init() {}
	}
	"""

	private static let downstreamPublicMockCallerSource = """
	import Upstream

	@Instantiable(generateMock: true)
	public struct Screen: Instantiable {
	    public init(upstreamService: UpstreamService) {
	        self.upstreamService = upstreamService
	    }

	    @Instantiated let upstreamService: UpstreamService
	}
	"""

	private static let publicMockReceivingPackageTypeSource = """
	package struct Theme {}

	@Instantiable(generateMock: .public)
	public struct Home: Instantiable {
	    package init(theme: Theme?) {}

	    @Received(onlyIfAvailable: true) let theme: Theme?
	}
	"""

	private static let upstreamSeamSource = """
	@Instantiable(generateDependencyTree: true)
	public struct UpstreamSeam: Instantiable {
	    public init() {}
	}
	"""

	private static let downstreamSeamCallerSource = """
	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(upstreamSeam: UpstreamSeam) {
	        self.upstreamSeam = upstreamSeam
	    }

	    @Instantiated let upstreamSeam: UpstreamSeam
	}
	"""

	private static let downstreamRootSource = """
	@Instantiable(isRoot: true)
	public struct Root: Instantiable {
	    public init(upstreamService: UpstreamService) {
	        self.upstreamService = upstreamService
	    }

	    @Instantiated let upstreamService: UpstreamService
	}
	"""

	private var filesToDelete: [URL]

	private struct ScannedProject {
		let sourcePaths: [String]
		let swiftFileCSV: URL
		let projectRoot: URL
		let outputDirectory: URL
		let manifestFile: URL
		let scannedModuleInfo: CachedScannedModuleInfo

		var cacheURL: URL {
			scannedModuleInfoURL(forManifestPath: manifestFile.path)
		}

		func readCache() throws -> CachedScannedModuleInfo {
			try CachedScannedModuleInfo(scanCacheData: Data(contentsOf: cacheURL))
		}

		@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
		@discardableResult
		func scan() async throws -> CachedScannedModuleInfo {
			try await performScan(
				inputSourcesFile: swiftFileCSV.path,
				projectFilePaths: ProjectFilePaths(projectRoot: projectRoot.path),
				outputDirectory: outputDirectory.path,
				manifestFile: manifestFile.path,
			)
		}

		/// The bytes of the module `generate` returns, each string written where it is named, with every position.
		@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
		func generatedModuleBytes() async throws -> [UInt8] {
			let output = try await Generate.parse([
				swiftFileCSV.path,
				"--swift-manifest", manifestFile.path,
			]).generate()
			var writer = BinaryWriter.writingStringsInline()
			writer.write(output.module)
			return writer.bytes
		}

		@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
		func generate() async throws {
			try await Generate.parse([
				swiftFileCSV.path,
				"--swift-manifest", manifestFile.path,
			]).run()
		}

		/// Every file `generate` wrote, keyed by name.
		func generatedCode() throws -> [String: Data] {
			var generatedCode = [String: Data]()
			for fileName in try FileManager.default.contentsOfDirectory(atPath: outputDirectory.path) {
				generatedCode[fileName] = try Data(contentsOf: outputDirectory.appendingPathComponent(fileName))
			}
			return generatedCode
		}
	}

	/// The number of cases an enum's layout lists.
	/// The structs and enums `value` holds, as `reflectedStructuresAndEnumerations(in:)` finds them, except the storage
	/// of a property its layout lists as unwritten: a type held there that is no schema member, such as the box
	/// `Instantiable` keeps its rarely set fields in, holds fields written under their own names, so only the schema
	/// members it holds are cached values.
	private static func cachedStructuresAndEnumerations(in value: Any, isInsideUnwrittenProperty: Bool = false) -> [Any] {
		let mirror = Mirror(reflecting: value)
		let unwrittenProperties = unwrittenProperties(of: value)
		let nested = mirror.children.flatMap { child in
			cachedStructuresAndEnumerations(
				in: child.value,
				isInsideUnwrittenProperty: isInsideUnwrittenProperty || unwrittenProperties.contains(child.label ?? ""),
			)
		}
		guard mirror.displayStyle == .struct || mirror.displayStyle == .enum,
		      !isInsideUnwrittenProperty || value is any BinarySchemaMember
		else {
			return nested
		}
		return [value] + nested
	}

	/// The properties the layout of `value`'s type lists as unwritten, when it is a schema member's struct.
	private static func unwrittenProperties(of value: Any) -> [String] {
		func unwrittenProperties<Member: BinarySchemaMember>(ofMember _: Member) -> [String] {
			guard case let .structure(_, unwrittenProperties) = Member.binaryLayout else {
				return []
			}
			return unwrittenProperties
		}
		guard let member = value as? any BinarySchemaMember else {
			return []
		}
		return unwrittenProperties(ofMember: member)
	}

	private static func caseCount<Member: BinarySchemaMember>(of _: Member.Type) -> Int {
		switch Member.binaryLayout {
		case .structure:
			0
		case let .enumeration(cases):
			cases.count
		}
	}

	/// For each list, the index of the first list that holds its elements in the same storage, or its own index when it
	/// holds none.
	private static func indicesOfFirstListInSameStorage(_ lists: [[UInt64]]) -> [Int] {
		let storages = lists.map { list in list.withUnsafeBufferPointer { UnsafeRawPointer($0.baseAddress) } }
		return lists.indices.map { index in
			storages[index] == nil ? lists.firstIndex(of: lists[index]) ?? index : storages.firstIndex(of: storages[index]) ?? index
		}
	}

	/// `value` as a variable-length integer.
	private static func unsigned(_ value: UInt64) -> [UInt8] {
		var writer = BinaryWriter()
		writer.writeUnsigned(value)
		return writer.bytes
	}

	/// `value` with a string table holding the strings it writes.
	private static func encoded(_ value: some BinaryCodable) -> [UInt8] {
		var writer = BinaryWriter()
		writer.write(value)
		return writer.encoded
	}

	/// A sample value of `type` with a string table holding the strings it writes.
	private static func encodedSample(of type: any BinaryCodable.Type, isDistinct: Bool) throws -> [UInt8] {
		var writer = BinaryWriter()
		try old412_writeSample(of: type, isDistinct: isDistinct, to: &writer)
		return writer.encoded
	}

	private static func expectLayoutListsEveryStoredProperty<Member: BinarySchemaMember>(of value: Member) {
		guard case let .structure(fields, unwrittenProperties) = Member.binaryLayout else {
			Issue.record("\(Member.self) is a struct, but its layout lists cases")
			return
		}
		let fieldNames = fields.map(\.name)
		let storedProperties = Mirror(reflecting: value).children.map { $0.label ?? "" }

		#expect(storedProperties.filter { !fieldNames.contains($0) }.sorted() == unwrittenProperties.sorted(), "\(Member.self)")
	}

	/// Writes each field of `Member` with a sample value, one field in turn distinct from the rest, reads the
	/// bytes back as `Member`, and expects it to write the same bytes and to hold the distinct value in that field.
	private static func expectStructureLayoutMatchesCoder<Member: BinarySchemaMember>(of _: Member.Type) throws {
		switch Member.binaryLayout {
		case let .structure(fields, _):
			for distinctField in fields {
				var writer = BinaryWriter()
				try old412_writeFieldSamples(of: Member.self, fields: fields, to: &writer) { $0.name == distinctField.name }
				let bytes = writer.encoded
				let context = "\(Member.self) with a distinct \(distinctField.name)"
				let value: Member
				do {
					value = try old412_read(bytes)
				} catch {
					Issue.record("\(context) does not old412_read back: \(error)")
					continue
				}
				let fieldValue = try #require(value[keyPath: distinctField.keyPath] as? any BinaryCodable)

				#expect(encoded(value) == bytes, "\(context)")
				#expect(try encoded(fieldValue) == encodedSample(of: distinctField.type, isDistinct: true), "\(context)")
			}
		case .enumeration:
			break
		}
	}

	/// Writes each case of `Member` with a sample payload, one associated value in turn distinct from the rest,
	/// reads the bytes back as `Member`, and expects it to write the same bytes and to hold each associated value
	/// in the order and of the type the layout lists, with the distinct value where the layout puts it.
	private static func expectEnumerationLayoutMatchesCoder<Member: BinarySchemaMember>(of _: Member.Type) throws {
		switch Member.binaryLayout {
		case .structure:
			break
		case let .enumeration(cases):
			for (tag, layoutCase) in cases.enumerated() {
				for distinctIndex in layoutCase.payload.isEmpty ? [nil] : layoutCase.payload.indices.map(Optional.some) {
					var writer = BinaryWriter()
					writer.writeUnsigned(UInt64(tag))
					for (index, element) in layoutCase.payload.enumerated() {
						try old412_writeSample(of: element.type, isDistinct: index == distinctIndex, to: &writer)
					}
					let bytes = writer.encoded
					let context = "\(Member.self).\(layoutCase.name)" + (distinctIndex.map { " with associated value \($0) distinct" } ?? "")
					let value: Member
					do {
						value = try old412_read(bytes)
					} catch {
						Issue.record("\(context) does not old412_read back: \(error)")
						continue
					}
					let payload = Self.payload(of: value, laidOutAs: layoutCase)

					#expect(encoded(value) == bytes, "\(context)")
					#expect(payload.map { String(reflecting: type(of: $0.value)) } == layoutCase.payload.map { String(reflecting: $0.type) }, "\(context)")
					#expect(zip(layoutCase.payload, payload).allSatisfy { element, child in element.label == nil || element.label == child.label }, "\(context)")
					if let distinctIndex {
						let distinctValue = try #require(payload[distinctIndex].value as? any BinaryCodable)
						#expect(try encoded(distinctValue) == encodedSample(of: layoutCase.payload[distinctIndex].type, isDistinct: true), "\(context)")
					}
				}
			}
		}
	}

	/// The associated values `value` holds, in declaration order: a lone unlabeled value as itself, and any other
	/// payload as a tuple.
	private static func payload(of value: some BinarySchemaMember, laidOutAs layoutCase: BinaryLayoutCase) -> [Mirror.Child] {
		if let caseChild = Mirror(reflecting: value).children.first {
			if layoutCase.payload.count == 1, layoutCase.payload[0].label == nil {
				[(label: nil, value: caseChild.value)]
			} else {
				Array(Mirror(reflecting: caseChild.value).children)
			}
		} else {
			[]
		}
	}

	/// The body of the scan cache that holds `scannedModuleInfo`.
	private static func body(of scannedModuleInfo: CachedScannedModuleInfo) -> [UInt8] {
		var writer = BinaryWriter()
		writer.write(scannedModuleInfo)
		return writer.encoded
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func assertDumpThrows(
		_ expectedDescription: String,
		whenCacheIs rewrite: (Data) throws -> Data,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let project = try await scannedKitchenSinkProject()
		try rewrite(Data(contentsOf: project.cacheURL)).write(to: project.cacheURL)

		try assertDumpThrows(expectedDescription, project: project, sourceLocation: sourceLocation)
	}

	private func assertDumpThrows(
		_ expectedDescription: String,
		project: ScannedProject,
		sourceLocation: SourceLocation = #_sourceLocation,
	) throws {
		let command = try Dump.parse([project.cacheURL.path])
		do {
			_ = try command.json()
			Issue.record("Did not throw error!", sourceLocation: sourceLocation)
		} catch {
			#expect(expectedDescription == "\(error)", sourceLocation: sourceLocation)
		}
	}

	/// A project whose cache holds every shape the cache can hold: each kind of type description, dependency
	/// source, declaration, and access level, a mock declared in an extension, declarations nested in types and in
	/// an extension, imports kept as segments, files whose scans consulted compilation conditions, a dependency only an
	/// inactive clause declares, and files reached through `additionalDirectoriesToInclude`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func scannedKitchenSinkProject() async throws -> ScannedProject {
		let additionalDirectory = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		try FileManager.default.createDirectory(at: additionalDirectory, withIntermediateDirectories: true)
		filesToDelete.append(additionalDirectory)
		try """
		@Instantiable
		public struct AdditionalService: Instantiable {
		    public init() {}
		}
		""".write(to: additionalDirectory.appendingPathComponent("AdditionalService.swift"), atomically: true, encoding: .utf8)
		try """
		#if FEATURE
		@Instantiable
		public struct AdditionalFeature: Instantiable {
		    public init() {}
		}
		#endif
		""".write(to: additionalDirectory.appendingPathComponent("AdditionalFeature.swift"), atomically: true, encoding: .utf8)

		return try await scannedProject(files: [
			"SafeDIConfiguration.swift": """
			import SafeDI

			#SafeDIConfiguration(
			    additionalImportedModules: ["Extra"],
			    additionalDirectoriesToInclude: ["\(additionalDirectory.path)"],
			    additionalMocksToGenerate: ["Other"],
			    mockConditionalCompilation: nil,
			)
			""",
			"Kitchen.swift": """
			@preconcurrency import Foundation
			import struct Swift.Int
			#if FEATURE
			import FeatureKit
			#endif

			@Instantiable(isRoot: true, fulfillingAdditionalTypes: [KitchenProtocol.self], generatedInitializerAttributes: "@available(macOS 10.15, *)", mockAttributes: "@MainActor", generateMock: true)
			public final class Kitchen: Instantiable {
			    public init(
			        pantry kitchenPantry: Pantry,
			        stove: any Stove,
			        timer: Timer? = nil,
			        storage: Pantry?,
			        recipe: Recipe.Ingredient<String>,
			        mixers: [any Mixer & Sendable],
			        oven: Oven!,
			        shape: some Shape,
			        kitchenType: Kitchen.Type,
			        stoveProtocol: Stove.Protocol,
			        handler: @escaping @Sendable (Int, String) async throws -> Void,
			        nothing: (),
			        lookup: [String: Int],
			        pair: (first: Int, String),
			        unknown: ~Copyable,
			        variadicHandler: @escaping (Int...) throws(CancellationError) -> Void,
			        ovenFactory: Instantiator<Oven>,
			    ) {
			        pantry = kitchenPantry
			        self.stove = stove
			        self.timer = timer
			        self.storage = storage
			        self.recipe = recipe
			        self.mixers = mixers
			        self.oven = oven
			        self.shape = shape
			        self.kitchenType = kitchenType
			        self.stoveProtocol = stoveProtocol
			        self.handler = handler
			        self.nothing = nothing
			        self.lookup = lookup
			        self.pair = pair
			        self.unknown = unknown
			        self.variadicHandler = variadicHandler
			        self.ovenFactory = ovenFactory
			    }

			    @Instantiated let pantry: Pantry
			    @Instantiated(fulfilledByType: "GasStove", erasedToConcreteExistential: true) let stove: any Stove
			    @Received(onlyIfAvailable: true) let timer: Timer?
			    @Received(fulfilledByDependencyNamed: "pantry", ofType: Pantry.self, erasedToConcreteExistential: false, onlyIfAvailable: true) let storage: Pantry?
			    @Forwarded let recipe: Recipe.Ingredient<String>
			    @Received let mixers: [any Mixer & Sendable]
			    @Received let oven: Oven!
			    @Received let shape: some Shape
			    @Received let kitchenType: Kitchen.Type
			    @Received let stoveProtocol: Stove.Protocol
			    @Received let handler: @Sendable (Int, String) async throws -> Void
			    @Received let nothing: ()
			    @Received let lookup: [String: Int]
			    @Received let pair: (first: Int, String)
			    @Received let unknown: ~Copyable
			    @Received let variadicHandler: (Int...) throws(CancellationError) -> Void
			    @Instantiated let ovenFactory: Instantiator<Oven>
			}

			extension Kitchen {
			    struct SafeDIScope_Kitchen {}
			}
			""",
			"Pantry.swift": """
			@Instantiable(generateMock: .public, customMockName: "customMock")
			public struct Pantry: Instantiable {
			    public init() {}
			    public init(shelves: Int) {}
			    public static func customMock() -> Pantry {
			        Pantry()
			    }
			}
			""",
			"Oven.swift": """
			@Instantiable(generateDependencyTree: true)
			public actor Oven: Instantiable {
			    public init(level: Void) {
			        self.level = level
			    }

			    @Forwarded let level: Void
			}
			""",
			"Timer.swift": """
			#if FEATURE
			@Instantiable
			public struct FeatureTimer: Instantiable {
			    public init() {}
			}
			#endif

			@Instantiable
			public struct Clock: Instantiable {
			    public init() {}
			    #if FEATURE
			    @Received let alarm: Alarm
			    #endif
			}

			@Instantiable
			extension Timer: Instantiable {
			    public static func instantiate() -> Timer {
			        Timer()
			    }
			}
			""",
			"Broken.swift": """
			@Instantiable
			public struct Broken: Instantiable {
			    public init() {}
			    let value: = 1
			}
			""",
			"Workshop.swift": """
			@Instantiable
			open class Workshop: Instantiable {
			    public init() {}
			    package static func mock() -> Workshop {
			        Workshop()
			    }
			}

			@Instantiable
			struct Shed: Instantiable {
			    public init() {}
			    private static func mock() -> Shed {
			        Shed()
			    }
			}

			@Instantiable(conformsElsewhere: true)
			extension Garage {
			    fileprivate static func instantiate() -> Garage {
			        Garage()
			    }
			}

			@Instantiable(mockOnly: true)
			package extension Barn {
			    static func mock() -> Barn {
			        Barn()
			    }
			}

			public enum Farm {
			    struct Field {
			        @Instantiable
			        public struct Scarecrow: Instantiable {
			            public init() {}
			        }
			    }
			}

			public extension Farm {
			    @Instantiable
			    struct Tractor: Instantiable {
			        public init() {}
			    }
			}
			""",
		])
	}

	/// Writes `files` and scans them.
	/// - Parameters:
	///   - sourcesInsideProjectRoot: Whether the project root is the directory that holds `files`, so that scan names
	///     them relative to it, or another directory, so that scan names them as the CSV does.
	///   - reportsProjectRootThroughSymbolicLink: Whether the project root and the CSV's paths go through a symbolic link
	///     to the directory that holds `files`, as a script can report them, so that scan parses each file under the
	///     resolved root while the CSV spells it under the link.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func scannedProject(
		files: [String: String],
		sourcesInsideProjectRoot: Bool = true,
		reportsProjectRootThroughSymbolicLink: Bool = false,
	) async throws -> ScannedProject {
		let sourceDirectory = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		try FileManager.default.createDirectory(at: sourceDirectory, withIntermediateDirectories: true)
		let reportedSourceDirectory = if reportsProjectRootThroughSymbolicLink {
			TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		} else {
			sourceDirectory
		}
		if reportsProjectRootThroughSymbolicLink {
			try FileManager.default.createSymbolicLink(at: reportedSourceDirectory, withDestinationURL: sourceDirectory)
			filesToDelete.append(reportedSourceDirectory)
		}
		let projectRoot = if sourcesInsideProjectRoot {
			reportedSourceDirectory
		} else {
			TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		}
		var filePaths = [String]()
		for (fileName, content) in files.sorted(by: { $0.key < $1.key }) {
			try content.write(to: sourceDirectory.appendingPathComponent(fileName), atomically: true, encoding: .utf8)
			filePaths.append(reportedSourceDirectory.appendingPathComponent(fileName).path)
		}
		let swiftFileCSV = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		try filePaths.joined(separator: ",").write(to: swiftFileCSV, atomically: true, encoding: .utf8)
		let outputDirectory = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
		let manifestFile = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString + ".json")
		filesToDelete += [sourceDirectory, swiftFileCSV, outputDirectory, manifestFile]

		let scannedModuleInfo = try await performScan(
			inputSourcesFile: swiftFileCSV.path,
			projectFilePaths: ProjectFilePaths(projectRoot: projectRoot.path),
			outputDirectory: outputDirectory.path,
			manifestFile: manifestFile.path,
		)
		// Scan writes no cache for a module it could not old412_read back.
		let cacheURL = scannedModuleInfoURL(forManifestPath: manifestFile.path)
		if FileManager.default.fileExists(atPath: cacheURL.path) {
			filesToDelete.append(cacheURL)
		}
		return ScannedProject(
			sourcePaths: filePaths,
			swiftFileCSV: swiftFileCSV,
			projectRoot: projectRoot,
			outputDirectory: outputDirectory,
			manifestFile: manifestFile,
			scannedModuleInfo: scannedModuleInfo,
		)
	}
}

// MARK: - Samples

/// A type whose value tests can make from the type alone, so that each field of a layout can be written with a value
/// that differs from every other field's.
private protocol Old412BinarySample: BinaryCodable {
	/// A value of this type. A distinct value and one that is not distinct are written as different bytes.
	static func sample(isDistinct: Bool) throws -> Self
}

/// Writes a sample value of `type`, which every type a cached struct or enum writes must provide.
private func old412_writeSample(of type: any BinaryCodable.Type, isDistinct: Bool, to writer: inout BinaryWriter) throws {
	guard let sampleType = type as? any Old412BinarySample.Type else {
		throw Old412MissingSampleError(typeName: String(reflecting: type))
	}
	let sample = try sampleType.sample(isDistinct: isDistinct)
	writer.write(sample)
}

/// Writes a sample of each of `fields` as `Member`'s coder writes them: a struct that writes field flags writes them
/// first, and each optional and Boolean field as a flag.
private func old412_writeFieldSamples<Member: BinarySchemaMember>(
	of _: Member.Type,
	fields: [BinaryLayoutField<Member>],
	to writer: inout BinaryWriter,
	isDistinct: (BinaryLayoutField<Member>) -> Bool,
) throws {
	if Member.writesFieldFlags {
		var flags = BinaryFieldFlags()
		let fieldsStart = writer.startFields()
		for field in fields {
			if field.isAbsentWhenEmpty {
				guard let listType = field.type as? any Old412BinaryAbsentWhenEmptySample.Type else {
					throw Old412MissingSampleError(typeName: String(reflecting: field.type))
				}
				try listType.writeAbsentWhenEmptySample(isDistinct: isDistinct(field), to: &writer, flags: &flags)
			} else if let flaggedType = field.type as? any Old412BinaryFlaggedSample.Type {
				try flaggedType.writeFlaggedSample(isDistinct: isDistinct(field), to: &writer, flags: &flags)
			} else {
				try old412_writeSample(of: field.type, isDistinct: isDistinct(field), to: &writer)
			}
		}
		writer.finishFields(flags, startingAt: fieldsStart)
	} else {
		for field in fields {
			try old412_writeSample(of: field.type, isDistinct: isDistinct(field), to: &writer)
		}
	}
}

/// A type a struct that writes field flags writes as a flag: a Boolean, or an optional's presence before its value.
private protocol Old412BinaryFlaggedSample {
	static func writeFlaggedSample(isDistinct: Bool, to writer: inout BinaryWriter, flags: inout BinaryFieldFlags) throws
}

extension Bool: Old412BinaryFlaggedSample {
	fileprivate static func writeFlaggedSample(isDistinct: Bool, to _: inout BinaryWriter, flags: inout BinaryFieldFlags) {
		flags.append(sample(isDistinct: isDistinct))
	}
}

extension Optional: Old412BinaryFlaggedSample where Wrapped: Old412BinarySample {
	fileprivate static func writeFlaggedSample(isDistinct: Bool, to writer: inout BinaryWriter, flags: inout BinaryFieldFlags) throws {
		try writer.writeOptional(sample(isDistinct: isDistinct), flaggedIn: &flags)
	}
}

/// A list a struct that writes field flags writes as a flag alone when it is empty.
private protocol Old412BinaryAbsentWhenEmptySample {
	static func writeAbsentWhenEmptySample(isDistinct: Bool, to writer: inout BinaryWriter, flags: inout BinaryFieldFlags) throws
}

extension Array: Old412BinaryAbsentWhenEmptySample where Element: Old412BinarySample {
	fileprivate static func writeAbsentWhenEmptySample(isDistinct: Bool, to writer: inout BinaryWriter, flags: inout BinaryFieldFlags) throws {
		try writer.writeAbsentWhenEmpty(sample(isDistinct: isDistinct), flaggedIn: &flags)
	}
}

/// The value `bytes`, which ``BinaryWriter/encoded`` produced, hold.
private func old412_read<Value: BinaryCodable>(_ bytes: [UInt8]) throws -> Value {
	try bytes.withUnsafeBytes { bytes in
		var reader = try BinaryReader(bytes: bytes)
		let value: Value = try reader.read()
		try reader.finish()
		return value
	}
}

private struct Old412MissingSampleError: Error, CustomStringConvertible {
	let typeName: String

	var description: String {
		"\(typeName) has no sample value: conform it to `Old412BinarySample`"
	}
}

private struct Old412TooFewCasesError: Error, CustomStringConvertible {
	let typeName: String

	var description: String {
		"\(typeName) has too few cases for a distinct sample value"
	}
}

extension Old412BinarySample where Self: BinarySchemaMember {
	/// A struct whose fields all hold distinct values or all do not, or an enum's second case or first case,
	/// with an associated value that is not distinct, which keeps a sample of a type that contains itself finite.
	static func sample(isDistinct: Bool) throws -> Self {
		var writer = BinaryWriter()
		switch binaryLayout {
		case let .structure(fields, _):
			try old412_writeFieldSamples(of: Self.self, fields: fields, to: &writer) { _ in isDistinct }
		case let .enumeration(cases):
			let tag = isDistinct ? 1 : 0
			guard cases.indices.contains(tag) else {
				throw Old412TooFewCasesError(typeName: String(reflecting: Self.self))
			}
			writer.writeUnsigned(UInt64(tag))
			for element in cases[tag].payload {
				try old412_writeSample(of: element.type, isDistinct: false, to: &writer)
			}
		}
		return try old412_read(writer.encoded)
	}
}

extension String: Old412BinarySample {
	fileprivate static func sample(isDistinct: Bool) -> String {
		isDistinct ? "distinct" : ""
	}
}

extension Int: Old412BinarySample {
	fileprivate static func sample(isDistinct: Bool) -> Int {
		isDistinct ? 1 : 0
	}
}

extension UInt64: Old412BinarySample {
	fileprivate static func sample(isDistinct: Bool) -> UInt64 {
		isDistinct ? 1 : 0
	}
}

extension Int64: Old412BinarySample {
	fileprivate static func sample(isDistinct: Bool) -> Int64 {
		isDistinct ? 1 : 0
	}
}

extension Bool: Old412BinarySample {
	fileprivate static func sample(isDistinct: Bool) -> Bool {
		isDistinct
	}
}

extension Optional: Old412BinarySample where Wrapped: Old412BinarySample {
	fileprivate static func sample(isDistinct: Bool) throws -> Wrapped? {
		isDistinct ? try Wrapped.sample(isDistinct: false) : nil
	}
}

extension BinarySharingSignatureValues: Old412BinarySample where Value: Old412BinarySample {
	fileprivate static func sample(isDistinct: Bool) throws -> BinarySharingSignatureValues<Value> {
		try BinarySharingSignatureValues(Value.sample(isDistinct: isDistinct))
	}
}

extension BinaryShared: Old412BinarySample where Value: Old412BinarySample {
	fileprivate static func sample(isDistinct: Bool) throws -> BinaryShared<Value> {
		try BinaryShared(Value.sample(isDistinct: isDistinct))
	}
}

extension Array: Old412BinarySample where Element: Old412BinarySample {
	fileprivate static func sample(isDistinct: Bool) throws -> [Element] {
		isDistinct ? [try Element.sample(isDistinct: false)] : []
	}
}

extension Dictionary: Old412BinarySample where Key: Old412BinarySample & Comparable, Value: Old412BinarySample {
	fileprivate static func sample(isDistinct: Bool) throws -> [Key: Value] {
		isDistinct ? [try Key.sample(isDistinct: false): try Value.sample(isDistinct: false)] : [:]
	}
}

extension Set: Old412BinarySample where Element: Old412BinarySample & Comparable {
	fileprivate static func sample(isDistinct: Bool) throws -> Set<Element> {
		isDistinct ? [try Element.sample(isDistinct: false)] : []
	}
}

extension CachedScannedModuleInfo: Old412BinarySample {}
extension AdditionalDirectory: Old412BinarySample {}
extension ScannedInput: Old412BinarySample {}
extension FileModificationStamp: Old412BinarySample {}
extension CachedFileScan: Old412BinarySample {}
extension FileScan: Old412BinarySample {}
extension OutputFileDeclarations: Old412BinarySample {}
extension ModuleInfo: Old412BinarySample {}
extension ModuleInfoFile: Old412BinarySample {}
extension ModuleDeclaredTypes: Old412BinarySample {}
extension ModuleProjection: Old412BinarySample {}
extension ModuleInfoView: Old412BinarySample {}
extension ViewedModuleIdentity: Old412BinarySample {}
extension ViewedModule: Old412BinarySample {}
extension ViewedModuleReference: Old412BinarySample {}
extension ImportStatement: Old412BinarySample {}
extension FileVisitor.ImportSegment: Old412BinarySample {}
extension ConditionalCompilationDecision: Old412BinarySample {}
extension KeptPlainTypeNames: Old412BinarySample {}
extension SafeDIConfiguration: Old412BinarySample {}
extension Instantiable: Old412BinarySample {}
extension Instantiable.DeclarationType: Old412BinarySample {}
extension Instantiable.DependencyLabelInUnselectedClause: Old412BinarySample {}
extension PlainTypeDeclaration: Old412BinarySample {}
extension ReservedTypeNameDeclaration: Old412BinarySample {}
extension MockGeneration: Old412BinarySample {}
extension AccessDeclaration: Old412BinarySample {}
extension AccessLevel: Old412BinarySample {}
extension Initializer: Old412BinarySample {}
extension Initializer.Argument: Old412BinarySample {}
extension Dependency: Old412BinarySample {}
extension Dependency.Source: Old412BinarySample {}
extension Dependency.SourceRange: Old412BinarySample {}
extension Dependency.DeclarationLocation: Old412BinarySample {}
extension Property: Old412BinarySample {}
extension TypeDescription: Old412BinarySample {}
extension TypeDescription.VoidSpelling: Old412BinarySample {}
extension TypeDescription.TupleElement: Old412BinarySample {}
extension UnorderedEquatingCollection: Old412BinarySample where Element: Old412BinarySample {}
extension StoredSeamSignature: Old412BinarySample {}
extension ModuleSeamSignatures: Old412BinarySample {}
extension ModulePublicMockPlans: Old412BinarySample {}
extension StoredPublicMockPlan: Old412BinarySample {}
extension StoredPublicMockPlan.Parameter: Old412BinarySample {}
extension StoredPublicMockPlan.Role: Old412BinarySample {}
extension StoredPublicMockPlan.NestedOmission: Old412BinarySample {}
extension StoredPublicMockPlan.Receiver: Old412BinarySample {}

extension BinaryEncoding: Old412BinarySample {
	fileprivate static func sample(isDistinct: Bool) throws -> BinaryEncoding {
		BinaryEncoding(bytes: isDistinct ? [1] : [])
	}
}

extension SeamSignature: Old412BinarySample {}
extension SeamSignature.Receiver: Old412BinarySample {}
extension SeamSignature.NestedSeamCall: Old412BinarySample {}
extension SeamSignature.Parameter: Old412BinarySample {}
extension SeamSignature.Parameter.Deferral: Old412BinarySample {}
extension SeamSignature.Hole: Old412BinarySample {}
extension SeamSignature.Hole.Field: Old412BinarySample {}
extension SeamSignature.Hole.Field.SeamParameterOrigin: Old412BinarySample {}
extension SeamSignature.Hole.UncarriedDeclaration: Old412BinarySample {}
extension SeamSignature.Hole.UncarriedDeclaration.Reason: Old412BinarySample {}
extension SeamSignature.Hole.UncarriedDeclaration.SendableFunction: Old412BinarySample {}
extension SeamSignature.Hole.UncarriedDeclaration.AliasOrigin: Old412BinarySample {}
extension SeamSignature.Hole.UncarriedDeclaration.CycleParameterOrigin: Old412BinarySample {}
extension SeamSignature.Hole.UncarriedDeclaration.PresentedPlace: Old412BinarySample {}
extension SeamSignature.Hole.CycleReentryDeclaration: Old412BinarySample {}
extension SeamSignature.Hole.ReenteringCallDeclaration: Old412BinarySample {}
extension SeamSignature.Hole.FieldOfReenteringPlace: Old412BinarySample {}
extension SeamSignature.Hole.ReenteringPlaceField: Old412BinarySample {}
extension SeamSignature.Hole.DeclarationHiddenByField: Old412BinarySample {}
extension SeamSignature.Hole.PathType: Old412BinarySample {}
extension SeamSignature.Hole.EnumPlace: Old412BinarySample {}
extension SeamSignature.Hole.RouteStep: Old412BinarySample {}
extension SeamSignature.Hole.RouteStep.Values: Old412BinarySample {}
extension SeamSignature.Hole.RouteStep.InnerScope: Old412BinarySample {}
extension SeamSignature.Hole.DeclaredProperty: Old412BinarySample {}
extension SeamSignature.Hole.Site: Old412BinarySample {}
extension SeamSignature.HoleType: Old412BinarySample {}
extension SeamSignature.ScopeEnum: Old412BinarySample {}
extension SeamSignature.ScopeEnum.Key: Old412BinarySample {}
extension SeamSignature.ScopeEnum.Values: Old412BinarySample {}
extension SeamSignature.ScopeEnum.Case: Old412BinarySample {}
extension SeamSignature.ScopeEnum.Case.Kind: Old412BinarySample {}
extension SeamSignature.Builder: Old412BinarySample {}
extension TypeAccessProof.Cause: Old412BinarySample {}
extension TypeAccessProof.Prover: Old412BinarySample {}
extension TypeAccessProof.MemberKind: Old412BinarySample {}
extension ModuleIdentity: Old412BinarySample {}
extension AccessRequirement: Old412BinarySample {}

/// A place's uncarried declarations, written as a seam signature writes them.
private struct Old412DeclarationsWrittenAsDifference: BinaryCodable {
	init(declarations: [SeamSignature.Hole.UncarriedDeclaration]) {
		self.declarations = declarations
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		declarations = try SeamSignature.Hole.UncarriedDeclaration.listReadAsDifference(from: &reader)
	}

	let declarations: [SeamSignature.Hole.UncarriedDeclaration]

	func write(to writer: inout BinaryWriter) {
		SeamSignature.Hole.UncarriedDeclaration.writeAsDifference(declarations, to: &writer)
	}
}

/// A list written as its difference from one written before it (`BinaryWriter.writeDifference(of:in:)`).
private struct Old412ListWrittenAsDifference: BinaryCodable, Equatable {
	init(list: [String]) {
		self.list = list
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		list = try reader.readDifference(in: .labelsBoundLater)
	}

	let list: [String]

	func write(to writer: inout BinaryWriter) {
		writer.writeDifference(of: list, in: .labelsBoundLater)
	}
}

/// How many times the elements that share it were written.
private final class Old412WriteCount {
	private(set) var count = 0

	func increment() {
		count += 1
	}
}

/// An element that counts each time it is written, so that a test can tell a value the writer wrote to compare it from
/// one the writer knew by its storage. Two elements are equal when their names are.
private struct Old412CountedElement: BinaryCodable, Hashable {
	init(name: String, writes: Old412WriteCount) {
		self.name = name
		self.writes = writes
	}

	init(readingFrom reader: inout BinaryReader) throws(BinaryDecodingError) {
		name = try reader.readString()
		writes = Old412WriteCount()
	}

	let name: String
	let writes: Old412WriteCount

	func write(to writer: inout BinaryWriter) {
		writes.increment()
		writer.writeString(name)
	}

	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.name == rhs.name
	}

	func hash(into hasher: inout Hasher) {
		hasher.combine(name)
	}
}
