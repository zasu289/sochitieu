import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: ExpenseStore
    @State private var currentMonth: Date = Date()
    @State private var selectedDate: Date = Date()
    @State private var showingAddSheet = false
    @State private var previewImage: UIImage? = nil

    private let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2 // Thứ 2 đầu tuần
        return cal
    }()

    private let weekDays = ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    monthlySummaryCard
                    calendarCard
                    dailyExpensesSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Sổ Chi Tiêu Ảnh")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingAddSheet = true
                    } label: {
                        Image(systemName: "camera.fill")
                            .font(.headline)
                            .foregroundColor(.emeraldPrimary)
                    }
                }
            }
            .sheet(isPresented: $showingAddSheet) {
                AddExpenseSheet(selectedDate: selectedDate)
            }
            .sheet(item: Binding(
                get: { previewImage.map { PreviewImageWrapper(image: $0) } },
                set: { previewImage = $0?.image }
            )) { wrapper in
                FullScreenImageView(image: wrapper.image)
            }
        }
    }

    private var monthlySummaryCard: some View {
        let monthItems = store.items(inMonthOf: currentMonth)
        let totalMonth = store.totalAmount(inMonthOf: currentMonth)

        return VStack(spacing: 12) {
            HStack {
                Button {
                    changeMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left.circle.fill")
                        .font(.title2)
                        .foregroundColor(.white.opacity(0.9))
                }

                Spacer()

                Text(monthTitle(for: currentMonth))
                    .font(.headline)
                    .foregroundColor(.white)

                Spacer()

                Button {
                    changeMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right.circle.fill")
                        .font(.title2)
                        .foregroundColor(.white.opacity(0.9))
                }
            }

            VStack(spacing: 4) {
                Text("Tổng chi tiêu tháng này")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.85))
                Text(ExpenseStore.formatVND(totalMonth))
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
            }

            HStack(spacing: 20) {
                Label("\(monthItems.count) món đồ", systemImage: "bag.fill")
                    .font(.caption.weight(.medium))
                    .foregroundColor(.white.opacity(0.95))

                let activeDays = Set(monthItems.map { $0.dateKey }).count
                Label("\(activeDays) ngày chi tiêu", systemImage: "calendar")
                    .font(.caption.weight(.medium))
                    .foregroundColor(.white.opacity(0.95))
            }
            .padding(.top, 2)
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: [Color.emeraldPrimary, Color.emeraldDark],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .cornerRadius(20)
        .shadow(color: Color.emeraldPrimary.opacity(0.25), radius: 8, x: 0, y: 4)
    }

    private var calendarCard: some View {
        let days = generateDaysInMonth(for: currentMonth)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

        return VStack(spacing: 10) {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(weekDays, id: \.self) { day in
                    Text(day)
                        .font(.caption2.bold())
                        .foregroundColor(day == "CN" ? .red : .secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(days.indices, id: \.self) { index in
                    if let date = days[index] {
                        dayCell(for: date)
                    } else {
                        Color.clear
                            .frame(height: 58)
                    }
                }
            }
        }
        .padding(12)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .cornerRadius(18)
    }

    private func dayCell(for date: Date) -> some View {
        let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
        let isToday = calendar.isDateInToday(date)
        let dayItems = store.items(for: date)
        let dayTotal = dayItems.reduce(0) { $0 + $1.amount }
        let dayNum = calendar.component(.day, from: date)
        let firstThumb = dayItems.first.flatMap { store.loadImage(named: $0.imageFileName) }

        return Button {
            selectedDate = date
        } label: {
            VStack(spacing: 2) {
                Text("\(dayNum)")
                    .font(.caption.weight(isSelected || isToday ? .bold : .medium))
                    .foregroundColor(isSelected ? .white : (isToday ? .emeraldPrimary : .primary))

                if let thumb = firstThumb {
                    Image(uiImage: thumb)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 22, height: 22)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                } else if !dayItems.isEmpty {
                    Image(systemName: "bag.fill")
                        .font(.system(size: 11))
                        .foregroundColor(isSelected ? .white : .emeraldPrimary)
                        .frame(height: 22)
                } else {
                    Spacer().frame(height: 22)
                }

                Text(dayTotal > 0 ? ExpenseStore.formatShortVND(dayTotal) : " ")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(isSelected ? .white : .emeraldDark)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(isSelected ? Color.emeraldPrimary : (dayTotal > 0 ? Color.emeraldPrimary.opacity(0.08) : Color.clear))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isToday && !isSelected ? Color.emeraldPrimary : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }

    private var dailyExpensesSection: some View {
        let dayItems = store.items(for: selectedDate)
        let dayTotal = store.totalAmount(for: selectedDate)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(fullDateTitle(for: selectedDate))
                        .font(.headline)
                    Text("Tổng ngày: \(ExpenseStore.formatVND(dayTotal))")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.emeraldDark)
                }

                Spacer()

                Button {
                    showingAddSheet = true
                } label: {
                    Label("Thêm món", systemImage: "plus.circle.fill")
                        .font(.subheadline.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.emeraldPrimary)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }
            }

            if dayItems.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 34))
                        .foregroundColor(.secondary)
                    Text("Chưa có món đồ nào trong ngày này")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Text("Bấm \"Thêm món\" để chụp ảnh và ghi giá tiền")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .cornerRadius(16)
            } else {
                ForEach(dayItems) { item in
                    HStack(spacing: 12) {
                        if let uiImage = store.loadImage(named: item.imageFileName) {
                            Button {
                                previewImage = uiImage
                            } label: {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 64, height: 64)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)
                        } else {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.emeraldPrimary.opacity(0.12))
                                .frame(width: 64, height: 64)
                                .overlay(
                                    Image(systemName: "bag.fill")
                                        .font(.title2)
                                        .foregroundColor(.emeraldPrimary)
                                )
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title)
                                .font(.body.weight(.semibold))
                                .lineLimit(2)
                            Text(ExpenseStore.formatVND(item.amount))
                                .font(.subheadline.bold())
                                .foregroundColor(.emeraldDark)
                        }

                        Spacer()

                        Button(role: .destructive) {
                            withAnimation {
                                store.deleteExpense(item)
                            }
                        } label: {
                            Image(systemName: "trash")
                                .foregroundColor(.red.opacity(0.8))
                                .padding(8)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(12)
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .cornerRadius(16)
                }
            }
        }
    }

    private func changeMonth(by value: Int) {
        if let newMonth = calendar.date(byAdding: .month, value: value, to: currentMonth) {
            currentMonth = newMonth
            selectedDate = newMonth
        }
    }

    private func monthTitle(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.dateFormat = "'Tháng' M, yyyy"
        return formatter.string(from: date).capitalized
    }

    private func fullDateTitle(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.dateFormat = "EEEE, dd/MM/yyyy"
        return formatter.string(from: date).capitalized
    }

    private func generateDaysInMonth(for month: Date) -> [Date?] {
        guard let monthInterval = calendar.dateInterval(of: .month, for: month),
              let firstWeekday = calendar.dateComponents([.weekday], from: monthInterval.start).weekday else {
            return []
        }

        let offset = (firstWeekday + 5) % 7
        var result: [Date?] = Array(repeating: nil, count: offset)

        let daysCount = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        for day in 0..<daysCount {
            if let date = calendar.date(byAdding: .day, value: day, to: monthInterval.start) {
                result.append(date)
            }
        }
        return result
    }
}

