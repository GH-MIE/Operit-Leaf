// ignore_for_file: file_names

import 'dart:ui' show Brightness;

import 'package:flutter/painting.dart';

import 'package:operit2/ui/common/code_editor/syntax/CodeSyntaxToken.dart';

/// Supplies color-only token styles so highlighting cannot alter wrapping.
class CodeSyntaxPalette {
  /// Selects a shared palette through Flutter's theme brightness abstraction.
  const CodeSyntaxPalette(this.brightness);

  final Brightness brightness;

  /// Returns a token color with distinct light and dark surface contrast.
  Color color(CodeSyntaxTokenKind kind) {
    final dark = brightness == Brightness.dark;
    return switch (kind) {
      CodeSyntaxTokenKind.keyword =>
        dark ? const Color(0xFFAAAAAA) : const Color(0xFF5A5A5A),
      CodeSyntaxTokenKind.type || CodeSyntaxTokenKind.tag =>
        dark ? const Color(0xFFBEBEBE) : const Color(0xFF5A5A5A),
      CodeSyntaxTokenKind.literal || CodeSyntaxTokenKind.number =>
        dark ? const Color(0xFFC3C3C3) : const Color(0xFF5A5A5A),
      CodeSyntaxTokenKind.string || CodeSyntaxTokenKind.inserted =>
        dark ? const Color(0xFFC8C8C8) : const Color(0xFF5A5A5A),
      CodeSyntaxTokenKind.comment =>
        dark ? const Color(0xFF9B9B9B) : const Color(0xFF737373),
      CodeSyntaxTokenKind.function || CodeSyntaxTokenKind.heading =>
        dark ? const Color(0xFFAFAFAF) : const Color(0xFF555555),
      CodeSyntaxTokenKind.property || CodeSyntaxTokenKind.variable =>
        dark ? const Color(0xFFCDCDCD) : const Color(0xFF5F5F5F),
      CodeSyntaxTokenKind.operator || CodeSyntaxTokenKind.punctuation =>
        dark ? const Color(0xFFC3C3C3) : const Color(0xFF646464),
      CodeSyntaxTokenKind.meta || CodeSyntaxTokenKind.link =>
        dark ? const Color(0xFFB9B9B9) : const Color(0xFF5F5F5F),
      CodeSyntaxTokenKind.deleted =>
        dark ? const Color(0xFFB4B4B4) : const Color(0xFF5A5A5A),
    };
  }

  /// Produces a foreground-only span style, inheriting all paragraph metrics.
  TextStyle style(CodeSyntaxTokenKind kind) => TextStyle(color: color(kind));

  /// Compares palette appearance without invalidating unchanged render caches.
  @override
  bool operator ==(Object other) =>
      other is CodeSyntaxPalette && other.brightness == brightness;

  /// Hashes the appearance shared by all highlighted paragraphs.
  @override
  int get hashCode => brightness.hashCode;
}
