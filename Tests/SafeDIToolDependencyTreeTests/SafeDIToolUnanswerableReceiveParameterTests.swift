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

/// A function shared by several calls takes no parameter for a receive only if available that no declaration can answer.
struct SafeDIToolUnanswerableReceiveParameterTests: ~Copyable {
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
	mutating func generate_givesTheRenamingVariantItsParameter_whenAReceiveOnlyIfAvailableOfAnotherTypeSharesTheLabel() async throws {
		// `T6` receives `t5` only if available as a `T0`, which no declaration provides, so it reads `nil` wherever it is built.
		// `T3` forwards a `t5: T5`, which `T4` renames only if available; `T4` is built by its own function, called from `T3`'s
		// two places. That function takes `t5` for `T4`'s rename, and the functions of `T5` and `T6`, which read `t5` only as
		// the `nil` receive, take none.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(anyT5Builder: ErasedInstantiator<(), AnyT5>, t1Builder: Instantiator<T1>) {
				        self.anyT5Builder = anyT5Builder
				        self.t1Builder = t1Builder
				    }

				    @Instantiated(fulfilledByType: "T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<(), AnyT5>
				    @Instantiated let t1Builder: Instantiator<T1>
				}
				""",
				"""
				@Instantiable
				public final class T0: Instantiable, T0Protocol {
				    public init() {
				    }

				}

				public protocol T0Protocol: AnyObject {}
				""",
				"""
				@Instantiable
				public final class T1: Instantiable, T1Protocol {
				    public init(t3Builder: Instantiator<T3>) {
				        self.t3Builder = t3Builder
				    }

				    @Instantiated let t3Builder: Instantiator<T3>
				}

				public protocol T1Protocol: AnyObject {}
				""",
				"""
				@Instantiable
				public final class T2: Instantiable, T2Protocol {
				    public init() {
				    }

				}

				public protocol T2Protocol: AnyObject {}
				""",
				"""
				@Instantiable
				public final class T3: Instantiable, T3Protocol {
				    public init(t5: T5, t2: T4) {
				        self.t5 = t5
				        self.t2 = t2
				    }

				    @Forwarded let t5: T5
				    @Instantiated let t2: T4
				}

				public protocol T3Protocol: AnyObject {}
				""",
				"""
				@Instantiable
				public final class T4: Instantiable, T4Protocol {
				    public init(lazyAnyT5: LazilyInstantiated<AnyT5>, t5Alias: T5?) {
				        self.lazyAnyT5 = lazyAnyT5
				        self.t5Alias = t5Alias
				    }

				    @Instantiated(fulfilledByType: "T5", erasedToConcreteExistential: true) let lazyAnyT5: LazilyInstantiated<AnyT5>
				    @Received(fulfilledByDependencyNamed: "t5", ofType: T5.self, onlyIfAvailable: true) let t5Alias: T5?
				}

				public protocol T4Protocol: AnyObject {}
				""",
				"""
				@Instantiable
				public final class T5: Instantiable, T5Protocol {
				    public init(t5_T5: Leaf, t5_T0: Leaf, t6Builder: Instantiator<T6>) {
				        self.t5_T5 = t5_T5
				        self.t5_T0 = t5_T0
				        self.t6Builder = t6Builder
				    }

				    @Instantiated let t5_T5: Leaf
				    @Instantiated let t5_T0: Leaf
				    @Instantiated let t6Builder: Instantiator<T6>
				}

				public protocol T5Protocol: AnyObject {}

				public final class AnyT5 {
				    public init(_ value: T5) {
				        self.value = value
				    }

				    public let value: T5
				}
				""",
				"""
				@Instantiable
				public final class T6: Instantiable, T6Protocol {
				    public init(t5Builder: Instantiator<T2>, t3Builder: Instantiator<T3>, t5: T0?) {
				        self.t5Builder = t5Builder
				        self.t3Builder = t3Builder
				        self.t5 = t5
				    }

