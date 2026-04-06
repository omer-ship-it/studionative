import SwiftUI
import PassKit

struct AddressSheet: View {
    @Binding var addresses: [Address]
    var onAddNewAddress: () -> Void
    var onAddressSelected: (Address?) -> Void
    var presentDeliveryAddressSheet: () -> Void
    @Environment(\.presentationMode) var presentationMode

    var sortedAddresses: [Address] {
        addresses.sorted { $0.isDefault && !$1.isDefault }
    }

    var body: some View {
        VStack {
            RoundedRectangle(cornerRadius: 5)
                .frame(width: 45, height: 4.5)
                .foregroundColor(.gray)
                .padding()

            List {
                ForEach(sortedAddresses.indices, id: \.self) { index in
                    let address = sortedAddresses[index]
                    HStack {
                        Button(action: {
                            onAddressSelected(address)
                            presentationMode.wrappedValue.dismiss()
                        }) {
                            HStack {
                                Image(systemName: "location")
                                    .padding(.trailing, 8)
                                    .foregroundColor(
                                        index == 0
                                        ? getColor(forKey: "textColor", defaultColor: .black)
                                        : .gray
                                    )
                                VStack(alignment: .leading, spacing: 5) {
                                    Text("\(address.street), \(address.building)")
                                        .foregroundColor(
                                            index == 0
                                            ? getColor(forKey: "textColor", defaultColor: .black)
                                            : .gray
                                        )
                                    Text("\(address.postcode)")
                                        .foregroundColor(
                                            index == 0
                                            ? getColor(forKey: "textColor", defaultColor: .black)
                                            : .gray
                                        )
                                }
                                Spacer()
                            }
                        }
                        .appFont(size: 16, weight: .regular)
                        .buttonStyle(PlainButtonStyle())

                        Image(systemName: "trash")
                            .foregroundColor(getColor(forKey: "textColor", defaultColor: .black))
                            .padding(.leading)
                            .onTapGesture {
                                deleteAddress(address)
                            }
                    }
                    .frame(height: 50)
                    .listRowSeparator(.hidden)
                }

                Button(action: {
                    presentDeliveryAddressSheet()
                    presentationMode.wrappedValue.dismiss()
                }) {
                    HStack {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .regular))
                            .padding(.trailing, 8)
                        Text("Add New Address ")
                          
                        Spacer()
                    }
                    .appFont(size: 16, weight: .regular)
                    .frame(height: 50)
                    .foregroundColor(getColor(forKey: "buttonColor", defaultColor: .blue))
                }
                .listRowSeparator(.hidden)
            }
            .listStyle(PlainListStyle())
        }
    }

    private func deleteAddress(_ address: Address) {
        DispatchQueue.main.async {
            addresses.removeAll { $0.id == address.id }
            // If deleting the default address, pick a new default if available
            if address.isDefault && !addresses.isEmpty {
                addresses[0].isDefault = true
                onAddressSelected(addresses[0])
            } else if address.isDefault {
                // If no addresses remain, pass nil
                onAddressSelected(nil)
            }
        }

        guard let addressId = address.addressId,
              let url = URL(string: "https://minitel.co.uk/https/request?command=deleteAddress&id=\(addressId)") else {
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        URLSession.shared.dataTask(with: request).resume()
    }
}

struct CardSheet: View {
    @Binding var cards: [Payment]
    var onAddNewCard: () -> Void
    var onCardSelected: ((Payment) -> Void)?
    @Environment(\.presentationMode) var presentationMode
    @ObservedObject var viewModel: CheckoutViewModel

    private let applePayPayment = Payment(
        id: "applePay",
        brand: "Apple Pay",
        last4: "",
        isDefault: false
    )

