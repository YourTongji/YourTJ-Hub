package eventhandlers

import "testing"

func TestHandlerNamesAreUnique(t *testing.T) {
	names := make(map[string]bool)
	for _, handler := range Handlers() {
		name := handler.HandlerName()
		if names[name] {
			t.Errorf("duplicate event handler name %q", name)
		}
		names[name] = true
	}
}
