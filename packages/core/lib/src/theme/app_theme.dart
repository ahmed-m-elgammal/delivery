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

  /// Selected container, chip and badge background.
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

  /// Cards, sheets, dialogs.
  static const Color surface = Color(0xFFFFFFFF);

  /// Grouped/inset surfaces, banners.
  static const Color surfaceAlt = Color(0xFFFFE4E6);

  /// Resting surface with no signal (docs/design/tokens.json quietSurface):
  /// warm sand, not pink. The profile avatar placeholder.
  static const Color quietSurface = Color(0xFFF6E7E0);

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

  /// Divider line between list rows.
  static const double hairline = 1;
  static const double spinner = 24;
  static const double spinnerStroke = 2;

  /// Splash: side of the square holding the mark plus Lottie accent.
  static const double splashArt = 300;

  /// Cart: height of the dashed map placeholder (wireframe 3-checkout).
  static const double mapPlaceholder = 120;

  /// Splash: side of the white Speed M mark inside the art square.
  static const double splashMark = 168;

  /// Scale from a brand-mark box ([splashMark], [loginMark]) to the width
  /// the trimmed marketak_mark.png renders at, so the glyph keeps the
  /// size the old 1024px canvas gave: the glyph filled 582px of the
  /// 1024px canvas; the trimmed 288px asset carries it in its center
  /// 266px.
  static const double brandMarkScale = (582 / 1024) / (266 / 288);

  /// Offset of the glyph's center from the canvas center in the original
  /// 1024px brand-mark artwork (glyph center at 495.5, 487.5). The
  /// trimmed asset re-centers the glyph; the splash renders it in a
  /// centered stack, so it shifts by this fraction of its mark box to
  /// keep the approved placement.
  static const double brandMarkCenterDx = (495.5 - 512) / 1024;
  static const double brandMarkCenterDy = (487.5 - 512) / 1024;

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

  /// Home: side of the icon tile inside a category tile.
  static const double categoryIcon = 40;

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

  /// Icon inside a cover overlay button.
  static const double overlayIcon = 20;

  /// Header action icons (home header cart), Material's default 24.
  static const double headerAction = 24;

  /// Icon inside a category tile.
  static const double categoryTile = 24;
}

abstract final class AppDuration {
  static const Duration short = Duration(milliseconds: 150);
  static const Duration medium = Duration(milliseconds: 300);
  static const Duration long = Duration(milliseconds: 500);

  /// How long the splash screen holds before navigating on.
  static const Duration splash = Duration(milliseconds: 2200);

  /// How long a screen waits for optional metadata before it paints what it
  /// already has. Bounded on purpose: a screen's main content never sits
  /// behind a request it can live without, and the optional part either makes
  /// this window or is dropped rather than inserted under a reader.
  static const Duration optionalRead = Duration(milliseconds: 400);

  /// How long a sign-in waits for the browser round trip.
  static const Duration signInWait = Duration(minutes: 2);

  /// How long a GPS fix may take before the screen offers the text fields
  /// alone (technical guard, not a business value).
  static const Duration locationFixWait = Duration(seconds: 20);

  /// How often a list that has no push re-reads the backend (the rider's
  /// deliveries): how soon a new assignment shows up.
  static const Duration listRefresh = Duration(seconds: 30);

  /// How often the map picker's draw probe samples the map's own pixels while
  /// it waits for the first tile (technical guard, not a business value: it is
  /// the probe's cost per second, and the probe is capped by sample count).
  static const Duration mapProbe = Duration(milliseconds: 180);

  /// The longest the spinner over an undrawn map can stay once a fetch is
  /// outstanding: a phone with no usable network ends with a spinner that went
  /// away, not one that stays for the session. The spinner itself appears only
  /// when a request has gone out and no bytes have come back, which needs no
  /// timing constant of its own.
  ///
  /// Twenty seconds, so that it can only ever be the no-bytes-at-all case and
  /// never the exit for a map that is still loading. It clears on the FIRST
  /// arrival, so the number it has to stay clear of is the first arrival, which
  /// has been 1875 to 5283 ms across the runs that recorded one: this is about
  /// four times the slowest. It is also twice the worst last arrival this lane
  /// has recorded on an unthrottled link, 10.3 s, which is the spread the
  /// reviewer sized it against.
  static const Duration mapIndicatorBound = Duration(seconds: 20);

  /// How long one connection step in the bench's open probe may take. A probe,
  /// not app behaviour: a socket that has not answered in twenty seconds has
  /// not answered, and the run says so rather than hanging the scenario.
  static const Duration mapNetTimeout = Duration(seconds: 20);

  /// How long the picker waits for the archive to open before it says so.
  ///
  /// The open is one range request, and it is not one number. On this emulator
  /// the same call has measured 578 and 661 ms at full speed and 728 ms first
  /// thing on a fresh boot; behind a 500 ms delay, 2731 and 2779 ms, 3512 ms
  /// first thing on a fresh boot, and 2764 ms in a process that opened it
  /// mid-boot. The spread is the connection and the boot, not the archive: on
  /// the delayed run the map appears 11 ms after the archive opens.
  ///
  /// Fifteen seconds is four times the slowest of those, so it can only ever be
  /// a request that is not coming back rather than a slow one still working,
  /// and it is deliberately shorter than the spinner's twenty-second backstop:
  /// the screen ends on a notice that says something, not on a spinner that
  /// vanishes.
  static const Duration mapOpenBound = Duration(seconds: 15);

  /// How long a rider's statement stays fresh enough to show again without a
  /// new read. Entering the money tab re-reads only past this window, so
  /// flicking between the two tabs is not a round trip per tap, while a figure
  /// that could have moved refreshes the moment the tab is opened.
  static const Duration moneyFresh = Duration(seconds: 60);

  /// How long one read of such a list may take before it counts as failed.
  /// Shorter than [listRefresh], so a hung connection reaches the stale path
  /// before the next poll.
  static const Duration listReadTimeout = Duration(seconds: 10);

  /// How long a downloaded image stays on disk before it counts as a miss and
  /// is fetched again (the image disk cache TTL).
  static const Duration imageCacheTtl = Duration(days: 14);
}

/// Opacity tokens.
abstract final class AppOpacity {
  /// A card that cannot be ordered from right now (closed vendor).
  static const double dimmed = 0.5;
}

abstract final class AppFontWeights {
  static const FontWeight emphasis = FontWeight.bold;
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
      surfaceContainerHighest: AppColors.surfaceAlt,
    ),
  );
}
