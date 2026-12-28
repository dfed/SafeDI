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

/// A place a seam passes up from inside its fill of a place of a seam it calls, which defers a parameter, while the seam
/// that passes the place up receives the label as its own property. The place's field is that property, and a route hands
/// a fill of the place the deferring seam's memo, which the fill binds: a read of the label's optional wrapper only if
/// available was once handed `nil` there, while inline the place sits in the deferring seam's tree, which then receives the
/// label in two forms, as one module reports.
struct Old412SafeDIToolSeamDeferredParameterBesideReceivedWrapperTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: The fill takes the deferring seam's memo

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsTheWalksErrors_whenPlacesComeFromFactsAndOneCaseHoldsHolesOfTwoRoutes() async {
		// `Outer`'s two routes to `Gizmo`'s place, through `Inner` and `InnerB`, are one case of its places that holds two
		// holes, one for each route's builder. With the places from facts (`NodeRecordsObservation.assemblesPlacesFromFacts`),
		// the run reports what the walk's does.
		await withGoneSwitch(true) {
			await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
				"""
				\(fixtures["Core"]!["Token.swift"]):16:1: error: SafeDI cannot generate the dependency tree of `Inner`: its tree receives `token` as `token: Token` on `Leaf` and `token: Token` on `GizmoImpl` and `token: SendableLazilyInstantiated<Token>?` on `WrapperReader`, and the generated initializer takes each property the tree receives from outside the seam as one parameter named after it. Receive `token` the same way in every type of the tree, or declare it on `Inner` as the form that provides the others: `@Received let token: SendableLazilyInstantiated<Token>`.
				\(fixtures["Core"]!["Token.swift"]):11:2: note: `Leaf` receives `token: Token` here.
				\(fixtures["App"]!["WrapperReader.swift"]):14:2: note: `GizmoImpl` receives `token: Token` here.
				\(fixtures["App"]!["WrapperReader.swift"]):8:2: note: `WrapperReader` receives `token: SendableLazilyInstantiated<Token>?` here.
				\(fixtures["Core"]!["Token.swift"]):23:1: error: SafeDI cannot generate the dependency tree of `InnerB`: its tree receives `token` as `token: Token` on `Leaf` and `token: Token` on `GizmoImpl` and `token: SendableLazilyInstantiated<Token>?` on `WrapperReader`, and the generated initializer takes each property the tree receives from outside the seam as one parameter named after it. Receive `token` the same way in every type of the tree, or declare it on `InnerB` as the form that provides the others: `@Received let token: SendableLazilyInstantiated<Token>`.
				\(fixtures["Core"]!["Token.swift"]):11:2: note: `Leaf` receives `token: Token` here.
				\(fixtures["App"]!["WrapperReader.swift"]):14:2: note: `GizmoImpl` receives `token: Token` here.
				\(fixtures["App"]!["WrapperReader.swift"]):8:2: note: `WrapperReader` receives `token: SendableLazilyInstantiated<Token>?` here.
				"""
			}) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.modules(innerLeaf: "SendableInstantiator<Leaf>", buildsSecondInner: true), integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
		}
	}

	// MARK: The remedy

	// MARK: Private

	private var filesToDelete: [URL]

	/// Three modules. `Core`'s seam `Inner` holds the place `service` and builds `Leaf`, which receives `token`, as `innerLeaf`,
	/// so it defers `token`, or, where `innerReceivesToken`, receives `token` as the `SendableLazilyInstantiated` itself.
	/// `Session`'s seam `Outer` receives `token` as a `wrapper` and builds `Inner`, whose place it fills with `ServiceImpl`,
	/// which holds the place `gizmo`, which `Outer` passes up. `App` fills it with `GizmoImpl`, which receives `token` and
	/// builds `WrapperReader`, which receives the optional `wrapper` only if available, under `Root`, which declares `token`
	/// as a `wrapper`.
	/// Where `buildsSecondInner`, `Core` declares `InnerB` too, which holds `service` and builds `Leaf` by value, and
	/// `Outer` builds it after `Inner`; where `gizmoBuildsRequiredReader`, `GizmoImpl` builds `RequiredReader` too, which
	/// receives the `SendableLazilyInstantiated`, and where `gizmoBuildsSecondWrapperReader`, `SecondWrapperReader`, which
	/// receives the optional `wrapper` only if available as `WrapperReader` does.
	private static func modules(innerLeaf: String = "Leaf", wrapper: String = "SendableLazilyInstantiated", innerReceivesToken: Bool = false, buildsSecondInner: Bool = false, gizmoBuildsRequiredReader: Bool = false, gizmoBuildsSecondWrapperReader: Bool = false) -> [ModuleFixture] {
		let leafLabel = innerLeaf == "Leaf" ? "leaf" : "leafBuilder"
		let innerToken = innerReceivesToken ? "token: SendableLazilyInstantiated<Token>, " : ""
		let innerTokenAssignment = innerReceivesToken ? "self.token = token; " : ""
		let innerTokenDeclaration = innerReceivesToken ? "\n\t@Received public let token: SendableLazilyInstantiated<Token>" : ""
		let secondInner = buildsSecondInner ? """


		@Instantiable(generateDependencyTree: true)
		public final class InnerB: Instantiable, @unchecked Sendable {
			public init(leaf: Leaf, service: any Service) { self.leaf = leaf; self.service = service }
			@Instantiated public let leaf: Leaf
			@Instantiated public let service: any Service
		}
		""" : ""
		let outerInnerB = buildsSecondInner ? ", innerB: InnerB" : ""
		let outerInnerBAssignment = buildsSecondInner ? "; self.innerB = innerB" : ""
		let outerInnerBDeclaration = buildsSecondInner ? "\n\t@Instantiated public let innerB: InnerB" : ""
		let secondWrapperReader = gizmoBuildsSecondWrapperReader ? """


		@Instantiable
		public final class SecondWrapperReader: Instantiable, @unchecked Sendable {
			public init(token: \(wrapper)<Token>?) { self.token = token }
			@Received(onlyIfAvailable: true) public let token: \(wrapper)<Token>?
		}
		""" : ""
		let requiredReader = gizmoBuildsRequiredReader ? """


		@Instantiable
		public final class RequiredReader: Instantiable, @unchecked Sendable {
			public init(token: SendableLazilyInstantiated<Token>) { self.token = token }
			@Received public let token: SendableLazilyInstantiated<Token>
		}
		""" : ""
		var gizmoRequiredReader = gizmoBuildsRequiredReader ? ", requiredReader: RequiredReader" : ""
		var gizmoRequiredReaderAssignment = gizmoBuildsRequiredReader ? "; self.requiredReader = requiredReader" : ""
		var gizmoRequiredReaderDeclaration = gizmoBuildsRequiredReader ? "\n\t@Instantiated public let requiredReader: RequiredReader" : ""
		if gizmoBuildsSecondWrapperReader {
			gizmoRequiredReader += ", secondWrapperReader: SecondWrapperReader"
			gizmoRequiredReaderAssignment += "; self.secondWrapperReader = secondWrapperReader"
			gizmoRequiredReaderDeclaration += "\n\t@Instantiated public let secondWrapperReader: SecondWrapperReader"
		}
		return [
			ModuleFixture(name: "Core", packageName: "Min", swiftFileContent: ["""
			import SafeDI

			@Instantiable
			public final class Token: Instantiable, Sendable {
				public init() {}
			}

			@Instantiable
			public final class Leaf: Instantiable, Sendable {
				public init(token: Token) { self.token = token }
				@Received let token: Token
			}

			public protocol Service: Sendable {}

			@Instantiable(generateDependencyTree: true)
			public final class Inner: Instantiable, @unchecked Sendable {
				public init(\(innerToken)\(leafLabel): \(innerLeaf), service: any Service) { \(innerTokenAssignment)self.\(leafLabel) = \(leafLabel); self.service = service }\(innerTokenDeclaration)
				@Instantiated public let \(leafLabel): \(innerLeaf)
				@Instantiated public let service: any Service
			}\(secondInner)
			"""]),
			ModuleFixture(name: "Session", packageName: "Min", swiftFileContent: ["""
			import Core
			import SafeDI

			public protocol Gizmo: Sendable {}

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class ServiceImpl: Instantiable, Service, @unchecked Sendable {
				public init(gizmo: any Gizmo) { self.gizmo = gizmo }
				@Instantiated public let gizmo: any Gizmo
			}

			@Instantiable(generateDependencyTree: true)
			public final class Outer: Instantiable, @unchecked Sendable {
				public init(token: \(wrapper)<Token>, inner: Inner\(outerInnerB)) { self.token = token; self.inner = inner\(outerInnerBAssignment) }
				@Received public let token: \(wrapper)<Token>
				@Instantiated public let inner: Inner\(outerInnerBDeclaration)
			}
			"""], dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "Min", swiftFileContent: ["""
			import Core
			import SafeDI
			import Session

			@Instantiable
			public final class WrapperReader: Instantiable, @unchecked Sendable {
				public init(token: \(wrapper)<Token>?) { self.token = token }
				@Received(onlyIfAvailable: true) public let token: \(wrapper)<Token>?
			}\(requiredReader)\(secondWrapperReader)

			@Instantiable(fulfillingAdditionalTypes: [Gizmo.self])
			public final class GizmoImpl: Instantiable, Gizmo, @unchecked Sendable {
				public init(token: Token, wrapperReader: WrapperReader\(gizmoRequiredReader)) { self.token = token; self.wrapperReader = wrapperReader\(gizmoRequiredReaderAssignment) }
				@Received public let token: Token
				@Instantiated public let wrapperReader: WrapperReader\(gizmoRequiredReaderDeclaration)
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
				public init(token: \(wrapper)<Token>, outer: Outer) { self.token = token; self.outer = outer }
				@Instantiated public let token: \(wrapper)<Token>
				@Instantiated public let outer: Outer
			}
			"""], dependencies: ["Core", "Session"]),
		]
	}

	/// Four modules. `Core`'s seam `Inner` holds the place `service` and builds `Leaf`, which receives `token`, in an
	/// `Instantiator`, so it defers `token`. `Session`'s seam `Outer` builds `Inner`, whose place it fills with
	/// `ServiceImpl`, which holds the place `gadget`, which `Outer` passes up. `Feature`'s seam `Top` receives `token` as a
	/// `SendableLazilyInstantiated`, builds `Outer` and fills `gadget` with `GadgetImpl`, which builds `Worker`, which holds
	/// the place `gizmo`, which `Top` passes up. `App` fills it with `GizmoImpl`, which receives `token` and builds
	/// `WrapperReader`, which receives the optional `SendableLazilyInstantiated` only if available, under `Root`, which
	/// declares `token`.
	private static let modulesTwoSeamsAbove = [
		ModuleFixture(name: "Core", packageName: "Min", swiftFileContent: ["""
		import SafeDI

		@Instantiable
		public final class Token: Instantiable, Sendable {
			public init() {}
		}

		@Instantiable
		public final class Leaf: Instantiable, Sendable {
			public init(token: Token) { self.token = token }
			@Received let token: Token
		}

		public protocol Service: Sendable {}

		@Instantiable(generateDependencyTree: true)
		public final class Inner: Instantiable, @unchecked Sendable {
			public init(leafBuilder: Instantiator<Leaf>, service: any Service) { self.leafBuilder = leafBuilder; self.service = service }
			@Instantiated public let leafBuilder: Instantiator<Leaf>
			@Instantiated public let service: any Service
		}
		"""]),
		ModuleFixture(name: "Session", packageName: "Min", swiftFileContent: ["""
		import Core
		import SafeDI

		public protocol Gadget: Sendable {}

		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class ServiceImpl: Instantiable, Service, @unchecked Sendable {
			public init(gadget: any Gadget) { self.gadget = gadget }
			@Instantiated public let gadget: any Gadget
		}

		@Instantiable(generateDependencyTree: true)
		public final class Outer: Instantiable, @unchecked Sendable {
			public init(inner: Inner) { self.inner = inner }
			@Instantiated public let inner: Inner
		}
		"""], dependencies: ["Core"]),
		ModuleFixture(name: "Feature", packageName: "Min", swiftFileContent: ["""
		import Core
		import SafeDI
		import Session

		public protocol Gizmo: Sendable {}

		@Instantiable
		public final class Worker: Instantiable, Sendable {
			public init(gizmo: any Gizmo) { self.gizmo = gizmo }
			@Instantiated let gizmo: any Gizmo
		}

		@Instantiable(fulfillingAdditionalTypes: [Gadget.self])
		public final class GadgetImpl: Instantiable, Gadget, @unchecked Sendable {
			public init(workerBuilder: Instantiator<Worker>) { self.workerBuilder = workerBuilder }
			@Instantiated public let workerBuilder: Instantiator<Worker>
		}

		@Instantiable(generateDependencyTree: true)
		public final class Top: Instantiable {
			public init(token: SendableLazilyInstantiated<Token>, outer: Outer) { self.token = token; self.outer = outer }
			@Received public let token: SendableLazilyInstantiated<Token>
			@Instantiated public let outer: Outer
		}
		"""], dependencies: ["Core", "Session"]),
		ModuleFixture(name: "App", packageName: "Min", swiftFileContent: ["""
		import Core
		import Feature
		import SafeDI
		import Session

		@Instantiable
		public final class WrapperReader: Instantiable, Sendable {
			public init(token: SendableLazilyInstantiated<Token>?) { self.token = token }
			@Received(onlyIfAvailable: true) public let token: SendableLazilyInstantiated<Token>?
		}

		@Instantiable(fulfillingAdditionalTypes: [Gizmo.self])
		public final class GizmoImpl: Instantiable, Gizmo {
			public init(token: Token, wrapperReader: WrapperReader) { self.token = token; self.wrapperReader = wrapperReader }
			@Received public let token: Token
			@Instantiated public let wrapperReader: WrapperReader
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
			public init(token: SendableLazilyInstantiated<Token>, top: Top) { self.token = token; self.top = top }
			@Instantiated public let token: SendableLazilyInstantiated<Token>
			@Instantiated public let top: Top
		}
		"""], dependencies: ["Core", "Session", "Feature"]),
	]

	/// Every module's declarations of `modules` in one module, `App`, which builds every seam inline.
	private static func oneModule(of modules: [ModuleFixture]) -> [ModuleFixture] {
		let declarations = modules.map { module in
			module.swiftFileContent.joined(separator: "\n\n").components(separatedBy: "\n").filter { !$0.hasPrefix("import ") }.joined(separator: "\n")
		}
		return [ModuleFixture(name: "App", packageName: "Min", swiftFileContent: ["import SafeDI\n" + declarations.joined(separator: "\n")])]
	}
}
