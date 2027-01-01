package localhugo

import (
	"encoding/json"
	"fmt"
	"io/fs"
	"net/url"
	"os"
	"path/filepath"
	"slices"
	"sort"
	"strconv"
	"strings"
)

type StudioProjection struct {
	Data  map[string]any
	Pages []ProjectedRouteMeta
	// Multilingual (issue #26 P4) is true when the site enables more than
	// one content language. Single-language projections keep the exact
	// pre-P4 shape (Data/Pages byte-identical paths).
	Multilingual    bool
	Languages       []string
	DefaultLanguage string
	// LanguageData holds the full projected studio data per language tag
	// (the default language entry equals Data). Populated always.
	LanguageData map[string]map[string]any
}

type ProjectedRouteMeta struct {
	Type     string
	URL      string
	Title    string
	RouteKey string
	Filename string
	// Lang is the normalized content language tag of this route.
	Lang string
	// GroupKey identifies the logical content across languages
	// (translation group; collection listings add a page suffix).
	GroupKey string
	// TranslationKey is staged as Hugo front matter in multilingual
	// builds so Hugo links paired variants (.Translations). Empty in
	// single-language builds.
	TranslationKey string
}

// languageContext is one enabled content language during projection.
type languageContext struct {
	Tag    string // normalized BCP 47 tag
	Prefix string // "" for the default language, "/fa" otherwise
	Dir    string // "ltr" | "rtl"
	IsFa   bool   // primary subtag is "fa" (legacy Persian copy decisions)
}

func (c languageContext) url(path string) string { return c.Prefix + path }

// navSlug prefixes a slug for the theme's `/%s/` nav hrefs, matching the
// demo convention (fa nav slug "fa/about" -> href "/fa/about/").
func (c languageContext) navSlug(slug string) string {
	if c.Prefix == "" {
		return slug
	}
	return strings.TrimPrefix(c.Prefix, "/") + "/" + slug
}

func (c languageContext) fileSuffix(multilingual bool) string {
	if !multilingual {
		return ""
	}
	return "." + strings.ToLower(c.Tag)
}

func primarySubtag(tag string) string {
	if i := strings.Index(tag, "-"); i >= 0 {
		return tag[:i]
	}
	return tag
}

// buildLanguageContexts resolves enabled languages. The default
// language's direction preserves the legacy rule (explicit site
// direction wins) so single-language output is unchanged.
func buildLanguageContexts(content ContentV2) []languageContext {
	defTag := content.Site.EffectiveDefaultLanguage()
	ctxs := make([]languageContext, 0)
	for _, tag := range content.Site.EffectiveEnabledLanguages() {
		dir := DirectionForLanguage(tag)
		if tag == defTag && (content.Site.Direction == "rtl" || content.Site.Direction == "ltr") {
			dir = content.Site.Direction
		}
		prefix := ""
		if tag != defTag {
			prefix = "/" + strings.ToLower(tag)
		}
		ctxs = append(ctxs, languageContext{
			Tag:    tag,
			Prefix: prefix,
			Dir:    dir,
			IsFa:   strings.EqualFold(primarySubtag(tag), "fa"),
		})
	}
	return ctxs
}

// contentForLanguage projects the records of one language. Items whose
// collection variant is missing in that language are dropped with it.
func contentForLanguage(content ContentV2, defTag, tag string) ContentV2 {
	sub := ContentV2{Site: content.Site}
	langOf := func(t string) string { return ResolveLanguageTag(t, defTag) }
	colIDs := make(map[string]bool)
	for _, c := range content.Collections {
		if langOf(c.Language) == tag {
			sub.Collections = append(sub.Collections, c)
			colIDs[c.ID] = true
		}
	}
	for _, p := range content.Pages {
		if langOf(p.Language) == tag {
			sub.Pages = append(sub.Pages, p)
		}
	}
	for _, item := range content.Items {
		if langOf(item.Language) == tag && colIDs[item.CollectionID] {
			sub.Items = append(sub.Items, item)
		}
	}
	return sub
}

// prefixLocalHref keeps projected local links inside the current
// language prefix (already-prefixed hrefs are left alone).
func prefixLocalHref(href string, ctx languageContext) string {
	if ctx.Prefix == "" {
		return href
	}
	if !strings.HasPrefix(href, "/") || strings.HasPrefix(href, "//") {
		return href
	}
	if href == ctx.Prefix || strings.HasPrefix(href, ctx.Prefix+"/") {
		return href
	}
	return ctx.Prefix + href
}

func ProjectStudioData(content ContentV2, tokens map[string]string, year int) (*StudioProjection, error) {
	ctxs := buildLanguageContexts(content)
	defTag := content.Site.EffectiveDefaultLanguage()
	multilingual := len(ctxs) > 1
	perLanguage := make(map[string]map[string]any, len(ctxs))
	tags := make([]string, 0, len(ctxs))
	var allMeta []ProjectedRouteMeta
	var defaultData map[string]any
	for _, ctx := range ctxs {
		sub := contentForLanguage(content, defTag, ctx.Tag)
		proj := projectForLanguage(sub, tokens, year, ctx, multilingual)
		perLanguage[ctx.Tag] = proj.Data
		tags = append(tags, ctx.Tag)
		allMeta = append(allMeta, proj.Pages...)
		if ctx.Tag == defTag {
			defaultData = proj.Data
		}
	}
	if multilingual {
		injectTranslations(perLanguage, allMeta)
	}
	return &StudioProjection{
		Data:            defaultData,
		Pages:           allMeta,
		Multilingual:    multilingual,
		Languages:       tags,
		DefaultLanguage: defTag,
		LanguageData:    perLanguage,
	}, nil
}

