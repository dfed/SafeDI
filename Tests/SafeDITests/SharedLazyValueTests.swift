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
@testable import SafeDI

struct SharedLazyValueTests {
	@Test
	func init_createsNothing() {
		let creations = Counter()
		_ = __safeDI_SharedLazyValue { BuiltProduct(countedBy: creations) }
		#expect(creations.number == 0)
	}

	@Test
	func instance_returnsSameObjectEachTime() {
		let systemUnderTest = __safeDI_SharedLazyValue { BuiltProduct(countedBy: Counter()) }
		#expect(systemUnderTest.instance === systemUnderTest.instance)
	}

	@Test
	@available(*, deprecated, message: "Its value isn’t `Sendable`, which the initializer it calls warns of.")
	func instance_returnsSameObjectEachTime_whenItsTypeIsNotSendable() {
		let systemUnderTest = __safeDI_SharedLazyValue { ProductThatIsNotSendable() }
		#expect(systemUnderTest.instance === systemUnderTest.instance)
	}

	@Test
	func instance_isCreatedOnce_whenReadFromManyThreadsAfterItsFirstRead() {
		let creations = Counter()
		let systemUnderTest = __safeDI_SharedLazyValue { BuiltProduct(countedBy: creations) }
		let instances = Instances()
		instances.append(systemUnderTest.instance)
		onThreads(16) { _ in instances.append(systemUnderTest.instance) }
		#expect(instances.areOneObject)
		#expect(creations.number == 1)
	}

	@Test(arguments: 0..<20)
	func instance_isOneObjectForEveryThread_whenEachThreadCreatesOneAtTheSameMoment(_: Int) {
		let creations = Counter()
		let gate = Gate(for: 16)
		let systemUnderTest = __safeDI_SharedLazyValue {
			gate.pass()
			return BuiltProduct(countedBy: creations)
		}
		let instances = Instances()
		#expect(endInTime(16) { _ in instances.append(systemUnderTest.instance) })
		#expect(instances.areOneObject)
		#expect(creations.number == 16)
	}

	@Test
	func instance_isReturned_whenItsCreationWaitsForAQueueThatReadsIt() {
		let creationHasBegun = DispatchSemaphore(value: 0)
		let queue = DispatchQueue(label: "SharedLazyValueTests")
		let onQueue = DispatchSpecificKey<Bool>()
		queue.setSpecific(key: onQueue, value: true)
		let systemUnderTest = __safeDI_SharedLazyValue {
			if DispatchQueue.getSpecific(key: onQueue) == nil {
				creationHasBegun.signal()
				queue.sync {}
			}
			return BuiltProduct(countedBy: Counter())
		}
		let instances = Instances()
		queue.async {
			creationHasBegun.wait()
			instances.append(systemUnderTest.instance)
		}
		#expect(endInTime(1) { _ in instances.append(systemUnderTest.instance) })
		#expect(instances.areOneObject)
	}

	@Test
	func instance_canBeReadByADroppedInstancesDeinitializer() {
		let gate = Gate(for: 2)
		let readsOfReleased = Counter()
		let link = Link()
		let systemUnderTest = __safeDI_SharedLazyValue {
			gate.pass()
			return Releasable(link)
		}
		link.read = {
			_ = systemUnderTest.instance
			return BuiltProduct(countedBy: readsOfReleased)
		}
		#expect(endInTime(2) { _ in _ = systemUnderTest.instance })
		#expect(readsOfReleased.number == 1)
		link.read = { BuiltProduct(countedBy: Counter()) }
	}

	@Test
	func instance_canBeReadByADeinitializer_whenItsClosureHeldTheObject() {
		let readsOfReleased = Counter()
		let link = Link()
		let systemUnderTest = sharedLazyValue(holding: Releasable(link))
		link.read = {
			_ = systemUnderTest.instance
			return BuiltProduct(countedBy: readsOfReleased)
		}
		#expect(endInTime(1) { _ in _ = systemUnderTest.instance })
		#expect(readsOfReleased.number == 1)
		link.read = { BuiltProduct(countedBy: Counter()) }
	}

	@Test
	func instance_isTheOneItsCreationRead_whenItsCreationReadsIt() {
		let inner = Instances()
		let link = Link()
		let systemUnderTest = __safeDI_SharedLazyValue {
			if inner.isEmpty, link.isFirstRead {
				inner.append(link.read())
			}
			return BuiltProduct(countedBy: Counter())
		}
		link.read = { systemUnderTest.instance }
		inner.append(systemUnderTest.instance)
		#expect(inner.areOneObject)
	}

	@Test(arguments: 0..<20)
	func instance_isCreated_whenTwoValuesMakeEachOtherOnTwoThreads(_: Int) {
		let links = [Link(), Link()]
		let gate = Gate(for: 2)
		let values = [0, 1].map { index in
			__safeDI_SharedLazyValue {
				if links[index].isFirstRead {
					gate.pass()
					_ = links[index].read()
				}
				return BuiltProduct(countedBy: Counter())
			}
		}
		links[0].read = { values[1].instance }
		links[1].read = { values[0].instance }
		let instances = [Instances(), Instances()]
		onThreads(2) { instances[$0].append(values[$0].instance) }
		for index in 0..<2 {
			instances[index].append(values[index].instance)
			#expect(instances[index].areOneObject)
		}
	}

