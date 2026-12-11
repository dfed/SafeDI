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

/// What a test observes of the imports of a module's laid-out mock roots, where it sets `observer`: each clean root's file
/// imports what its own text uses, and the file that hosts a home imports what the home's text uses
/// (`MockWorldsSharing.imports(ofCleanMockedType:calledHomeRows:homes:rowsDeclaration:rowsVisited:)`, `importsOfHostedRows(_:homes:)`),
/// where it once imported every shared declaration beneath its frontiers (`importsBeneathFrontiers(ofCleanMockedType:)`).
/// The test's oracle checks that no file gains an import its walk lacked, and that a caller's file with the files of the
/// homes it reaches imports at least what its walk did. Only a test sets it.
public enum MockFileImportsObservation {
	/// Handed each module's report, where set. Only a test sets it.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable ([MockFileImports]) -> Void>?

	/// Hands `observer` the report of the module's laid-out mock roots, `laidOutRoots`, whose files are `generatedRoots`,
	/// where it is set.
	static func report(sharing: MockWorldsSharing?, homes: MockHomes?, laidOutRoots: [(instantiable: Instantiable, unbuilt: UnbuiltMockRoot, lowered: MockLowering.Result, ownImportsOfTopGraph: MockWorldsSharing.OwnImportsOfTopGraph?)], homeTextsByHost: [TypeDescription: [(type: TypeDescription, text: String, rows: [Int32])]], generatedRoots: [DependencyTreeGenerator.GeneratedRoot], mockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault]) {
		guard let observer, let sharing else { return }
		var hostByRow = [Int32: TypeDescription]()
		for (host, texts) in homeTextsByHost {
			for text in texts {
				if let row = text.rows.first {
					hostByRow[row] = host
				}
			}
		}
		var fulfillersByType = [TypeDescription: Set<FulfillerImports.Fulfiller>]()
		for root in generatedRoots {
			fulfillersByType[root.typeDescription] = root.fulfillers
		}
		var reports = [MockFileImports]()
		for root in laidOutRoots {
			let mockedType = root.instantiable.concreteInstantiable
			guard let beneathFrontiers = sharing.importsBeneathFrontiers(ofCleanMockedType: mockedType, ownImportsOfTopGraph: root.ownImportsOfTopGraph), let after = fulfillersByType[mockedType] else { continue }
			// The hosts of the homes the root calls, and of those they call in turn.
			var hosts = Set<TypeDescription>()
			var isReached = Set<Int32>()
			var pending = root.lowered.calledHomeRows
			while let row = pending.popLast() {
				guard isReached.insert(row).inserted else { continue }
				if let host = hostByRow[row] {
					hosts.insert(host)
				}
				pending += homes?.declarationByRow[row]?.calledRows ?? []
			}
			hosts.remove(mockedType)
			reports.append(MockFileImports(
				mockedType: mockedType.asSource,
				before: Set(beneathFrontiers.union(root.unbuilt.fulfillersOfMockOutsideTree(of: root.instantiable, mockDefaults: mockDefaults)).map(\.line)),
				after: Set(after.map(\.line)),
				hosts: hosts.sorted().map { (type: $0.asSource, imports: Set(fulfillersByType[$0, default: []].map(\.line))) },
			))
		}
		observer(reports.sorted { $0.mockedType < $1.mockedType })
	}
}

/// One laid-out mock root's imports (`MockFileImportsObservation`), each a fulfiller's line (`FulfillerImports.Fulfiller.line`).
public struct MockFileImports: Sendable {
	/// The mocked type, as its extension spells it.
	public let mockedType: String
	/// What the root's file imported when it walked every shared declaration beneath its frontiers.
	public let before: Set<String>
	/// What the root's file imports.
	public let after: Set<String>
	/// The files that host the homes the root reaches through home calls, other than its own, each with what it imports.
	public let hosts: [(type: String, imports: Set<String>)]
}
