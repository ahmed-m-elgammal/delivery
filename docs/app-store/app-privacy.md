# App Privacy answers

App Store Connect → **App Privacy**. These answers are not localized; they appear
on every storefront.

The questionnaire has three parts: whether the app collects data, whether any of
it is used for tracking, and then one entry per data type.

## The three headline answers

| Question | Answer |
| --- | --- |
| Do you or your third-party partners collect data from this app? | **Yes** |
| Do you use data for tracking? | **No** |
| Data used to track you | none |

**No tracking, and it is not a close call.** The app carries no advertising
identifier, no attribution SDK and no third-party analytics; Firebase Analytics is
switched off in `GoogleService-Info.plist`, and there is no ATT prompt because
there is nothing to prompt for (5.1.2(i)). Policy section 14 says the same in the
customer's words.

## Data types

Every row is "collected": transmitted off the device and kept beyond the request
that carried it. "Linked" means tied to the account, which all of it is, because
everything here exists to deliver an order to a person.

| Data type | Linked | Tracking | Purpose | What it is in this app | Policy |
| --- | --- | --- | --- | --- | --- |
| Contact Info → **Name** | Yes | No | App Functionality | The name Apple or Google returns at sign-in, editable in the profile | §2 |
| Contact Info → **Email Address** | Yes | No | App Functionality | The address the identity provider returns; shown on the profile, never used for marketing | §2 |
| Contact Info → **Phone Number** | Yes | No | App Functionality | The mobile number the customer types, and the contact number on each saved address; the rider calls it | §2, §6 |
| Contact Info → **Physical Address** | Yes | No | App Functionality | Saved delivery addresses: label, address text, floor, flat, landmark, note | §2, §9 |
| Location → **Precise Location** | Yes | No | App Functionality | The map pin of a delivery address, and the device position read once when the customer taps "use my current location" | §2, §4 |
| User Content → **Other User Content** | Yes | No | App Functionality | The order note, and the note and landmark on an address | §2 |
| User Content → **Customer Support** | Yes | No | App Functionality | What the customer writes when they use the support link; it arrives by WhatsApp and is kept to answer it | §2, §9 |
| Purchases → **Purchase History** | Yes | No | App Functionality | Orders, their items, totals and status history | §2, §9 |
| Identifiers → **User ID** | Yes | No | App Functionality | The account id, and the Apple or Google subject behind it | §2 |
| Identifiers → **Device ID** | Yes | No | App Functionality | The Firebase Cloud Messaging token registered for the phone, so a status change can reach it | §2, §5 |

### Data types that are not collected, and why

| Data type | Answer | Why |
| --- | --- | --- |
| Financial Info (all) | Not collected | Cash only. No card, no bank, no wallet, no in-app purchase. There is no payment code in the app at all. |
| Health & Fitness | Not collected | No health features, no HealthKit |
| Contacts | Not collected | No contacts API is linked or called |
| Photos or Videos, Audio Data | Not collected | No camera, no picker, no microphone. `Info.plist` carries no camera, photo or microphone usage string, which matches the code. |
| Browsing History | Not collected | No browser and no web view |
| Search History | Not collected | The search text is sent to answer that one search and is not stored, not shown back and not used to build a profile. **Check before submitting:** if the Supabase project keeps statement logs long enough to read a query back, declare Search History instead; the answer follows the retention, not the intent. |
| Diagnostics (crash, performance, other) | Not collected | No crash reporter and no analytics SDK. The app has no diagnostics upload path. |
| Usage Data (product interaction, advertising data, other) | Not collected | No event logging. The cart, the language and the notification switch stay on the phone. |
| Sensitive Info | Not collected | Nothing of the kind is asked for or stored |
| Surroundings, Body | Not collected | No AR, no motion or hand tracking |

## Third-party partners, and what they collect

App privacy answers must cover the SDKs in the binary, not just the app's own
code. What is in this build:

| Partner | Why | What it means for the label |
| --- | --- | --- |
| **Supabase** | database, sign-in, the orders and catalog functions | Everything in the table above lands here. It is the app's own backend, so it is already described by these answers. |
| **Firebase Cloud Messaging** (Google) | order status pushes | The FCM installation and token are the **Device ID** row. Firebase Analytics, Crashlytics and Performance are not enabled (`GoogleService-Info.plist`). |
| **Sign in with Apple** (Apple) | sign-in | Returns the name and email in the first two rows. Apple's own handling is Apple's to declare, not this app's. |
| **Google Sign-In** | the alternative sign-in | Returns the same name and email. Its SDK ships its own privacy manifest, which declares the data it collects. |
| **No one else** | | No ad network, no attribution SDK, no map provider (the map is drawn from tiles Marketak serves itself), no analytics |

## The privacy manifest

### State today

There is **no `PrivacyInfo.xcprivacy` in the repo**. The audit (P25) says the same,
and whether one is required for the app itself depends on which SDK manifests come
in with the IPA and which required-reason APIs the app calls directly. That
question is settled by inspecting a built IPA, not by reading the repo.

### What the app's own manifest must say

The app calls `NSUserDefaults` through `shared_preferences` (the saved cart,
`PrefsCartStore`, the language choice, the seen-offer flag, the notification
switch). That is a required-reason API and it is the app's own call, not an SDK's,
so it has to be declared by the app.

Add `app/ios/Runner/PrivacyInfo.xcprivacy`, and add it to the Runner target's
Copy Bundle Resources, with this content:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>NSPrivacyTracking</key>
	<false/>
	<key>NSPrivacyTrackingDomains</key>
	<array/>
	<key>NSPrivacyCollectedDataTypes</key>
	<array>
		<dict>
			<key>NSPrivacyCollectedDataType</key>
			<string>NSPrivacyCollectedDataTypeName</string>
			<key>NSPrivacyCollectedDataTypeLinked</key>
			<true/>
			<key>NSPrivacyCollectedDataTypeTracking</key>
			<false/>
			<key>NSPrivacyCollectedDataTypePurposes</key>
			<array>
				<string>NSPrivacyCollectedDataTypePurposeAppFunctionality</string>
			</array>
		</dict>
		<dict>
			<key>NSPrivacyCollectedDataType</key>
			<string>NSPrivacyCollectedDataTypeEmailAddress</string>
			<key>NSPrivacyCollectedDataTypeLinked</key>
			<true/>
			<key>NSPrivacyCollectedDataTypeTracking</key>
			<false/>
			<key>NSPrivacyCollectedDataTypePurposes</key>
			<array>
				<string>NSPrivacyCollectedDataTypePurposeAppFunctionality</string>
			</array>
		</dict>
		<dict>
			<key>NSPrivacyCollectedDataType</key>
			<string>NSPrivacyCollectedDataTypePhoneNumber</string>
			<key>NSPrivacyCollectedDataTypeLinked</key>
			<true/>
			<key>NSPrivacyCollectedDataTypeTracking</key>
			<false/>
			<key>NSPrivacyCollectedDataTypePurposes</key>
			<array>
				<string>NSPrivacyCollectedDataTypePurposeAppFunctionality</string>
			</array>
		</dict>
		<dict>
			<key>NSPrivacyCollectedDataType</key>
			<string>NSPrivacyCollectedDataTypePhysicalAddress</string>
			<key>NSPrivacyCollectedDataTypeLinked</key>
			<true/>
			<key>NSPrivacyCollectedDataTypeTracking</key>
			<false/>
			<key>NSPrivacyCollectedDataTypePurposes</key>
			<array>
				<string>NSPrivacyCollectedDataTypePurposeAppFunctionality</string>
			</array>
		</dict>
		<dict>
			<key>NSPrivacyCollectedDataType</key>
			<string>NSPrivacyCollectedDataTypePreciseLocation</string>
			<key>NSPrivacyCollectedDataTypeLinked</key>
			<true/>
			<key>NSPrivacyCollectedDataTypeTracking</key>
			<false/>
			<key>NSPrivacyCollectedDataTypePurposes</key>
			<array>
				<string>NSPrivacyCollectedDataTypePurposeAppFunctionality</string>
			</array>
		</dict>
		<dict>
			<key>NSPrivacyCollectedDataType</key>
			<string>NSPrivacyCollectedDataTypeOtherUserContent</string>
			<key>NSPrivacyCollectedDataTypeLinked</key>
			<true/>
			<key>NSPrivacyCollectedDataTypeTracking</key>
			<false/>
			<key>NSPrivacyCollectedDataTypePurposes</key>
			<array>
				<string>NSPrivacyCollectedDataTypePurposeAppFunctionality</string>
			</array>
		</dict>
		<dict>
			<key>NSPrivacyCollectedDataType</key>
			<string>NSPrivacyCollectedDataTypeCustomerSupport</string>
			<key>NSPrivacyCollectedDataTypeLinked</key>
			<true/>
			<key>NSPrivacyCollectedDataTypeTracking</key>
			<false/>
			<key>NSPrivacyCollectedDataTypePurposes</key>
			<array>
				<string>NSPrivacyCollectedDataTypePurposeAppFunctionality</string>
			</array>
		</dict>
		<dict>
			<key>NSPrivacyCollectedDataType</key>
			<string>NSPrivacyCollectedDataTypePurchaseHistory</string>
			<key>NSPrivacyCollectedDataTypeLinked</key>
			<true/>
			<key>NSPrivacyCollectedDataTypeTracking</key>
			<false/>
			<key>NSPrivacyCollectedDataTypePurposes</key>
			<array>
				<string>NSPrivacyCollectedDataTypePurposeAppFunctionality</string>
			</array>
		</dict>
		<dict>
			<key>NSPrivacyCollectedDataType</key>
			<string>NSPrivacyCollectedDataTypeUserID</string>
			<key>NSPrivacyCollectedDataTypeLinked</key>
			<true/>
			<key>NSPrivacyCollectedDataTypeTracking</key>
			<false/>
			<key>NSPrivacyCollectedDataTypePurposes</key>
			<array>
				<string>NSPrivacyCollectedDataTypePurposeAppFunctionality</string>
			</array>
		</dict>
		<dict>
			<key>NSPrivacyCollectedDataType</key>
			<string>NSPrivacyCollectedDataTypeDeviceID</string>
			<key>NSPrivacyCollectedDataTypeLinked</key>
			<true/>
			<key>NSPrivacyCollectedDataTypeTracking</key>
			<false/>
			<key>NSPrivacyCollectedDataTypePurposes</key>
			<array>
				<string>NSPrivacyCollectedDataTypePurposeAppFunctionality</string>
			</array>
		</dict>
	</array>
	<key>NSPrivacyAccessedAPITypes</key>
	<array>
		<dict>
			<key>NSPrivacyAccessedAPIType</key>
			<string>NSPrivacyAccessedAPICategoryUserDefaults</string>
			<key>NSPrivacyAccessedAPITypeReasons</key>
			<array>
				<string>CA92.1</string>
			</array>
		</dict>
	</array>
