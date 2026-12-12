import SafeDI

#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)

@Instantiable
public final class Service: Instantiable {
	public init() {
	}

}

@Instantiable(generateDependencyTree: true)
public final class Seam0: Instantiable {
	public init(service: Service, model0: Model0) {
		self.service = service
		self.model0 = model0
	}

	@Received public let service: Service
	@Instantiated public let model0: Model0
}

@Instantiable
public final class Model0: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam1: Instantiable {
	public init(service: Service, model1: Model1) {
		self.service = service
		self.model1 = model1
	}

	@Received public let service: Service
	@Instantiated public let model1: Model1
}

@Instantiable
public final class Model1: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam2: Instantiable {
	public init(service: Service, model2: Model2) {
		self.service = service
		self.model2 = model2
	}

	@Received public let service: Service
	@Instantiated public let model2: Model2
}

@Instantiable
public final class Model2: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam3: Instantiable {
	public init(service: Service, model3: Model3) {
		self.service = service
		self.model3 = model3
	}

	@Received public let service: Service
	@Instantiated public let model3: Model3
}

@Instantiable
public final class Model3: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam4: Instantiable {
	public init(service: Service, model4: Model4) {
		self.service = service
		self.model4 = model4
	}

	@Received public let service: Service
	@Instantiated public let model4: Model4
}

@Instantiable
public final class Model4: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam5: Instantiable {
	public init(service: Service, model5: Model5) {
		self.service = service
		self.model5 = model5
	}

	@Received public let service: Service
	@Instantiated public let model5: Model5
}

@Instantiable
public final class Model5: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam6: Instantiable {
	public init(service: Service, model6: Model6) {
		self.service = service
		self.model6 = model6
	}

	@Received public let service: Service
	@Instantiated public let model6: Model6
}

@Instantiable
public final class Model6: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam7: Instantiable {
	public init(service: Service, model7: Model7) {
		self.service = service
		self.model7 = model7
	}

	@Received public let service: Service
	@Instantiated public let model7: Model7
}

@Instantiable
public final class Model7: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam8: Instantiable {
	public init(service: Service, model8: Model8) {
		self.service = service
		self.model8 = model8
	}

	@Received public let service: Service
	@Instantiated public let model8: Model8
}

@Instantiable
public final class Model8: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam9: Instantiable {
	public init(service: Service, model9: Model9) {
		self.service = service
		self.model9 = model9
	}

	@Received public let service: Service
	@Instantiated public let model9: Model9
}

@Instantiable
public final class Model9: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam10: Instantiable {
	public init(service: Service, model10: Model10) {
		self.service = service
		self.model10 = model10
	}

	@Received public let service: Service
	@Instantiated public let model10: Model10
}

@Instantiable
public final class Model10: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam11: Instantiable {
	public init(service: Service, model11: Model11) {
		self.service = service
		self.model11 = model11
	}

	@Received public let service: Service
	@Instantiated public let model11: Model11
}

@Instantiable
public final class Model11: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam12: Instantiable {
	public init(service: Service, model12: Model12) {
		self.service = service
		self.model12 = model12
	}

	@Received public let service: Service
	@Instantiated public let model12: Model12
}

@Instantiable
public final class Model12: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam13: Instantiable {
	public init(service: Service, model13: Model13) {
		self.service = service
		self.model13 = model13
	}

	@Received public let service: Service
	@Instantiated public let model13: Model13
}

@Instantiable
public final class Model13: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam14: Instantiable {
	public init(service: Service, model14: Model14) {
		self.service = service
		self.model14 = model14
	}

	@Received public let service: Service
	@Instantiated public let model14: Model14
}

@Instantiable
public final class Model14: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam15: Instantiable {
	public init(service: Service, model15: Model15) {
		self.service = service
		self.model15 = model15
	}

	@Received public let service: Service
	@Instantiated public let model15: Model15
}

@Instantiable
public final class Model15: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam16: Instantiable {
	public init(service: Service, model16: Model16) {
		self.service = service
		self.model16 = model16
	}

	@Received public let service: Service
	@Instantiated public let model16: Model16
}

@Instantiable
public final class Model16: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam17: Instantiable {
	public init(service: Service, model17: Model17) {
		self.service = service
		self.model17 = model17
	}

	@Received public let service: Service
	@Instantiated public let model17: Model17
}

@Instantiable
public final class Model17: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam18: Instantiable {
	public init(service: Service, model18: Model18) {
		self.service = service
		self.model18 = model18
	}

	@Received public let service: Service
	@Instantiated public let model18: Model18
}

@Instantiable
public final class Model18: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam19: Instantiable {
	public init(service: Service, model19: Model19) {
		self.service = service
		self.model19 = model19
	}

	@Received public let service: Service
	@Instantiated public let model19: Model19
}

@Instantiable
public final class Model19: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam20: Instantiable {
	public init(service: Service, model20: Model20) {
		self.service = service
		self.model20 = model20
	}

	@Received public let service: Service
	@Instantiated public let model20: Model20
}

@Instantiable
public final class Model20: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam21: Instantiable {
	public init(service: Service, model21: Model21) {
		self.service = service
		self.model21 = model21
	}

	@Received public let service: Service
	@Instantiated public let model21: Model21
}

@Instantiable
public final class Model21: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam22: Instantiable {
	public init(service: Service, model22: Model22) {
		self.service = service
		self.model22 = model22
	}

	@Received public let service: Service
	@Instantiated public let model22: Model22
}

@Instantiable
public final class Model22: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam23: Instantiable {
	public init(service: Service, model23: Model23) {
		self.service = service
		self.model23 = model23
	}

	@Received public let service: Service
	@Instantiated public let model23: Model23
}

@Instantiable
public final class Model23: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam24: Instantiable {
	public init(service: Service, model24: Model24) {
		self.service = service
		self.model24 = model24
	}

	@Received public let service: Service
	@Instantiated public let model24: Model24
}

@Instantiable
public final class Model24: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam25: Instantiable {
	public init(service: Service, model25: Model25) {
		self.service = service
		self.model25 = model25
	}

	@Received public let service: Service
	@Instantiated public let model25: Model25
}

@Instantiable
public final class Model25: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam26: Instantiable {
	public init(service: Service, model26: Model26) {
		self.service = service
		self.model26 = model26
	}

	@Received public let service: Service
	@Instantiated public let model26: Model26
}

@Instantiable
public final class Model26: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam27: Instantiable {
	public init(service: Service, model27: Model27) {
		self.service = service
		self.model27 = model27
	}

	@Received public let service: Service
	@Instantiated public let model27: Model27
}

@Instantiable
public final class Model27: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam28: Instantiable {
	public init(service: Service, model28: Model28) {
		self.service = service
		self.model28 = model28
	}

	@Received public let service: Service
	@Instantiated public let model28: Model28
}

@Instantiable
public final class Model28: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam29: Instantiable {
	public init(service: Service, model29: Model29) {
		self.service = service
		self.model29 = model29
	}

	@Received public let service: Service
	@Instantiated public let model29: Model29
}

@Instantiable
public final class Model29: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam30: Instantiable {
	public init(service: Service, model30: Model30) {
		self.service = service
		self.model30 = model30
	}

	@Received public let service: Service
	@Instantiated public let model30: Model30
}

@Instantiable
public final class Model30: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam31: Instantiable {
	public init(service: Service, model31: Model31) {
		self.service = service
		self.model31 = model31
	}

	@Received public let service: Service
	@Instantiated public let model31: Model31
}

@Instantiable
public final class Model31: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam32: Instantiable {
	public init(service: Service, model32: Model32) {
		self.service = service
		self.model32 = model32
	}

	@Received public let service: Service
	@Instantiated public let model32: Model32
}

@Instantiable
public final class Model32: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam33: Instantiable {
	public init(service: Service, model33: Model33) {
		self.service = service
		self.model33 = model33
	}

	@Received public let service: Service
	@Instantiated public let model33: Model33
}

@Instantiable
public final class Model33: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam34: Instantiable {
	public init(service: Service, model34: Model34) {
		self.service = service
		self.model34 = model34
	}

	@Received public let service: Service
	@Instantiated public let model34: Model34
}

@Instantiable
public final class Model34: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam35: Instantiable {
	public init(service: Service, model35: Model35) {
		self.service = service
		self.model35 = model35
	}

	@Received public let service: Service
	@Instantiated public let model35: Model35
}

@Instantiable
public final class Model35: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam36: Instantiable {
	public init(service: Service, model36: Model36) {
		self.service = service
		self.model36 = model36
	}

	@Received public let service: Service
	@Instantiated public let model36: Model36
}

@Instantiable
public final class Model36: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam37: Instantiable {
	public init(service: Service, model37: Model37) {
		self.service = service
		self.model37 = model37
	}

	@Received public let service: Service
	@Instantiated public let model37: Model37
}

@Instantiable
public final class Model37: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam38: Instantiable {
	public init(service: Service, model38: Model38) {
		self.service = service
		self.model38 = model38
	}

	@Received public let service: Service
	@Instantiated public let model38: Model38
}

@Instantiable
public final class Model38: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam39: Instantiable {
	public init(service: Service, model39: Model39) {
		self.service = service
		self.model39 = model39
	}

	@Received public let service: Service
	@Instantiated public let model39: Model39
}

@Instantiable
public final class Model39: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam40: Instantiable {
	public init(service: Service, model40: Model40) {
		self.service = service
		self.model40 = model40
	}

	@Received public let service: Service
	@Instantiated public let model40: Model40
}

@Instantiable
public final class Model40: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam41: Instantiable {
	public init(service: Service, model41: Model41) {
		self.service = service
		self.model41 = model41
	}

	@Received public let service: Service
	@Instantiated public let model41: Model41
}

@Instantiable
public final class Model41: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam42: Instantiable {
	public init(service: Service, model42: Model42) {
		self.service = service
		self.model42 = model42
	}

	@Received public let service: Service
	@Instantiated public let model42: Model42
}

@Instantiable
public final class Model42: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam43: Instantiable {
	public init(service: Service, model43: Model43) {
		self.service = service
		self.model43 = model43
	}

	@Received public let service: Service
	@Instantiated public let model43: Model43
}

@Instantiable
public final class Model43: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam44: Instantiable {
	public init(service: Service, model44: Model44) {
		self.service = service
		self.model44 = model44
	}

	@Received public let service: Service
	@Instantiated public let model44: Model44
}

@Instantiable
public final class Model44: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam45: Instantiable {
	public init(service: Service, model45: Model45) {
		self.service = service
		self.model45 = model45
	}

	@Received public let service: Service
	@Instantiated public let model45: Model45
}

@Instantiable
public final class Model45: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam46: Instantiable {
	public init(service: Service, model46: Model46) {
		self.service = service
		self.model46 = model46
	}

	@Received public let service: Service
	@Instantiated public let model46: Model46
}

@Instantiable
public final class Model46: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam47: Instantiable {
	public init(service: Service, model47: Model47) {
		self.service = service
		self.model47 = model47
	}

	@Received public let service: Service
	@Instantiated public let model47: Model47
}

@Instantiable
public final class Model47: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam48: Instantiable {
	public init(service: Service, model48: Model48) {
		self.service = service
		self.model48 = model48
	}

	@Received public let service: Service
	@Instantiated public let model48: Model48
}

@Instantiable
public final class Model48: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam49: Instantiable {
	public init(service: Service, model49: Model49) {
		self.service = service
		self.model49 = model49
	}

	@Received public let service: Service
	@Instantiated public let model49: Model49
}

@Instantiable
public final class Model49: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam50: Instantiable {
	public init(service: Service, model50: Model50) {
		self.service = service
		self.model50 = model50
	}

	@Received public let service: Service
	@Instantiated public let model50: Model50
}

@Instantiable
public final class Model50: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam51: Instantiable {
	public init(service: Service, model51: Model51) {
		self.service = service
		self.model51 = model51
	}

	@Received public let service: Service
	@Instantiated public let model51: Model51
}

@Instantiable
public final class Model51: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam52: Instantiable {
	public init(service: Service, model52: Model52) {
		self.service = service
		self.model52 = model52
	}

	@Received public let service: Service
	@Instantiated public let model52: Model52
}

@Instantiable
public final class Model52: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam53: Instantiable {
	public init(service: Service, model53: Model53) {
		self.service = service
		self.model53 = model53
	}

	@Received public let service: Service
	@Instantiated public let model53: Model53
}

@Instantiable
public final class Model53: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam54: Instantiable {
	public init(service: Service, model54: Model54) {
		self.service = service
		self.model54 = model54
	}

	@Received public let service: Service
	@Instantiated public let model54: Model54
}

@Instantiable
public final class Model54: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam55: Instantiable {
	public init(service: Service, model55: Model55) {
		self.service = service
		self.model55 = model55
	}

	@Received public let service: Service
	@Instantiated public let model55: Model55
}

@Instantiable
public final class Model55: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam56: Instantiable {
	public init(service: Service, model56: Model56) {
		self.service = service
		self.model56 = model56
	}

	@Received public let service: Service
	@Instantiated public let model56: Model56
}

@Instantiable
public final class Model56: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam57: Instantiable {
	public init(service: Service, model57: Model57) {
		self.service = service
		self.model57 = model57
	}

	@Received public let service: Service
	@Instantiated public let model57: Model57
}

@Instantiable
public final class Model57: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam58: Instantiable {
	public init(service: Service, model58: Model58) {
		self.service = service
		self.model58 = model58
	}

	@Received public let service: Service
	@Instantiated public let model58: Model58
}

@Instantiable
public final class Model58: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam59: Instantiable {
	public init(service: Service, model59: Model59) {
		self.service = service
		self.model59 = model59
	}

	@Received public let service: Service
	@Instantiated public let model59: Model59
}

@Instantiable
public final class Model59: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam60: Instantiable {
	public init(service: Service, model60: Model60) {
		self.service = service
		self.model60 = model60
	}

	@Received public let service: Service
	@Instantiated public let model60: Model60
}

@Instantiable
public final class Model60: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam61: Instantiable {
	public init(service: Service, model61: Model61) {
		self.service = service
		self.model61 = model61
	}

	@Received public let service: Service
	@Instantiated public let model61: Model61
}

@Instantiable
public final class Model61: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam62: Instantiable {
	public init(service: Service, model62: Model62) {
		self.service = service
		self.model62 = model62
	}

	@Received public let service: Service
	@Instantiated public let model62: Model62
}

@Instantiable
public final class Model62: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam63: Instantiable {
	public init(service: Service, model63: Model63) {
		self.service = service
		self.model63 = model63
	}

	@Received public let service: Service
	@Instantiated public let model63: Model63
}

@Instantiable
public final class Model63: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam64: Instantiable {
	public init(service: Service, model64: Model64) {
		self.service = service
		self.model64 = model64
	}

	@Received public let service: Service
	@Instantiated public let model64: Model64
}

@Instantiable
public final class Model64: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam65: Instantiable {
	public init(service: Service, model65: Model65) {
		self.service = service
		self.model65 = model65
	}

	@Received public let service: Service
	@Instantiated public let model65: Model65
}

@Instantiable
public final class Model65: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam66: Instantiable {
	public init(service: Service, model66: Model66) {
		self.service = service
		self.model66 = model66
	}

	@Received public let service: Service
	@Instantiated public let model66: Model66
}

@Instantiable
public final class Model66: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam67: Instantiable {
	public init(service: Service, model67: Model67) {
		self.service = service
		self.model67 = model67
	}

	@Received public let service: Service
	@Instantiated public let model67: Model67
}

@Instantiable
public final class Model67: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam68: Instantiable {
	public init(service: Service, model68: Model68) {
		self.service = service
		self.model68 = model68
	}

	@Received public let service: Service
	@Instantiated public let model68: Model68
}

@Instantiable
public final class Model68: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam69: Instantiable {
	public init(service: Service, model69: Model69) {
		self.service = service
		self.model69 = model69
	}

	@Received public let service: Service
	@Instantiated public let model69: Model69
}

@Instantiable
public final class Model69: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam70: Instantiable {
	public init(service: Service, model70: Model70) {
		self.service = service
		self.model70 = model70
	}

	@Received public let service: Service
	@Instantiated public let model70: Model70
}

@Instantiable
public final class Model70: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam71: Instantiable {
	public init(service: Service, model71: Model71) {
		self.service = service
		self.model71 = model71
	}

	@Received public let service: Service
	@Instantiated public let model71: Model71
}

@Instantiable
public final class Model71: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam72: Instantiable {
	public init(service: Service, model72: Model72) {
		self.service = service
		self.model72 = model72
	}

	@Received public let service: Service
	@Instantiated public let model72: Model72
}

@Instantiable
public final class Model72: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam73: Instantiable {
	public init(service: Service, model73: Model73) {
		self.service = service
		self.model73 = model73
	}

	@Received public let service: Service
	@Instantiated public let model73: Model73
}

@Instantiable
public final class Model73: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam74: Instantiable {
	public init(service: Service, model74: Model74) {
		self.service = service
		self.model74 = model74
	}

	@Received public let service: Service
	@Instantiated public let model74: Model74
}

@Instantiable
public final class Model74: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam75: Instantiable {
	public init(service: Service, model75: Model75) {
		self.service = service
		self.model75 = model75
	}

	@Received public let service: Service
	@Instantiated public let model75: Model75
}

@Instantiable
public final class Model75: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam76: Instantiable {
	public init(service: Service, model76: Model76) {
		self.service = service
		self.model76 = model76
	}

	@Received public let service: Service
	@Instantiated public let model76: Model76
}

@Instantiable
public final class Model76: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam77: Instantiable {
	public init(service: Service, model77: Model77) {
		self.service = service
		self.model77 = model77
	}

	@Received public let service: Service
	@Instantiated public let model77: Model77
}

@Instantiable
public final class Model77: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam78: Instantiable {
	public init(service: Service, model78: Model78) {
		self.service = service
		self.model78 = model78
	}

	@Received public let service: Service
	@Instantiated public let model78: Model78
}

@Instantiable
public final class Model78: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam79: Instantiable {
	public init(service: Service, model79: Model79) {
		self.service = service
		self.model79 = model79
	}

	@Received public let service: Service
	@Instantiated public let model79: Model79
}

@Instantiable
public final class Model79: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam80: Instantiable {
	public init(service: Service, model80: Model80) {
		self.service = service
		self.model80 = model80
	}

	@Received public let service: Service
	@Instantiated public let model80: Model80
}

@Instantiable
public final class Model80: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam81: Instantiable {
	public init(service: Service, model81: Model81) {
		self.service = service
		self.model81 = model81
	}

	@Received public let service: Service
	@Instantiated public let model81: Model81
}

@Instantiable
public final class Model81: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam82: Instantiable {
	public init(service: Service, model82: Model82) {
		self.service = service
		self.model82 = model82
	}

	@Received public let service: Service
	@Instantiated public let model82: Model82
}

@Instantiable
public final class Model82: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam83: Instantiable {
	public init(service: Service, model83: Model83) {
		self.service = service
		self.model83 = model83
	}

	@Received public let service: Service
	@Instantiated public let model83: Model83
}

@Instantiable
public final class Model83: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam84: Instantiable {
	public init(service: Service, model84: Model84) {
		self.service = service
		self.model84 = model84
	}

	@Received public let service: Service
	@Instantiated public let model84: Model84
}

@Instantiable
public final class Model84: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam85: Instantiable {
	public init(service: Service, model85: Model85) {
		self.service = service
		self.model85 = model85
	}

	@Received public let service: Service
	@Instantiated public let model85: Model85
}

@Instantiable
public final class Model85: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam86: Instantiable {
	public init(service: Service, model86: Model86) {
		self.service = service
		self.model86 = model86
	}

	@Received public let service: Service
	@Instantiated public let model86: Model86
}

@Instantiable
public final class Model86: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam87: Instantiable {
	public init(service: Service, model87: Model87) {
		self.service = service
		self.model87 = model87
	}

	@Received public let service: Service
	@Instantiated public let model87: Model87
}

@Instantiable
public final class Model87: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam88: Instantiable {
	public init(service: Service, model88: Model88) {
		self.service = service
		self.model88 = model88
	}

	@Received public let service: Service
	@Instantiated public let model88: Model88
}

@Instantiable
public final class Model88: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam89: Instantiable {
	public init(service: Service, model89: Model89) {
		self.service = service
		self.model89 = model89
	}

	@Received public let service: Service
	@Instantiated public let model89: Model89
}

@Instantiable
public final class Model89: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam90: Instantiable {
	public init(service: Service, model90: Model90) {
		self.service = service
		self.model90 = model90
	}

	@Received public let service: Service
	@Instantiated public let model90: Model90
}

@Instantiable
public final class Model90: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam91: Instantiable {
	public init(service: Service, model91: Model91) {
		self.service = service
		self.model91 = model91
	}

	@Received public let service: Service
	@Instantiated public let model91: Model91
}

@Instantiable
public final class Model91: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam92: Instantiable {
	public init(service: Service, model92: Model92) {
		self.service = service
		self.model92 = model92
	}

	@Received public let service: Service
	@Instantiated public let model92: Model92
}

@Instantiable
public final class Model92: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam93: Instantiable {
	public init(service: Service, model93: Model93) {
		self.service = service
		self.model93 = model93
	}

	@Received public let service: Service
	@Instantiated public let model93: Model93
}

@Instantiable
public final class Model93: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam94: Instantiable {
	public init(service: Service, model94: Model94) {
		self.service = service
		self.model94 = model94
	}

	@Received public let service: Service
	@Instantiated public let model94: Model94
}

@Instantiable
public final class Model94: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam95: Instantiable {
	public init(service: Service, model95: Model95) {
		self.service = service
		self.model95 = model95
	}

	@Received public let service: Service
	@Instantiated public let model95: Model95
}

@Instantiable
public final class Model95: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam96: Instantiable {
	public init(service: Service, model96: Model96) {
		self.service = service
		self.model96 = model96
	}

	@Received public let service: Service
	@Instantiated public let model96: Model96
}

@Instantiable
public final class Model96: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam97: Instantiable {
	public init(service: Service, model97: Model97) {
		self.service = service
		self.model97 = model97
	}

	@Received public let service: Service
	@Instantiated public let model97: Model97
}

@Instantiable
public final class Model97: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam98: Instantiable {
	public init(service: Service, model98: Model98) {
		self.service = service
		self.model98 = model98
	}

	@Received public let service: Service
	@Instantiated public let model98: Model98
}

@Instantiable
public final class Model98: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam99: Instantiable {
	public init(service: Service, model99: Model99) {
		self.service = service
		self.model99 = model99
	}

