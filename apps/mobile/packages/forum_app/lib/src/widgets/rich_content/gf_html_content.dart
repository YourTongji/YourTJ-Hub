import 'package:core/core.dart' show MathSegment, extractMathSegments;
import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' show parseFragment;
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:ui_kit/ui_kit.dart';

import 'gf_code_block.dart';
import 'gf_math.dart';
import 'gf_table.dart';

/// Shared shell for server-rendered rich content (Wiki pages, course reviews).
///
/// The data source stays what it is — goldmark HTML rendered by `HtmlWidget`,
/// which keeps heading ids, TOC anchors and relative URLs working — but the
/// typography, code policy and table policy come from the shared
/// [GfRichContentTypography] profile and the shared code/table widgets, so the
/// HTML surfaces cannot drift from the Markdown post renderer.
///
/// Callers keep their own hooks: [factoryBuilder] for anchor semantics,
/// [customWidgetBuilder] for extra element overrides (images) and
/// [customStylesBuilder] for surface-specific styles. Those run *after* the
/// shared policy, except that `<pre>` is always owned by the shared code block.
class GfHtmlContent extends StatelessWidget {
  const GfHtmlContent({
    super.key,
    required this.html,
    required this.profile,
    this.colors,
    this.htmlKey,
    this.baseUrl,
    this.factoryBuilder,
    this.customWidgetBuilder,
    this.customStylesBuilder,
    this.onTapUrl,
    this.buildAsync = false,
  });

  final String html;
  final GfRichContentTypography profile;

  /// Palette override for share cards (same contract as `GfMarkdownView.colors`);
  /// ordinary reading uses the app theme.
  final GfColors? colors;

  /// Forwarded to the underlying `HtmlWidget` so callers keep anchor scrolling.
  final Key? htmlKey;

  /// Forwarded to the underlying `HtmlWidget`; relative and scheme-relative
  /// links resolve against it (Wiki keeps its server-side URL semantics).
  final Uri? baseUrl;

  final WidgetFactory Function()? factoryBuilder;
  final CustomWidgetBuilder? customWidgetBuilder;
  final CustomStylesBuilder? customStylesBuilder;
  final Future<bool> Function(String url)? onTapUrl;
  final bool buildAsync;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = this.colors ?? GfTheme.colorsOf(context);
    final GfBorders borders = GfTheme.bordersOf(context);
    final CustomStylesBuilder shared = gfHtmlContentStyles(
      profile: profile,
      colors: colors,
      borders: borders,
    );
    final CustomWidgetBuilder sharedWidgets = gfHtmlContentWidgets(
      profile: profile,
    );

    return GfSelectionArea(
      // Reserve every decoded source character before any HTML text node can
      // allocate an Emoji placeholder. This protects collisions across nodes.
      selectionSource: parseFragment(html).text ?? '',
      child: HtmlWidget(
        gfHtmlWithMath(html),
        key: htmlKey,
        baseUrl: baseUrl,
        // The default factory keeps the shared policy for the elements the HTML
        // renderer builds itself (the table scroll wrapper).
        factoryBuilder: factoryBuilder ?? GfHtmlWidgetFactory.new,
        buildAsync: buildAsync,
        textStyle: profile.body,
        onTapUrl: onTapUrl,
        customStylesBuilder: (element) => <String, String>{
          ...?shared(element),
          ...?customStylesBuilder?.call(element),
        },
        customWidgetBuilder: (element) =>
            sharedWidgets(element) ?? customWidgetBuilder?.call(element),
      ),
    );
  }
}

/// Widget factory that applies the shared rich-content policy to the elements
/// the HTML renderer builds itself.
///
/// `<pre>` is replaced by [GfCodeBlock] before this matters; the remaining
/// built-in scroll view is the table wrapper, which gets the same viewport and
/// visible scroll cue the Markdown path shows.
class GfHtmlWidgetFactory extends WidgetFactory {
  @override
  Widget? buildText(
    BuildTree tree,
    InheritedProperties resolved,
    InlineSpan text,
  ) => Builder(
    builder: (context) {
      final style = resolved.prepareTextStyle();
      final rendered = buildTwemojiTextSpan(
        context,
        text,
        inheritedStyle: style,
        // HtmlWidget has already resolved system scaling into [style].
        textScaler: TextScaler.linear(1),
      );
      return super.buildText(tree, resolved, rendered) ??
          const SizedBox.shrink();
    },
  );

