import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:html/dom.dart' as dom;
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/core_providers.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/core/uomoe_core.dart';
import 'package:uomoe/features/discussions/discussion_web.dart';
import 'package:uomoe/features/html/canvas_link.dart';
import 'package:uomoe/features/html/disk_cached_image.dart';
import 'package:uomoe/features/html/open_link.dart';
import 'package:uomoe/features/html/style_filter.dart';
import 'package:uomoe/features/video/canvas_media_video_card.dart';
import 'package:uomoe/features/video/lecture_video_card.dart';
import 'package:uomoe/features/video/studio_video_card.dart';
import 'package:uomoe/features/video/video_routes.dart';

/// Provides the current Canvas OAuth access token for authenticated Canvas
/// resources embedded in HTML (such as inline images), or `null` when signed
/// out. Never log this value.
final canvasAccessTokenProvider = FutureProvider<String?>((ref) async {
  final sessionAsync = ref.watch(canvasSessionProvider);
  final sessionState =
      sessionAsync.whenOrNull(data: (s) => s) ??
      ref.read(canvasAuthProvider).state;
  if (sessionState == SessionState.signedOut) {
    return null;
  }
  try {
    return await ref.read(canvasAuthProvider).accessToken();
  } on CoreException {
    return null;
  }
});

const Set<String> _embeddedMediaTags = {
  'iframe',
  'video',
  'audio',
  'object',
  'embed',
};

/// Renders Canvas HTML content using the app's Material 3 theme, stripping
/// inline colors/backgrounds/fonts, routing links via [linkTargetFor] +
/// [openLinkTarget], authenticating Canvas-hosted images with a Bearer token,
/// and replacing embedded media with "Open in browser" placeholder cards
/// (spec §6.10).
class CanvasHtml extends ConsumerStatefulWidget {
  const CanvasHtml({super.key, required this.html, this.courseId});

  final String html;
  final int? courseId;

  @override
  ConsumerState<CanvasHtml> createState() => _CanvasHtmlState();
}

class _CanvasHtmlState extends ConsumerState<CanvasHtml> {
  String? _accessToken;
  bool _isTokenLoading = true;
  int _tokenVersion = 0;
  OverlayEntry? _imageOverlay;

  Uri get _baseUrl => widget.courseId == null
      ? Uri.https(defaultCanvasHost, '/')
      : Uri.https(defaultCanvasHost, '/courses/${widget.courseId}/');

  void _syncTokenState(AsyncValue<String?> tokenAsync) {
    final nextLoading = tokenAsync.isLoading;
    final nextToken = tokenAsync.whenOrNull(data: (t) => t);
    if (nextToken != _accessToken || nextLoading != _isTokenLoading) {
      _accessToken = nextToken;
      _isTokenLoading = nextLoading;
      _tokenVersion++;
    }
  }

  Future<bool> _handleTapUrl(String rawUrl) async {
    final anchorPrefix = '$_baseUrl#';
    if (rawUrl.startsWith('#') || rawUrl.startsWith(anchorPrefix)) {
      return false;
    }

    final parsed = Uri.tryParse(rawUrl);
    if (parsed == null) return true;

    final resolved = parsed.hasScheme ? parsed : _baseUrl.resolveUri(parsed);
    final target = linkTargetFor(
      resolved,
      videoBranchRoot: videoBranchRootOf(context),
    );
    if (target is AppRoute) {
      final anonymous = anonymousDiscussionWebTarget(ref, target.location);
      if (anonymous != null) {
        await openLinkTarget(context, ref, anonymous);
        return true;
      }
    }
    await openLinkTarget(context, ref, target);
    return true;
  }

  @override
  void dispose() {
    _dismissImageViewer();
    super.dispose();
  }

