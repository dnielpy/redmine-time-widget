import XCTest

final class StatsTests: XCTestCase {
    // Estados reales de un Redmine (los de Daniel).
    private let statuses: [IssueStatus] = [
        IssueStatus(id: 9, name: "NEW", isClosed: false),
        IssueStatus(id: 2, name: "IN PROGRESS", isClosed: false),
        IssueStatus(id: 26, name: "BLOCKED", isClosed: false),
        IssueStatus(id: 3, name: "DONE", isClosed: false),
        IssueStatus(id: 27, name: "RELEASE READY", isClosed: false),
        IssueStatus(id: 5, name: "CLOSED", isClosed: true),
        IssueStatus(id: 23, name: "CANCELED", isClosed: true),
        IssueStatus(id: 40, name: "To Do", isClosed: false),
    ]

    func testAutomaticMapping() {
        let mapping = StatusMapping.automatic(from: statuses)
        XCTAssertEqual(mapping.inProgress, [2])
        XCTAssertEqual(mapping.toDo, [9, 40])
        XCTAssertEqual(mapping.resolved, [3, 27, 5])
    }

    func testHoursSummary() {
        let entries = [
            TimeEntry(id: 1, hours: 2.5, spentOn: "2026-12-10"),
            TimeEntry(id: 2, hours: 1, spentOn: "2026-12-10"),
            TimeEntry(id: 3, hours: 6, spentOn: "2026-12-08"),
        ]
        let summary = StatsService.summarize(entries, today: "2026-12-10")
        XCTAssertEqual(summary.today, 3.5)
        XCTAssertEqual(summary.week, 9.5)
    }

    func testWeekStartsOnMonday() throws {
        var calendar = Calendar.mondayFirst
        calendar.timeZone = TimeZone(identifier: "America/Havana")!
        let thursday = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 9)))
        let period = StatsPeriod(now: thursday, calendar: calendar)
        XCTAssertEqual(period.weekStartString, "2026-12-07")
        XCTAssertEqual(period.todayString, "2026-12-10")

        let sunday = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 23)))
        XCTAssertEqual(StatsPeriod(now: sunday, calendar: calendar).weekStartString, "2026-12-07")
    }

    func testResolutionDateOnlyCountsMyTransitionsIntoResolved() throws {
        let json = """
        [
          {"id": 1, "user": {"id": 515, "name": "Yo"}, "created_on": "2026-12-08T10:00:00Z",
           "details": [{"property": "attr", "name": "status_id", "old_value": "9", "new_value": "2"}]},
          {"id": 2, "user": {"id": 515, "name": "Yo"}, "created_on": "2026-12-09T16:12:58Z",
           "details": [{"property": "attr", "name": "status_id", "old_value": "2", "new_value": "3"}]},
          {"id": 3, "user": {"id": 99, "name": "Lead"}, "created_on": "2026-12-10T09:00:00Z",
           "details": [{"property": "attr", "name": "status_id", "old_value": "3", "new_value": "5"}]}
        ]
        """
        let journals = try RedmineClient.decoder.decode([Journal].self, from: Data(json.utf8))
        let since = try XCTUnwrap(RedmineDate.parse("2026-12-07T00:00:00Z"))
        let date = StatsService.resolutionDate(journals: journals, me: 515, resolved: [3, 5, 27], since: since)
        XCTAssertEqual(date, RedmineDate.parse("2026-12-09T16:12:58Z"))

        // Otro usuario no cuenta.
        XCTAssertNil(StatsService.resolutionDate(journals: journals, me: 1, resolved: [3, 5, 27], since: since))
        // Antes del inicio de semana no cuenta.
        let later = try XCTUnwrap(RedmineDate.parse("2026-12-10T00:00:00Z"))
        XCTAssertNil(StatsService.resolutionDate(journals: journals, me: 515, resolved: [3, 5, 27], since: later))
    }

    func testDecodesTimeEntriesPage() throws {
        let json = """
        {"time_entries": [{"id": 7, "project": {"id": 1, "name": "P"}, "hours": 1.25, "spent_on": "2026-12-10",
          "user": {"id": 515, "name": "Yo"}, "activity": {"id": 9, "name": "Dev"}, "comments": "",
          "created_on": "2026-12-10T12:00:00Z", "updated_on": "2026-12-10T12:00:00Z"}],
         "total_count": 1, "offset": 0, "limit": 100}
        """
        let page = try RedmineClient.decoder.decode(TimeEntriesPage.self, from: Data(json.utf8))
        XCTAssertEqual(page.timeEntries.first?.hours, 1.25)
        XCTAssertEqual(page.totalCount, 1)
    }

    func testRequestEncodesFiltersAndKey() throws {
        let client = RedmineClient(credentials: RedmineCredentials(
            baseURL: try XCTUnwrap(URL(string: "https://redmine.example.com/sub")), apiKey: "abc"))
        let request = try client.makeRequest(path: "issues.json", query: ["updated_on": ">=2026-12-07", "assigned_to_id": "me"])
        XCTAssertEqual(request.url?.absoluteString,
                       "https://redmine.example.com/sub/issues.json?assigned_to_id=me&updated_on=%3E%3D2026-12-07")
        XCTAssertEqual(request.value(forHTTPHeaderField: "X-Redmine-API-Key"), "abc")
    }

    func testNormalizesBaseURL() {
        XCTAssertEqual(RedmineClient.normalizedBaseURL(from: " redmine.example.com/ ")?.absoluteString,
                       "https://redmine.example.com")
        XCTAssertNil(RedmineClient.normalizedBaseURL(from: "   "))
    }

    func testRingLevelThresholds() {
        let appearance = RingAppearance.standard
        XCTAssertEqual(appearance.level(forProgress: 0), .low)
        XCTAssertEqual(appearance.level(forProgress: 0.49), .low)
        XCTAssertEqual(appearance.level(forProgress: 0.5), .medium)
        XCTAssertEqual(appearance.level(forProgress: 0.79), .medium)
        XCTAssertEqual(appearance.level(forProgress: 0.8), .high)
        XCTAssertEqual(appearance.level(forProgress: 1.4), .high)
    }

    func testCustomThresholdsAndColors() {
        var appearance = RingAppearance.standard
        appearance.lowThreshold = 0.3
        appearance.highThreshold = 0.6
        XCTAssertEqual(appearance.level(forProgress: 0.35), .medium)
        XCTAssertEqual(appearance.level(forProgress: 0.6), .high)
        let blue = RGBAColor(red: 0, green: 0, blue: 1)
        appearance.setCustomColor(blue, for: .high)
        XCTAssertEqual(appearance.customColor(.high), blue)
        XCTAssertNil(appearance.customColor(.low))
    }

    func testAppearanceRoundTrip() throws {
        var appearance = RingAppearance.standard
        appearance.dailyGoal = 7.5
        appearance.mediumColor = RGBAColor(red: 0.2, green: 0.4, blue: 0.6)
        let data = try JSONEncoder().encode(appearance)
        XCTAssertEqual(try JSONDecoder().decode(RingAppearance.self, from: data), appearance)
    }
}
