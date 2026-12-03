import '../models/content_v2.dart';

String _escapeHtml(String text) {
  return text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');
}

String _renderRichText(
  RichTextDocumentV2 doc,
  String Function(String src) resolveMediaSrc,
) {
  return doc.blocks.map((block) {
    if (block is RichGalleryBlock) {
      final imgs = block.images.map((img) {
        final resolved = _escapeHtml(resolveMediaSrc(img.src));
        final alt = _escapeHtml(img.alt);
        final caption = (img.title != null && img.title!.isNotEmpty)
            ? '<figcaption>${_escapeHtml(img.title!)}</figcaption>'
            : '';
        return '<figure class="gallery-item"><img src="$resolved" alt="$alt" />$caption</figure>';
      }).join('');
      return '<div class="gallery-grid">$imgs</div>';
    }

    final formatted = block as RichFormattedBlock;
    final tag = formatted.type == 'heading' ? 'h${formatted.level ?? 2}' : 'p';
    final inner = formatted.children.map((node) {
      if (node is RichImageNode) {
        return '<img class="inline-img" src="${_escapeHtml(resolveMediaSrc(node.media.src))}" alt="${_escapeHtml(node.media.alt)}" />';
      }
      final textNode = node as RichTextNode;
      var html = _escapeHtml(textNode.text).replaceAll('\n', '<br />');
      if (textNode.isBold) html = '<strong>$html</strong>';
      if (textNode.isItalic) html = '<em>$html</em>';
      return html;
    }).join('');

    final align = formatted.align == 'center'
        ? 'center'
        : formatted.align == 'end'
            ? 'end'
            : 'start';
    return '<$tag style="text-align:$align">$inner</$tag>';
  }).join('\n');
}

String _renderBlock(
  PageBlockV2 block,
  ContentV2 data,
  String Function(String src) resolveMediaSrc,
) {
  if (block is RichTextPageBlock) {
    return '<div class="prose">${_renderRichText(block.document, resolveMediaSrc)}</div>';
  }
  if (block is ImagePageBlock && block.media != null) {
    final img = block.media!;
    final align = block.align ?? 'center';
    final caption = (img.title != null && img.title!.isNotEmpty)
        ? '<figcaption>${_escapeHtml(img.title!)}</figcaption>'
        : '';
    return '<figure class="single-image align-$align"><img src="${_escapeHtml(resolveMediaSrc(img.src))}" alt="${_escapeHtml(img.alt)}" />$caption</figure>';
  }
  if (block is GalleryPageBlock) {
    final imgs = block.images.map((img) {
      final caption = (img.title != null && img.title!.isNotEmpty)
          ? '<figcaption>${_escapeHtml(img.title!)}</figcaption>'
          : '';
      return '<figure class="gallery-item"><img src="${_escapeHtml(resolveMediaSrc(img.src))}" alt="${_escapeHtml(img.alt)}" />$caption</figure>';
    }).join('');
    return '<div class="gallery-grid layout-${_escapeHtml(block.layout)}">$imgs</div>';
  }
  if (block is CollectionViewPageBlock) {
    final collection =
        data.collections.where((c) => c.id == block.collectionId).firstOrNull;
    if (collection == null) return '';

    final galleryField =
        collection.fields.where((f) => f.type == 'gallery').firstOrNull;
    final richField = collection.fields
        .where((f) => f.type == 'text' && f.format == 'rich')
        .firstOrNull;

    if (block.itemId != null && block.itemId!.isNotEmpty) {
      final item = data.items
          .where((e) =>
              e.id == block.itemId &&
              e.collectionId == collection.id &&
              e.published)
          .firstOrNull;
      if (item == null) return '';

      final rawGallery = galleryField != null ? item.values[galleryField.id] : null;
      final galleryImgs = rawGallery is List
          ? rawGallery.whereType<Map<String, dynamic>>().map(MediaRef.fromJson).toList()
          : <MediaRef>[];
      final cover = item.coverImage?.src ??
          (galleryImgs.isNotEmpty ? galleryImgs.first.src : null);

      final rawRich = richField != null ? item.values[richField.id] : null;
      final richDoc = rawRich is Map<String, dynamic>
          ? RichTextDocumentV2.fromJson(rawRich)
          : null;

      final desc = item.description.source == 'manual' &&
              (item.description.value?.isNotEmpty ?? false)
          ? '<p class="muted">${_escapeHtml(item.description.value!)}</p>'
          : '';

      final coverHtml = cover != null
          ? '<img class="item-cover" src="${_escapeHtml(resolveMediaSrc(cover))}" alt="${_escapeHtml(item.title ?? '')}" />'
          : '';
      final richHtml = richDoc != null
          ? '<div class="prose">${_renderRichText(richDoc, resolveMediaSrc)}</div>'
          : '';
      final galleryHtml =
          (galleryImgs.isNotEmpty && collection.presetId != 'project')
              ? '<div class="gallery-grid">${galleryImgs.map((img) => '<figure class="gallery-item"><img src="${_escapeHtml(resolveMediaSrc(img.src))}" alt="${_escapeHtml(img.alt)}" />${img.title != null && img.title!.isNotEmpty ? '<figcaption>${_escapeHtml(img.title!)}</figcaption>' : ''}</figure>').join('')}</div>'
              : '';

      return '<article class="collection-block single-item-block"><h3>${_escapeHtml(item.title ?? collection.name)}</h3>$coverHtml$desc$richHtml$galleryHtml</article>';
    }

    final items = data.items
        .where((item) => item.collectionId == collection.id && item.published)
        .take(block.limit)
        .toList();

    final cards = items.map((item) {
      final thumb = itemThumbnail(collection, item)?.src;
      final thumbHtml = thumb != null
          ? '<img src="${_escapeHtml(resolveMediaSrc(thumb))}" alt="${_escapeHtml(item.title ?? '')}" />'
          : '';
      final desc = item.description.source == 'manual' &&
              (item.description.value?.isNotEmpty ?? false)
          ? '<p>${_escapeHtml(item.description.value!)}</p>'
          : '';
      return '<article class="card">$thumbHtml<h4>${_escapeHtml(item.title ?? 'بدون عنوان')}</h4>$desc</article>';
    }).join('');

    return '<section class="collection-block"><h3>${_escapeHtml(collection.name)}</h3><div class="collection-cards">$cards</div></section>';
  }
  return '';
}

