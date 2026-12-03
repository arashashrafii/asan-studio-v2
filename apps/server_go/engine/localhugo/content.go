package localhugo

import (
	"fmt"
	"net/url"
	"regexp"
	"strings"
)

var (
	slugRegExp     = regexp.MustCompile(`^[a-z0-9]+(?:-[a-z0-9]+)*$`)
	mediaSrcRegExp = regexp.MustCompile(`^/media/[a-f0-9-]+\.(webp|png|jpe?g)$`)
	emailRegExp    = regexp.MustCompile(`^[^@\s]+@[^@\s]+\.[^@\s]+$`)
	reservedSlugs  = map[string]bool{"api": true, "admin": true, "media": true}
)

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
	CategoryFieldID string              `json:"categoryFieldId,omitempty"`
	CategoryIDs     []string            `json:"categoryIds,omitempty"`
	Sort            string              `json:"sort,omitempty"`
	Limit           int                 `json:"limit,omitempty"`
}

type PageV2 struct {
	ID          string        `json:"id"`
	Slug        string        `json:"slug"`
	Title       string        `json:"title"`
	Published   bool          `json:"published"`
	Description DescriptionV2 `json:"description"`
	Blocks      []PageBlockV2 `json:"blocks"`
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
}

type CollectionItemV2 struct {
	ID           string         `json:"id"`
	CollectionID string         `json:"collectionId"`
	Slug         string         `json:"slug"`
	Published    bool           `json:"published"`
	Title        string         `json:"title,omitempty"`
	CoverImage   *MediaRef      `json:"coverImage,omitempty"`
	Description  DescriptionV2  `json:"description"`
	Values       map[string]any `json:"values,omitempty"`
}

type SiteConfig struct {
	Name      string `json:"name"`
	Tagline   string `json:"tagline,omitempty"`
	Email     string `json:"email,omitempty"`
	Phone     string `json:"phone,omitempty"`
	Language  string `json:"language,omitempty"`
	Direction string `json:"direction,omitempty"`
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
	if len(content.Pages)+len(content.Items) > 500 {
		return fmt.Errorf("total pages and items exceed limit of 500")
	}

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
		if strings.TrimSpace(page.Title) == "" {
			return fmt.Errorf("pages.%d.title is required", i)
		}
		if !slugRegExp.MatchString(page.Slug) || reservedSlugs[page.Slug] {
			return fmt.Errorf("pages.%d.slug is invalid or reserved", i)
		}
		if err := addPath("/"+page.Slug+"/", page.Title); err != nil {
			return err
		}
	}

	for i, col := range content.Collections {
		if err := addUniqueID(col.ID, fmt.Sprintf("collections.%d.id", i)); err != nil {
			return err
		}
		if strings.TrimSpace(col.Name) == "" {
			return fmt.Errorf("collections.%d.name is required", i)
		}
		if !slugRegExp.MatchString(col.Slug) || reservedSlugs[col.Slug] {
			return fmt.Errorf("collections.%d.slug is invalid or reserved", i)
		}
		if err := addPath("/"+col.Slug+"/", col.Name); err != nil {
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
		col, ok := collectionsByID[item.CollectionID]
		if !ok {
			return fmt.Errorf("items.%d.collectionId %q not found", i, item.CollectionID)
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
		if item.CoverImage != nil && !mediaSrcRegExp.MatchString(item.CoverImage.Src) {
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
		if err := addPath("/"+routeBase+"/"+item.Slug+"/", owner); err != nil {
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