				    @Instantiated let t5Builder: Instantiator<T2>
				    @Instantiated let t3Builder: Instantiator<T3>
				    @Received(onlyIfAvailable: true) let t5: T0?
				}

				public protocol T6Protocol: AnyObject {}

				public final class AnyT6 {
				    public init(_ value: T6) {
				        self.value = value
				    }

				    public let value: T6
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_anyT5Builder() -> T5 {
		            let t5_T5 = Leaf()
		            let t5_T0 = Leaf()
		            let t6Builder = Instantiator<T6>(__safeDI_t6Builder)
		            return T5(t5_T5: t5_T5, t5_T0: t5_T0, t6Builder: t6Builder)
		        }
		        func __safeDI_t6Builder() -> T6 {
		            let t5Builder = Instantiator<T2>(__safeDI_t5Builder)
		            let t3Builder = Instantiator<T3> {
		                __safeDI_t3Builder(t5: $0)
		            }
		            return T6(t5Builder: t5Builder, t3Builder: t3Builder, t5: nil)
		        }
		        func __safeDI_t3Builder(t5: T5) -> T3 {
		            let t2: T4 = __safeDI_t2(t5: t5)
		            return T3(t5: t5, t2: t2)
		        }
		        func __safeDI_t2(t5: T5?) -> T4 {
		            let lazyAnyT5 = LazilyInstantiated<AnyT5> {
		                AnyT5(__safeDI_anyT5Builder())
		            }
		            let t5Alias: T5? = t5 // Declared as T4.t5Alias
		            return T4(lazyAnyT5: lazyAnyT5, t5Alias: t5Alias)
		        }
		        func __safeDI_t5Builder() -> T2 {
		            T2()
		        }
		        let anyT5Builder = ErasedInstantiator<(), AnyT5> {
		            AnyT5(__safeDI_anyT5Builder())
		        }
		        func __safeDI_t1Builder() -> T1 {
		            let t3Builder = Instantiator<T3> {
		                __safeDI_t3Builder(t5: $0)
		            }
		            return T1(t3Builder: t3Builder)
		        }
		        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
		        self.init(anyT5Builder: anyT5Builder, t1Builder: t1Builder)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_givesTheRenamingVariantItsParameter_whenTheRootDeclaresTheLoopsEntriesInTheOtherOrder() async throws {
		// As above, with the root's two instantiators declared in the other order, so the loop is first entered through `T1`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(t1Builder: Instantiator<T1>, anyT5Builder: ErasedInstantiator<(), AnyT5>) {
				        self.t1Builder = t1Builder
				        self.anyT5Builder = anyT5Builder
				    }

				    @Instantiated let t1Builder: Instantiator<T1>
				    @Instantiated(fulfilledByType: "T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<(), AnyT5>
				}
				""",
				"""
				@Instantiable
				public final class T0: Instantiable, T0Protocol {
				    public init() {
				    }

				}

				public protocol T0Protocol: AnyObject {}
				""",
				"""
				@Instantiable
				public final class T1: Instantiable, T1Protocol {
				    public init(t3Builder: Instantiator<T3>) {
				        self.t3Builder = t3Builder
				    }

				    @Instantiated let t3Builder: Instantiator<T3>
				}

				public protocol T1Protocol: AnyObject {}
				""",
				"""
				@Instantiable
				public final class T2: Instantiable, T2Protocol {
				    public init() {
				    }

				}

				public protocol T2Protocol: AnyObject {}
				""",
				"""
				@Instantiable
				public final class T3: Instantiable, T3Protocol {
				    public init(t5: T5, t2: T4) {
				        self.t5 = t5
				        self.t2 = t2
				    }

				    @Forwarded let t5: T5
				    @Instantiated let t2: T4
				}

				public protocol T3Protocol: AnyObject {}
				""",
				"""
				@Instantiable
				public final class T4: Instantiable, T4Protocol {
				    public init(lazyAnyT5: LazilyInstantiated<AnyT5>, t5Alias: T5?) {
				        self.lazyAnyT5 = lazyAnyT5
				        self.t5Alias = t5Alias
				    }

