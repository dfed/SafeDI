import Feature
import SafeDI

@Instantiable(fulfillingAdditionalTypes: [Api.self])
public final class DefaultApi: Api, Instantiable {
	public init(token: Token) {
		self.token = token
	}

	@Received public let token: Token
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam0: Instantiable {
	public init(token: Token, feature: FeatureSeam0) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam0
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam1: Instantiable {
	public init(token: Token, feature: FeatureSeam1) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam1
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam2: Instantiable {
	public init(token: Token, feature: FeatureSeam2) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam2
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam3: Instantiable {
	public init(token: Token, feature: FeatureSeam3) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam3
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam4: Instantiable {
	public init(token: Token, feature: FeatureSeam4) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam4
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam5: Instantiable {
	public init(token: Token, feature: FeatureSeam5) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam5
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam6: Instantiable {
	public init(token: Token, feature: FeatureSeam6) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam6
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam7: Instantiable {
	public init(token: Token, feature: FeatureSeam7) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam7
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam8: Instantiable {
	public init(token: Token, feature: FeatureSeam8) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam8
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam9: Instantiable {
	public init(token: Token, feature: FeatureSeam9) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam9
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam10: Instantiable {
	public init(token: Token, feature: FeatureSeam10) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam10
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam11: Instantiable {
	public init(token: Token, feature: FeatureSeam11) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam11
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam12: Instantiable {
	public init(token: Token, feature: FeatureSeam12) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam12
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam13: Instantiable {
	public init(token: Token, feature: FeatureSeam13) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam13
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam14: Instantiable {
	public init(token: Token, feature: FeatureSeam14) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam14
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam15: Instantiable {
	public init(token: Token, feature: FeatureSeam15) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam15
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam16: Instantiable {
	public init(token: Token, feature: FeatureSeam16) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam16
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam17: Instantiable {
	public init(token: Token, feature: FeatureSeam17) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam17
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam18: Instantiable {
	public init(token: Token, feature: FeatureSeam18) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam18
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam19: Instantiable {
	public init(token: Token, feature: FeatureSeam19) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam19
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam20: Instantiable {
	public init(token: Token, feature: FeatureSeam20) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam20
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam21: Instantiable {
	public init(token: Token, feature: FeatureSeam21) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam21
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam22: Instantiable {
	public init(token: Token, feature: FeatureSeam22) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam22
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam23: Instantiable {
	public init(token: Token, feature: FeatureSeam23) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam23
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam24: Instantiable {
	public init(token: Token, feature: FeatureSeam24) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam24
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam25: Instantiable {
	public init(token: Token, feature: FeatureSeam25) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam25
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam26: Instantiable {
	public init(token: Token, feature: FeatureSeam26) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam26
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam27: Instantiable {
	public init(token: Token, feature: FeatureSeam27) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam27
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam28: Instantiable {
	public init(token: Token, feature: FeatureSeam28) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam28
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam29: Instantiable {
	public init(token: Token, feature: FeatureSeam29) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam29
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam30: Instantiable {
	public init(token: Token, feature: FeatureSeam30) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam30
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam31: Instantiable {
	public init(token: Token, feature: FeatureSeam31) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam31
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam32: Instantiable {
	public init(token: Token, feature: FeatureSeam32) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam32
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam33: Instantiable {
	public init(token: Token, feature: FeatureSeam33) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam33
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam34: Instantiable {
	public init(token: Token, feature: FeatureSeam34) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam34
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam35: Instantiable {
	public init(token: Token, feature: FeatureSeam35) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam35
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam36: Instantiable {
	public init(token: Token, feature: FeatureSeam36) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam36
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam37: Instantiable {
	public init(token: Token, feature: FeatureSeam37) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam37
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam38: Instantiable {
	public init(token: Token, feature: FeatureSeam38) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam38
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam39: Instantiable {
	public init(token: Token, feature: FeatureSeam39) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam39
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam40: Instantiable {
	public init(token: Token, feature: FeatureSeam40) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam40
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam41: Instantiable {
	public init(token: Token, feature: FeatureSeam41) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam41
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam42: Instantiable {
	public init(token: Token, feature: FeatureSeam42) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam42
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam43: Instantiable {
	public init(token: Token, feature: FeatureSeam43) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam43
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam44: Instantiable {
	public init(token: Token, feature: FeatureSeam44) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam44
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam45: Instantiable {
	public init(token: Token, feature: FeatureSeam45) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam45
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam46: Instantiable {
	public init(token: Token, feature: FeatureSeam46) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam46
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam47: Instantiable {
	public init(token: Token, feature: FeatureSeam47) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam47
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam48: Instantiable {
	public init(token: Token, feature: FeatureSeam48) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam48
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam49: Instantiable {
	public init(token: Token, feature: FeatureSeam49) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam49
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam50: Instantiable {
	public init(token: Token, feature: FeatureSeam50) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam50
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam51: Instantiable {
	public init(token: Token, feature: FeatureSeam51) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam51
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam52: Instantiable {
	public init(token: Token, feature: FeatureSeam52) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam52
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam53: Instantiable {
	public init(token: Token, feature: FeatureSeam53) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam53
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam54: Instantiable {
	public init(token: Token, feature: FeatureSeam54) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam54
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam55: Instantiable {
	public init(token: Token, feature: FeatureSeam55) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam55
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam56: Instantiable {
	public init(token: Token, feature: FeatureSeam56) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam56
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam57: Instantiable {
	public init(token: Token, feature: FeatureSeam57) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam57
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam58: Instantiable {
	public init(token: Token, feature: FeatureSeam58) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam58
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam59: Instantiable {
	public init(token: Token, feature: FeatureSeam59) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam59
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam60: Instantiable {
	public init(token: Token, feature: FeatureSeam60) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam60
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam61: Instantiable {
	public init(token: Token, feature: FeatureSeam61) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam61
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam62: Instantiable {
	public init(token: Token, feature: FeatureSeam62) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam62
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam63: Instantiable {
	public init(token: Token, feature: FeatureSeam63) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam63
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam64: Instantiable {
	public init(token: Token, feature: FeatureSeam64) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam64
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam65: Instantiable {
	public init(token: Token, feature: FeatureSeam65) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam65
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam66: Instantiable {
	public init(token: Token, feature: FeatureSeam66) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam66
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam67: Instantiable {
	public init(token: Token, feature: FeatureSeam67) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam67
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam68: Instantiable {
	public init(token: Token, feature: FeatureSeam68) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam68
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam69: Instantiable {
	public init(token: Token, feature: FeatureSeam69) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam69
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam70: Instantiable {
	public init(token: Token, feature: FeatureSeam70) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam70
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam71: Instantiable {
	public init(token: Token, feature: FeatureSeam71) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam71
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam72: Instantiable {
	public init(token: Token, feature: FeatureSeam72) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam72
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam73: Instantiable {
	public init(token: Token, feature: FeatureSeam73) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam73
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam74: Instantiable {
	public init(token: Token, feature: FeatureSeam74) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam74
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam75: Instantiable {
	public init(token: Token, feature: FeatureSeam75) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam75
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam76: Instantiable {
	public init(token: Token, feature: FeatureSeam76) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam76
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam77: Instantiable {
	public init(token: Token, feature: FeatureSeam77) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam77
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam78: Instantiable {
	public init(token: Token, feature: FeatureSeam78) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam78
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam79: Instantiable {
	public init(token: Token, feature: FeatureSeam79) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam79
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam80: Instantiable {
	public init(token: Token, feature: FeatureSeam80) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam80
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam81: Instantiable {
	public init(token: Token, feature: FeatureSeam81) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam81
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam82: Instantiable {
	public init(token: Token, feature: FeatureSeam82) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam82
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam83: Instantiable {
	public init(token: Token, feature: FeatureSeam83) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam83
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam84: Instantiable {
	public init(token: Token, feature: FeatureSeam84) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam84
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam85: Instantiable {
	public init(token: Token, feature: FeatureSeam85) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam85
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam86: Instantiable {
	public init(token: Token, feature: FeatureSeam86) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam86
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam87: Instantiable {
	public init(token: Token, feature: FeatureSeam87) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam87
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam88: Instantiable {
	public init(token: Token, feature: FeatureSeam88) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam88
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam89: Instantiable {
	public init(token: Token, feature: FeatureSeam89) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam89
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam90: Instantiable {
	public init(token: Token, feature: FeatureSeam90) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam90
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam91: Instantiable {
	public init(token: Token, feature: FeatureSeam91) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam91
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam92: Instantiable {
	public init(token: Token, feature: FeatureSeam92) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam92
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam93: Instantiable {
	public init(token: Token, feature: FeatureSeam93) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam93
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam94: Instantiable {
	public init(token: Token, feature: FeatureSeam94) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam94
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam95: Instantiable {
	public init(token: Token, feature: FeatureSeam95) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam95
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam96: Instantiable {
	public init(token: Token, feature: FeatureSeam96) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam96
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam97: Instantiable {
	public init(token: Token, feature: FeatureSeam97) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam97
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam98: Instantiable {
	public init(token: Token, feature: FeatureSeam98) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam98
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam99: Instantiable {
	public init(token: Token, feature: FeatureSeam99) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam99
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam100: Instantiable {
	public init(token: Token, feature: FeatureSeam100) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam100
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam101: Instantiable {
	public init(token: Token, feature: FeatureSeam101) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam101
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam102: Instantiable {
	public init(token: Token, feature: FeatureSeam102) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam102
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam103: Instantiable {
	public init(token: Token, feature: FeatureSeam103) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam103
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam104: Instantiable {
	public init(token: Token, feature: FeatureSeam104) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam104
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam105: Instantiable {
	public init(token: Token, feature: FeatureSeam105) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam105
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam106: Instantiable {
	public init(token: Token, feature: FeatureSeam106) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam106
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam107: Instantiable {
	public init(token: Token, feature: FeatureSeam107) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam107
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam108: Instantiable {
	public init(token: Token, feature: FeatureSeam108) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam108
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam109: Instantiable {
	public init(token: Token, feature: FeatureSeam109) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam109
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam110: Instantiable {
	public init(token: Token, feature: FeatureSeam110) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam110
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam111: Instantiable {
	public init(token: Token, feature: FeatureSeam111) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam111
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam112: Instantiable {
	public init(token: Token, feature: FeatureSeam112) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam112
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam113: Instantiable {
	public init(token: Token, feature: FeatureSeam113) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam113
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam114: Instantiable {
	public init(token: Token, feature: FeatureSeam114) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam114
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam115: Instantiable {
	public init(token: Token, feature: FeatureSeam115) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam115
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam116: Instantiable {
	public init(token: Token, feature: FeatureSeam116) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam116
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam117: Instantiable {
	public init(token: Token, feature: FeatureSeam117) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam117
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam118: Instantiable {
	public init(token: Token, feature: FeatureSeam118) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam118
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam119: Instantiable {
	public init(token: Token, feature: FeatureSeam119) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam119
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam120: Instantiable {
	public init(token: Token, feature: FeatureSeam120) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam120
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam121: Instantiable {
	public init(token: Token, feature: FeatureSeam121) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam121
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam122: Instantiable {
	public init(token: Token, feature: FeatureSeam122) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam122
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam123: Instantiable {
	public init(token: Token, feature: FeatureSeam123) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam123
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam124: Instantiable {
	public init(token: Token, feature: FeatureSeam124) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam124
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam125: Instantiable {
	public init(token: Token, feature: FeatureSeam125) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam125
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam126: Instantiable {
	public init(token: Token, feature: FeatureSeam126) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam126
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam127: Instantiable {
	public init(token: Token, feature: FeatureSeam127) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam127
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam128: Instantiable {
	public init(token: Token, feature: FeatureSeam128) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam128
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam129: Instantiable {
	public init(token: Token, feature: FeatureSeam129) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam129
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam130: Instantiable {
	public init(token: Token, feature: FeatureSeam130) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam130
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam131: Instantiable {
	public init(token: Token, feature: FeatureSeam131) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam131
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam132: Instantiable {
	public init(token: Token, feature: FeatureSeam132) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam132
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam133: Instantiable {
	public init(token: Token, feature: FeatureSeam133) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam133
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam134: Instantiable {
	public init(token: Token, feature: FeatureSeam134) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam134
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam135: Instantiable {
	public init(token: Token, feature: FeatureSeam135) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam135
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam136: Instantiable {
	public init(token: Token, feature: FeatureSeam136) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam136
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam137: Instantiable {
	public init(token: Token, feature: FeatureSeam137) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam137
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam138: Instantiable {
	public init(token: Token, feature: FeatureSeam138) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam138
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam139: Instantiable {
	public init(token: Token, feature: FeatureSeam139) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam139
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam140: Instantiable {
	public init(token: Token, feature: FeatureSeam140) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam140
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam141: Instantiable {
	public init(token: Token, feature: FeatureSeam141) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam141
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam142: Instantiable {
	public init(token: Token, feature: FeatureSeam142) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam142
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam143: Instantiable {
	public init(token: Token, feature: FeatureSeam143) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam143
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam144: Instantiable {
	public init(token: Token, feature: FeatureSeam144) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam144
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam145: Instantiable {
	public init(token: Token, feature: FeatureSeam145) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam145
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam146: Instantiable {
	public init(token: Token, feature: FeatureSeam146) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam146
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam147: Instantiable {
	public init(token: Token, feature: FeatureSeam147) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam147
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam148: Instantiable {
	public init(token: Token, feature: FeatureSeam148) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam148
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam149: Instantiable {
	public init(token: Token, feature: FeatureSeam149) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam149
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam150: Instantiable {
	public init(token: Token, feature: FeatureSeam150) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam150
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam151: Instantiable {
	public init(token: Token, feature: FeatureSeam151) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam151
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam152: Instantiable {
	public init(token: Token, feature: FeatureSeam152) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam152
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam153: Instantiable {
	public init(token: Token, feature: FeatureSeam153) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam153
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam154: Instantiable {
	public init(token: Token, feature: FeatureSeam154) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam154
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam155: Instantiable {
	public init(token: Token, feature: FeatureSeam155) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam155
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam156: Instantiable {
	public init(token: Token, feature: FeatureSeam156) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam156
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam157: Instantiable {
	public init(token: Token, feature: FeatureSeam157) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam157
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam158: Instantiable {
	public init(token: Token, feature: FeatureSeam158) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam158
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam159: Instantiable {
	public init(token: Token, feature: FeatureSeam159) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam159
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam160: Instantiable {
	public init(token: Token, feature: FeatureSeam160) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam160
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam161: Instantiable {
	public init(token: Token, feature: FeatureSeam161) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam161
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam162: Instantiable {
	public init(token: Token, feature: FeatureSeam162) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam162
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam163: Instantiable {
	public init(token: Token, feature: FeatureSeam163) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam163
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam164: Instantiable {
	public init(token: Token, feature: FeatureSeam164) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam164
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam165: Instantiable {
	public init(token: Token, feature: FeatureSeam165) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam165
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam166: Instantiable {
	public init(token: Token, feature: FeatureSeam166) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam166
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam167: Instantiable {
	public init(token: Token, feature: FeatureSeam167) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam167
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam168: Instantiable {
	public init(token: Token, feature: FeatureSeam168) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam168
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam169: Instantiable {
	public init(token: Token, feature: FeatureSeam169) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam169
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam170: Instantiable {
	public init(token: Token, feature: FeatureSeam170) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam170
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam171: Instantiable {
	public init(token: Token, feature: FeatureSeam171) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam171
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam172: Instantiable {
	public init(token: Token, feature: FeatureSeam172) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam172
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam173: Instantiable {
	public init(token: Token, feature: FeatureSeam173) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam173
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam174: Instantiable {
	public init(token: Token, feature: FeatureSeam174) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam174
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam175: Instantiable {
	public init(token: Token, feature: FeatureSeam175) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam175
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam176: Instantiable {
	public init(token: Token, feature: FeatureSeam176) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam176
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam177: Instantiable {
	public init(token: Token, feature: FeatureSeam177) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam177
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam178: Instantiable {
	public init(token: Token, feature: FeatureSeam178) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam178
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam179: Instantiable {
	public init(token: Token, feature: FeatureSeam179) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam179
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam180: Instantiable {
	public init(token: Token, feature: FeatureSeam180) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam180
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam181: Instantiable {
	public init(token: Token, feature: FeatureSeam181) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam181
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam182: Instantiable {
	public init(token: Token, feature: FeatureSeam182) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam182
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam183: Instantiable {
	public init(token: Token, feature: FeatureSeam183) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam183
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam184: Instantiable {
	public init(token: Token, feature: FeatureSeam184) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam184
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam185: Instantiable {
	public init(token: Token, feature: FeatureSeam185) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam185
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam186: Instantiable {
	public init(token: Token, feature: FeatureSeam186) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam186
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam187: Instantiable {
	public init(token: Token, feature: FeatureSeam187) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam187
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam188: Instantiable {
	public init(token: Token, feature: FeatureSeam188) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam188
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam189: Instantiable {
	public init(token: Token, feature: FeatureSeam189) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam189
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam190: Instantiable {
	public init(token: Token, feature: FeatureSeam190) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam190
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam191: Instantiable {
	public init(token: Token, feature: FeatureSeam191) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam191
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam192: Instantiable {
	public init(token: Token, feature: FeatureSeam192) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam192
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam193: Instantiable {
	public init(token: Token, feature: FeatureSeam193) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam193
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam194: Instantiable {
	public init(token: Token, feature: FeatureSeam194) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam194
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam195: Instantiable {
	public init(token: Token, feature: FeatureSeam195) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam195
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam196: Instantiable {
	public init(token: Token, feature: FeatureSeam196) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam196
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam197: Instantiable {
	public init(token: Token, feature: FeatureSeam197) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam197
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam198: Instantiable {
	public init(token: Token, feature: FeatureSeam198) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam198
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam199: Instantiable {
	public init(token: Token, feature: FeatureSeam199) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam199
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam200: Instantiable {
	public init(token: Token, feature: FeatureSeam200) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam200
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam201: Instantiable {
	public init(token: Token, feature: FeatureSeam201) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam201
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam202: Instantiable {
	public init(token: Token, feature: FeatureSeam202) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam202
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam203: Instantiable {
	public init(token: Token, feature: FeatureSeam203) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam203
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam204: Instantiable {
	public init(token: Token, feature: FeatureSeam204) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam204
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam205: Instantiable {
	public init(token: Token, feature: FeatureSeam205) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam205
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam206: Instantiable {
	public init(token: Token, feature: FeatureSeam206) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam206
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam207: Instantiable {
	public init(token: Token, feature: FeatureSeam207) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam207
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam208: Instantiable {
	public init(token: Token, feature: FeatureSeam208) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam208
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam209: Instantiable {
	public init(token: Token, feature: FeatureSeam209) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam209
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam210: Instantiable {
	public init(token: Token, feature: FeatureSeam210) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam210
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam211: Instantiable {
	public init(token: Token, feature: FeatureSeam211) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam211
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam212: Instantiable {
	public init(token: Token, feature: FeatureSeam212) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam212
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam213: Instantiable {
	public init(token: Token, feature: FeatureSeam213) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam213
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam214: Instantiable {
	public init(token: Token, feature: FeatureSeam214) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam214
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam215: Instantiable {
	public init(token: Token, feature: FeatureSeam215) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam215
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam216: Instantiable {
	public init(token: Token, feature: FeatureSeam216) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam216
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam217: Instantiable {
	public init(token: Token, feature: FeatureSeam217) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam217
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam218: Instantiable {
	public init(token: Token, feature: FeatureSeam218) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam218
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam219: Instantiable {
	public init(token: Token, feature: FeatureSeam219) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam219
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam220: Instantiable {
	public init(token: Token, feature: FeatureSeam220) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam220
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam221: Instantiable {
	public init(token: Token, feature: FeatureSeam221) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam221
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam222: Instantiable {
	public init(token: Token, feature: FeatureSeam222) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam222
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam223: Instantiable {
	public init(token: Token, feature: FeatureSeam223) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam223
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam224: Instantiable {
	public init(token: Token, feature: FeatureSeam224) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam224
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam225: Instantiable {
	public init(token: Token, feature: FeatureSeam225) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam225
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam226: Instantiable {
	public init(token: Token, feature: FeatureSeam226) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam226
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam227: Instantiable {
	public init(token: Token, feature: FeatureSeam227) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam227
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam228: Instantiable {
	public init(token: Token, feature: FeatureSeam228) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam228
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam229: Instantiable {
	public init(token: Token, feature: FeatureSeam229) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam229
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam230: Instantiable {
	public init(token: Token, feature: FeatureSeam230) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam230
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam231: Instantiable {
	public init(token: Token, feature: FeatureSeam231) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam231
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam232: Instantiable {
	public init(token: Token, feature: FeatureSeam232) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam232
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam233: Instantiable {
	public init(token: Token, feature: FeatureSeam233) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam233
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam234: Instantiable {
	public init(token: Token, feature: FeatureSeam234) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam234
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam235: Instantiable {
	public init(token: Token, feature: FeatureSeam235) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam235
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam236: Instantiable {
	public init(token: Token, feature: FeatureSeam236) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam236
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam237: Instantiable {
	public init(token: Token, feature: FeatureSeam237) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam237
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam238: Instantiable {
	public init(token: Token, feature: FeatureSeam238) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam238
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam239: Instantiable {
	public init(token: Token, feature: FeatureSeam239) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam239
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam240: Instantiable {
	public init(token: Token, feature: FeatureSeam240) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam240
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam241: Instantiable {
	public init(token: Token, feature: FeatureSeam241) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam241
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam242: Instantiable {
	public init(token: Token, feature: FeatureSeam242) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam242
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam243: Instantiable {
	public init(token: Token, feature: FeatureSeam243) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam243
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam244: Instantiable {
	public init(token: Token, feature: FeatureSeam244) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam244
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam245: Instantiable {
	public init(token: Token, feature: FeatureSeam245) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam245
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam246: Instantiable {
	public init(token: Token, feature: FeatureSeam246) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam246
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam247: Instantiable {
	public init(token: Token, feature: FeatureSeam247) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam247
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam248: Instantiable {
	public init(token: Token, feature: FeatureSeam248) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam248
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam249: Instantiable {
	public init(token: Token, feature: FeatureSeam249) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam249
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam250: Instantiable {
	public init(token: Token, feature: FeatureSeam250) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam250
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam251: Instantiable {
	public init(token: Token, feature: FeatureSeam251) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam251
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam252: Instantiable {
	public init(token: Token, feature: FeatureSeam252) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam252
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam253: Instantiable {
	public init(token: Token, feature: FeatureSeam253) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam253
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam254: Instantiable {
	public init(token: Token, feature: FeatureSeam254) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam254
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam255: Instantiable {
	public init(token: Token, feature: FeatureSeam255) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam255
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam256: Instantiable {
	public init(token: Token, feature: FeatureSeam256) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam256
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam257: Instantiable {
	public init(token: Token, feature: FeatureSeam257) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam257
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam258: Instantiable {
	public init(token: Token, feature: FeatureSeam258) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam258
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam259: Instantiable {
	public init(token: Token, feature: FeatureSeam259) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam259
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam260: Instantiable {
	public init(token: Token, feature: FeatureSeam260) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam260
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam261: Instantiable {
	public init(token: Token, feature: FeatureSeam261) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam261
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam262: Instantiable {
	public init(token: Token, feature: FeatureSeam262) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam262
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam263: Instantiable {
	public init(token: Token, feature: FeatureSeam263) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam263
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam264: Instantiable {
	public init(token: Token, feature: FeatureSeam264) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam264
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam265: Instantiable {
	public init(token: Token, feature: FeatureSeam265) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam265
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam266: Instantiable {
	public init(token: Token, feature: FeatureSeam266) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam266
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam267: Instantiable {
	public init(token: Token, feature: FeatureSeam267) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam267
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam268: Instantiable {
	public init(token: Token, feature: FeatureSeam268) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam268
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam269: Instantiable {
	public init(token: Token, feature: FeatureSeam269) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam269
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam270: Instantiable {
	public init(token: Token, feature: FeatureSeam270) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam270
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam271: Instantiable {
	public init(token: Token, feature: FeatureSeam271) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam271
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam272: Instantiable {
	public init(token: Token, feature: FeatureSeam272) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam272
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam273: Instantiable {
	public init(token: Token, feature: FeatureSeam273) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam273
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam274: Instantiable {
	public init(token: Token, feature: FeatureSeam274) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam274
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam275: Instantiable {
	public init(token: Token, feature: FeatureSeam275) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam275
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam276: Instantiable {
	public init(token: Token, feature: FeatureSeam276) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam276
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam277: Instantiable {
	public init(token: Token, feature: FeatureSeam277) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam277
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam278: Instantiable {
	public init(token: Token, feature: FeatureSeam278) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam278
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam279: Instantiable {
	public init(token: Token, feature: FeatureSeam279) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam279
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam280: Instantiable {
	public init(token: Token, feature: FeatureSeam280) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam280
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam281: Instantiable {
	public init(token: Token, feature: FeatureSeam281) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam281
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam282: Instantiable {
	public init(token: Token, feature: FeatureSeam282) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam282
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam283: Instantiable {
	public init(token: Token, feature: FeatureSeam283) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam283
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam284: Instantiable {
	public init(token: Token, feature: FeatureSeam284) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam284
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam285: Instantiable {
	public init(token: Token, feature: FeatureSeam285) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam285
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam286: Instantiable {
	public init(token: Token, feature: FeatureSeam286) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam286
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam287: Instantiable {
	public init(token: Token, feature: FeatureSeam287) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam287
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam288: Instantiable {
	public init(token: Token, feature: FeatureSeam288) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam288
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam289: Instantiable {
	public init(token: Token, feature: FeatureSeam289) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam289
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam290: Instantiable {
	public init(token: Token, feature: FeatureSeam290) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam290
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam291: Instantiable {
	public init(token: Token, feature: FeatureSeam291) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam291
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam292: Instantiable {
	public init(token: Token, feature: FeatureSeam292) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam292
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam293: Instantiable {
	public init(token: Token, feature: FeatureSeam293) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam293
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam294: Instantiable {
	public init(token: Token, feature: FeatureSeam294) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam294
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam295: Instantiable {
	public init(token: Token, feature: FeatureSeam295) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam295
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam296: Instantiable {
	public init(token: Token, feature: FeatureSeam296) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam296
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam297: Instantiable {
	public init(token: Token, feature: FeatureSeam297) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam297
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam298: Instantiable {
	public init(token: Token, feature: FeatureSeam298) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam298
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam299: Instantiable {
	public init(token: Token, feature: FeatureSeam299) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam299
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam300: Instantiable {
	public init(token: Token, feature: FeatureSeam300) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam300
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam301: Instantiable {
	public init(token: Token, feature: FeatureSeam301) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam301
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam302: Instantiable {
	public init(token: Token, feature: FeatureSeam302) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam302
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam303: Instantiable {
	public init(token: Token, feature: FeatureSeam303) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam303
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam304: Instantiable {
	public init(token: Token, feature: FeatureSeam304) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam304
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam305: Instantiable {
	public init(token: Token, feature: FeatureSeam305) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam305
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam306: Instantiable {
	public init(token: Token, feature: FeatureSeam306) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam306
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam307: Instantiable {
	public init(token: Token, feature: FeatureSeam307) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam307
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam308: Instantiable {
	public init(token: Token, feature: FeatureSeam308) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam308
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam309: Instantiable {
	public init(token: Token, feature: FeatureSeam309) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam309
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam310: Instantiable {
	public init(token: Token, feature: FeatureSeam310) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam310
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam311: Instantiable {
	public init(token: Token, feature: FeatureSeam311) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam311
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam312: Instantiable {
	public init(token: Token, feature: FeatureSeam312) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam312
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam313: Instantiable {
	public init(token: Token, feature: FeatureSeam313) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam313
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam314: Instantiable {
	public init(token: Token, feature: FeatureSeam314) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam314
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam315: Instantiable {
	public init(token: Token, feature: FeatureSeam315) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam315
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam316: Instantiable {
	public init(token: Token, feature: FeatureSeam316) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam316
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam317: Instantiable {
	public init(token: Token, feature: FeatureSeam317) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam317
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam318: Instantiable {
	public init(token: Token, feature: FeatureSeam318) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam318
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam319: Instantiable {
	public init(token: Token, feature: FeatureSeam319) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam319
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam320: Instantiable {
	public init(token: Token, feature: FeatureSeam320) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam320
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam321: Instantiable {
	public init(token: Token, feature: FeatureSeam321) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam321
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam322: Instantiable {
	public init(token: Token, feature: FeatureSeam322) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam322
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam323: Instantiable {
	public init(token: Token, feature: FeatureSeam323) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam323
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam324: Instantiable {
	public init(token: Token, feature: FeatureSeam324) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam324
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam325: Instantiable {
	public init(token: Token, feature: FeatureSeam325) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam325
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam326: Instantiable {
	public init(token: Token, feature: FeatureSeam326) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam326
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam327: Instantiable {
	public init(token: Token, feature: FeatureSeam327) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam327
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam328: Instantiable {
	public init(token: Token, feature: FeatureSeam328) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam328
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam329: Instantiable {
	public init(token: Token, feature: FeatureSeam329) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam329
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam330: Instantiable {
	public init(token: Token, feature: FeatureSeam330) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam330
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam331: Instantiable {
	public init(token: Token, feature: FeatureSeam331) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam331
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam332: Instantiable {
	public init(token: Token, feature: FeatureSeam332) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam332
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam333: Instantiable {
	public init(token: Token, feature: FeatureSeam333) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam333
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam334: Instantiable {
	public init(token: Token, feature: FeatureSeam334) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam334
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam335: Instantiable {
	public init(token: Token, feature: FeatureSeam335) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam335
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam336: Instantiable {
	public init(token: Token, feature: FeatureSeam336) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam336
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam337: Instantiable {
	public init(token: Token, feature: FeatureSeam337) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam337
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam338: Instantiable {
	public init(token: Token, feature: FeatureSeam338) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam338
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam339: Instantiable {
	public init(token: Token, feature: FeatureSeam339) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam339
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam340: Instantiable {
	public init(token: Token, feature: FeatureSeam340) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam340
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam341: Instantiable {
	public init(token: Token, feature: FeatureSeam341) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam341
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam342: Instantiable {
	public init(token: Token, feature: FeatureSeam342) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam342
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam343: Instantiable {
	public init(token: Token, feature: FeatureSeam343) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam343
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam344: Instantiable {
	public init(token: Token, feature: FeatureSeam344) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam344
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam345: Instantiable {
	public init(token: Token, feature: FeatureSeam345) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam345
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam346: Instantiable {
	public init(token: Token, feature: FeatureSeam346) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam346
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam347: Instantiable {
	public init(token: Token, feature: FeatureSeam347) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam347
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam348: Instantiable {
	public init(token: Token, feature: FeatureSeam348) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam348
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam349: Instantiable {
	public init(token: Token, feature: FeatureSeam349) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam349
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam350: Instantiable {
	public init(token: Token, feature: FeatureSeam350) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam350
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam351: Instantiable {
	public init(token: Token, feature: FeatureSeam351) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam351
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam352: Instantiable {
	public init(token: Token, feature: FeatureSeam352) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam352
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam353: Instantiable {
	public init(token: Token, feature: FeatureSeam353) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam353
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam354: Instantiable {
	public init(token: Token, feature: FeatureSeam354) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam354
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam355: Instantiable {
	public init(token: Token, feature: FeatureSeam355) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam355
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam356: Instantiable {
	public init(token: Token, feature: FeatureSeam356) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam356
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam357: Instantiable {
	public init(token: Token, feature: FeatureSeam357) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam357
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam358: Instantiable {
	public init(token: Token, feature: FeatureSeam358) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam358
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam359: Instantiable {
	public init(token: Token, feature: FeatureSeam359) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam359
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam360: Instantiable {
	public init(token: Token, feature: FeatureSeam360) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam360
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam361: Instantiable {
	public init(token: Token, feature: FeatureSeam361) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam361
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam362: Instantiable {
	public init(token: Token, feature: FeatureSeam362) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam362
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam363: Instantiable {
	public init(token: Token, feature: FeatureSeam363) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam363
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam364: Instantiable {
	public init(token: Token, feature: FeatureSeam364) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam364
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam365: Instantiable {
	public init(token: Token, feature: FeatureSeam365) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam365
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam366: Instantiable {
	public init(token: Token, feature: FeatureSeam366) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam366
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam367: Instantiable {
	public init(token: Token, feature: FeatureSeam367) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam367
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam368: Instantiable {
	public init(token: Token, feature: FeatureSeam368) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam368
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam369: Instantiable {
	public init(token: Token, feature: FeatureSeam369) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam369
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam370: Instantiable {
	public init(token: Token, feature: FeatureSeam370) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam370
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam371: Instantiable {
	public init(token: Token, feature: FeatureSeam371) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam371
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam372: Instantiable {
	public init(token: Token, feature: FeatureSeam372) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam372
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam373: Instantiable {
	public init(token: Token, feature: FeatureSeam373) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam373
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam374: Instantiable {
	public init(token: Token, feature: FeatureSeam374) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam374
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam375: Instantiable {
	public init(token: Token, feature: FeatureSeam375) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam375
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam376: Instantiable {
	public init(token: Token, feature: FeatureSeam376) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam376
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam377: Instantiable {
	public init(token: Token, feature: FeatureSeam377) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam377
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam378: Instantiable {
	public init(token: Token, feature: FeatureSeam378) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam378
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam379: Instantiable {
	public init(token: Token, feature: FeatureSeam379) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam379
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam380: Instantiable {
	public init(token: Token, feature: FeatureSeam380) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam380
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam381: Instantiable {
	public init(token: Token, feature: FeatureSeam381) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam381
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam382: Instantiable {
	public init(token: Token, feature: FeatureSeam382) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam382
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam383: Instantiable {
	public init(token: Token, feature: FeatureSeam383) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam383
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam384: Instantiable {
	public init(token: Token, feature: FeatureSeam384) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam384
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam385: Instantiable {
	public init(token: Token, feature: FeatureSeam385) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam385
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam386: Instantiable {
	public init(token: Token, feature: FeatureSeam386) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam386
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam387: Instantiable {
	public init(token: Token, feature: FeatureSeam387) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam387
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam388: Instantiable {
	public init(token: Token, feature: FeatureSeam388) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam388
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam389: Instantiable {
	public init(token: Token, feature: FeatureSeam389) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam389
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam390: Instantiable {
	public init(token: Token, feature: FeatureSeam390) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam390
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam391: Instantiable {
	public init(token: Token, feature: FeatureSeam391) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam391
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam392: Instantiable {
	public init(token: Token, feature: FeatureSeam392) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam392
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam393: Instantiable {
	public init(token: Token, feature: FeatureSeam393) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam393
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam394: Instantiable {
	public init(token: Token, feature: FeatureSeam394) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam394
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam395: Instantiable {
	public init(token: Token, feature: FeatureSeam395) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam395
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam396: Instantiable {
	public init(token: Token, feature: FeatureSeam396) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam396
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam397: Instantiable {
	public init(token: Token, feature: FeatureSeam397) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam397
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam398: Instantiable {
	public init(token: Token, feature: FeatureSeam398) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam398
}

@Instantiable(generateDependencyTree: true)
public final class MidSeam399: Instantiable {
	public init(token: Token, feature: FeatureSeam399) {
		self.token = token
		self.feature = feature
	}

	@Instantiated public let token: Token
	@Instantiated public let feature: FeatureSeam399
}