	@Received public let service: Service
	@Instantiated public let model99: Model99
}

@Instantiable
public final class Model99: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam100: Instantiable {
	public init(service: Service, model100: Model100) {
		self.service = service
		self.model100 = model100
	}

	@Received public let service: Service
	@Instantiated public let model100: Model100
}

@Instantiable
public final class Model100: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam101: Instantiable {
	public init(service: Service, model101: Model101) {
		self.service = service
		self.model101 = model101
	}

	@Received public let service: Service
	@Instantiated public let model101: Model101
}

@Instantiable
public final class Model101: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam102: Instantiable {
	public init(service: Service, model102: Model102) {
		self.service = service
		self.model102 = model102
	}

	@Received public let service: Service
	@Instantiated public let model102: Model102
}

@Instantiable
public final class Model102: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam103: Instantiable {
	public init(service: Service, model103: Model103) {
		self.service = service
		self.model103 = model103
	}

	@Received public let service: Service
	@Instantiated public let model103: Model103
}

@Instantiable
public final class Model103: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam104: Instantiable {
	public init(service: Service, model104: Model104) {
		self.service = service
		self.model104 = model104
	}

	@Received public let service: Service
	@Instantiated public let model104: Model104
}

@Instantiable
public final class Model104: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam105: Instantiable {
	public init(service: Service, model105: Model105) {
		self.service = service
		self.model105 = model105
	}

	@Received public let service: Service
	@Instantiated public let model105: Model105
}

@Instantiable
public final class Model105: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam106: Instantiable {
	public init(service: Service, model106: Model106) {
		self.service = service
		self.model106 = model106
	}

	@Received public let service: Service
	@Instantiated public let model106: Model106
}

@Instantiable
public final class Model106: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam107: Instantiable {
	public init(service: Service, model107: Model107) {
		self.service = service
		self.model107 = model107
	}

	@Received public let service: Service
	@Instantiated public let model107: Model107
}

@Instantiable
public final class Model107: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam108: Instantiable {
	public init(service: Service, model108: Model108) {
		self.service = service
		self.model108 = model108
	}

	@Received public let service: Service
	@Instantiated public let model108: Model108
}

@Instantiable
public final class Model108: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam109: Instantiable {
	public init(service: Service, model109: Model109) {
		self.service = service
		self.model109 = model109
	}

	@Received public let service: Service
	@Instantiated public let model109: Model109
}

@Instantiable
public final class Model109: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam110: Instantiable {
	public init(service: Service, model110: Model110) {
		self.service = service
		self.model110 = model110
	}

	@Received public let service: Service
	@Instantiated public let model110: Model110
}

@Instantiable
public final class Model110: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam111: Instantiable {
	public init(service: Service, model111: Model111) {
		self.service = service
		self.model111 = model111
	}

	@Received public let service: Service
	@Instantiated public let model111: Model111
}

@Instantiable
public final class Model111: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam112: Instantiable {
	public init(service: Service, model112: Model112) {
		self.service = service
		self.model112 = model112
	}

	@Received public let service: Service
	@Instantiated public let model112: Model112
}

@Instantiable
public final class Model112: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam113: Instantiable {
	public init(service: Service, model113: Model113) {
		self.service = service
		self.model113 = model113
	}

	@Received public let service: Service
	@Instantiated public let model113: Model113
}

@Instantiable
public final class Model113: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam114: Instantiable {
	public init(service: Service, model114: Model114) {
		self.service = service
		self.model114 = model114
	}

	@Received public let service: Service
	@Instantiated public let model114: Model114
}

@Instantiable
public final class Model114: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam115: Instantiable {
	public init(service: Service, model115: Model115) {
		self.service = service
		self.model115 = model115
	}

	@Received public let service: Service
	@Instantiated public let model115: Model115
}

@Instantiable
public final class Model115: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam116: Instantiable {
	public init(service: Service, model116: Model116) {
		self.service = service
		self.model116 = model116
	}

	@Received public let service: Service
	@Instantiated public let model116: Model116
}

@Instantiable
public final class Model116: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam117: Instantiable {
	public init(service: Service, model117: Model117) {
		self.service = service
		self.model117 = model117
	}

	@Received public let service: Service
	@Instantiated public let model117: Model117
}

@Instantiable
public final class Model117: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam118: Instantiable {
	public init(service: Service, model118: Model118) {
		self.service = service
		self.model118 = model118
	}

	@Received public let service: Service
	@Instantiated public let model118: Model118
}

@Instantiable
public final class Model118: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam119: Instantiable {
	public init(service: Service, model119: Model119) {
		self.service = service
		self.model119 = model119
	}

	@Received public let service: Service
	@Instantiated public let model119: Model119
}

@Instantiable
public final class Model119: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam120: Instantiable {
	public init(service: Service, model120: Model120) {
		self.service = service
		self.model120 = model120
	}

	@Received public let service: Service
	@Instantiated public let model120: Model120
}

@Instantiable
public final class Model120: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam121: Instantiable {
	public init(service: Service, model121: Model121) {
		self.service = service
		self.model121 = model121
	}

	@Received public let service: Service
	@Instantiated public let model121: Model121
}

@Instantiable
public final class Model121: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam122: Instantiable {
	public init(service: Service, model122: Model122) {
		self.service = service
		self.model122 = model122
	}

	@Received public let service: Service
	@Instantiated public let model122: Model122
}

@Instantiable
public final class Model122: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam123: Instantiable {
	public init(service: Service, model123: Model123) {
		self.service = service
		self.model123 = model123
	}

	@Received public let service: Service
	@Instantiated public let model123: Model123
}

@Instantiable
public final class Model123: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam124: Instantiable {
	public init(service: Service, model124: Model124) {
		self.service = service
		self.model124 = model124
	}

	@Received public let service: Service
	@Instantiated public let model124: Model124
}

@Instantiable
public final class Model124: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam125: Instantiable {
	public init(service: Service, model125: Model125) {
		self.service = service
		self.model125 = model125
	}

	@Received public let service: Service
	@Instantiated public let model125: Model125
}

@Instantiable
public final class Model125: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam126: Instantiable {
	public init(service: Service, model126: Model126) {
		self.service = service
		self.model126 = model126
	}

	@Received public let service: Service
	@Instantiated public let model126: Model126
}

@Instantiable
public final class Model126: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam127: Instantiable {
	public init(service: Service, model127: Model127) {
		self.service = service
		self.model127 = model127
	}

	@Received public let service: Service
	@Instantiated public let model127: Model127
}

@Instantiable
public final class Model127: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam128: Instantiable {
	public init(service: Service, model128: Model128) {
		self.service = service
		self.model128 = model128
	}

	@Received public let service: Service
	@Instantiated public let model128: Model128
}

@Instantiable
public final class Model128: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam129: Instantiable {
	public init(service: Service, model129: Model129) {
		self.service = service
		self.model129 = model129
	}

	@Received public let service: Service
	@Instantiated public let model129: Model129
}

@Instantiable
public final class Model129: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam130: Instantiable {
	public init(service: Service, model130: Model130) {
		self.service = service
		self.model130 = model130
	}

	@Received public let service: Service
	@Instantiated public let model130: Model130
}

@Instantiable
public final class Model130: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam131: Instantiable {
	public init(service: Service, model131: Model131) {
		self.service = service
		self.model131 = model131
	}

	@Received public let service: Service
	@Instantiated public let model131: Model131
}

@Instantiable
public final class Model131: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam132: Instantiable {
	public init(service: Service, model132: Model132) {
		self.service = service
		self.model132 = model132
	}

	@Received public let service: Service
	@Instantiated public let model132: Model132
}

@Instantiable
public final class Model132: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam133: Instantiable {
	public init(service: Service, model133: Model133) {
		self.service = service
		self.model133 = model133
	}

	@Received public let service: Service
	@Instantiated public let model133: Model133
}

@Instantiable
public final class Model133: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam134: Instantiable {
	public init(service: Service, model134: Model134) {
		self.service = service
		self.model134 = model134
	}

	@Received public let service: Service
	@Instantiated public let model134: Model134
}

@Instantiable
public final class Model134: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam135: Instantiable {
	public init(service: Service, model135: Model135) {
		self.service = service
		self.model135 = model135
	}

	@Received public let service: Service
	@Instantiated public let model135: Model135
}

@Instantiable
public final class Model135: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam136: Instantiable {
	public init(service: Service, model136: Model136) {
		self.service = service
		self.model136 = model136
	}

	@Received public let service: Service
	@Instantiated public let model136: Model136
}

@Instantiable
public final class Model136: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam137: Instantiable {
	public init(service: Service, model137: Model137) {
		self.service = service
		self.model137 = model137
	}

	@Received public let service: Service
	@Instantiated public let model137: Model137
}

@Instantiable
public final class Model137: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam138: Instantiable {
	public init(service: Service, model138: Model138) {
		self.service = service
		self.model138 = model138
	}

	@Received public let service: Service
	@Instantiated public let model138: Model138
}

@Instantiable
public final class Model138: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam139: Instantiable {
	public init(service: Service, model139: Model139) {
		self.service = service
		self.model139 = model139
	}

	@Received public let service: Service
	@Instantiated public let model139: Model139
}

@Instantiable
public final class Model139: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam140: Instantiable {
	public init(service: Service, model140: Model140) {
		self.service = service
		self.model140 = model140
	}

	@Received public let service: Service
	@Instantiated public let model140: Model140
}

@Instantiable
public final class Model140: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam141: Instantiable {
	public init(service: Service, model141: Model141) {
		self.service = service
		self.model141 = model141
	}

	@Received public let service: Service
	@Instantiated public let model141: Model141
}

@Instantiable
public final class Model141: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam142: Instantiable {
	public init(service: Service, model142: Model142) {
		self.service = service
		self.model142 = model142
	}

	@Received public let service: Service
	@Instantiated public let model142: Model142
}

@Instantiable
public final class Model142: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam143: Instantiable {
	public init(service: Service, model143: Model143) {
		self.service = service
		self.model143 = model143
	}

	@Received public let service: Service
	@Instantiated public let model143: Model143
}

@Instantiable
public final class Model143: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam144: Instantiable {
	public init(service: Service, model144: Model144) {
		self.service = service
		self.model144 = model144
	}

	@Received public let service: Service
	@Instantiated public let model144: Model144
}

@Instantiable
public final class Model144: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam145: Instantiable {
	public init(service: Service, model145: Model145) {
		self.service = service
		self.model145 = model145
	}

	@Received public let service: Service
	@Instantiated public let model145: Model145
}

@Instantiable
public final class Model145: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam146: Instantiable {
	public init(service: Service, model146: Model146) {
		self.service = service
		self.model146 = model146
	}

	@Received public let service: Service
	@Instantiated public let model146: Model146
}

@Instantiable
public final class Model146: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam147: Instantiable {
	public init(service: Service, model147: Model147) {
		self.service = service
		self.model147 = model147
	}

	@Received public let service: Service
	@Instantiated public let model147: Model147
}

@Instantiable
public final class Model147: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam148: Instantiable {
	public init(service: Service, model148: Model148) {
		self.service = service
		self.model148 = model148
	}

	@Received public let service: Service
	@Instantiated public let model148: Model148
}

@Instantiable
public final class Model148: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam149: Instantiable {
	public init(service: Service, model149: Model149) {
		self.service = service
		self.model149 = model149
	}

	@Received public let service: Service
	@Instantiated public let model149: Model149
}

@Instantiable
public final class Model149: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam150: Instantiable {
	public init(service: Service, model150: Model150) {
		self.service = service
		self.model150 = model150
	}

	@Received public let service: Service
	@Instantiated public let model150: Model150
}

@Instantiable
public final class Model150: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam151: Instantiable {
	public init(service: Service, model151: Model151) {
		self.service = service
		self.model151 = model151
	}

	@Received public let service: Service
	@Instantiated public let model151: Model151
}

@Instantiable
public final class Model151: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam152: Instantiable {
	public init(service: Service, model152: Model152) {
		self.service = service
		self.model152 = model152
	}

	@Received public let service: Service
	@Instantiated public let model152: Model152
}

@Instantiable
public final class Model152: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam153: Instantiable {
	public init(service: Service, model153: Model153) {
		self.service = service
		self.model153 = model153
	}

	@Received public let service: Service
	@Instantiated public let model153: Model153
}

@Instantiable
public final class Model153: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam154: Instantiable {
	public init(service: Service, model154: Model154) {
		self.service = service
		self.model154 = model154
	}

	@Received public let service: Service
	@Instantiated public let model154: Model154
}

@Instantiable
public final class Model154: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam155: Instantiable {
	public init(service: Service, model155: Model155) {
		self.service = service
		self.model155 = model155
	}

	@Received public let service: Service
	@Instantiated public let model155: Model155
}

@Instantiable
public final class Model155: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam156: Instantiable {
	public init(service: Service, model156: Model156) {
		self.service = service
		self.model156 = model156
	}

	@Received public let service: Service
	@Instantiated public let model156: Model156
}

@Instantiable
public final class Model156: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam157: Instantiable {
	public init(service: Service, model157: Model157) {
		self.service = service
		self.model157 = model157
	}

	@Received public let service: Service
	@Instantiated public let model157: Model157
}

@Instantiable
public final class Model157: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam158: Instantiable {
	public init(service: Service, model158: Model158) {
		self.service = service
		self.model158 = model158
	}

	@Received public let service: Service
	@Instantiated public let model158: Model158
}

@Instantiable
public final class Model158: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam159: Instantiable {
	public init(service: Service, model159: Model159) {
		self.service = service
		self.model159 = model159
	}

	@Received public let service: Service
	@Instantiated public let model159: Model159
}

@Instantiable
public final class Model159: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam160: Instantiable {
	public init(service: Service, model160: Model160) {
		self.service = service
		self.model160 = model160
	}

	@Received public let service: Service
	@Instantiated public let model160: Model160
}

@Instantiable
public final class Model160: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam161: Instantiable {
	public init(service: Service, model161: Model161) {
		self.service = service
		self.model161 = model161
	}

	@Received public let service: Service
	@Instantiated public let model161: Model161
}

@Instantiable
public final class Model161: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam162: Instantiable {
	public init(service: Service, model162: Model162) {
		self.service = service
		self.model162 = model162
	}

	@Received public let service: Service
	@Instantiated public let model162: Model162
}

@Instantiable
public final class Model162: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam163: Instantiable {
	public init(service: Service, model163: Model163) {
		self.service = service
		self.model163 = model163
	}

	@Received public let service: Service
	@Instantiated public let model163: Model163
}

@Instantiable
public final class Model163: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam164: Instantiable {
	public init(service: Service, model164: Model164) {
		self.service = service
		self.model164 = model164
	}

	@Received public let service: Service
	@Instantiated public let model164: Model164
}

@Instantiable
public final class Model164: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam165: Instantiable {
	public init(service: Service, model165: Model165) {
		self.service = service
		self.model165 = model165
	}

	@Received public let service: Service
	@Instantiated public let model165: Model165
}

@Instantiable
public final class Model165: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam166: Instantiable {
	public init(service: Service, model166: Model166) {
		self.service = service
		self.model166 = model166
	}

	@Received public let service: Service
	@Instantiated public let model166: Model166
}

@Instantiable
public final class Model166: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam167: Instantiable {
	public init(service: Service, model167: Model167) {
		self.service = service
		self.model167 = model167
	}

	@Received public let service: Service
	@Instantiated public let model167: Model167
}

@Instantiable
public final class Model167: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam168: Instantiable {
	public init(service: Service, model168: Model168) {
		self.service = service
		self.model168 = model168
	}

	@Received public let service: Service
	@Instantiated public let model168: Model168
}

@Instantiable
public final class Model168: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam169: Instantiable {
	public init(service: Service, model169: Model169) {
		self.service = service
		self.model169 = model169
	}

	@Received public let service: Service
	@Instantiated public let model169: Model169
}

@Instantiable
public final class Model169: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam170: Instantiable {
	public init(service: Service, model170: Model170) {
		self.service = service
		self.model170 = model170
	}

	@Received public let service: Service
	@Instantiated public let model170: Model170
}

@Instantiable
public final class Model170: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam171: Instantiable {
	public init(service: Service, model171: Model171) {
		self.service = service
		self.model171 = model171
	}

	@Received public let service: Service
	@Instantiated public let model171: Model171
}

@Instantiable
public final class Model171: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam172: Instantiable {
	public init(service: Service, model172: Model172) {
		self.service = service
		self.model172 = model172
	}

	@Received public let service: Service
	@Instantiated public let model172: Model172
}

@Instantiable
public final class Model172: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam173: Instantiable {
	public init(service: Service, model173: Model173) {
		self.service = service
		self.model173 = model173
	}

	@Received public let service: Service
	@Instantiated public let model173: Model173
}

@Instantiable
public final class Model173: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam174: Instantiable {
	public init(service: Service, model174: Model174) {
		self.service = service
		self.model174 = model174
	}

	@Received public let service: Service
	@Instantiated public let model174: Model174
}

@Instantiable
public final class Model174: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam175: Instantiable {
	public init(service: Service, model175: Model175) {
		self.service = service
		self.model175 = model175
	}

	@Received public let service: Service
	@Instantiated public let model175: Model175
}

@Instantiable
public final class Model175: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam176: Instantiable {
	public init(service: Service, model176: Model176) {
		self.service = service
		self.model176 = model176
	}

	@Received public let service: Service
	@Instantiated public let model176: Model176
}

@Instantiable
public final class Model176: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam177: Instantiable {
	public init(service: Service, model177: Model177) {
		self.service = service
		self.model177 = model177
	}

	@Received public let service: Service
	@Instantiated public let model177: Model177
}

@Instantiable
public final class Model177: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam178: Instantiable {
	public init(service: Service, model178: Model178) {
		self.service = service
		self.model178 = model178
	}

	@Received public let service: Service
	@Instantiated public let model178: Model178
}

@Instantiable
public final class Model178: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam179: Instantiable {
	public init(service: Service, model179: Model179) {
		self.service = service
		self.model179 = model179
	}

	@Received public let service: Service
	@Instantiated public let model179: Model179
}

@Instantiable
public final class Model179: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam180: Instantiable {
	public init(service: Service, model180: Model180) {
		self.service = service
		self.model180 = model180
	}

	@Received public let service: Service
	@Instantiated public let model180: Model180
}

@Instantiable
public final class Model180: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam181: Instantiable {
	public init(service: Service, model181: Model181) {
		self.service = service
		self.model181 = model181
	}

	@Received public let service: Service
	@Instantiated public let model181: Model181
}

@Instantiable
public final class Model181: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam182: Instantiable {
	public init(service: Service, model182: Model182) {
		self.service = service
		self.model182 = model182
	}

	@Received public let service: Service
	@Instantiated public let model182: Model182
}

@Instantiable
public final class Model182: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam183: Instantiable {
	public init(service: Service, model183: Model183) {
		self.service = service
		self.model183 = model183
	}

	@Received public let service: Service
	@Instantiated public let model183: Model183
}

@Instantiable
public final class Model183: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam184: Instantiable {
	public init(service: Service, model184: Model184) {
		self.service = service
		self.model184 = model184
	}

	@Received public let service: Service
	@Instantiated public let model184: Model184
}

@Instantiable
public final class Model184: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam185: Instantiable {
	public init(service: Service, model185: Model185) {
		self.service = service
		self.model185 = model185
	}

	@Received public let service: Service
	@Instantiated public let model185: Model185
}

@Instantiable
public final class Model185: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam186: Instantiable {
	public init(service: Service, model186: Model186) {
		self.service = service
		self.model186 = model186
	}

	@Received public let service: Service
	@Instantiated public let model186: Model186
}

@Instantiable
public final class Model186: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam187: Instantiable {
	public init(service: Service, model187: Model187) {
		self.service = service
		self.model187 = model187
	}

	@Received public let service: Service
	@Instantiated public let model187: Model187
}

@Instantiable
public final class Model187: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam188: Instantiable {
	public init(service: Service, model188: Model188) {
		self.service = service
		self.model188 = model188
	}

	@Received public let service: Service
	@Instantiated public let model188: Model188
}

@Instantiable
public final class Model188: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam189: Instantiable {
	public init(service: Service, model189: Model189) {
		self.service = service
		self.model189 = model189
	}

	@Received public let service: Service
	@Instantiated public let model189: Model189
}

@Instantiable
public final class Model189: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam190: Instantiable {
	public init(service: Service, model190: Model190) {
		self.service = service
		self.model190 = model190
	}

	@Received public let service: Service
	@Instantiated public let model190: Model190
}

@Instantiable
public final class Model190: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam191: Instantiable {
	public init(service: Service, model191: Model191) {
		self.service = service
		self.model191 = model191
	}

	@Received public let service: Service
	@Instantiated public let model191: Model191
}

@Instantiable
public final class Model191: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam192: Instantiable {
	public init(service: Service, model192: Model192) {
		self.service = service
		self.model192 = model192
	}

	@Received public let service: Service
	@Instantiated public let model192: Model192
}

@Instantiable
public final class Model192: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam193: Instantiable {
	public init(service: Service, model193: Model193) {
		self.service = service
		self.model193 = model193
	}

	@Received public let service: Service
	@Instantiated public let model193: Model193
}

@Instantiable
public final class Model193: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam194: Instantiable {
	public init(service: Service, model194: Model194) {
		self.service = service
		self.model194 = model194
	}

	@Received public let service: Service
	@Instantiated public let model194: Model194
}

@Instantiable
public final class Model194: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam195: Instantiable {
	public init(service: Service, model195: Model195) {
		self.service = service
		self.model195 = model195
	}

	@Received public let service: Service
	@Instantiated public let model195: Model195
}

@Instantiable
public final class Model195: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam196: Instantiable {
	public init(service: Service, model196: Model196) {
		self.service = service
		self.model196 = model196
	}

	@Received public let service: Service
	@Instantiated public let model196: Model196
}

@Instantiable
public final class Model196: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam197: Instantiable {
	public init(service: Service, model197: Model197) {
		self.service = service
		self.model197 = model197
	}

	@Received public let service: Service
	@Instantiated public let model197: Model197
}

@Instantiable
public final class Model197: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam198: Instantiable {
	public init(service: Service, model198: Model198) {
		self.service = service
		self.model198 = model198
	}

	@Received public let service: Service
	@Instantiated public let model198: Model198
}

@Instantiable
public final class Model198: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam199: Instantiable {
	public init(service: Service, model199: Model199) {
		self.service = service
		self.model199 = model199
	}

