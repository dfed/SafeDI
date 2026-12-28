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
import Testing
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Node records of filled calls (`NodeRecordsObservation.recordsFilledCalls`) lay out a fill that is handed a seam's
/// deferred parameter's memo, which it binds or takes as the memo and whose instance its tree reads, as the tree writes it.
/// A fill handed a memo where a `@Sendable` function is involved keeps its tree (`NodeRecordRefusal.fillHandedSendableMemo`).
/// One whose world answers a finding is refused for it (`NodeRecordRefusal.fillFinding`), so the world reports it in the
/// tree's place.
struct Old412SafeDIToolNodeRecordsHandedMemoTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsHandedMemosInWorkLinearInTheSeamCalls_whenRootMakesManyFilledCalls() async throws {
		// `Root` makes n calls of the seam `S`, each filling its place `api`: the records of each filled call read the memos
		// handed each of its fills once, so the work per call stays the same from 10 calls to 20 and 40.
		var workPerCall = [Double]()
		for callCount in [10, 20, 40] {
			let workTotals = GenerationWorkTotals()
			var filesMade = [URL]()
			_ = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
					try await GenerationWork.$observer.withValue(workTotals.observer) {
						try await executeSafeDIToolMultiModuleTest(modules: Self.modulesOfRootMakingFilledCalls(count: callCount), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
					}
				}
			}
			filesToDelete += filesMade
			var work = 0
			for counted in workTotals.recorded where counted.step == .readingHandedMemosOfFilledCall {
				work += counted.elementCount
			}
			workPerCall.append(Double(work) / Double(callCount))
		}
		#expect(workPerCall.allSatisfy { $0 > 0 })
		#expect(workPerCall.allSatisfy { $0 <= workPerCall[0] * 1.1 }, "work per call at 10, 20 and 40 calls: \(workPerCall)")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsCallersInWorkLinearInTheSeamCalls_whenRootMakesManyFilledCalls() async throws {
		// `Root` makes n calls of the seam `S`, each filling its place `api`. A world maps its variants to their callers once
		// for all of its filled calls, for the sources of their fills' caller reads and for the calls enclosing each, and
		// numbers the labels each declaration declares itself once beside it, so each step's work per call stays the same
		// from 10 calls to 20 and 40. Made for each call, either grew with the calls times the world.
		let steps: [GenerationWork.Step] = [.findingCallersOfVariants, .indexingOwnDeclarationsByLabel]
		var workPerCallByStep = [GenerationWork.Step: [Double]]()
		for callCount in [10, 20, 40] {
			let workTotals = GenerationWorkTotals()
			var filesMade = [URL]()
			_ = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
				try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
					try await GenerationWork.$observer.withValue(workTotals.observer) {
						try await executeSafeDIToolMultiModuleTest(modules: Self.modulesOfRootMakingFilledCalls(count: callCount), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade)
					}
				}
			}
			filesToDelete += filesMade
			var workByStep = [GenerationWork.Step: Int]()
			for counted in workTotals.recorded where steps.contains(counted.step) {
				workByStep[counted.step, default: 0] += counted.elementCount
			}
			for step in steps {
				workPerCallByStep[step, default: []].append(Double(workByStep[step, default: 0]) / Double(callCount))
			}
		}
		for step in steps {
			let workPerCall = workPerCallByStep[step, default: []]
			#expect(workPerCall.count == 3 && workPerCall.allSatisfy { $0 > 0 }, "\(step.rawValue): \(workPerCall)")
			#expect(workPerCall.allSatisfy { $0 <= workPerCall[0] * 1.1 }, "\(step.rawValue) work per call at 10, 20 and 40 calls: \(workPerCall)")
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects `root`, laid out from node records, to equal its tree.
	private static func expectLaidOut(_ reports: [NodeRecordsReport], root: String, sourceLocation: SourceLocation = #_sourceLocation) {
		let rootReports = reports.filter { $0.root == root }
		#expect(rootReports.map(\.refusal) == [nil], sourceLocation: sourceLocation)
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true], sourceLocation: sourceLocation)
		let outcomes = rootReports.map { NodeRecordsChecks.outcome(of: $0) }
		#expect(outcomes.map(\.differences) == [[]], sourceLocation: sourceLocation)
		#expect(outcomes.map(\.approvedEntries) == [[]], sourceLocation: sourceLocation)
	}

	/// `HoleSeam`, whose `HoleOwner` case hands its deferred `holeTangleMark` and whose `HoleStager` route to `HoleStageOwner`
	/// hands nothing, both filled by `HoleImpl`, and `Root0`, which builds `HoleOuter` and declares no `holeTangleMark`.
	private static var fillOfCaseHandingNothingModules: [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContentByFilePath: [
				"HoleBadge.swift": """
				import SafeDI
				@Instantiable
				public final class HoleBadge: Instantiable, @unchecked Sendable {
					public init(holeService: any HoleTrackerService) {
						self.holeService = holeService
					}

					@Instantiated let holeService: any HoleTrackerService
				}
				""",
				"HoleInner2.swift": """
				import SafeDI
				@Instantiable(generateDependencyTree: true)
				public final class HoleInner2: Instantiable, @unchecked Sendable {
					public init(holeBadgeBuilder: Instantiator<HoleBadge>) {
						self.holeBadgeBuilder = holeBadgeBuilder
					}

					@Instantiated let holeBadgeBuilder: Instantiator<HoleBadge>
				}
				""",
				"HoleOuter.swift": """
				import SafeDI
				@Instantiable(generateDependencyTree: true)
				public final class HoleOuter: Instantiable, @unchecked Sendable {
					public init(holeSeam: HoleSeam) {
						self.holeSeam = holeSeam
					}

					@Instantiated let holeSeam: HoleSeam
				}
				""",
				"HoleOwner.swift": """
				import SafeDI
				@Instantiable
				public final class HoleOwner: Instantiable, @unchecked Sendable {
					public init(holeService: any HoleService) {
						self.holeService = holeService
					}

					@Instantiated let holeService: any HoleService
				}
				""",
				"HoleSeam.swift": """
				import SafeDI
				@Instantiable(generateDependencyTree: true)
				public final class HoleSeam: Instantiable, @unchecked Sendable {
					public init(holeOwnerBuilder: Instantiator<HoleOwner>, holeStagerBuilder: SendableInstantiator<HoleStager>, holeTangleTValue: HoleTangleT) {
						self.holeOwnerBuilder = holeOwnerBuilder
						self.holeStagerBuilder = holeStagerBuilder
						self.holeTangleTValue = holeTangleTValue
					}

					@Instantiated let holeOwnerBuilder: Instantiator<HoleOwner>
					@Instantiated let holeStagerBuilder: SendableInstantiator<HoleStager>
					@Instantiated let holeTangleTValue: HoleTangleT
				}

				public protocol HoleService: Sendable {}

				public protocol HoleTrackerService: Sendable {}

				#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)
				""",
				"HoleStageOwner.swift": """
				import SafeDI
				@Instantiable
				public final class HoleStageOwner: Instantiable, @unchecked Sendable {
					public init(holeService: any HoleService) {
						self.holeService = holeService
					}

					@Instantiated let holeService: any HoleService
				}
				""",
				"HoleStager.swift": """
				import SafeDI
				@Instantiable(generateDependencyTree: true)
				public final class HoleStager: Instantiable, @unchecked Sendable {
					public init(holeStageOwnerBuilder: SendableInstantiator<HoleStageOwner>) {
						self.holeStageOwnerBuilder = holeStageOwnerBuilder
					}

					@Instantiated let holeStageOwnerBuilder: SendableInstantiator<HoleStageOwner>
				}
				""",
				"HoleTangleC.swift": """
				import SafeDI
				@Instantiable
				public final class HoleTangleC: Instantiable, @unchecked Sendable {
					public init(holeTangleT: Instantiator<HoleTangleT>) {
						self.holeTangleT = holeTangleT
					}

					@Instantiated let holeTangleT: Instantiator<HoleTangleT>
				}
				""",
				"HoleTangleMark.swift": """
				import SafeDI
				@Instantiable
				public final class HoleTangleMark: Instantiable, @unchecked Sendable {
					public init() {}
				}
				""",
				"HoleTangleReader.swift": """
				import SafeDI
				@Instantiable
				public final class HoleTangleReader: Instantiable, @unchecked Sendable {
					public init(holeTangleMark: HoleTangleMark?) {
						self.holeTangleMark = holeTangleMark
					}

					@Received(onlyIfAvailable: true) let holeTangleMark: HoleTangleMark?
				}
				""",
				"HoleTangleT.swift": """
				import SafeDI
				@Instantiable
				public final class HoleTangleT: Instantiable, @unchecked Sendable {
					public init(holeTangleReader: HoleTangleReader, holeTangleC: Instantiator<HoleTangleC>, holeTangleService: any HoleTangleService) {
						self.holeTangleReader = holeTangleReader
						self.holeTangleC = holeTangleC
						self.holeTangleService = holeTangleService
					}

					@Instantiated let holeTangleReader: HoleTangleReader
					@Instantiated let holeTangleC: Instantiator<HoleTangleC>
					@Instantiated let holeTangleService: any HoleTangleService
				}

				public protocol HoleTangleService: Sendable {}
				""",
			]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: [
				"HoleImpl.swift": """
				import SafeDI
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [HoleService.self])
				public final class HoleImpl: Instantiable, @unchecked Sendable, HoleService {
					package init(holeInner2: HoleInner2) {
						self.holeInner2 = holeInner2
					}

					@Instantiated let holeInner2: HoleInner2
				}
				""",
				"HoleTangleImpl.swift": """
				import SafeDI
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [HoleTangleService.self])
				public final class HoleTangleImpl: Instantiable, @unchecked Sendable, HoleTangleService {
					public init() {
					}

				}
				""",
				"HoleTrackerImpl.swift": """
				import SafeDI
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [HoleTrackerService.self])
				public final class HoleTrackerImpl: Instantiable, @unchecked Sendable, HoleTrackerService {
					public init(holeSeamBuilder: Instantiator<HoleSeam>) {
						self.holeSeamBuilder = holeSeamBuilder
					}

					@Instantiated let holeSeamBuilder: Instantiator<HoleSeam>
				}
				""",
				"Root0.swift": """
				import SafeDI
				import Feature

				@Instantiable(isRoot: true)
				public final class Root0: Instantiable {
					init(holeOuter: HoleOuter) {
						self.holeOuter = holeOuter
					}

					@Instantiated let holeOuter: HoleOuter
				}
				""",
			], dependencies: ["Feature"]),
		]
	}

	/// `HoleSeam`, whose `HoleOwner` case hands its deferred `holeLogger`, filled by `HoleImpl`, which builds `HoleLoggerReader`,
	/// a reader of `holeLogger`, in a `SendableInstantiator` and calls `HoleSeam` again beneath `HoleInner2`'s fill.
	private static var fillReadingMemoInsideSendableBuilderModules: [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContentByFilePath: [
				"HoleBadge.swift": """
				import SafeDI
				@Instantiable
				public final class HoleBadge: Instantiable, @unchecked Sendable {
					public init(holeService: any HoleTrackerService) {
						self.holeService = holeService
					}

					@Instantiated let holeService: any HoleTrackerService
				}
				""",
				"HoleInner2.swift": """
				import SafeDI
				@Instantiable(generateDependencyTree: true)
				public final class HoleInner2: Instantiable, @unchecked Sendable {
					public init(holeBadgeBuilder: Instantiator<HoleBadge>) {
						self.holeBadgeBuilder = holeBadgeBuilder
					}

					@Instantiated let holeBadgeBuilder: Instantiator<HoleBadge>
				}
				""",
				"HoleLogger.swift": """
				import SafeDI
				@Instantiable
				public final class HoleLogger: Instantiable, @unchecked Sendable {
					public init() {}
				}
				""",
				"HoleOuter.swift": """
				import SafeDI
				@Instantiable(generateDependencyTree: true)
				public final class HoleOuter: Instantiable, @unchecked Sendable {
					public init(holeSeam: HoleSeam) {
						self.holeSeam = holeSeam
					}

					@Instantiated let holeSeam: HoleSeam
				}
				""",
				"HoleOwner.swift": """
				import SafeDI
				@Instantiable
				public final class HoleOwner: Instantiable, @unchecked Sendable {
					public init(holeLogger: HoleLogger?, holeService: any HoleService) {
						self.holeLogger = holeLogger
						self.holeService = holeService
					}

					@Received(onlyIfAvailable: true) let holeLogger: HoleLogger?
					@Instantiated let holeService: any HoleService
				}
				""",
				"HoleSeam.swift": """
				import SafeDI
				@Instantiable(generateDependencyTree: true)
				public final class HoleSeam: Instantiable, @unchecked Sendable {
					public init(holeOwnerBuilder: Instantiator<HoleOwner>) {
						self.holeOwnerBuilder = holeOwnerBuilder
					}

					@Instantiated let holeOwnerBuilder: Instantiator<HoleOwner>
				}

				public protocol HoleService: Sendable {}

				public protocol HoleTrackerService: Sendable {}

				#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)
				""",
			]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: [
				"HoleImpl.swift": """
				import SafeDI
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [HoleService.self])
				public final class HoleImpl: Instantiable, @unchecked Sendable, HoleService {
					package init(holeInner2: HoleInner2, holeLoggerReaderBuilder: SendableInstantiator<HoleLoggerReader>) {
						self.holeInner2 = holeInner2
						self.holeLoggerReaderBuilder = holeLoggerReaderBuilder
					}

					@Instantiated let holeInner2: HoleInner2
					@Instantiated let holeLoggerReaderBuilder: SendableInstantiator<HoleLoggerReader>
				}
				""",
				"HoleLoggerReader.swift": """
				import SafeDI
				import Feature

				@Instantiable
				public final class HoleLoggerReader: Instantiable, @unchecked Sendable {
					public init(holeLogger: HoleLogger?) {
						self.holeLogger = holeLogger
					}

					@Received(onlyIfAvailable: true) let holeLogger: HoleLogger?
				}
				""",
				"HoleTrackerImpl.swift": """
				import SafeDI
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [HoleTrackerService.self])
				public final class HoleTrackerImpl: Instantiable, @unchecked Sendable, HoleTrackerService {
					public init(holeSeamBuilder: Instantiator<HoleSeam>) {
						self.holeSeamBuilder = holeSeamBuilder
					}

					@Instantiated let holeSeamBuilder: Instantiator<HoleSeam>
				}
				""",
				"Root0.swift": """
				import SafeDI
				import Feature

				@Instantiable(isRoot: true)
				public final class Root0: Instantiable {
					init(holeOuter: HoleOuter) {
						self.holeOuter = holeOuter
					}

					@Instantiated let holeOuter: HoleOuter
				}
				""",
			], dependencies: ["Feature"]),
		]
	}

	/// `SafeDIToolSeamPassedUpDeferredFieldTests.tokenModules(isRequired: true)`, with `Inner` building `Reader` in a
	/// `SendableInstantiator`, so that it defers `token` as a `@Sendable` closure.
	/// `carriedWrapperModules` with `Inner`'s `Leaf` also receiving `badge`, which nothing builds, and `GizmoImpl`, which
	/// reads `Outer`'s `LazilyInstantiated<Token>` alone, building `SendReader`, which receives `badge` under another label as
	/// a `SendableLazilyInstantiated`, filled by `Feature`'s seam `Hub`.
	private static var placeWrapperBesideSendableBadgeModules: [ModuleFixture] {
		SafeDIToolSeamCarriedWrapperReadTests.carriedWrapperModules(outerWrapper: "LazilyInstantiated", innerDefersSendable: false, fillingSeam: true)
			.filter { $0.name != "App" }
			.map { module in
				ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContent: module.swiftFileContent.map {
					$0
						.replacingOccurrences(of: """
						public init(token: Token) { self.token = token }
							@Received public let token: Token
						""", with: """
						public init(token: Token, badge: Badge) { self.token = token; self.badge = badge }
							@Received public let token: Token
							@Received public let badge: Badge
						""")
						.replacingOccurrences(of: """
						public final class Token: Instantiable, @unchecked Sendable {
							public init() {}
						}
						""", with: """
						public final class Token: Instantiable, @unchecked Sendable {
							public init() {}
						}

						@Instantiable
						public final class Badge: Instantiable, @unchecked Sendable {
							public init() {}
						}
						""")
						.replacingOccurrences(of: """
						@Instantiable(fulfillingAdditionalTypes: [Gizmo.self])
						public final class GizmoImpl: Instantiable, Gizmo, @unchecked Sendable {
							public init(token: LazilyInstantiated<Token>) { self.token = token }
							@Received public let token: LazilyInstantiated<Token>
						}
						""", with: """
						@Instantiable
						public final class SendReader: Instantiable, @unchecked Sendable {
							public init(other: SendableLazilyInstantiated<Badge>) { self.other = other }
							@Received(fulfilledByDependencyNamed: "badge", ofType: SendableLazilyInstantiated<Badge>.self) public let other: SendableLazilyInstantiated<Badge>
						}

						@Instantiable(fulfillingAdditionalTypes: [Gizmo.self])
						public final class GizmoImpl: Instantiable, Gizmo, @unchecked Sendable {
							public init(token: LazilyInstantiated<Token>, sendReader: SendReader) { self.token = token; self.sendReader = sendReader }
							@Received public let token: LazilyInstantiated<Token>
							@Instantiated public let sendReader: SendReader
						}
						""")
				}, dependencies: module.dependencies)
			}
	}

	private static var sendableTokenModules: [ModuleFixture] {
		var modules = SafeDIToolSeamPassedUpDeferredFieldTests.tokenModules(isRequired: true)
		let feature = modules[1]
		modules[1] = ModuleFixture(name: feature.name, packageName: feature.packageName, swiftFileContent: [feature.swiftFileContent[0]
				.replacingOccurrences(of: "public final class Reader: Instantiable {", with: "public final class Reader: Instantiable, Sendable {")
				.replacingOccurrences(of: "public init(reader: Reader, serviceBuilder:", with: "public init(reader: SendableInstantiator<Reader>, serviceBuilder:")
				.replacingOccurrences(of: "@Instantiated let reader: Reader", with: "@Instantiated let reader: SendableInstantiator<Reader>")], dependencies: feature.dependencies)
		return modules
	}

	/// `sendableTokenModules`, with `ServiceImpl` building `TokenLeaf`, which receives `token`, in a `SendableInstantiator`,
	/// so that the fill reads the memo it takes inside a `@Sendable` function.
	private static var sendableTokenModulesReadInsideASendableFunction: [ModuleFixture] {
		var modules = sendableTokenModules
		let other = modules[2]
		modules[2] = ModuleFixture(name: other.name, packageName: other.packageName, swiftFileContent: [other.swiftFileContent[0]
				.replacingOccurrences(of: """
				public final class ServiceImpl: Instantiable, Service {
					public init(token: Token) { self.token = token }
					@Received let token: Token
				}
				""", with: """
				public final class ServiceImpl: Instantiable, Service {
					public init(leafBuilder: SendableInstantiator<TokenLeaf>) { self.leafBuilder = leafBuilder }
					@Instantiated let leafBuilder: SendableInstantiator<TokenLeaf>
				}

				@Instantiable
				public final class TokenLeaf: Instantiable, Sendable {
					public init(token: Token) { self.token = token }
					@Received let token: Token
				}
				""")], dependencies: other.dependencies)
		return modules
	}

	/// `SafeDIToolSeamPassedUpDeferredFieldTests.tokenModules(isRequired: true)`, with `Inner` also building `gadgetBuilder`,
	/// a place of `Gadget` that `Other`'s `GadgetImpl` fills, in a `SendableErasedInstantiator`.
	private static var tokenModulesWithSendableGadgetPlace: [ModuleFixture] {
		var modules = SafeDIToolSeamPassedUpDeferredFieldTests.tokenModules(isRequired: true)
		let core = modules[0]
		modules[0] = ModuleFixture(name: core.name, packageName: core.packageName, swiftFileContent: [core.swiftFileContent[0] + "\n\npublic protocol Gadget: Sendable {}"], dependencies: core.dependencies)
		let feature = modules[1]
		modules[1] = ModuleFixture(name: feature.name, packageName: feature.packageName, swiftFileContent: [feature.swiftFileContent[0]
				.replacingOccurrences(of: "public init(reader: Reader, serviceBuilder: ErasedInstantiator<(), any Service>) {", with: "public init(reader: Reader, serviceBuilder: ErasedInstantiator<(), any Service>, gadgetBuilder: SendableErasedInstantiator<(), any Gadget>) {\n\t\tself.gadgetBuilder = gadgetBuilder")
				.replacingOccurrences(of: "@Instantiated(fulfilledByType: \"ServiceImpl\") let serviceBuilder: ErasedInstantiator<(), any Service>", with: "@Instantiated(fulfilledByType: \"ServiceImpl\") let serviceBuilder: ErasedInstantiator<(), any Service>\n\t@Instantiated(fulfilledByType: \"GadgetImpl\") let gadgetBuilder: SendableErasedInstantiator<(), any Gadget>")], dependencies: feature.dependencies)
		let other = modules[2]
		modules[2] = ModuleFixture(name: other.name, packageName: other.packageName, swiftFileContent: [other.swiftFileContent[0] + "\n\n@Instantiable\npublic final class GadgetImpl: Instantiable, Gadget {\n\tpublic init() {}\n}"], dependencies: other.dependencies)
		return modules
	}

	/// `S`, a seam of module `Feature` whose place `api` the calling module fills, and `Root`, of module `App`, which makes
	/// `count` calls of it.
	private static func modulesOfRootMakingFilledCalls(count: Int) -> [ModuleFixture] {
		let calls = 0..<count
		let parameters = calls.map { "s\($0): S" }.joined(separator: ", ")
		let assignments = calls.map { "self.s\($0) = s\($0)" }.joined(separator: "; ")
		let properties = calls.map { "\n    @Instantiated let s\($0): S" }.joined()
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}\n\n@Instantiable(generateDependencyTree: true)\npublic final class S: Instantiable {\n    public init(api: any Api) { self.api = api }\n    @Instantiated public let api: any Api\n}",
			]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\n\n@Instantiable(fulfillingAdditionalTypes: [Api.self])\npublic final class LiveApi: Api, Instantiable {\n    public init() {}\n}",
				"import Feature\n\n@Instantiable(isRoot: true)\npublic final class Root: Instantiable {\n    public init(\(parameters)) { \(assignments) }\(properties)\n}",
				unrelatedLibraryType,
			], dependencies: ["Feature"]),
		]
	}

	/// What forced `root` to build a tree, for `modules`, whose generation reports an error.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func treeFallbacks(ofRoot root: String, _ modules: [ModuleFixture], filesToDelete: inout [URL]) async -> [TreeFallback] {
		let (stream, continuation) = AsyncStream.makeStream(of: TreeFallback.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		do {
			try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { fallbackRoot, fallback in
				if fallbackRoot == root {
					continuation.yield(fallback)
				}
			}) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
			}
			Issue.record("Expected generation to report an error")
		} catch {}
		continuation.finish()
		var fallbacks = [TreeFallback]()
		for await fallback in stream {
			fallbacks.append(fallback)
		}
		return fallbacks
	}

	/// What `generate` writes for `modules` with records of filled calls on, and every root's report.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func layingOutRoots(_ modules: [ModuleFixture], filesToDelete: inout [URL]) async throws -> (MultiModuleTestOutput, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
				try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesMade)
				}
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		// A seam's own root also reports how its place graph's drafts differ from its places, which compares no records.
		for await report in stream {
			reports.append(report)
		}
		return (output, reports)
	}
}
