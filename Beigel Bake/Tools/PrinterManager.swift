import UIKit
import BRLMPrinterKit
import CoreBluetooth

class PrinterManager: NSObject {
    private var centralManager: CBCentralManager?

    func printImage(image: UIImage) {
        validateInfoPlistForBrotherPrinting()
        requestBluetoothPermissionIfNeeded()
        
        var serialNumber = getPrinterSerialNumber()
        if shopId == "23" {
           // serialNumber = "L2G839984"
            serialNumber = "J3G536281"
        } else {
            serialNumber = "J3G536281"
          //  serialNumber = "L2G839984"
        }
        
        let channel = BRLMChannel(bluetoothSerialNumber: serialNumber)
        let generateResult = BRLMPrinterDriverGenerator.open(channel)
        let openError = generateResult.error
        let numericCode = openError.code.rawValue
        
        guard openError.code == .noError, let printerDriver = generateResult.driver else {
            let errorDescription = openChannelErrorDescription(numericCode)
         //   logToWhatsApp("Error newest version - Open Channel: \(numericCode) (\(errorDescription))")
            return
        }
        
        defer {
            printerDriver.closeChannel()
            logToWhatsApp("Closed the channel after printing attempt")
        }
        
        guard let printSettings = BRLMQLPrintSettings(defaultPrintSettingsWith: .QL_820NWB) else {
            logToWhatsApp("Error - Unable to create print settings.")
            return
        }
        
        printSettings.labelSize = .rollW62
        printSettings.autoCut = true
        
        let resizedImage = resizeImage(image: image, scale: 1.2)
        guard let cgImage = resizedImage.cgImage else {
            logToWhatsApp("Error - Unable to convert UIImage to CGImage.")
            return
        }
        
        logToWhatsApp("Printing image now...")
        let printError = printerDriver.printImage(with: cgImage, settings: printSettings)
        
        if printError.code != .noError {
            let numericPrintCode = printError.code.rawValue
            logToWhatsApp("Error - PrintImage: \(numericPrintCode) (\(printError.code))")
        } else {
            logToWhatsApp("Successfully printed the image.")
        }
    }
    
    private func requestBluetoothPermissionIfNeeded() {
        guard let infoDict = Bundle.main.infoDictionary else { return }
        let hasBluetoothKey = (infoDict["NSBluetoothAlwaysUsageDescription"] != nil ||
                               infoDict["NSBluetoothPeripheralUsageDescription"] != nil)
        if !hasBluetoothKey { return }
        
        if centralManager == nil {
            centralManager = CBCentralManager(delegate: self, queue: nil)
        }
    }
}

extension PrinterManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .unknown: break
        case .resetting: break
        case .unsupported: break
        case .unauthorized:
            logToWhatsApp("Bluetooth access denied. Please enable in Settings.")
        case .poweredOff:
            logToWhatsApp("Bluetooth is off. The user must enable it.")
        case .poweredOn: break
        @unknown default: break
        }
    }
}

extension PrinterManager {
    private func openChannelErrorDescription(_ code: Int) -> String {
        switch code {
        case LocalOpenChannelErrorCode.noError.rawValue:
            return "No Error"
        case LocalOpenChannelErrorCode.bluetoothError.rawValue:
            return "Bluetooth device not found or inaccessible"
        case LocalOpenChannelErrorCode.networkError.rawValue:
            return "Network device not found or inaccessible"
        case LocalOpenChannelErrorCode.usbError.rawValue:
            return "USB device not found or inaccessible"
        case LocalOpenChannelErrorCode.unsupportedChannelError.rawValue:
            return "Unsupported channel"
        case LocalOpenChannelErrorCode.timeoutError.rawValue:
            return "Timeout waiting for device"
        case LocalOpenChannelErrorCode.unknownError.rawValue:
            return "Unknown error"
        default:
            return "Unknown new error code (\(code))"
        }
    }
    
    private func resizeImage(image: UIImage, scale: CGFloat) -> UIImage {
        let newWidth = image.size.width * scale
        let newHeight = image.size.height * scale
        if newWidth <= 0 || newHeight <= 0 { return image }
        
        let newSize = CGSize(width: newWidth, height: newHeight)
        UIGraphicsBeginImageContextWithOptions(newSize, false, image.scale)
        image.draw(in: CGRect(origin: .zero, size: newSize))
        let newImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return newImage ?? image
    }
    
    private func logToWhatsApp(_ message: String) {
        let baseUrl = "https://dosmas.online/tools/whatsapp/log.aspx?group=native&message="
        guard let encodedMessage = message.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: baseUrl + encodedMessage) else { return }
        URLSession.shared.dataTask(with: url).resume()
    }
    
    public enum LocalOpenChannelErrorCode: Int {
        case noError = 0
        case bluetoothError = 1
        case networkError = 2
        case usbError = 3
        case unsupportedChannelError = 4
        case timeoutError = 5
        case unknownError = 6
    }
    
    private func validateInfoPlistForBrotherPrinting() {
        guard let infoDict = Bundle.main.infoDictionary else {
            logToWhatsApp("Warning: Could not read Info.plist.")
            return
        }
        if let protocols = infoDict["UISupportedExternalAccessoryProtocols"] as? [String],
           !protocols.contains("com.brother.ptcbp") {
            logToWhatsApp("Warning: 'com.brother.ptcbp' missing in UISupportedExternalAccessoryProtocols.")
        }
        if infoDict["NSBluetoothAlwaysUsageDescription"] == nil,
           infoDict["NSBluetoothPeripheralUsageDescription"] == nil {
            logToWhatsApp("Warning: No Bluetooth usage description.")
        }
        if infoDict["NSLocalNetworkUsageDescription"] == nil {
            logToWhatsApp("Warning: NSLocalNetworkUsageDescription is missing.")
        }
    }
}
