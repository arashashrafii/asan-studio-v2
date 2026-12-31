package localhugo

import (
	"encoding/json"
	"testing"
)

func TestSiteLinksPreservedAndValidated(t *testing.T) {
	const raw = `{"site":{"name":"Synthetic","language":"en","links":[{"label":"Contact","handle":"sample","url":"https://example.test/contact","icon":"link"}]},"pages":[],"collections":[],"items":[]}`
	var c ContentV2
	if err := json.Unmarshal([]byte(raw), &c); err != nil {
		t.Fatal(err)
	}
	if err := ValidateContentV2(c); err != nil {
		t.Fatal(err)
	}
	projection, err := ProjectStudioData(c, nil, 2027)
	if err != nil {
		t.Fatal(err)
	}
	links := projection.Data["site"].(map[string]any)["links"].([]map[string]any)
	if len(links) != 1 || links[0]["url"] != "https://example.test/contact" || links[0]["handle"] != "sample" {
		t.Fatal("optional link was not preserved")
	}
	c.Site.Links[0].URL = "javascript:alert(1)"
	if ValidateContentV2(c) == nil {
		t.Fatal("unsafe URL was accepted")
	}
}
