import 'dart:convert';
import 'dart:typed_data';
import '../models/content_v2.dart';
import '../models/theme_config.dart';

class StaticSiteDesignTokens {
  final String background;
  final String foreground;
  final String accent;

  const StaticSiteDesignTokens({
    this.background = '#f5f2eb',
    this.foreground = '#272b27',
    this.accent = '#9b4937',
  });

  factory StaticSiteDesignTokens.fromTheme(InstalledTheme theme) =>
      StaticSiteDesignTokens(
        background: theme.tokens['background'] ?? '#f5f2eb',
        foreground: theme.tokens['foreground'] ?? '#272b27',
        accent: theme.tokens['accent'] ?? '#9b4937',
      );
}

/// Pure-Dart multi-page static website generator following the Atelier theme structure.
///
/// Produces complete static HTML routes, shared stylesheet, sitemap, robots.txt,
/// favicon.svg, and normalized media assets ready for direct hosting or PKZIP export
/// on Android, iOS, Desktop, and Web without Node.js or external build tools.
class StaticSiteGenerator {
  StaticSiteGenerator._();

  static final RegExp _safeHexColor = RegExp(r'^#[0-9a-fA-F]{3,8}$');

  static String _safeColor(String candidate, String fallback) =>
      _safeHexColor.hasMatch(candidate.trim()) ? candidate.trim() : fallback;

  static String _escapeHtml(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
  }

  static String _safeHref(String rawHref) {
    final href = rawHref.trim();
    if (href.isEmpty) return '#';
    if (href.startsWith('/') && !href.startsWith('//') && !href.contains(r'\')) {
      return href;
    }
    final uri = Uri.tryParse(href);
    if (uri != null && const {'http', 'https', 'mailto', 'tel'}.contains(uri.scheme.toLowerCase())) {
      return href;
    }
    return '#';
  }

  static String _detectImageExt(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'jpg';
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return 'png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'webp';
    }
    return 'webp';
  }

  /// Collects all `/media/...` source paths referenced across published content.
  static Set<String> collectReferencedMedia(ContentV2 data) {
    final srcs = <String>{};

    void addSrc(String? src) {
      if (src != null &&
          (src.startsWith('/media/') || src.startsWith('/images/')) &&
          !src.contains('..')) {
        srcs.add(src);
      }
    }

    void scanRichDoc(RichTextDocumentV2 doc) {
      for (final block in doc.blocks) {
        if (block is RichGalleryBlock) {
          for (final img in block.images) {
            addSrc(img.src);
          }
        } else if (block is RichFormattedBlock) {
          for (final child in block.children) {
            if (child is RichImageNode) {
              addSrc(child.media.src);
            }
          }
        }
      }
    }

    for (final page in data.pages.where((p) => p.published)) {
      for (final block in page.blocks) {
        if (block is RichTextPageBlock) {
          scanRichDoc(block.document);
        } else if (block is ImagePageBlock) {
          addSrc(block.media?.src);
        } else if (block is GalleryPageBlock) {
          for (final img in block.images) {
            addSrc(img.src);
          }
        }
      }
    }

    for (final item in data.items.where((i) => i.published)) {
      addSrc(item.coverImage?.src);
      final collection =
          data.collections.where((c) => c.id == item.collectionId).firstOrNull;
      if (collection == null) continue;
      for (final field in collection.fields) {
        final raw = item.values[field.id];
        if (field.type == 'gallery' && raw is List) {
          for (final entry in raw.whereType<Map<String, dynamic>>()) {
            addSrc(entry['src'] as String?);
          }
        } else if (field.type == 'text' &&
            field.format == 'rich' &&
            raw is Map<String, dynamic>) {
          scanRichDoc(RichTextDocumentV2.fromJson(raw));
        }
      }
    }

    return srcs;
  }

  static String _routeToArchivePath(String routePath) {
    final trimmed = routePath.replaceAll(RegExp(r'^/+|/+$'), '');
    return trimmed.isEmpty ? 'index.html' : '$trimmed/index.html';
  }

  static String _formatPersianNumber(int n) {
    const digits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    return n.toString().split('').map((ch) {
      final code = ch.codeUnitAt(0) - 48;
      return (code >= 0 && code <= 9) ? digits[code] : ch;
    }).join('');
  }

