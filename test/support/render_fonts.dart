import 'dart:io';

import 'package:flutter/services.dart';
import 'package:mileaf/src/design/tokens.dart';

/// The families a render harness may register the stand-in CJK face under.
///
/// These are exactly the fallbacks the product declares for itself, so a
/// render never invents a family the app does not use, and never aliases a
/// CJK face to `Inter`.
const renderFallbackFamilies = MileafType.fallback;

/// Fonts for an opt-in render harness: the shipped `Inter` weights plus a
/// **separately declared** CJK fallback.
///
/// `Inter` comes from `assets/fonts/` — the same three files `pubspec.yaml`
/// bundles — so Regular/Medium/SemiBold keep their real weights. The CJK face
/// is only registered under [renderFallbackFamilies]; the harness therefore
/// exercises the same "Inter first, CJK fallback second" chain the app uses,
/// instead of pretending a substitute font is Inter.
///
/// [cjkFontPath] is a local font file used for Chinese glyphs in test
/// renders. It proves nothing about a device's own fallback.
///
/// A single-face CJK file has no 600/700 face, so the engine synthesises
/// bold for it and dense glyphs such as 量 can close up. When the file is
/// named `…-Regular.…` the sibling `…-Medium.…` / `…-SemiBold.…` /
/// `…-Bold.…` files of the same set are registered too (see
/// [_siblingWeights]): the engine then matches them by their own OS/2 weight
/// instead of emboldening a 400 face, which is how a device's CJK family
/// behaves. Pass [cjkHeavierPaths] explicitly for a set that is not named
/// this way.
Future<void> loadRenderFonts({
  required String cjkFontPath,
  List<String> cjkHeavierPaths = const <String>[],
}) async {
  final inter = FontLoader(MileafType.family);
  for (final weight in ['Regular', 'Medium', 'SemiBold']) {
    inter.addFont(rootBundle.load('assets/fonts/Inter-$weight.ttf'));
  }
  await inter.load();

  final bytes = ByteData.sublistView(File(cjkFontPath).readAsBytesSync());
  final heavier = <String>[
    ...cjkHeavierPaths,
    if (cjkHeavierPaths.isEmpty) ..._siblingWeights(cjkFontPath),
  ];
  final extra = <Future<ByteData>>[
    for (final path in heavier)
      if (path != cjkFontPath)
        Future<ByteData>.value(
          ByteData.sublistView(File(path).readAsBytesSync()),
        ),
  ];
  for (final family in renderFallbackFamilies) {
    final loader = FontLoader(family)..addFont(Future.value(bytes));
    for (final font in extra) {
      loader.addFont(font);
    }
    await loader.load();
  }

  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
}

/// Sibling faces of a `…-Regular.…` CJK file, if the render font set ships
/// them. Keeps harness call sites unchanged: pointing `MILEAF_RENDER_FONT` at
/// a Noto Sans SC Regular file is enough.
List<String> _siblingWeights(String path) {
  const weights = ['Medium', 'SemiBold', 'Bold'];
  final regular = RegExp(r'-Regular(\.[A-Za-z0-9]+)$');
  final match = regular.firstMatch(path);
  if (match == null) return const <String>[];
  final suffix = match.group(1)!;
  final stem = path.substring(0, match.start);
  return [
    for (final weight in weights)
      if (File('$stem-$weight$suffix').existsSync()) '$stem-$weight$suffix',
  ];
}
