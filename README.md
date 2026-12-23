# W-9 Form & 1099 Tax Forms PDF (iPhone)

The free iPhone app of [LLCformation.cc](https://llcformation.cc) that fills in the IRS's own small-business forms and leaves nothing to look up:

- **W-9**: who is being paid decides whose name, which box and whose number. Sign it with a finger, then send the PDF.
- **W-8BEN**: the W-9's counterpart for people who are not US citizens or residents.
- **1099-NEC**: says first whether a payment needs one, for the IRS and for the person's state, then makes the contractor's copies.
- **SS-4**: the application for an EIN, for owners abroad without an SSN.
- **2553**: the S corporation election, with the last day to send it and the fax number for the company's state.

Native SwiftUI, iOS 16 and later. No account, no ads, no tracking, no network calls: every form is filled in on the phone and kept there, encrypted by iOS while it is locked.

## How it works

`Resources/engine.js` is the same code that fills in the forms on llcformation.cc ([W-9](https://llcformation.cc/w-9-form), [W-8BEN](https://llcformation.cc/w-8ben-form), [1099-NEC](https://llcformation.cc/form-1099-nec), [SS-4](https://llcformation.cc/form-ss-4-generator), [2553](https://llcformation.cc/form-2553)), bundled for JavaScriptCore. It describes each screen, takes each answer and writes the PDF with [pdf-lib](https://pdf-lib.js.org). `Resources/Forms` holds the blank forms from irs.gov. SwiftUI draws the rest.

LLCformation.cc is not a government agency and is not affiliated with the IRS. Nothing in the app is tax or legal advice.

## Build

`brew install xcodegen && swift scripts/make-icon.swift Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png && xcodegen generate`, then open `TaxForms.xcodeproj`. Every push builds an unsigned `.ipa` and the App Store screenshots on GitHub Actions; `check` taps through the app in a simulator.