  static String _buildCss(StaticSiteDesignTokens tokens) {
    final bg = _safeColor(tokens.background, '#f5f2eb');
    final fg = _safeColor(tokens.foreground, '#272b27');
    final accent = _safeColor(tokens.accent, '#9b4937');

    return '''*{box-sizing:border-box}
body{margin:0;background:$bg;color:$fg;font-family:Arial,Helvetica,sans-serif;line-height:1.7;font-size:15px}
a{color:inherit;text-decoration:none}
a:hover{color:#895c42}
header,footer{display:flex;justify-content:space-between;align-items:center;gap:24px;padding:24px 6vw;border-bottom:1px solid #dedbd5}
nav{display:flex;gap:26px;flex-wrap:wrap}
.brand{font-family:Georgia,serif;font-size:25px;letter-spacing:.02em;direction:ltr}
main{max-width:1360px;margin:auto;padding:68px 6vw}
h1{font-family:Georgia,'Times New Roman',serif;font-size:clamp(40px,6vw,76px);font-weight:400;line-height:1.15;margin:24px 0}
h2{font-family:Georgia,serif;font-weight:400;font-size:28px}
.eyebrow{letter-spacing:3px;font:11px Arial;color:$accent}
.hero{max-width:1000px;margin:25px 0 100px}
.hero h1{max-width:980px}
.hero p{max-width:580px;color:#666}
.section-title{margin-bottom:30px}
.grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:34px 42px}
.card{display:block;border-top:1px solid #ccc;padding-top:16px}
.card[hidden]{display:none}
.card img{width:100%;height:clamp(240px,35vw,490px);object-fit:contain;background:#ece9e3}
.card h2{margin:14px 0 2px}
.muted,.back-link,.v2-item-card p,.v2-item-card time,.v2-page-image figcaption{color:#666}
.category-list{font-size:11px;text-transform:uppercase;letter-spacing:1.4px;color:$accent;margin:8px 0}
.category-filters{display:flex;gap:10px;flex-wrap:wrap;margin:0 0 28px}
.category-filters button{border:1px solid #dedbd5;background:transparent;border-radius:99px;padding:6px 16px;min-height:44px;padding-block:12px;cursor:pointer;font:inherit;font-size:12px}
.category-filters button.active,.category-filters button:hover{background:#343c34;color:#fff;border-color:#343c34}
.gallery{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:24px;margin-top:38px}
figure{margin:0}
figure img{width:100%;height:auto;display:block}
figcaption{color:#666;font-size:12px;margin-top:8px}
.prose{white-space:pre-wrap;max-width:880px;font-size:16px;line-height:2;margin-top:34px}
footer{margin-top:70px;border-top:1px solid #dedbd5;border-bottom:0;flex-wrap:wrap;font-size:13px}
footer a{text-decoration:underline;text-underline-offset:3px}
.v2-collection-view{margin:40px 0}
.v2-collection-heading{display:flex;justify-content:space-between;align-items:center;gap:14px}
.v2-collection-heading a{text-decoration:underline}
.v2-collection-items{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:24px}
.v2-collection-view.v2-view-list .v2-collection-items,.v2-collection-items.v2-view-list{grid-template-columns:1fr}
.v2-item-card{display:block;border-top:1px solid #ccc;padding-top:14px}
.v2-item-card>img{width:100%;height:clamp(220px,32vw,420px);object-fit:contain;background:#ece9e3}
.v2-item-card h3,.v2-item-card h2{margin:10px 0 4px}
.v2-item-card time{display:block;margin-top:8px;font-size:13px}
.v2-collection-items .v2-item-card[hidden]{display:none}
.v2-collection-items.v2-view-list .v2-item-card{display:grid;grid-template-columns:minmax(140px,28%) 1fr;column-gap:20px;align-items:start}
.v2-collection-items.v2-view-list .v2-item-card>img{grid-row:span 3;height:180px}
.v2-collection-items.v2-kind-gallery .v2-item-card p{display:none}
.v2-collection-view.v2-view-masonry .v2-collection-items{display:block;columns:2;column-gap:24px}
.v2-collection-view.v2-view-masonry .v2-item-card{display:inline-block;width:100%;margin-bottom:24px;break-inside:avoid}
.v2-collection-items.v2-kind-gallery.v2-view-masonry{display:block;columns:3 220px;column-gap:20px}
.v2-collection-items.v2-kind-gallery.v2-view-masonry .v2-item-card{display:inline-block;width:100%;margin:0 0 20px;break-inside:avoid}
.v2-collection-items.v2-kind-gallery.v2-view-masonry .v2-item-card>img{height:auto}
.v2-rich-block{white-space:pre-wrap;line-height:1.9;display:flow-root}
.v2-align-start{text-align:start}.v2-align-center{text-align:center}.v2-align-end{text-align:end}
.v2-size-small{font-size:.875em}.v2-size-normal{font-size:1em}.v2-size-large{font-size:1.25em}
.v2-inline-image-wrap{display:inline}
.v2-inline-image-wrap .v2-inline-image{display:block;width:100%;height:auto;max-width:min(100%,880px)}
.v2-inline-image-wrap.v2-inline-image-wrap-start,.v2-inline-image-wrap.v2-inline-image-wrap-end{display:block;float:inline-start;width:min(42%,360px);margin-block:.35rem;margin-inline-end:1rem}
.v2-inline-image-wrap.v2-inline-image-wrap-end{float:inline-end;margin-inline-end:0;margin-inline-start:1rem}
.v2-inline-image-wrap.v2-inline-image-block-start,.v2-inline-image-wrap.v2-inline-image-block-center,.v2-inline-image-wrap.v2-inline-image-block-end{display:block;max-width:100%;margin-block:.75rem}
.v2-inline-image-wrap.v2-inline-image-block-start{margin-inline-start:0;margin-inline-end:auto}
.v2-inline-image-wrap.v2-inline-image-block-center{margin-inline-start:auto;margin-inline-end:auto}
.v2-inline-image-wrap.v2-inline-image-block-end{margin-inline-start:auto;margin-inline-end:0}
.v2-inline-image-wrap:not(.v2-inline-image-wrap-start):not(.v2-inline-image-wrap-end){width:max-content}
.v2-page-image{max-width:100%;margin:2rem 0}
.v2-page-image img{display:block;max-width:100%;height:auto}
.v2-image-align-start{margin-inline-start:0;margin-inline-end:auto}
.v2-image-align-center{margin-inline-start:auto;margin-inline-end:auto}
.v2-image-align-end{margin-inline-start:auto;margin-inline-end:0}
.v2-page-image.v2-image-size-small{width:min(42%,360px)}
.v2-page-image.v2-image-size-medium{width:min(68%,640px)}
.v2-page-image.v2-image-size-large{width:100%}
.v2-page-image figcaption{text-align:center;font-size:.9rem;margin-top:.5rem}
.v2-page-gallery.v2-gallery-list{grid-template-columns:1fr}
.v2-page-gallery.v2-gallery-list figure{display:grid;grid-template-columns:minmax(140px,28%) 1fr;align-items:center;gap:20px}
.v2-page-gallery.v2-gallery-list figure img{grid-row:span 2}
.v2-page-gallery.v2-gallery-masonry{display:block;columns:3 220px;column-gap:24px}
.v2-page-gallery.v2-gallery-masonry figure{display:inline-block;width:100%;margin:0 0 24px;break-inside:avoid}
.v2-pagination{display:flex;align-items:center;justify-content:center;gap:24px;margin:28px 0}
.v2-pagination a,.v2-show-more{border:1px solid #d7d5cf;padding:9px 18px;min-height:44px;border-radius:5px;background:transparent;font:inherit;cursor:pointer}
.v2-show-more{display:block;margin:28px auto}
.v2-pagination a:hover,.v2-show-more:hover{background:#343c34;color:#fff}
.gallery-photo-detail{max-width:1080px;margin:24px auto}
.gallery-photo-detail figure img{max-height:75vh;object-fit:contain}
.gallery-item-navigation{display:flex;justify-content:space-between;align-items:center;gap:16px;margin:14px 0}
.gallery-item-navigation a{text-decoration:underline}
.item-cover{display:block;width:100%;max-height:70vh;object-fit:contain;margin:24px auto}
a:focus-visible,button:focus-visible{outline:3px solid $accent;outline-offset:3px}
@media(max-width:700px){.v2-collection-items.v2-kind-gallery.v2-view-masonry{columns:2 140px}.v2-collection-items.v2-view-list .v2-item-card{grid-template-columns:1fr}.v2-collection-items.v2-view-list .v2-item-card>img{grid-row:auto;height:250px}.v2-pagination{gap:12px}.v2-pagination a{padding:8px 12px}}
@media(max-width:650px){header{align-items:flex-start;flex-direction:column}nav{gap:18px}.grid,.gallery,.v2-collection-items{grid-template-columns:1fr}.v2-collection-view.v2-view-masonry .v2-collection-items{columns:1}main{padding-top:40px}.hero{margin-bottom:65px}.card img{height:320px}.v2-inline-image-wrap.v2-inline-image-wrap-start,.v2-inline-image-wrap.v2-inline-image-wrap-end{width:44%}.v2-page-image.v2-image-size-small{width:55%}.v2-page-image.v2-image-size-medium{width:78%}.v2-page-gallery.v2-gallery-masonry{columns:2 140px}.v2-page-gallery.v2-gallery-list figure{grid-template-columns:minmax(90px,30%) 1fr;gap:12px}}
''';
  }

