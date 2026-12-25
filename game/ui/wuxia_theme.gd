class_name WuxiaTheme
extends RefCounted

## 水墨宣纸 + 暗木金边 UI 主题工厂（跨 Windows / macOS 安全中文字体回退链）。

const INK_BG: Color = Color(0.10, 0.09, 0.08, 0.92)
const INK_BG_SOFT: Color = Color(0.14, 0.12, 0.10, 0.86)
const GOLD_BORDER: Color = Color(0.76, 0.62, 0.36, 0.95)
const GOLD_BRIGHT: Color = Color(0.92, 0.79, 0.50, 1.0)
const PARCHMENT_TEXT: Color = Color(0.95, 0.91, 0.82, 1.0)
const MUTED_TEXT: Color = Color(0.76, 0.71, 0.62, 1.0)
const VERMILION: Color = Color(0.68, 0.21, 0.17, 1.0)


# All nameplates and themes share one read-only fallback chain across scene changes.
static var _shared_cjk_font: SystemFont


static func create_cjk_font() -> SystemFont:
	if _shared_cjk_font != null:
		return _shared_cjk_font
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Microsoft YaHei",
		"PingFang SC",
		"Noto Sans CJK SC",
		"SimHei",
		"Songti SC",
		"Heiti SC",
		"sans-serif"
	])
	font.allow_system_fallback = true
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_shared_cjk_font = font
	return font


static func create_panel_style(bg: Color = INK_BG, border: Color = GOLD_BORDER, radius: int = 8) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


static func create_button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static var _theme: Theme


static func create_theme() -> Theme:
	if _theme != null:
		return _theme
	var theme: Theme = Theme.new()
	var cjk_font: SystemFont = create_cjk_font()
	theme.default_font = cjk_font
	theme.default_font_size = 20

	theme.set_color("font_color", "Label", PARCHMENT_TEXT)
	theme.set_color("font_color", "Button", PARCHMENT_TEXT)
	theme.set_color("font_hover_color", "Button", GOLD_BRIGHT)
	theme.set_color("font_pressed_color", "Button", Color.WHITE)
	theme.set_color("font_disabled_color", "Button", Color(0.55, 0.52, 0.47, 0.7))

	theme.set_stylebox("panel", "PanelContainer", create_panel_style())
	theme.set_stylebox("normal", "Button", create_button_style(Color(0.20, 0.17, 0.14, 0.96), GOLD_BORDER))
	theme.set_stylebox("hover", "Button", create_button_style(Color(0.30, 0.24, 0.18, 0.98), GOLD_BRIGHT))
	theme.set_stylebox("pressed", "Button", create_button_style(VERMILION, GOLD_BRIGHT))
	theme.set_stylebox("disabled", "Button", create_button_style(Color(0.14, 0.13, 0.12, 0.75), Color(0.42, 0.37, 0.30, 0.5)))

	theme.set_stylebox("normal", "LineEdit", create_button_style(Color(0.12, 0.11, 0.09, 0.98), GOLD_BORDER))
	theme.set_color("font_color", "LineEdit", PARCHMENT_TEXT)
	_theme = theme
	return theme