  void _openImageViewer(ImageProvider image, Uri? linkUrl) {
    _dismissImageViewer();
    final overlay = Overlay.of(context, rootOverlay: true);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayContext) => _ImageViewer(
        image: image,
        onClose: _dismissImageViewer,
        onOpenLink: linkUrl == null
            ? null
            : () {
                _dismissImageViewer();
                if (!mounted) return;
                unawaited(
                  openLinkTarget(
                    context,
                    ref,
                    linkTargetFor(
                      linkUrl,
                      videoBranchRoot: videoBranchRootOf(context),
                    ),
                  ),
                );
              },
      ),
    );
    _imageOverlay = entry;
    overlay.insert(entry);
  }

  void _dismissImageViewer() {
    _imageOverlay?.remove();
    _imageOverlay = null;
  }

  Map<String, String>? _customStylesBuilder(
    dom.Element element,
    ThemeData theme,
  ) {
    final rawStyle = element.attributes.remove('style');
    final filtered = rawStyle != null
        ? filteredInlineStyles(
            parseInlineStyleAttribute(rawStyle),
            tag: element.localName,
          )
        : const <String, String>{};

    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final tagStyles = <String, String>{};

    switch (element.localName) {
      case 'h1':
        _applyHeadingStyle(tagStyles, textTheme.headlineMedium, colorScheme);
      case 'h2':
        _applyHeadingStyle(tagStyles, textTheme.headlineSmall, colorScheme);
      case 'h3':
        _applyHeadingStyle(tagStyles, textTheme.titleLarge, colorScheme);
      case 'h4':
        _applyHeadingStyle(tagStyles, textTheme.titleMedium, colorScheme);
      case 'h5':
        _applyHeadingStyle(tagStyles, textTheme.titleSmall, colorScheme);
      case 'h6':
        _applyHeadingStyle(tagStyles, textTheme.labelLarge, colorScheme);
      case 'a':
        tagStyles['color'] = _cssColor(colorScheme.primary);
        tagStyles['text-decoration'] = 'underline';
      case 'blockquote':
        tagStyles['border-left'] =
            '3px solid ${_cssColor(colorScheme.outlineVariant)}';
        tagStyles['padding-left'] = '12px';
        tagStyles['margin'] = '8px 0';
        tagStyles['color'] = _cssColor(colorScheme.onSurfaceVariant);
      case 'pre':
        tagStyles['background-color'] = _cssColor(
          colorScheme.surfaceContainerHighest,
        );
        tagStyles['color'] = _cssColor(colorScheme.onSurface);
        tagStyles['padding'] = '8px 12px';
        tagStyles['border-radius'] = '8px';
      case 'code':
        tagStyles['background-color'] = _cssColor(
          colorScheme.surfaceContainerHighest,
        );
        tagStyles['color'] = _cssColor(colorScheme.onSurface);
      case 'mark':
        tagStyles['background-color'] = _cssColor(
          colorScheme.tertiaryContainer,
        );
        tagStyles['color'] = _cssColor(colorScheme.onTertiaryContainer);
      case 'hr':
        tagStyles['border-top'] =
            '1px solid ${_cssColor(colorScheme.outlineVariant)}';
      case 'table':
        tagStyles['width'] = '100%';
        tagStyles['margin'] = '8px 0';
        tagStyles['border-collapse'] = 'collapse';
      case 'caption':
        tagStyles['padding'] = '8px 0';
      case 'th':
      case 'td':
        tagStyles['padding'] = '8px';
        tagStyles['vertical-align'] = 'middle';
        if (!_isPresentationTable(element)) {
          tagStyles['border'] =
              '1px solid ${_cssColor(colorScheme.outlineVariant)}';
          if (element.localName == 'th') {
            tagStyles['background-color'] = _cssColor(
              colorScheme.surfaceContainerHighest,
            );
            tagStyles['font-weight'] = '700';
          }
        }
    }

    final merged = <String, String>{...tagStyles, ...filtered};

    // Canvas tables and code blocks often hard-code widths/padding for the
    // desktop web editor. Force them to fit the phone-width content column:
    // a 90%-wide table with a 200px avatar column leaves the name column too
    // narrow and balloons the row height (issue: course Home professor box).
    switch (element.localName) {
      case 'table':
        merged['width'] = '100%';
        merged['max-width'] = '100%';
        merged['margin'] = '8px 0';
      case 'pre':
        // Teacher pages frequently set `padding-left: 40px` on `<pre>`.
        merged['padding'] = '8px 12px';
        merged['margin'] = '8px 0';
    }

    if (element.localName == 'img') {
      merged['max-width'] = '100%';
      if (_isInsideTable(element)) {
        // Ignore the HTML width/height attributes for sizing: on a narrow
        // screen they force the cell (and the table) wider than the content
        // column. The aspect-ratio wrapper still uses the original values.
        merged['width'] = 'auto';
        merged['height'] = 'auto';
        if (_isPresentationTable(element)) {
          merged['max-width'] = '96px';
        }
      }
    }

    return merged.isEmpty ? null : merged;
  }

  Widget? _customWidgetBuilder(dom.Element element) {
    final tag = element.localName;
    if (tag == null || !_embeddedMediaTags.contains(tag)) {
      return null;
    }

    final rawSrc = _extractEmbeddedUrl(element);
    Uri? resolvedUri;
    LinkTarget target = const Ignored();
    if (rawSrc != null) {
      final parsed = Uri.tryParse(rawSrc);
      if (parsed != null) {
        resolvedUri = parsed.hasScheme ? parsed : _baseUrl.resolveUri(parsed);
        target = linkTargetFor(
          resolvedUri,
          videoBranchRoot: videoBranchRootOf(context),
        );
      }
    }

    if (tag == 'iframe' && resolvedUri != null) {
      final videoId = lectureVideoIdOf(resolvedUri);
      if (videoId != null) {
        return LectureVideoCard(
          key: ValueKey('lecture-video-$videoId'),
          videoId: videoId,
        );
      }
      final mediaFileId = canvasMediaFileIdOf(resolvedUri);
      if (mediaFileId != null) {
        return CanvasMediaVideoCard(
          key: ValueKey('canvas-media-$mediaFileId'),
          fileId: mediaFileId,
        );
      }
      final studioEmbed = studioEmbedOf(resolvedUri);
      if (studioEmbed != null) {
        final courseId = studioEmbed.courseId ?? widget.courseId;
        if (courseId != null) {
          return StudioVideoCard(
            key: ValueKey('studio-video-$courseId-${studioEmbed.mediaId}'),
            courseId: courseId,
            mediaId: studioEmbed.mediaId,
            startAt: studioEmbed.startAt,
          );
        }
      }
    }

    final icon = switch (tag) {
      'video' => Icons.play_circle_outline,
      'audio' => Icons.audiotrack_outlined,
      _ => Icons.open_in_browser,
    };

    final displayHost =
        resolvedUri != null &&
            (resolvedUri.scheme == 'http' || resolvedUri.scheme == 'https') &&
            resolvedUri.host.isNotEmpty
        ? resolvedUri.host
        : null;

    return _EmbeddedMediaCard(
      icon: icon,
      host: displayHost,
      onTap: target is Ignored
          ? null
          : () => unawaited(openLinkTarget(context, ref, target)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokenAsync = ref.watch(canvasAccessTokenProvider);
    _syncTokenState(tokenAsync);

    final baseTextStyle = (theme.textTheme.bodyMedium ?? const TextStyle())
        .copyWith(color: colorScheme.onSurface);
    final imageCache = ref.watch(imageCacheStoreProvider);
    final imageAccount = ref.watch(canvasImageAccountProvider);
    final decodeWidth =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(1, 2048);

    // Without a SelectionArea ancestor the RichTexts built by HtmlWidget have
    // no selection registrar, so body text can't be selected or copied.
    return SelectionArea(
      child: HtmlWidget(
        widget.html,
        baseUrl: _baseUrl,
        textStyle: baseTextStyle,
        factoryBuilder: () => _CanvasWidgetFactory(
          getAccessToken: () => _accessToken,
          isTokenLoading: () => _isTokenLoading,
          imageCache: imageCache,
          imageAccount: imageAccount,
          decodeWidth: decodeWidth,
          baseUrl: _baseUrl,
          onImageTap: _openImageViewer,
        ),
        customStylesBuilder: (element) => _customStylesBuilder(element, theme),
        customWidgetBuilder: _customWidgetBuilder,
        onTapUrl: _handleTapUrl,
        rebuildTriggers: [
          _tokenVersion,
          theme.brightness,
          colorScheme.primary,
          colorScheme.onSurface,
          widget.courseId,
          imageAccount,
        ],
      ),
    );
  }
}

void _applyHeadingStyle(
  Map<String, String> target,
  TextStyle? style,
  ColorScheme colorScheme,
) {
  target['color'] = _cssColor(colorScheme.onSurface);
  if (style?.fontSize != null) {
    target['font-size'] = '${style!.fontSize!.toStringAsFixed(1)}px';
  }
  final weight = style?.fontWeight;
  if (weight != null) {
    target['font-weight'] = '${weight.value}';
  }
}

bool _isInsideTable(dom.Element element) {
  for (var node = element.parent; node != null; node = node.parent) {
    if (node.localName == 'table') return true;
  }
  return false;
}

/// Whether [element] sits in a layout table (`role="presentation"` or
/// `border="0"`), which should not get the data-table grid styling.
bool _isPresentationTable(dom.Element element) {
  for (var node = element.parent; node != null; node = node.parent) {
    if (node.localName != 'table') continue;
    final role = node.attributes['role']?.toLowerCase();
    final border = node.attributes['border']?.trim();
    return role == 'presentation' || border == '0';
  }
  return false;
}

String _cssColor(Color color) {
  final r = (color.r * 255).round();
  final g = (color.g * 255).round();
  final b = (color.b * 255).round();
  if (color.a >= 1.0) {
    return 'rgb($r, $g, $b)';
  }
  return 'rgba($r, $g, $b, ${color.a.toStringAsFixed(3)})';
}

String? _extractEmbeddedUrl(dom.Element element) {
  final directSrc = element.attributes['src']?.trim();
  if (directSrc != null && directSrc.isNotEmpty) {
    return directSrc;
  }

  if (element.localName == 'object') {
    final data = element.attributes['data']?.trim();
    if (data != null && data.isNotEmpty) {
      return data;
    }
    for (final param in element.querySelectorAll('param')) {
      final name = param.attributes['name']?.trim().toLowerCase();
      if (name == 'src' || name == 'movie' || name == 'url') {
        final value = param.attributes['value']?.trim();
        if (value != null && value.isNotEmpty) {
          return value;
        }
      }
    }
  }

  if (element.localName == 'video' || element.localName == 'audio') {
    for (final source in element.querySelectorAll('source')) {
      final src = source.attributes['src']?.trim();
      if (src != null && src.isNotEmpty) {
        return src;
      }
    }
  }

  final fallbackAnchor = element.querySelector('a[href]');
  final href = fallbackAnchor?.attributes['href']?.trim();
  if (href != null && href.isNotEmpty) {
    return href;
  }

  return null;
}

class _EmbeddedMediaCard extends StatelessWidget {
  const _EmbeddedMediaCard({
    required this.icon,
    required this.host,
    required this.onTap,
  });

  final IconData icon;
  final String? host;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Card.outlined(
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(icon, color: colorScheme.primary),
          title: Text(l10n.openInBrowser),
          subtitle: host != null ? Text(host!) : null,
          trailing: onTap != null ? const Icon(Icons.open_in_new) : null,
          onTap: onTap,
        ),
      ),
    );
  }
}

