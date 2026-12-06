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

/// A seam whose own tree holds a cycle whose two calls of one member see a label read only if available beneath it
/// differently is laid out from its node records where neither call answers the label apart from the other, and its
/// code equals the tree's.
struct SafeDIToolSeamOwnRootOnlyIfAvailableTests: ~Copyable {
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
	mutating func generate_refusesNothingOfSeamOwnRootRecords_whenOneCallOfCycleMemberSeesLabelOnlyHiddenBySendableFunction() async throws {
		let treeOutput = try await NodeRecordsObservation.$laysOutSeamWorldRoots.withValue(false) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.hiddenLabelModules, integration: .moduleInfo, filesToDelete: &filesToDelete, generatesAsRunNoTestObserves: true)
		}
		let (stream, continuation) = AsyncStream.makeStream(of: TreeFallback.self)
		var filesMade = [URL]()
		let output = try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { root, fallback in
			if root == "Seam" {
				continuation.yield(fallback)
			}
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.hiddenLabelModules, integration: .moduleInfo, filesToDelete: &filesMade, generatesAsRunNoTestObserves: true)
		}
		filesToDelete += filesMade
		continuation.finish()
		var fallbacks = [TreeFallback]()
		for await fallback in stream {
			fallbacks.append(fallback)
		}
		// The seam's signature reads its tree, which holds a place (`signatureReadsTree`); its node records refuse nothing.
		#expect(!fallbacks.isEmpty && fallbacks.allSatisfy { $0 == .seamOwnRootTree(.signatureReadsTree) }, "The seam's own root fell back otherwise: \(fallbacks)")
		#expect(output.modules["Feature"]?.generatedFiles == treeOutput.modules["Feature"]?.generatedFiles)
	}

	@Test
	mutating func generate_writesSeamOwnRootAsItsTreeDoes_whenCallsOfCycleMemberSeeDeferredOptionalParameterAndDeclarationByValue() async throws {
		let treeOutput = try await NodeRecordsObservation.$laysOutSeamWorldRoots.withValue(false) {
			try await executeSafeDIToolTest(swiftFileContent: Self.deferredOptionalParameterFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		let (stream, continuation) = AsyncStream.makeStream(of: TreeFallback.self)
		var filesMade = [URL]()
		let output = try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { root, fallback in
			if root == "Seam" {
				continuation.yield(fallback)
			}
		}) {
			try await executeSafeDIToolTest(swiftFileContent: Self.deferredOptionalParameterFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		}
		filesToDelete += filesMade
		continuation.finish()
		var fallbacks = [TreeFallback]()
		for await fallback in stream {
			fallbacks.append(fallback)
		}
		// The type key spells the cycle parameter the seam's own root reads through an alias from its own spelling, not the
		// path key's, so the root is not laid out and its tree writes it.
		#expect(fallbacks == [.seamOwnRootTree(.notLaidOut)])
		#expect(output.generatedFiles == treeOutput.generatedFiles)
	}

	@Test
	mutating func generate_answersRenamedLabelPerCall_whenOneCallSeesSeamsParameterOnlyHiddenByScopeBeingBuilt() async throws {
		let treeOutput = try await NodeRecordsObservation.$laysOutSeamWorldRoots.withValue(false) {
			try await executeSafeDIToolTest(swiftFileContent: Self.hiddenParameterRenameFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		let (stream, continuation) = AsyncStream.makeStream(of: TreeFallback.self)
		var filesMade = [URL]()
		let output = try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { root, fallback in
			if root == "Seam" {
				continuation.yield(fallback)
			}
		}) {
			try await executeSafeDIToolTest(swiftFileContent: Self.hiddenParameterRenameFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		}
		filesToDelete += filesMade
		continuation.finish()
		var fallbacks = [TreeFallback]()
		for await fallback in stream {
			fallbacks.append(fallback)
		}
		// The calls no longer answer `token` apart: the one inside `token`, which is still being built, passes `nil`. The type
		// key still resolves the rename `aliasAuth` to the seam's parameter there, so the root is not laid out yet.
		#expect(fallbacks == [.seamOwnRootTree(.notLaidOut)])
		#expect(output.generatedFiles == treeOutput.generatedFiles)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Seam` receives `tag` only if available from its caller, a deferred optional parameter, and builds `A` through an
	/// instantiator. `A` builds `Reader`, which receives `tag` only if available, and `B` lazily. `B` builds `Impl`, which
	/// receives `tag` only if available, `A` again through an instantiator, and `tag` by value. So one call of `A`'s
	/// function sees the seam's memo of `tag` and the other `B`'s `tag`: the function takes `Tag?`, which the first call
	/// passes as the memo's instance.
	/// `Seam` receives `token` only if available and builds `Left`, which builds `token` and an instantiator of `Value`
	/// under `aliasAuth`. `Value` builds `Detail` through an instantiator, which renames `token` to `aliasAuth` only if
	/// available and builds `Reader`, which receives `token` only if available. The call of `Detail`'s function inside
	/// `Left`'s `token` sees the seam's `token` only hidden by `token` being built, so the tree passes it `nil`; the call
	/// inside `aliasAuth` sees `Left`'s `token`.
	private static let hiddenParameterRenameFiles = [
		"""
		@Instantiable(generateDependencyTree: true)
		public final class Seam: Instantiable {
			public init(left: Left, token: Value?) {
				self.left = left
				self.token = token
			}

			@Instantiated let left: Left
			@Received(onlyIfAvailable: true) let token: Value?
		}
		""",
		"""
		@Instantiable
		public final class Left: Instantiable {
			public init(token: Value, aliasAuth: Instantiator<Value>) {
				self.token = token
				self.aliasAuth = aliasAuth
			}

			@Instantiated let token: Value
			@Instantiated let aliasAuth: Instantiator<Value>
		}
		""",
		"""
		@Instantiable
		public final class Value: Instantiable {
			public init(detailBuilder: Instantiator<Detail>) {
				self.detailBuilder = detailBuilder
			}

			@Instantiated let detailBuilder: Instantiator<Detail>
		}
		""",
		"""
		@Instantiable
		public final class Detail: Instantiable {
			public init(aliasAuth: Value?, reader: Reader) {
				self.aliasAuth = aliasAuth
				self.reader = reader
			}

			@Received(fulfilledByDependencyNamed: "token", ofType: Value.self, onlyIfAvailable: true) let aliasAuth: Value?
			@Instantiated let reader: Reader
		}
		""",
		"""
		@Instantiable
		public final class Reader: Instantiable {
			public init(token: Value?) {
				self.token = token
			}

			@Received(onlyIfAvailable: true) let token: Value?
		}
		""",
	]

	private static let deferredOptionalParameterFiles = [
		"""
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(tag: Tag, note: Note, seam: Seam) {
				self.tag = tag
				self.note = note
				self.seam = seam
			}

			@Instantiated let tag: Tag
			@Instantiated let note: Note
			@Instantiated let seam: Seam
		}
		""",
		"""
		@Instantiable(generateDependencyTree: true)
		public final class Seam: Instantiable {
			public init(aBuilder: Instantiator<A>) {
				self.aBuilder = aBuilder
			}

			@Instantiated let aBuilder: Instantiator<A>
		}

		public protocol Service {}
		""",
		"""
		@Instantiable
		public final class A: Instantiable {
			public init(reader: Reader, b: LazilyInstantiated<B>) {
				self.reader = reader
				self.b = b
			}

			@Instantiated let reader: Reader
			@Instantiated let b: LazilyInstantiated<B>
		}
		""",
		"""
		@Instantiable
		public final class B: Instantiable {
			public init(service: any Service, aBuilder: Instantiator<A>, tag: Tag) {
				self.service = service
				self.aBuilder = aBuilder
				self.tag = tag
			}

			@Instantiated let service: any Service
			@Instantiated let aBuilder: Instantiator<A>
			@Instantiated let tag: Tag
		}
		""",
		"""
		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class Impl: Instantiable, Service {
			public init(tag: Tag?, note: Note) {
				self.tag = tag
				self.note = note
			}

			@Received(onlyIfAvailable: true) let tag: Tag?
			@Received let note: Note
		}
		""",
		"""
		@Instantiable
		public final class Reader: Instantiable {
			public init(tag: Tag?) {
				self.tag = tag
			}

			@Received(onlyIfAvailable: true) let tag: Tag?
		}
		""",
		"""
		@Instantiable
		public final class Tag: Instantiable {
			public init() {}
		}
		""",
		"""
		@Instantiable
		public final class Note: Instantiable {
			public init() {}
		}
		""",
	]

	/// `Seam` binds `tag` and builds `A` through a `SendableInstantiator`. `A` builds `Reader`, which requires `tag`,
	/// `Side`, which receives `tag` only if available, and `B` through a `SendableInstantiator`. `B` builds a place of
	/// `Service`, which `App`'s `Impl` fills reading `tag`, binds `tag` itself, and builds `A` again through a
	/// `SendableInstantiator`. So one call of `A`'s function sees `tag` only hidden, bound outside the `@Sendable`
	/// function the call is made in, and the other sees `B`'s `tag`, which `Side` reads only if available.
	private static let hiddenLabelModules = [
		ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
			"""
			@Instantiable(generateDependencyTree: true)
			public final class Seam: Instantiable, Sendable {
				public init(tag: Tag, aBuilder: SendableInstantiator<A>) {
					self.tag = tag
					self.aBuilder = aBuilder
				}

				@Instantiated let tag: Tag
				@Instantiated let aBuilder: SendableInstantiator<A>
			}

			public protocol Service: Sendable {}
			""",
			"""
			@Instantiable
			public final class A: Instantiable, Sendable {
				public init(reader: Reader, side: Side, bBuilder: SendableInstantiator<B>) {
					self.reader = reader
					self.side = side
					self.bBuilder = bBuilder
				}

				@Instantiated let reader: Reader
				@Instantiated let side: Side
				@Instantiated let bBuilder: SendableInstantiator<B>
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable, Sendable {
				public init(service: any Service, tag: Tag, aBuilder: SendableInstantiator<A>) {
					self.service = service
					self.tag = tag
					self.aBuilder = aBuilder
				}

				@Instantiated let service: any Service
				@Instantiated let tag: Tag
				@Instantiated let aBuilder: SendableInstantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable, Sendable {
				public init(tag: Tag) {
					self.tag = tag
				}

				@Received let tag: Tag
			}
			""",
			"""
			@Instantiable
			public final class Side: Instantiable, Sendable {
				public init(tag: Tag?, note: Note) {
					self.tag = tag
					self.note = note
				}

				@Received(onlyIfAvailable: true) let tag: Tag?
				@Received let note: Note
			}
			""",
			"""
			@Instantiable
			public final class Tag: Instantiable, Sendable {
				public init() {}
			}
			""",
			"""
			@Instantiable
			public final class Note: Instantiable, Sendable {
				public init() {}
			}
			""",
		]),
		ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
			"""
			import Feature

			@Instantiable(isRoot: true)
			public final class Root: Instantiable, Sendable {
				public init(note: Note, seam: Seam) {
					self.note = note
					self.seam = seam
				}

				@Instantiated let note: Note
				@Instantiated let seam: Seam
			}
			""",
			"""
			import Feature

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class Impl: Instantiable, Service {
				public init(tag: Tag) {
					self.tag = tag
				}

				@Received let tag: Tag
			}
			""",
		], dependencies: ["Feature"]),
	]
}
