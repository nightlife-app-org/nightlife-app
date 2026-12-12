import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// Photo with a dark gradient so text on top stays readable.
class CoverImage extends StatelessWidget {
  const CoverImage({super.key, this.url, this.gradient = true});

  final String? url;
  final bool gradient;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2A1748), NColors.surface],
        ),
      ),
      child: const Center(
        child: Icon(Icons.nightlife, size: 40, color: NColors.textMuted),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        if (url == null)
          placeholder
        else if (url!.startsWith('asset://'))
          Image.asset(
            url!.substring('asset://'.length),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => placeholder,
          )
        else
          CachedNetworkImage(
            imageUrl: url!,
            fit: BoxFit.cover,
            placeholder: (_, _) => Container(color: NColors.surfaceHigh),
            errorWidget: (_, _, _) => placeholder,
          ),
        if (gradient)
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.35, 1],
                colors: [Colors.transparent, Color(0xE60B0B10)],
              ),
            ),
          ),
      ],
    );
  }
}