class _CanvasWidgetFactory extends WidgetFactory {
  _CanvasWidgetFactory({
    required this.getAccessToken,
    required this.isTokenLoading,
    required this.imageCache,
    required this.imageAccount,
    required this.decodeWidth,
    required this.baseUrl,
    required this.onImageTap,
  });

  final String? Function() getAccessToken;
  final bool Function() isTokenLoading;
  final ImageCacheStore imageCache;
  final String imageAccount;
  final int decodeWidth;
  final Uri baseUrl;
  final void Function(ImageProvider image, Uri? linkUrl) onImageTap;

  @override
  void parse(BuildTree tree) {
    final element = tree.element;
    // Strip legacy presentational attributes that bypass inline CSS filtering.
    element.attributes.remove('bgcolor');
    if (element.localName == 'font') {
      element.attributes
        ..remove('color')
        ..remove('face')
        ..remove('size');
    }
    // Filter inline styles here rather than only in customStylesBuilder: table
    // ops read a cell's `style` attribute while visiting it, before the custom
    // styles builder runs for that cell.
    final rawStyle = element.attributes['style'];
    if (rawStyle != null) {
      final filtered = filteredInlineStyles(
        parseInlineStyleAttribute(rawStyle),
        tag: element.localName,
      );
      if (element.localName == 'td' || element.localName == 'th') {
        // The HTML renderer sizes table columns from content, not CSS widths;
        // a leftover percentage width only squeezes the cell's own content
        // (e.g. the professor's name column on the course Home page).
        filtered
          ..remove('width')
          ..remove('min-width')
          ..remove('max-width');
      }
      if (element.localName == 'pre') {
        // Canvas pages often indent code with `padding-left: 40px` (issue:
        // code block left margin), which fights the app's own padding.
        filtered
          ..remove('padding')
          ..remove('padding-left')
          ..remove('padding-right')
          ..remove('margin')
          ..remove('margin-left')
          ..remove('margin-right');
      }
      element.attributes['style'] = filtered.entries
          .map((e) => '${e.key}: ${e.value}')
          .join('; ');
    }
    if (element.localName == 'pre') {
      tree.register(_codeBlockCopyOp);
    }
    super.parse(tree);
  }

