//
//  AppDelegate.swift
//  PrinterSetup
//
//  Created by Mikael Löfgren on 2024-12-18.
//  Copyright © 2024 Mikael Löfgren. All rights reserved.
//
//  Modified by Kurt Fattic on 2026-04-15 suggested by Claude
//  Changes: Replaced deprecated @NSApplicationMain with @main,
//           moved applicationSupportsSecureRestorableState to class
//           level and set to true, removed exit(0) from
//           applicationWillTerminate, general code cleanup.
//

import Cocoa
import AppKit

@main
class AppDelegate: NSObject, NSApplicationDelegate {

    @IBOutlet var spinner: NSProgressIndicator!
    @IBOutlet weak var window: NSWindow!
    @IBOutlet var printerslistPopup: NSPopUpButton!
    @IBOutlet var finalOutputTextField: NSTextView!
    @IBOutlet var printerPPDPopup: NSPopUpButton!
    @IBOutlet var cupsNameTextfield: NSTextField!
    @IBOutlet var printerNameTextField: NSTextField!
    @IBOutlet var printerLocationTextField: NSTextField!
    @IBOutlet var printerProtocolPopup: NSPopUpButton!
    @IBOutlet var printerIpaddressComboBox: NSComboBox!
    @IBOutlet weak var printerIconButton: NSButton!
    @IBOutlet weak var printerIconPathTextField: NSTextField!
    @IBOutlet var exportPopUp: NSPopUpButton!

    @IBOutlet var printerIPmenu: NSMenuItem!
    @IBOutlet var preferencesWindow: NSView!

    // Preferences
    @IBOutlet var versionTextField: NSTextField!
    @IBOutlet var identifierTextField: NSTextField!
    @IBOutlet var signPKGButton: NSButton!
    @IBOutlet var certificatePopUp: NSComboBox!
    @IBOutlet var commandColor: NSColorWell!
    @IBOutlet var variableColor: NSColorWell!
    @IBOutlet var enableCupsWebbutton: NSButton!
    @IBOutlet var cupsURLbutton: NSButton!


    // MARK: - Preference Actions

    @IBAction func versionFieldSender(_ sender: NSTextField) {
        createPlist()
    }

    @IBAction func identifierFieldSender(_ sender: NSTextField) {
        identifierCheck()
        createPlist()
    }

    @IBAction func signPKGButtonPressed(_ sender: NSButton) {
        statusCertificateCheckbox = sender.state.rawValue
        certificateCheckBox()
        createPlist()
    }

    @IBAction func commandColorSender(_ sender: NSColorWell) {
        selectedCommandColor = sender.color
        generateFinalOutputTextField()
    }

    @IBAction func variabelColorSender(_ sender: NSColorWell) {
        selectedVariableColor = sender.color
        generateFinalOutputTextField()
    }

    @IBAction func enableCupsWebInterface(_ sender: NSButton) {
        statusCupsCheckbox = sender.state.rawValue
        cupsCheckBox()
    }

    @IBAction func openCupsWebInterface(_ sender: Any) {
        if let url = URL(string: "http://127.0.0.1:631") {
            NSWorkspace.shared.open(url)
        }
    }


    // MARK: - Export Actions

    @IBAction func lookupPrinterIp(_ sender: NSMenuItem) {
        lookupDNSSDtoIP()
    }

    @IBAction func noPayloadPkg(_ sender: Any) {
        exportAsPkg()
    }

    @IBAction func munkiPkgInfo(_ sender: Any) {
        exportAsMunkiPkgInfo()
    }

    @IBAction func outputAsPrinter(_ sender: Any) {
        addOutputAsPrinter()
    }

    @IBAction func refreshPrinterList(_ sender: Any) {
        refreshPrinter()
    }

    @IBAction func selectedPrinterSender(_ sender: NSPopUpButton) {
        selectedPrinterFunction()
    }

    @IBAction func selectedPPDsender(_ sender: Any) {
        generateFinalOutputTextField()
    }

    @IBAction func selectedCupsNameSender(_ sender: Any) {
        generateFinalOutputTextField()
    }

    @IBAction func selectedPrinterNameSender(_ sender: Any) {
        generateFinalOutputTextField()
    }

    @IBAction func selectedPrinterLocationSender(_ sender: Any) {
        generateFinalOutputTextField()
    }

    @IBAction func selectedProtocolSender(_ sender: Any) {
        generateFinalOutputTextField()
    }

    @IBAction func selectedPrinterIpSender(_ sender: Any) {
        generateFinalOutputTextField()
    }

    @IBAction func printerIconSender(_ sender: Any) {
        savePrinterIcon()
    }


    // MARK: - App Lifecycle

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        return true
    }

    func applicationDidFinishLaunching(_ aNotification: Notification) {
        appDelegate().finalOutputTextField.textStorage?.append(
            NSAttributedString(string: "Before start we need to index all your PPD files...This message will self-destruct when done")
        )
        appDelegate().spinner.isHidden = false
        self.spinner.startAnimation(self)
        runBackgroundPPDindex()
        getAllPrinters()
        clearEveryPrinterFields()
        readPlist()
    }

    func applicationWillTerminate(_ aNotification: Notification) {
        createPlist()
        if FileManager.default.fileExists(atPath: "/tmp/PrinterSetup") {
            try? FileManager.default.removeItem(atPath: "/tmp/PrinterSetup")
        }
    }

}
