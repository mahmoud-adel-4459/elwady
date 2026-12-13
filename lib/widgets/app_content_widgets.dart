import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';

class AppText extends Text {
  const AppText(
    super.data, {
    super.key,
    super.style,
    super.strutStyle,
    super.textAlign,
    super.textDirection,
    super.locale,
    super.softWrap,
    super.overflow,
    super.textScaler,
    super.maxLines,
    super.semanticsLabel,
    super.textWidthBasis,
    super.textHeightBehavior,
  });

  @override
  Widget build(BuildContext context) {
    final copy = context
        .select<AppProvider?, String>((app) => app?.appText(data!) ?? data!);
    if (copy == data) return super.build(context);
    return Text(copy,
        style: style,
        strutStyle: strutStyle,
        textAlign: textAlign,
        textDirection: textDirection,
        locale: locale,
        softWrap: softWrap,
        overflow: overflow,
        textScaler: textScaler,
        maxLines: maxLines,
        semanticsLabel: semanticsLabel,
        textWidthBasis: textWidthBasis,
        textHeightBehavior: textHeightBehavior);
  }
}

class AppLogo extends StatelessWidget {
  const AppLogo(this.defaultAsset,
      {super.key, this.width, this.fit = BoxFit.contain});

  final String defaultAsset;
  final double? width;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final logo =
        context.select<AppProvider?, String?>((app) => app?.appLogoUrl);
    final fallback = Image.asset(defaultAsset, width: width, fit: fit);
    if (logo == null) return fallback;
    return Image.network(logo,
        width: width, fit: fit, errorBuilder: (_, __, ___) => fallback);
  }
}
