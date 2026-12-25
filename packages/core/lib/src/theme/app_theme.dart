import 'package:material_ui/material_ui.dart';

/// Design tokens (AGENTS.md rule 2): every color, text style, spacing,
/// radius and duration comes from here, never hardcoded in widgets.
/// Brand palette v2 (docs/design/tokens.json, crimson family, light
/// only). Roles per token are in the tokens file; every pair passes
/// WCAG 2.2 AA (tools/check_contrast.py runs in CI).
abstract final class AppColors {
  /// Brand primary: buttons, links, active states (crimson).
  static const Color primary = Color(0xFFBE123C);

  /// Pressed/hover state, headings accent.
  static const Color primaryDeep = Color(0xFF9F1239);

  /// Selected container background, and only that: the tint marks a choice
  /// (a selected chip, sheet option or category tile). Resting fills use
  /// [neutralTint] or [quietSurface] so the brand tint never becomes the
  /// default surface of a screen.
  static const Color primarySoft = Color(0xFFFFE4E6);
  static const Color onPrimary = Color(0xFFFFFFFF);

  /// Text and icons on primarySoft.
  static const Color onPrimarySoft = Color(0xFF881337);

  /// Decorative only: gradients, illustrations, shimmer. Never text.
  static const Color accent = Color(0xFFF43F5E);

  /// Decorative fills, avatar placeholders, map water.
  static const Color accentSoft = Color(0xFFFECDD3);

  /// App background, warm light base.
  static const Color background = Color(0xFFFAF6F5);

  /// Neutral off-white page background for grouped settings-style screens
  /// (profile preview): tonal cards on a neutral base, no borders and no
  /// shadows.
  static const Color neutralBackground = Color(0xFFF5F5F4);

  /// Cards, sheets, dialogs.
  static const Color surface = Color(0xFFFFFFFF);

  /// Grouped/inset surfaces, banners.
  static const Color surfaceAlt = Color(0xFFFFE4E6);

  /// Resting surface with no signal (docs/design/tokens.json quietSurface):
  /// warm sand, not pink. The profile avatar placeholder.
  static const Color quietSurface = Color(0xFFF6E7E0);

  /// Soft neutral tint behind a row's leading icon: a tint, not the brand
  /// crimson, so crimson stays for the toggle and primary actions. Warm
  /// neutral rather than near-white, so the circle reads as a fill on a white
  /// card (1.31:1; the previous near-white was 1.17:1 and vanished).
  static const Color neutralTint = Color(0xFFE7E0DA);

  /// Decorative dividers and card outlines (not a control boundary).
  static const Color border = Color(0xFFF5E4E1);

  /// Focused input border, selected outline (WCAG 1.4.11).
  static const Color controlBorder = Color(0xFFE11D48);

  /// Resting boundary of a card or field (docs/design/tokens.json fieldBorder):
  /// mid grey, so a card edge reads without the black or the brand pink.
  static const Color fieldBorder = Color(0xFF8A7F7C);
  static const Color textPrimary = Color(0xFF1C1917);
  static const Color textSecondary = Color(0xFF57534E);
  static const Color textInverse = Color(0xFFFFFFFF);
  static const Color success = Color(0xFF15803D);
  static const Color onSuccess = Color(0xFFFFFFFF);
  static const Color successSoft = Color(0xFFDCFCE7);
  static const Color onSuccessSoft = Color(0xFF14532D);
  static const Color warning = Color(0xFF92400E);
  static const Color onWarning = Color(0xFFFFFFFF);
  static const Color warningSoft = Color(0xFFFEF3C7);
  static const Color onWarningSoft = Color(0xFF78350F);

  /// The pastel disc behind each vendor kind's badge. These four are the
  /// discs the badge art itself paints, kept here so a badge that fails to
  /// load still draws the right disc instead of a hole (the art is Ali's and
  /// is never recoloured; these only stand in for it).
  static const Color kindDiscRestaurant = Color(0xFFF9D3DB);
  static const Color kindDiscMarket = Color(0xFFD9EFD3);
  static const Color kindDiscPharmacy = Color(0xFFE3DBF6);
  static const Color kindDiscHomeFood = Color(0xFFFAE0C6);

  /// The disc for a vendor kind's code, or the neutral tint for a kind this
  /// build has no disc for yet.
  static Color kindDisc(String code) => switch (code) {
    'restaurant' => kindDiscRestaurant,
    'market' => kindDiscMarket,
    'pharmacy' => kindDiscPharmacy,
    'home_food_made' => kindDiscHomeFood,
    _ => neutralTint,
  };