  @override
  Widget? buildHorizontalScrollView(BuildTree tree, Widget child) =>
      GfHorizontalScrollGestureGuard(child: child);
}

/// Shared inline styles for server-rendered rich content.
CustomStylesBuilder gfHtmlContentStyles({
  required GfRichContentTypography profile,
  required GfColors colors,
  required GfBorders borders,
}) => (element) {
  final String line = gfCssColor(colors.line);
  switch (element.localName) {
    case 'p':
      return <String, String>{'margin': '0 0 ${profile.paragraphSpacing}px'};
    case 'h1':
    case 'h2':
    case 'h3':
    case 'h4':
    case 'h5':
    case 'h6':
      final TextStyle heading = switch (element.localName) {
        'h1' => profile.h1,
        'h2' => profile.h2,
        'h3' => profile.h3,
        'h4' => profile.h4,
        'h5' => profile.h5,
        _ => profile.h6,
      };
      return <String, String>{
        'font-size': '${heading.fontSize}px',
        'font-weight': '${heading.fontWeight?.value ?? 400}',
        'line-height': '${heading.height}',
        'color': gfCssColor(heading.color ?? colors.baseContent),
        'margin':
            '${profile.blockSpacing * 2}px 0 '
            '${profile.blockSpacing}px',
      };
    case 'strong':
      // Web and the Markdown renderer both use the platform's bold weight;
      // keeping 700 here avoids a per-renderer emphasis drift.
      return <String, String>{'font-weight': '700'};
    case 'em':
      return <String, String>{'font-style': 'italic'};
    case 'code':
      return <String, String>{
        'font-size': '${profile.inlineCode.fontSize}px',
        'font-family': GfRichContentTypography.codeFontFamily,
        'color': gfCssColor(profile.inlineCode.color ?? colors.error),
        'background-color': gfCssColor(colors.base200),
        'padding': '1px 4px',
        'border-radius': '4px',
      };
    case 'blockquote':
      return <String, String>{
        'border-left': '${profile.quoteSide}px solid $line',
        'background-color': gfCssColor(colors.base200.withValues(alpha: .7)),
        'color': gfCssColor(profile.quote.color ?? colors.baseContent),
        'padding':
            '${profile.quotePadding.top}px '
            '${profile.quotePadding.right}px '
            '${profile.quotePadding.bottom}px '
            '${profile.quotePadding.left}px',
        'margin': '${profile.blockSpacing}px 0',
      };
    case 'table':
      return gfHtmlTableStyles(
        profile: profile,
        colors: colors,
        borders: borders,
      );
    case 'th':
      return gfHtmlTableCellStyles(
        profile: profile,
        colors: colors,
        borders: borders,
        header: true,
      );
    case 'td':
      return gfHtmlTableCellStyles(
        profile: profile,
        colors: colors,
        borders: borders,
        header: false,
      );
    case 'ul':
    case 'ol':
      return <String, String>{
        'padding-left': '${profile.listIndent}px',
        'margin': '${profile.blockSpacing}px 0',
      };
    case 'li':
      return <String, String>{'margin-bottom': '${profile.listSpacing}px'};
    case 'a':
      return gfHtmlLinkStyles(colors);
    case 'hr':
      return <String, String>{
        'border': '0',
        'border-top': '${borders.width}px solid $line',
        'margin': '${profile.blockSpacing * 2}px 0',
      };
    default:
      return const <String, String>{};
  }
};

/// Keep HTML anchors consistent with the app's Markdown links.
Map<String, String> gfHtmlLinkStyles(GfColors colors) => <String, String>{
  'color': gfCssColor(colors.primary),
  'text-decoration': 'none',
};

