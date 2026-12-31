package models

import (
	"encoding/json"
	"strings"
	"testing"
)

func TestUserJSONOmitsPassword(t *testing.T) {
	b, err := json.Marshal([]User{{ID: 1, Email: "a@example.com", Password: "secret-hash", Username: "a", Role: "admin"}})
	if err != nil {
		t.Fatal(err)
	}

	got := string(b)
	if strings.Contains(got, "secret-hash") || strings.Contains(got, `"password"`) {
		t.Errorf("password must not be serialized, got %s", got)
	}

	if !strings.Contains(got, `"email":"a@example.com"`) {
		t.Errorf("other fields must still be serialized, got %s", got)
	}
}
