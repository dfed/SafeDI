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

/// A place of `Inner`, a seam, that two routes of its tree reach, filled by `Top`, a seam of a module above, through
/// `Outer`, a seam between them, where the fill's tree reads `tag`, a label a scope on some of the routes binds.
///
/// The fill takes the label as a parameter: a route that binds it hands its own value, and a route that binds none
/// hands what the scopes enclosing `Top`'s call of `Outer` declare. `Top` declares none, so the read on such a route
/// leaves `Top`, which takes a parameter for it, as it would for the tree built inline.
struct SafeDIToolSeamFillReadOnSomeRoutesTests: ~Copyable {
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
	mutating func generate_seamTakesOptionalParameterForLabelItsFillReads_whenSomeRouteToPlaceBindsLabel() async throws {
		let modules = Self.modules(routes: [.bindingLabel, .atRoot], read: .onlyIfAvailable)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Session)
		import Session
		#endif

		extension Top {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_tag: @autoclosure @escaping () -> Tag?) {
		        let tag = LazilyInstantiated<Tag?>(__safeDI_tag)
		        @inline(never) func __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: Tag?) -> Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget> {
		            .init(gadget: { _ in
		                let gadget: any Gadget = GadgetImpl(tag: tag)
		                return gadget
		            })
		        }
		        @inline(never) func __safeDI_gadgetBuilder_Outer_Inner(tag: Tag?) -> Inner.__safeDI_ServiceCarrier<Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget>> {
		            .init(screenBuilder: __safeDI_gadgetBuilder_Outer_Inner_Screen_Scope(), service: { values_screenBuilder in __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: tag) })
		        }
		        @inline(never) func __safeDI_gadgetBuilder_Outer_Inner_Screen_Scope() -> Inner.__safeDI_ServiceCarrier_Screen<Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget>> {
		            .init(service: { values_tag in __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: values_tag) })
		        }
		        @inline(never) func __safeDI_outer() -> Outer {
		            _ = Outer.__safeDI_Outer_3331E0C491C0ACF8.self // If this line does not compile, compile the code SafeDI generates for module Session into Session: under Bazel, add Session’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) func __safeDI_gadgetBuilder_Outer() -> Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
		                .init(inner_serviceBuilder: { _ in __safeDI_gadgetBuilder_Outer_Inner(tag: tag.instance) })
		            }
		            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder_Outer())
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(outer: outer)
		    }
		}

		extension Top {
		    public enum __safeDI_Top_D4F03FC0589CDA5F {}
		}
		"""])
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Session)
		import Session
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_top() -> Top {
		            _ = Top.__safeDI_Top_D4F03FC0589CDA5F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Top(__safeDI_tag: nil)
		        }
		        let top: Top = __safeDI_top()
		        self.init(top: top)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, equalThoseOf: Self.oneModule(modules), probe: Self.probe(builders: ["screenBuilder"]))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_seamPassesCallersValueToFill_whenSomeRouteToPlaceBindsLabelCallerDeclares() async throws {
		let modules = Self.modules(routes: [.bindingLabel, .atRoot], read: .onlyIfAvailable, rootDeclaresTag: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Session)
		import Session
		#endif

		extension Top {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_tag: @autoclosure @escaping () -> Tag?) {
		        let tag = LazilyInstantiated<Tag?>(__safeDI_tag)
		        @inline(never) func __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: Tag?) -> Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget> {
		            .init(gadget: { _ in
		                let gadget: any Gadget = GadgetImpl(tag: tag)
		                return gadget
		            })
		        }
		        @inline(never) func __safeDI_gadgetBuilder_Outer_Inner(tag: Tag?) -> Inner.__safeDI_ServiceCarrier<Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget>> {
		            .init(screenBuilder: __safeDI_gadgetBuilder_Outer_Inner_Screen_Scope(), service: { values_screenBuilder in __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: tag) })
		        }
		        @inline(never) func __safeDI_gadgetBuilder_Outer_Inner_Screen_Scope() -> Inner.__safeDI_ServiceCarrier_Screen<Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget>> {
		            .init(service: { values_tag in __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: values_tag) })
		        }
		        @inline(never) func __safeDI_outer() -> Outer {
		            _ = Outer.__safeDI_Outer_3331E0C491C0ACF8.self // If this line does not compile, compile the code SafeDI generates for module Session into Session: under Bazel, add Session’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) func __safeDI_gadgetBuilder_Outer() -> Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
		                .init(inner_serviceBuilder: { _ in __safeDI_gadgetBuilder_Outer_Inner(tag: tag.instance) })
		            }
		            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder_Outer())
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(outer: outer)
		    }
		}

		extension Top {
		    public enum __safeDI_Top_D4F03FC0589CDA5F {}
		}
		"""])
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Session)
		import Session
		#endif

		extension Root {
		    public convenience init() {
		        let tag = Tag()
		        func __safeDI_top() -> Top {
		            _ = Top.__safeDI_Top_D4F03FC0589CDA5F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Top(__safeDI_tag: tag)
		        }
		        let top: Top = __safeDI_top()
		        self.init(tag: tag, top: top)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, equalThoseOf: Self.oneModule(modules), probe: Self.probe(builders: ["screenBuilder"]))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_seamTakesNoParameterForLabelItsFillReads_whenEveryRouteToPlaceBindsLabel() async throws {
		let modules = Self.modules(routes: [.bindingLabel, .bindingLabelBesideFirst], read: .onlyIfAvailable)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Session)
		import Session
		#endif

		extension Top {
		    /// Code you write and code SafeDI generates can both call this initializer.
		    public convenience init() {
		        @inline(never) func __safeDI_gadgetBuilder_Outer() -> Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
		            .init(inner_serviceBuilder: { _ in __safeDI_gadgetBuilder_Outer_Inner() })
		        }
		        @inline(never) func __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: Tag) -> Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget> {
		            .init(gadget: { _ in
		                let gadget: any Gadget = GadgetImpl(tag: tag)
		                return gadget
		            })
		        }
		        @inline(never) func __safeDI_gadgetBuilder_Outer_Inner() -> Inner.__safeDI_ServiceCarrier<Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget>> {
		            .init(screenBuilder: __safeDI_gadgetBuilder_Outer_Inner_Screen_Scope(), sheetBuilder: { values_screenBuilder in __safeDI_gadgetBuilder_Outer_Inner_Sheet_Scope() })
		        }
		        @inline(never) func __safeDI_gadgetBuilder_Outer_Inner_Screen_Scope() -> Inner.__safeDI_ServiceCarrier_Screen<Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget>> {
		            .init(service: { values_tag in __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: values_tag) })
		        }
		        @inline(never) func __safeDI_gadgetBuilder_Outer_Inner_Sheet_Scope() -> Inner.__safeDI_ServiceCarrier_Sheet<Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget>> {
		            .init(service: { values_tag in __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: values_tag) })
		        }
		        @inline(never) func __safeDI_outer() -> Outer {
		            _ = Outer.__safeDI_Outer_4F6E54C67EC95FE8.self // If this line does not compile, compile the code SafeDI generates for module Session into Session: under Bazel, add Session’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder_Outer())
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(outer: outer)
		    }
		}

		extension Top {
		    public enum __safeDI_Top_CBF29CE484222325 {}
		}
		"""])
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Session)
		import Session
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_top() -> Top {
		            _ = Top.__safeDI_Top_CBF29CE484222325.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Top()
		        }
		        let top: Top = __safeDI_top()
		        self.init(top: top)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, equalThoseOf: Self.oneModule(modules), probe: Self.probe(builders: ["screenBuilder", "sheetBuilder"]))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_seamTakesOptionalParameterForLabelItsFillReads_whenNoRouteToPlaceBindsLabel() async throws {
		let modules = Self.modules(routes: [.bindingNothing, .atRoot], read: .onlyIfAvailable)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Session)
		import Session
		#endif

		extension Top {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_tag: @autoclosure @escaping () -> Tag?) {
		        let tag = LazilyInstantiated<Tag?>(__safeDI_tag)
		        @inline(never) func __safeDI_outer() -> Outer {
		            _ = Outer.__safeDI_Outer_3DB6D1007C15B7D4.self // If this line does not compile, compile the code SafeDI generates for module Session into Session: under Bazel, add Session’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) func __safeDI_gadgetBuilder_Outer() -> Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
		                .init(inner_serviceBuilder: { _ in __safeDI_gadgetBuilder_Outer_Inner() })
		            }
		            @inline(never) func __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope() -> Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget> {
		                .init(gadget: { _ in
		                    let gadget: any Gadget = GadgetImpl(tag: tag.instance)
		                    return gadget
		                })
		            }
		            @inline(never) func __safeDI_gadgetBuilder_Outer_Inner() -> Inner.__safeDI_ServiceCarrier<Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget>> {
		                .init(panel: __safeDI_gadgetBuilder_Outer_Inner_Panel_Scope(), service: { values_panel in __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope() })
		            }
		            @inline(never) func __safeDI_gadgetBuilder_Outer_Inner_Panel_Scope() -> Inner.__safeDI_ServiceCarrier_Panel<Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget>> {
		                .init(service: { __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope() })
		            }
		            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder_Outer())
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(outer: outer)
		    }
		}

		extension Top {
		    public enum __safeDI_Top_D4F03FC0589CDA5F {}
		}
		"""])
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Session)
		import Session
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_top() -> Top {
		            _ = Top.__safeDI_Top_D4F03FC0589CDA5F.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Top(__safeDI_tag: nil)
		        }
		        let top: Top = __safeDI_top()
		        self.init(top: top)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, equalThoseOf: Self.oneModule(modules), probe: Self.probe(builders: []))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_seamTakesRequiredParameterForLabelItsFillReads_whenSomeRouteToPlaceBindsLabelFillRequires() async throws {
		let modules = Self.modules(routes: [.bindingLabel, .atRoot], read: .required, rootDeclaresTag: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Session)
		import Session
		#endif

		extension Top {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_tag: @autoclosure @escaping () -> Tag) {
		        let tag = LazilyInstantiated<Tag>(__safeDI_tag)
		        @inline(never) func __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: Tag) -> Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget> {
		            .init(gadget: { _ in
		                let gadget: any Gadget = GadgetImpl(tag: tag)
		                return gadget
		            })
		        }
		        @inline(never) func __safeDI_gadgetBuilder_Outer_Inner(tag: Tag) -> Inner.__safeDI_ServiceCarrier<Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget>> {
		            .init(screenBuilder: __safeDI_gadgetBuilder_Outer_Inner_Screen_Scope(), service: { values_screenBuilder in __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: tag) })
		        }
		        @inline(never) func __safeDI_gadgetBuilder_Outer_Inner_Screen_Scope() -> Inner.__safeDI_ServiceCarrier_Screen<Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget>> {
		            .init(service: { values_tag in __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: values_tag) })
		        }
		        @inline(never) func __safeDI_outer() -> Outer {
		            _ = Outer.__safeDI_Outer_3331E0C491C0ACF8.self // If this line does not compile, compile the code SafeDI generates for module Session into Session: under Bazel, add Session’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) func __safeDI_gadgetBuilder_Outer() -> Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
		                .init(inner_serviceBuilder: { _ in __safeDI_gadgetBuilder_Outer_Inner(tag: tag.instance) })
		            }
		            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder_Outer())
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(outer: outer)
		    }
		}

		extension Top {
		    public enum __safeDI_Top_304746C4E4869842 {}
		}
		"""])
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Session)
		import Session
		#endif

		extension Root {
		    public convenience init() {
		        let tag = Tag()
		        func __safeDI_top() -> Top {
		            _ = Top.__safeDI_Top_304746C4E4869842.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Top(__safeDI_tag: tag)
		        }
		        let top: Top = __safeDI_top()
		        self.init(tag: tag, top: top)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, equalThoseOf: Self.oneModule(modules), probe: Self.probe(builders: ["screenBuilder"]))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_seamWrapsItsOwnValueForFill_whenSomeRouteToPlaceBindsLabelLazilyAndSeamReceivesLabel() async throws {
		let modules = Self.modules(routes: [.bindingLabelLazily, .atRoot], read: .onlyIfAvailable, topReceive: .required, rootDeclaresTag: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Session)
		import Session
		#endif

		extension Top {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_tag tag: Tag) {
		        @inline(never) func __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: LazilyInstantiated<Tag>?) -> Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget> {
		            .init(gadget: { _ in
		                let gadget: any Gadget = GadgetImpl(tag: tag?.instance)
		                return gadget
		            })
		        }
		        @inline(never) func __safeDI_gadgetBuilder_Outer_Inner(tag: LazilyInstantiated<Tag>?) -> Inner.__safeDI_ServiceCarrier<Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget>> {
		            .init(shelf: __safeDI_gadgetBuilder_Outer_Inner_Shelf_Scope(), service: { values_shelf in __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: tag) })
		        }
		        @inline(never) func __safeDI_gadgetBuilder_Outer_Inner_Shelf_Scope() -> Inner.__safeDI_ServiceCarrier_Shelf<Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget>> {
		            .init(service: { values_tag in __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: values_tag) })
		        }
		        @inline(never) func __safeDI_outer() -> Outer {
		            _ = Outer.__safeDI_Outer_C3356B73C9B7E430.self // If this line does not compile, compile the code SafeDI generates for module Session into Session: under Bazel, add Session’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) func __safeDI_gadgetBuilder_Outer() -> Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
		                .init(inner_serviceBuilder: { _ in __safeDI_gadgetBuilder_Outer_Inner(tag: LazilyInstantiated<Tag>({ tag })) })
		            }
		            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder_Outer())
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(tag: tag, outer: outer)
		    }
		}

		extension Top {
		    public enum __safeDI_Top_23294608B231EF9A {}
		}
		"""])
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Session)
		import Session
		#endif

		extension Root {
		    public convenience init() {
		        let tag = Tag()
		        func __safeDI_top() -> Top {
		            _ = Top.__safeDI_Top_23294608B231EF9A.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Top(__safeDI_tag: tag)
		        }
		        let top: Top = __safeDI_top()
		        self.init(tag: tag, top: top)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, equalThoseOf: Self.oneModule(modules), probe: Self.probe(builders: []))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_seamWrapsItsOwnOptionalValueForFill_whenSomeRouteToPlaceBindsLabelLazilyAndSeamReceivesLabelOnlyIfAvailable() async throws {
		let modules = Self.modules(routes: [.bindingLabelLazily, .atRoot], read: .onlyIfAvailable, topReceive: .onlyIfAvailable, rootDeclaresTag: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Session)
		import Session
		#endif

		extension Top {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_tag tag: Tag?) {
		        @inline(never) func __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: LazilyInstantiated<Tag>?) -> Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget> {
		            .init(gadget: { _ in
		                let gadget: any Gadget = GadgetImpl(tag: tag?.instance)
		                return gadget
		            })
		        }
		        @inline(never) func __safeDI_gadgetBuilder_Outer_Inner(tag: LazilyInstantiated<Tag>?) -> Inner.__safeDI_ServiceCarrier<Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget>> {
		            .init(shelf: __safeDI_gadgetBuilder_Outer_Inner_Shelf_Scope(), service: { values_shelf in __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: tag) })
		        }
		        @inline(never) func __safeDI_gadgetBuilder_Outer_Inner_Shelf_Scope() -> Inner.__safeDI_ServiceCarrier_Shelf<Outer.SafeDIScope_Gadget.ServiceImpl_Scope.__safeDI_Builder<any Gadget>> {
		            .init(service: { values_tag in __safeDI_gadgetBuilder_Outer_ServiceImpl_Scope(tag: values_tag) })
		        }
		        @inline(never) func __safeDI_outer() -> Outer {
		            _ = Outer.__safeDI_Outer_C3356B73C9B7E430.self // If this line does not compile, compile the code SafeDI generates for module Session into Session: under Bazel, add Session’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            @inline(never) func __safeDI_gadgetBuilder_Outer() -> Outer.SafeDIScope_Gadget.__safeDI_Builder<any Gadget> {
		                .init(inner_serviceBuilder: { _ in __safeDI_gadgetBuilder_Outer_Inner(tag: tag.map { value in LazilyInstantiated<Tag>({ value }) }) })
		            }
		            return Outer(__safeDI_gadgetBuilder: __safeDI_gadgetBuilder_Outer())
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(tag: tag, outer: outer)
		    }
		}

		extension Top {
		    public enum __safeDI_Top_8E7FE5E7CD23C735 {}
		}
		"""])
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Session)
		import Session
		#endif

		extension Root {
		    public convenience init() {
		        let tag = Tag()
		        func __safeDI_top() -> Top {
		            _ = Top.__safeDI_Top_8E7FE5E7CD23C735.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Top(__safeDI_tag: tag)
		        }
		        let top: Top = __safeDI_top()
		        self.init(tag: tag, top: top)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, equalThoseOf: Self.oneModule(modules), probe: Self.probe(builders: []))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesEachSeamCallsFillWhatItsCallerHolds_whenFirstCallerDeclaresNoLabelItsFillReadsOnlyIfAvailable() async throws {
		// `A` and `B` each call `Screen`, whose hole `api` `LiveApi` fills. The fill reads `token` only if available, which
		// `B` declares and `A`, the first caller, does not: `A`'s `nil` comes from `Root`, through `A`, so the two calls must
		// still key apart where they reach `Screen`.
		let modules = Self.callersAnsweringApartModules(callers: ["a: A", "b: B"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_a() -> A {
		            let logger = Logger()
		            func __safeDI_screen() -> Screen {
		                _ = Screen.__safeDI_Screen_23C24A03168E7B7B.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		                    .init(api: { scope_logger in
		                        let logger = scope_logger
		                        let api: any Api = LiveApi(token: nil, logger: logger)
		                        return api
		                    })
		                }
		                return Screen(__safeDI_logger: logger, __safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		            }
		            let screen: Screen = __safeDI_screen()
		            return A(logger: logger, screen: screen)
		        }
		        let a: A = __safeDI_a()
		        func __safeDI_b() -> B {
		            let token = Token()
		            func __safeDI_screen() -> Screen {
		                _ = Screen.__safeDI_Screen_23C24A03168E7B7B.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		                    .init(api: { scope_logger in
		                        let logger = scope_logger
		                        let api: any Api = LiveApi(token: token, logger: logger)
		                        return api
		                    })
		                }
		                return Screen(__safeDI_logger: nil, __safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		            }
		            let screen: Screen = __safeDI_screen()
		            return B(token: token, screen: screen)
		        }
		        let b: B = __safeDI_b()
		        self.init(a: a, b: b)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, equalThoseOf: Self.oneModule(modules), probe: DifferentialValueProbe(name: "root", expression: "Root()"))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesEachSeamCallsFillWhatItsCallerHolds_whenFirstCallerDeclaresLabelItsFillReadsOnlyIfAvailable() async throws {
		// As above, with `B`, which declares `token`, the first caller: `A`'s fill must not name `token`, which it cannot see.
		let modules = Self.callersAnsweringApartModules(callers: ["b: B", "a: A"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_b() -> B {
		            let token = Token()
		            func __safeDI_screen() -> Screen {
		                _ = Screen.__safeDI_Screen_23C24A03168E7B7B.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		                    .init(api: { scope_logger in
		                        let logger = scope_logger
		                        let api: any Api = LiveApi(token: token, logger: logger)
		                        return api
		                    })
		                }
		                return Screen(__safeDI_logger: nil, __safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		            }
		            let screen: Screen = __safeDI_screen()
		            return B(token: token, screen: screen)
		        }
		        let b: B = __safeDI_b()
		        func __safeDI_a() -> A {
		            let logger = Logger()
		            func __safeDI_screen() -> Screen {
		                _ = Screen.__safeDI_Screen_23C24A03168E7B7B.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		                    .init(api: { scope_logger in
		                        let logger = scope_logger
		                        let api: any Api = LiveApi(token: nil, logger: logger)
		                        return api
		                    })
		                }
		                return Screen(__safeDI_logger: logger, __safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		            }
		            let screen: Screen = __safeDI_screen()
		            return A(logger: logger, screen: screen)
		        }
		        let a: A = __safeDI_a()
		        self.init(b: b, a: a)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, equalThoseOf: Self.oneModule(modules), probe: DifferentialValueProbe(name: "root", expression: "Root()"))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesEachSeamCallsFillWhatItsCallerHolds_whenFirstCallerDeclaresLazyWrapperOfLabelItsFillReadsOnlyIfAvailable() async throws {
		// As above, with `B` declaring `token` as a `LazilyInstantiated`, whose `nil` and wrapper share an optional wrapper's
		// key below a call that fills no place: the filled call keys them apart too, so `A`'s fill does not read `B`'s wrapper.
		let modules = Self.callersAnsweringApartModules(callers: ["b: B", "a: A"], bTokenType: "LazilyInstantiated<Token>")
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_token() -> Token {
		            Token()
		        }
		        func __safeDI_b() -> B {
		            let token = LazilyInstantiated<Token>(__safeDI_token)
		            func __safeDI_screen() -> Screen {
		                _ = Screen.__safeDI_Screen_23C24A03168E7B7B.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		                    .init(api: { scope_logger in
		                        let logger = scope_logger
		                        let api: any Api = LiveApi(token: token.instance, logger: logger)
		                        return api
		                    })
		                }
		                return Screen(__safeDI_logger: nil, __safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		            }
		            let screen: Screen = __safeDI_screen()
		            return B(token: token, screen: screen)
		        }
		        let b: B = __safeDI_b()
		        func __safeDI_a() -> A {
		            let logger = Logger()
		            func __safeDI_screen() -> Screen {
		                _ = Screen.__safeDI_Screen_23C24A03168E7B7B.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		                    .init(api: { scope_logger in
		                        let logger = scope_logger
		                        let api: any Api = LiveApi(token: nil, logger: logger)
		                        return api
		                    })
		                }
		                return Screen(__safeDI_logger: logger, __safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		            }
		            let screen: Screen = __safeDI_screen()
		            return A(logger: logger, screen: screen)
		        }
		        let a: A = __safeDI_a()
		        self.init(b: b, a: a)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, equalThoseOf: Self.oneModule(modules), probe: DifferentialValueProbe(name: "root", expression: "Root()"))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesCyclesValueToFill_whenFillInsideCycleReadsLabelOnlyIfAvailable() async throws {
		// `T` and `C` build each other through instantiators, and `T` builds `F`, a seam whose hole `api` `Live` fills. `Live`
		// reads `mark` only if available, which `T` receives only if available and `C` declares: `T`'s one function takes
		// `mark` as a parameter that both laps pass, so the fill reads that parameter, never a `nil` keyed apart for it.
		let modules = Self.markInCycleModules(reader: .fill)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feat)
		import Feat
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_tBuilder(mark: Mark?) -> T {
		            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
		            func __safeDI_fBuilder() -> F {
		                _ = F.__safeDI_F_78F5797BCC450B45.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_apiBuilder_F() -> F.__safeDI_ApiCarrier<any Api> {
		                    .init(api: {
		                        let api: any Api = Live(mark: mark)
		                        return api
		                    })
		                }
		                return F(__safeDI_apiBuilder: __safeDI_apiBuilder_F())
		            }
		            let fBuilder = Instantiator<F>(__safeDI_fBuilder)
		            return T(mark: mark, cBuilder: cBuilder, fBuilder: fBuilder)
		        }
		        func __safeDI_cBuilder() -> C {
		            let mark = Mark()
		            let tBuilder = Instantiator<T> {
		                __safeDI_tBuilder(mark: mark)
		            }
		            return C(mark: mark, tBuilder: tBuilder)
		        }
		        let tBuilder = Instantiator<T> {
		            __safeDI_tBuilder(mark: nil)
		        }
		        self.init(tBuilder: tBuilder)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, equalThoseOf: Self.oneModule(modules), probe: Self.cycleProbe(reader: .fill))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesCyclesLazyValueToReader_whenReaderInsideCycleReadsLabelOnlyIfAvailableBesideFilledSeam() async throws {
		// As above, with `MarkReader`, which `T` builds, reading `mark` only if available, `C` declaring it as a
		// `LazilyInstantiated`, and `Root` building `F`, whose fill reads nothing.
		let modules = Self.markInCycleModules(reader: .lazyBesideFill)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feat)
		import Feat
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_F() -> F.__safeDI_ApiCarrier<any Api> {
		            .init(api: {
		                let api: any Api = Live()
		                return api
		            })
		        }
		        func __safeDI_tBuilder(mark: LazilyInstantiated<Mark>?) -> T {
		            let reader = MarkReader(mark: mark?.instance)
		            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
		            return T(reader: reader, cBuilder: cBuilder)
		        }
		        func __safeDI_cBuilder() -> C {
		            let mark = LazilyInstantiated<Mark>(__safeDI_mark)
		            let tBuilder = Instantiator<T> {
		                __safeDI_tBuilder(mark: mark)
		            }
		            return C(mark: mark, tBuilder: tBuilder)
		        }
		        func __safeDI_mark() -> Mark {
		            Mark()
		        }
		        let tBuilder = Instantiator<T> {
		            __safeDI_tBuilder(mark: nil)
		        }
		        func __safeDI_f() -> F {
		            _ = F.__safeDI_F_78F5797BCC450B45.self // If this line does not compile, compile the code SafeDI generates for module Feat into Feat: under Bazel, add Feat’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return F(__safeDI_apiBuilder: __safeDI_apiBuilder_F())
		        }
		        let f: F = __safeDI_f()
		        self.init(tBuilder: tBuilder, f: f)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, equalThoseOf: Self.oneModule(modules), probe: Self.cycleProbe(reader: .lazyBesideFill))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesInnerPlacesValueToFill_whenFillWrittenAtTwoPlacesReadsLabelOnlyIfAvailable() async throws {
		// `S`, a seam, has two places `F0` fills: its own `p0`, and `p0` of `N0`, which `S` builds through an instantiator and
		// which declares `v1`. Beneath `F0`, seam `U`'s hole `p1` is filled by `F1`, which reads `v1` only if available:
		// `N0`'s place hands `N0`'s `v1`, and `S`'s own place, where nothing declares `v1`, hands `nil`.
		let modules = [
			ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol P0 {}
			public protocol P1 {}

			@Instantiable
			public final class V1: Instantiable {
				public init() {}
			}
			"""]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["""
			import Base
			import SafeDI

			@Instantiable(generateDependencyTree: true)
			public final class U: Instantiable {
				public init(p1: any P1) { self.p1 = p1 }
				@Instantiated public let p1: any P1
			}

			@Instantiable
			public final class N0: Instantiable {
				public init(v1: V1, p0: any P0) { self.v1 = v1; self.p0 = p0 }
				@Instantiated public let v1: V1
				@Instantiated public let p0: any P0
			}

			@Instantiable(generateDependencyTree: true)
			public final class S: Instantiable {
				public init(n0Builder: Instantiator<N0>, p0: any P0) { self.n0Builder = n0Builder; self.p0 = p0 }
				@Instantiated public let n0Builder: Instantiator<N0>
				@Instantiated public let p0: any P0
			}
			"""], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Base
			import Feature
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [P0.self])
			public final class F0: Instantiable, P0 {
				public init(u: U) { self.u = u }
				@Instantiated public let u: U
			}

			@Instantiable(fulfillingAdditionalTypes: [P1.self])
			public final class F1: Instantiable, P1 {
				public init(v1: V1?) { self.v1 = v1 }
				@Received(onlyIfAvailable: true) public let v1: V1?
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(s: S) { self.s = s }
				@Instantiated public let s: S
			}
			"""], dependencies: ["Base", "Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Base)
		import Base
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_p0Builder_S_N0_Scope_p0(_ scope_v1: V1) -> any P0 {
		            let v1 = scope_v1
		            func __safeDI_p0() -> F0 {
		                func __safeDI_u() -> U {
		                    _ = U.__safeDI_U_A873350CA714BC64.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                    func __safeDI_p1Builder_U() -> U.__safeDI_P1Carrier<any P1> {
		                        .init(p1: {
		                            let p1: any P1 = F1(v1: v1)
		                            return p1
		                        })
		                    }
		                    return U(__safeDI_p1Builder: __safeDI_p1Builder_U())
		                }
		                let u: U = __safeDI_u()
		                return F0(u: u)
		            }
		            let p0: any P0 = __safeDI_p0()
		            return p0
		        }
		        func __safeDI_p0Builder_S_N0_Scope() -> S.__safeDI_P0Carrier_N0<any P0> {
		            .init(p0: { scope_v1 in __safeDI_p0Builder_S_N0_Scope_p0(scope_v1) })
		        }
		        func __safeDI_s() -> S {
		            _ = S.__safeDI_S_89407EA5B6450272.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_p0Builder_S_p0(_ scope_n0Builder: Instantiator<N0>) -> any P0 {
		                func __safeDI_p0() -> F0 {
		                    func __safeDI_u() -> U {
		                        _ = U.__safeDI_U_A873350CA714BC64.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                        func __safeDI_p1Builder_U() -> U.__safeDI_P1Carrier<any P1> {
		                            .init(p1: {
		                                let p1: any P1 = F1(v1: nil)
		                                return p1
		                            })
		                        }
		                        return U(__safeDI_p1Builder: __safeDI_p1Builder_U())
		                    }
		                    let u: U = __safeDI_u()
		                    return F0(u: u)
		                }
		                let p0: any P0 = __safeDI_p0()
		                return p0
		            }
		            func __safeDI_p0Builder_S() -> S.__safeDI_P0Carrier<any P0> {
		                .init(n0Builder: __safeDI_p0Builder_S_N0_Scope(), p0: { scope_n0Builder in __safeDI_p0Builder_S_p0(scope_n0Builder) })
		            }
		            return S(__safeDI_p0Builder: __safeDI_p0Builder_S())
		        }
		        let s: S = __safeDI_s()
		        self.init(s: s)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, equalThoseOf: Self.oneModule(modules), probe: DifferentialValueProbe(name: "root beside what its builder builds", expression: "{ () -> Any in\n\tlet root = Root()\n\treturn (root, root.s.n0Builder.instantiate())\n}()"))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func filledCall_handsNilOnRouteFromSeamLevel_whenCallerReceivesLabelOnlyIfAvailableAndNothingProvidesIt() async throws {
		// `S`, a seam, reaches `N2`'s place `p1` on two routes: beneath `N1`, which builds `v0`, and as its own `n2`. `F1`,
		// which fills the place, reads `v0` only if available, so the fill takes it as a parameter. `B`, which builds `S`,
		// receives `v0` only if available and nothing above provides it, so `B` binds no `v0`: the route from `S`'s own
		// level hands `nil`.
		let modules = Self.unanswerableReceiveModules(rootBuildsV0: false)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Base)
		import Base
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_p1Builder_S_N1_Scope() -> S.__safeDI_P1Carrier_N1<any P1> {
		            .init(n2: { values_v0 in __safeDI_p1Builder_S_N2_Scope(v0: values_v0) })
		        }
		        func __safeDI_p1Builder_S_N2_Scope(v0: V0?) -> S.__safeDI_P1Carrier_N2<any P1> {
		            .init(p1: {
		                let p1: any P1 = F1(v0: v0)
		                return p1
		            })
		        }
		        func __safeDI_b() -> B {
		            func __safeDI_s() -> S {
		                _ = S.__safeDI_S_4A3714CC013E322B.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_p1Builder_S() -> S.__safeDI_P1Carrier<any P1> {
		                    .init(n1: __safeDI_p1Builder_S_N1_Scope(), n2: { values_n1 in __safeDI_p1Builder_S_N2_Scope(v0: nil) })
		                }
		                return S(__safeDI_p1Builder: __safeDI_p1Builder_S())
		            }
		            let s: S = __safeDI_s()
		            return B(v0: nil, s: s)
		        }
		        let b: B = __safeDI_b()
		        self.init(b: b)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, equalThoseOf: Self.oneModule(modules), probe: DifferentialValueProbe("Root()"))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func filledCall_handsCallersValueOnRouteFromSeamLevel_whenCallerReceivesLabelOnlyIfAvailableAndRootProvidesIt() async throws {
		// As above, with `Root` building `v0`, which `B` receives: the route from `S`'s own level hands `B`'s `v0`.
		let modules = Self.unanswerableReceiveModules(rootBuildsV0: true)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Base)
		import Base
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_p1Builder_S_N1_Scope() -> S.__safeDI_P1Carrier_N1<any P1> {
		            .init(n2: { values_v0 in __safeDI_p1Builder_S_N2_Scope(v0: values_v0) })
		        }
		        func __safeDI_p1Builder_S_N2_Scope(v0: V0?) -> S.__safeDI_P1Carrier_N2<any P1> {
		            .init(p1: {
		                let p1: any P1 = F1(v0: v0)
		                return p1
		            })
		        }
		        let v0 = V0()
		        func __safeDI_b() -> B {
		            func __safeDI_s() -> S {
		                _ = S.__safeDI_S_4A3714CC013E322B.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_p1Builder_S() -> S.__safeDI_P1Carrier<any P1> {
		                    .init(n1: __safeDI_p1Builder_S_N1_Scope(), n2: { values_n1 in __safeDI_p1Builder_S_N2_Scope(v0: v0) })
		                }
		                return S(__safeDI_p1Builder: __safeDI_p1Builder_S())
		            }
		            let s: S = __safeDI_s()
		            return B(v0: v0, s: s)
		        }
		        let b: B = __safeDI_b()
		        self.init(v0: v0, b: b)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, equalThoseOf: Self.oneModule(modules), probe: DifferentialValueProbe("Root()"))
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A route of `Inner`'s tree to a place of `service`.
	private enum Route {
		/// Beneath `Screen`, which `Inner` builds through an instantiator and which is forwarded `tag`.
		case bindingLabel
		/// Beneath `Sheet`, which `Inner` builds through an instantiator and which is forwarded `tag` too.
		case bindingLabelBesideFirst
		/// Beneath `Panel`, which `Inner` builds and which declares nothing but the place.
		case bindingNothing
		/// Beneath `Shelf`, which `Inner` builds and which instantiates `tag` as a `LazilyInstantiated`.
		case bindingLabelLazily
		/// `Inner`'s own property.
		case atRoot
	}

	/// How the type that fills the place reads `tag`.
	private enum Read {
		case onlyIfAvailable
		case required
	}

	/// How `Top` receives `tag` itself.
	private enum TopReceive {
		case nothing
		case required
		case onlyIfAvailable
	}

	/// `Core`, which declares `Inner` with a place of `service` on each of `routes`; `Session`, whose seam `Outer` calls
	/// `Inner`; `Feature`, whose seam `Top` calls `Outer` and declares `ServiceImpl`, which fills the place and reads `tag`
	/// as `read` says, and which receives `tag` itself as `topReceive` says; and `App`, whose root builds `Top`, beside a
	/// `tag` of its own where `rootDeclaresTag`.
	private static func modules(routes: [Route], read: Read, topReceive: TopReceive = .nothing, rootDeclaresTag: Bool = false) -> [ModuleFixture] {
		var holders = [String]()
		var innerParameters = [String]()
		var innerAssignments = [String]()
		var innerProperties = [String]()
		func addProperty(_ label: String, _ type: String) {
			innerParameters.append("\(label): \(type)")
			innerAssignments.append("self.\(label) = \(label)")
			innerProperties.append("@Instantiated public let \(label): \(type)")
		}
		func forwardedHolder(_ name: String) -> String {
			"""
			@Instantiable
			public final class \(name): Instantiable {
				public init(tag: Tag, service: any Service) { self.tag = tag; self.service = service }
				@Forwarded public let tag: Tag
				@Instantiated public let service: any Service
			}
			"""
		}
		for route in routes {
			switch route {
			case .bindingLabel:
				holders.append(forwardedHolder("Screen"))
				addProperty("screenBuilder", "Instantiator<Screen>")
			case .bindingLabelBesideFirst:
				holders.append(forwardedHolder("Sheet"))
				addProperty("sheetBuilder", "Instantiator<Sheet>")
			case .bindingNothing:
				holders.append("""
				@Instantiable
				public final class Panel: Instantiable {
					public init(service: any Service) { self.service = service }
					@Instantiated public let service: any Service
				}
				""")
				addProperty("panel", "Panel")
			case .bindingLabelLazily:
				holders.append("""
				@Instantiable
				public final class Shelf: Instantiable {
					public init(tag: LazilyInstantiated<Tag>, service: any Service) { self.tag = tag; self.service = service }
					@Instantiated public let tag: LazilyInstantiated<Tag>
					@Instantiated public let service: any Service
				}
				""")
				addProperty("shelf", "Shelf")
			case .atRoot:
				addProperty("service", "any Service")
			}
		}
		let (tagType, tagAttribute) = switch read {
		case .onlyIfAvailable: ("Tag?", "@Received(onlyIfAvailable: true)")
		case .required: ("Tag", "@Received")
		}
		let (topParameters, topAssignments, topProperties) = switch topReceive {
		case .nothing: ("outer: Outer", "self.outer = outer", "@Instantiated public let outer: Outer")
		case .required: ("tag: Tag, outer: Outer", "self.tag = tag; self.outer = outer", "@Received public let tag: Tag\n\t@Instantiated public let outer: Outer")
		case .onlyIfAvailable: ("tag: Tag?, outer: Outer", "self.tag = tag; self.outer = outer", "@Received(onlyIfAvailable: true) public let tag: Tag?\n\t@Instantiated public let outer: Outer")
		}
		let (rootParameters, rootAssignments, rootProperties) = rootDeclaresTag
			? ("tag: Tag, top: Top", "self.tag = tag; self.top = top", "@Instantiated public let tag: Tag\n\t@Instantiated public let top: Top")
			: ("top: Top", "self.top = top", "@Instantiated public let top: Top")
		return [
			ModuleFixture(name: "Core", packageName: "Min", swiftFileContent: ["""
			import SafeDI

			public protocol Service {}

			@Instantiable
			public final class Tag: Instantiable {
				public init() {}
			}

			\(holders.joined(separator: "\n\n"))

			@Instantiable(generateDependencyTree: true)
			public final class Inner: Instantiable {
				public init(\(innerParameters.joined(separator: ", "))) {
					\(innerAssignments.joined(separator: "\n\t\t"))
				}
				\(innerProperties.joined(separator: "\n\t"))
			}
			"""]),
			ModuleFixture(name: "Session", packageName: "Min", swiftFileContent: ["""
			import Core
			import SafeDI

			public protocol Gadget {}

			@Instantiable(fulfillingAdditionalTypes: [Service.self])
			public final class ServiceImpl: Instantiable, Service {
				public init(gadget: any Gadget) { self.gadget = gadget }
				@Instantiated public let gadget: any Gadget
			}

			@Instantiable(generateDependencyTree: true)
			public final class Outer: Instantiable {
				public init(inner: Inner) { self.inner = inner }
				@Instantiated public let inner: Inner
			}
			"""], dependencies: ["Core"]),
			ModuleFixture(name: "Feature", packageName: "Min", swiftFileContent: ["""
			import Core
			import Session
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Gadget.self])
			public final class GadgetImpl: Instantiable, Gadget {
				public init(tag: \(tagType)) { self.tag = tag }
				\(tagAttribute) public let tag: \(tagType)
			}

			@Instantiable(generateDependencyTree: true)
			public final class Top: Instantiable {
				public init(\(topParameters)) { \(topAssignments) }
				\(topProperties)
			}
			"""], dependencies: ["Core", "Session"]),
			ModuleFixture(name: "App", packageName: "Min", swiftFileContent: ["""
			import Core
			import Feature
			import SafeDI

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(\(rootParameters)) { \(rootAssignments) }
				\(rootProperties)
			}
			"""], dependencies: ["Core", "Session", "Feature"]),
		]
	}

	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillReadsRootsLazyWrapper_whenTypeBetweenReceivesItsValueOnlyIfAvailable(fillReadsWrapper: Bool) async throws {
		// `Root` builds `tag` lazily and `holder`, which receives `tag` only if available by value and calls `Panel`, whose
		// place `LiveApi` fills. `Holder` binds nothing of its own, as it reads the wrapper's instance, so the fill reads
		// `Root`'s wrapper: the wrapper where it receives it, else the wrapper's instance, as 2.4.5 does.
		let fillTag = fillReadsWrapper ? "LazilyInstantiated<Tag>?" : "Tag?"
		let modules = [
			ModuleFixture(name: "Core", packageName: "Min", swiftFileContent: ["""
			import SafeDI

			public protocol Api {}

			@Instantiable
			public final class Tag: Instantiable {
				public init() {}
			}
			"""]),
			ModuleFixture(name: "Feature", packageName: "Min", swiftFileContent: ["""
			import Core
			import SafeDI

			@Instantiable(generateDependencyTree: true)
			public final class Panel: Instantiable {
				public init(api: any Api) { self.api = api }
				@Instantiated public let api: any Api
			}
			"""], dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "Min", swiftFileContent: ["""
			import Core
			import Feature
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Api.self])
			public final class LiveApi: Api, Instantiable {
				public init(tag: \(fillTag)) { self.tag = tag }
				@Received(onlyIfAvailable: true) public let tag: \(fillTag)
			}

			@Instantiable
			public final class Holder: Instantiable {
				public init(panel: Panel, tag: Tag?) { self.panel = panel; self.tag = tag }
				@Instantiated public let panel: Panel
				@Received(onlyIfAvailable: true) public let tag: Tag?
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(tag: LazilyInstantiated<Tag>, holder: Holder) { self.tag = tag; self.holder = holder }
				@Instantiated public let tag: LazilyInstantiated<Tag>
				@Instantiated public let holder: Holder
			}
			"""], dependencies: ["Core", "Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_tag() -> Tag {
		            Tag()
		        }
		        let tag = LazilyInstantiated<Tag>(__safeDI_tag)
		        func __safeDI_holder() -> Holder {
		            func __safeDI_panel() -> Panel {
		                _ = Panel.__safeDI_Panel_E593F5AED04B9C41.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_apiBuilder_Panel() -> Panel.__safeDI_ApiCarrier<any Api> {
		                    .init(api: {
		                        let api: any Api = LiveApi(tag: \(fillReadsWrapper ? "tag" : "tag.instance"))
		                        return api
		                    })
		                }
		                return Panel(__safeDI_apiBuilder: __safeDI_apiBuilder_Panel())
		            }
		            let panel: Panel = __safeDI_panel()
		            return Holder(panel: panel, tag: tag.instance)
		        }
		        let holder: Holder = __safeDI_holder()
		        self.init(tag: tag, holder: holder)
		    }
		}
		"""])
		try await expectValues(of: output, modules: modules, equalThoseOf: Self.oneModule(modules), probe: DifferentialValueProbe(name: "root", expression: "Root()"))
	}

	/// `Screen`, a seam of `Feature` whose hole `api` `LiveApi` of `App` fills, called by `A` and `B`, which `Root` builds in
	/// the order of `callers`. `LiveApi` receives `token` and `logger` only if available: `B` declares `token`, `A` declares
	/// `logger`, and `Screen` receives `logger` only if available, so its two calls differ in both labels. `B` declares
	/// `token` as `bTokenType`.
	private static func callersAnsweringApartModules(callers: [String], bTokenType: String = "Token") -> [ModuleFixture] {
		let rootParameters = callers.joined(separator: ", ")
		let rootAssignments = callers.map { "self.\($0.prefix { $0 != ":" }) = \($0.prefix { $0 != ":" })" }.joined(separator: "; ")
		let rootProperties = callers.map { "@Instantiated public let \($0)" }.joined(separator: "\n\t")
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Api {}

			@Instantiable
			public final class Logger: Instantiable {
				public init() {}
			}

			@Instantiable
			public final class Token: Instantiable {
				public init() {}
			}

			@Instantiable(generateDependencyTree: true)
			public final class Screen: Instantiable {
				public init(logger: Logger?, api: any Api) {
					self.logger = logger
					self.api = api
				}

				@Received(onlyIfAvailable: true) public let logger: Logger?
				@Instantiated public let api: any Api
			}
			"""]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Feature
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Api.self])
			public final class LiveApi: Instantiable, Api {
				public init(token: Token?, logger: Logger?) {
					self.token = token
					self.logger = logger
				}

				@Received(onlyIfAvailable: true) public let token: Token?
				@Received(onlyIfAvailable: true) public let logger: Logger?
			}

			@Instantiable
			public final class A: Instantiable {
				public init(logger: Logger, screen: Screen) {
					self.logger = logger
					self.screen = screen
				}

				@Instantiated public let logger: Logger
				@Instantiated public let screen: Screen
			}

			@Instantiable
			public final class B: Instantiable {
				public init(token: \(bTokenType), screen: Screen) {
					self.token = token
					self.screen = screen
				}

				@Instantiated public let token: \(bTokenType)
				@Instantiated public let screen: Screen
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(\(rootParameters)) { \(rootAssignments) }
				\(rootProperties)
			}
			"""], dependencies: ["Feature"]),
		]
	}

	/// The type inside the cycle of `markInCycleModules(reader:)` that reads `mark` only if available.
	private enum MarkReader {
		/// `Live`, which fills `F`'s hole `api`, where `T` builds `F` and `C` declares `mark`.
		case fill
		/// `MarkReader`, which `T` builds, where `C` declares `mark` as a `LazilyInstantiated` and `Root` builds `F`, whose
		/// fill `Live` reads nothing.
		case lazyBesideFill
	}

	/// `Feat`, which declares `Mark` and `F`, a seam with a hole `api`; and `App`, whose `Live` fills it, and whose `T` and
	/// `C` build each other through instantiators, beneath `Root`, which builds `T` through an instantiator. `reader` says
	/// which type reads `mark` only if available.
	private static func markInCycleModules(reader: MarkReader) -> [ModuleFixture] {
		let (featReader, live, t, c, root) = switch reader {
		case .fill:
			(
				"",
				"""
				public init(mark: Mark?) { self.mark = mark }
					@Received(onlyIfAvailable: true) public let mark: Mark?
				""",
				"""
				public init(mark: Mark?, cBuilder: Instantiator<C>, fBuilder: Instantiator<F>) { self.mark = mark; self.cBuilder = cBuilder; self.fBuilder = fBuilder }
					@Received(onlyIfAvailable: true) public let mark: Mark?
					@Instantiated public let cBuilder: Instantiator<C>
					@Instantiated public let fBuilder: Instantiator<F>
				""",
				"""
				public init(mark: Mark, tBuilder: Instantiator<T>) { self.mark = mark; self.tBuilder = tBuilder }
					@Instantiated public let mark: Mark
					@Instantiated public let tBuilder: Instantiator<T>
				""",
				"""
				public init(tBuilder: Instantiator<T>) { self.tBuilder = tBuilder }
					@Instantiated public let tBuilder: Instantiator<T>
				""",
			)
		case .lazyBesideFill:
			(
				"""

				@Instantiable
				public final class MarkReader: Instantiable {
					public init(mark: Mark?) { self.mark = mark }
					@Received(onlyIfAvailable: true) public let mark: Mark?
				}
				""",
				"public init() {}",
				"""
				public init(reader: MarkReader, cBuilder: Instantiator<C>) { self.reader = reader; self.cBuilder = cBuilder }
					@Instantiated public let reader: MarkReader
					@Instantiated public let cBuilder: Instantiator<C>
				""",
				"""
				public init(mark: LazilyInstantiated<Mark>, tBuilder: Instantiator<T>) { self.mark = mark; self.tBuilder = tBuilder }
					@Instantiated public let mark: LazilyInstantiated<Mark>
					@Instantiated public let tBuilder: Instantiator<T>
				""",
				"""
				public init(tBuilder: Instantiator<T>, f: F) { self.tBuilder = tBuilder; self.f = f }
					@Instantiated public let tBuilder: Instantiator<T>
					@Instantiated public let f: F
				""",
			)
		}
		return [
			ModuleFixture(name: "Feat", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol Api {}

			@Instantiable
			public final class Mark: Instantiable {
				public init() {}
			}
			\(featReader)

			@Instantiable(generateDependencyTree: true)
			public final class F: Instantiable {
				public init(api: any Api) { self.api = api }
				@Instantiated public let api: any Api
			}
			"""]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Feat
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [Api.self])
			public final class Live: Instantiable, Api {
				\(live)
			}

			@Instantiable
			public final class T: Instantiable {
				\(t)
			}

			@Instantiable
			public final class C: Instantiable {
				\(c)
			}

			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				\(root)
			}
			"""], dependencies: ["Feat"]),
		]
	}

	/// A probe that builds `Root`, then `T` through the cycle, where `C` declares `mark`, and what that `T` builds that reads
	/// `mark` as `reader` says.
	private static func cycleProbe(reader: MarkReader) -> DifferentialValueProbe {
		let built = switch reader {
		case .fill: "t.fBuilder.instantiate(), t.cBuilder.instantiate().tBuilder.instantiate().fBuilder.instantiate()"
		case .lazyBesideFill: "t, t.cBuilder.instantiate().tBuilder.instantiate()"
		}
		return DifferentialValueProbe(name: "root beside what the cycle builds", expression: "{ () -> Any in\n\tlet root = Root()\n\tlet t = root.tBuilder.instantiate()\n\treturn (root, \(built))\n}()")
	}

	/// A probe that builds `Root`, then what each of `builders`, instantiators of `Inner`, builds when forwarded a `Tag` of
	/// its own: the comparator then sees which `Tag` the `GadgetImpl` on each route holds.
	private static func probe(builders: [String]) -> DifferentialValueProbe {
		let built = builders.map { ", root.top.outer.inner.\($0).instantiate(Tag())" }.joined()
		return DifferentialValueProbe(name: "root beside what its builders build", expression: "{ () -> Any in\n\tlet root = Root()\n\treturn (root\(built))\n}()")
	}

	/// `Base`; `Feature`, whose seam `S` reaches `N2`'s place `p1` beneath `N1`, which builds `v0`, and as its own `n2`; and
	/// `App`, where `F1` fills the place and reads `v0` only if available, `B` receives `v0` only if available and builds `S`,
	/// and `Root` builds `B`, beside a `v0` of its own where `rootBuildsV0`.
	private static func unanswerableReceiveModules(rootBuildsV0: Bool) -> [ModuleFixture] {
		let root = if rootBuildsV0 {
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(v0: V0, b: B) { self.v0 = v0; self.b = b }
				@Instantiated public let v0: V0
				@Instantiated public let b: B
			}
			"""
		} else {
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(b: B) { self.b = b }
				@Instantiated public let b: B
			}
			"""
		}
		return [
			ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: ["""
			import SafeDI

			public protocol P1 {}

			@Instantiable
			public final class V0: Instantiable {
				public init() {}
			}
			"""]),
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["""
			import Base
			import SafeDI

			@Instantiable
			public final class N2: Instantiable {
				public init(p1: any P1) { self.p1 = p1 }
				@Instantiated public let p1: any P1
				public static func mock(p1: any P1) -> N2 { N2(p1: p1) }
			}

			@Instantiable
			public final class N1: Instantiable {
				public init(n2: N2, v0: V0) { self.n2 = n2; self.v0 = v0 }
				@Instantiated public let n2: N2
				@Instantiated public let v0: V0
			}

			@Instantiable(generateDependencyTree: true)
			public final class S: Instantiable {
				public init(n1: N1, n2: N2) { self.n1 = n1; self.n2 = n2 }
				@Instantiated public let n1: N1
				@Instantiated public let n2: N2
			}
			"""], dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["""
			import Base
			import Feature
			import SafeDI

			@Instantiable(fulfillingAdditionalTypes: [P1.self])
			public final class F1: Instantiable, P1 {
				public init(v0: V0?) { self.v0 = v0 }
				@Received(onlyIfAvailable: true) public let v0: V0?
			}

			@Instantiable
			public final class B: Instantiable {
				public init(v0: V0?, s: S) { self.v0 = v0; self.s = s }
				@Received(onlyIfAvailable: true) public let v0: V0?
				@Instantiated public let s: S
			}

			""" + root], dependencies: ["Base", "Feature"]),
		]
	}

	/// Every declaration of `modules` in one module, which builds every seam's tree inline.
	private static func oneModule(_ modules: [ModuleFixture]) -> [ModuleFixture] {
		let declarations = modules.map { module in
			module.swiftFileContent.joined(separator: "\n\n").components(separatedBy: "\n").filter { !$0.hasPrefix("import ") }.joined(separator: "\n")
		}
		return [ModuleFixture(name: "App", packageName: "Min", swiftFileContent: ["import SafeDI\n" + declarations.joined(separator: "\n")])]
	}

	/// Expects the values `output`, the run of `modules`, builds for `probe` to equal those `knownRightModules` build.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectValues(of output: MultiModuleTestOutput, modules: [ModuleFixture], equalThoseOf knownRightModules: [ModuleFixture], probe: DifferentialValueProbe, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		guard compileVerificationIsEnabled else { return }
		let knownRightOutput = try await executeSafeDIToolMultiModuleTest(modules: knownRightModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: knownRightOutput, modules: knownRightModules),
			probes: [probe],
			filesToDelete: &filesToDelete,
			sourceLocation: sourceLocation,
		)
	}
}