	@Received public let service: Service
	@Instantiated public let model199: Model199
}

@Instantiable
public final class Model199: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam200: Instantiable {
	public init(service: Service, model200: Model200) {
		self.service = service
		self.model200 = model200
	}

	@Received public let service: Service
	@Instantiated public let model200: Model200
}

@Instantiable
public final class Model200: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam201: Instantiable {
	public init(service: Service, model201: Model201) {
		self.service = service
		self.model201 = model201
	}

	@Received public let service: Service
	@Instantiated public let model201: Model201
}

@Instantiable
public final class Model201: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam202: Instantiable {
	public init(service: Service, model202: Model202) {
		self.service = service
		self.model202 = model202
	}

	@Received public let service: Service
	@Instantiated public let model202: Model202
}

@Instantiable
public final class Model202: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam203: Instantiable {
	public init(service: Service, model203: Model203) {
		self.service = service
		self.model203 = model203
	}

	@Received public let service: Service
	@Instantiated public let model203: Model203
}

@Instantiable
public final class Model203: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam204: Instantiable {
	public init(service: Service, model204: Model204) {
		self.service = service
		self.model204 = model204
	}

	@Received public let service: Service
	@Instantiated public let model204: Model204
}

@Instantiable
public final class Model204: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam205: Instantiable {
	public init(service: Service, model205: Model205) {
		self.service = service
		self.model205 = model205
	}

	@Received public let service: Service
	@Instantiated public let model205: Model205
}

@Instantiable
public final class Model205: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam206: Instantiable {
	public init(service: Service, model206: Model206) {
		self.service = service
		self.model206 = model206
	}

	@Received public let service: Service
	@Instantiated public let model206: Model206
}

@Instantiable
public final class Model206: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam207: Instantiable {
	public init(service: Service, model207: Model207) {
		self.service = service
		self.model207 = model207
	}

	@Received public let service: Service
	@Instantiated public let model207: Model207
}

@Instantiable
public final class Model207: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam208: Instantiable {
	public init(service: Service, model208: Model208) {
		self.service = service
		self.model208 = model208
	}

	@Received public let service: Service
	@Instantiated public let model208: Model208
}

@Instantiable
public final class Model208: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam209: Instantiable {
	public init(service: Service, model209: Model209) {
		self.service = service
		self.model209 = model209
	}

	@Received public let service: Service
	@Instantiated public let model209: Model209
}

@Instantiable
public final class Model209: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam210: Instantiable {
	public init(service: Service, model210: Model210) {
		self.service = service
		self.model210 = model210
	}

	@Received public let service: Service
	@Instantiated public let model210: Model210
}

@Instantiable
public final class Model210: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam211: Instantiable {
	public init(service: Service, model211: Model211) {
		self.service = service
		self.model211 = model211
	}

	@Received public let service: Service
	@Instantiated public let model211: Model211
}

@Instantiable
public final class Model211: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam212: Instantiable {
	public init(service: Service, model212: Model212) {
		self.service = service
		self.model212 = model212
	}

	@Received public let service: Service
	@Instantiated public let model212: Model212
}

@Instantiable
public final class Model212: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam213: Instantiable {
	public init(service: Service, model213: Model213) {
		self.service = service
		self.model213 = model213
	}

	@Received public let service: Service
	@Instantiated public let model213: Model213
}

@Instantiable
public final class Model213: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam214: Instantiable {
	public init(service: Service, model214: Model214) {
		self.service = service
		self.model214 = model214
	}

	@Received public let service: Service
	@Instantiated public let model214: Model214
}

@Instantiable
public final class Model214: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam215: Instantiable {
	public init(service: Service, model215: Model215) {
		self.service = service
		self.model215 = model215
	}

	@Received public let service: Service
	@Instantiated public let model215: Model215
}

@Instantiable
public final class Model215: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam216: Instantiable {
	public init(service: Service, model216: Model216) {
		self.service = service
		self.model216 = model216
	}

	@Received public let service: Service
	@Instantiated public let model216: Model216
}

@Instantiable
public final class Model216: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam217: Instantiable {
	public init(service: Service, model217: Model217) {
		self.service = service
		self.model217 = model217
	}

	@Received public let service: Service
	@Instantiated public let model217: Model217
}

@Instantiable
public final class Model217: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam218: Instantiable {
	public init(service: Service, model218: Model218) {
		self.service = service
		self.model218 = model218
	}

	@Received public let service: Service
	@Instantiated public let model218: Model218
}

@Instantiable
public final class Model218: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam219: Instantiable {
	public init(service: Service, model219: Model219) {
		self.service = service
		self.model219 = model219
	}

	@Received public let service: Service
	@Instantiated public let model219: Model219
}

@Instantiable
public final class Model219: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam220: Instantiable {
	public init(service: Service, model220: Model220) {
		self.service = service
		self.model220 = model220
	}

	@Received public let service: Service
	@Instantiated public let model220: Model220
}

@Instantiable
public final class Model220: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam221: Instantiable {
	public init(service: Service, model221: Model221) {
		self.service = service
		self.model221 = model221
	}

	@Received public let service: Service
	@Instantiated public let model221: Model221
}

@Instantiable
public final class Model221: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam222: Instantiable {
	public init(service: Service, model222: Model222) {
		self.service = service
		self.model222 = model222
	}

	@Received public let service: Service
	@Instantiated public let model222: Model222
}

@Instantiable
public final class Model222: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam223: Instantiable {
	public init(service: Service, model223: Model223) {
		self.service = service
		self.model223 = model223
	}

	@Received public let service: Service
	@Instantiated public let model223: Model223
}

@Instantiable
public final class Model223: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam224: Instantiable {
	public init(service: Service, model224: Model224) {
		self.service = service
		self.model224 = model224
	}

	@Received public let service: Service
	@Instantiated public let model224: Model224
}

@Instantiable
public final class Model224: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam225: Instantiable {
	public init(service: Service, model225: Model225) {
		self.service = service
		self.model225 = model225
	}

	@Received public let service: Service
	@Instantiated public let model225: Model225
}

@Instantiable
public final class Model225: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam226: Instantiable {
	public init(service: Service, model226: Model226) {
		self.service = service
		self.model226 = model226
	}

	@Received public let service: Service
	@Instantiated public let model226: Model226
}

@Instantiable
public final class Model226: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam227: Instantiable {
	public init(service: Service, model227: Model227) {
		self.service = service
		self.model227 = model227
	}

	@Received public let service: Service
	@Instantiated public let model227: Model227
}

@Instantiable
public final class Model227: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam228: Instantiable {
	public init(service: Service, model228: Model228) {
		self.service = service
		self.model228 = model228
	}

	@Received public let service: Service
	@Instantiated public let model228: Model228
}

@Instantiable
public final class Model228: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam229: Instantiable {
	public init(service: Service, model229: Model229) {
		self.service = service
		self.model229 = model229
	}

	@Received public let service: Service
	@Instantiated public let model229: Model229
}

@Instantiable
public final class Model229: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam230: Instantiable {
	public init(service: Service, model230: Model230) {
		self.service = service
		self.model230 = model230
	}

	@Received public let service: Service
	@Instantiated public let model230: Model230
}

@Instantiable
public final class Model230: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam231: Instantiable {
	public init(service: Service, model231: Model231) {
		self.service = service
		self.model231 = model231
	}

	@Received public let service: Service
	@Instantiated public let model231: Model231
}

@Instantiable
public final class Model231: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam232: Instantiable {
	public init(service: Service, model232: Model232) {
		self.service = service
		self.model232 = model232
	}

	@Received public let service: Service
	@Instantiated public let model232: Model232
}

@Instantiable
public final class Model232: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam233: Instantiable {
	public init(service: Service, model233: Model233) {
		self.service = service
		self.model233 = model233
	}

	@Received public let service: Service
	@Instantiated public let model233: Model233
}

@Instantiable
public final class Model233: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam234: Instantiable {
	public init(service: Service, model234: Model234) {
		self.service = service
		self.model234 = model234
	}

	@Received public let service: Service
	@Instantiated public let model234: Model234
}

@Instantiable
public final class Model234: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam235: Instantiable {
	public init(service: Service, model235: Model235) {
		self.service = service
		self.model235 = model235
	}

	@Received public let service: Service
	@Instantiated public let model235: Model235
}

@Instantiable
public final class Model235: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam236: Instantiable {
	public init(service: Service, model236: Model236) {
		self.service = service
		self.model236 = model236
	}

	@Received public let service: Service
	@Instantiated public let model236: Model236
}

@Instantiable
public final class Model236: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam237: Instantiable {
	public init(service: Service, model237: Model237) {
		self.service = service
		self.model237 = model237
	}

	@Received public let service: Service
	@Instantiated public let model237: Model237
}

@Instantiable
public final class Model237: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam238: Instantiable {
	public init(service: Service, model238: Model238) {
		self.service = service
		self.model238 = model238
	}

	@Received public let service: Service
	@Instantiated public let model238: Model238
}

@Instantiable
public final class Model238: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam239: Instantiable {
	public init(service: Service, model239: Model239) {
		self.service = service
		self.model239 = model239
	}

	@Received public let service: Service
	@Instantiated public let model239: Model239
}

@Instantiable
public final class Model239: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam240: Instantiable {
	public init(service: Service, model240: Model240) {
		self.service = service
		self.model240 = model240
	}

	@Received public let service: Service
	@Instantiated public let model240: Model240
}

@Instantiable
public final class Model240: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam241: Instantiable {
	public init(service: Service, model241: Model241) {
		self.service = service
		self.model241 = model241
	}

	@Received public let service: Service
	@Instantiated public let model241: Model241
}

@Instantiable
public final class Model241: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam242: Instantiable {
	public init(service: Service, model242: Model242) {
		self.service = service
		self.model242 = model242
	}

	@Received public let service: Service
	@Instantiated public let model242: Model242
}

@Instantiable
public final class Model242: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam243: Instantiable {
	public init(service: Service, model243: Model243) {
		self.service = service
		self.model243 = model243
	}

	@Received public let service: Service
	@Instantiated public let model243: Model243
}

@Instantiable
public final class Model243: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam244: Instantiable {
	public init(service: Service, model244: Model244) {
		self.service = service
		self.model244 = model244
	}

	@Received public let service: Service
	@Instantiated public let model244: Model244
}

@Instantiable
public final class Model244: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam245: Instantiable {
	public init(service: Service, model245: Model245) {
		self.service = service
		self.model245 = model245
	}

	@Received public let service: Service
	@Instantiated public let model245: Model245
}

@Instantiable
public final class Model245: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam246: Instantiable {
	public init(service: Service, model246: Model246) {
		self.service = service
		self.model246 = model246
	}

	@Received public let service: Service
	@Instantiated public let model246: Model246
}

@Instantiable
public final class Model246: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam247: Instantiable {
	public init(service: Service, model247: Model247) {
		self.service = service
		self.model247 = model247
	}

	@Received public let service: Service
	@Instantiated public let model247: Model247
}

@Instantiable
public final class Model247: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam248: Instantiable {
	public init(service: Service, model248: Model248) {
		self.service = service
		self.model248 = model248
	}

	@Received public let service: Service
	@Instantiated public let model248: Model248
}

@Instantiable
public final class Model248: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam249: Instantiable {
	public init(service: Service, model249: Model249) {
		self.service = service
		self.model249 = model249
	}

	@Received public let service: Service
	@Instantiated public let model249: Model249
}

@Instantiable
public final class Model249: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam250: Instantiable {
	public init(service: Service, model250: Model250) {
		self.service = service
		self.model250 = model250
	}

	@Received public let service: Service
	@Instantiated public let model250: Model250
}

@Instantiable
public final class Model250: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam251: Instantiable {
	public init(service: Service, model251: Model251) {
		self.service = service
		self.model251 = model251
	}

	@Received public let service: Service
	@Instantiated public let model251: Model251
}

@Instantiable
public final class Model251: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam252: Instantiable {
	public init(service: Service, model252: Model252) {
		self.service = service
		self.model252 = model252
	}

	@Received public let service: Service
	@Instantiated public let model252: Model252
}

@Instantiable
public final class Model252: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam253: Instantiable {
	public init(service: Service, model253: Model253) {
		self.service = service
		self.model253 = model253
	}

	@Received public let service: Service
	@Instantiated public let model253: Model253
}

@Instantiable
public final class Model253: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam254: Instantiable {
	public init(service: Service, model254: Model254) {
		self.service = service
		self.model254 = model254
	}

	@Received public let service: Service
	@Instantiated public let model254: Model254
}

@Instantiable
public final class Model254: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam255: Instantiable {
	public init(service: Service, model255: Model255) {
		self.service = service
		self.model255 = model255
	}

	@Received public let service: Service
	@Instantiated public let model255: Model255
}

@Instantiable
public final class Model255: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam256: Instantiable {
	public init(service: Service, model256: Model256) {
		self.service = service
		self.model256 = model256
	}

	@Received public let service: Service
	@Instantiated public let model256: Model256
}

@Instantiable
public final class Model256: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam257: Instantiable {
	public init(service: Service, model257: Model257) {
		self.service = service
		self.model257 = model257
	}

	@Received public let service: Service
	@Instantiated public let model257: Model257
}

@Instantiable
public final class Model257: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam258: Instantiable {
	public init(service: Service, model258: Model258) {
		self.service = service
		self.model258 = model258
	}

	@Received public let service: Service
	@Instantiated public let model258: Model258
}

@Instantiable
public final class Model258: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam259: Instantiable {
	public init(service: Service, model259: Model259) {
		self.service = service
		self.model259 = model259
	}

	@Received public let service: Service
	@Instantiated public let model259: Model259
}

@Instantiable
public final class Model259: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam260: Instantiable {
	public init(service: Service, model260: Model260) {
		self.service = service
		self.model260 = model260
	}

	@Received public let service: Service
	@Instantiated public let model260: Model260
}

@Instantiable
public final class Model260: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam261: Instantiable {
	public init(service: Service, model261: Model261) {
		self.service = service
		self.model261 = model261
	}

	@Received public let service: Service
	@Instantiated public let model261: Model261
}

@Instantiable
public final class Model261: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam262: Instantiable {
	public init(service: Service, model262: Model262) {
		self.service = service
		self.model262 = model262
	}

	@Received public let service: Service
	@Instantiated public let model262: Model262
}

@Instantiable
public final class Model262: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam263: Instantiable {
	public init(service: Service, model263: Model263) {
		self.service = service
		self.model263 = model263
	}

	@Received public let service: Service
	@Instantiated public let model263: Model263
}

@Instantiable
public final class Model263: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam264: Instantiable {
	public init(service: Service, model264: Model264) {
		self.service = service
		self.model264 = model264
	}

	@Received public let service: Service
	@Instantiated public let model264: Model264
}

@Instantiable
public final class Model264: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam265: Instantiable {
	public init(service: Service, model265: Model265) {
		self.service = service
		self.model265 = model265
	}

	@Received public let service: Service
	@Instantiated public let model265: Model265
}

@Instantiable
public final class Model265: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam266: Instantiable {
	public init(service: Service, model266: Model266) {
		self.service = service
		self.model266 = model266
	}

	@Received public let service: Service
	@Instantiated public let model266: Model266
}

@Instantiable
public final class Model266: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam267: Instantiable {
	public init(service: Service, model267: Model267) {
		self.service = service
		self.model267 = model267
	}

	@Received public let service: Service
	@Instantiated public let model267: Model267
}

@Instantiable
public final class Model267: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam268: Instantiable {
	public init(service: Service, model268: Model268) {
		self.service = service
		self.model268 = model268
	}

	@Received public let service: Service
	@Instantiated public let model268: Model268
}

@Instantiable
public final class Model268: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam269: Instantiable {
	public init(service: Service, model269: Model269) {
		self.service = service
		self.model269 = model269
	}

	@Received public let service: Service
	@Instantiated public let model269: Model269
}

@Instantiable
public final class Model269: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam270: Instantiable {
	public init(service: Service, model270: Model270) {
		self.service = service
		self.model270 = model270
	}

	@Received public let service: Service
	@Instantiated public let model270: Model270
}

@Instantiable
public final class Model270: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam271: Instantiable {
	public init(service: Service, model271: Model271) {
		self.service = service
		self.model271 = model271
	}

	@Received public let service: Service
	@Instantiated public let model271: Model271
}

@Instantiable
public final class Model271: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam272: Instantiable {
	public init(service: Service, model272: Model272) {
		self.service = service
		self.model272 = model272
	}

	@Received public let service: Service
	@Instantiated public let model272: Model272
}

@Instantiable
public final class Model272: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam273: Instantiable {
	public init(service: Service, model273: Model273) {
		self.service = service
		self.model273 = model273
	}

	@Received public let service: Service
	@Instantiated public let model273: Model273
}

@Instantiable
public final class Model273: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam274: Instantiable {
	public init(service: Service, model274: Model274) {
		self.service = service
		self.model274 = model274
	}

	@Received public let service: Service
	@Instantiated public let model274: Model274
}

@Instantiable
public final class Model274: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam275: Instantiable {
	public init(service: Service, model275: Model275) {
		self.service = service
		self.model275 = model275
	}

	@Received public let service: Service
	@Instantiated public let model275: Model275
}

@Instantiable
public final class Model275: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam276: Instantiable {
	public init(service: Service, model276: Model276) {
		self.service = service
		self.model276 = model276
	}

	@Received public let service: Service
	@Instantiated public let model276: Model276
}

@Instantiable
public final class Model276: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam277: Instantiable {
	public init(service: Service, model277: Model277) {
		self.service = service
		self.model277 = model277
	}

	@Received public let service: Service
	@Instantiated public let model277: Model277
}

@Instantiable
public final class Model277: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam278: Instantiable {
	public init(service: Service, model278: Model278) {
		self.service = service
		self.model278 = model278
	}

	@Received public let service: Service
	@Instantiated public let model278: Model278
}

@Instantiable
public final class Model278: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam279: Instantiable {
	public init(service: Service, model279: Model279) {
		self.service = service
		self.model279 = model279
	}

	@Received public let service: Service
	@Instantiated public let model279: Model279
}

@Instantiable
public final class Model279: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam280: Instantiable {
	public init(service: Service, model280: Model280) {
		self.service = service
		self.model280 = model280
	}

	@Received public let service: Service
	@Instantiated public let model280: Model280
}

@Instantiable
public final class Model280: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam281: Instantiable {
	public init(service: Service, model281: Model281) {
		self.service = service
		self.model281 = model281
	}

	@Received public let service: Service
	@Instantiated public let model281: Model281
}

@Instantiable
public final class Model281: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam282: Instantiable {
	public init(service: Service, model282: Model282) {
		self.service = service
		self.model282 = model282
	}

	@Received public let service: Service
	@Instantiated public let model282: Model282
}

@Instantiable
public final class Model282: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam283: Instantiable {
	public init(service: Service, model283: Model283) {
		self.service = service
		self.model283 = model283
	}

	@Received public let service: Service
	@Instantiated public let model283: Model283
}

@Instantiable
public final class Model283: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam284: Instantiable {
	public init(service: Service, model284: Model284) {
		self.service = service
		self.model284 = model284
	}

	@Received public let service: Service
	@Instantiated public let model284: Model284
}

@Instantiable
public final class Model284: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam285: Instantiable {
	public init(service: Service, model285: Model285) {
		self.service = service
		self.model285 = model285
	}

	@Received public let service: Service
	@Instantiated public let model285: Model285
}

@Instantiable
public final class Model285: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam286: Instantiable {
	public init(service: Service, model286: Model286) {
		self.service = service
		self.model286 = model286
	}

	@Received public let service: Service
	@Instantiated public let model286: Model286
}

@Instantiable
public final class Model286: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam287: Instantiable {
	public init(service: Service, model287: Model287) {
		self.service = service
		self.model287 = model287
	}

	@Received public let service: Service
	@Instantiated public let model287: Model287
}

@Instantiable
public final class Model287: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam288: Instantiable {
	public init(service: Service, model288: Model288) {
		self.service = service
		self.model288 = model288
	}

	@Received public let service: Service
	@Instantiated public let model288: Model288
}

@Instantiable
public final class Model288: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam289: Instantiable {
	public init(service: Service, model289: Model289) {
		self.service = service
		self.model289 = model289
	}

	@Received public let service: Service
	@Instantiated public let model289: Model289
}

@Instantiable
public final class Model289: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam290: Instantiable {
	public init(service: Service, model290: Model290) {
		self.service = service
		self.model290 = model290
	}

	@Received public let service: Service
	@Instantiated public let model290: Model290
}

@Instantiable
public final class Model290: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam291: Instantiable {
	public init(service: Service, model291: Model291) {
		self.service = service
		self.model291 = model291
	}

	@Received public let service: Service
	@Instantiated public let model291: Model291
}

@Instantiable
public final class Model291: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam292: Instantiable {
	public init(service: Service, model292: Model292) {
		self.service = service
		self.model292 = model292
	}

	@Received public let service: Service
	@Instantiated public let model292: Model292
}

@Instantiable
public final class Model292: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam293: Instantiable {
	public init(service: Service, model293: Model293) {
		self.service = service
		self.model293 = model293
	}

	@Received public let service: Service
	@Instantiated public let model293: Model293
}

@Instantiable
public final class Model293: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam294: Instantiable {
	public init(service: Service, model294: Model294) {
		self.service = service
		self.model294 = model294
	}

	@Received public let service: Service
	@Instantiated public let model294: Model294
}

@Instantiable
public final class Model294: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam295: Instantiable {
	public init(service: Service, model295: Model295) {
		self.service = service
		self.model295 = model295
	}

	@Received public let service: Service
	@Instantiated public let model295: Model295
}

@Instantiable
public final class Model295: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam296: Instantiable {
	public init(service: Service, model296: Model296) {
		self.service = service
		self.model296 = model296
	}

	@Received public let service: Service
	@Instantiated public let model296: Model296
}

@Instantiable
public final class Model296: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam297: Instantiable {
	public init(service: Service, model297: Model297) {
		self.service = service
		self.model297 = model297
	}

	@Received public let service: Service
	@Instantiated public let model297: Model297
}

@Instantiable
public final class Model297: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam298: Instantiable {
	public init(service: Service, model298: Model298) {
		self.service = service
		self.model298 = model298
	}

	@Received public let service: Service
	@Instantiated public let model298: Model298
}

@Instantiable
public final class Model298: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam299: Instantiable {
	public init(service: Service, model299: Model299) {
		self.service = service
		self.model299 = model299
	}

	@Received public let service: Service
	@Instantiated public let model299: Model299
}

