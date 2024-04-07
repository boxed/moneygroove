import SwiftUI
import Combine
import Foundation
import Charts
import WidgetKit
import UniformTypeIdentifiers


struct ContentView: View {
    @State var timer = Timer.publish(every: 60 * 5, on: .main, in: .common).autoconnect()
    @State var userConfig: UserConfig = UserConfig()
    @State var currentDay = Date().day
    @State var isImporting = false
    @State var isExporting = false

    var body: some View {
        VStack {
            Text("Money groove").font(.largeTitle)
            
            List {
                Spacer()

                let points = buildExpectedPoints(userConfig)
                let dateById: [Int: Int] = points.reduce(into: [:]) { dict, p in
                    dict[p.id] = p.date
                }
                Chart {
                    ForEach(points) { p in
                        BarMark(
                            x: .value("id", p.id),
                            y: .value("benchmark", p.benchmark)
                        )
                        .foregroundStyle(by: .value("today", p.date == currentDay ? "today" : ""))
                        .shadow(color: todayColor, radius: p.date == currentDay ? 2 : 0)
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: points.count / 3)) { x in
                        let index = Int(Float(points.count) / Float(x.count) * Float(x.index))
                        if let value = dateById[index] {
                            AxisValueLabel("\(value)")
                        }
                        else {
                            AxisValueLabel("")
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(values: .automatic(desiredCount: 0))
                }
                .chartLegend(.hidden)
                .chartForegroundStyleScale([
                    "today": todayColor,
                    "": secondaryColor
                ])
                                
                let id = points.filter { $0.date == currentDay }[0].id
                
                ScrollViewReader { proxy in
                    ScrollView (.horizontal) {
                        HStack {
                            ForEach(points) { p in
                                Text("\(p.benchmark)")
                                    .foregroundColor(p.date == currentDay ? todayColor : secondaryColor)
                                    .font(p.date == currentDay ? .title : .title2)
                                    .shadow(color: todayColor, radius: p.date == currentDay ? 2 : 0)
                                    .padding(EdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 10))
                                    .id(p.id)
                            }
                            .scrollTargetLayout()
                        }
                    }
                    .onAppear() {
                        proxy.scrollTo(id, anchor: .center)
                    }
                }
                
                Spacer()
                
                HStack {
                    Text("Save target").font(.title)
                    TextField("money", value: $userConfig.saveTarget, formatter: NumberFormatter())
                    .keyboardType(.numberPad)
                    .toolbar {
                        ToolbarItemGroup(placement: .keyboard) {
                            Spacer()
                            Button("Done") {
                                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                            }
                            .fontWeight(.bold)
                        }
                    }
                    .multilineTextAlignment(.trailing)
                }

                HStack {
                    Text("...this month").foregroundColor(.gray)
                    TextField("", text: $userConfig.saveTargetThisMonthRaw ?? "")
                    .keyboardType(.numberPad)
                    .toolbar {
                        ToolbarItemGroup(placement: .keyboard) {
                            Spacer()
                            Button("Done") {
                                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                            }
                            .fontWeight(.bold)
                        }
                    }
                    .multilineTextAlignment(.trailing)
                }.padding(EdgeInsets(top: 5, leading: 0, bottom: 15, trailing: 0))

                
                Text("Income").font(.title)
                ForEach($userConfig.expectedIncomes) { expense in
                    HStack {
                        TextField("Name", text: expense.name) {
                            UIApplication.shared.endEditing()
                        }
                        
                        TextField("Amount", text: expense.amountRaw)
                        .keyboardType(.numberPad)
                        .toolbar {
                            ToolbarItemGroup(placement: .keyboard) {
                                Spacer()
                                Button("Done") {
                                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                                }
                                .fontWeight(.bold)
                            }
                        }
                        .multilineTextAlignment(.trailing)
                        
                        TextField("Date", text: expense.dateRaw)
                        .keyboardType(.numberPad)
                        .toolbar {
                            ToolbarItemGroup(placement: .keyboard) {
                                Spacer()
                                Button("Done") {
                                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                                }
                                .fontWeight(.bold)
                            }
                        }
                        .multilineTextAlignment(.trailing)
                    }
                }
                Button(action: {
                    userConfig.expectedIncomes.append(ExpectedLine())
                }) {
                    Text("Add line").foregroundColor(secondaryColor)
                }.padding(EdgeInsets(top: 5, leading: 0, bottom: 15, trailing: 0))
                
                Text("Expenses").font(.title)
                ForEach($userConfig.expectedExpenses) { expense in
                    HStack {
                        TextField("Name", text: expense.name)
                        TextField("Amount", text: expense.amountRaw).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                        TextField("Date", text: expense.dateRaw).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                    }
                }
                Button(action: {
                    userConfig.expectedExpenses.append(ExpectedLine())
                }) {
                    Text("Add line").foregroundColor(secondaryColor)
                }.padding(EdgeInsets(top: 5, leading: 0, bottom: 15, trailing: 0))

                Spacer()

                    Button(action: {
                        isExporting = true
                        isImporting = false
                    }) {
                        Text("Export").foregroundColor(secondaryColor)
                    }
                    .padding(EdgeInsets(top: 5, leading: 0, bottom: 15, trailing: 0))
                    .fileExporter(
                        isPresented: $isExporting,
                        document: JSONFile(userConfig),
                        contentType: .json,
                        defaultFilename: "money-groove.json",
                        onCompletion: { result in
                            isExporting = false
                    })

                    Button(action: {
                        isExporting = false
                        isImporting = true
                    }) {
                        Text("Import").foregroundColor(secondaryColor)
                    }
                    .padding(EdgeInsets(top: 5, leading: 0, bottom: 15, trailing: 0))
                    .fileImporter(
                        isPresented: $isImporting,
                        allowedContentTypes: [.json],
                        onCompletion: { result in
                            do {
                                switch result {
                                case .success(let url):
                                    userConfig = try JSONDecoder().decode(UserConfig.self, from: Data(contentsOf: url))
                                case .failure(_): break
                                }
                            }
                            catch {
                                print("import error")
                            }
                            isImporting = false
                    })
                
            }
            .listStyle(.plain)
        }
        .scrollDismissesKeyboard(.interactively)
        .onAppear() {
            do {
                let s = NSUbiquitousKeyValueStore.default.string(forKey: "userConfig") ?? ""
                userConfig = try JSONDecoder().decode(UserConfig.self, from: s.data(using: .utf8)!)
                if let saveTargetThisMonthEndTimestamp = userConfig.saveTargetThisMonthEndTimestamp {
                    if Date().timeIntervalSince1970 > saveTargetThisMonthEndTimestamp {
                        userConfig.saveTargetThisMonthRaw = ""
                        userConfig.saveTargetThisMonthEndTimestamp = nil
                    }
                }
            }
            catch {
                NSLog("error loading")
            }
        }
        .onChange(of: userConfig, initial: false) { old, new in
            do {
                if old != new {
                    let data = try JSONEncoder().encode(new)
                    let s = String(data: data, encoding: .utf8)!
                    NSUbiquitousKeyValueStore.default.set(s, forKey: "userConfig")
                    userDefaults.set(s, forKey: "userConfig")
                    
                    if let _ = new.saveTargetThisMonth {
                        if new.saveTargetThisMonthEndTimestamp == nil {
                            let validIncomes = new.expectedIncomes.filter() { $0.isValid }
                            
                            let startOfFinancialMonth = calculateStartOfFinancialMonth(validIncomes: validIncomes)
                            userConfig.saveTargetThisMonthEndTimestamp = Date().nextDay(startOfFinancialMonth).timeIntervalSince1970
                        }
                    }
                    
                    WidgetCenter.shared.reloadAllTimelines()
                }
            }
            catch {
                NSLog("error storing")
            }
        }
        .onReceive(timer) { _ in
            currentDay = Date().day
        }
    }
    
