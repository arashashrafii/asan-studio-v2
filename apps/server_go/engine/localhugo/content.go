package localhugo

import (
	"fmt"
	"net/url"
	"regexp"
	"strings"
)

var (
	slugRegExp = regexp.MustCompile(`^[a-z0-9]+(?:-[a-z0-9]+)*$`)
	// Mirrors the Dart validator in content_v2.dart: CMS media under /media/
	// plus theme-static assets under /images/ or /assets/ (e.g. the
	// AsanStarter demo's /images/sample-1.jpg covers and /images/logo.svg).
	mediaSrcRegExp = regexp.MustCompile(`^/(?:media/[a-f0-9-]+|(?:images|assets)/[a-zA-Z0-9._/-]+)\.(?:webp|png|jpe?g|svg)$`)
	emailRegExp    = regexp.MustCompile(`^[^@\s]+@[^@\s]+\.[^@\s]+$`)
	reservedSlugs  = map[string]bool{"api": true, "admin": true, "media": true}
	// Light BCP 47 shape check mirroring Dart isValidLanguageTag:
	// 2-3 letter primary subtag + 2-8 char alphanumeric subtags.
	languageTagRegExp = regexp.MustCompile(`^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})*$`)
	alphaSubtagRegExp = regexp.MustCompile(`^[A-Za-z]+$`)
)

// NormalizeLanguageTag mirrors Dart normalizeLanguageTag: primary subtag
// lower-cased, 4-letter script subtags title-cased, 2-letter region
// subtags upper-cased, '_' accepted as separator.
func NormalizeLanguageTag(tag string) string {
	trimmed := strings.ReplaceAll(strings.TrimSpace(tag), "_", "-")
	if trimmed == "" {
		return ""
	}
	parts := strings.Split(trimmed, "-")
	var b strings.Builder
	b.WriteString(strings.ToLower(parts[0]))
	for _, part := range parts[1:] {
		normalized := strings.ToLower(part)
		if len(part) == 4 && alphaSubtagRegExp.MatchString(part) {
			normalized = strings.ToUpper(part[:1]) + strings.ToLower(part[1:])
		} else if len(part) == 2 && alphaSubtagRegExp.MatchString(part) {
			normalized = strings.ToUpper(part)
		}
		b.WriteString("-")
		b.WriteString(normalized)
	}
	return b.String()
}

// IsValidLanguageTag mirrors Dart isValidLanguageTag.
func IsValidLanguageTag(tag string) bool {
	return languageTagRegExp.MatchString(strings.TrimSpace(tag))
}

// ResolveLanguageTag mirrors Dart resolveLanguageTag: empty means the
// site default.
func ResolveLanguageTag(tag, siteDefault string) string {
	if normalized := NormalizeLanguageTag(tag); normalized != "" {
		return normalized
	}
	if fallback := NormalizeLanguageTag(siteDefault); fallback != "" {
		return fallback
	}
	return "en"
}

// ResolveTranslationGroup mirrors Dart resolveTranslationGroup: empty
// means the record is its own group.
func ResolveTranslationGroup(groupID, recordID string) string {
	if group := strings.TrimSpace(groupID); group != "" {
		return group
	}
	return recordID
}

var rtlPrimarySubtags = map[string]bool{
	"ar": true, "fa": true, "ur": true, "he": true, "ps": true,
	"sd": true, "ug": true, "ckb": true, "dv": true, "prs": true, "pnb": true,
}

var rtlScriptSubtags = map[string]bool{
	"Arab": true, "Hebr": true, "Thaa": true, "Nkoo": true, "Syrc": true,
}

// DirectionForLanguage mirrors Dart directionForLanguage: an explicit
// 4-letter script subtag wins; otherwise the primary subtag decides.
func DirectionForLanguage(tag string) string {
	normalized := NormalizeLanguageTag(tag)
	if normalized == "" {
		return "ltr"
	}
	parts := strings.Split(normalized, "-")
	for _, part := range parts[1:] {
		if len(part) == 4 && alphaSubtagRegExp.MatchString(part) {
			if rtlScriptSubtags[part] {
				return "rtl"
			}
			return "ltr"
		}
	}
	if rtlPrimarySubtags[parts[0]] {
		return "rtl"
	}
	return "ltr"
}

