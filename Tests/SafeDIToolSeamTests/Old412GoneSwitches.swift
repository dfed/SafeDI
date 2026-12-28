/// Runs `body` where a test of 412 set a switch that 485869054810 no longer has. The value has no effect.
func withGoneSwitch<Output>(_: some Sendable, isolation _: isolated (any Actor)? = #isolation, _ body: () async throws -> Output) async rethrows -> Output {
	try await body()
}
