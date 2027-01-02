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

/// What mocks and libraries hold where one name, function or level of a module’s generated code stands for two things, or
/// serves two mocks. Each app is compiled in Swift 6 mode with its generated code and a program that prints what it built,
/// and the print is compared with 2.4.6’s, which is written in the test. No test reads the generator’s own text. Under
/// `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and every test passes without judging.
struct SafeDIToolMockSharedNamesReleasedValueTests: ~Copyable {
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

	/// The builder of a called mock’s place reaches that mock alone.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesTypeItsOwnValue_whenBuilderIsForPlaceOfAnotherModulesMock(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .placeOfCalledMockBesideTypeThatBuildsItItself,
			order: order,
			printed: """
			rug: true
			sorter: false
			panel’s sorter: false
			""",
		)
	}

	/// Both ways to one type are built, each by its own function.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsSharedType_whenTwoMocksHoldItAsItselfAndAsItsProtocol(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .sharedTypeBuiltAsItselfAndAsItsProtocol,
			order: order,
			printed: """
			one: 102 202
			two: 102 202
			""",
		)
	}

	/// Each mock takes its value under the name of the type its own property names.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesParameterByItsOwnMocksType_whenAnotherMockHoldsTheLabelAsAnotherType(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .unprovidedServicesNamedApartInTwoMocks,
			order: order,
			printed: """
			alpha: first
			beta: second
			""",
		)
	}

	/// Both wrappers reach the type that reads them, though one type beneath the mock declares a wrapper’s name.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesItsWrapperApart_whenOneOfNineTypesDeclaresThatName(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .nameOfMocksWrapperDeclaredByOneOfNineTypes,
			order: order,
			printed: """
			lamp: true
			fan: true
			""",
		)
	}

	/// The fill beneath each library holds that library’s own value and the caller’s others.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func library_handsFillItsOwnValue_whenTwoLibrariesOfOneCallerEachForwardAnother(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .twoLibrariesWhoseFillsTakeTheirOwnValue,
			order: order,
			printed: """
			first: true true true
			second: true true true
			""",
		)
	}

	/// The function that both mocks call takes the builder’s value, not what makes it. The type’s own
	/// `mock` takes its arguments in the order of its properties.
	@Test(arguments: ["actor A: Instantiable", "final class A: Instantiable, @unchecked Sendable"].flatMap { declaration in
		MockLibraryTypesApplication.SharedTypeForm.allCases.map { (declaration: declaration, form: $0) }
	}, MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTypeByItsOwnMock_whenTwoMocksShareTheTypesAboveIt(shared: (declaration: String, form: MockLibraryTypesApplication.SharedTypeForm), order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .sharedTypeWhoseOwnMockTakesBuilder(declaredAs: shared.declaration, heldAs: shared.form, order: order),
			order: order,
			printed: """
			one: A
			two: A
			""",
		)
	}

	/// An override under a name that Swift reads as a keyword compiles and is used.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsOverride_whenMemberOfLoopIsNamedByKeyword(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .membersNamedByKeywordsInLoop,
			order: order,
			printed: """
			default: own
			passed: the test’s
			set: the entry’s
			""",
		)
	}

	/// What the mock is passed comes before the entry, and the entry before what the mock builds.
	@Test(arguments: [
		(MockLibraryTypesApplication.Label.defaultKeyword, MockLibraryTypesApplication.Label.selfType),
		(.plain, .defaultKeyword),
		(.plain, .initializer),
		(.plain, .metatype),
		(.plain, .rawIdentifier),
		(.metatype, .initializer),
	], MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesOutPassedBuilder_whenLabelsInLoopAreKeywords(labels: (builder: MockLibraryTypesApplication.Label, member: MockLibraryTypesApplication.Label), order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publicMockTakingBuilder(labeled: labels.builder, besideMemberLabeled: labels.member),
			order: order,
			printed: """
			own: own, made, made
			set: the test’s, the entry’s, the entry’s
			passed: passed
			""",
		)
	}

	/// What the mock is passed comes before the entry where the builder’s label is `self` too.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesOutPassedBuilder_whenItsLabelIsSelf(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .publicMockTakingBuilderLabeledSelf,
			order: order,
			printed: """
			own: own, made, made
			set: the test’s, the entry’s, the entry’s
			passed: passed
			""",
		)
	}

	/// The loop through the place is built, round after round.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsLoopThroughPlace_whenCalledMockAboveItForwardsValueItDoesNotHold(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .libraryPlaceBeneathCalledMockThatForwardsValue,
			order: order,
			printed: """
			shelf: Harbor
			next: Loader
			""",
		)
	}

	/// The caller’s one builder fills both places, and the lazy one is made when it is read.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_fillsLazyPlace_whenAnotherCalledMockHoldsThePlaceAsBuilder(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .placeHeldLazilyByOneMockAndAsBuilderByAnother,
			order: order,
			printed: """
			lazy: RealHole
			built: RealHole
			""",
		)
	}

	/// A passed builder comes first where no override can stand before it. 2.4.6 generates a mock here that doesn’t compile.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_usesPassedBuilder_whenItsLoopRunsThroughCalledMockThatNothingOverrides(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectPrint(
			of: .loopThroughCalledMockThatNothingOverrides,
			order: order,
			printed: """
			made: true true
			passed: true true
			set: true true
			handed: true
			""",
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectPrint(of application: MockLibraryTypesApplication, order: MockLibraryTypesApplication.PropertyOrder, printed expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let modules = application.moduleFixtures(order: order)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(output: output, modules: modules),
			running: application.program(order: order),
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == expected + "\n", sourceLocation: sourceLocation)
	}
}
