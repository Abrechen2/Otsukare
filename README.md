# Otsukare

Working hours, overtime and vacation days for iPhone, with vacation credits and automatic entries by location.

*Otsukare* (お疲れ) is Japanese for "good work, see you tomorrow". Everything stays on the device: no account, no server, no ads, no tracking. German UI with an English translation.

<p>
  <img src="docs/images/month.png" width="220" alt="Month list">
  <img src="docs/images/vacation.png" width="220" alt="Vacation account with a credit">
  <img src="docs/images/location.png" width="220" alt="Automatic entries by location">
</p>

## Features

- **Month list and quick entry** — one-tap workdays and vacation, templates, a stamping card with a running timer. Target hours per weekday are frozen per day, so later changes never rewrite past days.
- **Overtime account** — initial balance, year overview with chart, every number traceable line by line ([how it is calculated](docs/calculation.md)).
- **Vacation account with credits** — whole or half extra vacation days for single days, such as a weekend assignment or a travel day; the day then counts as no overtime. Quick booking skips weekends and public holidays (German states, Austria, Switzerland, own free days).
- **Automatic entries by location** — arriving at and leaving the office are recorded in the background; short stays are ignored and odd days are flagged "Unsicher" for you to confirm.
- **Export and backup** — PDF and CSV per month, year or category, a Shortcuts action for the monthly report, automatic JSON backup to a folder of your choice (e.g. iCloud Drive), import from *myTime – Zeiterfassung*.

An optional [working-time documentation mode](docs/arbzg-mode.md) checks days against the German Working Time Act (ArbZG) and builds a monthly statement. It is off by default and not legal advice.

## Get it

[Otsukare on the App Store](https://apps.apple.com/de/app/otsukare/id6825458142) — free, iOS 17 or later. To build it yourself, see [docs/development.md](docs/development.md).

## Links

[Website](https://www.abrechen2.de/apps/otsukare/) · [Privacy (DE)](https://www.abrechen2.de/apps/otsukare/datenschutz/) · [Privacy (EN)](https://www.abrechen2.de/en/apps/otsukare/privacy/) · [Support](https://www.abrechen2.de/en/apps/otsukare/support/) · [Changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md)

Free of charge; if it saves you time, you can support it with [a small donation](https://www.paypal.com/donate/?hosted_button_id=W3MA5RQWWJS2U).

## Licence

Source code under the [Mozilla Public License 2.0](LICENSE). The name "Otsukare" and the app icon are not covered; please use your own name and icon for a published fork.

<a href="https://www.abrechen2.de/en/">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/wordmark-dark.svg">
    <img src="docs/images/wordmark-light.svg" width="140" alt="abrechen2">
  </picture>
</a>

A project by [abrechen2](https://www.abrechen2.de/en/).
