# Slab Watch for iPhone

[![CI](https://github.com/chasebak/slab-watch-ios/actions/workflows/ci.yml/badge.svg)](https://github.com/chasebak/slab-watch-ios/actions/workflows/ci.yml)

Scan a graded trading card (a "slab") and see at once what you paid and what price to take for it.
It keeps working with no connection and syncs later.

<p align="center">
  <a href="docs/demo.mp4"><img src="docs/demo.gif" width="300" alt="Demo: scan a slab, see its price ladder, lose the server, add and sell a slab offline, then sync"></a>
</p>

<p align="center"><a href="docs/demo.mp4">Full-quality video</a> · every card, cert and price is made up</p>

**In the video:** scan a slab on the list → try a sale price → the server goes away → scan a new slab and its label fills the form →
sell it offline → the server comes back and both changes sync.

This is a small public edition of an app I use in my own card business. The private app has much more in it, along with real
purchase and partner data, so this edition has made-up cards and a stand-in server inside the phone.

## What to look at

| Part | What it does | Code |
|---|---|---|
| Label reading | Turns the text Apple's Vision framework finds on a label into card name, number, grade and cert. A field that is not clearly read stays empty. | [`LabelParser.swift`](SlabWatch/Core/LabelParser.swift) |
| Cert picking | Finds the cert in a live camera view and accepts it only after three matching looks in a row | [`LabelCertPicker.swift`](SlabWatch/Core/LabelCertPicker.swift) |
| Offline-first sync | Saves each edit on the phone first, then sends it from an outbox. A change sent twice counts once. | [`SlabStore.swift`](SlabWatch/Core/SlabStore.swift) |
| Money | Works in whole cents only: price ladder, buy check, and a lot price split to the exact cent | [`Pricing.swift`](SlabWatch/Core/Pricing.swift), [`LotSplit.swift`](SlabWatch/Core/LotSplit.swift) |
| Screens | SwiftUI and VisionKit | [`Scan`](SlabWatch/Scan), [`Views`](SlabWatch/Views) |

The label, cert, language, date, money and lot-split rules come from the private app with only comments and unused parts changed.
The screens, the store and the shorter pricing file were written for this edition.

## Run it

You need a Mac with Xcode 16 or later. No account or key is needed.

1. Open `SlabWatch.xcodeproj`.
2. Pick an iPhone simulator and press Run.

The simulator has no camera, so the Scan tab shows made-up slabs to swipe through. "Scan this slab" draws the label to a picture and reads
that picture with the same text recognition the camera path uses. On a real iPhone (choose your own signing team) the live camera
opens once camera access is allowed.

## Tests

```bash
swift test
```

This runs 53 tests of the rules, with no simulator. Three more tests drive the app itself in the simulator (Product → Test in Xcode). The video is a
recording of one of them, [`DemoTourTests`](SlabWatchUITests/DemoTourTests.swift).

## Limits

- The demo starts over at each launch.
- The label rules are written for the layout of PSA labels. For other graders only the grader and cert are read.
- Not connected to PSA or any other grading company.

Built by directing Claude Code agents. MIT license.
