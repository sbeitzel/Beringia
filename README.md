# Beringia

Beringia is a [Mastodon](https://joinmastodon.org) client for macOS 27 or newer, on Apple silicon.

It is an independent continuation of **Mastonaut**, created by @brunophilipe and
later developed by @chucker and other contributors. It is not affiliated with
or endorsed by them. Like Mastonaut, it is free software under the
[GNU GPL v3](COPYING).

## Install

Releases will be published on the
[Beringia page](https://www.coprosperitysphere.com/apps/Beringia). Version 1.0.0
is still in preparation.

Beringia does not import accounts or settings from Mastonaut, so you need to
sign in again.

## Support

[Report an issue](https://github.com/sbeitzel/Beringia/issues), or use the
[support page](https://mechadarwin.com/dms-calc-support/).

## 👩🏻‍🌾 Developers: Build

These are instructions for if you want to tinker with the code.

You need Xcode 27 or newer. Clone with `git clone --recurse-submodules`.

The app, project and main target are called Beringia, but the Swift module,
source folders and some supporting targets are still named Mastonaut.

### Setup

- You need [Tuist](https://tuist.dev). The version is pinned in `mise.toml`: install [mise](https://mise.jdx.dev)
(`brew install mise`), then run `mise trust` and `mise install` in the repo root.

- Copy the file `userspecific.template.xcconfig` to `userspecific.xcconfig`,
and open that file.

- Set `MASTONAUT_BUNDLE_ID_BASE` to a bundle ID for the app that works with
your Apple ID.

- Enter your Team ID instead of the `xxxxxxxxxx` next to `DEVELOPMENT_TEAM` (It
looks something like `74J34U3R6X`).

- In the repo root, run `tuist install` to fetch the packages, then
`tuist generate`, which opens `Beringia.xcworkspace` in Xcode.

- **Do not check in your changes to `userspecific.xcconfig`!**

That should be it.

### Bundle IDs

The bundle ID _base_ is used because the app consists of multiple projects,
which use an app group to share information. Given a `MASTONAUT_BUNDLE_ID_BASE`
of `com.example.beringia` and a `DEVELOPMENT_TEAM` of `ABCDEFGH`:

- the main app will be `com.example.beringia.mac`
- the macOS Sharing extension will be `com.example.beringia.mac.QuickToot`
- the Core Data database shared by the two above will be stored in
`~/Library/Group Containers/ABCDEFGH.com.example.beringia/Mastonaut/Mastonaut.sqlite`
- Keychain credentials will be prefixed `ABCDEFGH.com.example.beringia.keychain`

### Acknowledgments

The acknowledgments in the about box are currently built manually. If you add
dependencies, don't forget to edit one of the `*Acknowledgments` structs,
probably `SwiftPMAcknowledgements`.

### Pitfalls

- Make sure `MastodonKit` is fetched _as a git submodule_. (For example,
Xcode's git clone functionality seems to not do this!) This is a custom fork,
not a package available through SwiftPM or similar.

- The `.xcconfig` will auto-append `.mac` and other suffixes to the
`MASTONAUT_BUNDLE_ID_BASE`, so you should pick something like
`com.example.beringia` (replacing `com.example` with whatever reverse domain
name you have set up for your account).

- If you don't know your Team ID, go into _Signing & Capabilities_ in your
project and select your team, then your UI will show it under 'App Groups'.
Then revert the project file so it will use the setting from the `xcconfig` and
you don't have a lurking change in your checkout.

### Project Structure

The project you'll be working with is `Beringia.xcworkspace`. Keep in
mind this is effectively read-only: to preserve changes (other than, say,
adding files, which works through wildcards), you need to edit the
`Project.swift` instead, or `Tuist/Package.swift` for packages, and run
`tuist generate` again.

The main application is **Beringia**. Its sources are in `Mastonaut/`, and its
Swift module is still called `Mastonaut`.

**QuickToot** is a macOS app extension, specifically for sharing.

QuickToot and Beringia use **CoreTootin** as a common library. GUI code that's
required by both belongs here.

The underlying API client is largely implemented in (a custom fork of)
**MastodonKit**, which is referenced as a git submodule.

### Working on the Help

MastonautHelp uses https://github.com/chuckhoupt/jekyll-apple-help. Each page is authored in Markdown with some [Front Matter](https://jekyllrb.com/docs/front-matter/) metadata written in YAML.

When working on changes to the help, it's easiest to run:

```sh
source /opt/homebrew/opt/chruby/share/chruby/chruby.sh
source /opt/homebrew/opt/chruby/share/chruby/auto.sh
chruby ruby-3.1.3
cd MastonautHelp
jekyll serve --livereload
```

This will launch a web server with live reload capability. Open that in your browser, and saving one of the help files will cause the browser to refresh.