String buildOfflinePreviewHtml(
  ContentV2 data, {
  String Function(String src)? resolveMediaSrc,
}) {
  final resolver = resolveMediaSrc ?? (String src) => src;
  final dir = data.site.direction == 'rtl' ? 'rtl' : 'ltr';
  final lang = data.site.language.isNotEmpty
      ? data.site.language
      : (dir == 'rtl' ? 'fa' : 'en');
  final pages = data.pages.where((p) => p.published).toList();
  final nav = pages
      .map((p) =>
          '<a href="#page-${_escapeHtml(p.slug)}">${_escapeHtml(p.title)}</a>')
      .join('');
  final pageSections = pages
      .map((page) =>
          '<section id="page-${_escapeHtml(page.slug)}" class="site-page"><h2>${_escapeHtml(page.title)}</h2>${page.blocks.map((block) => _renderBlock(block, data, resolver)).join('\n')}</section>')
      .join('\n');

  final taglineHtml =
      data.site.tagline.isNotEmpty ? '<p>${_escapeHtml(data.site.tagline)}</p>' : '';

  return '''<!doctype html>
<html lang="${_escapeHtml(lang)}" dir="$dir">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
<title>${_escapeHtml(data.site.name)}</title>
<style>
  :root { --bg: #f5f2eb; --fg: #272b27; --accent: #9b4937; --border: rgba(39,43,39,.14); }
  * { box-sizing: border-box; }
  body { margin: 0; font-family: system-ui, -apple-system, sans-serif; background: var(--bg); color: var(--fg); line-height: 1.7; padding: 24px 16px 56px; }
  .wrap { max-width: 920px; margin: 0 auto; }
  header { border-bottom: 1px solid var(--border); padding-bottom: 16px; margin-bottom: 28px; display: flex; flex-wrap: wrap; justify-content: space-between; align-items: baseline; gap: 12px; }
  header h1 { margin: 0; font-size: 1.65rem; font-family: Georgia, serif; }
  header p { margin: 4px 0 0; opacity: .75; font-size: .95rem; }
  nav { display: flex; flex-wrap: wrap; gap: 14px; }
  nav a { color: var(--accent); text-decoration: none; font-weight: 600; font-size: .95rem; }
  .site-page { margin-bottom: 36px; padding-bottom: 24px; border-bottom: 1px solid var(--border); }
  .site-page h2 { font-size: 1.3rem; margin: 0 0 14px; color: var(--accent); }
  .prose img, .single-image img, .gallery-item img, .card img, .item-cover { max-width: 100%; height: auto; border-radius: 6px; display: block; }
  .gallery-grid, .collection-cards { display: grid; grid-template-columns: repeat(auto-fill, minmax(220px, 1fr)); gap: 16px; margin-top: 12px; }
  figure { margin: 0; }
  figcaption { font-size: .85rem; opacity: .75; margin-top: 6px; }
  .card { background: rgba(255,255,255,.55); border: 1px solid var(--border); border-radius: 8px; padding: 12px; }
  .card h4 { margin: 8px 0 4px; font-size: 1rem; }
  .empty { opacity: .65; font-style: italic; }
</style>
</head>
<body>
  <div class="wrap">
    <header>
      <div>
        <h1>${_escapeHtml(data.site.name)}</h1>
        $taglineHtml
      </div>
      <nav>$nav</nav>
    </header>
    ${pageSections.isNotEmpty ? pageSections : '<p class="empty">هنوز صفحهٔ منتشرشده‌ای وجود ندارد. از بخش صفحه‌ها، یک صفحه بسازید و مجموعه یا پروژهٔ دلخواه را به آن اضافه کنید.</p>'}
  </div>
</body>
</html>''';
}