				    @Instantiated(fulfilledByType: "T5", erasedToConcreteExistential: true) let lazyAnyT5: LazilyInstantiated<AnyT5>
				    @Received(fulfilledByDependencyNamed: "t5", ofType: T5.self, onlyIfAvailable: true) let t5Alias: T5?
				}

				public protocol T4Protocol: AnyObject {}
				""",
				"""
				@Instantiable
				public final class T5: Instantiable, T5Protocol {
				    public init(t5_T5: Leaf, t5_T0: Leaf, t6Builder: Instantiator<T6>) {
				        self.t5_T5 = t5_T5
				        self.t5_T0 = t5_T0
				        self.t6Builder = t6Builder
				    }

				    @Instantiated let t5_T5: Leaf
				    @Instantiated let t5_T0: Leaf
				    @Instantiated let t6Builder: Instantiator<T6>
				}

				public protocol T5Protocol: AnyObject {}

				public final class AnyT5 {
				    public init(_ value: T5) {
				        self.value = value
				    }

				    public let value: T5
				}
				""",
				"""
				@Instantiable
				public final class T6: Instantiable, T6Protocol {
				    public init(t5Builder: Instantiator<T2>, t3Builder: Instantiator<T3>, t5: T0?) {
				        self.t5Builder = t5Builder
				        self.t3Builder = t3Builder
				        self.t5 = t5
				    }

				    @Instantiated let t5Builder: Instantiator<T2>
				    @Instantiated let t3Builder: Instantiator<T3>
				    @Received(onlyIfAvailable: true) let t5: T0?
				}

				public protocol T6Protocol: AnyObject {}

				public final class AnyT6 {
				    public init(_ value: T6) {
				        self.value = value
				    }

				    public let value: T6
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_t3Builder(t5: T5) -> T3 {
		            let t2: T4 = __safeDI_t2(t5: t5)
		            return T3(t5: t5, t2: t2)
		        }
		        func __safeDI_t2(t5: T5?) -> T4 {
		            let lazyAnyT5 = LazilyInstantiated<AnyT5> {
		                AnyT5(__safeDI_lazyAnyT5())
		            }
		            let t5Alias: T5? = t5 // Declared as T4.t5Alias
		            return T4(lazyAnyT5: lazyAnyT5, t5Alias: t5Alias)
		        }
		        func __safeDI_lazyAnyT5() -> T5 {
		            let t5_T5 = Leaf()
		            let t5_T0 = Leaf()
		            let t6Builder = Instantiator<T6>(__safeDI_t6Builder)
		            return T5(t5_T5: t5_T5, t5_T0: t5_T0, t6Builder: t6Builder)
		        }
		        func __safeDI_t6Builder() -> T6 {
		            let t5Builder = Instantiator<T2>(__safeDI_t5Builder)
		            let t3Builder = Instantiator<T3> {
		                __safeDI_t3Builder(t5: $0)
		            }
		            return T6(t5Builder: t5Builder, t3Builder: t3Builder, t5: nil)
		        }
		        func __safeDI_t5Builder() -> T2 {
		            T2()
		        }
		        func __safeDI_t1Builder() -> T1 {
		            let t3Builder = Instantiator<T3> {
		                __safeDI_t3Builder(t5: $0)
		            }
		            return T1(t3Builder: t3Builder)
		        }
		        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
		        let anyT5Builder = ErasedInstantiator<(), AnyT5> {
		            AnyT5(__safeDI_lazyAnyT5())
		        }
		        self.init(t1Builder: t1Builder, anyT5Builder: anyT5Builder)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesTheCyclesForwardedArgumentToAReceiveOnlyIfAvailable_whenOnlyTheForwardedPropertyGivesItsLabel() async throws {
		// `TagReader` receives `tag` only if available, and only `B`'s `@Forwarded tag: Tag` gives it: the cycle's forwarded
		// argument. `A`'s function takes `tag` as `Tag?`, which `B`'s function passes its `tag` to and `Root` passes `nil`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(aBuilder: Instantiator<A>) {
				        self.aBuilder = aBuilder
				    }