    var body: some View {
        VStack(spacing: 15) {
            RoundedRectangle(cornerRadius: 5)
                .frame(width: 45, height: 4.5)
                .foregroundColor(.gray)
                .padding(.top, 10)

            ScrollView {
                VStack(spacing: 0) {
                    // MARK: - Apple Pay row
                    Button(action: selectApplePay) {
                        paymentRow(
                            for: applePayPayment,
                            isApplePay: true
                        )
                    }
                    .frame(height: 50)
                    .padding(.horizontal, 15)

                    // MARK: - Existing Cards
                    ForEach(cards, id: \.id) { card in
                        HStack {
                            Button(action: { selectCard(card) }) {
                                paymentRow(for: card, isApplePay: false)
                            }
                            .frame(height: 50)
                            .padding(.horizontal, 15)

                            Image(systemName: "trash")
                                .foregroundColor(getColor(forKey: "textColor", defaultColor: .black))
                                .padding(.trailing, 15)
                                .onTapGesture {
                                    deletePayment(card)
                                }
                        }
                        .padding(.vertical, 5)
                    }

                    // MARK: - Add New Card
                    Button(action: addNewCard) {
                        addNewCardRow
                    }
                    .frame(height: 50)
                    .padding(.horizontal, 15)
                }
            }
        }
        .navigationBarTitle("Payment Methods", displayMode: .inline)
    }

    // MARK: - Payment Row
    private func paymentRow(for payment: Payment, isApplePay: Bool) -> some View {
        HStack {
            Image(systemName: isApplePay ? "applelogo" : "creditcard.fill")
                .font(.system(size: 18))
                .frame(width: 24, height: 24)
                .padding(.trailing, 4)
            if isApplePay {
                Text("Apple Pay ")
            } else {
                Text("\(payment.brand) ending in \(payment.last4) ")
            }
            Spacer()
        }
        .appFont(size: 16, weight: .regular)
        .foregroundColor(getColor(forKey: "textColor", defaultColor: .black))
        .frame(height: 60)
    }

    private var addNewCardRow: some View {
        HStack {
            Image(systemName: "plus")
                .fontWeight(.regular)
                .padding(.trailing, 3)
            Text("Add New Card ")
            Spacer()
        }
        .appFont(size: 16, weight: .regular)
        .frame(height: 60)
        .foregroundColor(getColor(forKey: "buttonColor", defaultColor: .blue))
    }

    // MARK: - User Actions
    private func selectApplePay() {
        updateDefaultCredit(creditId: "0")
        viewModel.selectedPaymentMethod = applePayPayment
        onCardSelected?(applePayPayment)
        presentationMode.wrappedValue.dismiss()
    }

    private func selectCard(_ card: Payment) {
        updateDefaultCredit(creditId: card.id)
        viewModel.selectedPaymentMethod = card
        onCardSelected?(card)
        presentationMode.wrappedValue.dismiss()
    }

    private func addNewCard() {
        onAddNewCard()
        presentationMode.wrappedValue.dismiss()
    }

    private func deletePayment(_ payment: Payment) {
        cards.removeAll { $0.id == payment.id }
        saveCards()

        guard let url = URL(string: "https://minitel.co.uk/https/request?command=deleteCard&id=\(payment.id)") else {
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        URLSession.shared.dataTask(with: request).resume()
    }

    private func updateDefaultCredit(creditId: String) {
        guard let customerId = UserDefaults.standard.string(forKey: "cid"),
              let url = URL(string: "https://minitel.co.uk/https/request?command=updateDefaultCredit&customerId=\(customerId)&creditid=\(creditId)") else {
            return
        }
        URLSession.shared.dataTask(with: url).resume()
    }

    private func saveCards() {
        if let encoded = try? JSONEncoder().encode(cards) {
            UserDefaults.standard.set(encoded, forKey: "SavedCards")
        }
    }
}

struct NameEmailSheet: View {
    @Binding var tempName: String
    @Binding var tempEmail: String
    @Binding var tempComment: String
    @Binding var tempPhone: String

    var onSaveAndPlaceOrder: () -> Void

    @Environment(\.presentationMode) private var presentationMode

    @FocusState private var focusedField: Field?

    @State private var showNameError = false
    @State private var showEmailError = false
    @State private var showPhoneError = false

