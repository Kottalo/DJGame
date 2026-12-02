extends HBoxContainer
## 图标候选的一格（挑图标的预览用）：左边是放大的图标和它的字母，右边是放进真的 Clip 卡片里的样子。节点在 icon_option.tscn。

## 候选图读进来以后最大边长（太大的缩小）。
const MASK_SIZE := 192


func show_option(item: Dictionary, clip: ClipData, look: NeonLook) -> void:
	(%Letter as Label).text = str(item.get("label", ""))
	var texture: Texture2D = load_mask(str(item.get("file", "")))
	(%Big as TextureRect).texture = texture
	var tile: NeonTile = %Tile
	tile.show_clip(clip, look)
	tile.set_icon(texture)


## 读一张单色图标（黑的白的都行、透明底），做成白色的形状（只留透明度），这样用 modulate 就能上色。
## 读不到返回 null。
static func load_mask(path: String) -> ImageTexture:
	if path == "" or not FileAccess.file_exists(path):
		return null
	var image := Image.load_from_file(path)
	if image == null:
		return null
	image.convert(Image.FORMAT_LA8)
	if maxi(image.get_width(), image.get_height()) > MASK_SIZE:
		image.resize(MASK_SIZE, MASK_SIZE, Image.INTERPOLATE_LANCZOS)
	var bytes: PackedByteArray = image.get_data()
	for i: int in range(0, bytes.size(), 2):
		bytes[i] = 255
	var mask := Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_LA8, bytes)
	mask.generate_mipmaps()
	return ImageTexture.create_from_image(mask)
