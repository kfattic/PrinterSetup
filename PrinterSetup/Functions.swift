//
//  Functions.swift
//  PrinterSetup
//
//  Created by Mikael Löfgren on 2024-12-18.
//  Copyright © 2024 Mikael Löfgren. All rights reserved.
//
//  Modified by Kurt Fattic on 2026-04-15 suggested by Claude
//  Changes: Replaced deprecated task.launch() with task.run() in shell(),
//           fixed AirPrint script to use correct protocol (ipp vs ipps),
//           updated Munki pkginfo minimum_os_version from 10.7.0 to 12.0.0,
//           fixed incomplete runBackgroundPPDindex(), replaced deprecated
//           Locale.collatorIdentifier with Locale.language.languageCode,
//           general code cleanup.
//

import Cocoa
import AppKit
import Foundation

// Create a subclass of AppDelegate
func appDelegate() -> AppDelegate {
    return NSApplication.shared.delegate as! AppDelegate
}

var printersArray = [String]()
var everyprintersArray = [(CupsPrinterName: String, CupsPPD: String, Printername: String, ShortNickName: String, Location: String, Protocol: String, IP: String, Icon: String, Ipp2ppdCreated: Bool)]()
var printersProtocolArray = [String]()
var printersArrayTemp = [String]()
var printerInfoArrayTemp = [String]()
var selectedPrinter = appDelegate().printerslistPopup.titleOfSelectedItem!

// Variables for tuple printercard
var cupsprintername = ""
var cupsppd = ""
var printername = ""
var shortnickname = ""
var location = ""
var protocolandIp = ""
var printerprotcol = ""
var ipaddress = ""
var iconpath = ""
var ipp2ppdcreated = false
var printercard = (CupsPrinterName: cupsprintername, CupsPPD: cupsppd, Printername: printername, ShortNickName: shortnickname, Location: location, Protocol: printerprotcol, IP: ipaddress, Icon: iconpath, Ipp2ppdCreated: ipp2ppdcreated)
var dnssdName = ""
var allPPDs = ""
let ppdListFile = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/PrinterSetup/ppds.txt").path
let ppdListFilePath = URL(fileURLWithPath: ppdListFile)
var selectedShortNickName = everyprintersArray.first{ $0.CupsPrinterName == selectedPrinter }?.ShortNickName ?? ""
var airPrintDriverIsUsed = (everyprintersArray.first{ $0.CupsPrinterName == selectedPrinter }?.Ipp2ppdCreated ?? false) as Bool
var protocolArray = ["lpd", "dnssd", "smb", "ipp", "ipps", "http", "https"]
var allPPDsArray = [String]()
var shortNickNameAndPPDsArray = [(ShortNickName: String, PPD: String)]()
var sortedPPDsArray = [String]()
var printerOptionsArray = [String]()
var finalOutputString = ""
var manualCupsName = ""
var statusCertificateCheckbox = Int()
var statusCupsCheckbox = Int()
var cupsWebInterface = shell("cupsctl | grep 'WebInterface'").replacingOccurrences(of: "\n", with: "", options: [.regularExpression, .caseInsensitive])
let plistFile = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("/Library/Preferences/se.mikaellofgren.printersetup.plist").path
let plistPath = URL(fileURLWithPath: plistFile)
var versionNumberRead = String()
var pkgIdentifierRead = String()
var devCertificateRead = String()
var selectedCommandColor = NSColor.black
var selectedVariableColor = NSColor.purple
var pkgSigned = ""
var pkgUnSigned = ""

extension String {
    /// Escapes special characters to make the string XML-compatible.
    var xmlEscaped: String {
        return self.replacingOccurrences(of: "&", with: "&amp;")
    }
}


// MARK: - UI Helpers

func clearEveryPrinterFields() {
    appDelegate().printerslistPopup.removeAllItems()
    appDelegate().printerslistPopup.addItem(withTitle: "[Choose a printer]")
    appDelegate().printerslistPopup.addItems(withTitles: printersArray)
    appDelegate().printerslistPopup.selectItem(at: 0)
    appDelegate().printerPPDPopup.removeAllItems()
    appDelegate().cupsNameTextfield.stringValue = ""
    appDelegate().printerNameTextField.stringValue = ""
    appDelegate().printerLocationTextField.stringValue = ""
    appDelegate().printerProtocolPopup.removeAllItems()
    appDelegate().printerIpaddressComboBox.removeAllItems()
    appDelegate().printerIpaddressComboBox.addItem(withObjectValue: "")
    appDelegate().printerIpaddressComboBox.selectItem(withObjectValue: "")
    appDelegate().printerIconButton.image = nil
    appDelegate().printerIconPathTextField.stringValue = ""

    if cupsWebInterface == "WebInterface=no" {
        appDelegate().enableCupsWebbutton.state = NSControl.StateValue.off
        statusCupsCheckbox = 0
        appDelegate().cupsURLbutton.isHidden = true
    } else {
        appDelegate().enableCupsWebbutton.state = NSControl.StateValue.on
        statusCupsCheckbox = 1
        appDelegate().cupsURLbutton.isHidden = false
    }
}

func createcupsNameTextfield() {
    appDelegate().cupsNameTextfield.stringValue = ""
    appDelegate().cupsNameTextfield.stringValue = everyprintersArray.first{ $0.CupsPrinterName == selectedPrinter }?.CupsPrinterName ?? ""
}

func createprinterNameTextField() {
    appDelegate().printerNameTextField.stringValue = ""
    appDelegate().printerNameTextField.stringValue = everyprintersArray.first{ $0.CupsPrinterName == selectedPrinter }?.Printername ?? ""
}

func createprinterPPDsPopup() {
    appDelegate().printerPPDPopup.removeAllItems()
    let choosenPrinterShortNickName = everyprintersArray.first{ $0.CupsPrinterName == selectedPrinter }?.ShortNickName ?? ""
    sortedPPDsArray.removeAll()
    sortedPPDsArray += shortNickNameAndPPDsArray.filter{ $0.ShortNickName == choosenPrinterShortNickName }.map{ return $0.PPD }
    sortPPDsArray()
    appDelegate().printerPPDPopup.addItems(withTitles: sortedPPDsArray)
    appDelegate().printerPPDPopup.selectItem(at: 0)
}

func createPrinterProtocolPopup() {
    appDelegate().printerProtocolPopup.removeAllItems()
    appDelegate().printerProtocolPopup.addItem(withTitle: everyprintersArray.first{ $0.CupsPrinterName == selectedPrinter }?.Protocol ?? "")
    appDelegate().printerProtocolPopup.addItems(withTitles: protocolArray)
    appDelegate().printerProtocolPopup.selectItem(withTitle: everyprintersArray.first{ $0.CupsPrinterName == selectedPrinter }?.Protocol ?? "")
    if appDelegate().printerProtocolPopup.titleOfSelectedItem! == "dnssd" {
        appDelegate().printerIPmenu.isHidden = false
    } else {
        appDelegate().printerIPmenu.isHidden = true
    }
}

