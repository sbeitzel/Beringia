//
//  Appearance.swift
//  Mastonaut
//
//  Created by Sören Kuklau on 18.11.22.
//  Copyright © 2022 Bruno Philipe. All rights reserved.
//

import SwiftUI
import CoreTootin

struct AppearancePreferencesView: View {
	@State var appearance: MastonautPreferences.Appearance
	@State var automaticallyChecksForUpdates: Bool
	var setAutomaticallyChecksForUpdates: (Bool) -> Void = { _ in }

	// These match the constraints of the rows above this view in Preferences.storyboard.
	let columns = [
		GridItem(.fixed(240), spacing: 12, alignment: .trailing),
		GridItem(.fixed(378), alignment: .leading),
	]
	
    var body: some View {
		LazyVGrid(columns: columns, spacing: 20) {
			Text("Appearance:")
			
			Picker("", selection: $appearance) {
				Text("System Default").tag(MastonautPreferences.Appearance.auto)
				Text("Light").tag(MastonautPreferences.Appearance.light)
				Text("Dark").tag(MastonautPreferences.Appearance.dark)
			}
			.pickerStyle(.radioGroup)
			.horizontalRadioGroupLayout()
			.padding(.horizontal, -8)

			Text("Updates:")

			Toggle("Check for updates automatically", isOn: $automaticallyChecksForUpdates)
		}
		.onChange(of: appearance) { newValue in
			Preferences.appearance = newValue
		}
		.onChange(of: automaticallyChecksForUpdates) { newValue in
			setAutomaticallyChecksForUpdates(newValue)
		}
	}
}

struct AppearancePreferencesView_Previews: PreviewProvider {
    static var previews: some View {
		AppearancePreferencesView(appearance: .dark, automaticallyChecksForUpdates: true)
    }
}
