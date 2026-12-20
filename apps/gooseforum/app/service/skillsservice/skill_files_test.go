package skillsservice

import (
	"bytes"
	"io/fs"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

// The module mirror must stay identical to the repository skill that agents read from `.agents/skills/`.
func TestSkillMirrorMatchesRepository(t *testing.T) {
	repoSkills := filepath.Join("..", "..", "..", "..", "..", ".agents", "skills")
	if _, err := os.Stat(repoSkills); err != nil {
		t.Skip("repository .agents/skills is not available outside a full checkout")
	}
	err := fs.WalkDir(skillFS, "skills", func(path string, d fs.DirEntry, err error) error {
		if err != nil || d.IsDir() {
			return err
		}
		mirrored, _ := fs.ReadFile(skillFS, path)
		canonical, readErr := os.ReadFile(filepath.Join(repoSkills, strings.TrimPrefix(path, "skills/")))
		if readErr != nil {
			t.Errorf("%s has no counterpart in .agents/skills: %v", path, readErr)
			return nil
		}
		if !bytes.Equal(mirrored, canonical) {
			t.Errorf("%s differs from .agents/skills; copy the canonical file into skillsservice/skills", path)
		}
		return nil
	})
	if err != nil {
		t.Fatal(err)
	}
	canonicalFiles, _ := filepath.Glob(filepath.Join(repoSkills, "yourtj-course-selection", "*"))
	for _, file := range canonicalFiles {
		if _, err := fs.Stat(skillFS, "skills/yourtj-course-selection/"+filepath.Base(file)); err != nil {
			t.Errorf("%s is not mirrored into skillsservice/skills", filepath.Base(file))
		}
	}
}

func TestSkillFileStampsOriginAndRejectsOtherPaths(t *testing.T) {
	body, ok := SkillFile("yourtj-course-selection", "SKILL.md", "https://hub.test/")
	if !ok {
		t.Fatal("SKILL.md not served")
	}
	text := string(body)
	if !strings.HasPrefix(text, "---\nname: yourtj-course-selection\n") {
		t.Fatalf("missing frontmatter: %q", text[:min(len(text), 80)])
	}
	if strings.Contains(text, skillRootPlaceholder) || !strings.Contains(text, "https://hub.test/api/v1/skills/course-selection/meta") {
		t.Fatal("origin placeholder was not replaced")
	}
	for _, file := range []string{"reference.md", "examples.md"} {
		if _, ok := SkillFile("yourtj-course-selection", file, "https://hub.test"); !ok {
			t.Fatalf("%s not served", file)
		}
	}
	for _, c := range [][2]string{{"yourtj-course-selection", "missing.md"}, {"..", "SKILL.md"}, {"yourtj-course-selection", "../skill_files.go"}, {"yourtj-course-selection", "SKILL.txt"}, {"unknown", "SKILL.md"}} {
		if _, ok := SkillFile(c[0], c[1], "https://hub.test"); ok {
			t.Fatalf("SkillFile(%q, %q) should be rejected", c[0], c[1])
		}
	}
}