func createprinterIpaddressComboBox() {
    appDelegate().printerIpaddressComboBox.removeAllItems()
    appDelegate().printerIpaddressComboBox.addItem(withObjectValue: everyprintersArray.first{ $0.CupsPrinterName == selectedPrinter }?.IP ?? "")
    appDelegate().printerIpaddressComboBox.selectItem(withObjectValue: everyprintersArray.first{ $0.CupsPrinterName == selectedPrinter }?.IP ?? "")
}

func createprinterLocationTextField() {
    appDelegate().printerLocationTextField.stringValue = everyprintersArray.first{ $0.CupsPrinterName == selectedPrinter }?.Location ?? ""
}


// MARK: - Output Generation

func generateFinalOutputTextField() {
    let commandAttributes: [NSAttributedString.Key: Any] = [.foregroundColor: selectedCommandColor]
    let variableAttributes = [NSAttributedString.Key.foregroundColor: selectedVariableColor]

    if selectedPrinter.contains("[Choose a printer]") {
        return
    } else {

        var finalPPDName = ""
        if appDelegate().printerPPDPopup.titleOfSelectedItem != nil {
            finalPPDName = appDelegate().printerPPDPopup.titleOfSelectedItem!
        } else {
            let warning = NSAlert()
            warning.icon = NSImage(named: "Warning")
            warning.addButton(withTitle: "OK")
            warning.messageText = "Couldn't find matching PPD"
            warning.alertStyle = NSAlert.Style.warning
            warning.informativeText = "Make sure you have the right PPD file installed"
            warning.runModal()
            appDelegate().finalOutputTextField.string = ""
            return
        }

        let finalCupsName = cleanCupsName(appDelegate().cupsNameTextfield.stringValue)
        let finalPrinterName = appDelegate().printerNameTextField.stringValue

        var finalLocation = ""
        if appDelegate().printerLocationTextField.stringValue != "" {
            finalLocation = appDelegate().printerLocationTextField.stringValue
        }

        var finalProtocolName = ""
        if appDelegate().printerProtocolPopup.titleOfSelectedItem != nil {
            finalProtocolName = appDelegate().printerProtocolPopup.titleOfSelectedItem!
        } else {
            let warning = NSAlert()
            warning.icon = NSImage(named: "Warning")
            warning.addButton(withTitle: "OK")
            warning.messageText = "Couldn't find matching printer protocol"
            warning.alertStyle = NSAlert.Style.warning
            warning.informativeText = "Make sure you are using standard printer protocols"
            warning.runModal()
            appDelegate().finalOutputTextField.string = ""
            return
        }

        var finalIpAddress = ""
        if appDelegate().printerIpaddressComboBox.stringValue != "" {
            finalIpAddress = appDelegate().printerIpaddressComboBox.stringValue
        } else {
            let warning = NSAlert()
            warning.icon = NSImage(named: "Warning")
            warning.addButton(withTitle: "OK")
            warning.messageText = "Couldn't find matching printer IP"
            warning.alertStyle = NSAlert.Style.warning
            warning.informativeText = "Make sure you are using a standard printer IP address"
            warning.runModal()
            appDelegate().finalOutputTextField.string = ""
            return
        }

        if airPrintDriverIsUsed == true && finalProtocolName == "ipps" || finalProtocolName == "ipp" {
            // # Inspired by: https://aporlebeke.wordpress.com/2021/05/26/configuring-printers-programmatically-for-airprint-part-2-now-with-icons/
            // Uses the actual protocol variable so ipps is used when selected
            finalOutputString = """
            #!/bin/bash
            # Script created by PrinterSetup
            PRINTERNAME="\(finalPrinterName)"
            PRINTER_CUPSNAME="\(finalCupsName)"
            PRINTER_IP="\(finalIpAddress)"
            PRINTER_LOCATION="\(finalLocation)"
            PRINTER_PROTOCOL="\(finalProtocolName)"
            PRINTER_PLIST="/tmp/$PRINTERNAME.plist"
            PRINTER_TEMP_PPD="/tmp/$PRINTERNAME.ppd"

            PATH=/bin:/usr/bin:/sbin:/usr/sbin:/usr/local/bin:/usr/libexec/ export PATH

            # Functions
            GET_PRINTER_ATTRIBUTES () {
            # Check that printer is online and responds to IPP and save attributes to a tmp plist file
            PRINTER_ONLINE_AND_IPP=$(ipptool -P "$PRINTER_PLIST" "$PRINTER_PROTOCOL"://"$PRINTER_IP"/ipp/print get-printer-attributes.test | grep "PASS")

            RETRIES=0
            RETRY_MAX=60 # 60 seconds

            while [ -z "$PRINTER_ONLINE_AND_IPP" ]; do
                PRINTER_ONLINE_AND_IPP=$(ipptool -P "$PRINTER_PLIST" "$PRINTER_PROTOCOL"://"$PRINTER_IP"/ipp/print get-printer-attributes.test | grep "PASS")
                RETRIES=$(( RETRIES + 1 ))
                if [ "$RETRIES" -gt "$RETRY_MAX" ] ; then
                    echo "Couldn't reach printer with ip: $PRINTER_IP after $RETRY_MAX attempts"
                    exit 1
                else
                    echo "Retry $RETRIES of $RETRY_MAX"
                    sleep 1
                fi
            done

            echo "Successfully connected to: $PRINTERNAME with ip: $PRINTER_IP and printer is supporting IPP"
            }


            GENERATE_PRINTER_PPD () {
            # Generate the AirPrint PPD using ipp2ppd, using the correct protocol
            /System/Library/Printers/Libraries/ipp2ppd "$PRINTER_PROTOCOL://$PRINTER_IP" everywhere > "$PRINTER_TEMP_PPD"

            # Verify the temp PPD exists
            if [ -f "$PRINTER_TEMP_PPD" ]; then
                echo "Generated AirPrint PPD file to $PRINTER_TEMP_PPD"
            else
                echo "The $PRINTER_TEMP_PPD doesn't exist, exit"
                exit 1
            fi
            }


            GET_PRINTER_ICON () {
            # Get Icon URL from printers attributes plist
            ICON_LARGE_URL=$(PlistBuddy -c "Print :Tests:0:ResponseAttributes:1:printer-icons:1" "$PRINTER_PLIST" 2>/dev/null)
            ICON_SMALL_URL=$(PlistBuddy -c "Print :Tests:0:ResponseAttributes:1:printer-icons:0" "$PRINTER_PLIST" 2>/dev/null)

            if [ -n "$ICON_LARGE_URL" ]; then
                ICON_URL="$ICON_LARGE_URL"
            elif [ -n "$ICON_SMALL_URL" ]; then
                ICON_URL="$ICON_SMALL_URL"
            fi

            echo "Printer icon URL: $ICON_URL"

            # Make sure /Library/Printers/Icons exists (requires sudo)
            if [ ! -e "/Library/Printers/Icons" ]; then
                mkdir -p "/Library/Printers/Icons"
                chmod 555 "/Library/Printers/Icons"
                chown root:wheel "/Library/Printers/Icons"
            fi

            # Download icon with curl from printer
            PNG="/tmp/$PRINTERNAME.png"
            ICNS="/Library/Printers/Icons/$PRINTERNAME.icns"
            GET_ICON=$(curl --write-out '%{http_code}' -skL "$ICON_URL" -o "$PNG")

            if [[ "$GET_ICON" = 200 ]] && [ -f "$PNG" ]; then
                echo "Successfully downloaded: $PNG"
                # Convert png to .icns and save to /Library/Printers/Icons/ (requires sudo)
                sips -s format icns "$PNG" -o "$ICNS"
            else
                echo "Failed to download: $ICON_URL or missing downloaded $PNG, error: $GET_ICON"
            fi

            # Add the icon path to PPD file
            if [ -f "$ICNS" ]; then
                CURRENT_ICON_PATH=$(grep "^*APPrinterIconPath" "$PRINTER_TEMP_PPD")
                if [ -n "$CURRENT_ICON_PATH" ]; then
                    sed -i '' "s|$CURRENT_ICON_PATH|*APPrinterIconPath: \\"/Library/Printers/Icons/$PRINTERNAME.icns\\"|" "$PRINTER_TEMP_PPD"
                    echo "Line replaced in $PRINTER_TEMP_PPD"
                else
                    echo "*APPrinterIconPath: \\"/Library/Printers/Icons/$PRINTERNAME.icns\\"" >> "$PRINTER_TEMP_PPD"
                    echo "Line added to $PRINTER_TEMP_PPD"
                fi
            fi
            }


            ROOT_CHECK_TO_GET_ICON () {
            if [ "$(id -u)" != 0 ]; then
                echo "Functions to get printer icon must run as root."
                echo "Please run with sudo, skipping for now..."
            else
                GET_PRINTER_ICON
            fi
            }


            ADD_PRINTER () {
            lpadmin -p "$PRINTER_CUPSNAME" \\
            -E \\
            -D "$PRINTERNAME" \\
            -P "/tmp/$PRINTERNAME.ppd" \\
            -L "$PRINTER_LOCATION" \\
            -v "$PRINTER_PROTOCOL"://"$PRINTER_IP" \\
            -o printer-is-shared=False 2>/dev/null
            }

            # Main starts here
            GET_PRINTER_ATTRIBUTES
            GENERATE_PRINTER_PPD
            ROOT_CHECK_TO_GET_ICON
            ADD_PRINTER

            exit
            """
        } else {
            finalOutputString = """
            #!/bin/bash
            # Script created by PrinterSetup\n
            """
            finalOutputString += "/usr/sbin/lpadmin -p \"FINAL_CUPS_NAME\" \\\n"
            finalOutputString += "-E \\\n"
            finalOutputString += "-D \"FINAL_PRINTER_NAME\" \\\n"
            finalOutputString += "-P \"\(finalPPDName)\" \\\n"
        }

        if airPrintDriverIsUsed == true && finalProtocolName == "ipps" || finalProtocolName == "ipp" {
            appDelegate().finalOutputTextField.string = ""
            appDelegate().finalOutputTextField.textStorage?.append(NSAttributedString(string: finalOutputString, attributes: commandAttributes))
        } else {
            generatePrinterOptions()

            if appDelegate().printerLocationTextField.stringValue != "" {
                finalOutputString += "-L \"LOCATION\" \\\n"
            }

            finalIpAddress = finalIpAddress.replacingOccurrences(of: "(", with: "\\(")
            finalIpAddress = finalIpAddress.replacingOccurrences(of: ")", with: "\\)")

            finalOutputString += "-v \(finalProtocolName)://\(finalIpAddress) \\\n"

            if !printerOptionsArray.isEmpty {
                for options in printerOptionsArray {
                    finalOutputString += "-o \(options) \\\n"
                }
            }

            finalOutputString += "-o printer-is-shared=False 2>/dev/null\n"

            appDelegate().finalOutputTextField.string = ""
            appDelegate().finalOutputTextField.textStorage?.append(NSAttributedString(string: finalOutputString, attributes: commandAttributes))

            func colorVariables(range: String, variable: String) {
                let wholeOutput = (appDelegate().finalOutputTextField.textStorage as NSAttributedString?)!.string
                let range = (wholeOutput as NSString).range(of: "\(range)")
                let attributedReplaceText = NSAttributedString(string: "\(variable)", attributes: variableAttributes)
                appDelegate().finalOutputTextField.textStorage?.replaceCharacters(in: range, with: attributedReplaceText)
            }

            colorVariables(range: "FINAL_CUPS_NAME", variable: "\(finalCupsName)")
            colorVariables(range: "FINAL_PRINTER_NAME", variable: "\(finalPrinterName)")
            colorVariables(range: "\(finalPPDName)", variable: "\(finalPPDName)")
            if appDelegate().printerLocationTextField.stringValue != "" {
                colorVariables(range: "LOCATION", variable: "\(finalLocation)")
            }
            colorVariables(range: "\(finalProtocolName)://\(finalIpAddress)", variable: "\(finalProtocolName)://\(finalIpAddress)")

            if !printerOptionsArray.isEmpty {
                for options in printerOptionsArray {
                    colorVariables(range: "\(options)", variable: "\(options)")
                }
            }
            colorVariables(range: "printer-is-shared=False", variable: "printer-is-shared=False")
        }
    }
}


