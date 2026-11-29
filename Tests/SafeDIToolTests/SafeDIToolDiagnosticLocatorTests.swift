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

/// A `.safedi` file keeps each location as its file and rank, never its line or column, so a run that reports a
/// diagnostic about another module's declaration reads that declaration's file again to print its line, column and
/// fix-its (`DiagnosticLocator`). Each test runs `generate` as Bazel does, once per module, `Feature` beneath `App`.
/// A readable file's diagnostics with their fix-its are `SafeDIToolAccessEnforcementTests`' `.moduleInfo` cases.
struct SafeDIToolDiagnosticLocatorTests: ~Copyable {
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
	mutating func generate_locatesErrorAndFixItInAnotherModulesFile_whenFileIsReadable() async throws {
		let project = try makeProject(featureFiles: ["Service.swift": Self.packageServiceWithInternalInitializer])
		try await project.runFeature()

		let description = try await project.appErrorDescription()

		#expect(description == """
		\(project.featurePath("Service.swift")):3:5: error: `Service`’s initializer is `internal`, so module `App`, another module of the same package, cannot call it in the code SafeDI generates. Make the initializer `package` to fix.
		\(project.featurePath("Service.swift")):3:5-3:5: fixit: package\(" ")
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_printsFileAndMessageWithoutLine_whenAnotherModulesFileCannotBeRead() async throws {
		let project = try makeProject(
			featureFiles: ["Store.swift": Self.publicStore],
			appFiles: ["Store.swift": Self.publicStore, "Root.swift": Self.rootInstantiatingStore],
		)
		try await project.runFeature()
		try FileManager.default.removeItem(atPath: project.featurePath("Store.swift"))

		let description = try await project.appErrorDescription()

		#expect(description == """
		\(project.appPath("Store.swift")):1:1: error: `Store` is declared in modules `App` and `Feature`. SafeDI tells apart by name the @Instantiable types a module can name. Rename one.
		\(project.featurePath("Store.swift")): error: `Store` is declared in modules `App` and `Feature`. SafeDI tells apart by name the @Instantiable types a module can name. Rename one.
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_printsFileAndMessageWithoutLineOrFixIt_whenAnotherModulesFileHoldsOtherDeclarationsSinceItsRun() async throws {
		let project = try makeProject(featureFiles: ["Service.swift": Self.packageServiceWithInternalInitializer])
		try await project.runFeature()
		// A declaration added since `Feature`'s run gives the file another number of locations than its `.safedi` records.
		try (Self.packageServiceWithInternalInitializer + """


		@Instantiable
		package final class Added: Instantiable {
		    package init() {}
		}
		""").write(toFile: project.featurePath("Service.swift"), atomically: true, encoding: .utf8)

		let description = try await project.appErrorDescription()

		#expect(description == """
		\(project.featurePath("Service.swift")): error: `Service`’s initializer is `internal`, so module `App`, another module of the same package, cannot call it in the code SafeDI generates. Make the initializer `package` to fix.
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_locatesErrorAtDeclarationOfActiveClause_whenAnotherModulesFileDeclaresTypeInEachClauseOfConditionOnlyThatModuleSets() async throws {
		let project = try makeProject(featureFiles: ["Service.swift": Self.packageServiceInEachClauseOfFeatureCondition])
		try await project.runFeature(arguments: ["--active-compilation-conditions", "FEATURE_X"])

		let description = try await project.appErrorDescription()

		#expect(description == """
		\(project.featurePath("Service.swift")):4:5: error: `Service`’s initializer is `internal`, so module `App`, another module of the same package, cannot call it in the code SafeDI generates. Make the initializer `package` to fix.
		\(project.featurePath("Service.swift")):4:5-4:5: fixit: package\(" ")
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func queryGraph_exportsLinesOfDeclarationsInActiveClause_whenModuleInfoFileOfModuleThatSetsConditionIsRead() async throws {
		let project = try makeProject(featureFiles: ["Service.swift": Self.packageServiceInEachClauseOfFeatureCondition])
		try await project.runFeature(arguments: ["--active-compilation-conditions", "FEATURE_X"])

		let report = try await QueryGraph.parse(["--module-info", project.moduleInfo(ofModule: "Feature").path]).graph()

		#expect(report.declarations.map(\.id) == ["Feature.Service"])
		#expect(report.declarations.map(\.line) == [2])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func queryGraph_exportsLinesOfDependenciesAndErrors_whenModuleInfoFileIsRead() async throws {
		let project = try makeProject(
			featureFiles: ["Store.swift": Self.publicStore, "Root.swift": Self.rootInstantiatingStore],
			appFiles: ["Store.swift": Self.publicStore],
		)
		try await project.runFeature()

		let report = try await QueryGraph.parse([
			"--include", project.root.appendingPathComponent("Sources/App").path,
			"--module-info", project.moduleInfo(ofModule: "Feature").path,
		]).graph()

		#expect(report.declarations.map(\.id) == ["App.Store", "Feature.Root", "Feature.Store"])
		#expect(report.declarations.map(\.line) == [1, 1, 1])
		#expect(report.declarations.map { $0.dependencies.map(\.line) } == [[], [7], []])
		#expect(report.errors.map(\.line) == [1, 1])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func queryGraph_exportsNoLineOfModuleInfoFilesDeclarations_whenTheirFileCannotBeRead() async throws {
		let project = try makeProject(featureFiles: ["Store.swift": Self.publicStore])
		try await project.runFeature()
		try FileManager.default.removeItem(atPath: project.featurePath("Store.swift"))

		let report = try await QueryGraph.parse(["--module-info", project.moduleInfo(ofModule: "Feature").path]).graph()

		#expect(report.declarations.map(\.id) == ["Feature.Store"])
		#expect(report.declarations.map(\.line) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func queryNeeds_locatesErrorInModuleInfoFilesFile_whenModuleInfoFileIsRead() async throws {
		let project = try makeProject(
			featureFiles: ["Store.swift": Self.publicStore],
			appFiles: ["Store.swift": Self.publicStore],
		)
		try await project.runFeature()

		let description: String
		do {
			_ = try await QueryNeeds.parse([
				"Store",
				"--include", project.root.appendingPathComponent("Sources/App").path,
				"--module-info", project.moduleInfo(ofModule: "Feature").path,
			]).query()
			description = "The query threw no error"
		} catch {
			description = "\(error)"
		}

		#expect(description == """
		\(project.root.appendingPathComponent("Sources/App").path)/Store.swift:1:1: error: `Store` is declared in modules `App` and `Feature`. SafeDI tells apart by name the @Instantiable types a module can name. Rename one.
		\(project.featurePath("Store.swift")):1:1: error: `Store` is declared in modules `App` and `Feature`. SafeDI tells apart by name the @Instantiable types a module can name. Rename one.
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func queryGraph_exportsNoLineOfModuleInfoFilesDeclarations_whenTwoDeclarationsOfOneShapeTradePlacesSinceItsRun() async throws {
		let project = try makeProject(featureFiles: ["Shop.swift": Self.publicStore + "\n\n" + Self.publicCart])
		try await project.runFeature()
		// The file holds as many locations as `Feature`'s `.safedi` records, but each rank now belongs to the other type.
		try (Self.publicCart + "\n\n" + Self.publicStore).write(toFile: project.featurePath("Shop.swift"), atomically: true, encoding: .utf8)

		let report = try await QueryGraph.parse(["--module-info", project.moduleInfo(ofModule: "Feature").path]).graph()

		#expect(report.declarations.map(\.id) == ["Feature.Cart", "Feature.Store"])
		#expect(report.declarations.map(\.line) == [nil, nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func queryGraph_exportsMovedLinesOfModuleInfoFilesDeclarations_whenLinesAreAddedAboveThemSinceItsRun() async throws {
		// The file's configuration and `package` plain type declaration are ranked beside its instantiables.
		let declarations = "#SafeDIConfiguration()\n\npackage struct Token {}\n\n" + Self.publicStore + "\n\n" + Self.publicCart
		let project = try makeProject(featureFiles: ["Shop.swift": declarations])
		try await project.runFeature()
		try ("// Added since the run.\n\n" + declarations).write(toFile: project.featurePath("Shop.swift"), atomically: true, encoding: .utf8)

		let report = try await QueryGraph.parse(["--module-info", project.moduleInfo(ofModule: "Feature").path]).graph()

		#expect(report.declarations.map(\.id) == ["Feature.Cart", "Feature.Store"])
		#expect(report.declarations.map(\.line) == [12, 7])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_printsFileAndMessageWithoutLineOrFixIt_whenTwoOfAnotherModulesDeclarationsOfOneShapeTradePlacesSinceItsRun() async throws {
		let project = try makeProject(featureFiles: ["Service.swift": Self.packageServiceWithInternalInitializer + "\n\n" + Self.packageOtherWithInternalInitializer])
		try await project.runFeature()
		try (Self.packageOtherWithInternalInitializer + "\n\n" + Self.packageServiceWithInternalInitializer)
			.write(toFile: project.featurePath("Service.swift"), atomically: true, encoding: .utf8)

		let description = try await project.appErrorDescription()

		#expect(description == """
		\(project.featurePath("Service.swift")): error: `Service`’s initializer is `internal`, so module `App`, another module of the same package, cannot call it in the code SafeDI generates. Make the initializer `package` to fix.
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func queryNeeds_printsModuleInfoFilesFileWithoutLine_whenTwoOfItsDeclarationsOfOneShapeTradePlacesSinceItsRun() async throws {
		let project = try makeProject(
			featureFiles: ["Shop.swift": Self.publicStore + "\n\n" + Self.publicCart],
			appFiles: ["Store.swift": Self.publicStore],
		)
		try await project.runFeature()
		try (Self.publicCart + "\n\n" + Self.publicStore).write(toFile: project.featurePath("Shop.swift"), atomically: true, encoding: .utf8)

		let description: String
		do {
			_ = try await QueryNeeds.parse([
				"Store",
				"--include", project.root.appendingPathComponent("Sources/App").path,
				"--module-info", project.moduleInfo(ofModule: "Feature").path,
			]).query()
			description = "The query threw no error"
		} catch {
			description = "\(error)"
		}

		#expect(description == """
		\(project.root.appendingPathComponent("Sources/App").path)/Store.swift:1:1: error: `Store` is declared in modules `App` and `Feature`. SafeDI tells apart by name the @Instantiable types a module can name. Rename one.
		\(project.featurePath("Shop.swift")): error: `Store` is declared in modules `App` and `Feature`. SafeDI tells apart by name the @Instantiable types a module can name. Rename one.
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func dump_printsConditionsModuleInfoFilesRunWalkedItsFilesUnder_whenModuleInfoFileIsDumped() async throws {
		let project = try makeProject(featureFiles: ["Service.swift": Self.packageServiceInEachClauseOfFeatureCondition])
		try await project.runFeature(arguments: ["--active-compilation-conditions", "FEATURE_X"])

		let json = try JSONSerialization.jsonObject(with: Data(Dump.parse([project.moduleInfo(ofModule: "Feature").path]).json().utf8)) as? [String: Any]

		#expect(json?["activeCompilationConditions"] as? [String] == ["FEATURE_X"])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_locatesErrorInAnotherModulesFileUnderResolvedRootOfInput_whenRecordedRelativePathOpensOnlyThere() async throws {
		// As in a sandboxed Bazel action: `App`'s run reads its own files through symbolic links into the execution root,
		// which alone holds `Feature`'s file at the relative path `Feature`'s `.safedi` records.
		let project = try makeProject(
			featureFiles: ["Store.swift": Self.publicStore],
			appFiles: ["Store.swift": Self.publicStore, "Root.swift": Self.rootInstantiatingStore],
			underWorkingDirectory: true,
		)
		try await project.runFeature()
		let executionRoot = project.root.appendingPathComponent("ExecutionRoot")
		for relativePath in [project.featurePath("Store.swift"), project.appPath("Store.swift"), project.appPath("Root.swift")] {
			let destination = executionRoot.appendingPathComponent(relativePath)
			try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
			try FileManager.default.moveItem(atPath: relativePath, toPath: destination.path)
		}
		for relativePath in [project.appPath("Store.swift"), project.appPath("Root.swift")] {
			try FileManager.default.createSymbolicLink(atPath: relativePath, withDestinationPath: executionRoot.appendingPathComponent(relativePath).path)
		}
		#expect(!FileManager.default.fileExists(atPath: project.featurePath("Store.swift")))

		let description = try await project.appErrorDescription()

		#expect(description == """
		\(project.appPath("Store.swift")):1:1: error: `Store` is declared in modules `App` and `Feature`. SafeDI tells apart by name the @Instantiable types a module can name. Rename one.
		\(project.featurePath("Store.swift")):1:1: error: `Store` is declared in modules `App` and `Feature`. SafeDI tells apart by name the @Instantiable types a module can name. Rename one.
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_locatesErrorsInTwoOfAnotherModulesFilesUnderResolvedRootOfInput_whenEachRecordedRelativePathOpensOnlyThere() async throws {
		// As above, with two of `Feature`'s files that each open only under the execution root: the second is read under
		// the roots the first found.
		let project = try makeProject(
			featureFiles: ["Cart.swift": Self.publicCart, "Store.swift": Self.publicStore],
			appFiles: ["Cart.swift": Self.publicCart, "Store.swift": Self.publicStore, "Root.swift": Self.rootInstantiatingStoreAndCart],
			underWorkingDirectory: true,
		)
		try await project.runFeature()
		let executionRoot = project.root.appendingPathComponent("ExecutionRoot")
		let appFiles = ["Cart.swift", "Root.swift", "Store.swift"].map(project.appPath)
		for relativePath in [project.featurePath("Cart.swift"), project.featurePath("Store.swift")] + appFiles {
			let destination = executionRoot.appendingPathComponent(relativePath)
			try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
			try FileManager.default.moveItem(atPath: relativePath, toPath: destination.path)
		}
		for relativePath in appFiles {
			try FileManager.default.createSymbolicLink(atPath: relativePath, withDestinationPath: executionRoot.appendingPathComponent(relativePath).path)
		}
		#expect(!FileManager.default.fileExists(atPath: project.featurePath("Cart.swift")))
		#expect(!FileManager.default.fileExists(atPath: project.featurePath("Store.swift")))
		let (filesRead, filesReadContinuation) = AsyncStream<String>.makeStream()

		let description = try await DiagnosticLocatorObservation.$fileReadObserver.withValue(TaskLocalFunction { filesReadContinuation.yield($0) }) {
			try await project.appErrorDescription()
		}
		filesReadContinuation.finish()

		#expect(description == """
		\(project.appPath("Cart.swift")):1:1: error: `Cart` is declared in modules `App` and `Feature`. SafeDI tells apart by name the @Instantiable types a module can name. Rename one.
		\(project.featurePath("Cart.swift")):1:1: error: `Cart` is declared in modules `App` and `Feature`. SafeDI tells apart by name the @Instantiable types a module can name. Rename one.
		\(project.appPath("Store.swift")):1:1: error: `Store` is declared in modules `App` and `Feature`. SafeDI tells apart by name the @Instantiable types a module can name. Rename one.
		\(project.featurePath("Store.swift")):1:1: error: `Store` is declared in modules `App` and `Feature`. SafeDI tells apart by name the @Instantiable types a module can name. Rename one.
		""")
		var pathsRead = [String]()
		for await path in filesRead {
			pathsRead.append(path)
		}
		#expect(pathsRead.sorted() == [project.featurePath("Cart.swift"), project.featurePath("Store.swift")])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_reportsAccessErrorAtDeclarationWithFixItUnderResolvedRootOfInput_whenRecordedRelativePathOpensOnlyThere() async throws {
		// As in a sandboxed Bazel action: the access check reads `Feature`'s file where the locator does, so the error lands
		// at the declaration to widen, with its fix-it, rather than at `App`'s reference.
		let project = try makeProject(featureFiles: ["Service.swift": Self.packageServiceWithInternalInitializer], underWorkingDirectory: true)
		try await project.runFeature()
		let executionRoot = project.root.appendingPathComponent("ExecutionRoot")
		for relativePath in [project.featurePath("Service.swift"), project.appPath("Root.swift")] {
			let destination = executionRoot.appendingPathComponent(relativePath)
			try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
			try FileManager.default.moveItem(atPath: relativePath, toPath: destination.path)
		}
		try FileManager.default.createSymbolicLink(atPath: project.appPath("Root.swift"), withDestinationPath: executionRoot.appendingPathComponent(project.appPath("Root.swift")).path)
		#expect(!FileManager.default.fileExists(atPath: project.featurePath("Service.swift")))

		let description = try await project.appErrorDescription()

		#expect(description == """
		\(project.featurePath("Service.swift")):3:5: error: `Service`’s initializer is `internal`, so module `App`, another module of the same package, cannot call it in the code SafeDI generates. Make the initializer `package` to fix.
		\(project.featurePath("Service.swift")):3:5-3:5: fixit: package\(" ")
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_locatesWarningInAnotherModulesFile_whenWarningsAreNotReplayedFromCache() async throws {
		let project = try makeProject(featureFiles: ["Owner.swift": Self.ownerInstantiatingSessionWithIt], appFiles: ["Root.swift": Self.rootInstantiatingOwner])
		try await project.runFeature()

		let output = try await project.runApp()

		#expect(output.warnings.map(\.formatted) == [
			"\(project.featurePath("Owner.swift")):7:5: warning: @Instantiated property `session: LazilyInstantiated<Session>` is instantiated whenever `Owner` is created: `Reader` is created with `Owner` and receives the instance as `session: Session`. To instantiate it lazily, receive `session: LazilyInstantiated<Session>` on `Reader`.",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_printsWarningInAnotherModulesFileWithoutLine_whenWarningsMayBeReplayedFromCache() async throws {
		let project = try makeProject(featureFiles: ["Owner.swift": Self.ownerInstantiatingSessionWithIt], appFiles: ["Root.swift": Self.rootInstantiatingOwner])
		try await project.runFeature()

		let output = try await project.runApp(arguments: ["--warnings-may-be-replayed-from-cache"])

		#expect(output.warnings.map(\.formatted) == [
			"\(project.featurePath("Owner.swift")): warning: @Instantiated property `session: LazilyInstantiated<Session>` is instantiated whenever `Owner` is created: `Reader` is created with `Owner` and receives the instance as `session: Session`. To instantiate it lazily, receive `session: LazilyInstantiated<Session>` on `Reader`.",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_locatesErrorInAnotherModulesFile_whenWarningsMayBeReplayedFromCache() async throws {
		let project = try makeProject(featureFiles: ["Service.swift": Self.packageServiceWithInternalInitializer])
		try await project.runFeature()

		let description = try await project.appErrorDescription(arguments: ["--warnings-may-be-replayed-from-cache"])

		#expect(description == """
		\(project.featurePath("Service.swift")):3:5: error: `Service`’s initializer is `internal`, so module `App`, another module of the same package, cannot call it in the code SafeDI generates. Make the initializer `package` to fix.
		\(project.featurePath("Service.swift")):3:5-3:5: fixit: package\(" ")
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsAnotherModulesFileOnce_whenTwoDiagnosticsNameIt() async throws {
		let project = try makeProject(featureFiles: ["Service.swift": """
		@Instantiable
		package final class Service: Instantiable {
		    package init() {}
		}
		"""], appPackageName: "Storefront")
		try await project.runFeature()
		let (filesRead, filesReadContinuation) = AsyncStream<String>.makeStream()

		let description = try await DiagnosticLocatorObservation.$fileReadObserver.withValue(TaskLocalFunction { filesReadContinuation.yield($0) }) {
			try await project.appErrorDescription()
		}
		filesReadContinuation.finish()

		#expect(description == """
		\(project.featurePath("Service.swift")):2:1: error: `Service` is `package`, so module `App`, in another package, cannot construct it in the code SafeDI generates. Make `Service` `public` to fix.
		\(project.featurePath("Service.swift")):2:1-2:8: fixit: public
		\(project.featurePath("Service.swift")):3:5: error: `Service`’s initializer is `package`, so module `App`, in another package, cannot call it in the code SafeDI generates. Make the initializer `public` to fix.
		\(project.featurePath("Service.swift")):3:5-3:12: fixit: public
		""")
		var pathsRead = [String]()
		for await path in filesRead {
			pathsRead.append(path)
		}
		#expect(pathsRead == [project.featurePath("Service.swift")])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsNoFileAgain_whenRunReportsNothing() async throws {
		let project = try makeProject(featureFiles: ["Service.swift": """
		@Instantiable
		public final class Service: Instantiable {
		    public init() {}
		}
		"""])
		try await project.runFeature()
		let (filesRead, filesReadContinuation) = AsyncStream<String>.makeStream()

		let output = try await DiagnosticLocatorObservation.$fileReadObserver.withValue(TaskLocalFunction { filesReadContinuation.yield($0) }) {
			try await project.runApp()
		}
		filesReadContinuation.finish()

		#expect(output.warnings.isEmpty)
		var pathsRead = [String]()
		for await path in filesRead {
			pathsRead.append(path)
		}
		#expect(pathsRead.isEmpty)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Feature`, in package `Shop`, declares `Service`, a `package` type whose initializer, at line 3, spells no modifier.
	private static let packageServiceWithInternalInitializer = """
	@Instantiable
	package final class Service: Instantiable {
	    init() {}
	}
	"""

	/// A `package` type of `Service`'s shape, which nothing instantiates.
	private static let packageOtherWithInternalInitializer = """
	@Instantiable
	package final class Other: Instantiable {
	    init() {}
	}
	"""

	/// `Feature` declares `Service` in each clause of `#if FEATURE_X`, which only `Feature`'s run sets: the active clause's
	/// initializer, at line 4, spells no modifier, as does the inactive clause's, at line 10.
	private static let packageServiceInEachClauseOfFeatureCondition = """
	#if FEATURE_X
	@Instantiable
	package final class Service: Instantiable {
	    init() {}
	}
	#else
	@Instantiable
	package final class Service: Instantiable {
	    // The other clause's declaration.
	    init() {}
	}
	#endif
	"""

	private static let publicStore = """
	@Instantiable
	public final class Store: Instantiable {
	    public init() {}
	}
	"""

	private static let rootInstantiatingStore = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(store: Store) {
	        self.store = store
	    }

	    @Instantiated let store: Store
	}
	"""

	private static let publicCart = """
	@Instantiable
	public final class Cart: Instantiable {
	    public init() {}
	}
	"""

	private static let rootInstantiatingStoreAndCart = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(store: Store, cart: Cart) {
	        self.store = store
	        self.cart = cart
	    }

	    @Instantiated let store: Store
	    @Instantiated let cart: Cart
	}
	"""

	private static let rootInstantiatingService = """
	import Feature

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(service: Service) {
	        self.service = service
	    }

	    @Instantiated let service: Service
	}
	"""

	/// `Owner` declares `session` lazily at line 7, and builds `Reader`, which reads its instance, whenever it is created.
	private static let ownerInstantiatingSessionWithIt = """
	@Instantiable
	public final class Owner: Instantiable {
	    public init(session: LazilyInstantiated<Session>, reader: Reader) {
	        self.session = session
	        self.reader = reader
	    }
	    @Instantiated let session: LazilyInstantiated<Session>
	    @Instantiated let reader: Reader
	}

	@Instantiable
	public final class Session: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(session: Session) {
	        self.session = session
	    }
	    @Received let session: Session
	}
	"""

	private static let rootInstantiatingOwner = """
	import Feature

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(owner: Owner) {
	        self.owner = owner
	    }

	    @Instantiated let owner: Owner
	}
	"""

	/// Writes `Feature`'s and `App`'s files, `App` holding `rootInstantiatingService` unless `appFiles` says otherwise.
	/// - Parameter underWorkingDirectory: Whether the project is written under the working directory's `.build`
	///   directory and its files named relative to the working directory, as a Bazel action names them, rather than by
	///   absolute paths in a temporary directory.
	private mutating func makeProject(
		featureFiles: [String: String],
		appFiles: [String: String] = ["Root.swift": rootInstantiatingService],
		appPackageName: String = "Shop",
		underWorkingDirectory: Bool = false,
	) throws -> LocatorProject {
		let workingDirectory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
		let relativeRoot = ".build/SafeDIToolTestFixtures/\(UUID().uuidString)"
		let root = underWorkingDirectory
			? workingDirectory.appendingPathComponent(relativeRoot)
			: TestTemporaryDirectory.root.appendingPathComponent("SafeDIToolDiagnosticLocatorTests-\(UUID().uuidString)")
		filesToDelete.append(root)
		let project = LocatorProject(root: root, sourcesDirectory: underWorkingDirectory ? relativeRoot : root.path, appPackageName: appPackageName)
		for (moduleName, files) in [("Feature", featureFiles), ("App", appFiles)] {
			for (fileName, content) in files {
				let path = project.path(of: fileName, inModule: moduleName)
				try FileManager.default.createDirectory(atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
				try content.write(toFile: path, atomically: true, encoding: .utf8)
			}
			try files.keys.sorted().map { project.path(of: $0, inModule: moduleName) }.joined(separator: ",")
				.write(to: project.csv(ofModule: moduleName), atomically: true, encoding: .utf8)
		}
		try project.moduleInfo(ofModule: "Feature").path.write(to: project.root.appendingPathComponent("AppDependencies.csv"), atomically: true, encoding: .utf8)
		return project
	}
}

/// Two modules' files and the paths their runs of `generate` write.
private struct LocatorProject {
	let root: URL
	/// The directory the modules' sources are under, as their files are named: absolute, or relative to the working
	/// directory.
	let sourcesDirectory: String
	let appPackageName: String

	func path(of fileName: String, inModule moduleName: String) -> String {
		"\(sourcesDirectory)/Sources/\(moduleName)/\(fileName)"
	}

	func featurePath(_ fileName: String) -> String {
		path(of: fileName, inModule: "Feature")
	}

	func appPath(_ fileName: String) -> String {
		path(of: fileName, inModule: "App")
	}

	func csv(ofModule moduleName: String) -> URL {
		root.appendingPathComponent("\(moduleName).csv")
	}

	func moduleInfo(ofModule moduleName: String) -> URL {
		root.appendingPathComponent("\(moduleName).safedi")
	}

	func runFeature(arguments: [String] = []) async throws {
		try await Generate.parse([
			csv(ofModule: "Feature").path,
			"--combined-output", root.appendingPathComponent("Feature.swift").path,
			"--module-info-output", moduleInfo(ofModule: "Feature").path,
			"--module-name", "Feature",
			"--package-name", "Shop",
			"--compiler-receives-input-paths-unchanged",
		] + arguments).generate()
	}

	@discardableResult
	func runApp(arguments: [String] = []) async throws -> Generate.Output {
		try await Generate.parse([
			csv(ofModule: "App").path,
			"--combined-output", root.appendingPathComponent("App.swift").path,
			"--module-name", "App",
			"--package-name", appPackageName,
			"--dependent-module-info-file-path", root.appendingPathComponent("AppDependencies.csv").path,
			"--compiler-receives-input-paths-unchanged",
		] + arguments).generate()
	}

	/// What `App`'s run prints for the error it throws, or a description saying it threw none.
	func appErrorDescription(arguments: [String] = []) async throws -> String {
		do {
			try await runApp(arguments: arguments)
			return "App’s run threw no error"
		} catch {
			return "\(error)"
		}
	}
}
