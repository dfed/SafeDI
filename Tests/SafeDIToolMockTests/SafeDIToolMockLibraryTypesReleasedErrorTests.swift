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

/// The errors of apps whose mocks build library types or types of another module inline, compared in full with what
/// published SafeDI 2.4.6 reported for the same app, for the mock code of 2.4.7.
struct SafeDIToolMockLibraryTypesReleasedErrorTests: ~Copyable {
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

	/// Two modules declare a public type of one name, and the mock’s tree holds both.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsReleasedDuplicateNameError_whenMockHoldsPublicTypesOfOneNameFromTwoModules(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedError(from: .bothPublic, order: order) { path in
			"""
			\(path("Cards")):12:1: error: `Badge` is declared in modules `Cards` and `Labels`. SafeDI tells apart by name the @Instantiable types a module can name. Rename one.
			\(path("Labels")):12:1: error: `Badge` is declared in modules `Cards` and `Labels`. SafeDI tells apart by name the @Instantiable types a module can name. Rename one.
			"""
		}
	}

	/// Two modules declare one type name, and the mock’s tree builds the one it has no access to.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsReleasedAccessError_whenMockBuildsOtherModulesHiddenTypeOfItsOwnTypesName(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedError(from: .oneHiddenBuilt, order: order) { path in
			"""
			\(path("Cards")):4:5: error: `Card`’s initializer is `internal`, so the mock of `Screen`, generated in module `Mid`, another module of the same package, cannot call it in the code SafeDI generates. Make the initializer `package` to fix, or give `Card` a public mock: `generateMock: .public`, or a hand-written public `mock`.
			\(path("Cards")):4:5-4:5: fixit: package 
			\(path("Cards")):13:1: error: `Cards.Badge` is `internal`, so the mock of `Screen`, generated in module `Mid`, another module of the same package, cannot construct it in the code SafeDI generates. Give `Card` a public mock: `generateMock: .public`, or a hand-written public `mock`. Making `Cards.Badge` `package` instead also needs a new name, if module `Mid` can then name another type called `Badge`.
			"""
		}
	}

	/// A plain lazy value is declared above a loop, and a thread-safe builder stands between it and its reader in the second
	/// round. The library type’s own tree reports it.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsReleasedLazyValueError_whenLoopThroughLibraryTypeReadsPlainLazyValueBeneathThreadSafeBuilder(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedError(from: .errorLoopLibraryType, order: order) { path in
			switch order {
			case .declared:
				"""
				\(path("Feature")):31:5: error: @Received property `clock: Clock` cannot be received inside a `@Sendable` function in chain: Hall -> Row -> Menu -> Row. SafeDI builds `menuBuilder: Instantiator<Menu>` on `Row` in a `@Sendable` function (a `@Sendable` builder function in the tree of `Menu` builds it again), which cannot capture `clock: LazilyInstantiated<Clock>` on `Hall`, because `LazilyInstantiated<Clock>` is not `Sendable`. Declare `clock` on `Hall` as `SendableLazilyInstantiated<Clock>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Clock`, to be `Sendable`. Or, where it need not be `Sendable`, declare the wrapper in the tree of `Menu` that builds `Menu` again as the wrapper of the same kind that is not `Sendable`.
				\(path("Feature")):19:5: note: `clock: LazilyInstantiated<Clock>` is declared here
				"""
			case .reversed:
				"""
				\(path("Feature")):33:5: error: @Received property `clock: Clock` cannot be received inside a `@Sendable` function in chain: Hall -> Row -> Menu -> Row. SafeDI builds `menuBuilder: Instantiator<Menu>` on `Row` in a `@Sendable` function (a `@Sendable` builder function in the tree of `Menu` builds it again), which cannot capture `clock: LazilyInstantiated<Clock>` on `Hall`, because `LazilyInstantiated<Clock>` is not `Sendable`. Declare `clock` on `Hall` as `SendableLazilyInstantiated<Clock>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Clock`, to be `Sendable`. Or, where it need not be `Sendable`, declare the wrapper in the tree of `Menu` that builds `Menu` again as the wrapper of the same kind that is not `Sendable`.
				\(path("Feature")):21:5: note: `clock: LazilyInstantiated<Clock>` is declared here
				"""
			}
		}
	}

	/// The same loop in another module than the mock that reaches it. Before, the mock built it, with a lazy value made early.
	@Test(arguments: MockLibraryTypesApplication.PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsReleasedLazyValueError_whenOtherModulesLoopReadsPlainLazyValueBeneathThreadSafeBuilder(order: MockLibraryTypesApplication.PropertyOrder) async throws {
		try await expectReleasedError(from: .errorLoopOtherModule, order: order) { path in
			switch order {
			case .declared:
				"""
				\(path("Feature")):21:5: error: @Received property `clock: Clock` cannot be received inside a `@Sendable` function in chain: House -> Hall -> Row -> Menu -> Row. SafeDI builds `menuBuilder: Instantiator<Menu>` on `Row` in a `@Sendable` function (a `@Sendable` builder function in the tree of `Menu` builds it again), which cannot capture `clock: LazilyInstantiated<Clock>` on `Hall`, because `LazilyInstantiated<Clock>` is not `Sendable`. Declare `clock` on `Hall` as `SendableLazilyInstantiated<Clock>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Clock`, to be `Sendable`.
				\(path("Feature")):9:5: note: `clock: LazilyInstantiated<Clock>` is declared here
				"""
			case .reversed:
				"""
				\(path("Feature")):23:5: error: @Received property `clock: Clock` cannot be received inside a `@Sendable` function in chain: House -> Hall -> Row -> Menu -> Row. SafeDI builds `menuBuilder: Instantiator<Menu>` on `Row` in a `@Sendable` function (a `@Sendable` builder function in the tree of `Menu` builds it again), which cannot capture `clock: LazilyInstantiated<Clock>` on `Hall`, because `LazilyInstantiated<Clock>` is not `Sendable`. Declare `clock` on `Hall` as `SendableLazilyInstantiated<Clock>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Clock`, to be `Sendable`.
				\(path("Feature")):11:5: note: `clock: LazilyInstantiated<Clock>` is declared here
				"""
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects a module of `application` to be refused with `expected`, which is given the path of a module's file.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectReleasedError(from application: MockLibraryTypesApplication, order: MockLibraryTypesApplication.PropertyOrder, expected: (_ path: (_ moduleName: String) -> String) -> String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: application.moduleFixtures(order: order), integration: .moduleInfo, filesToDelete: &filesToDelete, sourceLocation: sourceLocation)
			Issue.record("The app was generated", sourceLocation: sourceLocation)
		} catch let error as SafeDIToolMultiModuleTestError {
			let expected = expected { moduleName in error.fixtures[moduleName]?["Types.swift"] ?? "no module \(moduleName)" }
			#expect(expected == "\(error.underlyingError)", sourceLocation: sourceLocation)
		}
	}
}
