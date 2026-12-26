function D4_JsonHexNibble(value) {
	local digits = "0123456789abcdef";
	return digits.slice(value, value + 1);
}

function D4_JsonEncode(value) {
	local t = typeof value;
	if (value == null) return "null";
	if (t == "bool") return value ? "true" : "false";
	if (t == "integer" || t == "float") return value.tostring();
	if (t == "string") return "\"" + D4_JsonEscape(value) + "\"";
	if (t == "array") {
		local out = "[";
		for (local i = 0; i < value.len() && i < 512; i++) {
			if (i > 0) out += ",";
			out += D4_JsonEncode(value[i]);
		}
		return out + "]";
	}
	if (t == "table") {
		local keys = [];
		foreach (k, v in value) keys.append(k.tostring());
		keys.sort();
		local out = "{";
		for (local i = 0; i < keys.len() && i < 256; i++) {
			if (i > 0) out += ",";
			local k = keys[i];
			out += "\"" + D4_JsonEscape(k) + "\":" + D4_JsonEncode(value[k]);
		}
		return out + "}";
	}
	return "\"unsupported\"";
}

function D4_JsonUnicodeEscape(unit) {
	return "\\u" + D4_JsonHexNibble((unit >> 12) & 15) + D4_JsonHexNibble((unit >> 8) & 15) + D4_JsonHexNibble((unit >> 4) & 15) + D4_JsonHexNibble(unit & 15);
}

/* Squirrel strings are signed UTF-8 bytes, and localized names contain non-ASCII
 * text. Emit pure ASCII so fixed-size response chunks never split a character.
 * Malformed or truncated sequences become U+FFFD. */
function D4_JsonEscape(text) {
	local out = "";
	local len = text.len() < 8192 ? text.len() : 8192;
	for (local i = 0; i < len; i++) {
		local byte = text[i] & 0xFF;
		if (byte < 0x80) {
			local ch = text.slice(i, i + 1);
			if (ch == "\\") out += "\\\\";
			else if (ch == "\"") out += "\\\"";
			else if (ch == "\n") out += "\\n";
			else if (ch == "\r") out += "\\r";
			else if (byte < 32) out += D4_JsonUnicodeEscape(byte);
			else out += ch;
			continue;
		}
		local extra = 0;
		local code = 0;
		if (byte >= 0xC2 && byte <= 0xDF) { extra = 1; code = byte & 0x1F; }
		else if (byte >= 0xE0 && byte <= 0xEF) { extra = 2; code = byte & 0x0F; }
		else if (byte >= 0xF0 && byte <= 0xF4) { extra = 3; code = byte & 0x07; }
		local valid = extra > 0 && i + extra < len;
		for (local j = 1; valid && j <= extra; j++) {
			local next = text[i + j] & 0xFF;
			if ((next & 0xC0) != 0x80) valid = false;
			else code = (code << 6) | (next & 0x3F);
		}
		if (!valid) { out += "\\ufffd"; continue; }
		i += extra;
		if (code >= 0x10000) {
			code -= 0x10000;
			out += D4_JsonUnicodeEscape(0xD800 | (code >> 10)) + D4_JsonUnicodeEscape(0xDC00 | (code & 0x3FF));
		} else out += D4_JsonUnicodeEscape(code);
	}
	return out;
}
