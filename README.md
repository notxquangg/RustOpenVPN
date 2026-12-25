# SwiftRustVPN: GitHub Actions IPA build

SwiftUI + Rust CSV catalog + OpenVPN3 adapter (Windscribe iOSOpenVPNAdapter) + NetworkExtension Packet Tunnel extension.

## Build using GitHub
1. Upload **the contents of this folder** (including `.github/workflows/build-ipa.yml`) to the root of a GitHub repository.
2. Open Actions > Build unsigned sideload IPA > Run workflow.
3. Download the `SwiftRustVPN-unsigned-ipa` artifact after a successful run.
4. The IPA is **unsigned**. Signing and installation require a compatible sideloading service and a provisioning identity that permits **packet-tunnel-provider** entitlement for BOTH app and extension. A free Apple ID or ordinary resigning flow may not support this capability. An unsigned IPA is not directly installable.

## Important
- This code integrates an actual OpenVPN3 adapter and attempts to start tunnels, but **has not been compiled or tested on an iPhone**. The third-party adapter's current package/build API may require adjustment. GitHub Actions is the first build validation.
- The app and extension bundle IDs are `com.example.SwiftRustVPN` and `.Tunnel`. Change BOTH in `project.yml` AND the matching identifier in `App/VPNController.swift` before signing.
- The user-supplied VPN username/password are temporarily passed in providerConfiguration. For production, move credentials to a shared Keychain access group and pass only persistent references; do not use for sensitive credentials in this prototype.
- VPN Gate profiles are volunteer-run and untrusted. Never rely on them for sensitive traffic. Availability is not guaranteed.
- Sources: VPN Gate API + two fallback mirrors of the same source, plus manual `.ovpn` import. VPNBook profiles are **not** automatically downloaded, and its credentials change periodically.
- Rust parser uses serde, csv and base64 and is compiled as a static library for iOS arm64. The tunnel engine is OpenVPN3 C++, not Rust. Rust accelerates catalog parsing only.
- License obligations of OpenVPNAdapter and dependencies must be reviewed before redistribution.

## Requirements
macOS GitHub Actions runner, Xcode, Rust target aarch64-apple-ios, XcodeGen, SwiftPM package access, Apple signing and Network Extension entitlements for installation.

## Troubleshooting
- Package resolution failure: inspect the OpenVPNAdapter repository for current SwiftPM version/target name.
- Signing failure: ensure both bundle IDs have packet tunnel capability and valid profiles.
- Connect fails: try another VPN Gate server, verify its config and certificate, and check device extension logs.

## UI and icon
- New blue/orange glass-inspired UI, status hero, location picker, profile list, and a custom generated icon.
- iOS 26+ uses native SwiftUI Liquid Glass (`glassEffect`, `.glass`, `.glassProminent`); iOS 17-25 uses translucent material fallback.
- Icon artwork is an original VPN-inspired keyhole and globe composition, not the official OpenVPN logo.
- Visual in this file was generated with Microsoft Copilot.