type MediaRef struct {
	Src       string `json:"src"`
	Alt       string `json:"alt,omitempty"`
	Title     string `json:"title,omitempty"`
	Placement string `json:"placement,omitempty"`
}

type DescriptionV2 struct {
	Source string `json:"source"`
	Value  string `json:"value,omitempty"`
}

type RichInlineNode struct {
	Type  string    `json:"type"`
	Text  string    `json:"text,omitempty"`
	Marks []string  `json:"marks,omitempty"`
	Size  string    `json:"size,omitempty"`
	Media *MediaRef `json:"media,omitempty"`
}

type RichTextBlockV2 struct {
	Type     string           `json:"type"`
	Level    int              `json:"level,omitempty"`
	Size     string           `json:"size,omitempty"`
	Align    string           `json:"align,omitempty"`
	Children []RichInlineNode `json:"children,omitempty"`
	Images   []MediaRef       `json:"images,omitempty"`
}

type RichTextDocumentV2 struct {
	Type   string            `json:"type,omitempty"`
	Blocks []RichTextBlockV2 `json:"blocks,omitempty"`
}

type PageBlockV2 struct {
	Type            string              `json:"type"`
	PlacementID     string              `json:"placementId,omitempty"`
	Document        *RichTextDocumentV2 `json:"document,omitempty"`
	Images          []MediaRef          `json:"images,omitempty"`
	Layout          string              `json:"layout,omitempty"`
	Media           *MediaRef           `json:"media,omitempty"`
	Align           string              `json:"align,omitempty"`
	Size            string              `json:"size,omitempty"`
	CollectionID    string              `json:"collectionId,omitempty"`
	ItemID          string              `json:"itemId,omitempty"`
	View            string              `json:"view,omitempty"`
	Heading         string              `json:"heading,omitempty"`
	CategoryFieldID string              `json:"categoryFieldId,omitempty"`
	CategoryIDs     []string            `json:"categoryIds,omitempty"`
	Sort            string              `json:"sort,omitempty"`
	Limit           int                 `json:"limit,omitempty"`
}

type PageV2 struct {
	ID                 string        `json:"id"`
	Slug               string        `json:"slug"`
	Title              string        `json:"title"`
	Published          bool          `json:"published"`
	Description        DescriptionV2 `json:"description"`
	Blocks             []PageBlockV2 `json:"blocks"`
	NavTitle           string        `json:"navTitle,omitempty"`
	HeroImage          *MediaRef     `json:"heroImage,omitempty"`
	Language           string        `json:"language,omitempty"`
	TranslationGroupID string        `json:"translationGroupId,omitempty"`
}

type CollectionCategory struct {
	ID   string `json:"id"`
	Slug string `json:"slug"`
	Name string `json:"name"`
}

type CollectionFieldV2 struct {
	ID         string               `json:"id"`
	Type       string               `json:"type"`
	Label      string               `json:"label"`
	Format     string               `json:"format,omitempty"`
	Categories []CollectionCategory `json:"categories,omitempty"`
	MaxItems   int                  `json:"maxItems,omitempty"`
}

type CollectionV2 struct {
	ID                   string              `json:"id"`
	Slug                 string              `json:"slug"`
	Name                 string              `json:"name"`
	Kind                 string              `json:"kind,omitempty"`
	ListLayout           string              `json:"listLayout,omitempty"`
	Loading              string              `json:"loading,omitempty"`
	PageSize             int                 `json:"pageSize,omitempty"`
	PresetID             string              `json:"presetId,omitempty"`
	RouteBase            string              `json:"routeBase,omitempty"`
	Fields               []CollectionFieldV2 `json:"fields"`
	ExcerptSourceFieldID string              `json:"excerptSourceFieldId,omitempty"`
	NavTitle             string              `json:"navTitle,omitempty"`
	Heading              string              `json:"heading,omitempty"`
	Language             string              `json:"language,omitempty"`
	TranslationGroupID   string              `json:"translationGroupId,omitempty"`
}

