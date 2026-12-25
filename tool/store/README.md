# Store images

Redraws `store/images/` from the current screens, with invented demo data. From the project root:

```
flutter test tool/store/shots_test.dart   # the screens, into build/store/
node tool/store/compose.js                # frames and titles (needs Node and Playwright with Chromium)
```

Titles are at the top of `compose.js`; keep them equal to the list at the end of `store/listing.md`.
`icon-512.png` is not redrawn: it is the app icon with its background carried to the corners, because
Google Play rounds them itself.

# Store video

About 37 seconds, 1920×1080, silent: the real screens in motion, same demo data (`demo.dart`). The result
is `build/store/kottab-store-video.mp4`; it is not committed, because Google Play takes a YouTube link.

```
flutter test tool/store/video_test.dart   # records the screens, frame by frame
node tool/store/video_layers.js           # titles, background, phone frame (Node, Playwright)
python3 tool/store/video.py               # edits the video (Pillow, ffmpeg)
```