// MARK: - DNS-SD Lookup

func lookupDNSSDtoIP() {
    if selectedPrinter.contains("[Choose a printer]") {
        appDelegate().exportPopUp.selectItem(at: 0)
        return
    }

    if appDelegate().printerIpaddressComboBox.stringValue != "" {
        dnssdName = appDelegate().printerIpaddressComboBox.stringValue
        dnssdName = dnssdName.removingPercentEncoding!
        let removeFrom = (dnssdName.range(of: ".")?.lowerBound)
        dnssdName = String(dnssdName.prefix(upTo: removeFrom!))
    } else { return }

    func regexFunc(for regex: String, in text: String) -> [String] {
        do {
            let regex = try NSRegularExpression(pattern: regex)
            let results = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
            return results.map {
                String(text[Range($0.range, in: text)!])
            }
        } catch let error {
            print("invalid regex: \(error.localizedDescription)")
            return []
        }
    }

    var findIpp = ""
    var findIpps = ""
    appDelegate().spinner.isHidden = false
    appDelegate().spinner.startAnimation(appDelegate())

    DispatchQueue.global(qos: .userInteractive).async {
        findIpp = shell("ippfind _ipp._tcp --literal-name '\(dnssdName)' --exec ping -qc 3 {service_hostname} \\;")
        findIpps = shell("ippfind _ipps._tcp --literal-name '\(dnssdName)' --exec ping -qc 3 {service_hostname} \\;")

        DispatchQueue.main.async {
            appDelegate().spinner.isHidden = true
            appDelegate().spinner.stopAnimation(appDelegate())
            var tempIP = regexFunc(for: "(?<=\\().*(?=\\))", in: findIpp)
            tempIP += regexFunc(for: "(?<=\\().*(?=\\))", in: findIpps)

            let dnssdIp = Array(Set(tempIP))

            if dnssdIp.isEmpty {
                appDelegate().exportPopUp.selectItem(at: 0)
                let warning = NSAlert()
                warning.icon = NSImage(named: "Warning")
                warning.addButton(withTitle: "OK")
                warning.messageText = "Couldn't resolve to IP"
                warning.alertStyle = NSAlert.Style.warning
                warning.informativeText = """
                Try with this command in Terminal.app:
                ippfind _ipp._tcp --literal-name '\(dnssdName)' --exec ping -qc 3 {service_hostname} \\;
                \n
                Also make sure that the printer is turned on and on the same network.
                """
                warning.runModal()
                return
            } else {
                if airPrintDriverIsUsed == false {
                    appDelegate().printerProtocolPopup.setTitle("lpd")
                } else {
                    appDelegate().printerProtocolPopup.setTitle("ipp")
                }
                appDelegate().printerIpaddressComboBox.addItem(withObjectValue: dnssdIp.first!)
                appDelegate().printerIpaddressComboBox.selectItem(withObjectValue: dnssdIp.first!)
                appDelegate().exportPopUp.selectItem(at: 0)
                generateFinalOutputTextField()
            }
        }
    }
}