  /// Overlays a copy button on `<pre>` blocks. Runs after the box-model
  /// padding/background ops (so the button sits inside the shaded box) but
  /// before margin (so it isn't offset by the block's outer spacing).
  static final _codeBlockCopyOp = BuildOp(
    debugLabel: 'uomoe-code-block-copy',
    // Between the package's internal BoxModel.background and BoxModel.margin
    // priorities (5e15 + 5e9 and 5e15 + 6e9).
    priority: 5000005500000000,
    onRenderBlock: (tree, placeholder) {
      final text = codeBlockText(tree.element);
      if (text.trim().isEmpty) return placeholder;
      return placeholder.wrapWith(
        (_, child) => _CodeBlockWithCopy(text: text, child: child),
      );
    },
  );

  @override
  ImageProvider? imageProviderFromFileUri(String url) => null;

  @override
  ImageProvider? imageProviderFromNetwork(String url) {
    if (url.isEmpty) return null;
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return null;
    }

    // Only ever send the Canvas token over TLS to the Canvas host itself: an
    // `http://` image link in teacher HTML is upgraded to https first, so the
    // token is never sent in plaintext.
    if (uri.host.toLowerCase() == defaultCanvasHost) {
      final secureUrl = uri.replace(scheme: 'https').toString();
      final token = getAccessToken();
      if (token != null && token.isNotEmpty) {
        return DiskCachedNetworkImage(
          cache: imageCache,
          account: imageAccount,
          url: secureUrl,
          headers: {'Authorization': 'Bearer $token'},
        );
      }
      if (isTokenLoading()) {
        return null;
      }
      return DiskCachedNetworkImage(
        cache: imageCache,
        account: imageAccount,
        url: secureUrl,
      );
    }