    var test: some View {
        HStack {
            Text("")
            Button(action: {
                isImporting = true
            }) {
                Text("Import").foregroundColor(secondaryColor)
            }
            .padding(EdgeInsets(top: 5, leading: 0, bottom: 15, trailing: 0))
            .fileImporter(
                isPresented: $isImporting,
                allowedContentTypes: [.json],
                onCompletion: { result in
                    do {
                        switch result {
                        case .success(let url):
                            userConfig = try JSONDecoder().decode(UserConfig.self, from: Data(contentsOf: url))
                        case .failure(_): break
                        }
                    }
                    catch {
                        print("import error")
                    }
                    isImporting = false
            })
        }
    }
}

struct JSONFile: FileDocument {
    // tell the system we support only plain text
    static var readableContentTypes: [UTType] = [.json]
    static var writableContentTypes: [UTType] = [.json]

    // by default our document is empty
    var userConfig: UserConfig

    // a simple initializer that creates new, empty documents
    init(_ u: UserConfig) {
        userConfig = u
    }

    // this initializer loads data that has been saved previously
    init(configuration: ReadConfiguration) throws {
        if let data = configuration.file.regularFileContents {
            userConfig = try JSONDecoder().decode(UserConfig.self, from: data)
        }
        else {
            userConfig = UserConfig()
        }
    }

    // this will be called when the system wants to write our data to disk
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        return FileWrapper(regularFileWithContents: try JSONEncoder().encode(userConfig))
    }
}

func ??<T>(lhs: Binding<Optional<T>>, rhs: T) -> Binding<T> {
    Binding(
        get: { lhs.wrappedValue ?? rhs },
        set: { lhs.wrappedValue = $0 }
    )
}

#Preview {
    ContentView(
        userConfig: UserConfig(
            expectedIncomes: [
                ExpectedLine(name: "salary", amountRaw: "24000", dateRaw: "25"),
            ],
            expectedExpenses: [
                ExpectedLine(name: "rent", amountRaw: "4000", dateRaw: "30"),
                ExpectedLine(name: "electricity", amountRaw: "4000", dateRaw: "5"),
            ],
            saveTarget: 4000,
            saveTargetThisMonthRaw: "1000"
        )
    )
}
