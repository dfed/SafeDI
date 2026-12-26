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
import SwiftParser
import SwiftSyntax

/// Context for mock code generation, consumed by the mock root when emitting the
/// `mock()` method and its conditional-compilation wrapper.
struct MockContext {
	/// The conditional compilation flag for wrapping mock output (e.g. "DEBUG").
	let mockConditionalCompilation: String?
	/// The hand-written mock a flat parameter of `mock()` of each type defaults to (see `FlatParameterMockDefault`).
	let flatParameterMockDefaults: [TypeDescription: FlatParameterMockDefault]
	/// Globally-computed feedback arc set (see
	/// `DependencyTreeGenerator.computeCycleEdges`). Alphabetical-DFS
	/// selection makes every root walking the same graph agree on which
	/// back-edges are pruned — required because shared
	/// `SafeDIMockConfiguration` structs are emitted once per type and
	/// must have a consistent shape regardless of which root is being
	/// generated. Consumed by both struct generation and override-path
	/// navigation inside `mock()` bodies.
	///
	/// Contrast with a scope's `isPropertyCycle`, which is a
	/// per-root syntactic flag and differs between roots for the same
	/// underlying cycle.
	let cycleEdges: Set<CycleEdge>
	/// For each concrete type with a hand-written mock, the mock's default-valued parameters. A type's
	/// `SafeDIMockConfiguration` takes its defaults from them (`generateConfigurationStruct`), and a property
	/// built with `init` beneath a pruned edge passes the struct's default for each of them
	/// (`MockLowering.argumentsSurfacedWithoutOverride(of:usesMockInitializer:handWrittenDefaults:)`).
	let handWrittenMockDefaultParameters: [TypeDescription: [DefaultParameter]]
	/// The concrete types whose `SafeDIMockConfiguration` is `@Sendable`-typed, from
	/// `TypeFactsSendableConfigurations` across every root. Such a struct stores each labeled
	/// default-valued parameter as a `@Sendable` closure, which the mock body calls where it builds the type,
	/// so the body must know which structs do (`resolveBuilderArguments`).
	let sendableConfigurationTypeNames: Set<String>
	/// What the module's public mocks share, when the module generates one (`generateMock: .public`).
	let publicMockContext: PublicMockContext?
	/// The public mocks other modules generate, by type, whose declarations decide which places of one the mock builds
	/// inline are holes of its module (`ScopeGenerator.holeBuildersByInlinePlace(in:buildersByFamily:foreignPublicMocks:)`).
	let foreignPublicMocks: [TypeDescription: SeamResolution.ForeignPublicMock]
	/// The types among `foreignPublicMocks` whose public mocks the module's mock trees call, which no tree builds inline
	/// (`DependencyTreeGenerator.publicMockCalls(in:foreignPublicMockPlans:)`).
	let foreignPublicMockTypesCalled: Set<TypeDescription>
	/// The call parts of the module's filled calls of other modules' public mocks, made once for the module, which each
	/// mock root's world reads rather than makes (`MockWorldsGraph.callParts`); empty where the module builds no mock
	/// worlds' graph. Set again only in the driver's serial phase, once the first roots of its shared calls spelled their
	/// fills' functions (`MockWorldsCallParts.store(fillFunctionCode:for:of:)`).
	var publicMockCallParts: MockWorldsCallParts
	/// The facts of every record the driver's serial phase reached in the module's mock graphs, frozen, which each
	/// root's lowering reads rather than makes again (`TypeFactsRecordFacts.ByRecord.init(reading:)`). It holds those
	/// records and their facts for as long as the context lives, which ends with the mock pass.
	let moduleRecordFacts: TypeFactsRecordFacts.ByRecord.Frozen
	/// The answers for the loops of types built two ways that the module's public mocks hold, made once for each way a loop
	/// is written and entered, whatever the number of mocks that hold it so (`LoopReentryPlan`).
	let loopReentries: LoopReentryAnswers
	/// The bodies of the types the module's mocks build, which every mock root is written from; `nil` where the module
	/// holds something they do not build yet, and each root is laid out from its node records.
	let typeBodies: MockTypeBodies?
}