    var body: some View {
        VStack(spacing: 20) {
            Text("Please enter your details")
                .appFont(size: 20, weight: .bold)
                .padding(.top, 20)

            InputView(
                label: "Name (required)",
                text: $tempName,
                focused: $focusedField,
                equals: .name,
                showError: $showNameError
            )
            .padding(.horizontal, 15)

            InputView(
                label: "Phone (required)",
                text: $tempPhone,
                focused: $focusedField,
                equals: .phone,
                showError: $showPhoneError
            )
            .keyboardType(.phonePad)
            .padding(.horizontal, 15)

            InputView(
                label: "Email",
                text: $tempEmail,
                focused: $focusedField,
                equals: .email,
                showError: $showEmailError
            )
            .keyboardType(.emailAddress)
            .autocapitalization(.none)
            .disableAutocorrection(true)
            .padding(.horizontal, 15)

            InputView(
                label: "Comment (e.g table 14)",
                text: $tempComment,
                focused: $focusedField,
                equals: .comment
            )
            .padding(.horizontal, 15)

            Spacer()
        }
        .padding(.horizontal, 15)
        .safeAreaInset(edge: .bottom) {
            Button(action: validateFields) {
                Text("Update")
                    .appFont(size: 16, weight: .bold)
                    .frame(maxWidth: .infinity)
            }
            .frame(height: 60)
            .background(getBrandColor())
            .foregroundColor(.white)
            .cornerRadius(8)
            .padding(.horizontal, 15)
        }
    }

    private func validateFields() {
        
        showNameError = tempName.isEmpty

        showPhoneError = tempPhone.isEmpty || !isValidPhoneNumber(tempPhone)
        
        showEmailError = tempEmail.isEmpty

        if !showNameError && !showPhoneError && !showEmailError {
            onSaveAndPlaceOrder()
            presentationMode.wrappedValue.dismiss()
        }
    }

    private func isValidEmail(_ email: String) -> Bool {
        let emailRegex = "[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}"
        return NSPredicate(format: "SELF MATCHES %@", emailRegex).evaluate(with: email)
    }
    
    func isValidPhoneNumber(_ phone: String) -> Bool {
        let phoneRegex = "^[0-9+]{6,15}$"
        let predicate = NSPredicate(format: "SELF MATCHES %@", phoneRegex)
        return predicate.evaluate(with: phone)
    }
}

import SwiftUI

struct TimeSheetView: View {
    @Binding var isScheduleLaterSelected: Bool
    @Binding var selectedDate: Date
    @Binding var selectedTime: Date
    @Binding var selectedHeight: CGFloat
    @Binding var isDawnDelivery: Bool
    @Binding var isDeliverySelected: Bool
    @State private var showTimePicker = false
    @State private var selectedLanguage = UserDefaults.standard.string(forKey: "selectedLanguage") ?? "EN"
    @Environment(\.colorScheme) var colorScheme

    private let timeInterval: TimeInterval = 15 * 60
    private func saveScheduledText() {
           let formatted = formatDateTime(selectedDate, time: selectedTime)
           UserDefaults.standard.set(formatted, forKey: "scheduledDateTime")
           UserDefaults.standard.set(Date().timeIntervalSince1970 + 3600, forKey: "scheduleExpirationTimestamp")
       }
    private var openingHours: [OpeningHours] {
        let storedHours = UserDefaults.standard.string(forKey: "hours") ?? ""
        let dayStrings = storedHours
            .split(separator: "|", omittingEmptySubsequences: false)
            .map(String.init)
        return dayStrings.map { hoursString in
            if hoursString.isEmpty {
                return OpeningHours(open: "00:00", close: "00:00")
            }
            let parts = hoursString.split(separator: "-").map(String.init)
            let openPart = parts.first ?? "00:00"
            var closePart = parts.count >= 2 ? parts[1] : "00:00"
            if closePart == "0" { closePart = "00:00" }
            return OpeningHours(open: openPart, close: closePart)
        }
    }

