# What's New

A release's "What's New" panel: one entry in `WhatsNewCatalog`
(`Services/WhatsNew/WhatsNewCatalog.swift`), drawn by `WhatsNewPanel`
(`Views/WhatsNew/`). `WhatsNewLayout.make` picks the layout from the entry's
counts: the bento grid (two to five features), one full-width tile (with or
without notes), or a short notes-only sheet.

## When it shows

`WhatsNewEligibility` decides at launch: onboarding complete, the splash
gone, nothing else on screen or due (the update-trial sheet, the access
check, Home's trial-end paywall, any presented controller), and a catalog
entry at or below the app version that is newer than `whatsNewLastSeenVersion`.
Dismissing the launch panel writes the current version there. Fresh installs
are seeded with their own version, so they never see it. The real app is
3.0 and so is the only entry, so an install updated from 2.x sees it once.

Settings > More has a "What's new" row (`#settingsWhatsNewRow`) when an entry
exists at or below the app version. It reopens that entry with Done and does
not touch the seen version.

Under the Continue or Done button sits a quiet "Rate Pillie" link
(`#whatsNewRatePillie`, ADR 0010). It opens the App Store on Pillie's review
sheet and sends `rate_pillie_tapped` with `source=whats_new`. The footer's
padding was trimmed for it so the launch panel still fits one iPhone 17 Pro
screen, with about 2 pt to spare. When the page does not fit, the scrolling
layout carries `#whatsNewScrolls` and a hairline tops the footer.

## The garden tile

The garden tile's picture is `WhatsNewGardenShelves` (`Views/WhatsNew/`): shelves of
grown plants in pots, two pots across in a narrow tile and four in a wide one,
dropping shelves where the tile is short. `WhatsNewGardenPictures` draws each
size once with the garden's own board, pots and plant engine, a plant a frame
after the panel is up, and keeps it, so the picture fades in a moment after the
panel and no plant ever runs there. Wait a second after `#whatsNewTile.garden`
before a shot. The tile opens the Garden tab with `GardenEvent.OpenSource.whatsNew`.

## Tiles that open Settings

The `sounds` tile (Plus only) and the `missed-dose` tile both close the panel,
switch to the Settings tab, and open something inside it: the reminder sound
sheet (`sounds`) or the missed dose page (`missed-dose`, the same open the HELP
row's `settingsMissedDoseRow` does). `SettingsPendingDestination`
(`Services/SettingsPendingDestination.swift`) holds the request until
`SettingsView` is on screen, the way `IncomingSoundFile` holds an opened sound
file, so a cold Settings tab (never opened this run) still receives it. Without
Plus, `sounds` shows the Plus tag and opens the paywall instead
(`WhatsNewPanel.tile`). With the missed dose switch off in Debug, the
`missed-dose` tile closes the panel and lands on Settings with nothing open.

## Debug link

`pillie://debug/whats-new` (`PillieApp.swift`, fixtures in
`WhatsNewDebugFixtures.swift`):

- `version=3.0|off` runs the app as that marketing version. Relaunch for the
  launch check to see it.
- `seen=clear|<version>` sets the last seen version.
- `release=launch|two|single-notes|single|notes|five|six|plus` puts that panel
  up now; `button=done` opens it the way Settings does. This never marks it seen.

## Flows

- `whats-new.flow`: every layout, the garden tile opening the Garden tab
  (`app.log` holds `garden_opened` with `source=whats_new`), the missed-dose
  tile opening the missed dose page (on a cold Settings tab), the sounds tile
  opening the reminder sound sheet, a tile that opens History, the Plus tag and
  upsell for a free user, and German. The five-tile panel scrolls
  (`#whatsNewScrolls`). Then the garden tile with the garden
  hidden (the panel closes and Home stays, because there is no Garden tab to
  open) and without Plus (the locked garden).
- `rate-pillie.flow`: the Rate Pillie link under the button in English,
  German and French (no `#whatsNewScrolls`: the panel still fits), and the Settings
  row. Tapping the link leaves the app; `app.log` holds `rate_pillie_tapped`.
- `whats-new-launch.flow`: the panel on a real launch once, not on the next
  launch, the Settings row reopening with Done, the row hidden on a 2.2.3 build, and
  the AccessibilityL text size.

## Ids

`#whatsNewPanel`, `#whatsNewClose` (Continue or Done), `#whatsNewRatePillie`, `#whatsNewNotes`,
`#whatsNewTile.<feature id>` (`garden`, `new-look`, `sounds`, `missed-dose`,
`history`, `follow-ups`).

## Not reachable here

- An iPhone SE height. The harness pins one iPhone 17 Pro simulator, so the
  short-screen layout (compact row, 32 pt headline) is not driven by a flow.