				    @Instantiated let aBuilder: Instantiator<A>
				}
				""",
				"""
				@Instantiable
				public final class A: Instantiable {
				    public init(reader: TagReader, bBuilder: Instantiator<B>) {
				        self.reader = reader
				        self.bBuilder = bBuilder
				    }

				    @Instantiated let reader: TagReader
				    @Instantiated let bBuilder: Instantiator<B>
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable {
				    public init(tag: Tag, aBuilder: Instantiator<A>) {
				        self.tag = tag
				        self.aBuilder = aBuilder
				    }

				    @Forwarded let tag: Tag
				    @Instantiated let aBuilder: Instantiator<A>
				}
				""",
				"""
				@Instantiable
				public final class TagReader: Instantiable {
				    public init(tag: Tag?) {
				        self.tag = tag
				    }

				    @Received(onlyIfAvailable: true) let tag: Tag?
				}
				""",
				"""
				public final class Tag {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_aBuilder(tag: Tag?) -> A {
		            let reader = TagReader(tag: tag)
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(tag: $0)
		            }
		            return A(reader: reader, bBuilder: bBuilder)
		        }
		        func __safeDI_bBuilder(tag: Tag) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(tag: tag)
		            }
		            return B(tag: tag, aBuilder: aBuilder)
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(tag: nil)
		        }
		        self.init(aBuilder: aBuilder)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesTheCyclesForwardedArgumentToAReceiveOnlyIfAvailable_whenTheCycleMemberDeclaresItsBuilderFirst() async throws {
		// The graph above with `A` declaring `bBuilder` before `reader`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(aBuilder: Instantiator<A>) {
				        self.aBuilder = aBuilder
				    }