// injectTranslations adds `translations` alternates to projected routes
// that have a published paired variant in another language (issue #26
// P4: alternate-language links only when a pair exists).
func injectTranslations(perLanguage map[string]map[string]any, metas []ProjectedRouteMeta) {
	byGroup := make(map[string][]ProjectedRouteMeta)
	for _, m := range metas {
		if m.GroupKey != "" {
			byGroup[m.GroupKey] = append(byGroup[m.GroupKey], m)
		}
	}
	for _, m := range metas {
		siblings := byGroup[m.GroupKey]
		if len(siblings) < 2 {
			continue
		}
		seen := make(map[string]bool)
		translations := make([]any, 0, len(siblings))
		for _, s := range siblings {
			if s.Lang == m.Lang || seen[s.Lang] {
				continue
			}
			seen[s.Lang] = true
			translations = append(translations, map[string]any{
				"language": s.Lang,
				"url":      s.URL,
			})
		}
		if len(translations) == 0 {
			continue
		}
		data := perLanguage[m.Lang]
		routes, _ := data["routes"].(map[string]any)
		route, _ := routes[m.RouteKey].(map[string]any)
		if route != nil {
			route["translations"] = translations
		}
	}
}

func projectForLanguage(content ContentV2, tokens map[string]string, year int, ctx languageContext, multilingual bool) *StudioProjection {
	dir := ctx.Dir
	lang := ctx.Tag
	isFa := ctx.IsFa

	resolvedTokens := map[string]string{
		"background": "#f5f2eb",
		"foreground": "#272b27",
		"accent":     "#9b4937",
	}
	for k, v := range tokens {
		if strings.TrimSpace(v) != "" {
			resolvedTokens[k] = strings.TrimSpace(v)
		}
	}

	publishedPages := make([]PageV2, 0, len(content.Pages))
	var homePage *PageV2
	navPages := make([]map[string]string, 0, len(content.Pages))
	for i := range content.Pages {
		p := content.Pages[i]
		if !p.Published {
			continue
		}
		publishedPages = append(publishedPages, p)
		if p.Slug == "home" {
			cp := p
			homePage = &cp
		} else {
			navTitle := p.Title
			if strings.TrimSpace(p.NavTitle) != "" {
				navTitle = p.NavTitle
			}
			navPages = append(navPages, map[string]string{
				"slug":  ctx.navSlug(p.Slug),
				"title": navTitle,
			})
		}
	}
	for _, col := range content.Collections {
		colNavTitle := col.Name
		if strings.TrimSpace(col.NavTitle) != "" {
			colNavTitle = col.NavTitle
		}
		entry := map[string]string{
			"slug":  ctx.navSlug(col.Slug),
			"title": colNavTitle,
		}
		inserted := false
		for idx, nav := range navPages {
			if nav["slug"] == ctx.navSlug("contact") {
				navPages = slices.Insert(navPages, idx, entry)
				inserted = true
				break
			}
		}
		if !inserted {
			navPages = append(navPages, entry)
		}
	}
	homeTitle := "Home"
	if isFa {
		homeTitle = "خانه"
	}
	if homePage != nil && strings.TrimSpace(homePage.NavTitle) != "" {
		homeTitle = homePage.NavTitle
	} else if homePage != nil && strings.TrimSpace(homePage.Title) != "" {
		homeTitle = homePage.Title
	}

	routes := make(map[string]any)
	routeMeta := make([]ProjectedRouteMeta, 0)

	projectHomeRoute(content, homePage, isFa, ctx, multilingual, routes, &routeMeta)
	projectPageRoutes(content, publishedPages, ctx, multilingual, routes, &routeMeta)
	projectCollectionRoutes(content, dir, isFa, ctx, multilingual, routes, &routeMeta)
	projectFallbackRoute(content, ctx, multilingual, routes, &routeMeta)

	siteMap := map[string]any{
		"name":      content.Site.Name,
		"tagline":   content.Site.Tagline,
		"email":     content.Site.Email,
		"phone":     content.Site.Phone,
		"language":  lang,
		"direction": dir,
	}
	if strings.TrimSpace(content.Site.Logo) != "" {
		siteMap["logo"] = safeHref(content.Site.Logo)
	}
	if strings.TrimSpace(content.Site.Favicon) != "" {
		siteMap["favicon"] = safeHref(content.Site.Favicon)
	}
	if len(content.Site.Links) > 0 {
		links := make([]map[string]any, 0, len(content.Site.Links))
		for _, link := range content.Site.Links {
			links = append(links, map[string]any{"label": link.Label, "handle": link.Handle, "url": safeHref(link.URL), "icon": link.Icon})
		}
		siteMap["links"] = links
	}

	return &StudioProjection{
		Data: map[string]any{
			"site":   siteMap,
			"tokens": resolvedTokens,
			"year":   year,
			"nav": map[string]any{
				"homeTitle": homeTitle,
				"pages":     navPages,
			},
			"routes": routes,
		},
		Pages: routeMeta,
	}
}

func projectHomeRoute(content ContentV2, homePage *PageV2, isFa bool, ctx languageContext, multilingual bool, routes map[string]any, routeMeta *[]ProjectedRouteMeta) {
	routeKey := ctx.url("/")
	translationKey := ""
	groupKey := "__home__"
	if homePage != nil {
		groupKey = ResolveTranslationGroup(homePage.TranslationGroupID, homePage.ID)
	}
	if multilingual {
		translationKey = groupKey
	}
	if homePage != nil {
		hasManualDesc := homePage.Description.Source == "manual" && strings.TrimSpace(homePage.Description.Value) != ""
		homeRoute := map[string]any{
			"title":                content.Site.Name,
			"description":          content.Site.Tagline,
			"hasHomePage":          true,
			"heroTitle":            homePage.Title,
			"hasManualDescription": hasManualDesc,
			"manualDescription":    homePage.Description.Value,
			"blocks":               projectBlocks(homePage.Blocks, content, ctx),
		}
		if homePage.HeroImage != nil {
			homeRoute["heroImage"] = projectMediaRef(*homePage.HeroImage)
		}
		routes[routeKey] = homeRoute
	} else {
		// No preserved home page: synthesize the generic hero from the site
		// tagline/name. Demo hero copy now lives on the imported home page
		// itself (see ThemeSampleService), so renaming the site during
		// setup can never silently lose it.
		heroTitle := content.Site.Tagline
		if strings.TrimSpace(heroTitle) == "" {
			heroTitle = content.Site.Name
		}
		var fallbackCol any
		if len(content.Collections) > 0 {
			fallbackCol = projectCollectionViewBlock(PageBlockV2{
				Type:         "collectionView",
				CollectionID: content.Collections[0].ID,
				View:         "grid",
				Sort:         "manual",
				Limit:        12,
			}, content, ctx)
		}
		routes[routeKey] = map[string]any{
			"title":              content.Site.Name,
			"description":        content.Site.Tagline,
			"hasHomePage":        false,
			"heroTitle":          heroTitle,
			"fallbackCollection": fallbackCol,
		}
	}
	*routeMeta = append(*routeMeta, ProjectedRouteMeta{
		Type:           "home",
		URL:            routeKey,
		Title:          content.Site.Name,
		RouteKey:       routeKey,
		Filename:       "_index" + ctx.fileSuffix(multilingual) + ".md",
		Lang:           ctx.Tag,
		GroupKey:       groupKey,
		TranslationKey: translationKey,
	})
}

