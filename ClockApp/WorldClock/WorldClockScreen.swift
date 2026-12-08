import SwiftUI

struct WorldClockScreen: View {
    @State private var selectedCityIDs = WorldClockCityCatalog.defaultCityIDs
    @State private var isEditing = false
    @State private var isShowingAddCity = false

    private let storageKey = "worldClock.selectedCityIDs"

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                List {
                    ForEach(selectedCities) { city in
                        WorldClockCityRow(
                            city: city,
                            now: context.date,
                            canDelete: isEditing,
                            onDelete: { remove(city) }
                        )
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(Color.black)
            }
            .background(Color.black)
            .navigationTitle("World Clock")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(isEditing ? "Done" : "Edit") {
                        withAnimation { isEditing.toggle() }
                    }
                    .font(.system(size: 16, weight: .medium))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                    .disabled(selectedCityIDs.isEmpty)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isShowingAddCity = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 19, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(Color(uiColor: .tertiarySystemFill), in: Circle())
                    }
                    .accessibilityLabel("Add City")
                }
            }
            .toolbarColorScheme(.dark, for: .navigationBar)
            .preferredColorScheme(.dark)
            .sheet(isPresented: $isShowingAddCity) {
                WorldClockCityPicker(selectedCityIDs: selectedCityIDs) { city in
                    guard !selectedCityIDs.contains(city.id) else { return }
                    selectedCityIDs.append(city.id)
                    persistCities()
                    isShowingAddCity = false
                }
            }
            .onAppear(perform: loadCities)
        }
        .tint(.orange)
        .preferredColorScheme(.dark)
    }

    private var selectedCities: [WorldClockCity] {
        selectedCityIDs.compactMap(WorldClockCityCatalog.city(for:))
    }

    private func loadCities() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let savedIDs = try? JSONDecoder().decode([String].self, from: data) else { return }
        var seen = Set<String>()
        selectedCityIDs = savedIDs.filter { WorldClockCityCatalog.city(for: $0) != nil && seen.insert($0).inserted }
        if selectedCityIDs.isEmpty { selectedCityIDs = WorldClockCityCatalog.defaultCityIDs }
    }

    private func persistCities() {
        guard let data = try? JSONEncoder().encode(selectedCityIDs) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private func remove(_ city: WorldClockCity) {
        selectedCityIDs.removeAll { $0 == city.id }
        persistCities()
        if selectedCityIDs.isEmpty { isEditing = false }
    }
}

private struct WorldClockCityRow: View {
    let city: WorldClockCity
    let now: Date
    let canDelete: Bool
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            if canDelete {
                Button(action: onDelete) {
                    Image(systemName: "minus.circle.fill")
                        .font(.system(size: 21))
                        .foregroundStyle(.red)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Delete \(city.name)")
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(dayOffsetLabel)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(city.displayName)
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(formattedTime)
                .font(.system(size: 38, weight: .light, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }

    private var formattedTime: String {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.timeZone = city.timeZone
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: now)
    }

    private var dayOffsetLabel: String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = city.timeZone
        let cityStart = calendar.startOfDay(for: now)
        var localCalendar = Calendar(identifier: .gregorian)
        localCalendar.timeZone = .autoupdatingCurrent
        let localStart = localCalendar.startOfDay(for: now)
        let difference = calendar.dateComponents([.day], from: cityStart, to: calendar.startOfDay(for: localStart)).day ?? 0
        switch difference {
        case 1...: return difference == 1 ? String(localized: "Tomorrow") : String.localizedStringWithFormat(NSLocalizedString("+%d days", comment: "World clock day offset"), difference)
        case ..<0: return difference == -1 ? String(localized: "Yesterday") : String.localizedStringWithFormat(NSLocalizedString("%d days", comment: "World clock day offset"), abs(difference))
        default: return String(localized: "Today")
        }
    }
}

private struct WorldClockCityPicker: View {
    let selectedCityIDs: [String]
    let onSelect: (WorldClockCity) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    private var availableCities: [WorldClockCity] {
        WorldClockCityCatalog.all
            .filter { !selectedCityIDs.contains($0.id) }
            .filter { searchText.isEmpty || $0.displayName.localizedCaseInsensitiveContains(searchText) || $0.name.localizedCaseInsensitiveContains(searchText) }
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            List(availableCities) { city in
                Button {
                    onSelect(city)
                } label: {
                    HStack {
                        Text(city.displayName).foregroundStyle(.primary)
                        Spacer()
                        Text(city.timeZone.abbreviation() ?? city.timeZone.identifier)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .listStyle(.plain)
            .navigationTitle("Add City")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "Search")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(Color(uiColor: .tertiarySystemFill), in: Circle())
                    }
                    .accessibilityLabel("Close")
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

private struct WorldClockCity: Identifiable, Hashable {
    let id: String
    let name: String
    let timeZone: TimeZone

    var displayName: String { String(localized: String.LocalizationValue(name)) }

    init?(name: String, timeZoneID: String) {
        guard let zone = TimeZone(identifier: timeZoneID) else { return nil }
        self.id = name
        self.name = name
        self.timeZone = zone
    }
}

private enum WorldClockCityCatalog {
    static let all: [WorldClockCity] = [
        WorldClockCity(name: "Buenos Aires", timeZoneID: "America/Argentina/Buenos_Aires"),
        WorldClockCity(name: "Chicago", timeZoneID: "America/Chicago"),
        WorldClockCity(name: "Dubai", timeZoneID: "Asia/Dubai"),
        WorldClockCity(name: "Guatemala City", timeZoneID: "America/Guatemala"),
        WorldClockCity(name: "London", timeZoneID: "Europe/London"),
        WorldClockCity(name: "Los Angeles", timeZoneID: "America/Los_Angeles"),
        WorldClockCity(name: "Madrid", timeZoneID: "Europe/Madrid"),
        WorldClockCity(name: "Mexico City", timeZoneID: "America/Mexico_City"),
        WorldClockCity(name: "New York", timeZoneID: "America/New_York"),
        WorldClockCity(name: "Paris", timeZoneID: "Europe/Paris"),
        WorldClockCity(name: "San Francisco", timeZoneID: "America/Los_Angeles"),
        WorldClockCity(name: "San Salvador", timeZoneID: "America/El_Salvador"),
        WorldClockCity(name: "Sydney", timeZoneID: "Australia/Sydney"),
        WorldClockCity(name: "Tegucigalpa", timeZoneID: "America/Tegucigalpa"),
        WorldClockCity(name: "Tokyo", timeZoneID: "Asia/Tokyo"),
        WorldClockCity(name: "Toronto", timeZoneID: "America/Toronto")
    ].compactMap { $0 }

    static let defaultCityIDs = ["Tegucigalpa"]

    static func city(for id: String) -> WorldClockCity? {
        all.first { $0.id == id }
    }
}