    var body: some View {
        VStack {
            if !isDawnDelivery {
                List {
                    Button(action: selectAsSoonAsPossible) {
                        rowContent(
                            iconName: "clock",
                            text: "As soon as possible",
                            isSelected: !isScheduleLaterSelected
                        )
                    }
                    .listRowBackground(Color.clear)

                    Button(action: scheduleForLater) {
                        rowContent(
                            iconName: "calendar",
                            text: scheduleLaterText,
                            isSelected: isScheduleLaterSelected
                        )
                    }
                    .listRowBackground(Color.clear)
                }
                .listStyle(PlainListStyle())
                .padding(.top, 30)
                .onAppear {
                    UITableView.appearance().backgroundColor = UIColor.clear
                }
            }
            if isScheduleLaterSelected || isDawnDelivery {
                VStack(spacing: 10) {
                    if isDawnDelivery {
                        Text("Select a day")
                            .appFont(size: 20, weight: .bold)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 30)
                            .padding(.bottom, 20)
                            .foregroundColor(getColor(forKey: "textColor", defaultColor: .blue))
                    }
                    
                    HStack {
                        DatePickerScrollView(
                            selectedDate: $selectedDate,
                            selectedTime: $selectedTime,
                            openingHours: openingHours,
                            isDawnDelivery: isDawnDelivery
                        )
                        .frame(width: 150)
                        
                        
                        if !isDawnDelivery || !isDeliverySelected {
                            Spacer()
                            TimePicker(
                                selectedDate: $selectedDate,
                                selectedTime: $selectedTime,
                                openingHours: openingHours,
                                timeInterval: timeInterval,
                                onTimeChange: saveScheduledText
                            )
                            .frame(width: 150)
                        }
                    }
                    .frame(width: 340)
                    .transition(.opacity)
                }
            }
        }
        .animation(.easeInOut(duration: 0.5), value: showTimePicker)
        
    }

    private var scheduleLaterText: String {
        isScheduleLaterSelected
            ? "\(formatDateTime(selectedDate, time: selectedTime)) "
            : "Schedule for later"
    }

    private func selectAsSoonAsPossible() {
        isScheduleLaterSelected = false
        togglePicker(show: false)
        UserDefaults.standard.set(0, forKey: "scheduleExpirationTimestamp")
    }

    private func scheduleForLater() {
        if isDawnDelivery {
            selectedTime = Calendar.current.date(bySettingHour: 6, minute: 0, second: 0, of: selectedDate) ?? Date()
        }
        isScheduleLaterSelected = true
        togglePicker(show: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            let formatted = formatDateTime(selectedDate, time: selectedTime)
            UserDefaults.standard.set(formatted, forKey: "scheduledDateTime")
            let expirationTimestamp = Date().timeIntervalSince1970
            UserDefaults.standard.set(expirationTimestamp, forKey: "scheduleExpirationTimestamp")
        }
    }

    private func togglePicker(show: Bool) {
        withAnimation {
            selectedHeight = show ? 400 : 200
            showTimePicker = show
        }
    }

    private func rowContent(iconName: String, text: String, isSelected: Bool) -> some View {
        let textColor = getColor(forKey: "textColor", defaultColor: .blue)
        let fontWeight: Font.Weight = isSelected ? .bold : .regular
        
        return HStack {
            Image(systemName: iconName)
                .foregroundColor(textColor)
            Text(text)
                .foregroundColor(textColor)
                .appFont(size: 16, weight: fontWeight)
            Spacer()
        }
        .padding(.vertical)
    }
}

private func formatDateTime(_ date: Date, time: Date) -> String {
    let timeFormatter = DateFormatter()
    timeFormatter.dateFormat = "HH:mm"
    let timePart = timeFormatter.string(from: time)
    let calendar = Calendar.current
    if calendar.isDateInToday(date) {
        return "Today \(timePart)"
    } else if calendar.isDateInTomorrow(date) {
        return "Tomorrow \(timePart)"
    } else {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "E dd/MM"
        let datePart = dateFormatter.string(from: date)
        return "\(datePart) \(timePart)"
    }
}

// MARK: - DatePickerScrollView
struct DatePickerScrollView: View {
    @Binding var selectedDate: Date
    @Binding var selectedTime: Date
    let openingHours: [OpeningHours]
    let isDawnDelivery: Bool

    var body: some View {
        let textColor = getColor(forKey: "textColor", defaultColor: .blue)
        ScrollView(.vertical, showsIndicators: false) {
            VStack {
                ForEach(validDays, id: \.self) { day in
                    let isSelected = isSelectedDate(day)
                    Button(action: {
                        selectedDate = day
                        if let firstSlot = timeSlotsForDay(day).first {
                            selectedTime = firstSlot
                            saveScheduledText()
                        }
                    }) {
                        Text(formatDateLabel(day, isDawnDelivery: isDawnDelivery))
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundColor(textColor)
                            .appFont(size: 16, weight: isSelected ? .bold : .regular)
                            .padding(.vertical, 8)
                    }
                }
            }
        }
        .onAppear {
            if !validDays.contains(where: { Calendar.current.isDate($0, inSameDayAs: selectedDate) }) {
                if let firstOpenDay = validDays.first {
                    selectedDate = firstOpenDay
                    if let firstSlot = timeSlotsForDay(firstOpenDay).first {
                        selectedTime = firstSlot
                    }
                }
            }
        }
    }

