# DealDosti — Brand Guidelines

## 1. Brand Identity
- **App Name:** DealDosti
- **Tagline:** *Shop local. Save More.*
- **Positioning:** India's Local-to-Global Marketplace — connecting shoppers directly with regional producers, artisans, and local sellers across Indian states.
- **Brand Mark:** Orange shopping bag with a clasped handshake emblem, symbolizing trust, friendship (*Dosti*), and local commerce.

## 2. Color Palette (from `lib/core/theme/app_colors.dart`)
| Token | Hex | Usage |
| :--- | :--- | :--- |
| **Splash Orange (Primary)** | `#F67F06` | Primary brand accent, CTAs, active tabs, headers |
| **Button Orange** | `#FF6B29` | Gradient start for primary buttons and badges |
| **Button Yellow** | `#FFCF30` | Gradient end for warm highlights |
| **Splash Cream** | `#FFF1E3` | Soft warm background for icons, splash, and cards |
| **Welcome Header Bg** | `#FFE4C8` | Secondary warm surface |
| **Text Primary** | `#1E1E1E` | Headlines, product titles, primary copy |
| **Text Secondary** | `#7A7A7A` | Supporting copy, metadata labels |
| **White Surface** | `#FFFFFF` | Clean product cards and screen backgrounds |
| **Success Green** | `#2E7D32` | Order status and positive confirmations |

## 3. Typography
- **Primary UI & Storefront Font:** Clean geometric / humanist sans-serif (`Segoe UI` / `SF Pro Display` / `Roboto`).
- **Headline Style:** ExtraBold / Black (`800–900`), tight tracking (`-1px` to `-1.5px`), crisp contrast against `#FFF1E3`, `#F67F06`, or `#1E1E1E`.
- **Body Style:** Regular / Medium (`400–500`), generous line height (`1.38–1.45`).

## 4. App Icon & Splash Consistency
- **Master Icon (`1024 × 1024`):** Centered DealDosti shopping bag & handshake vector mark on `#FFF1E3 → #FFE0C2` radial cream canvas, without small unreadable tagline text.
- **Android Adaptive Icon:** `432 × 432` transparent foreground (mark within 66% safe zone) + `432 × 432` warm cream background.
- **iOS App Icon (`1024 × 1024`):** 24-bit RGB PNG with zero alpha channel and square corners (iOS applies the squircle mask).
- **Splash Screen:** Vertical `#FFF1E3` → `#F67F06` gradient (`AppColors.splashGradient`) with soft white radial glow behind the DealDosti mark.
