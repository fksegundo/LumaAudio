import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

void openArtistPage(
  BuildContext context, {
  String? artistId,
  String? artistName,
}) {
  if (artistId != null && artistId.isNotEmpty) {
    context.push('/library/artist/$artistId');
    return;
  }
  final trimmed = artistName?.trim();
  if (trimmed != null && trimmed.isNotEmpty) {
    context.push('/library/artist/resolve?name=${Uri.encodeComponent(trimmed)}');
  }
}
