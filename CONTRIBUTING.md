# Contribute to DesignKit

Open an issue with a concrete example. What did you try, what happened and what did you expect? Include the Swift and OS versions. Use synthetic data in screenshots, tests and logs.

For a new control, include a catalog example and describe keyboard navigation, VoiceOver labels and disabled behavior. Attach light and dark captures at a narrow width. A design proposal with a sketch and a use case is welcome before you write Swift.

Start a short branch and make one focused change. Run these commands from the repository root on a Mac.

```sh
swift test
python3 scripts/build.py --check
swift run DesignKitPreview
python3 scripts/catalog.py --check
```

Run `python3 scripts/catalog.py` after changing public declarations. Include the updated index and describe any compatibility implications in the pull request. Add a short entry under Unreleased in CHANGELOG.md.

Only submit work you can share under the [MIT license](LICENSE). Use [private reporting](SECURITY.md) for security issues.