@Instantiable
public final class Model299: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam300: Instantiable {
	public init(service: Service, model300: Model300) {
		self.service = service
		self.model300 = model300
	}

	@Received public let service: Service
	@Instantiated public let model300: Model300
}

@Instantiable
public final class Model300: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam301: Instantiable {
	public init(service: Service, model301: Model301) {
		self.service = service
		self.model301 = model301
	}

	@Received public let service: Service
	@Instantiated public let model301: Model301
}

@Instantiable
public final class Model301: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam302: Instantiable {
	public init(service: Service, model302: Model302) {
		self.service = service
		self.model302 = model302
	}

	@Received public let service: Service
	@Instantiated public let model302: Model302
}

@Instantiable
public final class Model302: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam303: Instantiable {
	public init(service: Service, model303: Model303) {
		self.service = service
		self.model303 = model303
	}

	@Received public let service: Service
	@Instantiated public let model303: Model303
}

@Instantiable
public final class Model303: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam304: Instantiable {
	public init(service: Service, model304: Model304) {
		self.service = service
		self.model304 = model304
	}

	@Received public let service: Service
	@Instantiated public let model304: Model304
}

@Instantiable
public final class Model304: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam305: Instantiable {
	public init(service: Service, model305: Model305) {
		self.service = service
		self.model305 = model305
	}

	@Received public let service: Service
	@Instantiated public let model305: Model305
}

@Instantiable
public final class Model305: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam306: Instantiable {
	public init(service: Service, model306: Model306) {
		self.service = service
		self.model306 = model306
	}

	@Received public let service: Service
	@Instantiated public let model306: Model306
}

@Instantiable
public final class Model306: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam307: Instantiable {
	public init(service: Service, model307: Model307) {
		self.service = service
		self.model307 = model307
	}

	@Received public let service: Service
	@Instantiated public let model307: Model307
}

@Instantiable
public final class Model307: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam308: Instantiable {
	public init(service: Service, model308: Model308) {
		self.service = service
		self.model308 = model308
	}

	@Received public let service: Service
	@Instantiated public let model308: Model308
}

@Instantiable
public final class Model308: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam309: Instantiable {
	public init(service: Service, model309: Model309) {
		self.service = service
		self.model309 = model309
	}

	@Received public let service: Service
	@Instantiated public let model309: Model309
}

@Instantiable
public final class Model309: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam310: Instantiable {
	public init(service: Service, model310: Model310) {
		self.service = service
		self.model310 = model310
	}

	@Received public let service: Service
	@Instantiated public let model310: Model310
}

@Instantiable
public final class Model310: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam311: Instantiable {
	public init(service: Service, model311: Model311) {
		self.service = service
		self.model311 = model311
	}

	@Received public let service: Service
	@Instantiated public let model311: Model311
}

@Instantiable
public final class Model311: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam312: Instantiable {
	public init(service: Service, model312: Model312) {
		self.service = service
		self.model312 = model312
	}

	@Received public let service: Service
	@Instantiated public let model312: Model312
}

@Instantiable
public final class Model312: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam313: Instantiable {
	public init(service: Service, model313: Model313) {
		self.service = service
		self.model313 = model313
	}

	@Received public let service: Service
	@Instantiated public let model313: Model313
}

@Instantiable
public final class Model313: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam314: Instantiable {
	public init(service: Service, model314: Model314) {
		self.service = service
		self.model314 = model314
	}

	@Received public let service: Service
	@Instantiated public let model314: Model314
}

@Instantiable
public final class Model314: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam315: Instantiable {
	public init(service: Service, model315: Model315) {
		self.service = service
		self.model315 = model315
	}

	@Received public let service: Service
	@Instantiated public let model315: Model315
}

@Instantiable
public final class Model315: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam316: Instantiable {
	public init(service: Service, model316: Model316) {
		self.service = service
		self.model316 = model316
	}

	@Received public let service: Service
	@Instantiated public let model316: Model316
}

@Instantiable
public final class Model316: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam317: Instantiable {
	public init(service: Service, model317: Model317) {
		self.service = service
		self.model317 = model317
	}

	@Received public let service: Service
	@Instantiated public let model317: Model317
}

@Instantiable
public final class Model317: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam318: Instantiable {
	public init(service: Service, model318: Model318) {
		self.service = service
		self.model318 = model318
	}

	@Received public let service: Service
	@Instantiated public let model318: Model318
}

@Instantiable
public final class Model318: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam319: Instantiable {
	public init(service: Service, model319: Model319) {
		self.service = service
		self.model319 = model319
	}

	@Received public let service: Service
	@Instantiated public let model319: Model319
}

@Instantiable
public final class Model319: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam320: Instantiable {
	public init(service: Service, model320: Model320) {
		self.service = service
		self.model320 = model320
	}

	@Received public let service: Service
	@Instantiated public let model320: Model320
}

@Instantiable
public final class Model320: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam321: Instantiable {
	public init(service: Service, model321: Model321) {
		self.service = service
		self.model321 = model321
	}

	@Received public let service: Service
	@Instantiated public let model321: Model321
}

@Instantiable
public final class Model321: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam322: Instantiable {
	public init(service: Service, model322: Model322) {
		self.service = service
		self.model322 = model322
	}

	@Received public let service: Service
	@Instantiated public let model322: Model322
}

@Instantiable
public final class Model322: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam323: Instantiable {
	public init(service: Service, model323: Model323) {
		self.service = service
		self.model323 = model323
	}

	@Received public let service: Service
	@Instantiated public let model323: Model323
}

@Instantiable
public final class Model323: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam324: Instantiable {
	public init(service: Service, model324: Model324) {
		self.service = service
		self.model324 = model324
	}

	@Received public let service: Service
	@Instantiated public let model324: Model324
}

@Instantiable
public final class Model324: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam325: Instantiable {
	public init(service: Service, model325: Model325) {
		self.service = service
		self.model325 = model325
	}

	@Received public let service: Service
	@Instantiated public let model325: Model325
}

@Instantiable
public final class Model325: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam326: Instantiable {
	public init(service: Service, model326: Model326) {
		self.service = service
		self.model326 = model326
	}

	@Received public let service: Service
	@Instantiated public let model326: Model326
}

@Instantiable
public final class Model326: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam327: Instantiable {
	public init(service: Service, model327: Model327) {
		self.service = service
		self.model327 = model327
	}

	@Received public let service: Service
	@Instantiated public let model327: Model327
}

@Instantiable
public final class Model327: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam328: Instantiable {
	public init(service: Service, model328: Model328) {
		self.service = service
		self.model328 = model328
	}

	@Received public let service: Service
	@Instantiated public let model328: Model328
}

@Instantiable
public final class Model328: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam329: Instantiable {
	public init(service: Service, model329: Model329) {
		self.service = service
		self.model329 = model329
	}

	@Received public let service: Service
	@Instantiated public let model329: Model329
}

@Instantiable
public final class Model329: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam330: Instantiable {
	public init(service: Service, model330: Model330) {
		self.service = service
		self.model330 = model330
	}

	@Received public let service: Service
	@Instantiated public let model330: Model330
}

@Instantiable
public final class Model330: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam331: Instantiable {
	public init(service: Service, model331: Model331) {
		self.service = service
		self.model331 = model331
	}

	@Received public let service: Service
	@Instantiated public let model331: Model331
}

@Instantiable
public final class Model331: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam332: Instantiable {
	public init(service: Service, model332: Model332) {
		self.service = service
		self.model332 = model332
	}

	@Received public let service: Service
	@Instantiated public let model332: Model332
}

@Instantiable
public final class Model332: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam333: Instantiable {
	public init(service: Service, model333: Model333) {
		self.service = service
		self.model333 = model333
	}

	@Received public let service: Service
	@Instantiated public let model333: Model333
}

@Instantiable
public final class Model333: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam334: Instantiable {
	public init(service: Service, model334: Model334) {
		self.service = service
		self.model334 = model334
	}

	@Received public let service: Service
	@Instantiated public let model334: Model334
}

@Instantiable
public final class Model334: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam335: Instantiable {
	public init(service: Service, model335: Model335) {
		self.service = service
		self.model335 = model335
	}

	@Received public let service: Service
	@Instantiated public let model335: Model335
}

@Instantiable
public final class Model335: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam336: Instantiable {
	public init(service: Service, model336: Model336) {
		self.service = service
		self.model336 = model336
	}

	@Received public let service: Service
	@Instantiated public let model336: Model336
}

@Instantiable
public final class Model336: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam337: Instantiable {
	public init(service: Service, model337: Model337) {
		self.service = service
		self.model337 = model337
	}

	@Received public let service: Service
	@Instantiated public let model337: Model337
}

@Instantiable
public final class Model337: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam338: Instantiable {
	public init(service: Service, model338: Model338) {
		self.service = service
		self.model338 = model338
	}

	@Received public let service: Service
	@Instantiated public let model338: Model338
}

@Instantiable
public final class Model338: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam339: Instantiable {
	public init(service: Service, model339: Model339) {
		self.service = service
		self.model339 = model339
	}

	@Received public let service: Service
	@Instantiated public let model339: Model339
}

@Instantiable
public final class Model339: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam340: Instantiable {
	public init(service: Service, model340: Model340) {
		self.service = service
		self.model340 = model340
	}

	@Received public let service: Service
	@Instantiated public let model340: Model340
}

@Instantiable
public final class Model340: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam341: Instantiable {
	public init(service: Service, model341: Model341) {
		self.service = service
		self.model341 = model341
	}

	@Received public let service: Service
	@Instantiated public let model341: Model341
}

@Instantiable
public final class Model341: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam342: Instantiable {
	public init(service: Service, model342: Model342) {
		self.service = service
		self.model342 = model342
	}

	@Received public let service: Service
	@Instantiated public let model342: Model342
}

@Instantiable
public final class Model342: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam343: Instantiable {
	public init(service: Service, model343: Model343) {
		self.service = service
		self.model343 = model343
	}

	@Received public let service: Service
	@Instantiated public let model343: Model343
}

@Instantiable
public final class Model343: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam344: Instantiable {
	public init(service: Service, model344: Model344) {
		self.service = service
		self.model344 = model344
	}

	@Received public let service: Service
	@Instantiated public let model344: Model344
}

@Instantiable
public final class Model344: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam345: Instantiable {
	public init(service: Service, model345: Model345) {
		self.service = service
		self.model345 = model345
	}

	@Received public let service: Service
	@Instantiated public let model345: Model345
}

@Instantiable
public final class Model345: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam346: Instantiable {
	public init(service: Service, model346: Model346) {
		self.service = service
		self.model346 = model346
	}

	@Received public let service: Service
	@Instantiated public let model346: Model346
}

@Instantiable
public final class Model346: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam347: Instantiable {
	public init(service: Service, model347: Model347) {
		self.service = service
		self.model347 = model347
	}

	@Received public let service: Service
	@Instantiated public let model347: Model347
}

@Instantiable
public final class Model347: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam348: Instantiable {
	public init(service: Service, model348: Model348) {
		self.service = service
		self.model348 = model348
	}

	@Received public let service: Service
	@Instantiated public let model348: Model348
}

@Instantiable
public final class Model348: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam349: Instantiable {
	public init(service: Service, model349: Model349) {
		self.service = service
		self.model349 = model349
	}

	@Received public let service: Service
	@Instantiated public let model349: Model349
}

@Instantiable
public final class Model349: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam350: Instantiable {
	public init(service: Service, model350: Model350) {
		self.service = service
		self.model350 = model350
	}

	@Received public let service: Service
	@Instantiated public let model350: Model350
}

@Instantiable
public final class Model350: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam351: Instantiable {
	public init(service: Service, model351: Model351) {
		self.service = service
		self.model351 = model351
	}

	@Received public let service: Service
	@Instantiated public let model351: Model351
}

@Instantiable
public final class Model351: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam352: Instantiable {
	public init(service: Service, model352: Model352) {
		self.service = service
		self.model352 = model352
	}

	@Received public let service: Service
	@Instantiated public let model352: Model352
}

@Instantiable
public final class Model352: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam353: Instantiable {
	public init(service: Service, model353: Model353) {
		self.service = service
		self.model353 = model353
	}

	@Received public let service: Service
	@Instantiated public let model353: Model353
}

@Instantiable
public final class Model353: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam354: Instantiable {
	public init(service: Service, model354: Model354) {
		self.service = service
		self.model354 = model354
	}

	@Received public let service: Service
	@Instantiated public let model354: Model354
}

@Instantiable
public final class Model354: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam355: Instantiable {
	public init(service: Service, model355: Model355) {
		self.service = service
		self.model355 = model355
	}

	@Received public let service: Service
	@Instantiated public let model355: Model355
}

@Instantiable
public final class Model355: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam356: Instantiable {
	public init(service: Service, model356: Model356) {
		self.service = service
		self.model356 = model356
	}

	@Received public let service: Service
	@Instantiated public let model356: Model356
}

@Instantiable
public final class Model356: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam357: Instantiable {
	public init(service: Service, model357: Model357) {
		self.service = service
		self.model357 = model357
	}

	@Received public let service: Service
	@Instantiated public let model357: Model357
}

@Instantiable
public final class Model357: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam358: Instantiable {
	public init(service: Service, model358: Model358) {
		self.service = service
		self.model358 = model358
	}

	@Received public let service: Service
	@Instantiated public let model358: Model358
}

@Instantiable
public final class Model358: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam359: Instantiable {
	public init(service: Service, model359: Model359) {
		self.service = service
		self.model359 = model359
	}

	@Received public let service: Service
	@Instantiated public let model359: Model359
}

@Instantiable
public final class Model359: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam360: Instantiable {
	public init(service: Service, model360: Model360) {
		self.service = service
		self.model360 = model360
	}

	@Received public let service: Service
	@Instantiated public let model360: Model360
}

@Instantiable
public final class Model360: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam361: Instantiable {
	public init(service: Service, model361: Model361) {
		self.service = service
		self.model361 = model361
	}

	@Received public let service: Service
	@Instantiated public let model361: Model361
}

@Instantiable
public final class Model361: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam362: Instantiable {
	public init(service: Service, model362: Model362) {
		self.service = service
		self.model362 = model362
	}

	@Received public let service: Service
	@Instantiated public let model362: Model362
}

@Instantiable
public final class Model362: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam363: Instantiable {
	public init(service: Service, model363: Model363) {
		self.service = service
		self.model363 = model363
	}

	@Received public let service: Service
	@Instantiated public let model363: Model363
}

@Instantiable
public final class Model363: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam364: Instantiable {
	public init(service: Service, model364: Model364) {
		self.service = service
		self.model364 = model364
	}

	@Received public let service: Service
	@Instantiated public let model364: Model364
}

@Instantiable
public final class Model364: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam365: Instantiable {
	public init(service: Service, model365: Model365) {
		self.service = service
		self.model365 = model365
	}

	@Received public let service: Service
	@Instantiated public let model365: Model365
}

@Instantiable
public final class Model365: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam366: Instantiable {
	public init(service: Service, model366: Model366) {
		self.service = service
		self.model366 = model366
	}

	@Received public let service: Service
	@Instantiated public let model366: Model366
}

@Instantiable
public final class Model366: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam367: Instantiable {
	public init(service: Service, model367: Model367) {
		self.service = service
		self.model367 = model367
	}

	@Received public let service: Service
	@Instantiated public let model367: Model367
}

@Instantiable
public final class Model367: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam368: Instantiable {
	public init(service: Service, model368: Model368) {
		self.service = service
		self.model368 = model368
	}

	@Received public let service: Service
	@Instantiated public let model368: Model368
}

@Instantiable
public final class Model368: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam369: Instantiable {
	public init(service: Service, model369: Model369) {
		self.service = service
		self.model369 = model369
	}

	@Received public let service: Service
	@Instantiated public let model369: Model369
}

@Instantiable
public final class Model369: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam370: Instantiable {
	public init(service: Service, model370: Model370) {
		self.service = service
		self.model370 = model370
	}

	@Received public let service: Service
	@Instantiated public let model370: Model370
}

@Instantiable
public final class Model370: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam371: Instantiable {
	public init(service: Service, model371: Model371) {
		self.service = service
		self.model371 = model371
	}

	@Received public let service: Service
	@Instantiated public let model371: Model371
}

@Instantiable
public final class Model371: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam372: Instantiable {
	public init(service: Service, model372: Model372) {
		self.service = service
		self.model372 = model372
	}

	@Received public let service: Service
	@Instantiated public let model372: Model372
}

@Instantiable
public final class Model372: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam373: Instantiable {
	public init(service: Service, model373: Model373) {
		self.service = service
		self.model373 = model373
	}

	@Received public let service: Service
	@Instantiated public let model373: Model373
}

@Instantiable
public final class Model373: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam374: Instantiable {
	public init(service: Service, model374: Model374) {
		self.service = service
		self.model374 = model374
	}

	@Received public let service: Service
	@Instantiated public let model374: Model374
}

@Instantiable
public final class Model374: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam375: Instantiable {
	public init(service: Service, model375: Model375) {
		self.service = service
		self.model375 = model375
	}

	@Received public let service: Service
	@Instantiated public let model375: Model375
}

@Instantiable
public final class Model375: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam376: Instantiable {
	public init(service: Service, model376: Model376) {
		self.service = service
		self.model376 = model376
	}

	@Received public let service: Service
	@Instantiated public let model376: Model376
}

@Instantiable
public final class Model376: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam377: Instantiable {
	public init(service: Service, model377: Model377) {
		self.service = service
		self.model377 = model377
	}

	@Received public let service: Service
	@Instantiated public let model377: Model377
}

@Instantiable
public final class Model377: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam378: Instantiable {
	public init(service: Service, model378: Model378) {
		self.service = service
		self.model378 = model378
	}

	@Received public let service: Service
	@Instantiated public let model378: Model378
}

@Instantiable
public final class Model378: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam379: Instantiable {
	public init(service: Service, model379: Model379) {
		self.service = service
		self.model379 = model379
	}

	@Received public let service: Service
	@Instantiated public let model379: Model379
}

@Instantiable
public final class Model379: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam380: Instantiable {
	public init(service: Service, model380: Model380) {
		self.service = service
		self.model380 = model380
	}

	@Received public let service: Service
	@Instantiated public let model380: Model380
}

@Instantiable
public final class Model380: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam381: Instantiable {
	public init(service: Service, model381: Model381) {
		self.service = service
		self.model381 = model381
	}

	@Received public let service: Service
	@Instantiated public let model381: Model381
}

@Instantiable
public final class Model381: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam382: Instantiable {
	public init(service: Service, model382: Model382) {
		self.service = service
		self.model382 = model382
	}

	@Received public let service: Service
	@Instantiated public let model382: Model382
}

@Instantiable
public final class Model382: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam383: Instantiable {
	public init(service: Service, model383: Model383) {
		self.service = service
		self.model383 = model383
	}

	@Received public let service: Service
	@Instantiated public let model383: Model383
}

@Instantiable
public final class Model383: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam384: Instantiable {
	public init(service: Service, model384: Model384) {
		self.service = service
		self.model384 = model384
	}

	@Received public let service: Service
	@Instantiated public let model384: Model384
}

@Instantiable
public final class Model384: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam385: Instantiable {
	public init(service: Service, model385: Model385) {
		self.service = service
		self.model385 = model385
	}

	@Received public let service: Service
	@Instantiated public let model385: Model385
}

@Instantiable
public final class Model385: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam386: Instantiable {
	public init(service: Service, model386: Model386) {
		self.service = service
		self.model386 = model386
	}

	@Received public let service: Service
	@Instantiated public let model386: Model386
}

@Instantiable
public final class Model386: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam387: Instantiable {
	public init(service: Service, model387: Model387) {
		self.service = service
		self.model387 = model387
	}

	@Received public let service: Service
	@Instantiated public let model387: Model387
}

@Instantiable
public final class Model387: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam388: Instantiable {
	public init(service: Service, model388: Model388) {
		self.service = service
		self.model388 = model388
	}

	@Received public let service: Service
	@Instantiated public let model388: Model388
}

@Instantiable
public final class Model388: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam389: Instantiable {
	public init(service: Service, model389: Model389) {
		self.service = service
		self.model389 = model389
	}

	@Received public let service: Service
	@Instantiated public let model389: Model389
}

@Instantiable
public final class Model389: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam390: Instantiable {
	public init(service: Service, model390: Model390) {
		self.service = service
		self.model390 = model390
	}

	@Received public let service: Service
	@Instantiated public let model390: Model390
}

@Instantiable
public final class Model390: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam391: Instantiable {
	public init(service: Service, model391: Model391) {
		self.service = service
		self.model391 = model391
	}

	@Received public let service: Service
	@Instantiated public let model391: Model391
}

@Instantiable
public final class Model391: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam392: Instantiable {
	public init(service: Service, model392: Model392) {
		self.service = service
		self.model392 = model392
	}

	@Received public let service: Service
	@Instantiated public let model392: Model392
}

@Instantiable
public final class Model392: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam393: Instantiable {
	public init(service: Service, model393: Model393) {
		self.service = service
		self.model393 = model393
	}

	@Received public let service: Service
	@Instantiated public let model393: Model393
}

@Instantiable
public final class Model393: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam394: Instantiable {
	public init(service: Service, model394: Model394) {
		self.service = service
		self.model394 = model394
	}

	@Received public let service: Service
	@Instantiated public let model394: Model394
}

@Instantiable
public final class Model394: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam395: Instantiable {
	public init(service: Service, model395: Model395) {
		self.service = service
		self.model395 = model395
	}

	@Received public let service: Service
	@Instantiated public let model395: Model395
}

@Instantiable
public final class Model395: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam396: Instantiable {
	public init(service: Service, model396: Model396) {
		self.service = service
		self.model396 = model396
	}

	@Received public let service: Service
	@Instantiated public let model396: Model396
}

@Instantiable
public final class Model396: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam397: Instantiable {
	public init(service: Service, model397: Model397) {
		self.service = service
		self.model397 = model397
	}

	@Received public let service: Service
	@Instantiated public let model397: Model397
}

@Instantiable
public final class Model397: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam398: Instantiable {
	public init(service: Service, model398: Model398) {
		self.service = service
		self.model398 = model398
	}

	@Received public let service: Service
	@Instantiated public let model398: Model398
}

@Instantiable
public final class Model398: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam399: Instantiable {
	public init(service: Service, model399: Model399) {
		self.service = service
		self.model399 = model399
	}

	@Received public let service: Service
	@Instantiated public let model399: Model399
}

