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

@testable import SafeDIToolTestSupport

/// The whole difference from 2.4.6 each of these exempted graphs of release acceptance is accepted for, as
/// `GraphFuzzerReleaseVerdict.detailsDigest`. Each graph's finished app, a root and fills an app could hold, was compared
/// with 2.4.6 object by object in both property orders. The differences themselves are too long to list: each names the way
/// to a place's builder through every level.
///
/// A digest that no longer matches is another difference. Compare the graph's finished app again before writing the new
/// one, which the run's report gives as `digest <seed> <digest>`.
enum GraphFuzzerAcceptedDifferences {
	static let detailsDigestsByCorpus: [GraphFuzzerReleaseAcceptanceCorpus: [UInt64: String]] = [
		.crossModuleAbove: [
			395: "2c9e54ec306a67b2", 399: "d35be71b97c76c6c", 404: "932875a91b315992", 409: "92a2eee522394192",
			413: "fb5356dddc345c59", 431: "3fd72efd7ae8b53d", 441: "4658258026a9d999", 444: "c7c747d2d08b1256",
			450: "92f4577a6193143e", 456: "8e48dddb028c6563", 461: "dc10da1cbe24e518", 462: "66eda68d6455c024",
			463: "8b52273b8ff472f8", 465: "4c3efc4f44096680", 473: "55a6a66d9e6213bc", 474: "70094fd7cd8f6c0e",
			475: "12054c73bf8d246b", 477: "988ecdba20988026", 479: "3eafb35a027b36d0", 480: "aa398b0c71c6fb52",
			481: "b4a2ac09e03a4a8c", 487: "1b19b3eecfcea403", 493: "390637de9f815cb6", 495: "ae5b75905c70ca54",
			503: "a9abf051384acb2d", 504: "48e044b653c7fa89", 507: "217b9c1da2856978", 508: "17c18044c40d5346",
			516: "f97915f015683f13", 517: "2d91d2b6b4660439", 523: "6ed04ac0b59bc081", 524: "5d56de1e0a06b196",
			527: "e0def0b76009b36b", 528: "d930d5eb59bf0a1e", 531: "c66eef2b2ec0afc6", 534: "d0964c7086573768",
			535: "4f65c88d5e58a82c", 539: "4187d3747a416c88", 540: "9b9c8e1a8b9a76a0", 542: "a0ad300089ea52e0",
			543: "518436180ca4604b", 544: "ef5ee57ae7c990b5", 545: "d2f8ee23ef7fc0ab", 551: "ce56570346502119",
			552: "635ec4d4ac39f75c", 557: "76bf2786728681a2", 559: "26d3b5cb02486d07", 560: "a770d2171c9ed1f2",
			561: "d8015fddf1629538", 568: "bc715eb83627a952", 687: "4959ad5d385ba0d0", 702: "216767b9eb406b38",
			706: "14f9b1c64bee401e", 711: "728bc35cd88cf7b0", 739: "8bf6969a58eafcbe", 742: "fd59f1073c0b2949",
			813: "bc33582368d2641a", 824: "2cbd4d694cb64ca4", 829: "c50448d573ff53c0", 877: "b705311badbed460",
			878: "24d75d5687465428", 881: "e96bd37e3e242d1d", 883: "2bd58509a69056f5", 897: "e9bd87425251405d",
			909: "d74a5a5129d7d01f", 914: "471d1a0f7a53723b", 927: "986e94cabc272366", 959: "d4694eaa4e59eb23",
			976: "dd4ebdc72cd456fd", 983: "a83a8976e6fd7dc7", 994: "0f6dac351d4328b0", 1_019: "e4cde5b55bde7b0f",
			1_020: "50d5c25304f1fad8", 1_072: "47d49721cec35f63", 1_080: "3de86f9ac2648c52", 1_086: "e00e0f9421dc669f",
			1_087: "d26efc733955017e", 1_092: "b3606d732ff87f06", 1_104: "75b89a97dd1a7c9b", 1_126: "c24268631fea0be0",
			1_127: "8c0ef82100b5a860", 1_129: "6f10375b17a923cf", 1_132: "d115f36c89202ab1", 1_137: "f8d7d66c43bbf56d",
			1_155: "5bb37ce09b9d830d", 1_161: "c01ca01954b8a29a", 1_207: "b73f7ac6656d893e", 1_227: "c9fe5d5953a30439",
			1_228: "ceec3625bf80ee61", 1_229: "1986722a0379895e", 1_232: "b93e7e74c5aa07f6", 1_236: "bdc762657a27261c",
			1_262: "2ce322b4d8f692b4", 1_264: "8792fd89610271e2", 1_268: "7990bc2f16c8639c", 1_273: "71b66b538f1ffb1c",
			1_278: "578075e99775cfa5", 1_296: "beadbca32f193296", 1_304: "e8418c9cc2b62ea9", 1_315: "ede6747301ee47fe",
			1_319: "bcfb0fc7fabad2c1", 1_322: "66fd74223415356d", 1_334: "f083300f99a3ece9", 1_337: "960f977a185576da",
			1_346: "7a144b0fb977367a", 1_359: "263d00899b671df2", 1_369: "82946659870b57e0", 1_386: "cfe51d55b621a397",
			1_389: "0d1874b8b4540778", 1_399: "7770269002abb487", 1_404: "8dba18d450049a3c", 1_407: "3ce1ddaab107c903",
			1_414: "aadca4b881b8efa6", 1_431: "84758dd60f3b02c7", 1_441: "af7501647abc2607", 1_451: "d6f76eae02232373",
			1_453: "6b780c32d2112756", 1_479: "51d5e2aacdd7b523", 1_492: "bbeb22d1831be7a2", 1_499: "fe3d5af96ffbfcbf",
			1_545: "2f58b83422602672", 1_547: "b407adbeadf01cd1", 1_575: "0967ea85467429fa", 1_576: "0a29ddc5e086a4db",
			1_621: "b13ee088fea151ed", 1_625: "8077f838648600c0", 1_626: "86ace2cbaf1f65ef", 1_631: "d6057cf3bfcf36f4",
			1_646: "ee53ded383514cf0", 1_650: "4fa60ff7fc3f8583", 1_651: "20261d2b098090db", 1_668: "29fbe435b6ff14a6",
			1_669: "492aecbe0426c4ac", 2_035: "f975ef756198258d", 2_076: "2d20ffb8f8f788d3", 2_083: "467f835f880905d7",
			2_096: "95db5621d5ae7e5a", 2_110: "93e834f8c8e3e4fc", 2_129: "1dd76d3e75d965bb", 2_181: "54630304cfcc9ad0",
			2_216: "21c3226c88a3c428", 2_218: "6204d0274778ebe4", 2_227: "a425e4f79fe3ead6", 2_231: "6577c3269c37bc09",
			2_255: "43e0f22f435a1aa1", 2_294: "66f096ec520e9bd7", 2_305: "b85ed9fa935b2abc", 2_348: "7f1272892a54e3de",
			2_378: "2db1765d5d51fe95", 2_381: "bcc356a0c30e6eb8", 2_384: "bb20d706bfdb701a", 2_389: "83dee404e680844b",
			2_391: "045a4950f696d8eb", 2_392: "1b0a71ec8bc3298e", 2_400: "6063f4246bab235c", 2_402: "c4cbf867b77fbbcc",
			2_407: "a4966c2cb892cd7c", 2_409: "f7a032ba005e7160", 2_414: "a5e67902c97fd01b", 2_415: "8fe74740cd3fb208",
			2_416: "1ca4109d7cc49c8e", 2_420: "dadec964dc91aef1", 2_422: "ada8ec17c58d900d", 2_426: "4ed58141eb0949ad",
			2_431: "53d4692b870ead9f", 2_434: "04d231a924740970", 2_437: "e9e77d30b38dba90", 2_442: "275f69db72f43b57",
			2_444: "8619e0560ceba318", 2_446: "10e94fd7b16c5c89", 2_449: "b00f5fff8c89de6f", 2_453: "cf991efd0b03df82",
			2_456: "b8f4a65769a4391b", 2_458: "934f2eaab7ac8ebf", 2_463: "405aa28efc34bc92", 2_464: "8d00ccbd7851fb66",
			2_490: "6fbd40e9103b044c", 2_557: "d6d563b30005d205", 2_559: "7b5f34bee96e6186", 2_561: "cf453c4b504f4479",
			2_588: "37252ddc642ae57b", 2_591: "f278d8c69139776a", 2_604: "0fb079de4e14b071", 2_613: "9d4798e35d313293",
			2_619: "e5a062fa629bf536", 2_686: "937a3f363aa3ca3e", 2_687: "46d7b13e06fba90f", 2_694: "c89f5f9778daf018",
			2_754: "daddf823db042ce5", 2_785: "46789507fc3cbdad", 2_794: "4bac69b357a533da", 2_799: "008c41e217369a42",
			2_802: "77fbaa2f584a53c5", 2_842: "584b4954efbec349", 2_852: "ffd4df4a451a5e25", 2_860: "56a55645548c2e66",
			2_870: "a3bf9f616d510c14", 2_887: "dbfaf6e567c27435", 2_889: "e6283d644854c262", 2_891: "13b953fb85065200",
			2_908: "0493d0f9675ecf1a", 2_916: "468628694105a088", 2_920: "58a4c73d06c1cec5", 2_926: "fd836f822d4b5006",
			2_927: "a7afaf89f69971f6", 2_934: "c3ba58f8db57eaed", 2_935: "602bcc9ff49e1362", 2_947: "ea6b35fd2c604201",
			2_965: "0ec6c1975367b28d", 2_973: "faf4d40c3bb6d73f", 2_994: "d081be59c7061359", 3_004: "4d9678976d6bfd3e",
			3_007: "14aec9ec3ab337bd", 3_018: "b03c91a53f78b6c9", 3_026: "1c051fb5658809f9", 3_031: "f8c358450892b7a8",
			3_053: "06e5d31d56668cbd", 3_055: "62ba5277a2cef582", 3_065: "f56d947fea13f34a",
		],
		.crossModuleOpenApp: [
			464: "f55f0d40b7f3aec4", 471: "6441f0ebba96aeb8", 474: "34d481d01b714c3b", 475: "6c16ef28bcdda489",
			476: "0ca37c2f75866439", 477: "55d4b916c8eba251", 479: "ed06bcfe180fda25", 482: "8620746c91e9fc9d",
			485: "32f42639f4cb9790", 490: "6e250634daaecca2", 492: "1d1c1d8fc0c1d397", 509: "0e276b4914e9068c",
			512: "b71f52c0ce5ac47b", 518: "8e08d5fa3ec8bfae", 519: "cf9ce20dac3ba1f9", 520: "7300a5b7481fc0e1",
			521: "173caef8f6c22141", 523: "57084c964690ec37", 525: "14a371fa3755b165", 537: "75ad71a1379da5ae",
			544: "15d67a1334ed93d0", 548: "8c5ffda1f2353158", 549: "8b97d54216157480", 554: "2175ee3455b08546",
			561: "b2b42ae690e7e839", 562: "736e3b422e40d546", 563: "dc5f99e268c39873", 564: "312542fe6f1c7e3b",
		],
	]
}
