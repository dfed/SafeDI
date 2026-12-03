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

/// The approved differences the check of node records rewrites before it reports a root as differing
/// (`ApprovedDifferences`). No records write the optional channel under rule A yet, so the records' side of each case
/// here is written by hand, as rule A states it, and the tree's side is what the tool generates for the fixture.
struct ApprovedDifferencesTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests – entry 13, the optional channel

	@Test
	mutating func rewrite_writesTheTreesText_whenNilIsPassedBesideOneWrapper() async throws {
		let treeText = try await treeText(of: Self.wrapperAndNilFixture)
		let nodeRecordsText = Self.generatedFilePreamble + Self.wrapperAndNilUnderRuleA
		#expect(nodeRecordsText != treeText)
		// The call that passes `nil` moves to the wrapper's function, whose parameter becomes optional, and the function of
		// the declared form, which nothing calls any more, is removed.
		#expect(OptionalChannelRewrite.rewritten(nodeRecordsText, treeText: treeText) == treeText)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: nodeRecordsText, treeText: treeText)?.entries == [13])
	}

	@Test
	mutating func rewrite_writesTheTreesText_whenNilIsPassedBesideTwoWrappersAndValue() async throws {
		let treeText = try await treeText(of: Self.twoWrappersValueAndNilFixture)
		let nodeRecordsText = Self.generatedFilePreamble + Self.twoWrappersValueAndNilUnderRuleA
		#expect(nodeRecordsText != treeText)
		// The `nil` moves to the function of the wrapper the tree declares optional, the first place's; the function of the
		// declared form stays for the place that passes a value, declared where that place calls it.
		#expect(OptionalChannelRewrite.rewritten(nodeRecordsText, treeText: treeText) == treeText)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: nodeRecordsText, treeText: treeText)?.entries == [13])
	}

	@Test
	mutating func rewrite_returnsNil_whenNoCallPassesNilBesideWrapper() async throws {
		let treeText = try await treeText(of: Self.wrapperAndNilFixture)
		#expect(OptionalChannelRewrite.rewritten(treeText, treeText: treeText) == nil)
	}

	@Test(arguments: [
		// A read dropped, `nil` passed, another value passed, and two arguments swapped.
		["let twig = Twig(theme: theme)", "let twig = Twig()"],
		["let twig = Twig(theme: theme)", "let twig = Twig(theme: nil)"],
		["return Leaf(theme: theme, twig: twig)", "return Leaf(theme: other, twig: twig)"],
		["return Leaf(theme: theme, twig: twig)", "return Leaf(theme: twig, twig: theme)"],
	])
	mutating func rewrite_returnsNil_whenFunctionOfDeclaredFormBuildsOtherwiseThanTheWrappers(mutation: [String]) async throws {
		let treeText = try await treeText(of: Self.wrapperAndNilFixture)
		// The function of the declared form, which the rewrite removes, builds another value than the wrapper's function.
		let nodeRecordsText = (Self.generatedFilePreamble + Self.wrapperAndNilUnderRuleA).replacingOccurrences(of: mutation[0], with: mutation[1])
		#expect(nodeRecordsText != Self.generatedFilePreamble + Self.wrapperAndNilUnderRuleA)
		#expect(OptionalChannelRewrite.rewritten(nodeRecordsText, treeText: treeText) == nil)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: nodeRecordsText, treeText: treeText) == nil)
	}

	@Test
	mutating func normalized_returnsNil_whenRewrittenTextStillDiffersFromTrees() async throws {
		let treeText = try await treeText(of: Self.wrapperAndNilFixture)
		// A second difference, which no entry approves: the root's argument is another value.
		let nodeRecordsText = (Self.generatedFilePreamble + Self.wrapperAndNilUnderRuleA).replacingOccurrences(of: "self.init(first: first, third: third)", with: "self.init(first: first, third: __safeDI_third())")
		#expect(OptionalChannelRewrite.rewritten(nodeRecordsText, treeText: treeText) != nil)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: nodeRecordsText, treeText: treeText) == nil)
	}

	@Test
	func normalized_stopsAtTheTreesText_whenALaterEntryWouldRewriteItAgain() {
		let differences = [
			ApprovedDifference(entry: 1, name: "writes the tree's text", rewrite: { _, treeText in treeText }),
			ApprovedDifference(entry: 2, name: "rewrites any text", rewrite: { text, _ in text + "\n// rewritten" }),
		]
		#expect(ApprovedDifferences.normalized(nodeRecordsText: "let a = B()", treeText: "let a = A()", by: differences)?.entries == [1])
	}

	@Test
	func normalized_returnsNil_whenTextsAreEqual() {
		#expect(ApprovedDifferences.normalized(nodeRecordsText: "let a = A()", treeText: "let a = A()") == nil)
	}

	// MARK: Tests – entry 24, a filled call's root laid out by the type key

	@Test
	func rewrite_returnsNil_whenTextDeclaresNoFillsDispatcher() {
		// The same functions, nested in one text and declared at the top in the other, in a root that fills no place.
		let nested = """
		    public init() {
		        func __safeDI_outer() -> Outer {
		            func __safeDI_inner() -> Inner {
		                Inner()
		            }
		            let inner: Inner = __safeDI_inner()
		            return Outer(inner: inner)
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(outer: outer)
		    }
		"""
		let flat = """
		    public init() {
		        func __safeDI_inner() -> Inner {
		            Inner()
		        }
		        func __safeDI_outer() -> Outer {
		            let inner: Inner = __safeDI_inner()
		            return Outer(inner: inner)
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(outer: outer)
		    }
		"""
		#expect(FlattenedFunctionText(flat) == FlattenedFunctionText(nested))
		#expect(FilledCallFunctionsRewrite.rewritten(flat, treeText: nested) == nil)
	}

	@Test
	func rewrite_writesTheTreesText_whenRecordsDeclareAtTheRootsTopAFillAndDispatcherTheTreeNestsInTheCall() {
		#expect(NamesInScope.namesReadOutOfScope(in: Self.fillAndDispatcherInTheCall) == [])
		#expect(FilledCallFunctionsRewrite.rewritten(Self.fillAndDispatcherAtTheRootsTop, treeText: Self.fillAndDispatcherInTheCall) == Self.fillAndDispatcherInTheCall)
	}

	@Test
	func rewrite_returnsNil_whenRecordsFillReadsAParameterItNoLongerTakes() {
		// Erasing what each function takes, the two texts compare equal; the records' fill reads the stage its dispatcher no
		// longer hands it, which no scope around it declares, and does not compile.
		let fillDroppingItsStage = Self.fillAndDispatcherAtTheRootsTop
			.replacingOccurrences(of: "__safeDI_widgetBuilder_Inner_widget(__safeDI_inner_widgetBuilder: Stage)", with: "__safeDI_widgetBuilder_Inner_widget()")
			.replacingOccurrences(of: "__safeDI_widgetBuilder_Inner_widget(__safeDI_inner_widgetBuilder: up.widget())", with: "__safeDI_widgetBuilder_Inner_widget()")
		#expect(FlattenedFunctionText(fillDroppingItsStage) == FlattenedFunctionText(Self.fillAndDispatcherInTheCall))
		#expect(NamesInScope.namesReadOutOfScope(in: fillDroppingItsStage) == ["__safeDI_inner_widgetBuilder"])
		#expect(FilledCallFunctionsRewrite.rewritten(fillDroppingItsStage, treeText: Self.fillAndDispatcherInTheCall) == nil)
	}

	@Test
	func rewrite_returnsNil_whenRecordsHandAFunctionAnotherValueInScope() {
		// Erasing what each call hands, the two texts compare equal, and every name each function reads is in scope.
		let dispatcherHandedAnotherValue = Self.fillAndDispatcherAtTheRootsTop.replacingOccurrences(
			of: "__safeDI_widgetBuilder_Inner(up: __safeDI_gadgetBuilder_inner)",
			with: "__safeDI_widgetBuilder_Inner(up: __safeDI_gadgetBuilder)",
		)
		#expect(FlattenedFunctionText(dispatcherHandedAnotherValue) == FlattenedFunctionText(Self.fillAndDispatcherInTheCall))
		#expect(NamesInScope.namesReadOutOfScope(in: dispatcherHandedAnotherValue) == [])
		#expect(FilledCallFunctionsRewrite.rewritten(dispatcherHandedAnotherValue, treeText: Self.fillAndDispatcherInTheCall) == nil)
	}

	@Test
	func rewrite_writesTheTreesText_whenRecordsHoistAFillsFunctionHandingEachParameterItsOwnName() {
		let records = Self.fillsReaderHoisted(handing: "token: token, session: session")
		#expect(FilledCallFunctionsRewrite.rewritten(records, treeText: Self.fillsReaderNested) == Self.fillsReaderNested)
	}

	@Test(arguments: [
		// Another value in scope of the parameter's type.
		"token: backup, session: session",
		// Two parameters swapped.
		"token: session, session: token",
		// A parameter dropped.
		"token: token",
		// A parameter handed `nil`, which the tree's nested copy never reads.
		"token: nil, session: session",
		// A parameter more than the function declares.
		"token: token, session: session, backup: backup",
	])
	func rewrite_returnsNil_whenHoistedFillsFunctionIsHandedAnotherValue(arguments: String) {
		let records = Self.fillsReaderHoisted(handing: arguments)
		// Flattening empties every argument list, so it alone cannot tell the call apart from one that hands each parameter its own name.
		#expect(FlattenedFunctionText(records) == FlattenedFunctionText(Self.fillsReaderNested))
		#expect(FilledCallFunctionsRewrite.rewritten(records, treeText: Self.fillsReaderNested) == nil)
	}

	@Test
	func rewrite_writesTheTreesText_whenRecordsHoistAFunctionTakingEveryParameterTheTreesFunctionTakes() {
		let records = Self.readerTakingSessionHoisted(parameters: "token: Token, session: Token", arguments: "token: token, session: session")
		#expect(FilledCallFunctionsRewrite.rewritten(records, treeText: Self.readerTakingSessionNested) == Self.readerTakingSessionNested)
	}

	@Test
	func rewrite_returnsNil_whenRecordsHoistAFunctionDroppingAParameterTheTreesFunctionTakes() {
		// The checks lead's mutation of C1-keepsPlaceInPlainEnum-Root: the records' function stops taking `session`, and its body
		// reads the root's `session` instead of the one its call hands. Every remaining call hands each parameter its own name,
		// and the name is in scope.
		let records = Self.readerTakingSessionHoisted(parameters: "token: Token", arguments: "token: token")
		#expect(FlattenedFunctionText(records) == FlattenedFunctionText(Self.readerTakingSessionNested))
		#expect(FilledCallFunctionsRewrite.readsOnlyNamesTheTreeReads(records, treeText: Self.readerTakingSessionNested))
		#expect(FilledCallFunctionsRewrite.rewritten(records, treeText: Self.readerTakingSessionNested) == nil)
	}

	/// Fuzzer pair 1154's differing extension: a seam's own root whose records declare a rename's two functions at the top of
	/// its body where the tree nests the second in the first. It fills no place, so entry 24 leaves it, and entry 52 rewrites
	/// it. Judged with the whole generated file, entry 24 took it, because another root of the file declares a fill's
	/// dispatcher; the gate and the tests' observer judge each root's text on its own.
	@Test
	func normalized_rewritesByTheRenameEntry_whenSeamsRootHoistsARenamesFunctionsAndFillsNoPlace() {
		let tree = """
		extension AliasSeam {
		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained.
		    public convenience init(aliasToken: AliasValue?) {
		        self.init(__safeDI_aliasToken: aliasToken)
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_aliasToken: @autoclosure @escaping () -> AliasValue?) {
		        let aliasToken = LazilyInstantiated<AliasValue?>(__safeDI_aliasToken)
		        @inline(never) func __safeDI_aliasLeft() -> AliasLeft {
		            @inline(never) func __safeDI_aliasDetail() -> AliasDetail {
		                let aliasAuth: AliasValue? = aliasToken.instance // Declared as AliasDetail.aliasAuth
		                @inline(never) func __safeDI_aliasReader() -> AliasReader {
		                    let aliasAuth: (any AliasProto)? = aliasAuth // Declared as AliasReader.aliasAuth
		                    return AliasReader(aliasAuth: aliasAuth)
		                }
		                let aliasReader: AliasReader = __safeDI_aliasReader()
		                return AliasDetail(aliasAuth: aliasAuth, aliasReader: aliasReader)
		            }
		            let aliasDetail: AliasDetail = __safeDI_aliasDetail()
		            return AliasLeft(aliasDetail: aliasDetail)
		        }
		        let aliasLeft: AliasLeft = __safeDI_aliasLeft()
		        self.init(aliasLeft: aliasLeft)
		    }
		}

		extension AliasSeam {
		    public enum __safeDI_AliasSeam_877E4A82A6EAE7D8 {}
		}
		"""
		let records = """
		extension AliasSeam {
		    /// For code you write: each argument is evaluated at the call, and nothing of the calling code is retained.
		    public convenience init(aliasToken: AliasValue?) {
		        self.init(__safeDI_aliasToken: aliasToken)
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// From code you write, call the initializer above instead.
		    public convenience init(__safeDI_aliasToken: @autoclosure @escaping () -> AliasValue?) {
		        let aliasToken = LazilyInstantiated<AliasValue?>(__safeDI_aliasToken)
		        @inline(never) func __safeDI_aliasDetail() -> AliasDetail {
		            let aliasAuth: AliasValue? = aliasToken.instance // Declared as AliasDetail.aliasAuth
		            let aliasReader: AliasReader = __safeDI_aliasReader(aliasAuth: aliasAuth)
		            return AliasDetail(aliasAuth: aliasAuth, aliasReader: aliasReader)
		        }
		        @inline(never) func __safeDI_aliasReader(aliasAuth: AliasValue?) -> AliasReader {
		            let aliasAuth: (any AliasProto)? = aliasAuth // Declared as AliasReader.aliasAuth
		            return AliasReader(aliasAuth: aliasAuth)
		        }
		        @inline(never) func __safeDI_aliasLeft() -> AliasLeft {
		            let aliasDetail: AliasDetail = __safeDI_aliasDetail()
		            return AliasLeft(aliasDetail: aliasDetail)
		        }
		        let aliasLeft: AliasLeft = __safeDI_aliasLeft()
		        self.init(aliasLeft: aliasLeft)
		    }
		}

		extension AliasSeam {
		    public enum __safeDI_AliasSeam_877E4A82A6EAE7D8 {}
		}
		"""
		#expect(FilledCallFunctionsRewrite.rewritten(records, treeText: tree) == nil)
		let normalized = ApprovedDifferences.normalized(nodeRecordsText: records, treeText: tree)
		#expect(normalized?.text == tree)
		#expect(normalized?.entries == [52])
	}

	/// A root that fills a seam's hole as the tree lays it out: the fill's function nests the reader's function, which
	/// captures `token` and `session`.
	private static let fillsReaderNested = """
	    public init() {
	        let token: Token = Token()
	        let backup: Token = Token()
	        let session: Token = Token()
	        func __safeDI_fillReader() -> Seam.__safeDI_ReaderCarrier<Reader> {
	            func __safeDI_reader() -> Reader {
	                Reader(token: token, session: session)
	            }
	            let reader: Reader = __safeDI_reader()
	            return .init(reader: reader)
	        }
	        self.init(seam: Seam(reader: __safeDI_fillReader()))
	    }
	"""

	/// The root of `fillsReaderNested` as node records lay it out: the reader's function declared at the top of the root's
	/// body, taking what the tree's copy captures, called with `arguments`.
	private static func fillsReaderHoisted(handing arguments: String) -> String {
		"""
		    public init() {
		        let token: Token = Token()
		        let backup: Token = Token()
		        let session: Token = Token()
		        func __safeDI_reader(token: Token, session: Token) -> Reader {
		            Reader(token: token, session: session)
		        }
		        func __safeDI_fillReader() -> Seam.__safeDI_ReaderCarrier<Reader> {
		            let reader: Reader = __safeDI_reader(\(arguments))
		            return .init(reader: reader)
		        }
		        self.init(seam: Seam(reader: __safeDI_fillReader()))
		    }
		"""
	}

	/// A root that fills a seam's hole as the tree lays it out: the fill's function nests the reader's function, which
	/// captures `token` and takes `session` as a parameter, handed by its call.
	private static let readerTakingSessionNested = """
	    public init() {
	        let token: Token = Token()
	        let session: Token = Token()
	        func __safeDI_fillReader() -> Seam.__safeDI_ReaderCarrier<Reader> {
	            func __safeDI_reader(session: Token) -> Reader {
	                Reader(token: token, session: session)
	            }
	            let reader: Reader = __safeDI_reader(session: session)
	            return .init(reader: reader)
	        }
	        self.init(seam: Seam(reader: __safeDI_fillReader()))
	    }
	"""

	/// The root of `readerTakingSessionNested` as node records lay it out: the reader's function declared at the top of the
	/// root's body, declaring `parameters`, called with `arguments`.
	private static func readerTakingSessionHoisted(parameters: String, arguments: String) -> String {
		"""
		    public init() {
		        let token: Token = Token()
		        let session: Token = Token()
		        func __safeDI_reader(\(parameters)) -> Reader {
		            Reader(token: token, session: session)
		        }
		        func __safeDI_fillReader() -> Seam.__safeDI_ReaderCarrier<Reader> {
		            let reader: Reader = __safeDI_reader(\(arguments))
		            return .init(reader: reader)
		        }
		        self.init(seam: Seam(reader: __safeDI_fillReader()))
		    }
		"""
	}

	// MARK: Tests – entry 55, an inner builder declared apart

	@Test
	func rewrite_writesTheTreesText_whenRecordsNameTheOuterOfTwoNestedBuildersApart() {
		#expect(ShadowedBuilderRewrite.rewritten(Self.outerBuilderNamedApart, treeText: Self.innerBuilderShadowingTheOuter) == Self.innerBuilderShadowingTheOuter)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.outerBuilderNamedApart, treeText: Self.innerBuilderShadowingTheOuter)?.entries == [55])
	}

	@Test
	func rewrite_returnsNil_whenRecordsNameNoBuilderApart() {
		// The texts declare the same functions, but nothing the entry describes tells them apart.
		#expect(RenameByTypeRewrite.declaresTheTreesFunctions(Self.innerBuilderShadowingTheOuter, treeText: Self.innerBuilderShadowingTheOuter))
		#expect(ShadowedBuilderRewrite.rewritten(Self.innerBuilderShadowingTheOuter, treeText: Self.innerBuilderShadowingTheOuter) == nil)
	}

	@Test
	func rewrite_returnsNil_whenRecordsChangeTheTypeOfAParameterTheBuilderNamedApartTakes() {
		// Naming the functions for their bodies folds the forwarded `t5` into the wrapper's call, so only the declarations
		// tell the two types apart.
		let changedParameterType = Self.outerBuilderNamedApart.replacingOccurrences(of: "func __safeDI_t5Builder_(t5: T5?)", with: "func __safeDI_t5Builder_(t5: T5)")
		#expect(RenameByTypeRewrite.declaresTheTreesFunctions(changedParameterType, treeText: Self.innerBuilderShadowingTheOuter))
		#expect(ShadowedBuilderRewrite.rewritten(changedParameterType, treeText: Self.innerBuilderShadowingTheOuter) == nil)
	}

	@Test
	func rewrite_returnsNil_whenRecordsPassTheBuilderNamedApartAnotherArgument() {
		// The wrapper's closure hands the builder named apart another value than the tree's.
		let changedArgument = Self.outerBuilderNamedApart.replacingOccurrences(of: "__safeDI_t5Builder_(t5: $0)", with: "__safeDI_t5Builder_(t5: t5Builder)")
		#expect(ShadowedBuilderRewrite.rewritten(changedArgument, treeText: Self.innerBuilderShadowingTheOuter) == nil)
	}

	// MARK: Tests – entry 56, a function reused where the tree nests a fresh copy

	@Test
	func rewrite_writesTheTreesText_whenRecordsCallTheEnclosingFunctionWhereTheTreeNestsAFreshCopy() {
		// The enclosing function and the tree's fresh copy each reach themselves through `__safeDI_anyT8Builder`, so only a
		// name that starts the same for every function can name the two for their bodies.
		#expect(ReusedFunctionRewrite.rewritten(Self.reEnteredPropertyCallingTheEnclosingFunction, treeText: Self.reEnteredPropertyNestingAFreshCopy) == Self.reEnteredPropertyNestingAFreshCopy)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.reEnteredPropertyCallingTheEnclosingFunction, treeText: Self.reEnteredPropertyNestingAFreshCopy)?.entries == [56])
	}

	@Test
	func rewrite_returnsNil_whenTheTreesFreshCopyBuildsAnotherValueThanTheFunctionTheRecordsCall() {
		let copyBuildingAnotherValue = Self.reEnteredPropertyNestingAFreshCopy.replacingOccurrences(
			of: "                    return T2(anyT8Builder: anyT8Builder, service: service)",
			with: "                    return T2(anyT8Builder: anyT8Builder, service: Service())",
		)
		#expect(ReusedFunctionRewrite.leavesOutFunctionsTheTreeDeclares(Self.reEnteredPropertyCallingTheEnclosingFunction, treeText: copyBuildingAnotherValue))
		#expect(ReusedFunctionRewrite.rewritten(Self.reEnteredPropertyCallingTheEnclosingFunction, treeText: copyBuildingAnotherValue) == nil)
	}

	@Test
	func rewrite_returnsNil_whenRecordsLeaveOutNoFunctionTheTreeDeclares() {
		// The texts declare the same functions, but nothing the entry describes tells them apart.
		#expect(RenameByTypeRewrite.declaresTheTreesFunctions(Self.reEnteredPropertyNestingAFreshCopy, treeText: Self.reEnteredPropertyNestingAFreshCopy))
		#expect(ReusedFunctionRewrite.rewritten(Self.reEnteredPropertyNestingAFreshCopy, treeText: Self.reEnteredPropertyNestingAFreshCopy) == nil)
	}

	// MARK: Tests – entry 52, a rename laid out by type

	@Test
	func rewrite_writesTheTreesText_whenFunctionThatReadsRenameIsHandedTheRenamesRead() {
		#expect(RenameByTypeRewrite.rewritten(Self.renameHandedItsRead, treeText: Self.renameNestedBesideItsRead) == Self.renameNestedBesideItsRead)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.renameHandedItsRead, treeText: Self.renameNestedBesideItsRead)?.entries == [52])
	}

	@Test
	func rewrite_returnsNil_whenNoFunctionBindsARenameFromItsOwnParameter() {
		// The same functions, nested in one text and declared at the top in the other, in a root that holds no rename.
		let nested = Self.renameNestedBesideItsRead.replacingOccurrences(of: " // Declared as Reader.token", with: "")
		let flat = Self.renameHandedItsRead.replacingOccurrences(of: " // Declared as Reader.token", with: "")
		#expect(RenameByTypeRewrite.declaresTheTreesFunctions(flat, treeText: nested))
		#expect(RenameByTypeRewrite.rewritten(flat, treeText: nested) == nil)
	}

	@Test
	func normalized_returnsNil_whenRenameReadsAnotherValueThanTheTreesRename() {
		let nested = Self.renameNestedBesideItsRead.replacingOccurrences(of: "let token: (any Auth)? = token // Declared", with: "let token: (any Auth)? = nil // Declared")
		#expect(RenameByTypeRewrite.rewritten(Self.renameHandedItsRead, treeText: nested) == nil)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.renameHandedItsRead, treeText: nested) == nil)
	}

	@Test
	func rewrite_returnsNil_whenCallOfAFunctionOfARenameDropsItsArgument() {
		let dropped = Self.renameHandedItsRead.replacingOccurrences(of: "__safeDI_reader_(token: token)", with: "__safeDI_reader_()")
		#expect(dropped != Self.renameHandedItsRead)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: dropped, treeText: Self.renameNestedBesideItsRead) == nil)
	}

	@Test
	func rewrite_returnsNil_whenCallOfAFunctionOfARenameHandsAnExtraArgument() {
		let extra = Self.renameHandedItsRead.replacingOccurrences(of: "__safeDI_reader_(token: token)", with: "__safeDI_reader_(token: token, reader: reader)")
		#expect(extra != Self.renameHandedItsRead)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: extra, treeText: Self.renameNestedBesideItsRead) == nil)
	}

	@Test
	func rewrite_writesTheTreesText_whenCallOfAFunctionOfARenameHandsTheReadBesideAnotherValueOfItsType() {
		let (records, tree) = Self.renameBesideABackup(handing: "token: token")
		#expect(ApprovedDifferences.normalized(nodeRecordsText: records, treeText: tree)?.entries == [52])
	}

	@Test
	func rewrite_returnsNil_whenCallOfAFunctionOfARenameHandsAnotherValueOfItsType() {
		// The tree's copy reads `nil`, `Detail`'s `token`; the records would hand it `backup`, which is not `nil`.
		let (records, tree) = Self.renameBesideABackup(handing: "token: backup")
		#expect(ApprovedDifferences.normalized(nodeRecordsText: records, treeText: tree) == nil)
	}

	@Test
	func rewrite_returnsNil_whenCallOfAFunctionOfARenameSwapsTwoArguments() {
		let (records, tree) = Self.renameBesideABackup(handing: "token: token, backup: backup", declaring: "token: Secret?, backup: Secret?")
		#expect(ApprovedDifferences.normalized(nodeRecordsText: records, treeText: tree)?.entries == [52])
		let (swapped, _) = Self.renameBesideABackup(handing: "token: backup, backup: token", declaring: "token: Secret?, backup: Secret?")
		#expect(ApprovedDifferences.normalized(nodeRecordsText: swapped, treeText: tree) == nil)
	}

	@Test
	func rewrite_returnsNil_whenCallDropsItsArgumentWhereTheTreeDeclaresTheFunctionWithNone() {
		// The tree's nested copy declares `__safeDI_r0Builder()`, the text the dropped call spells.
		let dropped = Self.sharedFunctionHandedItsRead.replacingOccurrences(of: "Instantiator<R0> {\n                __safeDI_r0Builder(x0: x0)", with: "Instantiator<R0> {\n                __safeDI_r0Builder()")
		#expect(dropped != Self.sharedFunctionHandedItsRead)
		#expect(RenameByTypeRewrite.rewritten(dropped, treeText: Self.functionForEachPropertyNested) == nil)
	}

	@Test
	func rewrite_returnsNil_whenCallDropsItsArgumentWhereTheTreeCallsTheFunctionWithNone() {
		// The tree calls `__safeDI_m0()`, which takes nothing there.
		let dropped = Self.sharedFunctionHandedItsRead.replacingOccurrences(of: "let m0: M0 = __safeDI_m0(x0: x0)", with: "let m0: M0 = __safeDI_m0()")
		#expect(dropped != Self.sharedFunctionHandedItsRead)
		#expect(RenameByTypeRewrite.rewritten(dropped, treeText: Self.functionForEachPropertyNested) == nil)
	}

	@Test
	func rewrite_writesTheTreesText_whenBothTextsCallAFunctionOfTheirsPassingNil() {
		func addingSharedNilCall(_ text: String) -> String {
			text.replacingOccurrences(of: "        let detail: Detail = __safeDI_detail()\n", with: """
			        func __safeDI_extra(token: Secret?) -> Extra {
			            Extra(token: token)
			        }
			        let extra: Extra = __safeDI_extra(token: nil)
			        let detail: Detail = __safeDI_detail()

			""")
			.replacingOccurrences(of: "self.init(reader: reader, detail: detail)", with: "self.init(reader: reader, extra: extra, detail: detail)")
		}
		let records = addingSharedNilCall(Self.renameHandedItsRead)
		let tree = addingSharedNilCall(Self.renameNestedBesideItsRead)
		#expect(records.contains("__safeDI_extra(token: nil)") && tree.contains("__safeDI_extra(token: nil)"))
		#expect(RenameByTypeRewrite.rewritten(records, treeText: tree) == tree)
	}

	@Test
	func rewrite_returnsNil_whenFunctionOfARenameDeclaresItsParameterOfAnotherType() {
		// Flattening empties the parameter list, so only the check of declared types sees `x0` declared as `(any Q0)?`.
		let retyped = Self.sharedFunctionHandedItsRead.replacingOccurrences(of: "func __safeDI_r0Builder(x0: X0) -> R0", with: "func __safeDI_r0Builder(x0: (any Q0)?) -> R0")
		#expect(retyped != Self.sharedFunctionHandedItsRead)
		#expect(RenameByTypeRewrite.rewritten(retyped, treeText: Self.functionForEachPropertyNested) == nil)
	}

	@Test(arguments: [
		"SendableLazilyInstantiated<X0>(X0.init)",
		"SendableLazilyInstantiated<X0> {\n            X0()\n        }",
	])
	func rewrite_returnsNil_whenFunctionOfARenameDeclaresTheSendableWrapperItIsHandedPlain(construction: String) {
		// A wrapper built generic, with its arguments or with a trailing closure, is handed as its own type, whose `Sendable`
		// form the parameter keeps: the records' function would not compile made plain, which flattening does not see.
		let plainType = "LazilyInstantiated<X0>"
		let sendableType = "Sendable" + plainType
		func handingTheWrapper(_ text: String) -> String {
			text.replacingOccurrences(of: "let x0 = X0()", with: "let x0 = \(construction)")
				.replacingOccurrences(of: "let x0: any Q0 = x0 //", with: "let x0: any Q0 = x0.instance //")
		}
		func declaringEachParameter(_ type: String) -> String {
			handingTheWrapper(Self.sharedFunctionHandedItsRead)
				.replacingOccurrences(of: "func __safeDI_m0(x0: X0) -> M0", with: "func __safeDI_m0(x0: \(type)) -> M0")
				.replacingOccurrences(of: "func __safeDI_r0Builder(x0: X0) -> R0", with: "func __safeDI_r0Builder(x0: \(type)) -> R0")
		}
		let tree = handingTheWrapper(Self.functionForEachPropertyNested)
		#expect(RenameByTypeRewrite.rewritten(declaringEachParameter(sendableType), treeText: tree) == tree)
		// Each function hands the next its own parameter's type, so only the wrapper's construction tells `x0`'s type.
		let madePlain = declaringEachParameter(plainType)
		#expect(madePlain.contains("func __safeDI_m0(x0: \(plainType)) -> M0"))
		#expect(RenameByTypeRewrite.rewritten(madePlain, treeText: tree) == nil)
	}

	@Test
	func rewrite_writesTheTreesText_whenFunctionOfARenameTakesItsReadAsAnOptional() {
		func readingAnOptional(_ text: String) -> String {
			text.replacingOccurrences(of: "let x0: any Q0 = x0", with: "let x0: (any Q0)? = x0")
		}
		let records = readingAnOptional(Self.sharedFunctionHandedItsRead).replacingOccurrences(of: "func __safeDI_r0Builder(x0: X0) -> R0", with: "func __safeDI_r0Builder(x0: X0?) -> R0")
		let tree = readingAnOptional(Self.functionForEachPropertyNested)
		#expect(records.contains("func __safeDI_r0Builder(x0: X0?) -> R0"))
		#expect(RenameByTypeRewrite.rewritten(records, treeText: tree) == tree)
	}

	@Test
	func rewrite_writesTheTreesText_whenLazyWrapperAndBuilderOfARenameShareOneFunction() {
		#expect(RenameByTypeRewrite.rewritten(Self.sharedFunctionHandedItsRead, treeText: Self.functionForEachPropertyNested) == Self.functionForEachPropertyNested)
	}

	@Test
	func rewrite_returnsNil_whenSharedFunctionOfARenameReadsAnotherValueThanOneOfTheTreesFunctions() {
		let nested = Self.functionForEachPropertyNested.replacingOccurrences(of: "                return R0(x0: x0)\n            }\n            let r0 = Lazily", with: "                return R0(x0: nil)\n            }\n            let r0 = Lazily")
		#expect(nested != Self.functionForEachPropertyNested)
		#expect(RenameByTypeRewrite.rewritten(Self.sharedFunctionHandedItsRead, treeText: nested) == nil)
	}

	@Test
	func rewrite_writesTheTreesText_whenFunctionOfARenameIsHandedNilWhereTheTreeNestsACopyThatReadsNil() {
		#expect(RenameByTypeRewrite.rewritten(Self.nilHandedToFunctionOfARename, treeText: Self.nilReadNestedBesideARename) == Self.nilReadNestedBesideARename)
	}

	@Test
	func rewrite_returnsNil_whenFunctionOfARenameIsHandedNilWhereTheTreesCopyReadsTheValue() {
		let nested = Self.nilReadNestedBesideARename.replacingOccurrences(of: "= nil // Declared", with: "= x0.instance // Declared")
		#expect(RenameByTypeRewrite.rewritten(Self.nilHandedToFunctionOfARename, treeText: nested) == nil)
	}

	@Test
	func rewrite_writesTheTreesText_whenEveryCallOfASharedFunctionHandsItNilForADifferentRead() {
		// `P0`'s builder of `M1` hands the shared function `nil` for `x0`, and `P1`'s lazy `M1` hands it `nil` for `x1`: once
		// each call goes to a copy that reads `nil`, the shared function and the one only it calls have no call left, and the
		// tree declares neither.
		#expect(RenameByTypeRewrite.rewritten(Self.sharedFunctionHandedNilByEveryCall, treeText: Self.copyReadingNilNestedInEachBody) == Self.copyReadingNilNestedInEachBody)
	}

	@Test
	func rewrite_returnsNil_whenEveryCallOfASharedFunctionHandsItNilWhereTheTreesCopyReadsTheValue() {
		let nested = Self.copyReadingNilNestedInEachBody.replacingOccurrences(of: "R1(x0: nil, x1: x1)", with: "R1(x0: x0, x1: x1)")
		#expect(nested != Self.copyReadingNilNestedInEachBody)
		#expect(RenameByTypeRewrite.rewritten(Self.sharedFunctionHandedNilByEveryCall, treeText: nested) == nil)
	}

	@Test
	func rewrite_returnsNil_whenBodyCallsTheFunctionTheTreeNestsInAnotherBody() {
		// `P1`'s call hands `M0`'s function `x0`, which the tree's `M0` beneath `P1` does not read.
		let crossed = Self.nilHandedToFunctionOfARename.replacingOccurrences(of: "let m0: M0 = __safeDI_m0(x0: nil)", with: "let m0: M0 = __safeDI_m0(x0: x0)")
		#expect(crossed != Self.nilHandedToFunctionOfARename)
		#expect(RenameByTypeRewrite.rewritten(crossed, treeText: Self.nilReadNestedBesideARename) == nil)
	}

	@Test
	func rewrite_writesTheTreesText_whenFunctionsOfARenameAreSendableWhereTheTreeNestsThemInAnInlineNeverSendableFunction() {
		#expect(RenameByTypeRewrite.rewritten(Self.renameReadBySendableFunctions, treeText: Self.renameReadNestedInASendableFunction) == Self.renameReadNestedInASendableFunction)
	}

	@Test
	func rewrite_returnsNil_whenFunctionsOfARenameAreSendableWhereTheTreeNestsThemInAFunctionThatIsNot() {
		let nested = Self.renameReadNestedInASendableFunction.replacingOccurrences(of: "@inline(never) @Sendable nonisolated func __safeDI_d0Builder", with: "@inline(never) func __safeDI_d0Builder")
		#expect(nested != Self.renameReadNestedInASendableFunction)
		#expect(RenameByTypeRewrite.rewritten(Self.renameReadBySendableFunctions, treeText: nested) == nil)
	}

	// MARK: Tests – entry 58, a function the tree names apart, under its own name

	@Test
	func normalized_explainsEntry58_whenRootLevelFunctionTakesTheNameAFunctionNestedInAnotherBodyHas() {
		#expect(OwnNameRewrite.rewritten(Self.ownNameBesideANestedFunctionOfIt, treeText: Self.nameApartBesideANestedFunctionOfIt) == Self.nameApartBesideANestedFunctionOfIt)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.ownNameBesideANestedFunctionOfIt, treeText: Self.nameApartBesideANestedFunctionOfIt)?.entries == [58])
	}

	@Test
	func normalized_returnsNil_whenTreeReadsTheFunctionNamedApartWhereTheRecordsReferenceReadsTheNestedOne() {
		// Under its own name, the reference inside `T1`'s function reads the function nested there, not the root's.
		let crossed = Self.nameApartBesideANestedFunctionOfIt.replacingOccurrences(of: "Instantiator<T2>(__safeDI_t2Builder)", with: "Instantiator<T2>(__safeDI_t2Builder_)")
		#expect(crossed != Self.nameApartBesideANestedFunctionOfIt)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.ownNameBesideANestedFunctionOfIt, treeText: crossed) == nil)
	}

	// MARK: Tests – entry 28, one function for properties of one type

	@Test(arguments: [Self.shuffledLabels, Self.shuffledLabels.reversed()], [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootThatSharesOneFunction_whenTwentyPropertiesOfOneTypeAreDeclaredUnderShuffledLabels(labels: [String], rootFileIsReadFirst: Bool) async throws {
		// Files are read in path order, so the two orders of the root's file and its types' file show that the function is
		// named by the root's declaration order alone.
		let fixtureFiles = Self.twentyPropertiesFixtureFiles(labels: labels, rootFileIsReadFirst: rootFileIsReadFirst)
		// The DOT graph reads every root's tree, which then writes the code.
		let treeOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, buildDOTFileOutput: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		let rootFile = try #require(output.generatedFiles?.values.first { $0.contains("extension Root {") })
		// The records declare one function, named for the property declared first, never for the label that sorts first,
		// and every property calls it.
		#expect(rootFile.components(separatedBy: ") -> Shared {").count - 1 == 1)
		#expect(rootFile.contains("func __safeDI_\(labels[0])() -> Shared {"))
		// The tree writes a copy of the function for each property, which approved difference 28 alone tells apart.
		let treeRootFile = try #require(treeOutput.generatedFiles?.values.first { $0.contains("extension Root {") })
		#expect(ApprovedDifferences.normalized(nodeRecordsText: rootFile, treeText: treeRootFile)?.entries == [28])
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: output.generatedFiles ?? [:]),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: treeOutput.generatedFiles ?? [:]),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	mutating func rewrite_writesTheTreesText_whenPropertiesOfOneTypeShareTheFirstPropertysFunction() async throws {
		let texts = try await Self.sharedFunctionTexts(labels: Self.shuffledLabels, filesToDelete: &filesToDelete)
		#expect(texts.nodeRecords != texts.tree)
		#expect(SharedFunctionRewrite.rewritten(texts.nodeRecords, treeText: texts.tree) == texts.tree)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: texts.nodeRecords, treeText: texts.tree)?.entries == [28])
	}

	@Test
	mutating func rewrite_returnsNil_whenSharedFunctionIsNamedForALaterProperty() async throws {
		let labels = Self.shuffledLabels
		let texts = try await Self.sharedFunctionTexts(labels: labels, filesToDelete: &filesToDelete)
		// The function is named for the second property, which the first calls: a name chosen by anything but the order
		// the walk builds the properties in is no approved difference.
		let renamed = texts.nodeRecords.replacingOccurrences(of: "__safeDI_\(labels[0])(", with: "__safeDI_\(labels[1])(")
		#expect(SharedFunctionRewrite.rewritten(renamed, treeText: texts.tree) == nil)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: renamed, treeText: texts.tree) == nil)
	}

	@Test
	mutating func normalized_returnsNil_whenTreesCopiesDifferBeyondTheirNames() async throws {
		let labels = Self.shuffledLabels
		let texts = try await Self.sharedFunctionTexts(labels: labels, filesToDelete: &filesToDelete)
		// The tree's copy for the last property builds its leaf another way, so one function cannot stand for it.
		var treeLines = texts.tree.components(separatedBy: "\n")
		let lastCopy = try #require(treeLines.firstIndex(of: "        func __safeDI_\(labels[labels.count - 1])() -> Shared {"))
		let leafLine = try #require(treeLines[lastCopy...].firstIndex { $0.contains("Leaf()") })
		treeLines[leafLine] = treeLines[leafLine].replacingOccurrences(of: "Leaf()", with: "Leaf(other: ())")
		let treeText = treeLines.joined(separator: "\n")
		#expect(SharedFunctionRewrite.rewritten(texts.nodeRecords, treeText: treeText) != nil)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: texts.nodeRecords, treeText: treeText) == nil)
	}

	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesSendableFunction_whenASendableLazyWrapperAndASendableBuilderOfOneTypeShareIt(lazyWrapperIsDeclaredFirst: Bool) async throws {
		let (output, treeOutput) = try await layOutWrapperPair(first: lazyWrapperIsDeclaredFirst ? "SendableLazilyInstantiated" : "SendableInstantiator", second: lazyWrapperIsDeclaredFirst ? "SendableInstantiator" : "SendableLazilyInstantiated")
		let rootFile = try #require(output.generatedFiles?.values.first { $0.contains("extension Root {") })
		// The one function both wrappers call is `@Sendable`, as each of them needs.
		#expect(rootFile.components(separatedBy: ") -> Shared {").count - 1 == 1)
		#expect(rootFile.components(separatedBy: "@Sendable nonisolated func __safeDI_firstShared() -> Shared {").count - 1 == 1)
		// The tree writes a copy of the function for each property, which approved difference 28 alone tells apart.
		let treeRootFile = try #require(treeOutput.generatedFiles?.values.first { $0.contains("extension Root {") })
		#expect(ApprovedDifferences.normalized(nodeRecordsText: rootFile, treeText: treeRootFile)?.entries == [28])
	}

	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesAFunctionForEachWrapper_whenASendableBuilderAndABuilderOfOneTypeAreDeclared(sendableBuilderIsDeclaredFirst: Bool) async throws {
		let (output, treeOutput) = try await layOutWrapperPair(first: sendableBuilderIsDeclaredFirst ? "SendableInstantiator" : "Instantiator", second: sendableBuilderIsDeclaredFirst ? "Instantiator" : "SendableInstantiator")
		// A `@Sendable` function and one that is not differ beyond their names, so the records share neither: each wrapper
		// keeps the function its own kind needs, as the tree writes them.
		let rootFile = try #require(output.generatedFiles?.values.first { $0.contains("extension Root {") })
		#expect(rootFile.components(separatedBy: ") -> Shared {").count - 1 == 2)
		#expect(rootFile.components(separatedBy: "@Sendable nonisolated func __safeDI_").count - 1 == 1)
		#expect(output.generatedFiles == treeOutput.generatedFiles)
	}

	@Test
	func rewrite_writesTheTreesText_whenAnErasedPlaceCallsItsPlainTwinsFunction() {
		// The tree writes the erased builder's function apart from the value's; the records call the value's function
		// inside the erased wrapper, which stays the erased place's own, as 2.4.5 ships it.
		#expect(SharedFunctionRewrite.rewritten(Self.erasedPlaceCallingItsTwinsFunction, treeText: Self.erasedPlaceWithAFunctionOfItsOwn) == Self.erasedPlaceWithAFunctionOfItsOwn)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.erasedPlaceCallingItsTwinsFunction, treeText: Self.erasedPlaceWithAFunctionOfItsOwn)?.entries == [28])
	}

	@Test
	func rewrite_returnsNil_whenTheTreesErasedCopyReadsAnotherValue() {
		let copyReadingAnotherValue = Self.erasedPlaceWithAFunctionOfItsOwn.replacingOccurrences(
			of: "            func __safeDI_anyT3Builder() -> T3 {\n                T3(t0Alias: t0Alias)",
			with: "            func __safeDI_anyT3Builder() -> T3 {\n                T3(t0Alias: T0())",
		)
		#expect(copyReadingAnotherValue != Self.erasedPlaceWithAFunctionOfItsOwn)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.erasedPlaceCallingItsTwinsFunction, treeText: copyReadingAnotherValue) == nil)
	}

	@Test
	func rewrite_returnsNil_whenTheRecordsWrapTheSharedCallInAnotherType() {
		let otherWrapper = Self.erasedPlaceCallingItsTwinsFunction.replacingOccurrences(of: "AnyT3(__safeDI_t3())", with: "OtherAnyT3(__safeDI_t3())")
		#expect(otherWrapper != Self.erasedPlaceCallingItsTwinsFunction)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: otherWrapper, treeText: Self.erasedPlaceWithAFunctionOfItsOwn) == nil)
	}

	// MARK: Tests – a function another body nests one of its name beside (entry 29, retired)

	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootWithTheTreesNames_whenAnotherBodyNestsAFunctionOfItsName(nestingBodyIsDeclaredFirst: Bool) async throws {
		// The type key names each function by the body that declares it, as the tree does, so the function another body
		// nests one of its name beside keeps the tree's name, and the root needs no approved difference.
		let fixtureFiles = ["Fixture.swift": Self.nameKeptApartFixture(nestingBodyIsDeclaredFirst: nestingBodyIsDeclaredFirst)]
		// The DOT graph reads every root's tree, which then writes the code.
		let treeOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, buildDOTFileOutput: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.generatedFiles == treeOutput.generatedFiles)
	}

	// MARK: Tests – entry 24 on one function, a cycle both families open

	@Test
	func rewrite_writesTheTreesText_whenPlainAndSendableBuildersOpenOneCycle() {
		#expect(SharedCycleFunctionRewrite.rewritten(Self.sharedCycleFunctionRecordsText, treeText: Self.sharedCycleFunctionTreeText) == Self.sharedCycleFunctionTreeText)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.sharedCycleFunctionRecordsText, treeText: Self.sharedCycleFunctionTreeText)?.entries == [24])
	}

	@Test
	func rewrite_namesSendableFunctionApart_whenAnotherFunctionHasItsBindingsName() {
		// A function of the root's body already has the `@Sendable` place's name, so the tree names its function apart
		// (base corpus seed 4860).
		let besideFunction = """
		        func __safeDI_sendableBuilder() -> T4 {
		            return T4()
		        }
		        let otherBuilder = Instantiator<T4>(__safeDI_sendableBuilder)

		"""
		let nodeRecordsText = Self.sharedCycleFunctionRecordsText.replacingOccurrences(of: "        let plainBuilder = Instantiator<T3>(__safeDI_plainBuilder)\n", with: "        let plainBuilder = Instantiator<T3>(__safeDI_plainBuilder)\n" + besideFunction)
		let treeText = Self.sharedCycleFunctionTreeText
			.replacingOccurrences(of: "        let plainBuilder = Instantiator<T3>(__safeDI_plainBuilder)\n", with: "        let plainBuilder = Instantiator<T3>(__safeDI_plainBuilder)\n" + besideFunction)
			.replacingOccurrences(of: "__safeDI_sendableBuilder() -> T3", with: "__safeDI_sendableBuilder_() -> T3")
			.replacingOccurrences(of: "Instantiator<T3>(__safeDI_sendableBuilder)", with: "Instantiator<T3>(__safeDI_sendableBuilder_)")
		#expect(nodeRecordsText != Self.sharedCycleFunctionRecordsText)
		#expect(treeText.contains("SendableInstantiator<T3>(__safeDI_sendableBuilder_)"))
		#expect(SharedCycleFunctionRewrite.rewritten(nodeRecordsText, treeText: treeText) == treeText)
	}

	@Test
	func rewrite_returnsNil_whenPlainFunctionsBodyIsNotTheSendableFunctions() {
		// The plain builder's function builds `T3` with another argument, so it is not the shared function's body.
		let nodeRecordsText = Self.sharedCycleFunctionRecordsText.replacingOccurrences(of: """
		        func __safeDI_plainBuilder() -> T3 {
		            let againBuilder = Instantiator<T3>(__safeDI_againBuilder)
		            return T3(againBuilder: againBuilder)
		""", with: """
		        func __safeDI_plainBuilder() -> T3 {
		            let againBuilder = Instantiator<T3>(__safeDI_againBuilder)
		            return T3(againBuilder: againBuilder, extra: 1)
		""")
		#expect(nodeRecordsText != Self.sharedCycleFunctionRecordsText)
		#expect(SharedCycleFunctionRewrite.rewritten(nodeRecordsText, treeText: Self.sharedCycleFunctionTreeText) == nil)
	}

	@Test
	func normalized_returnsNil_whenSendablePlaceReadsAnotherBinding() {
		// A second difference, which no entry approves: the root hands its initializer another builder.
		let nodeRecordsText = Self.sharedCycleFunctionRecordsText.replacingOccurrences(of: "self.init(plainBuilder: plainBuilder, sendableBuilder: sendableBuilder)", with: "self.init(plainBuilder: plainBuilder, sendableBuilder: SendableInstantiator<T3>(__safeDI_againBuilder))")
		#expect(SharedCycleFunctionRewrite.rewritten(nodeRecordsText, treeText: Self.sharedCycleFunctionTreeText) != nil)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: nodeRecordsText, treeText: Self.sharedCycleFunctionTreeText) == nil)
	}

	// MARK: Tests – entry 42, the functions of a cycle's members side by side

	@Test
	func rewrite_nestsEachMembersFunction_whenCycleMembersFunctionsSitSideBySide() {
		#expect(NestedCycleFunctionRewrite.rewritten(Self.flattenedCycleRecordsText, treeText: Self.flattenedCycleTreeText) == Self.flattenedCycleTreeText)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.flattenedCycleRecordsText, treeText: Self.flattenedCycleTreeText)?.entries == [42])
	}

	@Test
	func rewrite_returnsNil_whenRecordsAreLongerThanTreeByMoreThanTwoLinesPerValuePassedByClosure() {
		// Two closures pass the item, so the records' text may be four lines longer than the tree's, and is.
		let treeLineCount = Self.flattenedCycleTreeText.components(separatedBy: "\n").count
		let code = NestedFunctionLines(Self.flattenedCycleRecordsText)
		#expect(code.lines.count == treeLineCount + 4)
		#expect(code.linesWithinTheTreesAndTwoPerValuePassedByClosure(treeLineCount: treeLineCount))
		#expect(!code.linesWithinTheTreesAndTwoPerValuePassedByClosure(treeLineCount: treeLineCount - 1))
	}

	@Test
	func rewrite_marksHoistedFunctionSendable_whenSendableFunctionThatDoesNotEncloseItCapturesIt() {
		#expect(NestedCycleFunctionRewrite.rewritten(Self.sendableFlattenedCycleRecordsText, treeText: Self.sendableFlattenedCycleTreeText) == Self.sendableFlattenedCycleTreeText)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.sendableFlattenedCycleRecordsText, treeText: Self.sendableFlattenedCycleTreeText)?.entries == [42])
	}

	@Test
	func normalized_returnsNil_whenHoistedFunctionIsSendableWhereNoSendableFunctionCapturesIt() {
		// No `@Sendable` function refers to the item's function, so the compiler does not require the mark.
		let nodeRecordsText = Self.flattenedCycleRecordsText.replacingOccurrences(of: "            func __safeDI_itemBuilder(item: Item) -> Item {", with: "            @Sendable nonisolated func __safeDI_itemBuilder(item: Item) -> Item {")
		#expect(nodeRecordsText != Self.flattenedCycleRecordsText)
		#expect(NestedCycleFunctionRewrite.rewritten(nodeRecordsText, treeText: Self.flattenedCycleTreeText) == nil)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: nodeRecordsText, treeText: Self.flattenedCycleTreeText) == nil)
	}

	@Test
	func normalized_returnsNil_whenSideBySideFunctionIsPassedValueOfAnotherScope() {
		// The screen's function hands the panel's another value than the item it was passed.
		let nodeRecordsText = Self.flattenedCycleRecordsText.replacingOccurrences(of: "__safeDI_panelBuilder(item: item)", with: "__safeDI_panelBuilder(item: otherItem)")
		#expect(nodeRecordsText != Self.flattenedCycleRecordsText)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: nodeRecordsText, treeText: Self.flattenedCycleTreeText) == nil)
	}

	@Test(arguments: ["__safeDI_panelBuilder", "__safeDI_itemBuilder"])
	func normalized_returnsNil_whenSideBySideFunctionDeclaresParameterOfAnotherTypeThanItCaptures(function: String) {
		// The tree's nested function captures the enclosing `item: Item`, so a records' parameter of another type is not it.
		let nodeRecordsText = Self.flattenedCycleRecordsText.replacingOccurrences(of: "func \(function)(item: Item)", with: "func \(function)(item: OtherItem)")
		#expect(nodeRecordsText != Self.flattenedCycleRecordsText)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: nodeRecordsText, treeText: Self.flattenedCycleTreeText) == nil)
	}

	@Test
	func normalized_returnsNil_whenBindingCallsSideBySideFunctionBeforeItIsDeclared() {
		// Swift rejects a statement that uses a local function declared after it.
		let binding = """
		            let screenBuilder = Instantiator<Screen> {
		                __safeDI_screenBuilder(item: $0)
		            }

		"""
		let nodeRecordsText = Self.flattenedCycleRecordsText
			.replacingOccurrences(of: binding + "            return Holder", with: "            return Holder")
			.replacingOccurrences(of: "        func __safeDI_lazyHolder() -> Holder {\n", with: "        func __safeDI_lazyHolder() -> Holder {\n" + binding)
		#expect(nodeRecordsText != Self.flattenedCycleRecordsText)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: nodeRecordsText, treeText: Self.flattenedCycleTreeText) == nil)
	}

	// MARK: Tests – entry 24 beside another `@Sendable` function

	@Test
	func rewrite_writesTheTreesText_whenPlainAndSendableBuildersOpenOneCycleBesideAnotherSendableFunction() {
		#expect(SharedCycleFunctionRewrite.rewritten(Self.sharedCycleFunctionBesideSendableReaderRecordsText, treeText: Self.sharedCycleFunctionBesideSendableReaderTreeText) == Self.sharedCycleFunctionBesideSendableReaderTreeText)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.sharedCycleFunctionBesideSendableReaderRecordsText, treeText: Self.sharedCycleFunctionBesideSendableReaderTreeText)?.entries == [24])
	}

	@Test
	func normalized_returnsNil_whenSendableFunctionBesideSharedOneBuildsAnotherValue() {
		let nodeRecordsText = Self.sharedCycleFunctionBesideSendableReaderRecordsText.replacingOccurrences(of: "return Badge(icon: icon)", with: "return Badge(icon: Icon())")
		#expect(nodeRecordsText != Self.sharedCycleFunctionBesideSendableReaderRecordsText)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: nodeRecordsText, treeText: Self.sharedCycleFunctionBesideSendableReaderTreeText) == nil)
	}

	// MARK: Tests – entry 69, the two initializers build the same constructions, instances and order, event by event

	@Test
	func normalized_provesEntry69_whenRecordsWriteOneFunctionForVariantTheTreeCopiesPerPath() {
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.reenteredVariantRecords, treeText: Self.reenteredVariantTree)?.entries == [69])
	}

	@Test(arguments: [
		// Middle's builder hands `nil` where the tree hands Middle's `tag`: another argument.
		(
			"            let officeBuilder = Instantiator<Office> {\n                __safeDI_office(tag: tag, logger: logger)\n            }\n            let relayBuilder",
			"            let officeBuilder = Instantiator<Office> {\n                __safeDI_office(tag: nil, logger: logger)\n            }\n            let relayBuilder",
		),
		// Office makes its screen builder before its owner builder: another creation order.
		(
			"            let ownerBuilder = Instantiator<Owner> {\n                __safeDI_ownerBuilder(tag: tag, logger: logger)\n            }\n            let screenBuilder = Instantiator<Screen> {\n                __safeDI_screenBuilder(tag: $0, logger: logger)\n            }",
			"            let screenBuilder = Instantiator<Screen> {\n                __safeDI_screenBuilder(tag: $0, logger: logger)\n            }\n            let ownerBuilder = Instantiator<Owner> {\n                __safeDI_ownerBuilder(tag: tag, logger: logger)\n            }",
		),
		// A screen builds a second service: another construction.
		("return Screen(tag: tag, service: service)", "return Screen(tag: tag, service: __safeDI_service(tag: tag, logger: logger))"),
		// Middle hands its office builder where the tree hands its relay builder: another builder.
		("relayBuilder: relayBuilder)", "relayBuilder: officeBuilder)"),
		// The root's office is handed a logger of its own: another instance.
		("__safeDI_office(tag: nil, logger: logger)", "__safeDI_office(tag: nil, logger: Logger())"),
	])
	func normalized_returnsNil_whenRecordsBuildOtherwiseThanTheTree(mutation: (String, String)) {
		let mutated = Self.reenteredVariantRecords.replacingOccurrences(of: mutation.0, with: mutation.1)
		#expect(mutated != Self.reenteredVariantRecords)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: mutated, treeText: Self.reenteredVariantTree) == nil)
	}

	@Test
	func normalized_returnsNil_whenTreesCopyTwoLapsDeepHandsAnotherValue() {
		// Only the tree’s copy for the second lap differs, so the proof must compare builders built again to see it.
		let mutated = Self.reenteredVariantTree.replacingOccurrences(
			of: "            let officeBuilder = Instantiator<Office> {\n                __safeDI_officeBuilder_(tag: tag, logger: logger)\n            }\n            return Relay",
			with: "            let officeBuilder = Instantiator<Office> {\n                __safeDI_officeBuilder_(tag: nil, logger: logger)\n            }\n            return Relay",
		)
		#expect(mutated != Self.reenteredVariantTree)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.reenteredVariantRecords, treeText: mutated) == nil)
	}

	@Test
	func rewrite_returnsNil_whenRecordsShareAnInstanceTheTreeBuildsTwice() {
		// The same constructions in the same order, but the second argument is the first instance again.
		let treeText = """
		extension Root {
		    public convenience init() {
		        let first = Logger()
		        let second = Logger()
		        func __safeDI_pair() -> Pair {
		            Pair(left: first, right: second)
		        }
		        let pair: Pair = __safeDI_pair()
		        self.init(pair: pair)
		    }
		}
		"""
		let nodeRecordsText = """
		extension Root {
		    public convenience init() {
		        let first = Logger()
		        let second = Logger()
		        let pair = Pair(left: first, right: first)
		        self.init(pair: pair)
		    }
		}
		"""
		#expect(BuildsAlikeRewrite.rewritten(nodeRecordsText, treeText: treeText) == nil)
		#expect(BuildsAlikeRewrite.rewritten(nodeRecordsText.replacingOccurrences(of: "right: first", with: "right: second"), treeText: treeText) == treeText)
	}

	@Test
	func rewrite_returnsNil_whenRecordsDeclareMoreFunctionsThanTheTree() {
		// The texts build alike, but here the records’ side holds the tree’s text, which declares more functions.
		#expect(BuildsAlikeRewrite.rewritten(Self.reenteredVariantTree, treeText: Self.reenteredVariantRecords) == nil)
	}

	@Test
	func rewrite_returnsNil_whenTextHoldsAStatementTheProofDoesNotRead() {
		let unread = Self.reenteredVariantRecords.replacingOccurrences(of: "        let logger = Logger()\n        func __safeDI_office", with: "        var logger = Logger()\n        func __safeDI_office")
		#expect(unread != Self.reenteredVariantRecords)
		#expect(BuildsAlikeRewrite.rewritten(unread, treeText: Self.reenteredVariantTree) == nil)
	}

	@Test
	func rewrite_provesEntry69_whenRecordsWriteOneSendableFunctionTheTreeWritesInPlace() {
		#expect(BuildsAlikeRewrite.rewritten(Self.sendableVariantRecords, treeText: Self.sendableVariantTree) == Self.sendableVariantTree)
	}

	@Test(arguments: [
		// The function the root's office is built in drops `@Sendable`: other isolation.
		("@Sendable nonisolated func __safeDI_office(", "nonisolated func __safeDI_office("),
		// It drops `nonisolated`.
		("@Sendable nonisolated func __safeDI_office(", "@Sendable func __safeDI_office("),
		// Its parameter takes a builder that is not sendable.
		("officeBuilder: SendableInstantiator<Office>?) -> Office", "officeBuilder: Instantiator<Office>?) -> Office"),
		// The builder is bound to a name that declares it not sendable.
		("let builder: SendableInstantiator<Office>? = officeBuilder", "let builder: Instantiator<Office>? = officeBuilder"),
	])
	func rewrite_returnsNil_whenRecordsDeclareOtherIsolationOrTypesThanTheTree(mutation: (String, String)) {
		let mutated = Self.sendableVariantRecords.replacingOccurrences(of: mutation.0, with: mutation.1)
		#expect(mutated != Self.sendableVariantRecords)
		#expect(BuildsAlikeRewrite.rewritten(mutated, treeText: Self.sendableVariantTree) == nil)
	}

	@Test
	func rewrite_provesEntry69_whenRecordsDeclareAsManyFunctionsAsTheTree() {
		// A cycle's back-edge closes on a twin of its function, which builds alike in code of the same isolation.
		let treeText = Self.backEdgeTree.replacingOccurrences(of: "@Sendable nonisolated func __safeDI_t2Builder", with: "func __safeDI_t2Builder")
		let nodeRecordsText = treeText.replacingOccurrences(of: "Instantiator<T2>(__safeDI_lazyT2)", with: "Instantiator<T2>(__safeDI_t2Builder)")
		#expect(nodeRecordsText != treeText)
		#expect(BuildsAlikeRewrite.rewritten(nodeRecordsText, treeText: treeText) == treeText)
	}

	@Test
	func rewrite_provesEntry69_whenBackEdgeClosesOnSendableTwinWhereTreeClosesOnPlainFunction() {
		// The records build the lazy T2's next laps in the `@Sendable nonisolated` function the tree declares too, the
		// tree's in the initializer's code: entry 24 lets a plain caller call the one `@Sendable` function of a cycle both
		// families open (lead, 12-01, base corpus seed 3134), which runs on its caller's executor.
		let nodeRecordsText = Self.backEdgeTree.replacingOccurrences(of: "Instantiator<T2>(__safeDI_lazyT2)", with: "Instantiator<T2>(__safeDI_t2Builder)")
		#expect(nodeRecordsText != Self.backEdgeTree)
		#expect(BuildsAlikeRewrite.rewritten(nodeRecordsText, treeText: Self.backEdgeTree) == Self.backEdgeTree)
	}

	@Test
	func rewrite_returnsNil_whenBackEdgeClosesOnSendableFunctionTheTreeDoesNotDeclare() {
		// The records mark the lazy T2's function `@Sendable`, where the tree declares no `@Sendable` function of that
		// declaration: entry 24 permits calling the tree's `@Sendable` function, never adding one.
		let nodeRecordsText = Self.backEdgeTree
			.replacingOccurrences(of: "        func __safeDI_lazyT2() -> T2 {", with: "        @Sendable nonisolated func __safeDI_lazyT2() -> T2 {")
		#expect(nodeRecordsText != Self.backEdgeTree)
		#expect(BuildsAlikeRewrite.rewritten(nodeRecordsText, treeText: Self.backEdgeTree) == nil)
	}

	@Test
	func rewrite_provesEntry69_whenRecordsHandOnFunctionWithMoreAttributesThanTheTrees() {
		// The records hand one `@Sendable` function to an erased and a sendable builder, where the tree writes a plain
		// function for the erased one.
		#expect(BuildsAlikeRewrite.rewritten(Self.sharedBuilderRecords(officeAttributes: "@Sendable nonisolated "), treeText: Self.sharedBuilderTree) == Self.sharedBuilderTree)
	}

	@Test
	func rewrite_returnsNil_whenRecordsHandOnFunctionWithFewerAttributesThanTheTrees() {
		#expect(BuildsAlikeRewrite.rewritten(Self.sharedBuilderRecords(officeAttributes: ""), treeText: Self.sharedBuilderTree) == nil)
	}

	@Test
	func rewrite_provesEntry69_whenBothTextsWrapAnOptionalInItsErasedTypeThroughMap() {
		// An erased rename of an optional, `(t0 as T0?).map { AnyT0($0) }`, which both texts write (base corpus seed 300).
		#expect(BuildsAlikeRewrite.rewritten(Self.erasedOptionalRenameRecords, treeText: Self.erasedOptionalRenameTree) == Self.erasedOptionalRenameTree)
	}

	@Test
	func rewrite_provesEntry69_whenRecordsMapAnOptionalWhereTheTreeWrapsTheValue() {
		// The records map `t0`, handed to the function, where the tree's copy wraps it: `AnyT0(t0)` (base corpus seed 3553).
		let treeText = Self.erasedOptionalRenameTree.replacingOccurrences(of: "let anyT0Alias: AnyT0? = (t0 as T0?).map { AnyT0($0) }", with: "let anyT0Alias: AnyT0? = AnyT0(t0)")
		#expect(treeText != Self.erasedOptionalRenameTree)
		#expect(BuildsAlikeRewrite.rewritten(Self.erasedOptionalRenameRecords, treeText: treeText) == treeText)
	}

	@Test
	func rewrite_returnsNil_whenRecordsMapAnOptionalWhereTheTreeWrapsAnotherValue() {
		let treeText = Self.erasedOptionalRenameTree.replacingOccurrences(of: "let anyT0Alias: AnyT0? = (t0 as T0?).map { AnyT0($0) }", with: "let anyT0Alias: AnyT0? = AnyT0(T0())")
		#expect(treeText != Self.erasedOptionalRenameTree)
		#expect(BuildsAlikeRewrite.rewritten(Self.erasedOptionalRenameRecords, treeText: treeText) == nil)
	}

	@Test(arguments: [
		// The records hand the function `nil`, whose map builds nothing, where the tree maps `t0`.
		("__safeDI_reader(t0: t0)", "__safeDI_reader(t0: nil)"),
		// The map's closure builds another value.
		("(t0 as T0?).map { AnyT0($0) }", "(t0 as T0?).map { AnyT0(T0()) }"),
		// The cast declares the value with another type.
		("(t0 as T0?).map", "(t0 as Other?).map"),
	])
	func rewrite_returnsNil_whenRecordsMapAnOptionalOtherwiseThanTheTree(mutation: (String, String)) {
		let mutated = Self.erasedOptionalRenameRecords.replacingOccurrences(of: mutation.0, with: mutation.1)
		#expect(mutated != Self.erasedOptionalRenameRecords)
		#expect(BuildsAlikeRewrite.rewritten(mutated, treeText: Self.erasedOptionalRenameTree) == nil)
	}

	@Test
	func rewrite_returnsNil_whenTextsCastWithAsQuestionMark() {
		let conditional = Self.erasedOptionalRenameRecords.replacingOccurrences(of: "(t0 as T0?).map", with: "(t0 as? T0).map")
		#expect(conditional != Self.erasedOptionalRenameRecords)
		#expect(BuildsAlikeRewrite.rewritten(conditional, treeText: Self.erasedOptionalRenameTree.replacingOccurrences(of: "(t0 as T0?).map", with: "(t0 as? T0).map")) == nil)
	}

	@Test
	func rewrite_provesEntry69_whenRecordsReadTheInstanceOfAnOptionalLazilyInstantiatedParameter() {
		// One function reads `lazyT1?.instance`, handed `nil` and the wrapper, where the tree writes `nil` in one copy and
		// `lazyT1.instance` in another (base corpus seed 3822).
		#expect(BuildsAlikeRewrite.rewritten(Self.optionalLazyReadRecords, treeText: Self.optionalLazyReadTree) == Self.optionalLazyReadTree)
	}

	@Test(arguments: [
		// The second call hands `nil`, so nothing reads the wrapper's instance.
		("let t3Again: T3 = __safeDI_t3(lazyT1: lazyT1)", "let t3Again: T3 = __safeDI_t3(lazyT1: nil)"),
		// The first call hands the wrapper, read where the tree passes `nil`.
		("let t3: T3 = __safeDI_t3(lazyT1: nil)\n        let lazyT1 = LazilyInstantiated<T1> {\n            T1(t3: t3)\n        }", "let lazyT1 = LazilyInstantiated<T1> {\n            T1(t3: T3(lazyT1: nil))\n        }\n        let t3: T3 = __safeDI_t3(lazyT1: lazyT1)"),
		// The function reads another member of the wrapper.
		("T3(lazyT1: lazyT1?.instance)", "T3(lazyT1: lazyT1?.value)"),
	])
	func rewrite_returnsNil_whenRecordsReadAnOptionalLazilyInstantiatedOtherwiseThanTheTree(mutation: (String, String)) {
		let mutated = Self.optionalLazyReadRecords.replacingOccurrences(of: mutation.0, with: mutation.1)
		#expect(mutated != Self.optionalLazyReadRecords)
		#expect(BuildsAlikeRewrite.rewritten(mutated, treeText: Self.optionalLazyReadTree) == nil)
	}

	private static let erasedOptionalRenameRecords = """
	extension Root {
	    public convenience init() {
	        let t0 = T0()
	        func __safeDI_reader(t0: T0?) -> Reader {
	            let anyT0Alias: AnyT0? = (t0 as T0?).map { AnyT0($0) } // Declared as Reader.anyT0Alias
	            return Reader(anyT0Alias: anyT0Alias)
	        }
	        let reader: Reader = __safeDI_reader(t0: t0)
	        let emptyReader: Reader = __safeDI_reader(t0: nil)
	        self.init(t0: t0, reader: reader, emptyReader: emptyReader)
	    }
	}
	"""

	private static let erasedOptionalRenameTree = """
	extension Root {
	    public convenience init() {
	        let t0 = T0()
	        func __safeDI_reader() -> Reader {
	            let anyT0Alias: AnyT0? = (t0 as T0?).map { AnyT0($0) } // Declared as Reader.anyT0Alias
	            return Reader(anyT0Alias: anyT0Alias)
	        }
	        let reader: Reader = __safeDI_reader()
	        func __safeDI_emptyReader() -> Reader {
	            let anyT0Alias: AnyT0? = nil // Declared as Reader.anyT0Alias
	            return Reader(anyT0Alias: anyT0Alias)
	        }
	        let emptyReader: Reader = __safeDI_emptyReader()
	        self.init(t0: t0, reader: reader, emptyReader: emptyReader)
	    }
	}
	"""

	private static let optionalLazyReadRecords = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t3(lazyT1: LazilyInstantiated<T1>?) -> T3 {
	            T3(lazyT1: lazyT1?.instance)
	        }
	        let t3: T3 = __safeDI_t3(lazyT1: nil)
	        let lazyT1 = LazilyInstantiated<T1> {
	            T1(t3: t3)
	        }
	        let t3Again: T3 = __safeDI_t3(lazyT1: lazyT1)
	        self.init(t3: t3, lazyT1: lazyT1, t3Again: t3Again)
	    }
	}
	"""

	private static let optionalLazyReadTree = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t3() -> T3 {
	            T3(lazyT1: nil)
	        }
	        let t3: T3 = __safeDI_t3()
	        let lazyT1 = LazilyInstantiated<T1> {
	            T1(t3: t3)
	        }
	        func __safeDI_t3Again() -> T3 {
	            T3(lazyT1: lazyT1.instance)
	        }
	        let t3Again: T3 = __safeDI_t3Again()
	        self.init(t3: t3, lazyT1: lazyT1, t3Again: t3Again)
	    }
	}
	"""

	// MARK: Private

	private var filesToDelete: [URL]

	/// Lays out `Root`, which builds `Shared` through a `first` and a `second` wrapper, and compares its values, compiled,
	/// with the tree's; returns both outputs.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func layOutWrapperPair(first: String, second: String) async throws -> (output: TestOutput, treeOutput: TestOutput) {
		let fixtureFiles = ["Fixture.swift": Self.wrapperPairFixture(first: first, second: second)]
		// The DOT graph reads every root's tree, which then writes the code.
		let treeOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, buildDOTFileOutput: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: output.generatedFiles ?? [:]),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: treeOutput.generatedFiles ?? [:]),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
		return (output, treeOutput)
	}

	/// `Root` builds `Shared` through `first` and then `second`, each a wrapper of `Shared`, and a loop of builders.
	private static func wrapperPairFixture(first: String, second: String) -> String {
		"""
		import SafeDI
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    public init(firstShared: \(first)<Shared>, secondShared: \(second)<Shared>, loopBuilder: Instantiator<Loop>) {
		        self.firstShared = firstShared
		        self.secondShared = secondShared
		        self.loopBuilder = loopBuilder
		    }
		    @Instantiated let firstShared: \(first)<Shared>
		    @Instantiated let secondShared: \(second)<Shared>
		    @Instantiated let loopBuilder: Instantiator<Loop>
		}
		@Instantiable public final class Shared: Instantiable, Sendable {
		    public init(leaf: Leaf) { self.leaf = leaf }
		    @Instantiated let leaf: Leaf
		}
		@Instantiable public final class Leaf: Instantiable, Sendable {
		    public init() {}
		}

		""" + loopTypes
	}

	/// A loop of builders: `Loop` builds a `Looper`, which receives the builder of `Loop`. A root that builds it keeps the
	/// path key's body (seed 1080 of the base corpus).
	private static let loopTypes = """
	@Instantiable public final class Loop: Instantiable {
	    public init(looper: Looper) { self.looper = looper }
	    @Instantiated let looper: Looper
	}
	@Instantiable public final class Looper: Instantiable {
	    public init(loopBuilder: Instantiator<Loop>) { self.loopBuilder = loopBuilder }
	    @Received let loopBuilder: Instantiator<Loop>
	}
	"""

	/// `nestingBodyIsDeclaredFirst` declares `t1Builder`, whose body nests the other function, before `t2Builder`.
	private static func nameKeptApartFixture(nestingBodyIsDeclaredFirst: Bool) -> String {
		let t1Builder = "    @Instantiated let t1Builder: Instantiator<T1>\n"
		let t2Builder = "    @Instantiated let t2Builder: Instantiator<T0>\n"
		var fixture = """
		import SafeDI
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    public init(t1Builder: Instantiator<T1>, anyT0Builder: ErasedInstantiator<(), AnyT0>, t2Builder: Instantiator<T0>, service: Service) {
		        self.t1Builder = t1Builder
		        self.anyT0Builder = anyT0Builder
		        self.t2Builder = t2Builder
		        self.service = service
		    }

		"""
		fixture += nestingBodyIsDeclaredFirst ? t1Builder : t2Builder
		fixture += "    @Instantiated(fulfilledByType: \"T0\", erasedToConcreteExistential: true) let anyT0Builder: ErasedInstantiator<(), AnyT0>\n"
		fixture += nestingBodyIsDeclaredFirst ? t2Builder : t1Builder
		fixture += "    @Instantiated let service: Service\n}\n"
		fixture += nameKeptApartTypes
		return fixture
	}

	/// `Root` builds `T1`, which captures `t3Builder`, and `T4`, whose `@Sendable` builder function builds `T1` again.
	private static let nameKeptApartTypes = """
	@Instantiable public final class T1: Instantiable {
	    public init(t2Builder: Instantiator<T2>, anyT0Builder: ErasedInstantiator<(), AnyT0>, service: Service) {
	        self.t2Builder = t2Builder
	        self.anyT0Builder = anyT0Builder
	        self.service = service
	    }
	    @Instantiated let t2Builder: Instantiator<T2>
	    @Received let anyT0Builder: ErasedInstantiator<(), AnyT0>
	    @Received let service: Service
	}
	@Instantiable public final class T0: Instantiable {
	    public init(t1BuilderAlias: Instantiator<T1>?, service: Service) {
	        self.t1BuilderAlias = t1BuilderAlias
	        self.service = service
	    }
	    @Received(fulfilledByDependencyNamed: "t1Builder", ofType: Instantiator<T1>.self, onlyIfAvailable: true) let t1BuilderAlias: Instantiator<T1>?
	    @Received let service: Service
	}
	public final class AnyT0 {
	    public init(_ t0: T0) {}
	}
	@Instantiable public final class T2: Instantiable {
	    public init() {}
	}
	@Instantiable public final class Service: Instantiable {
	    public init() {}
	}
	"""

	/// Twenty labels in an order no sort gives: the first is neither the least nor the greatest.
	private static let shuffledLabels = [
		"kiwi", "apple", "zebra", "mango", "cedar", "quail", "birch", "ostrich", "yak", "lemon",
		"fig", "walnut", "heron", "date", "umbra", "newt", "panda", "raven", "grape", "toucan",
	]

	/// `Root` builds twenty properties of `Shared`, declared in the order of `labels`; `Shared` builds a lazy `Leaf`, so
	/// each property is built in a function of its own. `Root` also builds a loop of builders (`loopTypes`), so the tree
	/// keeps the path key's body, which writes a function for each property, where the node records write one. `Root` is in a file of its own, whose path sorts before or after
	/// the file of `Shared` and `Leaf`.
	private static func twentyPropertiesFixtureFiles(labels: [String], rootFileIsReadFirst: Bool) -> [String: String] {
		var root = """
		import SafeDI
		@Instantiable(isRoot: true) public final class Root: Instantiable {

		"""
		root += "    public init(" + labels.map { "\($0): Shared" }.joined(separator: ", ") + ", loopBuilder: Instantiator<Loop>) {\n"
		for label in labels {
			root += "        self.\(label) = \(label)\n"
		}
		root += "        self.loopBuilder = loopBuilder\n"
		root += "    }\n"
		for label in labels {
			root += "    @Instantiated let \(label): Shared\n"
		}
		root += "    @Instantiated let loopBuilder: Instantiator<Loop>\n"
		root += "}\n"
		let types = """
		import SafeDI
		@Instantiable public final class Shared: Instantiable {
		    public init(leaf: LazilyInstantiated<Leaf>) { self.leaf = leaf }
		    @Instantiated let leaf: LazilyInstantiated<Leaf>
		}
		@Instantiable public final class Leaf: Instantiable {
		    public init() {}
		}

		""" + loopTypes
		return rootFileIsReadFirst ? ["A_Root.swift": root, "B_Types.swift": types] : ["B_Root.swift": root, "A_Types.swift": types]
	}

	/// The code generated for `Root` of `twentyPropertiesFixtureFiles(labels:rootFileIsReadFirst:)` from its tree and laid
	/// out from its node records: no tree is built beside a root laid out from its records, so the tree's text is that of
	/// a run whose DOT graph reads every root's tree.
	private static func sharedFunctionTexts(labels: [String], filesToDelete: inout [URL]) async throws -> (tree: String, nodeRecords: String) {
		let fixtureFiles = twentyPropertiesFixtureFiles(labels: labels, rootFileIsReadFirst: true)
		let treeOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, buildDOTFileOutput: true, filesToDelete: &filesToDelete)
		let (output, _) = try await layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		return try (
			tree: #require(treeOutput.generatedFiles?.values.first { $0.contains("extension Root {") }),
			nodeRecords: #require(output.generatedFiles?.values.first { $0.contains("extension Root {") }),
		)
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
		for await report in stream {
			reports.append(report)
		}
		return (output, reports)
	}

	/// The code the tool generates for `Root` of `fixture`, which its tree writes: node records lay a root out only where
	/// a test asks, and the check of node records fails the test where their code differs from the tree's.
	private mutating func treeText(of fixture: String) async throws -> String {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Fixture.swift": fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		return try #require(output.generatedFiles?.values.first { $0.contains("extension Root {") })
	}

	/// What node records write for a root whose plain and `@Sendable` builders each open a cycle on `T3`
	/// (`SafeDIToolPerTypePlanShapesTests`' `generate_laysRootOutWithOneSendableFunctionForBothFamilies_…`).
	private static let sharedCycleFunctionRecordsText = """
	extension Root {
	    public convenience init() {
	        @Sendable nonisolated func __safeDI_againBuilder() -> T3 {
	            let againBuilder = Instantiator<T3>(__safeDI_againBuilder)
	            return T3(againBuilder: againBuilder)
	        }
	        func __safeDI_plainBuilder() -> T3 {
	            let againBuilder = Instantiator<T3>(__safeDI_againBuilder)
	            return T3(againBuilder: againBuilder)
	        }
	        let plainBuilder = Instantiator<T3>(__safeDI_plainBuilder)
	        let sendableBuilder = SendableInstantiator<T3>(__safeDI_againBuilder)
	        self.init(plainBuilder: plainBuilder, sendableBuilder: sendableBuilder)
	    }
	}
	"""

	/// What the tree writes for the root of `sharedCycleFunctionRecordsText`.
	private static let sharedCycleFunctionTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_plainBuilder() -> T3 {
	            let againBuilder = Instantiator<T3>(__safeDI_plainBuilder)
	            return T3(againBuilder: againBuilder)
	        }
	        let plainBuilder = Instantiator<T3>(__safeDI_plainBuilder)
	        @Sendable nonisolated func __safeDI_sendableBuilder() -> T3 {
	            let againBuilder = Instantiator<T3>(__safeDI_sendableBuilder)
	            return T3(againBuilder: againBuilder)
	        }
	        let sendableBuilder = SendableInstantiator<T3>(__safeDI_sendableBuilder)
	        self.init(plainBuilder: plainBuilder, sendableBuilder: sendableBuilder)
	    }
	}
	"""

	/// What node records write for a root whose cycle of screens, panels and items is opened lazily (seed 145 of the base corpus): each member’s function beside the others’, taking the forwarded item.
	private static let flattenedCycleRecordsText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_lazyHolder() -> Holder {
	            func __safeDI_screenBuilder(item: Item) -> Screen {
	                let panelBuilder = Instantiator<Panel> {
	                    __safeDI_panelBuilder(item: item)
	                }
	                return Screen(item: item, panelBuilder: panelBuilder)
	            }
	            func __safeDI_panelBuilder(item: Item) -> Panel {
	                let itemBuilder = Instantiator<Item> {
	                    __safeDI_itemBuilder(item: item)
	                }
	                return Panel(itemBuilder: itemBuilder, item: item)
	            }
	            func __safeDI_itemBuilder(item: Item) -> Item {
	                let screenBuilder = Instantiator<Screen> {
	                    __safeDI_screenBuilder(item: $0)
	                }
	                return Item(screenBuilder: screenBuilder, item: item)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(item: $0)
	            }
	            return Holder(screenBuilder: screenBuilder)
	        }
	        let lazyHolder = LazilyInstantiated<Holder>(__safeDI_lazyHolder)
	        self.init(lazyHolder: lazyHolder)
	    }
	}
	"""

	/// What the tree writes for the root of `flattenedCycleRecordsText`, each member’s function nested in the one that builds it.
	private static let flattenedCycleTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_lazyHolder() -> Holder {
	            func __safeDI_screenBuilder(item: Item) -> Screen {
	                func __safeDI_panelBuilder() -> Panel {
	                    func __safeDI_itemBuilder() -> Item {
	                        let screenBuilder = Instantiator<Screen> {
	                            __safeDI_screenBuilder(item: $0)
	                        }
	                        return Item(screenBuilder: screenBuilder, item: item)
	                    }
	                    let itemBuilder = Instantiator<Item>(__safeDI_itemBuilder)
	                    return Panel(itemBuilder: itemBuilder, item: item)
	                }
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	                return Screen(item: item, panelBuilder: panelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(item: $0)
	            }
	            return Holder(screenBuilder: screenBuilder)
	        }
	        let lazyHolder = LazilyInstantiated<Holder>(__safeDI_lazyHolder)
	        self.init(lazyHolder: lazyHolder)
	    }
	}
	"""

	/// What node records write for a root whose `@Sendable` builder opens a cycle through a plain one (seed 1594): the plain member’s function, hoisted beside the `@Sendable` one that captures it, is `@Sendable` too.
	private static let sendableFlattenedCycleRecordsText = """
	extension Root {
	    public convenience init() {
	        @Sendable nonisolated func __safeDI_feedBuilder() -> Feed {
	            let detailBuilder = Instantiator<Detail> {
	                __safeDI_detailBuilder(lazyFeed: $0)
	            }
	            return Feed(detailBuilder: detailBuilder)
	        }
	        @Sendable nonisolated func __safeDI_detailBuilder(lazyFeed: LazilyInstantiated<Feed>) -> Detail {
	            let feedBuilder = SendableInstantiator<Feed>(__safeDI_feedBuilder)
	            return Detail(lazyFeed: lazyFeed, feedBuilder: feedBuilder)
	        }
	        let feedBuilder = SendableInstantiator<Feed>(__safeDI_feedBuilder)
	        self.init(feedBuilder: feedBuilder)
	    }
	}
	"""

	/// What the tree writes for the root of `sendableFlattenedCycleRecordsText`.
	private static let sendableFlattenedCycleTreeText = """
	extension Root {
	    public convenience init() {
	        @Sendable nonisolated func __safeDI_feedBuilder() -> Feed {
	            func __safeDI_detailBuilder(lazyFeed: LazilyInstantiated<Feed>) -> Detail {
	                let feedBuilder = SendableInstantiator<Feed>(__safeDI_feedBuilder)
	                return Detail(lazyFeed: lazyFeed, feedBuilder: feedBuilder)
	            }
	            let detailBuilder = Instantiator<Detail> {
	                __safeDI_detailBuilder(lazyFeed: $0)
	            }
	            return Feed(detailBuilder: detailBuilder)
	        }
	        let feedBuilder = SendableInstantiator<Feed>(__safeDI_feedBuilder)
	        self.init(feedBuilder: feedBuilder)
	    }
	}
	"""

	/// What node records write for a root whose plain and `@Sendable` builders open one cycle beside another `@Sendable` function (seed 4441): every `@Sendable` function at the top of the body.
	private static let sharedCycleFunctionBesideSendableReaderRecordsText = """
	extension Root {
	    public convenience init() {
	        @Sendable nonisolated func __safeDI_badgeBuilder() -> Badge {
	            let icon = Icon()
	            return Badge(icon: icon)
	        }
	        @Sendable nonisolated func __safeDI_rowBuilder() -> Row {
	            let label = Label()
	            let badgeBuilder = SendableErasedInstantiator<(), AnyBadge> {
	                AnyBadge(__safeDI_badgeBuilder())
	            }
	            let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	            return Row(label: label, badgeBuilder: badgeBuilder, rowBuilder: rowBuilder)
	        }
	        func __safeDI_plainRowBuilder() -> Row {
	            let label = Label()
	            let badgeBuilder = SendableErasedInstantiator<(), AnyBadge> {
	                AnyBadge(__safeDI_badgeBuilder())
	            }
	            let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	            return Row(label: label, badgeBuilder: badgeBuilder, rowBuilder: rowBuilder)
	        }
	        let plainRowBuilder = Instantiator<Row>(__safeDI_plainRowBuilder)
	        let rowBuilder = SendableInstantiator<Row>(__safeDI_rowBuilder)
	        self.init(plainRowBuilder: plainRowBuilder, rowBuilder: rowBuilder)
	    }
	}
	"""

	/// What the tree writes for the root of `sharedCycleFunctionBesideSendableReaderRecordsText`.
	private static let sharedCycleFunctionBesideSendableReaderTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_plainRowBuilder() -> Row {
	            let label = Label()
	            let badgeBuilder = SendableErasedInstantiator<(), AnyBadge> {
	                AnyBadge(__safeDI_badgeBuilder())
	            }
	            let rowBuilder = Instantiator<Row>(__safeDI_plainRowBuilder)
	            return Row(label: label, badgeBuilder: badgeBuilder, rowBuilder: rowBuilder)
	        }
	        @Sendable nonisolated func __safeDI_badgeBuilder() -> Badge {
	            let icon = Icon()
	            return Badge(icon: icon)
	        }
	        let plainRowBuilder = Instantiator<Row>(__safeDI_plainRowBuilder)
	        @Sendable nonisolated func __safeDI_rowBuilder() -> Row {
	            let label = Label()
	            let badgeBuilder = SendableErasedInstantiator<(), AnyBadge> {
	                AnyBadge(__safeDI_badgeBuilder())
	            }
	            let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	            return Row(label: label, badgeBuilder: badgeBuilder, rowBuilder: rowBuilder)
	        }
	        let rowBuilder = SendableInstantiator<Row>(__safeDI_rowBuilder)
	        self.init(plainRowBuilder: plainRowBuilder, rowBuilder: rowBuilder)
	    }
	}
	"""

	/// `Reader` renames `token` keeping its label, beneath `Detail` and beside it, laid out by type: the function of
	/// `Reader` beneath `Detail` is declared at the top, named apart, and handed `Detail`'s `token`.
	private static let renameHandedItsRead = """
	    public init() {
	        let token = Secret()
	        func __safeDI_reader() -> Reader {
	            let token: (any Auth)? = token // Declared as Reader.token
	            return Reader(token: token)
	        }
	        let reader: Reader = __safeDI_reader()
	        func __safeDI_detail() -> Detail {
	            let token: Secret? = nil // Declared as Detail.token
	            let reader: Reader = __safeDI_reader_(token: token)
	            return Detail(token: token, reader: reader)
	        }
	        func __safeDI_reader_(token: Secret?) -> Reader {
	            let token: (any Auth)? = token // Declared as Reader.token
	            return Reader(token: token)
	        }
	        let detail: Detail = __safeDI_detail()
	        self.init(reader: reader, detail: detail)
	    }
	"""

	/// `renameHandedItsRead` and `renameNestedBesideItsRead` where `Detail`'s body also binds `backup`, another `Secret?`,
	/// which is not `nil`, and the records' call of `Reader`'s function hands `arguments` to one declaring `parameters`.
	private static func renameBesideABackup(handing arguments: String, declaring parameters: String = "token: Secret?") -> (records: String, tree: String) {
		func addingBackup(_ text: String) -> String {
			text.replacingOccurrences(of: "let token: Secret? = nil // Declared as Detail.token\n", with: "let token: Secret? = nil // Declared as Detail.token\n            let backup: Secret? = Secret()\n")
				.replacingOccurrences(of: "return Detail(token: token, reader: reader)", with: "return Detail(token: token, backup: backup, reader: reader)")
		}
		let records = addingBackup(renameHandedItsRead)
			.replacingOccurrences(of: "__safeDI_reader_(token: token)", with: "__safeDI_reader_(\(arguments))")
			.replacingOccurrences(of: "func __safeDI_reader_(token: Secret?)", with: "func __safeDI_reader_(\(parameters))")
		return (records, addingBackup(renameNestedBesideItsRead))
	}

	/// `renameHandedItsRead` as the tree writes it: the function of `Reader` beneath `Detail` is nested in `Detail`'s and
	/// captures its `token`.
	private static let renameNestedBesideItsRead = """
	    public init() {
	        let token = Secret()
	        func __safeDI_reader() -> Reader {
	            let token: (any Auth)? = token // Declared as Reader.token
	            return Reader(token: token)
	        }
	        let reader: Reader = __safeDI_reader()
	        func __safeDI_detail() -> Detail {
	            let token: Secret? = nil // Declared as Detail.token
	            func __safeDI_reader() -> Reader {
	                let token: (any Auth)? = token // Declared as Reader.token
	                return Reader(token: token)
	            }
	            let reader: Reader = __safeDI_reader()
	            return Detail(token: token, reader: reader)
	        }
	        let detail: Detail = __safeDI_detail()
	        self.init(reader: reader, detail: detail)
	    }
	"""

	/// `M0` builds `R0` behind a builder and a lazy wrapper, and `R0` renames `x0`: the type key lays `M0` out at the root
	/// and hands it `x0`, and its wrapper and builder share `R0`'s function.
	private static let sharedFunctionHandedItsRead = """
	    public init() {
	        let x0 = X0()
	        func __safeDI_m0(x0: X0) -> M0 {
	            let r0Builder = Instantiator<R0> {
	                __safeDI_r0Builder(x0: x0)
	            }
	            let r0 = LazilyInstantiated<R0> {
	                __safeDI_r0Builder(x0: x0)
	            }
	            return M0(r0Builder: r0Builder, r0: r0)
	        }
	        func __safeDI_r0Builder(x0: X0) -> R0 {
	            let x0: any Q0 = x0 // Declared as R0.x0
	            return R0(x0: x0)
	        }
	        let m0: M0 = __safeDI_m0(x0: x0)
	        self.init(x0: x0, m0: m0)
	    }
	"""

	/// `sharedFunctionHandedItsRead` as the tree writes it: a function for each of `R0`'s properties, nested in `M0`'s.
	private static let functionForEachPropertyNested = """
	    public init() {
	        let x0 = X0()
	        func __safeDI_m0() -> M0 {
	            func __safeDI_r0Builder() -> R0 {
	                let x0: any Q0 = x0 // Declared as R0.x0
	                return R0(x0: x0)
	            }
	            let r0Builder = Instantiator<R0>(__safeDI_r0Builder)
	            func __safeDI_r0() -> R0 {
	                let x0: any Q0 = x0 // Declared as R0.x0
	                return R0(x0: x0)
	            }
	            let r0 = LazilyInstantiated<R0>(__safeDI_r0)
	            return M0(r0Builder: r0Builder, r0: r0)
	        }
	        let m0: M0 = __safeDI_m0()
	        self.init(x0: x0, m0: m0)
	    }
	"""
	/// A root laid out by type whose shared function of `M1` every call hands `nil`, `P0`'s for `x0` and `P1`'s for `x1`.
	private static let sharedFunctionHandedNilByEveryCall = """
	    public convenience init() {
	        @Sendable nonisolated func __safeDI_x1() -> X1 {
	            X1()
	        }
	        func __safeDI_m1Builder(x0: SendableInstantiator<X0>?, x1: SendableLazilyInstantiated<X1>?) -> M1 {
	            let r1 = LazilyInstantiated<R1> {
	                __safeDI_r1(x0: x0, x1: x1)
	            }
	            return M1(r1: r1)
	        }
	        func __safeDI_r1(x0: SendableInstantiator<X0>?, x1: SendableLazilyInstantiated<X1>?) -> R1 {
	            R1(x0: x0, x1: x1)
	        }
	        func __safeDI_x0() -> X0 {
	            X0()
	        }
	        func __safeDI_p0() -> P0 {
	            let x1 = SendableLazilyInstantiated<X1>(__safeDI_x1)
	            let m1Builder = Instantiator<M1> {
	                __safeDI_m1Builder(x0: nil, x1: x1)
	            }
	            let x0 = Instantiator<X0>(__safeDI_x0)
	            return P0(m1Builder: m1Builder, x0: x0, x1: x1)
	        }
	        let p0: P0 = __safeDI_p0()
	        @Sendable nonisolated func __safeDI_x0_() -> X0 {
	            X0()
	        }
	        func __safeDI_x1_() -> X1 {
	            X1()
	        }
	        func __safeDI_m0(x1: LazilyInstantiated<X1>, x0: SendableInstantiator<X0>?) -> M0 {
	            let r2: R2 = __safeDI_r2(x1: x1)
	            let r0Builder = SendableInstantiator<R0> {
	                __safeDI_r0Builder(x0: x0)
	            }
	            return M0(r2: r2, r0Builder: r0Builder)
	        }
	        func __safeDI_r2(x1: LazilyInstantiated<X1>) -> R2 {
	            let x1: (any Q1)? = x1.instance // Declared as R2.x1
	            return R2(x1: x1)
	        }
	        @Sendable nonisolated func __safeDI_r0Builder(x0: SendableInstantiator<X0>?) -> R0 {
	            let s0 = S0(x0: x0)
	            return R0(x0: x0, s0: s0)
	        }
	        func __safeDI_p1() -> P1 {
	            let x0 = SendableInstantiator<X0>(__safeDI_x0_)
	            let m1 = LazilyInstantiated<M1> {
	                __safeDI_m1Builder(x0: x0, x1: nil)
	            }
	            let x1 = LazilyInstantiated<X1>(__safeDI_x1_)
	            let m0: M0 = __safeDI_m0(x1: x1, x0: x0)
	            return P1(x0: x0, m1: m1, x1: x1, m0: m0)
	        }
	        let p1: P1 = __safeDI_p1()
	        func __safeDI_m0_(x1: SendableLazilyInstantiated<X1>, x0: SendableInstantiator<X0>?) -> M0 {
	            let r2: R2 = __safeDI_r2_(x1: x1)
	            let r0Builder = SendableInstantiator<R0> {
	                __safeDI_r0Builder(x0: x0)
	            }
	            return M0(r2: r2, r0Builder: r0Builder)
	        }
	        func __safeDI_r2_(x1: SendableLazilyInstantiated<X1>) -> R2 {
	            let x1: (any Q1)? = x1.instance // Declared as R2.x1
	            return R2(x1: x1)
	        }
	        @Sendable nonisolated func __safeDI_m1Builder_(x0: SendableInstantiator<X0>?, x1: SendableLazilyInstantiated<X1>) -> M1 {
	            let r1 = LazilyInstantiated<R1> {
	                __safeDI_r1_(x0: x0, x1: x1)
	            }
	            return M1(r1: r1)
	        }
	        @Sendable nonisolated func __safeDI_r1_(x0: SendableInstantiator<X0>?, x1: SendableLazilyInstantiated<X1>) -> R1 {
	            R1(x0: x0, x1: x1)
	        }
	        func __safeDI_p2Builder() -> P2 {
	            let x0 = SendableInstantiator<X0>(__safeDI_x0_)
	            let x1 = SendableLazilyInstantiated<X1>(__safeDI_x1)
	            let m0: M0 = __safeDI_m0_(x1: x1, x0: x0)
	            let m1Builder = SendableInstantiator<M1> {
	                __safeDI_m1Builder_(x0: x0, x1: x1)
	            }
	            return P2(m0: m0, m1Builder: m1Builder, x0: x0, x1: x1)
	        }
	        let p2Builder = Instantiator<P2>(__safeDI_p2Builder)
	        let x0 = Instantiator<X0>(__safeDI_x0)
	        self.init(p0: p0, p1: p1, p2Builder: p2Builder, x0: x0)
	    }
	"""

	/// The tree's text of `sharedFunctionHandedNilByEveryCall`'s root: each body nests a copy of `M1`'s function that reads `nil`.
	private static let copyReadingNilNestedInEachBody = """
	    public convenience init() {
	        func __safeDI_p0() -> P0 {
	            @Sendable nonisolated func __safeDI_x1() -> X1 {
	                X1()
	            }
	            let x1 = SendableLazilyInstantiated<X1>(__safeDI_x1)
	            func __safeDI_m1Builder() -> M1 {
	                func __safeDI_r1() -> R1 {
	                    R1(x0: nil, x1: x1)
	                }
	                let r1 = LazilyInstantiated<R1>(__safeDI_r1)
	                return M1(r1: r1)
	            }
	            let m1Builder = Instantiator<M1>(__safeDI_m1Builder)
	            func __safeDI_x0() -> X0 {
	                X0()
	            }
	            let x0 = Instantiator<X0>(__safeDI_x0)
	            return P0(m1Builder: m1Builder, x0: x0, x1: x1)
	        }
	        let p0: P0 = __safeDI_p0()
	        func __safeDI_p1() -> P1 {
	            @Sendable nonisolated func __safeDI_x0() -> X0 {
	                X0()
	            }
	            let x0 = SendableInstantiator<X0>(__safeDI_x0)
	            func __safeDI_m1() -> M1 {
	                func __safeDI_r1() -> R1 {
	                    R1(x0: x0, x1: nil)
	                }
	                let r1 = LazilyInstantiated<R1>(__safeDI_r1)
	                return M1(r1: r1)
	            }
	            let m1 = LazilyInstantiated<M1>(__safeDI_m1)
	            func __safeDI_x1() -> X1 {
	                X1()
	            }
	            let x1 = LazilyInstantiated<X1>(__safeDI_x1)
	            func __safeDI_m0() -> M0 {
	                func __safeDI_r2() -> R2 {
	                    let x1: (any Q1)? = x1.instance // Declared as R2.x1
	                    return R2(x1: x1)
	                }
	                let r2: R2 = __safeDI_r2()
	                @Sendable nonisolated func __safeDI_r0Builder() -> R0 {
	                    let s0 = S0(x0: x0)
	                    return R0(x0: x0, s0: s0)
	                }
	                let r0Builder = SendableInstantiator<R0>(__safeDI_r0Builder)
	                return M0(r2: r2, r0Builder: r0Builder)
	            }
	            let m0: M0 = __safeDI_m0()
	            return P1(x0: x0, m1: m1, x1: x1, m0: m0)
	        }
	        let p1: P1 = __safeDI_p1()
	        func __safeDI_p2Builder() -> P2 {
	            @Sendable nonisolated func __safeDI_x0() -> X0 {
	                X0()
	            }
	            let x0 = SendableInstantiator<X0>(__safeDI_x0)
	            @Sendable nonisolated func __safeDI_x1() -> X1 {
	                X1()
	            }
	            let x1 = SendableLazilyInstantiated<X1>(__safeDI_x1)
	            func __safeDI_m0() -> M0 {
	                func __safeDI_r2() -> R2 {
	                    let x1: (any Q1)? = x1.instance // Declared as R2.x1
	                    return R2(x1: x1)
	                }
	                let r2: R2 = __safeDI_r2()
	                @Sendable nonisolated func __safeDI_r0Builder() -> R0 {
	                    let s0 = S0(x0: x0)
	                    return R0(x0: x0, s0: s0)
	                }
	                let r0Builder = SendableInstantiator<R0>(__safeDI_r0Builder)
	                return M0(r2: r2, r0Builder: r0Builder)
	            }
	            let m0: M0 = __safeDI_m0()
	            @Sendable nonisolated func __safeDI_m1Builder() -> M1 {
	                func __safeDI_r1() -> R1 {
	                    R1(x0: x0, x1: x1)
	                }
	                let r1 = LazilyInstantiated<R1>(__safeDI_r1)
	                return M1(r1: r1)
	            }
	            let m1Builder = SendableInstantiator<M1>(__safeDI_m1Builder)
	            return P2(m0: m0, m1Builder: m1Builder, x0: x0, x1: x1)
	        }
	        let p2Builder = Instantiator<P2>(__safeDI_p2Builder)
	        func __safeDI_x0() -> X0 {
	            X0()
	        }
	        let x0 = Instantiator<X0>(__safeDI_x0)
	        self.init(p0: p0, p1: p1, p2Builder: p2Builder, x0: x0)
	    }
	"""

	/// `P0` builds `M0` where `x0` is available and `P1` where it is not: the type key hands `M0`'s function `x0`, and
	/// `nil` from `P1`, to a function that reads the instance of a lazy wrapper renamed `any Q0`.
	private static let nilHandedToFunctionOfARename = """
	    public init() {
	        let x0 = LazilyInstantiated<X0>(X0.init)
	        func __safeDI_m0(x0: LazilyInstantiated<X0>?) -> M0 {
	            let r0: R0 = __safeDI_r0(x0: x0)
	            return M0(r0: r0)
	        }
	        func __safeDI_r0(x0: LazilyInstantiated<X0>?) -> R0 {
	            let x0: (any Q0)? = x0?.instance // Declared as R0.x0
	            return R0(x0: x0)
	        }
	        func __safeDI_p0() -> P0 {
	            let m0: M0 = __safeDI_m0(x0: x0)
	            return P0(m0: m0)
	        }
	        let p0: P0 = __safeDI_p0()
	        func __safeDI_p1() -> P1 {
	            let m0: M0 = __safeDI_m0(x0: nil)
	            return P1(m0: m0)
	        }
	        let p1: P1 = __safeDI_p1()
	        self.init(p0: p0, p1: p1)
	    }
	"""

	/// `nilHandedToFunctionOfARename` as the tree writes it: `M0`'s and `R0`'s functions nested in each of `P0`'s and
	/// `P1`'s, and those beneath `P1` reading `nil`.
	private static let nilReadNestedBesideARename = """
	    public init() {
	        let x0 = LazilyInstantiated<X0>(X0.init)
	        func __safeDI_p0() -> P0 {
	            func __safeDI_m0() -> M0 {
	                func __safeDI_r0() -> R0 {
	                    let x0: (any Q0)? = x0.instance // Declared as R0.x0
	                    return R0(x0: x0)
	                }
	                let r0: R0 = __safeDI_r0()
	                return M0(r0: r0)
	            }
	            let m0: M0 = __safeDI_m0()
	            return P0(m0: m0)
	        }
	        let p0: P0 = __safeDI_p0()
	        func __safeDI_p1() -> P1 {
	            func __safeDI_m0() -> M0 {
	                func __safeDI_r0() -> R0 {
	                    let x0: (any Q0)? = nil // Declared as R0.x0
	                    return R0(x0: x0)
	                }
	                let r0: R0 = __safeDI_r0()
	                return M0(r0: r0)
	            }
	            let m0: M0 = __safeDI_m0()
	            return P1(m0: m0)
	        }
	        let p1: P1 = __safeDI_p1()
	        self.init(p0: p0, p1: p1)
	    }
	"""

	/// `T0`'s `@Sendable` builder of `D0` binds `a0` to `nil`, and `D0`'s `M0` builds `R0`, which reads `a0` renamed
	/// `any Q0`: the type key declares `M0`'s and `R0`'s functions beside the builder's, `@Sendable` as it is, and hands
	/// them `a0`.
	private static let renameReadBySendableFunctions = """
	    public init() {
	        @inline(never) func __safeDI_t0() -> T0 {
	            let d0Builder = SendableInstantiator<D0>(__safeDI_d0Builder)
	            return T0(d0Builder: d0Builder)
	        }
	        @inline(never) @Sendable nonisolated func __safeDI_d0Builder() -> D0 {
	            let a0: T0? = nil // Declared as D0.a0
	            let m0: M0 = __safeDI_m0(a0: a0)
	            return D0(a0: a0, m0: m0)
	        }
	        @inline(never) @Sendable nonisolated func __safeDI_m0(a0: T0?) -> M0 {
	            let r0: R0 = __safeDI_r0(a0: a0)
	            return M0(r0: r0)
	        }
	        @inline(never) @Sendable nonisolated func __safeDI_r0(a0: T0?) -> R0 {
	            let a0: (any Q0)? = a0 // Declared as R0.a0
	            return R0(a0: a0)
	        }
	        let t0: T0 = __safeDI_t0()
	        self.init(t0: t0)
	    }
	"""

	/// `renameReadBySendableFunctions` as the tree writes it: `M0`'s and `R0`'s functions nested, unmarked, in the
	/// builder's `@inline(never) @Sendable` function, whose `a0` they capture.
	private static let renameReadNestedInASendableFunction = """
	    public init() {
	        @inline(never) func __safeDI_t0() -> T0 {
	            @inline(never) @Sendable nonisolated func __safeDI_d0Builder() -> D0 {
	                let a0: T0? = nil // Declared as D0.a0
	                @inline(never) func __safeDI_m0() -> M0 {
	                    @inline(never) func __safeDI_r0() -> R0 {
	                        let a0: (any Q0)? = a0 // Declared as R0.a0
	                        return R0(a0: a0)
	                    }
	                    let r0: R0 = __safeDI_r0()
	                    return M0(r0: r0)
	                }
	                let m0: M0 = __safeDI_m0()
	                return D0(a0: a0, m0: m0)
	            }
	            let d0Builder = SendableInstantiator<D0>(__safeDI_d0Builder)
	            return T0(d0Builder: d0Builder)
	        }
	        let t0: T0 = __safeDI_t0()
	        self.init(t0: t0)
	    }
	"""

	/// `T1`'s function nests `T2`'s, `__safeDI_t2Builder`, and the root declares its own builder of `T0` under that name.
	private static let ownNameBesideANestedFunctionOfIt = """
	    public init() {
	        func __safeDI_t1Builder() -> T1 {
	            func __safeDI_t2Builder() -> T2 {
	                T2()
	            }
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	            return T1(t2Builder: t2Builder)
	        }
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	        func __safeDI_t2Builder() -> T0 {
	            T0()
	        }
	        let t2Builder = Instantiator<T0>(__safeDI_t2Builder)
	        self.init(t1Builder: t1Builder, t2Builder: t2Builder)
	    }
	"""

	/// `ownNameBesideANestedFunctionOfIt` as the tree writes it: the root's builder of `T0` named apart, `__safeDI_t2Builder_`.
	private static let nameApartBesideANestedFunctionOfIt = ownNameBesideANestedFunctionOfIt
		.replacingOccurrences(of: "func __safeDI_t2Builder() -> T0", with: "func __safeDI_t2Builder_() -> T0")
		.replacingOccurrences(of: "Instantiator<T0>(__safeDI_t2Builder)", with: "Instantiator<T0>(__safeDI_t2Builder_)")

	private static let generatedFilePreamble = generatedFileHeader + """
	#if canImport(SafeDI)
	import SafeDI
	#endif


	"""

	/// `First` answers `Leaf`'s read of `theme` with a lazy wrapper, and `Third` with nothing.
	private static let wrapperAndNilFixture = """
	import SafeDI
	@Instantiable(isRoot: true) public final class Root: Instantiable {
	    public init(first: First, third: Third) { self.first = first; self.third = third }
	    @Instantiated let first: First
	    @Instantiated let third: Third
	}
	@Instantiable public final class First: Instantiable {
	    public init(theme: LazilyInstantiated<Theme>, leafBuilder: Instantiator<Leaf>) { self.theme = theme; self.leafBuilder = leafBuilder }
	    @Instantiated let theme: LazilyInstantiated<Theme>
	    @Instantiated let leafBuilder: Instantiator<Leaf>
	}
	@Instantiable public final class Leaf: Instantiable {
	    public init(theme: Theme?, twig: Twig) { self.theme = theme; self.twig = twig }
	    @Received(onlyIfAvailable: true) let theme: Theme?
	    @Instantiated let twig: Twig
	}
	@Instantiable public final class Twig: Instantiable {
	    public init(theme: Theme?) { self.theme = theme }
	    @Received(onlyIfAvailable: true) let theme: Theme?
	}
	@Instantiable public final class Theme: Instantiable {
	    public init() {}
	}
	@Instantiable public final class Third: Instantiable {
	    public init(leafBuilder: Instantiator<Leaf>) { self.leafBuilder = leafBuilder }
	    @Instantiated let leafBuilder: Instantiator<Leaf>
	}
	"""

	/// `wrapperAndNilFixture`'s root as rule A lays it out: the wrapper's function takes the wrapper, and the call that
	/// passes `nil` has the function of the declared form.
	private static let wrapperAndNilUnderRuleA = """
	extension Root {
	    public convenience init() {
	        func __safeDI_theme() -> Theme {
	            Theme()
	        }
	        func __safeDI_leafBuilder(theme: LazilyInstantiated<Theme>) -> Leaf {
	            let twig = Twig(theme: theme.instance)
	            return Leaf(theme: theme.instance, twig: twig)
	        }
	        func __safeDI_first() -> First {
	            let theme = LazilyInstantiated<Theme>(__safeDI_theme)
	            let leafBuilder = Instantiator<Leaf> {
	                __safeDI_leafBuilder(theme: theme)
	            }
	            return First(theme: theme, leafBuilder: leafBuilder)
	        }
	        let first: First = __safeDI_first()
	        func __safeDI_leafBuilder_(theme: Theme?) -> Leaf {
	            let twig = Twig(theme: theme)
	            return Leaf(theme: theme, twig: twig)
	        }
	        func __safeDI_third() -> Third {
	            let leafBuilder = Instantiator<Leaf> {
	                __safeDI_leafBuilder_(theme: nil)
	            }
	            return Third(leafBuilder: leafBuilder)
	        }
	        let third: Third = __safeDI_third()
	        self.init(first: first, third: third)
	    }
	}
	"""

	/// `First` and `Second` answer `Leaf`'s read of `theme` with a lazy and a Sendable lazy wrapper, `Third` with nothing,
	/// and `Fourth` with a value.
	private static let twoWrappersValueAndNilFixture = """
	import SafeDI
	@Instantiable(isRoot: true) public final class Root: Instantiable {
	    public init(first: First, second: Second, third: Third, fourth: Fourth) { self.first = first; self.second = second; self.third = third; self.fourth = fourth }
	    @Instantiated let first: First
	    @Instantiated let second: Second
	    @Instantiated let third: Third
	    @Instantiated let fourth: Fourth
	}
	@Instantiable public final class First: Instantiable {
	    public init(theme: LazilyInstantiated<Theme>, leafBuilder: Instantiator<Leaf>) { self.theme = theme; self.leafBuilder = leafBuilder }
	    @Instantiated let theme: LazilyInstantiated<Theme>
	    @Instantiated let leafBuilder: Instantiator<Leaf>
	}
	@Instantiable public final class Leaf: Instantiable {
	    public init(theme: Theme?, twig: Twig) { self.theme = theme; self.twig = twig }
	    @Received(onlyIfAvailable: true) let theme: Theme?
	    @Instantiated let twig: Twig
	}
	@Instantiable public final class Twig: Instantiable {
	    public init(theme: Theme?) { self.theme = theme }
	    @Received(onlyIfAvailable: true) let theme: Theme?
	}
	@Instantiable public final class Theme: Instantiable, Sendable {
	    public init() {}
	}
	@Instantiable public final class Third: Instantiable {
	    public init(leafBuilder: Instantiator<Leaf>) { self.leafBuilder = leafBuilder }
	    @Instantiated let leafBuilder: Instantiator<Leaf>
	}
	@Instantiable public final class Second: Instantiable {
	    public init(theme: SendableLazilyInstantiated<Theme>, leafBuilder: Instantiator<Leaf>) { self.theme = theme; self.leafBuilder = leafBuilder }
	    @Instantiated let theme: SendableLazilyInstantiated<Theme>
	    @Instantiated let leafBuilder: Instantiator<Leaf>
	}
	@Instantiable public final class Fourth: Instantiable {
	    public init(theme: Theme, leafBuilder: Instantiator<Leaf>) { self.theme = theme; self.leafBuilder = leafBuilder }
	    @Instantiated let theme: Theme
	    @Instantiated let leafBuilder: Instantiator<Leaf>
	}
	"""

	/// `twoWrappersValueAndNilFixture`'s root as rule A lays it out: one function per wrapper, each taking the wrapper, and
	/// one function of the declared form for the `nil` and the value.
	private static let twoWrappersValueAndNilUnderRuleA = """
	extension Root {
	    public convenience init() {
	        func __safeDI_theme() -> Theme {
	            Theme()
	        }
	        func __safeDI_leafBuilder(theme: LazilyInstantiated<Theme>) -> Leaf {
	            let twig = Twig(theme: theme.instance)
	            return Leaf(theme: theme.instance, twig: twig)
	        }
	        func __safeDI_first() -> First {
	            let theme = LazilyInstantiated<Theme>(__safeDI_theme)
	            let leafBuilder = Instantiator<Leaf> {
	                __safeDI_leafBuilder(theme: theme)
	            }
	            return First(theme: theme, leafBuilder: leafBuilder)
	        }
	        let first: First = __safeDI_first()
	        @Sendable nonisolated func __safeDI_theme_() -> Theme {
	            Theme()
	        }
	        func __safeDI_leafBuilder_(theme: SendableLazilyInstantiated<Theme>) -> Leaf {
	            let twig = Twig(theme: theme.instance)
	            return Leaf(theme: theme.instance, twig: twig)
	        }
	        func __safeDI_second() -> Second {
	            let theme = SendableLazilyInstantiated<Theme>(__safeDI_theme_)
	            let leafBuilder = Instantiator<Leaf> {
	                __safeDI_leafBuilder_(theme: theme)
	            }
	            return Second(theme: theme, leafBuilder: leafBuilder)
	        }
	        let second: Second = __safeDI_second()
	        func __safeDI_leafBuilder__(theme: Theme?) -> Leaf {
	            let twig = Twig(theme: theme)
	            return Leaf(theme: theme, twig: twig)
	        }
	        func __safeDI_third() -> Third {
	            let leafBuilder = Instantiator<Leaf> {
	                __safeDI_leafBuilder__(theme: nil)
	            }
	            return Third(leafBuilder: leafBuilder)
	        }
	        let third: Third = __safeDI_third()
	        func __safeDI_fourth() -> Fourth {
	            let theme = Theme()
	            let leafBuilder = Instantiator<Leaf> {
	                __safeDI_leafBuilder__(theme: theme)
	            }
	            return Fourth(theme: theme, leafBuilder: leafBuilder)
	        }
	        let fourth: Fourth = __safeDI_fourth()
	        self.init(first: first, second: second, third: third, fourth: fourth)
	    }
	}
	"""

	private static let innerBuilderShadowingTheOuter = """
	    public convenience init() {
	        func __safeDI_t5Builder(t5: T5?) -> T0 {
	            func __safeDI_t5Builder() -> T5 {
	                T5()
	            }
	            let t5Builder = Instantiator<T5>(__safeDI_t5Builder)
	            return T0(t5: t5, t5Builder: t5Builder)
	        }
	        let t5Builder = Instantiator<T0> {
	            __safeDI_t5Builder(t5: $0)
	        }
	        self.init(t5Builder: t5Builder)
	    }
	"""

	/// A seam's own root whose call of `Inner` fills its hole, as the tree writes it: the fill and its dispatcher nested in
	/// the call's function, the fill handed the stage of the builder its seam passes up.
	private static let fillAndDispatcherInTheCall = """
	    public init(__safeDI_gadgetBuilder: Builder) {
	        let __safeDI_gadgetBuilder_inner = __safeDI_gadgetBuilder.inner(Values())
	        @inline(never) func __safeDI_inner() -> Inner {
	            @inline(never) func __safeDI_widgetBuilder_Inner_widget(__safeDI_inner_widgetBuilder: Stage) -> any Widget {
	                let gadget = __safeDI_inner_widgetBuilder.gadget()
	                return DefaultWidget(gadget: gadget)
	            }
	            @inline(never) func __safeDI_widgetBuilder_Inner(up: Carrier) -> Inner.__safeDI_WidgetCarrier<any Widget> {
	                .init(widget: { __safeDI_widgetBuilder_Inner_widget(__safeDI_inner_widgetBuilder: up.widget()) })
	            }
	            return Inner(__safeDI_widgetBuilder: __safeDI_widgetBuilder_Inner(up: __safeDI_gadgetBuilder_inner))
	        }
	        let inner: Inner = __safeDI_inner()
	        self.init(inner: inner)
	    }
	"""

	/// `fillAndDispatcherInTheCall` as node records lay it out: the fill and its dispatcher declared at the root's top.
	private static let fillAndDispatcherAtTheRootsTop = """
	    public init(__safeDI_gadgetBuilder: Builder) {
	        let __safeDI_gadgetBuilder_inner = __safeDI_gadgetBuilder.inner(Values())
	        @inline(never) func __safeDI_widgetBuilder_Inner_widget(__safeDI_inner_widgetBuilder: Stage) -> any Widget {
	            let gadget = __safeDI_inner_widgetBuilder.gadget()
	            return DefaultWidget(gadget: gadget)
	        }
	        @inline(never) func __safeDI_widgetBuilder_Inner(up: Carrier) -> Inner.__safeDI_WidgetCarrier<any Widget> {
	            .init(widget: { __safeDI_widgetBuilder_Inner_widget(__safeDI_inner_widgetBuilder: up.widget()) })
	        }
	        @inline(never) func __safeDI_inner() -> Inner {
	            return Inner(__safeDI_widgetBuilder: __safeDI_widgetBuilder_Inner(up: __safeDI_gadgetBuilder_inner))
	        }
	        let inner: Inner = __safeDI_inner()
	        self.init(inner: inner)
	    }
	"""

	private static let outerBuilderNamedApart = """
	    public convenience init() {
	        func __safeDI_t5Builder_(t5: T5?) -> T0 {
	            func __safeDI_t5Builder() -> T5 {
	                T5()
	            }
	            let t5Builder = Instantiator<T5>(__safeDI_t5Builder)
	            return T0(t5: t5, t5Builder: t5Builder)
	        }
	        let t5Builder = Instantiator<T0> {
	            __safeDI_t5Builder_(t5: $0)
	        }
	        self.init(t5Builder: t5Builder)
	    }
	"""

	private static let reEnteredPropertyNestingAFreshCopy = """
	    public convenience init() {
	        let service = Service()
	        func __safeDI_lazyT7() -> T2 {
	            func __safeDI_anyT8Builder() -> T1 {
	                func __safeDI_t7Builder() -> T2 {
	                    let anyT8Builder = ErasedInstantiator<(), AnyT1> {
	                        AnyT1(__safeDI_anyT8Builder())
	                    }
	                    return T2(anyT8Builder: anyT8Builder, service: service)
	                }
	                let t7Builder = Instantiator<T2>(__safeDI_t7Builder)
	                return T1(t7Builder: t7Builder)
	            }
	            let anyT8Builder = ErasedInstantiator<(), AnyT1> {
	                AnyT1(__safeDI_anyT8Builder())
	            }
	            return T2(anyT8Builder: anyT8Builder, service: service)
	        }
	        let lazyT7 = LazilyInstantiated<T2>(__safeDI_lazyT7)
	        self.init(lazyT7: lazyT7, service: service)
	    }
	"""

	private static let reEnteredPropertyCallingTheEnclosingFunction = """
	    public convenience init() {
	        let service = Service()
	        func __safeDI_lazyT7() -> T2 {
	            func __safeDI_anyT8Builder() -> T1 {
	                let t7Builder = Instantiator<T2>(__safeDI_lazyT7)
	                return T1(t7Builder: t7Builder)
	            }
	            let anyT8Builder = ErasedInstantiator<(), AnyT1> {
	                AnyT1(__safeDI_anyT8Builder())
	            }
	            return T2(anyT8Builder: anyT8Builder, service: service)
	        }
	        let lazyT7 = LazilyInstantiated<T2>(__safeDI_lazyT7)
	        self.init(lazyT7: lazyT7, service: service)
	    }
	"""

	private static let erasedPlaceWithAFunctionOfItsOwn = """
	    public convenience init() {
	        let t0 = T0()
	        func __safeDI_t1Builder() -> T1 {
	            let t0Alias: T0 = t0 // Declared as T1.t0Alias
	            func __safeDI_t3() -> T3 {
	                T3(t0Alias: t0Alias)
	            }
	            let t3: T3 = __safeDI_t3()
	            func __safeDI_anyT3Builder() -> T3 {
	                T3(t0Alias: t0Alias)
	            }
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            return T1(t3: t3, anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	        self.init(t0: t0, t1Builder: t1Builder)
	    }
	"""

	private static let erasedPlaceCallingItsTwinsFunction = """
	    public convenience init() {
	        let t0 = T0()
	        func __safeDI_t1Builder() -> T1 {
	            let t0Alias: T0 = t0 // Declared as T1.t0Alias
	            func __safeDI_t3() -> T3 {
	                T3(t0Alias: t0Alias)
	            }
	            let t3: T3 = __safeDI_t3()
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_t3())
	            }
	            return T1(t3: t3, anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	        self.init(t0: t0, t1Builder: t1Builder)
	    }
	"""

	/// Node records’ text for a root that builds `Office`, which takes `tag` only if available, and whose cycle builds
	/// `Office` again beneath `Middle`, under another place: one function a variant.
	/// Records that write the root's office in one `@Sendable` function also called by its builder, where the tree writes
	/// a function for each.
	private static let sendableVariantRecords = """
	extension Root {
	    public convenience init() {
	        let logger = Logger()
	        @Sendable nonisolated func __safeDI_office(tag: Tag?, officeBuilder: SendableInstantiator<Office>?) -> Office {
	            let builder: SendableInstantiator<Office>? = officeBuilder
	            return Office(tag: tag, logger: logger, builder: builder)
	        }
	        let officeBuilder = SendableInstantiator<Office> {
	            __safeDI_office(tag: nil, officeBuilder: nil)
	        }
	        let office: Office = __safeDI_office(tag: Tag(), officeBuilder: officeBuilder)
	        self.init(office: office)
	    }
	}
	"""

	private static let sendableVariantTree = """
	extension Root {
	    public convenience init() {
	        let logger = Logger()
	        @Sendable nonisolated func __safeDI_officeBuilder() -> Office {
	            Office(tag: nil, logger: logger, builder: nil)
	        }
	        let officeBuilder = SendableInstantiator<Office>(__safeDI_officeBuilder)
	        let tag = Tag()
	        @Sendable nonisolated func __safeDI_office(tag: Tag) -> Office {
	            let builder: SendableInstantiator<Office>? = officeBuilder
	            return Office(tag: tag, logger: logger, builder: builder)
	        }
	        let office: Office = __safeDI_office(tag: tag)
	        self.init(office: office)
	    }
	}
	"""

	/// A root whose lazy T2 builds itself again through a back-edge to its own function, where a builder of T2 has a
	/// `@Sendable` twin.
	private static let backEdgeTree = """
	extension Root1 {
	    public convenience init() {
	        let service = Service()
	        let t1 = T3()
	        @Sendable nonisolated func __safeDI_t2Builder() -> T2 {
	            let t4Builder = SendableInstantiator<T4>(__safeDI_t4Builder)
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	            return T2(t4Builder: t4Builder, t2Builder: t2Builder, t1: t1)
	        }
	        @Sendable nonisolated func __safeDI_t4Builder() -> T4 {
	            T4(t4: nil, service: service)
	        }
	        let t2Builder = SendableInstantiator<T2>(__safeDI_t2Builder)
	        let t4_T2 = Leaf()
	        let t1_T3 = Leaf()
	        func __safeDI_lazyT2() -> T2 {
	            let t4Builder = SendableInstantiator<T4>(__safeDI_t4Builder)
	            let t2Builder = Instantiator<T2>(__safeDI_lazyT2)
	            return T2(t4Builder: t4Builder, t2Builder: t2Builder, t1: t1)
	        }
	        let lazyT2 = LazilyInstantiated<T2>(__safeDI_lazyT2)
	        func __safeDI_t4Builder_() -> T3 {
	            T3()
	        }
	        let t4Builder = Instantiator<T3>(__safeDI_t4Builder_)
	        self.init(t2Builder: t2Builder, t4_T2: t4_T2, t1_T3: t1_T3, lazyT2: lazyT2, t4Builder: t4Builder, service: service, t1: t1)
	    }
	}
	"""

	/// Records that hand one function, written with `officeAttributes`, to an erased and a sendable builder.
	private static func sharedBuilderRecords(officeAttributes: String) -> String {
		"""
		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_holder() -> Holder {
		            \(officeAttributes)func __safeDI_office() -> Office {
		                Office()
		            }
		            let erased = ErasedInstantiator<Office>(__safeDI_office)
		            let sendable = SendableInstantiator<Office>(__safeDI_office)
		            return Holder(erased: erased, sendable: sendable)
		        }
		        let holder: Holder = __safeDI_holder()
		        self.init(holder: holder)
		    }
		}
		"""
	}

	private static let sharedBuilderTree = """
	extension Root {
	    public convenience init() {
	        @Sendable nonisolated func __safeDI_holder() -> Holder {
	            func __safeDI_erased() -> Office {
	                Office()
	            }
	            let erased = ErasedInstantiator<Office>(__safeDI_erased)
	            @Sendable nonisolated func __safeDI_sendable() -> Office {
	                Office()
	            }
	            let sendable = SendableInstantiator<Office>(__safeDI_sendable)
	            return Holder(erased: erased, sendable: sendable)
	        }
	        let holder: Holder = __safeDI_holder()
	        self.init(holder: holder)
	    }
	}
	"""

	private static let reenteredVariantRecords = """
	extension Root {
	    public convenience init() {
	        let logger = Logger()
	        func __safeDI_office(tag: Tag?, logger: Logger) -> Office {
	            let ownerBuilder = Instantiator<Owner> {
	                __safeDI_ownerBuilder(tag: tag, logger: logger)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(tag: $0, logger: logger)
	            }
	            return Office(ownerBuilder: ownerBuilder, screenBuilder: screenBuilder, tag: tag, logger: logger)
	        }
	        func __safeDI_ownerBuilder(tag: Tag?, logger: Logger) -> Owner {
	            let service: Service = __safeDI_service(tag: tag, logger: logger)
	            return Owner(service: service)
	        }
	        func __safeDI_service(tag: Tag?, logger: Logger) -> Service {
	            let middle: Middle = __safeDI_middle(tag: tag)
	            return Service(middle: middle, tag: tag, logger: logger)
	        }
	        func __safeDI_middle(tag: Tag?) -> Middle {
	            let logger = Logger()
	            let officeBuilder = Instantiator<Office> {
	                __safeDI_office(tag: tag, logger: logger)
	            }
	            let relayBuilder = Instantiator<Relay> {
	                __safeDI_relayBuilder(tag: tag)
	            }
	            return Middle(logger: logger, officeBuilder: officeBuilder, relayBuilder: relayBuilder)
	        }
	        func __safeDI_screenBuilder(tag: Tag, logger: Logger) -> Screen {
	            let service: Service = __safeDI_service(tag: tag, logger: logger)
	            return Screen(tag: tag, service: service)
	        }
	        func __safeDI_relayBuilder(tag: Tag?) -> Relay {
	            let logger = Logger()
	            let officeBuilder = Instantiator<Office> {
	                __safeDI_office(tag: tag, logger: logger)
	            }
	            return Relay(logger: logger, officeBuilder: officeBuilder)
	        }
	        let office: Office = __safeDI_office(tag: nil, logger: logger)
	        self.init(logger: logger, office: office)
	    }
	}
	"""

	/// The tree’s text for the same root, 2.4.5’s: the root’s `__safeDI_office()` apart, and the builders’ functions once
	/// per path.
	private static let reenteredVariantTree = """
	extension Root {
	    public convenience init() {
	        let logger = Logger()
	        func __safeDI_ownerBuilder(tag: Tag?, logger: Logger) -> Owner {
	            let service: Service = __safeDI_service(tag: tag, logger: logger)
	            return Owner(service: service)
	        }
	        func __safeDI_service(tag: Tag?, logger: Logger) -> Service {
	            let middle: Middle = __safeDI_middle(tag: tag)
	            return Service(middle: middle, tag: tag, logger: logger)
	        }
	        func __safeDI_middle(tag: Tag?) -> Middle {
	            let logger = Logger()
	            let officeBuilder = Instantiator<Office> {
	                __safeDI_officeBuilder(tag: tag, logger: logger)
	            }
	            let relayBuilder = Instantiator<Relay> {
	                __safeDI_relayBuilder(tag: tag)
	            }
	            return Middle(logger: logger, officeBuilder: officeBuilder, relayBuilder: relayBuilder)
	        }
	        func __safeDI_officeBuilder(tag: Tag?, logger: Logger) -> Office {
	            let ownerBuilder = Instantiator<Owner> {
	                __safeDI_ownerBuilder(tag: tag, logger: logger)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(tag: $0, logger: logger)
	            }
	            return Office(ownerBuilder: ownerBuilder, screenBuilder: screenBuilder, tag: tag, logger: logger)
	        }
	        func __safeDI_screenBuilder(tag: Tag, logger: Logger) -> Screen {
	            let service: Service = __safeDI_service(tag: tag, logger: logger)
	            return Screen(tag: tag, service: service)
	        }
	        func __safeDI_relayBuilder(tag: Tag?) -> Relay {
	            let logger = Logger()
	            let officeBuilder = Instantiator<Office> {
	                __safeDI_officeBuilder(tag: tag, logger: logger)
	            }
	            return Relay(logger: logger, officeBuilder: officeBuilder)
	        }
	        func __safeDI_screenBuilder_(tag: Tag, logger: Logger) -> Screen {
	            let service: Service = __safeDI_service_(tag: tag, logger: logger)
	            return Screen(tag: tag, service: service)
	        }
	        func __safeDI_service_(tag: Tag?, logger: Logger) -> Service {
	            let middle: Middle = __safeDI_middle_(tag: tag)
	            return Service(middle: middle, tag: tag, logger: logger)
	        }
	        func __safeDI_middle_(tag: Tag?) -> Middle {
	            let logger = Logger()
	            let officeBuilder = Instantiator<Office> {
	                __safeDI_officeBuilder_(tag: tag, logger: logger)
	            }
	            let relayBuilder = Instantiator<Relay> {
	                __safeDI_relayBuilder_(tag: tag)
	            }
	            return Middle(logger: logger, officeBuilder: officeBuilder, relayBuilder: relayBuilder)
	        }
	        func __safeDI_officeBuilder_(tag: Tag?, logger: Logger) -> Office {
	            let ownerBuilder = Instantiator<Owner> {
	                __safeDI_ownerBuilder_(logger: logger, tag: tag)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder_(tag: $0, logger: logger)
	            }
	            return Office(ownerBuilder: ownerBuilder, screenBuilder: screenBuilder, tag: tag, logger: logger)
	        }
	        func __safeDI_ownerBuilder_(logger: Logger, tag: Tag?) -> Owner {
	            let service: Service = __safeDI_service_(tag: tag, logger: logger)
	            return Owner(service: service)
	        }
	        func __safeDI_relayBuilder_(tag: Tag?) -> Relay {
	            let logger = Logger()
	            let officeBuilder = Instantiator<Office> {
	                __safeDI_officeBuilder_(tag: tag, logger: logger)
	            }
	            return Relay(logger: logger, officeBuilder: officeBuilder)
	        }
	        func __safeDI_office() -> Office {
	            let ownerBuilder = Instantiator<Owner> {
	                __safeDI_ownerBuilder(tag: nil, logger: logger)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder_(tag: $0, logger: logger)
	            }
	            return Office(ownerBuilder: ownerBuilder, screenBuilder: screenBuilder, tag: nil, logger: logger)
	        }
	        let office: Office = __safeDI_office()
	        self.init(logger: logger, office: office)
	    }
	}
	"""
}
