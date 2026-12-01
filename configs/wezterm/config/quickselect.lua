local M = {}

-- Notes:
-- * Patterns are ADDITIVE: wezterm's built-ins (URL, path fragment, git hash,
--   IPv4/IPv6, number, quoted string, key=value) still apply.
-- * All groups must be non-capturing (?:...) because wezterm joins these into
--   one big alternation that uses its own capture groups.
-- * No \A / \z anchors (the combined regex is searched over whole lines).

local patterns = {
	-- Email address
	"[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}",

	-- GUID / UUID, optional braces, any hex casing
	"\\{?[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\\}?",

	-- Bare digit sequence (PID, port, count...). 2+ digits so single digits
	-- inside other tokens are ignored.
	"\\b[0-9]{2,}\\b",

	-- Windows path: drive letter or UNC share
	"(?:[a-zA-Z]:\\\\|\\\\\\\\)[^\\s\"'`;|<>*]+",

	-- Unix path: absolute path with at least one segment
	"/[A-Za-z0-9._-]+(?:/[A-Za-z0-9._-]*)+",

	-- MAC address
	"(?:[0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}",

	-- Semantic version, optional leading v
	"\\bv?\\d+\\.\\d+\\.\\d+(?:-[0-9A-Za-z.-]+)?(?:\\+[0-9A-Za-z.-]+)?\\b",

	-- ISO-8601 timestamp / date
	"\\b\\d{4}-\\d{2}-\\d{2}(?:[T ][0-9]{2}:[0-9]{2}(?::[0-9]{2})?(?:\\.\\d+)?(?:Z|[+-][0-9]{2}:?[0-9]{2})?)?\\b",
}

function M.apply(config)
	config.quick_select_patterns = patterns
end

return M
