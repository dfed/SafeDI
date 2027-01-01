import SafeDI

// One `import Foundation` in this package would hide what the check looks for.

@Instantiable
public final class Lamp: Instantiable, Sendable {
	public init() {}
}

/// What SafeDI generates for a lazy value that a `Sendable` builder reads.
let sharedLamp = __safeDI_SharedLazyValue<Lamp> { Lamp() }
let lampBuilder = SendableInstantiator<Lamp> { sharedLamp.instance }

print(lampBuilder.instantiate() === sharedLamp.instance ? "one lamp" : "two lamps")