    private func saveScheduledText() {
        let formatted = formatDateTime(selectedDate, time: selectedTime)
        UserDefaults.standard.set(formatted, forKey: "scheduledDateTime")
        UserDefaults.standard.set(Date().timeIntervalSince1970 + 3600, forKey: "scheduleExpirationTimestamp")
    }
    
    private var validDays: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var results: [Date] = []

        for offset in 0..<7 {
            guard let testDay = calendar.date(byAdding: .day, value: offset, to: today) else { continue }

            // Skip today if dawn delivery is enabled
            if isDawnDelivery && calendar.isDate(testDay, inSameDayAs: today) {
                continue
            }

            if !timeSlotsForDay(testDay).isEmpty {
                results.append(testDay)
            }
        }
        return results
    }
    
    

    
    private func timeSlotsForDay(_ day: Date) -> [Date] {
        let calendar = Calendar.current
        let rawWeekday = calendar.component(.weekday, from: day)
        let weekday = (rawWeekday + 5) % 7
        guard weekday >= 0, weekday < openingHours.count else { return [] }
        let oh = openingHours[weekday]
        if oh.isClosed { return [] }
        
        var openDate = dateFrom(hourString: oh.open, for: day)
        var closeDate = dateFrom(hourString: oh.close, for: day)
        
        if openDate >= closeDate { return [] }
        
        var allSlots = computeSlotsBetween(start: openDate, end: closeDate, interval: 15)
        // If day is today, filter out times in the past
        if calendar.isDateInToday(day) {
            // Force “now + 1 hour”
            let cutoff = Date().addingTimeInterval(3600)
            allSlots = allSlots.filter { $0 >= cutoff }
        }
        return allSlots
    }

    private func computeSlotsBetween(start: Date, end: Date, interval: Int) -> [Date] {
        var result: [Date] = []
        var cursor = start
        while cursor <= end {
            result.append(cursor)
            guard let next = Calendar.current.date(byAdding: .minute, value: interval, to: cursor) else { break }
            cursor = next
        }
        return result
    }

    private func dateFrom(hourString: String, for day: Date) -> Date {
        let parts = hourString.split(separator: ":").compactMap { Int($0) }
        let hour = parts.first ?? 0
        let minute = parts.count > 1 ? parts[1] : 0
        return Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    private func formatDateLabel(_ day: Date, isDawnDelivery: Bool) -> String {
        let cal = Calendar.current
        let baseLabel: String

        if cal.isDateInToday(day) {
            baseLabel = "Today"
        } else if cal.isDateInTomorrow(day) {
            baseLabel = "Tomorrow"
        } else {
            let df = DateFormatter()
            df.dateFormat = "E dd/MM"
            baseLabel = df.string(from: day)
        }

        return isDawnDelivery ? "\(baseLabel)" : baseLabel
    }

    private func isSelectedDate(_ day: Date) -> Bool {
        Calendar.current.isDate(day, inSameDayAs: selectedDate)
    }
}

