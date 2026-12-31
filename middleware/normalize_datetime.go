package middleware

import (
	"regexp"
	"strings"

	"github.com/gin-gonic/gin"
)

// dateTimeDotPattern matches datetime values where the time portion uses dots
// instead of colons (e.g., Indonesian locale: 2026-01-01T00.00.00.000+07:00).
var dateTimeDotPattern = regexp.MustCompile(
	`^(\d{4}-\d{2}-\d{2}T)(\d{2})\.(\d{2})\.(\d{2})(.*)$`,
)

// NormalizeDateTimeQuery rewrites query-string datetime values that use dots
// as time separators (locale-dependent) into standard colon-separated format
// so that Go's time.Time / Gin's ShouldBindQuery can parse them.
func NormalizeDateTimeQuery() gin.HandlerFunc {
	return func(c *gin.Context) {
		q := c.Request.URL.Query()
		changed := false

		for key, values := range q {
			// Only process params that look like date fields.
			if !strings.Contains(strings.ToLower(key), "date") {
				continue
			}

			for i, v := range values {
				if m := dateTimeDotPattern.FindStringSubmatch(v); m != nil {
					values[i] = m[1] + m[2] + ":" + m[3] + ":" + m[4] + m[5]
					changed = true
				}
			}
		}

		if changed {
			c.Request.URL.RawQuery = q.Encode()
		}

		c.Next()
	}
}