func projectPageRoutes(content ContentV2, publishedPages []PageV2, ctx languageContext, multilingual bool, routes map[string]any, routeMeta *[]ProjectedRouteMeta) {
	for _, p := range publishedPages {
		routeKey := ctx.url("/" + p.Slug + "/")
		hasManualDesc := p.Description.Source == "manual" && strings.TrimSpace(p.Description.Value) != ""
		desc := ""
		if p.Description.Source == "manual" {
			desc = p.Description.Value
		}
		routes[routeKey] = map[string]any{
			"title":                p.Title,
			"description":          desc,
			"pageTitle":            p.Title,
			"hasManualDescription": hasManualDesc,
			"manualDescription":    p.Description.Value,
			"blocks":               projectBlocks(p.Blocks, content, ctx),
		}
		groupKey := ResolveTranslationGroup(p.TranslationGroupID, p.ID)
		translationKey := ""
		if multilingual {
			translationKey = groupKey
		}
		*routeMeta = append(*routeMeta, ProjectedRouteMeta{
			Type:           "page",
			URL:            routeKey,
			Title:          p.Title,
			RouteKey:       routeKey,
			Filename:       filepath.Join("pages", p.Slug+ctx.fileSuffix(multilingual)+".md"),
			Lang:           ctx.Tag,
			GroupKey:       groupKey,
			TranslationKey: translationKey,
		})
	}
}

func projectCollectionRoutes(content ContentV2, dir string, isFa bool, ctx languageContext, multilingual bool, routes map[string]any, routeMeta *[]ProjectedRouteMeta) {
	for _, rawCol := range content.Collections {
		col := normalizeCollection(rawCol)
		publishedItems := make([]CollectionItemV2, 0)
		for _, item := range content.Items {
			if item.CollectionID == col.ID && item.Published {
				publishedItems = append(publishedItems, item)
			}
		}

		totalPages := 1
		if col.Loading == "pagination" && len(publishedItems) > 0 {
			totalPages = (len(publishedItems) + col.PageSize - 1) / col.PageSize
		}
		eyebrow := "COLLECTION"
		if col.Kind == "gallery" {
			eyebrow = "GALLERY"
		}
		colGroup := ResolveTranslationGroup(col.TranslationGroupID, col.ID)

		for pageNum := 1; pageNum <= totalPages; pageNum++ {
			slice := paginateCollectionItems(col, publishedItems, pageNum)
			routeKey := ctx.url("/" + col.Slug + "/")
			filename := filepath.Join("collections", col.Slug+ctx.fileSuffix(multilingual)+".md")
			if pageNum > 1 {
				routeKey = ctx.url(fmt.Sprintf("/%s/page/%d/", col.Slug, pageNum))
				filename = filepath.Join("collections", fmt.Sprintf("%s-page-%d%s.md", col.Slug, pageNum, ctx.fileSuffix(multilingual)))
			}
			listingHeading := col.Name
			if strings.TrimSpace(col.Heading) != "" {
				listingHeading = col.Heading
			}
			routes[routeKey] = map[string]any{
				"title":                     col.Name,
				"description":               content.Site.Tagline,
				"isMissingProjectsFallback": false,
				"eyebrow":                   eyebrow,
				"heading":                   listingHeading,
				"listing":                   projectCollectionListing(col, slice, len(publishedItems), pageNum, totalPages, isFa, ctx),
			}
			groupKey := fmt.Sprintf("%s-page-%d", colGroup, pageNum)
			translationKey := ""
			if multilingual {
				translationKey = groupKey
			}
			*routeMeta = append(*routeMeta, ProjectedRouteMeta{
				Type:           "collection",
				URL:            routeKey,
				Title:          col.Name,
				RouteKey:       routeKey,
				Filename:       filename,
				Lang:           ctx.Tag,
				GroupKey:       groupKey,
				TranslationKey: translationKey,
			})
		}

		for idx, item := range publishedItems {
			projectItemRoute(col, publishedItems, idx, item, dir, ctx, multilingual, routes, routeMeta)
		}
	}
}

func paginateCollectionItems(col CollectionV2, items []CollectionItemV2, pageNum int) []CollectionItemV2 {
	if col.Loading != "pagination" {
		return items
	}
	start := min((pageNum-1)*col.PageSize, len(items))
	end := min(start+col.PageSize, len(items))
	return items[start:end]
}