</dict>
</plist>
```

`CA92.1` is the reason for reading and writing your own app's user defaults, which
is exactly what this is: the cart, the language and the switch are the app's own
state and nothing else reads them.

### The check that settles the rest

Before submitting, on a Mac, with the built IPA:

1. Unzip the IPA and list every `PrivacyInfo.xcprivacy` in `Payload/Runner.app` and
   in every framework under `Payload/Runner.app/Frameworks`.
2. Confirm the SDKs that are required to ship one do: Firebase, Google Sign-In,
   the geolocator, path_provider, url_launcher and sqflite plugins.
3. Confirm nothing in the app calls a required-reason API the manifest does not
   name. The four categories to check against the Dart code and the plugins:
   UserDefaults, file timestamp, disk space, system boot time. The app's own code
   reads no file timestamps, no disk space and no boot time; if a plugin does, its
   own manifest declares it.
4. In Xcode: Product → Archive → Generate Privacy Report. That report is the
   answer sheet for this whole file. If it disagrees with the table above, the
   report wins.

### Keeping the three in step

The App Privacy label, this manifest and the in-app policy have to say the same
thing. They do, because all three come from the same list: name, email, phone,
address, precise location, notes, support messages, orders, account id, push
token. Change the app, and change all three; the policy's section 2 and 9 are the
paragraphs that go stale first.
