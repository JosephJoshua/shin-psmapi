package utils

import (
	"fmt"
	"time"
)

// FlexTime is a time.Time that can be parsed from multiple datetime formats,
// including locale variants where ':' is replaced with '.' in the time portion.
type FlexTime struct {
	time.Time
}

var flexTimeFormats = []string{
	time.RFC3339,
	"2006-01-02T15:04:05.000Z07:00",
	"2006-01-02T15:04:05.999999999Z07:00",
	// Indonesian locale uses '.' as time separator
	"2006-01-02T15.04.05.000Z07:00",
	"2006-01-02T15.04.05.999999999Z07:00",
	"2006-01-02T15.04.05Z07:00",
}

func (ft *FlexTime) UnmarshalParam(param string) error {
	if param == "" {
		ft.Time = time.Time{}
		return nil
	}

	for _, format := range flexTimeFormats {
		t, err := time.Parse(format, param)
		if err == nil {
			ft.Time = t
			return nil
		}
	}

	return fmt.Errorf("cannot parse '%s' as a valid time", param)
}