  /// Material 3 error, kept distinct from brand crimson.
  static const Color error = Color(0xFFB3261E);
  static const Color onError = Color(0xFFFFFFFF);
  static const Color errorSoft = Color(0xFFFEE2E2);
  static const Color onErrorSoft = Color(0xFF7F1D1D);
}

/// Third-party provider brand colors (sign-in buttons). Not brand
/// tokens; never reuse for Marketak UI.
abstract final class AppProviderColors {
  static const Color googleRed = Color(0xFFEA4335);
  static const Color googleYellow = Color(0xFFFBBC05);
  static const Color googleGreen = Color(0xFF34A853);
  static const Color googleBlue = Color(0xFF4285F4);
}

abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

abstract final class AppRadius {
  static const double none = 0;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
}

/// Layout breakpoints and content caps (Ali 52780749: every screen
/// adapts to phones and tablets; on wide screens the content sits in
/// a centered column with a capped width instead of stretching).
abstract final class AppLayout {
  /// Logical width at or above which a screen counts as wide
  /// (tablet). Below it the phone layout fills the screen.
  static const double tabletBreakpoint = 600;

  /// Max logical width of the centered content column on wide
  /// screens (the standard delivery-app tablet answer).
  static const double maxContentWidth = 600;
}

/// Fixed sizes: tap targets, spinner sizes and stroke widths (rule 2).
abstract final class AppSize {
  static const double tapTarget = 48;

  /// The one primary action on a screen, taller than a row.
  static const double primaryAction = 56;

  /// Profile: side of the avatar circle.
  static const double profileAvatar = 72;

  /// Profile: side of the soft tinted circle behind a row's leading icon.
  static const double iconBadge = 40;

  /// Profile header: side of the avatar circle beside the customer's name.
  static const double profileAvatarSmall = 48;

  /// Divider line between list rows.
  static const double hairline = 1;

  /// The ring around a card a push pointed at, thick enough to find at a
  /// glance without reading as an error.
  static const double focusRing = 2;
  static const double spinner = 24;
  static const double spinnerStroke = 2;

  /// Cart: height of the dashed map placeholder (wireframe 3-checkout).
  static const double mapPlaceholder = 120;

  /// Login: the most the failure line may take before it scrolls inside its
  /// own box, about four lines of the misconfigured sentence at the default
  /// scale. Bounded so a wrapped sentence can never push the provider buttons
  /// off a short screen.
  static const double loginFailureLine = 132;

  /// Scale from a brand-mark box ([loginMark]) to the width the trimmed
  /// marketak_mark.png renders at, so the glyph keeps the size the old
  /// 1024px canvas gave: the glyph filled 582px of the 1024px canvas; the
  /// trimmed 288px asset carries it in its center 266px.
  static const double brandMarkScale = (582 / 1024) / (266 / 288);

  /// Login: side of the white badge holding the brand mark.
  static const double loginBadge = 92;

  /// Login: brand-mark box inside the badge; the trimmed mark renders
  /// at loginMark * [brandMarkScale], the size the old canvas gave.
  static const double loginMark = 52;

  /// Login: side of a provider logo on a sign-in button.
  static const double authProviderIcon = 22;

  /// Login: side of a decorative sparkle near the brand badge.
  static const double sparkle = 28;

  /// Home: side of the brand icon tile in the header.
  static const double headerLogo = 36;

  /// Home: side of the vendor logo block on a vendor card (Ali
  /// 52402895's reference layout).
  static const double vendorLogo = 96;

  /// Home: side of the vendor placeholder tile on a vendor card.
  static const double vendorTile = 64;

  /// Home: height of a promo carousel card.
  static const double promoCard = 112;

  /// Home: height of a shop card's cover photo. Wide enough to read as food at
  /// arm's length on a 360 dp phone, short enough that the shop's name and
  /// price are on the same screen as its picture.
  static const double vendorCardPhoto = 150;

  /// Home deals rail: height of one card, and its width. The width leaves a
  /// sliver of the next card on a 360 dp screen, which is what says the rail
  /// scrolls.
  static const double dealCard = 160;
  static const double dealCardWidth = 248;

  /// Home deals rail: side of the shop's own picture on a card.
  static const double dealLogo = 40;

  /// Home: side of the icon tile inside a category tile.
  static const double categoryIcon = 40;

  /// Home: logical side of a vendor kind's badge box. The badge art is a
  /// square PNG whose disc is 233 of its 270 px, so a box this size paints a
  /// [vendorKindDisc] disc and leaves the object its natural spill past it.
  static const double vendorKindBadge = 51;

