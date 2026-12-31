//
//  InstanceTableCellView.swift
//  Mastonaut
//
//  Created by Bruno Philipe on 25.05.19.
//  Mastonaut - Mastodon Client for Mac
//  Copyright © 2019 Bruno Philipe.
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//  GNU General Public License for more details.
//

import Cocoa
import CoreTootin

class InstanceTableCellView: NSTableCellView
{
	@IBOutlet private unowned var nameLabel: NSTextField!
	@IBOutlet private unowned var descriptionLabel: NSTextField!

	@IBOutlet private unowned var activeUserCountLabel: NSTextField!
	@IBOutlet private unowned var userCountLabel: NSTextField!
	@IBOutlet private unowned var versionLabel: NSTextField!
	@IBOutlet private unowned var signUpLabel: NSTextField!

	func set(instance: DirectoryService.Instance)
	{
		nameLabel.stringValue = instance.domain
		descriptionLabel.stringValue = instance.description.trimmingCharacters(in: .whitespacesAndNewlines)
		versionLabel.stringValue = instance.version
		userCountLabel.integerValue = instance.totalUsers
		activeUserCountLabel.integerValue = instance.lastWeekUsers
		signUpLabel.stringValue = instance.approvalRequired ? 🔠("instance.sign-up.approval") : 🔠("instance.sign-up.open")
	}
}
