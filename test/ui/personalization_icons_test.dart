import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rees46_sdk/src/ui/personalization_ui.dart';

const String _package = 'packages/rees46_sdk/';

/// The icons added with the Figma update of 2026-11, by file name.
const Map<String, String> _added = {
  'angle-large-down': PersonalizationIcons.angleLargeDown,
  'angle-large-left': PersonalizationIcons.angleLargeLeft,
  'angle-large-up': PersonalizationIcons.angleLargeUp,
  'angle-right': PersonalizationIcons.angleRight,
  'arrow-out-up-right': PersonalizationIcons.arrowOutUpRight,
  'arrow-right': PersonalizationIcons.arrowRight,
  'arrow-to-top-bar': PersonalizationIcons.arrowToTopBar,
  'bags': PersonalizationIcons.bags,
  'check-circle': PersonalizationIcons.checkCircle,
  'check-large': PersonalizationIcons.checkLarge,
  'check-rosette': PersonalizationIcons.checkRosette,
  'envelope': PersonalizationIcons.envelope,
  'exclamation-circle': PersonalizationIcons.exclamationCircle,
  'eye-slash': PersonalizationIcons.eyeSlash,
  'heart': PersonalizationIcons.heart,
  'heart-fill': PersonalizationIcons.heartFill,
  'log-out': PersonalizationIcons.logOut,
  'message-center': PersonalizationIcons.messageCenter,
  'message-left-check': PersonalizationIcons.messageLeftCheck,
  'minus-large': PersonalizationIcons.minusLarge,
  'pen-paper': PersonalizationIcons.penPaper,
  'plus-large': PersonalizationIcons.plusLarge,
  'shopping-cart': PersonalizationIcons.shoppingCart,
  'star': PersonalizationIcons.star,
  'trash-can-alt': PersonalizationIcons.trashCanAlt,
  'trash-can-alt-fill': PersonalizationIcons.trashCanAltFill,
  'user-hexagon': PersonalizationIcons.userHexagon,
};

void main() {
  test('the list of icons is the files of the package, each once', () {
    final files = Directory('assets/icons')
        .listSync()
        .whereType<File>()
        .map((file) => '$_package${file.path}')
        .where((path) => path.endsWith('.svg'))
        .toSet();
    expect(PersonalizationIcons.all.toSet(), files);
    expect(
      PersonalizationIcons.all.length,
      PersonalizationIcons.all.toSet().length,
    );
  });

  test('the icon of the popup is check-shield', () {
    expect(
      PersonalizationIcons.checkShield,
      '${_package}assets/icons/check-shield.svg',
    );
    expect(
      PersonalizationIcons.all,
      contains(PersonalizationIcons.checkShield),
    );
  });

  test('the added icons are in the list, each under its file name', () {
    expect(_added, hasLength(27));
    for (final MapEntry(key: name, value: asset) in _added.entries) {
      expect(asset, '${_package}assets/icons/$name.svg');
      expect(PersonalizationIcons.all, contains(asset));
    }
  });

  test('every icon is drawn in one solid colour, so the host can tint it', () {
    for (final asset in PersonalizationIcons.all) {
      final svg = File(asset.substring(_package.length)).readAsStringSync();
      final paints = RegExp(
        r'(?:fill|stroke)="([^"]*)"',
      ).allMatches(svg).map((match) => match[1]).toSet();
      expect(
        paints.difference(<String?>{'none', 'black', '#000000'}),
        isEmpty,
        reason: asset,
      );
      expect(svg.contains('opacity'), isFalse, reason: asset);
    }
  });
}
