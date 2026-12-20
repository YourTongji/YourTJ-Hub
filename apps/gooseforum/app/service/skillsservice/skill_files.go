package skillsservice

import (
	"embed"
	"io/fs"
	"strings"
)

// The canonical skill lives in the repository's `.agents/skills/` directory, which the Go module cannot
// embed. skills/ is a byte-for-byte mirror of it, enforced by TestSkillMirrorMatchesRepository.
//
//go:embed skills
var skillFS embed.FS

// skillRootPlaceholder marks the site origin in skill files; served copies replace it with the
// request origin so an agent that fetched the skill gets absolute, working URLs.
const skillRootPlaceholder = "<root>"

// SkillFile returns one served skill file with `<root>` replaced by origin. Only Markdown files that
// exist directly inside a skill directory are served; anything else reports false.
func SkillFile(skill, file, origin string) ([]byte, bool) {
	if !validSkillSegment(skill) || !validSkillSegment(file) || !strings.HasSuffix(file, ".md") {
		return nil, false
	}
	body, err := fs.ReadFile(skillFS, "skills/"+skill+"/"+file)
	if err != nil {
		return nil, false
	}
	root := strings.TrimRight(strings.TrimSpace(origin), "/")
	return []byte(strings.ReplaceAll(string(body), skillRootPlaceholder, root)), true
}

func validSkillSegment(segment string) bool {
	if segment == "" || segment == "." || segment == ".." {
		return false
	}
	for _, r := range segment {
		if !(r >= 'a' && r <= 'z' || r >= 'A' && r <= 'Z' || r >= '0' && r <= '9' || r == '-' || r == '_' || r == '.') {
			return false
		}
	}
	return true
}
