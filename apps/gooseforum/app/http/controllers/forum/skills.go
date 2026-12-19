package forum

import (
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/skillsservice"
	"github.com/gin-gonic/gin"
)

func Skills(c *gin.Context) {
	baseURL := component.GetBaseUri(c)
	payload := PagePayload{
		Component: PageComponentSkills,
		Props:     buildSkillsPageProps(baseURL),
		Meta:      buildSkillsMeta(c),
		Layout:    buildLayout(c, "skills"),
		URL:       buildPageURL(c),
		Version:   payloadVersion,
	}
	renderPage(c, "skills.gohtml", payload)
}

func buildSkillsPageProps(baseURL string) SkillsPageProps {
	apiBase := baseURL + "/api/v1/skills/course-selection"
	skillURL := apiBase + "/SKILL.md"
	return SkillsPageProps{
		BaseURL:      baseURL,
		SkillBaseURL: apiBase,
		SkillMDURL:   skillURL,
		SkillPreview: skillsservice.RenderSkillMarkdown(baseURL),
	}
}