  /// Home: the disc inside a vendor kind's badge, and what a failed badge
  /// draws.
  static const double vendorKindDisc = 44;

  /// Vendor page: cover photo height.
  static const double vendorCover = 200;

  /// Vendor page: the pinned section chips header. Chips are 32 high plus
  /// the vertical breathing room above and below them.
  static const double chipsHeader = 52;

  /// Vendor page: circular overlay button on the cover (back, cart).
  static const double overlayButton = 40;

  /// Vendor page: side of a menu item photo block.
  static const double menuPhoto = 84;

  /// Item page: height of the photo block at the top of the page. Wide enough
  /// to be the first thing read, short enough that the name, the price and the
  /// first choice are already on a phone screen without scrolling.
  static const double itemPhoto = 232;

  /// Vendor page: circular add-to-cart button side.
  static const double addButton = 32;

  /// State screens (tasks 5.21): side of the Lottie accent that sits
  /// above the one-line message on empty, error and offline states.
  static const double stateArt = 96;

  /// Skeleton loading (tasks 5.21): height of one placeholder text line.
  static const double skeletonLine = 12;

  /// Skeleton loading: height of a chip or pill placeholder.
  static const double skeletonChip = 32;
}

abstract final class AppIconSize {
  static const double stateScreen = 48;

  /// Order tracking timeline step markers (wireframe 4-tracking).
  static const double step = 24;

  /// Small inline meta icons (rating, ETA, address chevron).
  static const double meta = 16;

  /// Icon inside the vendor placeholder tile.
  static const double vendorTile = 32;

  /// Icon inside the vendor logo block on a vendor card.
  static const double vendorLogo = 40;

  /// Icon inside the deals rail's smaller logo block.
  static const double dealLogo = 22;

  /// Icon inside a cover overlay button.
  static const double overlayIcon = 20;

  /// The icon inside a row's leading tinted circle (settings rows): more than
  /// half the circle, so the glyph reads at phone size.
  static const double rowLeading = 22;

  /// Header action icons (home header cart), Material's default 24.
  static const double headerAction = 24;

  /// Icon inside a category tile.
  static const double categoryTile = 24;
}

/// Elevation tokens.
abstract final class AppElevation {
  /// A tonal card: told apart by its fill alone, with no shadow edge.
  static const double flat = 0;
}

/// Opacity tokens.
abstract final class AppOpacity {
  /// A card that cannot be ordered from right now (closed vendor).
  static const double dimmed = 0.5;
}

abstract final class AppFontWeights {
  static const FontWeight emphasis = FontWeight.bold;
}

/// Type families for the one surface that sets its own face: the splash
/// copy. Brand v1 names Cairo Bold as the wordmark face in both scripts and
/// leaves the app-wide UI font as Ali's open decision, so Cairo is bundled
/// for the splash alone and the rest of the app keeps the platform default.
/// Sizes and line heights still come from the theme's text styles; these
/// tokens carry only the family and the weight.
abstract final class AppTypography {
  /// The bundled Cairo family (app/assets/fonts/Cairo-Bold.ttf, OFL).
  static const String brandFamily = 'Cairo';

  /// Splash headline: two centred lines, the accent word in crimson.
  static const TextStyle splashDisplay = TextStyle(
    fontFamily: brandFamily,
    fontWeight: AppFontWeights.emphasis,
    height: 1.26,
    letterSpacing: -0.2,
  );

  /// Splash subtitle: the one supporting line under the headline.
  static const TextStyle splashSubtitle = TextStyle(
    fontFamily: brandFamily,
    fontWeight: AppFontWeights.emphasis,
    height: 1.4,
  );
}

abstract final class AppTheme {
  /// The only theme wired into the app (light-only, AGENTS.md rule 2).
  /// The scheme maps the brand tokens instead of deriving from a seed,
  /// so components land on the verified contrast pairs.
  static ThemeData light() => ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: const ColorScheme.light(
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      primaryContainer: AppColors.primarySoft,
      onPrimaryContainer: AppColors.onPrimarySoft,
      secondary: AppColors.primaryDeep,
      onSecondary: AppColors.onPrimary,
      error: AppColors.error,
      onError: AppColors.onError,
      errorContainer: AppColors.errorSoft,
      onErrorContainer: AppColors.onErrorSoft,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      outline: AppColors.controlBorder,
      outlineVariant: AppColors.border,
      surfaceContainerHighest: AppColors.neutralTint,
    ),
  );
}
