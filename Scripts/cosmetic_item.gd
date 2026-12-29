class_name CosmeticItem
extends Resource

@export var id := ""
@export var display_name := "New Item"
@export_multiline var description := ""
@export_enum("block_skin", "background", "board") var category := "block_skin"
@export var price := 100
@export var unlocked_by_default := false
@export var icon: Texture2D

@export_group("Block skin")
@export var block_textures: Array[Texture2D]

@export_group("Background")
@export var background_texture: Texture2D

@export_group("Board")
@export var board_frame_texture: Texture2D
@export var empty_cell_texture: Texture2D