// MARK: - TimePicker
struct TimePicker: View {
    @Binding var selectedDate: Date
    @Binding var selectedTime: Date
    let openingHours: [OpeningHours]
    let timeInterval: TimeInterval
    var onTimeChange: (() -> Void)? = nil

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack {
                ForEach(generateTimeSlots(), id: \.self) { slot in
                    let isSelected = isSelectedTime(slot)
                    let isDisabledSlot = isDisabled(slot)
                    let textColor = getColor(forKey: "textColor", defaultColor: .blue)

                    Button(action: {
                        if !isDisabledSlot {
                            selectedTime = slot
                            onTimeChange?()
                        }
                    }) {
                        Text(formatTime(slot))
                            .foregroundColor(isDisabledSlot ? .gray : textColor)
                            .appFont(size: 16, weight: isSelected ? .bold : .regular)
                            .padding(.vertical, 8)
                    }
                    .disabled(isDisabledSlot)
                }
            }
        }
        .onAppear {
            let slots = generateTimeSlots()
            if !slots.contains(where: {
                Calendar.current.isDate($0, equalTo: selectedTime, toGranularity: .minute)
            }), let first = slots.first {
                selectedTime = first
            }
        }
    }
    
    func clampToBusinessHours(_ date: Date, day: Date) -> Date {
        let earliestAllowed = dateFrom("08:00", for: day)
        let latestAllowed   = dateFrom("21:00", for: day)
        // Return whichever is in the 08:00–21:00 range
        return max(min(date, latestAllowed), earliestAllowed)
    }


    private func generateTimeSlots() -> [Date] {
        let cal = Calendar.current
        let day = selectedDate
        let rawWeekday = cal.component(.weekday, from: day)
        let weekday = (rawWeekday + 5) % 7
        guard weekday >= 0, weekday < openingHours.count else { return [] }
        
        let oh = openingHours[weekday]
        if oh.isClosed { return [] }
        
        var openDate = dateFrom(oh.open, for: day)
        var closeDate = dateFrom(oh.close, for: day)
        
        openDate  = clampToBusinessHours(openDate, day: day)
        closeDate = clampToBusinessHours(closeDate, day: day)
        if openDate >= closeDate { return [] }
        
        var slots = computeSlotsBetween(
            start: openDate,
            end: closeDate,
            interval: Int(timeInterval / 60)
        )
        // Filter out any times < now+30 if it's today
        if cal.isDateInToday(day) {
            let bufferMinutes = UserDefaults.standard.integer(forKey: "timeBuffer")
              let cutoff = Date().addingTimeInterval(1*60*60 + TimeInterval(bufferMinutes * 60))
              slots = slots.filter { $0 >= cutoff }
        }
        return slots
    }

    private func computeSlotsBetween(start: Date, end: Date, interval: Int) -> [Date] {
        var output: [Date] = []
        var cursor = start
        while cursor <= end {
            output.append(cursor)
            guard let next = Calendar.current.date(byAdding: .minute, value: interval, to: cursor) else { break }
            cursor = next
        }
        return output
    }

    private func dateFrom(_ hourString: String, for day: Date) -> Date {
        let parts = hourString.split(separator: ":").compactMap { Int($0) }
        let hour = parts.first ?? 0
        let minute = parts.count > 1 ? parts[1] : 0
        return Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    private func formatTime(_ time: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = "HH:mm"
        return df.string(from: time)
    }

    private func isSelectedTime(_ slot: Date) -> Bool {
        Calendar.current.isDate(slot, equalTo: selectedTime, toGranularity: .minute)
    }
    
    private func isDisabled(_ slot: Date) -> Bool {
        // Compare against today's recommended "now + 30 + optional buffer"
        let cal = Calendar.current
        if cal.isDateInToday(selectedDate) {
            let bufferMinutes = UserDefaults.standard.integer(forKey: "timeBuffer")
            let disableCutoff = Date().addingTimeInterval(TimeInterval((30 + bufferMinutes) * 60))
            return slot < disableCutoff
        }
        return false
    }
}

struct VoucherView: View {
    @State private var voucher = ""
    @State private var isRedeeming = false
    @State private var alertMessage = ""
    @State private var activeAlert: ActiveAlert?
    
    var applyDiscount: (Double, Bool) -> Void
    
    @FocusState private var focusedField: Field?
    @Environment(\.presentationMode) private var presentationMode
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedLanguage = UserDefaults.standard.string(forKey: "selectedLanguage") ?? "EN"
    
    enum ActiveAlert: Identifiable {
        case success, failure
        var id: Self { self }
    }
    