// MARK: - Export Functions

func exportAsPkg() {
    if selectedPrinter.contains("[Choose a printer]") {
        appDelegate().exportPopUp.selectItem(at: 0)
        return
    }

    let dialog = NSSavePanel()
    dialog.message = "Select location for output"
    dialog.showsTagField = false
    dialog.showsResizeIndicator = true
    dialog.showsHiddenFiles = false
    dialog.canCreateDirectories = true
    dialog.nameFieldStringValue = "\(selectedPrinter).pkg"

    if dialog.runModal() == NSApplication.ModalResponse.OK {
        let result = dialog.url
        if let result = result {
            let path = result.path

            let scriptsFolder = "/tmp/PrinterSetup/com.printersetup/scripts"
            let nopayloadFolder = "/tmp/PrinterSetup/com.printersetup/nopayload"

            if appDelegate().versionTextField.stringValue != "" {
                versionNumberRead = cleanVersion(appDelegate().versionTextField.stringValue)
            }

            if appDelegate().identifierTextField.stringValue != "" {
                pkgIdentifierRead = appDelegate().identifierTextField.stringValue
            } else {
                pkgIdentifierRead = "com.printersetup"
            }

            var selectedCertificate = ""
            var outputPKG = ""

            do {
                try FileManager.default.createDirectory(atPath: scriptsFolder, withIntermediateDirectories: true, attributes: nil)
                try FileManager.default.createDirectory(atPath: nopayloadFolder, withIntermediateDirectories: true, attributes: nil)
            } catch {
                print(error)
            }

            let documentDirURL = URL(fileURLWithPath: scriptsFolder)
            let fileName = "postinstall"
            let fileURL = documentDirURL.appendingPathComponent(fileName)
            let writeString = (appDelegate().finalOutputTextField.textStorage)!.string

            do {
                try writeString.write(to: fileURL, atomically: true, encoding: String.Encoding.utf8)
            } catch let error as NSError {
                print("Failed writing to URL: \(fileURL), Error: " + error.localizedDescription)
            }

            _ = shell("/usr/bin/xattr -c '\(fileURL.path)'")
            _ = shell("/bin/chmod a+x '\(fileURL.path)'")

            if statusCertificateCheckbox == 1 {
                selectedCertificate = appDelegate().certificatePopUp.stringValue

                if versionNumberRead != "" {
                    pkgSigned = shell("/usr/bin/pkgbuild --sign '\(selectedCertificate)' --identifier '\(pkgIdentifierRead)' --version '\(versionNumberRead)' --root '\(nopayloadFolder)' --scripts '\(scriptsFolder)' '\(path)'")
                } else {
                    pkgSigned = shell("/usr/bin/pkgbuild --sign '\(selectedCertificate)' --identifier '\(pkgIdentifierRead)' --root '\(nopayloadFolder)' --scripts '\(scriptsFolder)' '\(path)'")
                }
                outputPKG = pkgSigned
            } else {
                if versionNumberRead != "" {
                    pkgUnSigned = shell("/usr/bin/pkgbuild --identifier '\(pkgIdentifierRead)' --version '\(versionNumberRead)' --root '\(nopayloadFolder)' --scripts '\(scriptsFolder)' '\(path)'")
                } else {
                    pkgUnSigned = shell("/usr/bin/pkgbuild --identifier '\(pkgIdentifierRead)' --root '\(nopayloadFolder)' --scripts '\(scriptsFolder)' '\(path)'")
                }
                outputPKG = pkgUnSigned
            }

            if outputPKG.contains("Wrote") {
                let info = NSAlert()
                info.icon = NSImage(named: "package")
                info.addButton(withTitle: "OK")
                info.alertStyle = NSAlert.Style.informational
                info.messageText = "Successfully exported to:"
                info.informativeText = "\(path)"
                info.runModal()
                appDelegate().exportPopUp.selectItem(at: 0)
            } else {
                let warning = NSAlert()
                warning.icon = NSImage(named: "Warning")
                warning.addButton(withTitle: "OK")
                warning.messageText = "Something went wrong"
                warning.alertStyle = NSAlert.Style.warning
                if statusCertificateCheckbox == 1 {
                    warning.informativeText = """
Before you quit the app, try it manually by copying this command into Terminal:

/usr/bin/pkgbuild --sign "\(selectedCertificate)" --identifier com.printersetup --root \(nopayloadFolder) --scripts \(scriptsFolder) \(path)
"""
                } else {
                    warning.informativeText = """
Before you quit the app, try it manually by copying this command into Terminal:

/usr/bin/pkgbuild --identifier com.printersetup --root \(nopayloadFolder) --scripts \(scriptsFolder) \(path)
"""
                }
                warning.runModal()
                appDelegate().exportPopUp.selectItem(at: 0)
            }
        }
    } else {
        appDelegate().exportPopUp.selectItem(at: 0)
        return
    }
}


