import XCTest
@testable import swiftchan

final class SeasonalEffectsTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago") ?? .gmt
        return calendar
    }()

    private func date(_ month: Int, _ day: Int, hour: Int = 12) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour)))
    }

    func testSeasonalEffectsAreOffUntilTheReaderTurnsThemOn() throws {
        XCTAssertFalse(SeasonalEffects.enabledByDefault)
        let name = "SeasonalEffectsTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertFalse(defaults.bool(forKey: SeasonalEffects.settingKey), "a fresh install has no stored value")
    }

    func testSnowNeedsTheSettingTheSeasonAndMotion() {
        XCTAssertTrue(SeasonalEffects.showsSnow(enabled: true, isChristmas: true, reduceMotion: false))
        XCTAssertFalse(SeasonalEffects.showsSnow(enabled: false, isChristmas: true, reduceMotion: false), "setting off")
        XCTAssertFalse(SeasonalEffects.showsSnow(enabled: true, isChristmas: false, reduceMotion: false), "out of season")
        XCTAssertFalse(SeasonalEffects.showsSnow(enabled: true, isChristmas: true, reduceMotion: true), "Reduce Motion")
    }

    func testChristmasRunsFromTheTwentyFourthThroughTheTwentySixth() throws {
        XCTAssertFalse(SeasonalEffects.isChristmas(on: try date(12, 23, hour: 23), calendar: calendar))
        XCTAssertTrue(SeasonalEffects.isChristmas(on: try date(12, 24, hour: 0), calendar: calendar))
        XCTAssertTrue(SeasonalEffects.isChristmas(on: try date(12, 25), calendar: calendar))
        XCTAssertTrue(SeasonalEffects.isChristmas(on: try date(12, 26, hour: 23), calendar: calendar))
        XCTAssertFalse(SeasonalEffects.isChristmas(on: try date(12, 27, hour: 0), calendar: calendar))
        XCTAssertFalse(SeasonalEffects.isChristmas(on: try date(11, 25), calendar: calendar))
    }

    func testFourchanBirthdayIsOctoberFirst() throws {
        XCTAssertTrue(SeasonalEffects.isFourchanBirthday(on: try date(10, 1), calendar: calendar))
        XCTAssertFalse(SeasonalEffects.isFourchanBirthday(on: try date(10, 2), calendar: calendar))
        XCTAssertFalse(SeasonalEffects.isFourchanBirthday(on: try date(1, 10), calendar: calendar))
    }
}
