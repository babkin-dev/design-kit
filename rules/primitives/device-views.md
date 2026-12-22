# Device views (`DeviceCards`, `DeviceDetail`)

Map a device’s readings into `DeviceSummary`, `DeviceVitals`, `DeviceSparks` and `DeviceHistoryGrid`.
The host supplies the device list, folders and icons. The library draws the cards and history charts.

- **Cards.** Each machine fills a column. Use a minimum of 320 pt and share the
  remaining width equally. A single card keeps one column on wide screens.
  The machine's icon on the neutral tile, its name and platform, then on the
  right either "Seen just now" or one triangle for a problem, and the chevron that opens it. The problem is
  offline in the failed tone, pressure in its tone, or an old report in grey; its words are the tooltip,
  so every card is one size. Then CPU, Memory and Temp, each a `meterFont` figure beside a `Sparkline` of
  its last 15 minutes in its own series colour (CPU the chart blue, Memory sage, Temp clay), and one quiet
  `bolt` line of power and battery. A machine with no readings keeps those rows hidden and opens nothing.
  An app may lay a control over the icon (`accessory`); a click anywhere else opens the device.
- **Device page.** An old report's notice, the Reporting strip (green while the service heard the device, grey
  where it said it was asleep or off, red where nothing arrived and nothing explains it, the newest bucket
  faint while it fills, with the same facts in words), then the charts in the device menu's order: CPU,
  Memory, Temperature, Power (only for a Mac that reports it), Disk, Swap, Network, up to three side by
  side. The range (15m, 1h, Day, Week, Month) is the app's toolbar control, or `DeviceHeading` where the
  page has no toolbar title. The previous range stays, dimmed, while the chosen one loads.
- **One verdict.** What macOS says decides Memory (pressure level) and Temperature (thermal state); used
  percent and °C are the fallbacks; swap only raises memory that is already elevated; a battery at 10% or
  less on battery is low (`DeviceVitals.condition`). The condition is the card's triangle and a chart's
  reading line, never a coloured figure or a second status.
- **Missing is not zero.** A figure no report carried is "—"; a bucket with no reading is a gap in a
  sparkline or a chart, never zero and never bridged. A report older than 15 minutes (`DeviceFreshness`)
  is information, not pressure. While the app cannot reach its server, cards keep their last readings and
  the page's own notices stay quiet: the app says it once.