func exportAsMunkiPkgInfo() {
    if selectedPrinter.contains("[Choose a printer]") {
        appDelegate().exportPopUp.selectItem(at: 0)
        return
    }

    finalOutputString = (appDelegate().finalOutputTextField.textStorage as NSAttributedString?)!.string
    manualCupsName = getCupsNameFromFinalOutput(finalOutputString)
    manualCupsName = cleanCupsName(manualCupsName)

    appDelegate().spinner.isHidden = false
    appDelegate().spinner.startAnimation(appDelegate())

    if manualCupsName != selectedPrinter {
        selectedPrinter = manualCupsName
    }

    let xmlCompatibleString = finalOutputString.xmlEscaped

    let pkgInfo = ("""
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
    <dict>
        <key>autoremove</key>
        <false></false>
        <key>catalogs</key>
        <array>
            <string>testing</string>
        </array>
        <key>description</key>
        <string></string>
        <key>display_name</key>
        <string>\(selectedPrinter)</string>
        <key>icon_name</key>
        <string></string>
        <key>installcheck_script</key>
        <string>#!/bin/bash
PRINTER_INSTALLED=$(/usr/bin/lpstat -p | /usr/bin/awk '{print $2}' | /usr/bin/grep "\(selectedPrinter)" | /usr/bin/head -1 )
if [ "$PRINTER_INSTALLED" = "\(selectedPrinter)" ]; then
echo "Printer "\(selectedPrinter)" already installed\"
exit 1
fi
exit</string>
        <key>installer_type</key>
        <string>nopkg</string>
        <key>minimum_os_version</key>
        <string>12.0.0</string>
        <key>name</key>
        <string>\(selectedPrinter)</string>
        <key>postinstall_script</key>
        <string>\(xmlCompatibleString)exit 0</string>
        <key>requires</key>
        <array>
            <string></string>
        </array>
        <key>unattended_install</key>
        <true></true>
        <key>uninstall_method</key>
        <string>uninstall_script</string>
        <key>uninstall_script</key>
        <string>#!/bin/bash
/usr/sbin/lpadmin -x "\(selectedPrinter)\"
exit 0</string>
        <key>uninstallable</key>
        <true></true>
        <key>version</key>
        <string>1.0</string>
    </dict>
</plist>
""")

    let dialog = NSSavePanel()
    dialog.showsResizeIndicator = true
    dialog.showsHiddenFiles = false
    dialog.canCreateDirectories = true
    dialog.nameFieldStringValue = "\(selectedPrinter).plist"

    if dialog.runModal() == NSApplication.ModalResponse.OK {
        let result = dialog.url
        if let result = result {
            let path = result.path
            let fileURL = URL(fileURLWithPath: path)

            do {
                try pkgInfo.write(to: fileURL, atomically: true, encoding: String.Encoding.utf8)
            } catch let error as NSError {
                print("Failed writing to URL: \(fileURL), Error: " + error.localizedDescription)
            }

            let plutilCheck = shell("/usr/bin/plutil -lint -s '\(fileURL.path)'")
            if plutilCheck != "" {
                let warning = NSAlert()
                warning.icon = NSImage(named: "Warning")
                warning.addButton(withTitle: "OK")
                warning.messageText = "Something went wrong"
                warning.alertStyle = NSAlert.Style.warning
                warning.informativeText = "Try again and check output syntax"
                warning.runModal()
                return
            }

            appDelegate().spinner.isHidden = true
            appDelegate().spinner.stopAnimation(appDelegate())
            appDelegate().exportPopUp.selectItem(at: 0)

            let info = NSAlert()
            info.icon = NSImage(named: "monkey")
            info.addButton(withTitle: "OK")
            info.alertStyle = NSAlert.Style.informational
            info.messageText = "Successfully exported Munki pkg info to:"
            info.informativeText = "\(path)"
            info.runModal()
        }
    } else {
        appDelegate().spinner.isHidden = true
        appDelegate().spinner.stopAnimation(appDelegate())
        appDelegate().exportPopUp.selectItem(at: 0)
        return
    }
}


func addOutputAsPrinter() {
    if selectedPrinter.contains("[Choose a printer]") {
        appDelegate().exportPopUp.selectItem(at: 0)
        return
    }

    finalOutputString = (appDelegate().finalOutputTextField.textStorage as NSAttributedString?)!.string
    manualCupsName = getCupsNameFromFinalOutput(finalOutputString)
    manualCupsName = cleanCupsName(manualCupsName)
    appDelegate().spinner.isHidden = false
    appDelegate().spinner.startAnimation(appDelegate())

    DispatchQueue.global(qos: .userInteractive).async {
        _ = shell(finalOutputString)
        getAllPrinters()

        DispatchQueue.main.async {
            appDelegate().printerslistPopup.removeAllItems()
            appDelegate().printerslistPopup.addItems(withTitles: printersArray)

            if manualCupsName == appDelegate().cupsNameTextfield.stringValue {
                appDelegate().printerslistPopup.selectItem(withTitle: appDelegate().cupsNameTextfield.stringValue)
            } else {
                appDelegate().printerslistPopup.selectItem(withTitle: manualCupsName)
            }

            appDelegate().spinner.isHidden = true
            appDelegate().spinner.stopAnimation(appDelegate())
            appDelegate().exportPopUp.selectItem(at: 0)
            selectedPrinterFunction()

            let info = NSAlert()
            info.icon = NSImage(named: "printer")
            info.addButton(withTitle: "OK")
            info.alertStyle = NSAlert.Style.informational
            info.messageText = "Successfully tried to add the printer — please verify..."
            info.informativeText = "\(manualCupsName)"
            info.runModal()
        }
    }
}


// MARK: - Utility Functions

func getCupsNameFromFinalOutput(_ inputString: String) -> String {
    var outputString = ""
    let range = NSRange(location: 0, length: inputString.utf16.count)
    let regex = try? NSRegularExpression(pattern: "(\"\\w)(\\w+\")", options: .caseInsensitive)
    if let match = regex?.firstMatch(in: inputString, options: [], range: range) {
        if let wholeRange = Range(match.range(at: 0), in: inputString) {
            let wholeMatch = inputString[wholeRange]
            outputString = String(wholeMatch)
            outputString = outputString.replacingOccurrences(of: "\"", with: "")
        }
    }
    return outputString
}


