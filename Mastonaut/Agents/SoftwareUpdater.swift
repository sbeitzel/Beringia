//
//  SoftwareUpdater.swift
//  Mastonaut
//

import Foundation
import Sparkle

/// Owns the Sparkle updater. Debug builds never start it, so they don't replace themselves with a release.
final class SoftwareUpdater
{
	#if DEBUG
	private static let startsUpdater = false
	#else
	private static let startsUpdater = true
	#endif

	private let controller = SPUStandardUpdaterController(startingUpdater: startsUpdater,
	                                                      updaterDelegate: nil,
	                                                      userDriverDelegate: nil)

	var canCheckForUpdates: Bool
	{
		return SoftwareUpdater.startsUpdater && controller.updater.canCheckForUpdates
	}

	var automaticallyChecksForUpdates: Bool
	{
		get { return controller.updater.automaticallyChecksForUpdates }
		set { controller.updater.automaticallyChecksForUpdates = newValue }
	}

	func checkForUpdates(_ sender: Any?)
	{
		controller.checkForUpdates(sender)
	}
}
