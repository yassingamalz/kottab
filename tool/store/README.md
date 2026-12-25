# Store images

Redraws `store/images/` from the current screens, with invented demo data. From the project root:

```
flutter test tool/store/shots_test.dart   # the screens, into build/store/
node tool/store/compose.js                # frames and titles (needs Node and Playwright with Chromium)
```

Titles are at the top of `compose.js`; keep them equal to the list at the end of `store/listing.md`.
`icon-512.png` is not redrawn: it is the app icon with its background carried to the corners, because
Google Play rounds them itself.