func generatePrinterOptions() {
    var choosenPPD = ""
    if appDelegate().printerPPDPopup.titleOfSelectedItem != nil {
        choosenPPD = appDelegate().printerPPDPopup.titleOfSelectedItem ?? ""
    } else {
        return
    }
    let choosenCupsPPD = everyprintersArray.first{ $0.CupsPrinterName == selectedPrinter }?.CupsPPD ?? ""

    do {
        try FileManager.default.createDirectory(atPath: "/tmp/PrinterSetup", withIntermediateDirectories: true, attributes: nil)
    } catch {
        print(error)
    }

    for tempfiles in ["/tmp/PrinterSetup/choosen.ppd", "/tmp/PrinterSetup/cups.ppd"] {
        if FileManager.default.fileExists(atPath: tempfiles) {
            try? FileManager.default.removeItem(atPath: tempfiles)
        }
    }

    if choosenPPD.contains("sample.drv") {
        _ = shell("/usr/libexec/cups/daemon/cups-driverd cat 'drv:///sample.drv/generpcl.ppd' >/tmp/PrinterSetup/choosen.ppd")
        _ = shell("tr '\\r' '\\n' <'\(choosenCupsPPD)' >/tmp/PrinterSetup/cups.ppd")
    } else if choosenPPD.contains("/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/PrintCore.framework/Versions/A/Resources/Generic.ppd") {
        _ = shell("tr '\\r' '\\n' < '/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/PrintCore.framework/Versions/A/Resources/Generic.ppd' >/tmp/PrinterSetup/choosen.ppd")
        _ = shell("tr '\\r' '\\n' <'\(choosenCupsPPD)' >/tmp/PrinterSetup/cups.ppd")
    } else if choosenPPD.contains("/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/PrintCore.framework/Versions/A/Resources/AirPrint.ppd") {
        _ = shell("tr '\\r' '\\n' < '/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/PrintCore.framework/Versions/A/Resources/AirPrint.ppd' >/tmp/PrinterSetup/choosen.ppd")
        _ = shell("tr '\\r' '\\n' <'\(choosenCupsPPD)' >/tmp/PrinterSetup/cups.ppd")
    } else if choosenPPD.hasSuffix(".gz") {
        _ = shell("gzip -d <'\(choosenPPD)' | tr '\\r\\n' '\\n' >/tmp/PrinterSetup/choosen.ppd")
        _ = shell("tr '\\r' '\\n' <'\(choosenCupsPPD)' >/tmp/PrinterSetup/cups.ppd")
    } else {
        _ = shell("tr '\\r' '\\n' <'\(choosenPPD)' >/tmp/PrinterSetup/choosen.ppd")
        _ = shell("tr '\\r' '\\n' <'\(choosenCupsPPD)' >/tmp/PrinterSetup/cups.ppd")
    }

    let printerOptions = shell("diff '/private/tmp/PrinterSetup/choosen.ppd' '/private/tmp/PrinterSetup/cups.ppd'")
    var printerOptionsArrayTemp = [String]()
    printerOptionsArrayTemp.removeAll()
    printerOptionsArray.removeAll()
    printerOptionsArrayTemp = printerOptions.components(separatedBy: CharacterSet.newlines)

    printerOptionsArrayTemp.forEach {
        if $0.hasPrefix("> *Default") {
            var returnValue = ($0.replacingOccurrences(of: "> \\*Default", with: "", options: [.regularExpression, .caseInsensitive]))
            returnValue = (returnValue.replacingOccurrences(of: ": ", with: "=", options: [.regularExpression, .caseInsensitive]))
            printerOptionsArray += returnValue.components(separatedBy: CharacterSet.newlines)
        }
    }
}


func getPrinterNameFromPPDs() {
    appDelegate().printerPPDPopup.removeAllItems()

    if selectedShortNickName == "Generic PostScript Printer" {
        appDelegate().printerPPDPopup.addItems(withTitles: ["/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/PrintCore.framework/Versions/A/Resources/Generic.ppd"])
        appDelegate().printerPPDPopup.selectItem(at: 0)
        return
    } else if selectedShortNickName == "Generic PCL Laser Printer" {
        appDelegate().printerPPDPopup.addItems(withTitles: ["sample.drv/generpcl.ppd"])
        appDelegate().printerPPDPopup.selectItem(at: 0)
        return
    } else if airPrintDriverIsUsed == true {
        appDelegate().printerPPDPopup.addItems(withTitles: ["/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/PrintCore.framework/Versions/A/Resources/AirPrint.ppd"])
        appDelegate().printerPPDPopup.selectItem(at: 0)
        return
    } else {
        createprinterPPDsPopup()
    }
}


// MARK: - Shell

func shell(_ command: String) -> String {
    let task = Process()
    task.launchPath = "/bin/bash"
    task.arguments = ["-c", command]

    let pipe = Pipe()
    task.standardOutput = pipe
    task.standardError = pipe

    do {
        try task.run()
    } catch {
        print("shell() failed to run: \(command)\nError: \(error)")
        return ""
    }

    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    return String(data: data, encoding: .utf8) ?? ""
}


// MARK: - Printer Data

func getShortNickName(CupsPPD: String) -> (CupsShortNickname: String, iconPath: String, ipp2ppdCreated: Bool) {
    var ipp2ppdCreated = false
    var CupsShortNickname = ""
    var iconPath = ""
    var path = URL(fileURLWithPath: "")

    if CupsPPD.contains("/private/etc/cups/ppd/") {
        path = URL(fileURLWithPath: CupsPPD)
    } else {
        path = URL(fileURLWithPath: "/private/etc/cups/ppd/" + CupsPPD)
    }

    if FileManager.default.fileExists(atPath: path.path) {
        do {
            var ppdfile = try String(contentsOf: path, encoding: .utf8)
            ppdfile = ppdfile.replacingOccurrences(of: "\"", with: "", options: [.regularExpression, .caseInsensitive])
            let cupsArrayTemp = ppdfile.components(separatedBy: CharacterSet.newlines)
            cupsArrayTemp.forEach {
                if $0.hasPrefix("*% PPD created by ipp2ppd") {
                    ipp2ppdCreated = true
                }
                if $0.hasPrefix("*ShortNickName:") {
                    CupsShortNickname = ($0.replacingOccurrences(of: "\\*ShortNickName:", with: "", options: [.regularExpression, .caseInsensitive]))
                    CupsShortNickname = (CupsShortNickname.replacingOccurrences(of: "\t", with: "", options: [.regularExpression, .caseInsensitive]))
                    if CupsShortNickname.hasPrefix(" ") {
                        CupsShortNickname = String(CupsShortNickname.dropFirst())
                    }
                }
                if $0.hasPrefix("*APPrinterIconPath:") {
                    iconPath = ($0.replacingOccurrences(of: "\\*APPrinterIconPath:", with: "", options: [.regularExpression, .caseInsensitive]))
                    iconPath = (iconPath.replacingOccurrences(of: "\t", with: "", options: [.regularExpression, .caseInsensitive]))
                    if iconPath.hasPrefix(" ") {
                        iconPath = String(iconPath.dropFirst())
                    }
                }
            }
        } catch {
        }
    }
    return (CupsShortNickname, iconPath, ipp2ppdCreated)
}


func getIconImage() {
    if selectedShortNickName == "Generic PostScript Printer" {
        appDelegate().printerIconButton.image = NSImage(named: "defaultprintericon")
        appDelegate().printerIconPathTextField.stringValue = ""
        return
    }

    if selectedShortNickName == "Generic PCL Laser Printer" {
        appDelegate().printerIconButton.image = NSImage(named: "defaultinkjetprintericon")
        appDelegate().printerIconPathTextField.stringValue = ""
        return
    }

    let cupsShortNicknameAndipp2Created = everyprintersArray.first{ $0.CupsPrinterName == selectedPrinter }?.Icon ?? ""
    if cupsShortNicknameAndipp2Created != "" {
        let printerIconPath = URL(fileURLWithPath: cupsShortNicknameAndipp2Created)
        if FileManager.default.fileExists(atPath: printerIconPath.path) {
            do {
                let imageData: Data = try Data(contentsOf: printerIconPath)
                appDelegate().printerIconButton.image = NSImage(data: imageData)
                appDelegate().printerIconPathTextField.stringValue = cupsShortNicknameAndipp2Created
            } catch {
                print("Unable to load data: \(error)")
            }
        } else {
            appDelegate().printerIconButton.image = NSImage(named: "defaultprintericon")
            print(cupsShortNicknameAndipp2Created)
        }
    } else {
        appDelegate().printerIconButton.image = NSImage(named: "defaultprintericon")
        appDelegate().printerIconPathTextField.stringValue = "No Icon path value in /etc/cups/ppd/\(selectedPrinter).ppd"
    }
}