func projectItemRoute(col CollectionV2, items []CollectionItemV2, idx int, item CollectionItemV2, dir string, ctx languageContext, multilingual bool, routes map[string]any, routeMeta *[]ProjectedRouteMeta) {
	prevArrow, nextArrow := "←", "→"
	if dir == "rtl" {
		prevArrow, nextArrow = "→", "←"
	}
	var prevHref, nextHref string
	if idx > 0 {
		prevHref = ctx.url(fmt.Sprintf("/%s/%s/", col.RouteBase, items[idx-1].Slug))
	}
	if idx+1 < len(items) {
		nextHref = ctx.url(fmt.Sprintf("/%s/%s/", col.RouteBase, items[idx+1].Slug))
	}

	var galleryFirst *MediaRef
	if col.Kind == "gallery" {
		galleryFirst = itemThumbnail(col, item)
	}
	displayTitle := item.Title
	if strings.TrimSpace(displayTitle) == "" && galleryFirst != nil {
		displayTitle = galleryFirst.Title
	}
	if strings.TrimSpace(displayTitle) == "" {
		displayTitle = col.Name
	}
	showH1 := strings.TrimSpace(item.Title) != "" || (galleryFirst != nil && strings.TrimSpace(galleryFirst.Title) != "")
	metaDesc := collectionItemDescription(col, item)

	var coverImage any
	if col.Kind == "content" && item.CoverImage != nil {
		coverImage = projectMediaRef(*item.CoverImage)
	}
	manualDesc := ""
	if item.Description.Source == "manual" && strings.TrimSpace(item.Description.Value) != "" {
		manualDesc = metaDesc
	}

	itemEyebrow := col.Name
	if strings.TrimSpace(item.Eyebrow) != "" {
		itemEyebrow = item.Eyebrow
	}
	routeKey := ctx.url(fmt.Sprintf("/%s/%s/", col.RouteBase, item.Slug))
	routes[routeKey] = map[string]any{
		"title":             displayTitle,
		"description":       metaDesc,
		"eyebrow":           itemEyebrow,
		"showH1":            showH1,
		"heading":           displayTitle,
		"isGallery":         col.Kind == "gallery",
		"prevItemHref":      prevHref,
		"prevArrow":         prevArrow,
		"backHref":          ctx.url("/" + col.Slug + "/"),
		"nextItemHref":      nextHref,
		"nextArrow":         nextArrow,
		"coverImage":        coverImage,
		"manualDescription": manualDesc,
		"fields":            projectItemFields(col, item, ctx),
	}
	groupKey := ResolveTranslationGroup(item.TranslationGroupID, item.ID)
	translationKey := ""
	if multilingual {
		translationKey = groupKey
	}
	*routeMeta = append(*routeMeta, ProjectedRouteMeta{
		Type:           "item",
		URL:            routeKey,
		Title:          displayTitle,
		RouteKey:       routeKey,
		Filename:       filepath.Join("items", col.ID+"-"+item.Slug+ctx.fileSuffix(multilingual)+".md"),
		Lang:           ctx.Tag,
		GroupKey:       groupKey,
		TranslationKey: translationKey,
	})
}

func projectFallbackRoute(content ContentV2, ctx languageContext, multilingual bool, routes map[string]any, routeMeta *[]ProjectedRouteMeta) {
	routeKey := ctx.url("/projects/")
	if _, exists := routes[routeKey]; exists {
		return
	}
	routes[routeKey] = map[string]any{
		"title":                     "Projects",
		"description":               content.Site.Tagline,
		"isMissingProjectsFallback": true,
		"heading":                   "Projects",
	}
	groupKey := "__projects-fallback-page-1"
	translationKey := ""
	if multilingual {
		translationKey = groupKey
	}
	*routeMeta = append(*routeMeta, ProjectedRouteMeta{
		Type:           "collection",
		URL:            routeKey,
		Title:          "Projects",
		RouteKey:       routeKey,
		Filename:       filepath.Join("collections", "_projects-fallback"+ctx.fileSuffix(multilingual)+".md"),
		Lang:           ctx.Tag,
		GroupKey:       groupKey,
		TranslationKey: translationKey,
	})
}

func copyOptionalDir(srcDir, dstDir string) error {
	info, err := os.Stat(srcDir)
	if os.IsNotExist(err) || (err == nil && !info.IsDir()) {
		return nil
	}
	if err != nil {
		return err
	}
	return filepath.WalkDir(srcDir, func(path string, d fs.DirEntry, walkErr error) error {
		if walkErr != nil {
			return walkErr
		}
		rel, err := filepath.Rel(srcDir, path)
		if err != nil {
			return err
		}
		target := filepath.Join(dstDir, rel)
		if d.IsDir() {
			return os.MkdirAll(target, 0755)
		}
		bytes, err := os.ReadFile(path)
		if err != nil {
			return err
		}
		return os.WriteFile(target, bytes, 0600)
	})
}