    return DiskCachedNetworkImage(
      cache: imageCache,
      account: 'public',
      url: url,
    );
  }

  Uri? _enclosingLinkUrl(dom.Element element) {
    for (var node = element.parent; node != null; node = node.parent) {
      if (node.localName != 'a') continue;
      final href = node.attributes['href']?.trim();
      if (href == null || href.isEmpty) return null;
      final parsed = Uri.tryParse(href);
      if (parsed == null) return null;
      return parsed.hasScheme ? parsed : baseUrl.resolveUri(parsed);
    }
    return null;
  }

  @override
  Widget? buildImageWidget(BuildTree tree, ImageSource src) {
    final uri = Uri.tryParse(src.url);
    if (uri != null &&
        uri.host.toLowerCase() == defaultCanvasHost &&
        isTokenLoading() &&
        getAccessToken() == null) {
      return const Padding(
        padding: EdgeInsets.all(8),
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    final built = super.buildImageWidget(tree, src);
    if (built is! Image) return built;
    // The renderer uses BoxFit.fill, which distorts images whose box (e.g. a
    // table cell) has a different aspect ratio; keep the aspect instead.
    final linkUrl = _enclosingLinkUrl(tree.element);
    return Image(
      image: ResizeImage.resizeIfNeeded(decodeWidth, null, built.image),
      fit: BoxFit.contain,
      // Only make the image tappable once a frame has decoded; placeholders
      // and failed images stay inert.
      frameBuilder: (context, child, frame, _) {
        if (frame == null) return child;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onImageTap(built.image, linkUrl),
          child: child,
        );
      },
      errorBuilder: built.errorBuilder,
      loadingBuilder: built.loadingBuilder,
      excludeFromSemantics: built.excludeFromSemantics,
      semanticLabel: built.semanticLabel,
    );
  }
}