@Instantiable
public final class Model399: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam400: Instantiable {
	public init(service: Service, model400: Model400) {
		self.service = service
		self.model400 = model400
	}

	@Received public let service: Service
	@Instantiated public let model400: Model400
}

@Instantiable
public final class Model400: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam401: Instantiable {
	public init(service: Service, model401: Model401) {
		self.service = service
		self.model401 = model401
	}

	@Received public let service: Service
	@Instantiated public let model401: Model401
}

@Instantiable
public final class Model401: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam402: Instantiable {
	public init(service: Service, model402: Model402) {
		self.service = service
		self.model402 = model402
	}

	@Received public let service: Service
	@Instantiated public let model402: Model402
}

@Instantiable
public final class Model402: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam403: Instantiable {
	public init(service: Service, model403: Model403) {
		self.service = service
		self.model403 = model403
	}

	@Received public let service: Service
	@Instantiated public let model403: Model403
}

@Instantiable
public final class Model403: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam404: Instantiable {
	public init(service: Service, model404: Model404) {
		self.service = service
		self.model404 = model404
	}

	@Received public let service: Service
	@Instantiated public let model404: Model404
}

@Instantiable
public final class Model404: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam405: Instantiable {
	public init(service: Service, model405: Model405) {
		self.service = service
		self.model405 = model405
	}

	@Received public let service: Service
	@Instantiated public let model405: Model405
}

@Instantiable
public final class Model405: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam406: Instantiable {
	public init(service: Service, model406: Model406) {
		self.service = service
		self.model406 = model406
	}

	@Received public let service: Service
	@Instantiated public let model406: Model406
}

@Instantiable
public final class Model406: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam407: Instantiable {
	public init(service: Service, model407: Model407) {
		self.service = service
		self.model407 = model407
	}

	@Received public let service: Service
	@Instantiated public let model407: Model407
}

@Instantiable
public final class Model407: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam408: Instantiable {
	public init(service: Service, model408: Model408) {
		self.service = service
		self.model408 = model408
	}

	@Received public let service: Service
	@Instantiated public let model408: Model408
}

@Instantiable
public final class Model408: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam409: Instantiable {
	public init(service: Service, model409: Model409) {
		self.service = service
		self.model409 = model409
	}

	@Received public let service: Service
	@Instantiated public let model409: Model409
}

@Instantiable
public final class Model409: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam410: Instantiable {
	public init(service: Service, model410: Model410) {
		self.service = service
		self.model410 = model410
	}

	@Received public let service: Service
	@Instantiated public let model410: Model410
}

@Instantiable
public final class Model410: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam411: Instantiable {
	public init(service: Service, model411: Model411) {
		self.service = service
		self.model411 = model411
	}

	@Received public let service: Service
	@Instantiated public let model411: Model411
}

@Instantiable
public final class Model411: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam412: Instantiable {
	public init(service: Service, model412: Model412) {
		self.service = service
		self.model412 = model412
	}

	@Received public let service: Service
	@Instantiated public let model412: Model412
}

@Instantiable
public final class Model412: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam413: Instantiable {
	public init(service: Service, model413: Model413) {
		self.service = service
		self.model413 = model413
	}

	@Received public let service: Service
	@Instantiated public let model413: Model413
}

@Instantiable
public final class Model413: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam414: Instantiable {
	public init(service: Service, model414: Model414) {
		self.service = service
		self.model414 = model414
	}

	@Received public let service: Service
	@Instantiated public let model414: Model414
}

@Instantiable
public final class Model414: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam415: Instantiable {
	public init(service: Service, model415: Model415) {
		self.service = service
		self.model415 = model415
	}

	@Received public let service: Service
	@Instantiated public let model415: Model415
}

@Instantiable
public final class Model415: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam416: Instantiable {
	public init(service: Service, model416: Model416) {
		self.service = service
		self.model416 = model416
	}

	@Received public let service: Service
	@Instantiated public let model416: Model416
}

@Instantiable
public final class Model416: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam417: Instantiable {
	public init(service: Service, model417: Model417) {
		self.service = service
		self.model417 = model417
	}

	@Received public let service: Service
	@Instantiated public let model417: Model417
}

@Instantiable
public final class Model417: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam418: Instantiable {
	public init(service: Service, model418: Model418) {
		self.service = service
		self.model418 = model418
	}

	@Received public let service: Service
	@Instantiated public let model418: Model418
}

@Instantiable
public final class Model418: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam419: Instantiable {
	public init(service: Service, model419: Model419) {
		self.service = service
		self.model419 = model419
	}

	@Received public let service: Service
	@Instantiated public let model419: Model419
}

@Instantiable
public final class Model419: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam420: Instantiable {
	public init(service: Service, model420: Model420) {
		self.service = service
		self.model420 = model420
	}

	@Received public let service: Service
	@Instantiated public let model420: Model420
}

@Instantiable
public final class Model420: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam421: Instantiable {
	public init(service: Service, model421: Model421) {
		self.service = service
		self.model421 = model421
	}

	@Received public let service: Service
	@Instantiated public let model421: Model421
}

@Instantiable
public final class Model421: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam422: Instantiable {
	public init(service: Service, model422: Model422) {
		self.service = service
		self.model422 = model422
	}

	@Received public let service: Service
	@Instantiated public let model422: Model422
}

@Instantiable
public final class Model422: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam423: Instantiable {
	public init(service: Service, model423: Model423) {
		self.service = service
		self.model423 = model423
	}

	@Received public let service: Service
	@Instantiated public let model423: Model423
}

@Instantiable
public final class Model423: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam424: Instantiable {
	public init(service: Service, model424: Model424) {
		self.service = service
		self.model424 = model424
	}

	@Received public let service: Service
	@Instantiated public let model424: Model424
}

@Instantiable
public final class Model424: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam425: Instantiable {
	public init(service: Service, model425: Model425) {
		self.service = service
		self.model425 = model425
	}

	@Received public let service: Service
	@Instantiated public let model425: Model425
}

@Instantiable
public final class Model425: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam426: Instantiable {
	public init(service: Service, model426: Model426) {
		self.service = service
		self.model426 = model426
	}

	@Received public let service: Service
	@Instantiated public let model426: Model426
}

@Instantiable
public final class Model426: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam427: Instantiable {
	public init(service: Service, model427: Model427) {
		self.service = service
		self.model427 = model427
	}

	@Received public let service: Service
	@Instantiated public let model427: Model427
}

@Instantiable
public final class Model427: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam428: Instantiable {
	public init(service: Service, model428: Model428) {
		self.service = service
		self.model428 = model428
	}

	@Received public let service: Service
	@Instantiated public let model428: Model428
}

@Instantiable
public final class Model428: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam429: Instantiable {
	public init(service: Service, model429: Model429) {
		self.service = service
		self.model429 = model429
	}

	@Received public let service: Service
	@Instantiated public let model429: Model429
}

@Instantiable
public final class Model429: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam430: Instantiable {
	public init(service: Service, model430: Model430) {
		self.service = service
		self.model430 = model430
	}

	@Received public let service: Service
	@Instantiated public let model430: Model430
}

@Instantiable
public final class Model430: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam431: Instantiable {
	public init(service: Service, model431: Model431) {
		self.service = service
		self.model431 = model431
	}

	@Received public let service: Service
	@Instantiated public let model431: Model431
}

@Instantiable
public final class Model431: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam432: Instantiable {
	public init(service: Service, model432: Model432) {
		self.service = service
		self.model432 = model432
	}

	@Received public let service: Service
	@Instantiated public let model432: Model432
}

@Instantiable
public final class Model432: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam433: Instantiable {
	public init(service: Service, model433: Model433) {
		self.service = service
		self.model433 = model433
	}

	@Received public let service: Service
	@Instantiated public let model433: Model433
}

@Instantiable
public final class Model433: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam434: Instantiable {
	public init(service: Service, model434: Model434) {
		self.service = service
		self.model434 = model434
	}

	@Received public let service: Service
	@Instantiated public let model434: Model434
}

@Instantiable
public final class Model434: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam435: Instantiable {
	public init(service: Service, model435: Model435) {
		self.service = service
		self.model435 = model435
	}

	@Received public let service: Service
	@Instantiated public let model435: Model435
}

@Instantiable
public final class Model435: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam436: Instantiable {
	public init(service: Service, model436: Model436) {
		self.service = service
		self.model436 = model436
	}

	@Received public let service: Service
	@Instantiated public let model436: Model436
}

@Instantiable
public final class Model436: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam437: Instantiable {
	public init(service: Service, model437: Model437) {
		self.service = service
		self.model437 = model437
	}

	@Received public let service: Service
	@Instantiated public let model437: Model437
}

@Instantiable
public final class Model437: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam438: Instantiable {
	public init(service: Service, model438: Model438) {
		self.service = service
		self.model438 = model438
	}

	@Received public let service: Service
	@Instantiated public let model438: Model438
}

@Instantiable
public final class Model438: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam439: Instantiable {
	public init(service: Service, model439: Model439) {
		self.service = service
		self.model439 = model439
	}

	@Received public let service: Service
	@Instantiated public let model439: Model439
}

@Instantiable
public final class Model439: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam440: Instantiable {
	public init(service: Service, model440: Model440) {
		self.service = service
		self.model440 = model440
	}

	@Received public let service: Service
	@Instantiated public let model440: Model440
}

@Instantiable
public final class Model440: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam441: Instantiable {
	public init(service: Service, model441: Model441) {
		self.service = service
		self.model441 = model441
	}

	@Received public let service: Service
	@Instantiated public let model441: Model441
}

@Instantiable
public final class Model441: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam442: Instantiable {
	public init(service: Service, model442: Model442) {
		self.service = service
		self.model442 = model442
	}

	@Received public let service: Service
	@Instantiated public let model442: Model442
}

@Instantiable
public final class Model442: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam443: Instantiable {
	public init(service: Service, model443: Model443) {
		self.service = service
		self.model443 = model443
	}

	@Received public let service: Service
	@Instantiated public let model443: Model443
}

@Instantiable
public final class Model443: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam444: Instantiable {
	public init(service: Service, model444: Model444) {
		self.service = service
		self.model444 = model444
	}

	@Received public let service: Service
	@Instantiated public let model444: Model444
}

@Instantiable
public final class Model444: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam445: Instantiable {
	public init(service: Service, model445: Model445) {
		self.service = service
		self.model445 = model445
	}

	@Received public let service: Service
	@Instantiated public let model445: Model445
}

@Instantiable
public final class Model445: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam446: Instantiable {
	public init(service: Service, model446: Model446) {
		self.service = service
		self.model446 = model446
	}

	@Received public let service: Service
	@Instantiated public let model446: Model446
}

@Instantiable
public final class Model446: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam447: Instantiable {
	public init(service: Service, model447: Model447) {
		self.service = service
		self.model447 = model447
	}

	@Received public let service: Service
	@Instantiated public let model447: Model447
}

@Instantiable
public final class Model447: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam448: Instantiable {
	public init(service: Service, model448: Model448) {
		self.service = service
		self.model448 = model448
	}

	@Received public let service: Service
	@Instantiated public let model448: Model448
}

@Instantiable
public final class Model448: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam449: Instantiable {
	public init(service: Service, model449: Model449) {
		self.service = service
		self.model449 = model449
	}

	@Received public let service: Service
	@Instantiated public let model449: Model449
}

@Instantiable
public final class Model449: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam450: Instantiable {
	public init(service: Service, model450: Model450) {
		self.service = service
		self.model450 = model450
	}

	@Received public let service: Service
	@Instantiated public let model450: Model450
}

@Instantiable
public final class Model450: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam451: Instantiable {
	public init(service: Service, model451: Model451) {
		self.service = service
		self.model451 = model451
	}

	@Received public let service: Service
	@Instantiated public let model451: Model451
}

@Instantiable
public final class Model451: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam452: Instantiable {
	public init(service: Service, model452: Model452) {
		self.service = service
		self.model452 = model452
	}

	@Received public let service: Service
	@Instantiated public let model452: Model452
}

@Instantiable
public final class Model452: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam453: Instantiable {
	public init(service: Service, model453: Model453) {
		self.service = service
		self.model453 = model453
	}

	@Received public let service: Service
	@Instantiated public let model453: Model453
}

@Instantiable
public final class Model453: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam454: Instantiable {
	public init(service: Service, model454: Model454) {
		self.service = service
		self.model454 = model454
	}

	@Received public let service: Service
	@Instantiated public let model454: Model454
}

@Instantiable
public final class Model454: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam455: Instantiable {
	public init(service: Service, model455: Model455) {
		self.service = service
		self.model455 = model455
	}

	@Received public let service: Service
	@Instantiated public let model455: Model455
}

@Instantiable
public final class Model455: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam456: Instantiable {
	public init(service: Service, model456: Model456) {
		self.service = service
		self.model456 = model456
	}

	@Received public let service: Service
	@Instantiated public let model456: Model456
}

@Instantiable
public final class Model456: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam457: Instantiable {
	public init(service: Service, model457: Model457) {
		self.service = service
		self.model457 = model457
	}

	@Received public let service: Service
	@Instantiated public let model457: Model457
}

@Instantiable
public final class Model457: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam458: Instantiable {
	public init(service: Service, model458: Model458) {
		self.service = service
		self.model458 = model458
	}

	@Received public let service: Service
	@Instantiated public let model458: Model458
}

@Instantiable
public final class Model458: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam459: Instantiable {
	public init(service: Service, model459: Model459) {
		self.service = service
		self.model459 = model459
	}

	@Received public let service: Service
	@Instantiated public let model459: Model459
}

@Instantiable
public final class Model459: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam460: Instantiable {
	public init(service: Service, model460: Model460) {
		self.service = service
		self.model460 = model460
	}

	@Received public let service: Service
	@Instantiated public let model460: Model460
}

@Instantiable
public final class Model460: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam461: Instantiable {
	public init(service: Service, model461: Model461) {
		self.service = service
		self.model461 = model461
	}

	@Received public let service: Service
	@Instantiated public let model461: Model461
}

@Instantiable
public final class Model461: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam462: Instantiable {
	public init(service: Service, model462: Model462) {
		self.service = service
		self.model462 = model462
	}

	@Received public let service: Service
	@Instantiated public let model462: Model462
}

@Instantiable
public final class Model462: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam463: Instantiable {
	public init(service: Service, model463: Model463) {
		self.service = service
		self.model463 = model463
	}

	@Received public let service: Service
	@Instantiated public let model463: Model463
}

@Instantiable
public final class Model463: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam464: Instantiable {
	public init(service: Service, model464: Model464) {
		self.service = service
		self.model464 = model464
	}

	@Received public let service: Service
	@Instantiated public let model464: Model464
}

@Instantiable
public final class Model464: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam465: Instantiable {
	public init(service: Service, model465: Model465) {
		self.service = service
		self.model465 = model465
	}

	@Received public let service: Service
	@Instantiated public let model465: Model465
}

@Instantiable
public final class Model465: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam466: Instantiable {
	public init(service: Service, model466: Model466) {
		self.service = service
		self.model466 = model466
	}

	@Received public let service: Service
	@Instantiated public let model466: Model466
}

@Instantiable
public final class Model466: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam467: Instantiable {
	public init(service: Service, model467: Model467) {
		self.service = service
		self.model467 = model467
	}

	@Received public let service: Service
	@Instantiated public let model467: Model467
}

@Instantiable
public final class Model467: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam468: Instantiable {
	public init(service: Service, model468: Model468) {
		self.service = service
		self.model468 = model468
	}

	@Received public let service: Service
	@Instantiated public let model468: Model468
}

@Instantiable
public final class Model468: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam469: Instantiable {
	public init(service: Service, model469: Model469) {
		self.service = service
		self.model469 = model469
	}

	@Received public let service: Service
	@Instantiated public let model469: Model469
}

@Instantiable
public final class Model469: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam470: Instantiable {
	public init(service: Service, model470: Model470) {
		self.service = service
		self.model470 = model470
	}

	@Received public let service: Service
	@Instantiated public let model470: Model470
}

@Instantiable
public final class Model470: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam471: Instantiable {
	public init(service: Service, model471: Model471) {
		self.service = service
		self.model471 = model471
	}

	@Received public let service: Service
	@Instantiated public let model471: Model471
}

@Instantiable
public final class Model471: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam472: Instantiable {
	public init(service: Service, model472: Model472) {
		self.service = service
		self.model472 = model472
	}

	@Received public let service: Service
	@Instantiated public let model472: Model472
}

@Instantiable
public final class Model472: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam473: Instantiable {
	public init(service: Service, model473: Model473) {
		self.service = service
		self.model473 = model473
	}

	@Received public let service: Service
	@Instantiated public let model473: Model473
}

@Instantiable
public final class Model473: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam474: Instantiable {
	public init(service: Service, model474: Model474) {
		self.service = service
		self.model474 = model474
	}

	@Received public let service: Service
	@Instantiated public let model474: Model474
}

@Instantiable
public final class Model474: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam475: Instantiable {
	public init(service: Service, model475: Model475) {
		self.service = service
		self.model475 = model475
	}

	@Received public let service: Service
	@Instantiated public let model475: Model475
}

@Instantiable
public final class Model475: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam476: Instantiable {
	public init(service: Service, model476: Model476) {
		self.service = service
		self.model476 = model476
	}

	@Received public let service: Service
	@Instantiated public let model476: Model476
}

@Instantiable
public final class Model476: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam477: Instantiable {
	public init(service: Service, model477: Model477) {
		self.service = service
		self.model477 = model477
	}

	@Received public let service: Service
	@Instantiated public let model477: Model477
}

@Instantiable
public final class Model477: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam478: Instantiable {
	public init(service: Service, model478: Model478) {
		self.service = service
		self.model478 = model478
	}

	@Received public let service: Service
	@Instantiated public let model478: Model478
}

@Instantiable
public final class Model478: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam479: Instantiable {
	public init(service: Service, model479: Model479) {
		self.service = service
		self.model479 = model479
	}

	@Received public let service: Service
	@Instantiated public let model479: Model479
}

@Instantiable
public final class Model479: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam480: Instantiable {
	public init(service: Service, model480: Model480) {
		self.service = service
		self.model480 = model480
	}

	@Received public let service: Service
	@Instantiated public let model480: Model480
}

@Instantiable
public final class Model480: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam481: Instantiable {
	public init(service: Service, model481: Model481) {
		self.service = service
		self.model481 = model481
	}

	@Received public let service: Service
	@Instantiated public let model481: Model481
}

@Instantiable
public final class Model481: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam482: Instantiable {
	public init(service: Service, model482: Model482) {
		self.service = service
		self.model482 = model482
	}

	@Received public let service: Service
	@Instantiated public let model482: Model482
}

@Instantiable
public final class Model482: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam483: Instantiable {
	public init(service: Service, model483: Model483) {
		self.service = service
		self.model483 = model483
	}

	@Received public let service: Service
	@Instantiated public let model483: Model483
}

@Instantiable
public final class Model483: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam484: Instantiable {
	public init(service: Service, model484: Model484) {
		self.service = service
		self.model484 = model484
	}

	@Received public let service: Service
	@Instantiated public let model484: Model484
}

@Instantiable
public final class Model484: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam485: Instantiable {
	public init(service: Service, model485: Model485) {
		self.service = service
		self.model485 = model485
	}

	@Received public let service: Service
	@Instantiated public let model485: Model485
}

@Instantiable
public final class Model485: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam486: Instantiable {
	public init(service: Service, model486: Model486) {
		self.service = service
		self.model486 = model486
	}

	@Received public let service: Service
	@Instantiated public let model486: Model486
}

@Instantiable
public final class Model486: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam487: Instantiable {
	public init(service: Service, model487: Model487) {
		self.service = service
		self.model487 = model487
	}

	@Received public let service: Service
	@Instantiated public let model487: Model487
}

@Instantiable
public final class Model487: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam488: Instantiable {
	public init(service: Service, model488: Model488) {
		self.service = service
		self.model488 = model488
	}

	@Received public let service: Service
	@Instantiated public let model488: Model488
}

@Instantiable
public final class Model488: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam489: Instantiable {
	public init(service: Service, model489: Model489) {
		self.service = service
		self.model489 = model489
	}

	@Received public let service: Service
	@Instantiated public let model489: Model489
}

@Instantiable
public final class Model489: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam490: Instantiable {
	public init(service: Service, model490: Model490) {
		self.service = service
		self.model490 = model490
	}

	@Received public let service: Service
	@Instantiated public let model490: Model490
}

@Instantiable
public final class Model490: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam491: Instantiable {
	public init(service: Service, model491: Model491) {
		self.service = service
		self.model491 = model491
	}

	@Received public let service: Service
	@Instantiated public let model491: Model491
}

@Instantiable
public final class Model491: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam492: Instantiable {
	public init(service: Service, model492: Model492) {
		self.service = service
		self.model492 = model492
	}

	@Received public let service: Service
	@Instantiated public let model492: Model492
}

@Instantiable
public final class Model492: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam493: Instantiable {
	public init(service: Service, model493: Model493) {
		self.service = service
		self.model493 = model493
	}

	@Received public let service: Service
	@Instantiated public let model493: Model493
}

@Instantiable
public final class Model493: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam494: Instantiable {
	public init(service: Service, model494: Model494) {
		self.service = service
		self.model494 = model494
	}

	@Received public let service: Service
	@Instantiated public let model494: Model494
}

@Instantiable
public final class Model494: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam495: Instantiable {
	public init(service: Service, model495: Model495) {
		self.service = service
		self.model495 = model495
	}

	@Received public let service: Service
	@Instantiated public let model495: Model495
}

@Instantiable
public final class Model495: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam496: Instantiable {
	public init(service: Service, model496: Model496) {
		self.service = service
		self.model496 = model496
	}

	@Received public let service: Service
	@Instantiated public let model496: Model496
}

@Instantiable
public final class Model496: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam497: Instantiable {
	public init(service: Service, model497: Model497) {
		self.service = service
		self.model497 = model497
	}

	@Received public let service: Service
	@Instantiated public let model497: Model497
}

@Instantiable
public final class Model497: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam498: Instantiable {
	public init(service: Service, model498: Model498) {
		self.service = service
		self.model498 = model498
	}

	@Received public let service: Service
	@Instantiated public let model498: Model498
}

@Instantiable
public final class Model498: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam499: Instantiable {
	public init(service: Service, model499: Model499) {
		self.service = service
		self.model499 = model499
	}

	@Received public let service: Service
	@Instantiated public let model499: Model499
}

