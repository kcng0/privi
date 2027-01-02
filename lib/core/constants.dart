import 'package:flutter/widgets.dart';

/// Product branding (display name, author, license).
abstract final class AppInfo {
  static const String name = 'Privi';
  static const String fullName = 'Privi';
  static const String author = 'kcng0';
  static const String authorUrl = 'https://github.com/kcng0';
  static const String tagline =
      'Personal on-device media vault — hide, rate, and play privately.';
  static const String about =
      'Privi is a personal, on-device Android media vault. '
      'Hide photos and videos from the system gallery, rate them with hearts, '
      'organize into albums, and play them back with a PIN/pattern lock.\n\n'
      'Sideload-only. Media stays on-device. No accounts or analytics.';
  static const String licenseShort = 'MIT License';
  static const String licenseBody = 'MIT License\n\n'
      'Copyright (c) 2026 kcng0\n\n'
      'Permission is hereby granted, free of charge, to any person obtaining a '
      'copy of this software and associated documentation files (the "Software"), '
      'to deal in the Software without restriction, including without limitation '
      'the rights to use, copy, modify, merge, publish, distribute, sublicense, '
      'and/or sell copies of the Software, and to permit persons to whom the '
      'Software is furnished to do so, subject to the following conditions:\n\n'
      'The above copyright notice and this permission notice shall be included '
      'in all copies or substantial portions of the Software.\n\n'
      'THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR '
      'IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, '
      'FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL '
      'THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER '
      'LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING '
      'FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER '
      'DEALINGS IN THE SOFTWARE.\n\n'
      'Author: kcng0 — https://github.com/kcng0';
}

/// App-wide constants. Tuned to dense gallery look.
abstract final class AppSpacing {
  static const double unit = 4;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;

  static const EdgeInsets screen = EdgeInsets.all(lg);
}

abstract final class AppRadii {
  /// album tiles are nearly square with tiny corners.
  static const double thumbnail = 2;
  static const double albumTile = 4;
  static const double card = 12;
  static const double badge = 10;
}

abstract final class GridDefaults {
  /// Home: 3-column album mosaic.
  static const int albumColumns = 3;

  /// Media grid default (d9).
  static const int columns = 3;
  static const double gutter = 2;
  static const double ratingBarHeight = 22;

  /// Space under last row so thumbs clear the system nav bar.
  static const double bottomClearance = 24;

  /// Extra when floating selection capsule is visible.
  static const double selectionCapsuleClearance = 100;
}

abstract final class VaultPaths {
  /// App-private thumbs/metadata (documents dir).
  static const String vaultDir = 'vault';
  static const String thumbsDir = 'thumbs';
  static const String mediaDir = 'media';
  static const String stagingDir = 'staging';
  static const String shareStagingDir = 'share_staging';
  static const String nomedia = '.nomedia';

  /// Shared-storage hide root (dot folder + .nomedia).
  /// Lives on primary external storage so moves are renames, not copies.
  static const String hiddenRootName = '.privateheart_vault';

  /// Unfinished trims, inside the hide root so publishing them is a rename.
  static const String trimStagingDir = '.trim';
}

abstract final class RatingRules {
  static const int min = 0;
  static const int max = 3;
  static const int favoriteThreshold = 1;
}