class _ImageViewer extends StatelessWidget {
  const _ImageViewer({
    required this.image,
    required this.onClose,
    this.onOpenLink,
  });

  final ImageProvider image;
  final VoidCallback onClose;
  final VoidCallback? onOpenLink;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Material(
      color: Colors.black.withValues(alpha: 0.92),
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onClose,
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 5,
                child: Center(
                  // Absorb taps on the image itself; taps on the dark area
                  // reach the dismissing GestureDetector above.
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {},
                    child: Image(image: image, fit: BoxFit.contain),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: SafeArea(
              child: IconButton(
                tooltip: l10n.close,
                onPressed: onClose,
                color: Colors.white,
                icon: const Icon(Icons.close),
              ),
            ),
          ),
          if (onOpenLink != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: SafeArea(
                child: Center(
                  child: FilledButton.tonalIcon(
                    onPressed: onOpenLink,
                    icon: const Icon(Icons.open_in_new),
                    label: Text(l10n.openLink),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Plain text of a `<pre>` element as it should land on the clipboard:
/// `<br>` becomes a newline and trailing blank lines are dropped.
@visibleForTesting
String codeBlockText(dom.Element element) {
  final buffer = StringBuffer();
  void visit(dom.Node node) {
    if (node is dom.Text) {
      buffer.write(node.data);
    } else if (node is dom.Element && node.localName == 'br') {
      buffer.write('\n');
    } else {
      node.nodes.forEach(visit);
    }
  }

  element.nodes.forEach(visit);
  return buffer.toString().replaceFirst(RegExp(r'\s+$'), '');
}

class _CodeBlockWithCopy extends StatefulWidget {
  const _CodeBlockWithCopy({required this.text, required this.child});

  final String text;
  final Widget child;

  @override
  State<_CodeBlockWithCopy> createState() => _CodeBlockWithCopyState();
}

class _CodeBlockWithCopyState extends State<_CodeBlockWithCopy> {
  Timer? _resetTimer;
  bool _copied = false;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.text));
    if (!mounted) return;
    setState(() => _copied = true);
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    return Stack(
      children: [
        widget.child,
        Positioned(
          top: 4,
          right: 4,
          // Keep the button out of text selection so selecting across the
          // block doesn't pick up stray characters.
          child: SelectionContainer.disabled(
            child: IconButton(
              key: const ValueKey('code-block-copy'),
              tooltip: _copied ? l10n.codeBlockCopied : l10n.codeBlockCopy,
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              style: IconButton.styleFrom(
                backgroundColor: colorScheme.surfaceContainerHigh.withValues(
                  alpha: 0.85,
                ),
              ),
              color: _copied
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
              icon: Icon(_copied ? Icons.check : Icons.content_copy),
              onPressed: _copy,
            ),
          ),
        ),
      ],
    );
  }
}