/// Shared element overrides for server-rendered rich content.
///
/// Only `<pre>` and the math marks from [gfHtmlWithMath] are owned here: they
/// become the same [GfCodeBlock] / [GfMath] the Markdown path uses, so
/// highlighting, copy, formulas and horizontal scrolling cannot drift.
/// Every other element is left to the caller (and then to the renderer).
CustomWidgetBuilder gfHtmlContentWidgets({
  required GfRichContentTypography profile,
}) => (element) {
  if (element.localName == _mathTag) {
    final bool display = element.attributes.containsKey('data-display');
    final Widget math = GfMath(
      tex: element.attributes['data-tex'] ?? '',
      display: display,
      source: element.attributes['data-source'] ?? '',
      style: profile.body,
    );
    return display ? math : InlineCustomWidget(child: math);
  }
  if (element.localName != 'pre') return null;
  final code = element.querySelector('code');
  return GfCodeBlock(
    profile: profile,
    code: code?.text ?? element.text,
    language: _languageFromClass(code?.className ?? element.className),
  );
};

const String _mathTag = 'gf-math';

/// Web 的 KaTeX 同样跳过这些元素里的文字。
const Set<String> _mathSkipped = <String>{
  'pre',
  'code',
  'script',
  'style',
  'textarea',
};

/// 服务端把公式原样留在 HTML 文字里（Web 再交给 KaTeX）；这里把文字节点中的公式
/// 换成 `<gf-math>` 标记，由 [gfHtmlContentWidgets] 渲染成 [GfMath]。
@visibleForTesting
String gfHtmlWithMath(String html) {
  if (!html.contains(r'$') && !html.contains(r'\')) return html;
  final dom.DocumentFragment fragment = parseFragment(html);
  var changed = false;
  void visit(dom.Node parent) {
    for (final dom.Node node in parent.nodes.toList()) {
      if (node is dom.Element) {
        if (!_mathSkipped.contains(node.localName)) visit(node);
        continue;
      }
      if (node is! dom.Text) continue;
      final String text = node.data;
      final List<MathSegment> segments = extractMathSegments(text);
      if (segments.isEmpty) continue;
      changed = true;
      var cursor = 0;
      for (final MathSegment segment in segments) {
        if (segment.start > cursor) {
          parent.insertBefore(
            dom.Text(text.substring(cursor, segment.start)),
            node,
          );
        }
        final dom.Element mark = dom.Element.tag(_mathTag)
          ..attributes['data-tex'] = segment.text
          ..attributes['data-source'] = text.substring(
            segment.start,
            segment.end,
          );
        if (segment.display) mark.attributes['data-display'] = '';
        parent.insertBefore(mark, node);
        cursor = segment.end;
      }
      if (cursor < text.length) {
        parent.insertBefore(dom.Text(text.substring(cursor)), node);
      }
      node.remove();
    }
  }

  visit(fragment);
  return changed ? fragment.outerHtml : html;
}

/// Reads `language-xxx` / `lang-xxx` from a class attribute.
String _languageFromClass(String className) {
  for (final String name in className.split(' ')) {
    for (final String prefix in const <String>['language-', 'lang-']) {
      if (name.startsWith(prefix) && name.length > prefix.length) {
        return name.substring(prefix.length);
      }
    }
  }
  return '';
}

final RegExp _htmlBlockBreak = RegExp(
  r'<br\s*/?>|</p>|</li>|</h[1-6]>|</blockquote>|</tr>|</div>',
  caseSensitive: false,
);
final RegExp _htmlScriptOrStyle = RegExp(
  r'<(script|style)[^>]*>.*?</\1>',
  caseSensitive: false,
  dotAll: true,
);
final RegExp _htmlTag = RegExp(r'<[^>]+>');
final RegExp _htmlWhitespace = RegExp(r'[ \t\r\n]+');

/// Flattens server-rendered HTML into a single-line preview string.
///
/// Used by truncated surfaces (my-reviews rows, the delete confirmation) so they
/// derive from the same `contentHtml` the full reader shows instead of leaking
/// raw Markdown markers like `## 课程内容`.
///
/// XXX: strip-tags only — block structure, image alt text and code blocks
/// collapse into one line, and only the common entities are decoded. Swap in a
/// DOM walk if a preview ever needs more than readable prose.
String gfPlainTextFromHtml(String html) => html
    .replaceAll(_htmlScriptOrStyle, ' ')
    .replaceAll(_htmlBlockBreak, ' ')
    .replaceAll(_htmlTag, '')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll(_htmlWhitespace, ' ')
    .trim();