func StageHugoWorkspace(themeDir, sourceDir string, projection *StudioProjection) error {
	if err := os.RemoveAll(sourceDir); err != nil {
		return fmt.Errorf("clean Hugo source dir: %w", err)
	}
	for _, sub := range []string{"assets", "content", "layouts"} {
		if err := os.MkdirAll(filepath.Join(sourceDir, sub), 0755); err != nil {
			return fmt.Errorf("create Hugo source subdir %s: %w", sub, err)
		}
	}

	copiedConfigName := ""
	for _, cfgName := range []string{
		"hugo.json",
		"hugo.toml",
		"hugo.yaml",
		"hugo.yml",
		"config.json",
		"config.toml",
		"config.yaml",
		"config.yml",
	} {
		hugoCfg, err := os.ReadFile(filepath.Join(themeDir, cfgName))
		if err == nil {
			if writeErr := os.WriteFile(filepath.Join(sourceDir, cfgName), hugoCfg, 0600); writeErr != nil {
				return fmt.Errorf("write source %s: %w", cfgName, writeErr)
			}
			copiedConfigName = cfgName
			break
		}
	}

	for _, dirName := range []string{"archetypes", "assets", "config", "content", "data", "i18n", "layouts", "static"} {
		if err := copyOptionalDir(filepath.Join(themeDir, dirName), filepath.Join(sourceDir, dirName)); err != nil {
			return fmt.Errorf("copy Hugo %s: %w", dirName, err)
		}
	}

	if !projection.Multilingual && copiedConfigName == "" {
		if _, err := os.Stat(filepath.Join(sourceDir, "config")); err != nil {
			defaultCfg := []byte(`{"baseURL":"/","disableKinds":["taxonomy","term"]}`)
			if writeErr := os.WriteFile(filepath.Join(sourceDir, "hugo.json"), defaultCfg, 0600); writeErr != nil {
				return fmt.Errorf("write fallback hugo.json: %w", writeErr)
			}
		}
	}

	if projection.Multilingual {
		if err := stageMultilingualHugoConfig(sourceDir, copiedConfigName, projection); err != nil {
			return err
		}
		for _, tag := range projection.Languages {
			dataBytes, err := json.Marshal(projection.LanguageData[tag])
			if err != nil {
				return fmt.Errorf("marshal studio data for %s: %w", tag, err)
			}
			name := "studio." + strings.ToLower(tag) + ".json"
			if err := os.WriteFile(filepath.Join(sourceDir, "assets", name), dataBytes, 0600); err != nil {
				return fmt.Errorf("write assets/%s: %w", name, err)
			}
		}
		defaultBytes, err := json.Marshal(projection.Data)
		if err != nil {
			return fmt.Errorf("marshal studio.json: %w", err)
		}
		if err := os.WriteFile(filepath.Join(sourceDir, "assets", "studio.json"), defaultBytes, 0600); err != nil {
			return fmt.Errorf("write assets/studio.json: %w", err)
		}
		// Legacy template slot: studio-data.html loads studio.fa.json for
		// the language carrying params.studioSampleLang="fa" (set in
		// stageMultilingualHugoConfig); every other language loads
		// studio.json. With exactly two languages this covers both.
		faBytes := defaultBytes
		for _, tag := range projection.Languages {
			if strings.EqualFold(primarySubtag(tag), "fa") {
				faBytes, _ = json.Marshal(projection.LanguageData[tag])
			}
		}
		if err := os.WriteFile(filepath.Join(sourceDir, "assets", "studio.fa.json"), faBytes, 0600); err != nil {
			return fmt.Errorf("write assets/studio.fa.json: %w", err)
		}
	} else {
		studioBytes, err := json.Marshal(projection.Data)
		if err != nil {
			return fmt.Errorf("marshal studio.json: %w", err)
		}
		if err := os.WriteFile(filepath.Join(sourceDir, "assets", "studio.json"), studioBytes, 0600); err != nil {
			return fmt.Errorf("write assets/studio.json: %w", err)
		}
		if err := os.WriteFile(filepath.Join(sourceDir, "assets", "studio.fa.json"), studioBytes, 0600); err != nil {
			return fmt.Errorf("write assets/studio.fa.json: %w", err)
		}
	}

	for _, page := range projection.Pages {
		fm := map[string]any{
			"title":    page.Title,
			"routeKey": page.RouteKey,
		}
		if page.Type != "home" {
			fm["type"] = page.Type
			fm["url"] = page.URL
		}
		if page.TranslationKey != "" {
			fm["translationKey"] = page.TranslationKey
		}
		fmBytes, err := json.Marshal(fm)
		if err != nil {
			return fmt.Errorf("marshal front matter for %s: %w", page.RouteKey, err)
		}
		target := filepath.Join(sourceDir, "content", page.Filename)
		if err := os.MkdirAll(filepath.Dir(target), 0755); err != nil {
			return fmt.Errorf("mkdir for %s: %w", target, err)
		}
		if err := os.WriteFile(target, append(fmBytes, '\n'), 0600); err != nil {
			return fmt.Errorf("write content file %s: %w", target, err)
		}
	}

	return nil
}

// stageMultilingualHugoConfig writes a Hugo multilingual hugo.json into
// the staged source: default language at the root
// (defaultContentLanguageInSubdir=false), other languages under
// /<tag>/. JSON theme configs are merged (theme settings preserved);
// non-JSON theme configs cannot be merged safely, so the staged copy is
// removed and a generated config with the starter-equivalent defaults
// becomes authoritative.
func stageMultilingualHugoConfig(sourceDir, copiedConfigName string, projection *StudioProjection) error {
	cfg := map[string]any{
		"baseURL":      "/",
		"disableKinds": []string{"taxonomy", "term", "RSS", "sitemap", "404"},
	}
	if copiedConfigName == "hugo.json" || copiedConfigName == "config.json" {
		if raw, err := os.ReadFile(filepath.Join(sourceDir, copiedConfigName)); err == nil {
			merged := make(map[string]any)
			if jsonErr := json.Unmarshal(raw, &merged); jsonErr == nil {
				cfg = merged
			}
		}
	}
	if copiedConfigName != "" && copiedConfigName != "hugo.json" && copiedConfigName != "config.json" {
		if err := os.Remove(filepath.Join(sourceDir, copiedConfigName)); err != nil {
			return fmt.Errorf("remove non-JSON Hugo config %s: %w", copiedConfigName, err)
		}
	}
	languages := make(map[string]any, len(projection.Languages))
	for i, tag := range projection.Languages {
		entry := map[string]any{"weight": i + 1}
		if strings.EqualFold(primarySubtag(tag), "fa") {
			entry["params"] = map[string]any{"studioSampleLang": "fa"}
		}
		languages[strings.ToLower(tag)] = entry
	}
	cfg["languages"] = languages
	cfg["defaultContentLanguage"] = strings.ToLower(projection.DefaultLanguage)
	cfg["defaultContentLanguageInSubdir"] = false
	cfgBytes, err := json.Marshal(cfg)
	if err != nil {
		return fmt.Errorf("marshal multilingual hugo.json: %w", err)
	}
	if err := os.WriteFile(filepath.Join(sourceDir, "hugo.json"), cfgBytes, 0600); err != nil {
		return fmt.Errorf("write multilingual hugo.json: %w", err)
	}
	return nil
}

func normalizeCollection(col CollectionV2) CollectionV2 {
	if col.Kind == "" {
		col.Kind = "content"
	}
	if col.ListLayout == "" {
		col.ListLayout = "grid"
	}
	if col.Loading == "" {
		col.Loading = "show-more"
	}
	if col.PageSize <= 0 {
		col.PageSize = 12
	}
	if col.RouteBase == "" {
		col.RouteBase = col.Slug
	}
	return col
}

