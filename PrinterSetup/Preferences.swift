//
//  Preferences.swift
//  PrinterSetup
//
//  Created by Mikael Löfgren on 2024-12-18.
//  Copyright © 2024 Mikael Löfgren. All rights reserved.
//
//  Modified by Kurt Fattic on 2026-04-15 suggested by Claude
//  Changes: Replaced try! force-unwrap in parsePlist() with proper
//           error handling to prevent crash on corrupt preferences,
//           general code cleanup.
//

import Foundation
import AppKit


public func createPlist() {

    struct Preferences: Codable {
        var versionnumber: String?
        var pkgidentifier: String?
        var devcertificate: String?
    }

    versionNumberRead = cleanVersion(appDelegate().versionTextField.stringValue)
    appDelegate().versionTextField.stringValue = versionNumberRead

    pkgIdentifierRead = appDelegate().identifierTextField.stringValue
    devCertificateRead = appDelegate().certificatePopUp.stringValue

    let preferences = Preferences(
        versionnumber: versionNumberRead,
        pkgidentifier: pkgIdentifierRead,
        devcertificate: devCertificateRead
    )

    let encoder = PropertyListEncoder()
    encoder.outputFormat = .xml

    do {
        let data = try encoder.encode(preferences)
        try data.write(to: plistPath)
    } catch {
        print("Failed to write preferences: \(error)")
    }
}


public func readPlist() {

    struct PreferencesRead: Decodable {
        private enum CodingKeys: String, CodingKey {
            case versionnumber, pkgidentifier, devcertificate,
                 choosencommandcolor, choosenvariablecolor
        }
        var versionnumber: String? = nil
        var pkgidentifier: String? = nil
        var devcertificate: String? = nil
        var choosencommandcolor: String? = nil
        var choosenvariablecolor: String? = nil
    }

    if FileManager.default.fileExists(atPath: plistFile) {

        func parsePlist() -> PreferencesRead? {
            do {
                let data = try Data(contentsOf: plistPath)
                let decoder = PropertyListDecoder()
                return try decoder.decode(PreferencesRead.self, from: data)
            } catch {
                print("Failed to read preferences: \(error)")
                return nil
            }
        }

        guard let readPlistValues = parsePlist() else {
            print("Preferences could not be loaded, using defaults.")
            return
        }

        if let version = readPlistValues.versionnumber {
            versionNumberRead = version
        }

        if let identifier = readPlistValues.pkgidentifier {
            pkgIdentifierRead = identifier
        }

        if let certificate = readPlistValues.devcertificate {
            devCertificateRead = certificate
        }

    } else {
        print("\(plistFile) not found.")
    }

    if versionNumberRead != "" {
        appDelegate().versionTextField.stringValue = versionNumberRead
    }

    if pkgIdentifierRead != "" {
        appDelegate().identifierTextField.stringValue = pkgIdentifierRead
    }

    if devCertificateRead != "" {
        appDelegate().certificatePopUp.removeAllItems()
        appDelegate().signPKGButton.state = NSControl.StateValue.on
        statusCertificateCheckbox = 1
        appDelegate().certificatePopUp.addItem(withObjectValue: devCertificateRead)
        appDelegate().certificatePopUp.selectItem(withObjectValue: devCertificateRead)
    }
}
