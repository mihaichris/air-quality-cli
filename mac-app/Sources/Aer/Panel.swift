import AerCore
import SwiftUI

struct Panel: View {
    @Bindable var store: Store
    @State var showsSettings = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if store.place == nil {
                Text("Aerul din jurul tău").font(.title3.weight(.semibold))
                Text("Alege locul și alergiile. Nu ai nevoie de cont.").foregroundStyle(.secondary)
                PlacePicker(store: store)
                Divider()
                AllergyPicker(store: store)
            } else if showsSettings {
                Settings(store: store)
            } else {
                Today(store: store)
            }
            if let problem = store.problem {
                Label(problem, systemImage: "exclamationmark.triangle")
                    .font(.callout).fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            footer
        }
        .padding(16)
        .frame(width: 320)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var footer: some View {
        HStack {
            if store.place != nil {
                Button(showsSettings ? "Gata" : "Setări") { showsSettings.toggle() }
            }
            Spacer()
            if store.isLoading { ProgressView().controlSize(.small) }
            Button("Închide aplicația") { NSApp.terminate(nil) }
        }
        .buttonStyle(.link)
    }
}

struct Today: View {
    let store: Store

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                if store.followsLocation { Image(systemName: "location.fill").font(.caption2) }
                Text(store.place?.name ?? "")
            }
            .foregroundStyle(.secondary)
            if let s = store.snapshot {
                HStack(spacing: 8) {
                    Circle().fill(Color(nsColor: s.level.color)).frame(width: 14, height: 14)
                    Text("\(Int(s.index.rounded())) · \(s.level.name)").font(.title2.weight(.semibold))
                }
                Text(trend(s)).foregroundStyle(.secondary)
            } else {
                Text(store.isLoading ? "Iau datele…" : "Încă nu am date").font(.title3)
            }
        }
        if let s = store.snapshot {
            // High pollen matters more to this person than the index.
            if s.pollenAlarm != nil {
                pollen(s)
                air(s)
            } else {
                air(s)
                pollen(s)
            }
        }
        VStack(alignment: .leading, spacing: 2) {
            Text("Estimare a unui model, nu un senzor de pe strada ta. Nu este sfat medical.")
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 4) {
                Link("Date: CAMS, prin Open-Meteo", destination: URL(string: "https://open-meteo.com/")!)
                if let at = store.fetchedAt {
                    Text("· \(at.formatted(.dateTime.day().month(.abbreviated).hour().minute().locale(ro)))")
                }
            }
        }
        .font(.caption).foregroundStyle(.secondary)
    }

    @ViewBuilder private func air(_ s: Snapshot) -> some View {
        if let main = s.main {
            Divider()
            section("Urmărește în aer acum") {
                Text("\(main.pollutant.longName): \(number(main.value)) µg/m³").fontWeight(.semibold)
                Text(s.readings.dropFirst().map { "\($0.pollutant.shortName) \(number($0.value))" }
                    .joined(separator: " · "))
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private func pollen(_ s: Snapshot) -> some View {
        Divider()
        section("Polenul tău") {
            if s.pollen.isEmpty {
                Text("Alege alergiile din Setări.").foregroundStyle(.secondary)
            }
            ForEach(s.pollen) { PollenRow(outlook: $0, timeZone: s.timeZone) }
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            content()
        }
    }

    private func trend(_ s: Snapshot) -> String {
        func hour(_ d: Date) -> String {
            var style = Date.FormatStyle(locale: ro, timeZone: s.timeZone)
            style = style.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)
            return d.formatted(style)
        }
        switch s.trend {
        case .worse(let index, let at): return "Se înrăutățește: \(Int(index.rounded())) la ora \(hour(at))"
        case .better(let index, let at): return "Se îmbunătățește: \(Int(index.rounded())) la ora \(hour(at))"
        case .steady: return "Rămâne cam la fel în orele următoare"
        }
    }

    private func number(_ x: Double) -> String {
        x.formatted(.number.precision(.fractionLength(0 ... 1)).locale(ro))
    }
}

let ro = Locale(identifier: "ro_RO")

struct PollenRow: View {
    let outlook: PollenOutlook
    let timeZone: TimeZone

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let today = outlook.today {
                HStack {
                    Text("\(outlook.pollen.name): \(today.level.name)").fontWeight(.semibold)
                    Spacer()
                    if today.level > .none {
                        Text("\(Int(today.mean.rounded())) grăunțe/m³").foregroundStyle(.secondary)
                    }
                }
            } else {
                Text("\(outlook.pollen.name): fără date pentru \(outlook.days.isEmpty ? "locul acesta" : "azi")")
                    .foregroundStyle(.secondary)
            }
            if outlook.days.contains(where: { $0.level > .none }) {
                HStack(spacing: 12) {
                    ForEach(outlook.days, id: \.date) { day in
                        HStack(spacing: 4) {
                            Circle().fill(Color(nsColor: day.level.color)).frame(width: 8, height: 8)
                            Text(label(day))
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(label(day)): \(day.level.name)")
                    }
                }
                .font(.caption)
            }
        }
    }

    private func label(_ day: PollenDay) -> String {
        if day == outlook.today { return "azi" }
        return day.date.formatted(Date.FormatStyle(locale: ro, timeZone: timeZone).weekday(.abbreviated))
    }
}

struct Settings: View {
    @Bindable var store: Store

    var body: some View {
        HStack {
            Text("Locul").font(.headline)
            Spacer()
            Text(store.place?.name ?? "").foregroundStyle(.secondary)
        }
        PlacePicker(store: store)
        Divider()
        AllergyPicker(store: store)
        Divider()
        Toggle("Alertă când polenul ales sau aerul e rău", isOn: Binding(
            get: { store.alerts }, set: { on in Task { await store.setAlerts(on) } }))
        Text("Cel mult una pe zi, după ora 7.").font(.caption).foregroundStyle(.secondary)
        Toggle("Pornește odată cu Mac-ul", isOn: Binding(
            get: { store.opensAtLogin }, set: { store.setOpensAtLogin($0) }))
    }
}

struct PlacePicker: View {
    let store: Store
    @State private var text = ""

    var body: some View {
        Button { store.useLocation() } label: {
            Label(store.isLocating ? "Caut locația…" : store.followsLocation ? "Folosesc locația ta" : "Folosește locația mea",
                  systemImage: "location")
        }
        .disabled(store.followsLocation)
        TextField("sau caută orașul", text: $text)
            .textFieldStyle(.roundedBorder)
            .task(id: text) {
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled else { return }
                await store.search(text)
            }
        if store.searchedNothing { Text("Nu am găsit orașul.").foregroundStyle(.secondary) }
        ForEach(store.results) { place in
            Button { text = ""; store.choose(place.rounded) } label: {
                VStack(alignment: .leading, spacing: 0) {
                    Text(place.name)
                    if let region = place.region { Text(region).font(.caption).foregroundStyle(.secondary) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

struct AllergyPicker: View {
    @Bindable var store: Store

    var body: some View {
        Text("Alergiile tale").font(.headline)
        LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)],
                  alignment: .leading, spacing: 6) {
            ForEach(Pollen.allCases) { p in
                Toggle(p.name, isOn: Binding(
                    get: { store.allergies.contains(p) },
                    set: { if $0 { store.allergies.insert(p) } else { store.allergies.remove(p) } }))
            }
        }
    }
}