func safeHref(raw string) string {
	href := strings.TrimSpace(raw)
	if href == "" {
		return "#"
	}
	if strings.HasPrefix(href, "/") && !strings.HasPrefix(href, "//") && !strings.Contains(href, `\`) {
		return href
	}
	parsed, err := url.Parse(href)
	if err == nil {
		switch strings.ToLower(parsed.Scheme) {
		case "http", "https", "mailto", "tel":
			return href
		}
	}
	return "#"
}

func projectMediaRef(ref MediaRef) map[string]any {
	out := map[string]any{
		"src": safeHref(ref.Src),
		"alt": ref.Alt,
	}
	if ref.Title != "" {
		out["title"] = ref.Title
	}
	return out
}

func projectRichText(doc *RichTextDocumentV2) map[string]any {
	if doc == nil {
		return map[string]any{"blocks": []any{}}
	}
	blocks := make([]any, 0, len(doc.Blocks))
	for _, b := range doc.Blocks {
		if b.Type == "gallery" {
			imgs := make([]any, 0, len(b.Images))
			for _, img := range b.Images {
				imgs = append(imgs, map[string]any{
					"src": safeHref(img.Src),
					"alt": img.Alt,
				})
			}
			blocks = append(blocks, map[string]any{
				"type":   "gallery",
				"images": imgs,
			})
			continue
		}
		align := b.Align
		if align != "start" && align != "center" && align != "end" {
			align = "start"
		}
		size := b.Size
		if size != "small" && size != "normal" && size != "large" {
			size = "normal"
		}
		bType := "paragraph"
		level := 2
		if b.Type == "heading" {
			bType = "heading"
			if b.Level >= 2 && b.Level <= 4 {
				level = b.Level
			}
		}
		children := make([]any, 0, len(b.Children))
		for _, ch := range b.Children {
			if ch.Type == "image" {
				src := ""
				alt := ""
				placement := ""
				if ch.Media != nil {
					src = safeHref(ch.Media.Src)
					alt = ch.Media.Alt
					placement = ch.Media.Placement
				}
				children = append(children, map[string]any{
					"type":      "image",
					"src":       src,
					"alt":       alt,
					"placement": placement,
				})
				continue
			}
			nodeSize := ch.Size
			if nodeSize != "small" && nodeSize != "normal" && nodeSize != "large" {
				nodeSize = "normal"
			}
			isBold := slices.Contains(ch.Marks, "bold")
			isItalic := slices.Contains(ch.Marks, "italic")
			children = append(children, map[string]any{
				"type":     "text",
				"text":     ch.Text,
				"size":     nodeSize,
				"isBold":   isBold,
				"isItalic": isItalic,
				"isBoth":   isBold && isItalic,
			})
		}
		blocks = append(blocks, map[string]any{
			"type":     bType,
			"level":    level,
			"align":    align,
			"size":     size,
			"children": children,
		})
	}
	return map[string]any{"blocks": blocks}
}

func projectBlocks(blocks []PageBlockV2, content ContentV2, ctx languageContext) []any {
	out := make([]any, 0, len(blocks))
	for _, b := range blocks {
		switch b.Type {
		case "richText":
			out = append(out, map[string]any{
				"type":     "richText",
				"document": projectRichText(b.Document),
			})
		case "gallery":
			layout := b.Layout
			if layout == "" {
				layout = "grid"
			}
			imgs := make([]any, 0, len(b.Images))
			for _, img := range b.Images {
				imgs = append(imgs, projectMediaRef(img))
			}
			out = append(out, map[string]any{
				"type":   "gallery",
				"layout": layout,
				"images": imgs,
			})
		case "image":
			if b.Media == nil {
				continue
			}
			align := b.Align
			if align != "start" && align != "center" && align != "end" {
				align = "center"
			}
			size := b.Size
			if size != "small" && size != "medium" && size != "large" {
				size = "large"
			}
			out = append(out, map[string]any{
				"type":  "image",
				"align": align,
				"size":  size,
				"media": projectMediaRef(*b.Media),
			})
		case "collectionView":
			if cv := projectCollectionViewBlock(b, content, ctx); cv != nil {
				out = append(out, cv)
			}
		}
	}
	return out
}

func projectCollectionViewBlock(b PageBlockV2, content ContentV2, ctx languageContext) map[string]any {
	var col *CollectionV2
	for i := range content.Collections {
		if content.Collections[i].ID == b.CollectionID {
			normalized := normalizeCollection(content.Collections[i])
			col = &normalized
			break
		}
	}
	if col == nil {
		return nil
	}

	if b.ItemID != "" {
		for _, item := range content.Items {
			if item.ID == b.ItemID && item.CollectionID == col.ID && item.Published {
				var galleryImg *MediaRef
				if col.Kind == "gallery" {
					galleryImg = itemThumbnail(*col, item)
				}
				title := item.Title
				if title == "" && galleryImg != nil {
					title = galleryImg.Title
				}
				if title == "" {
					title = col.Name
				}
				var coverImage any
				if col.Kind == "content" && item.CoverImage != nil {
					coverImage = projectMediaRef(*item.CoverImage)
				}
				manualDesc := ""
				if item.Description.Source == "manual" && strings.TrimSpace(item.Description.Value) != "" {
					manualDesc = collectionItemDescription(*col, item)
				}
				return map[string]any{
					"type": "collectionView",
					"selectedItem": map[string]any{
						"title":             title,
						"href":              ctx.url(fmt.Sprintf("/%s/%s/", col.RouteBase, item.Slug)),
						"coverImage":        coverImage,
						"manualDescription": manualDesc,
						"fields":            projectItemFields(*col, item, ctx),
					},
				}
			}
		}
		return nil
	}

	matching := make([]CollectionItemV2, 0)
	catFilterSet := make(map[string]bool, len(b.CategoryIDs))
	for _, cid := range b.CategoryIDs {
		catFilterSet[cid] = true
	}
	for _, item := range content.Items {
		if item.CollectionID != col.ID || !item.Published {
			continue
		}
		if len(catFilterSet) > 0 {
			rawCats := toStringSlice(item.Values[b.CategoryFieldID])
			matched := false
			for _, rc := range rawCats {
				if catFilterSet[rc] {
					matched = true
					break
				}
			}
			if !matched {
				continue
			}
		}
		matching = append(matching, item)
	}

	switch b.Sort {
	case "title":
		sort.SliceStable(matching, func(i, j int) bool {
			return matching[i].Title < matching[j].Title
		})
	case "newest":
		for i, j := 0, len(matching)-1; i < j; i, j = i+1, j-1 {
			matching[i], matching[j] = matching[j], matching[i]
		}
	}

	limit := b.Limit
	if limit <= 0 {
		limit = col.PageSize
	}
	if len(matching) > limit {
		matching = matching[:limit]
	}

	cards := make([]any, 0, len(matching))
	for idx, item := range matching {
		var thumb *MediaRef
		if col.Kind == "gallery" {
			thumb = itemThumbnail(*col, item)
		} else {
			thumb = item.CoverImage
		}
		var imgMap any
		if thumb != nil {
			imgMap = projectMediaRef(*thumb)
		}
		date := ""
		for _, f := range col.Fields {
			if f.Type == "text" && f.Format == "plain" && (strings.Contains(f.Label, "تاریخ") || strings.Contains(strings.ToLower(f.Label), "date")) {
				if v, ok := item.Values[f.ID]; ok && v != nil {
					date = fmt.Sprint(v)
				}
				break
			}
		}
		cards = append(cards, map[string]any{
			"index":       idx,
			"href":        ctx.url(fmt.Sprintf("/%s/%s/", col.RouteBase, item.Slug)),
			"image":       imgMap,
			"title":       item.Title,
			"date":        date,
			"showExcerpt": col.Kind == "content",
			"excerpt":     collectionItemDescription(*col, item),
		})
	}

	collectionHeading := col.Name
	if strings.TrimSpace(b.Heading) != "" {
		collectionHeading = b.Heading
	} else if strings.TrimSpace(col.Heading) != "" {
		collectionHeading = col.Heading
	}
	return map[string]any{
		"type":           "collectionView",
		"hasCollection":  true,
		"collectionName": collectionHeading,
		"collectionSlug": col.Slug,
		"listLayout":     col.ListLayout,
		"kind":           col.Kind,
		"cards":          cards,
	}
}

func projectCollectionListing(col CollectionV2, pageItems []CollectionItemV2, totalPublished, page, totalPages int, isFa bool, ctx languageContext) map[string]any {
	tagFields := tagFieldsForCollection(col)
	var categoryField *CollectionFieldV2
	if len(tagFields) > 0 {
		categoryField = &tagFields[0]
	}

	var dateField *CollectionFieldV2
	for i := range col.Fields {
		f := col.Fields[i]
		if f.Type == "text" && (f.Format == "" || f.Format == "plain") &&
			(strings.Contains(f.Label, "تاریخ") || strings.Contains(strings.ToLower(f.Label), "date")) {
			dateField = &f
			break
		}
	}

	var catFilter any
	if categoryField != nil && len(categoryField.Categories) > 0 {
		aria := col.Name + " tags"
		if isFa {
			aria = "برچسب‌های " + col.Name
		}
		cats := make([]any, 0, len(categoryField.Categories))
		for _, cat := range categoryField.Categories {
			cats = append(cats, map[string]any{
				"id":   cat.ID,
				"name": cat.Name,
			})
		}
		catFilter = map[string]any{
			"ariaLabel":  aria,
			"categories": cats,
		}
	}

	cards := make([]any, 0, len(pageItems))
	for idx, item := range pageItems {
		catsAttr := ""
		if categoryField != nil && item.Values != nil {
			catsAttr = strings.Join(toStringSlice(item.Values[categoryField.ID]), "|")
		}
		var img *MediaRef
		if col.Kind == "gallery" {
			img = itemThumbnail(col, item)
		} else {
			img = item.CoverImage
		}
		var imgMap any
		if img != nil {
			imgMap = projectMediaRef(*img)
		}
		dateStr := ""
		if dateField != nil && item.Values != nil {
			if rawDate, ok := item.Values[dateField.ID]; ok && rawDate != nil {
				dateStr = fmt.Sprint(rawDate)
			}
		}
		displayTitle := item.Title
		if displayTitle == "" && col.Kind == "gallery" && img != nil {
			displayTitle = img.Title
		}
		cards = append(cards, map[string]any{
			"categoriesAttr": catsAttr,
			"index":          idx,
			"href":           ctx.url(fmt.Sprintf("/%s/%s/", col.RouteBase, item.Slug)),
			"image":          imgMap,
			"eagerLoading":   idx <= 5,
			"title":          displayTitle,
			"date":           dateStr,
			"showExcerpt":    col.Kind == "content",
			"excerpt":        collectionItemDescription(col, item),
		})
	}

	pageHref := func(p int) string {
		if p == 1 {
			return ctx.url("/" + col.Slug + "/")
		}
		return ctx.url(fmt.Sprintf("/%s/page/%d/", col.Slug, p))
	}

	var pagination any
	showPagination := col.Loading == "pagination" && totalPages > 1
	if showPagination {
		prevHref := ""
		if page > 1 {
			prevHref = pageHref(page - 1)
		}
		nextHref := ""
		if page < totalPages {
			nextHref = pageHref(page + 1)
		}
		pagination = map[string]any{
			"hasPrev":      page > 1,
			"prevHref":     prevHref,
			"page":         page,
			"totalPages":   totalPages,
			"pageFa":       formatPersianNumber(page),
			"totalPagesFa": formatPersianNumber(totalPages),
			"hasNext":      page < totalPages,
			"nextHref":     nextHref,
		}
	}

	return map[string]any{
		"categoryFilter": catFilter,
		"listLayout":     col.ListLayout,
		"kind":           col.Kind,
		"loading":        col.Loading,
		"pageSize":       col.PageSize,
		"cards":          cards,
		"showPagination": showPagination,
		"pagination":     pagination,
		"showMore":       col.Loading == "show-more" && totalPublished > col.PageSize,
	}
}

func projectItemFields(col CollectionV2, item CollectionItemV2, ctx languageContext) []any {
	var richField *CollectionFieldV2
	for i := range col.Fields {
		if col.Fields[i].Type == "text" && col.Fields[i].Format == "rich" {
			richField = &col.Fields[i]
			break
		}
	}
	detailHasGallery := false
	if richField != nil && item.Values != nil {
		if doc := decodeRichDoc(item.Values[richField.ID]); doc != nil {
			for _, b := range doc.Blocks {
				if b.Type == "gallery" {
					detailHasGallery = true
					break
				}
			}
		}
	}

	out := make([]any, 0, len(col.Fields))
	for _, field := range col.Fields {
		if item.Values == nil {
			continue
		}
		val, exists := item.Values[field.ID]
		if !exists || val == nil {
			continue
		}

		if richField != nil && field.ID == richField.ID {
			if doc := decodeRichDoc(val); doc != nil {
				out = append(out, map[string]any{
					"kind":     "richText",
					"document": projectRichText(doc),
				})
				continue
			}
		}

		switch field.Type {
		case "gallery":
			if col.PresetID == "project" && detailHasGallery {
				continue
			}
			refs := decodeMediaList(val)
			if len(refs) == 0 {
				continue
			}
			imgs := make([]any, 0, len(refs))
			for _, ref := range refs {
				imgs = append(imgs, projectMediaRef(ref))
			}
			sectionClass := "gallery"
			if col.Kind == "gallery" {
				sectionClass = "gallery-photo-detail"
			}
			out = append(out, map[string]any{
				"kind":         "gallery",
				"sectionClass": sectionClass,
				"images":       imgs,
			})
		case "category":
			ids := make(map[string]bool)
			for _, id := range toStringSlice(val) {
				ids[id] = true
			}
			names := make([]string, 0, len(ids))
			for _, cat := range field.Categories {
				if ids[cat.ID] {
					names = append(names, cat.Name)
				}
			}
			if len(names) > 0 {
				out = append(out, map[string]any{
					"kind":        "category",
					"joinedNames": strings.Join(names, " / "),
				})
			}
		case "link":
			linkMap, ok := val.(map[string]any)
			if !ok {
				continue
			}
			href := prefixLocalHref(safeHref(fmt.Sprint(linkMap["href"])), ctx)
			label, _ := linkMap["label"].(string)
			if label == "" {
				label = href
			}
			out = append(out, map[string]any{
				"kind":  "link",
				"href":  href,
				"label": label,
			})
		default:
			if field.Type == "text" && (field.Format == "" || field.Format == "plain") &&
				(strings.Contains(field.Label, "تاریخ") || strings.Contains(strings.ToLower(field.Label), "date")) {
				out = append(out, map[string]any{
					"kind":  "date",
					"value": fmt.Sprint(val),
				})
			} else {
				out = append(out, map[string]any{
					"kind":  "plain",
					"value": fmt.Sprint(val),
				})
			}
		}
	}
	return out
}

func tagFieldsForCollection(col CollectionV2) []CollectionFieldV2 {
	categories := make([]CollectionFieldV2, 0)
	explicit := make([]CollectionFieldV2, 0)
	for _, f := range col.Fields {
		if f.Type != "category" {
			continue
		}
		categories = append(categories, f)
		if strings.Contains(f.Label, "برچسب") || strings.Contains(strings.ToLower(f.Label), "tag") {
			explicit = append(explicit, f)
		}
	}
	if len(explicit) > 0 {
		return explicit
	}
	if len(categories) > 0 {
		return categories[:1]
	}
	return nil
}

func itemThumbnail(col CollectionV2, item CollectionItemV2) *MediaRef {
	if item.CoverImage != nil {
		return item.CoverImage
	}
	for _, f := range col.Fields {
		if f.Type == "gallery" && item.Values != nil {
			refs := decodeMediaList(item.Values[f.ID])
			if len(refs) > 0 {
				cp := refs[0]
				return &cp
			}
			return nil
		}
	}
	return nil
}

func collectionItemDescription(col CollectionV2, item CollectionItemV2) string {
	if item.Description.Source == "manual" {
		return item.Description.Value
	}
	if col.ExcerptSourceFieldID == "" || item.Values == nil {
		return ""
	}
	var srcField *CollectionFieldV2
	for i := range col.Fields {
		if col.Fields[i].ID == col.ExcerptSourceFieldID {
			srcField = &col.Fields[i]
			break
		}
	}
	if srcField == nil {
		return ""
	}
	raw := item.Values[col.ExcerptSourceFieldID]
	if srcField.Type == "text" && srcField.Format == "rich" {
		if doc := decodeRichDoc(raw); doc != nil {
			return safeExcerpt(richTextToPlainText(*doc))
		}
	}
	if srcField.Type == "text" && (srcField.Format == "" || srcField.Format == "plain") {
		if str, ok := raw.(string); ok {
			return safeExcerpt(str)
		}
	}
	return ""
}

func richTextToPlainText(doc RichTextDocumentV2) string {
	parts := make([]string, 0, len(doc.Blocks))
	for _, b := range doc.Blocks {
		if b.Type == "gallery" {
			parts = append(parts, "")
			continue
		}
		var sb strings.Builder
		for _, ch := range b.Children {
			if ch.Type != "image" {
				sb.WriteString(ch.Text)
			}
		}
		parts = append(parts, sb.String())
	}
	return strings.Join(parts, "\n\n")
}

func safeExcerpt(text string) string {
	normalized := strings.Join(strings.Fields(text), " ")
	runes := []rune(normalized)
	if len(runes) <= 1000 {
		return normalized
	}
	prefix := string(runes[:999])
	if idx := strings.LastIndex(prefix, " "); idx >= 0 {
		// Check rune index >= 800 just like Flutter
		if len([]rune(prefix[:idx])) >= 800 {
			prefix = strings.TrimRight(prefix[:idx], " \t\n\r")
		}
	}
	return prefix + "…"
}

func formatPersianNumber(n int) string {
	digits := []rune{'۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'}
	s := strconv.Itoa(n)
	var sb strings.Builder
	for _, ch := range s {
		if ch >= '0' && ch <= '9' {
			sb.WriteRune(digits[ch-'0'])
		} else {
			sb.WriteRune(ch)
		}
	}
	return sb.String()
}

func toStringSlice(val any) []string {
	list, ok := val.([]any)
	if !ok {
		if ss, ok2 := val.([]string); ok2 {
			return ss
		}
		return nil
	}
	out := make([]string, 0, len(list))
	for _, el := range list {
		if el != nil {
			out = append(out, fmt.Sprint(el))
		}
	}
	return out
}

func decodeRichDoc(raw any) *RichTextDocumentV2 {
	if raw == nil {
		return nil
	}
	bytes, err := json.Marshal(raw)
	if err != nil {
		return nil
	}
	var doc RichTextDocumentV2
	if err := json.Unmarshal(bytes, &doc); err != nil {
		return nil
	}
	return &doc
}

func decodeMediaList(raw any) []MediaRef {
	if raw == nil {
		return nil
	}
	bytes, err := json.Marshal(raw)
	if err != nil {
		return nil
	}
	var refs []MediaRef
	if err := json.Unmarshal(bytes, &refs); err != nil {
		return nil
	}
	return refs
}
