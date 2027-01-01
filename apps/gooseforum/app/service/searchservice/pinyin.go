package searchservice

import "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/searchtext"

func PinyinFields(input string) (string, string) { return searchtext.PinyinFields(input) }

// UserPinyinFields 生成用户可搜字段的拼音辅助字段（username + nickname，含首字母）。
func UserPinyinFields(username, nickname string) (usernamePinyin, usernameInitials, nicknamePinyin, nicknameInitials string) {
	usernamePinyin, usernameInitials = PinyinFields(username)
	nicknamePinyin, nicknameInitials = PinyinFields(nickname)
	return usernamePinyin, usernameInitials, nicknamePinyin, nicknameInitials
}

// CategoryPinyinFields 生成分类名的拼音辅助字段。
func CategoryPinyinFields(name string) (namePinyin, nameInitials string) {
	return PinyinFields(name)
}