@Instantiable
public final class Model499: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam500: Instantiable {
	public init(service: Service, model500: Model500) {
		self.service = service
		self.model500 = model500
	}

	@Received public let service: Service
	@Instantiated public let model500: Model500
}

@Instantiable
public final class Model500: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam501: Instantiable {
	public init(service: Service, model501: Model501) {
		self.service = service
		self.model501 = model501
	}

	@Received public let service: Service
	@Instantiated public let model501: Model501
}

@Instantiable
public final class Model501: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam502: Instantiable {
	public init(service: Service, model502: Model502) {
		self.service = service
		self.model502 = model502
	}

	@Received public let service: Service
	@Instantiated public let model502: Model502
}

@Instantiable
public final class Model502: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam503: Instantiable {
	public init(service: Service, model503: Model503) {
		self.service = service
		self.model503 = model503
	}

	@Received public let service: Service
	@Instantiated public let model503: Model503
}

@Instantiable
public final class Model503: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam504: Instantiable {
	public init(service: Service, model504: Model504) {
		self.service = service
		self.model504 = model504
	}

	@Received public let service: Service
	@Instantiated public let model504: Model504
}

@Instantiable
public final class Model504: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam505: Instantiable {
	public init(service: Service, model505: Model505) {
		self.service = service
		self.model505 = model505
	}

	@Received public let service: Service
	@Instantiated public let model505: Model505
}

@Instantiable
public final class Model505: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam506: Instantiable {
	public init(service: Service, model506: Model506) {
		self.service = service
		self.model506 = model506
	}

	@Received public let service: Service
	@Instantiated public let model506: Model506
}

@Instantiable
public final class Model506: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam507: Instantiable {
	public init(service: Service, model507: Model507) {
		self.service = service
		self.model507 = model507
	}

	@Received public let service: Service
	@Instantiated public let model507: Model507
}

@Instantiable
public final class Model507: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam508: Instantiable {
	public init(service: Service, model508: Model508) {
		self.service = service
		self.model508 = model508
	}

	@Received public let service: Service
	@Instantiated public let model508: Model508
}

@Instantiable
public final class Model508: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam509: Instantiable {
	public init(service: Service, model509: Model509) {
		self.service = service
		self.model509 = model509
	}

	@Received public let service: Service
	@Instantiated public let model509: Model509
}

@Instantiable
public final class Model509: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam510: Instantiable {
	public init(service: Service, model510: Model510) {
		self.service = service
		self.model510 = model510
	}

	@Received public let service: Service
	@Instantiated public let model510: Model510
}

@Instantiable
public final class Model510: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam511: Instantiable {
	public init(service: Service, model511: Model511) {
		self.service = service
		self.model511 = model511
	}

	@Received public let service: Service
	@Instantiated public let model511: Model511
}

@Instantiable
public final class Model511: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam512: Instantiable {
	public init(service: Service, model512: Model512) {
		self.service = service
		self.model512 = model512
	}

	@Received public let service: Service
	@Instantiated public let model512: Model512
}

@Instantiable
public final class Model512: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam513: Instantiable {
	public init(service: Service, model513: Model513) {
		self.service = service
		self.model513 = model513
	}

	@Received public let service: Service
	@Instantiated public let model513: Model513
}

@Instantiable
public final class Model513: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam514: Instantiable {
	public init(service: Service, model514: Model514) {
		self.service = service
		self.model514 = model514
	}

	@Received public let service: Service
	@Instantiated public let model514: Model514
}

@Instantiable
public final class Model514: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam515: Instantiable {
	public init(service: Service, model515: Model515) {
		self.service = service
		self.model515 = model515
	}

	@Received public let service: Service
	@Instantiated public let model515: Model515
}

@Instantiable
public final class Model515: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam516: Instantiable {
	public init(service: Service, model516: Model516) {
		self.service = service
		self.model516 = model516
	}

	@Received public let service: Service
	@Instantiated public let model516: Model516
}

@Instantiable
public final class Model516: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam517: Instantiable {
	public init(service: Service, model517: Model517) {
		self.service = service
		self.model517 = model517
	}

	@Received public let service: Service
	@Instantiated public let model517: Model517
}

@Instantiable
public final class Model517: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam518: Instantiable {
	public init(service: Service, model518: Model518) {
		self.service = service
		self.model518 = model518
	}

	@Received public let service: Service
	@Instantiated public let model518: Model518
}

@Instantiable
public final class Model518: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam519: Instantiable {
	public init(service: Service, model519: Model519) {
		self.service = service
		self.model519 = model519
	}

	@Received public let service: Service
	@Instantiated public let model519: Model519
}

@Instantiable
public final class Model519: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam520: Instantiable {
	public init(service: Service, model520: Model520) {
		self.service = service
		self.model520 = model520
	}

	@Received public let service: Service
	@Instantiated public let model520: Model520
}

@Instantiable
public final class Model520: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam521: Instantiable {
	public init(service: Service, model521: Model521) {
		self.service = service
		self.model521 = model521
	}

	@Received public let service: Service
	@Instantiated public let model521: Model521
}

@Instantiable
public final class Model521: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam522: Instantiable {
	public init(service: Service, model522: Model522) {
		self.service = service
		self.model522 = model522
	}

	@Received public let service: Service
	@Instantiated public let model522: Model522
}

@Instantiable
public final class Model522: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam523: Instantiable {
	public init(service: Service, model523: Model523) {
		self.service = service
		self.model523 = model523
	}

	@Received public let service: Service
	@Instantiated public let model523: Model523
}

@Instantiable
public final class Model523: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam524: Instantiable {
	public init(service: Service, model524: Model524) {
		self.service = service
		self.model524 = model524
	}

	@Received public let service: Service
	@Instantiated public let model524: Model524
}

@Instantiable
public final class Model524: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam525: Instantiable {
	public init(service: Service, model525: Model525) {
		self.service = service
		self.model525 = model525
	}

	@Received public let service: Service
	@Instantiated public let model525: Model525
}

@Instantiable
public final class Model525: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam526: Instantiable {
	public init(service: Service, model526: Model526) {
		self.service = service
		self.model526 = model526
	}

	@Received public let service: Service
	@Instantiated public let model526: Model526
}

@Instantiable
public final class Model526: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam527: Instantiable {
	public init(service: Service, model527: Model527) {
		self.service = service
		self.model527 = model527
	}

	@Received public let service: Service
	@Instantiated public let model527: Model527
}

@Instantiable
public final class Model527: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam528: Instantiable {
	public init(service: Service, model528: Model528) {
		self.service = service
		self.model528 = model528
	}

	@Received public let service: Service
	@Instantiated public let model528: Model528
}

@Instantiable
public final class Model528: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam529: Instantiable {
	public init(service: Service, model529: Model529) {
		self.service = service
		self.model529 = model529
	}

	@Received public let service: Service
	@Instantiated public let model529: Model529
}

@Instantiable
public final class Model529: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam530: Instantiable {
	public init(service: Service, model530: Model530) {
		self.service = service
		self.model530 = model530
	}

	@Received public let service: Service
	@Instantiated public let model530: Model530
}

@Instantiable
public final class Model530: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam531: Instantiable {
	public init(service: Service, model531: Model531) {
		self.service = service
		self.model531 = model531
	}

	@Received public let service: Service
	@Instantiated public let model531: Model531
}

@Instantiable
public final class Model531: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam532: Instantiable {
	public init(service: Service, model532: Model532) {
		self.service = service
		self.model532 = model532
	}

	@Received public let service: Service
	@Instantiated public let model532: Model532
}

@Instantiable
public final class Model532: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam533: Instantiable {
	public init(service: Service, model533: Model533) {
		self.service = service
		self.model533 = model533
	}

	@Received public let service: Service
	@Instantiated public let model533: Model533
}

@Instantiable
public final class Model533: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam534: Instantiable {
	public init(service: Service, model534: Model534) {
		self.service = service
		self.model534 = model534
	}

	@Received public let service: Service
	@Instantiated public let model534: Model534
}

@Instantiable
public final class Model534: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam535: Instantiable {
	public init(service: Service, model535: Model535) {
		self.service = service
		self.model535 = model535
	}

	@Received public let service: Service
	@Instantiated public let model535: Model535
}

@Instantiable
public final class Model535: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam536: Instantiable {
	public init(service: Service, model536: Model536) {
		self.service = service
		self.model536 = model536
	}

	@Received public let service: Service
	@Instantiated public let model536: Model536
}

@Instantiable
public final class Model536: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam537: Instantiable {
	public init(service: Service, model537: Model537) {
		self.service = service
		self.model537 = model537
	}

	@Received public let service: Service
	@Instantiated public let model537: Model537
}

@Instantiable
public final class Model537: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam538: Instantiable {
	public init(service: Service, model538: Model538) {
		self.service = service
		self.model538 = model538
	}

	@Received public let service: Service
	@Instantiated public let model538: Model538
}

@Instantiable
public final class Model538: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam539: Instantiable {
	public init(service: Service, model539: Model539) {
		self.service = service
		self.model539 = model539
	}

	@Received public let service: Service
	@Instantiated public let model539: Model539
}

@Instantiable
public final class Model539: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam540: Instantiable {
	public init(service: Service, model540: Model540) {
		self.service = service
		self.model540 = model540
	}

	@Received public let service: Service
	@Instantiated public let model540: Model540
}

@Instantiable
public final class Model540: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam541: Instantiable {
	public init(service: Service, model541: Model541) {
		self.service = service
		self.model541 = model541
	}

	@Received public let service: Service
	@Instantiated public let model541: Model541
}

@Instantiable
public final class Model541: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam542: Instantiable {
	public init(service: Service, model542: Model542) {
		self.service = service
		self.model542 = model542
	}

	@Received public let service: Service
	@Instantiated public let model542: Model542
}

@Instantiable
public final class Model542: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam543: Instantiable {
	public init(service: Service, model543: Model543) {
		self.service = service
		self.model543 = model543
	}

	@Received public let service: Service
	@Instantiated public let model543: Model543
}

@Instantiable
public final class Model543: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam544: Instantiable {
	public init(service: Service, model544: Model544) {
		self.service = service
		self.model544 = model544
	}

	@Received public let service: Service
	@Instantiated public let model544: Model544
}

@Instantiable
public final class Model544: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam545: Instantiable {
	public init(service: Service, model545: Model545) {
		self.service = service
		self.model545 = model545
	}

	@Received public let service: Service
	@Instantiated public let model545: Model545
}

@Instantiable
public final class Model545: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam546: Instantiable {
	public init(service: Service, model546: Model546) {
		self.service = service
		self.model546 = model546
	}

	@Received public let service: Service
	@Instantiated public let model546: Model546
}

@Instantiable
public final class Model546: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam547: Instantiable {
	public init(service: Service, model547: Model547) {
		self.service = service
		self.model547 = model547
	}

	@Received public let service: Service
	@Instantiated public let model547: Model547
}

@Instantiable
public final class Model547: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam548: Instantiable {
	public init(service: Service, model548: Model548) {
		self.service = service
		self.model548 = model548
	}

	@Received public let service: Service
	@Instantiated public let model548: Model548
}

@Instantiable
public final class Model548: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam549: Instantiable {
	public init(service: Service, model549: Model549) {
		self.service = service
		self.model549 = model549
	}

	@Received public let service: Service
	@Instantiated public let model549: Model549
}

@Instantiable
public final class Model549: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam550: Instantiable {
	public init(service: Service, model550: Model550) {
		self.service = service
		self.model550 = model550
	}

	@Received public let service: Service
	@Instantiated public let model550: Model550
}

@Instantiable
public final class Model550: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam551: Instantiable {
	public init(service: Service, model551: Model551) {
		self.service = service
		self.model551 = model551
	}

	@Received public let service: Service
	@Instantiated public let model551: Model551
}

@Instantiable
public final class Model551: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam552: Instantiable {
	public init(service: Service, model552: Model552) {
		self.service = service
		self.model552 = model552
	}

	@Received public let service: Service
	@Instantiated public let model552: Model552
}

@Instantiable
public final class Model552: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam553: Instantiable {
	public init(service: Service, model553: Model553) {
		self.service = service
		self.model553 = model553
	}

	@Received public let service: Service
	@Instantiated public let model553: Model553
}

@Instantiable
public final class Model553: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam554: Instantiable {
	public init(service: Service, model554: Model554) {
		self.service = service
		self.model554 = model554
	}

	@Received public let service: Service
	@Instantiated public let model554: Model554
}

@Instantiable
public final class Model554: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam555: Instantiable {
	public init(service: Service, model555: Model555) {
		self.service = service
		self.model555 = model555
	}

	@Received public let service: Service
	@Instantiated public let model555: Model555
}

@Instantiable
public final class Model555: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam556: Instantiable {
	public init(service: Service, model556: Model556) {
		self.service = service
		self.model556 = model556
	}

	@Received public let service: Service
	@Instantiated public let model556: Model556
}

@Instantiable
public final class Model556: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam557: Instantiable {
	public init(service: Service, model557: Model557) {
		self.service = service
		self.model557 = model557
	}

	@Received public let service: Service
	@Instantiated public let model557: Model557
}

@Instantiable
public final class Model557: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam558: Instantiable {
	public init(service: Service, model558: Model558) {
		self.service = service
		self.model558 = model558
	}

	@Received public let service: Service
	@Instantiated public let model558: Model558
}

@Instantiable
public final class Model558: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam559: Instantiable {
	public init(service: Service, model559: Model559) {
		self.service = service
		self.model559 = model559
	}

	@Received public let service: Service
	@Instantiated public let model559: Model559
}

@Instantiable
public final class Model559: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam560: Instantiable {
	public init(service: Service, model560: Model560) {
		self.service = service
		self.model560 = model560
	}

	@Received public let service: Service
	@Instantiated public let model560: Model560
}

@Instantiable
public final class Model560: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam561: Instantiable {
	public init(service: Service, model561: Model561) {
		self.service = service
		self.model561 = model561
	}

	@Received public let service: Service
	@Instantiated public let model561: Model561
}

@Instantiable
public final class Model561: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam562: Instantiable {
	public init(service: Service, model562: Model562) {
		self.service = service
		self.model562 = model562
	}

	@Received public let service: Service
	@Instantiated public let model562: Model562
}

@Instantiable
public final class Model562: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam563: Instantiable {
	public init(service: Service, model563: Model563) {
		self.service = service
		self.model563 = model563
	}

	@Received public let service: Service
	@Instantiated public let model563: Model563
}

@Instantiable
public final class Model563: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam564: Instantiable {
	public init(service: Service, model564: Model564) {
		self.service = service
		self.model564 = model564
	}

	@Received public let service: Service
	@Instantiated public let model564: Model564
}

@Instantiable
public final class Model564: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam565: Instantiable {
	public init(service: Service, model565: Model565) {
		self.service = service
		self.model565 = model565
	}

	@Received public let service: Service
	@Instantiated public let model565: Model565
}

@Instantiable
public final class Model565: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam566: Instantiable {
	public init(service: Service, model566: Model566) {
		self.service = service
		self.model566 = model566
	}

	@Received public let service: Service
	@Instantiated public let model566: Model566
}

@Instantiable
public final class Model566: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam567: Instantiable {
	public init(service: Service, model567: Model567) {
		self.service = service
		self.model567 = model567
	}

	@Received public let service: Service
	@Instantiated public let model567: Model567
}

@Instantiable
public final class Model567: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam568: Instantiable {
	public init(service: Service, model568: Model568) {
		self.service = service
		self.model568 = model568
	}

	@Received public let service: Service
	@Instantiated public let model568: Model568
}

@Instantiable
public final class Model568: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam569: Instantiable {
	public init(service: Service, model569: Model569) {
		self.service = service
		self.model569 = model569
	}

	@Received public let service: Service
	@Instantiated public let model569: Model569
}

@Instantiable
public final class Model569: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam570: Instantiable {
	public init(service: Service, model570: Model570) {
		self.service = service
		self.model570 = model570
	}

	@Received public let service: Service
	@Instantiated public let model570: Model570
}

@Instantiable
public final class Model570: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam571: Instantiable {
	public init(service: Service, model571: Model571) {
		self.service = service
		self.model571 = model571
	}

	@Received public let service: Service
	@Instantiated public let model571: Model571
}

@Instantiable
public final class Model571: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam572: Instantiable {
	public init(service: Service, model572: Model572) {
		self.service = service
		self.model572 = model572
	}

	@Received public let service: Service
	@Instantiated public let model572: Model572
}

@Instantiable
public final class Model572: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam573: Instantiable {
	public init(service: Service, model573: Model573) {
		self.service = service
		self.model573 = model573
	}

	@Received public let service: Service
	@Instantiated public let model573: Model573
}

@Instantiable
public final class Model573: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam574: Instantiable {
	public init(service: Service, model574: Model574) {
		self.service = service
		self.model574 = model574
	}

	@Received public let service: Service
	@Instantiated public let model574: Model574
}

@Instantiable
public final class Model574: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam575: Instantiable {
	public init(service: Service, model575: Model575) {
		self.service = service
		self.model575 = model575
	}

	@Received public let service: Service
	@Instantiated public let model575: Model575
}

@Instantiable
public final class Model575: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam576: Instantiable {
	public init(service: Service, model576: Model576) {
		self.service = service
		self.model576 = model576
	}

	@Received public let service: Service
	@Instantiated public let model576: Model576
}

@Instantiable
public final class Model576: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam577: Instantiable {
	public init(service: Service, model577: Model577) {
		self.service = service
		self.model577 = model577
	}

	@Received public let service: Service
	@Instantiated public let model577: Model577
}

@Instantiable
public final class Model577: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam578: Instantiable {
	public init(service: Service, model578: Model578) {
		self.service = service
		self.model578 = model578
	}

	@Received public let service: Service
	@Instantiated public let model578: Model578
}

@Instantiable
public final class Model578: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam579: Instantiable {
	public init(service: Service, model579: Model579) {
		self.service = service
		self.model579 = model579
	}

	@Received public let service: Service
	@Instantiated public let model579: Model579
}

@Instantiable
public final class Model579: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam580: Instantiable {
	public init(service: Service, model580: Model580) {
		self.service = service
		self.model580 = model580
	}

	@Received public let service: Service
	@Instantiated public let model580: Model580
}

@Instantiable
public final class Model580: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam581: Instantiable {
	public init(service: Service, model581: Model581) {
		self.service = service
		self.model581 = model581
	}

	@Received public let service: Service
	@Instantiated public let model581: Model581
}

@Instantiable
public final class Model581: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam582: Instantiable {
	public init(service: Service, model582: Model582) {
		self.service = service
		self.model582 = model582
	}

	@Received public let service: Service
	@Instantiated public let model582: Model582
}

@Instantiable
public final class Model582: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam583: Instantiable {
	public init(service: Service, model583: Model583) {
		self.service = service
		self.model583 = model583
	}

	@Received public let service: Service
	@Instantiated public let model583: Model583
}

@Instantiable
public final class Model583: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam584: Instantiable {
	public init(service: Service, model584: Model584) {
		self.service = service
		self.model584 = model584
	}

	@Received public let service: Service
	@Instantiated public let model584: Model584
}

@Instantiable
public final class Model584: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam585: Instantiable {
	public init(service: Service, model585: Model585) {
		self.service = service
		self.model585 = model585
	}

	@Received public let service: Service
	@Instantiated public let model585: Model585
}

@Instantiable
public final class Model585: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam586: Instantiable {
	public init(service: Service, model586: Model586) {
		self.service = service
		self.model586 = model586
	}

	@Received public let service: Service
	@Instantiated public let model586: Model586
}

@Instantiable
public final class Model586: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam587: Instantiable {
	public init(service: Service, model587: Model587) {
		self.service = service
		self.model587 = model587
	}

	@Received public let service: Service
	@Instantiated public let model587: Model587
}

@Instantiable
public final class Model587: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam588: Instantiable {
	public init(service: Service, model588: Model588) {
		self.service = service
		self.model588 = model588
	}

	@Received public let service: Service
	@Instantiated public let model588: Model588
}

@Instantiable
public final class Model588: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam589: Instantiable {
	public init(service: Service, model589: Model589) {
		self.service = service
		self.model589 = model589
	}

	@Received public let service: Service
	@Instantiated public let model589: Model589
}

@Instantiable
public final class Model589: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam590: Instantiable {
	public init(service: Service, model590: Model590) {
		self.service = service
		self.model590 = model590
	}

	@Received public let service: Service
	@Instantiated public let model590: Model590
}

@Instantiable
public final class Model590: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam591: Instantiable {
	public init(service: Service, model591: Model591) {
		self.service = service
		self.model591 = model591
	}

	@Received public let service: Service
	@Instantiated public let model591: Model591
}

@Instantiable
public final class Model591: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam592: Instantiable {
	public init(service: Service, model592: Model592) {
		self.service = service
		self.model592 = model592
	}

	@Received public let service: Service
	@Instantiated public let model592: Model592
}

@Instantiable
public final class Model592: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam593: Instantiable {
	public init(service: Service, model593: Model593) {
		self.service = service
		self.model593 = model593
	}

	@Received public let service: Service
	@Instantiated public let model593: Model593
}

@Instantiable
public final class Model593: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam594: Instantiable {
	public init(service: Service, model594: Model594) {
		self.service = service
		self.model594 = model594
	}

	@Received public let service: Service
	@Instantiated public let model594: Model594
}

@Instantiable
public final class Model594: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam595: Instantiable {
	public init(service: Service, model595: Model595) {
		self.service = service
		self.model595 = model595
	}

	@Received public let service: Service
	@Instantiated public let model595: Model595
}

@Instantiable
public final class Model595: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam596: Instantiable {
	public init(service: Service, model596: Model596) {
		self.service = service
		self.model596 = model596
	}

	@Received public let service: Service
	@Instantiated public let model596: Model596
}

@Instantiable
public final class Model596: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam597: Instantiable {
	public init(service: Service, model597: Model597) {
		self.service = service
		self.model597 = model597
	}

	@Received public let service: Service
	@Instantiated public let model597: Model597
}

@Instantiable
public final class Model597: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam598: Instantiable {
	public init(service: Service, model598: Model598) {
		self.service = service
		self.model598 = model598
	}

	@Received public let service: Service
	@Instantiated public let model598: Model598
}

@Instantiable
public final class Model598: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam599: Instantiable {
	public init(service: Service, model599: Model599) {
		self.service = service
		self.model599 = model599
	}

	@Received public let service: Service
	@Instantiated public let model599: Model599
}

@Instantiable
public final class Model599: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam600: Instantiable {
	public init(service: Service, model600: Model600) {
		self.service = service
		self.model600 = model600
	}