func savePrinterIcon() {
    if appDelegate().printerIconPathTextField.stringValue == "No Icon path value in /etc/cups/ppd/\(selectedPrinter).ppd" || appDelegate().printerIconPathTextField.stringValue == "" {
        return
    }

    let dialog = NSSavePanel()
    dialog.showsResizeIndicator = true
    dialog.showsHiddenFiles = false
    dialog.canCreateDirectories = true

    let iconPathURL = URL(fileURLWithPath: everyprintersArray.first{ $0.CupsPrinterName == selectedPrinter }?.Icon ?? "")
    let iconPath = everyprintersArray.first{ $0.CupsPrinterName == selectedPrinter }?.Icon ?? ""
    let iconPathOnlyName = iconPathURL.lastPathComponent
    let iconPathOnlyNameExtension = iconPathURL.pathExtension

    dialog.nameFieldStringValue = "\(iconPathOnlyName).\(iconPathOnlyNameExtension)"

    if dialog.runModal() == NSApplication.ModalResponse.OK {
        if let result = dialog.url {
            let documentDirURL = URL(fileURLWithPath: result.path)

            if FileManager.default.fileExists(atPath: documentDirURL.path) {
                do {
                    try FileManager.default.removeItem(atPath: documentDirURL.path)
                } catch {
                    let info = NSAlert()
                    info.icon = NSImage(named: "Warning")
                    info.addButton(withTitle: "OK")
                    info.alertStyle = NSAlert.Style.informational
                    info.messageText = "Couldn't copy file"
                    info.informativeText = "Try with another name or check permissions for the source and destination"
                    info.runModal()
                }
            }

            do {
                try FileManager.default.copyItem(atPath: iconPath, toPath: documentDirURL.path)
            } catch {
                let info = NSAlert()
                info.icon = NSImage(named: "Warning")
                info.addButton(withTitle: "OK")
                info.alertStyle = NSAlert.Style.informational
                info.messageText = "Couldn't copy file"
                info.informativeText = "Try with another name or check permissions for the source and destination"
                info.runModal()
            }
        }
    }
}


func getAllPrinters() {
    var printers = ""
    printersArray.removeAll()
    everyprintersArray.removeAll()
    printersArrayTemp.removeAll()
    printerInfoArrayTemp.removeAll()
    selectedPrinter = ""
    printers = shell("SOFTWARE= LANG=C lpstat -s")
    printers = printers.replacingOccurrences(of: ": ", with: "::", options: [.regularExpression, .caseInsensitive])
    printers = printers.replacingOccurrences(of: "::", with: "|", options: [.regularExpression, .caseInsensitive])
    printers = printers.replacingOccurrences(of: "device for ", with: "", options: [.regularExpression, .caseInsensitive])
    var printersArrayTemp = printers.components(separatedBy: CharacterSet.newlines)
    printersArrayTemp.removeFirst()
    printersArrayTemp = printersArrayTemp.filter({ $0 != "" })

    printersArrayTemp.forEach {
        let printersArrayClean = String(($0.split(separator: "|").first!))
        printersArray += printersArrayClean.components(separatedBy: CharacterSet.newlines)
    }

    for everyprinter in printersArray {
        printersProtocolArray = printersArrayTemp
        printersProtocolArray.removeAll { !$0.contains(everyprinter) }

        printersProtocolArray.forEach {
            protocolandIp = String(($0.split(separator: "|").last!))
            printerprotcol = protocolandIp.components(separatedBy: "://")[0]
            ipaddress = protocolandIp.components(separatedBy: "://")[1]
        }

        var printerInfo = ""
        printerInfo = shell("SOFTWARE= LANG=C lpstat -lp '\(everyprinter)'")
        printerInfo = printerInfo.replacingOccurrences(of: "\t", with: "", options: [.regularExpression, .caseInsensitive])

        printerInfoArrayTemp = printerInfo.components(separatedBy: CharacterSet.newlines)

        printerInfoArrayTemp.forEach {
            if $0.hasPrefix("Interface:") { cupsppd = ($0.replacingOccurrences(of: "Interface: ", with: "", options: [.regularExpression, .caseInsensitive])) }
            if $0.hasPrefix("Description:") { printername = ($0.replacingOccurrences(of: "Description: ", with: "", options: [.regularExpression, .caseInsensitive])) }
            if $0.hasPrefix("Location:") { location = ($0.replacingOccurrences(of: "Location: ", with: "", options: [.regularExpression, .caseInsensitive])) }
        }

        printercard = (CupsPrinterName: everyprinter, CupsPPD: cupsppd, Printername: printername, ShortNickName: getShortNickName(CupsPPD: cupsppd).CupsShortNickname, Location: location, Protocol: printerprotcol, IP: ipaddress, Icon: getShortNickName(CupsPPD: cupsppd).iconPath, Ipp2ppdCreated: getShortNickName(CupsPPD: cupsppd).ipp2ppdCreated)

        everyprintersArray.append(printercard)
    }
}


func getAllPPDs() {
    let documentsPath = "/Library/Printers/PPDs/Contents/Resources"
    let url = URL(fileURLWithPath: documentsPath)
    let fileManager = FileManager.default

    if fileManager.fileExists(atPath: documentsPath) {
        let enumerator: FileManager.DirectoryEnumerator = fileManager.enumerator(atPath: url.path)!

        while let subFolders = enumerator.nextObject() as? String {
            if subFolders.hasSuffix(".lproj") {
                // skip pure locale folders
            } else {
                allPPDs += "\n/Library/Printers/PPDs/Contents/Resources/" + (subFolders)
            }
        }
        allPPDsArray = allPPDs.components(separatedBy: CharacterSet.newlines)
        allPPDsArray = allPPDsArray.filter({ $0 != "" })
    } else {
        return
    }
}


func getAllShortNickNameAndPrinterPPDs() {
    var ppdsAndShortnickname = ""
    if allPPDsArray.isEmpty {
        return
    }

    for ppd in allPPDsArray {
        var tempShortNickName = ""

        if ppd.hasSuffix(".gz") {
            tempShortNickName = shell("gzip -d <'\(ppd)' | tr '\\r\\n' '\\n'  | zgrep -som1 -E '\\*ShortNickName.+\"'")
        } else {
            tempShortNickName = shell("tr '\\r\\n' '\\n' <'\(ppd)' | zgrep -som1 -E '\\*ShortNickName.+\"'")
        }

        if tempShortNickName.contains("*ShortNickName:") {
            tempShortNickName = tempShortNickName.replacingOccurrences(of: "\\*ShortNickName:", with: "", options: [.regularExpression, .caseInsensitive])
            tempShortNickName = tempShortNickName.replacingOccurrences(of: "\n", with: "", options: [.regularExpression, .caseInsensitive])
            tempShortNickName = tempShortNickName.replacingOccurrences(of: "\t", with: "", options: [.regularExpression, .caseInsensitive])
            tempShortNickName = tempShortNickName.replacingOccurrences(of: "\"", with: "", options: [.regularExpression, .caseInsensitive])

            if tempShortNickName.hasPrefix(" ") {
                tempShortNickName = String(tempShortNickName.dropFirst())
            }

            ppdsAndShortnickname += "\(tempShortNickName),\(ppd)\n"
        }
    }

    do {
        let writeString = ppdsAndShortnickname.description
        try FileManager.default.createDirectory(atPath: "/Users/\(NSUserName())/Library/Application Support/PrinterSetup", withIntermediateDirectories: true, attributes: nil)
        try writeString.write(to: ppdListFilePath, atomically: true, encoding: String.Encoding.utf8)
    } catch {
        print(error)
    }

    getAllPPDfromtxtFile()
}


