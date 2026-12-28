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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A library’s loop goes through what fills another library’s place, and the library also enters the loop beside that call.
/// The call that closes the loop then names a builder no way through the tree makes itself, and the places behind that builder
/// belong to the library like every other.
struct SafeDIToolSeamPlaceBehindClosingCallTests: ~Copyable {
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

	/// The declarations `Street` publishes are those of SafeDI 2.4.6: both the plain and the `Sendable` form of `Alley`, `Bench`
	/// and `Crate`. An app compiled against one form alone reads a builder the other form’s caller doesn’t hand over. Beyond those
	/// of 2.4.6, `Street` opens the loop at two of its types, so the plain form has a member for each: also for `Yard`’s porch.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_publishesBothFormsOfLoop_whenLoopThroughFillClosesInSendableInstantiatorAndLibraryEntersItAgain() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(modules: [
			ModuleFixture(name: "Part", packageName: "shop", swiftFileContent: [
				"""
				public final class Leaf: @unchecked Sendable {
				    public init() {}
				}
				""",
				"""
				public protocol Porch: AnyObject, Sendable {}
				""",
				"""
				@Instantiable(generateDependencyTree: true)
				public final class Yard: Instantiable {
				    public init(porch: any Porch) {
				        self.porch = porch
				    }

				    @Instantiated public let porch: any Porch
				}
				""",
			]),
			ModuleFixture(name: "Middle", packageName: "shop", swiftFileContent: [
				"""
				import Part

				@Instantiable(fulfillingAdditionalTypes: [Porch.self])
				public final class Alley: Porch, Instantiable, @unchecked Sendable {
				    public init(bench: Instantiator<Bench>) {
				        self.bench = bench
				    }

				    @Instantiated public let bench: Instantiator<Bench>
				}
				""",
				"""
				import Part

				@Instantiable
				public final class Bench: Instantiable, @unchecked Sendable {
				    public init(crate: Instantiator<Crate>) {
				        self.crate = crate
				    }

				    @Instantiated public let crate: Instantiator<Crate>
				}
				""",
				"""
				import Part

				@Instantiable
				public final class Crate: Instantiable, @unchecked Sendable {
				    public init(leaf: Leaf, alley: SendableInstantiator<Alley>) {
				        self.leaf = leaf
				        self.alley = alley
				    }

				    @Instantiated public let leaf: Leaf
				    @Instantiated public let alley: SendableInstantiator<Alley>
				}
				""",
				"""
				import Part

				@Instantiable(generateDependencyTree: true)
				public final class Street: Instantiable {
				    public init(yard: Yard, bench: Bench) {
				        self.yard = yard
				        self.bench = bench
				    }

				    @Instantiated public let yard: Yard
				    @Instantiated public let bench: Bench
				}
				""",
			], dependencies: ["Part"]),
			ModuleFixture(name: "App", packageName: "shop", swiftFileContent: [
				"""
				import Middle
				import Part

				@Instantiable
				extension Leaf: Instantiable {
				    public static func instantiate() -> Leaf { Leaf() }
				}
				""",
				"""
				import Middle
				import Part

				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(street: Street) {
				        self.street = street
				    }

				    @Instantiated public let street: Street
				}
				""",
			], dependencies: ["Part", "Middle"]),
		], integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["Middle"]?.generatedFiles == ["Middle.swift": generatedFileHeader + """
		#if canImport(Part)
		import Part
		#endif

		extension Street {
		    public typealias __safeDI_LeafBuilt = Leaf

		    nonisolated public enum SafeDIScope_Leaf {
		        nonisolated public struct yard_porchBuilder_Values {}

		        nonisolated public struct bench_Values {
		            public let yard: Yard
		        }

		        nonisolated public enum Alley_Scope {
		            nonisolated public struct bench_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let bench: (bench_Values) -> SafeDIScope_Leaf.Bench_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(bench: @escaping (bench_Values) -> SafeDIScope_Leaf.Bench_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.bench = bench
		                }
		            }
		        }

		        nonisolated public enum Bench_Scope {
		            nonisolated public struct crate_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let crate: (crate_Values) -> SafeDIScope_Leaf.Crate_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(crate: @escaping (crate_Values) -> SafeDIScope_Leaf.Crate_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.crate = crate
		                }
		            }
		        }

		        nonisolated public enum Crate_Scope {
		            nonisolated public struct leaf_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let leaf: (leaf_Values) -> __safeDI_Built

		                public init(leaf: @escaping (leaf_Values) -> __safeDI_Built) {
		                    self.leaf = leaf
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let yard_porchBuilder: (yard_porchBuilder_Values) -> __safeDI_Part_Yard.__safeDI_PorchCarrier<SafeDIScope_Leaf.Alley_Scope.__safeDI_Builder<__safeDI_Built>>
		            public let bench: (bench_Values) -> SafeDIScope_Leaf.Bench_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(yard_porchBuilder: @escaping (yard_porchBuilder_Values) -> __safeDI_Part_Yard.__safeDI_PorchCarrier<SafeDIScope_Leaf.Alley_Scope.__safeDI_Builder<__safeDI_Built>>, bench: @escaping (bench_Values) -> SafeDIScope_Leaf.Bench_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.yard_porchBuilder = yard_porchBuilder
		                self.bench = bench
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableScope_Leaf {
		        nonisolated public struct yard_porchBuilder_Sendable_Values: Sendable {}

		        nonisolated public struct bench_Sendable_Values: Sendable {}

		        nonisolated public enum Alley_Scope {
		            nonisolated public struct bench_Values: Sendable {}

		            nonisolated public struct bench_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let bench: @Sendable (bench_Values) -> SafeDIScope_Leaf.Bench_Scope.__safeDI_Builder<__safeDI_Built>
		                public let bench_Sendable: @Sendable (bench_Sendable_Values) -> SafeDISendableScope_Leaf.Bench_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(bench: @escaping @Sendable (bench_Values) -> SafeDIScope_Leaf.Bench_Scope.__safeDI_Builder<__safeDI_Built>, bench_Sendable: @escaping @Sendable (bench_Sendable_Values) -> SafeDISendableScope_Leaf.Bench_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.bench = bench
		                    self.bench_Sendable = bench_Sendable
		                }
		            }
		        }

		        nonisolated public enum Bench_Scope {
		            nonisolated public struct crate_Values: Sendable {}

		            nonisolated public struct crate_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let crate: @Sendable (crate_Values) -> SafeDIScope_Leaf.Crate_Scope.__safeDI_Builder<__safeDI_Built>
		                public let crate_Sendable: @Sendable (crate_Sendable_Values) -> SafeDISendableScope_Leaf.Crate_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(crate: @escaping @Sendable (crate_Values) -> SafeDIScope_Leaf.Crate_Scope.__safeDI_Builder<__safeDI_Built>, crate_Sendable: @escaping @Sendable (crate_Sendable_Values) -> SafeDISendableScope_Leaf.Crate_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.crate = crate
		                    self.crate_Sendable = crate_Sendable
		                }
		            }
		        }

		        nonisolated public enum Crate_Scope {
		            nonisolated public struct alley_Values: Sendable {}

		            nonisolated public struct alley_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let alley: @Sendable (alley_Values) -> SafeDIScope_Leaf.Alley_Scope.__safeDI_Builder<__safeDI_Built>
		                public let alley_Sendable: @Sendable (alley_Sendable_Values) -> SafeDISendableScope_Leaf.Alley_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(alley: @escaping @Sendable (alley_Values) -> SafeDIScope_Leaf.Alley_Scope.__safeDI_Builder<__safeDI_Built>, alley_Sendable: @escaping @Sendable (alley_Sendable_Values) -> SafeDISendableScope_Leaf.Alley_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.alley = alley
		                    self.alley_Sendable = alley_Sendable
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let yard_porchBuilder_Sendable: @Sendable (yard_porchBuilder_Sendable_Values) -> SafeDISendableScope_Leaf.Alley_Scope.__safeDI_Builder<__safeDI_Built>
		            public let bench_Sendable: @Sendable (bench_Sendable_Values) -> SafeDISendableScope_Leaf.Bench_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(yard_porchBuilder_Sendable: @escaping @Sendable (yard_porchBuilder_Sendable_Values) -> SafeDISendableScope_Leaf.Alley_Scope.__safeDI_Builder<__safeDI_Built>, bench_Sendable: @escaping @Sendable (bench_Sendable_Values) -> SafeDISendableScope_Leaf.Bench_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.yard_porchBuilder_Sendable = yard_porchBuilder_Sendable
		                self.bench_Sendable = bench_Sendable
		            }
		        }
		    }

		    // SafeDI counts `Leaf` as `public`: no module it reads declares it narrower. If `Leaf` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_leafBuilder: SafeDIScope_Leaf.__safeDI_Builder<__safeDI_LeafBuilt>, __safeDI_leafSendableBuilder: SafeDISendableScope_Leaf.__safeDI_Builder<__safeDI_LeafBuilt>) {
		        @inline(never) func __safeDI_porchBuilder(up: __safeDI_Part_Yard.__safeDI_PorchCarrier<SafeDIScope_Leaf.Alley_Scope.__safeDI_Builder<Leaf>>, up_above: SafeDISendableScope_Leaf.Alley_Scope.__safeDI_Builder<Leaf>) -> __safeDI_Part_Yard.__safeDI_PorchCarrier<__safeDI_Part_Yard.__safeDI_PorchBuilt> {
		            .init(porch: { __safeDI_porch(up: up.porch(), up_above: up_above) })
		        }
		        @inline(never) func __safeDI_porch(up: SafeDIScope_Leaf.Alley_Scope.__safeDI_Builder<Leaf>, up_above: SafeDISendableScope_Leaf.Alley_Scope.__safeDI_Builder<Leaf>) -> Alley {
		            let up_above_bench_Sendable = up_above.bench_Sendable(SafeDISendableScope_Leaf.Alley_Scope.bench_Sendable_Values())
		            let bench = Instantiator<Bench> {
		                __safeDI_bench(up: up.bench(SafeDIScope_Leaf.Alley_Scope.bench_Values()), up_above: up_above_bench_Sendable)
		            }
		            return Alley(bench: bench)
		        }
		        @inline(never) func __safeDI_bench(up: SafeDIScope_Leaf.Bench_Scope.__safeDI_Builder<Leaf>, up_above: SafeDISendableScope_Leaf.Bench_Scope.__safeDI_Builder<Leaf>) -> Bench {
		            let up_above_crate_Sendable = up_above.crate_Sendable(SafeDISendableScope_Leaf.Bench_Scope.crate_Sendable_Values())
		            let crate = Instantiator<Crate> {
		                __safeDI_crate(up: up.crate(SafeDIScope_Leaf.Bench_Scope.crate_Values()), up_above: up_above_crate_Sendable)
		            }
		            return Bench(crate: crate)
		        }
		        @inline(never) func __safeDI_crate(up: SafeDIScope_Leaf.Crate_Scope.__safeDI_Builder<Leaf>, up_above: SafeDISendableScope_Leaf.Crate_Scope.__safeDI_Builder<Leaf>) -> Crate {
		            let leaf: Leaf = up.leaf(SafeDIScope_Leaf.Crate_Scope.leaf_Values())
		            let up_above_alley_Sendable = up_above.alley_Sendable
		            let alley = SendableInstantiator<Alley> {
		                __safeDI_alley(up: up_above_alley_Sendable(SafeDISendableScope_Leaf.Crate_Scope.alley_Sendable_Values()))
		            }
		            return Crate(leaf: leaf, alley: alley)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_alley(up: SafeDISendableScope_Leaf.Alley_Scope.__safeDI_Builder<Leaf>) -> Alley {
		            let up_bench_Sendable = up.bench_Sendable(SafeDISendableScope_Leaf.Alley_Scope.bench_Sendable_Values())
		            let bench = Instantiator<Bench> {
		                __safeDI_bench_(up: up_bench_Sendable)
		            }
		            return Alley(bench: bench)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_bench_(up: SafeDISendableScope_Leaf.Bench_Scope.__safeDI_Builder<Leaf>) -> Bench {
		            let up_crate = up.crate(SafeDISendableScope_Leaf.Bench_Scope.crate_Values())
		            let up_crate_Sendable = up.crate_Sendable(SafeDISendableScope_Leaf.Bench_Scope.crate_Sendable_Values())
		            let crate = Instantiator<Crate> {
		                __safeDI_crate_(up: up_crate, up_above: up_crate_Sendable)
		            }
		            return Bench(crate: crate)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_crate_(up: SafeDIScope_Leaf.Crate_Scope.__safeDI_Builder<Leaf>, up_above: SafeDISendableScope_Leaf.Crate_Scope.__safeDI_Builder<Leaf>) -> Crate {
		            let leaf: Leaf = up.leaf(SafeDIScope_Leaf.Crate_Scope.leaf_Values())
		            let up_above_alley_Sendable = up_above.alley_Sendable
		            let alley = SendableInstantiator<Alley> {
		                __safeDI_alley(up: up_above_alley_Sendable(SafeDISendableScope_Leaf.Crate_Scope.alley_Sendable_Values()))
		            }
		            return Crate(leaf: leaf, alley: alley)
		        }
		        @inline(never) func __safeDI_yard(up: __safeDI_Part_Yard.__safeDI_PorchCarrier<SafeDIScope_Leaf.Alley_Scope.__safeDI_Builder<Leaf>>, up_above: SafeDISendableScope_Leaf.Alley_Scope.__safeDI_Builder<Leaf>) -> Yard {
		            _ = Yard.__safeDI_Yard_00449E03A53EF7C9.self // If this line does not compile, compile the code SafeDI generates for module Part into Part: under Bazel, add Part’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Yard(__safeDI_porchBuilder: __safeDI_porchBuilder(up: up, up_above: up_above))
		        }
		        let yard: Yard = __safeDI_yard(up: __safeDI_leafBuilder.yard_porchBuilder(SafeDIScope_Leaf.yard_porchBuilder_Values()), up_above: __safeDI_leafSendableBuilder.yard_porchBuilder_Sendable(SafeDISendableScope_Leaf.yard_porchBuilder_Sendable_Values()))
		        let bench: Bench = __safeDI_bench(up: __safeDI_leafBuilder.bench(SafeDIScope_Leaf.bench_Values(yard: yard)), up_above: __safeDI_leafSendableBuilder.bench_Sendable(SafeDISendableScope_Leaf.bench_Sendable_Values()))
		        self.init(yard: yard, bench: bench)
		    }
		}

		public typealias __safeDI_Middle_Street = Street

		extension Street {
		    public enum __safeDI_Street_7DC280BC8BF78451 {}
		}
		"""])
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
