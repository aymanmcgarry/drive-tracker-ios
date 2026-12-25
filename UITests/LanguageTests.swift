import XCTest

/// Goes through the screens in each language, finds everything by its translated name, and lets Apple's check look for cut off texts.
final class LanguageTests: TranslatedCase {
    func testSpanish() throws { try use("es-419", "es_MX"); walk() }
    func testPortuguese() throws { try use("pt-BR", "pt_BR"); walk() }
    func testJapanese() throws { try use("ja", "ja_JP"); walk() }
    func testGerman() throws { try use("de", "de_DE"); walk() }
    func testFrench() throws { try use("fr", "fr_FR"); walk() }
    func testSpanishInSpain() throws { try use("es", "es_ES"); walk() }
    func testItalian() throws { try use("it", "it_IT"); walk() }
    func testKorean() throws { try use("ko", "ko_KR"); walk() }
    func testChinese() throws { try use("zh-Hant", "zh_TW"); walk() }
}
