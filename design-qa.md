# Map Picker Design QA

## Evidence

- Source visual: `/var/folders/68/g7jn8cf103d4243yl7n1wv0w0000gp/T/codex-clipboard-e7d07f16-2d98-4bab-a0a2-3c2a414cb650.jpg`
- Implementation screenshot: `/Users/a1/Desktop/WangYuJing/Project/xhxx/build/map-design-qa-final3.png`
- Combined comparison: `/Users/a1/Desktop/WangYuJing/Project/xhxx/build/map-design-qa-comparison-final.png`
- Device viewport: Android 16, 1080 x 2340 pixels, 384 x 832 logical pixels, device pixel ratio 2.8125
- WebView map viewport: 384 x 731 CSS pixels
- Source image: 1280 x 2781 pixels
- Density normalization: source and implementation were normalized to the same 1600-pixel comparison height.
- State: address location picker after automatic current-location request, with a loaded Tianditu map and resolved Chinese address.

## Full-view comparison

The reference and implementation use the same screen structure: translucent circular back button, centered title, floating search and locate controls, three region menus, a full-bleed map, a centered location pin, an address card, and the Tianditu attribution footer.

The implementation was checked against the reference in the combined comparison image. Major region proportions, control spacing, button shapes, accent color, copy, z-order, and footer placement match. The live map content and reverse-geocoded place name differ because they represent the device's real current location rather than the reference device's location.

## Focused regions

- Header: circular back affordance, centered 17-pixel title, and white app-bar treatment match.
- Map controls: search field, locate button, and three region selectors match the reference hierarchy and spacing.
- Bottom address card: title, address wrapping, cancel action, primary action, radius, and shadow are aligned with the reference.
- Attribution: Tianditu wordmark and “地图服务由” copy are preserved.

## Findings

- P3: Android's reverse-geocoded feature name can be longer than the iOS MapKit POI name, so the address-card title may show a nearby transit exit prefix. This is content from the platform geocoder and does not change the interaction.
- P3: iOS and Android system status-bar chrome differs. This area is device-owned and was excluded from fidelity findings.

## Comparison history

1. The first Android capture showed only a square subset of map tiles. The WebView document was moved from an opaque `about:blank` origin to a real HTTPS Tianditu origin; the replacement capture showed the map filling the available area.
2. The center pin was present in the DOM but sat below Tianditu's internal layers. Its stacking level was raised to the top; the final capture shows the pin at the map center.
3. The JavaScript API occasionally failed to start after a restart. A cache-busting request plus bounded retries was added; the final device capture loaded the map and remained interactive.
4. The page originally did not request the device position on open. A post-frame high-accuracy location request was added; Android location diagnostics recorded a new HIGH_ACCURACY request on each fresh map-page launch.

## Verification

- `flutter analyze`: passed
- `flutter test`: passed
- Debug build and installation on `25057RA09C`: passed
- Release split APK build: passed
- Tianditu map tiles: loaded across the full WebView viewport on the final device capture
- Automatic current-location request: confirmed in Android location diagnostics

## Final result

passed
