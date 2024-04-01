import SwiftUI
import Combine
import Foundation
import Charts

struct ContentView: View {
    @CloudStorage("expectedIncomes") var expectedIncomes: [ExpectedLine] = []
    @CloudStorage("expectedExpenses") var expectedExpenses: [ExpectedLine] = []
    @CloudStorage("saveTarget") var saveTarget: Int = 0

    @State var showSettings = false

    var body: some View {
        VStack {
            ZStack {
                Text("Money groove").font(.largeTitle)
                HStack {
                    Spacer()
                    Button(action: {
                        withAnimation {
                            showSettings.toggle()
                        }
                    }) {
                        Image(systemName: "gear").padding()
                    }
                }
            }

            List {
                if showSettings {
                    Text("Income").font(.title)
                    ForEach($expectedIncomes) { expense in
                        HStack {
                            TextField("Name", text: expense.name)
                            TextField("Amount", text: expense.amountRaw).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                            TextField("Date", text: expense.dateRaw).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                        }
                    }
                    Button(action: {
                        expectedIncomes.append(ExpectedLine())
                    }) {
                        Text("Add line").foregroundColor(.blue)
                    }.padding(EdgeInsets(top: 5, leading: 0, bottom: 15, trailing: 0))
                    
                    Text("Expenses").font(.title)
                    ForEach($expectedExpenses) { expense in
                        HStack {
                            TextField("Name", text: expense.name)
                            TextField("Amount", text: expense.amountRaw).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                            TextField("Date", text: expense.dateRaw).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                        }
                    }
                    Button(action: {
                        expectedExpenses.append(ExpectedLine())
                    }) {
                        Text("Add line").foregroundColor(.blue)
                    }.padding(EdgeInsets(top: 5, leading: 0, bottom: 15, trailing: 0))
                    
                    HStack {
                        Text("Save target").font(.title)
                        TextField("money", value: $saveTarget, formatter: NumberFormatter()).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                    }
                }
                Spacer()

                let points = buildPoints()
                let dateById: [Int: Int] = points.reduce(into: [:]) { dict, p in
                    dict[p.id] = p.date
                }
                Chart {
                    ForEach(points) { p in
                        BarMark(
                            x: .value("id", p.id),
                            y: .value("benchmark", p.benchmark)
                        )
                        .foregroundStyle(by: .value("today", p.date == Date().day ? "today" : ""))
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
            
                let today = Date()
                let todaysDate = today.day

                ScrollViewReader { proxy in
                    ScrollView (.horizontal) {
                        HStack {
                            ForEach(points) { p in
                                Text("\(p.benchmark)")
                                .foregroundColor(p.date == todaysDate ? .green : .white)
                                .font(p.date == todaysDate ? .title : .title2)
                                .padding(EdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 10))
                                .id(p.date)
                            }
                            .scrollTargetLayout()
                        }
                    }
                    .onAppear() {
                        proxy.scrollTo(todaysDate, anchor: .center)
                    }
                }
            }
            .listStyle(.plain)
        }
    }

    func buildPoints() -> [ExpectedPoint] {
        return buildExpectedPoints(
            incomes: expectedIncomes,
            expenses: expectedExpenses,
            targetSavings: saveTarget
        )
    }
}

#Preview {
    ContentView(
        expectedIncomes: [
            ExpectedLine(name: "salary", amountRaw: "24000", dateRaw: "25"),
        ],
        expectedExpenses: [
            ExpectedLine(name: "rent", amountRaw: "4000", dateRaw: "30"),
            ExpectedLine(name: "electricity", amountRaw: "4000", dateRaw: "5"),
        ],
        saveTarget: 4000
    )
}
