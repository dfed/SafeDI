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

import SafeDICore
import Synchronization

/// The elements the steps of `steps` count while a run is observed through `observer`, added as they are recorded, with
/// no stream and no lock. A test that drains an `AsyncStream` of `GenerationWork` once `generate` returns can spin
/// forever on Linux: Swift 6.2.3 hung in `AsyncStream._Storage.next()`, inside `removeFirst()`, in
/// `swift_getGenericMetadata`, on every run of the mock-of-mock growth tests of `SafeDIToolDeepTreeTests` at one commit.
@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
public final class GenerationWorkCount: Sendable {
	public init(of steps: Set<GenerationWork.Step>) {
		self.steps = steps
	}

	/// The observer to bind `GenerationWork.$observer` to.
	public var observer: TaskLocalFunction<@Sendable (GenerationWork) -> Void> {
		TaskLocalFunction { [self] work in
			if steps.contains(work.step) {
				count.add(work.elementCount, ordering: .relaxed)
			}
		}
	}

	/// The elements counted so far. Read it after the observed run returns.
	public var elementCount: Int {
		count.load(ordering: .sequentiallyConsistent)
	}

	private let steps: Set<GenerationWork.Step>
	private let count = Atomic<Int>(0)
}

/// What a step recorded: its elements and how many times it recorded them.
public struct GenerationWorkRecord: Sendable {
	public let step: GenerationWork.Step
	public let elementCount: Int
	public let timesRecorded: Int
}

/// The elements each step counts while a run is observed through `observer`, one pair of atomic counts a step, with no
/// stream and no lock: for a test that reads the work of several steps apart. `recorded` holds a total for each step
/// recorded at least once, in the order of `GenerationWork.Step.allCases`, so a loop that added up a stream's elements by
/// step reads the same sums from it. (Why there is no stream is said on `GenerationWorkCount`.)
@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
public final class GenerationWorkTotals: Sendable {
	public init() {
		var counts = [GenerationWork.Step: StepCount]()
		for step in GenerationWork.Step.allCases {
			counts[step] = StepCount()
		}
		self.counts = counts
	}

	/// The observer to bind `GenerationWork.$observer` to.
	public var observer: TaskLocalFunction<@Sendable (GenerationWork) -> Void> {
		TaskLocalFunction { [self] work in
			if let count = counts[work.step] {
				count.timesRecorded.add(1, ordering: .relaxed)
				count.elementCount.add(work.elementCount, ordering: .relaxed)
			}
		}
	}

	/// A total for each step recorded so far. Read it after the observed run returns.
	public var recorded: [GenerationWorkRecord] {
		GenerationWork.Step.allCases.compactMap { step in
			guard let count = counts[step], count.timesRecorded.load(ordering: .sequentiallyConsistent) > 0 else {
				return nil
			}
			return GenerationWorkRecord(step: step, elementCount: count.elementCount.load(ordering: .sequentiallyConsistent), timesRecorded: count.timesRecorded.load(ordering: .sequentiallyConsistent))
		}
	}

	private final class StepCount: Sendable {
		let timesRecorded = Atomic<Int>(0)
		let elementCount = Atomic<Int>(0)
	}

	private let counts: [GenerationWork.Step: StepCount]
}

/// Each record of the steps of `steps` while a run is observed through `observer`, in the order they claimed a slot, with
/// no stream and no lock: for a test that reads what each record counted, not only their sum. Each record takes the next
/// of `capacity` slots, each slot a pair of atomics; reading `recorded` traps when more records came than there are
/// slots, so a test never reads a list cut short.
@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
public final class GenerationWorkLog: Sendable {
	public init(of steps: Set<GenerationWork.Step>, capacity: Int = 1_024) {
		var positions = [GenerationWork.Step: Int]()
		for (position, step) in GenerationWork.Step.allCases.enumerated() where steps.contains(step) {
			positions[step] = position
		}
		self.positions = positions
		slots = (0..<capacity).map { _ in Slot() }
	}

	/// The observer to bind `GenerationWork.$observer` to.
	public var observer: TaskLocalFunction<@Sendable (GenerationWork) -> Void> {
		TaskLocalFunction { [self] work in
			if let position = positions[work.step] {
				let index = claimed.add(1, ordering: .relaxed).oldValue
				if index < slots.count {
					slots[index].elementCount.store(work.elementCount, ordering: .relaxed)
					slots[index].stepPosition.store(position, ordering: .releasing)
				}
			}
		}
	}

	/// Each record so far, in the order they claimed their slots. Read it after the observed run returns.
	public var recorded: [GenerationWorkRecord] {
		let count = claimed.load(ordering: .sequentiallyConsistent)
		precondition(count <= slots.count, "\(count) records came for \(slots.count) slots: give GenerationWorkLog a larger capacity")
		let steps = GenerationWork.Step.allCases
		return slots[0..<count].map { slot in
			let position = slot.stepPosition.load(ordering: .acquiring)
			precondition(position >= 0, "A record claimed a slot and has not filled it: read GenerationWorkLog after the observed run returns")
			return GenerationWorkRecord(step: steps[steps.index(steps.startIndex, offsetBy: position)], elementCount: slot.elementCount.load(ordering: .relaxed), timesRecorded: 1)
		}
	}

	private final class Slot: Sendable {
		let stepPosition = Atomic<Int>(-1)
		let elementCount = Atomic<Int>(0)
	}

	private let positions: [GenerationWork.Step: Int]
	private let slots: [Slot]
	private let claimed = Atomic<Int>(0)
}
