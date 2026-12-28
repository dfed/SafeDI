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
/// `GraphFuzzerReleaseVerdict.detailsDigest`. For most graphs whose root and fills an app could hold, the finished app was
/// compared with 2.4.6 object by object in both property orders. For the others, mostly mocks, the ways to the places’
/// builders were compared with the places’ own ways, or with the same loop written out or built as one module. The differences
/// themselves are too long to list: each names the way to a place’s builder through every level.
///
/// A digest that no longer matches is another difference. Compare the graph’s finished app or its written out loop again
/// before writing the new one, which the run’s report gives as `digest <seed> <digest>`.
enum GraphFuzzerAcceptedDifferences {
	static let detailsDigestsByCorpus: [GraphFuzzerReleaseAcceptanceCorpus: [UInt64: String]] = [
		.base: [
			786: "7f193794e4bb8d99", 836: "5243346cec519531", 3_225: "eedc6543d11dff82", 4_156: "6f39469185502939",
			4_215: "420b14dc8d55cea1",
		],
		.baseLarge: [
			87: "4756420cce9036da", 1_067: "59e1700e40035530", 2_356: "90950d3207f9b943", 2_935: "865834f71045f8a8",
			4_312: "d88c6200502513e4",
		],
		.crossModuleAbove: [
			282: "79307f0ad4d72da1", 395: "2c9e54ec306a67b2", 399: "d35be71b97c76c6c", 404: "932875a91b315992",
			409: "92a2eee522394192", 413: "fb5356dddc345c59", 431: "3fd72efd7ae8b53d", 441: "4658258026a9d999",
			444: "c7c747d2d08b1256", 450: "92f4577a6193143e", 456: "8e48dddb028c6563", 461: "dc10da1cbe24e518",
			462: "66eda68d6455c024", 463: "8b52273b8ff472f8", 465: "4c3efc4f44096680", 473: "55a6a66d9e6213bc",
			474: "70094fd7cd8f6c0e", 475: "12054c73bf8d246b", 477: "988ecdba20988026", 479: "3eafb35a027b36d0",
			480: "aa398b0c71c6fb52", 481: "b4a2ac09e03a4a8c", 487: "1b19b3eecfcea403", 493: "390637de9f815cb6",
			495: "ae5b75905c70ca54", 503: "a9abf051384acb2d", 504: "48e044b653c7fa89", 507: "217b9c1da2856978",
			508: "17c18044c40d5346", 516: "f97915f015683f13", 517: "2d91d2b6b4660439", 523: "6ed04ac0b59bc081",
			524: "5d56de1e0a06b196", 527: "e0def0b76009b36b", 528: "d930d5eb59bf0a1e", 531: "c66eef2b2ec0afc6",
			534: "d0964c7086573768", 535: "4f65c88d5e58a82c", 539: "4187d3747a416c88", 540: "9b9c8e1a8b9a76a0",
			542: "a0ad300089ea52e0", 543: "518436180ca4604b", 544: "ef5ee57ae7c990b5", 545: "d2f8ee23ef7fc0ab",
			551: "ce56570346502119", 552: "635ec4d4ac39f75c", 557: "76bf2786728681a2", 559: "26d3b5cb02486d07",
			560: "a770d2171c9ed1f2", 561: "d8015fddf1629538", 568: "bc715eb83627a952", 687: "4959ad5d385ba0d0",
			702: "216767b9eb406b38", 706: "14f9b1c64bee401e", 711: "728bc35cd88cf7b0", 739: "8bf6969a58eafcbe",
			742: "fd59f1073c0b2949", 813: "bc33582368d2641a", 824: "2cbd4d694cb64ca4", 829: "c50448d573ff53c0",
			877: "b705311badbed460", 878: "24d75d5687465428", 881: "e96bd37e3e242d1d", 883: "2bd58509a69056f5",
			897: "e9bd87425251405d", 909: "d74a5a5129d7d01f", 914: "471d1a0f7a53723b", 927: "986e94cabc272366",
			959: "d4694eaa4e59eb23", 976: "dd4ebdc72cd456fd", 983: "a83a8976e6fd7dc7", 994: "0f6dac351d4328b0",
			1_019: "e4cde5b55bde7b0f", 1_020: "50d5c25304f1fad8", 1_072: "47d49721cec35f63", 1_080: "3de86f9ac2648c52",
			1_086: "e00e0f9421dc669f", 1_087: "d26efc733955017e", 1_092: "b3606d732ff87f06", 1_104: "75b89a97dd1a7c9b",
			1_126: "c24268631fea0be0", 1_127: "8c0ef82100b5a860", 1_129: "6f10375b17a923cf", 1_132: "d115f36c89202ab1",
			1_137: "f8d7d66c43bbf56d", 1_155: "5bb37ce09b9d830d", 1_161: "c01ca01954b8a29a", 1_207: "b73f7ac6656d893e",
			1_227: "c9fe5d5953a30439", 1_228: "ceec3625bf80ee61", 1_229: "1986722a0379895e", 1_232: "b93e7e74c5aa07f6",
			1_236: "bdc762657a27261c", 1_262: "2ce322b4d8f692b4", 1_264: "8792fd89610271e2", 1_268: "7990bc2f16c8639c",
			1_273: "71b66b538f1ffb1c", 1_278: "578075e99775cfa5", 1_296: "beadbca32f193296", 1_304: "e8418c9cc2b62ea9",
			1_315: "ede6747301ee47fe", 1_319: "bcfb0fc7fabad2c1", 1_322: "66fd74223415356d", 1_334: "f083300f99a3ece9",
			1_337: "960f977a185576da", 1_346: "7a144b0fb977367a", 1_359: "263d00899b671df2", 1_369: "82946659870b57e0",
			1_386: "cfe51d55b621a397", 1_389: "0d1874b8b4540778", 1_399: "7770269002abb487", 1_404: "8dba18d450049a3c",
			1_407: "3ce1ddaab107c903", 1_414: "aadca4b881b8efa6", 1_431: "84758dd60f3b02c7", 1_441: "af7501647abc2607",
			1_451: "d6f76eae02232373", 1_453: "6b780c32d2112756", 1_479: "51d5e2aacdd7b523", 1_492: "bbeb22d1831be7a2",
			1_499: "fe3d5af96ffbfcbf", 1_545: "2f58b83422602672", 1_547: "b407adbeadf01cd1", 1_575: "0967ea85467429fa",
			1_576: "0a29ddc5e086a4db", 1_621: "b13ee088fea151ed", 1_625: "8077f838648600c0", 1_626: "86ace2cbaf1f65ef",
			1_631: "d6057cf3bfcf36f4", 1_646: "ee53ded383514cf0", 1_650: "4fa60ff7fc3f8583", 1_651: "20261d2b098090db",
			1_668: "29fbe435b6ff14a6", 1_669: "492aecbe0426c4ac", 2_035: "f975ef756198258d", 2_076: "2d20ffb8f8f788d3",
			2_083: "467f835f880905d7", 2_096: "95db5621d5ae7e5a", 2_110: "93e834f8c8e3e4fc", 2_129: "1dd76d3e75d965bb",
			2_181: "54630304cfcc9ad0", 2_216: "21c3226c88a3c428", 2_218: "6204d0274778ebe4", 2_227: "a425e4f79fe3ead6",
			2_231: "6577c3269c37bc09", 2_255: "43e0f22f435a1aa1", 2_294: "66f096ec520e9bd7", 2_305: "b85ed9fa935b2abc",
			2_348: "7f1272892a54e3de", 2_378: "2db1765d5d51fe95", 2_381: "bcc356a0c30e6eb8", 2_384: "bb20d706bfdb701a",
			2_389: "83dee404e680844b", 2_391: "045a4950f696d8eb", 2_392: "1b0a71ec8bc3298e", 2_400: "6063f4246bab235c",
			2_402: "c4cbf867b77fbbcc", 2_407: "a4966c2cb892cd7c", 2_409: "f7a032ba005e7160", 2_414: "a5e67902c97fd01b",
			2_415: "8fe74740cd3fb208", 2_416: "1ca4109d7cc49c8e", 2_420: "dadec964dc91aef1", 2_422: "ada8ec17c58d900d",
			2_426: "4ed58141eb0949ad", 2_431: "53d4692b870ead9f", 2_434: "04d231a924740970", 2_437: "e9e77d30b38dba90",
			2_442: "275f69db72f43b57", 2_444: "8619e0560ceba318", 2_446: "10e94fd7b16c5c89", 2_449: "b00f5fff8c89de6f",
			2_453: "cf991efd0b03df82", 2_456: "b8f4a65769a4391b", 2_458: "934f2eaab7ac8ebf", 2_463: "405aa28efc34bc92",
			2_464: "8d00ccbd7851fb66", 2_490: "6fbd40e9103b044c", 2_557: "d6d563b30005d205", 2_559: "7b5f34bee96e6186",
			2_561: "cf453c4b504f4479", 2_588: "37252ddc642ae57b", 2_591: "f278d8c69139776a", 2_604: "0fb079de4e14b071",
			2_613: "9d4798e35d313293", 2_619: "e5a062fa629bf536", 2_686: "937a3f363aa3ca3e", 2_687: "46d7b13e06fba90f",
			2_694: "c89f5f9778daf018", 2_754: "daddf823db042ce5", 2_785: "46789507fc3cbdad", 2_794: "4bac69b357a533da",
			2_799: "008c41e217369a42", 2_802: "77fbaa2f584a53c5", 2_842: "584b4954efbec349", 2_852: "ffd4df4a451a5e25",
			2_860: "56a55645548c2e66", 2_870: "a3bf9f616d510c14", 2_887: "dbfaf6e567c27435", 2_889: "e6283d644854c262",
			2_891: "13b953fb85065200", 2_908: "0493d0f9675ecf1a", 2_916: "468628694105a088", 2_920: "58a4c73d06c1cec5",
			2_926: "fd836f822d4b5006", 2_927: "a7afaf89f69971f6", 2_934: "c3ba58f8db57eaed", 2_935: "602bcc9ff49e1362",
			2_947: "ea6b35fd2c604201", 2_965: "0ec6c1975367b28d", 2_973: "faf4d40c3bb6d73f", 2_994: "d081be59c7061359",
			3_004: "4d9678976d6bfd3e", 3_007: "14aec9ec3ab337bd", 3_018: "b03c91a53f78b6c9", 3_026: "1c051fb5658809f9",
			3_031: "f8c358450892b7a8", 3_053: "06e5d31d56668cbd", 3_055: "62ba5277a2cef582", 3_065: "f56d947fea13f34a",
		],
		.crossModuleClosures: [
			1: "53fd2e4c4e3d3741", 3: "eddc9741eb79b46c", 4: "99ffa394bb4bdfb0", 5: "1588cf271877d0a1",
			6: "297d079d5217c969", 8: "8068d480cd2dc61a", 9: "8c551e392a721bed", 10: "ff588a1828e138d2",
			11: "6e21d4e1daba6fef", 12: "02f04f8769ff41fb", 13: "e17c769e7018dcc5", 14: "cf6367bccded9c71",
			15: "1d434cf4d822682e", 17: "22a61b89ddeae8dd", 18: "12ac5c8cd9cb04f0", 20: "9276652736797386",
			22: "5ec3fb2051984d00", 23: "2882751b4637cf24", 24: "af14930b5606aa3c", 25: "39f862a60fa39bf8",
			26: "8e89026092e8873c", 27: "911511b43bab01b3", 28: "1d76b85896b6b989", 29: "af8a8f1b619be9db",
			30: "da4a17498749b3ad", 31: "15c912521e8b06ca", 32: "96feecb27d9fd2e1", 33: "02612c1780c45b89",
			35: "da13aeed9029208b", 37: "e15147921c7bc537", 38: "34f982401c259e33", 39: "4e3c0c8353426203",
			40: "807989ef0b6afc0d", 41: "dabbd4b356c881e8", 42: "c068b179f549c342", 43: "070593906e6cc548",
			44: "8a5e092b241fb7af", 45: "52916e1c3f1a19a7", 46: "e541b8c2fcaf129b", 47: "89e6edd829418b9f",
			48: "56a1c123627838f3", 49: "9b23ca62a8fe0c35", 50: "255c7714096b1776", 51: "a6abf59fd647f193",
			52: "70551dca9548f6d2", 55: "3b12cd722d8c9964", 56: "6888650e93cbe291", 57: "3338ac2c6721136e",
			58: "00a6f2cb2e5df870", 60: "18c302d39d6aa373", 62: "2cf0fcc1c9c86d7d", 63: "11e75e29271118eb",
			64: "b87909d665eb4984", 65: "6a5708344b250820", 66: "c87c562b446218c1", 67: "c243c80eb5c2eea8",
			69: "c640946f17180993", 70: "7d04680243d52ba8", 71: "fc8f9375f29f9f4e", 72: "8df1d77b9cdd5119",
			73: "e8f2c15461e33670", 74: "e4a2f159326676e0", 75: "54e9a4b4dc4b3da7", 76: "1d41ea80ab17240a",
			77: "0e0d4ce64d32b234", 78: "11dc121388a4bc08", 80: "78d98065cc85160d", 81: "c1ce604a51169a9d",
			82: "b8352d45cd642d42", 83: "d80d6c254a8828e5", 84: "68ffff4c71a21e2a", 85: "8c1ef064109d7b13",
			86: "e5c34725c9ee13d5", 88: "f66235ecefec20eb", 90: "fc33c05d07666a2b", 91: "60011af7d3b8b088",
			92: "20903d911869a055", 93: "1507d58651e25c1d", 94: "948a77e6eb5067ed", 95: "0aa4055eef704bc1",
			96: "e6bd320a7e364978",
		],
		.crossModuleConnect: [
			32: "93f11a974ea2b52d", 37: "48a9f4637cc957e5", 38: "4a200f0a78021349", 40: "8b744f0b68364831",
			42: "bffac99c18032c85", 44: "1fae87a9bca14303", 46: "841dba30e6b62090", 52: "46101e8d5c2ab126",
			55: "4c877fda88b8ede3", 56: "178886a161f6d0f7", 57: "9af239da117426ea", 58: "104f84f29e827525",
			59: "d9115e32b1c75644", 60: "63ae0246fad51545", 61: "083b5fe323dae562", 63: "c1d89e62d9e9c25b",
			65: "0697c50e7c89f2e9", 100: "31b448923a7de43e", 526: "c7558966a98fdae1", 527: "e11212acf04632dc",
			529: "473ea0e338df5284", 902: "c22304de67117206",
		],
		.crossModuleFilled: [
			49: "a8fe167054676854", 66: "2645f057b52d70b5",
		],
		.crossModuleFills: [
			52: "90db77f882fac2e9",
		],
		.crossModuleFormerTests: [
			116: "bbab36071f5b8814",
		],
		.crossModuleLandings: [
			24: "49996d298be783d9", 30: "1067834849aea8d6", 45: "3a557a4ae33b1964", 47: "a20b49afb25fb19c",
			50: "e306caac3f44693c", 51: "46e9330561197771", 52: "1dac830942c4e37b", 53: "14d15f2f1a26575d",
			95: "5cadf7c89857e0ac", 97: "986ff7705044c39c", 98: "165f0fefad22976e", 99: "13bb3120e41b0095",
			100: "64bcaf1ea337770c", 101: "16543eeffdd9ee35", 102: "96b3f4af6f2dfeac", 103: "6e73bd67a5266a92",
			104: "1a63d564d09d54f1", 105: "9bf9e116c48853c0", 106: "56f9cc7736e17f27", 107: "02ded284d95de790",
			109: "ab008f1e00dccfbc", 110: "a06143d56dddda10", 111: "0ff2f3c674aef4f9", 112: "d3c6946eab5514d9",
			113: "e2b8008f01e5e1ea", 114: "58d8100947bf8a68", 115: "32fa7116c666c524", 116: "dcace22f0563c792",
			117: "c31f580a6aaf2023", 118: "aa96d704a2f6ad4a", 119: "5c9b495441afc715", 120: "677c3a752817dcba",
			121: "5db4f3805a8ff0a5", 122: "7dee132ae455d584", 123: "48a7cf9a648d9995", 179: "45dbf7411b865994",
			181: "10a0b75ae89d6098", 182: "abae3be221a103ba", 183: "a00e5d1b7c7f9957", 186: "cb2ad33d9104c1a2",
			187: "7d73e3e2dd8d6a55", 188: "088c8e3cd5014e85", 190: "4281fbee462f0486", 191: "f57ad256a67e5aed",
			193: "07c122597c433604", 194: "9621b86f62aa3e64", 197: "ab5c8c5f8de4a48d", 199: "01a5a66fdf5dbcf4",
			200: "f82e47620e99d4dd", 202: "5229b9a7d1b8118b", 203: "e001d6a5245f572a", 204: "e8d4408e73f9aedf",
			206: "87bf33d0f1a1fb38", 207: "2bfcc1647c502ec0", 209: "348ef0fa28c9f695", 211: "8db4585a496ff351",
		],
		.crossModuleManual: [
			122: "9218e589e837363b", 175: "3036c650e9e51dde", 181: "5bd380745ca2b71c", 224: "d7f50e4339000bb8",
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
		.crossModuleReentry: [
			0: "44cdf6a8737167f2", 1: "add352e3a7589894", 2: "22706d1efe57e988", 3: "d7038af96e7ef45d",
			4: "bdc04b84b2a1609e", 5: "a1a144949def6f37", 6: "33c486117ff0610e", 7: "1ba8e9b82ce399bd",
			9: "151a4aac8de63294", 10: "2b0dcecfc76d06d3", 11: "22f38eaa8f4ecd1c", 12: "afccf06ba12de2b5",
			13: "47e86724d2de719c", 14: "eea4cb53bc3bd696", 15: "19d077b407aa1bbc", 16: "c467699832a5ab39",
			18: "0d931fb9f7f64b7c", 19: "853528fa26189e36", 20: "31460f7018334ac2", 21: "174f5b89f767f8e4",
			22: "fa2bdecdbbe038ef", 23: "689be8188c41e9f8", 24: "d018f4ae772b6400", 25: "f5e7aeeb7c2e0029",
			27: "a231b5fce056cb5e", 28: "975ca6368a143219", 29: "a53dc10351d20257", 30: "9e4511e360bdd7ac",
			31: "8326ad6b227fa4c9", 32: "1ec4b1a01f0074b6", 33: "9939d194a7c2e626", 34: "ab8b0b3e1cecda88",
			36: "156da97c6c7d1ee2", 37: "91b8ec17d6a380e4", 38: "4f4d3873d2a46663", 39: "8ac48c6da2cd621f",
			40: "f0a10ecb2d47eade", 41: "a1f4f9ef9cb60b0c", 42: "53e1b361ec0bfe88", 43: "a833d583db5e45ae",
			50: "3b826573c06207e8", 60: "d4de444d85d9b976", 61: "2872ef7cfc13c21b", 63: "c882a268bf464419",
			65: "42c36939ca05dcbf", 67: "293f1251ca5633eb", 68: "381447ce597f0f77", 72: "f4b5869577ef20d0",
			73: "c7f81c379d40f454", 74: "3e552cb4b452d7a6", 75: "5c728f4db1ab028e", 78: "223fe03b554ce5f4",
			80: "db7f62ac4d9b9851", 81: "3a3c829f31865f4c", 83: "0805c2e0a5daf909", 85: "60f243952dd791b9",
			88: "eecf8ea4177cd2b9", 90: "004e147cf303835b", 91: "6c9f12ab5754b161", 93: "87aeddf0b4dd1ba3",
			95: "9e4018753f6f59d8", 96: "a39082bd27185e1c", 97: "30df231d3117ba8b", 100: "e1dde6d6e5c46176",
			102: "5ab57db50d604d21", 103: "0a2ae5164ec05cd4", 105: "04da52c3104af45e", 107: "6723dbfddd2f3ec9",
			110: "93c65ac4f2bcea02", 113: "aafb8d1c62184d12", 114: "75972c1d5d526cf3",
		],
		.crossModuleTypes: [
			35: "19d1658ee0b4ada3", 70: "587594b849119c14", 72: "07a188e18ba2d563", 88: "878b97f5b7804ba2",
			93: "e1fd433d584936f7", 94: "8ecc918fe762de60", 127: "a6e5c669006b0603", 129: "9ea8f868ed25f796",
			130: "ffe8c790bffb757f", 133: "437f747438cb330f", 141: "292c6f2825ce24f6", 147: "4bd9e5aeef2a33fe",
			149: "2ac42be6784555a7", 154: "d31aa766ccf3a744", 155: "ae7154139f4c9c37", 156: "e0f502ff9e973d4c",
			169: "0708881cc1822d83", 175: "836a6d7518fba1ac", 177: "48b3a4c8c17bf2f3", 187: "131af4b53de9c0f4",
			188: "74f8d59bd4daaf6d", 189: "2cc2ae1ddee27032", 213: "c21d6def435b3751",
		],
		.loopMatrix: [
			6: "3128e2e49df2eaf1", 17: "c1abb12d25ddb11c", 21: "24679ec89eee886a", 22: "20b220b3f6f7f1ef",
			45: "1ef5f23a431d9cdf", 48: "e2eb597c001a9589", 52: "32983d89c06b1fbd", 56: "ac7732138dc5d79a",
			58: "0fd32a18b21be26b", 59: "e606b3b580201a7d", 60: "d38e8c2cab03096b", 63: "6ec3d82f25d0cf13",
			69: "f0da2c5b82b5d382", 70: "eb66fdad9f54b14b", 85: "af8916f9538323e9", 94: "efe84bd9f21e77e6",
			103: "daa52d68bfc33214", 104: "cb18d1d3ed0601dc", 105: "da89cd3b342c51ae", 108: "71452407a9464b4e",
			109: "ea2a0fe8a8062b3c", 138: "79de69579d0851c2", 155: "602972b27e173c65", 162: "138992d60d48af5f",
			168: "0535480b541c40f5", 194: "6e20313b79a8d11a", 237: "07ea2a32e090c5be", 271: "44b593882979acd0",
			289: "5c6a24eff2e08fb9", 300: "28845aea543aa09c", 473: "505d05e42eb1b54b", 525: "189dbf304512ef1c",
			541: "a2ea22a16583be9d", 571: "475af55b8ea96047", 614: "6b14cbef94608212", 615: "055f014503654b66",
			618: "78deb4e6dc9864d4", 620: "3475e5c77df15b7b", 621: "60d1fc67c7864e54", 664: "04ce897e460d95a7",
			666: "e5377a3ef3004877", 667: "2e5c41a03b2e8dbe", 668: "aba033ca29fdf4c2", 669: "4d4df49744189c8a",
			676: "3a28b871e19796e8",
		],
		.seam: [
			26: "4da4e8de1066cfcc", 30: "575ff7e4fa7ac0e8", 69: "c8cb180708f988fa", 83: "8756144f959fe067",
			108: "0071e8d53c31e765", 187: "e1e2c40fb2798a42", 227: "7efc890a85d9deb6", 241: "21940bce354863d1",
			273: "16004ee2e13a5fa9", 347: "3b9c6f74d03cf8d4", 407: "7913754b34dcf6dd", 494: "833a2baa5503d518",
			517: "9f017e69730bd883", 562: "608a97a97c267e62", 564: "acfb8e0ab4e2b0bc", 699: "06e8989c44e6b197",
			701: "a9301e8bf012a06c", 709: "a388137e4ac3f696", 751: "a6084283ebd56215", 836: "7011d19b82413f58",
			850: "9a23a16a02737bd0", 858: "16d084026bd55dc9", 864: "c7d33af51ac01aaa", 883: "9895ac610b3b60f5",
			886: "7bcb795998fd2da0", 905: "0b66ff1a92ad522a", 929: "ad4c8cd4dcd989b2", 934: "37915ee303323c1b",
			947: "8d675f0d58672870", 967: "a69a9472a73ceb8f", 969: "b8f3e90c3223c8f9", 990: "83a9513b846c05f3",
			1_046: "bee9aab64628b158", 1_139: "9582d33104d0a2be", 1_154: "e2504d816a7556ce", 1_168: "0b74b80b323c2939",
			1_180: "aa91927b94ee3bcc", 1_301: "7e42fbec5c2d7313", 1_317: "9408cac0ac47bb90", 1_464: "a6affb6c5f231e18",
			1_471: "0c724771da256344", 1_475: "611f39585c7b98df", 1_678: "f9daffb97e97f544", 1_763: "3c93867ab4bbc4f9",
			1_798: "c1c3d670d5bf9657", 1_823: "cb07200459199d60",
		],
	]
}
