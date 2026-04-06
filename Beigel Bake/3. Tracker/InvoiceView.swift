import SwiftUI
import PDFKit

struct InvoiceView: View {
    let order: Order
    let basketItems: [BasketItem]
    let deliveredAt: String
    
    @Environment(\.dismiss) var dismiss
    @State private var pdfURL: URL?
    @State private var showingShareSheet = false
    
    var body: some View {
        NavigationView {
            VStack {
                if let pdfURL {
                    // Display the invoice inside a PDFView
                    PDFKitView(pdfURL: pdfURL)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    Text("Generating your invoice...")
                        .appFont(size: 16, weight: .regular)
                }
            }
            .navigationTitle("Invoice #\(order.orderId)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // Close button in top-left
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Text("Close")
                            .foregroundColor(.black)
                    }
                }
                // Share button in top-right
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingShareSheet = true
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundColor(.black)
                    }
                    .disabled(pdfURL == nil) // Only enable if we have a PDF
                }
            }
            .onAppear {
                // Generate the PDF file and store its local URL
                self.pdfURL = generateInvoicePDFFileURL(
                    order: order,
                    items: basketItems,
                    deliveredAt: deliveredAt
                )
            }
            .sheet(isPresented: $showingShareSheet) {
                // ActivityViewController for sharing the PDF
                if let pdfURL {
                    ActivityViewControllerWrapper(activityItems: [pdfURL])
                } else {
                    Text("No invoice available.")
                        .appFont(size: 16, weight: .regular)
                }
            }
        }
    }
}

// MARK: - PDFKitView
struct PDFKitView: UIViewRepresentable {
    let pdfURL: URL
    
    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.autoScales = true
        
        if let document = PDFDocument(url: pdfURL) {
            pdfView.document = document
        }
        return pdfView
    }
    
    func updateUIView(_ uiView: PDFView, context: Context) {
        // No updates needed
    }
}

// MARK: - ActivityViewControllerWrapper
struct ActivityViewControllerWrapper: UIViewControllerRepresentable {
    let activityItems: [Any]
    let applicationActivities: [UIActivity]? = nil

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: activityItems,
                                                  applicationActivities: applicationActivities)
        
        // For iPad, popover anchor fix:
        if let popover = controller.popoverPresentationController {
            popover.sourceView = UIApplication.shared.windows.first
            popover.permittedArrowDirections = []
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {
        // no-op
    }
}

