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

/// What a public mock's root level holds: the values `mock()` binds itself before it builds its tree – a `@Forwarded`
/// property, a received dependency the mock cannot build, one received only if available, and the wrapper it binds around
/// one received lazily – as a seam's root level holds its parameters. `Detail`, in module `Feature`, is a seam with a public mock and an `internal` initializer, so module
/// `App`, in another package, calls `Detail.mock()`; `Detail` instantiates `api: any Api`, which only `App`'s `Live`
/// fulfills, and `Live` receives the value `Detail` binds before `api`.
struct Old412SafeDIToolPublicMockRootLevelTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: RootValue.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesWhatTheWalkGenerates_whenPublicMocksPlacesComeFromFacts(rootValue: RootValue) async throws {
		// With the places from facts (`NodeRecordsObservation.assemblesPlacesFromFacts`) the public mock's place graph is the
		// one its facts drafts assemble, as a seam's is, and each module's code is the walk's.
		let modules = Self.publicMockModules(rootValue)
		let walked = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		// Variant for this run: the switch is gone, so the second run compiles the same code instead.
		let assembled = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(assembled.modules.mapValues(\.generatedFiles) == walked.modules.mapValues(\.generatedFiles))
	}

	// MARK: RootValue

	/// The two graphs whose root binds `id` in two forms.
	enum LabelInTwoFormsShape: CaseIterable, CustomTestStringConvertible {
		/// The mocked type forwards `id: Int`, and a type the mock promotes receives `id: <firstValue>`.
		case forwardedBesidePromotedReceive
		/// Two types of the mocked type's tree receive `id` in two forms, both of which `mock()` names apart.
		case twoFormsNamedApart

		var testDescription: String {
			switch self {
			case .forwardedBesidePromotedReceive:
				"forwarded beside a promoted type's receive"
			case .twoFormsNamedApart:
				"two forms named apart"
			}
		}
	}

	/// A value `Detail.mock()` binds before it builds its tree, which `Live` receives.
	enum RootValue: CaseIterable, CustomTestStringConvertible {
		/// `@Forwarded public let id: Int`, a parameter of `mock()` and of the instantiator that builds `Detail`.
		case forwarded
		/// `@Received public let session: Session`, of a type no `@Instantiable` declaration fulfills: a required
		/// parameter of `mock()`.
		case receivedThatMockCannotBuild
		/// `@Received(onlyIfAvailable: true) public let token: Token?`: an optional parameter of `mock()`.
		case receivedOnlyIfAvailable
		/// `@Received public let session: LazilyInstantiated<Session>`, of a type no `@Instantiable` declaration fulfills:
		/// `mock()` takes the instance and binds the wrapper under a name apart, and the root level holds the wrapper, as the
		/// seam's does.
		case receivedLazilyInstantiated
		/// `@Received(onlyIfAvailable: true) public let session: LazilyInstantiated<Session>?`: `mock()` takes an optional
		/// instance and binds the optional wrapper around it under a name apart, which the root level holds.
		case receivedLazilyInstantiatedOnlyIfAvailable

		var testDescription: String {
			switch self {
			case .forwarded:
				"forwarded"
			case .receivedThatMockCannotBuild:
				"received that the mock cannot build"
			case .receivedOnlyIfAvailable:
				"received only if available"
			case .receivedLazilyInstantiated:
				"received lazily instantiated"
			case .receivedLazilyInstantiatedOnlyIfAvailable:
				"received lazily instantiated only if available"
			}
		}

		/// `Detail`'s declaration of the value.
		var detailDeclaration: String {
			switch self {
			case .forwarded:
				"@Forwarded public let id: Int"
			case .receivedThatMockCannotBuild:
				"@Received public let session: Session"
			case .receivedOnlyIfAvailable:
				"@Received(onlyIfAvailable: true) public let token: Token?"
			case .receivedLazilyInstantiated:
				"@Received public let session: LazilyInstantiated<Session>"
			case .receivedLazilyInstantiatedOnlyIfAvailable:
				"@Received(onlyIfAvailable: true) public let session: LazilyInstantiated<Session>?"
			}
		}

		/// `Live`'s receive of the value.
		var liveDeclaration: String {
			switch self {
			case .forwarded:
				"@Received public let id: Int"
			case .receivedThatMockCannotBuild:
				"@Received public let session: Session"
			case .receivedOnlyIfAvailable:
				"@Received(onlyIfAvailable: true) public let token: Token?"
			case .receivedLazilyInstantiated:
				"@Received public let session: LazilyInstantiated<Session>"
			case .receivedLazilyInstantiatedOnlyIfAvailable:
				"@Received(onlyIfAvailable: true) public let session: LazilyInstantiated<Session>?"
			}
		}

		/// What `Root` declares beside `detailBuilder`: the value `Root.mock()` passes `Detail.mock()`.
		var rootDeclarations: [String] {
			switch self {
			case .forwarded:
				[]
			case .receivedThatMockCannotBuild:
				["@Received public let session: Session"]
			case .receivedOnlyIfAvailable:
				["@Received public let token: Token"]
			case .receivedLazilyInstantiated, .receivedLazilyInstantiatedOnlyIfAvailable:
				["@Received public let session: LazilyInstantiated<Session>"]
			}
		}

		/// What the test builds through `Root.mock()`: a `Detail`, whose `api` is a `Live`.
		var probe: String {
			switch self {
			case .forwarded:
				"Root.mock().detailBuilder.instantiate(7)"
			case .receivedThatMockCannotBuild:
				"Root.mock(session: Session()).detailBuilder.instantiate()"
			case .receivedOnlyIfAvailable:
				"Root.mock(token: Token()).detailBuilder.instantiate()"
			case .receivedLazilyInstantiated, .receivedLazilyInstantiatedOnlyIfAvailable:
				"Root.mock(session: Session()).detailBuilder.instantiate()"
			}
		}

		/// `Feature`'s generated file after its header. The public mock's `api_Values` holds what the seam's does, and the
		/// mock's guard hashes it.
		var expectedFeature: String {
			switch self {
			case .forwarded:
				"""
				extension Detail {
				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let api: (Int) -> __safeDI_Built

				        public init(api: @escaping (Int) -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_id id: Int, __safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
				        let api: any Api = __safeDI_apiBuilder.api(id)
				        self.init(id: id, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_5BF800DF64AF87BC {}
				}

				#if DEBUG
				extension Detail {
				    nonisolated public enum SafeDIMockScope_Api {
				        nonisolated public struct api_Values {
				            public let id: Int
				        }

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let api: (api_Values) -> __safeDI_Built

				            public init(api: @escaping (api_Values) -> __safeDI_Built) {
				                self.api = api
				            }

				            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
				                self.init(api: { _ in __safeDI_builder() })
				            }
				        }
				    }

				    public static func mock(
				        id: Int,
				        apiBuilder: @escaping () -> any Api
				    ) -> Detail {
				        Detail.__safeDI_mock(id: id, apiBuilder: .init(__safeDI_noScope: apiBuilder))
				    }

				    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
				    public static func __safeDI_mock(
				        id: Int,
				        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>
				    ) -> Detail {
				        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(id: id))
				        return Detail(id: id, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_mock_DD9B82BEF924BE71 {}
				}
				#endif
				"""
			case .receivedThatMockCannotBuild:
				"""
				extension Detail {
				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let api: (Session) -> __safeDI_Built

				        public init(api: @escaping (Session) -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_session session: Session, __safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
				        let api: any Api = __safeDI_apiBuilder.api(session)
				        self.init(session: session, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_4B1BB82FBB5FCB74 {}
				}

				#if DEBUG
				extension Detail {
				    nonisolated public enum SafeDIMockScope_Api {
				        nonisolated public struct api_Values {
				            public let session: Session
				        }

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let api: (api_Values) -> __safeDI_Built

				            public init(api: @escaping (api_Values) -> __safeDI_Built) {
				                self.api = api
				            }

				            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
				                self.init(api: { _ in __safeDI_builder() })
				            }
				        }
				    }

				    public static func mock(
				        session: Session,
				        apiBuilder: @escaping () -> any Api
				    ) -> Detail {
				        Detail.__safeDI_mock(session: session, apiBuilder: .init(__safeDI_noScope: apiBuilder))
				    }

				    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
				    public static func __safeDI_mock(
				        session: Session,
				        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>
				    ) -> Detail {
				        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(session: session))
				        return Detail(session: session, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_mock_761E40A8BF1136DD {}
				}
				#endif
				"""
			case .receivedOnlyIfAvailable:
				"""
				extension Detail {
				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let api: (Token?) -> __safeDI_Built

				        public init(api: @escaping (Token?) -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_token token: Token?, __safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
				        let api: any Api = __safeDI_apiBuilder.api(token)
				        self.init(token: token, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_1E431DCF4CE7D9F8 {}
				}

				#if DEBUG
				extension Detail {
				    nonisolated public enum SafeDIMockScope_Api {
				        nonisolated public struct api_Values {
				            public let token: Token?
				        }

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let api: (api_Values) -> __safeDI_Built

				            public init(api: @escaping (api_Values) -> __safeDI_Built) {
				                self.api = api
				            }

				            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
				                self.init(api: { _ in __safeDI_builder() })
				            }
				        }
				    }

				    public static func mock(
				        apiBuilder: @escaping () -> any Api,
				        token: Token? = nil
				    ) -> Detail {
				        Detail.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), token: token)
				    }

				    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
				    public static func __safeDI_mock(
				        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
				        token: Token? = nil
				    ) -> Detail {
				        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(token: token))
				        return Detail(token: token, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_mock_7C2A6CBE62BC0F52 {}
				}
				#endif
				"""
			case .receivedLazilyInstantiated:
				"""
				extension Detail {
				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let api: (LazilyInstantiated<Session>) -> __safeDI_Built

				        public init(api: @escaping (LazilyInstantiated<Session>) -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_session session: LazilyInstantiated<Session>, __safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
				        let api: any Api = __safeDI_apiBuilder.api(session)
				        self.init(session: session, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_DCB57C82D400ADD0 {}
				}

				#if DEBUG
				extension Detail {
				    nonisolated public enum SafeDIMockScope_Api {
				        nonisolated public struct api_Values {
				            public let session: LazilyInstantiated<Session>
				        }

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let api: (api_Values) -> __safeDI_Built

				            public init(api: @escaping (api_Values) -> __safeDI_Built) {
				                self.api = api
				            }

				            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
				                self.init(api: { _ in __safeDI_builder() })
				            }
				        }
				    }

				    public static func mock(
				        session: LazilyInstantiated<Session>,
				        apiBuilder: @escaping () -> any Api
				    ) -> Detail {
				        Detail.__safeDI_mock(session: session, apiBuilder: .init(__safeDI_noScope: apiBuilder))
				    }

				    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
				    public static func __safeDI_mock(
				        session: LazilyInstantiated<Session>,
				        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>
				    ) -> Detail {
				        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(session: session))
				        return Detail(session: session, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_mock_D3743CC83456BC05 {}
				}
				#endif
				"""
			case .receivedLazilyInstantiatedOnlyIfAvailable:
				"""
				extension Detail {
				    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
				        public let api: (LazilyInstantiated<Session>?) -> __safeDI_Built

				        public init(api: @escaping (LazilyInstantiated<Session>?) -> __safeDI_Built) {
				            self.api = api
				        }
				    }

				    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
				    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
				    public convenience init(__safeDI_session session: LazilyInstantiated<Session>?, __safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
				        let api: any Api = __safeDI_apiBuilder.api(session)
				        self.init(session: session, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_6DF06B279E8F6E82 {}
				}

				#if DEBUG
				extension Detail {
				    nonisolated public enum SafeDIMockScope_Api {
				        nonisolated public struct api_Values {
				            public let session: LazilyInstantiated<Session>?
				        }

				        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
				        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
				            public let api: (api_Values) -> __safeDI_Built

				            public init(api: @escaping (api_Values) -> __safeDI_Built) {
				                self.api = api
				            }

				            public init(__safeDI_noScope __safeDI_builder: @escaping () -> __safeDI_Built) {
				                self.init(api: { _ in __safeDI_builder() })
				            }
				        }
				    }

				    public static func mock(
				        apiBuilder: @escaping () -> any Api,
				        session: LazilyInstantiated<Session>? = nil
				    ) -> Detail {
				        Detail.__safeDI_mock(apiBuilder: .init(__safeDI_noScope: apiBuilder), session: session)
				    }

				    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
				    public static func __safeDI_mock(
				        apiBuilder __safeDI_apiBuilder: Detail.SafeDIMockScope_Api.__safeDI_Builder<any Api>,
				        session: LazilyInstantiated<Session>? = nil
				    ) -> Detail {
				        let api: any Api = __safeDI_apiBuilder.api(SafeDIMockScope_Api.api_Values(session: session))
				        return Detail(session: session, api: api)
				    }
				}

				extension Detail {
				    public enum __safeDI_Detail_mock_770E6EEE74775C78 {}
				}
				#endif
				"""
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects node records, making the records of filled calls, to lay out the mock of each of `roots` in `modules`, writing
	/// for every module the text the walk writes.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectLaidOutFromNodeRecords(
		of modules: [ModuleFixture],
		roots: [String],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let walkOutput = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesMade, sourceLocation: sourceLocation)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.isMockRoot && roots.contains(report.root) {
			reports.append(report)
		}
		#expect(reports.sorted { $0.root < $1.root }.map { "\($0.root) \($0.isLaidOutFromNodeRecords)" } == roots.map { "\($0) true" }, sourceLocation: sourceLocation)
		#expect(output.modules.mapValues(\.generatedFiles) == walkOutput.modules.mapValues(\.generatedFiles), sourceLocation: sourceLocation)
	}

	/// A public final class named `name` that generates a public mock and has an `internal` initializer, so another module
	/// calls its mock.
	private static func publicMockType(named name: String, declarations: [String]) -> String {
		seamFixtureType(named: name, isFinalClass: true, declarations: declarations)
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: .public)\n")
			.replacingOccurrences(of: "public init(", with: "init(")
	}

	/// `Root`, which generates a mock, with `declarations`.
	private static func mockedRoot(declarations: [String]) -> String {
		seamFixtureType(named: "Root", isFinalClass: true, declarations: declarations)
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n")
	}

	/// A final class named `name` that fulfills `fulfilledType`.
	private static func fulfillingType(named name: String, fulfilling fulfilledType: String = "Api", declarations: [String]) -> String {
		seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: ", \(fulfilledType)")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(fulfilledType).self])\n")
	}

	/// The names of the types of a graph whose root binds one label in two forms, which the test of rule 6 permutes.
	struct LabelInTwoFormsNames: Equatable {
		/// The public mock.
		var mocked = "Detail"
		/// The type in `Feature` that receives the first form and holds `api`.
		var first = "Child"
		/// The type in `Feature` that receives the second form and holds `gadget`.
		var second = "Other"
		/// The first form's type.
		var firstValue = "Token"
		/// The second form's type.
		var secondValue = "Badge"

		static let canonical = LabelInTwoFormsNames()

		var all: [String] {
			[mocked, first, second, firstValue, secondValue]
		}
	}

	/// `Feature`'s types where `mocked` forwards `id: Int` and receives `first`, which receives `id: <firstValue>` and holds
	/// the place `api`. Production builds `first` above `mocked`, where the forwarded `id` hides nothing; the mock promotes it
	/// to its root, beside the forwarded `id`, so `mock()` takes `id: Int` and names `id_<firstValue>` apart. `first` has an
	/// `internal` initializer, so a caller in another module cannot build it, and the mock builds it with its place.
	private static func labelInTwoFormsFeature(names: LabelInTwoFormsNames) -> [String] {
		[
			"public protocol Api {}",
			"public final class \(names.firstValue) {\n    public init() {}\n}",
			seamFixtureType(named: names.first, isFinalClass: true, declarations: ["@Received public let id: \(names.firstValue)", "@Instantiated public let api: any Api"])
				.replacingOccurrences(of: "public init(", with: "init("),
			publicMockType(named: names.mocked, declarations: ["@Forwarded public let id: Int", "@Received public let first: \(names.first)"]),
		]
	}

	/// `App`'s types for `labelInTwoFormsFeature(names:)`: `Live` reads the first form.
	private static func labelInTwoFormsApp(names: LabelInTwoFormsNames) -> [String] {
		[
			fulfillingType(named: "Live", declarations: ["@Received public let id: \(names.firstValue)"]),
			mockedRoot(declarations: ["@Instantiated public let detailBuilder: Instantiator<\(names.mocked)>"]),
		]
	}

	/// `Feature`'s types where `mocked` builds `first`, which receives `id: <firstValue>` and holds `api`, and `second`, which
	/// receives `id: <secondValue>` and holds `gadget`.
	private static func labelNamedApartFeature(names: LabelInTwoFormsNames) -> [String] {
		[
			"public protocol Api {}",
			"public protocol Gadget {}",
			"public final class \(names.firstValue) {\n    public init() {}\n}",
			"public final class \(names.secondValue) {\n    public init() {}\n}",
			seamFixtureType(named: names.first, isFinalClass: true, declarations: ["@Received public let id: \(names.firstValue)", "@Instantiated public let api: any Api"]),
			seamFixtureType(named: names.second, isFinalClass: true, declarations: ["@Received public let id: \(names.secondValue)", "@Instantiated public let gadget: any Gadget"]),
			publicMockType(named: names.mocked, declarations: ["@Instantiated public let first: \(names.first)", "@Instantiated public let second: \(names.second)"]),
		]
	}

	/// `App`'s types for `labelNamedApartFeature(names:)`: `Live` reads the first form and `LiveGadget` the second.
	private static func labelNamedApartApp(names: LabelInTwoFormsNames) -> [String] {
		[
			fulfillingType(named: "Live", declarations: ["@Received public let id: \(names.firstValue)"]),
			fulfillingType(named: "LiveGadget", fulfilling: "Gadget", declarations: ["@Received public let id: \(names.secondValue)"]),
			mockedRoot(declarations: ["@Instantiated public let detailBuilder: Instantiator<\(names.mocked)>"]),
		]
	}

	/// The shape of the root level of `shape`'s graph with `names`, spelled with the canonical names: the enums of the public
	/// mock's file, and the lines of `mock()`'s body that bind a form of `id` again.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func rootLevelShape(of shape: LabelInTwoFormsShape, names: LabelInTwoFormsNames) async throws -> [String] {
		let feature = switch shape {
		case .forwardedBesidePromotedReceive:
			Self.labelInTwoFormsFeature(names: names)
		case .twoFormsNamedApart:
			Self.labelNamedApartFeature(names: names)
		}
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature)],
			integration: .moduleInfo,
			compileVerification: .skipped,
			filesToDelete: &filesToDelete,
		)
		var generated = try #require(output.modules["Feature"]?.generatedFiles["Feature.swift"])
		for (name, canonicalName) in zip(names.all, LabelInTwoFormsNames.canonical.all) where name != canonicalName {
			generated = generated.replacingOccurrences(of: "(?<![A-Za-z])\(name)(?![a-z])", with: canonicalName, options: .regularExpression)
		}
		let lines = generated.components(separatedBy: "\n")
		let enumLines = lines.drop { !$0.contains("nonisolated public enum") }.prefix { !$0.contains("/// Overrides") && !$0.contains("public static func mock(") }
		return Array(enumLines) + lines.filter { $0.contains("let id: ") && $0.contains(" = id_") }.map { $0.trimmingCharacters(in: .whitespaces) }
	}

	private static func permutations(of elements: [String]) -> [[String]] {
		guard !elements.isEmpty else { return [[]] }
		return elements.indices.flatMap { index in
			var rest = elements
			let element = rest.remove(at: index)
			return permutations(of: rest).map { [element] + $0 }
		}
	}

	/// `Feature`, which declares the public mock, and `App`, which calls it: in another package unless `appPackageName` says.
	private static func modules(feature: [String], app: [String], appPackageName: String = "Other") -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "App", packageName: appPackageName, swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}

	/// Expects `Feature`'s generated file to be exactly `expectedFeature` after the file header, and `App`'s exactly
	/// `expectedApp` where given, both modules to compile, and `App`'s mock to build, for each of `probes`, the values the same
	/// graph's mock builds with no public mock, every `internal` initializer at `inlineInitializerAccess`, every fulfiller in
	/// `Feature` and the tree built inline, but for `exemptions`. The last of `app` is the mocked root; the others are
	/// fulfillers.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectPublicMock(
		feature: [String],
		app: [String],
		appPackageName: String = "Other",
		inlineInitializerAccess: String = "public",
		probes: [DifferentialValueProbe],
		exempting exemptions: [DifferentialValueDifference] = [],
		expectedFeature: String,
		expectedApp: String? = nil,
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let modules = Self.modules(feature: feature, app: app, appPackageName: appPackageName)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		for (moduleName, expected) in [("Feature", Optional(expectedFeature)), ("App", expectedApp)] {
			guard let expected, let moduleOutput = output.modules[moduleName] else { continue }
			let generated = moduleOutput.generatedFiles["\(moduleName).swift"]
			#expect(generated == generatedFileHeader + expected, sourceLocation: sourceLocation)
			if let generated, generated != generatedFileHeader + expected {
				Issue.record(Comment(rawValue: "=== \(moduleName).swift\n" + generated.dropFirst(generatedFileHeader.count)), sourceLocation: sourceLocation)
			}
		}
		guard compileVerificationIsEnabled, !probes.isEmpty else { return }
		let inlineModules = Self.modules(
			feature: (feature + app.dropLast()).map { file in
				file.replacingOccurrences(of: "generateMock: .public", with: "generateMock: true").replacingOccurrences(of: "\n    init(", with: "\n    \(inlineInitializerAccess) init(")
			},
			app: app.suffix(1),
			appPackageName: appPackageName,
		)
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: probes,
			exempting: exemptions,
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}

	/// The plain types `Feature` declares: the hole's protocol and the types of the received values.
	private static let featureTypes = """
	public protocol Api {}

	public final class Session {
	    public init() {}
	}

	public final class Token {
	    public init() {}
	}
	"""

	/// `Feature`, where `Detail` is a seam with a public mock and an `internal` initializer, and `App`, another package,
	/// which calls `Detail.mock()`.
	private static func publicMockModules(_ rootValue: RootValue) -> [ModuleFixture] {
		let detail = seamFixtureType(named: "Detail", isFinalClass: true, declarations: [rootValue.detailDeclaration, "@Instantiated public let api: any Api"])
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateDependencyTree: true, generateMock: .public)\n")
			.replacingOccurrences(of: "public init(", with: "init(")
		return modules(feature: [featureTypes, detail], rootValue: rootValue)
	}

	/// The same graph with `Detail` a plain `@Instantiable` with a `public` initializer, so `Root.mock()` builds its tree
	/// inline.
	private static func inlineModules(_ rootValue: RootValue) -> [ModuleFixture] {
		modules(feature: [featureTypes, seamFixtureType(named: "Detail", isFinalClass: true, declarations: [rootValue.detailDeclaration, "@Instantiated public let api: any Api"])], rootValue: rootValue)
	}

	private static func modules(feature: [String], rootValue: RootValue) -> [ModuleFixture] {
		let live = seamFixtureType(named: "Live", isFinalClass: true, declarations: [rootValue.liveDeclaration], conformances: ", Api")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n")
		let root = seamFixtureType(named: "Root", isFinalClass: true, declarations: rootValue.rootDeclarations + ["@Instantiated public let detailBuilder: Instantiator<Detail>"])
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n")
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [live, root].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}
}