type CollectionItemV2 struct {
	ID                 string         `json:"id"`
	CollectionID       string         `json:"collectionId"`
	Slug               string         `json:"slug"`
	Published          bool           `json:"published"`
	Title              string         `json:"title,omitempty"`
	CoverImage         *MediaRef      `json:"coverImage,omitempty"`
	Description        DescriptionV2  `json:"description"`
	Values             map[string]any `json:"values,omitempty"`
	Eyebrow            string         `json:"eyebrow,omitempty"`
	Language           string         `json:"language,omitempty"`
	TranslationGroupID string         `json:"translationGroupId,omitempty"`
}

type SiteLink struct {
	Label  string `json:"label"`
	Handle string `json:"handle,omitempty"`
	URL    string `json:"url"`
	Icon   string `json:"icon,omitempty"`
}

type SiteConfig struct {
	Name    string `json:"name"`
	Tagline string `json:"tagline,omitempty"`
	Email   string `json:"email,omitempty"`
	Phone   string `json:"phone,omitempty"`
	// Language is the legacy default content language field; Dart writes
	// it alongside DefaultLanguage so older readers keep working.
	Language         string     `json:"language,omitempty"`
	DefaultLanguage  string     `json:"defaultLanguage,omitempty"`
	EnabledLanguages []string   `json:"enabledLanguages,omitempty"`
	Direction        string     `json:"direction,omitempty"`
	Logo             string     `json:"logo,omitempty"`
	Favicon          string     `json:"favicon,omitempty"`
	Links            []SiteLink `json:"links,omitempty"`
}

// EffectiveDefaultLanguage mirrors Dart SiteConfig.defaultLanguage.
func (s SiteConfig) EffectiveDefaultLanguage() string {
	tag := NormalizeLanguageTag(s.DefaultLanguage)
	if tag == "" {
		tag = NormalizeLanguageTag(s.Language)
	}
	if tag == "" {
		if s.Direction == "rtl" {
			return "fa"
		}
		return "en"
	}
	return tag
}

// EffectiveEnabledLanguages mirrors Dart
// SiteConfig.effectiveEnabledLanguages: normalized + de-duplicated; when
// unset (legacy), just the default language.
func (s SiteConfig) EffectiveEnabledLanguages() []string {
	seen := make(map[string]bool)
	result := make([]string, 0, len(s.EnabledLanguages))
	for _, tag := range s.EnabledLanguages {
		if normalized := NormalizeLanguageTag(tag); normalized != "" && !seen[normalized] {
			seen[normalized] = true
			result = append(result, normalized)
		}
	}
	if len(result) == 0 {
		result = append(result, s.EffectiveDefaultLanguage())
	}
	return result
}

type ContentV2 struct {
	Site        SiteConfig         `json:"site"`
	Pages       []PageV2           `json:"pages,omitempty"`
	Collections []CollectionV2     `json:"collections,omitempty"`
	Items       []CollectionItemV2 `json:"items,omitempty"`
}