				    @Instantiated let aBuilder: Instantiator<A>
				}
				""",
				"""
				@Instantiable
				public final class A: Instantiable {
				    public init(bBuilder: Instantiator<B>, reader: TagReader) {
				        self.bBuilder = bBuilder
				        self.reader = reader
				    }

				    @Instantiated let bBuilder: Instantiator<B>
				    @Instantiated let reader: TagReader
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable {
				    public init(tag: Tag, aBuilder: Instantiator<A>) {
				        self.tag = tag
				        self.aBuilder = aBuilder
				    }

				    @Forwarded let tag: Tag
				    @Instantiated let aBuilder: Instantiator<A>
				}
				""",
				"""
				@Instantiable
				public final class TagReader: Instantiable {
				    public init(tag: Tag?) {
				        self.tag = tag
				    }

				    @Received(onlyIfAvailable: true) let tag: Tag?
				}
				""",
				"""
				public final class Tag {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_aBuilder(tag: Tag?) -> A {
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder(tag: $0)
		            }
		            let reader = TagReader(tag: tag)
		            return A(bBuilder: bBuilder, reader: reader)
		        }
		        func __safeDI_bBuilder(tag: Tag) -> B {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(tag: tag)
		            }
		            return B(tag: tag, aBuilder: aBuilder)
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(tag: nil)
		        }
		        self.init(aBuilder: aBuilder)
		    }
		}
		""")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_collectsProvidersOfLabelsLinearlyInWhatTheWorldDeclares_whenARingOfScreensDoubles() async throws {
		// Collecting the forms the module's types declare, forward or alias reads each dependency of each type the module
		// reaches once. A ring of screens that each forward an `id`, receive the root's `Service` and open the
		// next screen reads three dependencies a screen and the root’s two (26 and 50): the work grows with the screens (8 and 16
		// screens), never with the paths through the ring.
		var totals = [Int]()
		for screenCount in [8, 16] {
			var fixture = [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let service: Service", "@Instantiated let screen0Builder: Instantiator<Screen0>"]),
				seamFixtureType(named: "Service", isFinalClass: true, declarations: []),
			]
			for screen in 0..<screenCount {
				fixture.append(seamFixtureType(named: "Screen\(screen)", isFinalClass: true, declarations: ["@Forwarded let id: String", "@Received let service: Service", "@Instantiated let screen\((screen + 1) % screenCount)Builder: Instantiator<Screen\((screen + 1) % screenCount)>"]))
			}
			let workLog = GenerationWorkLog(of: [.collectingProvidersOfLabels])
			_ = try await GenerationWork.$observer.withValue(workLog.observer) {
				try await executeSafeDIToolTest(
					swiftFileContent: fixture,
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// This test counts the work; the others compare the code.
					skipCompileVerification: true,
				)
			}
			totals.append(workLog.recorded.filter { $0.step == .collectingProvidersOfLabels }.map(\.elementCount).reduce(0, +))
		}
		#expect(totals == [26, 50])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesTheSeamsFieldToAReceiveOnlyIfAvailableInsideItsFill_whenOnlyTheSeamDeclaresTheLabel() async throws {
		// `Y` receives `reader` only if available, and no type of `App` declares it: `Hub`'s fill binds it from the seam's
		// field, a declaration of `Hub` the module reaches, so the receive is answerable. `Y` built beneath the fill reads
		// the field, and `Y` built beneath `Root`'s own `X` reads `nil`. The provider set comes from the types each
		// integration hands the tool, so both are judged.
		let feature = [
			"public protocol Api {}",
			seamFixtureType(named: "TagReader", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Hub", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let reader: TagReader", "@Instantiated let api: any Api"]),
		]
		let app = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let hub: Hub", "@Instantiated let x: X"]),
			seamFixtureType(named: "LiveApi", isFinalClass: true, declarations: ["@Instantiated let x: X"], conformances: ", Api")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n"),
			seamFixtureType(named: "X", isFinalClass: true, declarations: ["@Instantiated let yBuilder: Instantiator<Y>"]),
			seamFixtureType(named: "Y", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let reader: TagReader?", "@Instantiated let xBuilder: Instantiator<X>"]),
		]
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
		let pluginOutput = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
		#expect(pluginOutput.modules["App"]?.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public convenience init() {
			        func __safeDI_apiBuilder_Hub_api(_ scope_reader: TagReader) -> any Api {
			            let reader = scope_reader
			            func __safeDI_api() -> LiveApi {
			                func __safeDI_x() -> X {
			                    func __safeDI_yBuilder() -> Y {
			                        let xBuilder = Instantiator<X>(__safeDI_x)
			                        return Y(reader: reader, xBuilder: xBuilder)
			                    }
			                    let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
			                    return X(yBuilder: yBuilder)
			                }
			                let x: X = __safeDI_x()
			                return LiveApi(x: x)
			            }
			            let api: any Api = __safeDI_api()
			            return api
			        }
			        func __safeDI_apiBuilder_Hub() -> Hub.__safeDI_ApiCarrier<any Api> {
			            .init(api: { scope_reader in __safeDI_apiBuilder_Hub_api(scope_reader) })
			        }
			        func __safeDI_hub() -> Hub {
			            _ = Hub.__safeDI_Hub_E6CBCF9E4C3B8861.self // If this line does not compile, add the SafeDI plugin to the target that declares Hub.
			            return Hub(__safeDI_apiBuilder: __safeDI_apiBuilder_Hub())
			        }
			        let hub: Hub = __safeDI_hub()
			        func __safeDI_x() -> X {
			            let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
			            return X(yBuilder: yBuilder)
			        }
			        func __safeDI_yBuilder() -> Y {
			            let xBuilder = Instantiator<X>(__safeDI_x)
			            return Y(reader: nil, xBuilder: xBuilder)
			        }
			        let x: X = __safeDI_x()
			        self.init(hub: hub, x: x)
			    }
			}
			""",
		])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == [
			"App.swift": generatedFileHeader + """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public convenience init() {
			        func __safeDI_apiBuilder_Hub_api(_ scope_reader: TagReader) -> any Api {
			            let reader = scope_reader
			            func __safeDI_api() -> LiveApi {
			                func __safeDI_x() -> X {
			                    func __safeDI_yBuilder() -> Y {
			                        let xBuilder = Instantiator<X>(__safeDI_x)
			                        return Y(reader: reader, xBuilder: xBuilder)
			                    }
			                    let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
			                    return X(yBuilder: yBuilder)
			                }
			                let x: X = __safeDI_x()
			                return LiveApi(x: x)
			            }
			            let api: any Api = __safeDI_api()
			            return api
			        }
			        func __safeDI_apiBuilder_Hub() -> Hub.__safeDI_ApiCarrier<any Api> {
			            .init(api: { scope_reader in __safeDI_apiBuilder_Hub_api(scope_reader) })
			        }
			        func __safeDI_hub() -> Hub {
			            _ = Hub.__safeDI_Hub_E6CBCF9E4C3B8861.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Hub(__safeDI_apiBuilder: __safeDI_apiBuilder_Hub())
			        }
			        let hub: Hub = __safeDI_hub()
			        func __safeDI_x() -> X {
			            let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
			            return X(yBuilder: yBuilder)
			        }
			        func __safeDI_yBuilder() -> Y {
			            let xBuilder = Instantiator<X>(__safeDI_x)
			            return Y(reader: nil, xBuilder: xBuilder)
			        }
			        let x: X = __safeDI_x()
			        self.init(hub: hub, x: x)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesTheSeamsFieldToAReceiveOnlyIfAvailableInsideItsFill_whenTheReaderDeclaresItsBuilderFirst() async throws {
		// The graph above with `Y` declaring `xBuilder` before `reader`.
		let feature = [
			"public protocol Api {}",
			seamFixtureType(named: "TagReader", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Hub", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let reader: TagReader", "@Instantiated let api: any Api"]),
		]
		let app = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let hub: Hub", "@Instantiated let x: X"]),
			seamFixtureType(named: "LiveApi", isFinalClass: true, declarations: ["@Instantiated let x: X"], conformances: ", Api")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n"),
			seamFixtureType(named: "X", isFinalClass: true, declarations: ["@Instantiated let yBuilder: Instantiator<Y>"]),
			seamFixtureType(named: "Y", isFinalClass: true, declarations: ["@Instantiated let xBuilder: Instantiator<X>", "@Received(onlyIfAvailable: true) let reader: TagReader?"]),
		]
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: app.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
		let pluginOutput = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
		#expect(pluginOutput.modules["App"]?.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public convenience init() {
			        func __safeDI_apiBuilder_Hub_api(_ scope_reader: TagReader) -> any Api {
			            let reader = scope_reader
			            func __safeDI_api() -> LiveApi {
			                func __safeDI_x() -> X {
			                    func __safeDI_yBuilder() -> Y {
			                        let xBuilder = Instantiator<X>(__safeDI_x)
			                        return Y(xBuilder: xBuilder, reader: reader)
			                    }
			                    let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
			                    return X(yBuilder: yBuilder)
			                }
			                let x: X = __safeDI_x()
			                return LiveApi(x: x)
			            }
			            let api: any Api = __safeDI_api()
			            return api
			        }
			        func __safeDI_apiBuilder_Hub() -> Hub.__safeDI_ApiCarrier<any Api> {
			            .init(api: { scope_reader in __safeDI_apiBuilder_Hub_api(scope_reader) })
			        }
			        func __safeDI_hub() -> Hub {
			            _ = Hub.__safeDI_Hub_E6CBCF9E4C3B8861.self // If this line does not compile, add the SafeDI plugin to the target that declares Hub.
			            return Hub(__safeDI_apiBuilder: __safeDI_apiBuilder_Hub())
			        }
			        let hub: Hub = __safeDI_hub()
			        func __safeDI_x() -> X {
			            let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
			            return X(yBuilder: yBuilder)
			        }
			        func __safeDI_yBuilder() -> Y {
			            let xBuilder = Instantiator<X>(__safeDI_x)
			            return Y(xBuilder: xBuilder, reader: nil)
			        }
			        let x: X = __safeDI_x()
			        self.init(hub: hub, x: x)
			    }
			}
			""",
		])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == [
			"App.swift": generatedFileHeader + """
			#if canImport(Feature)
			import Feature
			#endif

			extension Root {
			    public convenience init() {
			        func __safeDI_apiBuilder_Hub_api(_ scope_reader: TagReader) -> any Api {
			            let reader = scope_reader
			            func __safeDI_api() -> LiveApi {
			                func __safeDI_x() -> X {
			                    func __safeDI_yBuilder() -> Y {
			                        let xBuilder = Instantiator<X>(__safeDI_x)
			                        return Y(xBuilder: xBuilder, reader: reader)
			                    }
			                    let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
			                    return X(yBuilder: yBuilder)
			                }
			                let x: X = __safeDI_x()
			                return LiveApi(x: x)
			            }
			            let api: any Api = __safeDI_api()
			            return api
			        }
			        func __safeDI_apiBuilder_Hub() -> Hub.__safeDI_ApiCarrier<any Api> {
			            .init(api: { scope_reader in __safeDI_apiBuilder_Hub_api(scope_reader) })
			        }
			        func __safeDI_hub() -> Hub {
			            _ = Hub.__safeDI_Hub_E6CBCF9E4C3B8861.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
			            return Hub(__safeDI_apiBuilder: __safeDI_apiBuilder_Hub())
			        }
			        let hub: Hub = __safeDI_hub()
			        func __safeDI_x() -> X {
			            let yBuilder = Instantiator<Y>(__safeDI_yBuilder)
			            return X(yBuilder: yBuilder)
			        }
			        func __safeDI_yBuilder() -> Y {
			            let xBuilder = Instantiator<X>(__safeDI_x)
			            return Y(xBuilder: xBuilder, reader: nil)
			        }
			        let x: X = __safeDI_x()
			        self.init(hub: hub, x: x)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_collectsProvidersOfLabelsOncePerModule_whenRootsSharingTheSameTypesDouble() async throws {
		// Every root builds the same chain of ten types, each forwarding nothing, declaring the next and receiving the
		// first's `Service`. The forms the module's types provide are collected once per module: each root adds its own two
		// dependencies, and the shared types' 19 are read once however many roots build them (27 and 35 at 4 and 8 roots).
		var totals = [Int]()
		for rootCount in [4, 8] {
			var fixture = [seamFixtureType(named: "Service", isFinalClass: true, declarations: [])]
			for root in 0..<rootCount {
				fixture.append(seamFixtureType(named: "Root\(root)", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let service: Service", "@Instantiated let link0: Link0"]))
			}
			for link in 0..<10 {
				var declarations = ["@Received let service: Service"]
				if link < 9 {
					declarations.append("@Instantiated let link\(link + 1): Link\(link + 1)")
				}
				fixture.append(seamFixtureType(named: "Link\(link)", isFinalClass: true, declarations: declarations))
			}
			let workLog = GenerationWorkLog(of: [.collectingProvidersOfLabels])
			_ = try await GenerationWork.$observer.withValue(workLog.observer) {
				try await executeSafeDIToolTest(
					swiftFileContent: fixture,
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
					// This test counts the work; the others compare the code.
					skipCompileVerification: true,
				)
			}
			totals.append(workLog.recorded.filter { $0.step == .collectingProvidersOfLabels }.map(\.elementCount).reduce(0, +))
		}
		#expect(totals == [27, 35])
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
