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

/// An internal mock root whose type instantiates, only if available, a property no declaration fulfills, laid out from
/// the node records of its world (`NodeRecords+MockUnavailableDependency.swift`). `mock()` takes one override of the
/// property, a value, and binds the property from it where production binds it to `nil`.
struct SafeDIToolNodeRecordsMockUnavailableDependencyTests: ~Copyable {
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

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsPropertyFromItsOverride_whenMockedTypeInstantiatesTypeOnlyIfAvailableThatNoDeclarationFulfills() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Root.swift": Self.fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		// The property is bound in `mock()`'s body, from `mock()`'s own parameter, and the child that receives it only if
		// available reads the binding in its function, which is declared once for the constant and the `Instantiator`.
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            child: Child.SafeDIMockConfiguration = .init(),
		            childBuilder: Child.SafeDIMockConfiguration = .init(),
		            missing: Missing? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                child: child,
		                childBuilder: childBuilder
		            )
		            self.missing = missing
		        }

		        var child: Child.SafeDIMockConfiguration { __safeDI_storage.child }
		        var childBuilder: Child.SafeDIMockConfiguration { __safeDI_storage.childBuilder }
		        let missing: Missing?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                child: Child.SafeDIMockConfiguration,
		                childBuilder: Child.SafeDIMockConfiguration
		            ) {
		                self.child = child
		                self.childBuilder = childBuilder
		            }

		            let child: Child.SafeDIMockConfiguration
		            let childBuilder: Child.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let missing: Missing? = safeDIOverrides.missing
		        func __safeDI_child(safeDIOverrides: Child.SafeDIMockConfiguration) -> Child {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(missing, leaf) } else { Child(missing: missing, leaf: leaf) }
		        }
		        let child: Child = __safeDI_child(safeDIOverrides: safeDIOverrides.child)
		        let childBuilder = Instantiator<Child> {
		            __safeDI_child(safeDIOverrides: safeDIOverrides.childBuilder)
		        }
		        return Root(missing: missing, child: child, childBuilder: childBuilder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenOverrideOfUnavailableDependencyAndEveryPlaceIsOverridden() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Root.swift": Self.fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		func child(_ place: String) -> String {
			".init(leaf: { marked(Leaf(), \"\(place).leaf\") }, { marked(Child(missing: $0, leaf: $1), \"\(place)\") })"
		}
		let overridden = "Root.mock(safeDIOverrides: .init(child: \(child("child")), childBuilder: \(child("childBuilder")), missing: marked(Stub(), \"missing\")))"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Root.swift": Self.fixture], generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Root.mock().childBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden root", expression: overridden),
				DifferentialValueProbe(name: "overridden instantiator", expression: "\(overridden).childBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		MockEndState.expectValues(description, """
		probe Root.mock()
		<1> Root
		  missing: nil
		  child: <2> Child
		    missing: nil
		    leaf: <3> Leaf
		      marker: String "built"
		    marker: String "built"
		  childBuilder: <4> Instantiator<Child>
		    instantiate(): <5> Child
		      missing: nil
		      leaf: <6> Leaf
		        marker: String "built"
		      marker: String "built"
		    instantiate() again: <7> Child
		      missing: nil
		      leaf: <8> Leaf
		        marker: String "built"
		      marker: String "built"
		probe Root.mock().childBuilder.instantiate()
		<1> Child
		  missing: nil
		  leaf: <2> Leaf
		    marker: String "built"
		  marker: String "built"
		probe overridden root
		<1> Root
		  missing: <2> Stub
		    marker: String "missing"
		  child: <3> Child
		    missing: <2> Stub (seen)
		    leaf: <4> Leaf
		      marker: String "child.leaf"
		    marker: String "child"
		  childBuilder: <5> Instantiator<Child>
		    instantiate(): <6> Child
		      missing: <2> Stub (seen)
		      leaf: <7> Leaf
		        marker: String "childBuilder.leaf"
		      marker: String "childBuilder"
		    instantiate() again: <8> Child
		      missing: <2> Stub (seen)
		      leaf: <9> Leaf
		        marker: String "childBuilder.leaf"
		      marker: String "childBuilder"
		probe overridden instantiator
		<1> Child
		  missing: <2> Stub
		    marker: String "missing"
		  leaf: <3> Leaf
		    marker: String "childBuilder.leaf"
		  marker: String "childBuilder"

		""")
		// Every override was read: each marks a value its closure built, and the property's is the value handed in.
		for marker in ["missing", "child", "child.leaf", "childBuilder", "childBuilder.leaf"] {
			#expect(description.contains("\"\(marker)\""), "No value is marked \(marker):\n\(description)")
		}
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsOverrideBoundBeforeNodes_whenTypeBeneathRootDeclaresUnavailableDependency() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Root.swift": Self.fixtureOfPropertyDeclaredBeneathRoot], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		// `Child` declares `missing` two types beneath the root. `mock()` binds the override before its nodes, and
		// `Child`'s function reads that binding, as it reads `absent`, the root's own: neither is handed down.
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mid: Mid.SafeDIMockConfiguration = .init(),
		            midBuilder: Mid.SafeDIMockConfiguration = .init(),
		            absent: Absent? = nil,
		            missing: Missing? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mid: mid,
		                midBuilder: midBuilder
		            )
		            self.absent = absent
		            self.missing = missing
		        }

		        var mid: Mid.SafeDIMockConfiguration { __safeDI_storage.mid }
		        var midBuilder: Mid.SafeDIMockConfiguration { __safeDI_storage.midBuilder }
		        let absent: Absent?
		        let missing: Missing?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mid: Mid.SafeDIMockConfiguration,
		                midBuilder: Mid.SafeDIMockConfiguration
		            ) {
		                self.mid = mid
		                self.midBuilder = midBuilder
		            }

		            let mid: Mid.SafeDIMockConfiguration
		            let midBuilder: Mid.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let absent: Absent? = safeDIOverrides.absent
		        let missing: Missing? = safeDIOverrides.missing
		        func __safeDI_mid(safeDIOverrides: Mid.SafeDIMockConfiguration) -> Mid {
		            let child: Child = __safeDI_child(safeDIOverrides: safeDIOverrides.child)
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(child, leaf) } else { Mid(child: child, leaf: leaf) }
		        }
		        func __safeDI_child(safeDIOverrides: Child.SafeDIMockConfiguration) -> Child {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(missing, absent, leaf) } else { Child(missing: missing, absent: absent, leaf: leaf) }
		        }
		        let mid: Mid = __safeDI_mid(safeDIOverrides: safeDIOverrides.mid)
		        let midBuilder = Instantiator<Mid> {
		            __safeDI_mid(safeDIOverrides: safeDIOverrides.midBuilder)
		        }
		        return Root(mid: mid, midBuilder: midBuilder, absent: absent)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypeBeneathRootDeclaresUnavailableDependencyAndEveryPlaceIsOverridden() async throws {
		let fixture = ["Root.swift": Self.fixtureOfPropertyDeclaredBeneathRoot]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		func mid(_ place: String) -> String {
			"""
			.init(\
			child: .init(leaf: { marked(Leaf(), "\(place).child.leaf") }, { marked(Child(missing: $0, absent: $1, leaf: $2), "\(place).child") }), \
			leaf: { marked(Leaf(), "\(place).leaf") }, \
			{ marked(Mid(child: $0, leaf: $1), "\(place)") })
			"""
		}
		let overridden = "Root.mock(safeDIOverrides: .init(mid: \(mid("mid")), midBuilder: \(mid("midBuilder")), absent: marked(Stub(), \"absent\"), missing: marked(Stub(), \"missing\")))"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Root.mock().midBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden root", expression: overridden),
				DifferentialValueProbe(name: "overridden instantiator", expression: "\(overridden).midBuilder.instantiate()"),
				DifferentialValueProbe(name: "only the override of the property beneath the root", expression: "Root.mock(safeDIOverrides: .init(missing: marked(Stub(), \"missing alone\")))"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		MockEndState.expectValues(description, """
		probe Root.mock()
		<1> Root
		  mid: <2> Mid
		    child: <3> Child
		      missing: nil
		      absent: nil
		      leaf: <4> Leaf
		        marker: String "built"
		      marker: String "built"
		    leaf: <5> Leaf
		      marker: String "built"
		    marker: String "built"
		  midBuilder: <6> Instantiator<Mid>
		    instantiate(): <7> Mid
		      child: <8> Child
		        missing: nil
		        absent: nil
		        leaf: <9> Leaf
		          marker: String "built"
		        marker: String "built"
		      leaf: <10> Leaf
		        marker: String "built"
		      marker: String "built"
		    instantiate() again: <11> Mid
		      child: <12> Child
		        missing: nil
		        absent: nil
		        leaf: <13> Leaf
		          marker: String "built"
		        marker: String "built"
		      leaf: <14> Leaf
		        marker: String "built"
		      marker: String "built"
		  absent: nil
		probe Root.mock().midBuilder.instantiate()
		<1> Mid
		  child: <2> Child
		    missing: nil
		    absent: nil
		    leaf: <3> Leaf
		      marker: String "built"
		    marker: String "built"
		  leaf: <4> Leaf
		    marker: String "built"
		  marker: String "built"
		probe overridden root
		<1> Root
		  mid: <2> Mid
		    child: <3> Child
		      missing: <4> Stub
		        marker: String "missing"
		      absent: <5> Stub
		        marker: String "absent"
		      leaf: <6> Leaf
		        marker: String "mid.child.leaf"
		      marker: String "mid.child"
		    leaf: <7> Leaf
		      marker: String "mid.leaf"
		    marker: String "mid"
		  midBuilder: <8> Instantiator<Mid>
		    instantiate(): <9> Mid
		      child: <10> Child
		        missing: <4> Stub (seen)
		        absent: <5> Stub (seen)
		        leaf: <11> Leaf
		          marker: String "midBuilder.child.leaf"
		        marker: String "midBuilder.child"
		      leaf: <12> Leaf
		        marker: String "midBuilder.leaf"
		      marker: String "midBuilder"
		    instantiate() again: <13> Mid
		      child: <14> Child
		        missing: <4> Stub (seen)
		        absent: <5> Stub (seen)
		        leaf: <15> Leaf
		          marker: String "midBuilder.child.leaf"
		        marker: String "midBuilder.child"
		      leaf: <16> Leaf
		        marker: String "midBuilder.leaf"
		      marker: String "midBuilder"
		  absent: <5> Stub (seen)
		probe overridden instantiator
		<1> Mid
		  child: <2> Child
		    missing: <3> Stub
		      marker: String "missing"
		    absent: <4> Stub
		      marker: String "absent"
		    leaf: <5> Leaf
		      marker: String "midBuilder.child.leaf"
		    marker: String "midBuilder.child"
		  leaf: <6> Leaf
		    marker: String "midBuilder.leaf"
		  marker: String "midBuilder"
		probe only the override of the property beneath the root
		<1> Root
		  mid: <2> Mid
		    child: <3> Child
		      missing: <4> Stub
		        marker: String "missing alone"
		      absent: nil
		      leaf: <5> Leaf
		        marker: String "built"
		      marker: String "built"
		    leaf: <6> Leaf
		      marker: String "built"
		    marker: String "built"
		  midBuilder: <7> Instantiator<Mid>
		    instantiate(): <8> Mid
		      child: <9> Child
		        missing: <4> Stub (seen)
		        absent: nil
		        leaf: <10> Leaf
		          marker: String "built"
		        marker: String "built"
		      leaf: <11> Leaf
		        marker: String "built"
		      marker: String "built"
		    instantiate() again: <12> Mid
		      child: <13> Child
		        missing: <4> Stub (seen)
		        absent: nil
		        leaf: <14> Leaf
		          marker: String "built"
		        marker: String "built"
		      leaf: <15> Leaf
		        marker: String "built"
		      marker: String "built"
		  absent: nil

		""")
		// Every override was read: each marks a value its closure built, and each property's is the value handed in.
		for marker in ["absent", "missing", "missing alone", "mid", "mid.leaf", "mid.child", "mid.child.leaf", "midBuilder", "midBuilder.leaf", "midBuilder.child", "midBuilder.child.leaf"] {
			#expect(description.contains("\"\(marker)\""), "No value is marked \(marker):\n\(description)")
		}
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsOneBinding_whenRootAndAnotherTypeBothBuildTypeThatDeclaresUnavailableDependency() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Root.swift": Self.fixtureOfTypeBuiltByRootAndBeneathIt], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		// `Child` is built by the root and by `Mid`. Its one function reads the binding `mock()` makes before its nodes,
		// whichever body calls it.
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            child: Child.SafeDIMockConfiguration = .init(),
		            mid: Mid.SafeDIMockConfiguration = .init(),
		            midBuilder: Mid.SafeDIMockConfiguration = .init(),
		            absent: Absent? = nil,
		            missing: Missing? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                child: child,
		                mid: mid,
		                midBuilder: midBuilder
		            )
		            self.absent = absent
		            self.missing = missing
		        }

		        var child: Child.SafeDIMockConfiguration { __safeDI_storage.child }
		        var mid: Mid.SafeDIMockConfiguration { __safeDI_storage.mid }
		        var midBuilder: Mid.SafeDIMockConfiguration { __safeDI_storage.midBuilder }
		        let absent: Absent?
		        let missing: Missing?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                child: Child.SafeDIMockConfiguration,
		                mid: Mid.SafeDIMockConfiguration,
		                midBuilder: Mid.SafeDIMockConfiguration
		            ) {
		                self.child = child
		                self.mid = mid
		                self.midBuilder = midBuilder
		            }

		            let child: Child.SafeDIMockConfiguration
		            let mid: Mid.SafeDIMockConfiguration
		            let midBuilder: Mid.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let absent: Absent? = safeDIOverrides.absent
		        let missing: Missing? = safeDIOverrides.missing
		        func __safeDI_child(safeDIOverrides: Child.SafeDIMockConfiguration) -> Child {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(missing, absent, leaf) } else { Child(missing: missing, absent: absent, leaf: leaf) }
		        }
		        let child: Child = __safeDI_child(safeDIOverrides: safeDIOverrides.child)
		        func __safeDI_mid(safeDIOverrides: Mid.SafeDIMockConfiguration) -> Mid {
		            let child: Child = __safeDI_child(safeDIOverrides: safeDIOverrides.child)
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(child, leaf) } else { Mid(child: child, leaf: leaf) }
		        }
		        let mid: Mid = __safeDI_mid(safeDIOverrides: safeDIOverrides.mid)
		        let midBuilder = Instantiator<Mid> {
		            __safeDI_mid(safeDIOverrides: safeDIOverrides.midBuilder)
		        }
		        return Root(mid: mid, midBuilder: midBuilder, absent: absent, child: child)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenRootAndAnotherTypeBothBuildTypeThatDeclaresUnavailableDependency() async throws {
		let fixture = ["Root.swift": Self.fixtureOfTypeBuiltByRootAndBeneathIt]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		func child(_ place: String) -> String {
			".init(leaf: { marked(Leaf(), \"\(place).leaf\") }, { marked(Child(missing: $0, absent: $1, leaf: $2), \"\(place)\") })"
		}
		func mid(_ place: String) -> String {
			".init(child: \(child("\(place).child")), leaf: { marked(Leaf(), \"\(place).leaf\") }, { marked(Mid(child: $0, leaf: $1), \"\(place)\") })"
		}
		let overridden = "Root.mock(safeDIOverrides: .init(child: \(child("child")), mid: \(mid("mid")), midBuilder: \(mid("midBuilder")), absent: marked(Stub(), \"absent\"), missing: marked(Stub(), \"missing\")))"
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Root.mock().midBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden root", expression: overridden),
				DifferentialValueProbe(name: "overridden instantiator", expression: "\(overridden).midBuilder.instantiate()"),
				DifferentialValueProbe(name: "only the override of the property", expression: "Root.mock(safeDIOverrides: .init(missing: marked(Stub(), \"missing alone\")))"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		MockEndState.expectValues(description, """
		probe Root.mock()
		<1> Root
		  child: <2> Child
		    missing: nil
		    absent: nil
		    leaf: <3> Leaf
		      marker: String "built"
		    marker: String "built"
		  mid: <4> Mid
		    child: <5> Child
		      missing: nil
		      absent: nil
		      leaf: <6> Leaf
		        marker: String "built"
		      marker: String "built"
		    leaf: <7> Leaf
		      marker: String "built"
		    marker: String "built"
		  midBuilder: <8> Instantiator<Mid>
		    instantiate(): <9> Mid
		      child: <10> Child
		        missing: nil
		        absent: nil
		        leaf: <11> Leaf
		          marker: String "built"
		        marker: String "built"
		      leaf: <12> Leaf
		        marker: String "built"
		      marker: String "built"
		    instantiate() again: <13> Mid
		      child: <14> Child
		        missing: nil
		        absent: nil
		        leaf: <15> Leaf
		          marker: String "built"
		        marker: String "built"
		      leaf: <16> Leaf
		        marker: String "built"
		      marker: String "built"
		  absent: nil
		probe Root.mock().midBuilder.instantiate()
		<1> Mid
		  child: <2> Child
		    missing: nil
		    absent: nil
		    leaf: <3> Leaf
		      marker: String "built"
		    marker: String "built"
		  leaf: <4> Leaf
		    marker: String "built"
		  marker: String "built"
		probe overridden root
		<1> Root
		  child: <2> Child
		    missing: <3> Stub
		      marker: String "missing"
		    absent: <4> Stub
		      marker: String "absent"
		    leaf: <5> Leaf
		      marker: String "child.leaf"
		    marker: String "child"
		  mid: <6> Mid
		    child: <7> Child
		      missing: <3> Stub (seen)
		      absent: <4> Stub (seen)
		      leaf: <8> Leaf
		        marker: String "mid.child.leaf"
		      marker: String "mid.child"
		    leaf: <9> Leaf
		      marker: String "mid.leaf"
		    marker: String "mid"
		  midBuilder: <10> Instantiator<Mid>
		    instantiate(): <11> Mid
		      child: <12> Child
		        missing: <3> Stub (seen)
		        absent: <4> Stub (seen)
		        leaf: <13> Leaf
		          marker: String "midBuilder.child.leaf"
		        marker: String "midBuilder.child"
		      leaf: <14> Leaf
		        marker: String "midBuilder.leaf"
		      marker: String "midBuilder"
		    instantiate() again: <15> Mid
		      child: <16> Child
		        missing: <3> Stub (seen)
		        absent: <4> Stub (seen)
		        leaf: <17> Leaf
		          marker: String "midBuilder.child.leaf"
		        marker: String "midBuilder.child"
		      leaf: <18> Leaf
		        marker: String "midBuilder.leaf"
		      marker: String "midBuilder"
		  absent: <4> Stub (seen)
		probe overridden instantiator
		<1> Mid
		  child: <2> Child
		    missing: <3> Stub
		      marker: String "missing"
		    absent: <4> Stub
		      marker: String "absent"
		    leaf: <5> Leaf
		      marker: String "midBuilder.child.leaf"
		    marker: String "midBuilder.child"
		  leaf: <6> Leaf
		    marker: String "midBuilder.leaf"
		  marker: String "midBuilder"
		probe only the override of the property
		<1> Root
		  child: <2> Child
		    missing: <3> Stub
		      marker: String "missing alone"
		    absent: nil
		    leaf: <4> Leaf
		      marker: String "built"
		    marker: String "built"
		  mid: <5> Mid
		    child: <6> Child
		      missing: <3> Stub (seen)
		      absent: nil
		      leaf: <7> Leaf
		        marker: String "built"
		      marker: String "built"
		    leaf: <8> Leaf
		      marker: String "built"
		    marker: String "built"
		  midBuilder: <9> Instantiator<Mid>
		    instantiate(): <10> Mid
		      child: <11> Child
		        missing: <3> Stub (seen)
		        absent: nil
		        leaf: <12> Leaf
		          marker: String "built"
		        marker: String "built"
		      leaf: <13> Leaf
		        marker: String "built"
		      marker: String "built"
		    instantiate() again: <14> Mid
		      child: <15> Child
		        missing: <3> Stub (seen)
		        absent: nil
		        leaf: <16> Leaf
		          marker: String "built"
		        marker: String "built"
		      leaf: <17> Leaf
		        marker: String "built"
		      marker: String "built"
		  absent: nil

		""")
		// Every override was read: each marks a value its closure built, and each property's is the value handed in.
		for marker in ["absent", "missing", "missing alone", "child", "child.leaf", "mid", "mid.leaf", "mid.child", "mid.child.leaf", "midBuilder", "midBuilder.leaf", "midBuilder.child", "midBuilder.child.leaf"] {
			#expect(description.contains("\"\(marker)\""), "No value is marked \(marker):\n\(description)")
		}
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsEachLabelToItsOverride_whenOverridesOfTwoUnavailableDependenciesAreNamedApart() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Root.swift": Self.fixtureOfOverridesNamedApart], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		// Two types declare `missing`, of two types, so `mock()` names the overrides apart, and each type's function binds
		// its label to the name of its own.
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            first: First.SafeDIMockConfiguration = .init(),
		            second: Second.SafeDIMockConfiguration = .init(),
		            missing_Missing: Missing? = nil,
		            missing_Other: Other? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                first: first,
		                second: second
		            )
		            self.missing_Missing = missing_Missing
		            self.missing_Other = missing_Other
		        }

		        var first: First.SafeDIMockConfiguration { __safeDI_storage.first }
		        var second: Second.SafeDIMockConfiguration { __safeDI_storage.second }
		        let missing_Missing: Missing?
		        let missing_Other: Other?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                first: First.SafeDIMockConfiguration,
		                second: Second.SafeDIMockConfiguration
		            ) {
		                self.first = first
		                self.second = second
		            }

		            let first: First.SafeDIMockConfiguration
		            let second: Second.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let missing_Missing: Missing? = safeDIOverrides.missing_Missing
		        let missing_Other: Other? = safeDIOverrides.missing_Other
		        func __safeDI_first(safeDIOverrides: First.SafeDIMockConfiguration) -> First {
		            let missing: Missing? = missing_Missing
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(missing, leaf) } else { First(missing: missing, leaf: leaf) }
		        }
		        let first: First = __safeDI_first(safeDIOverrides: safeDIOverrides.first)
		        func __safeDI_second(safeDIOverrides: Second.SafeDIMockConfiguration) -> Second {
		            let missing: Other? = missing_Other
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(missing, leaf) } else { Second(missing: missing, leaf: leaf) }
		        }
		        let second: Second = __safeDI_second(safeDIOverrides: safeDIOverrides.second)
		        return Root(first: first, second: second)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenOverridesOfTwoUnavailableDependenciesAreNamedApart() async throws {
		let fixture = ["Root.swift": Self.fixtureOfOverridesNamedApart]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(
					name: "overridden root",
					expression: "Root.mock(safeDIOverrides: .init(missing_Missing: marked(Stub(), \"missing of first\"), missing_Other: marked(Stub(), \"missing of second\")))",
				),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		MockEndState.expectValues(description, """
		probe Root.mock()
		<1> Root
		  first: <2> First
		    missing: nil
		    leaf: <3> Leaf
		      marker: String "built"
		    marker: String "built"
		  second: <4> Second
		    missing: nil
		    leaf: <5> Leaf
		      marker: String "built"
		    marker: String "built"
		probe overridden root
		<1> Root
		  first: <2> First
		    missing: <3> Stub
		      marker: String "missing of first"
		    leaf: <4> Leaf
		      marker: String "built"
		    marker: String "built"
		  second: <5> Second
		    missing: <6> Stub
		      marker: String "missing of second"
		    leaf: <7> Leaf
		      marker: String "built"
		    marker: String "built"

		""")
		// Every override was read: each marks a value its closure built, and each property's is the value handed in.
		for marker in ["missing of first", "missing of second"] {
			#expect(description.contains("\"\(marker)\""), "No value is marked \(marker):\n\(description)")
		}
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesNoLineForProperty_whenRootAndTypeBeneathItDeclareSameUnavailableDependency() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Root.swift": Self.fixtureOfPropertyRootAndChildDeclare], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		// The root and `Child` declare `missing`, one declaration of the world. `mock()` binds its override before the nodes,
		// which is the root's own property, and `Child`'s function reads it.
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            child: Child.SafeDIMockConfiguration = .init(),
		            missing: Missing? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                child: child
		            )
		            self.missing = missing
		        }

		        var child: Child.SafeDIMockConfiguration { __safeDI_storage.child }
		        let missing: Missing?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                child: Child.SafeDIMockConfiguration
		            ) {
		                self.child = child
		            }

		            let child: Child.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let missing: Missing? = safeDIOverrides.missing
		        func __safeDI_child(safeDIOverrides: Child.SafeDIMockConfiguration) -> Child {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(missing, leaf) } else { Child(missing: missing, leaf: leaf) }
		        }
		        let child: Child = __safeDI_child(safeDIOverrides: safeDIOverrides.child)
		        return Root(missing: missing, child: child)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenRootAndTypeBeneathItDeclareSameUnavailableDependency() async throws {
		let fixture = ["Root.swift": Self.fixtureOfPropertyRootAndChildDeclare]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "overridden root", expression: "Root.mock(safeDIOverrides: .init(missing: marked(Stub(), \"missing\")))"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		MockEndState.expectValues(description, """
		probe Root.mock()
		<1> Root
		  missing: nil
		  child: <2> Child
		    missing: nil
		    leaf: <3> Leaf
		      marker: String "built"
		    marker: String "built"
		probe overridden root
		<1> Root
		  missing: <2> Stub
		    marker: String "missing"
		  child: <3> Child
		    missing: <2> Stub (seen)
		    leaf: <4> Leaf
		      marker: String "built"
		    marker: String "built"

		""")
		// Every override was read: each marks a value its closure built, and each property's is the value handed in.
		for marker in ["missing"] {
			#expect(description.contains("\"\(marker)\""), "No value is marked \(marker):\n\(description)")
		}
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsNilAsTheWalkWritesIt_whenOnlySendableFunctionBuildsTypeThatDeclaresUnavailableDependency() async throws {
		// `mock()` takes no override of a property declared only inside a `@Sendable` function, so the record is
		// production's, and the text the walk's.
		let fixture = ["Root.swift": Self.fixtureOfPropertyDeclaredInSendableFunction]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            childBuilder: Child.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                childBuilder: childBuilder
		            )
		        }

		        var childBuilder: Child.SafeDIMockConfiguration { __safeDI_storage.childBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                childBuilder: Child.SafeDIMockConfiguration
		            ) {
		                self.childBuilder = childBuilder
		            }

		            let childBuilder: Child.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_childBuilder__overrides = safeDIOverrides.childBuilder
		        @Sendable nonisolated func __safeDI_childBuilder() -> Child {
		            let missing: Missing? = nil
		            let leaf = if let safeDIBuilder = __safeDI_childBuilder__overrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = __safeDI_childBuilder__overrides.safeDIBuilder { safeDIBuilder(missing, leaf) } else { Child(missing: missing, leaf: leaf) }
		        }
		        let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder)
		        return Root(childBuilder: childBuilder)
		    }
		}
		#endif
		""")
		#expect(output.mockFiles.count == 1)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutFromNodeRecords_whenTypeThatDeclaresUnavailableDependencyIsNamedApartOnLazyCycle() async throws {
		// The acceptance case of the kind that lays out a cycle's closer: `Node` declares `token`, which nothing fulfills,
		// is built again through its own `Instantiator`, and is named apart from the `node` a sibling receives. The function
		// the cycle closes on takes no parameter for `node`, its own label, and the call that closes the cycle names it as
		// it is named apart, so the records lay the mock out in the slot form; `SafeDIToolNodeRecordsMockCycleWalkTests`
		// compares its values with the walk's.
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Host: Instantiable {
			    public init(node: Node, peer: Peer) {
			        self.node = node
			        self.peer = peer
			    }

			    @Instantiated let node: Node
			    @Received let peer: Peer
			}

			@Instantiable
			public final class Node: Instantiable {
			    public init(loopBuilder: Instantiator<Loop>, token: Token?) {
			        self.loopBuilder = loopBuilder
			        self.token = token
			    }

			    @Instantiated let loopBuilder: Instantiator<Loop>
			    @Instantiated(onlyIfAvailable: true) let token: Token?
			}

			@Instantiable
			public final class Loop: Instantiable {
			    public init(node: Node) {
			        self.node = node
			    }

			    @Instantiated let node: Node
			}

			@Instantiable
			public final class Peer: Instantiable {
			    public init(node: Other) {
			        self.node = node
			    }

			    @Received let node: Other
			}

			@Instantiable
			public final class Other: Instantiable {
			    public init() {}
			}

			public final class Token {}
			""",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Host+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Host {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            node_Node: Node.SafeDIMockConfiguration = .init(),
		            node_Other: (() -> Other)? = nil,
		            peer: ((Other) -> Peer)? = nil,
		            token: Token? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                node_Node: node_Node,
		                node_Other: node_Other,
		                peer: peer
		            )
		            self.token = token
		        }

		        var node_Node: Node.SafeDIMockConfiguration { __safeDI_storage.node_Node }
		        var node_Other: (() -> Other)? { __safeDI_storage.node_Other }
		        var peer: ((Other) -> Peer)? { __safeDI_storage.peer }
		        let token: Token?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                node_Node: Node.SafeDIMockConfiguration,
		                node_Other: (() -> Other)?,
		                peer: ((Other) -> Peer)?
		            ) {
		                self.node_Node = node_Node
		                self.node_Other = node_Other
		                self.peer = peer
		            }

		            let node_Node: Node.SafeDIMockConfiguration
		            let node_Other: (() -> Other)?
		            let peer: ((Other) -> Peer)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Host {
		        let token: Token? = safeDIOverrides.token
		        struct __safeDI_Configured<Configuration> {
		            let configuration: Configuration
		        }
		        final class __safeDI_Place {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: Any
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        struct __safeDI_Entered<Configuration> {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_node_Node(__safeDI_entered: __safeDI_Entered<Node.SafeDIMockConfiguration>) -> Node {
		            let loopBuilder = Instantiator<Loop> { __safeDI_loopBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.loopBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(loopBuilder, token) } else { Node(loopBuilder: loopBuilder, token: token) }
		        }
		        func __safeDI_loopBuilder(__safeDI_entered: __safeDI_Entered<Loop.SafeDIMockConfiguration>) -> Loop {
		            let node: Node = __safeDI_node_Node(__safeDI_entered: __safeDI_entered.entering(0, Node.SafeDIMockConfiguration()))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(node) } else { Loop(node: node) }
		        }
		        let node_Node: Node = __safeDI_node_Node(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.node_Node))
		        let node_Other = if let safeDIBuilder = safeDIOverrides.node_Other { safeDIBuilder() } else { Other() }
		        func __safeDI_peer() -> Peer {
		            let node: Other = node_Other
		            return if let safeDIBuilder = safeDIOverrides.peer { safeDIBuilder(node) } else { Peer(node: node) }
		        }
		        let peer: Peer = __safeDI_peer()
		        return Host(node: node_Node, peer: peer)
		    }
		}
		#endif
		""")
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Host.swift": fixture[0]], generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("Host.mock()"),
				DifferentialValueProbe("Host.mock().node.loopBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		MockEndState.expectValues(description, """
		probe Host.mock()
		<1> Host
		  node: <2> Node
		    loopBuilder: <3> Instantiator<Loop>
		      instantiate(): <4> Loop
		        node: <5> Node
		          loopBuilder: <6> Instantiator<Loop>
		            instantiate(): <7> Loop
		              node: <8> Node
		                loopBuilder: <9> Instantiator<Loop> (not called: Node.loopBuilder is being called twice on this path)
		                token: nil
		            instantiate() again: <10> Loop
		              node: <11> Node
		                loopBuilder: <12> Instantiator<Loop> (not called: Node.loopBuilder is being called twice on this path)
		                token: nil
		          token: nil
		      instantiate() again: <13> Loop
		        node: <14> Node
		          loopBuilder: <15> Instantiator<Loop>
		            instantiate(): <16> Loop
		              node: <17> Node
		                loopBuilder: <18> Instantiator<Loop> (not called: Node.loopBuilder is being called twice on this path)
		                token: nil
		          token: nil
		    token: nil
		  peer: <19> Peer
		    node: <20> Other
		probe Host.mock().node.loopBuilder.instantiate()
		<1> Loop
		  node: <2> Node
		    loopBuilder: <3> Instantiator<Loop>
		      instantiate(): <4> Loop
		        node: <5> Node
		          loopBuilder: <6> Instantiator<Loop>
		            instantiate(): <7> Loop
		              node: <8> Node
		                loopBuilder: <9> Instantiator<Loop> (not called: Node.loopBuilder is being called twice on this path)
		                token: nil
		            instantiate() again: <10> Loop
		              node: <11> Node
		                loopBuilder: <12> Instantiator<Loop> (not called: Node.loopBuilder is being called twice on this path)
		                token: nil
		          token: nil
		      instantiate() again: <13> Loop
		        node: <14> Node
		          loopBuilder: <15> Instantiator<Loop>
		            instantiate(): <16> Loop
		              node: <17> Node
		                loopBuilder: <18> Instantiator<Loop> (not called: Node.loopBuilder is being called twice on this path)
		                token: nil
		          token: nil
		    token: nil

		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A root that instantiates `missing` only if available, which nothing fulfills, and builds a child, in place and
	/// through an `Instantiator`, that receives it only if available. Each class carries a marker an override sets.
	private static let fixture = """
	public protocol Marked: AnyObject {
	    var marker: String { get set }
	}

	public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
	    value.marker = marker
	    return value
	}

	public protocol Missing {}

	public final class Stub: Missing, Marked {
	    public init() {}

	    public var marker = "built"
	}

	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
	    public init(missing: Missing?, child: Child, childBuilder: Instantiator<Child>) {
	        self.missing = missing
	        self.child = child
	        self.childBuilder = childBuilder
	    }

	    @Instantiated(onlyIfAvailable: true) let missing: Missing?
	    @Instantiated let child: Child
	    @Instantiated let childBuilder: Instantiator<Child>
	}

	@Instantiable
	public final class Child: Instantiable, Marked {
	    public init(missing: Missing?, leaf: Leaf) {
	        self.missing = missing
	        self.leaf = leaf
	    }

	    @Received(onlyIfAvailable: true) let missing: Missing?
	    @Instantiated let leaf: Leaf
	    public var marker = "built"
	}

	@Instantiable
	public final class Leaf: Instantiable, Marked {
	    public init() {}

	    public var marker = "built"
	}
	"""

	/// A root that builds two types, each of which instantiates `missing` only if available, of two types nothing fulfills.
	private static let fixtureOfOverridesNamedApart = """
	public protocol Marked: AnyObject {
	    var marker: String { get set }
	}

	public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
	    value.marker = marker
	    return value
	}

	public protocol Missing {}
	public protocol Other {}

	public final class Stub: Missing, Other, Marked {
	    public init() {}

	    public var marker = "built"
	}

	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
	    public init(first: First, second: Second) {
	        self.first = first
	        self.second = second
	    }

	    @Instantiated let first: First
	    @Instantiated let second: Second
	}

	@Instantiable
	public final class First: Instantiable, Marked {
	    public init(missing: Missing?, leaf: Leaf) {
	        self.missing = missing
	        self.leaf = leaf
	    }

	    @Instantiated(onlyIfAvailable: true) let missing: Missing?
	    @Instantiated let leaf: Leaf
	    public var marker = "built"
	}

	@Instantiable
	public final class Second: Instantiable, Marked {
	    public init(missing: Other?, leaf: Leaf) {
	        self.missing = missing
	        self.leaf = leaf
	    }

	    @Instantiated(onlyIfAvailable: true) let missing: Other?
	    @Instantiated let leaf: Leaf
	    public var marker = "built"
	}

	@Instantiable
	public final class Leaf: Instantiable, Marked {
	    public init() {}

	    public var marker = "built"
	}
	"""

	/// A root that instantiates `missing` only if available and builds a type that instantiates it only if available too.
	private static let fixtureOfPropertyRootAndChildDeclare = """
	public protocol Marked: AnyObject {
	    var marker: String { get set }
	}

	public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
	    value.marker = marker
	    return value
	}

	public protocol Missing {}
	public protocol Other {}

	public final class Stub: Missing, Other, Marked {
	    public init() {}

	    public var marker = "built"
	}

	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
	    public init(missing: Missing?, child: Child) {
	        self.missing = missing
	        self.child = child
	    }

	    @Instantiated(onlyIfAvailable: true) let missing: Missing?
	    @Instantiated let child: Child
	}

	@Instantiable
	public final class Child: Instantiable, Marked {
	    public init(missing: Missing?, leaf: Leaf) {
	        self.missing = missing
	        self.leaf = leaf
	    }

	    @Instantiated(onlyIfAvailable: true) let missing: Missing?
	    @Instantiated let leaf: Leaf
	    public var marker = "built"
	}

	@Instantiable
	public final class Leaf: Instantiable, Marked {
	    public init() {}

	    public var marker = "built"
	}
	"""

	/// A root that builds, through a `SendableInstantiator`, a type that instantiates `missing` only if available.
	private static let fixtureOfPropertyDeclaredInSendableFunction = """
	public protocol Missing: Sendable {}

	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
	    public init(childBuilder: SendableInstantiator<Child>) {
	        self.childBuilder = childBuilder
	    }

	    @Instantiated let childBuilder: SendableInstantiator<Child>
	}

	@Instantiable
	public struct Child: Instantiable {
	    public init(missing: Missing?, leaf: Leaf) {
	        self.missing = missing
	        self.leaf = leaf
	    }

	    @Instantiated(onlyIfAvailable: true) let missing: Missing?
	    @Instantiated let leaf: Leaf
	}

	@Instantiable
	public struct Leaf: Instantiable {
	    public init() {}
	}
	"""

	/// A root that instantiates `absent` only if available and builds, in place and through an `Instantiator`, a type
	/// whose child instantiates `missing` only if available and receives `absent`. Nothing fulfills either.
	private static let fixtureOfPropertyDeclaredBeneathRoot = """
	public protocol Marked: AnyObject {
	    var marker: String { get set }
	}

	public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
	    value.marker = marker
	    return value
	}

	public protocol Missing {}
	public protocol Absent {}

	public final class Stub: Missing, Absent, Marked {
	    public init() {}

	    public var marker = "built"
	}

	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
	    public init(mid: Mid, midBuilder: Instantiator<Mid>, absent: Absent?) {
	        self.mid = mid
	        self.midBuilder = midBuilder
	        self.absent = absent
	    }

	    @Instantiated let mid: Mid
	    @Instantiated let midBuilder: Instantiator<Mid>
	    @Instantiated(onlyIfAvailable: true) let absent: Absent?
	}

	@Instantiable
	public final class Mid: Instantiable, Marked {
	    public init(child: Child, leaf: Leaf) {
	        self.child = child
	        self.leaf = leaf
	    }

	    @Instantiated let child: Child
	    @Instantiated let leaf: Leaf
	    public var marker = "built"
	}

	@Instantiable
	public final class Child: Instantiable, Marked {
	    public init(missing: Missing?, absent: Absent?, leaf: Leaf) {
	        self.missing = missing
	        self.absent = absent
	        self.leaf = leaf
	    }

	    @Instantiated(onlyIfAvailable: true) let missing: Missing?
	    @Received(onlyIfAvailable: true) let absent: Absent?
	    @Instantiated let leaf: Leaf
	    public var marker = "built"
	}

	@Instantiable
	public final class Leaf: Instantiable, Marked {
	    public init() {}

	    public var marker = "built"
	}
	"""

	/// `fixtureOfPropertyDeclaredBeneathRoot` with a root that also builds the child itself.
	private static let fixtureOfTypeBuiltByRootAndBeneathIt = """
	public protocol Marked: AnyObject {
	    var marker: String { get set }
	}

	public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
	    value.marker = marker
	    return value
	}

	public protocol Missing {}
	public protocol Absent {}

	public final class Stub: Missing, Absent, Marked {
	    public init() {}

	    public var marker = "built"
	}

	@Instantiable(generateMock: true)
	public final class Root: Instantiable {
	    public init(mid: Mid, midBuilder: Instantiator<Mid>, absent: Absent?, child: Child) {
	        self.child = child
	        self.mid = mid
	        self.midBuilder = midBuilder
	        self.absent = absent
	    }

	    @Instantiated let child: Child
	    @Instantiated let mid: Mid
	    @Instantiated let midBuilder: Instantiator<Mid>
	    @Instantiated(onlyIfAvailable: true) let absent: Absent?
	}

	@Instantiable
	public final class Mid: Instantiable, Marked {
	    public init(child: Child, leaf: Leaf) {
	        self.child = child
	        self.leaf = leaf
	    }

	    @Instantiated let child: Child
	    @Instantiated let leaf: Leaf
	    public var marker = "built"
	}

	@Instantiable
	public final class Child: Instantiable, Marked {
	    public init(missing: Missing?, absent: Absent?, leaf: Leaf) {
	        self.missing = missing
	        self.absent = absent
	        self.leaf = leaf
	    }

	    @Instantiated(onlyIfAvailable: true) let missing: Missing?
	    @Received(onlyIfAvailable: true) let absent: Absent?
	    @Instantiated let leaf: Leaf
	    public var marker = "built"
	}

	@Instantiable
	public final class Leaf: Instantiable, Marked {
	    public init() {}

	    public var marker = "built"
	}
	"""
}