func ValidateContentV2(content ContentV2) error {
	if strings.TrimSpace(content.Site.Name) == "" {
		return fmt.Errorf("site.name is required")
	}
	if content.Site.Email != "" && !emailRegExp.MatchString(content.Site.Email) {
		return fmt.Errorf("site.email is invalid")
	}
	for i, link := range content.Site.Links {
		if safeHref(link.URL) == "#" {
			return fmt.Errorf("site.links.%d.url is invalid", i)
		}
	}
	for _, branding := range []struct {
		field string
		src   string
	}{
		{"site.logo", content.Site.Logo},
		{"site.favicon", content.Site.Favicon},
	} {
		if branding.src != "" && (strings.Contains(branding.src, "..") || safeHref(branding.src) == "#") {
			return fmt.Errorf("%s is invalid", branding.field)
		}
	}
	if len(content.Pages)+len(content.Items) > 500 {
		return fmt.Errorf("total pages and items exceed limit of 500")
	}

	// Content languages (issue #26 P1), mirroring Dart validateContentV2.
	defaultLang := content.Site.EffectiveDefaultLanguage()
	enabledLangs := content.Site.EffectiveEnabledLanguages()
	enabledSet := make(map[string]bool, len(enabledLangs))
	for _, tag := range enabledLangs {
		enabledSet[tag] = true
	}
	if strings.TrimSpace(content.Site.Language) != "" && !IsValidLanguageTag(content.Site.Language) &&
		strings.TrimSpace(content.Site.DefaultLanguage) == "" {
		return fmt.Errorf("site.language %q is not a valid language tag", content.Site.Language)
	}
	if strings.TrimSpace(content.Site.DefaultLanguage) != "" && !IsValidLanguageTag(content.Site.DefaultLanguage) {
		return fmt.Errorf("site.defaultLanguage %q is not a valid language tag", content.Site.DefaultLanguage)
	}
	{
		seenRaw := make(map[string]bool, len(content.Site.EnabledLanguages))
		for _, tag := range content.Site.EnabledLanguages {
			if !IsValidLanguageTag(tag) {
				return fmt.Errorf("site.enabledLanguages contains invalid language tag %q", tag)
			}
			normalized := NormalizeLanguageTag(tag)
			if seenRaw[normalized] {
				return fmt.Errorf("site.enabledLanguages contains duplicate language tag %q", tag)
			}
			seenRaw[normalized] = true
		}
	}
	if !enabledSet[defaultLang] {
		return fmt.Errorf("site.enabledLanguages does not contain default language %q", defaultLang)
	}
	nonDefaultTags := make(map[string]bool)
	for tag := range enabledSet {
		if tag != defaultLang {
			nonDefaultTags[strings.ToLower(tag)] = true
		}
	}
	langPrefix := func(resolved string) string {
		if resolved == defaultLang {
			return ""
		}
		return "/" + strings.ToLower(resolved)
	}
	langOf := func(tag string) string { return ResolveLanguageTag(tag, defaultLang) }
	checkRecordLanguage := func(tag, groupID, recordID, field string, variants map[string]bool) error {
		if strings.TrimSpace(tag) != "" && !IsValidLanguageTag(tag) {
			return fmt.Errorf("%s.language %q is not a valid language tag", field, tag)
		}
		resolved := langOf(tag)
		if !enabledSet[resolved] {
			return fmt.Errorf("%s.language %q is not an enabled content language", field, resolved)
		}
		key := ResolveTranslationGroup(groupID, recordID) + "|" + resolved
		if variants[key] {
			return fmt.Errorf("%s.translationGroupId duplicates variant (%s, %s)", field, ResolveTranslationGroup(groupID, recordID), resolved)
		}
		variants[key] = true
		return nil
	}
	pageVariants := make(map[string]bool)
	collectionVariants := make(map[string]bool)
	itemVariants := make(map[string]bool)

	ids := make(map[string]bool)
	paths := make(map[string]string)
	collectionsByID := make(map[string]CollectionV2, len(content.Collections))

	addUniqueID := func(id, field string) error {
		if id == "" {
			return fmt.Errorf("%s is required", field)
		}
		if ids[id] {
			return fmt.Errorf("duplicate id at %s", field)
		}
		ids[id] = true
		return nil
	}

	addPath := func(urlPath, owner string) error {
		if existing, exists := paths[urlPath]; exists {
			return fmt.Errorf("duplicate path %s (already used by %s)", urlPath, existing)
		}
		paths[urlPath] = owner
		return nil
	}

	for i, page := range content.Pages {
		if err := addUniqueID(page.ID, fmt.Sprintf("pages.%d.id", i)); err != nil {
			return err
		}
		if err := checkRecordLanguage(page.Language, page.TranslationGroupID, page.ID, fmt.Sprintf("pages.%d", i), pageVariants); err != nil {
			return err
		}
		if strings.TrimSpace(page.Title) == "" {
			return fmt.Errorf("pages.%d.title is required", i)
		}
		if !slugRegExp.MatchString(page.Slug) || reservedSlugs[page.Slug] {
			return fmt.Errorf("pages.%d.slug is invalid or reserved", i)
		}
		if nonDefaultTags[page.Slug] {
			return fmt.Errorf("pages.%d.slug %q collides with a content language prefix", i, page.Slug)
		}
		if err := addPath(langPrefix(langOf(page.Language))+"/"+page.Slug+"/", page.Title); err != nil {
			return err
		}
	}

	for i, col := range content.Collections {
		if err := addUniqueID(col.ID, fmt.Sprintf("collections.%d.id", i)); err != nil {
			return err
		}
		if err := checkRecordLanguage(col.Language, col.TranslationGroupID, col.ID, fmt.Sprintf("collections.%d", i), collectionVariants); err != nil {
			return err
		}
		if strings.TrimSpace(col.Name) == "" {
			return fmt.Errorf("collections.%d.name is required", i)
		}
		if !slugRegExp.MatchString(col.Slug) || reservedSlugs[col.Slug] {
			return fmt.Errorf("collections.%d.slug is invalid or reserved", i)
		}
		if nonDefaultTags[col.Slug] {
			return fmt.Errorf("collections.%d.slug %q collides with a content language prefix", i, col.Slug)
		}
		if err := addPath(langPrefix(langOf(col.Language))+"/"+col.Slug+"/", col.Name); err != nil {
			return err
		}
		kind := col.Kind
		if kind == "" {
			kind = "content"
		}
		layout := col.ListLayout
		if layout == "" {
			layout = "grid"
		}
		if kind == "content" && layout == "masonry" {
			return fmt.Errorf("collections.%d.listLayout masonry is not supported for content collections", i)
		}
		if kind == "gallery" && layout == "list" {
			return fmt.Errorf("collections.%d.listLayout list is not supported for gallery collections", i)
		}
		collectionsByID[col.ID] = col
	}

	for i, item := range content.Items {
		if err := addUniqueID(item.ID, fmt.Sprintf("items.%d.id", i)); err != nil {
			return err
		}
		if err := checkRecordLanguage(item.Language, item.TranslationGroupID, item.ID, fmt.Sprintf("items.%d", i), itemVariants); err != nil {
			return err
		}
		col, ok := collectionsByID[item.CollectionID]
		if !ok {
			return fmt.Errorf("items.%d.collectionId %q not found", i, item.CollectionID)
		}
		if itemLanguage, collectionLanguage := langOf(item.Language), langOf(col.Language); itemLanguage != collectionLanguage {
			return fmt.Errorf("items.%d.language %q does not match collection language %q", i, itemLanguage, collectionLanguage)
		}
		if !slugRegExp.MatchString(item.Slug) {
			return fmt.Errorf("items.%d.slug is invalid", i)
		}
		kind := col.Kind
		if kind == "" {
			kind = "content"
		}
		if kind == "content" && strings.TrimSpace(item.Title) == "" {
			return fmt.Errorf("items.%d.title is required", i)
		}
		if item.CoverImage != nil && (strings.Contains(item.CoverImage.Src, "..") || !mediaSrcRegExp.MatchString(item.CoverImage.Src)) {
			return fmt.Errorf("items.%d.coverImage.src is invalid", i)
		}
		routeBase := col.RouteBase
		if routeBase == "" {
			routeBase = col.Slug
		}
		owner := item.Title
		if owner == "" {
			owner = item.Slug
		}
		if err := addPath(langPrefix(langOf(item.Language))+"/"+routeBase+"/"+item.Slug+"/", owner); err != nil {
			return err
		}
		for _, field := range col.Fields {
			if field.Type != "link" || item.Values == nil {
				continue
			}
			rawVal, exists := item.Values[field.ID]
			if !exists || rawVal == nil {
				continue
			}
			linkMap, ok := rawVal.(map[string]any)
			if !ok {
				continue
			}
			href, _ := linkMap["href"].(string)
			href = strings.TrimSpace(href)
			if href == "" {
				continue
			}
			isLocal := strings.HasPrefix(href, "/") && !strings.HasPrefix(href, "//") && !strings.Contains(href, `\`)
			parsed, err := url.Parse(href)
			validScheme := err == nil && (parsed.Scheme == "http" || parsed.Scheme == "https" || parsed.Scheme == "mailto" || parsed.Scheme == "tel")
			if !isLocal && !validScheme {
				return fmt.Errorf("items.%d.values.%s has invalid link href", i, field.ID)
			}
		}
	}

	return nil
}