struct AddExpenseSheet: View {
    @EnvironmentObject var store: ExpenseStore
    @Environment(\.dismiss) private var dismiss

    let selectedDate: Date
    @State private var title: String = ""
    @State private var amountText: String = ""
    @State private var selectedImage: UIImage? = nil
    @State private var showPicker = false
    @State private var pickerSource: UIImagePickerController.SourceType = .camera

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Ảnh món đồ / Hóa đơn")) {
                    if let image = selectedImage {
                        VStack(spacing: 10) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .frame(maxHeight: 220)
                                .cornerRadius(12)
                                .frame(maxWidth: .infinity)

                            Button("Xóa ảnh", role: .destructive) {
                                selectedImage = nil
                            }
                            .font(.caption)
                        }
                    }

                    HStack(spacing: 12) {
                        Button {
                            pickerSource = .camera
                            showPicker = true
                        } label: {
                            Label("Chụp ảnh", systemImage: "camera.fill")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.emeraldPrimary)

                        Button {
                            pickerSource = .photoLibrary
                            showPicker = true
                        } label: {
                            Label("Thư viện", systemImage: "photo.fill")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.bordered)
                        .tint(.emeraldPrimary)
                    }
                }

                Section(header: Text("Thông tin chi tiêu")) {
                    TextField("Tên món đồ (VD: Cà phê, Áo thun...)", text: $title)
                    TextField("Giá tiền (VNĐ) — VD: 50000", text: $amountText)
                        .keyboardType(.numberPad)
                }
            }
            .navigationTitle("Thêm khoản chi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        let numericString = amountText.filter { $0.isNumber }
                        let value = Double(numericString) ?? 0
                        store.addExpense(date: selectedDate, title: title, amount: value, image: selectedImage)
                        dismiss()
                    }
                    .bold()
                    .disabled((Double(amountText.filter { $0.isNumber }) ?? 0) <= 0 && selectedImage == nil)
                }
            }
            .sheet(isPresented: $showPicker) {
                ImagePicker(sourceType: pickerSource, selectedImage: $selectedImage)
            }
        }
    }
}

struct PreviewImageWrapper: Identifiable {
    let id = UUID()
    let image: UIImage
}

struct FullScreenImageView: View {
    @Environment(\.dismiss) private var dismiss
    let image: UIImage

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Đóng") { dismiss() }
                        .foregroundColor(.white)
                }
            }
        }
    }
}

extension Color {
    static let emeraldPrimary = Color(red: 16 / 255, green: 185 / 255, blue: 129 / 255)
    static let emeraldDark = Color(red: 6 / 255, green: 95 / 255, blue: 70 / 255)
}