func getAllPPDfromtxtFile() {
    do {
        let readPPDListFile = try String(contentsOf: ppdListFilePath, encoding: String.Encoding.utf8)
        let cleanPPDListFile = readPPDListFile.replacingOccurrences(of: "\"", with: "", options: .caseInsensitive, range: nil)
        let cleanPPDListFileLines = cleanPPDListFile.split(separator: "\n")

        for line in cleanPPDListFileLines {
            var ppdsandshortnicknameFileTemp = [String]()
            ppdsandshortnicknameFileTemp.removeAll()
            ppdsandshortnicknameFileTemp = line.components(separatedBy: ",")
            let tempTuple = (ShortNickName: ppdsandshortnicknameFileTemp[0], PPD: ppdsandshortnicknameFileTemp[1])
            shortNickNameAndPPDsArray.append(tempTuple)
        }
    } catch {
        print(error)
    }
}


func sortPPDsArray() {
    let language = String((Locale.current.language.languageCode?.identifier ?? "en").prefix(2))
    let searchLproj = language + ".lproj"
    var currentIndex = 0
    for ppdPath in sortedPPDsArray {
        if ppdPath.contains(searchLproj) {
            sortedPPDsArray.remove(at: currentIndex)
            sortedPPDsArray.insert(ppdPath, at: 0)
            break
        }
        currentIndex += 1
    }
}


func countppdListFileLines() -> Int {
    var returnCount = 0
    do {
        let ppdListFileLines = try String(contentsOfFile: ppdListFile, encoding: String.Encoding.utf8)
        let ppdListFileLinesCount = ppdListFileLines.components(separatedBy: CharacterSet.newlines)
        returnCount = ppdListFileLinesCount.count - 1
    } catch {
        print(error)
    }
    return returnCount
}


func ppdsTXTfileExist() -> Bool {
    return FileManager.default.fileExists(atPath: ppdListFile)
}


// MARK: - Background PPD Indexing

func runBackgroundPPDindex() {
    DispatchQueue.global(qos: .userInteractive).async {
        getAllPPDs()

        if ppdsTXTfileExist() == true {
            if allPPDsArray.count == countppdListFileLines() {
                getAllPPDfromtxtFile()
            } else {
                getAllShortNickNameAndPrinterPPDs()
            }
        } else {
            getAllShortNickNameAndPrinterPPDs()
        }

        DispatchQueue.main.async {
            if allPPDsArray.isEmpty {
                let info = NSAlert()
                info.icon = NSImage(named: "Warning")
                info.addButton(withTitle: "OK")
                info.alertStyle = NSAlert.Style.informational
                info.messageText = "Couldn't find any PPDs to index"
                info.informativeText = """
                Make sure path exists at
                '/Library/Printers/PPDs/Contents/Resources'
                and contains some PPDs and try again
                """
                info.runModal()
            }

            if ppdsTXTfileExist() == false {
                let info = NSAlert()
                info.icon = NSImage(named: "Warning")
                info.addButton(withTitle: "OK")
                info.alertStyle = NSAlert.Style.informational
                info.messageText = "Couldn't find PPDs index file"
                info.informativeText = """
                Make sure file exists at
                '\(ppdListFile)'
                and contains some info and try again
                """
                info.runModal()
            }

            appDelegate().finalOutputTextField.string = ""
            appDelegate().spinner.stopAnimation(appDelegate())
            appDelegate().spinner.isHidden = true
        }
    }
}


// MARK: - Printer Selection and Refresh

func selectedPrinterFunction() {
    if appDelegate().printerslistPopup.titleOfSelectedItem != nil {
        selectedPrinter = appDelegate().printerslistPopup.titleOfSelectedItem ?? ""
    } else {
        return
    }

    if selectedPrinter.contains("[Choose a printer]") {
        clearEveryPrinterFields()
        appDelegate().finalOutputTextField.string = ""
        return
    } else {
        createprinterPPDsPopup()
        createcupsNameTextfield()
        createprinterNameTextField()
        createprinterLocationTextField()
        createPrinterProtocolPopup()
        createprinterIpaddressComboBox()
        selectedShortNickName = everyprintersArray.first{ $0.CupsPrinterName == selectedPrinter }?.ShortNickName ?? ""
        airPrintDriverIsUsed = (everyprintersArray.first{ $0.CupsPrinterName == selectedPrinter }?.Ipp2ppdCreated ?? false) as Bool
        getPrinterNameFromPPDs()
        getIconImage()
        generateFinalOutputTextField()
    }
}


func refreshPrinter() {
    appDelegate().finalOutputTextField.string = ""
    getAllPrinters()
    clearEveryPrinterFields()
    appDelegate().exportPopUp.selectItem(at: 0)
}


// MARK: - String Cleaning Helpers

func cleanCupsName(_ inputString: String) -> String {
    var outputString = ""
    if let regex = try? NSRegularExpression(pattern: "(\t|\\ |\\#|\\/)", options: .caseInsensitive) {
        outputString = regex.stringByReplacingMatches(in: inputString, options: [], range: NSRange(location: 0, length: inputString.count), withTemplate: "_")
    }
    return outputString
}

func cleanVersion(_ inputString: String) -> String {
    var outputString = ""
    if let regex = try? NSRegularExpression(pattern: "[^0-9.]", options: .caseInsensitive) {
        outputString = regex.stringByReplacingMatches(in: inputString, options: [], range: NSRange(location: 0, length: inputString.count), withTemplate: "")
    }
    return outputString
}

func identifierCheck() {
    if appDelegate().identifierTextField.stringValue == "" {
        appDelegate().identifierTextField.stringValue = "com.printersetup"
    }
}


// MARK: - CUPS Web Interface

func cupsCheckBox() {
    if statusCupsCheckbox == 1 {
        _ = shell("cupsctl WebInterface=yes")
        appDelegate().cupsURLbutton.isHidden = false
    } else {
        _ = shell("cupsctl WebInterface=no")
        appDelegate().enableCupsWebbutton.state = NSControl.StateValue.off
        statusCupsCheckbox = 0
        appDelegate().cupsURLbutton.isHidden = true
    }
}