  static String _defaultFaviconSvg(String siteName, StaticSiteDesignTokens tokens) {
    final trimmed = siteName.trim();
    final letter = trimmed.isNotEmpty ? _escapeHtml(trimmed.substring(0, 1)) : 'A';
    final accent = _safeColor(tokens.accent, '#9b4937');
    final bg = _safeColor(tokens.background, '#f5f2eb');
    return '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <rect width="64" height="64" rx="14" fill="$accent"/>
  <text x="50%" y="54%" dominant-baseline="middle" text-anchor="middle" fill="$bg" font-family="Georgia, serif" font-size="34">$letter</text>
</svg>
''';
  }

  static String _renderShell({
    required ContentV2 data,
    required String title,
    required String description,
    required String bodyHtml,
    required StaticSiteDesignTokens tokens,
    required int year,
  }) {
    final siteName = data.site.name;
    final dir = data.site.direction == 'rtl' ? 'rtl' : 'ltr';
    final lang = data.site.language.trim().isNotEmpty
        ? data.site.language.trim()
        : (dir == 'rtl' ? 'fa' : 'en');
    final fullTitle =
        title == siteName ? _escapeHtml(siteName) : '${_escapeHtml(title)} — ${_escapeHtml(siteName)}';

    final publishedPages = data.pages.where((p) => p.published).toList();
    final homePage = publishedPages.where((p) => p.slug == 'home').firstOrNull;
    final homeTitle = homePage?.title ?? (dir == 'rtl' ? 'خانه' : 'Home');
    final navItems = <String>[];
    for (final p in publishedPages) {
      if (p.slug == 'home') continue;
      navItems.add('<a href="/${_escapeHtml(p.slug)}/">${_escapeHtml(p.title)}</a>');
    }
    for (final c in data.collections) {
      final colLink = '<a href="/${_escapeHtml(c.slug)}/">${_escapeHtml(c.name)}</a>';
      var inserted = false;
      for (var idx = 0; idx < navItems.length; idx++) {
        if (navItems[idx].contains('/contact/')) {
          navItems.insert(idx, colLink);
          inserted = true;
          break;
        }
      }
      if (!inserted) {
        navItems.add(colLink);
      }
    }
    final navLinks = navItems.join('');

    final accent = _safeColor(tokens.accent, '#9b4937');
    final phoneHtml = data.site.phone.trim().isNotEmpty
        ? '<span>${_escapeHtml(data.site.phone.trim())}</span>'
        : '';
    final emailHtml = data.site.email.trim().isNotEmpty
        ? '<a href="mailto:${_escapeHtml(data.site.email.trim())}">${_escapeHtml(data.site.email.trim())}</a>'
        : '';

    return '''<!doctype html>
<html lang="${_escapeHtml(lang)}" dir="$dir">
<head>
<meta charset="utf-8"/>
<meta name="viewport" content="width=device-width"/>
<meta name="description" content="${_escapeHtml(description)}"/>
<link rel="icon" type="image/svg+xml" href="/favicon.svg"/>
<link rel="stylesheet" href="/assets/atelier.css"/>
<title>$fullTitle</title>
</head>
<body>
<header>
  <a class="brand" href="/">${_escapeHtml(siteName)}<span style="color:$accent">.</span></a>
  <nav><a href="/">${_escapeHtml(homeTitle)}</a>$navLinks</nav>
</header>
<main>$bodyHtml</main>
<footer>
  <span>${_escapeHtml(siteName)} · $year</span>$phoneHtml$emailHtml
</footer>
</body>
</html>
''';
  }

  static String _renderRichText(
    RichTextDocumentV2 doc,
    String Function(String src) resolveSrc,
  ) {
    final buffer = StringBuffer('<div class="v2-rich-document">');
    for (final block in doc.blocks) {
      if (block is RichGalleryBlock) {
        buffer.write('<section class="gallery">');
        for (final img in block.images) {
          final src = _escapeHtml(_safeHref(resolveSrc(img.src)));
          final alt = _escapeHtml(img.alt);
          final caption = img.alt.isNotEmpty
              ? '<figcaption>$alt</figcaption>'
              : '';
          buffer.write('<figure><img src="$src" alt="$alt"/>$caption</figure>');
        }
        buffer.write('</section>');
      } else if (block is RichFormattedBlock) {
        final align = const {'start', 'center', 'end'}.contains(block.align)
            ? block.align
            : 'start';
        final size = const {'small', 'normal', 'large'}.contains(block.size)
            ? block.size
            : 'normal';
        final classes = 'v2-rich-block v2-align-$align v2-size-$size';
        final tag = block.type == 'heading'
            ? 'h${(block.level ?? 2).clamp(2, 4)}'
            : 'p';
        buffer.write('<$tag class="$classes">');
        for (final node in block.children) {
          if (node is RichImageNode) {
            final placement = node.media.placement ?? '';
            final placementClass = placement.isNotEmpty
                ? ' v2-inline-image-${_escapeHtml(placement)}'
                : '';
            final src = _escapeHtml(_safeHref(resolveSrc(node.media.src)));
            final alt = _escapeHtml(node.media.alt);
            buffer.write(
              '<span class="v2-inline-image-wrap$placementClass"><img class="v2-inline-image" src="$src" alt="$alt"/></span>',
            );
          } else if (node is RichTextNode) {
            final nodeSize =
                const {'small', 'normal', 'large'}.contains(node.size)
                    ? node.size!
                    : 'normal';
            var inner = _escapeHtml(node.text);
            if (node.isBold && node.isItalic) {
              inner = '<strong><em>$inner</em></strong>';
            } else if (node.isBold) {
              inner = '<strong>$inner</strong>';
            } else if (node.isItalic) {
              inner = '<em>$inner</em>';
            }
            buffer.write(
              '<span class="v2-inline-text v2-size-$nodeSize">$inner</span>',
            );
          }
        }
        buffer.write('</$tag>');
      }
    }
    buffer.write('</div>');
    return buffer.toString();
  }

  static String _renderItemFields(
    CollectionV2 collection,
    CollectionItemV2 item,
    String Function(String src) resolveSrc,
  ) {
    final richField = collection.fields
        .where((f) => f.type == 'text' && f.format == 'rich')
        .firstOrNull;
    var detailHasGallery = false;
    if (richField != null && item.values[richField.id] is Map<String, dynamic>) {
      final doc =
          RichTextDocumentV2.fromJson(item.values[richField.id] as Map<String, dynamic>);
      detailHasGallery = doc.blocks.any((b) => b is RichGalleryBlock);
    }

    final buffer = StringBuffer();
    for (final field in collection.fields) {
      final value = item.values[field.id];
      if (value == null) continue;

      if (field == richField && value is Map<String, dynamic>) {
        buffer.write(_renderRichText(RichTextDocumentV2.fromJson(value), resolveSrc));
      } else if (field.type == 'gallery' && value is List) {
        if (collection.presetId == 'project' && detailHasGallery) continue;
        final sectionClass =
            collection.kind == 'gallery' ? 'gallery-photo-detail' : 'gallery';
        buffer.write('<section class="$sectionClass">');
        for (final entry in value.whereType<Map<String, dynamic>>()) {
          final img = MediaRef.fromJson(entry);
          final src = _escapeHtml(_safeHref(resolveSrc(img.src)));
          final alt = _escapeHtml(img.alt);
          final titleHtml = (img.title != null && img.title!.isNotEmpty)
              ? '<figcaption>${_escapeHtml(img.title!)}</figcaption>'
              : '';
          buffer.write('<figure><img src="$src" alt="$alt"/>$titleHtml</figure>');
        }
        buffer.write('</section>');
      } else if (field.type == 'category' && value is List) {
        final ids = value.map((e) => e.toString()).toSet();
        final names = field.categories
            .where((cat) => ids.contains(cat.id))
            .map((cat) => cat.name)
            .toList();
        if (names.isNotEmpty) {
          buffer.write('<p class="category-list">${_escapeHtml(names.join(' / '))}</p>');
        }
      } else if (field.type == 'link' && value is Map<String, dynamic>) {
        final href = _escapeHtml(_safeHref(value['href'] as String? ?? ''));
        final label = _escapeHtml(value['label'] as String? ?? href);
        buffer.write('<p><a href="$href">$label</a></p>');
      } else if (field.type == 'text' &&
          field.format == 'plain' &&
          (field.label.contains('تاریخ') ||
              field.label.toLowerCase().contains('date'))) {
        buffer.write('<time class="item-date">${_escapeHtml(value.toString())}</time>');
      } else {
        buffer.write('<p class="prose">${_escapeHtml(value.toString())}</p>');
      }
    }
    return buffer.toString();
  }

  static String _renderCollectionViewBlock(
    CollectionViewPageBlock block,
    ContentV2 data,
    String Function(String src) resolveSrc,
  ) {
    final isFa = data.site.language.trim().toLowerCase() == 'fa';
    final collection =
        data.collections.where((c) => c.id == block.collectionId).firstOrNull;
    if (collection == null) return '';

    if (block.itemId != null && block.itemId!.isNotEmpty) {
      final selected = data.items
          .where((item) =>
              item.id == block.itemId &&
              item.collectionId == collection.id &&
              item.published)
          .firstOrNull;
      if (selected == null) return '';

      final galleryImg = collection.kind == 'gallery'
          ? itemThumbnail(collection, selected)
          : null;
      final title = (selected.title != null && selected.title!.isNotEmpty)
          ? selected.title!
          : (galleryImg?.title ?? collection.name);
      final coverHtml = (collection.kind == 'content' && selected.coverImage != null)
          ? '<img class="item-cover" src="${_escapeHtml(_safeHref(resolveSrc(selected.coverImage!.src)))}" alt="${_escapeHtml(selected.coverImage!.alt)}"/>'
          : '';
      final descHtml = selected.description.source == 'manual' &&
              (selected.description.value?.isNotEmpty ?? false)
          ? '<p class="muted">${_escapeHtml(collectionItemDescription(collection, selected))}</p>'
          : '';
      return '''<article class="v2-collection-view v2-embedded-item">
  <div class="v2-collection-heading">
    <h2>${_escapeHtml(title)}</h2>
    <a href="/${_escapeHtml(collection.routeBase)}/${_escapeHtml(selected.slug)}/">${isFa ? 'مشاهدهٔ جزئیات' : 'View details'}</a>
  </div>
  $coverHtml$descHtml${_renderItemFields(collection, selected, resolveSrc)}
</article>''';
    }

    final catFieldId = block.categoryFieldId ?? '';
    final matching = data.items.where((item) {
      if (item.collectionId != collection.id || !item.published) return false;
      if (block.categoryIds.isEmpty) return true;
      final rawCats = item.values[catFieldId];
      if (rawCats is! List) return false;
      return rawCats.map((e) => e.toString()).any(block.categoryIds.contains);
    }).toList();

    if (block.sort == 'title') {
      matching.sort((a, b) => (a.title ?? '').compareTo(b.title ?? ''));
    } else if (block.sort == 'newest') {
      matching.setAll(0, matching.reversed.toList());
    }
    final limit = block.limit > 0 ? block.limit : collection.pageSize;
    final visible = matching.take(limit).toList();
    final viewClass = _escapeHtml(collection.listLayout);
    final kindClass = _escapeHtml(collection.kind);

    final cardsHtml = visible.isEmpty
        ? '<p class="muted">${isFa ? 'هنوز موردی برای نمایش وجود ندارد.' : 'No items available yet.'}</p>'
        : '<div class="v2-collection-items v2-view-$viewClass v2-kind-$kindClass">${visible.map((item) {
            final thumb = collection.kind == 'gallery'
                ? itemThumbnail(collection, item)
                : item.coverImage;
            final imgHtml = thumb != null
                ? '<img src="${_escapeHtml(_safeHref(resolveSrc(thumb.src)))}" alt="${_escapeHtml(thumb.alt)}"/>'
                : '';
            final titleHtml = (item.title != null && item.title!.isNotEmpty)
                ? '<h3>${_escapeHtml(item.title!)}</h3>'
                : '';
            final excerptHtml = collection.kind == 'content'
                ? '<p>${_escapeHtml(collectionItemDescription(collection, item))}</p>'
                : '';
            return '<a class="v2-item-card" href="/${_escapeHtml(collection.routeBase)}/${_escapeHtml(item.slug)}/">$imgHtml$titleHtml$excerptHtml</a>';
          }).join('')}</div>';

    return '''<section class="v2-collection-view v2-view-$viewClass">
  <div class="v2-collection-heading">
    <h2>${_escapeHtml(collection.name)}</h2>
    <a href="/${_escapeHtml(collection.slug)}/">${isFa ? 'مشاهدهٔ همه' : 'View all'}</a>
  </div>
  $cardsHtml
</section>''';
  }

  static String _renderBlocks(
    List<PageBlockV2> blocks,
    ContentV2 data,
    String Function(String src) resolveSrc,
  ) {
    final buffer = StringBuffer();
    for (final block in blocks) {
      if (block is RichTextPageBlock) {
        buffer.write(_renderRichText(block.document, resolveSrc));
      } else if (block is GalleryPageBlock) {
        final layout = _escapeHtml(block.layout);
        buffer.write('<section class="gallery v2-page-gallery v2-gallery-$layout">');
        for (final img in block.images) {
          final src = _escapeHtml(_safeHref(resolveSrc(img.src)));
          final alt = _escapeHtml(img.alt);
          final cap = (img.title != null && img.title!.isNotEmpty)
              ? '<figcaption>${_escapeHtml(img.title!)}</figcaption>'
              : '';
          buffer.write('<figure><img src="$src" alt="$alt"/>$cap</figure>');
        }
        buffer.write('</section>');
      } else if (block is ImagePageBlock && block.media != null) {
        final align = const {'start', 'center', 'end'}.contains(block.align)
            ? block.align!
            : 'center';
        final size = const {'small', 'medium', 'large'}.contains(block.size)
            ? block.size!
            : 'large';
        final img = block.media!;
        final src = _escapeHtml(_safeHref(resolveSrc(img.src)));
        final alt = _escapeHtml(img.alt);
        final cap = (img.title != null && img.title!.isNotEmpty)
            ? '<figcaption>${_escapeHtml(img.title!)}</figcaption>'
            : '';
        buffer.write(
          '<figure class="v2-page-image v2-image-align-$align v2-image-size-$size"><img src="$src" alt="$alt"/>$cap</figure>',
        );
      } else if (block is CollectionViewPageBlock) {
        buffer.write(_renderCollectionViewBlock(block, data, resolveSrc));
      }
    }
    return buffer.toString();
  }

  static String _renderCollectionListing(
    CollectionV2 collection,
    List<CollectionItemV2> pageItems,
    int totalPublishedCount,
    int page,
    int totalPages,
    String Function(String src) resolveSrc, {
    required bool isFa,
  }) {
    final tagFields = tagFieldsForCollection(collection);
    final categoryField = tagFields.firstOrNull;
    final dateField = collection.fields
        .where((f) =>
            f.type == 'text' &&
            f.format == 'plain' &&
            (f.label.contains('تاریخ') ||
                f.label.toLowerCase().contains('date')))
        .firstOrNull;

    final buffer = StringBuffer();
    if (categoryField != null && categoryField.categories.isNotEmpty) {
      final aria = isFa
          ? 'برچسب‌های ${_escapeHtml(collection.name)}'
          : '${_escapeHtml(collection.name)} tags';
      buffer.write(
        '<nav class="category-filters" aria-label="$aria">',
      );
      buffer.write(
        '<button type="button" class="active" aria-pressed="true" data-v2-filter="all">${isFa ? 'همه' : 'All'}</button>',
      );
      for (final cat in categoryField.categories) {
        buffer.write(
          '<button type="button" aria-pressed="false" data-v2-filter="${_escapeHtml(cat.id)}">${_escapeHtml(cat.name)}</button>',
        );
      }
      buffer.write('</nav>');
    }

    if (pageItems.isEmpty) {
      buffer.write(
        '<p class="muted">${isFa ? 'هنوز موردی برای نمایش نیست.' : 'No items to display yet.'}</p>',
      );
      return buffer.toString();
    }

    buffer.write(
      '<div class="v2-collection-items v2-view-${_escapeHtml(collection.listLayout)} v2-kind-${_escapeHtml(collection.kind)}" id="v2-collection-items" data-loading="${_escapeHtml(collection.loading)}" data-page-size="${collection.pageSize}">',
    );
    for (var index = 0; index < pageItems.length; index++) {
      final item = pageItems[index];
      final rawCats =
          categoryField != null ? item.values[categoryField.id] : null;
      final cats = rawCats is List
          ? rawCats.map((e) => e.toString()).join('|')
          : '';
      final image = collection.kind == 'gallery'
          ? itemThumbnail(collection, item)
          : item.coverImage;
      final date =
          dateField != null ? (item.values[dateField.id]?.toString() ?? '') : '';
      final displayTitle = (item.title != null && item.title!.isNotEmpty)
          ? item.title!
          : (collection.kind == 'gallery' ? (image?.title ?? '') : '');
      final loadingAttr = index <= 5 ? 'eager' : 'lazy';
      final href = '/${_escapeHtml(collection.routeBase)}/${_escapeHtml(item.slug)}/';

      buffer.write(
        '<a class="v2-item-card" data-v2-categories="${_escapeHtml(cats)}" data-v2-index="$index" href="$href">',
      );
      if (image != null) {
        buffer.write(
          '<img src="${_escapeHtml(_safeHref(resolveSrc(image.src)))}" alt="${_escapeHtml(image.alt)}" loading="$loadingAttr"/>',
        );
      }
      if (displayTitle.isNotEmpty) {
        buffer.write('<h2>${_escapeHtml(displayTitle)}</h2>');
      }
      if (date.isNotEmpty) {
        buffer.write('<time>${_escapeHtml(date)}</time>');
      }
      if (collection.kind == 'content') {
        buffer.write(
          '<p>${_escapeHtml(collectionItemDescription(collection, item))}</p>',
        );
      }
      buffer.write('</a>');
    }
    buffer.write('</div>');

    String pageHref(int p) =>
        p == 1 ? '/${collection.slug}/' : '/${collection.slug}/page/$p/';

    if (collection.loading == 'pagination' && totalPages > 1) {
      buffer.write(
        '<nav class="v2-pagination" aria-label="${isFa ? 'صفحه‌های مجموعه' : 'Collection pages'}">',
      );
      if (page > 1) {
        buffer.write(
          '<a rel="prev" href="${_escapeHtml(pageHref(page - 1))}">${isFa ? 'صفحهٔ قبل' : 'Previous'}</a>',
        );
      }
      buffer.write(
        isFa
            ? '<span>صفحهٔ ${_formatPersianNumber(page)} از ${_formatPersianNumber(totalPages)}</span>'
            : '<span>Page $page of $totalPages</span>',
      );
      if (page < totalPages) {
        buffer.write(
          '<a rel="next" href="${_escapeHtml(pageHref(page + 1))}">${isFa ? 'صفحهٔ بعد' : 'Next'}</a>',
        );
      }
      buffer.write('</nav>');
    } else if (collection.loading == 'show-more' &&
        totalPublishedCount > collection.pageSize) {
      buffer.write(
        '<button class="v2-show-more" type="button">${isFa ? 'نمایش موارد بیشتر' : 'Show more'}</button>',
      );
    }

    buffer.write('''
<script>
(function(){
  var list=document.querySelector('#v2-collection-items');
  var cards=Array.prototype.slice.call(document.querySelectorAll('#v2-collection-items [data-v2-index]'));
  var filterButtons=Array.prototype.slice.call(document.querySelectorAll('[data-v2-filter]'));
  var showMoreButton=document.querySelector('.v2-show-more');
  if(!list)return;
  var loading=list.dataset.loading;
  var pageSize=Number(list.dataset.pageSize||'12');
  var visible=pageSize;
  var filter='all';
  var render=function(){
    var shown=0;
    cards.forEach(function(card){
      var tags=card.dataset.v2Categories?card.dataset.v2Categories.split('|'):[];
      var matches=filter==='all'||tags.indexOf(filter)!==-1;
      var withinRange=loading!=='show-more'||shown<visible;
      card.hidden=!matches||!withinRange;
      if(matches)shown+=1;
    });
    if(showMoreButton){
      showMoreButton.hidden=cards.filter(function(card){return !card.hidden;}).length>=shown;
    }
  };
  filterButtons.forEach(function(button){
    button.addEventListener('click',function(){
      filter=button.dataset.v2Filter||'all';
      visible=pageSize;
      filterButtons.forEach(function(option){
        var selected=option===button;
        option.classList.toggle('active',selected);
        option.setAttribute('aria-pressed',String(selected));
      });
      render();
    });
  });
  if(showMoreButton){
    showMoreButton.addEventListener('click',function(){visible+=pageSize;render();});
  }
  render();
})();
</script>''');

    return buffer.toString();
  }

  /// Generates all static site files (`relativePath -> fileBytes`) for [data].
  static Map<String, Uint8List> generate(
    ContentV2 data, {
    Map<String, Uint8List> mediaBytes = const {},
    StaticSiteDesignTokens tokens = const StaticSiteDesignTokens(),
    Uint8List? faviconSvgBytes,
    DateTime? now,
  }) {
    final currentYear = (now ?? DateTime.now()).year;
    final files = <String, Uint8List>{};
    final mediaSrcRewrite = <String, String>{};

    // Package referenced media assets with extension matching their actual bytes
    final referenced = collectReferencedMedia(data);
    for (final src in referenced) {
      final bytes = mediaBytes[src];
      if (bytes == null || bytes.isEmpty) continue;
      final ext = _detectImageExt(bytes);
      final normalizedArchivePath = src
          .replaceFirst(RegExp(r'^/+'), '')
          .replaceFirst(RegExp(r'\.[a-zA-Z0-9]+$'), '.$ext');
      files[normalizedArchivePath] = bytes;
      mediaSrcRewrite[src] = '/$normalizedArchivePath';
    }

    String resolveSrc(String src) => mediaSrcRewrite[src] ?? src;

    files['assets/atelier.css'] = Uint8List.fromList(utf8.encode(_buildCss(tokens)));
    files['favicon.svg'] = faviconSvgBytes ??
        Uint8List.fromList(utf8.encode(_defaultFaviconSvg(data.site.name, tokens)));
    files['robots.txt'] = Uint8List.fromList(
      utf8.encode('User-agent: *\nAllow: /\n'),
    );

    final routePaths = <String>[];
    final writtenArchives = <String>{};

    void addHtmlRoute(String routePath, String title, String description, String body) {
      final archivePath = _routeToArchivePath(routePath);
      if (!writtenArchives.add(archivePath)) {
        throw StateError('Duplicate static route generated: $routePath');
      }
      routePaths.add(routePath);
      final html = _renderShell(
        data: data,
        title: title,
        description: description,
        bodyHtml: body,
        tokens: tokens,
        year: currentYear,
      );
      files[archivePath] = Uint8List.fromList(utf8.encode(html));
    }

    final isFa = data.site.language.trim().toLowerCase() == 'fa';
    final publishedPages = data.pages.where((p) => p.published).toList();
    final homePage = publishedPages.where((p) => p.slug == 'home').firstOrNull;

    // 1. Home route /
    if (homePage != null) {
      final descHtml = (homePage.description.source == 'manual' &&
              (homePage.description.value?.isNotEmpty ?? false))
          ? '<p>${_escapeHtml(homePage.description.value!)}</p>'
          : '';
      final homeBody = '''<section class="hero">
  <span class="eyebrow">${_escapeHtml(data.site.name)}</span>
  <h1>${_escapeHtml(homePage.title)}</h1>
  $descHtml
</section>${_renderBlocks(homePage.blocks, data, resolveSrc)}''';
      addHtmlRoute('/', data.site.name, data.site.tagline, homeBody);
    } else {
      var heroTitle =
          data.site.tagline.isNotEmpty ? data.site.tagline : data.site.name;
      if (data.site.name == 'AsanStarter') {
        heroTitle = isFa
            ? 'قالب پیش‌فرض و Starter رسمی برای راه‌اندازی سریع سایت'
            : 'Official Starter Theme for Fast, Offline-Ready Sites';
      }
      final firstCollection = data.collections.firstOrNull;
      final fallbackHtml = firstCollection != null
          ? _renderCollectionViewBlock(
              CollectionViewPageBlock(
                collectionId: firstCollection.id,
                view: 'grid',
                sort: 'manual',
                limit: 12,
              ),
              data,
              resolveSrc,
            )
          : '';
      final heroLeadHtml = data.site.tagline.isNotEmpty
          ? '<p class="hero-lead">${_escapeHtml(data.site.tagline)}</p>'
          : '';
      final homeBody = '''<section class="hero">
  <span class="eyebrow">${_escapeHtml(data.site.name)}</span>
  <h1>${_escapeHtml(heroTitle)}</h1>
  $heroLeadHtml
</section>$fallbackHtml''';
      addHtmlRoute('/', data.site.name, data.site.tagline, homeBody);
    }

    // 2. Published pages /<slug>/
    for (final page in publishedPages) {
      final descHtml = (page.description.source == 'manual' &&
              (page.description.value?.isNotEmpty ?? false))
          ? '<p class="muted">${_escapeHtml(page.description.value!)}</p>'
          : '';
      final metaDescription = page.description.source == 'manual'
          ? (page.description.value ?? '')
          : '';
      final pageBody =
          '<span class="eyebrow">PAGE</span><h1>${_escapeHtml(page.title)}</h1>$descHtml${_renderBlocks(page.blocks, data, resolveSrc)}';
      addHtmlRoute('/${page.slug}/', page.title, metaDescription, pageBody);
    }

    // 3. Collections & items
    final dir = data.site.direction == 'rtl' ? 'rtl' : 'ltr';
    final prevArrow = dir == 'rtl' ? '→' : '←';
    final nextArrow = dir == 'rtl' ? '←' : '→';

    for (final collection in data.collections) {
      final publishedItems = data.items
          .where((item) => item.collectionId == collection.id && item.published)
          .toList();
      final totalPages = collection.loading == 'pagination'
          ? (publishedItems.isEmpty
              ? 1
              : (publishedItems.length / collection.pageSize).ceil())
          : 1;
      final eyebrow = collection.kind == 'gallery' ? 'GALLERY' : 'COLLECTION';

      for (var pageNum = 1; pageNum <= totalPages; pageNum++) {
        final slice = collection.loading == 'pagination'
            ? publishedItems
                .skip((pageNum - 1) * collection.pageSize)
                .take(collection.pageSize)
                .toList()
            : publishedItems;
        final colRoute = pageNum == 1
            ? '/${collection.slug}/'
            : '/${collection.slug}/page/$pageNum/';
        final colBody = '''<span class="eyebrow">$eyebrow</span>
<h1>${_escapeHtml(collection.name)}</h1>
${_renderCollectionListing(collection, slice, publishedItems.length, pageNum, totalPages, resolveSrc, isFa: isFa)}''';
        addHtmlRoute(colRoute, collection.name, data.site.tagline, colBody);
      }

      for (var idx = 0; idx < publishedItems.length; idx++) {
        final item = publishedItems[idx];
        final prevItem = idx > 0 ? publishedItems[idx - 1] : null;
        final nextItem =
            idx + 1 < publishedItems.length ? publishedItems[idx + 1] : null;
        final galleryFirst =
            collection.kind == 'gallery' ? itemThumbnail(collection, item) : null;
        final displayTitle = (item.title != null && item.title!.isNotEmpty)
            ? item.title!
            : (galleryFirst?.title ?? collection.name);
        final showH1 = (item.title != null && item.title!.isNotEmpty) ||
            (galleryFirst?.title != null && galleryFirst!.title!.isNotEmpty);
        final metaDesc = collectionItemDescription(collection, item);

        final buf = StringBuffer(
          '<span class="eyebrow">${_escapeHtml(collection.name)}</span>',
        );
        if (showH1) {
          buf.write('<h1>${_escapeHtml(displayTitle)}</h1>');
        }
        if (collection.kind == 'gallery') {
          buf.write(
            '<nav class="gallery-item-navigation" aria-label="${isFa ? 'پیمایش تصاویر' : 'Image navigation'}">',
          );
          if (prevItem != null) {
            buf.write(
              '<a href="/${_escapeHtml(collection.routeBase)}/${_escapeHtml(prevItem.slug)}/"><span aria-hidden="true">$prevArrow</span> ${isFa ? 'تصویر قبلی' : 'Previous'}</a>',
            );
          } else {
            buf.write('<span></span>');
          }
          buf.write(
            '<a href="/${_escapeHtml(collection.slug)}/">${isFa ? 'بازگشت به گالری' : 'Back to gallery'}</a>',
          );
          if (nextItem != null) {
            buf.write(
              '<a href="/${_escapeHtml(collection.routeBase)}/${_escapeHtml(nextItem.slug)}/">${isFa ? 'تصویر بعدی' : 'Next'} <span aria-hidden="true">$nextArrow</span></a>',
            );
          } else {
            buf.write('<span></span>');
          }
          buf.write('</nav>');
        }
        if (item.coverImage != null && collection.kind == 'content') {
          buf.write(
            '<img class="item-cover" src="${_escapeHtml(_safeHref(resolveSrc(item.coverImage!.src)))}" alt="${_escapeHtml(item.coverImage!.alt)}"/>',
          );
        }
        if (item.description.source == 'manual' &&
            (item.description.value?.isNotEmpty ?? false)) {
          buf.write('<p class="muted">${_escapeHtml(metaDesc)}</p>');
        }
        buf.write(_renderItemFields(collection, item, resolveSrc));

        addHtmlRoute(
          '/${collection.routeBase}/${item.slug}/',
          displayTitle,
          metaDesc,
          buf.toString(),
        );
      }
    }

    // 4. Fallback /projects/ route when not already taken
    if (!writtenArchives.contains('projects/index.html')) {
      final projectsCol =
          data.collections.where((c) => c.slug == 'projects').firstOrNull;
      if (projectsCol == null) {
        final fallbackBody =
            '<span class="eyebrow">${_escapeHtml(data.site.name)} · PORTFOLIO</span><h1>Projects</h1><p>${isFa ? 'هنوز پروژه‌ای منتشر نشده است.' : 'No items have been published yet.'}</p>';
        addHtmlRoute('/projects/', 'Projects', data.site.tagline, fallbackBody);
      }
    }

    // 5. 404.html
    final notFoundHtml = _renderShell(
      data: data,
      title: isFa ? 'صفحه پیدا نشد (404)' : 'Page not found (404)',
      description: data.site.tagline,
      bodyHtml: isFa
          ? '<span class="eyebrow">404</span><h1>صفحه مورد نظر پیدا نشد</h1><p class="muted">نشانی درخواستی در این وب‌سایت وجود ندارد.</p><p><a href="/">بازگشت به صفحهٔ اصلی</a></p>'
          : '<span class="eyebrow">404</span><h1>Page not found</h1><p class="muted">The requested page does not exist on this site.</p><p><a href="/">Back to home</a></p>',
      tokens: tokens,
      year: currentYear,
    );
    files['404.html'] = Uint8List.fromList(utf8.encode(notFoundHtml));

    // 6. sitemap.xml
    final sitemapUrls = routePaths
        .map((p) => '  <url><loc>${_escapeHtml(p)}</loc></url>')
        .join('\n');
    final sitemapXml =
        '''<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
$sitemapUrls
</urlset>
''';
    files['sitemap.xml'] = Uint8List.fromList(utf8.encode(sitemapXml));

    return files;
  }
}
