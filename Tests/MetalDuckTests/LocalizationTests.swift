import Foundation
import Testing
@testable import MetalDuck

@Test func localizationTablesMatchForEnglishAndSimplifiedChinese() throws {
    let bundle = try #require(Bundle.safeModule)
    let enURL = try #require(bundle.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: "en"))
    let zhURL = try #require(bundle.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: "zh-Hans"))

    let en = try #require(NSDictionary(contentsOf: enURL) as? [String: String])
    let zh = try #require(NSDictionary(contentsOf: zhURL) as? [String: String])

    let missingInZh = Set(en.keys).subtracting(zh.keys).sorted()
    let missingInEn = Set(zh.keys).subtracting(en.keys).sorted()
    #expect(missingInZh.isEmpty, "Missing zh-Hans keys: \(missingInZh)")
    #expect(missingInEn.isEmpty, "Missing en keys: \(missingInEn)")
    #expect(!en.isEmpty)
    #expect(L10n.string("menu.edit", localization: "en") == "Edit")
    #expect(L10n.string("menu.edit", localization: "zh-Hans") == "编辑")
    #expect(L10n.string("profile.anime", localization: "zh-Hans") == "动漫")
    #expect(L10n.string("menu.edit") != "menu.edit")
    #expect(L10n.string("menu.window") != "menu.window")
}
