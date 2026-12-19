--[[
	TextCase - UTF-8-aware upper-casing for banners and feed lines (11 Dec 2026).
	string.upper works byte by byte, so accented letters stayed small: "ENEMY COUNTERATTACK on CHAMPS-ÉLYSéES!".
	TC.upper(s)  - ASCII plus Latin-1 (à-þ, ÿ) and Latin Extended-A (œ, š, ř, ł, ő ...) lower-case letters to capitals.
	               ß stays ß; text that isn't valid UTF-8 falls back to string.upper.
	TC.spaced(s) - upper-cased with one space between letters (the area title card), counted in characters,
	               so a two-byte letter is never split.
]]
local TC = {}

local function upCode(c)
	if c < 0x80 then return (c >= 97 and c <= 122) and c - 32 or c end
	if c >= 0xE0 and c <= 0xFE then return c == 0xF7 and c or c - 32 end        -- à..þ (not ÷)
	if c == 0xFF then return 0x178 end                                          -- ÿ -> Ÿ
	if c == 0x131 then return 0x49 end                                          -- dotless ı -> I
	if c >= 0x100 and c <= 0x137 then return (c % 2 == 1) and c - 1 or c end    -- ā ă ą ć č đ ē ě ğ ...
	if c >= 0x139 and c <= 0x148 then return (c % 2 == 0) and c - 1 or c end    -- ĺ ľ ł ń ň
	if c >= 0x14A and c <= 0x177 then return (c % 2 == 1) and c - 1 or c end    -- ő œ ŕ ř ś ş š ţ ť ů ű ...
	if c >= 0x17A and c <= 0x17E then return (c % 2 == 0) and c - 1 or c end    -- ź ż ž
	return c
end

function TC.upper(s)
	s = tostring(s or "")
	if not s:find("[\128-\255]") then return (s:upper()) end
	if not utf8.len(s) then return (s:upper()) end
	local out = {}
	for _, c in utf8.codes(s) do table.insert(out, utf8.char(upCode(c))) end
	return table.concat(out)
end

function TC.spaced(s)
	local u = TC.upper(s)
	if not utf8.len(u) then return (u:gsub(".", "%0 "):sub(1, -2)) end
	local out = {}
	for _, c in utf8.codes(u) do table.insert(out, utf8.char(c)) end
	return table.concat(out, " ")
end

return TC
