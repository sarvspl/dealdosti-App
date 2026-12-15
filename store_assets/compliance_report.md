# DealDosti — App Storefront Asset Dimension & Compliance Report

**Generated:** 2026-12-15  
**Source Application:** `dealdosti-App` (inspected live on `Pixel_10` Android emulator, signed in as `rounakbhuiya@gmail.com`)  
**Output Directory:** `store_assets/`  
**App Functionality Modified:** None (all application code, backend APIs, package IDs, Firebase, and Razorpay integrations left untouched).

---

## 1. Google Play Store Compliance

| Asset | File Path | Required Spec | Actual Dimensions | Format & Size | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **App Icon** | `google_play/icon_512x512.png` | `512 × 512 px`, PNG, ≤ 1024 KB | `512 × 512 px` | `Format24bppRgb`, 86.7 KB | PASS |
| **Feature Graphic** | `google_play/feature_graphic_1024x500.png` | `1024 × 500 px`, PNG/JPG, ≤ 15 MB | `1024 × 500 px` | `Format24bppRgb`, 341.4 KB | PASS |
| **Phone Screenshot 1** | `google_play/screenshots/phone/01_home_local_deals_1080x1920.png` | Min 2, 9:16, 320–3840 px, ≤ 8 MB | `1080 × 1920 px` | `Format24bppRgb`, 1250.8 KB | PASS |
| **Phone Screenshot 2** | `google_play/screenshots/phone/02_categories_browse_1080x1920.png` | Min 2, 9:16, 320–3840 px, ≤ 8 MB | `1080 × 1920 px` | `Format24bppRgb`, 734.7 KB | PASS |
| **Phone Screenshot 3** | `google_play/screenshots/phone/03_product_details_1080x1920.png` | Min 2, 9:16, 320–3840 px, ≤ 8 MB | `1080 × 1920 px` | `Format24bppRgb`, 705.4 KB | PASS |
| **Phone Screenshot 4** | `google_play/screenshots/phone/04_cart_checkout_1080x1920.png` | Min 2, 9:16, 320–3840 px, ≤ 8 MB | `1080 × 1920 px` | `Format24bppRgb`, 574.6 KB | PASS |
| **Phone Screenshot 5** | `google_play/screenshots/phone/05_order_tracking_1080x1920.png` | Min 2, 9:16, 320–3840 px, ≤ 8 MB | `1080 × 1920 px` | `Format24bppRgb`, 332.8 KB | PASS |
| **Phone Screenshot 6** | `google_play/screenshots/phone/06_profile_account_1080x1920.png` | Min 2, 9:16, 320–3840 px, ≤ 8 MB | `1080 × 1920 px` | `Format24bppRgb`, 282.5 KB | PASS |

### Google Play Metadata Limits
- **App Name:** `DealDosti` — 9 / 30 characters (**PASS**)
- **Short Description:** 74 / 80 characters (**PASS**)
- **Full Description:** Grounded in actual verified app features, no fake ratings/awards (**PASS**)

---

## 2. Apple App Store Compliance

| Asset | File Path | Required Spec | Actual Dimensions | Format & Size | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **App Store Icon** | `apple_app_store/icon_1024x1024.png` | `1024 × 1024 px`, PNG, no alpha channel | `1024 × 1024 px` | `Format24bppRgb` (no alpha), 271.7 KB | PASS |
| **iPhone 6.7" (6 screens)** | `apple_app_store/screenshots/iphone_6_7_inch/*.png` | `1290 × 2796 px`, PNG, RGB (no alpha) | `1290 × 2796 px` | `Format24bppRgb`, 416.8–2023.1 KB | PASS |
| **iPhone 6.5" (6 screens)** | `apple_app_store/screenshots/iphone_6_5_inch/*.png` | `1242 × 2688 px`, PNG, RGB (no alpha) | `1242 × 2688 px` | `Format24bppRgb`, 389.1–1904.2 KB | PASS |
| **iPad 13" (6 screens)** | `apple_app_store/screenshots/ipad_13_inch/*.png` | `2048 × 2732 px`, PNG, RGB (no alpha) | `2048 × 2732 px` | `Format24bppRgb`, 773.2–2981.7 KB | PASS |

*(Note: iPad screenshots are included because `ios/Runner/Info.plist` declares `UISupportedInterfaceOrientations~ipad`.)*

### Apple App Store Metadata Limits
- **App Name:** `DealDosti: Shop Local & Save` — 28 / 30 characters (**PASS**)
- **Subtitle:** `Indian Regional Marketplace` — 27 / 30 characters (**PASS**)
- **Promotional Text:** 148 / 170 characters (**PASS**)
- **Keywords:** 98 / 100 characters (**PASS**)
- **Full Description:** Grounded in actual verified app features, no fake ratings/awards (**PASS**)

---

## 3. Branding & Launcher Assets

| Asset | File Path | Actual Dimensions | Format & Size | Status |
| :--- | :--- | :--- | :--- | :--- |
| **Master App Icon** | `branding/app_icon_master_1024x1024.png` | `1024 × 1024 px` | `Format24bppRgb`, 243.8 KB | PASS |
| **Adaptive Foreground** | `branding/android_adaptive_icon/foreground_432x432.png` | `432 × 432 px` | `Format32bppArgb` (transparent), 23.2 KB | PASS |
| **Adaptive Background** | `branding/android_adaptive_icon/background_432x432.png` | `432 × 432 px` | `Format24bppRgb`, 48.5 KB | PASS |
| **Adaptive Mask Preview** | `branding/android_adaptive_icon/preview_adaptive_512x512.png` | `512 × 512 px` | `Format24bppRgb`, 24.2 KB | PASS |
| **Splash Branding** | `branding/splash_branding_1290x2796.png` | `1290 × 2796 px` | `Format24bppRgb`, 239.4 KB | PASS |
| **Brand Guidelines** | `branding/brand_guidelines.md` | Markdown | — | PASS |
