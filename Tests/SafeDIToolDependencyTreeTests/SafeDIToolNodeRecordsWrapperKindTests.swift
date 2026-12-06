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

/// Node records (`NodeRecords`) of the kinds a wrapper or an erasure makes: a `SendableInstantiator`, an erased constant
/// or instantiator, and a `LazilyInstantiated` or `SendableLazilyInstantiated` property with the receivers that read its
/// instance. Each test compares the whole file with what the tree's places wrote, with its root laid out from the
/// records and nothing that makes the run build the root's tree (`TreeForcer`) wherever the records accept its world;
/// the last shows that a world whose `@Sendable` function captures a wrapper keeps the tree's error.
struct SafeDIToolNodeRecordsWrapperKindTests: ~Copyable {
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenItBuildsASendableInstantiator() async throws {
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let shared: Shared", "@Instantiated let screenBuilder: SendableInstantiator<Screen>"]),
				seamFixtureType(named: "Shared", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Screen", declarations: ["@Forwarded let id: Int", "@Received let shared: Shared", "@Instantiated let model: Model"]),
				seamFixtureType(named: "Model", declarations: ["@Received let id: Int", "@Received let shared: Shared"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let shared = Shared()
			        @Sendable nonisolated func __safeDI_screenBuilder(id: Int) -> Screen {
			            let model = Model(id: id, shared: shared)
			            return Screen(id: id, shared: shared, model: model)
			        }
			        let screenBuilder = SendableInstantiator<Screen> {
			            __safeDI_screenBuilder(id: $0)
			        }
			        self.init(shared: shared, screenBuilder: screenBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.treeForcers) == [])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenItBuildsErasedConstantsAndErasedInstantiators() async throws {
		// An erased constant built in place, one with a child, and both erased instantiators, which forward the panel's ID.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: [
					"@Instantiated(fulfilledByType: \"DefaultLogger\", erasedToConcreteExistential: true) let logger: AnyLogger",
					"@Instantiated(fulfilledByType: \"DefaultService\", erasedToConcreteExistential: true) let service: AnyService",
					"@Instantiated(fulfilledByType: \"DefaultPanel\", erasedToConcreteExistential: true) let panelBuilder: ErasedInstantiator<Int, AnyPanel>",
					"@Instantiated(fulfilledByType: \"DefaultPanel\", erasedToConcreteExistential: true) let sendablePanelBuilder: SendableErasedInstantiator<Int, AnyPanel>",
				]),
				"""
				public protocol Logger: Sendable {}

				public struct AnyLogger: Sendable {
				    public init(_ logger: some Logger) {}
				}

				""" + seamFixtureType(named: "DefaultLogger", declarations: [], conformances: ", Logger"),
				"""
				public protocol Service {}

				public struct AnyService {
				    public init(_ service: some Service) {}
				}

				""" + seamFixtureType(named: "DefaultService", declarations: ["@Instantiated let cache: Cache"], conformances: ", Service"),
				seamFixtureType(named: "Cache", declarations: []),
				"""
				public protocol Panel: Sendable {}

				public struct AnyPanel: Sendable {
				    public init(_ panel: some Panel) {}
				}

				""" + seamFixtureType(named: "DefaultPanel", declarations: ["@Forwarded let id: Int", "@Instantiated let row: Row"], conformances: ", Panel"),
				seamFixtureType(named: "Row", declarations: ["@Received let id: Int"], conformances: ", Sendable"),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        let logger = AnyLogger(DefaultLogger())
			        func __safeDI_service() -> DefaultService {
			            let cache = Cache()
			            return DefaultService(cache: cache)
			        }
			        let service = AnyService(__safeDI_service())
			        func __safeDI_panelBuilder(id: Int) -> DefaultPanel {
			            let row = Row(id: id)
			            return DefaultPanel(id: id, row: row)
			        }
			        let panelBuilder = ErasedInstantiator<Int, AnyPanel> {
			            AnyPanel(__safeDI_panelBuilder(id: $0))
			        }
			        @Sendable nonisolated func __safeDI_sendablePanelBuilder(id: Int) -> DefaultPanel {
			            let row = Row(id: id)
			            return DefaultPanel(id: id, row: row)
			        }
			        let sendablePanelBuilder = SendableErasedInstantiator<Int, AnyPanel> {
			            AnyPanel(__safeDI_sendablePanelBuilder(id: $0))
			        }
			        self.init(logger: logger, service: service, panelBuilder: panelBuilder, sendablePanelBuilder: sendablePanelBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.treeForcers) == [])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheWrappersInstance_whenTypesBeneathALazilyInstantiatedPropertyReceiveItsValue() async throws {
		// `Reader` and its `Detail` receive the session by value beneath the root's wrapper, so each reads its instance;
		// `Holder` receives the wrapper itself; `Flow` declares a session of its own, by value, which its `Step` reads as it
		// is; and the erased service is a wrapper around the erasure of what its function builds.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: [
					"@Instantiated let session: LazilyInstantiated<Session>",
					"@Instantiated(fulfilledByType: \"DefaultService\", erasedToConcreteExistential: true) let service: LazilyInstantiated<AnyService>",
					"@Instantiated let reader: Reader",
					"@Instantiated let holder: Holder",
					"@Instantiated let flow: Flow",
				]),
				seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
				"""
				public protocol Service {}

				public struct AnyService {
				    public init(_ service: some Service) {}
				}

				""" + seamFixtureType(named: "DefaultService", declarations: ["@Received let session: Session"], conformances: ", Service"),
				seamFixtureType(named: "Reader", declarations: ["@Received let session: Session", "@Instantiated let detail: Detail"]),
				seamFixtureType(named: "Detail", declarations: ["@Received let session: Session"]),
				seamFixtureType(named: "Holder", declarations: ["@Received let session: LazilyInstantiated<Session>"]),
				seamFixtureType(named: "Flow", declarations: ["@Instantiated let session: Session", "@Instantiated let step: Step"]),
				seamFixtureType(named: "Step", declarations: ["@Received let session: Session"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_session() -> Session {
			            Session()
			        }
			        let session = LazilyInstantiated<Session>(__safeDI_session)
			        func __safeDI_service() -> DefaultService {
			            DefaultService(session: session.instance)
			        }
			        let service = LazilyInstantiated<AnyService> {
			            AnyService(__safeDI_service())
			        }
			        func __safeDI_reader() -> Reader {
			            let detail = Detail(session: session.instance)
			            return Reader(session: session.instance, detail: detail)
			        }
			        let reader: Reader = __safeDI_reader()
			        let holder = Holder(session: session)
			        func __safeDI_flow() -> Flow {
			            let session = Session()
			            let step = Step(session: session)
			            return Flow(session: session, step: step)
			        }
			        let flow: Flow = __safeDI_flow()
			        self.init(session: session, service: service, reader: reader, holder: holder, flow: flow)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.treeForcers) == [])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheWrappersInstanceInsideASendableFunction_whenASendableInstantiatorsTypeReceivesTheValue() async throws {
		// The worker's `@Sendable` builder function captures the `Sendable` wrapper and reads its instance where it builds
		// the worker; the screen forwards a wrapper of its own, whose instance its model reads.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: [
					"@Instantiated let session: SendableLazilyInstantiated<Session>",
					"@Instantiated let workerBuilder: SendableInstantiator<Worker>",
					"@Instantiated let screenBuilder: Instantiator<Screen>",
				]),
				seamFixtureType(named: "Session", isFinalClass: true, declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Worker", declarations: ["@Received let session: Session"]),
				seamFixtureType(named: "Screen", declarations: ["@Forwarded let draft: LazilyInstantiated<Draft>", "@Instantiated let model: Model"]),
				seamFixtureType(named: "Draft", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Model", declarations: ["@Received let draft: Draft", "@Received let session: Session"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_session() -> Session {
			            Session()
			        }
			        let session = SendableLazilyInstantiated<Session>(__safeDI_session)
			        @Sendable nonisolated func __safeDI_workerBuilder() -> Worker {
			            Worker(session: session.instance)
			        }
			        let workerBuilder = SendableInstantiator<Worker>(__safeDI_workerBuilder)
			        func __safeDI_screenBuilder(draft: LazilyInstantiated<Draft>) -> Screen {
			            let model = Model(draft: draft.instance, session: session.instance)
			            return Screen(draft: draft, model: model)
			        }
			        let screenBuilder = Instantiator<Screen> {
			            __safeDI_screenBuilder(draft: $0)
			        }
			        self.init(session: session, workerBuilder: workerBuilder, screenBuilder: screenBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.treeForcers) == [])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheForwardedWrappersInstance_whenTypesBeneathTheTypeThatForwardsItReceiveItsValue() async throws {
		// `Editor` forwards the wrapper, so no node of the world is a lazy one: its `Toolbar` and that type's `Button` read
		// the instance of the wrapper their builder function is handed, its `Preview` receives the wrapper itself, and its
		// `Panel` reads the instance inside a builder function of its own, which is handed the wrapper too.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let editorBuilder: Instantiator<Editor>"]),
				seamFixtureType(named: "Editor", declarations: [
					"@Forwarded let draft: LazilyInstantiated<Draft>",
					"@Instantiated let toolbar: Toolbar",
					"@Instantiated let preview: Preview",
					"@Instantiated let panelBuilder: Instantiator<Panel>",
				]),
				seamFixtureType(named: "Draft", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Toolbar", declarations: ["@Received let draft: Draft", "@Instantiated let button: Button"]),
				seamFixtureType(named: "Button", declarations: ["@Received let draft: Draft"]),
				seamFixtureType(named: "Preview", declarations: ["@Received let draft: LazilyInstantiated<Draft>"]),
				seamFixtureType(named: "Panel", declarations: ["@Received let draft: Draft"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_toolbar(draft: LazilyInstantiated<Draft>) -> Toolbar {
			            let button = Button(draft: draft.instance)
			            return Toolbar(draft: draft.instance, button: button)
			        }
			        func __safeDI_panelBuilder(draft: LazilyInstantiated<Draft>) -> Panel {
			            Panel(draft: draft.instance)
			        }
			        func __safeDI_editorBuilder(draft: LazilyInstantiated<Draft>) -> Editor {
			            let toolbar: Toolbar = __safeDI_toolbar(draft: draft)
			            let preview = Preview(draft: draft)
			            let panelBuilder = Instantiator<Panel> {
			                __safeDI_panelBuilder(draft: draft)
			            }
			            return Editor(draft: draft, toolbar: toolbar, preview: preview, panelBuilder: panelBuilder)
			        }
			        let editorBuilder = Instantiator<Editor> {
			            __safeDI_editorBuilder(draft: $0)
			        }
			        self.init(editorBuilder: editorBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.treeForcers) == [])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTheWrapperBeforeItsReader_whenTheReaderIsDeclaredFirst() async throws {
		// A type that receives a wrapper's value waits for the wrapper, as it would wait for the value.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let reader: Reader", "@Instantiated let session: LazilyInstantiated<Session>"]),
				seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Reader", declarations: ["@Received let session: Session"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_session() -> Session {
			            Session()
			        }
			        let session = LazilyInstantiated<Session>(__safeDI_session)
			        let reader = Reader(session: session.instance)
			        self.init(reader: reader, session: session)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.treeForcers) == [])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheWrappersInstance_whenATypeBeneathItReceivesTheValueOnlyIfAvailable() async throws {
		// The wrapper is the nearest declaration of `session`, so a receive only if available of the value is handed its
		// instance, as a required one is.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: LazilyInstantiated<Session>", "@Instantiated let reader: Reader"]),
				seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Reader", declarations: ["@Received(onlyIfAvailable: true) let session: Session?"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_session() -> Session {
			            Session()
			        }
			        let session = LazilyInstantiated<Session>(__safeDI_session)
			        let reader = Reader(session: session.instance)
			        self.init(session: session, reader: reader)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.treeForcers) == [])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_bindsTheRenameFromTheWrappersInstance_whenARenameIsFulfilledByALazilyInstantiatedProperty() async throws {
		// `Reader` receives `session` as `store`, and the nearest declaration of `session` is a wrapper, so the rename is
		// bound from its instance. A rename's record binds from the label alone, so this root is written from its tree.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: LazilyInstantiated<Session>", "@Instantiated let reader: Reader"]),
				seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
				"""
				@Instantiable
				public struct Reader: Instantiable {
				    public init(store: Session) {
				        self.store = store
				    }

				    @Received(fulfilledByDependencyNamed: "session", ofType: Session.self) let store: Session
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_session() -> Session {
			            Session()
			        }
			        let session = LazilyInstantiated<Session>(__safeDI_session)
			        func __safeDI_reader() -> Reader {
			            let store: Session = session.instance // Declared as Reader.store
			            return Reader(store: store)
			        }
			        let reader: Reader = __safeDI_reader()
			        self.init(session: session, reader: reader)
			    }
			}
			""",
		])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsEachPlacesOwnDeclaration_whenOneTypeIsBuiltBeneathAWrapperAndBeneathAValue() async throws {
		// `Reader` is one node built at two places: beneath `Lazy`'s wrapper, whose instance it reads, and beneath `Eager`'s
		// value, which it reads as it is. Its two bodies are two variants of the node, so one record cannot stand for both.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let lazy: Lazy", "@Instantiated let eager: Eager"]),
				seamFixtureType(named: "Lazy", declarations: ["@Instantiated let session: LazilyInstantiated<Session>", "@Instantiated let reader: Reader"]),
				seamFixtureType(named: "Eager", declarations: ["@Instantiated let session: Session", "@Instantiated let reader: Reader"]),
				seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Reader", declarations: ["@Received let session: Session"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_session() -> Session {
			            Session()
			        }
			        func __safeDI_lazy() -> Lazy {
			            let session = LazilyInstantiated<Session>(__safeDI_session)
			            let reader = Reader(session: session.instance)
			            return Lazy(session: session, reader: reader)
			        }
			        let lazy: Lazy = __safeDI_lazy()
			        func __safeDI_eager() -> Eager {
			            let session = Session()
			            let reader = Reader(session: session)
			            return Eager(session: session, reader: reader)
			        }
			        let eager: Eager = __safeDI_eager()
			        self.init(lazy: lazy, eager: eager)
			    }
			}
			""",
		])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenEachInstantiatorIsReadInTheFunctionThatDeclaresIt() async throws {
		// A `@Sendable` function captures no wrapper here: `rowBuilder` is declared inside the function that reads it, which
		// names only the function that builds a row, laid out once beside it, and `footerBuilder` is read outside every
		// `@Sendable` function. A world in which one would capture a wrapper keeps its tree, which reports the error
		// (`SafeDIToolCodeGenerationErrorTests`' `…DeclaredOutsideIt` tests).
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: [
					"@Instantiated let screenBuilder: SendableInstantiator<Screen>",
					"@Instantiated let footerBuilder: Instantiator<Footer>",
					"@Instantiated let header: Header",
				]),
				seamFixtureType(named: "Screen", declarations: ["@Instantiated let rowBuilder: Instantiator<Row>", "@Instantiated let list: List"]),
				seamFixtureType(named: "List", declarations: ["@Received let rowBuilder: Instantiator<Row>"]),
				seamFixtureType(named: "Row", declarations: []),
				seamFixtureType(named: "Header", declarations: ["@Received let footerBuilder: Instantiator<Footer>"]),
				seamFixtureType(named: "Footer", declarations: []),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_rowBuilder() -> Row {
			            Row()
			        }
			        @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
			            let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
			            let list = List(rowBuilder: rowBuilder)
			            return Screen(rowBuilder: rowBuilder, list: list)
			        }
			        let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
			        func __safeDI_footerBuilder() -> Footer {
			            Footer()
			        }
			        let footerBuilder = Instantiator<Footer>(__safeDI_footerBuilder)
			        let header = Header(footerBuilder: footerBuilder)
			        self.init(screenBuilder: screenBuilder, footerBuilder: footerBuilder, header: header)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.treeForcers) == [])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheInstanceOfWhatTheSeamsRootIsHanded_whenTypesBeneathTheSeamReceiveItsDeferredParameter() async throws {
		// `Vault`'s initializer holds `database` in a `LazilyInstantiated`, which no node of its tree declares: what the
		// root is handed answers the reads of `Store` and `Index`, at two depths, as that wrapper's instance. A record reads
		// its variant's key alone, which the seam's parameters seed, the deferred one as its memo, so the records read the
		// instance where the tree does.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let database: Database", "@Instantiated let vault: Vault"]),
				seamFixtureType(named: "Vault", isSeam: true, declarations: ["@Instantiated let store: Store"]),
				seamFixtureType(named: "Store", declarations: ["@Received let database: Database", "@Instantiated let index: Index"]),
				seamFixtureType(named: "Index", declarations: ["@Received let database: Database"]),
				seamFixtureType(named: "Database", isFinalClass: true, declarations: []),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        let database = Database()
			        func __safeDI_vault() -> Vault {
			            _ = Vault.__safeDI_Vault_699FBEB932A6412E.self
			            return Vault(__safeDI_database: database)
			        }
			        let vault: Vault = __safeDI_vault()
			        self.init(database: database, vault: vault)
			    }
			}
			""",
			"Vault+SafeDI.swift": generatedFileHeader + """
			extension Vault {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_database: @autoclosure @escaping () -> Database) {
			        let database = LazilyInstantiated<Database>(__safeDI_database)
			        @inline(never) func __safeDI_store() -> Store {
			            let index = Index(database: database.instance)
			            return Store(database: database.instance, index: index)
			        }
			        let store: Store = __safeDI_store()
			        self.init(store: store)
			    }
			}

			extension Vault {
			    public enum __safeDI_Vault_699FBEB932A6412E {}
			}
			""",
		])
		let seamReports = reports.filter { $0.root == "Vault" }
		#expect(seamReports.map(\.refusal) == [nil])
		#expect(seamReports.map(\.everyRefusal) == [[]])
		#expect(seamReports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(seamReports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheInstanceOfWhatTheSeamsRootIsHandedInTheRecords_whenATypeBeneathTheSeamRenamesItsDeferredParameterOnlyIfAvailable() async throws {
		// `Vault`'s initializer holds `database` in a `LazilyInstantiated`, and `Store` renames it only if available: the
		// answers find the root's parameter binds the rename, so its record reads that wrapper's instance, as the tree does, and the seam keeps its tree's
		// code only because its initializers are written around its body.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let database: Database", "@Instantiated let vault: Vault"]),
				seamFixtureType(named: "Vault", isSeam: true, declarations: ["@Instantiated let store: Store"]),
				seamFixtureType(named: "Store", declarations: [#"@Received(fulfilledByDependencyNamed: "database", ofType: Database.self, onlyIfAvailable: true) let storeDatabase: Database?"#]),
				seamFixtureType(named: "Database", isFinalClass: true, declarations: []),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        let database = Database()
			        func __safeDI_vault() -> Vault {
			            _ = Vault.__safeDI_Vault_37EE64D5CE97F78B.self
			            return Vault(__safeDI_database: database)
			        }
			        let vault: Vault = __safeDI_vault()
			        self.init(database: database, vault: vault)
			    }
			}
			""",
			"Vault+SafeDI.swift": generatedFileHeader + """
			extension Vault {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_database: @autoclosure @escaping () -> Database?) {
			        let database = LazilyInstantiated<Database?>(__safeDI_database)
			        @inline(never) func __safeDI_store() -> Store {
			            let storeDatabase: Database? = database.instance // Declared as Store.storeDatabase
			            return Store(storeDatabase: storeDatabase)
			        }
			        let store: Store = __safeDI_store()
			        self.init(store: store)
			    }
			}

			extension Vault {
			    public enum __safeDI_Vault_37EE64D5CE97F78B {}
			}
			""",
		])
		let seamReports = reports.filter { $0.root == "Vault" }
		#expect(seamReports.map(\.refusal) == [nil])
		#expect(seamReports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheDeclarationBeneathTheSeamInTheRecords_whenAReceiveOnlyIfAvailableSharesTheLabelOfTheSeamsDeferredParameter() async throws {
		// `Vault`'s initializer holds `database` in a `LazilyInstantiated`, which `Store` renames only if available; `Cache`
		// declares a `database` of its own, which is the nearest declaration of `Entry`'s receive only if available, so the
		// records read a binding of the label there, as the tree does.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let database: Database", "@Instantiated let vault: Vault"]),
				seamFixtureType(named: "Vault", isSeam: true, declarations: ["@Instantiated let store: Store", "@Instantiated let cache: Cache"]),
				seamFixtureType(named: "Store", declarations: [#"@Received(fulfilledByDependencyNamed: "database", ofType: Database.self, onlyIfAvailable: true) let storeDatabase: Database?"#]),
				seamFixtureType(named: "Cache", declarations: ["@Instantiated let database: Database", "@Instantiated let entry: Entry"]),
				seamFixtureType(named: "Entry", declarations: ["@Received(onlyIfAvailable: true) let database: Database?"]),
				seamFixtureType(named: "Database", isFinalClass: true, declarations: []),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        let database = Database()
			        func __safeDI_vault() -> Vault {
			            _ = Vault.__safeDI_Vault_37EE64D5CE97F78B.self
			            return Vault(__safeDI_database: database)
			        }
			        let vault: Vault = __safeDI_vault()
			        self.init(database: database, vault: vault)
			    }
			}
			""",
			"Vault+SafeDI.swift": generatedFileHeader + """
			extension Vault {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_database __safeDI_database_: @autoclosure @escaping () -> Database?) {
			        let database = LazilyInstantiated<Database?>(__safeDI_database_)
			        @inline(never) func __safeDI_store() -> Store {
			            let storeDatabase: Database? = database.instance // Declared as Store.storeDatabase
			            return Store(storeDatabase: storeDatabase)
			        }
			        let store: Store = __safeDI_store()
			        @inline(never) func __safeDI_cache() -> Cache {
			            let database = Database()
			            let entry = Entry(database: database)
			            return Cache(database: database, entry: entry)
			        }
			        let cache: Cache = __safeDI_cache()
			        self.init(store: store, cache: cache)
			    }
			}

			extension Vault {
			    public enum __safeDI_Vault_37EE64D5CE97F78B {}
			}
			""",
		])
		let seamReports = reports.filter { $0.root == "Vault" }
		#expect(seamReports.map(\.refusal) == [nil])
		#expect(seamReports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheInstanceOfWhatTheSeamsRootIsHanded_whenOneTypeRenamesItsDeferredParameterOnlyIfAvailableBeneathTheRootAndBeneathADeclarationOfItsLabel() async throws {
		// `Store` renames `database` only if available beneath `Vault`, whose initializer holds it in a `LazilyInstantiated`,
		// and beneath `Cache`, which declares a `database` of its own: the tree reads the wrapper's instance at the first
		// place and `Cache`'s value at the second. The seam's root's keys are seeded from its parameters, so the two calls
		// key `Store` apart, a variant each, whose records write each read as the tree does.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let database: Database", "@Instantiated let vault: Vault"]),
				seamFixtureType(named: "Vault", isSeam: true, declarations: ["@Instantiated let store: Store", "@Instantiated let cache: Cache"]),
				seamFixtureType(named: "Cache", declarations: ["@Instantiated let database: Database", "@Instantiated let store: Store"]),
				seamFixtureType(named: "Store", declarations: [#"@Received(fulfilledByDependencyNamed: "database", ofType: Database.self, onlyIfAvailable: true) let storeDatabase: Database?"#]),
				seamFixtureType(named: "Database", isFinalClass: true, declarations: []),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        let database = Database()
			        func __safeDI_vault() -> Vault {
			            _ = Vault.__safeDI_Vault_37EE64D5CE97F78B.self
			            return Vault(__safeDI_database: database)
			        }
			        let vault: Vault = __safeDI_vault()
			        self.init(database: database, vault: vault)
			    }
			}
			""",
			"Vault+SafeDI.swift": generatedFileHeader + """
			extension Vault {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_database __safeDI_database_: @autoclosure @escaping () -> Database?) {
			        let database = LazilyInstantiated<Database?>(__safeDI_database_)
			        @inline(never) func __safeDI_store() -> Store {
			            let storeDatabase: Database? = database.instance // Declared as Store.storeDatabase
			            return Store(storeDatabase: storeDatabase)
			        }
			        let store: Store = __safeDI_store()
			        @inline(never) func __safeDI_store_(database: Database) -> Store {
			            let storeDatabase: Database? = database // Declared as Store.storeDatabase
			            return Store(storeDatabase: storeDatabase)
			        }
			        @inline(never) func __safeDI_cache() -> Cache {
			            let database = Database()
			            let store: Store = __safeDI_store_(database: database)
			            return Cache(database: database, store: store)
			        }
			        let cache: Cache = __safeDI_cache()
			        self.init(store: store, cache: cache)
			    }
			}

			extension Vault {
			    public enum __safeDI_Vault_37EE64D5CE97F78B {}
			}
			""",
		])
		let seamReports = reports.filter { $0.root == "Vault" }
		#expect(seamReports.map(\.refusal) == [nil])
		#expect(seamReports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheInstanceOfWhatTheSeamsRootIsHanded_whenATypeBeneathTheSeamReceivesItsDeferredParameterOnlyIfAvailable() async throws {
		// `Vault`'s initializer holds `database` in a `LazilyInstantiated`, which `Index` receives and is the nearest
		// declaration of `Entry`'s receive only if available. Rule 1 keys that read alike whether the root's parameter
		// answers it or nothing does, so the answers find the wrapper, and the record passes its instance, as the tree does.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let database: Database", "@Instantiated let vault: Vault"]),
				seamFixtureType(named: "Vault", isSeam: true, declarations: ["@Instantiated let index: Index", "@Instantiated let entry: Entry"]),
				seamFixtureType(named: "Index", declarations: ["@Received let database: Database"]),
				seamFixtureType(named: "Entry", declarations: ["@Received(onlyIfAvailable: true) let database: Database?"]),
				seamFixtureType(named: "Database", isFinalClass: true, declarations: []),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        let database = Database()
			        func __safeDI_vault() -> Vault {
			            _ = Vault.__safeDI_Vault_699FBEB932A6412E.self
			            return Vault(__safeDI_database: database)
			        }
			        let vault: Vault = __safeDI_vault()
			        self.init(database: database, vault: vault)
			    }
			}
			""",
			"Vault+SafeDI.swift": generatedFileHeader + """
			extension Vault {
			    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
			    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
			    public init(__safeDI_database: @autoclosure @escaping () -> Database) {
			        let database = LazilyInstantiated<Database>(__safeDI_database)
			        let index = Index(database: database.instance)
			        let entry = Entry(database: database.instance)
			        self.init(index: index, entry: entry)
			    }
			}

			extension Vault {
			    public enum __safeDI_Vault_699FBEB932A6412E {}
			}
			""",
		])
		let seamReports = reports.filter { $0.root == "Vault" }
		#expect(seamReports.map(\.refusal) == [nil])
		#expect(seamReports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsTheTreesCaptureError_whenRootsAreLaidOutFromNodeRecordsAndASendableFunctionCapturesAnInstantiator() async {
		// The records cannot report the capture, so the world is refused (`NodeRecordRefusal.sendableFunctionCapturesWrapper`)
		// and its root keeps the tree whose check reports it, also where every root node records accept is laid out from
		// them.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Settings.swift"]):7:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Root -> Settings. SafeDI builds `settingsBuilder: SendableInstantiator<Settings>` on `Root` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `Root`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `Root`, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too.
				\(fixtures["Root.swift"]):7:5: note: `childBuilder: Instantiator<Child>` is declared here
				"""
			},
		) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(
					swiftFileContent: [
						"""
						@Instantiable(isRoot: true)
						public final class Root: Instantiable {
						    public init(childBuilder: Instantiator<Child>, settingsBuilder: SendableInstantiator<Settings>) {
						        fatalError("SafeDI doesn't inspect the initializer body")
						    }

						    @Instantiated let childBuilder: Instantiator<Child>
						    @Instantiated let settingsBuilder: SendableInstantiator<Settings>
						}
						""",
						"""
						@Instantiable
						public final class Child: Instantiable {
						    public init() {}
						}
						""",
						"""
						@Instantiable
						public final class Settings: Instantiable {
						    public init(childBuilder: Instantiator<Child>) {
						        fatalError("SafeDI doesn't inspect the initializer body")
						    }

						    @Received let childBuilder: Instantiator<Child>
						}
						""",
					],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
				)
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsTheTreesCaptureError_whenRootsAreLaidOutFromNodeRecordsAndOneVariantIsCalledBeforeAndAfterTheLazyWrapperItCaptures() async {
		// `Root` builds `Screen` twice: through `screenBuilder`, which `Store` receives, so it is built before `store` and
		// `Detail`'s read only if available is passed `nil` there; and through `otherScreenBuilder`, built after `store`,
		// whose `Detail` reads the wrapper from inside `detailBuilder`'s `@Sendable` function. Rule 1 keys the read alike
		// either way, so one variant of `Detail` serves both calls, and the call that answers the read finds the capture
		// whichever call the walk meets first (`DeclarationsAnsweringReads`): the world is refused, and its root keeps the
		// tree whose check reports the capture.
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		await assertThrowsError(containing: "cannot be received inside a `@Sendable` function in chain: Root -> Screen -> Detail") {
			try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
				try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { _ in }) {
					try await executeSafeDIToolTest(
						swiftFileContent: [
							"""
							@Instantiable(isRoot: true)
							public final class Root: Instantiable {
							    public init(store: LazilyInstantiated<Store>, otherScreenBuilder: Instantiator<Screen>, screenBuilder: SendableErasedInstantiator<(), AnyScreen>) {
							        fatalError("SafeDI doesn't inspect the initializer body")
							    }

							    @Instantiated let store: LazilyInstantiated<Store>
							    @Instantiated let otherScreenBuilder: Instantiator<Screen>
							    @Instantiated(fulfilledByType: "Screen", erasedToConcreteExistential: true) let screenBuilder: SendableErasedInstantiator<(), AnyScreen>
							}
							""",
							"""
							@Instantiable
							public final class Screen: Instantiable, @unchecked Sendable {
							    public init(detailBuilder: SendableInstantiator<Detail>) {
							        fatalError("SafeDI doesn't inspect the initializer body")
							    }

							    @Instantiated let detailBuilder: SendableInstantiator<Detail>
							}

							public final class AnyScreen: Sendable {
							    public init(_ screen: Screen) {}
							}
							""",
							"""
							@Instantiable
							public final class Detail: Instantiable, @unchecked Sendable {
							    public init(store: LazilyInstantiated<Store>?) {
							        fatalError("SafeDI doesn't inspect the initializer body")
							    }

							    @Received(onlyIfAvailable: true) let store: LazilyInstantiated<Store>?
							}
							""",
							"""
							@Instantiable
							public final class Store: Instantiable, @unchecked Sendable {
							    public init(screenBuilder: SendableErasedInstantiator<(), AnyScreen>) {
							        fatalError("SafeDI doesn't inspect the initializer body")
							    }

							    @Received let screenBuilder: SendableErasedInstantiator<(), AnyScreen>
							}
							""",
						],
						buildSwiftOutputDirectory: true,
						filesToDelete: &filesMade,
					)
				}
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesWorldForCapture_whenTypeInsideSendableBuilderReceivesLoopMemberBuildingItOnlyIfAvailable() async {
		// `Inner`, built in `T4`'s tree by a `Sendable` builder, receives `t4Builder` only if available. `t4Builder`'s builder
		// function makes `t4Builder` again (`TypeFactsWorld.madeAgain(from:)`), so the receive is given, not passed `nil`,
		// and captures a wrapper that is not `Sendable`: node records refuse the world for the capture, whatever its layout.
		let treeForcers = await Self.treeForcers(ofRootNamed: "Root") {
			await assertThrowsError(
				diagnostics: { fixtures in
					"""
					\(fixtures["Inner.swift"]):7:5: error: @Received property `t4Builder: Instantiator<T4>?` cannot be received inside a `@Sendable` function in chain: Root -> T4 -> Inner. SafeDI builds `innerBuilder: SendableInstantiator<Inner>` on `T4` in a `@Sendable` function, which cannot capture `t4Builder: Instantiator<T4>` on `Root`, because `Instantiator<T4>` is not `Sendable`. Declare `t4Builder` on `Root`, and this property, as `SendableInstantiator<T4>` to fix. `SendableInstantiator<T4>` builds `T4` in a `@Sendable` function, so what the tree of `T4` receives from outside that function must be `Sendable` too.
					\(fixtures["Root.swift"]):7:5: note: `t4Builder: Instantiator<T4>` is declared here
					"""
				},
			) {
				try await executeSafeDIToolTest(swiftFileContent: Self.loopMemberReceivedInsideItsTree(builderKind: "SendableInstantiator"), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
		}
		#expect(Set(treeForcers) == [[.nodeRecordKind("sendableFunctionCapturesWrapper")]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutWorld_whenTypeInsidePlainBuilderReceivesLoopMemberBuildingItOnlyIfAvailable() async throws {
		// The same loop with `Inner` built in a plain `Instantiator`, which captures nothing: node records accept the world
		// and their engine lays its rebinding out where the path key nests the loop's functions, so the root builds no tree.
		let treeForcers = try await Self.treeForcers(ofRootNamed: "Root") {
			_ = try await executeSafeDIToolTest(swiftFileContent: Self.loopMemberReceivedInsideItsTree(builderKind: "Instantiator"), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(Set(treeForcers) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsTheTreesFirstError_whenTwoPlacesErrorBesideARootLaidOutFromNodeRecords() async {
		// `Alpha`'s world is accepted, so the run lays it out from its records and builds no tree for it; each of the other
		// roots holds a place whose capture the tree reports. The run reports the errors a run that builds every tree
		// reports, in its order.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Settings.swift"]):7:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Root -> Settings. SafeDI builds `settingsBuilder: SendableInstantiator<Settings>` on `Root` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `Root`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `Root` and `SecondRoot`, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too.
				\(fixtures["Root.swift"]):7:5: note: `childBuilder: Instantiator<Child>` is declared here
				\(fixtures["Settings.swift"]):7:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: SecondRoot -> Settings. SafeDI builds `settingsBuilder: SendableInstantiator<Settings>` on `SecondRoot` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `SecondRoot`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `Root` and `SecondRoot`, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too.
				\(fixtures["SecondRoot.swift"]):7:5: note: `childBuilder: Instantiator<Child>` is declared here
				"""
			},
		) {
			var filesMade = [URL]()
			defer { filesToDelete += filesMade }
			return try await executeSafeDIToolTest(
				swiftFileContent: Self.twoErroringPlacesFixture,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesMade,
			)
		}
	}

	/// How the first screens of `lazyStateFixture(firstScreen:)` read their entry's lazily instantiated `state`.
	enum LazyStateReader: CaseIterable, Sendable {
		/// Each first screen receives `state` by value, after building a sibling eagerly.
		case readLate
		/// No first screen receives `state`; only the last screens, behind instantiators, do.
		case neverRead
		/// Each first screen and its eagerly built sibling both receive `state` by value.
		case readByTwoReceivers
	}

	/// Each entry declares its `state` lazily, and its last screen opens the entry again under another label, so the root is
	/// built two ways and laid out from the per-type plan. Records create `state` where today's tree does: when a receiver
	/// is built, after the siblings its builder function builds before it, never at the call of its function, and not at all
	/// while nothing reads it.
	@Test(arguments: LazyStateReader.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_createsLazyStateWhereTreeDoes_whenEntryOpenedAgainDeclaresStateLazily(reader: LazyStateReader) async throws {
		let fixtureFiles = Self.lazyStateFixture(firstScreen: reader)
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		// The order in which opening the screens runs the initializers, from the root and from the entry opened again.
		func creationOrder(of path: String) -> String {
			"""
			{ () -> [String] in
			    let entry = Root().featureBuilder.instantiate()
			    creationOrder = []
			    _ = entry\(path)
			    return creationOrder
			}()
			"""
		}
		let opened = ".first1Builder.instantiate()"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "first screen", expression: creationOrder(of: opened)),
				DifferentialValueProbe(name: "last screen", expression: creationOrder(of: opened + ".last1Builder.instantiate()")),
				DifferentialValueProbe(name: "first screen opened again", expression: creationOrder(of: opened + ".last1Builder.instantiate().entryBuilder.instantiate()" + opened)),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off. The orders are those 2.4.5's tree builds.
		guard let description else { return }
		switch reader {
		case .readLate:
			#expect(description == """
			probe first screen
			Array<String>
			  0: String "Sibling"
			  1: String "State"
			probe last screen
			Array<String>
			  0: String "Sibling"
			  1: String "State"
			probe first screen opened again
			Array<String>
			  0: String "Sibling"
			  1: String "State"
			  2: String "Sibling"
			  3: String "State"

			""")
		case .neverRead:
			#expect(description == """
			probe first screen
			Array<String>
			  0: String "Sibling"
			probe last screen
			Array<String>
			  0: String "Sibling"
			  1: String "State"
			probe first screen opened again
			Array<String>
			  0: String "Sibling"
			  1: String "State"
			  2: String "Sibling"

			""")
		case .readByTwoReceivers:
			#expect(description == """
			probe first screen
			Array<String>
			  0: String "State"
			  1: String "Sibling"
			probe last screen
			Array<String>
			  0: String "State"
			  1: String "Sibling"
			probe first screen opened again
			Array<String>
			  0: String "State"
			  1: String "Sibling"
			  2: String "State"
			  3: String "Sibling"

			""")
		}
	}

	/// Approved difference 64: the tree's copies of each first and last screen's function, one per class of the places that
	/// call it, are the records' one function per type.
	@Test(arguments: LazyStateReader.allCases)
	mutating func normalized_approvesEntry64_whenTreeCopiesFunctionsTheRecordsDeclareOncePerType(reader: LazyStateReader) async throws {
		let texts = try await lazyStateTexts(reader: reader)
		#expect(texts.nodeRecords != texts.tree)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: texts.nodeRecords, treeText: texts.tree)?.entries == [64])
	}

	/// Every call in the records' text that passes another argument than it does (one left out, one added, two values
	/// swapped, or a wrapper's instance passed in its place, or the other way around) is no longer the tree's text.
	@Test(arguments: LazyStateReader.allCases)
	mutating func normalized_returnsNil_whenACallInTheRecordsPassesAnotherArgument(reader: LazyStateReader) async throws {
		let texts = try await lazyStateTexts(reader: reader)
		let mutations = Self.argumentMutations(of: texts.nodeRecords)
		#expect(mutations.count > 50)
		for mutation in mutations {
			#expect(ApprovedDifferences.normalized(nodeRecordsText: mutation, treeText: texts.tree) == nil, "\(mutation)")
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Three roots: `Alpha`, which node records lay out, and two that each build `Settings` in a `@Sendable` function
	/// that captures their own `childBuilder`, which is not `Sendable`.
	private static let twoErroringPlacesFixture = [
		"""
		@Instantiable(isRoot: true)
		public final class Alpha: Instantiable {
		    public init(child: Child) {
		        fatalError("SafeDI doesn't inspect the initializer body")
		    }

		    @Instantiated let child: Child
		}
		""",
		"""
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(childBuilder: Instantiator<Child>, settingsBuilder: SendableInstantiator<Settings>) {
		        fatalError("SafeDI doesn't inspect the initializer body")
		    }

		    @Instantiated let childBuilder: Instantiator<Child>
		    @Instantiated let settingsBuilder: SendableInstantiator<Settings>
		}
		""",
		"""
		@Instantiable(isRoot: true)
		public final class SecondRoot: Instantiable {
		    public init(childBuilder: Instantiator<Child>, settingsBuilder: SendableInstantiator<Settings>) {
		        fatalError("SafeDI doesn't inspect the initializer body")
		    }

		    @Instantiated let childBuilder: Instantiator<Child>
		    @Instantiated let settingsBuilder: SendableInstantiator<Settings>
		}
		""",
		"""
		@Instantiable
		public final class Child: Instantiable {
		    public init() {}
		}
		""",
		"""
		@Instantiable
		public final class Settings: Instantiable {
		    public init(childBuilder: Instantiator<Child>) {
		        fatalError("SafeDI doesn't inspect the initializer body")
		    }

		    @Received let childBuilder: Instantiator<Child>
		}
		""",
	]

	/// `Root` builds `T4` in an `Instantiator`, which builds `Inner` in a builder of `builderKind`; `Inner` receives
	/// `t4Builder` only if available.
	private static func loopMemberReceivedInsideItsTree(builderKind: String) -> [String] {
		[
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(t4Builder: Instantiator<T4>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let t4Builder: Instantiator<T4>
			}
			""",
			"""
			@Instantiable
			public final class T4: Instantiable {
			    public init(innerBuilder: \(builderKind)<Inner>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let innerBuilder: \(builderKind)<Inner>
			}
			""",
			"""
			@Instantiable
			public final class Inner: Instantiable {
			    public init(t4Builder: Instantiator<T4>?) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received(onlyIfAvailable: true) let t4Builder: Instantiator<T4>?
			}
			""",
		]
	}

	/// What forces the tree of the root named `root` in each run `body` makes (`NodeRecordsObservation.treeForcersObserver`),
	/// decided before any check of the trees, so a run that throws hands it too.
	private static func treeForcers(ofRootNamed root: String, _ body: () async throws -> Void) async rethrows -> [[TreeForcer]] {
		let (stream, continuation) = AsyncStream.makeStream(of: [TreeForcer].self)
		try await NodeRecordsObservation.$treeForcersObserver.withValue(TaskLocalFunction { observedRoot, treeForcers in
			if observedRoot == root {
				continuation.yield(treeForcers)
			}
		}) {
			try await body()
		}
		continuation.finish()
		var treeForcers = [[TreeForcer]]()
		for await forcers in stream {
			treeForcers.append(forcers)
		}
		return treeForcers
	}

	/// What `body` returns with every root node records accept laid out from them, and the report of each root of the run.
	/// A root opening `Entry`, which declares `state` lazily and opens `First0` and `First1`; each reads `state` as
	/// `firstScreen` says and opens `Last0` and `Last1`, which receive `state`, and `Last1` opens `Entry` again, as the last
	/// screen of features that open one another does. `State` and `Sibling` log their creation.
	private static func lazyStateFixture(firstScreen: LazyStateReader) -> [String: String] {
		let siblingReadsState = firstScreen == .readByTwoReceivers
		var fixtureFiles = [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let featureBuilder: Instantiator<Entry>"]),
			"Entry.swift": seamFixtureType(named: "Entry", isFinalClass: true, declarations: ["@Instantiated let state: LazilyInstantiated<State>", "@Instantiated let first0Builder: Instantiator<First0>", "@Instantiated let first1Builder: Instantiator<First1>"]),
			"Last0.swift": seamFixtureType(named: "Last0", isFinalClass: true, declarations: ["@Received let state: State"]),
			"Last1.swift": seamFixtureType(named: "Last1", isFinalClass: true, declarations: ["@Received let state: State", "@Instantiated let entryBuilder: Instantiator<Entry>"]),
			"Sibling.swift": """
			nonisolated(unsafe) public var creationOrder = [String]()

			@Instantiable
			public final class Sibling: Instantiable {
			    public init(\(siblingReadsState ? "state: State" : "")) {
			        \(siblingReadsState ? "self.state = state" : "")
			        creationOrder.append("Sibling")
			    }
			    \(siblingReadsState ? "@Received let state: State" : "")
			}
			""",
			"State.swift": """
			@Instantiable
			public final class State: Instantiable {
			    public init() { creationOrder.append("State") }
			}
			""",
		]
		for position in 0..<2 {
			let readsState = firstScreen != .neverRead
			fixtureFiles["First\(position).swift"] = seamFixtureType(
				named: "First\(position)",
				isFinalClass: true,
				declarations: ["@Instantiated let sibling: Sibling"] + (readsState ? ["@Received let state: State"] : []) + ["@Instantiated let last0Builder: Instantiator<Last0>", "@Instantiated let last1Builder: Instantiator<Last1>"],
			)
		}
		return fixtureFiles
	}

	/// The records' and the tree's texts of `lazyStateFixture(firstScreen:)`'s root: the first from a run that lays it out
	/// from its node records, the second from a run that keeps every root's tree, and so lays the root out from it.
	private mutating func lazyStateTexts(reader: LazyStateReader) async throws -> NodeRecordsComparedTexts {
		let fixtureFiles = Self.lazyStateFixture(firstScreen: reader)
		let (recordsOutput, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.first(where: { $0.root == "Root" })?.isLaidOutFromNodeRecords == true)
		let treeOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, keepsEveryTree: true)
		return try NodeRecordsComparedTexts(tree: Self.rootExtension(of: treeOutput), nodeRecords: Self.rootExtension(of: recordsOutput))
	}

	/// The extension `Root+SafeDI.swift` declares in `output`, without the file's header.
	private static func rootExtension(of output: TestOutput) throws -> String {
		let file = try #require(output.generatedFiles?["Root+SafeDI.swift"])
		let start = try #require(file.range(of: "extension Root"))
		return String(file[start.lowerBound...]).trimmingCharacters(in: .newlines)
	}

	/// `text` with one argument of one call changed, for each argument of each call: left out, a value added beside it,
	/// its value swapped with the next argument's, and a wrapper's instance passed for the wrapper or the wrapper for its
	/// instance.
	private static func argumentMutations(of text: String) -> [String] {
		let lines = text.components(separatedBy: "\n")
		var mutations = [String]()
		for index in lines.indices where !lines[index].contains("func ") {
			let line = lines[index]
			guard let open = line.firstIndex(of: "("), let close = line.lastIndex(of: ")"), open < close else { continue }
			let parts = line[line.index(after: open)..<close].components(separatedBy: ", ")
			guard parts.allSatisfy({ $0.contains(": ") }) else { continue }
			func mutated(_ parts: [String]) -> String {
				var mutatedLines = lines
				mutatedLines[index] = String(line[...open]) + parts.joined(separator: ", ") + String(line[close...])
				return mutatedLines.joined(separator: "\n")
			}
			for (position, part) in parts.enumerated() {
				var leftOut = parts
				leftOut.remove(at: position)
				mutations.append(mutated(leftOut))
				var added = parts
				added.insert("extra: \(part.components(separatedBy: ": ")[1])", at: position + 1)
				mutations.append(mutated(added))
				if position + 1 < parts.count {
					var swapped = parts
					let (label, value) = (part.components(separatedBy: ": ")[0], part.components(separatedBy: ": ")[1])
					let (nextLabel, nextValue) = (parts[position + 1].components(separatedBy: ": ")[0], parts[position + 1].components(separatedBy: ": ")[1])
					swapped[position] = "\(label): \(nextValue)"
					swapped[position + 1] = "\(nextLabel): \(value)"
					if swapped != parts {
						mutations.append(mutated(swapped))
					}
				}
				var otherValue = parts
				otherValue[position] = part.hasSuffix(".instance") ? String(part.dropLast(".instance".count)) : part + ".instance"
				mutations.append(mutated(otherValue))
			}
		}
		return mutations
	}

	private static func layingOutRoots<Output>(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await body(&filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		// A seam's own root also reports how its place graph's drafts differ from its places, which compares no records.
		for await report in stream where report.placesDraftDifferences == nil {
			reports.append(report)
		}
		return (output, reports)
	}
}
