# Changelog

## [Unreleased]

### Added

- The website compares four themes, copies Swift examples and links search results to the source.

## [0.1.0] - 2026-12-21

### Added

- Interactive theme comparison, component search, shared selection and disclosure behavior, optional surfaces and copyable examples.
- Searchable Swift type index, package installation instructions and contributor guides.

### Fixed

- Swift 6 toolchains with an older macOS SDK can build the same controls without the macOS 26 scroll edge API.
- The paste tests release their private pasteboards on the main actor across Swift 6 toolchains.
- Sample charts use relative range labels. The catalog links to settings and searchable menus.
- Apps can configure their own mention links and preview launch arguments.