	@Received public let service: Service
	@Instantiated public let model600: Model600
}

@Instantiable
public final class Model600: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam601: Instantiable {
	public init(service: Service, model601: Model601) {
		self.service = service
		self.model601 = model601
	}

	@Received public let service: Service
	@Instantiated public let model601: Model601
}

@Instantiable
public final class Model601: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam602: Instantiable {
	public init(service: Service, model602: Model602) {
		self.service = service
		self.model602 = model602
	}

	@Received public let service: Service
	@Instantiated public let model602: Model602
}

@Instantiable
public final class Model602: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam603: Instantiable {
	public init(service: Service, model603: Model603) {
		self.service = service
		self.model603 = model603
	}

	@Received public let service: Service
	@Instantiated public let model603: Model603
}

@Instantiable
public final class Model603: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam604: Instantiable {
	public init(service: Service, model604: Model604) {
		self.service = service
		self.model604 = model604
	}

	@Received public let service: Service
	@Instantiated public let model604: Model604
}

@Instantiable
public final class Model604: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam605: Instantiable {
	public init(service: Service, model605: Model605) {
		self.service = service
		self.model605 = model605
	}

	@Received public let service: Service
	@Instantiated public let model605: Model605
}

@Instantiable
public final class Model605: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam606: Instantiable {
	public init(service: Service, model606: Model606) {
		self.service = service
		self.model606 = model606
	}

	@Received public let service: Service
	@Instantiated public let model606: Model606
}

@Instantiable
public final class Model606: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam607: Instantiable {
	public init(service: Service, model607: Model607) {
		self.service = service
		self.model607 = model607
	}

	@Received public let service: Service
	@Instantiated public let model607: Model607
}

@Instantiable
public final class Model607: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam608: Instantiable {
	public init(service: Service, model608: Model608) {
		self.service = service
		self.model608 = model608
	}

	@Received public let service: Service
	@Instantiated public let model608: Model608
}

@Instantiable
public final class Model608: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam609: Instantiable {
	public init(service: Service, model609: Model609) {
		self.service = service
		self.model609 = model609
	}

	@Received public let service: Service
	@Instantiated public let model609: Model609
}

@Instantiable
public final class Model609: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam610: Instantiable {
	public init(service: Service, model610: Model610) {
		self.service = service
		self.model610 = model610
	}

	@Received public let service: Service
	@Instantiated public let model610: Model610
}

@Instantiable
public final class Model610: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam611: Instantiable {
	public init(service: Service, model611: Model611) {
		self.service = service
		self.model611 = model611
	}

	@Received public let service: Service
	@Instantiated public let model611: Model611
}

@Instantiable
public final class Model611: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam612: Instantiable {
	public init(service: Service, model612: Model612) {
		self.service = service
		self.model612 = model612
	}

	@Received public let service: Service
	@Instantiated public let model612: Model612
}

@Instantiable
public final class Model612: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam613: Instantiable {
	public init(service: Service, model613: Model613) {
		self.service = service
		self.model613 = model613
	}

	@Received public let service: Service
	@Instantiated public let model613: Model613
}

@Instantiable
public final class Model613: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam614: Instantiable {
	public init(service: Service, model614: Model614) {
		self.service = service
		self.model614 = model614
	}

	@Received public let service: Service
	@Instantiated public let model614: Model614
}

@Instantiable
public final class Model614: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam615: Instantiable {
	public init(service: Service, model615: Model615) {
		self.service = service
		self.model615 = model615
	}

	@Received public let service: Service
	@Instantiated public let model615: Model615
}

@Instantiable
public final class Model615: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam616: Instantiable {
	public init(service: Service, model616: Model616) {
		self.service = service
		self.model616 = model616
	}

	@Received public let service: Service
	@Instantiated public let model616: Model616
}

@Instantiable
public final class Model616: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam617: Instantiable {
	public init(service: Service, model617: Model617) {
		self.service = service
		self.model617 = model617
	}

	@Received public let service: Service
	@Instantiated public let model617: Model617
}

@Instantiable
public final class Model617: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam618: Instantiable {
	public init(service: Service, model618: Model618) {
		self.service = service
		self.model618 = model618
	}

	@Received public let service: Service
	@Instantiated public let model618: Model618
}

@Instantiable
public final class Model618: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam619: Instantiable {
	public init(service: Service, model619: Model619) {
		self.service = service
		self.model619 = model619
	}

	@Received public let service: Service
	@Instantiated public let model619: Model619
}

@Instantiable
public final class Model619: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam620: Instantiable {
	public init(service: Service, model620: Model620) {
		self.service = service
		self.model620 = model620
	}

	@Received public let service: Service
	@Instantiated public let model620: Model620
}

@Instantiable
public final class Model620: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam621: Instantiable {
	public init(service: Service, model621: Model621) {
		self.service = service
		self.model621 = model621
	}

	@Received public let service: Service
	@Instantiated public let model621: Model621
}

@Instantiable
public final class Model621: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam622: Instantiable {
	public init(service: Service, model622: Model622) {
		self.service = service
		self.model622 = model622
	}

	@Received public let service: Service
	@Instantiated public let model622: Model622
}

@Instantiable
public final class Model622: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam623: Instantiable {
	public init(service: Service, model623: Model623) {
		self.service = service
		self.model623 = model623
	}

	@Received public let service: Service
	@Instantiated public let model623: Model623
}

@Instantiable
public final class Model623: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam624: Instantiable {
	public init(service: Service, model624: Model624) {
		self.service = service
		self.model624 = model624
	}

	@Received public let service: Service
	@Instantiated public let model624: Model624
}

@Instantiable
public final class Model624: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam625: Instantiable {
	public init(service: Service, model625: Model625) {
		self.service = service
		self.model625 = model625
	}

	@Received public let service: Service
	@Instantiated public let model625: Model625
}

@Instantiable
public final class Model625: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam626: Instantiable {
	public init(service: Service, model626: Model626) {
		self.service = service
		self.model626 = model626
	}

	@Received public let service: Service
	@Instantiated public let model626: Model626
}

@Instantiable
public final class Model626: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam627: Instantiable {
	public init(service: Service, model627: Model627) {
		self.service = service
		self.model627 = model627
	}

	@Received public let service: Service
	@Instantiated public let model627: Model627
}

@Instantiable
public final class Model627: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam628: Instantiable {
	public init(service: Service, model628: Model628) {
		self.service = service
		self.model628 = model628
	}

	@Received public let service: Service
	@Instantiated public let model628: Model628
}

@Instantiable
public final class Model628: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam629: Instantiable {
	public init(service: Service, model629: Model629) {
		self.service = service
		self.model629 = model629
	}

	@Received public let service: Service
	@Instantiated public let model629: Model629
}

@Instantiable
public final class Model629: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam630: Instantiable {
	public init(service: Service, model630: Model630) {
		self.service = service
		self.model630 = model630
	}

	@Received public let service: Service
	@Instantiated public let model630: Model630
}

@Instantiable
public final class Model630: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam631: Instantiable {
	public init(service: Service, model631: Model631) {
		self.service = service
		self.model631 = model631
	}

	@Received public let service: Service
	@Instantiated public let model631: Model631
}

@Instantiable
public final class Model631: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam632: Instantiable {
	public init(service: Service, model632: Model632) {
		self.service = service
		self.model632 = model632
	}

	@Received public let service: Service
	@Instantiated public let model632: Model632
}

@Instantiable
public final class Model632: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam633: Instantiable {
	public init(service: Service, model633: Model633) {
		self.service = service
		self.model633 = model633
	}

	@Received public let service: Service
	@Instantiated public let model633: Model633
}

@Instantiable
public final class Model633: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam634: Instantiable {
	public init(service: Service, model634: Model634) {
		self.service = service
		self.model634 = model634
	}

	@Received public let service: Service
	@Instantiated public let model634: Model634
}

@Instantiable
public final class Model634: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam635: Instantiable {
	public init(service: Service, model635: Model635) {
		self.service = service
		self.model635 = model635
	}

	@Received public let service: Service
	@Instantiated public let model635: Model635
}

@Instantiable
public final class Model635: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam636: Instantiable {
	public init(service: Service, model636: Model636) {
		self.service = service
		self.model636 = model636
	}

	@Received public let service: Service
	@Instantiated public let model636: Model636
}

@Instantiable
public final class Model636: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam637: Instantiable {
	public init(service: Service, model637: Model637) {
		self.service = service
		self.model637 = model637
	}

	@Received public let service: Service
	@Instantiated public let model637: Model637
}

@Instantiable
public final class Model637: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam638: Instantiable {
	public init(service: Service, model638: Model638) {
		self.service = service
		self.model638 = model638
	}

	@Received public let service: Service
	@Instantiated public let model638: Model638
}

@Instantiable
public final class Model638: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam639: Instantiable {
	public init(service: Service, model639: Model639) {
		self.service = service
		self.model639 = model639
	}

	@Received public let service: Service
	@Instantiated public let model639: Model639
}

@Instantiable
public final class Model639: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam640: Instantiable {
	public init(service: Service, model640: Model640) {
		self.service = service
		self.model640 = model640
	}

	@Received public let service: Service
	@Instantiated public let model640: Model640
}

@Instantiable
public final class Model640: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam641: Instantiable {
	public init(service: Service, model641: Model641) {
		self.service = service
		self.model641 = model641
	}

	@Received public let service: Service
	@Instantiated public let model641: Model641
}

@Instantiable
public final class Model641: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam642: Instantiable {
	public init(service: Service, model642: Model642) {
		self.service = service
		self.model642 = model642
	}

	@Received public let service: Service
	@Instantiated public let model642: Model642
}

@Instantiable
public final class Model642: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam643: Instantiable {
	public init(service: Service, model643: Model643) {
		self.service = service
		self.model643 = model643
	}

	@Received public let service: Service
	@Instantiated public let model643: Model643
}

@Instantiable
public final class Model643: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam644: Instantiable {
	public init(service: Service, model644: Model644) {
		self.service = service
		self.model644 = model644
	}

	@Received public let service: Service
	@Instantiated public let model644: Model644
}

@Instantiable
public final class Model644: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam645: Instantiable {
	public init(service: Service, model645: Model645) {
		self.service = service
		self.model645 = model645
	}

	@Received public let service: Service
	@Instantiated public let model645: Model645
}

@Instantiable
public final class Model645: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam646: Instantiable {
	public init(service: Service, model646: Model646) {
		self.service = service
		self.model646 = model646
	}

	@Received public let service: Service
	@Instantiated public let model646: Model646
}

@Instantiable
public final class Model646: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam647: Instantiable {
	public init(service: Service, model647: Model647) {
		self.service = service
		self.model647 = model647
	}

	@Received public let service: Service
	@Instantiated public let model647: Model647
}

@Instantiable
public final class Model647: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam648: Instantiable {
	public init(service: Service, model648: Model648) {
		self.service = service
		self.model648 = model648
	}

	@Received public let service: Service
	@Instantiated public let model648: Model648
}

@Instantiable
public final class Model648: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam649: Instantiable {
	public init(service: Service, model649: Model649) {
		self.service = service
		self.model649 = model649
	}

	@Received public let service: Service
	@Instantiated public let model649: Model649
}

@Instantiable
public final class Model649: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam650: Instantiable {
	public init(service: Service, model650: Model650) {
		self.service = service
		self.model650 = model650
	}

	@Received public let service: Service
	@Instantiated public let model650: Model650
}

@Instantiable
public final class Model650: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam651: Instantiable {
	public init(service: Service, model651: Model651) {
		self.service = service
		self.model651 = model651
	}

	@Received public let service: Service
	@Instantiated public let model651: Model651
}

@Instantiable
public final class Model651: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam652: Instantiable {
	public init(service: Service, model652: Model652) {
		self.service = service
		self.model652 = model652
	}

	@Received public let service: Service
	@Instantiated public let model652: Model652
}

@Instantiable
public final class Model652: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam653: Instantiable {
	public init(service: Service, model653: Model653) {
		self.service = service
		self.model653 = model653
	}

	@Received public let service: Service
	@Instantiated public let model653: Model653
}

@Instantiable
public final class Model653: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam654: Instantiable {
	public init(service: Service, model654: Model654) {
		self.service = service
		self.model654 = model654
	}

	@Received public let service: Service
	@Instantiated public let model654: Model654
}

@Instantiable
public final class Model654: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam655: Instantiable {
	public init(service: Service, model655: Model655) {
		self.service = service
		self.model655 = model655
	}

	@Received public let service: Service
	@Instantiated public let model655: Model655
}

@Instantiable
public final class Model655: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam656: Instantiable {
	public init(service: Service, model656: Model656) {
		self.service = service
		self.model656 = model656
	}

	@Received public let service: Service
	@Instantiated public let model656: Model656
}

@Instantiable
public final class Model656: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam657: Instantiable {
	public init(service: Service, model657: Model657) {
		self.service = service
		self.model657 = model657
	}

	@Received public let service: Service
	@Instantiated public let model657: Model657
}

@Instantiable
public final class Model657: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam658: Instantiable {
	public init(service: Service, model658: Model658) {
		self.service = service
		self.model658 = model658
	}

	@Received public let service: Service
	@Instantiated public let model658: Model658
}

@Instantiable
public final class Model658: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam659: Instantiable {
	public init(service: Service, model659: Model659) {
		self.service = service
		self.model659 = model659
	}

	@Received public let service: Service
	@Instantiated public let model659: Model659
}

@Instantiable
public final class Model659: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam660: Instantiable {
	public init(service: Service, model660: Model660) {
		self.service = service
		self.model660 = model660
	}

	@Received public let service: Service
	@Instantiated public let model660: Model660
}

@Instantiable
public final class Model660: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam661: Instantiable {
	public init(service: Service, model661: Model661) {
		self.service = service
		self.model661 = model661
	}

	@Received public let service: Service
	@Instantiated public let model661: Model661
}

@Instantiable
public final class Model661: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam662: Instantiable {
	public init(service: Service, model662: Model662) {
		self.service = service
		self.model662 = model662
	}

	@Received public let service: Service
	@Instantiated public let model662: Model662
}

@Instantiable
public final class Model662: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam663: Instantiable {
	public init(service: Service, model663: Model663) {
		self.service = service
		self.model663 = model663
	}

	@Received public let service: Service
	@Instantiated public let model663: Model663
}

@Instantiable
public final class Model663: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam664: Instantiable {
	public init(service: Service, model664: Model664) {
		self.service = service
		self.model664 = model664
	}

	@Received public let service: Service
	@Instantiated public let model664: Model664
}

@Instantiable
public final class Model664: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam665: Instantiable {
	public init(service: Service, model665: Model665) {
		self.service = service
		self.model665 = model665
	}

	@Received public let service: Service
	@Instantiated public let model665: Model665
}

@Instantiable
public final class Model665: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam666: Instantiable {
	public init(service: Service, model666: Model666) {
		self.service = service
		self.model666 = model666
	}

	@Received public let service: Service
	@Instantiated public let model666: Model666
}

@Instantiable
public final class Model666: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam667: Instantiable {
	public init(service: Service, model667: Model667) {
		self.service = service
		self.model667 = model667
	}

	@Received public let service: Service
	@Instantiated public let model667: Model667
}

@Instantiable
public final class Model667: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam668: Instantiable {
	public init(service: Service, model668: Model668) {
		self.service = service
		self.model668 = model668
	}

	@Received public let service: Service
	@Instantiated public let model668: Model668
}

@Instantiable
public final class Model668: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam669: Instantiable {
	public init(service: Service, model669: Model669) {
		self.service = service
		self.model669 = model669
	}

	@Received public let service: Service
	@Instantiated public let model669: Model669
}

@Instantiable
public final class Model669: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam670: Instantiable {
	public init(service: Service, model670: Model670) {
		self.service = service
		self.model670 = model670
	}

	@Received public let service: Service
	@Instantiated public let model670: Model670
}

@Instantiable
public final class Model670: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam671: Instantiable {
	public init(service: Service, model671: Model671) {
		self.service = service
		self.model671 = model671
	}

	@Received public let service: Service
	@Instantiated public let model671: Model671
}

@Instantiable
public final class Model671: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam672: Instantiable {
	public init(service: Service, model672: Model672) {
		self.service = service
		self.model672 = model672
	}

	@Received public let service: Service
	@Instantiated public let model672: Model672
}

@Instantiable
public final class Model672: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam673: Instantiable {
	public init(service: Service, model673: Model673) {
		self.service = service
		self.model673 = model673
	}

	@Received public let service: Service
	@Instantiated public let model673: Model673
}

@Instantiable
public final class Model673: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam674: Instantiable {
	public init(service: Service, model674: Model674) {
		self.service = service
		self.model674 = model674
	}

	@Received public let service: Service
	@Instantiated public let model674: Model674
}

@Instantiable
public final class Model674: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam675: Instantiable {
	public init(service: Service, model675: Model675) {
		self.service = service
		self.model675 = model675
	}

	@Received public let service: Service
	@Instantiated public let model675: Model675
}

@Instantiable
public final class Model675: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam676: Instantiable {
	public init(service: Service, model676: Model676) {
		self.service = service
		self.model676 = model676
	}

	@Received public let service: Service
	@Instantiated public let model676: Model676
}

@Instantiable
public final class Model676: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam677: Instantiable {
	public init(service: Service, model677: Model677) {
		self.service = service
		self.model677 = model677
	}

	@Received public let service: Service
	@Instantiated public let model677: Model677
}

@Instantiable
public final class Model677: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam678: Instantiable {
	public init(service: Service, model678: Model678) {
		self.service = service
		self.model678 = model678
	}

	@Received public let service: Service
	@Instantiated public let model678: Model678
}

@Instantiable
public final class Model678: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam679: Instantiable {
	public init(service: Service, model679: Model679) {
		self.service = service
		self.model679 = model679
	}

	@Received public let service: Service
	@Instantiated public let model679: Model679
}

@Instantiable
public final class Model679: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam680: Instantiable {
	public init(service: Service, model680: Model680) {
		self.service = service
		self.model680 = model680
	}

	@Received public let service: Service
	@Instantiated public let model680: Model680
}

@Instantiable
public final class Model680: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam681: Instantiable {
	public init(service: Service, model681: Model681) {
		self.service = service
		self.model681 = model681
	}

	@Received public let service: Service
	@Instantiated public let model681: Model681
}

@Instantiable
public final class Model681: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam682: Instantiable {
	public init(service: Service, model682: Model682) {
		self.service = service
		self.model682 = model682
	}

	@Received public let service: Service
	@Instantiated public let model682: Model682
}

@Instantiable
public final class Model682: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam683: Instantiable {
	public init(service: Service, model683: Model683) {
		self.service = service
		self.model683 = model683
	}

	@Received public let service: Service
	@Instantiated public let model683: Model683
}

@Instantiable
public final class Model683: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam684: Instantiable {
	public init(service: Service, model684: Model684) {
		self.service = service
		self.model684 = model684
	}

	@Received public let service: Service
	@Instantiated public let model684: Model684
}

@Instantiable
public final class Model684: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam685: Instantiable {
	public init(service: Service, model685: Model685) {
		self.service = service
		self.model685 = model685
	}

	@Received public let service: Service
	@Instantiated public let model685: Model685
}

@Instantiable
public final class Model685: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam686: Instantiable {
	public init(service: Service, model686: Model686) {
		self.service = service
		self.model686 = model686
	}

	@Received public let service: Service
	@Instantiated public let model686: Model686
}

@Instantiable
public final class Model686: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam687: Instantiable {
	public init(service: Service, model687: Model687) {
		self.service = service
		self.model687 = model687
	}

	@Received public let service: Service
	@Instantiated public let model687: Model687
}

@Instantiable
public final class Model687: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam688: Instantiable {
	public init(service: Service, model688: Model688) {
		self.service = service
		self.model688 = model688
	}

	@Received public let service: Service
	@Instantiated public let model688: Model688
}

@Instantiable
public final class Model688: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam689: Instantiable {
	public init(service: Service, model689: Model689) {
		self.service = service
		self.model689 = model689
	}

	@Received public let service: Service
	@Instantiated public let model689: Model689
}

@Instantiable
public final class Model689: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam690: Instantiable {
	public init(service: Service, model690: Model690) {
		self.service = service
		self.model690 = model690
	}

	@Received public let service: Service
	@Instantiated public let model690: Model690
}

@Instantiable
public final class Model690: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam691: Instantiable {
	public init(service: Service, model691: Model691) {
		self.service = service
		self.model691 = model691
	}

	@Received public let service: Service
	@Instantiated public let model691: Model691
}

@Instantiable
public final class Model691: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam692: Instantiable {
	public init(service: Service, model692: Model692) {
		self.service = service
		self.model692 = model692
	}

	@Received public let service: Service
	@Instantiated public let model692: Model692
}

@Instantiable
public final class Model692: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam693: Instantiable {
	public init(service: Service, model693: Model693) {
		self.service = service
		self.model693 = model693
	}

	@Received public let service: Service
	@Instantiated public let model693: Model693
}

@Instantiable
public final class Model693: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam694: Instantiable {
	public init(service: Service, model694: Model694) {
		self.service = service
		self.model694 = model694
	}

	@Received public let service: Service
	@Instantiated public let model694: Model694
}

@Instantiable
public final class Model694: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam695: Instantiable {
	public init(service: Service, model695: Model695) {
		self.service = service
		self.model695 = model695
	}

	@Received public let service: Service
	@Instantiated public let model695: Model695
}

@Instantiable
public final class Model695: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam696: Instantiable {
	public init(service: Service, model696: Model696) {
		self.service = service
		self.model696 = model696
	}

	@Received public let service: Service
	@Instantiated public let model696: Model696
}

@Instantiable
public final class Model696: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam697: Instantiable {
	public init(service: Service, model697: Model697) {
		self.service = service
		self.model697 = model697
	}

	@Received public let service: Service
	@Instantiated public let model697: Model697
}

@Instantiable
public final class Model697: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam698: Instantiable {
	public init(service: Service, model698: Model698) {
		self.service = service
		self.model698 = model698
	}

	@Received public let service: Service
	@Instantiated public let model698: Model698
}

@Instantiable
public final class Model698: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam699: Instantiable {
	public init(service: Service, model699: Model699) {
		self.service = service
		self.model699 = model699
	}

	@Received public let service: Service
	@Instantiated public let model699: Model699
}

@Instantiable
public final class Model699: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam700: Instantiable {
	public init(service: Service, model700: Model700) {
		self.service = service
		self.model700 = model700
	}