// MARK: - PDF Generation
func generateInvoicePDFFileURL(
    order: Order,
    items: [BasketItem],
    deliveredAt: String
) -> URL? {
    // Basic font for the invoice
    let regularUIFont = UIFont(name: "Karma-Regular", size: 16)
        ?? UIFont.systemFont(ofSize: 16)
    
    let pdfMetaData = [
        kCGPDFContextCreator: "MyApp",
        kCGPDFContextAuthor: "MyCompany",
        kCGPDFContextTitle: "Invoice #\(order.orderId)"
    ]
    
    let pageWidth: CGFloat  = 8.5 * 72.0  // 612
    let pageHeight: CGFloat = 11.0 * 72.0 // 792
    let pageRect = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
    
    let margin: CGFloat       = 36
    let contentWidth: CGFloat = pageWidth - (margin * 2)
    
    let columnSpacing: CGFloat = 5
    let totalColumnSpacing     = columnSpacing * 2
    let effectiveWidth         = contentWidth - totalColumnSpacing
    let productColWidth        = effectiveWidth * 0.50
    let amountColWidth         = effectiveWidth * 0.20
    let totalColWidth          = effectiveWidth * 0.30
    
    let summaryWidth: CGFloat  = 200
    
    let format = UIGraphicsPDFRendererFormat()
    format.documentInfo = pdfMetaData as [String: Any]
    
    let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)
    
    let data = renderer.pdfData { context in
        context.beginPage()
        let cgContext = context.cgContext
        
        // Text alignments
        let leftAlignStyle  = NSMutableParagraphStyle()
        leftAlignStyle.alignment = .left
        
        let rightAlignStyle = NSMutableParagraphStyle()
        rightAlignStyle.alignment = .right
        
        let fontAttrs: [NSAttributedString.Key: Any] = [
            .font: regularUIFont
        ]
        
        var cursorY = margin
        
        // MARK: - Logo
        if let logoUrl = URL(string: getIcon()),
           let logoData = try? Data(contentsOf: logoUrl),
           let logo = UIImage(data: logoData) {
            
            let maxLogoWidth: CGFloat = 100
            let aspectRatio = logo.size.width / logo.size.height
            let scaledHeight = maxLogoWidth / aspectRatio
            
            let logoRect = CGRect(x: margin, y: margin, width: maxLogoWidth, height: scaledHeight)
            logo.draw(in: logoRect)
            cursorY = logoRect.maxY + 20
        } else {
            cursorY = margin + 20
        }
        
        // MARK: - Order Info
        let orderNumberString = "Order #\(order.orderId)"
        let orderNumSize = orderNumberString.size(withAttributes: fontAttrs)
        orderNumberString.draw(
            in: CGRect(x: margin, y: cursorY, width: contentWidth, height: orderNumSize.height),
            withAttributes: fontAttrs
        )
        cursorY += orderNumSize.height + 8
        
        let deliveredString = deliveredAt
        let deliveredSize = deliveredString.size(withAttributes: fontAttrs)
        deliveredString.draw(
            in: CGRect(x: margin, y: cursorY, width: contentWidth, height: deliveredSize.height),
            withAttributes: fontAttrs
        )
        cursorY += deliveredSize.height + 20
        
        // MARK: - Table Headers
        var colX = margin
        
        let headerLeftAttrs: [NSAttributedString.Key: Any] = [
            .font: regularUIFont,
            .paragraphStyle: leftAlignStyle
        ]
        let headerRightAttrs: [NSAttributedString.Key: Any] = [
            .font: regularUIFont,
            .paragraphStyle: rightAlignStyle
        ]
        
        "Product".draw(
            in: CGRect(x: colX, y: cursorY, width: productColWidth, height: 16),
            withAttributes: headerLeftAttrs
        )
        colX += productColWidth + columnSpacing
        
        "Amount".draw(
            in: CGRect(x: colX, y: cursorY, width: amountColWidth, height: 16),
            withAttributes: headerRightAttrs
        )
        colX += amountColWidth + columnSpacing
        
        "Total".draw(
            in: CGRect(x: colX, y: cursorY, width: totalColWidth, height: 16),
            withAttributes: headerRightAttrs
        )
        
        cursorY += 20
        
        // Horizontal line
        cgContext.setStrokeColor(UIColor.black.cgColor)
        cgContext.setLineWidth(1)
        cgContext.move(to: CGPoint(x: margin, y: cursorY))
        cgContext.addLine(to: CGPoint(x: margin + contentWidth, y: cursorY))
        cgContext.strokePath()
        cursorY += 10
        
        // MARK: - Table Rows
        for item in items {
            let rowHeight: CGFloat = 16
            colX = margin
            
            // Product name
            let productRect = CGRect(x: colX, y: cursorY, width: productColWidth, height: rowHeight)
            item.name.draw(in: productRect, withAttributes: [
                .font: regularUIFont,
                .paragraphStyle: leftAlignStyle
            ])
            colX += productColWidth + columnSpacing
            
            // Amount
            let amountRect = CGRect(x: colX, y: cursorY, width: amountColWidth, height: rowHeight)
            let amountString = "\(item.amount)"
            amountString.draw(in: amountRect, withAttributes: [
                .font: regularUIFont,
                .paragraphStyle: rightAlignStyle
            ])
            colX += amountColWidth + columnSpacing
            
            // Line total
            let totalRect = CGRect(x: colX, y: cursorY, width: totalColWidth, height: rowHeight)
            let rowTotal = Double(item.amount) * item.price * getPricePercentage()
            let rowTotalString = "£\(String(format: "%.2f", rowTotal))"
            rowTotalString.draw(in: totalRect, withAttributes: [
                .font: regularUIFont,
                .paragraphStyle: rightAlignStyle
            ])
            
            cursorY += rowHeight + 8
        }
        
        cursorY += 10
        
        // Divider
        cgContext.setStrokeColor(UIColor.lightGray.cgColor)
        cgContext.setLineWidth(1)
        cgContext.move(to: CGPoint(x: margin, y: cursorY))
        cgContext.addLine(to: CGPoint(x: margin + contentWidth, y: cursorY))
        cgContext.strokePath()
        cursorY += 20
        
        // MARK: - Summary
        let subtotalVal = items.reduce(0.0) {
            $0 + Double($1.amount) * $1.price * getPricePercentage()
        }
        let deliveryVal = order.deliveryFee
        let discountVal = order.discount
        let totalVal = subtotalVal + (deliveryVal ?? 0) - discountVal
        
        let summaryLines: [(label: String, value: String)] = [
            ("Subtotal", "£\(String(format: "%.2f", subtotalVal))"),
            ("Delivery", "£\(String(format: "%.2f", deliveryVal ?? 0))"),
            ("Discount", "-£\(String(format: "%.2f", discountVal))"),
            ("Total", "£\(String(format: "%.2f", totalVal))")
        ]
        
        let summaryX = margin + contentWidth - summaryWidth
        let lineHeight: CGFloat = 20
        var sumCursorY = cursorY
        
        let rightAlign = NSMutableParagraphStyle()
        rightAlign.alignment = .right
        
        for line in summaryLines {
            let lineRect = CGRect(
                x: summaryX,
                y: sumCursorY,
                width: summaryWidth,
                height: lineHeight
            )
            let lineAttrs: [NSAttributedString.Key: Any] = [
                .font: regularUIFont,
                .paragraphStyle: rightAlign
            ]
            let textString = "\(line.label): \(line.value)"
            textString.draw(in: lineRect, withAttributes: lineAttrs)
            sumCursorY += lineHeight
        }
        
        cursorY = sumCursorY + 30
        
        // MARK: - Footer
        let footerString = """
        \(getShopName())
        13-19 Circus Road, London, NW8 6PB
        Company Number: 00391671
        """
        
        let footerAttrs: [NSAttributedString.Key: Any] = [
            .font: regularUIFont,
            .foregroundColor: UIColor.darkGray
        ]
        
        let footerRect = CGRect(
            x: margin,
            y: pageRect.height - margin - 60,
            width: contentWidth,
            height: 60
        )
        footerString.draw(in: footerRect, withAttributes: footerAttrs)
    }
    
    // Write PDF to a temporary file
    let tempURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("invoice-\(order.orderId).pdf")
    
    do {
        try data.write(to: tempURL)
        return tempURL
    } catch {
        print("Error writing PDF: \(error)")
        return nil
    }
}