	@Test(arguments: 0..<20)
	func instance_isCreated_whenThreeValuesMakeOneAnotherOnThreeThreads(_: Int) {
		let links = [Link(), Link(), Link()]
		let gate = Gate(for: 3)
		let values = [0, 1, 2].map { index in
			__safeDI_SharedLazyValue {
				if links[index].isFirstRead {
					gate.pass()
					_ = links[index].read()
				}
				return BuiltProduct(countedBy: Counter())
			}
		}
		for index in 0..<3 {
			links[index].read = { values[(index + 1) % 3].instance }
		}
		let instances = [Instances(), Instances(), Instances()]
		onThreads(3) { instances[$0].append(values[$0].instance) }
		for index in 0..<3 {
			instances[index].append(values[index].instance)
			#expect(instances[index].areOneObject)
		}
	}

	@Test
	func instance_isCreated_whileAnotherValueIsBeingCreated() {
		let slowMayEnd = DispatchSemaphore(value: 0)
		let slowHasBegun = DispatchSemaphore(value: 0)
		let slow = __safeDI_SharedLazyValue {
			slowHasBegun.signal()
			slowMayEnd.wait()
			return BuiltProduct(countedBy: Counter())
		}
		let other = __safeDI_SharedLazyValue { BuiltProduct(countedBy: Counter()) }
		onThreads(2) { index in
			if index == 0 {
				_ = slow.instance
			} else {
				slowHasBegun.wait()
				// Would wait forever if creating one value held up another.
				_ = other.instance
				slowMayEnd.signal()
			}
		}
	}

	@Test
	func instance_releasesClosure_onceCreated() {
		weak var captured: BuiltProduct?
		let systemUnderTest: __safeDI_SharedLazyValue<BuiltProduct>
		do {
			let product = BuiltProduct(countedBy: Counter())
			captured = product
			systemUnderTest = __safeDI_SharedLazyValue {
				_ = product
				return BuiltProduct(countedBy: Counter())
			}
		}
		_ = systemUnderTest.instance
		#expect(captured == nil)
	}

	private func sharedLazyValue(holding object: Releasable) -> __safeDI_SharedLazyValue<BuiltProduct> {
		__safeDI_SharedLazyValue {
			_ = object
			return BuiltProduct(countedBy: Counter())
		}
	}

	/// Runs `work` on `count` threads of its own, handed their index, and returns once all are done.
	private func onThreads(_ count: Int, _ work: @escaping @Sendable (Int) -> Void) {
		group(of: count, work).wait()
	}

	/// Like `onThreads`, but gives up after ten seconds and says whether all were done by then.
	private func endInTime(_ count: Int, _ work: @escaping @Sendable (Int) -> Void) -> Bool {
		group(of: count, work).wait(timeout: .now() + 10) == .success
	}

	private func group(of count: Int, _ work: @escaping @Sendable (Int) -> Void) -> DispatchGroup {
		let group = DispatchGroup()
		for index in 0..<count {
			group.enter()
			Thread.detachNewThread {
				work(index)
				group.leave()
			}
		}
		return group
	}

	private final class BuiltProduct: Sendable {
		init(countedBy counter: Counter) {
			counter.increment()
		}
	}

	private final class Counter: @unchecked Sendable {
		var number: Int {
			lock.withLock { value }
		}

		func increment() {
			lock.withLock { value += 1 }
		}

		private let lock = NSLock()
		private var value = 0
	}

	private final class Instances: @unchecked Sendable {
		var isEmpty: Bool {
			lock.withLock { products.isEmpty }
		}

		var areOneObject: Bool {
			lock.withLock { products.count > 1 && Set(products.map { ObjectIdentifier($0) }).count == 1 }
		}

		func append(_ product: BuiltProduct) {
			lock.withLock { products.append(product) }
		}

		private let lock = NSLock()
		private var products = [BuiltProduct]()
	}

	/// What a value’s creation reads, the first time only: a creation that read it each time would never end on one thread.
	private final class Link: @unchecked Sendable {
		var read: @Sendable () -> BuiltProduct = { BuiltProduct(countedBy: Counter()) }

		var isFirstRead: Bool {
			lock.withLock {
				defer { hasRead = true }
				return !hasRead
			}
		}

		private let lock = NSLock()
		private var hasRead = false
	}

	/// Lets threads pass once `count` of them have come.
	private final class Gate: @unchecked Sendable {
		init(for count: Int) {
			missing = count
		}

		func pass() {
			condition.lock()
			defer { condition.unlock() }
			missing -= 1
			condition.broadcast()
			while missing > 0 {
				condition.wait()
			}
		}

		private let condition = NSCondition()
		private var missing: Int
	}

	/// Reads what `link` says when it’s released.
	private final class Releasable: Sendable {
		init(_ link: Link) {
			self.link = link
		}

		deinit {
			_ = link.read()
		}

		private let link: Link
	}

	private final class ProductThatIsNotSendable {
		var number = 0
	}
}