    var body: some View {
        NavigationView {
            VStack {
                InputView(
                    label: "Voucher",
                    text: $voucher,
                    focused: $focusedField,
                    equals: .voucher
                )
                .autocapitalization(.allCharacters)
                .padding()
                .padding(.horizontal, 5)
                .appFont(size: 16, weight: .regular)
                
                Spacer()
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text( "Voucher")
                        .appFont(size: 18, weight: .bold)
                }
            }
            .onAppear { setNavigationBarAppearance() }
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(leading: backButton, trailing: redeemButton)
            .toolbarBackground(Color.white, for: .navigationBar)
            .alert(item: $activeAlert) { alert in
                switch alert {
                case .success:
                    return Alert(
                        title: Text("Hooray!"),
                        message: Text(alertMessage),
                        dismissButton: .default(Text("OK")) {
                            presentationMode.wrappedValue.dismiss()
                        }
                    )
                case .failure:
                    return Alert(
                        title: Text("Couldn't Redeem Code"),
                        message: Text(alertMessage),
                        dismissButton: .default(Text("OK"))
                    )
                }
            }
        }
    }
    
    private var backButton: some View {
        Button(action: {
            presentationMode.wrappedValue.dismiss()
        }) {
            Image(systemName: "arrow.left")
                .foregroundColor(.primary)
        }
    }
    
    @ViewBuilder
    private var redeemButton: some View {
        if isRedeeming {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle(tint: .gray))
                .frame(width: 35, height: 35)
        } else {
            Button(action: startRedeeming) {
                Text("Redeem")
                    .appFont(size: 15, weight: .regular)
                    .foregroundColor(voucher.isEmpty ? .gray : getColor(forKey: "buttonColor", defaultColor: .blue))
            }
            .disabled(voucher.isEmpty)
        }
    }
    
    private func startRedeeming() {
        guard !voucher.isEmpty else { return }
        isRedeeming = true
        
        let urlString = "https://minitel.co.uk/https/request?command=checkVoucher&voucher=\(voucher)"
        guard let url = URL(string: urlString) else {
            isRedeeming = false
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        
        URLSession.shared.dataTask(with: request) { data, _, error in
            DispatchQueue.main.async {
                self.isRedeeming = false
                guard error == nil, let data = data,
                      let responseString = String(data: data, encoding: .utf8)
                else { return }
                self.handleResponse(responseString)
            }
        }
        .resume()
    }
    
    private func handleResponse(_ response: String) {
        let parts = response.split(separator: "|").map(String.init)
        guard parts.count > 1 else {
            alertMessage = "Unexpected response format."
            onRedeemFailure()
            return
        }
        
        let code = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
        
        // If code ends with %, interpret it as a percentage
        if code.hasSuffix("%") {
            let numericPart = code.dropLast() // remove '%'
            if let percent = Double(numericPart), percent > 0 {
                let fraction = percent / 100.0
                saveRedeemedVoucher(voucherValue: fraction, isPercentage: true, codeLabel: "\(numericPart)%")
                applyDiscount(fraction, true)
            } else {
                alertMessage = "Invalid percentage voucher code."
                onRedeemFailure()
            }
        }
        else if let parsedDiscount = Double(code), parsedDiscount > 0 {
            // Flat discount
            saveRedeemedVoucher(voucherValue: parsedDiscount, isPercentage: false, codeLabel: "£\(code)")
            applyDiscount(parsedDiscount, false)
        } else {
            alertMessage = "Invalid voucher code."
            onRedeemFailure()
        }
    }
    
    private func saveRedeemedVoucher(voucherValue: Double, isPercentage: Bool, codeLabel: String) {
        var redeemedVouchers = UserDefaults.standard.stringArray(forKey: "RedeemedVouchers") ?? []
        redeemedVouchers.append(voucher)
        UserDefaults.standard.set(redeemedVouchers, forKey: "RedeemedVouchers")
        UserDefaults.standard.set(true, forKey: "VoucherRedeemed")
        UserDefaults.standard.set(voucher, forKey: "RedeemedVoucherCode")
        UserDefaults.standard.set(voucherValue, forKey: "voucherValue")
        UserDefaults.standard.set(isPercentage, forKey: "isPercentageVoucher")
        UserDefaults.standard.set(voucherValue, forKey: "voucher")
        
        alertMessage = "You've successfully unlocked \(codeLabel) off!"
        activeAlert = .success
    }
    
    private func onRedeemFailure() {
        alertMessage = "Looks like this voucher's already been used or isn't valid. Let's try another one!"
        activeAlert = .failure
    }
    
    private func setNavigationBarAppearance() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = .white
        appearance.shadowColor = .clear
        appearance.shadowImage = UIImage()
        
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().compactAppearance = appearance
    }
    /// Clamps a given `Date` to [08:00, 21:00] on the specified day.
   
    /// Helper for building a Date from "HH:mm" for a given day
    fileprivate func dateFrom(_ hourString: String, for day: Date) -> Date {
        let parts = hourString.split(separator: ":").compactMap { Int($0) }
        let hour = parts.first ?? 0
        let minute = parts.count > 1 ? parts[1] : 0
        return Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }
}

