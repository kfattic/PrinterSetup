//
//  Keychain.swift
//  PrinterSetup
//
//  Created by Mikael Löfgren on 2024-12-18.
//  Copyright © 2024 Mikael Löfgren. All rights reserved.
//
//  Modified by Kurt Fattic on 2026-04-15 suggested by Claude
//  Changes: Removed force unwrap on label, added nil safety,
//           general code cleanup.
//

import Foundation
import AppKit

public func getAllKeyChainIdentityItems() -> [String] {

    let query: [String: Any] = [
        kSecClass as String: kSecClassIdentity,
        kSecReturnData as String: kCFBooleanTrue!,
        kSecReturnAttributes as String: kCFBooleanTrue!,
        kSecReturnRef as String: kCFBooleanTrue!,
        kSecMatchLimit as String: kSecMatchLimitAll
    ]

    var result: AnyObject?

    let lastResultCode = withUnsafeMutablePointer(to: &result) {
        SecItemCopyMatching(query as CFDictionary, UnsafeMutablePointer($0))
    }

    var values = [String]()

    if lastResultCode == noErr {
        let array = result as? Array<Dictionary<String, Any>>

        for item in array ?? [] {
            if let label = item[kSecAttrLabel as String] as? String,
               label.contains("Developer") {
                values.append(label)
            }
        }
    }

    return values
}


func createCertificatePopup() {

    let myIdentities = getAllKeyChainIdentityItems()
    var developerIdentitiesTemp = Set<String>()
    var developerIdentities = [String]()

    for items in myIdentities {
        let lastItems = items.components(separatedBy: ":").last!
        let lastItemsClean = String(lastItems.dropFirst())
        developerIdentitiesTemp.insert(lastItemsClean)
        developerIdentities = Array(developerIdentitiesTemp)
    }

    if developerIdentities.isEmpty == false {
        appDelegate().certificatePopUp.isEnabled = true
        appDelegate().certificatePopUp.removeAllItems()
        appDelegate().certificatePopUp.addItems(withObjectValues: developerIdentities)
        appDelegate().certificatePopUp.selectItem(at: 0)
    } else {
        appDelegate().certificatePopUp.addItems(withObjectValues: ["No Developer Certificates found"])
        appDelegate().signPKGButton.state = NSControl.StateValue.off
        statusCertificateCheckbox = 0
    }
}


func certificateCheckBox() {
    if statusCertificateCheckbox == 1 {
        createCertificatePopup()
    } else {
        appDelegate().signPKGButton.state = NSControl.StateValue.off
        statusCertificateCheckbox = 0
        appDelegate().certificatePopUp.removeAllItems()
        appDelegate().certificatePopUp.addItem(withObjectValue: "")
        appDelegate().certificatePopUp.selectItem(at: 0)
    }
}