	@Received public let service: Service
	@Instantiated public let model700: Model700
}

@Instantiable
public final class Model700: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam701: Instantiable {
	public init(service: Service, model701: Model701) {
		self.service = service
		self.model701 = model701
	}

	@Received public let service: Service
	@Instantiated public let model701: Model701
}

@Instantiable
public final class Model701: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam702: Instantiable {
	public init(service: Service, model702: Model702) {
		self.service = service
		self.model702 = model702
	}

	@Received public let service: Service
	@Instantiated public let model702: Model702
}

@Instantiable
public final class Model702: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam703: Instantiable {
	public init(service: Service, model703: Model703) {
		self.service = service
		self.model703 = model703
	}

	@Received public let service: Service
	@Instantiated public let model703: Model703
}

@Instantiable
public final class Model703: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam704: Instantiable {
	public init(service: Service, model704: Model704) {
		self.service = service
		self.model704 = model704
	}

	@Received public let service: Service
	@Instantiated public let model704: Model704
}

@Instantiable
public final class Model704: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam705: Instantiable {
	public init(service: Service, model705: Model705) {
		self.service = service
		self.model705 = model705
	}

	@Received public let service: Service
	@Instantiated public let model705: Model705
}

@Instantiable
public final class Model705: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam706: Instantiable {
	public init(service: Service, model706: Model706) {
		self.service = service
		self.model706 = model706
	}

	@Received public let service: Service
	@Instantiated public let model706: Model706
}

@Instantiable
public final class Model706: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam707: Instantiable {
	public init(service: Service, model707: Model707) {
		self.service = service
		self.model707 = model707
	}

	@Received public let service: Service
	@Instantiated public let model707: Model707
}

@Instantiable
public final class Model707: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam708: Instantiable {
	public init(service: Service, model708: Model708) {
		self.service = service
		self.model708 = model708
	}

	@Received public let service: Service
	@Instantiated public let model708: Model708
}

@Instantiable
public final class Model708: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam709: Instantiable {
	public init(service: Service, model709: Model709) {
		self.service = service
		self.model709 = model709
	}

	@Received public let service: Service
	@Instantiated public let model709: Model709
}

@Instantiable
public final class Model709: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam710: Instantiable {
	public init(service: Service, model710: Model710) {
		self.service = service
		self.model710 = model710
	}

	@Received public let service: Service
	@Instantiated public let model710: Model710
}

@Instantiable
public final class Model710: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam711: Instantiable {
	public init(service: Service, model711: Model711) {
		self.service = service
		self.model711 = model711
	}

	@Received public let service: Service
	@Instantiated public let model711: Model711
}

@Instantiable
public final class Model711: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam712: Instantiable {
	public init(service: Service, model712: Model712) {
		self.service = service
		self.model712 = model712
	}

	@Received public let service: Service
	@Instantiated public let model712: Model712
}

@Instantiable
public final class Model712: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam713: Instantiable {
	public init(service: Service, model713: Model713) {
		self.service = service
		self.model713 = model713
	}

	@Received public let service: Service
	@Instantiated public let model713: Model713
}

@Instantiable
public final class Model713: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam714: Instantiable {
	public init(service: Service, model714: Model714) {
		self.service = service
		self.model714 = model714
	}

	@Received public let service: Service
	@Instantiated public let model714: Model714
}

@Instantiable
public final class Model714: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam715: Instantiable {
	public init(service: Service, model715: Model715) {
		self.service = service
		self.model715 = model715
	}

	@Received public let service: Service
	@Instantiated public let model715: Model715
}

@Instantiable
public final class Model715: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam716: Instantiable {
	public init(service: Service, model716: Model716) {
		self.service = service
		self.model716 = model716
	}

	@Received public let service: Service
	@Instantiated public let model716: Model716
}

@Instantiable
public final class Model716: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam717: Instantiable {
	public init(service: Service, model717: Model717) {
		self.service = service
		self.model717 = model717
	}

	@Received public let service: Service
	@Instantiated public let model717: Model717
}

@Instantiable
public final class Model717: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam718: Instantiable {
	public init(service: Service, model718: Model718) {
		self.service = service
		self.model718 = model718
	}

	@Received public let service: Service
	@Instantiated public let model718: Model718
}

@Instantiable
public final class Model718: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam719: Instantiable {
	public init(service: Service, model719: Model719) {
		self.service = service
		self.model719 = model719
	}

	@Received public let service: Service
	@Instantiated public let model719: Model719
}

@Instantiable
public final class Model719: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam720: Instantiable {
	public init(service: Service, model720: Model720) {
		self.service = service
		self.model720 = model720
	}

	@Received public let service: Service
	@Instantiated public let model720: Model720
}

@Instantiable
public final class Model720: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam721: Instantiable {
	public init(service: Service, model721: Model721) {
		self.service = service
		self.model721 = model721
	}

	@Received public let service: Service
	@Instantiated public let model721: Model721
}

@Instantiable
public final class Model721: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam722: Instantiable {
	public init(service: Service, model722: Model722) {
		self.service = service
		self.model722 = model722
	}

	@Received public let service: Service
	@Instantiated public let model722: Model722
}

@Instantiable
public final class Model722: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam723: Instantiable {
	public init(service: Service, model723: Model723) {
		self.service = service
		self.model723 = model723
	}

	@Received public let service: Service
	@Instantiated public let model723: Model723
}

@Instantiable
public final class Model723: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam724: Instantiable {
	public init(service: Service, model724: Model724) {
		self.service = service
		self.model724 = model724
	}

	@Received public let service: Service
	@Instantiated public let model724: Model724
}

@Instantiable
public final class Model724: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam725: Instantiable {
	public init(service: Service, model725: Model725) {
		self.service = service
		self.model725 = model725
	}

	@Received public let service: Service
	@Instantiated public let model725: Model725
}

@Instantiable
public final class Model725: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam726: Instantiable {
	public init(service: Service, model726: Model726) {
		self.service = service
		self.model726 = model726
	}

	@Received public let service: Service
	@Instantiated public let model726: Model726
}

@Instantiable
public final class Model726: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam727: Instantiable {
	public init(service: Service, model727: Model727) {
		self.service = service
		self.model727 = model727
	}

	@Received public let service: Service
	@Instantiated public let model727: Model727
}

@Instantiable
public final class Model727: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam728: Instantiable {
	public init(service: Service, model728: Model728) {
		self.service = service
		self.model728 = model728
	}

	@Received public let service: Service
	@Instantiated public let model728: Model728
}

@Instantiable
public final class Model728: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam729: Instantiable {
	public init(service: Service, model729: Model729) {
		self.service = service
		self.model729 = model729
	}

	@Received public let service: Service
	@Instantiated public let model729: Model729
}

@Instantiable
public final class Model729: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam730: Instantiable {
	public init(service: Service, model730: Model730) {
		self.service = service
		self.model730 = model730
	}

	@Received public let service: Service
	@Instantiated public let model730: Model730
}

@Instantiable
public final class Model730: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam731: Instantiable {
	public init(service: Service, model731: Model731) {
		self.service = service
		self.model731 = model731
	}

	@Received public let service: Service
	@Instantiated public let model731: Model731
}

@Instantiable
public final class Model731: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam732: Instantiable {
	public init(service: Service, model732: Model732) {
		self.service = service
		self.model732 = model732
	}

	@Received public let service: Service
	@Instantiated public let model732: Model732
}

@Instantiable
public final class Model732: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam733: Instantiable {
	public init(service: Service, model733: Model733) {
		self.service = service
		self.model733 = model733
	}

	@Received public let service: Service
	@Instantiated public let model733: Model733
}

@Instantiable
public final class Model733: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam734: Instantiable {
	public init(service: Service, model734: Model734) {
		self.service = service
		self.model734 = model734
	}

	@Received public let service: Service
	@Instantiated public let model734: Model734
}

@Instantiable
public final class Model734: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam735: Instantiable {
	public init(service: Service, model735: Model735) {
		self.service = service
		self.model735 = model735
	}

	@Received public let service: Service
	@Instantiated public let model735: Model735
}

@Instantiable
public final class Model735: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam736: Instantiable {
	public init(service: Service, model736: Model736) {
		self.service = service
		self.model736 = model736
	}

	@Received public let service: Service
	@Instantiated public let model736: Model736
}

@Instantiable
public final class Model736: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam737: Instantiable {
	public init(service: Service, model737: Model737) {
		self.service = service
		self.model737 = model737
	}

	@Received public let service: Service
	@Instantiated public let model737: Model737
}

@Instantiable
public final class Model737: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam738: Instantiable {
	public init(service: Service, model738: Model738) {
		self.service = service
		self.model738 = model738
	}

	@Received public let service: Service
	@Instantiated public let model738: Model738
}

@Instantiable
public final class Model738: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam739: Instantiable {
	public init(service: Service, model739: Model739) {
		self.service = service
		self.model739 = model739
	}

	@Received public let service: Service
	@Instantiated public let model739: Model739
}

@Instantiable
public final class Model739: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam740: Instantiable {
	public init(service: Service, model740: Model740) {
		self.service = service
		self.model740 = model740
	}

	@Received public let service: Service
	@Instantiated public let model740: Model740
}

@Instantiable
public final class Model740: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam741: Instantiable {
	public init(service: Service, model741: Model741) {
		self.service = service
		self.model741 = model741
	}

	@Received public let service: Service
	@Instantiated public let model741: Model741
}

@Instantiable
public final class Model741: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam742: Instantiable {
	public init(service: Service, model742: Model742) {
		self.service = service
		self.model742 = model742
	}

	@Received public let service: Service
	@Instantiated public let model742: Model742
}

@Instantiable
public final class Model742: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam743: Instantiable {
	public init(service: Service, model743: Model743) {
		self.service = service
		self.model743 = model743
	}

	@Received public let service: Service
	@Instantiated public let model743: Model743
}

@Instantiable
public final class Model743: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam744: Instantiable {
	public init(service: Service, model744: Model744) {
		self.service = service
		self.model744 = model744
	}

	@Received public let service: Service
	@Instantiated public let model744: Model744
}

@Instantiable
public final class Model744: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam745: Instantiable {
	public init(service: Service, model745: Model745) {
		self.service = service
		self.model745 = model745
	}

	@Received public let service: Service
	@Instantiated public let model745: Model745
}

@Instantiable
public final class Model745: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam746: Instantiable {
	public init(service: Service, model746: Model746) {
		self.service = service
		self.model746 = model746
	}

	@Received public let service: Service
	@Instantiated public let model746: Model746
}

@Instantiable
public final class Model746: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam747: Instantiable {
	public init(service: Service, model747: Model747) {
		self.service = service
		self.model747 = model747
	}

	@Received public let service: Service
	@Instantiated public let model747: Model747
}

@Instantiable
public final class Model747: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam748: Instantiable {
	public init(service: Service, model748: Model748) {
		self.service = service
		self.model748 = model748
	}

	@Received public let service: Service
	@Instantiated public let model748: Model748
}

@Instantiable
public final class Model748: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam749: Instantiable {
	public init(service: Service, model749: Model749) {
		self.service = service
		self.model749 = model749
	}

	@Received public let service: Service
	@Instantiated public let model749: Model749
}

@Instantiable
public final class Model749: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam750: Instantiable {
	public init(service: Service, model750: Model750) {
		self.service = service
		self.model750 = model750
	}

	@Received public let service: Service
	@Instantiated public let model750: Model750
}

@Instantiable
public final class Model750: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam751: Instantiable {
	public init(service: Service, model751: Model751) {
		self.service = service
		self.model751 = model751
	}

	@Received public let service: Service
	@Instantiated public let model751: Model751
}

@Instantiable
public final class Model751: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam752: Instantiable {
	public init(service: Service, model752: Model752) {
		self.service = service
		self.model752 = model752
	}

	@Received public let service: Service
	@Instantiated public let model752: Model752
}

@Instantiable
public final class Model752: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam753: Instantiable {
	public init(service: Service, model753: Model753) {
		self.service = service
		self.model753 = model753
	}

	@Received public let service: Service
	@Instantiated public let model753: Model753
}

@Instantiable
public final class Model753: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam754: Instantiable {
	public init(service: Service, model754: Model754) {
		self.service = service
		self.model754 = model754
	}

	@Received public let service: Service
	@Instantiated public let model754: Model754
}

@Instantiable
public final class Model754: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam755: Instantiable {
	public init(service: Service, model755: Model755) {
		self.service = service
		self.model755 = model755
	}

	@Received public let service: Service
	@Instantiated public let model755: Model755
}

@Instantiable
public final class Model755: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam756: Instantiable {
	public init(service: Service, model756: Model756) {
		self.service = service
		self.model756 = model756
	}

	@Received public let service: Service
	@Instantiated public let model756: Model756
}

@Instantiable
public final class Model756: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam757: Instantiable {
	public init(service: Service, model757: Model757) {
		self.service = service
		self.model757 = model757
	}

	@Received public let service: Service
	@Instantiated public let model757: Model757
}

@Instantiable
public final class Model757: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam758: Instantiable {
	public init(service: Service, model758: Model758) {
		self.service = service
		self.model758 = model758
	}

	@Received public let service: Service
	@Instantiated public let model758: Model758
}

@Instantiable
public final class Model758: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam759: Instantiable {
	public init(service: Service, model759: Model759) {
		self.service = service
		self.model759 = model759
	}

	@Received public let service: Service
	@Instantiated public let model759: Model759
}

@Instantiable
public final class Model759: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam760: Instantiable {
	public init(service: Service, model760: Model760) {
		self.service = service
		self.model760 = model760
	}

	@Received public let service: Service
	@Instantiated public let model760: Model760
}

@Instantiable
public final class Model760: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam761: Instantiable {
	public init(service: Service, model761: Model761) {
		self.service = service
		self.model761 = model761
	}

	@Received public let service: Service
	@Instantiated public let model761: Model761
}

@Instantiable
public final class Model761: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam762: Instantiable {
	public init(service: Service, model762: Model762) {
		self.service = service
		self.model762 = model762
	}

	@Received public let service: Service
	@Instantiated public let model762: Model762
}

@Instantiable
public final class Model762: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam763: Instantiable {
	public init(service: Service, model763: Model763) {
		self.service = service
		self.model763 = model763
	}

	@Received public let service: Service
	@Instantiated public let model763: Model763
}

@Instantiable
public final class Model763: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam764: Instantiable {
	public init(service: Service, model764: Model764) {
		self.service = service
		self.model764 = model764
	}

	@Received public let service: Service
	@Instantiated public let model764: Model764
}

@Instantiable
public final class Model764: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam765: Instantiable {
	public init(service: Service, model765: Model765) {
		self.service = service
		self.model765 = model765
	}

	@Received public let service: Service
	@Instantiated public let model765: Model765
}

@Instantiable
public final class Model765: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam766: Instantiable {
	public init(service: Service, model766: Model766) {
		self.service = service
		self.model766 = model766
	}

	@Received public let service: Service
	@Instantiated public let model766: Model766
}

@Instantiable
public final class Model766: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam767: Instantiable {
	public init(service: Service, model767: Model767) {
		self.service = service
		self.model767 = model767
	}

	@Received public let service: Service
	@Instantiated public let model767: Model767
}

@Instantiable
public final class Model767: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam768: Instantiable {
	public init(service: Service, model768: Model768) {
		self.service = service
		self.model768 = model768
	}

	@Received public let service: Service
	@Instantiated public let model768: Model768
}

@Instantiable
public final class Model768: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam769: Instantiable {
	public init(service: Service, model769: Model769) {
		self.service = service
		self.model769 = model769
	}

	@Received public let service: Service
	@Instantiated public let model769: Model769
}

@Instantiable
public final class Model769: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam770: Instantiable {
	public init(service: Service, model770: Model770) {
		self.service = service
		self.model770 = model770
	}

	@Received public let service: Service
	@Instantiated public let model770: Model770
}

@Instantiable
public final class Model770: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam771: Instantiable {
	public init(service: Service, model771: Model771) {
		self.service = service
		self.model771 = model771
	}

	@Received public let service: Service
	@Instantiated public let model771: Model771
}

@Instantiable
public final class Model771: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam772: Instantiable {
	public init(service: Service, model772: Model772) {
		self.service = service
		self.model772 = model772
	}

	@Received public let service: Service
	@Instantiated public let model772: Model772
}

@Instantiable
public final class Model772: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam773: Instantiable {
	public init(service: Service, model773: Model773) {
		self.service = service
		self.model773 = model773
	}

	@Received public let service: Service
	@Instantiated public let model773: Model773
}

@Instantiable
public final class Model773: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam774: Instantiable {
	public init(service: Service, model774: Model774) {
		self.service = service
		self.model774 = model774
	}

	@Received public let service: Service
	@Instantiated public let model774: Model774
}

@Instantiable
public final class Model774: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam775: Instantiable {
	public init(service: Service, model775: Model775) {
		self.service = service
		self.model775 = model775
	}

	@Received public let service: Service
	@Instantiated public let model775: Model775
}

@Instantiable
public final class Model775: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam776: Instantiable {
	public init(service: Service, model776: Model776) {
		self.service = service
		self.model776 = model776
	}

	@Received public let service: Service
	@Instantiated public let model776: Model776
}

@Instantiable
public final class Model776: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam777: Instantiable {
	public init(service: Service, model777: Model777) {
		self.service = service
		self.model777 = model777
	}

	@Received public let service: Service
	@Instantiated public let model777: Model777
}

@Instantiable
public final class Model777: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam778: Instantiable {
	public init(service: Service, model778: Model778) {
		self.service = service
		self.model778 = model778
	}

	@Received public let service: Service
	@Instantiated public let model778: Model778
}

@Instantiable
public final class Model778: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam779: Instantiable {
	public init(service: Service, model779: Model779) {
		self.service = service
		self.model779 = model779
	}

	@Received public let service: Service
	@Instantiated public let model779: Model779
}

@Instantiable
public final class Model779: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam780: Instantiable {
	public init(service: Service, model780: Model780) {
		self.service = service
		self.model780 = model780
	}

	@Received public let service: Service
	@Instantiated public let model780: Model780
}

@Instantiable
public final class Model780: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam781: Instantiable {
	public init(service: Service, model781: Model781) {
		self.service = service
		self.model781 = model781
	}

	@Received public let service: Service
	@Instantiated public let model781: Model781
}

@Instantiable
public final class Model781: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam782: Instantiable {
	public init(service: Service, model782: Model782) {
		self.service = service
		self.model782 = model782
	}

	@Received public let service: Service
	@Instantiated public let model782: Model782
}

@Instantiable
public final class Model782: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam783: Instantiable {
	public init(service: Service, model783: Model783) {
		self.service = service
		self.model783 = model783
	}

	@Received public let service: Service
	@Instantiated public let model783: Model783
}

@Instantiable
public final class Model783: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam784: Instantiable {
	public init(service: Service, model784: Model784) {
		self.service = service
		self.model784 = model784
	}

	@Received public let service: Service
	@Instantiated public let model784: Model784
}

@Instantiable
public final class Model784: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam785: Instantiable {
	public init(service: Service, model785: Model785) {
		self.service = service
		self.model785 = model785
	}

	@Received public let service: Service
	@Instantiated public let model785: Model785
}

@Instantiable
public final class Model785: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam786: Instantiable {
	public init(service: Service, model786: Model786) {
		self.service = service
		self.model786 = model786
	}

	@Received public let service: Service
	@Instantiated public let model786: Model786
}

@Instantiable
public final class Model786: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam787: Instantiable {
	public init(service: Service, model787: Model787) {
		self.service = service
		self.model787 = model787
	}

	@Received public let service: Service
	@Instantiated public let model787: Model787
}

@Instantiable
public final class Model787: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam788: Instantiable {
	public init(service: Service, model788: Model788) {
		self.service = service
		self.model788 = model788
	}

	@Received public let service: Service
	@Instantiated public let model788: Model788
}

@Instantiable
public final class Model788: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam789: Instantiable {
	public init(service: Service, model789: Model789) {
		self.service = service
		self.model789 = model789
	}

	@Received public let service: Service
	@Instantiated public let model789: Model789
}

@Instantiable
public final class Model789: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam790: Instantiable {
	public init(service: Service, model790: Model790) {
		self.service = service
		self.model790 = model790
	}

	@Received public let service: Service
	@Instantiated public let model790: Model790
}

@Instantiable
public final class Model790: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam791: Instantiable {
	public init(service: Service, model791: Model791) {
		self.service = service
		self.model791 = model791
	}

	@Received public let service: Service
	@Instantiated public let model791: Model791
}

@Instantiable
public final class Model791: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam792: Instantiable {
	public init(service: Service, model792: Model792) {
		self.service = service
		self.model792 = model792
	}

	@Received public let service: Service
	@Instantiated public let model792: Model792
}

@Instantiable
public final class Model792: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam793: Instantiable {
	public init(service: Service, model793: Model793) {
		self.service = service
		self.model793 = model793
	}

	@Received public let service: Service
	@Instantiated public let model793: Model793
}

@Instantiable
public final class Model793: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam794: Instantiable {
	public init(service: Service, model794: Model794) {
		self.service = service
		self.model794 = model794
	}

	@Received public let service: Service
	@Instantiated public let model794: Model794
}

@Instantiable
public final class Model794: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam795: Instantiable {
	public init(service: Service, model795: Model795) {
		self.service = service
		self.model795 = model795
	}

	@Received public let service: Service
	@Instantiated public let model795: Model795
}

@Instantiable
public final class Model795: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam796: Instantiable {
	public init(service: Service, model796: Model796) {
		self.service = service
		self.model796 = model796
	}

	@Received public let service: Service
	@Instantiated public let model796: Model796
}

@Instantiable
public final class Model796: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam797: Instantiable {
	public init(service: Service, model797: Model797) {
		self.service = service
		self.model797 = model797
	}

	@Received public let service: Service
	@Instantiated public let model797: Model797
}

@Instantiable
public final class Model797: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam798: Instantiable {
	public init(service: Service, model798: Model798) {
		self.service = service
		self.model798 = model798
	}

	@Received public let service: Service
	@Instantiated public let model798: Model798
}

@Instantiable
public final class Model798: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

@Instantiable(generateDependencyTree: true)
public final class Seam799: Instantiable {
	public init(service: Service, model799: Model799) {
		self.service = service
		self.model799 = model799
	}

	@Received public let service: Service
	@Instantiated public let model799: Model799
}

@Instantiable
public final class Model799: Instantiable {
	public init(service: Service) {
		self.service = service
	}

	@Received public let service: Service
}

